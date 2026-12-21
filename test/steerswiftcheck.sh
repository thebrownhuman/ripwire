#!/usr/bin/env bash
# steerswiftcheck.sh — QD-TANGLE steering locals in Swift (#873): the steer walk reads a `var` as a slot and `a = …` / `a += …` as
# its write, the four shapes test/tanglecheck.sh (s1)-(s4) holds for C++, plus the Swift ones below, written by
# `test/lib/tanglefixtures.py swift`. Swift, like Kotlin, wraps no statement node: a member of a `statements` list is one step.
#   (s1) STEER FAR: a flag set in a loop, then tested 12 statements later: steer="1" in --metrics.
#   (s2) STEER NEAR: tested in the next statement: no steer=.
#   (s3) CURSOR: a local advanced, then read 12 statements later only as a bound (`pos < limit`) and as an index (`xs[pos]`):
#        no steer= (a Swift subscript is a call_expression whose value_arguments open with `[`: the index is a position).
#   (s4) SCOPE: a counter rewritten inside a `do { … }` that then closes; 12 statements later `for a in 0...10` names a new `a`
#        and the loop tests it: the closed block's `a` is out of scope, no steer=. (s4c) the same read before the `do` closes:
#        steer="1" (s4's control).
#   (s5) LET: steerfar's flag declared `let` and never written: a let cannot be rewritten, no steer=.
#   (s6) COMMENTS: the flag tested 4 statements after its loop, with 12 comment lines and a `checked:` label between: a comment
#        and a statement label are no step, no steer=.
#   (s7) DESTRUCTURE: the flag, then `do { let (seen, n) = … }` holding the 12 statements and the test: the inner `seen` hides
#        the outer one, no steer=. (s8) FOR PAIR: the same with `for (seen, n) in …`: no steer=. (s9) NESTED: the same `do { }`
#        with no new `seen`: the outer flag is read, steer="1" (s7's and s8's control).
#   (s10) MEMBER: a never-written outer `let seen`, then a local `class Holder { var seen = false; init() { seen = true } }` and
#        the test 12 statements later: the member's slot closes with the class body, no steer=.
#   (s11) CLOSURE PARAM: the flag, then `[false].forEach { seen in … }` holding the 12 statements and the test: the parameter
#        hides the outer flag, no steer=. (s11c) the same with an `item` parameter: steer="1" (its control).
#   (s12) CATCH: the same inside `catch let seen { … }`: the catch binding hides the outer flag, no steer=.
#   (s13) IF LET: the same inside `if let seen = … { … }`: the binding hides the outer flag, no steer=. (s13c) `if let other`:
#        steer="1" (its control).
#   (s14) GUARD LET: `guard let seen = … else { return 0 }`, then 12 statements and the test: the binding hides the outer flag
#        for the rest of the block, no steer=.
#   (s15) GUARD: `guard seen else { return 0 }` 12 statements after the write: the guard's condition is read, steer="1".
#        (s15b) the same guard in the next statement: no steer=.
#   (s16) REPEAT: `repeat { seen = false } while seen` 12 statements after the write: the condition is read after the body's
#        write, no steer=. (s16b) the same body writing `total` only: steer="1" (its control).
#   (s17) LABELLED ARG: `if accept(seen: false)`: an argument label is no read, no steer=. (s17b) `if accept(seen)`: steer="1".
#   (s18) MULTI-CONDITION: `if total > 0, seen`: every condition of the list is read, not just the first, steer="1".
#   (s19) SWITCH: `switch seen { … }`: the switch subject is read, steer="1".
# s3-s19 read their premise (over 50 lines) from the same --metrics row; a row with no loc= is a premise FAIL.
# Red on main (8b38ad7c): s1, s4c, s9, s11c, s13c, s15, s16b, s17b, s18, s19 (Swift had no steer declaration shape, so no steer=
# at all).
# Usage: test/steerswiftcheck.sh [BIN]
set -u
ROOT="$( cd "$( dirname "$0" )/.." && pwd )"
. "$ROOT/test/lib/clean-env.sh"
BIN="${1:-${RIPWIRE_BIN:-$ROOT/build/ripwire}}"
[ "${BIN#/}" = "$BIN" ] && BIN="$ROOT/$BIN"
[ -x "$BIN" ] || { echo "no ripwire binary at $BIN — build first"; exit 2; }
TMP="$( mktemp -d )"; trap 'rm -rf "$TMP"' EXIT
export TMPDIR="$TMP/cache"; mkdir -p "$TMPDIR"
export HOME="$TMP/home"; mkdir -p "$HOME"
fail=0
ok(){ printf '  PASS  %s\n' "$*" || { fail=1; printf '  FAIL  could not write the PASS line for: %s\n' "$*"; }; return 0; }
no(){ printf '  FAIL  %s\n' "$*"; fail=1; }
echo "steerswiftcheck: BIN=$BIN"

