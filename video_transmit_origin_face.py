import socket
import numpy as np
import cv2
import threading
import time
import queue
from collections import deque
from datetime import datetime


class DualViewFaceDetectionUDPVideo:
    def __init__(self, host='192.168.240.2', port=2, width=640, height=480):
        self.host = host
        self.port = port
        self.width = width
        self.height = height

        # Socket and network settings
        self.socket = None
        self.running = False

        # 高性能帧管理 - 使用环形缓冲区
        self.frame_buffer_size = 3  # 3帧缓冲区
        self.frame_buffers = [np.zeros((height, width, 3), dtype=np.uint8) for _ in range(self.frame_buffer_size)]
        self.current_frame_index = 0
        self.display_frame_index = 0
        self.frame_ready_event = threading.Event()
        self.frame_lock = threading.Lock()

        # 包管理 - 优化队列大小
        self.packet_queue = queue.Queue(maxsize=1000)  # 减小队列大小以减少延迟
        self.current_row = 0
        self.frame_counter = 0
        self.last_frame_time = time.time()

        # 线程管理
        self.receive_thread = None
        self.process_thread = None
        self.display_thread = None

        # 人脸检测
        try:
            self.face_cascade = cv2.CascadeClassifier("haarcascade_frontalface_default.xml")
            # 检查级联分类器是否加载成功
            if self.face_cascade.empty():
                print("Error: Could not load face cascade classifier")
                self.face_cascade = None
            else:
                print("Face cascade classifier loaded successfully")
        except Exception as e:
            print(f"Error loading face cascade: {e}")
            self.face_cascade = None

        self.face_detection_enabled = True
        self.faces_detected = []
        self.detection_interval = 3  # 每3帧检测一次人脸，减少计算负担
        self.detection_counter = 0

        # 统计信息
        self.stats = {
            'packets_received': 0,
            'packets_processed': 0,
            'frames_completed': 0,
            'frames_displayed': 0,
            'packet_errors': 0,
            'dropped_frames': 0,
            'faces_detected': 0,
            'frame_build_time': deque(maxlen=100),
            'start_time': time.time()
        }

        # 性能优化设置
        self.packets_per_frame = 480
        self.target_fps = 30  # 提高目标FPS
        self.max_frame_build_time = 0.033  # 30fps对应的每帧时间

    def setup_socket(self):
        """优化socket设置"""
        try:
            self.socket = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)

            # 增加缓冲区大小
            buffer_size = 1024 * 1024  # 1MB缓冲区
            self.socket.setsockopt(socket.SOL_SOCKET, socket.SO_RCVBUF, buffer_size)
            self.socket.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)

            self.socket.bind((self.host, self.port))
            self.socket.settimeout(0.001)  # 更短的超时时间，提高响应性

            actual_buffer = self.socket.getsockopt(socket.SOL_SOCKET, socket.SO_RCVBUF)
            print(f"Socket buffer: {actual_buffer} bytes")
            return True

        except Exception as e:
            print(f"Error setting up socket: {e}")
            return False

    def optimized_rgb565_to_rgb888(self, rgb565_data):
        """
        优化的RGB565到RGB888转换
        """
        if len(rgb565_data) != 1280:
            return None

        try:
            # 使用更快的转换方法
            data = np.frombuffer(rgb565_data, dtype=np.uint8)
            pixels = data.reshape(-1, 2)

            # 向量化操作
            b = (pixels[:, 0] & 0xF8)
            g = ((pixels[:, 0] & 0x07) << 5) | ((pixels[:, 1] & 0xE0) >> 3)
            r = (pixels[:, 1] & 0x1F) << 3

            # 直接创建RGB数组
            rgb_array = np.stack([r, g, b], axis=1)
            return rgb_array

        except Exception as e:
            print(f"Color conversion error: {e}")
            return None

    def packet_receiver(self):
        """高性能数据包接收"""
        print("High-speed packet receiver started")
        batch_size = 10  # 批量处理
        packet_batch = []

        while self.running:
            try:
                # 批量接收数据包
                for _ in range(batch_size):
                    try:
                        data, addr = self.socket.recvfrom(2048)
                        if len(data) == 1280:
                            packet_batch.append(data)
                            self.stats['packets_received'] += 1
                    except socket.timeout:
                        break
                    except Exception:
                        break

                # 批量放入队列
                if packet_batch:
                    try:
                        for packet in packet_batch:
                            self.packet_queue.put(packet, block=False)
                        packet_batch.clear()
                    except queue.Full:
                        # 队列满时丢弃最旧的数据包
                        try:
                            self.packet_queue.get_nowait()  # 丢弃一个
                            self.packet_queue.put(packet_batch[-1], block=False)  # 放入最新的
                        except:
                            pass
                        packet_batch.clear()
                        self.stats['packet_errors'] += 1

            except Exception as e:
                if self.running:
                    continue

        print("Packet receiver stopped")

    def packet_processor(self):
        """高性能数据包处理"""
        print("High-speed packet processor started")

        frame_start_time = time.time()
        packets_in_frame = 0

        while self.running:
            try:
                # 非阻塞获取数据包
                data = self.packet_queue.get(timeout=0.001)

                # 处理数据包
                start_time = time.time()
                success = self.process_packet_fast(data, packets_in_frame)
                processing_time = time.time() - start_time

                if success:
                    packets_in_frame += 1

                    # 检查帧是否完成
                    if packets_in_frame >= self.packets_per_frame:
                        frame_build_time = time.time() - frame_start_time
                        self.stats['frame_build_time'].append(frame_build_time)

                        # 标记帧完成
                        with self.frame_lock:
                            self.current_frame_index = (self.current_frame_index + 1) % self.frame_buffer_size
                            self.frame_ready_event.set()

                        self.stats['frames_completed'] += 1
                        self.frame_counter += 1

                        # 重置帧状态
                        packets_in_frame = 0
                        frame_start_time = time.time()

                        # 如果帧构建时间过长，跳过一些数据包
                        if frame_build_time > self.max_frame_build_time:
                            self.skip_excess_packets()

                self.stats['packets_processed'] += 1

            except queue.Empty:
                # 检查帧超时
                if packets_in_frame > 0 and time.time() - frame_start_time > 0.1:
                    packets_in_frame = 0
                    frame_start_time = time.time()
                continue
            except Exception as e:
                continue

        print("Packet processor stopped")

    def process_packet_fast(self, data, row_index):
        """快速处理单个数据包"""
        if row_index >= self.height:
            return False

        # 快速颜色转换
        rgb_array = self.optimized_rgb565_to_rgb888(data)
        if rgb_array is None:
            return False

        # 直接写入帧缓冲区
        target_buffer = self.frame_buffers[self.current_frame_index]
        if rgb_array.shape[0] == self.width:
            target_buffer[row_index] = rgb_array

        return True

    def skip_excess_packets(self):
        """跳过多余的数据包以防止堆积"""
        skipped = 0
        while not self.packet_queue.empty() and skipped < 50:
            try:
                self.packet_queue.get_nowait()
                skipped += 1
            except:
                break
        if skipped > 0:
            self.stats['dropped_frames'] += 1

    def detect_faces(self, frame):
        """在帧中检测人脸"""
        # 检查级联分类器是否可用
        if not self.face_detection_enabled or self.face_cascade is None:
            return []

        try:
            # 转换为灰度图像进行人脸检测
            gray = cv2.cvtColor(frame, cv2.COLOR_BGR2GRAY)

            # 检测人脸
            faces = self.face_cascade.detectMultiScale(
                gray,
                scaleFactor=1.1,
                minNeighbors=5,
                minSize=(30, 30),
                flags=cv2.CASCADE_SCALE_IMAGE
            )

            # 确保返回的是列表而不是NumPy数组
            if isinstance(faces, tuple):
                return []
            elif len(faces) == 0:
                return []
            else:
                # 将NumPy数组转换为Python列表
                return [tuple(face) for face in faces]

        except Exception as e:
            print(f"Error in face detection: {e}")
            return []

    def draw_faces(self, frame, faces):
        """在帧上绘制人脸框"""
        # 确保faces是列表且不为空
        if not faces or len(faces) == 0:
            return frame

        for face in faces:
            # 确保face是有效的矩形
            if len(face) == 4:
                x, y, w, h = face
                # 绘制人脸矩形框
                cv2.rectangle(frame, (x, y), (x + w, y + h), (0, 255, 0), 2)

                # 添加标签
                cv2.putText(frame, 'Face', (x, y - 10),
                            cv2.FONT_HERSHEY_SIMPLEX, 0.5, (0, 255, 0), 1)

        return frame

    def display_dual_view(self):
        """显示双视图：原始视频和人脸检测结果"""
        print("Starting dual-view video display...")
        print("Controls:")
        print("  'q' - Quit program")
        print("  's' - Save current frames")
        print("  'f' - Toggle face detection")
        print("  'd' - Display detailed statistics")

        last_display_time = 0
        frame_count = 0
        last_fps_time = time.time()
        fps = 0

        while self.running:
            current_time = time.time()

            # 检查新帧
            if self.frame_ready_event.is_set() or current_time - last_display_time >= 1.0 / self.target_fps:
                with self.frame_lock:
                    display_index = (self.current_frame_index - 1) % self.frame_buffer_size
                    original_frame = self.frame_buffers[display_index].copy()
                    self.frame_ready_event.clear()

                # 创建检测结果帧的副本
                detection_frame = original_frame.copy()

                # 人脸检测（每几帧检测一次以减少计算负担）
                self.detection_counter += 1
                if self.face_detection_enabled and self.detection_counter >= self.detection_interval:
                    try:
                        self.faces_detected = self.detect_faces(original_frame)
                        self.stats['faces_detected'] += len(self.faces_detected)
                        self.detection_counter = 0
                    except Exception as e:
                        print(f"Error during face detection: {e}")
                        self.faces_detected = []

                # 在检测结果帧上绘制人脸框
                # 使用明确的长度检查而不是依赖数组的真值
                if self.faces_detected and len(self.faces_detected) > 0:
                    detection_frame = self.draw_faces(detection_frame, self.faces_detected)

                # 添加信息覆盖到两个视图
                self.add_original_overlay(original_frame, fps)
                self.add_detection_overlay(detection_frame, fps)

                # 并排显示两个窗口
                cv2.imshow('Original Video', original_frame)
                cv2.imshow('Face Detection Result', detection_frame)

                # 更新统计
                last_display_time = current_time
                frame_count += 1
                self.stats['frames_displayed'] += 1

            # 计算FPS
            if current_time - last_fps_time >= 1.0:
                fps = frame_count
                frame_count = 0
                last_fps_time = current_time
                self.print_performance_stats(fps)

            # 处理输入
            key = cv2.waitKey(1) & 0xFF
            if key == ord('q'):
                break
            elif key == ord('s'):
                # 保存两个视图
                timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")
                original_filename = f"original_frame_{timestamp}.png"
                detection_filename = f"detection_frame_{timestamp}.png"
                cv2.imwrite(original_filename, original_frame)
                cv2.imwrite(detection_filename, detection_frame)
                print(f"Frames saved: {original_filename}, {detection_filename}")
            elif key == ord('f'):
                self.face_detection_enabled = not self.face_detection_enabled
                status = "enabled" if self.face_detection_enabled else "disabled"
                print(f"Face detection {status}")
            elif key == ord('d'):
                self.dump_detailed_stats()

        cv2.destroyAllWindows()
        print("Dual-view video display stopped")

    def add_original_overlay(self, frame, fps):
        """添加原始视频的信息覆盖"""
        avg_build_time = np.mean(self.stats['frame_build_time']) if self.stats['frame_build_time'] else 0

        cv2.putText(frame, "ORIGINAL VIDEO", (10, 30),
                    cv2.FONT_HERSHEY_SIMPLEX, 0.7, (0, 255, 0), 2)
        cv2.putText(frame, f"FPS: {fps}", (10, 60),
                    cv2.FONT_HERSHEY_SIMPLEX, 0.6, (0, 255, 0), 2)
        cv2.putText(frame, f"Packets: {self.stats['packets_received']}", (10, 90),
                    cv2.FONT_HERSHEY_SIMPLEX, 0.6, (0, 255, 0), 2)
        cv2.putText(frame, f"Frames: {self.stats['frames_completed']}", (10, 120),
                    cv2.FONT_HERSHEY_SIMPLEX, 0.6, (0, 255, 0), 2)
        cv2.putText(frame, f"Build Time: {avg_build_time * 1000:.1f}ms", (10, 150),
                    cv2.FONT_HERSHEY_SIMPLEX, 0.6, (0, 255, 0), 2)
        cv2.putText(frame, f"Dropped: {self.stats['dropped_frames']}", (10, 180),
                    cv2.FONT_HERSHEY_SIMPLEX, 0.6, (0, 255, 0), 2)

        # 性能警告
        if avg_build_time > self.max_frame_build_time:
            cv2.putText(frame, "PERFORMANCE WARNING", (10, 210),
                        cv2.FONT_HERSHEY_SIMPLEX, 0.6, (0, 0, 255), 2)

    def add_detection_overlay(self, frame, fps):
        """添加人脸检测结果的信息覆盖"""
        detection_status = "ON" if self.face_detection_enabled else "OFF"
        status_color = (0, 255, 0) if self.face_detection_enabled else (0, 0, 255)

        # 使用明确的长度检查
        faces_count = len(self.faces_detected) if self.faces_detected else 0

        cv2.putText(frame, "FACE DETECTION RESULT", (10, 30),
                    cv2.FONT_HERSHEY_SIMPLEX, 0.7, (0, 255, 0), 2)
        cv2.putText(frame, f"Detection: {detection_status}", (10, 60),
                    cv2.FONT_HERSHEY_SIMPLEX, 0.6, status_color, 2)
        cv2.putText(frame, f"Faces Detected: {faces_count}", (10, 90),
                    cv2.FONT_HERSHEY_SIMPLEX, 0.6, (0, 255, 0), 2)
        cv2.putText(frame, f"Total Faces: {self.stats['faces_detected']}", (10, 120),
                    cv2.FONT_HERSHEY_SIMPLEX, 0.6, (0, 255, 0), 2)
        cv2.putText(frame, f"Detection Interval: {self.detection_interval} frames", (10, 150),
                    cv2.FONT_HERSHEY_SIMPLEX, 0.6, (0, 255, 0), 2)

        # 添加检测质量指示器
        if faces_count > 0:
            cv2.putText(frame, "FACES DETECTED", (10, 180),
                        cv2.FONT_HERSHEY_SIMPLEX, 0.6, (0, 255, 0), 2)
        else:
            cv2.putText(frame, "NO FACES DETECTED", (10, 180),
                        cv2.FONT_HERSHEY_SIMPLEX, 0.6, (0, 0, 255), 2)

    def print_performance_stats(self, fps):
        """打印性能统计"""
        avg_build_time = np.mean(self.stats['frame_build_time']) if self.stats['frame_build_time'] else 0
        queue_size = self.packet_queue.qsize()

        # 使用明确的长度检查
        faces_count = len(self.faces_detected) if self.faces_detected else 0

        print(f"FPS: {fps}, Build: {avg_build_time * 1000:.1f}ms, "
              f"Queue: {queue_size}, Dropped: {self.stats['dropped_frames']}, "
              f"Faces: {faces_count}")

    def dump_detailed_stats(self):
        """转储详细统计信息"""
        elapsed_time = time.time() - self.stats['start_time']
        packet_rate = self.stats['packets_received'] / elapsed_time if elapsed_time > 0 else 0
        frame_rate = self.stats['frames_completed'] / elapsed_time if elapsed_time > 0 else 0
        efficiency = (self.stats['packets_processed'] / self.stats['packets_received']) * 100 if self.stats[
                                                                                                     'packets_received'] > 0 else 0

        print("\n" + "=" * 50)
        print("DETAILED STATISTICS")
        print("=" * 50)
        print(f"Running time: {elapsed_time:.2f} seconds")
        print(f"Packets received: {self.stats['packets_received']}")
        print(f"Packets processed: {self.stats['packets_processed']}")
        print(f"Processing efficiency: {efficiency:.2f}%")
        print(f"Frames completed: {self.stats['frames_completed']}")
        print(f"Frames displayed: {self.stats['frames_displayed']}")
        print(f"Faces detected: {self.stats['faces_detected']}")
        print(f"Packet errors: {self.stats['packet_errors']}")
        print(f"Frame timeouts: {self.stats['dropped_frames']}")
        print(f"Average packet rate: {packet_rate:.2f} packets/second")
        print(f"Average frame rate: {frame_rate:.2f} frames/second")
        print(f"Face detection: {'Enabled' if self.face_detection_enabled else 'Disabled'}")
        print("=" * 50 + "\n")

    def start(self):
        """启动双视图视频处理"""
        if not self.setup_socket():
            return False

        self.running = True

        # 启动接收线程（更高优先级）
        self.receive_thread = threading.Thread(target=self.packet_receiver)
        self.receive_thread.daemon = True
        self.receive_thread.start()

        # 启动处理线程
        self.process_thread = threading.Thread(target=self.packet_processor)
        self.process_thread.daemon = True
        self.process_thread.start()

        # 在主线程显示
        try:
            self.display_dual_view()
        except KeyboardInterrupt:
            print("Video display interrupted by user")
        except Exception as e:
            print(f"Unexpected error in display: {e}")
        finally:
            self.stop()

    def stop(self):
        """停止处理"""
        self.running = False
        time.sleep(0.1)

        if self.receive_thread:
            self.receive_thread.join(timeout=1.0)
        if self.process_thread:
            self.process_thread.join(timeout=1.0)

        if self.socket:
            self.socket.close()

        self.print_final_stats()

    def print_final_stats(self):
        """打印最终统计"""
        total_time = time.time() - self.stats['start_time']
        print(f"\nFinal Stats:")
        print(f"Total time: {total_time:.2f}s")
        print(f"Total packets: {self.stats['packets_received']}")
        print(f"Total frames: {self.stats['frames_completed']}")
        print(f"Total faces detected: {self.stats['faces_detected']}")
        print(f"Average FPS: {self.stats['frames_completed'] / total_time:.2f}")
        print(f"Dropped frames: {self.stats['dropped_frames']}")


def main():
    print("Dual-View UDP Video with Real-time Face Detection")
    print("=" * 50)
    print("This program displays two windows:")
    print("  1. Original video stream")
    print("  2. Face detection results")
    print()
    print("Controls:")
    print("  'q' - Quit program")
    print("  's' - Save current frames (both views)")
    print("  'f' - Toggle face detection on/off")
    print("  'd' - Display detailed statistics")
    print()

    host = '192.168.240.2'
    port = 2

    print("Configuration:")
    print(f"  Host: {host}")
    print(f"  Port: {port}")
    print(f"  Resolution: 640×480")
    print(f"  Target FPS: 30")
    print(f"  Frame buffer: 3 frames")
    print(f"  Face detection interval: 3 frames")
    print()

    processor = DualViewFaceDetectionUDPVideo(host, port)

    try:
        processor.start()
    except Exception as e:
        print(f"Error: {e}")
    finally:
        processor.stop()


if __name__ == "__main__":
    main()