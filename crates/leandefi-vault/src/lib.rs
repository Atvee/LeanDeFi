#![forbid(unsafe_code)]
//! Aggregate accounting for synthetic units. Share authorization is an external precondition.
pub use ledger::{Action, Change, Vault, VaultError as Error};
