#!/usr/bin/env python3
"""Repeatable Godot checks and iOS project export; never uploads or signs a release."""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / "build"
REPORTS = BUILD / "reports"
VERSION_PREFIX = "4.6.stable"


def engine_path(explicit: str | None) -> Path:
    candidates = [explicit, os.environ.get("GODOT_BIN"), shutil.which("godot"), str(BUILD / "toolchain/Godot"),
                  str(Path.home() / "Desktop/Godot.app/Contents/MacOS/Godot"),
                  str(Path.home() / "Downloads/Godot.app/Contents/MacOS/Godot"),
                  "/Applications/Godot.app/Contents/MacOS/Godot"]
    for candidate in candidates:
        if candidate and Path(candidate).is_file():
            return Path(candidate).resolve()
    raise RuntimeError("Không tìm thấy Godot. Truyền --godot /đường/dẫn/Godot.")


def run(command: list[str], name: str, *, timeout: int = 180) -> str:
    REPORTS.mkdir(parents=True, exist_ok=True)
    (BUILD / ".gdignore").touch()
    environment = os.environ.copy()
    if Path("/Applications/Xcode.app").is_dir():
        environment.setdefault("DEVELOPER_DIR", "/Applications/Xcode.app/Contents/Developer")
    process = subprocess.run(command, cwd=ROOT, text=True, stdout=subprocess.PIPE,
                             stderr=subprocess.STDOUT, timeout=timeout, env=environment)
    output = process.stdout
    (REPORTS / f"{name}.log").write_text(output)
    errors = re.search(r'SCRIPT ERROR:|Parse Error:|Failed to load script|FAIL:|^ERROR: (?!Condition "ret != noErr")', output, flags=re.MULTILINE)
    if process.returncode or errors:
        print(output)
        raise RuntimeError(f"{name} thất bại (exit {process.returncode}). Xem build/reports/{name}.log")
    print(f"{name}: OK — build/reports/{name}.log")
    return output


def template_path(explicit: str | None) -> Path:
    if explicit:
        return Path(explicit).expanduser().resolve()
    local = BUILD / "toolchain/ios.zip"
    if local.is_file():
        return local
    return Path.home() / "Library/Application Support/Godot/export_templates/4.6.stable/ios.zip"


def doctor(engine: Path, template: Path) -> None:
    version = subprocess.check_output([str(engine), "--version"], text=True).strip()
    print(f"Godot: {version}\nExecutable: {engine}")
    print(f"iOS template: {template} ({'có' if template.is_file() else 'CHƯA CÓ'})")
    print("iOS preset: export_presets.cfg; Team ID/bundle ID phải cấu hình trước khi export.")
    if Path("/Applications/Xcode.app").is_dir():
        environment = os.environ.copy()
        environment["DEVELOPER_DIR"] = "/Applications/Xcode.app/Contents/Developer"
        process = subprocess.run(["xcodebuild", "-version"], env=environment, text=True,
                                 stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=30)
        print(process.stdout.strip())
    if not template.is_file():
        print("Cài export templates ĐÚNG Godot 4.6 stable, hoặc dùng prepare-template với TPZ chính thức.")
    if not version.startswith(VERSION_PREFIX):
        raise RuntimeError(f"Project đang được kiểm tra bằng {VERSION_PREFIX}; cần xác minh trước khi đổi engine.")


def check(engine: Path) -> None:
    run([str(engine), "--headless", "--path", str(ROOT), "--log-file",
         str(REPORTS / "import-engine.log"), "--import"], "import")
    output = run([str(engine), "--headless", "--path", str(ROOT), "--log-file",
                  str(REPORTS / "tests-engine.log"), "--quit-after", "1800", "res://tests/verify_game.tscn"], "tests", timeout=60)
    summary = re.search(r"CITY CHECKS: (\d+) passed, 0 failed", output)
    if not summary:
        raise RuntimeError("Không tìm thấy kết quả test hợp lệ.")
    print(summary.group(0))
    run([str(engine), "--headless", "--path", str(ROOT), "--log-file",
         str(REPORTS / "boot-engine.log"), "--quit-after", "10"], "boot")


