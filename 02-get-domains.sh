#set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

resp="$(op_api GET '/domains?status=ACT')" || exit 1

# Output: domain autorenew expiration_date id (sorted by expiration_date asc)
jq -r '
  (.data.results // [])
  | sort_by(.expiration_date // "")
  | .[]
  | [
      (.id // ""),
      (.expiration_date // ""),
      (.autorenew // ""),
      ((.domain.name // "") + "." + (.domain.extension // ""))
    ]
  | @tsv
' <<<"$resp"
