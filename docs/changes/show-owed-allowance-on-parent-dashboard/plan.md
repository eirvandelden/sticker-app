# Plan: Show owed allowance on the parent dashboard

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-24). Type: bugfix. Delivery: autonomous. Codex: no.

## Problem

A parent cannot see on the parent dashboard that a child's allowance payment is owed. Etienne set up zakgeld for his daughter Serena, deployed, and over the weekend saw no sign on the dashboard that it was due. The owed status and the "💰 Mark given" button exist only on each child's own page, which the parent does not open to check payments. The button also does not say how much to hand over.

## Proposed outcome

When a child has an owed allowance period, that child's dashboard row says so in the same status line that counts the cards ready to reward, with the amount. A button per owed kind marks one period given and shows the amount of one period. The child's own page shows the same button label. A row with nothing owed looks exactly as it does today, and three children still fit above the tab bar on an iPhone 12 mini, also in the worst case.

## Affected users and systems

- Parents and admins on the parent dashboard (`Parent::ChildrenController#index`) and on a child's own page (`Parent::ChildrenController#show`).
- The dashboard row partial `parent/children/_dashboard_progress`, which Action Cable also re-renders (`ChildProfile#broadcast_card_refresh`).
- The shared partial `shared/_allowances` (child's own page with a button; child dashboard without one).
- The payment endpoint `Parent::AllowancePaymentsController#create`, unchanged: it marks the oldest owed period of a kind given and redirects to the dashboard.

## Constraints

- PR #196: three children must fit above the tab bar on an iPhone 12 mini (375×728 CSS px). A row with nothing owed keeps its current height.
- Commit 67e368d is the precedent: the row shows a badge line plus a button when a card is ready.
- Commit 0ce3339: allowance settings stay on the child's own page. Only the owed status and the pay button come to the dashboard.
- Views follow the journal markup rules (dl/dt/dd, section). `shared/_allowances` keeps its `dl`.
- The index preloads `allowances: :allowance_periods`; `Allowance#owed_periods` filters in memory. `test/integration/parent/children_index_allowances_query_test.rb` allows at most 2 allowance queries; `test/integration/allowance_summary_test.rb` holds a baseline of 3 for the child's own page.
- No environment loads `rails-i18n` (`i18n-tasks` only reads its files), so `number_to_currency` gives "$5.00" in every locale today. The app locales must define the full currency format.
- i18n keys for en, nl and it. Checks: `bin/rails test`, `bin/rails test:system`, `bin/rubocop`, `steep check`, `bin/erb_lint --lint-all --allow-no-files`, `npx @herb-tools/herb-lint`, `bundle exec ruby ./bin/check_i18n_normalized`, `bin/brakeman`, `bin/bundler-audit` if present.
- Permissions approved: replace the `selenium-webdriver` gem with `cuprite` (Etienne, 2026-12-24, after delivery: the Selenium teardown error "* is not a valid URL" keeps `system-test` red under Chrome 159). Cuprite drives Chrome through Ferrum over the DevTools protocol, which `execute_cdp` already uses. No other gems or packages, no system tools, no migrations, no deploy files. Gems install with `bi`.

## In scope

- One status line in the dashboard row that joins the ready-cards part and one part per owed allowance kind.
- One "Give" button per owed kind in the dashboard row, labelled with one period's amount.
- The same amount label on the "Give" button on the child's own page.
- Euro formatting per locale (`number.currency.format` in en, nl, it).
- Model methods for "owed" and "period amount", a helper for the status line, the row CSS, and tests.
- Fix `test/integration/parent_ui_test.rb`'s "no badge" premise (see Risks).
- Replace `selenium-webdriver` with `cuprite` for the system tests: `Gemfile`, `Gemfile.lock`, `test/application_system_test_case.rb`, and the 8 `execute_cdp` calls in 3 files (`test/application_system_test_case.rb` 2, `test/system/parent_dashboard_fit_test.rb` 5, `test/system/preferences_test.rb` 1). They become `page.driver.browser.page.command(...)`: `Ferrum::Browser#command` talks to the browser, not the page, so it cannot take `Emulation.*`.

## Out of scope

- Allowance settings on the dashboard.
- Paying several periods with one press.
- Storing the amount per period (periods read the allowance's current amount).
- Live (Action Cable) refresh after a payment or after `grant_due_period!` on other open dashboards.
- Changes to `AllowancePeriodGrantingJob`, `Allowance#grant_due_period!` or the payment endpoint.
- `Transfer`.
- Checking production data for Serena (Etienne's own step, see Verification note).
- The `steep` red (generated `sig/rbs_rails`): a separate branch.
- Gem advisories other than those listed in the Decisions line on the gem update: a separate branch. The `scan_ruby` red (rubyzip) is not worked on here, but only `selenium-webdriver` depends on `rubyzip` in `Gemfile.lock`, so removing Selenium probably clears it; the delivery records the real result.

## Acceptance criteria

- Serena owes one zakgeld period of €5 and has no card ready: her dashboard row shows the status line "💰 €5.00 pocket money" and a Give button labelled "💰 €5.00". In Dutch: "💰 € 5,00 zakgeld" and "💰 € 5,00".
- Serena also has a card ready: the line reads "1 card ready to reward! · 💰 €5.00 pocket money", followed by the Mark Rewarded and Give buttons.
- Serena owes two zakgeld periods: the line reads "💰 2× €5.00 pocket money"; one press of the Give button "💰 €5.00" marks the oldest period given and returns to the dashboard, which then reads "💰 €5.00 pocket money".
- Serena owes zakgeld but not kleedgeld: only the zakgeld part and the zakgeld button show.
- Serena owes nothing and has no card ready: her row shows no status line and no Give button, the same markup as today.
- On Serena's own page, the owed zakgeld shows the Give button "💰 €5.00"; the `dl` with "1 payment still owed" stays.
- Three children, each with a card ready and both kinds owed, fit above the tab bar on an iPhone 12 mini with Dutch labels.
- The system tests run on Cuprite: `bin/rails test:system` passes with no "* is not a valid URL" teardown error, `selenium-webdriver` is gone from `Gemfile` and `Gemfile.lock`, and the CI `system-test` check is green.

## Decisions

- Show only owed kinds in the dashboard row — a row with nothing owed keeps its height (PR #196 fit rule).
- Keep one period per press, same endpoint — same behaviour as the child page.
- Deliver autonomously, without Codex — a fresh Claude critiques the plan; Claude alone reviews the code (no further reason given).
- The button shows how much to give per allowance — the parent sees what to hand over without opening settings.
- The button shows one period's amount, not the total owed — the label matches what one press records.
- The child page's Give button shows the amount too — one label for the same action everywhere.
- Format the amount as euros per locale, with `number.currency.format` keys in the en, nl and it app locales — Dutch shows "€ 5,00"; no dependency is added.
- On the dashboard row, the allowance to give joins the ready-cards text in one status line — one text line instead of two keeps the row short.
- Use the model-backed design — logic on the models (playbook), unit-tested, no euro math repeated in ERB.
- Several owed periods read as count times period amount ("2× €5.00") — the line and the button show the same figure.
- The worst case (three rows, each with a card ready and both kinds owed) must fit too — no case may push a child off the first screen.
- If the worst case does not fit, the implementer may change CSS only; label changes stop the delivery with a `Decision needed:` line and the measured overflow — the agreed labels stay as agreed.
- Give buttons show the amount only ("💰 € 5,00"), on both pages, and a row's buttons share one line — with CSS alone the worst case still overflowed the tab bar by 94.5 px; Etienne chose shorter labels over a scroll. If it still overflows, the delivery stops again with the measured overflow.
- Pre-existing failures on main (2 Steep errors in generated `sig/rbs_rails` files; bundler-audit rubyzip, which the Selenium removal probably clears as a side effect) are recorded as limits of this delivery and fixed on separate branches — keeps this change to one concern.
- Update action_text-trix, bootsnap, crass, kamal, puma and rdoc to their patched versions in this change, with `bundle update <gem> --conservative` — Etienne's answer on 2026-12-27: the pre-push `bundle-audit` hook refused the push for these advisories, which `main` already carries. This is a dependency change he approved; no plan critique ran on it.
- Replace Selenium with Cuprite in this change, to fix the Chrome 159 system-test teardown "* is not a valid URL" — Etienne's request after delivery (2026-12-24); no reason given beyond the red check. The gem swap is approved by that request.

## Open questions

None.

## Design

### Domain terms

New terms, to add to `GLOSSARY.md` on acceptance:

- **Owed period** — an `AllowancePeriod` with `given: false`. Avoid: unpaid period, debt.
- **Owing allowance** — an `Allowance` with at least one owed period.
- **Period amount** — one period's `amount_cents` in euros; what one press of Give records.
- **Status line** — the one line in a dashboard row that joins the ready-cards part and the owing-allowance parts with " · ". Its element keeps the id `reward_badge`.

### Diagrams

Before (dashboard row knows only cards):

```mermaid
classDiagram
  class ChildProfile {
    +rewardable_sticker_cards_count() Integer
    +zakgeld() Allowance?
    +kleedgeld() Allowance?
  }
  class Allowance {
    +amount_cents Integer
    +owed_periods() Array~AllowancePeriod~
  }
  class AllowancePeriod { +due_on Date; +given bool }
  ChildProfile "1" --> "0..2" Allowance
  Allowance "1" --> "*" AllowancePeriod
  class _dashboard_progress
  _dashboard_progress ..> ChildProfile : rewardable_sticker_cards_count
```

After:

```mermaid
classDiagram
  class ChildProfile {
    +rewardable_sticker_cards_count() Integer
    +owing_allowances() Array~Allowance~
  }
  class Allowance {
    +owed_periods() Array~AllowancePeriod~
    +owed?() bool
    +period_amount() BigDecimal
  }
  class DashboardHelper {
    <<Parent::DashboardHelper>>
    +dashboard_status_line(child, ready_cards) String?
  }
  ChildProfile "1" --> "0..2" Allowance
  Allowance "1" --> "*" AllowancePeriod
  DashboardHelper ..> ChildProfile : ready count, owing_allowances
  DashboardHelper ..> Allowance : kind, owed_periods.size, period_amount
  class _dashboard_progress
  _dashboard_progress ..> DashboardHelper : status line
  _dashboard_progress ..> ChildProfile : owing_allowances (one Give per kind)
  class _allowances
  _allowances ..> Allowance : period_amount (Give label)
```

### Signatures

`Allowance` — a child's recurring pocket money or clothing money.

```ruby
# Tells whether at least one period is due but not yet given.
#: () -> bool
def owed?

# Returns one period's amount in euros, the sum one Give press records.
#: () -> BigDecimal
def period_amount
```

`ChildProfile` — a child and the sticker goal, sticker cards and allowances that belong to them.

```ruby
# Returns the allowances with an owed period, pocket money first.
#: () -> Array[Allowance]
def owing_allowances
```

`Parent::DashboardHelper` (new, `app/helpers/parent/dashboard_helper.rb`) — presentation only. It declares `# @rbs module-self: ActionView::Base`, as `app/helpers/application_helper.rb` does, so `t` and `number_to_currency` pass `steep check`. It carries `# i18n-tasks-use t("parent.dashboard.allowance_owed.zakgeld")` and `.kleedgeld` comments for the dynamic key.

```ruby
# Joins the ready-cards part and one part per owing allowance with " · "; nil when there is neither.
#: (ChildProfile child, ready_cards: Integer) -> String?
def dashboard_status_line(child, ready_cards:)
```

Locale keys (en / nl / it), kept normalized:

- `number.currency.format`, the full set in every locale (with fallbacks on, a partial nl hash gives "$ 5,000"): en `unit: "€"`, `format: "%u%n"`, `separator: "."`, `delimiter: ","`, `precision: 2`; nl `unit: "€"`, `format: "%u %n"`, `separator: ","`, `delimiter: "."`, `precision: 2`; it `unit: "€"`, `format: "%n %u"`, `separator: ","`, `delimiter: "."`, `precision: 2`. Add `number.currency.format.*` to `ignore_unused` in `config/i18n-tasks.yml`: no code calls `t` on it, and `test/i18n_test.rb` runs `i18n-tasks health`.
- `parent.actions.mark_allowance_given`: "💰 %{amount}" in en, nl and it (amount only, see Decisions). Each Give button also gets an `aria-label` from a new key `parent.actions.mark_allowance_given_label`: en "Give %{amount} %{kind}", nl "Geef %{amount} %{kind}", it "Paga %{amount} %{kind}", with `%{kind}` the lower-case kind name, so a screen reader still hears the action.
- `parent.dashboard.allowance_owed.zakgeld` and `.kleedgeld`, each `one`/`other`: en "💰 %{amount} pocket money" / "💰 %{count}× %{amount} pocket money", "clothing allowance"; nl "zakgeld" / "kleedgeld"; it "paghetta" / "indennità abbigliamento".

Views:

- `_dashboard_progress`: keeps `child:` as its only local. After the progress `<p>`, renders `<p id="<dom_id(child, :reward_badge)>">` with `dashboard_status_line(child, ready_cards:)` when it is present, where `ready_cards` is `child.rewardable_sticker_cards_count`, counted once per row and reused for the Mark Rewarded check. Then, only when at least one button exists, one wrapper `<div>` that holds Mark Rewarded (when a card is ready) and one `render "shared/allowance_give_button"` per `child.owing_allowances`. Existing selectors stay valid: they are descendant selectors (`#…_dashboard_row form[action=?]`, the broadcast test's `at_css`).
- `shared/_allowance_give_button` (new, locals `allowance:`, `payments_path:`): one `button_to t("parent.actions.mark_allowance_given", amount:)` to `payments_path`, `params: { kind: allowance.kind }`, class `button-success`, with the `aria-label` from `parent.actions.mark_allowance_given_label`. Both pages render it, so the label lives in one place.
- `shared/_allowances`: keeps its `dl`; it renders `shared/_allowance_give_button` instead of its own `button_to`.
- `dashboard_row.css`: the status line gets its own rule (`[id^="reward_badge_"]`; `dom_id(child, :reward_badge)` gives `reward_badge_child_profile_N`): it wraps instead of cutting off with an ellipsis. With one button, the grid places the status line in column 1 and the wrapper in column 2, so a row with only a card ready looks as it does today. With two or more buttons (`:has(> form + form)`), the status line and the wrapper each span both columns, and the wrapper lays its buttons out like the row's `> footer` grid (two equal columns), or with flex-wrap if three short buttons then share one row. The progress row's grid stays as it is. Tighten (CSS only) until the worst-case fit test passes.

Checked by: steep check

### Complexity

- Parent dashboard: 0 extra queries; `owing_allowances` reads the preloaded `allowances: :allowance_periods`. `_dashboard_progress` counts the ready cards once (`rewardable_sticker_cards_count` runs two sticker COUNT queries per card) and passes the count to `dashboard_status_line`, so the dashboard stays at main's 27 sticker queries for the fixtures. The index query test stays at ≤2 allowance queries, now with owed periods in its setup.
- Child's own page and child dashboard: the label only adds `period_amount`, no query; baseline 3 holds.
- Broadcast (`broadcast_card_refresh`, child not preloaded): it renders `child/dashboard/card`, then `_child_card`, then `_dashboard_progress`, all on the same instance. `_child_card` loads `allowances` and each `allowance_periods`; `_dashboard_progress` reuses them. This "0 extra" holds only while `_child_card` stays ahead of `_dashboard_progress` in that method. At most 1 + 2 queries per broadcast; a child has at most two allowances (unique index on `child_profile_id, kind`).
- In memory: O(periods) per child.

### Invariants

- `owing_allowances` never returns an allowance whose periods are all given; enforced by `select(&:owed?)` in `ChildProfile#owing_allowances`.
- `owing_allowances` lists pocket money before clothing money; enforced by the `[zakgeld, kleedgeld]` order.
- `period_amount` is greater than 0; enforced by the `amount_cents > 0` validation.
- A row with nothing owed and no card ready renders no status line and no Give button; enforced by the nil guard in `dashboard_status_line` and the empty `owing_allowances`.
- One press records one period; the endpoint is unchanged and the label shows `period_amount`.

### Alternatives

- **View-only design** (rejected): only the partials, CSS and locales change. Fewest files, but `amount_cents / 100.0` and the owed filter repeat in two partials, with no unit tests; it breaks the playbook rule that logic lives on the model that owns the data.
- **Total to give in the line** (rejected): "💰 €10.00 pocket money to give" with a "Give €5.00" button. The line and the button disagree, and "to give" lengthens the line.
- **Separate allowance `dl` in the row** (rejected by Etienne): adds a second text line per row and threatens the fit rule.

## Design decisions

- The status line element keeps the id `reward_badge`, so the existing reward system tests keep working; renaming it is not needed for this fix.
- `Parent::DashboardHelper` holds only the string assembly (i18n and `number_to_currency`); the models hold no view formatting.
- The amount-only Give label gets an `aria-label` that names the action and the kind, so the shorter visible label loses nothing for assistive technology.

## Integration points

- `Parent::AllowancePaymentsController#create` (unchanged endpoint, POST with `kind`).
- `ChildProfile#broadcast_card_refresh` re-renders `_dashboard_progress` and `_child_card`.
- `bin/check_i18n_normalized` and `i18n-tasks` (dynamic keys need `i18n-tasks-use` comments, as `shared/_allowances` does today).

## Files that change

- `app/models/allowance.rb` — `owed?`, `period_amount`.
- `app/models/child_profile.rb` — `owing_allowances`.
- `app/helpers/parent/dashboard_helper.rb` (new) — `dashboard_status_line`.
- `app/views/parent/children/_dashboard_progress.html.erb` — status line and Give buttons.
- `app/views/shared/_allowances.html.erb` — renders the shared Give button.
- `app/views/shared/_allowance_give_button.html.erb` (new) — the Give button with its amount label and aria-label, shared by both pages.
- `app/assets/stylesheets/3_modules/dashboard_row.css` — status line span and button grid.
- `config/locales/en.yml`, `nl.yml`, `it.yml` — currency format, Give label, owed parts.
- `config/i18n-tasks.yml` — only if `number.currency.*` is flagged unused.
- `Gemfile`, `Gemfile.lock` — `selenium-webdriver` out, `cuprite` in (test group).
- `Gemfile.lock` — six gems to patched versions (action_text-trix 2.1.21, bootsnap 1.27.1, crass 1.0.10, kamal 2.13.0, puma 8.2.1, rdoc 8.2.0).
- `test/application_system_test_case.rb` — `driven_by :cuprite`, and `emulate_phone`/`clear_phone_emulation` send the CDP command through Ferrum.
- `test/system/preferences_test.rb`, `test/system/parent_dashboard_fit_test.rb` — the `execute_cdp` calls move to the Ferrum command call.
- Tests: `test/integration/parent/children_dashboard_layout_test.rb`, `test/integration/parent_ui_test.rb`, `test/integration/parent/children_index_allowances_query_test.rb`, `test/integration/parent/children_index_sticker_query_test.rb` (new), `test/integration/allowance_summary_test.rb`, `test/controllers/parent/allowance_payments_controller_test.rb`, `test/models/allowance_test.rb`, `test/models/child_profile_test.rb`, `test/helpers/parent/dashboard_helper_test.rb` (new), `test/system/parent_dashboard_fit_test.rb`.

## Order of work

1. Write the regression test: the parent dashboard row of a child with an owed zakgeld period shows "💰 €5.00 pocket money" and a Give form to `parent_child_allowance_payments_path` (`children_dashboard_layout_test.rb`). Run it, watch it fail.
2. Write the worst-case fit system test (Dutch, three rows, card ready, both kinds owed, Dutch Give labels, status line not cut off). Run it, watch it fail. It is the only stop condition, so it comes early.
3. Add the `number.currency.format` keys (full set, en, nl, it), add `number.currency.format.*` to `ignore_unused`, and add `parent.dashboard.allowance_owed.*`. Confirm with `bundle exec i18n-tasks health`.
4. Add `Allowance#owed?` and `#period_amount` with unit tests.
5. Add `ChildProfile#owing_allowances` with unit tests.
6. Add `Parent::DashboardHelper#dashboard_status_line` with helper tests (`module-self`, `i18n-tasks-use` comments).
7. Add the "💰 Give €5.00" label assertion to `allowance_summary_test.rb`; watch it fail. Then, in one step, change `mark_allowance_given` to take `%{amount}` and change both call sites (`_dashboard_progress`, `shared/_allowances`).
8. Change `_dashboard_progress` markup and `dashboard_row.css`; make the regression test and the worst-case fit test pass, with all existing fit tests. If CSS alone cannot make the worst case fit, stop with `Decision needed:` and the measured overflow.
9. Update the "no badge" premise in `parent_ui_test.rb`; add the remaining integration tests; extend the query-count test setup with owed periods and confirm ≤2.
10. Run every check from Constraints.
11. Swap the driver (after the dashboard work passes on Selenium, apart from the known teardown error "* is not a valid URL", so a failure points at one change): confirm the Ferrum command API against the installed gems (`browser.page.command`, and `set_viewport`/`resize` for the phone size), replace `selenium-webdriver` with `cuprite` through `bi`, switch `driven_by`, move the `execute_cdp` calls, run `bin/rails test:system` locally (every test passes), then re-run every check. The teardown error comes from Chrome 159, so a local run may never have shown it: the CI `system-test` check on the pushed branch is the proof that it is gone.
## Risks

- **Phone fit.** Fixture child `one` owes zakgeld (`owed_period_one`), so every existing fit test that renders that row gains a status line and a Give button: the "card ready" tests, and also "three children with no card ready…" (`parent_dashboard_fit_test.rb:33`). The worst case adds about one button row and one wrapped line per row. CSS alone may not be enough; the agreed fallback is to stop and ask.
- **`parent_ui_test.rb` "tells the parent how many cards are ready"** asserts no `reward_badge` for child `one`, which now owes zakgeld. The behaviour change is intended: the test marks `owed_period_one` given first, so its premise (nothing to report) holds, and the test still proves "no card ready → no ready-cards text".
- **`mark_allowance_given` gains `%{amount}`.** A call without `amount:` does not raise: I18n renders the literal "💰 Give %{amount}". The key and both call sites change in one step, after the label assertion exists, so the assertion catches it.
- **Cuprite behaves differently from Selenium.** Cuprite clicks at coordinates and waits for the page differently, so a system test that passed on Selenium can fail or flake. The fit test measures layout through JavaScript and device emulation, which Ferrum supports; if a test needs more than the call-site change, fix the test, never skip it. If Cuprite does not remove the teardown error, stop with `Decision needed:` and the output.
- **Viewport reset.** Ferrum sets its own 1400×1400 window with `Emulation.setDeviceMetricsOverride`, so `Emulation.clearDeviceMetricsOverride` in the teardowns also clears that size. `Capybara.reset_sessions!` follows, so this is probably harmless; if a test shows otherwise, restore the size with `page.driver.browser.resize` instead of clearing.
- **Gem swap and CI.** CI installs gems from `Gemfile.lock`; `bundler-audit` and `scan_ruby` read it too. Cuprite pulls in `ferrum` and its dependencies: the lockfile diff is read before commit. The appkit rails-ci workflow already provides Chrome. Removing `selenium-webdriver` also drops `rubyzip` from the lockfile, so `scan_ruby` should turn green; record the actual CI result.
- **Locale at broadcast time.** The broadcast renders with the default locale, as today. Out of scope.
- **Steep and `BigDecimal`.** `rbs_collection.lock.yml` includes `bigdecimal`; if `Integer#to_d` is not typed, use `BigDecimal(amount_cents) / 100`.

## Proof

- Owed zakgeld, no card ready → line "💰 €5.00 pocket money" and a Give button "💰 €5.00" → `test/integration/parent/children_dashboard_layout_test.rb` `test_dashboard row shows the owed allowance and a give button with the amount`
- Card ready and owed zakgeld → joined line → `test/integration/parent/children_dashboard_layout_test.rb` `test_dashboard status line joins ready cards and owed allowance`
- Two owed periods → "2×"; one press marks the oldest and returns to the dashboard showing one → `test/integration/parent/children_dashboard_layout_test.rb` `test_giving from the dashboard pays one period and the line counts down`
- Zakgeld owed, kleedgeld not → only zakgeld part and button → `test/integration/parent/children_dashboard_layout_test.rb` `test_dashboard row shows only owed kinds`
- Nothing owed, no card ready → no status line, no Give button → `test/integration/parent_ui_test.rb` `test_parent dashboard tells the parent how many of a child's cards are ready to reward` (premise fixed) and `test/integration/parent/children_dashboard_layout_test.rb` `test_dashboard row without anything owed has no give button`
- A row with only a card ready keeps the button and line style it had before → `test/system/parent_dashboard_fit_test.rb` `test_a row with only a card ready keeps the button and line style it had before allowances`
- Child's own page shows the Give button "💰 €5.00" with its aria-label and keeps the dl → `test/integration/allowance_summary_test.rb` `test_parent card lists allowances as dt and dd with mark given` (label assertion added)
- Dutch formatting "€ 5,00" in the status line → `test/helpers/parent/dashboard_helper_test.rb` `test_dashboard_status_line formats the amount in Dutch`
- Dutch Give buttons "💰 € 5,00" and "💰 € 30,00", all buttons of a row on one line, and a status line that is not cut off (`scrollWidth <= clientWidth`) → `test/system/parent_dashboard_fit_test.rb` `test_three children with a card ready and both allowances owed fit above the tab bar in Dutch`
- Worst case fits → `test/system/parent_dashboard_fit_test.rb` `test_three children with a card ready and both allowances owed fit above the tab bar in Dutch`
- Query count: the parent dashboard runs at most 2 allowance queries with owed periods present → `test/integration/parent/children_index_allowances_query_test.rb` `test_index does not issue a query per child for allowances`
- Query count: the parent dashboard runs no more sticker queries than main (27 for the fixtures) → `test/integration/parent/children_index_sticker_query_test.rb` `test_index counts each child's ready cards once`
- Query count: the child's own page stays at the baseline of 3 → `test/integration/allowance_summary_test.rb` `test_child show runs the same allowance queries as before`
- Invariant: `owing_allowances` excludes fully given allowances, enforced by `ChildProfile#owing_allowances` → `test/models/child_profile_test.rb` `test_owing_allowances skips an allowance whose periods are all given`
- Invariant: pocket money first, enforced by `ChildProfile#owing_allowances` → `test/models/child_profile_test.rb` `test_owing_allowances lists pocket money before clothing money`
- Invariant: one press records one period → `test/controllers/parent/allowance_payments_controller_test.rb` existing `test_marking a payment given marks the oldest owed period`
- Cuprite drives the system tests with no teardown error → check: `bin/rails test:system` runs every system test with no error, `grep -c selenium Gemfile Gemfile.lock` prints 0 for both files, and the CI `system-test` check is green on the pushed branch
- The audit is clean after the gem update → check: `bundle exec bundler-audit check` prints "No vulnerabilities found", and `bin/rails test` and `bin/rails test:system` stay green

Per changed file, the unit tests expected:

- `app/models/allowance.rb`: `Allowance#owed? is true with an owed period`, `is false when every period is given`, `is false without periods`; `Allowance#period_amount returns euros from cents`.
- `app/models/child_profile.rb`: `ChildProfile#owing_allowances returns the owed kinds`, `skips an allowance whose periods are all given`, `lists pocket money before clothing money`, `is empty without allowances`.
- `app/helpers/parent/dashboard_helper.rb`: `dashboard_status_line returns nil with nothing ready or owed`, `returns the ready-cards part alone`, `returns one owed part alone`, `prefixes the count for several owed periods`, `joins ready cards and two owed kinds with a dot`, `formats the amount in Dutch`, `formats the amount in Italian` ("5,00 €").

Test setup: fixtures `child_profiles(:one)` (owes zakgeld via `owed_period_one`, kleedgeld up to date), `:two` (card ready), `:three`; extra allowances and periods created inline per test, as `allowance_payments_controller_test.rb` does. System tests use Chrome device emulation as `parent_dashboard_fit_test.rb` already does.

## Verification note for Etienne

Nobody has confirmed that an `AllowancePeriod` row exists for Serena in production. `AllowancePeriodGrantingJob` runs daily at 6am, in production only. After deploy, open the dashboard; if Serena's row shows no allowance, check her allowance's `next_due_on` and its `AllowancePeriod` rows.

---
Domain skills applied: rails-architecture, rails-ui, software-design, glossary, rails-testing.

## Critique

### Round 1 (Claude, claude -p --model opus --permission-mode plan)

- The plan claimed rails-i18n loads in test but not production; it loads in no environment, so number_to_currency gives "$5.00" everywhere today → fixed (Constraints line corrected, the "Currency in tests vs production" risk removed; verified with bin/rails runner)
- The nl and it currency hashes lacked unit and precision, so fallbacks would give "$ 5,000" and i18n-tasks health would flag missing keys → fixed (every locale now gets the full set: unit, format, separator, delimiter, precision)
- ignore_unused for number.currency was conditional, but i18n-tasks health in test/i18n_test.rb will flag it → fixed (now a fixed step: add number.currency.format.* to ignore_unused)
- A mark_allowance_given call without amount does not raise; it renders the literal placeholder, and the order of work left a window with that bug → fixed (risk rewritten; step 7 adds the label assertion first, then changes the key and both call sites in one step)
- The status line inherits nowrap and ellipsis from the row p rule, so a long line can cut off unseen by the fit test → fixed (status line gets its own rule and wraps; the worst-case fit test checks scrollWidth against clientWidth)
- CSS alone cannot give two equal button columns on the planned markup without halving the progress bar, while Decisions allow only CSS later → fixed (buttons now sit in one wrapper div, rendered only when a button exists; one button keeps the current two-column placement)
- The worst-case fit test, the only stop condition, came last → fixed (it is now step 2, written and watched fail before the model work)
- The broadcast render order was stated wrongly → fixed (Complexity now names the real order and the dependency on _child_card rendering before _dashboard_progress)
- The new helper lacked module-self for Steep and i18n-tasks-use comments for the dynamic key → fixed (both named in Signatures and in step 6)
- No test covered the Dutch Give button label → fixed (the worst-case fit test asserts the Dutch Give labels; an Italian helper case is added too)
- The Phone fit risk missed the "three children with no card ready" fit test → fixed (risk now lists it)

### Round 2 (Claude, claude -p --model opus --permission-mode plan)

- `Ferrum::Browser#command` sends to the browser, not the page, so the obvious port of `execute_cdp` fails → fixed (Files that change and step 11 name `page.driver.browser.page.command`)
- "Three call sites" was wrong; there are 8 calls in 3 files → fixed (In scope lists the count per file)
- Removing Selenium also removes `rubyzip`, so the rubyzip red likely clears here, contradicting "separate branch" → fixed (Out of scope, the Decision and the Gem swap risk now record the side effect and that the delivery records the real result)
- Step 11 required a green Selenium run, but `system-test` on Selenium is the red check → fixed (step 11 now says "passes apart from the known teardown error")
- Clearing the device metrics override also clears Ferrum's 1400×1400 viewport → fixed (new Risk "Viewport reset" with the `resize` fallback)
- The Proof rests on CI because a local run may not show the Chrome 159 error → fixed (step 11 says CI `system-test` is the proof)
- Nit: no blank line before `## Risks` → fixed (blank line added)
