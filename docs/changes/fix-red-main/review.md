# Review: fix-red-main

## Round 1 — 2026-12-27T09:02:05Z — 9ecf48e

Checks run locally on 9ecf48e: `bin/rails test` (367 runs, 0 failures, 0 errors, 0 skips), `bin/rails test:system` unseeded (31 runs, 0 failures, 0 errors, 0 skips, Chrome 159), `bin/rubocop`, `bin/brakeman --no-pager`, `bin/bundler-audit`, `bin/importmap audit`, `bin/erb_lint --lint-all --allow-no-files`, `npx @herb-tools/linter`, `bin/check_i18n_normalized` and `steep _2.2.0_ check` all pass. `sig/rbs_rails/app/models/active_storage/` holds only `variant_record.rbs`.

Bugs: none found. `ClearsChromeStorageWithoutWildcardOrigin` matches upstream commit `0a1a87bbce` call for call (origin read inside the alert-retry block, rescue scoped to the wildcard clear only, `@browser` guard and chromedriver-below-73 `super` kept). `rbs_rails:all` shells out to `rbs_rails all`, which loads `config/rbs_rails.rb`. The `avatar_displayable?` rewrite returns the same value as before.

Security: none found. Lockfile-only bumps, all same major; Gemfile and package.json unchanged.

Compliance: each acceptance criterion has its proof. Reset clears cookies and local storage: `SessionResetTest` "resetting the session clears cookies and local storage". Reset with a dialog open: `SessionResetTest` "resetting the session with a dialog open still signs the visitor out". Confetti isolation and `confirm_dialog_test`: the green system suite. Avatar: `UserAvatarTest` two new tests. Steep, Bundler Audit and regressions: the local runs above. PR CI green: checkable only after `deliver`. Every test named in `## Proof` exists. No existing test was weakened, skipped or deleted; `page_structure_test.rb` gains an assertion.

Design: public methods `reset!` and `avatar_displayable?` carry inline RBS as signed. No N+1, no glossary `Avoid:` words.

- [ ] Nit: The new avatar tests cover only "saved attachment" and "no attachment", so they do not prove the plan's invariant "true only for an avatar that is attached and saved". The case that separates `avatar_displayable?` from `avatar.attached?` (an attached but unsaved avatar, for example after a failed upload re-renders the form) has no test; a regression to `avatar.attached?` passes both. Add a test that attaches an invalid avatar (as the spoofed-content-type test does) and asserts `avatar_displayable?` is false — `test/models/user_avatar_test.rb:28` → fixed (Test avatar_displayable? for an unsaved avatar and close the fixture file)
- [ ] Nit: `file_fixture("avatar.png").open` leaves the file handle open after the test. The plan named `fixture_file_upload("avatar.png", "image/png")`, which manages the file; the block form of `File.open` also closes it — `test/models/user_avatar_test.rb:30` → fixed (Test avatar_displayable? for an unsaved avatar and close the fixture file)

## Round 2 — 2026-12-27T09:03:53Z — 9ecf48e

Reviewed: `git diff origin/main...HEAD` at 9ecf48e, plus the uncommitted change to `test/models/user_avatar_test.rb` that another session made while this round ran. Checks run locally: `bin/rails test` (367 runs, 0 failures, 0 errors, 0 skips), `bin/rails test test/models/user_avatar_test.rb` with the uncommitted change (5 runs, 0 failures), `SEED=29572 bin/rails test:system` and one unseeded `bin/rails test:system` (31 runs, 0 failures, 0 errors, 0 skips each, Chrome 159), `bin/rubocop`, `bin/brakeman --no-pager`, `bin/bundler-audit`, `bin/importmap audit`, `bin/erb_lint --lint-all --allow-no-files`, `npx @herb-tools/linter`, `bin/check_i18n_normalized`, `steep _2.2.0_ check` and `steep _2.1.0_ check` all pass. One earlier system run failed with `SQLite3::BusyException: database is locked` while the other session ran tests on the same `storage/test.sqlite3`; reruns were green. That is the shared worktree, not the diff.

Bugs: none found. `ClearsChromeStorageWithoutWildcardOrigin` matches upstream commit `0a1a87bbce` (fetched with `gh api`) line for line in `clear_browser_data` and `current_origin`; the split into `blank_the_page` keeps the origin read inside the alert-retry block, as the plan requires. No name in the module collides with a Capybara 3.40.0 method. The `page_structure_test.rb` pattern `%r{/session/transfers/}` matches the real `session_transfer` route, so its new assertion is not vacuous.

Security: none found. Lockfile-only bumps, all same major (herb 0.11 → 0.12 is the 0.x minor Etienne accepted); `Gemfile`, `package.json`, workflows and the `Dockerfile` are unchanged. kamal 2.13.0's new `net-scp`/`net-sftp` constraints resolve to gems already in the lockfile.

Compliance: every acceptance criterion has its proof, as Round 1 lists; every test named in `## Proof` exists; no existing test was weakened, skipped or deleted. The uncommitted avatar test change closes both Round 1 nits in substance: it adds "avatar displayable is false for an attached avatar that was not saved" and opens the fixture with block-form `File.open`. Their `→` slots stay for the closer.

Design: `reset!` and `avatar_displayable?` carry inline RBS as signed; the new helpers are private. No Law of Demeter chain beyond Capybara's own driver calls, no N+1, no glossary `Avoid:` word.

No new findings.
