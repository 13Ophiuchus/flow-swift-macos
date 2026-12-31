#!/usr/bin/env bash
set -euo pipefail

# Run from the repository root (where Package.swift lives).
cd "$(git rev-parse --show-toplevel)"

# 1. Ensure dependencies are installed
if [ -f "Gemfile" ]; then
  echo "==> Installing Ruby gems via Bundler"
  bundle install --quiet
fi

# 2. Extract Swift tools version from Package.swift
if ! grep -q "swift-tools-version:" Package.swift; then
  echo "Error: Could not find 'swift-tools-version:' in Package.swift" >&2
  exit 1
fi

SWIFT_TOOLS_VERSION=$(
  grep -Eo 'swift-tools-version:[0-9.]+' Package.swift | cut -d: -f2
)

echo "==> Using Swift version ${SWIFT_TOOLS_VERSION} from Package.swift"

# 3. Build docs with Jazzy (config from .jazzy.yaml)
# Jazzy matches --swift-version against the installed compiler, not the
# package's swift-tools-version (a minimum). Allow an override via env.
COMPILER_VERSION=$(xcrun swift --version 2>/dev/null | grep -Eo 'Swift version [0-9]+(\.[0-9]+)*' | head -1 | awk '{print $3}')
SWIFT_VERSION="${JAZZY_SWIFT_VERSION:-${COMPILER_VERSION:-${SWIFT_TOOLS_VERSION}}}"

JAZZY_CMD=(bundle exec jazzy --swift-version "${SWIFT_VERSION}")

echo "==> Running: ${JAZZY_CMD[*]}"
"${JAZZY_CMD[@]}"

echo "==> Documentation generated in ./docs"
