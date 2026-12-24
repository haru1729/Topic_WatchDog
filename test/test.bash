#!/bin/bash
# SPDX-FileCopyrightText: 2026 Haruto Handa
# SPDX-License-Identifier: BSD-3-Clause

res=0
pass_count=0
fail_count=0
LOG="/tmp/topic_watchdog.log"

ok() {
    pass_count=$((pass_count + 1))
}

ng() {
    echo "FAIL [line ${1}]: ${2}"
    res=1
    fail_count=$((fail_count + 1))
}

cleanup_node() {
    if [ -n "${PID:-}" ]; then
        kill "$PID" 2>/dev/null || true
        wait "$PID" 2>/dev/null || true
        unset PID
    fi
}

trap cleanup_node EXIT

start_node() {
    local args="$1"
    cleanup_node
    rm -f "$LOG"
    # shellcheck disable=SC2086
    timeout 20 ros2 run topic_watchdog watchdog_node ${args} > "$LOG" 2>&1 &
    PID=$!
    sleep 1.2
}

pub_once() {
    local topic="$1"
    local data="$2"
    timeout 5 ros2 topic pub --once "$topic" std_msgs/msg/String "{data: '${data}'}" > /dev/null 2>&1
}

expect_match() {
    local line="$1"
    local pattern="$2"
    local label="$3"
    if grep -qE "$pattern" "$LOG"; then
        ok
    else
        ng "$line" "$label (expected pattern: $pattern)"
    fi
}

expect_no_match() {
    local line="$1"
    local pattern="$2"
    local label="$3"
    if grep -qE "$pattern" "$LOG"; then
        ng "$line" "$label (unexpected pattern: $pattern)"
    else
        ok
    fi
}

# --- Workspace setup ---
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
WS_DIR="$(cd "${SCRIPT_DIR}/../../.." && pwd)"
cd "$WS_DIR" || exit 1
source /opt/ros/jazzy/setup.bash
colcon build --packages-select topic_watchdog
source install/setup.bash

# ==============================================================================
# Case 1: Default parameters (chatter, delay=1.0, lost=3.0, period=0.1)
# ==============================================================================
echo "[Case 1] Default parameters"
start_node ""
pub_once "/chatter" "test"
sleep 8.0
cleanup_node
expect_match "$LINENO" "WAITING: waiting for chatter"          "Case1: WAITING log"
expect_match "$LINENO" "OK: Receiving chatter"                 "Case1: OK log"
expect_match "$LINENO" "DELAY: elapsed [0-9]+\.[0-9]+\[s\]"    "Case1: DELAY log"
expect_match "$LINENO" "LOST: elapsed [0-9]+\.[0-9]+\[s\]"     "Case1: LOST log"
expect_no_match "$LINENO" "Reconnected to"                     "Case1: no premature Reconnected"

# ==============================================================================
# Case 2: No message received (stays in WAITING)
# ==============================================================================
echo "[Case 2] No message received"
start_node "--ros-args -p topic_name:=silent_topic -p delay_thr:=0.5 -p lost_thr:=1.0 -p check_period:=0.1"
sleep 1.8
cleanup_node
expect_match "$LINENO" "WAITING: waiting for silent_topic" "Case2: WAITING log"
expect_no_match "$LINENO" "OK:"    "Case2: no OK"
expect_no_match "$LINENO" "DELAY:" "Case2: no DELAY"
expect_no_match "$LINENO" "LOST:"  "Case2: no LOST"

# ==============================================================================
# Case 3: Custom topic + LOST -> Reconnected
# ==============================================================================
echo "[Case 3] Custom topic & Reconnected after LOST"
start_node "--ros-args -p topic_name:=my_topic -p delay_thr:=0.5 -p lost_thr:=1.2 -p check_period:=0.1"
pub_once "/my_topic" "first"
sleep 1.8
pub_once "/my_topic" "second"
sleep 0.5
cleanup_node
expect_match "$LINENO" "WAITING: waiting for my_topic"                         "Case3: WAITING my_topic"
expect_match "$LINENO" "OK: Receiving my_topic"                                "Case3: OK my_topic"
expect_match "$LINENO" "DELAY: elapsed"                                        "Case3: DELAY"
expect_match "$LINENO" "LOST: elapsed"                                         "Case3: LOST"
expect_match "$LINENO" "Reconnected to my_topic\(elapsed [0-9]+\.[0-9]+\[s\]\)" "Case3: Reconnected"

# ==============================================================================
# Case 4: Recovery from DELAY (should not reach LOST)
# ==============================================================================
echo "[Case 4] Recovery from DELAY before LOST"
start_node "--ros-args -p topic_name:=delay_recover -p delay_thr:=0.6 -p lost_thr:=5.0 -p check_period:=0.1"
pub_once "/delay_recover" "ping1"
sleep 1.0
pub_once "/delay_recover" "ping2"
sleep 0.8
cleanup_node
expect_match "$LINENO" "WAITING: waiting for delay_recover" "Case4: WAITING"
expect_match "$LINENO" "OK: Receiving delay_recover"        "Case4: OK"
expect_match "$LINENO" "DELAY: elapsed"                     "Case4: DELAY"
expect_no_match "$LINENO" "LOST: elapsed"                   "Case4: no LOST"

