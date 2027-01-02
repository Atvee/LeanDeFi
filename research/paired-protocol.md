# Paired verification protocol

## Questions fixed before measurement

Does repeating the same checks within one checkout reproduce the exact translation, proof inventory, allowed dependencies and test outcomes? How much time is spent in setup, testing and verification? Where do architecture or installation differences prevent replication?

Use one revision, clean tracked sources and the two thread limits in the Makefile. Start with a fresh checkout, no project build trees and no restored project cache. Keep the same host and checkout for both timed passes. Retain each stage log, wall time, CPU counters and raw maximum RSS reading. Record host architecture, available disk before each pass, hardware model when reported, physical memory visible to the job and dependency pins. Distinguish a hosted virtual machine from a personally controlled host.

The first pass includes setup. Both passes run formatting, lint, build, tests, documentation, fresh extraction, Lean checking, axiom and registry validation and the release arithmetic benchmark. The six shared check stages exclude setup and benchmarking. Sum only those six times when describing the paired difference. Treat compiler installations, package downloads and caches outside the checkout as uncontrolled. Translation during setup can populate build paths before the first timed build. The benchmark discards one warm-up process before each set of 21 process samples.

Require the same checked-in translation, the same project theorem names and reported axiom sets, the same Rust test names and the same differential summaries on both passes. Preserve the LLBC hashes for investigation without assuming the intermediate format is byte-stable across hosts. Require successful return codes and a clean Git worktree at the start and end. Any unexplained mismatch invalidates a pair.

This is a descriptive within-worker comparison. Two runs cannot establish a stable speedup, estimate variation between machines or attribute a change to a particular cache. Do not pool repeats into the count of distinct tested cases. The separate CI workflow runs the mutation controls. Developer time and independent review require separate observations.

## Second run

Preserve the first run as a pilot. The next revision adds an elaboration check and reads the generated definition names and explicit top-level hypotheses out of Lean. Include their normalized JSON digest in the equality test. Record compiler versions and the platform bundle digest per pass. Require them to be stable within the pair. Keep platform-specific target triples and archive digests separate across machines. An additional worker recounts both pairs from the raw stage records, checks the source and intermediate file digests against the translation reports and requires one Linux x86-64 and one Darwin ARM64 pair. Compare times only within a single revision.

## Instrumentation outside the timed runs

On the Linux test worker, use rustc instrumentation with the matching [LLVM tools](https://doc.rust-lang.org/rustc/instrument-coverage.html) and a temporary target directory. Exclude generated harnesses, test source, façades and examples from the source denominator. Include all four implementation files under `crates/ledger/src`. Obtain separate profiles for the Rust tests and for the seven Python reference drivers, plus their union. Keep the same test and example objects for all three LLVM exports. Require identical denominators per file and measure and check the elementary union bounds.

Report compiler-mapped lines and regions as covered over total. Report each suite's marginal contribution as the combined count minus the other suite's count. A hit says only that code was executed. It gives no fraction of inputs checked, no branch count and no direct evidence that a return value was asserted. No benchmark uses the instrumented binaries.
