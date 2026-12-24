#!/usr/bin/env bash
# test-image.sh IMAGE [POSTGRES_IMAGE]: the image of the API starts as in the cluster, migrates and serves.
#   backend/test-image.sh ${{ values.name }}-api          (podman, or ENGINE=docker)
# As uid 10001 (the chart), without capabilities, on an empty database. Exit 1 at the first fault.
set -euo pipefail
image="${1:?usage: test-image.sh IMAGE [POSTGRES_IMAGE]}"; pg="${2:-docker.io/library/postgres:18.7-alpine3.24}"
E="${ENGINE:-$(command -v podman >/dev/null && echo podman || echo docker)}"
name="api-test-$$"; log=$(mktemp)
trap '"$E" rm -f "$name" "$name-db" >/dev/null 2>&1 || true; "$E" network rm "$name" >/dev/null 2>&1 || true; rm -f "$log"' EXIT
fail() { echo "FAIL $*"; "$E" logs "$name" 2>&1 | tail -20 || true; exit 1; }
safe=(--user 10001 --cap-drop all --security-opt no-new-privileges)

"$E" network create "$name" >/dev/null
"$E" run -d --name "$name-db" --network "$name" -e POSTGRES_USER=app -e POSTGRES_PASSWORD=app -e POSTGRES_DB=app "$pg" >/dev/null
for _ in $(seq 60); do
  grep -q "PostgreSQL init process complete" <<<"$("$E" logs "$name-db" 2>&1)" && "$E" exec "$name-db" pg_isready -U app -q && break
  sleep 0.5
done
env=(-e "RQ_DATABASE_URL=postgresql+asyncpg://app:app@$name-db:5432/app")

"$E" run -d --name "$name" --network "$name" "${safe[@]}" -p 127.0.0.1::8000 "${env[@]}" "$image" >/dev/null
base="http://$("$E" port "$name" 8000 | head -1)"
code=000
for _ in $(seq 60); do
  code=$(curl -m 3 -s -o /dev/null -w '%{http_code}' "$base/health/ready" || true); [ "$code" = 200 ] && break; sleep 0.5
done
[ "$code" = 200 ] || fail "/health/ready answers $code"
[ -n "$("$E" exec "$name-db" psql -U app -d app -Atc 'select version_num from alembic_version')" ] || fail "the migrations did not run"
echo "ok   it migrates and serves"

# the commands of the chart when the database has roles (db.roles.migrate and serve)
"$E" exec "$name" alembic current >"$log" 2>&1 || { cat "$log"; fail "alembic does not run by its name"; }
"$E" exec "$name" uvicorn --version >"$log" 2>&1 || { cat "$log"; fail "uvicorn does not run by its name"; }
echo "ok   alembic and uvicorn run by their names"

"$E" stop -t 8 "$name" >/dev/null
code=$("$E" inspect -f '{{.State.ExitCode}}' "$name")
case "$code" in 0|143) echo "ok   it stops when asked";; *) fail "it did not stop in order (exit code $code)";; esac
"$E" rm "$name" >/dev/null

code=0; "$E" run --name "$name" "${safe[@]}" -e RQ_DATABASE_URL=postgresql+asyncpg://app:app@127.0.0.1:1/app "$image" >"$log" 2>&1 || code=$?
[ "$code" != 0 ] || fail "without a database it ends with 0"
echo "ok   without a database it does not serve"
