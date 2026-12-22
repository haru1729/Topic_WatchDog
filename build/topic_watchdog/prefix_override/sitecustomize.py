import sys
if sys.prefix == '/usr':
    sys.real_prefix = sys.prefix
    sys.prefix = sys.exec_prefix = '/home/haruto/topic_watchdog_ws/src/topic_watchdog/install/topic_watchdog'
