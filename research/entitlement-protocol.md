# Holder redemption experiment

## Questions and acceptance criteria

Can each holder exit a vault at their proportional share of current assets? When does the vault reject a request? Which effects come from rounding at one snapshot, subsequent redemptions, transfers or donations?

1. Specify a full holder exit using the balance at a known index. An out-of-range index returns UnknownOwner before accessing any balance. A valid slot with a zero floor payout returns Vault(Dust). Show when a positive balance rules this out. Return the exact assets, shares and new book on success.
2. Derive a strict rounding bound for one claim and a bound for the sum of simultaneous quotes at one state. Distinguish those quotes from the amounts realized by sequential exits. Prove that a fixed share balance cannot lose claim value during an interval of positive supply.
3. Relate the generated Rust operation to the existing generated vault transition. Use the existing caller policy of retaining the prior book on rejection. Reconcile total shares and show that unrelated accounts are unchanged. Cover the final redemption and a residual of one share.
4. Exercise all slots on common input books in an independent exact replay and check both aggregate and individual effects after each sequential exit. Test a change from share-denominated redemption to asset-denominated withdrawal on disposable Rust copies. Require it to reach the generated program and to fail in the designated contract.
5. Archive counts, dependencies and timing data only from a successful run of both jobs. Record the assumptions on external payment and authorization separately.
