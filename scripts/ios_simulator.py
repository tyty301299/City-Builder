"""Bounded, data-preserving iOS Simulator installation and launch.

A host install timeout is not proof that guest installation failed. Inspect the
actual installed bundle until the shared deadline; never enqueue a blind retry.
"""
from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import platform
import plistlib
import re
import shutil
import subprocess
import time
from typing import Callable, Optional


class SimulatorError(RuntimeError):
    def __init__(self, message: str, report: dict):
        super().__init__(message + " — " + report["manifest"])
        self.report = report


def _digest(path: Path) -> str:
    value = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            value.update(block)
    return value.hexdigest()


def bundle_identity(app: Path) -> dict:
    """Read the bundle, not its directory name or build log."""
    info = plistlib.loads((app / "Info.plist").read_bytes())
    executable_name = info.get("CFBundleExecutable", "")
    if not isinstance(executable_name, str) or Path(executable_name).name != executable_name or not executable_name:
        raise RuntimeError("App có CFBundleExecutable không hợp lệ.")
    executable = app / executable_name
    packs = list(app.rglob("*.pck"))
    if len(packs) != 1 or not executable.is_file():
        raise RuntimeError("App phải có executable và đúng một PCK.")
    required = ["CFBundleIdentifier", "CFBundleShortVersionString", "CFBundleVersion"]
    if any(not str(info.get(key, "")).strip() for key in required):
        raise RuntimeError("App thiếu bundle ID/version/build.")
    if "iPhoneSimulator" not in info.get("CFBundleSupportedPlatforms", []):
        raise RuntimeError("App không khai báo nền tảng iPhoneSimulator.")
    return {"bundle_id": str(info[required[0]]), "version": str(info[required[1]]),
            "build": str(info[required[2]]), "executable": executable_name,
            "executable_sha256": _digest(executable), "pck_sha256": _digest(packs[0])}


def _matches(actual: dict, expected: dict) -> bool:
    return all(actual.get(key) == expected[key] for key in
               ["bundle_id", "version", "build", "pck_sha256", "executable_sha256"])


def prepare_qa_app(source: Path, destination: Path) -> Path:
    """Clone an unsigned Simulator app into a separate app/data identity."""
    source, destination = Path(source).resolve(), Path(destination).resolve()
    if source == destination or source in destination.parents or destination in source.parents:
        raise ValueError("QA app phải tách khỏi source app.")
    identity = bundle_identity(source)
    if identity["bundle_id"].endswith(".simulatorqa"):
        raise ValueError("Source đã là QA app; không thêm bundle ID lần nữa.")
    if (source / "_CodeSignature").exists() or (source / "embedded.mobileprovision").exists():
        raise ValueError("Chỉ clone app Simulator chưa ký; không sửa app đã ký.")
    info = plistlib.loads((source / "Info.plist").read_bytes())
    info["CFBundleIdentifier"] = identity["bundle_id"] + ".simulatorqa"
    info["CFBundleDisplayName"] = "City Builder QA"
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copytree(source, destination)
    (destination / "Info.plist").write_bytes(plistlib.dumps(info))
    cloned = bundle_identity(destination)
    if any(cloned[key] != identity[key] for key in ["version", "build", "pck_sha256", "executable_sha256"]):
        raise RuntimeError("QA clone thay đổi executable hoặc PCK.")
    return destination


