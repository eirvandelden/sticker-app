# Plan: Child dashboard counts only cards waiting for their reward

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-29). Type: bugfix. Delivery: autonomous. Codex: no.

## Problem

On the child dashboard, the line under the sticker card ("You've completed N cards so far 🎁") counts every completed card, also the cards whose reward the parent already gave. A child who got a reward for a card still sees that card in the number. The parent dashboard counts only cards that wait for their reward, so parent and child see different numbers for the same child. Cause: `app/views/child/dashboard/_card.html.erb:45` counts `child_profile.sticker_cards.where.not(completed_at: nil)`.

## Proposed outcome

The child dashboard number counts only the cards that are completed and not yet rewarded (`StickerCard#rewardable?`), the same number the parent dashboard shows. The line says the cards wait for their reward ("1 card is waiting for its reward 🎁"), in en, nl and it. When no card waits for a reward, the line is not shown.

## Affected users and systems

- Children, on the child dashboard (`Child::DashboardController#show`).
- The Turbo Stream card refresh: `ChildProfile#broadcast_card_refresh` renders the same partial, so live updates get the fix too.
- Not affected: parents; the parent views already use `ChildProfile#rewardable_sticker_cards_count`.

## Constraints

- Personal repository; autonomous delivery without Codex.
- No new gems, packages, system tools, migrations or deploy-file changes. Nothing needs approval under playbook rules 8, 9, 11, 12 or 13.
- The new text exists in en, nl and it, with `one` and `other` forms, and passes `bin/check_i18n_normalized`.
- Bug fix rule: the regression test comes first and fails before the fix.

## In scope

- `app/views/child/dashboard/_card.html.erb`: take the count from `ChildProfile#rewardable_sticker_cards_count`, render the line only when that count is positive, and give the line the id `dom_id(child_profile, :rewardable_cards)`.
- Replace the locale key `child.dashboard.completed` with `child.dashboard.rewardable_cards` in `config/locales/en.yml`, `nl.yml` and `it.yml`.
- Integration tests in `test/integration/child_flow_test.rb`.

## Out of scope

- The parent views (they already count correctly).
- `ChildProfile#rewardable_sticker_cards_count` itself and its query cost.
- The confetti logic.
- The `else` branch with `child.dashboard.no_card` in `_card.html.erb`: it cannot be reached, because `ChildProfile#display_sticker_card` always returns a card (`active_sticker_card` provisions one). It stays as it is; removing it is a follow-up for a separate branch.

## Acceptance criteria

- A child with one rewarded card and one completed card that waits for its reward sees "1 card is waiting for its reward 🎁". Today that child sees "You've completed 2 cards so far 🎁".
- A child whose only completed card is already rewarded sees no rewardable-cards line.
- A child with no completed card at all sees no rewardable-cards line.
- A Dutch-speaking child with two cards that wait for their reward sees "2 kaarten wachten op je beloning 🎁".

## Decisions

- Type is bugfix; cause is clear and located — keep the interview to 1–3 questions (brainstorm).
- The child view uses `ChildProfile#rewardable_sticker_cards_count` instead of `sticker_cards.where.not(completed_at: nil).count` — same number as the parent views (brainstorm).
- Regression test comes first and fails before the fix — bug fix rule (brainstorm).
- Parent views do not change — they already use `rewardable_sticker_cards_count` (brainstorm, rejected alternative).
- Reword the line in en, nl and it to say the cards wait for their reward — after the critique: "so far" reads as a running total, so "completed 1 card so far" is false for a child with 5 rewarded cards and 1 waiting.
- Hide the line when the count is zero — "0 cards" gives the child no useful information.
- Accept the existing method's query cost — the parent dashboard already pays it, and a family's card history stays small.
- Deliver autonomously without Codex — chosen in the delivery-mode question; a fresh Claude critiques the plan and Claude alone reviews the code.

## Open questions

None.

## Design

### Domain terms

- Rewardable card: a sticker card that is completed and whose reward is not yet given (`StickerCard#rewardable?`). No new terms; `GLOSSARY.md` holds no sticker terms and gets none from this change.

