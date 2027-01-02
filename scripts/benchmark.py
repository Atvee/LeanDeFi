"""Measure the existing Rust loop in separate processes on one host."""
import json
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SAMPLES = 21
LINE = re.compile(r"operation=mul_div_down calls=1000000 elapsed_ns=(\d+)")


def build():
    result = subprocess.run(
        ["cargo", "build", "--locked", "--release", "-p", "leandefi-math",
         "--example", "bench", "--message-format=json"],
        cwd=ROOT, text=True, stdout=subprocess.PIPE, check=True,
    )
    records = [json.loads(line) for line in result.stdout.splitlines()]
    binary, = [r["executable"] for r in records if r.get("executable")
               and r["target"]["name"] == "bench" and "example" in r["target"]["kind"]]
    return binary


def measure(binary):
    output = subprocess.check_output([binary], cwd=ROOT, text=True).strip()
    match = LINE.fullmatch(output)
    if not match or int(match[1]) == 0:
        raise ValueError(f"Unexpected benchmark output {output!r}")
    return int(match[1])


def summary(values):
    if len(values) != SAMPLES:
        raise ValueError(f"Expected {SAMPLES} samples")
    ordered = sorted(values)

    def percentile(p):
        # Nearest rank, one-based. No interpolation or clock unit conversion.
        return ordered[(len(ordered) * p + 99) // 100 - 1]

    return dict(p25=percentile(25), median=percentile(50), p75=percentile(75),
                iqr=percentile(75) - percentile(25), p95=percentile(95))


if __name__ == "__main__":
    program = build()
    warmup = measure(program)
    times = [measure(program) for _ in range(SAMPLES)]
    report = dict(operation="mul_div_down", calls_per_sample=1_000_000,
                  warmup_ns=warmup, samples_ns=times, summary_ns=summary(times))
    print("Benchmark " + json.dumps(report, separators=(",", ":")))
