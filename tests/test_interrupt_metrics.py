import unittest

from scripts import interrupt_metrics as metrics


class InterruptTests(unittest.TestCase):
    def setUp(self):
        self.native = [dict(unix=t, event=name) for t, name in [
            (2, metrics.BACKGROUND), (8, metrics.FOREGROUND), (10, metrics.LOCK),
            (11, metrics.BACKGROUND), (30, metrics.FOREGROUND), (31, metrics.UNLOCK),
            (34, metrics.BACKGROUND)]]
        good = dict.fromkeys(metrics.CHECKS, True)
        self.events = [
            dict(unix=0, event="open", matches=True, pid=1),
            dict(unix=1, event="preview", pending=True),
            dict(unix=9, event="foreground", **good),
            dict(unix=9.5, event="preview", pending=True),
            dict(unix=32, event="foreground", **good),
        ]

    def test_trailing_background_is_reported_separately(self):
        report = metrics.analyze(self.events, self.native)
        self.assertTrue(report["passed"])
        self.assertTrue(report["pending"])
        self.assertEqual([c["locked"] for c in report["cycles"]], [False, True])

    def test_missing_report_cannot_borrow_next_resume(self):
        self.events.pop(2)
        self.assertFalse(metrics.analyze(self.events, self.native)["passed"])

    def test_requires_preview_and_recovery(self):
        for row, key in [(3, "pending"), (4, "saved"), (2, "canceled")]:
            events = [r.copy() for r in self.events]
            events[row][key] = False
            self.assertFalse(metrics.analyze(events, self.native)["passed"])

    def test_lock_requires_unlock(self):
        self.native.pop(5)
        self.assertFalse(metrics.analyze(self.events, self.native)["passed"])