R="$TMP/fx"; mkdir -p "$R"
python3 "$ROOT/test/lib/tanglefixtures.py" swift "$R" || { echo "fixture writer failed"; exit 2; }
M="$( "$BIN" "$R" --metrics --page-bytes=0 --no-cache 2>/dev/null )"; rcm=$?
[ "$rcm" = 0 ] || no "--metrics exit status $rcm"

attr(){ printf '%s' "$1" | grep -oE " $2=\"[^\"]*\"" | head -1 | sed -E "s/.*=\"([^\"]*)\"/\1/"; }
mrow(){ printf '%s' "$M" | tr '>' '\n' | grep "n=\"$1\"" | head -1; }

mf="$( mrow steerfar )"; mn="$( mrow steernear )"
if [ -z "$mf" ] || [ -z "$mn" ]; then no "(s) PREMISE: steerfar/steernear missing from --metrics"
else
    if [ "$( attr "$mf" steer )" = 1 ]; then ok "(s1) steerfar: steer=\"1\""; else no "(s1) steerfar: want steer=\"1\", got $mf"; fi
    if [ -z "$( attr "$mn" steer )" ]; then ok "(s2) steernear: no steer="; else no "(s2) steernear: want no steer=, got $mn"; fi
fi
check(){ local label="$1" sym="$2" want="$3" why="$4" m loc; m="$( mrow "$sym" )"; loc="$( attr "$m" loc )"
    if [ -z "$m" ] || [ -z "$loc" ] || [ "$loc" -le 50 ]; then no "($label) PREMISE: $sym (over 50 lines) missing from --metrics, got '${m:-none}'"
    elif [ "$( attr "$m" steer )" = "$want" ]; then ok "($label) $sym: steer=\"$want\" ($why)"
    else no "($label) $sym: want steer=\"$want\", got $m"; fi; }
check s3 steercursor "" "bound + index reads"
check s4 steerscope "" "closed block's local"
check s4c steerscopein 1 "read before the do block closes"
check s5 steerlet "" "a let is never rewritten"
check s6 steercomment "" "comments and a label are no step"
check s7 steerdestructure "" "a destructured name hides the outer flag"
check s8 steerforpair "" "a destructured for head hides the outer flag"
check s9 steernested 1 "the outer flag read in a nested scope"
check s10 steermember "" "a local class's member closes with its body"
check s11 steerclosureparam "" "a closure parameter hides the outer flag"
check s11c steerclosureitem 1 "an unrelated closure parameter leaves the outer flag visible"
check s12 steercatch "" "a catch binding hides the outer flag"
check s13 steeriflet "" "an if-let binding hides the outer flag"
check s13c steerifletother 1 "an unrelated if-let binding leaves the outer flag visible"
check s14 steerguardlet "" "a guard-let binding hides the outer flag for the rest of the block"
check s15 steerguard 1 "a guard's condition is read"
check s15b steerguardnear "" "a guard in the next statement is near"
check s16 steerrepeat "" "a repeat-while condition is read after its body"
check s16b steerrepeatfar 1 "a repeat-while body that leaves the flag alone"
check s17 steerlabelarg "" "an argument label is no read"
check s17b steerargread 1 "an argument value is a read"
check s18 steermulticond 1 "every condition of an if's list is read"
check s19 steerswitch 1 "a switch subject is read"

if [ "$fail" = 0 ]; then echo "steerswiftcheck: PASS"; else echo "steerswiftcheck: FAIL"; fi
exit "$fail"
