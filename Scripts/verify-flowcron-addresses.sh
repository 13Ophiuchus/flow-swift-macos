#!/usr/bin/env bash
set -euo pipefail
fail=0
check() {
  local net=$1 host=$2 addr=$3; shift 3
  local body
  body=$(curl -fsS "https://$host/v1/accounts/$addr?expand=contracts")
  for c in "$@"; do
    if grep -q "\"$c\"" <<<"$body"; then echo "OK   $net $addr has $c"
    else echo "FAIL $net $addr missing $c"; fail=1; fi
  done
}
check testnet rest-testnet.onflow.org 0x5cbfdec870ee216d FlowCron FlowCronUtils
check mainnet rest-mainnet.onflow.org 0x6dec6e64a13b881e FlowCron FlowCronUtils
check testnet rest-testnet.onflow.org 0x8c5303eaa26202d6 FlowTransactionScheduler FlowTransactionSchedulerUtils
check mainnet rest-mainnet.onflow.org 0xe467b9dd11fa00df FlowTransactionScheduler FlowTransactionSchedulerUtils
exit $fail
