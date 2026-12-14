#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
CACHE_DIR="$ROOT_DIR/.cache"
STAGE_DIR="$CACHE_DIR/stage"
MODE="${1:-}"
KINDLE_IP="${2:-192.168.1.112}"

usage() {
  cat << 'EOF'
Usage:
  ./scripts/install.sh usb                 # Deploy to /Volumes/Kindle (Mass Storage)
  ./scripts/install.sh ssh [KINDLE_IP]     # Deploy over Jobman Wi-Fi SSH (default: 192.168.1.112)
EOF
  exit 1
}

[ -z "$MODE" ] && usage

rm -rf "$STAGE_DIR"
mkdir -p "$CACHE_DIR" "$STAGE_DIR/plugins" "$STAGE_DIR/settings" "$STAGE_DIR/news" "$STAGE_DIR/wallpapers"

echo "[1/4] Downloading pinned KOReader plugins..."
fetch_zip() {
  local name="$1" url="$2"
  local zip="$CACHE_DIR/${name}.zip"
  if [ ! -f "$zip" ]; then
    echo "  -> $name"
    curl -fsSL -o "$zip" "$url"
  fi
}

fetch_zip "bookshelf" "https://github.com/AndyHazz/bookshelf.koplugin/releases/download/v6.6.2/bookshelf.koplugin.zip"
fetch_zip "zlibrary" "https://github.com/ZlibraryKO/zlibrary.koplugin/releases/download/v1.0.65-cbe387c0316fa3a9dba17fb2f1a274ea5091fbfe/zlibrary_plugin_v1.0.65.zip"
fetch_zip "TelegramDownloader" "https://github.com/Evgeniy-94/TelegramDownloader.koplugin/releases/download/v1.0.4/TelegramDownloader.koplugin-v1.0.4.zip"
fetch_zip "menu_customizer" "https://github.com/JoeBumm/Koreader-Menu-customizer/releases/download/v2.0.2/menu_customizer.koplugin.zip"

if [ ! -d "$CACHE_DIR/gota_repo" ]; then
  echo "  -> gota (git clone)"
  git clone --depth 1 https://github.com/cristenger/gota.koplugin-for-raindrop.git "$CACHE_DIR/gota_repo"
fi

echo "[2/4] Staging plugins & configs..."
unzip -q -o "$CACHE_DIR/bookshelf.zip" -d "$STAGE_DIR/tmp_bs"
mv "$STAGE_DIR/tmp_bs/bookshelf.koplugin" "$STAGE_DIR/plugins/"

unzip -q -o "$CACHE_DIR/zlibrary.zip" -d "$STAGE_DIR/tmp_zl"
mv "$STAGE_DIR/tmp_zl/plugins/zlibrary.koplugin" "$STAGE_DIR/plugins/"

unzip -q -o "$CACHE_DIR/TelegramDownloader.zip" -d "$STAGE_DIR/tmp_tg"
TG_DIR=$(find "$STAGE_DIR/tmp_tg" -maxdepth 2 -name "*TelegramDownloader*.koplugin" -type d | head -n 1)
mv "$TG_DIR" "$STAGE_DIR/plugins/TelegramDownloader.koplugin"

unzip -q -o "$CACHE_DIR/menu_customizer.zip" -d "$STAGE_DIR/tmp_mc"
MC_DIR=$(find "$STAGE_DIR/tmp_mc" -maxdepth 2 -name "*.koplugin" -type d | head -n 1)
cp -R "$MC_DIR" "$STAGE_DIR/plugins/"

cp -R "$CACHE_DIR/gota_repo/gota.koplugin" "$STAGE_DIR/plugins/gota.koplugin"
cp -R "$ROOT_DIR/plugins/syncall.koplugin" "$STAGE_DIR/plugins/syncall.koplugin"

rm -rf "$STAGE_DIR"/tmp_*

# Copy local non-example secret configs if present
for f in gota.lua telegramdownloader.lua opds.lua; do
  if [ -f "$ROOT_DIR/config/koreader/settings/$f" ]; then
    cp "$ROOT_DIR/config/koreader/settings/$f" "$STAGE_DIR/settings/$f"
  fi
done
if [ -f "$ROOT_DIR/config/zlibrary/zlibrary_credentials.lua" ]; then
  cp "$ROOT_DIR/config/zlibrary/zlibrary_credentials.lua" "$STAGE_DIR/plugins/zlibrary.koplugin/zlibrary_credentials.lua"
fi
if [ -f "$ROOT_DIR/config/koreader/news/feed_config.lua" ]; then
  cp "$ROOT_DIR/config/koreader/news/feed_config.lua" "$STAGE_DIR/news/feed_config.lua"
fi
if [ -f "$ROOT_DIR/wallpapers/cats_cover.png" ]; then
  cp "$ROOT_DIR/wallpapers/cats_cover.png" "$STAGE_DIR/wallpapers/cats_cover.png"
fi

find "$STAGE_DIR" \( -name '.git' -o -name '.github' -o -name '.DS_Store' -o -name '._*' \) -exec rm -rf {} + 2>/dev/null || true

echo "[3/4] Deploying via $MODE..."
if [ "$MODE" = "usb" ]; then
  TARGET="/Volumes/Kindle/koreader"
  [ -d "$TARGET" ] || { echo "ERROR: $TARGET not found"; exit 1; }
  cp -R "$STAGE_DIR/plugins/"* "$TARGET/plugins/"
  [ -n "$(ls -A "$STAGE_DIR/settings")" ] && cp -R "$STAGE_DIR/settings/"* "$TARGET/settings/"
  [ -n "$(ls -A "$STAGE_DIR/news")" ] && cp -R "$STAGE_DIR/news/"* "$TARGET/news/"
  [ -n "$(ls -A "$STAGE_DIR/wallpapers")" ] && mkdir -p "$TARGET/wallpapers" && cp -R "$STAGE_DIR/wallpapers/"* "$TARGET/wallpapers/"
  mkdir -p "/Volumes/Kindle/Books" "/Volumes/Kindle/articles"
  dot_clean "$TARGET" 2>/dev/null || true
  sync
elif [ "$MODE" = "ssh" ]; then
  BUNDLE="$CACHE_DIR/koreader_env_bundle.tar.gz"
  COPYFILE_DISABLE=1 tar -czf "$BUNDLE" -C "$STAGE_DIR" plugins settings news wallpapers
  cat "$BUNDLE" | ssh -o StrictHostKeyChecking=no "root@${KINDLE_IP}" '
    set -e
    mkdir -p /mnt/us/koreader/plugins /mnt/us/koreader/settings /mnt/us/koreader/news /mnt/us/koreader/wallpapers /mnt/us/Books /mnt/us/articles
    tar -xzf - -C /mnt/us/koreader
    sync
  '
else
  usage
fi

echo "[4/4] Done! Restart KOReader on your Kindle to apply all plugins and configs."
