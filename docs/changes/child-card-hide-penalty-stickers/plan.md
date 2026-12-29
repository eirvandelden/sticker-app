# Plan: Child card hides penalty stickers

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-29). Type: bugfix. Delivery: autonomous. Codex: no.

## Problem

A child who gets a penalty sees a ❌ on their open sticker card. The ❌ fills a square on the card, among the earned stickers, in the order the stickers were given. Empty squares show a ⭐, which is also one of the sticker emoji (`Sticker::EMOJI_POOL`), so an empty square looks like an earned sticker. The card is meant to show only what the child earned and how many squares are still open; a penalty only makes the card longer.

## Proposed outcome

The child's open card has `sticker_goal + penalties` squares. Each earned (positive) sticker fills one square, oldest first. Every other square is an empty square: its outline shows, with no ⭐ or other content. A penalty adds one empty square and draws nothing.

## Affected users and systems

- Children, on the child dashboard card (`app/views/child/dashboard/_card.html.erb`).
- The realtime card refresh: `ChildProfile#broadcast_card_refresh` renders the same partial, so live updates follow without change. `test/system/realtime_sticker_test.rb` asserts no `ul.stickers` content and stays green.
- Parents: not affected.

## Constraints

- Penalties keep raising the target: `StickerCard#required_stickers` stays `sticker_goal + negative_count`.
- The progress text (`earned/progress_total_label`), the `<progress>` bar, the new-sticker notification and the completed-card message stay unchanged.
- Regression test first; it fails before the fix.
- Approved permissions: none needed (no gems, system tools, migrations or deploy files).

## In scope

- The sticker list (`ul.stickers`) in the child card partial.
- A new public method `StickerCard#empty_squares`.
- The now-unused `ul.stickers > li.negative` rule in `app/assets/stylesheets/3_modules/sticker_grid.css`.
- The existing child flow test that asserts the ❌ and the ⭐ (`test/integration/child_flow_test.rb`, "child card lists stickers as list items with star slots").
- Glossary terms Penalty and Square in `GLOSSARY.md`.

## Out of scope

- Parent views (`parent/children/_sticker_progress`, `_dashboard_progress`, `parent/stickers/index`) and the sticker notification partial, which keep their ❌.
- The penalty model and `required_stickers`.
- Renaming `kind: :negative` or other code to Penalty.
- Allowance features.

## Acceptance criteria

- A child with goal 3, two earned stickers and one penalty sees 4 squares: two stickers and two empty squares, and no ❌.
- A child with goal 1, no earned stickers and one penalty sees 2 empty squares and no ❌.
- An empty square shows no ⭐ or other text, but its outline still shows.
- Earned stickers appear oldest first, before the empty squares, also when a penalty was given between them.

## Decisions

