#set -euo pipefail

if ! command -v jq >/dev/null 2>&1; then
  echo "jq is required for login. Install jq and re-run." >&2
  return 1 2>/dev/null || exit 1
fi

# jq encodes the credentials, so quotes and backslashes are safe. They go
# through the environment and stdin to keep them out of the process list.
resp="$(
  OP_USER="${OP_USER:-}" OP_PASS="${OP_PASS:-}" \
    jq -n '{username: env.OP_USER, password: env.OP_PASS, ip: "0.0.0.0"}' |
    curl -sS -X POST https://api.openprovider.eu/v1beta/auth/login \
      -H "Content-Type: application/json" \
      --data-binary @-
)"
echo "$resp"

OP_TOKEN="$(jq -r '.data.token // empty' <<<"$resp")"

if [[ -z "${OP_TOKEN:-}" ]]; then
  echo "Failed to extract token from response:" >&2
  echo "$resp" >&2
  exit 1
fi

export OP_TOKEN
echo "OP_TOKEN=$OP_TOKEN"
