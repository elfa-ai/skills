#!/usr/bin/env bash
# Make authenticated Elfa /v1 API calls from the command line.
#
# Authenticates with ELFA_API_KEY (x-elfa-api-key header) or
# ELFA_ACCESS_TOKEN (Authorization: Bearer header).
# Override the API origin with ELFA_BASE_URL (default: https://api.elfa.ai).
#
# Usage:
#   ./elfa_call.sh <endpoint> [options]

set -euo pipefail

BASE_URL="${ELFA_BASE_URL:-https://api.elfa.ai}"
BASE_URL="${BASE_URL%/}"

usage() {
  cat <<'EOF'
elfa_call.sh — Make authenticated Elfa /v1 API calls from the command line.

Authenticates with ELFA_API_KEY (x-elfa-api-key) or ELFA_ACCESS_TOKEN
(Authorization: Bearer). Set ELFA_BASE_URL to override https://api.elfa.ai
(HTTPS required except on localhost / 127.0.0.1 / [::1]).

Usage:
  ./elfa_call.sh <endpoint> [options]

Options:
  -q, --query <params>        URL-encoded query string (e.g. 'window=24h&assetClass=crypto&limit=10')
  -X, --method <METHOD>       HTTP method (default: GET, auto-set to POST with -d)
  -d, --data <json>           Request body (JSON, sent raw). Implies -X POST unless -X is given.
  -h, --help                  Show this help

Examples:
  # Check plan, credit balances, and spend by endpoint (free)
  ./elfa_call.sh /v1/account/usage

  # Resolve an asset or concept to its id before filtering events
  ./elfa_call.sh /v1/entities -q 'q=ETH&kind=asset&limit=5'
  ./elfa_call.sh /v1/entities -q 'ids=<uuid1>,<uuid2>'
  ./elfa_call.sh /v1/entities/trending -q 'window=24h&assetClass=crypto&limit=10'

  # Search deduplicated market events (POST for nested filters; percent-encode JSON filters for GET)
  ./elfa_call.sh /v1/events -q 'q=etf&limit=10'
  ./elfa_call.sh /v1/events -d '{"filter":{"and":[{"match":{"topics":["etf"],"minOrigins":3}},{"not":{"match":{"implication":"unclear"}}}]},"limit":10}'
  ./elfa_call.sh /v1/events/<event-id>

  # Poll incrementally for new events (empty page is free; pass nextCursor back as sinceCursor)
  ./elfa_call.sh /v1/events/feed -q 'limit=20'
  ./elfa_call.sh /v1/events/feed -q "filter=$(jq -rn --arg f '{"match":{"topics":["etf"]}}' '$f|@uri')&sinceCursor=<nextCursor>&limit=20"

  # Search raw source items (posts, articles, SEC filings)
  ./elfa_call.sh /v1/items/search -d '{"filter":{"or":[{"match":{"sources":["sec_filer"]}},{"match":{"query":"spot etf"}}]},"limit":10}'

  # Read storylines, arcs, and scheduled calendar entries
  ./elfa_call.sh /v1/storylines -q 'status=open&limit=10'
  ./elfa_call.sh /v1/storylines/<storyline-id>
  ./elfa_call.sh /v1/arcs -q 'status=active&limit=10'
  ./elfa_call.sh /v1/arcs/<arc-id>
  ./elfa_call.sh /v1/calendar -q 'from=2026-01-01T00:00:00Z&includeUndated=true&limit=20'
  ./elfa_call.sh /v1/calendar/<calendar-id>

  # Manage webhooks (write actions require webhooks:write; 1 credit per delivery/test)
  # Note: create and rotate-secret print signingSecret once — avoid logging stdout to shared transcripts.
  ./elfa_call.sh /v1/webhooks
  ./elfa_call.sh /v1/webhooks -d '{"name":"ETF alerts","url":"https://example.com/elfa-webhook","filter":{"match":{"topics":["etf"]}}}'
  ./elfa_call.sh /v1/webhooks/<id> -X PATCH -d '{"status":"paused"}'
  ./elfa_call.sh /v1/webhooks/<id>/test -X POST
  ./elfa_call.sh /v1/webhooks/<id>/rotate-secret -X POST
  ./elfa_call.sh /v1/webhooks/<id>/deliveries -q 'status=delivered&limit=20'
  ./elfa_call.sh /v1/webhooks/<id> -X DELETE

  # Stream real-time events via SSE (use curl -N directly; pass Last-Event-ID on reconnect)
  curl -NsS -H "x-elfa-api-key: $ELFA_API_KEY" "https://api.elfa.ai/v1/events/stream"
EOF
  exit 0
}

die() { echo "error: $1" >&2; exit 1; }

