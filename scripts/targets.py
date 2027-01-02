"""Canonical source and Aeneas names for the public registry."""

ROOTS = {
    "positions": ("crates/ledger/src/positions.rs", "Ledger.positions."),
    "ledger": ("crates/ledger/src/lib.rs", "Ledger."),
    "leandefi-vault": ("crates/ledger/src/vault.rs", "Ledger.vault.Vault."),
    "leandefi-amm": ("crates/ledger/src/pool.rs", "Ledger.pool.Pool."),
}


def targets(rows):
    return {"LeanDeFi." + r["rust_function"] + "_refines":
            ROOTS[r["component"]][1] + r["rust_function"]
            for r in rows if r["status"] == "implementation_refinement_proved"}
