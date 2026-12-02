#!/usr/bin/env bash
# Exit codes: 1 API error, 2 usage, 3 domain not found, 4 unknown outcome.
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

domain="${1:-}"
if [[ -z "$domain" ]]; then
  echo "Usage: $0 <domain>" >&2
  echo "Example: $0 greatdomain1.info" >&2
  exit 2
fi

info="$(op_find_domain "$domain")" || exit 1
if [[ -z "$info" ]]; then
  echo "Domain was not found: $domain" >&2
  exit 3
fi
IFS=$'\t' read -r domain_id expires autorenew <<<"$info"

echo "Renewing $domain (id=$domain_id)"
status=0
op_api POST "/domains/$domain_id/renew" \
  -H "Content-Type: application/json" \
  -d '{"period": 1}' || status=$?

if [[ $status -eq 2 ]]; then
  echo "UNKNOWN OUTCOME: $domain may be renewed. Check its expiry date before you retry." >&2
  exit 4
fi
exit "$status"