# Format JSON — prefer jq, fall back to python3
fmt_json() {
  if command -v jq &>/dev/null; then
    jq .
  elif command -v python3 &>/dev/null; then
    python3 -m json.tool
  else
    cat
  fi
}

# Parse arguments
METHOD="GET"
METHOD_SET=false
QUERY=""
BODY=""

[[ $# -eq 0 ]] && usage
[[ "$1" == "-h" || "$1" == "--help" ]] && usage

ENDPOINT="$1"; shift

while [[ $# -gt 0 ]]; do
  case "$1" in
    -X|--method)        [[ $# -lt 2 ]] && die "-X requires a value"; METHOD="$2"; METHOD_SET=true; shift 2 ;;
    -q|--query)         [[ $# -lt 2 ]] && die "-q requires a value"; QUERY="$2"; shift 2 ;;
    -d|--data)          [[ $# -lt 2 ]] && die "-d requires a value"; BODY="$2"; [[ "$METHOD_SET" == true ]] || METHOD="POST"; shift 2 ;;
    -h|--help)          usage ;;
    *)                  die "unknown option: $1" ;;
  esac
done

# Normalize method to uppercase (use tr for bash 3.x / macOS compat)
METHOD=$(printf '%s' "$METHOD" | tr '[:lower:]' '[:upper:]')

# Validate URL origin (require https:// without credentials; allow http:// only on loopback)
case "$BASE_URL" in
  *@*) die "ELFA_BASE_URL must not contain credentials" ;;
  https://*) ;;
  *)
    if [[ ! "$BASE_URL" =~ ^http://(127\.0\.0\.1|localhost|\[::1\])(:[0-9]+)?$ ]]; then
      die "ELFA_BASE_URL must use https:// (plain http:// is allowed only on loopback)"
    fi
    ;;
esac

# Validate endpoint
[[ "$ENDPOINT" == /* ]] || die "endpoint must start with / (e.g. /v1/account/usage)"
[[ "$ENDPOINT" == /v1/events/stream* ]] && die "/v1/events/stream is a long-lived SSE stream; call it directly with curl -N"

if [[ -z "${ELFA_API_KEY:-}" && -z "${ELFA_ACCESS_TOKEN:-}" ]]; then
  die "ELFA_API_KEY (or ELFA_ACCESS_TOKEN) is not set. Get a key at https://go.elfa.ai/claude-skills"
fi

# Build URL
URL="${BASE_URL}${ENDPOINT}"
[[ -n "$QUERY" ]] && URL="${URL}?${QUERY}"

# Build curl args (--globoff prevents {} in query strings from breaking curl;
# pass auth header via --config - so credentials never appear in ps output)
CURL_ARGS=(-sS --globoff --max-time 30 -X "$METHOD" -H "Accept: application/json" --config -)

if [[ -n "$BODY" ]]; then
  CURL_ARGS+=(-H "Content-Type: application/json" --data-raw "$BODY")
fi

# Escape double quotes and backslashes for curl --config
escape_curl_cfg() {
  printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'
}

if [[ -n "${ELFA_API_KEY:-}" ]]; then
  AUTH_CFG="header = \"x-elfa-api-key: $(escape_curl_cfg "$ELFA_API_KEY")\""
else
  AUTH_CFG="header = \"Authorization: Bearer $(escape_curl_cfg "$ELFA_ACCESS_TOKEN")\""
fi

# Execute
CURL_EXIT=0
HTTP_BODY=$(printf '%s\n' "$AUTH_CFG" | curl "${CURL_ARGS[@]}" -w '\n%{http_code}' "$URL") || CURL_EXIT=$?
if [[ "$CURL_EXIT" -ne 0 ]]; then
  die "curl exited ${CURL_EXIT}; response incomplete"
fi

HTTP_CODE=$(printf '%s' "$HTTP_BODY" | tail -n1)
RESPONSE=$(printf '%s' "$HTTP_BODY" | sed '$d')

if [[ "$HTTP_CODE" -eq 204 ]] 2>/dev/null; then
  printf '{"deleted":true}\n' | fmt_json
elif [[ "$HTTP_CODE" -ge 200 && "$HTTP_CODE" -lt 300 ]] 2>/dev/null; then
  if [[ -n "$RESPONSE" ]]; then
    printf '%s\n' "$RESPONSE" | fmt_json 2>/dev/null || printf '%s\n' "$RESPONSE"
  fi
else
  echo "HTTP ${HTTP_CODE:-000}" >&2
  if [[ -n "$RESPONSE" ]]; then
    printf '%s\n' "$RESPONSE" | fmt_json >&2 2>/dev/null || printf '%s\n' "$RESPONSE" >&2
  fi
  exit 1
fi
