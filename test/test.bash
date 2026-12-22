#!/bin/bash
#SPDX-FileCopyrightText: 2026 Haruto Handa
#SPDX-License-Identifier: BSD-3-Clause

ng(){
	echo ${1}行目のテスト失敗
	res=1
}

res=0

dir=~
[ "$1" != "" ] && dir="$1"
cd $dir/topic_watchdog_ws
source /opt/ros/jazzy/setup.bash
colcon build
source install/setup.bash

timeout 15 ros2 run topic_watchdog watchdog_node > /tmp/topic_watchdog.log 2>&1 &
PID=$!

sleep 2
ros2 topic pub --once /chatter std_msgs/msg/String "{data: 'test'}"
sleep 10

cat /tmp/topic_watchdog.log
grep -q 'WAITING: chatter' 	/tmp/topic_watchdog.log || ng "$LINENO"
grep -q 'OK' 				/tmp/topic_watchdog.log || ng "$LINENO"
grep -q 'DELAY' 			/tmp/topic_watchdog.log || ng "$LINENO"
grep -q 'LOST' 				/tmp/topic_watchdog.log || ng "$LINENO"

kill $PID 2>/dev/null
wait $PID 2>/dev/null
rm -f /tmp/topic_watchdog.log

timeout 15 ros2 run topic_watchdog watchdog_node --ros-args -p topic_name:=my_topic > /tmp/topic_watchdog.log 2>&1 &
PID=$!

sleep 2
ros2 topic pub --once /my_topic std_msgs/msg/String "{data: 'test'}"
sleep 10

cat /tmp/topic_watchdog.log
grep -q 'WAITING: my_topic' /tmp/topic_watchdog.log || ng "$LINENO"
grep -q 'OK'				/tmp/topic_watchdog.log || ng "$LINENO"
grep -q 'DELAY'				/tmp/topic_watchdog.log || ng "$LINENO"
grep -q 'LOST'				/tmp/topic_watchdog.log || ng "$LINENO" 

[ "${res}" = 0 ] && echo 'OK'
exit $res
