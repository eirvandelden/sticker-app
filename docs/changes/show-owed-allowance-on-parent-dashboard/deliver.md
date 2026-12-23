# Delivery account: show-owed-allowance-on-parent-dashboard

## Behaviour delivered

- The parent dashboard row shows owed allowances in the status line beside the ready-cards text, for example "1 card ready to reward! · 💰 2× € 5,00 zakgeld".
- Each owed kind gets one Give button labelled with one period's amount ("💰 € 5,00"). Its aria-label names the action and the kind ("Geef € 5,00 zakgeld"). One press marks the oldest owed period given, through the unchanged payment endpoint.
- The child's own page uses the same Give button partial; its `dl` with "1 payment still owed" stays.
- Amounts are formatted as euros per locale (en "€5.00", nl "€ 5,00", it "5,00 €").
- A row with nothing owed is unchanged. A row with only a card ready keeps its earlier button and line style. Three rows fit above the tab bar on an iPhone 12 mini, also when each has a card ready and both kinds owed.
- The dashboard runs no extra allowance queries and no more sticker queries than main (27 for the fixtures).

## Changes against the accepted plan

- Give buttons show the amount only. With the full "💰 Give €5.00" label and CSS-only tightening, the worst case still overflowed the tab bar by 94.5 px; Etienne chose shorter labels. Recorded in plan.md Decisions.
- The Give button became a shared partial (`shared/_allowance_give_button`), and `dashboard_status_line` takes the ready-card count from the row (`ready_cards:`), so the cards are counted once.

## Evidence (all at b7bf070)

- `bin/rails test`: 386 runs, 1484 assertions, 0 failures.
- `bin/rubocop`, `bin/erb_lint --lint-all --allow-no-files`, `npx @herb-tools/linter`, `bundle exec ruby ./bin/check_i18n_normalized`: clean.
- `bin/brakeman`: no warnings. `bin/importmap audit`: no vulnerable packages.
- Browser: Chrome 159 emulating an iPhone 12 mini. All 11 `parent_dashboard_fit_test` bodies pass with no assertion failure.
- Regression tests watched fail before their fix: the Give form's hidden `kind` field, the card-ready-only row style (11.9px against 14px), the sticker query count (35 against 27).

## Review

Five Claude reviewer rounds (Codex: no). Rounds 1 to 4 raised 3 Important and 5 Nit findings; all are fixed. Round 5 found nothing.

## Limitations

- Commit `3c452c4` (the review) and this account were committed without a signature, because the 1Password SSH agent was locked. Etienne allowed this on one condition: no merge until every commit on the branch is signed.
- Pre-existing on main, not fixed here, each for its own branch: Chrome 159 fails system tests in teardown with "* is not a valid URL", and 2 RealtimeStickerTest confetti tests fail; bundler-audit flags rubyzip (fix in 3.9.0 or later); `steep check` reports 2 errors in generated `sig/rbs_rails` active_storage files. `npm ci` also printed `npm audit` warnings for the locked dev packages.
- No live refresh of the allowance line after a payment or a newly granted period on other open dashboards. The amount is the allowance's current amount, not one stored per period.
- Nobody has confirmed that an `AllowancePeriod` row exists for Serena in production. After deploy, check her allowance's `next_due_on` and its periods if her row shows nothing.
