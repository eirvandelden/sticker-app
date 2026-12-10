# Delivery account: pin-appkit-and-mvpa-by-tag

## Behaviour delivered

The Gemfile pins appkit and mvpa-css by tag `7.0.0`. The lock moves only those two gems. CI calls appkit's `rails-ci.yml` at the major tag `@7`. The app behaves as before.

## Evidence

- Lock diff against the merge base shows only appkit and mvpa-css.
- First-run page compared with an `origin/main` snapshot at 1400px and 375px: same render.

## Check results

All pass: `bin/rails test` (365 runs, 0 failures), rubocop, brakeman, importmap audit, erb_lint, herb linter, i18n check, bundler-audit and the Steep sequence.

## Review outcome

One round by the Claude reviewer at af83ff9: no findings. No Codex round, as the plan says.

## Limitations

- Only the public first-run page was compared in a browser. The parent dashboard and admin user list were not, because the local system-test driver fails with `* is not a valid URL`. The test suite covers them.
- The `ci / system-test` job fails on `origin/main` for the same Chrome 158 reason. It is out of scope.
