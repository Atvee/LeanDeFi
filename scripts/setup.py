"""Install the pinned Aeneas bundle and its compiler. Python 3.11+."""
import hashlib
import json
from pathlib import Path
import platform
import subprocess as sp
import sys
from tempfile import TemporaryDirectory
import tomllib

ROOT = Path(__file__).resolve().parents[1]
TOOLS = ROOT / ".tools"
VERSIONS = json.loads((ROOT / "versions.json").read_text())
PLATFORM = {"Darwin": "macos", "Linux": "linux"}[platform.system()]
ARCH = {"arm64": "aarch64", "aarch64": "aarch64", "x86_64": "x86_64"}[platform.machine()]


def run(*argv, cwd=ROOT):
    sp.run(argv, check=True, cwd=cwd)


def unpack(repo, release, name, target):
    pin = VERSIONS[release]
    expected = pin["assets"][name]
    url = f"https://github.com/{repo}/releases/download/{pin['tag']}/{name}"
    with TemporaryDirectory(dir=TOOLS) as temp:
        archive = Path(temp) / name
        run("curl", "-fsSL", "--retry", "4", "-o", archive, url)
        with archive.open("rb") as fp:
            digest = hashlib.file_digest(fp, "sha256").hexdigest()
        if digest != expected:
            raise SystemExit(f"SHA-256 mismatch for {name}")
        run("tar", "-xzf", archive, "-C", target)
        (target / ".digest").write_text(digest)


def install():
    TOOLS.mkdir(exist_ok=True)
    if sys.argv[1:] == ["--ci-elan"]:
        with TemporaryDirectory(dir=TOOLS) as temp:
            target = {"macos": "apple-darwin", "linux": "unknown-linux-gnu"}[PLATFORM]
            unpack("leanprover/elan", "elanRelease", f"elan-{ARCH}-{target}.tar.gz", Path(temp))
            run(Path(temp) / "elan-init", "-y", "--no-modify-path", "--default-toolchain", "none")
        return
    a = TOOLS / "aeneas"
    name = f"aeneas-{PLATFORM}-{ARCH}.tar.gz"
    if not a.exists():
        with TemporaryDirectory(dir=TOOLS) as temp:
            dest = Path(temp) / "tools"
            dest.mkdir()
            unpack("AeneasVerif/aeneas", "aeneasRelease", name, dest)
            dest.rename(a)
    if (a / ".digest").read_text() != VERSIONS["aeneasRelease"]["assets"][name]:
        raise SystemExit("Move the stale .tools/aeneas directory aside before upgrading.")
    if (a / "backends/lean/lean-toolchain").read_text().strip() != VERSIONS["lean"]:
        raise SystemExit("Lean backend mismatch")
    if tomllib.loads((a / "rust-toolchain").read_text())["toolchain"]["channel"] != VERSIONS["charonRust"]:
        raise SystemExit("Charon compiler mismatch")
    manifest = json.loads((a / "backends/lean/lake-manifest.json").read_text())
    pinned = json.loads((ROOT / "verification/lake-manifest.json").read_text())
    def revisions(data):
        return {p["name"]: p["rev"] for p in data["packages"] if p["type"] == "git"}
    if revisions(manifest) != revisions(pinned) or revisions(pinned)["mathlib"] != VERSIONS["mathlib"]:
        raise SystemExit("Lean dependency revision mismatch")
    run(a / "aeneas", "-version")
    run("rustup", "toolchain", "install", VERSIONS["charonRust"], "--profile", "minimal",
        "--component", "rustc-dev,llvm-tools,rust-src,miri")
    if sys.argv[1:] != ["--extract-only"]:
        run("elan", "toolchain", "install", VERSIONS["lean"])


if __name__ == "__main__":
    install()
