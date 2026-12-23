"""A failed tool or an empty results file must never count as a pass."""
import subprocess, sys, tempfile, unittest
from pathlib import Path
from unittest.mock import patch

from scripts import check


class Tamarin(unittest.TestCase):
    def test_matrix(self):
        self.assertEqual(len(check.expectations()), 45)

    def test_unknown_variant(self):
        with tempfile.TemporaryDirectory() as tmp, patch.object(check, "OUT", Path(tmp)):
            with self.assertRaises(ValueError):
                check.tamarin(["TYPO"])

    def test_missing_matrix(self):
        with tempfile.TemporaryDirectory() as tmp, patch.object(check, "ROOT", Path(tmp)):
            with self.assertRaises(FileNotFoundError):
                check.expectations()

    def test_incomplete_or_duplicate(self):
        source = (check.ROOT / "scripts/expected.tsv").read_text()
        with tempfile.TemporaryDirectory() as tmp, patch.object(check, "ROOT", Path(tmp)):
            file = Path(tmp) / "scripts/expected.tsv"
            file.parent.mkdir()
            for content in ("", source.rsplit("\n", 2)[0], source + source):
                file.write_text(content)
                with self.assertRaises(ValueError):
                    check.expectations()

    def test_summary(self):
        row = "example (all-traces): verified (3 steps)\n"
        header = "summary of summaries:\n"
        expected = {"example": "verified"}
        self.assertEqual(check.parse_tamarin(header + row, expected), list(expected.items()))
        for text in ("", row, header, header + row * 2, header + row.replace("verified", "falsified"),
                     header + row.replace("verified", "analysis incomplete")):
            with self.assertRaises(ValueError):
                check.parse_tamarin(text, expected)


class Alloy(unittest.TestCase):
    def test_commands(self):
        self.assertEqual(len(check.commands()), 13)

    def test_receipt(self):
        receipt = {"commands": {"Example": {"overall": 6, "solution": [{}]}}}
        self.assertEqual(check.parse_alloy("Example", "6", "1", "SAT", receipt), "SAT")
        for text in ("", "UNSAT", "SAT failed"):
            with self.assertRaises(ValueError):
                check.parse_alloy("Example", "6", "1", text, receipt)
        with self.assertRaises(ValueError):
            check.parse_alloy("Other", "6", "1", "SAT", receipt)
        with self.assertRaises(ValueError):
            check.parse_alloy("Example", "4", "1", "SAT", receipt)

    def test_unsat(self):
        receipt = {"commands": {"Example": {"overall": 6}}}
        self.assertEqual(check.parse_alloy("Example", "6", "0", "UNSAT", receipt), "UNSAT")
        with self.assertRaises(ValueError):
            check.parse_alloy("Example", "6", "1", "UNSAT", receipt)


class Recordings(unittest.TestCase):
    def test_tamarin(self):
        lines = (check.ROOT / "docs/results/tamarin.txt").read_text().splitlines()
        self.assertEqual(len(lines), 45)
        actual = {(v, lemma): result for v, lemma, result in map(str.split, lines)}
        self.assertEqual(actual, check.expectations())

    def test_alloy(self):
        lines = (check.ROOT / "docs/results/alloy.txt").read_text().splitlines()
        expected = [[name, "SAT" if value == "1" else "UNSAT"] for name, _, value in check.commands()]
        self.assertEqual([line.split() for line in lines], expected)


class Runner(unittest.TestCase):
    def setUp(self):
        quiet = patch("builtins.print")
        quiet.start()
        self.addCleanup(quiet.stop)

    def test_failed_process(self):
        with tempfile.TemporaryDirectory() as tmp, self.assertRaises(ValueError):
            check.run([sys.executable, "-c", "import sys; print('SAT'); sys.exit(2)"], Path(tmp) / "failed.log")

    def test_timeout(self):
        with tempfile.TemporaryDirectory() as tmp, patch.dict("os.environ", TIMEOUT="0"):
            with self.assertRaises(subprocess.TimeoutExpired):
                check.run([sys.executable, "-c", "import time; time.sleep(1)"], Path(tmp) / "timeout.log")


if __name__ == "__main__":
    unittest.main()
