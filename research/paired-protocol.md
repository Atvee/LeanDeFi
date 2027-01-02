# Paired verification protocol

## Questions fixed before measurement

Does repeating the same checks within one checkout reproduce the exact translation, proof inventory, allowed dependencies and test outcomes? How much time is spent in setup, testing and verification? Where do architecture or installation differences prevent replication?

Use one revision, clean tracked sources and the two thread limits in the Makefile. Start with a fresh checkout, no project build trees and no restored project cache. Keep the same host and checkout for both timed passes. Retain each stage log, wall time, CPU counters and raw maximum RSS reading. Record host architecture, available disk before each pass, hardware model when reported, physical memory visible to the job and dependency pins. Distinguish a hosted virtual machine from a personally controlled host.

The first pass includes setup. Both passes run formatting, lint, build, tests, documentation, fresh extraction, Lean checking, axiom and registry validation and the release arithmetic benchmark. The six shared check stages exclude setup and benchmarking. Sum only those six times when describing the paired difference. Treat compiler installations, package downloads and caches outside the checkout as uncontrolled. Translation during setup can populate build paths before the first timed build. The benchmark discards one warm-up process before each set of 21 process samples.

Require the same checked-in translation, the same project theorem names and reported axiom sets, the same Rust test names and the same differential summaries on both passes. Preserve the LLBC hashes for investigation without assuming the intermediate format is byte-stable across hosts. Require successful return codes and a clean Git worktree at the start and end. Any unexplained mismatch invalidates a pair.

This is a descriptive within-worker comparison. Two runs cannot establish a stable speedup, estimate variation between machines or attribute a change to a particular cache. Do not pool repeats into the count of distinct tested cases. The separate CI workflow runs the mutation controls. Developer time and independent review require separate observations.
