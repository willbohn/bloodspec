# bloodspec

Native OpenAPI 3.0/3.1 and JSON Schema linter written in Blood. Specs are loaded as YAML 1.2.2 or JSON through Blood's `yaml` package. `$ref` targets are resolved with RFC 6901 JSON Pointers. Remote `http://` and `https://` refs stay disabled.

**Status:** v0.1-dev. This revision loads inputs, resolves local and relative-file `$ref`s, validates OpenAPI 3.0/3.1 structure, and validates JSON Schema Draft-04/07 (with OAS 3.0 `nullable`) and Draft 2020-12 schemas and instances. Diagnostics include `file:line:col`. Custom YAML rule evaluation is not implemented yet.

## CLI

```
bloodspec lint <path...> [--ruleset <file>] [--format text|json|sarif]
bloodspec validate <path...> [--schema <schema-file>] [--format text|json|sarif]
bloodspec --help
bloodspec --version
```

- `<path>` is a file path, or `-` to read one document from stdin.
- `lint` and `validate` without `--schema` auto-detect OpenAPI 3.0/3.1 or JSON Schema and run structural, `$ref`, and schema checks.
- `validate --schema <file>` loads each input as an instance and checks it against that JSON Schema.
- `--ruleset` names a YAML or JSON rules file. The file is loaded with the same parser; rule evaluation is not implemented in this revision.
- `--format` selects diagnostic output. Default is `text`.
- Exit codes: `0` clean, `1` load or validation errors, `2` CLI usage error.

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
2. RFC 6901 `$ref` resolver, OpenAPI 3.0/3.1 structural validator, and JSON Schema validator (this revision).
3. Custom YAML rules.
4. SARIF 2.1.0 output for lint findings, beyond the diagnostic SARIF in this revision.
