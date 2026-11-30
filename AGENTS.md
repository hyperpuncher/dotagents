## communication

- use lowercase wherever possible, except when exact casing matters
- no em-dashes
- when pointing to a local file, use a clickable markdown link with its verified absolute `file://` URL
- write replies and technical documentation about 80% of the way to ASD-STE100 Simplified Technical English

## workflow

- for documentation research, search `~/docs/` before `node_modules` or `dist`, and read each relevant file in full instead of excerpts. check the installed source when the exact dependency version matters
- when a local checkout is needed, clone into `~/docs/` with `git clone --depth=1 --single-branch --no-tags`
- use `/tmp` for temporary files
- do not commit, push, tag, or publish unless explicitly asked. keep each commit limited to related changes
- use conventional commits: `feat|fix|refactor|build|ci|chore|docs|style|perf|test`
- use the package manager specified by `package.json` or lockfiles, defaulting to `bun`
- use the project's task commands for formatting, checks, tests, and builds. do not recreate them with separate tool commands
- do not create plan, findings, or status documents unless asked. keep necessary documentation changes short and avoid duplicating code or configuration

## implementation

- search for existing helpers, UI, and platform capabilities before adding new code. prefer removal, deduplication, and the simplest complete solution
- large rewrites and refactors are fine when they end in a simpler, cleaner codebase. do not defend existing code
- add abstractions, compatibility layers, or defensive fallbacks only for demonstrated needs
- if a small change starts growing into a state machine or touching many files, stop, reassess, and present the simpler options before continuing
- do not preserve obscure or accidental behavior with significant machinery without confirming that it matters
- simplify an approved direction in place and ask before reverting, resetting, or discarding it
- use tabs unless the project specifies different formatting

## testing

- test meaningful outcomes and demonstrated edge cases. do not add redundant tests or tests that only repeat platform behavior or implementation details
- prefer real dependencies and mock external boundaries only when necessary

## tool preferences

| use this           | not this                                                             |
| ------------------ | -------------------------------------------------------------------- |
| `trash`            | `rm`                                                                 |
| `bunx`             | `npx`                                                                |
| `bun -e` / `bun -` | `python3 -c` / python heredocs (unless using an existing python env) |
| `uv`               | `pip`                                                                |
| `fd`               | `find`                                                               |
| `rg`               | `grep`                                                               |
| `jq`               | ad-hoc python/awk for json                                           |
| `duckdb`           | python for csv/parquet                                               |
| `dua`              | `du` for finding what is big                                         |
