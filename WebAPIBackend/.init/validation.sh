#!/usr/bin/env bash
set -euo pipefail
# Validation: publish, start, health-check, graceful stop
WORKSPACE="/home/kavia/workspace/code-generation/sample-login-19753-21123/WebAPIBackend"
PUBLISH_DIR=/tmp/webapi_publish
DLL="$(ls "$PUBLISH_DIR"/*.dll 2>/dev/null | head -n1 || true)"
[ -f "$DLL" ] || { echo "ERROR: published dll not found in $PUBLISH_DIR (check /tmp/dotnet_publish.log)" >&2; exit 4; }
# Reliable port-listen check: try ss sport filter, fallback to lsof
port_in_use=1
if ss -ltn "sport = :5000" >/dev/null 2>&1; then
  if ss -ltn "sport = :5000" | tail -n +2 | grep -q ":5000"; then port_in_use=0; fi
elif command -v lsof >/dev/null 2>&1; then
  if lsof -iTCP:5000 -sTCP:LISTEN >/dev/null 2>&1; then port_in_use=0; fi
fi
if [ $port_in_use -eq 0 ]; then
  echo "ERROR: port 5000 appears in use" >&2
  exit 6
fi
export ASPNETCORE_URLS="http://0.0.0.0:5000"
export ASPNETCORE_ENVIRONMENT="Development"
export DOTNET_CLI_TELEMETRY_OPTOUT=1
LOG_OUT=/tmp/webapi_stdout.log
LOG_ERR=/tmp/webapi_stderr.log
# Start the published DLL detached using setsid for more robust process group handling
setsid dotnet "$DLL" >"$LOG_OUT" 2>"$LOG_ERR" &
APP_PID=$!
# Wait up to 20s for health endpoint
SUCCESS=1
for i in {1..20}; do
  if curl -sS --max-time 2 http://127.0.0.1:5000/healthz >/dev/null 2>&1; then
    SUCCESS=0
    break
  fi
  sleep 1
done
if [ $SUCCESS -ne 0 ]; then
  echo "Validation failed: service did not respond on /healthz" >&2
  echo "--- STDERR ---" >&2; tail -n 200 "$LOG_ERR" || true
  echo "--- STDOUT ---" >&2; tail -n 200 "$LOG_OUT" || true
  kill "$APP_PID" >/dev/null 2>&1 || true
  wait "$APP_PID" 2>/dev/null || true
  exit 5
fi
# Evidence
echo "Validation succeeded: /healthz responded"
head -n 50 "$LOG_OUT" || true
# Graceful shutdown: SIGINT then wait, fallback to SIGTERM
kill -2 "$APP_PID" >/dev/null 2>&1 || true
for _ in 1 2 3 4 5; do
  if ! kill -0 "$APP_PID" >/dev/null 2>&1; then break; fi
  sleep 1
done
if kill -0 "$APP_PID" >/dev/null 2>&1; then
  kill -15 "$APP_PID" >/dev/null 2>&1 || true
  sleep 1
fi
wait "$APP_PID" 2>/dev/null || true
exit 0
