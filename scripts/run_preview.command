#!/bin/zsh
set -eu
city_preview_root="${0:A:h:h}"
city_preview_executable="$city_preview_root/build/toolchain/Godot.app/Contents/MacOS/Godot"
if [[ ! -x "$city_preview_executable" ]]; then
  city_preview_executable="/Applications/Godot.app/Contents/MacOS/Godot"
fi
if [[ ! -x "$city_preview_executable" ]]; then
  print -r -- 'Chưa tìm thấy Godot. Mở project bằng Godot 4.6 và chạy F5.'
  exit 1
fi
mkdir -p "$city_preview_root/build/preview-data" "$city_preview_root/build/reports"
exec "$city_preview_executable" --path "$city_preview_root" --rendering-method gl_compatibility --log-file "$city_preview_root/build/reports/playtest-user.log" -- --save-dir="$city_preview_root/build/preview-data"
