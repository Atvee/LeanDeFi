"""Translate only the actual Cargo ledger library. Reject stale and incomplete output."""
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess as sp
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
BIN = ROOT / ".tools/aeneas"
OUT = ROOT / "verification/LeanDeFi/Generated"
EVIDENCE = ROOT / "evidence"
SRC = ROOT / "crates/ledger"
EVIDENCE.mkdir(exist_ok=True)


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def extract(work):
    work.mkdir()
    llbc = work / "ledger.llbc"
    names = re.findall(r"^pub fn (\w+)", (SRC / "src/lib.rs").read_text(), re.M)
    if not names:
        raise SystemExit("No public ledger functions")
    roots = [f"--start-from=crate::{name}" for name in names]
    roots.extend(["--start-from=crate::pool", "--start-from=crate::vault", "--start-from=crate::positions"])
    sp.run([BIN / "charon", "cargo", "--preset=aeneas", "--sysroot=default", *roots,
            f"--dest-file={llbc}", "--", "--lib", "--locked"], cwd=SRC, check=True)
    sp.run([BIN / "aeneas", "-backend", "lean", llbc, "-dest", work,
            "-namespace", "Ledger"], cwd=ROOT, check=True)
    files = list(work.rglob("*.lean"))
    if len(files) != 1:
        raise SystemExit(f"Expected one closed Lean module, got {files}")
    raw = files[0].read_text()
    for name in names:
        if not re.search(r"^def " + name + r"\b", raw, re.M):
            raise SystemExit(f"Missing definition {name}\n{raw[:5000]}")
    if re.search(r"\b(axiom|sorry|admit|opaque)\b", raw):
        print(raw)
        raise SystemExit("Unexpected stub in translated code")
    for module, struct in [("pool", "Pool"), ("vault", "Vault")]:
        src = SRC / f"src/{module}.rs"
        methods = re.findall(r"^    pub fn (\w+)", src.read_text(), re.M)
        for method in methods:
            symbol = f"{module}.{struct}.{method}"
            if not re.search(r"^def " + re.escape(symbol) + r"\b", raw, re.M):
                print(raw, flush=True)
                raise SystemExit(f"Missing generated method {symbol}")
    for method in re.findall(r"^pub fn (\w+)", (SRC / "src/positions.rs").read_text(), re.M):
        if not re.search(r"^def positions\." + method + r"\b", raw, re.M):
            print(raw, flush=True)
            raise SystemExit(f"Missing generated account operation {method}")
    return files[0], llbc


with TemporaryDirectory(dir=EVIDENCE) as temp:
    first, llbc = extract(Path(temp) / "first")
    second, _ = extract(Path(temp) / "second")
    if first.read_bytes() != second.read_bytes():
        raise SystemExit("The two generated modules differ")
    snapshot = ROOT / "verification/snapshots/Ledger.lean"
    if first.read_text().rstrip() != snapshot.read_text().rstrip():
        print(first.read_text(), flush=True)
        raise SystemExit("Review the generated change and update the translation snapshot.")
    OUT.mkdir(parents=True, exist_ok=True)
    dst = OUT / "Ledger.lean"
    shutil.copyfile(first, dst)
    print(dst.read_text(), flush=True)
    data = {"source_sha256": digest(SRC / "src/lib.rs"), "pool_sha256": digest(SRC / "src/pool.rs"),
            "vault_sha256": digest(SRC / "src/vault.rs"),
            "positions_sha256": digest(SRC / "src/positions.rs"),
            "llbc_sha256": digest(llbc),
            "generated_sha256": digest(dst), "identical_translations": 2}
    (EVIDENCE / "translation.json").write_text(json.dumps(data, indent=2) + "\n")
    shutil.copyfile(llbc, EVIDENCE / "ledger.llbc")
