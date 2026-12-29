# Review: birthday-halves-sticker-goal

## Round 1 — 2026-12-29T14:07Z — 3fddd90

Checks run: `bin/rails test` 382 runs, 0 failures; `bin/rubocop` on the changed paths, no offenses. `steep check` did not run locally (no generated `sig/`); CI runs it.

Compliance: every acceptance criterion maps to a test in the diff (normal-day penalty to the existing `a penalty on a full card takes it off the ready-to-reward list`); every test named in `## Proof` exists; no existing test was weakened, skipped or deleted. Design: public methods match `### Signatures` and carry inline RBS; no Law of Demeter chain; no new N+1 (the `child_profile` read is covered by the inverse association and its query-count test); no glossary `Avoid:` word.

- [ ] Important: On the birthday the child's star grid shows too few empty slots when the card has penalties. The partial draws `required - all_stickers.length` empty stars, and `all_stickers` counts every penalty, while the halved `required` holds only half of them. Goal 10, 2 penalties, 0 positives: the label reads `0/6`, but the grid shows 2 ❌ and 4 ⭐. After 4 positives the grid has no empty slot, while the card still needs 2 stickers. `## Integration points` says this partial needs no edit; that does not hold. — `app/views/child/dashboard/_card.html.erb:36` → fixed (Keep an empty slot per needed sticker on a halved birthday card)
- [ ] Important: The integration test sends no request and renders no view, so it is a model test in `test/integration/`. Rule 3 asks for an integration test that proves the feature works through the app. A request that renders the child dashboard (or the parent progress) on the birthday would also catch the grid finding above. — `test/integration/birthday_goal_test.rb:4` → fixed (Keep an empty slot per needed sticker on a halved birthday card)
- [ ] Nit: The integration test reads the real clock (`Date.current.prev_year(8)`) and adds its stickers outside `travel_to`. Run just before midnight, the stickers land on the day after the birthday and the test fails. Wrap the sticker creation in `travel_to` a fixed time, as the model tests do. — `test/integration/birthday_goal_test.rb:8` → dismissed: a frozen clock gives the card touch and the completion stamp one updated_at, so the next card is never created; the test comments why
- [ ] Nit: `birthday_in` puts a ternary inside a keyword argument of `change`, which is hard to read on one line. Name the day first, for example `day = Date.valid_date?(...) ? birthdate.day : 28`. — `app/models/child_profile.rb:126` → fixed (Name the day before building the birthday date)

## Round 2 — 2026-12-29T14:38Z — 537e5e0

Checks run: `bin/rails test` 384 runs, 0 failures; `bin/rubocop app test`, `bin/erb_lint --lint-all`, Herb lint on the changed partial and `bin/brakeman`, all clean. `steep check` did not run locally (no generated `sig/`); CI runs it.

Round 1 is closed: the grid fix and the request tests hold. Compliance: every acceptance criterion and every `## Proof` test maps to a test in the diff; no existing test was weakened, skipped or deleted. Design: public methods match `### Signatures` and carry inline RBS; no Law of Demeter chain; no N+1 (`display_sticker_card` loads through the association, so `child_profile` comes from the inverse); the glossary lists no `Avoid:` word.

- [ ] Important: A penalty added after the birthday to a card stamped on the birthday counts only half, so on a normal day one penalty does not take the card off the ready-to-reward list. The stamp-day side of `requirement_over` uses the penalties that exist now, not the ones that existed on the stamp day. Goal 10, 5 positives on 15 June (stamped), 1 penalty on 16 June: today's requirement is 11, the stamp day's is 11 / 2 = 5, the minimum is 5, and the card stays rewardable. This contradicts the criterion "On a normal day, a penalty added to a stamped, complete card still takes it off the ready-to-reward list"; the existing proof uses a card with no birthdate and does not catch it. Etienne decides the intended rule (for example: full penalties after the stamp day, or a stamped birthday card only keeps its completion while no penalty is added), then a test for this case. — `app/models/sticker_card.rb:98` → fixed (Drop the birthday minimum once a penalty follows the stamp day)
- [ ] Nit: The partial repeats the halving rule of `progress_total_label` (`required < card.sticker_goal + card.negative_count`), reads card internals for it and runs one more penalty count query. A second place that knows the rule can drift from the label. — `app/views/child/dashboard/_card.html.erb:37` → dismissed: sharing the rule through the label would cost the label its single-query guarantee, which has its own test

