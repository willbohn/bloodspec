# bloodspec

Native OpenAPI 3.0/3.1 and JSON Schema linter written in Blood. Specs are loaded as YAML 1.2.2 or JSON through Blood's `yaml` package. Later milestones add custom YAML rules and SARIF output.

**Status:** v0.1-dev. This revision loads and parses inputs, reports load and parse diagnostics with `file:line:col`, and exits cleanly on valid YAML or JSON. `--format json` and `--format sarif` encode those load diagnostics. Schema validation and custom rule evaluation are not implemented yet.

## CLI

```
bloodspec lint <path...> [--ruleset <file>] [--format text|json|sarif]
bloodspec --help
bloodspec --version
```

- `<path>` is a file path, or `-` to read one document from stdin.
- `--ruleset` names a YAML or JSON rules file. The file is loaded with the same parser; rule evaluation is not implemented in this revision.
- `--format` selects diagnostic output. Default is `text`.
- Exit codes: `0` clean, `1` load or lint errors, `2` CLI usage error.

## Build and test

Requires Blood 0.0.23 and Clang 16+.

```
blood check
blood test
blood lint
blood build -o bloodspec
```

## Roadmap

1. Unified YAML/JSON loader, line-offset span index, CLI, tests, and CI (this revision).
2. OpenAPI 3.0/3.1 and JSON Schema document model and built-in checks.
3. Custom YAML rules.
4. SARIF 2.1.0 output for lint findings, beyond the load-diagnostic SARIF in this revision.
