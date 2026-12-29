# Review: child-dashboard-unrewarded-cards-count

## Round 1 — 2026-12-29T14:38Z — bc79d43

Checks run on bc79d43: `bin/rails test` (393 runs, 0 failures), `bin/rubocop`, `bin/erb_lint --lint-all --allow-no-files`, `npx @herb-tools/linter` (0 failing; 2 hints in layouts, not in this diff), `steep check`, `bin/brakeman`, `bin/bundler-audit`, `bin/check_i18n_normalized`: all green. `bin/rails test:system` not run in this round. Plan step 8 (browser check) was skipped by Etienne; the nokogiri 1.20.0 bump in `Gemfile.lock` is a deviation Etienne approved.

Compliance:
- AC1 (one rewarded and one waiting card show "1 card is waiting for its reward 🎁") → `test/integration/child_flow_test.rb` "child dashboard counts only cards waiting for their reward"
- AC2 (only card rewarded shows no line) → "child dashboard hides the rewardable cards line once every completed card is rewarded"
- AC3 (no completed card shows no line) → "child dashboard hides the rewardable cards line when no card is completed"
- AC4 (Dutch child sees "2 kaarten wachten op je beloning 🎁") → "child dashboard shows the rewardable cards line in Dutch"
- Invariant (rendered count equals `rewardable_sticker_cards_count`) → AC1 test asserts `assert_equal 1, @profile.rewardable_sticker_cards_count` next to the rendered text
- Every `## Proof` test exists. No existing test was weakened, skipped or deleted; the removed key `child.dashboard.completed` has no remaining reference.

Design: no new public method; no Law of Demeter violation; no glossary `Avoid:` word.

- [ ] Nit: N+1 query loop: the partial now calls `ChildProfile#rewardable_sticker_cards_count`, which loads every card of the child and runs two `COUNT` queries per card (`positive_count`, `negative_count` through `rewardable?`). The partial renders on each dashboard load and on each `broadcast_card_refresh` (every sticker, reward and goal change), and the card history only grows. The plan's `### Complexity` accepts this cost and names no `Query count:` Proof line, so this is not Important — `app/views/child/dashboard/_card.html.erb:45` → dismissed: the plan's Decisions accept the existing method's query cost — the parent dashboard already pays it and a family's card history stays small
