#!/usr/bin/env bash
set -euo pipefail
WORKSPACE="/home/kavia/workspace/code-generation/sample-login-19753-21123/WebAPIBackend"
TEST_CSPROJ="$WORKSPACE/tests/WebApiProject.Tests.csproj"
if [ ! -f "$TEST_CSPROJ" ]; then
  echo "WARN: test project not present; skipping tests" >&2
  exit 0
fi
export DOTNET_CLI_TELEMETRY_OPTOUT=1
# Run tests and capture logs
if ! dotnet test "$TEST_CSPROJ" -c Debug > /tmp/dotnet_test.log 2>&1; then
  cat /tmp/dotnet_test.log >&2 || true
  exit 1
fi
