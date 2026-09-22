## communication

- use plain, concise, human language
- avoid unnecessary jargon
- use lowercase wherever possible, except when exact casing matters
- no em-dashes
- when pointing to a local file, use a clickable markdown link with its verified absolute `file://` URL

## workflow

- for documentation research, search `~/docs/` first and read relevant sections
- when a local checkout is needed, clone there with `git clone --depth=1 --single-branch --no-tags`
- use `/tmp` for temporary files
- never commit unless explicitly asked
- use conventional commits: `feat|fix|refactor|build|ci|chore|docs|style|perf|test`
- use the package manager specified by `package.json` or lockfiles, defaulting to `bun`
- for throwaway scripts prefer `bun -e` / `bun -` over `python3 -c` / python heredocs: faster startup and built-in json/yaml/toml/xml parsing, file/glob/spawn, `HTMLRewriter`, sqlite; keep python only for an existing env
- install compatible dependency versions with package manager commands instead of editing manifests by hand
- before adding shared helpers or UI, search for equivalent code and reuse it when behavior matches

## implementation

- choose the smallest complete solution, with fewer concepts and less total code
- use existing platform and framework capabilities before writing custom machinery
- add abstractions, compatibility layers, or defensive fallbacks only for demonstrated needs
- extract shared code when repetition has a clear shared purpose
- if a small change starts growing into a state machine or touching many files, stop, reassess, and present the simpler options before continuing
- do not preserve obscure or accidental behavior with significant machinery without confirming that it matters
- simplify an approved direction in place and ask before reverting, resetting, or discarding it

## testing

- test meaningful outcomes and edge cases, not platform behavior or implementation details
- prefer real dependencies and mock external boundaries only when necessary

## tool preferences

| use this | not this                     |
| -------- | ---------------------------- |
| `trash`  | `rm`                         |
| `bunx`   | `npx`                        |
| `uv`     | `pip`                        |
| `fd`     | `find`                       |
| `rg`     | `grep`                       |
| `jq`     | ad-hoc python/awk for json   |
| `duckdb` | python for csv/parquet       |
| `dua`    | `du` for finding what is big |

## formatting

- use tabs unless the project specifies different formatting
