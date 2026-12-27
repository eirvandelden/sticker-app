# Delivery account: show-owed-allowance-on-parent-dashboard

## Behaviour delivered

- The parent dashboard row shows owed allowances in the status line beside the ready-cards text, for example "1 card ready to reward! · 💰 2× € 5,00 zakgeld".
- Each owed kind gets one Give button labelled with one period's amount ("💰 € 5,00"). Its aria-label names the action and the kind ("Geef € 5,00 zakgeld"). One press marks the oldest owed period given, through the unchanged payment endpoint.
- The child's own page uses the same Give button partial; its `dl` with "1 payment still owed" stays.
- Amounts are formatted as euros per locale (en "€5.00", nl "€ 5,00", it "5,00 €").
- A row with nothing owed is unchanged. A row with only a card ready keeps its earlier button and line style. Three rows fit above the tab bar on an iPhone 12 mini, also when each has a card ready and both kinds owed.
- The system tests run on Cuprite instead of Selenium (`selenium-webdriver` and `rubyzip` are gone from the lockfile), which removes the Chrome 159 teardown error "* is not a valid URL".
- The dashboard runs no extra allowance queries and no more sticker queries than main (27 for the fixtures).

## Changes against the accepted plan

- Give buttons show the amount only. With the full "💰 Give €5.00" label and CSS-only tightening, the worst case still overflowed the tab bar by 94.5 px; Etienne chose shorter labels. Recorded in plan.md Decisions.
- After delivery Etienne asked to replace Selenium with Cuprite in this change (plan amended and accepted 2026-12-24, critique round 2). `page.driver.browser.execute_cdp` became `page.driver.browser.page.command`, since Ferrum's `Browser#command` talks to the browser, not the page. `process_timeout: 30` and `timeout: 30` give Chrome time to start on a cold runner.
- Meanwhile PR #232 (`fix-red-main`) merged into `main` with a Selenium backport for the Chrome 159 teardown, the Steep fix and the gem bumps. Etienne chose to keep Cuprite on top of it (2026-12-27): this branch dropped its own gem update, and Cuprite replaces `selenium-webdriver` and the backport. `test/system/session_reset_test.rb`, new on `main`, is ported: Cuprite answers an unhandled dialog by itself, so the dialog test now covers a dialog answered before the reset.
- The Give button became a shared partial (`shared/_allowance_give_button`), and `dashboard_status_line` takes the ready-card count from the row (`ready_cards:`), so the cards are counted once.

## Evidence (all at 85ab74e)

- `bin/rails test`: 389 runs, 1491 assertions, 0 failures. `bin/rails test:system`: 33 runs, 299 assertions, 0 failures, 0 errors; run 4 times in a row on the final code, no flake, no teardown error. One earlier run raised `Ferrum::TimeoutError` at Chrome start; `timeout: 30` fixed it.
- `bin/rubocop`, `bin/erb_lint --lint-all --allow-no-files`, `npx @herb-tools/linter` (0 errors, 2 known layout hints), `bundle exec ruby ./bin/check_i18n_normalized`, `steep check` (after regenerating the ignored `sig/`): clean.
- `bin/brakeman`: no warnings. `bin/importmap audit`: no vulnerable packages. `bundle exec bundler-audit check`: no vulnerabilities.
- Browser: Chrome 159 emulating an iPhone 12 mini. All 11 `parent_dashboard_fit_test` bodies pass, now on Cuprite.
- Regression tests watched fail before their fix: the Give form's hidden `kind` field, the card-ready-only row style (11.9px against 14px), the sticker query count (35 against 27).

## Review

Ten Claude reviewer rounds (Codex: no). Rounds 1 to 4 raised 3 Important and 5 Nit findings; all are fixed. Round 5 found nothing. Round 6 (Cuprite) raised 2 Important and 2 Nit findings: 3 fixed, 1 dismissed with a reason (the repeated `page.driver.browser.page.command` chain; the plan prescribes it). Rounds 7 and 8 found nothing; round 8 covered a gem update that the rebase onto `main` later dropped. Round 9 (after the rebase) raised 1 Important finding on the dialog test, fixed. Round 10 found nothing. Two Round 6 fixes ("Wait for the session transfer..." and the gem-update commit's fix) no longer exist as commits: `main` already contains the same wait, and the gem bumps.

## Limitations

- CI `system-test` on Cuprite is unproven until the branch is pushed; locally it passed 4 full runs in a row.
- Cuprite answers a dialog that no test handles, so a Selenium-style "dialog open at reset" case cannot be tested any more. The dialog test covers a dialog answered before the reset.
- The generated `sig/` is ignored by git; it needed its two stale `active_storage` files removed before `steep check` passed locally.
- No live refresh of the allowance line after a payment or a newly granted period on other open dashboards. The amount is the allowance's current amount, not one stored per period.
- Nobody has confirmed that an `AllowancePeriod` row exists for Serena in production. After deploy, check her allowance's `next_due_on` and its periods if her row shows nothing.