def launch_simulator(app: Path, *, device: Optional[str] = None,
                     qa_name: Optional[str] = None, timeout: int = 240,
                     evidence_root: Optional[Path] = None,
                     before_launch: Optional[Callable[[], None]] = None,
                     runner: Callable = subprocess.run,
                     clock: Callable = time.monotonic,
                     sleep: Callable = time.sleep) -> dict:
    """Install at most once, verify actual payload, then request a launch.

    Runner follows subprocess.run's interface. Return means simctl returned a
    PID, not that a menu rendered. No reset, erase, uninstall or terminate occurs.
    qa_name is a report label only. Use prepare_qa_app for separate QA storage;
    ordinary app launches preserve the existing application and data identity.
    """
    if not isinstance(timeout, int) or isinstance(timeout, bool) or not 10 <= timeout <= 1800:
        raise ValueError("timeout phải từ 10 đến 1800 giây.")
    if qa_name is not None and not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_-]{0,63}", qa_name):
        raise ValueError("Tên ô QA chỉ dùng chữ, số, dấu gạch; tối đa 64 ký tự.")
    app = Path(app).expanduser().resolve()
    root = Path(evidence_root or Path(__file__).resolve().parents[1] / "build/evidence/ios-simulator")
    directory = root / ("run-%d" % time.time_ns())
    directory.mkdir(parents=True)
    started = clock()
    deadline = started + timeout
    report = {"app": str(app), "status": "checking", "manifest": str((directory / "manifest.json").resolve()),
              "commands": [], "install_attempts": 0, "install_skipped": False,
              "install_host_timed_out": False, "launch_process_started": False,
              "menu_verified": False, "gameplay_verified": False,
              "qa_name": qa_name}

    def persist() -> None:
        report["elapsed_seconds"] = round(clock() - started, 3)
        Path(report["manifest"]).write_text(json.dumps(report, indent=2) + "\n")

    def call(arguments: list[str], limit: int = 30, env: Optional[dict] = None) -> dict:
        remaining = deadline - clock()
        if remaining <= 0:
            raise RuntimeError("Hết deadline kiểm tra Simulator; không tự cài lại.")
        budget = min(float(limit), remaining)
        index = len(report["commands"])
        record = {"arguments": arguments, "timeout_seconds": budget}
        try:
            result = runner(arguments, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            text=True, timeout=budget, env=env)
            output = result.stdout or ""
            record.update(returncode=result.returncode, timed_out=False)
        except subprocess.TimeoutExpired as error:
            output = error.stdout or ""
            record.update(returncode=None, timed_out=True)
        if isinstance(output, bytes):
            output = output.decode("utf-8", errors="replace")
        log = directory / ("command-%02d.log" % index)
        log.write_text(output)
        record["log"] = str(log.resolve())
        report["commands"].append(record)
        persist()
        return dict(record, output=output)

    def require(result: dict, label: str) -> str:
        if result["timed_out"] or result["returncode"] != 0:
            raise RuntimeError(label + ": xem log " + result["log"])
        return result["output"]

    def installed() -> Optional[dict]:
        result = call(["xcrun", "simctl", "get_app_container", udid, expected["bundle_id"], "app"])
        if result["returncode"] != 0 or result["timed_out"]:
            return None
        path = Path(result["output"].strip())
        try:
            identity = bundle_identity(path)
        except (OSError, ValueError, RuntimeError, plistlib.InvalidFileException) as error:
            report["last_bundle_read_error"] = str(error)
            return None
        report["installed_app"] = str(path)
        report["installed_identity"] = identity
        return identity

    try:
        expected = bundle_identity(app)
        report["expected"] = expected
        architectures = require(call(["xcrun", "lipo", "-archs", str(app / expected["executable"])]), "Đọc kiến trúc").split()
        host_arch = "arm64" if platform.machine() in ["arm64", "aarch64"] else "x86_64"
        if host_arch not in architectures:
            raise RuntimeError("Executable Simulator không hỗ trợ kiến trúc host " + host_arch)
        report["architectures"] = architectures
        devices = json.loads(require(call(["xcrun", "simctl", "list", "devices", "available", "--json"]), "Đọc Simulator"))
        choices = []
        for runtime, values in devices.get("devices", {}).items():
            for value in values:
                if value.get("isAvailable", True) and "iOS" in runtime and (
                        device in [value.get("udid"), value.get("name")] if device else value.get("name", "").startswith("iPhone")):
                    choices.append(dict(value, runtime=runtime))
        if not choices:
            raise RuntimeError("Không tìm thấy iPhone Simulator khả dụng phù hợp.")
        choices.sort(key=lambda value: (value.get("state") != "Booted", value.get("name", "")))
        if device and len(choices) != 1:
            raise RuntimeError("Tên Simulator không duy nhất; dùng UDID.")
        selected = choices[0]
        udid = selected["udid"]
        report["device"] = selected
        if selected.get("state") != "Booted":
            require(call(["xcrun", "simctl", "boot", udid]), "Boot Simulator")
        # Short observation calls share a total deadline, including cold boot.
        while True:
            result = call(["xcrun", "simctl", "bootstatus", udid, "-b"])
            if result["returncode"] == 0 and not result["timed_out"]:
                break
            if not result["timed_out"]:
                require(result, "Chờ Simulator")
        report["boot_verified"] = True
        actual = installed()
        if actual is not None and _matches(actual, expected):
            report["install_skipped"] = True
        else:
            report["install_attempts"] = 1
            result = call(["xcrun", "simctl", "install", udid, str(app)], limit=60)
            report["install_host_timed_out"] = result["timed_out"]
            report["install_returncode"] = result["returncode"]
            # Even a nonzero host response can race a completed guest install.
            while True:
                actual = installed()
                if actual is not None and _matches(actual, expected):
                    break
                if not result["timed_out"] and result["returncode"] != 0:
                    raise RuntimeError("Cài app thất bại và bundle thực chưa khớp; không tự cài lại.")
                remaining = deadline - clock()
                if remaining <= 0:
                    raise RuntimeError("Hết deadline chờ bundle đúng sau install; guest có thể vẫn cài. Đọc lại trước lần tiếp theo.")
                sleep(min(2.0, remaining))
        report["installed_payload_verified"] = True
        if before_launch is not None:
            before_launch()
        env = os.environ.copy()
        # Do not inherit a QA request from an unrelated parent process.
        env.pop("SIMCTL_CHILD_CITY_BUILDER_QA_SLOT", None)
        if expected["bundle_id"].endswith(".simulatorqa"):
            env["SIMCTL_CHILD_CITY_BUILDER_RENDER"] = "light"
            report["requested_render_profile"] = "light"
        report["stdout"] = str((directory / "app-stdout.log").resolve())
        report["stderr"] = str((directory / "app-stderr.log").resolve())
        output = require(call(["xcrun", "simctl", "launch", "--stdout=" + report["stdout"],
                               "--stderr=" + report["stderr"], udid, expected["bundle_id"]], env=env), "Mở app")
        match = re.search(r"^" + re.escape(expected["bundle_id"]) + r":\s*(\d+)\s*$", output, re.MULTILINE)
        if not match:
            raise RuntimeError("simctl không trả PID ứng dụng; chưa xác nhận launch.")
        report.update(status="launched", launch_process_started=True, pid=int(match.group(1)))
        persist()
        return report
    except (OSError, ValueError, RuntimeError, plistlib.InvalidFileException) as error:
        report.update(status="blocked", error=str(error))
        persist()
        raise SimulatorError(str(error), report) from error
