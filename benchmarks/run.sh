#!/usr/bin/env bash
# Reproducible bloodspec vs Spectral benchmark.
# Spectral is installed locally; npx download time is never measured.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BENCH="$ROOT/benchmarks"
SPECS="$BENCH/specs"
OUT="$BENCH/out"
RULESET="$BENCH/ruleset.yaml"
SPECTRAL_VERSION="6.17.1"
RUNS="${BENCH_RUNS:-8}"
WARMUP="${BENCH_WARMUP:-2}"

mkdir -p "$OUT"
"$BENCH/fetch-specs.sh"

if [[ ! -x "$BENCH/node_modules/.bin/spectral" ]]; then
    echo "installing @stoplight/spectral-cli@$SPECTRAL_VERSION"
    npm install --prefix "$BENCH" --no-fund --no-audit --omit=dev
fi
SPECTRAL="$BENCH/node_modules/.bin/spectral"
SPECTRAL_GOT="$("$SPECTRAL" --version)"
if [[ "$SPECTRAL_GOT" != "$SPECTRAL_VERSION" ]]; then
    echo "expected spectral $SPECTRAL_VERSION, got $SPECTRAL_GOT" >&2
    exit 1
fi

if ! command -v blood >/dev/null; then
    echo "blood is required on PATH" >&2
    exit 1
fi

echo "building release bloodspec"
(cd "$ROOT" && blood build --release -o "$ROOT/bloodspec")
BLOODSPEC="$ROOT/bloodspec"

json_count() {
    python3 - "$1" <<'PY'
import json, sys
path = sys.argv[1]
text = open(path, encoding="utf-8").read().strip()
if not text:
    print(0)
    raise SystemExit
data = json.loads(text)
if isinstance(data, list):
    print(len(data))
else:
    raise SystemExit(f"{path}: expected a JSON array")
PY
}

run_capture() {
    local out="$1"
    shift
    set +e
    "$@" >"$out" 2>"$out.err"
    local code=$?
    set -e
    if [[ $code -gt 1 ]]; then
        echo "command failed with exit $code: $*" >&2
        cat "$out.err" >&2
        exit 1
    fi
}

rss_kb() {
    local err
    err="$(mktemp)"
    /usr/bin/time -f '%M' -o "$err" "$@" >/dev/null 2>&1 || true
    awk 'END {print}' "$err"
    rm -f "$err"
}

cpu_model() {
    if [[ -r /proc/cpuinfo ]]; then
        awk -F: '/model name/ {gsub(/^ /,"",$2); print $2; exit}' /proc/cpuinfo
    else
        uname -m
    fi
}

os_name() {
    if [[ -r /etc/os-release ]]; then
        # shellcheck disable=SC1091
        . /etc/os-release
        echo "${PRETTY_NAME:-$(uname -sr)}"
    else
        uname -sr
    fi
}

