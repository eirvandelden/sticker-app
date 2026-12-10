# Plan: Pin appkit and mvpa-css by semver tag

Author: Etienne van Delden. Status: accepted (2026-12-10). Type: chore. Delivery: autonomous. Codex: no.

## Problem

The Gemfile pins appkit at SHA `42e22b3` (release 6.0.0 of 2026-11-13) and mvpa-css at SHA `6e4fc63` (release 6.0.0 of 2026-11-11). Both gems now publish semver releases with git tags: appkit `7.0.0` (2026-12-02) and mvpa-css `7.0.0` (2026-11-26). Both changelogs tell hosts to pin `tag: "X.Y.Z"`. CI calls appkit's reusable `rails-ci.yml` at `@main`, so a breaking appkit change reaches this repository's CI at once. The repository's own Dependabot auto-merge workflow already calls appkit at `@7`.

## Proposed outcome

The Gemfile pins both gems by tag `7.0.0`, and the lock names them as `appkit (7.0.0)` and `mvpa-css (7.0.0)`. CI calls `rails-ci.yml` at the moving major tag `@7`. The app behaves as before.

## Affected users and systems

Nobody sees a change. `Gemfile`, `Gemfile.lock` and `.github/workflows/ci.yml` change.

## Constraints

- Approved permissions (Etienne, 2026-12-10): bump the two `Gemfile` lines and refresh the lock for `appkit` and `mvpa-css` only, with `bundle update appkit mvpa-css --conservative` (playbook rule 11); edit `.github/workflows/ci.yml` (rule 13). No gem is added or removed. No `bundle update` of all gems.
- Install gems with `bi`. Ruby is pinned in `.ruby-version` (4.0.10).
- Facts checked on 2026-12-10: tag `6.0.0` of mvpa-css is exactly `6e4fc63`; tag `7.0.0` of mvpa-css is `5be8a4d` (35 commits ahead). appkit `7.0.0` is `0cb8402` (98 commits ahead of `42e22b3`). The only runtime-relevant files that differ are `lib/mvpa/css/version.rb`, `lib/appkit/version.rb` and appkit's install generator templates. Neither gem changes a stylesheet, a view or a locale.
- The app never reads `Appkit::BASE_VERSION`, `Appkit::VERSION` or `Mvpa::Css::VERSION` (grep of `app`, `lib`, `config`, `test`).

## In scope

- `Gemfile`: `tag: "7.0.0"` replaces `ref:` on both gem lines.
- `Gemfile.lock`: regenerated for those two gems; nothing else moves.
- `.github/workflows/ci.yml`: `rails-ci.yml@main` becomes `rails-ci.yml@7`, as appkit 7.0.0 "Upgrading" step 3 says.

## Out of scope

- Any other dependency, including Dependabot PRs #215, #216 and #220.
- Any view, stylesheet, locale or app code change.
- Other workflow edits. The Dependabot auto-merge workflow already calls appkit `@7`.
- The `dependencies` skill text in dotfiles, which still says personal gems use SHAs. Propose it in a separate change.
- The failing local and CI system-test driver (`* is not a valid URL`); that is its own change under rule 25.

## Acceptance criteria

- `Gemfile` names `tag: "7.0.0"` for appkit and for mvpa-css, and has no `ref:` on either line.
- `Gemfile.lock` shows `appkit (7.0.0)` and `mvpa-css (7.0.0)`, each with `tag: 7.0.0`, and `git diff origin/main...HEAD -- Gemfile.lock` shows no other gem moved.
- `.github/workflows/ci.yml` calls `eirvandelden/appkit/.github/workflows/rails-ci.yml@7`.
- `bin/rails test`, `bin/rubocop`, `bin/brakeman`, `bin/importmap audit`, `bin/erb_lint --lint-all --allow-no-files`, the i18n check and `bundle exec bundler-audit check` pass locally, and the PR's CI jobs pass except for any that `origin/main` already fails.
- The app renders as before: the sign-in page, the parent dashboard and the admin user list load without error at 1400px and 375px and look like the screenshots taken before the bump.

## Decisions

- Pin both gems at `7.0.0`, the newest release — Etienne said "appkit has been updated and released" and chose to wait for it before pinning both by tag.
- Edit `ci.yml` to `@7` — Etienne approved the workflow edit on 2026-12-10 (rule 13).
- Autonomous delivery without Codex — Etienne chose it on 2026-12-10.

## Open questions

None.

## Design

### Domain terms

Not affected: no domain term changes. "Pin" here means the `Gemfile` constraint that fixes a gem's version.

### Diagrams

Not affected: no object, table or message changes.

### Signatures

Not affected: no Ruby class or method changes.

Not checked: the change touches no Ruby source.

### Complexity

Not affected: no new code path and no query.

### Invariants

- The lock moves only appkit and mvpa-css, enforced by `git diff origin/main...HEAD -- Gemfile.lock` in Proof.

### Alternatives

