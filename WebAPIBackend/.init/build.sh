#!/usr/bin/env bash
set -euo pipefail
# Restore and build main project and tests, produce publish artifact and logs in /tmp
WORKSPACE="/home/kavia/workspace/code-generation/sample-login-19753-21123/WebAPIBackend"
cd "$WORKSPACE"
# Find main csproj
CSProj="$(ls "$WORKSPACE"/*.csproj 2>/dev/null | head -n1 || true)"
[ -f "$CSProj" ] || { echo "ERROR: main csproj missing in $WORKSPACE" >&2; exit 4; }
TEST_CSPROJ="$WORKSPACE/tests/WebApiProject.Tests.csproj"
export DOTNET_CLI_TELEMETRY_OPTOUT=1
# Ensure /tmp log dir writable
: >/tmp/dotnet_restore_main.log 2>/dev/null || true
# Restore and build main project with logs
dotnet restore "$CSProj" >/tmp/dotnet_restore_main.log 2>&1
dotnet build "$CSProj" -c Debug >/tmp/dotnet_build_main.log 2>&1
# Restore/build tests if present
if [ -f "$TEST_CSPROJ" ]; then
  dotnet restore "$TEST_CSPROJ" >/tmp/dotnet_restore_tests.log 2>&1
  dotnet build "$TEST_CSPROJ" -c Debug >/tmp/dotnet_build_tests.log 2>&1
fi
# Create a publish artifact used by validation
PUBLISH_DIR=/tmp/webapi_publish
rm -rf "$PUBLISH_DIR" && mkdir -p "$PUBLISH_DIR"
dotnet publish "$CSProj" -c Debug -o "$PUBLISH_DIR" >/tmp/dotnet_publish.log 2>&1
# Summarize results (exit non-zero if publish did not produce expected output)
if [ -z "$(ls -A "$PUBLISH_DIR" 2>/dev/null || true)" ]; then
  echo "ERROR: publish directory is empty: $PUBLISH_DIR" >&2
  exit 5
fi
echo "Build and publish completed. Logs: /tmp/dotnet_restore_main.log, /tmp/dotnet_build_main.log, /tmp/dotnet_publish.log"
