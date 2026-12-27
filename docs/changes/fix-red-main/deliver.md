# Delivery account: fix-red-main

## Behaviour delivered
- System tests pass again on Chrome 158 and later: a test-only `ClearsChromeStorageWithoutWildcardOrigin` module backports Capybara's upstream reset fix (commit `0a1a87bbce`) onto 3.40.0. New `SessionResetTest` proves cookies and local storage are cleared and a reset with a dialog open still signs out.
- Steep passes on 2.2.0 and 2.1.0: `config/rbs_rails.rb` skips the two ActiveStorage models the RBS collection already types, and `User#avatar_displayable?` is nil-safe.
- Bundler Audit is clean: action_text-trix, crass, rubyzip, kamal and rdoc moved to fixed versions.
- Dependabot bumps folded in (replaces #230, #229, #228, #227, #226, #225, #224, #223, #215).
- `page_structure_test.rb` `sign_in` now waits for the session-transfer redirect (race on Chrome 159).

## Evidence and checks
- `bin/rails test`: 368 runs, 0 failures. `SEED=29572 bin/rails test:system` and an unseeded run: 31 runs, 0 failures, 0 errors, 0 skips each.
- Rubocop, Brakeman, Bundler Audit, importmap audit, erb lint, i18n, herb, Steep 2.2.0 and 2.1.0 all pass.
- One-time mutation check: moving the origin read outside the alert-retry block makes the dialog test fail with `UnexpectedAlertOpenError`.
- Two system runs showed errors while other panes ran tests at the same time; both reruns on a quiet machine were clean.

## Review
Round 1: two nits (unsaved avatar test, closing the fixture file), both fixed. Round 2: no findings.
