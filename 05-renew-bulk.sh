#!/usr/bin/env bash
set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
renew_script="$SCRIPT_DIR/04-renew.sh"

source "$SCRIPT_DIR/lib.sh"

print_usage() {
  echo "Usage:" >&2
  echo "  $0 [--dry-run | --yes] domain1.tld domain2.tld ..." >&2
  echo "  $0 [--dry-run | --yes]   # then paste domains (one per line), end with Ctrl+D" >&2
  echo "  DEBUG=1 $0 ...  # print extra debug output" >&2
  echo "" >&2
  echo "Options:" >&2
  echo "  --dry-run  show the plan and stop" >&2
  echo "  --yes      renew without a confirmation prompt" >&2
  echo "" >&2
  echo "Notes:" >&2
  echo "  - Empty lines and lines starting with # are ignored." >&2
  echo "  - Ctrl+C stops the whole batch immediately." >&2
}

domains=()
dry_run=0
yes=0
for arg in "$@"; do
  case "$arg" in
    --dry-run) dry_run=1 ;;
    --yes) yes=1 ;;
    -*) print_usage; exit 2 ;;
    *) domains+=("$arg") ;;
  esac
done

if [[ ${#domains[@]} -eq 0 ]]; then
  # Paste-mode: read domains from stdin
  if [[ -t 0 ]]; then
    echo "Paste domains (one per line). Finish with Ctrl+D." >&2
  fi
  while IFS= read -r line; do
    # strip leading/trailing whitespace
    line="${line#"${line%%[![:space:]]*}"}"
    line="${line%"${line##*[![:space:]]}"}"
    [[ -z "$line" ]] && continue
    [[ "$line" == \#* ]] && continue
    domains+=("$line")
  done
fi

if [[ ${#domains[@]} -eq 0 ]]; then
  print_usage
  exit 2
fi

total=${#domains[@]}
ok=0
fail=0

# Look up every domain before the first renewal, so that a bad token or a typo
# shows up before any charge.
found=()
echo "Renewal plan (1 year each):"
for domain in "${domains[@]}"; do
  if ! info="$(op_find_domain "$domain")"; then
    echo "Lookup failed for $domain. Nothing was renewed." >&2
    exit 1
  fi
  if [[ -z "$info" ]]; then
    printf '  %-30s NOT FOUND, skipped\n' "$domain"
    ((fail++))
    continue
  fi
  IFS=$'\t' read -r _ expires autorenew <<<"$info"
  printf '  %-30s expires %s  autorenew %s\n' "$domain" "$expires" "$autorenew"
  found+=("$domain")
done

if [[ ${#found[@]} -eq 0 ]]; then
  echo "No domains to renew." >&2
  exit 1
fi
if (( dry_run )); then
  echo "Dry run. Nothing was renewed."
  exit 0
fi
if (( ! yes )) && ! op_confirm "Renew ${#found[@]} domain(s)?"; then
  echo "Cancelled. Nothing was renewed." >&2
  exit 5
fi

# Set the trap after the prompt, so that Ctrl+C at the prompt exits directly.
stop_now=0
on_int() {
  stop_now=1
  echo "" >&2
  echo "Interrupted (Ctrl+C). Stopping bulk renew." >&2
}
trap on_int INT

for i in "${!found[@]}"; do
  (( stop_now )) && exit 130

  domain="${found[$i]}"
  n=$((i + 1))
  echo "[$n/${#found[@]}] Renew: $domain"

  out="$(bash "$renew_script" --yes "$domain" 2>&1)"
  status=$?

  if [[ "${DEBUG:-0}" == "1" ]]; then
    echo "[$n/${#found[@]}] DEBUG: exit=$status output follows"
    printf '%s\n' "$out"
    echo "[$n/${#found[@]}] DEBUG: end output"
  fi

  if [[ $status -ne 0 ]]; then
    echo "[$n/${#found[@]}] ERROR (exit=$status): $domain" >&2
    [[ -n "$out" ]] && printf '%s\n' "$out" >&2
    ((fail++))
    continue
  fi

  [[ -n "$out" ]] && printf '%s\n' "$out"
  ((ok++))
done

echo "Done. ok=$ok failed=$fail total=$total"
if [[ $fail -ne 0 ]]; then
  exit 1
fi
exit 0
