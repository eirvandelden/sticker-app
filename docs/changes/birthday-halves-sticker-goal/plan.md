# Plan: birthday-halves-sticker-goal

Author: Etienne van Delden. Status: accepted (2026-12-29). Type: feature. Delivery: autonomous. Codex review: no.

## Problem

A child fills a sticker card at the same pace on every day of the year, including their own birthday. Parents have no way to give a birthday child an easier card.

## Proposed outcome

On a child's birthday, each of their cards needs half the stickers. The next day the normal requirement returns, but a card completed on the birthday stays complete and rewardable.

## Affected users and systems

Children (dashboard progress), parents (child card and progress views, rewarding), `ChildProfile`, `StickerCard`. Views and database unchanged.

## Constraints

- No new gem, migration or deploy file. Exception, at Etienne's instruction at delivery: `nokogiri` 1.19.7 → 1.20.0 in `Gemfile.lock` only, because `bundler-audit` fails on 1.19.7 and `deliver` needs a passing audit.
- Computed at read time from today's date; no stored goal changes.
- Existing behaviour on every other day stays identical.

## In scope

- `ChildProfile#birthday?(on:)`.
- Halved requirement on `StickerCard#required_stickers` and `#progress_total_label`.
- A birthday completion survives midnight.

## Out of scope

- A midnight job or broadcast that refreshes open dashboards.
- Stamping a card that only became complete through the halving and was never saved that day.
- Changes to `NibudAdvice`, views, locales, the database or `sig/`.
- Any change to what a penalty means on other days.

## Acceptance criteria

- On the birthday, a card with goal 10 and 2 penalties needs 6 stickers, not 12.
- On the birthday, a card with goal 11 and no penalties needs 5; a goal of 1 still needs 1.
- On the day after, a card in progress needs its normal requirement again.
- A card completed on the birthday stays complete and rewardable the next day.
- On a normal day, a penalty added to a stamped, complete card still takes it off the ready-to-reward list.
- On the birthday, a penalty may leave the halved requirement unchanged: goal 10, five positives and one new penalty still needs 5.
- A child born on 29 February has the birthday on 28 February in non-leap years and on 29 February in leap years.
- A child with no birthdate sees no change.
- On the birthday the progress label shows the halved total, for example `6`, not `10+2`.

## Decisions

- Halve the goal on the birthday date, computed at read time — card creation rarely lands on a birthday.
- Halve the total including penalties — chosen over halving the goal only.
- Round down, minimum 1 — chosen over rounding up.
- Keep a birthday-completed card complete after midnight — otherwise the reward is lost at midnight.
- A 29 February birthday counts on 28 February in non-leap years — nearest earlier day.
- Use the lower of today's and the stamp-day requirement for a stamped card — keeps `sticker_card_test.rb:155` green; "always complete" would change behaviour on every day.
- A penalty created after the stamp day drops the stamp-day minimum, so today's full requirement applies — Etienne chose this in review round 2, so the normal-day penalty criterion holds for birthday-stamped cards.
- Autonomous delivery, no Codex review — small change, fresh decisions.

## Open questions

None.

## Design

### Domain terms

- Birthday: the date matching `ChildProfile#birthdate`; 29 Feb counts as 28 Feb in non-leap years. Not stored.
- Birthday requirement: `max(1, (sticker_goal + negative_count) / 2)`, integer floor.
- Stamp day: the date of `completed_at`.
- Effective requirement: the lower of today's requirement and the requirement on the stamp day (stamped cards only).

### Diagrams

```mermaid
classDiagram
  class ChildProfile {
    +Date? birthdate
    +birthday?(on) bool
  }
  class StickerCard {
    +required_stickers(on) Integer
    +progress_total_label() String
    +completed?() bool
    +rewardable?() bool
  }
  ChildProfile "1" --> "many" StickerCard : has
  StickerCard --> ChildProfile : asks birthday?
```

### Signatures

`ChildProfile`: owns the child's facts, including when the birthday falls.

