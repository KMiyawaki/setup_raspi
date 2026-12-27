#!/bin/bash
set -e

echo "=== 1. 競合する Ubuntu 標準の libcamera 開発パッケージを削除 ==="
sudo apt remove -y libcamera-dev libcamera-ipa || true

echo "=== 2. ビルドに必要な依存パッケージをインストール ==="
sudo apt update
sudo apt install -y \
  git clang meson ninja-build pkg-config \
  libyaml-dev python3-yaml python3-ply python3-jinja2 openssl \
  libdw-dev libunwind-dev libudev-dev libevent-dev \
  libssl-dev libjpeg-dev libtiff-dev

echo "=== 3. raspberrypi/libcamera をクローン ==="
cd ~
if [ ! -d "libcamera" ]; then
  git clone https://github.com/raspberrypi/libcamera.git
fi
cd libcamera

# 前回のビルド残りがあれば消す
rm -rf build

echo "=== 4. Pi 4 (rpi/vc4) 向けに最小構成でビルド設定 ==="
meson setup build \
  --buildtype=release \
  -Dpipelines=rpi/vc4 \
  -Dipas=rpi/vc4 \
  -Dv4l2=true \
  -Dgstreamer=disabled \
  -Dtest=false \
  -Dlc-compliance=disabled \
  -Dcam=disabled \
  -Dqcam=disabled \
  -Ddocumentation=disabled \
  -Dpycamera=disabled

echo "=== 5. コンパイル & インストール ==="
ninja -C build
sudo ninja -C build install
sudo ldconfig

echo "=== 完了 ==="
pkg-config --modversion libcamera

# camera_ros を使う場合はソースからインストールすること。
# cd ~/ros2_ws/src
# git clone https://github.com/christianrauch/camera_ros
# cd camera_ros
# git checkout 0.8.1
