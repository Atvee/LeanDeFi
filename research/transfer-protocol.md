# Transfer and backing experiment

## Questions and acceptance criteria

1. A share transfer has no protocol cash flow. Does the new Rust operation implement exact holder-to-holder movement, including coincident indices? Specify both endpoint checks, sufficient funds, error priority and preservation of every other balance. Prove that the checked destination cannot overflow on an initially reconciled book.
2. Show that arbitrary finite pool and vault histories retain reconciliation with transfers interleaved. A refusal retains the original book. A pool transfer cannot assign its locked share.
3. For a nonempty vault with assets A and supply S, compare backing using cross multiplication. Prove the sign and strict upper bound of the rounding residual for all four successful actions. Show nondecrease through mixed generated calls while supply stays positive. Exercise a complete exit followed by fresh initialization to test the need for this assumption.
4. Compare all state fields, returned amounts and errors with an independent exact reference. Vary the Rust code in disposable copies to distinguish accurate recipient selection from mere conservation. Record commands, observed outcomes and the verification boundary.

## Transfer policy

Both indices are validated before insufficient funds can be reported. Unknown indices return UnknownOwner even for a zero amount. A known sender must hold the requested quantity, including on self-transfers. Zero and funded self-transfers succeed unchanged. A checked destination credit uses the debited snapshot. Capacity is a defensive error for inconsistent books. Installation occurs only on full success. The caller authenticates the sender. No token is moved externally.
