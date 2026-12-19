from pathlib import Path
import importlib.util
import unittest

SPEC = importlib.util.spec_from_file_location("load_metrics", Path(__file__).resolve().parents[1] / "scripts/load_metrics.py")
metrics = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(metrics)


def batch(seconds, start=100):
    return dict(event="frames", us=seconds * 1000000, unix=start + seconds,
                frame_us=[20000] * 50 * seconds, sim=True, motion=True,
                cars=6, walkers=12, population=200, zoom=90)


class LoadMetricsTests(unittest.TestCase):
    def test_checkpoint_dispatch_and_stall_are_separate(self):
        events = [dict(event="open"), batch(60),
                  dict(event="save", ok=True, dispatch_us=320, total_us=90000),
                  dict(event="stall", gap_us=60000, saving=False)]
        result = metrics.analyze(events, [])
        self.assertEqual(result["checkpoint_timing"]["dispatch_max_ms"], .32)
        self.assertEqual(result["checkpoint_timing"]["completion_max_ms"], 90)
        self.assertEqual(result["stalls_logged"], 1)
        self.assertEqual(result["stalls_with_writer"], 0)

    def test_requires_end_marker_and_excludes_samples_outside_session(self):
        events = [dict(event="open"), batch(1200)]
        samples = [dict(unix_seconds=t, footprint_bytes=str(t * 1048576), thermal_state="1")
                   for t in (98, 102, 1302)]
        result = metrics.analyze(events, samples)
        self.assertFalse(result["complete"])
        events.append(dict(event="done", matches=True, saved=True))
        self.assertFalse(metrics.analyze(events, samples)["complete"])
        samples = [dict(unix_seconds=t, footprint_bytes=str(102 * 1048576), thermal_state="1")
                   for t in range(101, 1300, 2)]
        result = metrics.analyze(events, samples)
        self.assertTrue(result["complete"] and result["final_save_matches"])
        self.assertEqual(len(result["minutes"]), 20)
        self.assertEqual(result["overall"]["thermal"], {"fair": 600})
        self.assertEqual(result["overall"]["peak_mib"], 102)
        self.assertEqual(result["overall"]["draws_per_second"], 50)

    def test_resume_restarts_duration(self):
        events = [dict(event="open"), batch(1199), dict(event="pause"),
                  dict(event="return"), batch(1, 1500)]
        result = metrics.analyze(events, [])
        self.assertEqual(result["restarts"], 1)
        self.assertEqual(result["overall"]["seconds"], 1)
        self.assertFalse(result["complete"])

    def test_missing_intervals_fail_closed(self):
        row = batch(60)
        row["frame_us"].pop()
        with self.assertRaises(ValueError):
            metrics.analyze([dict(event="open"), row], [])
