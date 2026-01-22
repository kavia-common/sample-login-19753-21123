#!/usr/bin/env bash
set -euo pipefail

# Developer-facing start: exports runtime env for non-interactive runs and starts app detached
WORKSPACE="/home/kavia/workspace/code-generation/sample-login-19753-21123/WebAPIBackend"
cd "$WORKSPACE"

[ -f "$WORKSPACE/start.sh" ] || { echo "ERROR: start.sh missing at $WORKSPACE/start.sh" >&2; exit 4; }
[ -x "$WORKSPACE/start.sh" ] || { chmod +x "$WORKSPACE/start.sh" || { echo "ERROR: could not make start.sh executable" >&2; exit 5; }; }

export ASPNETCORE_URLS="http://0.0.0.0:5000"
export ASPNETCORE_ENVIRONMENT="Development"
export DOTNET_CLI_TELEMETRY_OPTOUT=1

LOG_OUT=/tmp/webapi_start_stdout.log
LOG_ERR=/tmp/webapi_start_stderr.log
# Start detached with setsid to avoid nohup/process-group edge cases
setsid "$WORKSPACE/start.sh" >"$LOG_OUT" 2>"$LOG_ERR" &
PID=$!
echo "$PID" > /tmp/webapi_start.pid

# Basic verification that process was launched
sleep 0.2
if ! ps -p "$PID" >/dev/null 2>&1; then
  echo "ERROR: process failed to start (pid $PID). See $LOG_OUT and $LOG_ERR" >&2
  exit 6
fi

printf "STARTED %s (pid=%s)\n" "$WORKSPACE" "$PID"
exit 0
