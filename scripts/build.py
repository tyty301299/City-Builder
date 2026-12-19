#!/usr/bin/env python3
"""Repeatable Godot checks and macOS/Android/iOS playtest builds; no uploads."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile
import time
import zipfile

from android_packaging import missing_files, referenced_files, restore_themed_icon

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / "build"
REPORTS = BUILD / "reports"
VERSION_PREFIX = "4.6.stable"


def source_fingerprint() -> str:
    """Hash project/export inputs, excluding developer-only files and caches."""
    excluded = {".git", ".godot", "build", ".agents", ".codex", ".aws", "docs", "tests", "screenshots", "__pycache__"}
    digest = hashlib.sha256()
    paths: list[Path] = []
    for directory, directories, files in os.walk(ROOT):
        directories[:] = sorted(name for name in directories if name not in excluded)
        paths.extend(Path(directory) / name for name in files)
    for path in sorted(paths):
        relative = path.relative_to(ROOT)
        if any(part in excluded for part in relative.parts) or path.is_symlink() or not path.is_file():
            continue
        if path.name in {".DS_Store"} or path.suffix == ".pyc":
            continue
        if path.stem.endswith("_review") or path.name.endswith("_review.gd.uid"):
            continue
        if relative.parts[0] == "scripts" and path.suffix not in {".gd", ".uid"}:
            continue
        if relative.parts[0].startswith("."):
            continue
        if path.suffix.lower() in {".md", ".py", ".command", ".sh"} and path.name not in {"project.godot", "export_presets.cfg"}:
            continue
        digest.update(relative.as_posix().encode() + b"\0")
        digest.update(hashlib.sha256(path.read_bytes()).digest())
    return digest.hexdigest()


def simulator_app_current(app: Path, payload: Path, version: str, build: str) -> bool:
    try:
        info = plistlib.loads((app / "Info.plist").read_bytes())
        return (info.get("CFBundleShortVersionString") == version and str(info.get("CFBundleVersion")) == build
                and "iPhoneSimulator" in info.get("CFBundleSupportedPlatforms", [])
                and (app / "CityBuilder.pck").read_bytes() == payload.read_bytes())
    except (OSError, ValueError):
        return False


def editor_data_path(engine: Path) -> Path:
    # macOS locates self-contained data beside Godot.app, not inside Contents/.
    location = engine.parents[3] if engine.parent.name == "MacOS" and engine.parents[2].suffix == ".app" else engine.parent
    return location / "editor_data"


def engine_path(explicit: str | None) -> Path:
    candidates = [explicit, os.environ.get("GODOT_BIN"), shutil.which("godot"),
                  str(BUILD / "toolchain/Godot.app/Contents/MacOS/Godot"), str(BUILD / "toolchain/Godot"),
                  str(Path.home() / "Desktop/Godot.app/Contents/MacOS/Godot"),
                  str(Path.home() / "Downloads/Godot.app/Contents/MacOS/Godot"),
                  "/Applications/Godot.app/Contents/MacOS/Godot"]
    for candidate in candidates:
        if candidate and Path(candidate).is_file():
            return Path(candidate).resolve()
    raise RuntimeError("Không tìm thấy Godot. Truyền --godot /đường/dẫn/Godot.")


def run(command: list[str], name: str, *, timeout: int = 180, cwd: Path = ROOT) -> str:
    REPORTS.mkdir(parents=True, exist_ok=True)
    (BUILD / ".gdignore").touch()
    environment = os.environ.copy()
    if Path("/Applications/Xcode.app").is_dir():
        environment.setdefault("DEVELOPER_DIR", "/Applications/Xcode.app/Contents/Developer")
    process = subprocess.run(command, cwd=cwd, text=True, stdout=subprocess.PIPE,
                             stderr=subprocess.STDOUT, timeout=timeout, env=environment)
    output = process.stdout
    (REPORTS / f"{name}.log").write_text(output)
    errors = re.search(r'SCRIPT ERROR:|Parse Error:|Failed to load script|FAIL:|^ERROR: (?!Condition "ret != noErr")', output, flags=re.MULTILINE)
    if process.returncode or errors:
        print(output)
        raise RuntimeError(f"{name} thất bại (exit {process.returncode}). Xem build/reports/{name}.log")
    print(f"{name}: OK — build/reports/{name}.log")
    return output


def template_path(explicit: str | None, name: str = "ios.zip") -> Path:
    if explicit:
        return Path(explicit).expanduser().resolve()
    local = BUILD / "toolchain" / name
    if local.is_file():
        return local
    return Path.home() / "Library/Application Support/Godot/export_templates/4.6.stable" / name


def doctor(engine: Path, template: Path) -> None:
    version = subprocess.check_output([str(engine), "--version"], text=True).strip()
    print(f"Godot: {version}\nExecutable: {engine}")
    print(f"iOS template: {template} ({'có' if template.is_file() else 'CHƯA CÓ'})")
    print("iOS preset: export_presets.cfg; Team ID/bundle ID phải cấu hình trước khi export.")
    android = template_path(None, "android_debug.apk")
    print(f"Android template: {android} ({'có' if android.is_file() else 'CHƯA CÓ'})")
    sdk, java = android_paths(None, None)
    print(f"Android SDK: {sdk} ({'có' if (sdk / 'platform-tools/adb').is_file() else 'CHƯA CÓ'})")
    print(f"Java SDK: {java} ({'có' if (java / 'bin/java').is_file() else 'CHƯA CÓ'})")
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
    run([sys.executable, "-m", "unittest", "discover", "-s", "tests", "-p", "test_*.py"], "python-tests", timeout=60)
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


def audit_pack(engine: Path, pack: Path, prefix: str = "") -> None:
    if not pack.is_file():
        raise RuntimeError(f"Không tìm thấy PCK: {pack}")
    matched = re.search(r'^config/version="([^"]+)"$', (ROOT / "project.godot").read_text(), flags=re.MULTILINE)
    if not matched:
        raise RuntimeError("Project thiếu version để đối chiếu payload.")
    # Empty project root: source files must not satisfy missing exported resources.
    with tempfile.TemporaryDirectory(prefix="audit-runtime-", dir=BUILD) as temporary:
        output = run([str(engine), "--headless", "--path", temporary, "--main-pack", str(pack.resolve()),
                      "--script", str(ROOT / "tests/audit_export.gd"), "--log-file", str(REPORTS / f"{prefix}audit-pack-engine.log"),
                      "--", "--expected-version=" + matched.group(1)], prefix + "audit-pack", timeout=60)
        if "CITY EXPORT AUDIT: PASS" not in output:
            raise RuntimeError("Payload chưa qua kiểm tra nội dung export.")
        run([str(engine), "--headless", "--path", temporary, "--main-pack", str(pack.resolve()),
             "--log-file", str(REPORTS / f"{prefix}packaged-boot-engine.log"), "--quit-after", "10"], prefix + "packaged-boot", timeout=60)


def benchmark(engine: Path, frames: int) -> None:
    if not 60 <= frames <= 1800:
        raise RuntimeError("benchmark cần --frames từ 60 đến 1800.")
    run([str(engine), "--headless", "--path", str(ROOT), "--log-file",
         str(REPORTS / "import-engine.log"), "--import"], "import")
    directory = BUILD / "evidence/performance" / f"run-{time.time_ns()}"
    output = run([str(engine), "--path", str(ROOT), "--rendering-method", "gl_compatibility",
                  "--disable-render-loop", "--log-file", str(REPORTS / "benchmark-engine.log"),
                  "res://scenes/performance_review.tscn", "--", f"--report-dir={directory}",
                  f"--frames={frames}"], "benchmark", timeout=300)
    if "CITY BENCHMARK: COMPLETE" not in output:
        raise RuntimeError("Benchmark chưa hoàn tất; không dùng kết quả dở dang.")
    report = json.loads((directory / "report.json").read_text())
    scenarios = report.get("scenarios", [])
    if len(scenarios) != 3 or any(s.get("samples") != frames or s.get("render_objects_peak_sampled", 0) <= 0
                                  or len(s.get("raw_samples_ms", [])) != frames for s in scenarios):
        raise RuntimeError("Báo cáo benchmark thiếu mẫu hoặc không có render thật.")
    for scenario in scenarios:
        print(f"{scenario['name']}: p50 {scenario['p50_ms']:.2f} ms; "
              f"p95 {scenario['p95_ms']:.2f} ms; max {scenario['max_ms']:.2f} ms")
    print(f"Báo cáo: {directory / 'report.json'}")
    print("Đây là chi phí update/render đồng bộ; chưa đo FPS hiển thị, RAM tiến trình hoặc nhiệt điện thoại.")


def prepare_template(archive: Path) -> None:
    target_dir = BUILD / "toolchain"
    target_dir.mkdir(parents=True, exist_ok=True)
    (BUILD / ".gdignore").touch()
    with zipfile.ZipFile(archive) as bundle:
        version_files = [name for name in bundle.namelist() if name in ("templates/version.txt", "version.txt")]
        if len(version_files) != 1 or not bundle.read(version_files[0]).decode().strip().startswith(VERSION_PREFIX):
            raise RuntimeError("Archive không khai báo đúng phiên bản Godot 4.6 stable.")
        for filename in ("ios.zip", "android_debug.apk", "android_release.apk", "macos.zip"):
            names = [name for name in bundle.namelist() if name in (f"templates/{filename}", filename)]
            if len(names) != 1:
                raise RuntimeError(f"TPZ thiếu hoặc trùng {filename}; dùng bộ templates chính thức.")
            target = target_dir / filename
            temporary = target.with_suffix(target.suffix + ".tmp")
            with bundle.open(names[0]) as source, temporary.open("wb") as destination:
                shutil.copyfileobj(source, destination)
            if not zipfile.is_zipfile(temporary):
                temporary.unlink()
                raise RuntimeError(f"Template không phải ZIP hợp lệ: {filename}")
            temporary.replace(target)
            print(f"Đã chuẩn bị template cục bộ: {target}")


def android_paths(sdk: str | None, java: str | None) -> tuple[Path, Path]:
    sdk_path = Path(sdk or os.environ.get("ANDROID_HOME") or os.environ.get("ANDROID_SDK_ROOT")
                    or str(Path.home() / "Library/Android/sdk")).expanduser().resolve()
    java_path = java or os.environ.get("JAVA_HOME")
    if not java_path and sys.platform == "darwin":
        found = subprocess.run(["/usr/libexec/java_home", "-v", "17"], text=True,
                               stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=15)
        if found.returncode == 0:
            java_path = found.stdout.strip()
    return sdk_path, Path(java_path or "/missing-java-sdk").expanduser().resolve()


def update_options(preset: str, index: int, values: dict[str, str | bool]) -> str:
    section = re.search(rf"(\[preset\.{index}\.options\]\n)(.*?)(?=\n\[preset\.|\Z)",
                        preset, flags=re.DOTALL)
    if not section:
        raise RuntimeError(f"Preset thiếu phần tùy chọn {index}.")
    options = section.group(2)
    for key, value in values.items():
        options, count = re.subn(rf"^{re.escape(key)}=.*$", lambda _: f"{key}={json.dumps(value)}",
                                 options, flags=re.MULTILINE)
        if count != 1:
            raise RuntimeError(f"Preset thiếu hoặc trùng tùy chọn: {key}")
    return preset[:section.start(2)] + options + preset[section.end(2):]


def stage_source(staging: Path) -> None:
    for source in ROOT.iterdir():
        if source.name in {".git", ".godot", "build", ".DS_Store", ".agents", ".codex", ".aws"}:
            continue
        if source.is_symlink():
            raise RuntimeError(f"Không copy symlink vào bản export: {source.name}")
        if source.is_dir():
            shutil.copytree(source, staging / source.name)
        else:
            shutil.copy2(source, staging / source.name)


def android_tool(sdk: Path, name: str) -> Path:
    candidates = sorted((sdk / "build-tools").glob("*/" + name),
                        key=lambda path: tuple(int(n) for n in re.findall(r"\d+", path.parent.name)))
    if not candidates:
        raise RuntimeError("Android SDK thiếu " + name)
    return candidates[-1]


def audit_android(apk: Path, sdk: Path) -> dict:
    if not apk.is_file():
        raise RuntimeError(f"Không tìm thấy APK: {apk}")
    aapt = android_tool(sdk, "aapt2")
    resources = run([str(aapt), "dump", "resources", str(apk)], "android-resource-table")
    missing = missing_files(apk, resources)
    if missing:
        raise RuntimeError("APK tham chiếu file tài nguyên không tồn tại: " + ", ".join(sorted(missing)))
    badging = run([str(aapt), "dump", "badging", str(apk)], "android-badging")
    if "no such path exists" in badging:
        raise RuntimeError("aapt2 phát hiện tài nguyên APK bị thiếu; xem android-badging.log")
    package = re.search(r"^package: name='([^']+)' versionCode='(\d+)' versionName='([^']+)'", badging, re.MULTILINE)
    if not package:
        raise RuntimeError("Không đọc được package/version của APK.")
    for icon in ["icon.xml", "themed_icon.xml"]:
        run([str(aapt), "dump", "xmltree", str(apk), "--file", "res/mipmap-anydpi-v26/" + icon],
            "android-" + icon.removesuffix(".xml"))
    report = {"package": package.group(1), "version_code": int(package.group(2)),
              "version_name": package.group(3), "resource_files": len(referenced_files(resources)),
              "missing_resource_files": [], "icon_binary_xml_valid": True}
    (REPORTS / "android-resource-audit.json").write_text(json.dumps(report, indent=2) + "\n")
    print(f"ANDROID RESOURCE CHECK: PASS · {report['resource_files']} resource files")
    return report


def export_android(engine: Path, template: Path, package: str, sdk: Path, java: Path) -> None:
    if not re.fullmatch(r"[a-z][a-z0-9_]*(?:\.[a-z][a-z0-9_]*)+", package):
        raise RuntimeError("Android package ID không hợp lệ; ví dụ com.example.citybuilder.")
    if not template.is_file() or not zipfile.is_zipfile(template):
        raise RuntimeError("Thiếu android_debug.apk. Chạy prepare-template với TPZ chính thức.")
    if not (sdk / "platform-tools/adb").is_file() or not (sdk / "build-tools").is_dir():
        raise RuntimeError("Thiếu Android SDK; truyền --android-sdk hoặc ANDROID_HOME.")
    if not (java / "bin/keytool").is_file():
        raise RuntimeError("Thiếu JDK 17; truyền --java-sdk hoặc JAVA_HOME.")
    # Keep editor settings and keys inside build/, without changing the user's editor.
    if not engine.is_relative_to(BUILD) or not (editor_data_path(engine).parent / "_sc_").is_file():
        raise RuntimeError("Build Android tự động cần Godot self-contained trong build/: "
                           "đặt _sc_ cạnh Godot.app trên macOS (xem docs/MOBILE_BUILD.md).")
    check(engine)
    settings = editor_data_path(engine) / "editor_settings-4.6.tres"
    if not settings.is_file():
        raise RuntimeError(f"Không tìm thấy editor settings cục bộ: {settings}")
    content = settings.read_text()
    for key, value in {"export/android/android_sdk_path": str(sdk),
                       "export/android/java_sdk_path": str(java)}.items():
        line = f"{key} = {json.dumps(value)}"
        if re.search(rf"^{re.escape(key)} =.*$", content, flags=re.MULTILINE):
            content = re.sub(rf"^{re.escape(key)} =.*$", lambda _: line, content, flags=re.MULTILINE)
        else:
            content += "\n" + line + "\n"
    settings.write_text(content)
    keystore = BUILD / "toolchain/android-debug.keystore"
    if not keystore.is_file():
        run([str(java / "bin/keytool"), "-genkeypair", "-keystore", str(keystore),
             "-storepass", "android", "-keypass", "android", "-alias", "androiddebugkey",
             "-dname", "CN=Android Debug,O=Android,C=US", "-keyalg", "RSA", "-keysize", "2048",
             "-validity", "10000", "-noprompt"], "android-debug-key")
    with tempfile.TemporaryDirectory(prefix="android-source-", dir=BUILD) as temporary:
        workspace = Path(temporary)
        staging = workspace / "source"
        staging.mkdir()
        stage_source(staging)
        preset = update_options((staging / "export_presets.cfg").read_text(), 3, {
            "package/unique_name": package, "custom_template/debug": str(template),
            "package/signed": False,
            "keystore/debug": str(keystore), "keystore/debug_user": "androiddebugkey",
            "keystore/debug_password": "android",
        })
        (staging / "export_presets.cfg").write_text(preset)
        destination = BUILD / "android/CityBuilder-debug.apk"
        destination.parent.mkdir(parents=True, exist_ok=True)
        unsigned = workspace / "export-unsigned.apk"
        repaired = workspace / "resource-complete.apk"
        aligned = workspace / "aligned.apk"
        signed = workspace / "signed.apk"
        run([str(engine), "--headless", "--path", str(staging), "--log-file",
             str(REPORTS / "android-export-engine.log"), "--export-debug", "Android", str(unsigned)],
            "export-android", timeout=300)
        with zipfile.ZipFile(unsigned) as apk:
            required = {"AndroidManifest.xml", "classes.dex", "lib/arm64-v8a/libgodot_android.so"}
            if not required.issubset(apk.namelist()):
                raise RuntimeError("APK thiếu manifest, DEX hoặc thư viện ARM64.")
            fixtures = [name for name in apk.namelist()
                        if "/tests/" in name or re.search(r"/[^/]*_review\.(?:tscn|gd|gdc)(?:\.remap)?$", name)]
            if fixtures:
                raise RuntimeError("APK còn chứa fixture kiểm thử: " + ", ".join(fixtures[:5]))
        aapt = android_tool(sdk, "aapt2")
        resources = run([str(aapt), "dump", "resources", str(unsigned)], "android-export-resource-table")
        template_resources = run([str(aapt), "dump", "resources", str(template)], "android-template-resource-table")
        restored = restore_themed_icon(unsigned, template, repaired, resources, template_resources)
        print("Android themed icon XML: " + ("restored from matching template before signing" if restored else "already complete"))
        zipalign = aapt.parent / "zipalign"
        signer = aapt.parent / "lib/apksigner.jar"
        if not zipalign.is_file() or not signer.is_file():
            raise RuntimeError("Android build-tools thiếu zipalign/apksigner.")
        run([str(zipalign), "-P", "16", "-f", "4", str(repaired), str(aligned)], "android-align")
        run([str(java / "bin/java"), "-jar", str(signer), "sign", "--ks", str(keystore),
             "--ks-key-alias", "androiddebugkey", "--ks-pass", "pass:android", "--key-pass", "pass:android",
             "--out", str(signed), str(aligned)], "android-sign")
        run([str(java / "bin/java"), "-jar", str(signer), "verify", "--verbose", str(signed)], "android-signature")
        run([str(zipalign), "-c", "-P", "16", "4", str(signed)], "android-alignment")
        report = audit_android(signed, sdk)
        expected_code = re.search(r"^version/code=(\d+)$", preset, re.MULTILINE)
        expected_name = re.search(r'^version/name="([^"]+)"$', preset, re.MULTILINE)
        if not expected_code or not expected_name or report["version_code"] != int(expected_code.group(1)) or report["version_name"] != expected_name.group(1) or report["package"] != package:
            raise RuntimeError("APK package/version không khớp preset; giữ lại artifact trước đó.")
        shutil.copy2(signed, destination)
    print(f"APK cài thử: {destination} (debug signing; chưa dành cho Google Play).")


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
    fingerprint = source_fingerprint()
    if engine.is_relative_to(BUILD) and (editor_data_path(engine).parent / "_sc_").is_file():
        installed = editor_data_path(engine) / "export_templates/4.6.stable/ios.zip"
        installed.parent.mkdir(parents=True, exist_ok=True)
        if not installed.is_file():
            shutil.copy2(template, installed)
    BUILD.mkdir(exist_ok=True)
    staging = Path(tempfile.mkdtemp(prefix="ios-source-", dir=BUILD))
    stage_source(staging)
    preset = (staging / "export_presets.cfg").read_text()
    preset = update_options(preset, 0, {"application/app_store_team_id": team,
                       "application/bundle_identifier": bundle,
                       "custom_template/debug": str(template),
                       "custom_template/release": str(template)})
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
    install_ios_lifecycle(destination.parent / "CityBuilder")
    audit_pack(engine, destination.with_suffix(".pck"))
    if source_fingerprint() != fingerprint:
        raise RuntimeError("Source thay đổi trong lúc export iOS; cần export lại trước khi chạy Simulator.")
    (destination.parent / "source-manifest.json").write_text(json.dumps({
        "source_sha256": fingerprint,
        "payload_sha256": hashlib.sha256(destination.with_suffix(".pck").read_bytes()).hexdigest(),
        "export_mode": "debug", "engine": VERSION_PREFIX, "bundle_id": bundle,
    }, indent=2) + "\n")
    print(f"Project iOS: {project}. Tiếp theo mở Xcode và chọn đích kiểm tra.")
    if unsigned:
        print("Đây là project kiểm tra biên dịch với bundle ID prototype; chưa có signing để cài iPhone/phân phối.")


def install_ios_lifecycle(source: Path) -> None:
    """Attach the foreground observer to the generated Xcode target."""
    marker = "// CityBuilder lifecycle\n"
    for name, code in {
        "dummy.swift": (ROOT / "native/ios_lifecycle.swift").read_text(),
        "dummy.cpp": 'extern "C" void city_watch_lifecycle();\n'
                     '__attribute__((constructor)) static void city_lifecycle() { city_watch_lifecycle(); }\n',
    }.items():
        path = source / name
        original = path.read_text().split(marker, 1)[0].rstrip()
        path.write_text(original + "\n\n" + marker + code)


def export_macos(engine: Path, template: Path) -> None:
    if sys.platform != "darwin":
        raise RuntimeError("Kiểm tra/chữ ký bản chơi Mac hiện cần chạy trên macOS.")
    if not template.is_file() or not zipfile.is_zipfile(template):
        raise RuntimeError("Thiếu macos.zip. Chạy prepare-template với TPZ Godot 4.6 stable.")
    check(engine)
    destination = BUILD / "macos" / f"playtest-{time.time_ns()}"
    destination.mkdir(parents=True)
    with tempfile.TemporaryDirectory(prefix="macos-source-", dir=BUILD) as temporary:
        workspace = Path(temporary)
        staging = workspace / "source"
        staging.mkdir()
        stage_source(staging)
        preset = update_options((staging / "export_presets.cfg").read_text(), 1, {
            "custom_template/debug": str(template), "custom_template/release": str(template)})
        (staging / "export_presets.cfg").write_text(preset)
        app = destination / "CityBuilder.app"
        run([str(engine), "--headless", "--path", str(staging), "--log-file",
             str(REPORTS / "macos-export-engine.log"), "--export-debug", "macOS Preview", str(app)],
            "export-macos", timeout=300)
        info = plistlib.loads((app / "Contents/Info.plist").read_bytes())
        version = re.search(r'^config/version="([^"]+)"$', (ROOT / "project.godot").read_text(), re.MULTILINE).group(1)
        options = re.search(r'\[preset\.1\.options\]\n(.*?)(?=\n\[preset\.|\Z)', preset, re.DOTALL).group(1)
        build = re.search(r'^application/version="([^"]+)"$', options, re.MULTILINE).group(1)
        if info.get("CFBundleShortVersionString") != version or info.get("CFBundleVersion") != build:
            raise RuntimeError("Phiên bản Plist của app Mac không khớp source/preset.")
        executable = app / "Contents/MacOS" / info["CFBundleExecutable"]
        architectures = run(["xcrun", "lipo", "-archs", str(executable)], "macos-architectures").split()
        if set(architectures) != {"arm64", "x86_64"} or not os.access(executable, os.X_OK):
            raise RuntimeError("App Mac thiếu executable Universal 2 hoặc quyền thực thi.")
        run(["codesign", "--verify", "--deep", "--strict", str(app)], "macos-signature")
        signature = run(["codesign", "--display", "--verbose=2", str(app)], "macos-signature-info")
        if "Signature=adhoc" not in signature:
            raise RuntimeError("Bản preview Mac phải dùng chữ ký ad-hoc cục bộ.")
        packs = list(app.rglob("*.pck"))
        if len(packs) != 1:
            raise RuntimeError("App Mac phải có đúng một PCK độc lập.")
        audit_pack(engine, packs[0], prefix="macos-")
        archive = workspace / f"CityBuilder-{version}-macos.zip"
        run(["ditto", "-c", "-k", "--sequesterRsrc", "--keepParent", str(app), str(archive)], "macos-archive")
        roundtrip = workspace / "roundtrip"
        run(["ditto", "-x", "-k", str(archive), str(roundtrip)], "macos-unpack")
        extracted = roundtrip / app.name
        run(["codesign", "--verify", "--deep", "--strict", str(extracted)], "macos-archive-signature")
        extracted_pack = extracted / packs[0].relative_to(app)
        if hashlib.sha256(extracted_pack.read_bytes()).digest() != hashlib.sha256(packs[0].read_bytes()).digest():
            raise RuntimeError("PCK thay đổi sau khi đóng/mở ZIP Mac.")
        empty = workspace / "empty-runtime"
        empty.mkdir()
        run([str(extracted / executable.relative_to(app)), "--headless", "--quit-after", "10",
             "--log-file", str(REPORTS / "macos-standalone-boot-engine.log"), "--",
             "--save-dir=" + str(workspace / "smoke-saves")], "macos-standalone-boot", timeout=60, cwd=empty)
        shared = destination.parent / archive.name
        archive.replace(shared)
        report = {"version": version, "build": build, "app": str(app.relative_to(ROOT)),
                  "bundle_id": info["CFBundleIdentifier"], "architectures": architectures,
                  "signature_verified": True, "signature_type": "ad-hoc", "notarized": False,
                  "payload_sha256": hashlib.sha256(packs[0].read_bytes()).hexdigest(),
                  "archive": str(shared.relative_to(ROOT)), "archive_sha256": hashlib.sha256(shared.read_bytes()).hexdigest(),
                  "archive_roundtrip_verified": True, "standalone_boot_without_source": True,
                  "native_ui_verified": False, "real_device_mobile_verified": False}
        (destination / "build-manifest.json").write_text(json.dumps(report, indent=2) + "\n")
        print(f"App Mac: {app}\nZIP chơi thử: {shared}\nManifest: {destination / 'build-manifest.json'}")
        print("Bản thử ad-hoc cục bộ; chưa có Developer ID/notarization cho phân phối rộng.")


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


def run_simulator(engine: Path, template: Path, device: str | None, timeout: int) -> None:
    from ios_simulator import bundle_identity, launch_simulator, prepare_qa_app

    payload = BUILD / "ios/CityBuilder.pck"
    manifest_path = BUILD / "ios/source-manifest.json"
    try:
        manifest = json.loads(manifest_path.read_text())
        fresh_export = (manifest.get("source_sha256") == source_fingerprint()
                        and manifest.get("payload_sha256") == hashlib.sha256(payload.read_bytes()).hexdigest()
                        and manifest.get("export_mode") == "debug" and manifest.get("engine") == VERSION_PREFIX)
    except (OSError, ValueError):
        fresh_export = False
    if not fresh_export:
        print("Đang chuẩn bị payload iOS khớp source hiện hành…", flush=True)
        export_ios(engine, template, "", "", unsigned=True)
    version = re.search(r'^config/version="([^"]+)"$', (ROOT / "project.godot").read_text(), re.MULTILINE).group(1)
    options = re.search(r'\[preset\.0\.options\]\n(.*?)(?=\n\[preset\.|\Z)', (ROOT / "export_presets.cfg").read_text(), re.DOTALL).group(1)
    build = re.search(r'^application/version="([^"]+)"$', options, re.MULTILINE).group(1)
    app = BUILD / "derived-iphonesimulator/Build/Products/Debug-iphonesimulator/CityBuilder.app"
    if not simulator_app_current(app, payload, version, build):
        compile_ios("iphonesimulator")
    if not simulator_app_current(app, payload, version, build):
        raise RuntimeError("App Simulator sau compile chưa khớp version/build/PCK hiện hành.")
    identity = hashlib.sha256((app / "Info.plist").read_bytes() + payload.read_bytes()
                              + (app / "CityBuilder").read_bytes()).hexdigest()[:20]
    qa_destination = BUILD / "ios-simulator-qa" / identity / "CityBuilderQA.app"
    source_identity = bundle_identity(app)
    expected_qa = {**source_identity, "bundle_id": source_identity["bundle_id"] + ".simulatorqa"}
    cache_valid = False
    if qa_destination.is_dir():
        try:
            cached = bundle_identity(qa_destination)
            cache_valid = all(cached.get(key) == value for key, value in expected_qa.items())
        except (OSError, ValueError, RuntimeError):
            cache_valid = False
    if not cache_valid:
        if qa_destination.exists():
            qa_destination = qa_destination.parent / f"CityBuilderQA-repair-{time.time_ns()}.app"
        prepare_qa_app(app, qa_destination)
    source_hash = json.loads(manifest_path.read_text()).get("source_sha256")

    def verify_source_unchanged() -> None:
        if source_fingerprint() != source_hash:
            raise RuntimeError("Source đã đổi trong lúc cài Simulator; payload hiện hành chưa được mở. Chạy lại để build mới.")

    verify_source_unchanged()
    report = launch_simulator(qa_destination, device=device, timeout=timeout,
                              before_launch=verify_source_unchanged)
    print(json.dumps(report, indent=2, ensure_ascii=False))
    if report.get("status") != "launched":
        raise RuntimeError("Chưa hoàn tất cài/mở app QA; xem manifest Simulator ở trên trước khi thử lại.")
    run(["open", "-a", "Simulator"], "open-simulator", timeout=30)
    print("Đã yêu cầu mở City Builder QA, dữ liệu tách khỏi app chơi thường. Cần quan sát menu trước khi nghiệm thu UI.")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=["doctor", "check", "benchmark", "audit-pack", "audit-android", "prepare-template", "export-macos", "export-android", "export-ios", "compile-ios", "run-simulator"])
    parser.add_argument("--godot")
    parser.add_argument("--frames", type=int, default=300, help="Số mẫu mỗi cảnh benchmark, 60–1800 (mặc định 300)")
    parser.add_argument("--pack", type=Path, help="PCK đã export để kiểm tra version, gameplay và loại trừ fixture")
    parser.add_argument("--apk", type=Path, help="APK cần audit tài nguyên, mặc định build/android/CityBuilder-debug.apk")
    parser.add_argument("--template", help="Đường dẫn ios.zip của Godot 4.6 stable")
    parser.add_argument("--archive", type=Path, help="Bộ export_templates.tpz chính thức")
    parser.add_argument("--team-id", default=os.environ.get("CITY_APPLE_TEAM_ID", ""))
    parser.add_argument("--bundle-id", default=os.environ.get("CITY_BUNDLE_ID", ""))
    parser.add_argument("--android-sdk", help="Thư mục Android SDK (mặc định ANDROID_HOME hoặc ~/Library/Android/sdk)")
    parser.add_argument("--java-sdk", help="Thư mục JDK 17 (mặc định JAVA_HOME hoặc java_home -v 17)")
    parser.add_argument("--package-id", default=os.environ.get("CITY_ANDROID_PACKAGE_ID", "com.example.citybuilder"))
    parser.add_argument("--android-template", help="Đường dẫn android_debug.apk của Godot 4.6 stable")
    parser.add_argument("--macos-template", help="Đường dẫn macos.zip của Godot 4.6 stable")
    parser.add_argument("--unsigned", action="store_true", help="Chỉ chuẩn bị project kiểm tra; không ký/phân phối và không yêu cầu Team ID")
    parser.add_argument("--sdk", choices=["iphonesimulator", "iphoneos"], default="iphonesimulator")
    parser.add_argument("--device", help="Tên hoặc UDID iPhone Simulator (mặc định ưu tiên iPhone đang boot)")
    parser.add_argument("--simulator-timeout", type=int, default=240, help="Deadline boot/cài/mở Simulator, 10–1800 giây")
    args = parser.parse_args()
    try:
        if args.command == "audit-android":
            sdk, _ = android_paths(args.android_sdk, args.java_sdk)
            audit_android((args.apk or BUILD / "android/CityBuilder-debug.apk").resolve(), sdk)
            return 0
        if args.command == "prepare-template":
            if not args.archive:
                parser.error("prepare-template cần --archive /đường/dẫn/export_templates.tpz")
            prepare_template(args.archive)
            return 0
        if args.command == "compile-ios":
            compile_ios(args.sdk)
            return 0
        if args.command == "run-simulator" and not 10 <= args.simulator_timeout <= 1800:
            parser.error("--simulator-timeout phải từ 10 đến 1800 giây")
        engine = engine_path(args.godot)
        version = subprocess.check_output([str(engine), "--version"], text=True).strip()
        if not version.startswith(VERSION_PREFIX):
            raise RuntimeError(f"Cần {VERSION_PREFIX}; executable hiện tại là {version}.")
        template = template_path(args.template)
        if args.command == "doctor":
            doctor(engine, template)
        elif args.command == "check":
            check(engine)
        elif args.command == "benchmark":
            benchmark(engine, args.frames)
        elif args.command == "audit-pack":
            if not args.pack:
                parser.error("audit-pack cần --pack /đường/dẫn/CityBuilder.pck")
            audit_pack(engine, args.pack)
        elif args.command == "export-android":
            sdk, java = android_paths(args.android_sdk, args.java_sdk)
            export_android(engine, template_path(args.android_template, "android_debug.apk"), args.package_id, sdk, java)
        elif args.command == "export-macos":
            export_macos(engine, template_path(args.macos_template, "macos.zip"))
        elif args.command == "run-simulator":
            run_simulator(engine, template, args.device, args.simulator_timeout)
        else:
            export_ios(engine, template, args.team_id, args.bundle_id, args.unsigned)
        return 0
    except (RuntimeError, OSError, subprocess.SubprocessError, zipfile.BadZipFile) as error:
        print(f"DỪNG: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
