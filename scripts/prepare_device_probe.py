"""Stage an instrumented local iOS project. Never modify the regular export or sign it."""
import json
import shutil
import tempfile
from pathlib import Path

import build


def main():
    original = build.BUILD / "ios"
    manifest = json.loads((original / "source-manifest.json").read_text())
    if manifest["source_sha256"] != build.source_fingerprint() or manifest["export_mode"] != "debug":
        raise RuntimeError("Refresh the iOS Debug export first.")
    folder = Path(tempfile.mkdtemp(prefix="device-probe-", dir=build.BUILD))
    print(folder, flush=True)
    project = folder / "project"
    project.mkdir()
    build.stage_source(project)
    probe = project / "tests/device"
    shutil.copy2(probe / "frame_probe.gd", project / "frame_probe.gd")
    shutil.copy2(probe / "load_probe.gd", project / "load_probe.gd")
    config = project / "project.godot"
    config.write_text(config.read_text().replace("[autoload]", '[autoload]\nDeviceProbe="*res://frame_probe.gd"', 1))
    target = folder / "ios"
    shutil.copytree(original, target, ignore=shutil.ignore_patterns("source-manifest.json", "*.pck"))
    with (target / "CityBuilder/dummy.swift").open("a") as swift:
        swift.write("\n" + (probe / "metrics.swift").read_text())
    with (target / "CityBuilder/dummy.cpp").open("a") as cpp:
        cpp.write('\nextern "C" void city_begin_metrics();\n'
                  '__attribute__((constructor)) static void setup_city_metrics() { city_begin_metrics(); }\n')
    build.run([str(build.engine_path(None)), "--headless", "--path", str(project),
               "--export-pack", "iOS", str(target / "CityBuilder.pck")], "device-probe-export", timeout=240)
    build.audit_pack(build.engine_path(None), target / "CityBuilder.pck", "device-probe-")
    print(target / "CityBuilder.xcodeproj")


if __name__ == "__main__":
    main()
