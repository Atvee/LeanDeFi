//! Indexed synthetic share accounts. The caller authenticates the supplied owner.
//! Aggregate financial refusals precede account checks. Install a complete success only.
use crate::{credit, debit, Action, Order, Owned, Pool, PositionError, Side, Vault, LOCKED};

/// Read an independent copy without exposing mutable access to either component.
pub fn snapshot<T, const N: usize>(book: Owned<T, N>) -> (T, [u64; N]) {
    (book.state, book.balances)
}

fn post<const N: usize>(
    mut balances: [u64; N],
    owner: usize,
    amount: u64,
    mint: bool,
) -> Result<[u64; N], PositionError> {
    if owner >= N {
        return Err(PositionError::UnknownOwner);
    }
    let old = balances[owner];
    if mint {
        match credit(old, amount) {
            Some(next) => balances[owner] = next,
            None => return Err(PositionError::Capacity),
        }
    } else {
        match debit(old, amount) {
            Some(next) => balances[owner] = next,
            None => return Err(PositionError::InsufficientShares),
        }
    }
    Ok(balances)
}

/// The permanent locked share has no owner and can never be spent.
pub fn open_pool<const N: usize>(
    x: u64,
    y: u64,
    fee: u64,
    founder: usize,
) -> Result<Owned<Pool, N>, PositionError> {
    let state = match Pool::new(x, y, fee) {
        Ok(p) => p,
        Err(e) => return Err(PositionError::Pool(e)),
    };
    let initial = match debit(state.shares, LOCKED) {
        Some(n) => n,
        None => return Err(PositionError::InsufficientShares),
    };
    match post([0; N], founder, initial, true) {
        Ok(balances) => Ok(Owned { state, balances }),
        Err(e) => Err(e),
    }
}

/// Return the updated snapshot and both contributions.
pub fn provide<const N: usize>(
    book: Owned<Pool, N>,
    owner: usize,
    mint: u64,
    max_x: u64,
    max_y: u64,
) -> Result<(Owned<Pool, N>, u64, u64), PositionError> {
    match book.state.deposit(mint, max_x, max_y) {
        Err(e) => Err(PositionError::Pool(e)),
        Ok((state, x, y)) => match post(book.balances, owner, mint, true) {
            Ok(balances) => Ok((Owned { state, balances }, x, y)),
            Err(e) => Err(e),
        },
    }
}

/// The requested burn must also fit the selected owner's balance.
pub fn remove<const N: usize>(
    book: Owned<Pool, N>,
    owner: usize,
    burn: u64,
) -> Result<(Owned<Pool, N>, u64, u64), PositionError> {
    match book.state.withdraw(burn) {
        Err(e) => Err(PositionError::Pool(e)),
        Ok((state, x, y)) => match post(book.balances, owner, burn, false) {
            Ok(balances) => Ok((Owned { state, balances }, x, y)),
            Err(e) => Err(e),
        },
    }
}

/// Return the new pool, gross input, exact payout and retained fee.
pub fn exchange<const N: usize>(
    book: Owned<Pool, N>,
    side: Side,
    order: Order,
) -> Result<(Owned<Pool, N>, u64, u64, u64), PositionError> {
    let result = match order {
        Order::Input(g, m) => book.state.swap(side, g, m),
        Order::Output(w, m) => book.state.exact_out(side, w, m),
    };
    match result {
        Err(e) => Err(PositionError::Pool(e)),
        Ok(fill) => Ok((
            Owned {
                state: fill.pool,
                balances: book.balances,
            },
            fill.input,
            fill.output,
            fill.fee,
        )),
    }
}

/// Start with an empty vault and no outstanding claims.
pub fn open_vault<const N: usize>() -> Owned<Vault, N> {
    Owned {
        state: Vault {
            assets: 0,
            shares: 0,
        },
        balances: [0; N],
    }
}

/// Settle the actual rounded share amount. Return assets and shares as positive magnitudes.
pub fn transact<const N: usize>(
    book: Owned<Vault, N>,
    owner: usize,
    action: Action,
) -> Result<(Owned<Vault, N>, u64, u64), PositionError> {
    let mint = match action {
        Action::Deposit(_) | Action::Mint(_) => true,
        Action::Withdraw(_) | Action::Redeem(_) => false,
    };
    match book.state.apply(action) {
        Err(e) => Err(PositionError::Vault(e)),
        Ok(c) => match post(book.balances, owner, c.shares, mint) {
            Err(e) => Err(e),
            Ok(balances) => Ok((
                Owned {
                    state: c.next,
                    balances,
                },
                c.assets,
                c.shares,
            )),
        },
    }
}

/// Explicit asset inflow without issuing shares. A live vault is required.
pub fn donate<const N: usize>(
    book: Owned<Vault, N>,
    amount: u64,
) -> Result<Owned<Vault, N>, PositionError> {
    if amount == 0 {
        return Err(PositionError::Vault(crate::VaultError::Dust));
    }
    if book.state.shares == 0 {
        return Err(PositionError::EmptyVault);
    }
    match credit(book.state.assets, amount) {
        None => Err(PositionError::Capacity),
        Some(assets) => Ok(Owned {
            state: Vault {
                assets,
                shares: book.state.shares,
            },
            balances: book.balances,
        }),
    }
}

/// Reassign funded shares between known slots, including zero and self-transfers.
#[expect(clippy::question_mark, reason = "Aeneas")]
pub fn transfer_shares<T, const N: usize>(
    book: Owned<T, N>,
    sender: usize,
    recipient: usize,
    amount: u64,
) -> Result<Owned<T, N>, PositionError> {
    if recipient >= N {
        return Err(PositionError::UnknownOwner);
    }
    let debited = match post(book.balances, sender, amount, false) {
        Ok(next) => next,
        Err(e) => return Err(e),
    };
    match post(debited, recipient, amount, true) {
        Ok(balances) => Ok(Owned {
            state: book.state,
            balances,
        }),
        Err(e) => Err(e),
    }
}

/// Redeem a holder's entire balance at this snapshot. Validate the index before
/// reading it. A known slot with a zero payout receives the vault's Dust error.
pub fn redeem_all<const N: usize>(
    book: Owned<Vault, N>,
    owner: usize,
) -> Result<(Owned<Vault, N>, u64, u64), PositionError> {
    if owner >= N {
        return Err(PositionError::UnknownOwner);
    }
    let held = book.balances[owner];
    transact(book, owner, Action::Redeem(held))
}
