#!/usr/bin/env bash
# IEUM 릴리스 파일 공증: 파일 지문(SHA-256)만 보내고 파일 자체는 올리지 않습니다.
set -euo pipefail
shopt -s globstar nullglob
api="${IEUM_API_URL:-https://iem.aah.name}"; api="${api%/}"; key="${IEUM_API_KEY:-}"; out="${IEUM_OUTPUT:-ieum-notarization.json}"; wait_s="${IEUM_WAIT:-60}"
err(){ echo "::error::$*"; exit 1; }
[[ "$key" == ipk_* ]] || err "api-key must be an IEUM proof API key (ipk_...). Create one at $api/proof/api"
command -v jq >/dev/null || err "jq is required"
command -v sha256sum >/dev/null && sha(){ sha256sum "$1" | cut -d' ' -f1; } || sha(){ shasum -a 256 "$1" | cut -d' ' -f1; }

files=()
while IFS= read -r pattern; do
  [[ -z "${pattern// }" ]] && continue
  for f in $pattern; do [[ -f "$f" ]] && files+=("$f"); done
done <<< "$IEUM_FILES"
[[ ${#files[@]} -gt 0 ]] || err "No files matched: $IEUM_FILES"
[[ ${#files[@]} -le 1000 ]] || err "At most 1000 files per run (matched ${#files[@]})"

items='[]'
for f in "${files[@]}"; do
  h="0x$(sha "$f")"
  items=$(jq -c --arg h "$h" --arg l "${IEUM_LABEL_PREFIX:-}${f}" '. + [{hash:$h,label:($l|.[0:120])}]' <<< "$items")
  echo "  $h  $f"
done
echo "Notarizing ${#files[@]} file(s) on IEUM Chain…"

call(){ curl -sS --max-time 60 -H "X-API-Key: $key" -H 'content-type: application/json' -w '\n%{http_code}' "$@"; }
resp=$(call -X POST --data "$(jq -c '{hashes:.}' <<< "$items")" "$api/api/proof/v1/notarize") || err "Request failed"
code=${resp##*$'\n'}; body=${resp%$'\n'*}
[[ "$code" == 200 ]] || err "API returned $code: $(jq -r '.error // .' <<< "$body" 2>/dev/null || echo "$body")"

id=$(jq -r .id <<< "$body"); status=$(jq -r .status <<< "$body"); deadline=$((SECONDS+wait_s))
while [[ "$status" == sent || "$status" == pending ]] && (( SECONDS < deadline )); do
  sleep 3; resp=$(call "$api/api/proof/v1/batches/$id") || break
  [[ "${resp##*$'\n'}" == 200 ]] && { body=${resp%$'\n'*}; status=$(jq -r .status <<< "$body"); }
done

jq --arg api "$api" '{id,status,txHash,blockNumber,uid,root,count,
  tx:(if .txHash then ($api+"/tx/"+.txHash) else null end),
  files:[.items[]|{label,hash,certificate:($api+.certificate)}]}' <<< "$body" > "$out"
tx=$(jq -r '.txHash // ""' <<< "$body")
{
  echo "### IEUM notarization: $status"
  echo
  [[ -n "$tx" ]] && echo "Transaction: [$tx]($api/tx/$tx)" && echo
  echo "| File | SHA-256 | Certificate |"; echo "|---|---|---|"
  jq -r --arg api "$api" '.items[]|"| \(.label) | `\(.hash[0:18])…` | [view](\($api)\(.certificate)) |"' <<< "$body"
} >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
{
  echo "batch-id=$id"; echo "tx-hash=$tx"; echo "status=$status"; echo "result-file=$out"
} >> "${GITHUB_OUTPUT:-/dev/null}"
echo "Status: $status · results written to $out"
[[ "$status" != failed ]] || err "Notarization failed: $(jq -r '.error // "unknown"' <<< "$body")"