- Draw only earned (positive) stickers; the other squares are empty — agreed in the brainstorm: the card shows what the child earned.
- A penalty adds one square and draws no ❌ — agreed in the brainstorm: penalties lengthen the card instead of marking it.
- Keep `required_stickers` and the penalty model — agreed in the brainstorm: penalties keep raising the target.
- An empty square shows nothing, not a ⭐ (overrides the brainstorm's ⭐ placeholder) — a ⭐ looks like an earned sticker.
- Keep the outline of an empty square visible — the child still sees how many squares remain.
- Design A: `StickerCard#empty_squares` on the model, with unit tests — the square rule lives on the card that owns the data.
- Glossary: a negative sticker is a **Penalty** (Straf); a card position is a **Square** (vakje) — matches the UI words and the Dutch "stickerkaart met vakjes".
- Deliver autonomously without Codex — Etienne's choice; a fresh Claude critiques the plan and Claude alone reviews the code.

## Open questions

None.

## Design

### Domain terms

- **Square** (vakje), new: one position on a sticker card. A card has `required_stickers` squares. An earned sticker fills a square; an empty square shows only its outline. Avoid: slot, place, tile (the glossary's Tile is a landing-page link).
- **Penalty** (Straf), new: a `Sticker` with `kind: :negative`. It adds one square to the card and is never drawn on the child's card. Avoid: negative sticker, failure.
- **Earned sticker**: a `Sticker` with `kind: :positive`; it fills one square, oldest first. (Not added to the glossary.)

### Diagrams

Before:

```mermaid
classDiagram
  class StickerCard {
    +positive_count() Integer
    +negative_count() Integer
    +required_stickers() Integer
    +progress_total_label() String
  }
  class CardPartial["child/dashboard/_card"]
  StickerCard "1" --> "*" Sticker
  CardPartial --> Sticker : draws positive AND negative (❌), sorted by created_at
  CardPartial --> StickerCard : required - all_stickers.length ⭐
```

After:

```mermaid
classDiagram
  class StickerCard {
    +positive_count() Integer
    +negative_count() Integer
    +required_stickers() Integer
    +empty_squares() Integer
    +progress_total_label() String
  }
  class CardPartial["child/dashboard/_card"]
  StickerCard "1" --> "*" Sticker
  CardPartial --> Sticker : draws positive only, ORDER BY created_at
  CardPartial --> StickerCard : empty_squares empty squares
```

No ER or state diagram: the schema and card states do not change.

### Signatures

`StickerCard` — represents a child's sticker card toward a reward. One new public method:

```ruby
# Counts the squares that no earned sticker fills; never below zero.
# @rbs () -> Integer
def empty_squares
  [required_stickers - positive_count, 0].max
end
```

`app/views/child/dashboard/_card.html.erb` — the list becomes:

```erb
<ul class="stickers">
  <% card.stickers.positive.order(:created_at).each do |sticker| %>
    <li class="positive"><%= sticker.emoji %></li>
  <% end %>
  <% card.empty_squares.times do %>
    <li class="empty"></li>
  <% end %>
</ul>
```

Checked by: steep check

### Complexity

- `empty_squares` runs two COUNT queries (positive, negative). The partial runs a constant number of queries whatever the number of stickers: one more COUNT pair than the `required` it already computes, and one SELECT fewer (penalties are no longer loaded). Net: one query more per render, still constant.
- Rendering is O(earned stickers + empty squares); the Ruby sort goes away.

### Invariants

- `empty_squares >= 0`, enforced by the `.max` guard in `StickerCard#empty_squares`.
- No penalty draws an `li` in `ul.stickers` and no ❌ shows, enforced by the partial loading only `stickers.positive`.
- While the card is not over-full, the number of squares equals `required_stickers`, enforced by `empty_squares` and the partial together.
- Earned stickers show oldest first, enforced by `order(:created_at)` in the partial.

### Alternatives

- **B, partial only**: compute `(required - earned.size)` in ERB from the loaded stickers. Smallest diff and one query fewer, but the square rule stays as arithmetic in the view with only an integration test. Rejected: the rule belongs on the card (playbook: logic on the object that owns the data).
- **Current behaviour** (❌ in the grid): rejected in the brainstorm; it is the bug.

## Design decisions

- An over-full card (more earned stickers than squares, rare because completion starts the next card) draws every earned sticker and no empty square. No cap: a cap would hide earned stickers.
- An empty `li.empty` keeps its size through the existing `aspect-ratio: 1` on `ul.stickers > li`; the `opacity: 0.3` rule on `li.empty` stays.
- The ⭐ fixtures in `test/fixtures/stickers.yml` are earned-sticker emoji and stay; assertions about empty squares target `li.empty` text only.

## Integration points

- `ChildProfile#broadcast_card_refresh` (Turbo Stream replace of the same partial).
- `ChildProfile#display_sticker_card`, which picks the card the partial shows.

## Files that change

- `test/integration/child_flow_test.rb` — rewrite "child card lists stickers as list items with star slots" as the regression test, and add the criteria tests below.
- `test/models/sticker_card_test.rb` — unit tests for `StickerCard#empty_squares`.
- `app/models/sticker_card.rb` — add `#empty_squares`.
- `app/views/child/dashboard/_card.html.erb` — draw only earned stickers, then empty squares.
- `app/assets/stylesheets/3_modules/sticker_grid.css` — remove the unused `ul.stickers > li.negative` rule.
- `GLOSSARY.md` — add Penalty and Square (at acceptance, own commit).

## Order of work

1. Rewrite the regression test in `test/integration/child_flow_test.rb` (criterion 1), run it, watch it fail on the ❌ and the ⭐.
2. Add the integration tests for criteria 2 and 4; run them, note which fail.
3. Add the `StickerCard#empty_squares` unit tests; watch them fail (no method).
4. Add `StickerCard#empty_squares`; unit tests go green.
5. Rewrite the `ul.stickers` list in the partial; integration tests go green.
6. Remove the `li.negative` CSS rule.
7. Run `bin/rails test`, `bin/rails test:system`, `bin/rubocop`, `bin/erb_lint --lint-all --allow-no-files`, `npx @herb-tools/linter`, `steep check` (after generating `sig/` per CLAUDE.md), `bin/brakeman`.
8. Load the child dashboard with a penalty in the browser and check the squares.

## Risks

- An empty `<li>` may trip herb-lint or erb_lint; if so, fix the markup, never disable the rule.
- A screen reader announces empty list items; the existing `<progress>` label already states earned/required, so no extra text is added.
- Counts and the loaded stickers come from separate queries; a sticker created between them can make one render off by one. The next broadcast corrects it.

## Proof

- A child with goal 3, two earned stickers and one penalty sees 4 squares: two stickers, two empty squares, no ❌ → `test/integration/child_flow_test.rb` `test "a penalty adds an empty square to the child card and draws no cross"`
- A child with goal 1, no earned stickers and one penalty sees 2 empty squares and no ❌ → `test/integration/child_flow_test.rb` `test "a child with only a penalty sees empty squares and no cross"`
- An empty square shows no text → `test/integration/child_flow_test.rb` `test "a penalty adds an empty square to the child card and draws no cross"` (asserts `li.empty` count 2 with empty text)
- The outline of an empty square still shows → check: the browser check below (HTML assertions cannot prove CSS visibility).
- Earned stickers appear oldest first, also with a penalty between them → `test/integration/child_flow_test.rb` `test "earned stickers fill the squares oldest first"`
- Invariant: `empty_squares` is never below zero, enforced by `StickerCard#empty_squares` → `test/models/sticker_card_test.rb` `test "empty squares never drop below zero on an over-full card"`
- Browser check → `delivery-evidence record --kind browser`: child dashboard with a penalty shows earned stickers and empty squares with a visible outline, no ❌, no ⭐ in empty squares.

Per changed file, the unit tests expected, named as behaviour:
- `app/models/sticker_card.rb`: `empty squares equal the sticker goal on a new card`, `a penalty adds one empty square`, `an earned sticker fills one empty square`, `empty squares never drop below zero on an over-full card`.
- `app/views/child/dashboard/_card.html.erb`: covered by the integration tests above.
- `app/assets/stylesheets/3_modules/sticker_grid.css`: no test (style rule removal; checked in the browser).

Test setup: fixtures `child_profiles(:three)`/`sticker_cards(:three)` (goal 3, two earned stickers) plus one penalty created in the test; `child_profiles(:one)`/`sticker_cards(:one)` (goal 1, one penalty fixture). Ordering test uses `sticker_cards(:one)` (goal 1, fixture penalty): create an earned 🌈 with `created_at: 2.days.ago`, a penalty with `created_at: 1.day.ago`, and an earned 🦄 now. The target becomes 3 with 2 earned, so the card stays open. Assert `ul.stickers > li:nth-child(1)` is 🌈 and `li:nth-child(2)` is 🦄; before the fix `nth-child(2)` is a ❌, so the test fails first. Do not use `sticker_cards(:three)` for ordering: its fixture stickers share `created_at` and emoji, and one more earned sticker would complete it. Model tests use the existing `create_child(goal:)` helper.

---
Domain skills applied: rails-architecture, software-design, rails-ui, rails-testing, glossary.

## Critique

### Round 1 (Claude opus, fresh session)

- The plan uses "tile" for an empty square, but `GLOSSARY.md` already defines Tile as a landing-page link → fixed (wording changed to "empty square" and "outline" throughout; Square lists tile under Avoid)
- The ordering test setup is underspecified and card three cannot show order or stay open → fixed (Test setup names card one with a dated 🌈, a penalty, a 🦄 and nth-child assertions)
- An HTML assertion cannot prove the outline of an empty square shows → fixed (criterion split: no text by the integration test, visible outline by the browser check)
- The plan says the realtime system test asserts only progress values, but it also asserts notifications and confetti → fixed (now says it asserts no `ul.stickers` content)

Reproduction: committed