### Diagrams

Not affected: no object, association or state changes; one view line changes its data source.

### Signatures

Not affected: no Ruby method is added or changed. The view calls the existing `ChildProfile#rewardable_sticker_cards_count` (`@rbs () -> Integer`).

Checked by: steep check

### Complexity

`rewardable_sticker_cards_count` loads the child's sticker cards once, then runs two `COUNT` queries per card (`positive_count` and `negative_count`, through `completed?` and `required_stickers`); `reward_given?` is in memory. The parent dashboard already pays this cost per child; the child dashboard now pays it once per render instead of one `COUNT` query. A family-sized card history keeps this small. No query-count test: the cost is the accepted cost of the existing method, which this change does not touch.

### Invariants

- The child dashboard shows the same rewardable-card count as the parent dashboard, because both call `ChildProfile#rewardable_sticker_cards_count`. Enforced by the shared method. The first acceptance test proves the child side: the rendered count equals `@profile.rewardable_sticker_cards_count`. The parent side is already covered by the existing parent tests.

### Alternatives

- Chosen: call `child_profile.rewardable_sticker_cards_count` in the partial, store it in a local, and render `<p id="<%= dom_id(child_profile, :rewardable_cards) %>">` with `t("child.dashboard.rewardable_cards", count:)` only when the count is positive. The id follows the parent view's `dom_id(child, :reward_badge)` pattern and lets tests assert absence without depending on the count.
- Rejected: an inline query `sticker_cards.where(reward_given: false).where.not(completed_at: nil).count` — cheaper, but a second definition of "rewardable" that can drift from `StickerCard#rewardable?` (completion is computed from stickers, `completed_at` is a stamp).
- Rejected: a new helper or presenter — one call site does not justify it.

No architect agents ran: the fix was agreed in the brainstorm and touches one view line.

## Design decisions

- The new key is `child.dashboard.rewardable_cards`, mirroring `parent.dashboard.rewardable_cards`; the old key `child.dashboard.completed` is removed because no other view uses it.
- Locale text: en `one: "1 card is waiting for its reward 🎁"`, `other: "%{count} cards are waiting for their reward 🎁"`; nl `one: "1 kaart wacht op je beloning 🎁"`, `other: "%{count} kaarten wachten op je beloning 🎁"`; it `one: "1 scheda aspetta il tuo premio 🎁"`, `other: "%{count} schede aspettano il tuo premio 🎁"`.
- The unreachable `no_card` branch is left alone (critique finding 1).

## Integration points

- `ChildProfile#broadcast_card_refresh` (`app/models/child_profile.rb:54`) re-renders `child/dashboard/card` over Turbo Streams; it gets the same output.

## Files that change

- `test/integration/child_flow_test.rb` — four regression/behaviour tests below.
- `app/views/child/dashboard/_card.html.erb` — count source, zero guard, line id, new key.
- `config/locales/en.yml`, `config/locales/nl.yml`, `config/locales/it.yml` — `child.dashboard.completed` replaced by `child.dashboard.rewardable_cards`.

## Order of work

1. Write the integration test for the first acceptance criterion (one rewarded card, one waiting card → "1 card is waiting for its reward 🎁" in `#rewardable_cards`). Run it; watch it fail (the id and the text are missing; the old line says 2).
2. Write the two zero-count tests (only card rewarded; nothing completed), asserting `assert_select "##{dom_id(@profile, :rewardable_cards)}", count: 0` and no `child.dashboard.completed` text for the count the old code renders (1 and 0). Run them; watch them fail because the old line shows.
3. Write the Dutch test (two waiting cards, `@child.update!(locale: "nl")`; `ApplicationController#set_locale` reads `Current.user.locale`). Run it; watch it fail.
4. Add `child.dashboard.rewardable_cards` to en, nl and it, and remove `child.dashboard.completed`.
5. Change `_card.html.erb`: `rewardable = child_profile.rewardable_sticker_cards_count`; render the `<p>` with the id and the new key only when `rewardable.positive?`. Leave the `else` branch as it is.
6. Run `bin/rails test test/integration/child_flow_test.rb`, then `bin/rails test`, `bin/rails test:system`.
7. Run `bin/rubocop`, `bin/erb_lint --lint-all --allow-no-files`, `npx @herb-tools/herb-lint`, `bin/brakeman`, `bin/bundler-audit`, `steep check`, `bundle exec ruby ./bin/check_i18n_normalized`.
8. Load the child dashboard in a browser for a child with a rewarded and a waiting card; confirm the line reads "1 card is waiting for its reward 🎁", and disappears after the parent marks it rewarded.

