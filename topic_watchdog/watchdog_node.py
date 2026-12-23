import rclpy
from rclpy.node import Node
from std_msgs.msg import String

class TopicWatchdog(Node):
    def __init__(self):
        super().__init__("watchdog_node")
        
        #パラメータの設定
        self.declare_parameter("topic_name", "chatter")
        self.topic_name = self.get_parameter("topic_name").value
        
        self.thresh_delay = 2.0
        self.thresh_lost = 5.0
        self.check_period = 0.1

        self.last_msg_time = None
        self.state = "WAITING"
        self.get_logger().info(f"{self.state}: {self.topic_name} の受信を待機中")
        self.sub = self.create_subscription(String, self.topic_name, self.cb, 10)
        self.create_timer(self.check_period, self.check_timeout)
    
    #コールバック関数の定義
    def cb(self, msg):
        self.last_msg_time = self.get_clock().now()
        if self.state != "OK":
            self.state = "OK"
            self.get_logger().info(f"OK: {self.topic_name} から受信中")
    
    #通信状況確認
    def check_timeout(self):
        if self.last_msg_time is None:
            return
        
        elapsed = (self.get_clock().now() - self.last_msg_time).nanoseconds / 1e9
        
        if elapsed >= self.thresh_lost:
            new_state = "LOST"
        elif elapsed >= self.thresh_delay:
            new_state = "DELAY"
        else:
            new_state = "OK"
        
        if new_state != self.state:
            self.state = new_state
            self.get_logger().warn(f"{new_state}: 経過時間 {elapsed:.1f}秒")

def main(args=None):
    rclpy.init()
    node = TopicWatchdog()
    rclpy.spin(node)
    
    node.destroy_node()
    rclpy.shutdown()
    
if __name__ == "__main__":
    main()