time_pair() {
    local label="$1"
    local blood_cmd="$2"
    local spectral_cmd="$3"
    local json="$OUT/${label}.hyperfine.json"
    if command -v hyperfine >/dev/null; then
        hyperfine --shell=none --ignore-failure --warmup "$WARMUP" --runs "$RUNS" --export-json "$json" \
            --command-name bloodspec "$blood_cmd" \
            --command-name spectral "$spectral_cmd" >/dev/null
        python3 - "$json" <<'PY'
import json, sys
data = json.load(open(sys.argv[1]))
rows = {r["command"]: r for r in data["results"]}
def fmt(row):
    times = sorted(row["times"])
    mid = times[len(times)//2] if len(times) % 2 else 0.5 * (times[len(times)//2 - 1] + times[len(times)//2])
    return f"{mid:.4f} {min(times):.4f} {max(times):.4f}"
print(fmt(rows["bloodspec"]))
print(fmt(rows["spectral"]))
PY
    else
        python3 - "$RUNS" "$WARMUP" "$blood_cmd" "$spectral_cmd" <<'PY'
import os, statistics, subprocess, sys, time
runs = int(sys.argv[1])
warmup = int(sys.argv[2])
cmds = [sys.argv[3], sys.argv[4]]
samples = [[], []]
for i in range(warmup + runs):
    order = (0, 1) if i % 2 == 0 else (1, 0)
    for idx in order:
        start = time.perf_counter()
        subprocess.run(cmds[idx], shell=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        elapsed = time.perf_counter() - start
        if i >= warmup:
            samples[idx].append(elapsed)
for row in samples:
    times = sorted(row)
    mid = statistics.median(times)
    print(f"{mid:.4f} {min(times):.4f} {max(times):.4f}")
PY
    fi
}

SPECS_LIST=(
    "petstore|$SPECS/petstore.yaml"
    "twilio|$SPECS/twilio-api-v2010.json"
    "stripe|$SPECS/stripe-spec3.json"
)

{
    echo "machine: $(cpu_model)"
    echo "cpus: $(nproc)"
    echo "os: $(os_name)"
    echo "blood: $(blood --version)"
    echo "node: $(node --version)"
    echo "spectral: $SPECTRAL_GOT"
    echo "bloodspec: $("$BLOODSPEC" --version)"
    echo "runs: $RUNS warmup: $WARMUP"
    echo
} | tee "$OUT/summary.txt"

for entry in "${SPECS_LIST[@]}"; do
    name="${entry%%|*}"
    spec="${entry#*|}"
    size="$(wc -c < "$spec" | tr -d ' ')"

    blood_matched="$BLOODSPEC lint --ruleset $RULESET --no-validate --fail-severity hint --format json $spec"
    spectral_matched="$SPECTRAL lint --ruleset $RULESET --fail-severity hint --format json -q $spec"
    run_capture "$OUT/${name}.bloodspec.matched.json" $blood_matched
    run_capture "$OUT/${name}.spectral.matched.json" $spectral_matched
    blood_n="$(json_count "$OUT/${name}.bloodspec.matched.json")"
    spectral_n="$(json_count "$OUT/${name}.spectral.matched.json")"
    if [[ "$blood_n" != "$spectral_n" ]]; then
        echo "matched finding-count mismatch on $name: bloodspec=$blood_n spectral=$spectral_n" >&2
        exit 1
    fi

    blood_rss="$(rss_kb $blood_matched)"
    spectral_rss="$(rss_kb $spectral_matched)"

    mapfile -t matched_times < <(time_pair "${name}.matched" "$blood_matched" "$spectral_matched")
    read -r b_med b_min b_max <<<"${matched_times[0]}"
    read -r s_med s_min s_max <<<"${matched_times[1]}"
    speedup="$(python3 -c "print(f'{float('$s_med')/float('$b_med'):.2f}')")"

    {
        echo "matched $name size=$size bloodspec_findings=$blood_n spectral_findings=$spectral_n"
        echo "  bloodspec median=${b_med}s range=${b_min}-${b_max}s rss_kb=$blood_rss"
        echo "  spectral  median=${s_med}s range=${s_min}-${s_max}s rss_kb=$spectral_rss"
        echo "  speedup=${speedup}x"
    } | tee -a "$OUT/summary.txt"

    blood_builtin="$BLOODSPEC lint --fail-severity hint --format json $spec"
    spectral_builtin="$SPECTRAL lint --ruleset $BENCH/spectral-oas.yaml --fail-severity hint --format json -q $spec"
    run_capture "$OUT/${name}.bloodspec.builtin.json" $blood_builtin
    run_capture "$OUT/${name}.spectral.builtin.json" $spectral_builtin
    blood_bn="$(json_count "$OUT/${name}.bloodspec.builtin.json")"
    spectral_bn="$(json_count "$OUT/${name}.spectral.builtin.json")"
    blood_brss="$(rss_kb $blood_builtin)"
    spectral_brss="$(rss_kb $spectral_builtin)"
    mapfile -t builtin_times < <(time_pair "${name}.builtin" "$blood_builtin" "$spectral_builtin")
    read -r bb_med bb_min bb_max <<<"${builtin_times[0]}"
    read -r sb_med sb_min sb_max <<<"${builtin_times[1]}"
    builtin_speedup="$(python3 -c "print(f'{float('$sb_med')/float('$bb_med'):.2f}')")"
    {
        echo "builtin $name bloodspec_findings=$blood_bn spectral_findings=$spectral_bn"
        echo "  bloodspec median=${bb_med}s range=${bb_min}-${bb_max}s rss_kb=$blood_brss"
        echo "  spectral  median=${sb_med}s range=${sb_min}-${sb_max}s rss_kb=$spectral_brss"
        echo "  speedup=${builtin_speedup}x"
        echo
    } | tee -a "$OUT/summary.txt"
done

echo "wrote $OUT/summary.txt"
