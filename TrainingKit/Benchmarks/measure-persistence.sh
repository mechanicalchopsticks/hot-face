#!/bin/sh
# Run from the repository root with Xcode selected. Keep logs and build products for inspection.
set -eu
out=$(mktemp -d "${TMPDIR:-/tmp}/hotface-persistence.XXXXXX")
printf 'Benchmark output: %s\n' "$out"
unset HOTFACE_MEASURE_STORAGE HOTFACE_STORAGE_PROCESS_DIR HOTFACE_STORAGE_PROCESS_ROLE

run() {
    build=$1
    shift
    if [ "$build" != control ]; then
        set -- -Xswiftc -DHOTFACE_STORAGE_TIMING "$@"
    fi
    swift test --package-path TrainingKit --scratch-path "$out/$build" -c release "$@"
}

# Separate scratch paths let both reader processes run without a SwiftPM build lock.
for build in control timing peer; do
    run "$build" --filter measurePersistenceBaseline > "$out/$build-build.log" 2>&1
done
for build in control timing; do
    HOTFACE_MEASURE_STORAGE=1 run "$build" --skip-build --filter measurePersistenceBaseline > "$out/$build-warmup.log"
done
i=0
for build in control timing timing control control timing; do
    i=$((i + 1))
    HOTFACE_MEASURE_STORAGE=1 run "$build" --skip-build --filter measurePersistenceBaseline > "$out/$i-$build.log"
done

reader() {
    HOTFACE_STORAGE_PROCESS_DIR="$1" HOTFACE_STORAGE_PROCESS_ROLE="$2" \
        run "$3" --skip-build --filter measurePersistenceProcessReads
}
for i in 1 2 3; do
    mkdir "$out/solo-$i" "$out/pair-$i"
    reader "$out/solo-$i" solo timing > "$out/solo-$i.log"
    reader "$out/pair-$i" a timing > "$out/a-$i.log" &
    pid=$!
    reader "$out/pair-$i" b peer > "$out/b-$i.log" || { wait "$pid" || true; exit 1; }
    wait "$pid"
done
grep -H ' n=' "$out"/[1-6]-*.log "$out"/solo-*.log "$out"/[ab]-*.log
