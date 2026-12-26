# bloodspec

Native OpenAPI 3.0/3.1 and JSON Schema linter written in Blood. Specs are loaded as YAML 1.2.2 or JSON through Blood's `yaml` package. `$ref` targets are resolved with RFC 6901 JSON Pointers. Remote `http://` and `https://` refs stay disabled. Custom Spectral-compatible YAML rulesets select nodes with a JSONPath subset and apply eleven built-in `then` functions.

**Status:** v0.1-dev. This revision loads inputs, resolves local and relative-file `$ref`s, validates OpenAPI 3.0/3.1 structure, validates JSON Schema Draft-04/07 (with OAS 3.0 `nullable`) and Draft 2020-12 schemas and instances, and evaluates custom YAML rulesets. Diagnostics include `file:line:col`, rule IDs, and severity.

## CLI

```
bloodspec lint <path...> [--ruleset <file>] [--format text|json|sarif] [--fail-severity error|warn|info|hint]
bloodspec validate <path...> [--schema <schema-file>] [--format text|json|sarif]
bloodspec --help
bloodspec --version
```

- `<path>` is a file path, or `-` to read one document from stdin.
- `lint` and `validate` without `--schema` auto-detect OpenAPI 3.0/3.1 or JSON Schema and run structural, `$ref`, and schema checks.
- `validate --schema <file>` loads each input as an instance and checks it against that JSON Schema.
- `--ruleset` loads a Spectral-compatible YAML or JSON ruleset and evaluates it after structural checks.
- `--format` selects diagnostic output. Default is `text`.
- `--fail-severity` sets the minimum severity that yields exit `1`. Default is `error`.
- Exit codes: `0` when no diagnostic meets `--fail-severity`, `1` when one does or a spec fails to load, `2` on CLI usage errors or an invalid ruleset file.

## Custom rulesets

A ruleset is a mapping with a `rules` object. Each rule has:

- `given`: a JSONPath string or a sequence of JSONPath strings
- `then`: one check or a sequence of checks (`field`, `function`, `functionOptions`)
- `severity`: `error`, `warn`, `info`, `hint`, or `off` (Spectral numbers `0`/`1`/`2`/`3`/`-1` are accepted; default `warn`)
- `message`: optional template interpolating `{{error}}`, `{{path}}`, `{{property}}`, `{{value}}`, and `{{description}}`
- `description`: optional string
- `resolved`: optional bool (default `true`). When `true`, `$ref` nodes are followed before nested selectors and `then` checks. When `false`, raw nodes are evaluated.

`field` may be a property name or `@key` to test a mapping key.

### JSONPath subset

Supported selectors: `$`, `.prop`, `.foo-bar`, `['prop']`, `["prop"]`, `.*`, `[*]`, `[0]`, `[-1]`, `[start:end]`, `..prop`, `..*`, unions (`['a','b']`, `[0,1]`), Spectral `~` key selection, and filters `[?(@.in == 'path')]`, `[?(@.in != 'body')]`, `[?(@.deprecated)]`, `[?(@.a && @.b)]`, `[?(@.a || @.b)]`, `[?(@property == 'get')]`, `[?(@property != 'parameters')]`.

### Built-in functions

`truthy`, `falsy`, `defined`, `undefined`, `pattern` (`match` / `notMatch`), `casing` (`flat`, `camel`, `pascal`, `kebab`, `cobol`, `snake`, `macro`), `enumeration` (`values`), `length` (`min` / `max`), `schema` (inline JSON Schema), `alphabetical` (optional `keyedBy`), and `xor` (`properties`).

## Build and test

Requires Blood 0.0.23 and Clang 16+.

```
blood pkg fetch
blood check
blood test
blood lint
blood build -o bloodspec
```

## Roadmap

1. Unified YAML/JSON loader, line-offset span index, CLI, tests, and CI.
2. RFC 6901 `$ref` resolver, OpenAPI 3.0/3.1 structural validator, and JSON Schema validator.
3. Custom YAML rules (this revision).
4. SARIF 2.1.0 output for lint findings, beyond the diagnostic SARIF in this revision.
