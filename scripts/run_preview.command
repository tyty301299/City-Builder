#!/bin/zsh
set -eu
city_preview_root="${0:A:h:h}"
city_preview_executable="$city_preview_root/build/macos/CityBuilderLivingPreview.app/Contents/MacOS/Starter Kit City Builder"
if [[ ! -x "$city_preview_executable" ]]; then
  print -r -- 'Chưa tìm thấy bản game. Mở project bằng Godot 4.6 và chạy F5.'
  exit 1
fi
mkdir -p "$city_preview_root/build/preview-data" "$city_preview_root/build/reports"
exec "$city_preview_executable" --log-file "$city_preview_root/build/reports/living-preview-user.log" -- --save-dir="$city_preview_root/build/preview-data"
