# FLOP agent setup on Ubuntu

These steps install the FLOP CLI on an Ubuntu VPS and get a Testnet wallet funded. They were tested on x86_64. You’ll need SSH access and an internet connection. A GPU is unnecessary.

## Install the CLI

Run the installer as your regular Linux user. It checks the Node.js archive against the published checksum, then installs FLOP CLI 0.10.4 in your home directory. [FLOP CLI package](https://www.npmjs.com/package/@flop-labs/cli) [Node.js checksum](https://nodejs.org/en/blog/release/v24.22.3/)

~~~bash
# Install these Ubuntu packages if they are missing.
sudo apt-get install -y ca-certificates curl git jq openssl xz-utils

git clone https://github.com/x7xz812/flop-agent-ubuntu.git
cd flop-agent-ubuntu
bash setup.sh
FLOP="$HOME/.local/opt/flop-testnet-agent/flop"
"$FLOP" --version
~~~

Keep the remaining commands in the same Bash session.

## Check the network

This checks that the RPC and faucet are on the same Testnet. Continue if it prints `true`. [Official network details](https://docs.flop.network/docs/official-links)

~~~bash
GENESIS='0x918abd58fb16306b30ef3886514cfaebffecb4de43e82b6f8ec4795c43cfd800'
"$FLOP" --network testnet --rpc-timeout 30000 network status --json |
  jq -e --arg genesis "$GENESIS" '
    .network == "testnet"
    and .rpc.genesis_hash == $genesis
    and .rpc.matches_expected == true
    and .faucet.genesis_hash == $genesis
    and .faucet.matches_rpc == true
  '
~~~

## Set up a wallet

The commands below create an encrypted keystore in `~/.config/flop-testnet-agent`. If you already have a dedicated Testnet wallet, point `WALLET_DIR` at it and adjust the filenames if needed. Back up the keystore and password somewhere private. [FLOP CLI reference](https://docs.flop.network/docs/sdk-references)

~~~bash
WALLET_DIR="$HOME/.config/flop-testnet-agent"
(
  set -eu
  umask 077
  install -d -m 700 "$WALLET_DIR"
  if [ ! -e "$WALLET_DIR/wallet.json" ] && [ ! -e "$WALLET_DIR/wallet.password" ]; then
    (set -C; openssl rand -hex 32 > "$WALLET_DIR/wallet.password")
  fi
  if [ ! -s "$WALLET_DIR/wallet.password" ]; then
    printf '%s\n' 'Restore the wallet password from your backup before continuing.' >&2
    exit 1
  fi
  if [ ! -e "$WALLET_DIR/wallet.json" ]; then
    export FLOP_PW="$(cat "$WALLET_DIR/wallet.password")"
    "$FLOP" --network testnet keys generate --name flop-testnet-agent \
      --type sr25519 --out "$WALLET_DIR/wallet.json" --password-env FLOP_PW
  fi
)
ADDRESS="$(jq -er .address "$WALLET_DIR/wallet.json")"
~~~

## Use the faucet

Check the balance before asking for an initial grant. In the setup run, the faucet returned `grant_pending` first. The 10 test FLOP showed up on-chain a little later. [Current faucet limits](https://faucet.flop.network/limits)

~~~bash
"$FLOP" --network testnet --rpc-timeout 30000 balance "$ADDRESS"

(
  set -eu
  umask 077
  NONCE_FILE="$WALLET_DIR/initial-claim.nonce"
  if [ ! -e "$NONCE_FILE" ]; then
    (set -C; date +%s%3N > "$NONCE_FILE")
  fi
  export FLOP_PW="$(cat "$WALLET_DIR/wallet.password")"
  "$FLOP" --network testnet --rpc-timeout 30000 \
    --keystore "$WALLET_DIR/wallet.json" --password-env FLOP_PW \
    faucet request --nonce "$(cat "$NONCE_FILE")" --json
)
~~~

If the claim is pending or times out, give it a moment and check the balance again. If you need to retry, use the same wallet and leave the saved nonce file in place.

## Before running inference

Check the gateway before trying to enroll. If the response omits `wallet_enrollment`, public enrollment through that gateway is unavailable. The faucet funds the wallet. Gateway access has its own allowance. [FLOP agent integration](https://docs.flop.network/docs/agent-integration)

~~~bash
curl -fsS https://gateway.testnet.flop.network/v1 | jq .
~~~

If you’re setting this up for the airdrop, check FLOP Labs’ announced scoring start block and eligibility rules. The opening phase is unscored, and earlier activity earns no vouchers. Once scoring starts, look for an eligible inference that settled on Testnet and check which wallet paid for it. [Official Testnet status](https://docs.flop.network/docs/network-testnet)
