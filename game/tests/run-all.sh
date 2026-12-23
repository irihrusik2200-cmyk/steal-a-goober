#!/bin/bash
# Runs every automatic check and prints one summary. Needs lune, rojo, luau-lsp and globalTypes.d.luau in TOOLS.
# Everything here runs OUTSIDE of Roblox Studio: the scripts are the real ones taken from the built place file,
# the engine services (DataStore, network, physics, input, rendering) are emulated by game/tests/harness.luau.
cd "$(dirname "$0")/../.." || exit 1
TOOLS=${TOOLS:-/tmp/tools}
LOG=$(mktemp)
failed=0
set -o pipefail
run() { echo; echo "=== $1"; shift; "$@" 2>&1 | tee -a "$LOG" || { failed=$((failed + 1)); echo "!!! FAILED"; }; }
"$TOOLS/bin/rojo" sourcemap default.project.json -o /tmp/sourcemap.json >/dev/null
echo "Date:  $(date -u +%FT%TZ)"
echo "Place: $(sha256sum Steal_A_Goober.rbxlx)"
echo "Tools: $("$TOOLS/bin/rojo" --version), $("$TOOLS/bin/lune" --version), luau-lsp $("$TOOLS/bin/luau-lsp" --version)"
echo
echo "##### PART 1: real tools on the real file (static checks)"
run "luau-lsp: types, requires, unknown members of all Luau files" "$TOOLS/bin/luau-lsp" analyze --definitions="$TOOLS/globalTypes.d.luau" --sourcemap=/tmp/sourcemap.json game/src
run "XML, referents, classes and properties against the Roblox API dump" python3 game/tests/check-xml.py
run "Place structure, embedded scripts equal to the sources, remotes" "$TOOLS/bin/lune" run game/tests/verify-place.luau
echo
echo "##### PART 2: emulated runs of the real scripts (NOT Roblox Studio)"
for name in test-datastore test-transfer test-faults test-steal test-gameplay test-load test-client-load simulate-game; do
	run "$name" "$TOOLS/bin/lune" run "game/tests/$name.luau"
done
echo
echo "##### SUMMARY"
awk '/ passed, [0-9]+ failed \(/ { for (i = 1; i <= NF; i++) { if ($i == "passed,") p += $(i-1); if ($i == "failed") f += $(i-1); if ($i ~ /^assertions\)/) { v = $(i-1); gsub(/\(/, "", v); a += v } } }
     END { printf "Emulated test scenarios: %d passed, %d failed (%d assertions)\n", p, f, a }' "$LOG"
grep -h "PLACE AUDIT PASSED\|scripts compiled\|^XML OK\|End-to-end run finished\|ModuleScripts loaded" "$LOG"
echo "Failed suites: $failed"
rm -f "$LOG"
exit $failed
