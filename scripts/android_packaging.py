"""Check compiled Android resource paths and repair the Godot 4.6 themed XML omission.

Use on an unsigned export, before zipalign and apksigner. Never edits the input APK
or the official template. Unknown omissions or incompatible resource IDs fail closed.
"""
from __future__ import annotations

import copy
from pathlib import Path
import re
import shutil
import zipfile

THEMED_ICON = "res/mipmap-anydpi-v26/themed_icon.xml"
ICON_RESOURCES = {"mipmap/icon", "mipmap/icon_background", "mipmap/icon_foreground",
                  "mipmap/icon_monochrome", "mipmap/themed_icon"}


def referenced_files(resource_dump: str) -> set[str]:
    return set(re.findall(r"\(file\)\s+(res/\S+)", resource_dump))


def missing_files(apk: Path, resource_dump: str) -> set[str]:
    with zipfile.ZipFile(apk) as archive:
        names = archive.namelist()
        if len(names) != len(set(names)):
            raise RuntimeError("APK chứa tên file trùng; không thể kiểm tra tài nguyên an toàn.")
    paths = referenced_files(resource_dump)
    if not paths:
        raise RuntimeError("Không đọc được đường dẫn file từ bảng tài nguyên Android.")
    return paths - set(names)


def icon_resource_ids(resource_dump: str) -> dict[str, str]:
    return {name: identifier for identifier, name in
            re.findall(r"\bresource\s+(0x[0-9a-fA-F]+)\s+(mipmap/[\w]+)\b", resource_dump)
            if name in ICON_RESOURCES}


def restore_themed_icon(unsigned: Path, template: Path, destination: Path,
                       resource_dump: str, template_dump: str) -> bool:
    if destination.resolve() in {unsigned.resolve(), template.resolve()}:
        raise RuntimeError("Phải ghi bản sửa riêng trước khi ký; không ghi đè APK nguồn/template.")
    missing = missing_files(unsigned, resource_dump)
    if not missing:
        shutil.copyfile(unsigned, destination)
        return False
    if missing != {THEMED_ICON}:
        raise RuntimeError("APK thiếu tài nguyên ngoài lỗi themed icon đã biết: " + ", ".join(sorted(missing)))
    source_ids = icon_resource_ids(resource_dump)
    template_ids = icon_resource_ids(template_dump)
    if set(source_ids) != ICON_RESOURCES or source_ids != template_ids:
        raise RuntimeError("Resource ID icon của APK không khớp template; từ chối chép XML biên dịch.")
    with zipfile.ZipFile(template) as original:
        if THEMED_ICON not in original.namelist():
            raise RuntimeError("Template không có themed_icon.xml để khôi phục.")
        xml = original.read(THEMED_ICON)
        if not xml.startswith(b"\x03\x00\x08\x00"):
            raise RuntimeError("themed_icon.xml của template không phải Android binary XML.")
        metadata = copy.copy(original.getinfo(THEMED_ICON))
    with zipfile.ZipFile(unsigned) as source, zipfile.ZipFile(destination, "w") as target:
        target.comment = source.comment
        for entry in source.infolist():
            target.writestr(copy.copy(entry), source.read(entry))
        target.writestr(metadata, xml)
    return True
