"""Exercise the report checker against measured data and single-field changes."""
from copy import deepcopy
import json
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
from compare_pairs import compare  # noqa: E402

ARCHIVE = ROOT / "research/replications/8048fc6"


class ReplicationTest(unittest.TestCase):
    def setUp(self):
        self.sample = json.loads((ARCHIVE / "linux.json").read_text())

    def test_saved_runs(self):
        for folder in sorted(ARCHIVE.parent.iterdir()):
            if not folder.is_dir():
                continue
            rows = [json.loads(p.read_text()) for p in sorted(folder.glob("*.json"))]
            with self.subTest(folder=folder.name):
                for row in rows:
                    self.assertTrue(row["revision"].startswith(folder.name))
                compare(rows)

    def test_common_stages_exclude_setup_and_benchmark(self):
        before, = compare([self.sample])
        self.sample["first"]["run"]["results"][0]["elapsed_ns"] += 1
        self.sample["first"]["run"]["results"][-1]["elapsed_ns"] += 2
        self.sample["repeat"]["run"]["results"][-1]["elapsed_ns"] += 3
        after, = compare([self.sample])
        self.assertEqual(before["first_ns"], after["first_ns"])
        self.assertEqual(before["repeat_ns"], after["repeat_ns"])
        self.assertEqual(before["setup_ns"] + 1, after["setup_ns"])

    def test_invalid_stage_or_identity(self):
        for path, value in [
            (("dirty",), True), (("completed",), False), (("revision",), "f" * 40),
            (("results", 1, "exit"), 1), (("results", 2, "stage"), "fmt"),
            (("results", 2, "elapsed_ns"), 0), (("presentBefore", "target"), False),
            (("threads", "LEAN_NUM_THREADS"), "9"), (("machine",), "other"),
        ]:
            with self.subTest(path=path):
                pair = deepcopy(self.sample)
                node = pair["repeat"]["run"]
                for key in path[:-1]:
                    node = node[key]
                node[path[-1]] = value
                with self.assertRaises(ValueError):
                    compare([pair])

    def test_same_counts_do_not_establish_matching_results(self):
        for field in ("generated", "testNames", "referenceSummaries", "proofInventory", "pins"):
            with self.subTest(field=field):
                other = deepcopy(self.sample)
                for phase in ("first", "repeat"):
                    other[phase]["observations"][field] = "1" * 64
                compare([other])
                with self.assertRaisesRegex(ValueError, "Cross-host evidence mismatch"):
                    compare([self.sample, other])

    def test_corrupt_benchmark_or_totals(self):
        tampered = deepcopy(self.sample)
        tampered["first"]["benchmark"]["summary_ns"]["median"] += 1
        with self.assertRaises(ValueError):
            compare([tampered])
        for label in ("first", "repeat"):
            self.sample[label]["observations"]["comparisons"] += 1
        with self.assertRaises(ValueError):
            compare([self.sample])

    def test_contract_evidence_and_compilers_are_paired(self):
        for label in ("first", "repeat"):
            self.sample[label]["observations"]["contractInventory"] = "b" * 64
            self.sample[label]["tools"] = dict(rustc="stable", lean="version", extractor="nightly",
                                                bundle="e" * 64)
        compare([self.sample])
        other = deepcopy(self.sample)
        other["repeat"]["tools"]["rustc"] = "different"
        with self.assertRaisesRegex(ValueError, "Changed toolchain"):
            compare([other])
        for label in ("first", "repeat"):
            other[label]["tools"]["rustc"] = "stable"
            other[label]["observations"]["contractInventory"] = "d" * 64
        with self.assertRaisesRegex(ValueError, "Cross-host evidence"):
            compare([other, self.sample])
        del self.sample["repeat"]["tools"]
        with self.assertRaisesRegex(ValueError, "Missing tool"):
            compare([self.sample])

    def test_intermediate_digest_is_observed_separately(self):
        self.sample["repeat"]["llbc"] = "a" * 64
        result, = compare([self.sample])
        self.assertFalse(result["intermediate_identical"])


if __name__ == "__main__":
    unittest.main()
