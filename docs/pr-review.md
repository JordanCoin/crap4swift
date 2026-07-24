# crap4swift PR review

Turn crap4swift from a whole-repo gate into a **PR-scoped, agent-grounded review**.

## The idea

Most AI PR reviewers read the diff blind and invent concerns. crap4swift instead hands
the agent an **objective, per-function risk map** for exactly the functions the branch
changed — CRAP (untested complexity) + SwiftLint — so it aims its attention at measured
risk instead of guessing.

```
git diff base…HEAD ─▶ changed line ranges ─┐
swift test (coverage) ─▶ CRAP per function ─┼─▶ keep only CHANGED functions
swiftlint on changed files ─▶ violations ───┘        │
                                                      ▼
                              { changed_functions: [{crap, coverage, lint, …}], summary }
                                                      │
                                        review agent ◀┘ ──▶ PR comment / body ──▶ gate
```

## One command

```sh
crap4swift --spm . --changed main --format review    # → agent-review JSON on stdout
```

- `--changed <base>` scopes the report to functions touched vs `<base>` (via `git diff`).
- `--format review` fuses CRAP + SwiftLint per changed function into JSON for an agent.
- Exit `2` if a **changed** function is over threshold — the gate.

Coverage still comes from a full `swift test` run (a changed function's coverage can
come from untouched tests); `--changed` is a *lens* on the result, not a shortcut.

## Three ways to trigger it (you own the entry point)

You don't need git to emit a "PR created" event — you own the command that makes the PR.

1. **Claude / agent creates the PR** (`scripts/pr-review.sh`): runs the tests, builds
   the risk map, feeds it + the diff to the agent, gates, and optionally `gh pr create`s
   with the review in the body. Same entity authors *and* reviews, so there's no
   detection gap.
   ```sh
   CREATE_PR=1 REVIEW_CMD="claude -p" scripts/pr-review.sh main .
   ```
2. **pre-push hook** (`.githooks/pre-push`): the native "before PR" trigger — every PR
   needs a push. Warns (or blocks with `CRAP_BLOCK=1`) when a changed function is over
   threshold. Install: `git config core.hooksPath .githooks`.
3. **GitHub Action** (`.github/workflows/crap4swift-pr.yml`): on `pull_request`, posts a
   sticky risk-map comment and fails the check on the gate. Linux runner for SPM /
   server-side Swift; an iOS app adds a macOS job to produce the `.xcresult` (Door 1).

## Platform note

SPM / server-side Swift → the whole flow runs on a cheap Linux runner (`--spm` runs the
tests itself). iOS → a Mac job generates the `.xcresult`; the scoring + agent + comment
steps run anywhere (`--xccov-json`).