- Pin `tag: "7.0.0"` for both (chosen): matches both changelogs and leaves a readable version in the Gemfile and lock.
- Keep SHAs and only edit `ci.yml`: rejected, since both changelogs recommend tags and the SHAs hide the version.
- Pin the moving major tag `7` in the Gemfile: rejected, because a re-pointed tag changes what a locked build resolves without a Gemfile change.

## Design decisions

- `ci.yml` follows the moving major tag `@7`, as appkit's changelog says, while the Gemfile pins the exact `7.0.0`. The two can differ by a minor release; Dependabot raises the Gemfile pin.

## Integration points

- appkit `rails-ci.yml` at tag `7` (reusable workflow).
- GitHub tags `7.0.0` of `eirvandelden/appkit` and `eirvandelden/mvpa.css`.

## Files that change

- `Gemfile` — `tag: "7.0.0"` on both gem lines.
- `Gemfile.lock` — regenerated for appkit and mvpa-css.
- `.github/workflows/ci.yml` — `@main` becomes `@7`.

## Order of work

1. Before any edit, take a baseline: open the sign-in page, the parent dashboard and the admin user list at 1400px and 375px and keep a screenshot of each.
2. Edit the two `Gemfile` lines. Run `bundle update appkit mvpa-css --conservative`. Run `git diff origin/main...HEAD -- Gemfile.lock` and confirm only those two gems move. If anything else moves, stop and report. Repeat the check after every rebase onto `origin/main`.
3. Edit the `uses:` line of `ci.yml` to `@7`.
4. Run `bin/rails test`, `bin/rubocop`, `bin/brakeman`, `bin/importmap audit`, `bin/erb_lint --lint-all --allow-no-files`, `npx @herb-tools/herb-lint`, the i18n check, `bundler-audit check`, and the Steep sequence (`bin/rbs --collection=rbs_collection.yml collection install --frozen && bin/rails db:prepare rbs_rails:all`, then `steep check`), each through `delivery-evidence run`.
5. Check by eye at 1400px and 375px: the same three pages, against the baseline. Record the result with `delivery-evidence record`.
6. Re-read the diff. Run `review` and `deliver`, then `finish` in auto mode (`ship --no-merge`: it marks the PR ready and waits for green CI). Etienne's `/finish` is the merge approval; the coordinator never merges.

## Risks

- appkit `7.0.0` is 98 commits past `42e22b3` and mvpa-css `7.0.0` is 35 past `6e4fc63`. The file lists show only version files and generator templates for runtime code, but the test suite and the visual check are the proof.
- Local system tests fail here with `* is not a valid URL`, and `origin/main`'s CI system-test job fails the same way. That failure is not part of this change.
- A Dependabot auto-merge during delivery can move other gems on `origin/main`; the lock check uses the merge base for that reason.
- `@7` is a moving tag: a later appkit 7.x changes CI without a diff here. That is the changelog's stated intent.

## Proof

- Gemfile names `tag: "7.0.0"` twice and no `ref:` → check: `grep -n -E "appkit|mvpa" Gemfile`
- Lock shows `appkit (7.0.0)` and `mvpa-css (7.0.0)` and moves no other gem → check: `git diff origin/main...HEAD -- Gemfile.lock`
- Invariant: only appkit and mvpa-css move, enforced by step 1 of the order of work → check: `git diff origin/main...HEAD --stat -- Gemfile.lock` and a read of the hunks
- `ci.yml` calls `rails-ci.yml@7` → check: `grep -n "rails-ci" .github/workflows/ci.yml`
- The suite and linters pass → check: `bin/rails test`, `bin/rubocop`, `bin/brakeman`, `bin/importmap audit`, `bin/erb_lint --lint-all --allow-no-files`, `npx @herb-tools/herb-lint`, `bundle exec ruby ./bin/check_i18n_normalized`, `bundle exec bundler-audit check`, and the Steep sequence above (appkit 7.0.0 changes its shipped RBS)
- The app renders as before → check: browser pass at 1400px and 375px over the sign-in page, the parent dashboard and the admin user list, compared with the baseline screenshots of step 1

A configuration change has no tests of its own; the existing suite proves the app still works.

---
Domain skills applied: dependencies.

## Critique

### Round 1 (claude -p --model opus)

- Step 5 let the coordinator run `finish` to merge, against §7a → fixed (the last step now ends at `finish` in auto mode, `ship --no-merge`; Etienne's `/finish` merges)
- The local checks left out `steep check`, which CI runs, though appkit 7.0.0 changes its shipped RBS → fixed (the Steep sequence joins step 4 and the Proof)
- "Same markup" had no baseline → fixed (step 1 takes baseline screenshots; the criterion now compares against them and drops "same markup")
- `git diff origin/main` can show unrelated gems after a Dependabot auto-merge → fixed (the checks use `origin/main...HEAD`, repeated after each rebase; a Risks line names the cause)
- The checks left out the herb linter that CI runs → fixed (`npx @herb-tools/herb-lint` joins step 4 and the Proof)
