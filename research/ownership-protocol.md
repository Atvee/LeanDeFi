# Account ownership experiment

## Question

Can a proof of aggregate supply preservation alone distinguish a correct charge from a debit to the wrong holder? Moving a debit to another sufficiently funded account leaves the same total. A statement about the selected index is essential.

## Acceptance criteria

1. Link an indexed update in Rust to an unbounded list of natural balances. Check the exact modified entry, the unchanged entries, invalid indices and insufficient balances. No partial commit is allowed.
2. Give the creator exactly the initial circulating pool supply. Reconcile the full pool supply with the sum of balances plus one locked unit, and vault supply with the sum alone. Follow actual generated returns through finite histories.
3. Route both trade directions through the pool and all four actions through the vault. Determine the share debit from the rounded result, including on asset-denominated withdrawals. A positive donation to a nonempty vault can change its price but must leave all share balances unchanged.
4. Compare mixed synthetic histories to independent exact arithmetic. Include a change to the selected account or direction in a disposable Rust copy. Report the observed result of the Rust tests and of rechecking the Lean contract.
5. Keep authentication external. In this experiment an index names the account selected by an already authorized caller. It cannot establish the caller's identity.
