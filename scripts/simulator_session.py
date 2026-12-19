"""Run SessionChecks in a disposable, separately identified Simulator build."""
import argparse
import json
import plistlib
import shutil
import subprocess
import tempfile
import time
from pathlib import Path

import build
from ios_simulator import launch_simulator, prepare_qa_app


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--device", required=True, help="Booted iPhone Simulator UDID")
    args = parser.parse_args()
    source = build.BUILD / "derived-iphonesimulator/Build/Products/Debug-iphonesimulator/CityBuilder.app"
    manifest = json.loads((build.BUILD / "ios/source-manifest.json").read_text())
    if build.source_fingerprint() != manifest["source_sha256"]:
        raise RuntimeError("Run scripts/build.py run-simulator first to refresh the app.")
    folder = Path(tempfile.mkdtemp(prefix="session-", dir=build.BUILD))
    staged = folder / "project"
    staged.mkdir()
    build.stage_source(staged)
    (staged / "tests/.gdignore").touch()
    for name in ("session_checks.gd", "simulator_session.gd"):
        shutil.copy2(staged / "tests" / name, staged / name)
    scene = staged / "session.tscn"
    scene.write_text('[gd_scene load_steps=2 format=3]\n[ext_resource type="Script" path="res://simulator_session.gd" id="1"]\n[node name="Session" type="Node"]\nscript = ExtResource("1")\n')
    project = staged / "project.godot"
    project.write_text(project.read_text().replace('run/main_scene="res://scenes/main.tscn"', 'run/main_scene="res://session.tscn"'))
    app = prepare_qa_app(source, folder / "CitySession.app")
    info = app / "Info.plist"
    settings = plistlib.loads(info.read_bytes())
    bundle = settings["CFBundleIdentifier"] + ".session"
    settings.update(CFBundleIdentifier=bundle, CFBundleDisplayName="City Session QA")
    info.write_bytes(plistlib.dumps(settings))
    engine = str(build.engine_path(None))
    build.run([engine, "--headless", "--path", str(staged), "--export-pack", "iOS",
               str(folder / "session.pck")], "session-export", timeout=240)
    shutil.copyfile(folder / "session.pck", app / "CityBuilder.pck")
    report = launch_simulator(app, device=args.device)
    print(report["manifest"], flush=True)
    container = subprocess.check_output(["xcrun", "simctl", "get_app_container", args.device, bundle, "data"],
                                        text=True, timeout=30).strip()
    output = Path(container) / "Documents" / f"session-{report['pid']}"
    evidence = Path(report["manifest"]).parent
    for _ in range(180):
        result = output / "result.json"
        if result.exists() and result.stat().st_size:
            break
        time.sleep(1)
    else:
        raise TimeoutError(f"No session result at {output}")
    shutil.copy2(result, evidence)
    shutil.copy2(output / "evidence/qa-stage-f/simulated-session.json", evidence)
    summary = json.loads(result.read_text())
    print(summary, flush=True)
    if summary["failures"] or not summary["passed"]:
        raise RuntimeError("Simulator session failed")


if __name__ == "__main__":
    main()
