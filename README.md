# Setup Raspberry Pi 4 (Ubuntu 24.04 + LXQt)

`Raspberry Pi 4` に `Ubuntu Server 24.04 LTS` と最小構成の `LXQt` をインストールして設定する手順。  
（※旧 Ubuntu 20.04 + LXDE 版は Git タグ `pi4-ubuntu20.04` を参照）

## OS の書き込みと初回起動

1. [`Raspberry Pi Imager`](https://www.raspberrypi.com/software/) で `Ubuntu Server 24.04.x LTS (64-bit)` を選択する。
2. 「OS カスタマイズ設定」で以下を事前設定して SD カードに書き込む（有線 LAN・モニター不要で初回から Wi-Fi 接続可能）。
   - ホスト名（例: `raspi4`）
   - ユーザー名（`pi` など）とパスワード
   - Wi-Fi の SSID / パスワード / 国（`JP`）
   - SSH の有効化
3. Pi 4 に挿入して起動し、1〜2 分待ってから `ssh <ユーザー名>@<ホスト名>.local` で接続する。

## システム更新と最小構成 LXQt・V3D ツールのインストール

不要な常駐サービスや GNOME 依存アプリを省き、RAM 4GB 環境でも軽量に動作する最小構成を導入する。

```shell
sudo apt update && sudo apt upgrade -y
sudo apt autoremove -y
sudo apt install -y net-tools emacs git
sudo apt install -y lxqt
# lxqtのインストールで失敗する場合は
# sudo apt install -y aptitude
# sudo aptitude install lxqt
# 最初の質問には n を選択し、次にダウングレードの提案があるので受け入れる。

sudo usermod -aG video,render $USER
sudo reboot
# ログイン画面（sddm）の左下メニューで「LXQt Desktop」を選択してログインすること。
```

## 不要アプリの削除

```shell
sudo apt-get purge -y \
  libreoffice-core \
  libreoffice-common \
  qlipper \
  screengrab \
  transmission-qt \
  smplayer \
  audacious \
  2048-qt \
  noblenote \
  lxqt-powermanagement \
  xscreensaver \
  xscreensaver-data \
  xterm || true

sudo apt-get autoremove -y
sudo apt-get clean

# 1. USBシリアル干渉を防ぐため ModemManager はパッケージごと削除
sudo apt-get purge -y modemmanager || true
sudo apt-get autoremove -y

# 2. Bluetooth や印刷サービス（入っている場合）はサービス停止・無効化
sudo systemctl disable --now bluetooth cups cups-browsed 2>/dev/null || true

# 3. snapd・自動更新・cloud-init の完全削除
sudo apt-get purge -y \
  snapd \
  unattended-upgrades \
  cloud-init || true

# 4. 不要ライブラリ・キャッシュの削除と snapd 再導入ブロック
sudo apt-get autoremove -y
sudo apt-get clean
sudo apt-mark hold snapd

# 5. snap 残存ディレクトリの完全消去
sudo rm -rf ~/snap /snap /var/snap /var/lib/snapd

# 6. 軽量ブラウザ falkon のインストール
sudo apt-get update && sudo apt-get install -y falkon
```

## Swap と VNC

```shell
cd
git clone https://github.com/KMiyawaki/setup_raspi.git
cd setup_raspi
./install_x11vnc.sh
./make_swap.sh
```

## 自動ログイン設定（SDDM）

ログイン画面をスキップして直接 LXQt を立ち上げる。ユーザー名が `pi` の場合の例。

```shell
# SDDM 自動ログイン（ユーザー名 pi）
sudo mkdir -p /etc/sddm.conf.d/
sudo tee /etc/sddm.conf.d/autologin.conf << 'EOF'
[Autologin]
User=pi
Session=lxqt
EOF
```

## NetworkManager の有効化

システムトレイ（`nm-tray`）で Wi-Fi を検索・切り替えられるようにするため、Netplan の管理を `NetworkManager` へ引き継ぐ。

```shell
sudo emacs /etc/netplan/50-cloud-init.yaml -nw
```

`network:` 直下に `renderer: NetworkManager` を追記する。
それ以外の箇所は変更しないこと。

```yaml
network:
  version: 2
  renderer: NetworkManager
```

設定を反映する。

```shell
sudo netplan generate
sudo netplan apply
sudo reboot
```

## 日本語化と入力メソッド

```shell
sudo apt install -y language-pack-ja-base language-pack-ja fcitx5-mozc
sudo update-locale LANG=ja_JP.UTF-8
```

GUI 起動後、設定メニューの「Fcitx 5 設定」からキーボード（日本語）と Mozc を登録する。

## シャットダウン時の Stop job is running 防止

電源断時に ROS 2 ノード等の終了待ち（90秒）が発生しないよう、タイムアウトを 10 秒に短縮する。

```shell
sudo cp /etc/systemd/system.conf /etc/systemd/system.conf.org
# 起動・終了タイムアウトを 10 秒へ短縮
sudo sed -i 's/^#DefaultTimeoutStartSec=.*/DefaultTimeoutStartSec=10s/' /etc/systemd/system.conf
sudo sed -i 's/^#DefaultTimeoutStopSec=.*/DefaultTimeoutStopSec=10s/' /etc/systemd/system.conf
```

## シリアルポート（UART）・オーバークロック設定

Ubuntu 24.04 では `usercfg.txt` ではなく `/boot/firmware/config.txt` を直接編集する。

```shell
cd /boot/firmware/
sudo cp config.txt config.txt.org
sudo emacs config.txt -nw
```

ファイル最下部の `[all]` セクションに以下を追記する。
既に記載がある行は重複させないこと。

```ini
[all]
# V3D ハードウェア描画
dtoverlay=vc4-kms-v3d
max_framebuffers=2

# シリアルポート（LiDAR / モータドライバ用）
dtoverlay=uart2
dtoverlay=uart5

# オーバークロック（要アクティブ冷却）
over_voltage=6
arm_freq=2000
gpu_freq=700
```

### 動作確認（V3D 描画 & 2000MHz）

```shell
DISPLAY=:0 glxinfo -B | grep -E "Device:|Accelerated:"
awk '{printf "設定上限: %.0f MHz\n", $1/1000}' /sys/devices/system/cpu/cpu0/cpufreq/scaling_max_freq
```

* `Device: V3D 4.2` / `Accelerated: yes` であること。
* `設定上限: 2000 MHz` であること。

## デュアルモニター・パネル・ランチャー設定

1. **ディスプレイ配置**: LXQt メニュー ＞「設定」＞「LXQt 設定」＞「モニターの設定」から、`HDMI-1` と `HDMI-2` の位置関係およびプライマリ画面を設定して保存する。
2. **サブモニター用パネルの追加**: パネル上の空きスペースを右クリック ＞「パネルの設定」＞「パネルを追加」から 2 枚目（`HDMI-2` 用）のパネルを作成する。
3. **独自ランチャーの登録**: パネルの「ウィジェット」に「クイック起動」を追加し、各種 `.desktop` ファイル（`oit_stop_all.desktop`、`oit_save_map.desktop`、`oit_capture.desktop` 等）をドラッグ＆ドロップする。
4. **ワンクリック起動設定**: `PCManFM-Qt` ＞「編集」＞「設定」＞「動作」から、実行可能ファイルのダブルクリック時に確認ダイアログを出さない設定にする。

## 音声出力・軽量エディタ・その他

HDMI 音声出力の確認（Ubuntu 24.04 の KMS ドライバでは標準で HDMI 音声が利用可能）。

```shell
sudo apt purge -y alsa-utils pulseaudio-utils
wpctl status | sed -n '/^Audio/,/^$/p' | sed -n '/Sinks:/,/Sink endpoints:/p'
# デジタルステレオ (HDMI) のIDをチェック
# ├─ Sinks:
# │  *   74. Built-in Audio ステレオ         [vol: 0.88]
# │      75. Built-in Audio デジタルステレオ (HDMI) [vol: 1.00]
# │  
# ├─ Sink endpoints:
wpctl set-default 75 # 上でチェックしたIDを指定する
wpctl status | sed -n '/^Audio/,/^$/p' | sed -n '/Sinks:/,/Sink endpoints:/p'
# デジタルステレオ (HDMI) が選択さえていればOK
# ├─ Sinks:
# │      74. Built-in Audio ステレオ         [vol: 0.88]
# │  *   75. Built-in Audio デジタルステレオ (HDMI) [vol: 1.00]
# │  
# ├─ Sink endpoints:
pw-play /usr/share/sounds/freedesktop/stereo/complete.oga # 音が鳴ればOK
# OpenJTalk
cd ~/setup_raspi
./install_open_jtalk.sh
# 男性の声でテスト
echo "テストです。" | open_jtalk \
 -x /var/lib/mecab/dic/open-jtalk/naist-jdic \
 -m /usr/share/hts-voice/nitech-jp-atr503-m001/nitech_jp_atr503_m001.htsvoice \
 -ow /tmp/test.wav && pw-play /tmp/test.wav
# Meiの声でテスト
echo "テストです。" | open_jtalk \
 -x /var/lib/mecab/dic/open-jtalk/naist-jdic \
 -m /usr/share/hts-voice/mei/mei_normal.htsvoice \
 -ow /tmp/test.wav && pw-play /tmp/test.wav
```

軽量開発エディタ（`VS Code` は Pi 4 では重いため `gedit` を使用）。

```shell
sudo apt install -y gedit tree
```

## モニター解像度（1024x600 固定・強制出力）

デフォルトでHDMIホットプラグが可能なため、以下は不要。参考情報。

Ubuntu 24.04 の KMS ドライバ（`vc4-kms-v3d`）では `config.txt` の `hdmi_cvt` や `hdmi_force_hotplug` が効かないため、`/boot/firmware/cmdline.txt` で解像度と強制出力を指定する。

これにより、外部モニター（`HDMI-A-2`）未接続時でもタッチパネル（`HDMI-A-1`）の解像度が崩れず、起動後のホットプラグ検出も可能になる。

```shell
sudo cp /boot/firmware/cmdline.txt /boot/firmware/cmdline.txt.org
sudo emacs /boot/firmware/cmdline.txt -nw
```

設定完了後、再起動して反映させる。

```shell
sudo reboot
```
