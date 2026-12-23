# Minimal — QA System (3-Agent Loop)

This document defines how we make the whole app correct, one item at a time.
It is the working method for the Tester, the Developer, and the Verifier.

## Goal

Make every existing feature, setting, option, keybind, and command behave
correctly, and make the whole user experience convenient and stable.
One item is fixed fully before anyone touches the next item.

## Roles

### 1. Tester agent

- Picks the next unchecked item from `docs/TEST_MATRIX.md`.
- Tests it by hand in the real app (GUI and TUI when both apply).
- Tries normal use, edge cases, and wrong input.
- Records exact steps, expected result, actual result, and evidence.
- Writes one bug report per failure into `qa/bugs/`.
- Does not change code.

### 2. Developer agent

- Reads one bug report at a time.
- Finds the root cause, not the symptom.
- Writes a fix that is permanent, scalable, and dynamic.
- The fix must not break other items.
- Adds or updates the smallest useful automated check when possible.
- Does not touch items outside the current bug.

### 3. Verifier agent

- Re-runs the exact steps from the Tester report.
- Checks the fix in GUI and TUI.
- Checks that no other item in the same area broke.
- Marks the item PASS only with evidence.
- If it still fails, sends it back to the Developer with new notes.

## Rules

1. One item at a time. Never work on two items at once.
2. Tester uses full focus and maximum effort. Try to break the feature.
3. Developer uses full skill. Fix the root cause. No quick patches.
4. A fix must be permanent. It must scale and stay dynamic.
5. Do not weaken tests, hide errors, or skip checks to make a pass.
6. Do not change unrelated code.
7. Every item ends as PASS with evidence, or stays OPEN with a clear reason.
8. After a PASS, update `docs/TEST_MATRIX.md` and `qa/status.json`.

## Loop

1. Tester picks next OPEN item from `docs/TEST_MATRIX.md`.
2. Tester tests it and writes `qa/bugs/<id>.md`.
3. If PASS, Tester marks the item PASS and goes to step 1.
4. If FAIL, Tester hands the bug to the Developer.
5. Developer fixes and hands back to the Verifier.
6. Verifier re-tests. If PASS, mark PASS and go to step 1. If FAIL, back to step 5.
7. Repeat until the matrix is 100% PASS.

## Evidence

A PASS needs at least one of these:

- A screenshot or short video of the feature working.
- A terminal log showing the command result.
- A reproducible test command and its output.

"Looks fine" is not evidence.

## Artifacts

- `docs/TEST_MATRIX.md` — the full checklist.
- `docs/ARCHITECTURE.md` — system map.
- `docs/AGENT_PROMPTS.md` — copy-paste prompts for each role.
- `qa/bugs/<id>.md` — one bug report per failure.
- `qa/status.json` — machine-readable counts.
- `qa/LOG_TEMPLATE.md` — template for bug reports.

## Definition of Done for the whole project

- Every row in `docs/TEST_MATRIX.md` is PASS.
- Syntax check passes: `nvim --headless -c "luafile ci/check_syntax.lua" -c "qa!"`.
- Smoke probe passes: `SMOKE_OUT=/tmp/smoke.txt nvim --headless -u config/init.lua ...`.
- No open bugs in `qa/bugs/`.
- README and docs match real behavior.