## Round 3 — 2026-12-29T14:50Z — de95991

Checks run: `bin/rails test` 386 runs, 0 failures; `bin/rubocop app test`, `bin/erb_lint --lint-all` and `bin/brakeman`, all clean. `steep check` did not run locally (no generated `sig/`); CI runs it.

Round 2 is closed: a penalty after the stamp day now drops the stamp-day minimum, and `a penalty after the birthday takes a birthday-completed card off the ready-to-reward list` proves it. Bugs: the stamp-day boundary uses the app time zone on both sides, and a penalty on the stamp day itself keeps the minimum, as the decision says. Security: the new `exists?` query binds its value. Compliance: every acceptance criterion and every `## Proof` test maps to a test in the diff; no existing test was weakened, skipped or deleted. Design: no new public method; no Law of Demeter chain; the glossary lists no `Avoid:` word.

- [ ] Nit: `requirement_over` runs `penalty_after_stamp_day?` on every stamped card, also when the stamp day was no birthday and the minimum cannot apply. `rewardable_sticker_cards_count` and `rewardable_sticker_card` call `rewardable?` on every card of the child, so each render adds one `exists?` query per completed card in history. The label also runs two queries on a stamped card, while `### Complexity` says one. Compute the stamp-day requirement first and ask for later penalties only when it is lower than today's. — `app/models/sticker_card.rb:97` → fixed (Ask for later penalties only when the stamp day requirement is lower)

## Round 4 — 2026-12-29T14:52Z — e986fb1

Checks run: `bin/rails test` 386 runs, 0 failures; `bin/rubocop app test`, `bin/erb_lint --lint-all` and `bin/brakeman`, all clean. `steep check` did not run locally (no generated `sig/`); CI runs it.

Round 3 is closed: `requirement_over` now computes the stamp-day requirement first and runs `penalty_after_stamp_day?` only when it is lower than today's, so a card stamped on a normal day runs no extra query, and `### Complexity` says so. Bugs: the `&&` short-circuits before the ternary, so the result is unchanged from round 3; the child partial and the parent progress partial both read the same effective requirement and label. Security: no new input or query. Compliance: every acceptance criterion and every `## Proof` test maps to a test in the diff; no existing test was weakened, skipped or deleted. Design: no new public method; no Law of Demeter chain; no N+1; the glossary lists no `Avoid:` word.

No findings.

## Round 5 — 2026-12-29T15:34Z — 42c5eef

Checks run: `bin/rails test` 407 runs, 0 failures; `bin/rubocop app test`, `bin/brakeman` and `bundler-audit check --update`, all clean. `steep check` did not run locally (no generated `sig/`); CI runs it.

Round 4 is closed. The only new code commit is the `nokogiri` 1.19.7 → 1.20.0 bump. Bugs: it changes `Gemfile.lock` only, keeps every platform entry with a checksum, and the suite passes on it. Security: `bundler-audit` now reports no vulnerabilities. Compliance: `## Constraints` and `## Files that change` record the bump as Etienne's exception; every acceptance criterion and every `## Proof` test still maps to a test in the diff; no existing test was weakened, skipped or deleted. Design: no new public method; no Law of Demeter chain; no N+1; the glossary lists no `Avoid:` word.

No findings.

## Round 6 — 2026-12-29T15:43Z — cfdd9a5

Checks run: `bin/rails test` 407 runs, 0 failures; `bin/rubocop app test` and `bin/brakeman`, both clean; `steep check` (system `steep`, existing untracked `sig/`), no type error. No `REVIEW.md` or `REVIEW.local.md` exists at the repository root, so the passes follow the reviewer defaults, as in the earlier rounds.

Round 5 is closed. The only new code commit narrows nilable dates for Steep. Bugs: `birthday?` reads `birthdate` once into `born` and passes it to `birthday_in`; `requirement_over` reads `completed_at` once into `stamp`, and `penalty_after?(stamp.to_date)` builds the same `created_at >=` boundary as the old `penalty_after_stamp_day?`, so behaviour is unchanged and every birthday and stamp-day test still passes. Security: the `exists?` query still binds its value. Compliance: `### Signatures` records the new `birthday_in(born, year)` signature; every acceptance criterion and every `## Proof` test still maps to a test in the diff; no existing test was weakened, skipped or deleted. Design: both renamed helpers stay private with inline RBS; no Law of Demeter chain; no N+1; the glossary lists no `Avoid:` word.

No findings.