def prepare_template(archive: Path) -> None:
    target = BUILD / "toolchain/ios.zip"
    target.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(archive) as bundle:
        version_files = [name for name in bundle.namelist() if name in ("templates/version.txt", "version.txt")]
        if len(version_files) != 1 or not bundle.read(version_files[0]).decode().strip().startswith(VERSION_PREFIX):
            raise RuntimeError("Archive không khai báo đúng phiên bản Godot 4.6 stable.")
        names = [name for name in bundle.namelist() if name in ("templates/ios.zip", "ios.zip")]
        if len(names) != 1:
            raise RuntimeError("TPZ không chứa đúng một ios.zip; dùng bộ templates chính thức Godot 4.6 stable.")
        temporary = target.with_suffix(".zip.tmp")
        with bundle.open(names[0]) as source, temporary.open("wb") as destination:
            shutil.copyfileobj(source, destination)
        if not zipfile.is_zipfile(temporary):
            temporary.unlink()
            raise RuntimeError("iOS template không phải ZIP hợp lệ.")
        temporary.replace(target)
    print(f"Đã chuẩn bị template cục bộ: {target}")


def export_ios(engine: Path, template: Path, team: str, bundle: str, unsigned: bool = False) -> None:
    if not template.is_file() or not zipfile.is_zipfile(template):
        raise RuntimeError("Thiếu iOS template ZIP. Chạy doctor và prepare-template trước.")
    if not unsigned and not re.fullmatch(r"[A-Z0-9]{10}", team):
        raise RuntimeError("Cần Team ID thật gồm 10 ký tự: --team-id hoặc CITY_APPLE_TEAM_ID.")
    if unsigned and not bundle:
        bundle = "com.example.citybuilder"
    if unsigned:
        # Godot's exporter requires a nonempty team even for project-only output.
        # This is an explicit LOCAL placeholder, never an Apple identity. Xcode
        # compile checks must override DEVELOPMENT_TEAM="" and disable signing.
        team = "LOCALBUILD"
    if not re.fullmatch(r"[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+", bundle) or (bundle.startswith("com.example.") and not unsigned):
        raise RuntimeError("Cần bundle ID riêng: --bundle-id hoặc CITY_BUNDLE_ID; không dùng com.example.")
    check(engine)
    if engine.parent == BUILD / "toolchain" and (engine.parent / "_sc_").is_file():
        installed = engine.parent / "editor_data/export_templates/4.6.stable/ios.zip"
        installed.parent.mkdir(parents=True, exist_ok=True)
        if not installed.is_file():
            shutil.copy2(template, installed)
    BUILD.mkdir(exist_ok=True)
    staging = Path(tempfile.mkdtemp(prefix="ios-source-", dir=BUILD))
    for source in ROOT.iterdir():
        if source.name in {".git", ".godot", "build", ".DS_Store"}:
            continue
        if source.is_symlink():
            raise RuntimeError(f"Không copy symlink vào bản export: {source.name}")
        if source.is_dir():
            shutil.copytree(source, staging / source.name)
        else:
            shutil.copy2(source, staging / source.name)
    preset = (staging / "export_presets.cfg").read_text()
    section = re.search(r"(\[preset\.0\.options\]\n)(.*?)(?=\n\[preset\.|\Z)", preset, flags=re.DOTALL)
    if not section:
        raise RuntimeError("Preset thiếu phần tùy chọn iOS.")
    ios_options = section.group(2)
    for key, value in {"application/app_store_team_id": team,
                       "application/bundle_identifier": bundle,
                       "custom_template/debug": str(template),
                       "custom_template/release": str(template)}.items():
        ios_options, count = re.subn(rf"^{re.escape(key)}=.*$", lambda _: f"{key}={json.dumps(value)}",
                                    ios_options, flags=re.MULTILINE)
        if count != 1:
            raise RuntimeError(f"Preset thiếu hoặc trùng tùy chọn: {key}")
    preset = preset[:section.start(2)] + ios_options + preset[section.end(2):]
    (staging / "export_presets.cfg").write_text(preset)
    destination = BUILD / "ios/CityBuilder.zip"
    destination.parent.mkdir(parents=True, exist_ok=True)
    run([str(engine), "--headless", "--path", str(staging), "--log-file",
         str(REPORTS / "export-engine.log"), "--export-debug", "iOS", str(destination)], "export-ios", timeout=300)
    project = destination.with_suffix(".xcodeproj")
    # In project-only mode Godot 4.6 writes an unpacked Xcode project beside
    # the requested .zip path. Require the actual project and game payload.
    if not (project / "project.pbxproj").is_file() or not destination.with_suffix(".pck").is_file():
        raise RuntimeError("Export không tạo project Xcode/payload dự kiến. Kiểm tra log.")
    print(f"Project iOS: {project}. Tiếp theo mở Xcode và chọn đích kiểm tra.")
    if unsigned:
        print("Đây là project kiểm tra biên dịch với bundle ID prototype; chưa có signing để cài iPhone/phân phối.")