```ruby
# Tells whether the date is the child's birthday; a 29 Feb birthday falls on 28 Feb in non-leap years.
# @rbs (?on: Date) -> bool
def birthday?(on: Date.current)

# private
# @rbs (Date born, Integer year) -> Date
def birthday_in(born, year)
```

`StickerCard`: owns what a card needs to be complete. No new public method.

```ruby
# Returns the positive stickers needed to finish the card: penalties raise it, a birthday halves it.
# A stamped card keeps the lower of today's and its stamp day's requirement.
# @rbs (?on: Date) -> Integer
def required_stickers(on: Date.current)

# Returns the goal as text from the effective requirement: the halved total when it is lower than
# the full total, else `goal` or `goal+penalties` as before. Agrees with the progress maximum.
# @rbs () -> String
def progress_total_label

# private
# @rbs (Integer negatives, ?on: Date) -> Integer
def requirement_over(negatives, on: Date.current)
# @rbs (Date day, Integer negatives) -> Integer
def requirement_on(day, negatives)
```

`completed?` and `rewardable?` stay unchanged; they call `required_stickers`.

Checked by: steep check

### Complexity

- `birthday?`: no queries.
- `required_stickers`: 1 count query, as today, plus 1 existence query only for a stamped card whose stamp day requirement is lower than today's. `completed?` and `rewardable?`: 2 count queries, as today.
- `progress_total_label`: 1 count query, down from 2 when the card has penalties.
- The birthday check reads `child_profile`. It adds no query when the association is loaded, which holds for cards read through `child_profile.sticker_cards`. A card loaded alone adds one cached `ChildProfile` query.

### Invariants

- Nil birthdate never counts as a birthday (guard in `birthday?`).
- The requirement is never below 1 (`[1, total / 2].max`).
- For a card that was not completed on a birthday, off the birthday the requirement equals `sticker_goal + negative_count`.
- The label text and the progress maximum come from the same effective requirement.
- A card stamped on a birthday stays complete while its positive count meets the birthday requirement (minimum over the two days).
- A penalty after stamping can still un-complete the card; a penalty after the stamp day always does.

### Alternatives

- Treat a stamped card as always complete: rejected, breaks `sticker_card_test.rb:155` and changes every card.
- Birthday logic inside `StickerCard`: rejected, reaches into `child_profile.birthdate` (Law of Demeter) and is hard to test alone.
- Store a halved goal with a midnight job: rejected, contradicts the read-time decision and adds a job.
- `BirthdayGoal` PORO or service: rejected, a service object by another name.
- `on:` through `completed?` and the label: rejected, widens three public signatures.

## Design decisions

None beyond `## Decisions`.

## Integration points

`parent/children/_sticker_progress.html.erb` reads `required_stickers`; no edit. `child/dashboard/_card.html.erb` draws one empty slot per needed sticker on a halved card, because penalties no longer fit inside the halved requirement; edited in review round 1. `only_complete_cards_can_be_rewarded`, `mark_completion_time` and `create_new_card_if_just_completed` call `completed?`; no edit.

## Files that change

- `app/models/child_profile.rb` — add `birthday?` and private `birthday_in`.
- `app/models/sticker_card.rb` — change `required_stickers`, `progress_total_label`; add two private helpers.
- `app/views/child/dashboard/_card.html.erb` — empty slots on a halved card.
- `Gemfile.lock` — `nokogiri` 1.20.0 (audit fix).
- `test/models/child_profile_test.rb`, `test/models/sticker_card_test.rb`, one integration test that renders the child dashboard.

## Order of work

1. Write the integration test for the birthday completion, run it, watch it fail.
2. Test then add `ChildProfile#birthday?`.
3. Test then change `required_stickers` (halving, floor, minimum 1, stamp-day minimum).
4. Test then change `progress_total_label`.
5. Run the full suite, rubocop, brakeman, steep, erb lint; re-read the diff.

## Risks

