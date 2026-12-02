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
[[ -n "$resp" ]] || resp='{"desc": "no response from the API"}'

OP_TOKEN="$(jq -r '.data.token // empty' <<<"$resp" 2>/dev/null)"

if [[ -z "${OP_TOKEN:-}" ]]; then
  echo "Login failed: $(jq -r '"code \(.code // "none"): \(.desc // "no description")"' <<<"$resp" 2>/dev/null || echo "unexpected response")" >&2
  unset resp OP_TOKEN
  # This file is meant to be sourced: "exit" would close the user's shell.
  return 1 2>/dev/null || exit 1
fi

unset resp
export OP_TOKEN
echo "Login OK. OP_TOKEN is set."
