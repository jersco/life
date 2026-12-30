#!/bin/sh
# Every package check and the tests. With `deep`, the tests again under each sanitizer, with memory poisoned
# and no cache. The compiler is ${BLOOD:-blood}: set BLOOD to use another, as on a machine without one on the path.
set -eu
cd "$(dirname "$0")/.."
BLOOD_BIN="${BLOOD:-blood}"
PACKAGES="life.ways life.watch life.craft life.line life.studio life.studio.desk life.draw life.bench life_example siege wilds life"

for pkg in $PACKAGES; do
    echo "check $pkg"
    "$BLOOD_BIN" check "$pkg" --all-errors
done

echo "test"
"$BLOOD_BIN" test --release --timeout=60 $PACKAGES

if [ "${1:-}" = "deep" ]; then
    for san in asan ubsan tsan; do
        echo "test --$san"
        BLOOD_RT_POISON=1 BLOOD_RT_NOCACHE=1 "$BLOOD_BIN" test --release --timeout=60 --$san $PACKAGES
    done
fi
