# topic_watchdog
![test](https://github.com/haru1729/Topic_WatchDog/actions/workflows/test.yml/badge.svg)

特定のトピックのメッセージを監視し、通信の遅延や途絶を通知するROS 2 パッケージです。

## 動作環境

- Ubuntu 24.04
- ROS 2 Jazzy Jalisco
- 依存パッケージ: `rclpy`, `std_msgs`

## ビルド

ワークスペースの場所と名前は任意です。既存のワークスペースの `src` にクローンしても動作します。
以下のコマンドを実行することで、ワークスペースを新規作成してクローンできます。

```bash
$ mkdir -p ~/ros2_ws/src && cd ~/ros2_ws/src
$ git clone https://github.com/haru1729/Topic_WatchDog.git
$ cd ~/ros2_ws
$ source /opt/ros/jazzy/setup.bash
$ colcon build --packages-select topic_watchdog
$ source install/setup.bash
```

## 使い方

ノードを起動します。
```bash
$ ros2 run topic_watchdog watchdog_node
```

起動直後は、監視対象トピックからの受信を待機する状態になります。

```
[INFO] [watchdog_node]: WAITING: waiting for chatter
```

別のターミナルからメッセージを送信すると、受信を確認できます。

```bash
[端末2] $ source /opt/ros/jazzy/setup.bash
[端末2] $ ros2 topic pub --once /chatter std_msgs/msg/String "{data: 'hello'}"
```

```
[INFO] [watchdog_node]: OK: Receiving chatter
```
その後、メッセージが途絶えると経過時間に応じて警告が出ます。

```
[WARN] [watchdog_node]: DELAY: elapsed 1.00[s]
[WARN] [watchdog_node]: LOST: elapsed 3.00[s]
```

LOST状態でメッセージを再受信すると、通信の復帰が通知されます。
```bash
# メッセージの再送信
[端末2] $ ros2 topic pub --once /chatter std_msgs/msg/String "{data: 'hello'}"
```

```
[INFO] [watchdog_node]: Reconnected to chatter(elapsed 4.00[s])
```

## ノード

### watchdog_node

指定されたトピックのメッセージをサブスクライブし、前回の受信からの経過時間が閾値を超えていた場合に遅延・途絶を通知します。また、再受信時に復帰通知を行います。

- サブスクライブするトピック: パラメータ `topic_name` で指定したトピック(`std_msgs/msg/String` 型)
- パブリッシュするトピック: なし

## パラメータ

| パラメータ名 | 型 | 既定値 | 説明 |
| --- | --- | --- | --- |
| `topic_name` | string | `chatter` | 監視対象のトピック名 |
| `delay_thr` | double | `1.0` | DELAY状態になるまでの無受信時間 [s] |
| `lost_thr` | double | `3.0` | LOST状態になるまでの無受信時間 [s] |
| `check_period` | double | `0.1` | 受信状況を確認する周期 [s] |

パラメータは起動時に指定します。

```bash
$ ros2 run topic_watchdog watchdog_node --ros-args -p topic_name:=my_topic -p delay_thr:=0.5 -p lost_thr:=2.5 -p check_period:=0.4
```
```
[INFO] [watchdog_node]: WAITING: waiting for my_topic
```

## 状態遷移

起動した `watchdog_node` は以下のように状態遷移します。

| 状態 | 条件 |
| --- | --- |
| WAITING | 起動後、1度も受信していない |
| OK | `delay_thr` 以内に受信している |
| DELAY | 無受信時間が `delay_thr` 秒以上、`lost_thr` 秒未満 |
| LOST | 無受信時間が `lost_thr` 秒以上 |

## テスト

パッケージのディレクトリで以下を実行すると、ビルドからノードの通信確認までを自動で行います。(注: 完了まで時間が掛かります)

```bash
$ bash test/test.bash
```

## 制限事項

- 監視できるメッセージは `std_msgs/msg/String` 型のみです。他の型のトピックを指定した場合、受信できずWAITING状態のままとなります。
- 初回受信前は、時間が経過しても状態遷移しません。
- 通信復帰時の通知はLOST状態からの回復時のみです。DELAY状態から復帰した際にはログは出力されません。
- パラメータの読み込みは起動時のみで、実行中の変更には対応していません。

## 著作権及びライセンス

- このソフトウェアパッケージは、3条項BSDライセンスの下、再頒布及び使用が許可されます。
- © 2026 Haruto Handa