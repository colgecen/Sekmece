#!/usr/bin/env bash
# git hook'larını etkinleştirir (scripts/hooks).
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
chmod +x scripts/*.sh scripts/hooks/*
git config core.hooksPath scripts/hooks
echo "hook'lar etkin: commit-msg, pre-commit, pre-push (core.hooksPath=scripts/hooks)"
