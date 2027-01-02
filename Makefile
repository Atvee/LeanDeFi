PYTHON ?= python3
export LEAN_NUM_THREADS ?= 2
export CARGO_BUILD_JOBS ?= 2

.PHONY: setup translate cache build test fmt proof-variation lint verify audit check benchmark simulate variations docs replicate pair reference coverage

setup:
	$(PYTHON) scripts/setup.py --extract-only
	$(MAKE) translate
	elan toolchain install "$(shell cat verification/lean-toolchain)"
	$(MAKE) cache

translate:
	$(PYTHON) scripts/translate.py

cache:
	cd verification && lake exe cache get Aeneas LeanDeFi

build:
	cargo build --workspace --locked --all-targets

test:
	cargo test --workspace --locked
	$(MAKE) reference

reference:
	$(PYTHON) tests/differential.py
	$(PYTHON) tests/quotes.py
	$(PYTHON) tests/liquidity.py
	$(PYTHON) tests/limits.py
	$(PYTHON) tests/vault.py
	$(PYTHON) tests/ownership.py
	$(PYTHON) tests/entitlements.py

fmt:
	cargo fmt --all -- --check

lint:
	cargo clippy --workspace --all-targets --locked -- -D warnings

verify: translate
	$(PYTHON) scripts/check_lean.py
	$(MAKE) audit
	$(PYTHON) scripts/registry.py --check --evidence
	$(PYTHON) scripts/review.py

audit:
	$(PYTHON) scripts/audit.py

check:
	$(PYTHON) scripts/replicate.py

replicate:
	$(PYTHON) scripts/replicate.py --full

pair:
	$(PYTHON) scripts/pair.py

coverage:
	$(PYTHON) scripts/coverage_study.py

benchmark:
	$(PYTHON) scripts/benchmark.py

simulate:
	cargo run --locked -p leandefi-math --example settle
	cargo run --locked -p leandefi-amm --example pool

proof-variation:
	$(PYTHON) tests/proof_variation.py

variations:
	$(PYTHON) tests/variations.py

docs:
	$(PYTHON) tests/test_replication.py
	$(PYTHON) scripts/registry.py --check
	$(PYTHON) scripts/observations.py research/evidence/*.json
	RUSTDOCFLAGS="-D warnings" cargo doc --no-deps --locked --workspace