def compile_ios(sdk: str) -> None:
    project = BUILD / "ios/CityBuilder.xcodeproj"
    if not (project / "project.pbxproj").is_file():
        raise RuntimeError("Chưa có project Xcode. Chạy export-ios trước.")
    simulator = sdk == "iphonesimulator"
    library = BUILD / "ios/CityBuilder.xcframework" / ("ios-arm64_x86_64-simulator" if simulator else "ios-arm64") / "libgodot.a"
    if not library.is_file():
        raise RuntimeError(f"Thiếu thư viện đích: {library}")
    environment = os.environ.copy()
    environment.setdefault("DEVELOPER_DIR", "/Applications/Xcode.app/Contents/Developer")
    description = subprocess.check_output(["xcrun", "lipo", "-info", str(library)], env=environment, text=True)
    # The XCFramework DIRECTORY name includes arm64 even when the archive
    # contains only Intel objects. Inspect lipo's result, not the pathname.
    architecture_info = description.rsplit("architecture:", 1)[-1] if "architecture:" in description else description.rsplit("are:", 1)[-1]
    architecture = "arm64" if re.search(r"\barm64\b", architecture_info) else "x86_64"
    if simulator and architecture == "x86_64":
        print("Template Simulator thực tế chỉ có x86_64; build này chưa xác nhận chạy native trên Apple Silicon.")
    target = "generic/platform=iOS Simulator" if simulator else "generic/platform=iOS"
    run(["xcodebuild", "-project", str(project), "-scheme", "CityBuilder", "-configuration", "Debug",
         "-sdk", sdk, "-destination", target, "-derivedDataPath", str(BUILD / f"derived-{sdk}"),
         "CODE_SIGNING_ALLOWED=NO", "DEVELOPMENT_TEAM=", "IPHONEOS_DEPLOYMENT_TARGET=15.0",
         f"ARCHS={architecture}", "ONLY_ACTIVE_ARCH=YES",
         f"CLANG_MODULE_CACHE_PATH={BUILD / 'module-cache' / sdk / 'clang'}",
         f"SWIFT_MODULE_CACHE_PATH={BUILD / 'module-cache' / sdk / 'swift'}", "build"], f"xcode-{sdk}", timeout=300)
    print(f"Biên dịch {sdk}/{architecture} xong; chưa install hoặc launch thiết bị.")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=["doctor", "check", "prepare-template", "export-ios", "compile-ios"])
    parser.add_argument("--godot")
    parser.add_argument("--template", help="Đường dẫn ios.zip của Godot 4.6 stable")
    parser.add_argument("--archive", type=Path, help="Bộ export_templates.tpz chính thức")
    parser.add_argument("--team-id", default=os.environ.get("CITY_APPLE_TEAM_ID", ""))
    parser.add_argument("--bundle-id", default=os.environ.get("CITY_BUNDLE_ID", ""))
    parser.add_argument("--unsigned", action="store_true", help="Chỉ chuẩn bị project kiểm tra; không ký/phân phối và không yêu cầu Team ID")
    parser.add_argument("--sdk", choices=["iphonesimulator", "iphoneos"], default="iphonesimulator")
    args = parser.parse_args()
    try:
        if args.command == "prepare-template":
            if not args.archive:
                parser.error("prepare-template cần --archive /đường/dẫn/export_templates.tpz")
            prepare_template(args.archive)
            return 0
        if args.command == "compile-ios":
            compile_ios(args.sdk)
            return 0
        engine = engine_path(args.godot)
        version = subprocess.check_output([str(engine), "--version"], text=True).strip()
        if not version.startswith(VERSION_PREFIX):
            raise RuntimeError(f"Cần {VERSION_PREFIX}; executable hiện tại là {version}.")
        template = template_path(args.template)
        if args.command == "doctor":
            doctor(engine, template)
        elif args.command == "check":
            check(engine)
        else:
            export_ios(engine, template, args.team_id, args.bundle_id, args.unsigned)
        return 0
    except (RuntimeError, OSError, subprocess.SubprocessError, zipfile.BadZipFile) as error:
        print(f"DỪNG: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