# ==============================================================================
# Case 5: Topic name with leading slash
# ==============================================================================
echo "[Case 5] Topic name with leading slash"
start_node "--ros-args -p topic_name:=/slash_topic -p delay_thr:=0.5 -p lost_thr:=1.2 -p check_period:=0.1"
pub_once "/slash_topic" "hello"
sleep 1.6
cleanup_node
expect_match "$LINENO" "WAITING: waiting for /slash_topic" "Case5: WAITING /slash_topic"
expect_match "$LINENO" "OK: Receiving /slash_topic"        "Case5: OK /slash_topic"
expect_match "$LINENO" "DELAY: elapsed"                    "Case5: DELAY"
expect_match "$LINENO" "LOST: elapsed"                     "Case5: LOST"

# ==============================================================================
# Case 6: Nested topic name (namespaced)
# ==============================================================================
echo "[Case 6] Nested topic name"
start_node "--ros-args -p topic_name:=/robot/sensor/status -p delay_thr:=0.5 -p lost_thr:=1.2 -p check_period:=0.1"
pub_once "/robot/sensor/status" "ok"
sleep 1.6
cleanup_node
expect_match "$LINENO" "WAITING: waiting for /robot/sensor/status" "Case6: WAITING nested"
expect_match "$LINENO" "OK: Receiving /robot/sensor/status"        "Case6: OK nested"
expect_match "$LINENO" "DELAY: elapsed"                            "Case6: DELAY"
expect_match "$LINENO" "LOST: elapsed"                             "Case6: LOST"

# ==============================================================================
# Case 7: Wrong topic isolation (no false OK)
# ==============================================================================
echo "[Case 7] Wrong topic isolation"
start_node "--ros-args -p topic_name:=target_topic -p delay_thr:=0.5 -p lost_thr:=1.0 -p check_period:=0.1"
pub_once "/other_topic" "noise"
sleep 1.2
cleanup_node
expect_match "$LINENO" "WAITING: waiting for target_topic" "Case7: WAITING target_topic"
expect_no_match "$LINENO" "OK:"    "Case7: ignore other_topic (no OK)"
expect_no_match "$LINENO" "DELAY:" "Case7: ignore other_topic (no DELAY)"
expect_no_match "$LINENO" "LOST:"  "Case7: ignore other_topic (no LOST)"

# ==============================================================================
# Case 8: Fast check_period (0.05s) and short thresholds
# ==============================================================================
echo "[Case 8] Fast check_period=0.05"
start_node "--ros-args -p topic_name:=fast_topic -p delay_thr:=0.3 -p lost_thr:=0.7 -p check_period:=0.05"
pub_once "/fast_topic" "fast"
sleep 1.2
cleanup_node
expect_match "$LINENO" "WAITING: waiting for fast_topic" "Case8: WAITING"
expect_match "$LINENO" "OK: Receiving fast_topic"        "Case8: OK"
expect_match "$LINENO" "DELAY: elapsed"                  "Case8: DELAY"
expect_match "$LINENO" "LOST: elapsed"                   "Case8: LOST"

# ==============================================================================
# Case 9: Slower check_period (0.5s)
# ==============================================================================
echo "[Case 9] Slower check_period=0.5"
start_node "--ros-args -p topic_name:=slow_period -p delay_thr:=0.6 -p lost_thr:=1.5 -p check_period:=0.5"
pub_once "/slow_period" "slow"
sleep 3.0
cleanup_node
expect_match "$LINENO" "WAITING: waiting for slow_period" "Case9: WAITING"
expect_match "$LINENO" "OK: Receiving slow_period"        "Case9: OK"
expect_match "$LINENO" "DELAY: elapsed"                   "Case9: DELAY"
expect_match "$LINENO" "LOST: elapsed"                    "Case9: LOST"

# ==============================================================================
# Case 10: Empty string payload & rapid reconnect
# ==============================================================================
echo "[Case 10] Empty string payload"
start_node "--ros-args -p topic_name:=empty_msg -p delay_thr:=0.4 -p lost_thr:=0.9 -p check_period:=0.1"
pub_once "/empty_msg" ""
sleep 1.4
pub_once "/empty_msg" "after_empty"
sleep 0.4
cleanup_node
expect_match "$LINENO" "WAITING: waiting for empty_msg" "Case10: WAITING"
expect_match "$LINENO" "OK: Receiving empty_msg"        "Case10: OK on empty payload"
expect_match "$LINENO" "LOST: elapsed"                  "Case10: LOST"
expect_match "$LINENO" "Reconnected to empty_msg"       "Case10: Reconnected"

echo "----------------------------------------"
echo "Passed checks: ${pass_count}"
echo "Failed checks: ${fail_count}"
[ "${res}" = 0 ] && echo "OK"
exit "$res"