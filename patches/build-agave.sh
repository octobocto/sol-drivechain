#!/usr/bin/env bash
# Builds the three Agave binaries that no CLI release carries, from the branch
# `sol-drivechain` of the fork clankerino/agave. The branch holds one commit
# for each change that this chain needs, on top of anza-xyz/agave master.
#
# Only the peg may change the money supply:
#
# 1. Upstream hard-codes a 50 percent burn of every transaction fee. A burnt
#    fee destroys pegged Bitcoin. The burn goes to zero.
# 2. The genesis funds each vote account with a 160 SOL Validator Admission
#    Ticket reserve. The genesis deactivates SIMD-0357, so no ticket is ever
#    burnt, and the reserve would be money that no Bitcoin backs.
# 3. No feature account can turn on SIMD-0357 or the inflation features, and
#    the incinerator burns nothing.
#
# BMM pays the fees to eCash miners:
#
# 4. Every fee goes to the bridge treasury, not to the leader.
# 5. The crate `sol-drivechain-bmm` reads the active eCash chain from the
#    local enforcer. Before a `settle_bmm` or a `credit_deposits` runs, the
#    bank asks it for the answer of that eCash block, and it puts the answer
#    into the `BmmAnswer` account of the tx.
# 6. The validator takes `--bmm-enforcer-url`. The genesis holds the sidechain
#    slot, N, K, and L in the `BmmParams` account.
# 7. BMM checkpoints move the root. The RPC `finalized` commitment is the
#    newest root that BMM moved.
# 8. The RPC methods `bmmPublishPairs` and `bmmGetPairs` carry the pairs
#    (bank hash, payee) between staked peers.
# 9. Each validator keeps the answer of each settle and credit in the file
#    `bmm-answers` of its ledger, and a replay at a start takes that answer.
#
# To move to a later Agave, rebase the branch on the new upstream commit,
# force-push it, raise AGAVE_COMMIT, and run this again.
set -euo pipefail

AGAVE_COMMIT="${AGAVE_COMMIT:-8b08fca9958a52e701327ad0baa50039747568bd}"
AGAVE_BRANCH="${AGAVE_BRANCH:-sol-drivechain}"
AGAVE_DIR="${AGAVE_DIR:-$HOME/src/agave}"
AGAVE_REPO="${AGAVE_REPO:-https://github.com/clankerino/agave.git}"

# Puts the checkout on the pin, with no local change left over.
#
# A CI cache restores `target/` on its own, so the directory can hold a build
# and no repository. The test names `.git`, and not the directory.
prepare_checkout() {
  if [ ! -d "$AGAVE_DIR/.git" ]; then
    mkdir -p "$AGAVE_DIR"
    git -C "$AGAVE_DIR" init -q
    git -C "$AGAVE_DIR" remote add origin "$AGAVE_REPO"
  fi
  git -C "$AGAVE_DIR" remote set-url origin "$AGAVE_REPO"
  # A failure here must stop the build, because a wrong commit gives a wrong
  # validator.
  git -C "$AGAVE_DIR" fetch --depth 1 --force origin "$AGAVE_COMMIT"
  git -C "$AGAVE_DIR" checkout -q --force -B "$AGAVE_BRANCH" FETCH_HEAD
}

prepare_checkout
cd "$AGAVE_DIR"
if [ "$(git rev-parse HEAD)" != "$AGAVE_COMMIT" ]; then
  echo "error: $AGAVE_BRANCH is commit $(git rev-parse HEAD), not $AGAVE_COMMIT." >&2
  exit 1
fi
echo "agave $AGAVE_BRANCH is commit $AGAVE_COMMIT"

cargo build --release --locked --bin solana-genesis --bin agave-validator --bin solana-faucet

echo
echo "solana-genesis   $AGAVE_DIR/target/release/solana-genesis"
echo "agave-validator  $AGAVE_DIR/target/release/agave-validator"
echo "solana-faucet    $AGAVE_DIR/target/release/solana-faucet"
