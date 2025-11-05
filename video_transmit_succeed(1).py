import sys
import socket
import numpy as np
import cv2
import threading
import time
import queue
import binascii
from collections import deque
from datetime import datetime
from PyQt5.QtWidgets import (QApplication, QMainWindow, QWidget, QVBoxLayout, QHBoxLayout,
                             QLabel, QPushButton, QTextEdit, QGroupBox, QLineEdit,
                             QMessageBox, QSizePolicy, QTabWidget)
from PyQt5.QtCore import Qt, QTimer, pyqtSignal, QThread
from PyQt5.QtGui import QImage, QPixmap, QFont
from PyQt5.QtGui import QFontDatabase


class VideoThread(QThread):
    """高性能视频处理线程"""
    update_frame_signal = pyqtSignal(np.ndarray, np.ndarray)  # 原始帧，检测帧
    update_stats_signal = pyqtSignal(dict)  # 统计信息
    log_message_signal = pyqtSignal(str)  # 日志消息
    send_face_count_signal = pyqtSignal(int)  # 发送人脸数量信号
    update_sd_frame_signal = pyqtSignal(np.ndarray)  # SD卡图像帧信号

    def __init__(self):
        super().__init__()
        self.host = '192.168.240.2'
        self.port = 2
        self.width = 640
        self.height = 480
        self.running = False

        # 网络设置
        self.socket = None
        self.packet_queue = queue.Queue(maxsize=500)
        self.packets_per_frame = 480

        # 帧头定义
        self.frame_header = b'\xf0\x5a\xa5\x0f'  # 4字节帧头
        self.sd_frame_header = b'\xef\x7e\xef\x9e'  # SD卡帧头

        # 人脸检测
        self.face_cascade = None
        try:
            self.face_cascade = cv2.CascadeClassifier("haarcascade_frontalface_default.xml")
            if self.face_cascade.empty():
                self.face_cascade = None
                self.log_message_signal.emit("警告: 无法加载人脸检测模型")
            else:
                self.log_message_signal.emit("人脸检测模型加载成功")
        except Exception as e:
            self.face_cascade = None
            self.log_message_signal.emit(f"加载人脸检测模型出错: {e}")

        self.face_detection_enabled = True

        # 人脸检测状态寄存器
        self.current_faces_count = 0
        self.new_faces_count = 0
        self.current_faces_positions = []
        self.new_faces_positions = []
        self.detection_ready = False
        self.detection_frame_count = 0
        self.detection_interval = 10

        # 数字驱动代码映射
        self.digit_codes = {
            0: "C0",
            1: "F9",
            2: "A4",
            3: "B0",
            4: "99",
            5: "92",
            6: "82",
            7: "F8",
            8: "80",
            9: "90"
        }

        # 统计信息
        self.stats = {
            'packets_received': 0,
            'frames_completed': 0,
            'current_faces': 0,
            'packet_errors': 0,
            'frame_sync_errors': 0,
            'start_time': time.time(),
            'fps': 0,
            'sd_frames_completed': 0,  # SD卡帧完成数
            'sd_packets_received': 0,  # SD卡数据包接收数
            'sd_sync_errors': 0  # SD卡同步错误
        }

        # 性能优化 - 预分配内存
        self.frame_buffer = np.zeros((self.height, self.width, 3), dtype=np.uint8)
        self.detection_frame = np.zeros((self.height, self.width, 3), dtype=np.uint8)
        self.sd_frame_buffer = np.zeros((self.height, self.width, 3), dtype=np.uint8)  # SD卡帧缓冲区

        # 帧计时
        self.last_frame_time = time.time()
        self.frame_count = 0

        # 上一次发送的人脸数
        self.last_sent_face_count = -1

        # 帧同步状态
        self.frame_sync = False
        self.frame_start_time = None

        # SD卡帧同步状态
        self.sd_frame_sync = False
        self.sd_packets_in_frame = 0
        self.sd_current_row = 0
        self.sd_frame_start_time = None

    def setup_socket(self):
        """设置socket"""
        try:
            self.socket = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
            buffer_size = 256 * 1024
            self.socket.setsockopt(socket.SOL_SOCKET, socket.SO_RCVBUF, buffer_size)
            self.socket.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
            self.socket.settimeout(0.01)
            self.socket.bind((self.host, self.port))

            actual_buffer = self.socket.getsockopt(socket.SOL_SOCKET, socket.SO_RCVBUF)
            self.log_message_signal.emit(f"Socket缓冲区: {actual_buffer} 字节")
            return True
        except Exception as e:
            self.log_message_signal.emit(f"Socket设置错误: {e}")
            return False

    def rgb565_to_rgb888(self, rgb565_data):
        """RGB565到RGB888转换"""
        if len(rgb565_data) != 1280:
            return None

        try:
            data = np.frombuffer(rgb565_data, dtype=np.uint8)
            pixels = data.reshape(-1, 2)

            r = (pixels[:, 1] & 0x1F) << 3
            g = ((pixels[:, 0] & 0x07) << 5) | ((pixels[:, 1] & 0xE0) >> 3)
            b = (pixels[:, 0] & 0xF8)

            rgb_array = np.stack([r, g, b], axis=1)
            return rgb_array
        except Exception as e:
            return None

    def packet_receiver(self):
        """数据包接收"""
        while self.running:
            try:
                data, addr = self.socket.recvfrom(2048)
                if len(data) == 1280:
                    try:
                        self.packet_queue.put(data, block=False, timeout=0.001)
                        self.stats['packets_received'] += 1
                    except:
                        self.stats['packet_errors'] += 1
            except socket.timeout:
                continue
            except Exception as e:
                if self.running:
                    continue
                else:
                    break

    def detect_faces(self, frame):
        """简化的人脸检测"""
        if not self.face_detection_enabled or self.face_cascade is None:
            return []

        try:
            gray = cv2.cvtColor(frame, cv2.COLOR_BGR2GRAY)
            faces = self.face_cascade.detectMultiScale(
                gray,
                scaleFactor=1.1,
                minNeighbors=5,
                minSize=(30, 30)
            )

            if len(faces) == 0:
                return []
            else:
                return [tuple(face) for face in faces]
        except Exception as e:
            return []

    def draw_faces(self, frame, faces):
        """绘制人脸框"""
        if not faces or len(faces) == 0:
            return frame

        for face in faces:
            if len(face) == 4:
                x, y, w, h = face
                cv2.rectangle(frame, (x, y), (x + w, y + h), (0, 255, 0), 2)
                cv2.putText(frame, 'Face', (x, y - 10),
                            cv2.FONT_HERSHEY_SIMPLEX, 0.5, (0, 255, 0), 1)

        return frame

    def get_digit_code(self, count):
        """获取数字对应的驱动代码"""
        if count < 0 or count > 9:
            return "00"
        return self.digit_codes[count]

    def check_frame_header(self, data):
        """检查数据包是否包含帧头"""
        return data[:4] == self.frame_header

    def check_sd_frame_header(self, data):
        """检查数据包是否包含SD卡帧头"""
        return data[:4] == self.sd_frame_header

    def process_frame_packet(self, data, row_index):
        """处理帧数据包，处理帧头"""
        if row_index == 0 and self.check_frame_header(data):
            image_data = data[4:]
            if len(image_data) == 1276:
                image_data = image_data + b'\x00\x00\x00\x00'
            return image_data
        else:
            return data

    def process_sd_frame_packet(self, data, row_index):
        """处理SD卡帧数据包，处理帧头"""
        if row_index == 0 and self.check_sd_frame_header(data):
            image_data = data[4:]
            if len(image_data) == 1276:
                image_data = image_data + b'\x00\x00\x00\x00'
            return image_data
        else:
            return data

    def process_sd_frame(self):
        """处理SD卡帧数据"""
        if not self.sd_frame_sync:
            return

        # 处理SD卡帧
        current_time = time.time()

        # 复制帧用于显示
        sd_display_frame = self.sd_frame_buffer.copy()

        # 发射信号更新界面
        self.update_sd_frame_signal.emit(sd_display_frame)

        # 更新统计信息
        self.stats['sd_frames_completed'] += 1

        self.log_message_signal.emit(f"SD卡图像帧完成: {self.stats['sd_frames_completed']}")

    def run(self):
        """主线程循环"""
        if not self.setup_socket():
            return

        self.running = True

        # 启动接收线程
        receiver_thread = threading.Thread(target=self.packet_receiver)
        receiver_thread.daemon = True
        receiver_thread.start()

        packets_in_frame = 0
        current_row = 0
        self.frame_sync = False
        self.frame_start_time = time.time()

        while self.running:
            try:
                # 处理数据包
                data = self.packet_queue.get(timeout=0.01)

                # 首先检查是否是SD卡帧头
                if not self.sd_frame_sync and self.check_sd_frame_header(data):
                    self.sd_frame_sync = True
                    self.sd_packets_in_frame = 0
                    self.sd_current_row = 0
                    self.sd_frame_start_time = time.time()
                    self.log_message_signal.emit("检测到SD卡帧头，开始接收SD卡图像")
                    continue

                # 如果是SD卡帧同步状态
                if self.sd_frame_sync:
                    # 处理SD卡数据包
                    processed_data = self.process_sd_frame_packet(data, self.sd_packets_in_frame)

                    # 转换颜色并写入SD卡帧缓冲区
                    rgb_array = self.rgb565_to_rgb888(processed_data)
                    if rgb_array is not None and self.sd_current_row < self.height:
                        self.sd_frame_buffer[self.sd_current_row] = rgb_array
                        self.sd_packets_in_frame += 1
                        self.sd_current_row += 1
                        self.stats['sd_packets_received'] += 1

                    # 检查SD卡帧是否完成
                    if self.sd_packets_in_frame >= self.packets_per_frame:
                        self.process_sd_frame()
                        self.sd_frame_sync = False
                        self.sd_packets_in_frame = 0
                        self.sd_current_row = 0

                    # 检查SD卡帧超时
                    elif time.time() - self.sd_frame_start_time > 0.5:
                        self.log_message_signal.emit("SD卡帧接收超时，重置状态")
                        self.sd_frame_sync = False
                        self.sd_packets_in_frame = 0
                        self.sd_current_row = 0
                        self.stats['sd_sync_errors'] += 1

                    continue

                # 以下是原有的摄像头帧处理逻辑
                if packets_in_frame == 0:
                    if self.check_frame_header(data):
                        self.frame_sync = True
                        self.frame_start_time = time.time()
                    else:
                        packets_in_frame = 0
                        current_row = 0
                        self.stats['frame_sync_errors'] += 1
                        continue

                # 处理帧数据包
                processed_data = self.process_frame_packet(data, packets_in_frame)

                # 转换颜色并写入帧缓冲区
                rgb_array = self.rgb565_to_rgb888(processed_data)
                if rgb_array is not None and current_row < self.height:
                    self.frame_buffer[current_row] = rgb_array
                    packets_in_frame += 1
                    current_row += 1

                # 检查帧是否完成
                if packets_in_frame >= self.packets_per_frame:
                    current_time = time.time()

                    # 计算FPS
                    self.frame_count += 1
                    if current_time - self.last_frame_time >= 1.0:
                        self.stats['fps'] = self.frame_count
                        self.frame_count = 0
                        self.last_frame_time = current_time

                    # 复制帧用于检测
                    self.detection_frame = self.frame_buffer.copy()

                    # 人脸检测
                    self.detection_frame_count += 1

                    if self.detection_frame_count >= self.detection_interval:
                        faces_detected = self.detect_faces(self.detection_frame)
                        self.new_faces_count = len(faces_detected)
                        self.new_faces_positions = faces_detected
                        self.detection_ready = True
                        self.detection_frame_count = 0

                    if self.detection_ready:
                        if self.new_faces_count != self.last_sent_face_count:
                            self.send_face_count_signal.emit(self.new_faces_count)
                            self.last_sent_face_count = self.new_faces_count

                        self.current_faces_count = self.new_faces_count
                        self.current_faces_positions = self.new_faces_positions
                        self.detection_ready = False

                    # 绘制人脸框
                    self.detection_frame = self.draw_faces(self.detection_frame, self.current_faces_positions)

                    # 更新统计信息
                    self.stats['current_faces'] = self.current_faces_count

                    # 发射信号更新界面
                    self.update_frame_signal.emit(self.frame_buffer, self.detection_frame)
                    self.update_stats_signal.emit(self.stats.copy())

                    # 重置帧状态
                    self.stats['frames_completed'] += 1
                    packets_in_frame = 0
                    current_row = 0
                    self.frame_sync = False

            except queue.Empty:
                # 检查帧超时
                if packets_in_frame > 0 and time.time() - self.frame_start_time > 0.5:
                    packets_in_frame = 0
                    current_row = 0
                    self.frame_sync = False
                    self.stats['frame_sync_errors'] += 1
                continue
            except Exception as e:
                self.log_message_signal.emit(f"处理数据包时出错: {e}")
                continue

        # 清理
        if self.socket:
            self.socket.close()


