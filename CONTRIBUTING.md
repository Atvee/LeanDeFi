# Contributing

Keep each change reviewable as a transition from one contract to another. Start with a formula, the storage domain, units, rounding direction and all rejection conditions. For an invariant, say which transitions preserve it and give a counterexample to a stronger informal claim when one is known.

1. Add the executable change, an exact reference case, a boundary and a failure case. Keep generated code isolated.
2. If the ledger changes, run `make translate`. Review the printed generated diff against the Rust change before refreshing the snapshot. Never modify a generated body to make a proof pass.
3. Add the new theorem under the LeanDeFi namespace, on its own line beginning with `theorem`. Import each proof module in the root and add it in dependency order to the checker. Use named, reviewable lemmas.
4. Update [the registry](research/registry.json), run `python3 scripts/registry.py` and inspect the rendered table. A theorem about a mathematical model alone does not justify a refinement label.
5. Run `make check`, `make variations` and `make proof-variation`. Attach the commit, versions, failing case or seed and axiom report to a review. Keep measured results tied to a specific run.

Original contributions are under MIT. Preserve upstream provenance and licenses. Do not submit keys, live balances or external protocol code.
