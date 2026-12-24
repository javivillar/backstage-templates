#!/usr/bin/env bash
# test-image.sh IMAGE: the image of the web starts as in the cluster and serves this application.
#   frontend/deploy/test-image.sh ${{ values.name }}-web          (podman, or ENGINE=docker)
# As uid 101 (the chart) and 65532 (the image), without capabilities. Exit 1 at the first fault.
set -euo pipefail
image="${1:?usage: test-image.sh IMAGE}"
E="${ENGINE:-$(command -v podman >/dev/null && echo podman || echo docker)}"
name="web-test-$$"; tmp=$(mktemp -d)
trap '"$E" rm -f "$name" >/dev/null 2>&1 || true; rm -rf "$tmp"' EXIT
fail() { echo "FAIL $*"; "$E" logs "$name" 2>&1 | tail -15 || true; exit 1; }
safe=(--cap-drop all --security-opt no-new-privileges)

for uid in 101 65532; do
  "$E" run -d --name "$name" --user "$uid" "${safe[@]}" -p 127.0.0.1::8080 -e KEYCLOAK_URL=https://iam.test "$image" >/dev/null
  base="http://$("$E" port "$name" 8080 | head -1)"
  for _ in $(seq 40); do curl -m 3 -sf -o /dev/null "$base/" && break; sleep 0.25; done
  code=$(curl -m 3 -s -D "$tmp/headers" -o "$tmp/config.json" -w '%{http_code}' "$base/config.json" || true)
  [ "$code" = 200 ] || fail "uid $uid: /config.json answers $code"
  python3 -c 'import json,sys; sys.exit(json.load(open(sys.argv[1]))["keycloak"]["url"] != "https://iam.test")' "$tmp/config.json" \
    || fail "uid $uid: config.json does not name the Keycloak of the environment"
  grep -qi '^cache-control:.*no-store' "$tmp/headers" || fail "uid $uid: config.json may be cached"
  for path in / /${{ values.entities }}/1; do
    curl -m 3 -sf "$base$path" | grep -q '<app-root' || fail "uid $uid: $path is not the application"
  done
  "$E" stop -t 5 "$name" >/dev/null
  code=$("$E" inspect -f '{{.State.ExitCode}}' "$name")
  [ "$code" = 0 ] || fail "uid $uid: nginx did not get the stop signal (exit code $code)"
  "$E" rm "$name" >/dev/null
  echo "ok   uid $uid"
done

code=0; "$E" run --name "$name" "${safe[@]}" "$image" >"$tmp/log" 2>&1 & pid=$!
for _ in $(seq 40); do kill -0 $pid 2>/dev/null || break; sleep 0.25; done
kill -0 $pid 2>/dev/null && fail "it starts without KEYCLOAK_URL"
wait $pid || code=$?
[ "$code" != 0 ] || fail "without KEYCLOAK_URL it ends with 0"
grep -q 'set KEYCLOAK_URL' "$tmp/log" || fail "without KEYCLOAK_URL the log does not say so"
echo "ok   without KEYCLOAK_URL it stops and says so"