class UDPClient:
    """UDP客户端用于发送数据"""

    def __init__(self):
        self.socket = None
        self.target_host = "192.168.240.1"
        self.target_port = 3
        self.connected = False

    def connect(self):
        """连接到目标主机"""
        try:
            self.socket = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
            self.connected = True
            return True
        except Exception as e:
            return False

    def send_hex_data(self, hex_string):
        """发送十六进制数据"""
        if not self.connected or self.socket is None:
            return False

        try:
            hex_string = hex_string.replace(" ", "").replace("\n", "")

            if not all(c in "0123456789ABCDEFabcdef" for c in hex_string):
                return False

            if len(hex_string) % 2 != 0:
                return False

            data = binascii.unhexlify(hex_string)
            self.socket.sendto(data, (self.target_host, self.target_port))
            return True
        except Exception as e:
            return False

    def send_bytes(self, data_bytes):
        """直接发送字节数据"""
        if not self.connected or self.socket is None:
            return False

        try:
            self.socket.sendto(data_bytes, (self.target_host, self.target_port))
            return True
        except Exception as e:
            return False

    def disconnect(self):
        """断开连接"""
        if self.socket:
            self.socket.close()
        self.connected = False


class MainWindow(QMainWindow):
    """主窗口"""

    def __init__(self):
        super().__init__()
        self.video_thread = None
        self.udp_client = UDPClient()
        self.init_ui()

        # 自动连接UDP客户端
        if self.udp_client.connect():
            self.log_message("UDP客户端已连接")
        else:
            self.log_message("UDP客户端连接失败")

    def init_ui(self):
        """初始化UI"""
        self.setWindowTitle("UDP视频传输系统 - 摄像头 & SD卡图像")
        self.setGeometry(50, 50, 1800, 1000)

        # 设置样式表确保中文显示正常
        self.setStyleSheet("""
            QMainWindow, QWidget {
                font-family: "Microsoft YaHei", "SimHei", "SimSun";
            }
            QPushButton {
                font-family: "Microsoft YaHei", "SimHei", "SimSun";
                font-size: 10pt;
                min-height: 35px;
                min-width: 100px;
            }
            QLabel {
                font-family: "Microsoft YaHei", "SimHei", "SimSun";
                font-size: 9pt;
            }
            QGroupBox {
                font-family: "Microsoft YaHei", "SimHei", "SimSun";
                font-size: 10pt;
                font-weight: bold;
            }
            QTextEdit, QLineEdit {
                font-family: "Microsoft YaHei", "SimHei", "SimSun";
                font-size: 9pt;
            }
        """)

        # 中央窗口
        central_widget = QWidget()
        self.setCentralWidget(central_widget)

        # 主布局
        main_layout = QHBoxLayout(central_widget)
        main_layout.setSpacing(10)

        # 左侧：视频显示和控制区域
        left_widget = QWidget()
        left_widget.setSizePolicy(QSizePolicy.Expanding, QSizePolicy.Expanding)
        left_layout = QVBoxLayout(left_widget)
        left_layout.setSpacing(10)

        # 使用TabWidget来组织不同的视频显示
        self.tab_widget = QTabWidget()

        # 摄像头视频标签页
        camera_tab = QWidget()
        camera_layout = QVBoxLayout(camera_tab)

        # 摄像头视频显示区域
        camera_video_group = QGroupBox("摄像头视频")
        camera_video_layout = QHBoxLayout(camera_video_group)

        # 原始视频
        original_group = QGroupBox("原始视频")
        original_layout = QVBoxLayout(original_group)
        self.original_label = QLabel()
        self.original_label.setAlignment(Qt.AlignCenter)
        self.original_label.setMinimumSize(640, 480)
        self.original_label.setSizePolicy(QSizePolicy.Ignored, QSizePolicy.Ignored)
        self.original_label.setScaledContents(False)
        self.original_label.setStyleSheet("border: 1px solid gray; background-color: black;")
        self.original_label.setText("等待视频流...")
        original_layout.addWidget(self.original_label)

        # 识别视频
        detection_group = QGroupBox("人脸检测")
        detection_layout = QVBoxLayout(detection_group)
        self.detection_label = QLabel()
        self.detection_label.setAlignment(Qt.AlignCenter)
        self.detection_label.setMinimumSize(640, 480)
        self.detection_label.setSizePolicy(QSizePolicy.Ignored, QSizePolicy.Ignored)
        self.detection_label.setScaledContents(False)
        self.detection_label.setStyleSheet("border: 1px solid gray; background-color: black;")
        self.detection_label.setText("等待视频流...")
        detection_layout.addWidget(self.detection_label)

        camera_video_layout.addWidget(original_group)
        camera_video_layout.addWidget(detection_group)

        camera_layout.addWidget(camera_video_group)

        # SD卡图像标签页
        sd_tab = QWidget()
        sd_layout = QVBoxLayout(sd_tab)

        # SD卡图像显示区域
        sd_video_group = QGroupBox("SD卡图像")
        sd_video_layout = QVBoxLayout(sd_video_group)
        self.sd_label = QLabel()
        self.sd_label.setAlignment(Qt.AlignCenter)
        self.sd_label.setMinimumSize(640, 480)
        self.sd_label.setSizePolicy(QSizePolicy.Expanding, QSizePolicy.Expanding)
        self.sd_label.setScaledContents(False)
        self.sd_label.setStyleSheet("border: 1px solid gray; background-color: black;")
        self.sd_label.setText("等待SD卡图像...")
        sd_video_layout.addWidget(self.sd_label)

        sd_layout.addWidget(sd_video_group)

        # 添加标签页
        self.tab_widget.addTab(camera_tab, "摄像头视频")
        self.tab_widget.addTab(sd_tab, "SD卡图像")

        left_layout.addWidget(self.tab_widget)

        # 控制按钮区域
        control_group = QGroupBox("控制面板")
        control_group.setMinimumHeight(90)  # 设置最小高度确保文字显示完整
        control_group.setSizePolicy(QSizePolicy.Expanding, QSizePolicy.Minimum)
        control_layout = QHBoxLayout(control_group)
        control_layout.setContentsMargins(10, 15, 10, 15)  # 增加内边距

        self.start_button = QPushButton("开始接收")
        self.stop_button = QPushButton("停止接收")
        self.stop_button.setEnabled(False)

        # 设置按钮字体
        button_font = QFont()
        button_font.setFamily("Microsoft YaHei")
        button_font.setPointSize(10)
        self.start_button.setFont(button_font)
        self.stop_button.setFont(button_font)

        # 设置按钮尺寸
        self.start_button.setMinimumHeight(35)
        self.stop_button.setMinimumHeight(35)
        self.start_button.setMinimumWidth(100)
        self.stop_button.setMinimumWidth(100)

        self.start_button.clicked.connect(self.start_video)
        self.stop_button.clicked.connect(self.stop_video)

        control_layout.addWidget(self.start_button)
        control_layout.addWidget(self.stop_button)
        control_layout.addStretch()

        # 统计信息
        stats_group = QGroupBox("统计信息")
        stats_group.setMinimumHeight(90)  # 设置最小高度
        stats_group.setSizePolicy(QSizePolicy.Expanding, QSizePolicy.Minimum)
        stats_layout = QHBoxLayout(stats_group)
        stats_layout.setContentsMargins(10, 15, 10, 15)  # 增加内边距

        self.packets_label = QLabel("数据包: 0")
        self.frames_label = QLabel("帧数: 0")
        self.faces_label = QLabel("当前人脸: 0")
        self.fps_label = QLabel("FPS: 0")
        self.sd_frames_label = QLabel("SD卡帧: 0")
        self.sync_label = QLabel("同步: 正常")

        # 设置统计标签字体
        stats_font = QFont()
        stats_font.setFamily("Microsoft YaHei")
        stats_font.setPointSize(9)
        self.packets_label.setFont(stats_font)
        self.frames_label.setFont(stats_font)
        self.faces_label.setFont(stats_font)
        self.fps_label.setFont(stats_font)
        self.sd_frames_label.setFont(stats_font)
        self.sync_label.setFont(stats_font)

        # 设置标签最小宽度确保文字显示完整
        for label in [self.packets_label, self.frames_label, self.faces_label,
                      self.fps_label, self.sd_frames_label, self.sync_label]:
            label.setMinimumWidth(90)
            label.setAlignment(Qt.AlignCenter)

        stats_layout.addWidget(self.packets_label)
        stats_layout.addWidget(self.frames_label)
        stats_layout.addWidget(self.faces_label)
        stats_layout.addWidget(self.fps_label)
        stats_layout.addWidget(self.sd_frames_label)
        stats_layout.addWidget(self.sync_label)
        stats_layout.addStretch()

        # 添加到左侧布局
        left_layout.addWidget(control_group)
        left_layout.addWidget(stats_group)

        # 右侧：发送和日志区域
        right_widget = QWidget()
        right_widget.setMaximumWidth(400)
        right_widget.setSizePolicy(QSizePolicy.Fixed, QSizePolicy.Expanding)
        right_layout = QVBoxLayout(right_widget)
        right_layout.setSpacing(10)

        # 发送设置
        send_group = QGroupBox("UDP数据发送")
        send_group.setMaximumHeight(300)
        send_layout = QVBoxLayout(send_group)

        send_data_layout = QVBoxLayout()

        self.hex_input = QTextEdit()
        self.hex_input.setMaximumHeight(120)
        self.hex_input.setPlaceholderText("输入十六进制数据 (例如: 01 02 AB CD)")

        self.send_button = QPushButton("发送数据")
        self.send_button.clicked.connect(self.send_hex_message)

        send_data_layout.addWidget(QLabel("十六进制数据:"))
        send_data_layout.addWidget(self.hex_input)
        send_data_layout.addWidget(self.send_button)

        send_layout.addLayout(send_data_layout)

        # 日志区域
        log_group = QGroupBox("系统日志")
        log_group.setSizePolicy(QSizePolicy.Expanding, QSizePolicy.Expanding)
        log_layout = QVBoxLayout(log_group)

        self.log_text = QTextEdit()
        self.log_text.setReadOnly(True)

        log_layout.addWidget(self.log_text)

        # 添加到右侧布局
        right_layout.addWidget(send_group)
        right_layout.addWidget(log_group)

        # 添加到主布局
        main_layout.addWidget(left_widget, 5)
        main_layout.addWidget(right_widget, 1)

    def start_video(self):
        """开始视频接收"""
        try:
            self.video_thread = VideoThread()
            self.video_thread.update_frame_signal.connect(self.update_video_frames)
            self.video_thread.update_stats_signal.connect(self.update_stats)
            self.video_thread.log_message_signal.connect(self.log_message)
            self.video_thread.send_face_count_signal.connect(self.send_face_count)
            self.video_thread.update_sd_frame_signal.connect(self.update_sd_frame)

            self.video_thread.start()

            self.start_button.setEnabled(False)
            self.stop_button.setEnabled(True)

            self.log_message("开始接收视频...")
        except Exception as e:
            self.log_message(f"启动视频接收失败: {e}")
            QMessageBox.critical(self, "错误", f"无法启动视频接收: {e}")

    def stop_video(self):
        """停止视频接收"""
        if self.video_thread:
            self.video_thread.running = False
            if not self.video_thread.wait(2000):
                self.video_thread.terminate()
                self.video_thread.wait()

        self.start_button.setEnabled(True)
        self.stop_button.setEnabled(False)

        self.log_message("停止接收视频")

    def send_hex_message(self):
        """发送十六进制消息"""
        hex_string = self.hex_input.toPlainText().strip()
        if not hex_string:
            QMessageBox.warning(self, "警告", "请输入十六进制数据")
            return

        if not self.udp_client.connected:
            QMessageBox.warning(self, "警告", "UDP客户端未连接")
            return

        if self.udp_client.send_hex_data(hex_string):
            self.log_message(f"已发送Hex数据: {hex_string}")
            self.hex_input.clear()
        else:
            self.log_message("发送失败 - 请检查Hex格式")

    def send_face_count(self, face_count):
        """根据人脸数量发送驱动指令"""
        if not self.udp_client.connected:
            return

        digit_code = self.video_thread.get_digit_code(face_count)
        hex_string = f"00 00 {digit_code}"

        if self.udp_client.send_hex_data(hex_string):
            self.log_message(f"检测到 {face_count} 个人脸，已发送指令: {hex_string}")
        else:
            self.log_message(f"发送人脸计数指令失败: {hex_string}")

    def update_video_frames(self, original_frame, detection_frame):
        """更新视频帧"""
        try:
            # 原始帧
            original_rgb = cv2.cvtColor(original_frame, cv2.COLOR_BGR2RGB)
            height, width, channel = original_rgb.shape
            bytes_per_line = 3 * width
            original_qimage = QImage(original_rgb.data, width, height, bytes_per_line, QImage.Format_RGB888)
            original_pixmap = QPixmap.fromImage(original_qimage)

            label_size = self.original_label.size()
            scaled_pixmap = original_pixmap.scaled(
                label_size,
                Qt.KeepAspectRatio,
                Qt.SmoothTransformation
            )
            self.original_label.setPixmap(scaled_pixmap)

            # 检测帧
            detection_rgb = cv2.cvtColor(detection_frame, cv2.COLOR_BGR2RGB)
            height, width, channel = detection_rgb.shape
            bytes_per_line = 3 * width
            detection_qimage = QImage(detection_rgb.data, width, height, bytes_per_line, QImage.Format_RGB888)
            detection_pixmap = QPixmap.fromImage(detection_qimage)

            label_size = self.detection_label.size()
            scaled_pixmap = detection_pixmap.scaled(
                label_size,
                Qt.KeepAspectRatio,
                Qt.SmoothTransformation
            )
            self.detection_label.setPixmap(scaled_pixmap)
        except Exception as e:
            self.log_message(f"更新视频帧出错: {e}")

    def update_sd_frame(self, sd_frame):
        """更新SD卡图像帧"""
        try:
            # SD卡图像帧
            sd_rgb = cv2.cvtColor(sd_frame, cv2.COLOR_BGR2RGB)
            height, width, channel = sd_rgb.shape
            bytes_per_line = 3 * width
            sd_qimage = QImage(sd_rgb.data, width, height, bytes_per_line, QImage.Format_RGB888)
            sd_pixmap = QPixmap.fromImage(sd_qimage)

            label_size = self.sd_label.size()
            scaled_pixmap = sd_pixmap.scaled(
                label_size,
                Qt.KeepAspectRatio,
                Qt.SmoothTransformation
            )
            self.sd_label.setPixmap(scaled_pixmap)
        except Exception as e:
            self.log_message(f"更新SD卡图像帧出错: {e}")

    def update_stats(self, stats):
        """更新统计信息"""
        self.packets_label.setText(f"数据包: {stats['packets_received']}")
        self.frames_label.setText(f"帧数: {stats['frames_completed']}")
        self.faces_label.setText(f"当前人脸: {stats['current_faces']}")
        self.fps_label.setText(f"FPS: {stats['fps']}")
        self.sd_frames_label.setText(f"SD卡帧: {stats['sd_frames_completed']}")

        if stats.get('frame_sync_errors', 0) > 0 or stats.get('sd_sync_errors', 0) > 0:
            error_count = stats.get('frame_sync_errors', 0) + stats.get('sd_sync_errors', 0)
            self.sync_label.setText(f"同步: {error_count}错误")
            self.sync_label.setStyleSheet("color: red;")
        else:
            self.sync_label.setText("同步: 正常")
            self.sync_label.setStyleSheet("color: green;")

    def log_message(self, message):
        """记录日志消息"""
        timestamp = datetime.now().strftime("%H:%M:%S")
        self.log_text.append(f"[{timestamp}] {message}")
        scrollbar = self.log_text.verticalScrollBar()
        scrollbar.setValue(scrollbar.maximum())

    def closeEvent(self, event):
        """关闭事件"""
        self.stop_video()
        self.udp_client.disconnect()
        event.accept()


