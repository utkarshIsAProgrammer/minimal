#!/usr/bin/env bash
# Minimal automated quality gate.
# Run from repo root. Exit code 0 = pass.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

echo "== 1/2 Syntax check =="
out="$(nvim --headless -u NONE -c "set rtp+=${ROOT}/config" -c "luafile ci/check_syntax.lua" -c "qa!" 2>&1 || true)"
echo "$out"
echo "$out" | grep -q "SYNTAX_PASS" || { echo "SYNTAX_FAIL"; exit 1; }

echo "== 2/2 Smoke probe =="
SMOKE_OUT="/tmp/minimal_smoke.txt"
rm -f "$SMOKE_OUT"
SMOKE_OUT="$SMOKE_OUT" nvim --headless -u config/init.lua -c "luafile ci/smoke_probe.lua" >/tmp/minimal_smoke_nvim.log 2>&1 || true
cat "$SMOKE_OUT"
grep -q "SMOKE_PASS" "$SMOKE_OUT" || { echo "SMOKE_FAIL"; exit 1; }

echo "QUALITY_GATE_PASS"