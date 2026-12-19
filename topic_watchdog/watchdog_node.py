import rclpy
from rclpy.node import Node
from std_msgs.msg import String

thresh_delay = 2.0
thresh_lost = 5.0

class TopicWatchdog(Node)
    def __init__(self):
        super().__init__("watchdog_node")
        
        self.last_msg_time = None
        self.state = "WATING"
        self.sub = self.subscription(String, chatter, cb, 10)

    def cb(self, msg):
        self.last_msg_time = self.get_clock().now()
        if self.state != 'OK':
            self.state = 'OK'
            self.get_logger().info('OK: chatter から受信中')
