#!/usr/bin/env bash
set -euo pipefail
WORKSPACE="/home/kavia/workspace/code-generation/sample-login-19753-21123/WebAPIBackend"
# create workspace if missing; preserve existing ownership where possible
sudo mkdir -p "$WORKSPACE"
# chown only if owned by root to avoid stomping other users; permissive for container CI
if [ "$(stat -c %u "$WORKSPACE")" = "0" ]; then sudo chown -R "$(id -u)":"$(id -g)" "$WORKSPACE"; fi
# verify dotnet
command -v dotnet >/dev/null || { echo "ERROR: dotnet CLI not found" >&2; exit 2; }
# ensure curl or wget present (image should include them)
if ! command -v curl >/dev/null && ! command -v wget >/dev/null; then
  # fallback: install curl non-interactively but this image typically already has it
  sudo apt-get update -q && sudo apt-get install -y -qq curl >/tmp/env_install.log 2>&1
fi
# Persist non-sensitive defaults for interactive shells; avoid storing secrets here
sudo bash -c 'cat > /etc/profile.d/webapi_backend_env.sh <<"EOF"
export ASPNETCORE_URLS="http://0.0.0.0:5000"
export ASPNETCORE_ENVIRONMENT="Development"
# Note: do NOT store production secrets here. Use appsettings.Development.json or CI secret injection.
EOF'
sudo chmod 644 /etc/profile.d/webapi_backend_env.sh
# Create local tool manifest in workspace if missing and attempt to install dotnet-watch locally (may modify $WORKSPACE/.config)
mkdir -p "$WORKSPACE" && cd "$WORKSPACE"
if [ ! -f "$WORKSPACE/.config/dotnet-tools.json" ]; then
  # creating a manifest is harmless and idempotent; log output
  dotnet new tool-manifest >/tmp/dotnet_tool_manifest.log 2>&1 || true
fi
# Attempt to install dotnet-watch locally; do not fail the script if install fails
if ! dotnet tool list --local | grep -q dotnet-watch; then
  if ! dotnet tool install dotnet-watch >/tmp/dotnet_watch_install.log 2>&1; then
    echo "WARN: dotnet-watch local install failed; continuing without hot-reload (see /tmp/dotnet_watch_install.log)" >&2
  else
    # note side-effect: dotnet-watch installation will create/modify $WORKSPACE/.config/dotnet-tools.json and add tool files under $WORKSPACE/.config
    echo "INFO: dotnet-watch installed locally; manifest and .config modified" >/tmp/dotnet_watch_install.log
  fi
fi
# Quick validation of dotnet availability
dotnet --version >/tmp/dotnet_version.log 2>&1
# Summarize results concisely
echo "ENV_SETUP: workspace=$WORKSPACE; dotnet=$(cat /tmp/dotnet_version.log 2>/dev/null || echo unknown)" >/tmp/env_setup_summary.log
