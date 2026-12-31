# Evaluation protocol

Freeze the Git revision and [tool versions](../versions.json). Report the runner architecture, OS image, CPU model, memory, thread limits and cache status. Store the initial and final versions of every changed claim. A colleague should be able to reproduce failures from one command and one seed.

1. Run `make build test`. Classify example tests, finite grids, state histories and black-box differential checks separately. Python Fraction computes exact expected results. Each mismatch reports a row and an input tuple. The Rust calculation is a separate process.
2. Run `make setup` once, then `make verify`. Retain source, LLBC and generated file digests, exact Lean version and theorem dependencies. Time setup separately. Verify that a missing translation or a mismatched snapshot fails the run.
3. Use `make variations`. Two isolated source copies change only a local arithmetic rule. The baseline must pass first, and each variation must compile before a test failure counts as a rejection. Do not interpret unrelated build failures as detections.
4. Run `make proof-variation` after a successful verification. This builds a disposable copy, changes the debit operation and extracts a fresh Lean module. Require the generated code to compile before checking the unchanged arithmetic contract. Count only the intended failed debit proof. Other errors fail the experiment. This is a single controlled observation, without a broader proof-mutation score.
5. Repeat `make benchmark` on a controlled host after warming up. Capture at least 20 independent process samples for a median, interquartile range and tail estimate. The included single-run observations are checks of the harness only.

The denominator for implementation refinement is the public-operation inventory in the registry. The numerator counts only entries with an explicit generated-program contract, including conditional contracts. Report each contract's domain alongside the count. Model properties cover mathematical definitions, even when similar Rust code appears in the same repository.

Tests observe selected executions and can expose discrepancies between implementations. A theorem universally quantifies its stated domain and still relies on the translation and abstraction relation. Neither kind of evidence measures financial safety in an adversarial market. No time sheet, random population sample or controlled comparison with other tools has been collected.
