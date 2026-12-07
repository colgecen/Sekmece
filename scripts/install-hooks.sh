#!/usr/bin/env bash
# git hook'larını etkinleştirir (scripts/hooks).
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
chmod +x scripts/*.sh scripts/hooks/*
git config core.hooksPath scripts/hooks
# pre-push testleri dakikalar sürebilir ve git SSH bağlantısını hook'tan önce açar; boşta kalan
# bağlantı koparsa push 141 ile ölür. Bu depoya özel canlı tutma (var olan ayara dokunmaz).
git config --get core.sshCommand >/dev/null ||
  git config core.sshCommand "ssh -o ServerAliveInterval=30 -o ServerAliveCountMax=60"
echo "hook'lar etkin: commit-msg, pre-commit, pre-push (core.hooksPath=scripts/hooks)"
