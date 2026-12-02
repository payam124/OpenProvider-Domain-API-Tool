#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

domain="${1:-}"
if [[ -z "$domain" ]]; then
  echo "Usage: $0 <domain>" >&2
  echo "Example: $0 greatdomain1.info" >&2
  exit 2
fi

if [[ "$domain" != *.* ]]; then
  echo "Error: domain must contain at least one dot (e.g. example.com)" >&2
  exit 2
fi

info="$(op_find_domain "$domain")" || exit 1
domain_id="${info%%$'\t'*}"

if [[ -n "${domain_id:-}" ]]; then
  echo "$domain_id"
  exit 0
fi

# Not found: print 0 (useful for scripting).
echo 0
exit 0
