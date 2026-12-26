# Benchmarks

This directory compares a release build of `bloodspec` with a pinned local install of `@stoplight/spectral-cli`. Spectral is installed into `benchmarks/node_modules` before any timed run. `npx` download time is not measured.

## Specs

`fetch-specs.sh` downloads three public OpenAPI documents and checks SHA-256:

| Size | Spec | Pin |
|---|---|---|
| Small | Swagger Petstore `openapi.yaml` | `swagger-api/swagger-petstore@5cb909fc7780bc708151bce0014939acba8b212a` |
| Medium | Twilio API v2010 | `twilio/twilio-oai@a3e114330c3a24cf88118553ce9d4c69b7c0b67c` |
| Large | Stripe `openapi/spec3.json` | `stripe/openapi@bcfd59f49dcac84a84d63d304c62793dff6e5916` |

Downloaded files stay in `benchmarks/specs/` and are not committed.

## Method

1. Build `bloodspec` with `blood build --release`.
2. Run each tool once, confirm it exits `0` or `1`, and record the finding count.
3. Time both tools with `hyperfine` (warmup 2, 8 runs) or an interleaved fallback.
4. Report median and min–max wall time, plus peak RSS from `/usr/bin/time -v`.

Primary comparison: both tools load `benchmarks/ruleset.yaml` and run only those rules. `bloodspec` is invoked with `--no-validate` so structural checks are not mixed into the matched ruleset.

Secondary comparison: `bloodspec` default lint (`oas:recommended` plus structural validation) versus Spectral `spectral:oas` recommended. `bloodspec` ships a 28-rule core subset; Spectral runs its full OAS ruleset. Finding counts are not expected to match.

## Reproduce

```
./benchmarks/run.sh
```

Requires Blood 0.0.23, Clang, Node.js, `curl`, `sha256sum`, and preferably `hyperfine` plus GNU `time`.

## Measured results

Measured on 2026-12-26 with `./benchmarks/run.sh` (hyperfine, warmup 2, 8 runs). Times are wall-clock medians with min–max range. RSS is peak resident set from `/usr/bin/time -f '%M'`.

Host: Intel Xeon, 4 CPUs, Ubuntu 24.04.5 LTS. Blood 0.0.23. Node v22.24.0. `@stoplight/spectral-cli` 6.17.1. `bloodspec` 0.1.0-dev release build.

### Matched custom ruleset

Both tools load `benchmarks/ruleset.yaml`. `bloodspec` uses `--no-validate`. Finding counts matched on every spec.

| Spec | Size | Findings | bloodspec median (range) | Spectral median (range) | Speedup | bloodspec RSS | Spectral RSS |
|---|---:|---:|---|---|---:|---:|---:|
| Petstore | 23,165 B | 0 / 0 | 2.4 ms (1.7–2.6) | 686.3 ms (639.0–741.3) | 286× | 3.6 MiB | 131.6 MiB |
| Twilio API v2010 | 1,880,125 B | 244 / 244 | 103.7 ms (100.9–105.6) | 1.012 s (0.990–1.383) | 9.8× | 13.0 MiB | 167.5 MiB |
| Stripe spec3 | 8,317,513 B | 1,240 / 1,240 | 4.472 s (4.359–4.622) | 8.171 s (8.111–8.261) | 1.8× | 45.0 MiB | 430.9 MiB |

### Built-in OAS rulesets

`bloodspec lint` runs structural validation plus the 28-rule `oas:recommended` subset. Spectral runs `spectral:oas` recommended. These rulesets are not equivalent, so finding counts are not comparable. Stripe happened to report 618 findings from each tool; Twilio and Petstore did not.

| Spec | bloodspec findings | Spectral findings | bloodspec median (range) | Spectral median (range) | Speedup |
|---|---:|---:|---|---|---:|
| Petstore | 2 | 2 | 1.7 ms (1.5–2.0) | 955.6 ms (752.5–1,212.7) | 562× |
| Twilio API v2010 | 67 | 297 | 52.0 ms (50.7–54.4) | 1.983 s (1.943–2.295) | 38× |
| Stripe spec3 | 618 | 618 | 1.721 s (1.716–1.806) | 16.355 s (15.931–16.831) | 9.5× |