- A card complete only through the halving and never saved that day reverts at midnight (out of scope, stated).
- Open dashboards do not refresh at midnight.
- A stamped card shows the halved total on later days; verify the card partial renders that coherently.
- The guarantee covers the first completion only. A card that completed normally, lost completion through a penalty, and completed again on a birthday keeps its earlier stamp and reverts after midnight. Accepted, to keep `mark_completion_time` unchanged.
- The stamp-day check reads the child's current birthdate. A parent who edits or clears the birthdate can revoke an earlier birthday completion. Accepted: a parent edits the date on purpose, and no stored evidence is added.

## Proof

- Birthday halves total including penalties → `test/models/sticker_card_test.rb` `birthday halves goal and penalties together`
- Odd goal rounds down, minimum 1 → `test/models/sticker_card_test.rb` `birthday requirement rounds down but never below one`
- Next day restores the requirement → `test/models/sticker_card_test.rb` `the day after the birthday the normal requirement returns`
- Birthday completion stays complete next day → `test/models/sticker_card_test.rb` `a card completed on the birthday stays rewardable the next day`
- Penalty after stamping still un-completes on a normal day → existing `a penalty on a full card takes it off the ready-to-reward list` (no birthdate, so it proves normal-day behaviour only)
- Birthday penalty may not change the halved requirement → `test/models/sticker_card_test.rb` `a penalty on the birthday can leave the halved requirement unchanged`
- Label text and progress maximum agree the day after the birthday → `test/models/sticker_card_test.rb` `progress label matches the required stickers after midnight`
- 29 Feb rule → `test/models/child_profile_test.rb` `a 29 February birthday falls on 28 February in a non-leap year`
- Nil birthdate → `test/models/child_profile_test.rb` `without a birthdate it is never a birthday`
- Label on the birthday → `test/models/sticker_card_test.rb` `progress label shows the halved total on the birthday`
- Whole flow → `test/integration/birthday_goal_test.rb` `a birthday sticker completes the card and creates the next one`
- A penalty after the birthday revokes a birthday-completed card → `test/models/sticker_card_test.rb` `a penalty after the birthday takes a birthday-completed card off the ready-to-reward list`
- A penalty on the birthday after completion keeps it → `test/models/sticker_card_test.rb` `a penalty on the birthday after completion leaves the birthday-completed card rewardable`
- Query count: `progress_total_label` runs one count query with a loaded `child_profile` → `test/models/sticker_card_test.rb` `progress label runs a single query`
- Query count: `rewardable_sticker_cards_count` adds no `ChildProfile` query per card → `test/models/child_profile_test.rb` `rewardable cards count adds no profile queries`
- Invariant: requirement never below 1, enforced by `required_stickers` → `test/models/sticker_card_test.rb` `birthday requirement rounds down but never below one`

Per changed file, unit tests expected:
- `app/models/child_profile.rb`: `ChildProfile#birthday?` true on the date, false on other days, false when nil, 29 Feb rule, false in the birth year.
- `app/models/sticker_card.rb`: `StickerCard#required_stickers` halves, floors at 1, stamp-day minimum; `#progress_total_label` halved total.

Test setup: Minitest with `travel_to`; `create_child` helper as in the existing tests; fixtures carry no birthdate.

---
Domain skills applied: software-design, rails-testing, ruby-style.

## Critique

### Round 1 (Codex)

- The stamp-day check uses the child's current, editable birthdate, so editing it can revoke an earlier completion → dismissed: a parent edits the date on purpose, and storing completion evidence needs a schema change the decisions rule out. Recorded under Risks.
- The query-count claim was inaccurate and ignored the `child_profile` load → fixed (Complexity restated per method, a loaded-association condition, and a second query-count proof line)
- The penalty criterion conflicts with halving and rounding down → fixed (criterion limited to normal days, a birthday criterion and test added, the existing test labelled as normal-day proof)
- `progress_total_label` said "else as before", contradicting the stamp-day minimum → fixed (label comes from the effective requirement, with a label-versus-maximum test)
- The invariant "off the birthday the requirement equals goal plus penalties" contradicts retained completion → fixed (invariant limited to cards not completed on a birthday)
- Unchanged `mark_completion_time` misses a card that completes again on a birthday after a penalty → dismissed: the guarantee covers first completion only, to keep the change small. Recorded under Risks.
