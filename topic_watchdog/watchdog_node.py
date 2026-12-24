# SPDX-FileCopyrightText: 2026 Haruto Handa
# SPDX-License-Identifier: BSD-3-Clause

import rclpy
from rclpy.node import Node
from std_msgs.msg import String

class TopicWatchdog(Node):
    def __init__(self):
        super().__init__("watchdog_node")
        
        #パラメータの設定
        self.declare_parameter("topic_name", "chatter")
        self.declare_parameter("delay_thr", 1.0)
        self.declare_parameter("lost_thr", 3.0)
        self.declare_parameter("check_period", 0.1)
        
        #パラメータの取得
        self.topic_name = self.get_parameter("topic_name").value
        self.delay_thr = self.get_parameter("delay_thr").value
        self.lost_thr = self.get_parameter("lost_thr").value
        self.check_period = self.get_parameter("check_period").value

        self.last_msg_time = None
        self.state = "WAITING"
        self.get_logger().info(f"{self.state}: waiting for {self.topic_name}")
        self.sub = self.create_subscription(String, self.topic_name, self.cb, 10)
        self.create_timer(self.check_period, self.check_timeout)
    
    #コールバック関数の定義
    def cb(self, msg):
        now = self.get_clock().now()
        if self.last_msg_time is not None:
            elapsed = (now - self.last_msg_time).nanoseconds / 1e9
        if self.state == "WAITING":
            self.get_logger().info(f"OK: Receiving {self.topic_name} ")
        elif self.state == "LOST":
            self.get_logger().info(f"Reconnected to {self.topic_name}(elapsed {elapsed:.2f}[s])")
        self.last_msg_time = self.get_clock().now()
        self.state = "OK"
    
    #通信状況確認
    def check_timeout(self):
        if self.last_msg_time is None:
            return
        
        elapsed = (self.get_clock().now() - self.last_msg_time).nanoseconds / 1e9
        
        if elapsed >= self.lost_thr:
            new_state = "LOST"
        elif elapsed >= self.delay_thr:
            new_state = "DELAY"
        else:
            new_state = "OK"
        
        if new_state != self.state:
            self.state = new_state
            self.get_logger().warn(f"{new_state}: elapsed {elapsed:.2f}[s]")

def main(args=None):
    rclpy.init()
    node = TopicWatchdog()
    rclpy.spin(node)
    
    node.destroy_node()
    rclpy.shutdown()
    
if __name__ == "__main__":
    main()
