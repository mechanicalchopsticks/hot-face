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

# SwiftPM can exit successfully when the filter selects no tests.
check_log() {
    awk -v variant="$1" '
        function phases(name, count) {
            expected[name ".coordination"] = count
            expected[name ".container"] = count
            expected[name ".operation"] = count
        }
        BEGIN {
            if (variant == "control" || variant == "timing") {
                expected["cold-open"] = expected["set-write"] = expected["two-writers"] = 30
                expected["workout-read"] = 300
                if (variant == "timing") {
                    phases("cold-open", 30)
                    phases("workout-read", 300)
                    phases("set-write", 30)
                    phases("paired-writer", 60)
                }
            } else {
                name = "process-read." variant
                expected[name] = 300
                phases(name, 300)
            }
        }
        $1 in expected {
            seen[$1]++
            if ($2 == ("n=" expected[$1]) && $3 ~ /^median_ms=[0-9]+[.][0-9]+$/ && $4 ~ /^p95_ms=[0-9]+[.][0-9]+$/)
                valid[$1]++
        }
        END {
            for (name in expected) {
                if (seen[name] != 1 || valid[name] != 1) {
                    printf "%s: expected one %s measurement with n=%d\n", FILENAME, name, expected[name]
                    failed = 1
                }
            }
            exit failed
        }
    ' "$2" >&2
}

# Separate scratch paths let both reader processes run without a SwiftPM build lock.
for build in control timing peer; do
    run "$build" --filter measurePersistenceBaseline > "$out/$build-build.log" 2>&1
done
for build in control timing; do
    HOTFACE_MEASURE_STORAGE=1 run "$build" --skip-build --filter measurePersistenceBaseline > "$out/$build-warmup.log"
    check_log "$build" "$out/$build-warmup.log"
done
i=0
for build in control timing timing control control timing; do
    i=$((i + 1))
    HOTFACE_MEASURE_STORAGE=1 run "$build" --skip-build --filter measurePersistenceBaseline > "$out/$i-$build.log"
    check_log "$build" "$out/$i-$build.log"
done

reader() {
    HOTFACE_STORAGE_PROCESS_DIR="$1" HOTFACE_STORAGE_PROCESS_ROLE="$2" \
        run "$3" --skip-build --filter measurePersistenceProcessReads
}
for i in 1 2 3; do
    mkdir "$out/solo-$i" "$out/pair-$i"
    reader "$out/solo-$i" solo timing > "$out/solo-$i.log"
    check_log solo "$out/solo-$i.log"
    reader "$out/pair-$i" a timing > "$out/a-$i.log" &
    pid=$!
    reader "$out/pair-$i" b peer > "$out/b-$i.log" || { wait "$pid" || true; exit 1; }
    wait "$pid"
    for role in a b; do
        check_log "$role" "$out/$role-$i.log"
    done
done
grep -H ' n=' "$out"/[1-6]-*.log "$out"/solo-*.log "$out"/[ab]-*.log
