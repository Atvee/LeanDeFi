# Research questions

**Main question.** What additional functional correctness evidence does Lean provide for bounded Rust financial primitives beyond a conventional test suite?

| Question | Observable outcome |
|---|---|
| How closely does generated execution follow ideal arithmetic? | Which theorems quantify over generated terms, including explicit failure cases? |
| What is the effect of rounding? | Residual in numerator units, exactness at divisibility and loss after round trip |
| Which Rust features carry translation cost? | Changes needed to expose pure functions, generated definitions, opaque dependencies and build failures |
| How expensive is maintenance? | Paired build and check durations, proof edits and developer minutes per specification change |
| Which assumptions remain external? | Per-operation assumptions and counterfactual changes to fees, authorization and balance behavior |

The study unit is one named operation with one explicit semantic contract. A long proof split into several lemmas is still one operation. A getter and a financial transition should be reported separately in any comparison.
