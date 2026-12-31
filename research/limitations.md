# Limitations and external validity

- Charon and Aeneas are trusted to extract the intended semantics. Stable Rust executes the test suite. The extractor uses nightly. There is no binary equivalence proof across compiler versions.
- The audit examines project theorem declarations and transitive axiom dependencies. It cannot establish the adequacy of the specification, the authenticity of installed tools or soundness of the entire compiler stack.
- The seven generated functions are the implementation boundary. Widened multiply-divide, signed conversions, percentage and decimal helpers, fee selection, LP actions, inverse quotes and the vault action dispatcher have executable checks. Related model laws do not establish their full Rust semantics.
- Swap arithmetic proves success only on its stated input domain. Outside it, wrapper behavior relies on tests. The history relation permits no-ops, orientation reversals and constrained fills. It does not classify every caller rejection or admit LP changes.
- All assets are synthetic, fungible and transferred exactly. There is no participant ledger, real token, donation, fee-on-transfer, rebase, external callback, slippage adversary, market oracle or account authorization. The AMM and vault deliberately depart from production protocols.
- Proof effort and maintainability require repeated timed observations. CI runtime is not developer effort. The controlled variations are too few to compare defect detection rates. Coverage instrumentation and a Mac hardware run are outstanding.
