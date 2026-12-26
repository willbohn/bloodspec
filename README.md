# bloodspec

Native OpenAPI 3.0/3.1 and JSON Schema linter written in Blood. Specs are loaded as YAML 1.2.2 or JSON through Blood's `yaml` package. `$ref` targets are resolved with RFC 6901 JSON Pointers. Remote `http://` and `https://` refs stay disabled. Custom Spectral-compatible YAML rulesets select nodes with a JSONPath subset and apply eleven built-in `then` functions. `bloodspec lint` also runs a built-in `oas:recommended` ruleset.

**Status:** v0.1. This revision loads inputs, resolves local and relative-file `$ref`s, validates OpenAPI 3.0/3.1 structure, validates JSON Schema Draft-04/07 (with OAS 3.0 `nullable`) and Draft 2020-12 schemas and instances, evaluates custom YAML rulesets with `extends`, emits SARIF 2.1.0, and ships a reproducible Spectral benchmark plus fuzz tests. Diagnostics include `file:line:col`, rule IDs, severity, and JSON Pointer paths.

## CLI

```
bloodspec lint <path...> [--ruleset <file>] [--format text|json|sarif] [--fail-severity error|warn|info|hint] [--no-validate]
bloodspec validate <path...> [--schema <schema-file>] [--format text|json|sarif]
bloodspec --help
bloodspec --version
```

- `<path>` is a file path, or `-` to read one document from stdin.
- `lint` without `--ruleset` runs structural validation and the built-in `oas:recommended` ruleset.
- `--ruleset` accepts a YAML/JSON file, or a built-in name: `oas:recommended`, `oas:all`, `bloodspec:oas`, or `spectral:oas`.
- A custom ruleset without `extends` runs only its own rules. `--no-validate` skips structural checks.
- `validate` auto-detects OpenAPI 3.0/3.1 or JSON Schema and runs structural, `$ref`, and schema checks. It does not run lint rules.
- `validate --schema <file>` loads each input as an instance and checks it against that JSON Schema.
- `--format` selects diagnostic output. Default is `text`.
- `--fail-severity` sets the minimum severity that yields exit `1`. Default is `error`.
- Exit codes: `0` when no diagnostic meets `--fail-severity`, `1` when one does or a spec fails to load, `2` on CLI usage errors or an invalid ruleset file.

## Built-in OAS ruleset

`oas:recommended` implements a core `spectral:oas`-compatible subset of 28 OpenAPI 3.0 and 3.1 rules, including `info-contact`, `info-description`, `operation-operationId-unique`, `path-params`, `typed-enum`, `oas3-unused-component`, and `no-$ref-siblings`. `no-$ref-siblings` applies to OpenAPI 3.0 only. Rules such as `info-license`, `openapi-tags-alphabetical`, and `operation-singular-tag` stay off in `recommended` and turn on with `all`. This is not the full Spectral OAS ruleset.

```
bloodspec lint api.yaml
bloodspec lint api.yaml --ruleset oas:all
```

## Custom rulesets

A ruleset is a mapping with an optional `extends` value and a `rules` object. Each rule has:

- `given`: a JSONPath string or a sequence of JSONPath strings
- `then`: one check or a sequence of checks (`field`, `function`, `functionOptions`)
- `severity`: `error`, `warn`, `info`, `hint`, or `off` (Spectral numbers `0`/`1`/`2`/`3`/`-1` are accepted; default `warn`)
- `message`: optional template interpolating `{{error}}`, `{{path}}`, `{{property}}`, `{{value}}`, and `{{description}}`
- `description`: optional string
- `resolved`: optional bool (default `true`). When `true`, `$ref` nodes are followed before nested selectors and `then` checks. When `false`, raw nodes are evaluated.

`field` may be a property name or `@key` to test a mapping key.

### `extends`

```yaml
extends: spectral:oas
rules:
  info-contact: error
  info-description: off
```

`extends` accepts a string, a list of strings, or `[ruleset, "recommended" | "all" | "off"]` tuples. Built-in names are `spectral:oas`, `bloodspec:oas`, and `oas:recommended`. Relative file paths resolve from the extending ruleset. Cycles are rejected.

### JSONPath subset

Supported selectors: `$`, `.prop`, `.foo-bar`, `['prop']`, `["prop"]`, `.*`, `[*]`, `[0]`, `[-1]`, `[start:end]`, `..prop`, `..*`, unions (`['a','b']`, `[0,1]`), Spectral `~` key selection, and filters `[?(@.in == 'path')]`, `[?(@.in != 'body')]`, `[?(@.deprecated)]`, `[?(@.a && @.b)]`, `[?(@.a || @.b)]`, `[?(@property == 'get')]`, `[?(@property != 'parameters')]`.

### Built-in functions

`truthy`, `falsy`, `defined`, `undefined`, `pattern` (`match` / `notMatch`), `casing` (`flat`, `camel`, `pascal`, `kebab`, `cobol`, `snake`, `macro`), `enumeration` (`values`), `length` (`min` / `max`), `schema` (inline JSON Schema), `alphabetical` (optional `keyedBy`), and `xor` (`properties`).

## SARIF

`--format sarif` writes SARIF 2.1.0 with `tool.driver.rules`, `ruleIndex`, and `properties.path` JSON Pointers. GitHub Code Scanning can upload that file:

```
bloodspec lint api.yaml --format sarif > bloodspec.sarif
```

## Benchmarks

`./benchmarks/run.sh` builds a release `bloodspec`, installs `@stoplight/spectral-cli` 6.17.1 into `benchmarks/node_modules`, downloads three pinned OpenAPI specs, and times both tools. Spectral install time is outside the timed loop.

Primary comparison uses the matched ruleset in `benchmarks/ruleset.yaml`. Both tools reported the same finding counts. Numbers below were measured on an Intel Xeon host with 4 CPUs, Ubuntu 24.04.5 LTS, Blood 0.0.23, Node v22.24.0, and Spectral 6.17.1. Each median is from 8 hyperfine runs after 2 warmups.

| Spec | Size | Findings | bloodspec median (range) | Spectral median (range) | Speedup |
|---|---:|---:|---|---|---:|
| Petstore | 23,165 B | 0 / 0 | 2.4 ms (1.7–2.6) | 686.3 ms (639.0–741.3) | 286× |
| Twilio API v2010 | 1,880,125 B | 244 / 244 | 103.7 ms (100.9–105.6) | 1.012 s (0.990–1.383) | 9.8× |
| Stripe spec3 | 8,317,513 B | 1,240 / 1,240 | 4.472 s (4.359–4.622) | 8.171 s (8.111–8.261) | 1.8× |

A secondary run compares default `bloodspec lint` (`oas:recommended`, 28 rules, plus structural checks) with Spectral `spectral:oas`. Those rulesets are not equivalent. Details, peak RSS, and the built-in table are in `benchmarks/README.md`.

```
./benchmarks/run.sh
blood bench
```

## Build and test

Requires Blood 0.0.23 and Clang 16+.

```
blood pkg fetch
blood check
blood test
blood test --fuzz 25 -k fuzz
blood lint
blood build -o bloodspec
blood bench
```

## Roadmap

1. Unified YAML/JSON loader, line-offset span index, CLI, tests, and CI.
2. RFC 6901 `$ref` resolver, OpenAPI 3.0/3.1 structural validator, and JSON Schema validator.
3. Custom YAML rules.
4. Built-in `oas:recommended` ruleset, ruleset `extends`, and SARIF 2.1.0 polish.
5. Reproducible Spectral benchmarks, Blood microbenchmarks, and fuzz tests.
