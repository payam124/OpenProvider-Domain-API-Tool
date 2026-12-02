# Shared helpers for the OpenProvider scripts. Source this file, do not run it.

OP_API_URL="https://api.openprovider.eu/v1beta"

if ! command -v jq >/dev/null 2>&1; then
  echo "jq is required. Install jq and re-run." >&2
  exit 2
fi

# op_api METHOD PATH [curl args...]
# Prints the response body on success, or an error on stderr.
# Returns:
#   0  HTTP 2xx and API code 0
#   1  the API rejected the request
#   2  unknown outcome (timeout, server error, unreadable response)
op_api() {
  local method="$1" path="$2" raw http body code desc
  shift 2

  if [[ -z "${OP_TOKEN:-}" ]]; then
    echo "OP_TOKEN is not set. Run: source ./01-auth.sh" >&2
    return 1
  fi

  if ! raw="$(
    curl -sS --connect-timeout 10 --max-time 60 -X "$method" \
      -H "Authorization: Bearer $OP_TOKEN" \
      -w '\n%{http_code}' \
      "$@" "$OP_API_URL$path"
  )"; then
    echo "No complete response from the API." >&2
    return 2
  fi

  # curl -w appends the HTTP status as the last line.
  http="${raw##*$'\n'}"
  body="${raw%$'\n'*}"
  code="$(jq -r '.code // empty' <<<"$body" 2>/dev/null)" || code=""

  # OpenProvider can report an error in "code" even with HTTP 200.
  if [[ "$http" == 2* && "$code" == "0" ]]; then
    printf '%s\n' "$body"
    return 0
  fi

  desc="$(jq -r '.desc // empty' <<<"$body" 2>/dev/null)" || desc=""
  echo "API error (HTTP $http, code ${code:-none}): ${desc:-no description}" >&2

  if [[ "$http" == 4* || ( "$http" == 2* && -n "$code" ) ]]; then
    return 1
  fi
  return 2
}

# op_find_domain FQDN
# Prints "id<TAB>expiration_date<TAB>autorenew" for an active domain, or
# nothing if there is no match. Returns the op_api status.
op_find_domain() {
  local fqdn="$1" resp

  # The API pattern matches the name without the extension, so send only the
  # first label (domain.com.br -> domain) and match the full name below.
  resp="$(
    op_api GET /domains -G \
      --data-urlencode "status=ACT" \
      --data-urlencode "limit=40" \
      --data-urlencode "domain_name_pattern=${fqdn%%.*}"
  )" || return

  jq -r --arg fqdn "$fqdn" '
    (.data.results // [])
    | map(select((.domain.name // "") + "." + (.domain.extension // "") == $fqdn))
    | .[0] // empty
    | [.id, (.expiration_date // "-"), (.autorenew // "-")]
    | @tsv
  ' <<<"$resp"
}

# op_confirm QUESTION
# Returns 0 only for "y" or "yes". Reads from the terminal, because stdin can
# hold the domain list.
op_confirm() {
  local answer
  if ! { : </dev/tty; } 2>/dev/null; then
    echo "No terminal for the confirmation. Use --yes to skip it." >&2
    return 1
  fi
  read -r -p "$1 [y/N] " answer </dev/tty || return 1
  [[ "$answer" =~ ^([yY]|[yY][eE][sS])$ ]]
}
