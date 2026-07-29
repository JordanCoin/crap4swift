# crap4swift

> **Find the code that's actually risky to change** — complex *and* untested — in any
> Swift package or iOS app. Then hand an AI reviewer a measured risk map instead of a
> blind diff.

**CRAP** = Change Risk Anti-Patterns, a single score per function combining cyclomatic
complexity with test coverage:

```
CRAP(f) = CC(f)² · (1 − coverage(f))³ + CC(f)
```

Fully tested code scores its complexity; untested complexity blows up super-linearly. A
function with 5 branches and no tests is CRAP 30; add tests and it drops to 5. The
canonical threshold is **30**; `--strict` uses **8** (Uncle Bob's stricter bar).

There was no CRAP tool for Swift — this fills that gap.

**What makes it Swift-native, not a port:**
- Complexity from **SwiftSyntax** (the compiler's own parser) — result builders, macros,
  and SwiftUI DSL parse exactly right.
- Coverage from **both** worlds behind one interface: `swift test`/`llvm-cov` for SPM &
  server-side Swift, and Xcode's `xccov`/`.xcresult` for iOS apps.
- Runs the whole thing itself (`--spm`) or consumes coverage you already have.
- **PR-native:** scope to a branch's changed functions and emit an agent-ready risk map
  ([docs/pr-review.md](docs/pr-review.md)).
- Runs on a **Linux CI runner** for SPM / server-side Swift — no Mac required.

## Install

```sh
brew install JordanCoin/tap/crap4swift          # macOS (universal binary)
```

Or grab the binary from [Releases](https://github.com/JordanCoin/crap4swift/releases),
or build from source: `swift build -c release`.

## How it works

Three parts — two language-specific halves feeding a pure core:

- **Complexity** — SwiftSyntax (the compiler's own parser) computes CC per function,
  so result builders, macros, and SwiftUI DSL parse exactly. Rules match SwiftLint's
  `cyclomatic_complexity`: `if guard for while repeat case catch && ||`.
- **Coverage** — two sources behind one `Coverage` type:
  - `--llvm-json` — `llvm-cov export` JSON from `swift test --enable-code-coverage`
    (true per-line segments, reconstructed to LLVM's own line stats).
  - `--xccov-json` / `--xcresult` — Xcode's `xccov` per-function report (matched to
    each function by its own outermost, non-closure entry).
- **Core** — joins complexity to coverage by `(file, line-range)` — never by symbol
  name — applies the missing-coverage policy, scores, sorts, and gates. Zero deps.

## Usage

```sh
# SPM package
swift test --enable-code-coverage
xcrun llvm-cov export -format=text -instr-profile <profdata> <test-binary> > cov.json
crap4swift --path Sources --llvm-json cov.json

# iOS app (from an .xcresult with coverage enabled)
crap4swift --path MyApp --xcresult path/to/Result.xcresult --threshold 30
```

Options: `--path` (repeatable), `--threshold N`, `--strict`, `--missing
pessimistic|optimistic|skip`, `--exclude <substr>`, `--format
human|json|review|sarif|html`, `--changed <base>`, `--baseline <file>`,
`--fail-regression`.

## More ways to run it

```sh
# iOS app — crap4swift runs xcodebuild test on a simulator itself
crap4swift --xcodeproj MyApp.xcodeproj --scheme MyApp \
  --destination 'platform=iOS Simulator,name=iPhone 17' \
  --only-testing MyAppTests    # optional: skip slow UI tests

# SARIF for GitHub Code Scanning (inline annotations on changed lines)
crap4swift --spm . --changed main --format sarif > crap4swift.sarif

# Shareable HTML dashboard
crap4swift --spm . --format html > risk.html

# Regression gate: fail only if a function got worse than a saved baseline
crap4swift --spm . --format json > baseline.json      # on main
crap4swift --spm . --baseline baseline.json --fail-regression   # on the PR
```

## PR review

Scope the report to just the functions a branch changed, fuse in SwiftLint, and hand an
agent an objective risk map instead of a blind diff:

```sh
crap4swift --spm . --changed main --format review    # agent-review JSON; exit 2 gates
```

See [docs/pr-review.md](docs/pr-review.md) for the pre-push hook, the GitHub Action, and
the "Claude creates the PR" flow (`scripts/pr-review.sh`).

**SwiftUI note:** Xcode omits declarative `View` bodies from coverage. The default
`--missing skip` drops functions with no coverage data rather than flagging every
`body`. Use `--missing pessimistic` to surface them.

Exit codes: `0` clean · `1` usage error · `2` a function exceeded the threshold.

## Development

Built test-first. `swift test` — the pure core and coverage parsers run offline in
milliseconds; parser tests validate against **real** captured `llvm-cov` / `xccov`
output (matching LLVM's and xccov's own summary numbers to the digit).

## Credits & inspiration

The CRAP metric was introduced by **Alberto Savoia and Bob Evans** (2007) with
[crap4j](http://www.crap4j.org/). crap4swift stands directly on the shoulders of:

- [**unclebob/crap4java**](https://github.com/unclebob/crap4java) — Robert C. Martin's
  Java implementation; the direct inspiration and the source of the `--strict` (8)
  threshold philosophy.
- [**minikin/cargo-crap**](https://github.com/minikin/cargo-crap) — the Rust
  implementation, whose module split (coverage · complexity · merge · score · report)
  and `--missing` policy shaped this design.
- crap4j and crap4dotnet — the earlier language siblings.

Complexity counting follows [SwiftLint](https://github.com/realm/SwiftLint)'s
`cyclomatic_complexity` rule for familiarity.

## License

MIT — see [LICENSE](LICENSE).
