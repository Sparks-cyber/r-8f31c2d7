#!/bin/bash
set -eu -o pipefail
repo=Sparks-cyber/r-8f31c2d7
path=catalog/v1/beta/apps.json
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
gh api "repos/$repo/contents/$path" > "$tmp/current"
curl -fsS --max-time 30 --retry 2 -H 'Content-Type: application/json' -H 'Accept: application/json' \
  --data "{\"deviceId\":\"$(openssl rand -hex 32)\"}" https://api.nix-tools.com/admin-api/v2/beta/available |
  jq -e 'if (.apps | type) == "array" and all(.apps[]; all(.package_name,.name,.icon_url,.group_url,.tester_url,.app_url; type == "string" and length > 0)) then {apps: [.apps[] | {package_name,name,icon_url,group_url,tester_url,app_url}]} else error("Invalid catalog") end' > "$tmp/apps"
sha=$(jq -er .sha "$tmp/current")
jq -er ' .content | gsub("[[:space:]]"; "") | @base64d | fromjson' "$tmp/current" > "$tmp/previous"
if jq -es 'length == 2 and .[0] == .[1]' "$tmp/previous" "$tmp/apps" >/dev/null; then exit 0; fi
jq -n --arg sha "$sha" --rawfile content "$tmp/apps" '{message:"Sync public beta apps",sha:$sha,content:($content|@base64)}' |
  gh api -X PUT "repos/$repo/contents/$path" --input - >/dev/null
