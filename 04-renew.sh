#!/usr/bin/env bash
# Exit codes: 1 API error, 2 usage, 3 domain not found, 4 unknown outcome,
# 5 cancelled.
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

usage() {
  echo "Usage: $0 [--dry-run | --yes] <domain>" >&2
  echo "Example: $0 greatdomain1.info" >&2
  exit 2
}

dry_run=0
yes=0
domain=""
for arg in "$@"; do
  case "$arg" in
    --dry-run) dry_run=1 ;;
    --yes) yes=1 ;;
    -*) usage ;;
    *) [[ -z "$domain" ]] || usage; domain="$arg" ;;
  esac
done
[[ -n "$domain" ]] || usage

info="$(op_find_domain "$domain")" || exit 1
if [[ -z "$info" ]]; then
  echo "Domain was not found: $domain" >&2
  exit 3
fi
IFS=$'\t' read -r domain_id expires autorenew <<<"$info"

echo "$domain: expires $expires, autorenew $autorenew"
if (( dry_run )); then
  echo "Dry run. Nothing was renewed."
  exit 0
fi
if (( ! yes )) && ! op_confirm "Renew $domain for 1 year?"; then
  echo "Cancelled. Nothing was renewed." >&2
  exit 5
fi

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
