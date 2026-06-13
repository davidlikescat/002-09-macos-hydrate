#!/bin/bash
# 이 폴더의 SwiftBar 플러그인(*.sh, sync.sh 제외)을 운영 폴더로 복사.
HERE="$(cd "$(dirname "$0")" && pwd)"
PLUGIN_DIR="$HOME/.swiftbar-plugins"
mkdir -p "$PLUGIN_DIR"
for f in "$HERE"/*.sh; do
  base="$(basename "$f")"
  [ "$base" = "sync.sh" ] && continue
  cp "$f" "$PLUGIN_DIR/$base"
  chmod +x "$PLUGIN_DIR/$base"
  echo "synced: $base"
done
# SwiftBar 새로고침
open "swiftbar://refreshallplugins" 2>/dev/null
