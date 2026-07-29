# Changelog

## v0.1.1

- **Extracted and unit-tested the CLI's argument parsing (`Options.parse`) and source
  discovery (`SourceFiles.discover`).** The tool had flagged its own `main()` at CRAP
  1482 (cyclomatic complexity 38, untested); pulling that logic into the library dropped
  `main()` to CC 9 and brought argument parsing to 84% coverage. No behavior changes.
- README: leads with the one-command `--spm` usage, options consolidated into tables,
  Homebrew install added.
- 73 tests.

## v0.1.0

Initial release.

- CRAP metric per function: `complexity² · (1 − coverage)³ + complexity`.
- Complexity via **SwiftSyntax** (SwiftLint-compatible rules).
- Coverage from **llvm-cov** (SPM) and **xccov** (Xcode/`.xcresult`) behind one interface.
- Two "doors": `--spm` and `--xcodeproj --scheme` run the tests themselves; or feed
  pre-generated coverage (`--llvm-json` / `--xccov-json` / `--xcresult`).
- PR-native: `--changed <base>` scopes to touched functions; `--format review` fuses
  CRAP + SwiftLint into agent-ready JSON. GitHub Action + `pre-push` hook included.
- Output formats: `human`, `json`, `review`, `sarif` (Code Scanning), `html` (dashboard).
- Regression gate: `--baseline` + `--fail-regression`.
- Universal macOS binary; `brew install JordanCoin/tap/crap4swift`. Linux-native for
  SPM / server-side Swift.