## Risks

- Hiding the line changes the layout of the card section at zero; acceptable, the parent dashboard does the same.
- Tests depend on the en locale strings; they build the expected text with `I18n.t`, as the existing tests do.

## Proof

- One rewarded card and one waiting card show "1 card is waiting for its reward 🎁" → `test/integration/child_flow_test.rb` `test "child dashboard counts only cards waiting for their reward"`
- Only card already rewarded shows no line → `test/integration/child_flow_test.rb` `test "child dashboard hides the rewardable cards line once every completed card is rewarded"`
- No completed card shows no line → `test/integration/child_flow_test.rb` `test "child dashboard hides the rewardable cards line when no card is completed"`
- Dutch child with two waiting cards sees "2 kaarten wachten op je beloning 🎁" → `test/integration/child_flow_test.rb` `test "child dashboard shows the rewardable cards line in Dutch"`
- Invariant: the child dashboard renders `ChildProfile#rewardable_sticker_cards_count`, the method the parent dashboard uses → `test/integration/child_flow_test.rb` `test "child dashboard counts only cards waiting for their reward"` (asserts the rendered count equals `@profile.rewardable_sticker_cards_count`)

Per changed file, the unit tests expected:
- `app/views/child/dashboard/_card.html.erb`: covered by the integration tests above; no new public Ruby method, and `ChildProfile#rewardable_sticker_cards_count` already has unit tests in `test/models/child_profile_test.rb`.

Test setup: fixtures `users(:user)`, `child_profiles(:one)`, `sticker_cards(:one)`. `sticker_cards(:one)` carries one penalty (`stickers(:one)`, `kind: 1`), so its `required_stickers` is 2: create 2 positive stickers to complete it, then `@card.reload.update!(reward_given: true)`. Reuse the setup of the existing test "a completed card that already received its reward is not offered for confetti" for the AC1 state, completing the next card with positives up to its `required_stickers`. For the Dutch test, set `@child.update!(locale: "nl")` and build the text with `I18n.t("child.dashboard.rewardable_cards", count: 2, locale: :nl)`. Assert presence and absence through `##{dom_id(@profile, :rewardable_cards)}`, and the text with `I18n.t("child.dashboard.rewardable_cards", count: …)`.

---
Domain skills applied: rails-testing, rails-ui, glossary.

## Critique

### Round 1 (claude -p --model opus)

- The no-card test can never pass: `display_sticker_card` always returns a card, so the `no_card` branch is unreachable → fixed (dropped the no-card criterion and test; the `else` branch is out of scope and named as a follow-up)
- The hide tests could pass before the fix, because an absence check on the count-0 text misses the old count-1 line → fixed (the line gets the dom id `rewardable_cards`; absence is asserted on that id and on the old text)
- The invariant Proof named a test that never renders a parent view → fixed (the invariant now states the child side, proved by comparing the rendered count with `@profile.rewardable_sticker_cards_count`)
- Keeping the "completed so far" wording makes the fixed number read as false → fixed (Etienne chose to reword en, nl and it; new key `child.dashboard.rewardable_cards`; Dutch acceptance test added)
- Complexity said up to three count queries per card; it is two → fixed (Complexity rewritten)
- Step 6 left out Bundler Audit → fixed (`bin/bundler-audit` added to the checks)
- Test setup left out the penalty fixture and the `reload` before marking a card rewarded → fixed (Test setup names both and reuses the existing confetti test setup)