def main():
    # 在高DPI屏幕上启用缩放
    if hasattr(Qt, 'AA_EnableHighDpiScaling'):
        QApplication.setAttribute(Qt.AA_EnableHighDpiScaling, True)
    if hasattr(Qt, 'AA_UseHighDpiPixmaps'):
        QApplication.setAttribute(Qt.AA_UseHighDpiPixmaps, True)

    def exception_handler(exctype, value, traceback):
        print(f"未处理的异常: {exctype.__name__}: {value}")
        sys.__excepthook__(exctype, value, traceback)

    sys.excepthook = exception_handler

    app = QApplication(sys.argv)
    app.setStyle('Fusion')

    # 设置全局字体 - 解决中文显示问题
    font = QFont()
    # 优先使用微软雅黑，如果不可用则使用其他中文字体
    font_families = ["Microsoft YaHei", "SimHei", "SimSun", "KaiTi", "FangSong"]
    available_fonts = QFontDatabase().families()
    for font_family in font_families:
        if font_family in available_fonts:
            font.setFamily(font_family)
            print(f"使用字体: {font_family}")
            break
    font.setPointSize(10)
    app.setFont(font)

    window = MainWindow()
    window.show()

    try:
        sys.exit(app.exec_())
    except Exception as e:
        print(f"应用程序错误: {e}")


if __name__ == "__main__":
    main()