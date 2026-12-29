#!/bin/bash
set -euo pipefail

# 1. Open JTalk 本体・辞書・標準ボイスのインストール
sudo apt update
sudo apt install -y open-jtalk open-jtalk-mecab-naist-jdic hts-voice-nitech-jp-atr503-m001 unzip

# 2. 一時作業ディレクトリでダウンロード＆展開（カレントディレクトリを汚さない）
TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

wget -q --show-progress \
  -O "$TMP_DIR/MMDAgent_Example-1.8.zip" \
  "https://sourceforge.net/projects/mmdagent/files/MMDAgent_Example/MMDAgent_Example-1.8/MMDAgent_Example-1.8.zip/download"

unzip -q "$TMP_DIR/MMDAgent_Example-1.8.zip" -d "$TMP_DIR"

# 3. Mei のボイスデータだけを配置
sudo mkdir -p /usr/share/hts-voice
sudo cp -r "$TMP_DIR/MMDAgent_Example-1.8/Voice/mei" /usr/share/hts-voice/

# 4. 確認
echo "インストール完了:"
ls -la /usr/share/hts-voice/mei/
