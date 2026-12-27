# Plan: Make the CI workflow on main green again, with the open Dependabot bumps folded in

Author: Claude (Sonnet 5.5), for Etienne van Delden. Status: accepted (2026-12-27). Type: chore. Delivery: autonomous. Codex: no.

## Problem

The CI workflow on main is red, so a broken change on main or on a pull request cannot be told apart from the standing failure. The newest CI run on main (run 48618421585, merge of #221, 2026-12-10) fails one job: `ci / system-test`. On that date every other CI job passed: `ci / test`, `ci / lint`, `ci / scan_ruby`, `ci / scan_js`, `steep`, `erb lint`, `i18n normalized`. Two of them have failed since (below).

All 29 system tests error in teardown with `Selenium::WebDriver::Error::InvalidArgumentError: invalid argument: * is not a valid URL` (Chrome 158.0.8127.88 on the runner): 29 runs, 2 failures, 27 errors. Capybara 3.40.0, its newest release, ends `Capybara::Selenium::Driver::ChromeDriver#reset!` with the DevTools call `Storage.clearDataForOrigin` and `origin: '*'`. Chrome 158 and later refuse `'*'`. The same error happens locally on Chrome 159.0.8154.108 with `bin/rails test test/system/confirm_dialog_test.rb`.

The two failures (`RealtimeStickerTest#test_confetti_container_appears_when_a_card_completes` and `#test_child_does_not_see_confetti_again_on_a_second_visit_after_card_completion`) have the same cause: `reset!` aborts before it clears local storage, so the confetti controller's "already celebrated" list (`app/javascript/controllers/confetti_controller.js`, `localStorage`) leaks from one test into the next.

Main has drifted since that run (revision 3, 2026-12-24). The Dependabot runs of 2026-12-23 (for example run 51330065992 on #230) fail two more `CI` jobs, so they also make the workflow red:

- `ci / scan_ruby`: Bundler Audit reports advisories on `action_text-trix` 2.1.19 (fixed in 2.1.20), `crass` 1.0.8 (fixed in 1.0.10) and `rubyzip` 3.7.0 (fixed in 3.9.0). Brakeman 8.1.1 itself reports 0 warnings.
- `steep`: CI installs `steep ~> 2.0`, which is now 2.2.0. It fails with `Non-overloading method definition of `record` in `::ActiveStorage::Attachment` cannot be duplicated` (`attachment.rbs:294`) and the same for `attachments` in `::ActiveStorage::Blob` (`blob.rbs:413`). Reproduced locally in a scratch copy of the worktree: steep 2.2.0 reports both errors, steep 2.1.0 reports none. Both steep versions are already installed locally, so no install was needed. The cause is two definitions of the same method. `rbs_rails` 0.13.1 generates RBS for the two ActiveStorage models (`sig/rbs_rails/.../active_storage/attachment.rbs`, `blob.rbs`), and the `activestorage` 8.1 entry of the RBS collection (`.gem_rbs_collection/activestorage/8.1/app/models/active_storage/attachment.rbs:16`, `blob.rbs:196`) declares `record` and `attachments` as well. Steep 2.2.0 refuses the duplicate, steep 2.1.0 let it pass.

Nine Dependabot pull requests are also open and show the same red CI: #230, #229, #228, #227, #226, #225, #224, #223 and #215 (the full list is under "In scope"). Etienne wants this branch to carry their bumps ("bump dependencies to get them mergable"), so one pull request and one CI run replace nine.

Capybara fixed this on its master in commit `0a1a87bbce` (teamcapybara/capybara#2868, merge commit `2171fc39b8`, merged 2026-12-02; issue #2865). No release holds it yet. Dependabot pull requests with no code change fail the same way, so the cause is the browser on the runner, not a change in this repository.

## Proposed outcome

The `CI` workflow passes on this branch with all its jobs green (`ci / test`, `lint`, `scan_ruby`, `scan_js`, `system-test`, `steep`, `erb lint`, `i18n normalized`), and every system test runs, none skipped. The nine open Dependabot bumps are in the branch, and Bundler Audit reports no advisory. The system tests also pass locally on a current Chrome. Each system test still starts with no cookies and no local storage left by an earlier test.

## Affected users and systems

- Etienne and the agents that work on this repository: they see a green CI again and can trust a red one.
- Dependabot pull requests: their `ci / system-test` check turns green after a rebase on the fixed main.
- The system test harness (`test/application_system_test_case.rb`) and a new system test file.
- The `ci / system-test` job of the reusable workflow `eirvandelden/appkit/.github/workflows/rails-ci.yml@7`: it is not changed, only made to pass.
- The nine open Dependabot pull requests: this branch replaces them. Etienne closes them himself after the merge; agents never close or comment on them.
- `Gemfile.lock` and `package-lock.json`: bumped. `Gemfile` and `package.json` do not change.
- The Steep generator step: a new `config/rbs_rails.rb` and a one-line change in `app/models/user.rb`, both type-check only, no behaviour change.
- No user of the app sees a difference: the changes are test code, type signatures, lockfile bumps and one behaviour-neutral method body.

## Constraints

- Scope is the `CI` workflow only (`.github/workflows/ci.yml` and the appkit workflow it calls).
- Fix the cause in the code or the dependencies. Never skip a test, disable a linter cop, edit a linter config or weaken the workflow.
- Adding, removing or major-upgrading a dependency needs Etienne's approval. This plan adds and removes none and bumps no major version: the nine bumps and the three advisory fixes are minor or patch, `Gemfile` and `package.json` do not change, and Capybara stays on the released 3.40.0 gem. A bump that turns out to be major becomes a `Decision needed:` line, not a commit. 0.x minor bumps count as non-major (Etienne's earlier answer).
- Permissions approved for autonomous delivery: lockfile bumps only (playbook rule 11 is met because Etienne asked for the bumps on 2026-12-23 and 2026-12-24, and each is one Dependabot already proposed or an advisory fix). No migration, deploy file or system tool changes. Both steep versions are already installed, so nothing is installed (rule 8).
- Apply each bump as Dependabot would: `bundle lock --update <gem> --conservative`, then `bi`. For a git gem, take the revision Dependabot names. `--conservative` can resolve a newer patch than Dependabot named (puma 8.2.1 for 8.2.0, debug 1.13.3 for 1.11.2, bootsnap 1.27.1 for 1.27.0 in the trial); a newer minor or patch of the same major is accepted and listed in the pull request body.
- Never weaken the Steep check: no Steepfile ignore, no `steep:ignore` comment, no workflow edit, no Steep version pin.
- The workflow files (`.github/workflows/`) and the `Dockerfile` stay unchanged (playbook rule 13).
- Personal repository: Minitest with fixtures, `rv` for Ruby, gems installed with `bi`.

## In scope

- A test-only backport of Capybara's upstream reset fix for Chrome 158 and later: a module prepended to `Capybara::Selenium::Driver::ChromeDriver` in `test/application_system_test_case.rb`, until a Capybara release after 3.40.0 is bundled.
- A new system test file with two tests: a session reset clears cookies and local storage, and a session reset with a dialog open still signs the visitor out. Both fail before the patch.
- Bump every open Dependabot dependency pull request, in small commits, one logical change each. Each line gives the replaced pull request, the bump, and the file:
  - #229 `puma` 8.1.2 → 8.2.0 (`Gemfile.lock`)
  - #228 `selenium-webdriver` 4.54.0 → 4.55.0 (`Gemfile.lock`)
  - #227 `debug` 1.11.1 → 1.11.2 (`Gemfile.lock`)
  - #226 `thruster` 0.1.28 → 0.1.29 (`Gemfile.lock`)
  - #225 `bootsnap` 1.26.2 → 1.27.0 (`Gemfile.lock`)
  - #224 `rubocop-eirvandelden` `ba183c2` → `66bb976` (`Gemfile.lock`)
  - #223 `herb` 0.11.2 → 0.11.3 (`Gemfile.lock`)
  - #215 `exception_notification-campfire-once` `4d367fd` → `4ed1b58` (`Gemfile.lock`)
  - #230 `postcss-selector-parser` 7.1.6 → 7.2.1 (`package-lock.json`; also drops the transitive `cssesc`, as Dependabot's diff does)
- Fix the three Bundler Audit advisories with lockfile updates: `action_text-trix` to 2.1.20 or newer, `crass` to 1.0.10 or newer, `rubyzip` to 3.9.0 or newer. They have no Dependabot pull request. The trial resolved 2.1.21, 1.0.10 and 3.9.0.
- Fix the Steep duplicate-definition failure in code: a new `config/rbs_rails.rb` that skips the two ActiveStorage models the RBS collection already types, and a nil-safe `User#avatar_displayable?`, with unit tests for that method.
- Keep every other CI job green after the change.

## Out of scope

- Dependabot Updates, Ruby EOL Check and any workflow other than `CI`, even when red. (The `scan_ruby` and `steep` failures are `CI` jobs, so they are in scope.)
- Changes to the appkit reusable workflow, the Chrome version on the runner, or `.github/workflows/ci.yml`.
- A Capybara git source (see Alternatives), any `Gemfile` or `package.json` change, and any `Gemfile.lock` change beyond the bumps and advisory fixes above.
- #231 (owed allowance dashboard): a feature branch, not a bump.
- A Steep version pin, a Steepfile edit or a workflow edit, even if the Steep fix proves hard (it becomes a `Decision needed:` line instead).
- The two `erb-no-empty-control-flow` annotations from `npx @herb-tools/linter` on `app/views/layouts/parent.html.erb:30` and `app/views/layouts/child.html.erb:27`: the `erb lint` job passes with them, so they do not make CI red.
- Rebasing, closing or commenting on the replaced Dependabot pull requests. Etienne closes them.
- Edge driver support: the suite runs only headless Chrome.
- The same Capybara problem in other repositories: happiness and clocky have their own `fix-red-main` plans.

## Acceptance criteria

- A system test that passed before Chrome 158 passes again on Chrome 158 or later: `bin/rails test test/system/confirm_dialog_test.rb` ends with 0 errors locally on Chrome 159.
- After a session reset, a signed-in parent is signed out and the value the test put in local storage is gone: visiting the Account landing sends the parent to the sign-in page, and `localStorage.getItem('probe')` is null.
- A session reset while a browser confirm dialog is open does not raise, and visiting the Account landing afterwards sends the parent to the sign-in page.
- The confetti tests no longer see what an earlier test celebrated: `SEED=29572 bin/rails test:system` (it keeps `RealtimeStickerTest`'s internal order from the failing CI run, because Minitest reseeds per class; the class order differs because a new class is added) and one unseeded `bin/rails test:system` each end with 31 runs, 0 failures, 0 errors, 0 skips locally.
- The pull request's `CI` run is green in every job (the full CI check set, including `scan_ruby` and `steep`), and its `ci / system-test` log shows 31 runs, 0 failures, 0 errors, 0 skips. The `CI` workflow runs only on pull requests and on pushes to main, so this is checked after `deliver` opens the draft pull request.
- Steep passes as CI runs it: with the generated signatures from `bin/rails db:prepare rbs_rails:all`, `steep _2.2.0_ check` and `steep _2.1.0_ check` both end with `No type error detected.`, and no file under `sig/rbs_rails/` declares `ActiveStorage::Attachment` or `ActiveStorage::Blob`.
- Bundler Audit is clean: `bin/bundler-audit` reports no vulnerability, with `action_text-trix` ≥ 2.1.20, `crass` ≥ 1.0.10 and `rubyzip` ≥ 3.9.0 in `Gemfile.lock`.
- Every Dependabot bump listed under "In scope" is in the branch: `Gemfile.lock` and `package-lock.json` hold at least each named version or revision, and a diff of both lockfiles against main shows only those gems, the advisory gems, and the transitive dependencies Bundler or npm needed.
- A user whose avatar is attached and saved still sees it, and a user with no avatar does not: `User#avatar_displayable?` returns true for a saved attachment and false for none.
- Nothing else regresses: `bin/rails test`, `bin/rubocop`, `bin/brakeman --no-pager`, `bin/bundler-audit`, `bin/importmap audit`, Steep (above), `bin/erb_lint --lint-all --allow-no-files`, `npx @herb-tools/linter` (after `npm ci`) and `bundle exec ruby ./bin/check_i18n_normalized` pass locally after the bumps, as they did on main before the drift.

## Decisions

- This is a chore: make the CI workflow on main green again; change type chore, slug and branch `fix-red-main` — settled with the coordinator before this plan.
- Scope is the CI workflow only; Dependabot Updates, Ruby EOL Check and other non-CI workflow failures stay out, even when red — settled with the coordinator before this plan.
- Delivery is autonomous, Codex no: a fresh Claude critic reads the plan — settled with the coordinator before this plan.
- Find the cause from the newest failed CI run on main and from a local run of the same checks; fix it in the code or the dependencies, never by skipping a test, disabling a cop or weakening the workflow — settled with the coordinator before this plan.
- Adding, removing or major-upgrading a dependency still needs Etienne's approval — settled with the coordinator before this plan.
- Keep the released capybara 3.40.0 gem and prepend a test-only patch module in `test/application_system_test_case.rb`, plus a new system test that proves a reset clears cookies and local storage and fails before the patch; drop the git source — agreed with Etienne through the coordinator after the first draft, as one Capybara approach for sticker-app, happiness and clocky.

- Revision 3, 2026-12-24: fold every open Dependabot bump (#230, #229, #228, #227, #226, #225, #224, #223, #215) into this branch, and list each replaced pull request; Etienne closes them himself — "bump dependencies to get them mergable" (Etienne, 2026-12-23), so one pull request and one CI run replace nine.
- The scope line "Dependabot and other non-CI failures stay out" widens to cover the bumps, and the `scan_ruby` and `steep` failures of the Dependabot runs because they make the `CI` workflow red — agreed with Etienne on 2026-12-23 and 2026-12-24 through the coordinator.
- #231 is a feature branch, not a bump: out of scope — settled with the coordinator.
- Fix Steep in code or dependencies; never weaken it (no Steepfile ignore, no workflow edit); a fix that needs a workflow or Steepfile edit, a Steep pin or a new dependency becomes a `Decision needed:` line — settled with the coordinator.
- Apply bumps with `bundle lock --update <gem> --conservative` and `bi`, in small commits, one logical change each; a major bump stays a `Decision needed:` — settled with the coordinator.
- Proof is the full CI check set run locally after the bumps, and a green pull request `CI` in every job — settled with the coordinator.

## Open questions

None.

## Design

### Domain terms

Not affected: the change touches the test harness, not the sticker or allowance domain. `GLOSSARY.md` does not change. Harness terms used in this plan only:

- **Browser origin** — the scheme, host and port of the page under test (`http://127.0.0.1:<port>`), as Chrome DevTools uses it. Not the glossary's **Origin** (the `from` query value), which this change does not touch.
- **Session reset** — what Capybara does after every system test (`Capybara.reset_sessions!` from Rails' `after_teardown`, and from `RealtimeStickerTest`'s own `teardown`), which calls `ChromeDriver#reset!` for each session: close extra windows, go to `about:blank`, clear cookies and storage.
- **Wildcard clear** — the DevTools call `Storage.clearDataForOrigin` with `origin: '*'`. Chrome 158 and later refuse it.

### Diagrams

Before:

```mermaid
classDiagram
  class ApplicationSystemTestCase { driven_by selenium headless_chrome; emulate_phone(); clear_phone_emulation() }
  class `Capybara::Selenium::Driver::ChromeDriver` { +reset!() ends with wildcard clear; -execute_cdp(); -clear_all_storage?(); -storage_types_to_clear() }
  ApplicationSystemTestCase ..> `Capybara::Selenium::Driver::ChromeDriver` : teardown calls reset_sessions!
```

After:

```mermaid
classDiagram
  class ApplicationSystemTestCase { driven_by selenium headless_chrome; emulate_phone(); clear_phone_emulation() }
  class `Capybara::Selenium::Driver::ChromeDriver` { +reset!() shadowed; -execute_cdp(); -clear_all_storage?(); -storage_types_to_clear() }
  class ClearsChromeStorageWithoutWildcardOrigin { <<prepended Module>> +reset!(); -clear_browser_data(origin); -current_origin() }
  class SessionResetTest { reset clears cookies and local storage; reset with a dialog open still signs out }
  ClearsChromeStorageWithoutWildcardOrigin --> `Capybara::Selenium::Driver::ChromeDriver` : prepended into
  SessionResetTest --|> ApplicationSystemTestCase
```

A session reset with the patch, on Chrome 158 and later:

```mermaid
sequenceDiagram
  participant T as Teardown (reset_sessions!)
  participant P as ClearsChromeStorageWithoutWildcardOrigin#reset!
  participant C as Chrome 158+
  T->>P: reset!
  P->>C: switch to first window, close the others (then chromedriver below 73 returns to 3.40.0's reset!)
  P->>C: read browser origin of current page (inside the alert-retry block)
  P->>C: navigate to about:blank
  P->>C: Storage.clearDataForOrigin(origin: '*')
  C-->>P: InvalidArgumentError "* is not a valid URL"
  P->>C: Network.clearBrowserCookies
  P->>C: Storage.clearDataForOrigin(saved browser origin, local_storage)
```

On Chrome before 158 the wildcard clear succeeds and the fallback never runs.

### Signatures

`ClearsChromeStorageWithoutWildcardOrigin` — backports teamcapybara/capybara#2868 (commit `0a1a87bbce`) into Capybara 3.40.0's Chrome session reset; prepended to `Capybara::Selenium::Driver::ChromeDriver` in `test/application_system_test_case.rb`, above the `ApplicationSystemTestCase` class. Same module name and shape as clocky's plan, so the repositories carry one backport. It mirrors upstream's code, so the later deletion is an easy diff against upstream. Its comment names Chrome 158, teamcapybara/capybara#2868 and "delete once a Capybara release after 3.40.0 is bundled".

```ruby
#: () -> void
def reset!
```

`reset!` replaces 3.40.0's `ChromeDriver#reset!` with upstream's body, in upstream's order: return when `@browser` is nil; switch to the first window and close the others; `return super if chromedriver_version < 73` (super is 3.40.0's `ChromeDriver#reset!`, which switches windows again, harmlessly, and then runs the generic reset); inside the `begin … rescue *unhandled_alert_errors … accept_unhandled_reset_alert; retry` block, read `origin = current_origin` first, then `clear_storage unless uniform_storage_clear?`, navigate to `about:blank` and `wait_for_empty_page(timer)`; finally `clear_browser_data(origin)`.

Private helpers, as upstream, declared `private` inside the module so they stay private on the driver:

- `clear_browser_data` (`#: (String?) -> void`): `execute_cdp("Storage.clearDataForOrigin", origin: "*", storageTypes: storage_types_to_clear)`; only on `Selenium::WebDriver::Error::InvalidArgumentError` from that one call, run `Network.clearBrowserCookies`, then `Storage.clearDataForOrigin` with `storageTypes: "local_storage"` for the browser origin when there is one and `clear_all_storage?`.
- `current_origin` (`#: () -> String?`): `Addressable::URI.parse(current_url)&.origin`, kept only when it starts with `http`. Capybara already loads Addressable.

The implementer may split `reset!` into helpers to meet the playbook's method limits, `rescue => error` naming and the repository's RuboCop style (double quotes); the order of calls above is fixed.

`SessionResetTest < ApplicationSystemTestCase`, new in `test/system/session_reset_test.rb`: proves a session reset keeps system tests isolated.

- `test "resetting the session clears cookies and local storage"`
- `test "resetting the session with a dialog open still signs the visitor out"`

Not checked: sticker-app's Steep target checks `app` and `lib` only, not `test`; the `#:` comments are for readers.

### Complexity

No queries and no request path change. Each session reset adds one `current_url` call, and on Chrome 158 and later sends three DevTools calls in place of one (the refused wildcard clear, the cookie clear, the browser-origin clear). A few milliseconds per system test.

### Invariants

- A session reset never starts a browser that is not running: `reset!` returns at once when `@browser` is nil, as 3.40.0 does. Enforced in the patch. Not tested: `Capybara::Session#reset!` calls `driver.reset!` only for a touched session, so the suite rarely reaches the guard; the guard is copied line for line from 3.40.0 and upstream and is checked in code review of the diff against `0a1a87bbce`.
- A dialog left open at the end of a test does not break the reset: chromedriver dismisses it when `current_url` is read and raises `UnexpectedAlertOpenError`; the browser origin is read inside Capybara's alert-retry block, so Capybara then navigates to `about:blank` and retries. Enforced in the patch; proven by `SessionResetTest` "resetting the session with a dialog open still signs the visitor out". No existing system test ends with a dialog open; `ConfirmDialogTest` accepts its browser confirm inside `accept_confirm`.
- After a session reset on Chrome 158 and later with no dialog open, the session has no cookie and no local storage for the browser origin of the page it showed when it was reset. Each pooled session resets with its own driver and its own page, so `RealtimeStickerTest`'s parent and child sessions both get cleared. Enforced by `reset!` and `clear_browser_data`; proven by `SessionResetTest` "resetting the session clears cookies and local storage" and by the four confetti tests in `test/system/realtime_sticker_test.rb` (`child sees confetti when visiting the dashboard after their card was completed`, `child does not see confetti again on a second visit after card completion`, `confetti container appears when a card completes`, `child does not see confetti again after revisiting following a live completion`), which fail when local storage leaks and the same child and card ids come back in a later test. A session already on `about:blank` (for example `RealtimeStickerTest`'s second reset, from Rails' `after_teardown`) gets only its cookies cleared, by design.
- The fallback replaces only the wildcard clear: the `InvalidArgumentError` rescue wraps that one `execute_cdp` call, so an error from window switching, navigation or any other DevTools call still raises. Enforced by the rescue's scope in `clear_browser_data`.

### Alternatives

1. **Backport upstream's fixed `reset!` as a prepended module in the test harness (chosen).** It keeps Capybara on a released, checksummed gem, keeps Dependabot proposing Capybara releases, changes no dependency, and matches clocky's plan. Reading the browser origin inside the alert-retry block, from the page each driver resets, keeps it correct with multiple sessions and with an open dialog. Cost: about 25 lines of test-harness code that shadow `reset!` and must be deleted after the next Capybara release.
2. **Override two private hooks instead (happiness's plan).** Force `uniform_storage_clear?` to false, so Capybara's JavaScript `clear_storage` runs before `about:blank`, and rescue the wildcard clear in `execute_cdp` with `Network.clearBrowserCookies`. Fewer lines. Rejected for sticker-app: it changes the reset on every Chrome version, not only on 158 and later, its JavaScript storage clear fails silently, and it departs from upstream's code, so the later deletion is no longer a plain diff against upstream.
3. **Source Capybara from git at the upstream fix (the first draft).** One Gemfile line and no local code. Rejected by Etienne's decision above: it swaps a released gem for 84 unreleased commits (Minitest integration and assertion counts changed among them), drops the gem.coop checksum, and Dependabot no longer reports Capybara releases.
4. **Pin Chrome 157 on the runner.** Rejected: the step lives in the appkit workflow (another repository, out of scope), it hides the incompatibility instead of fixing it, and local system tests on Chrome 159 would still fail.

### Steep duplicate-definition fix and dependency bumps (revision 3)

Before: `bin/rails db:prepare rbs_rails:all` writes RBS for every Active Record model, ActiveStorage's `Attachment`, `Blob` and `VariantRecord` included. The RBS collection (`activestorage` 8.1) types the same classes, so `record` and `attachments` are declared twice.

```mermaid
classDiagram
  class RbsRailsGenerator { rbs_rails all; writes sig/rbs_rails }
  class RbsCollectionActiveStorage { activestorage 8.1; Attachment#record; Blob#attachments }
  class SteepCheck { steep 2.2.0 refuses duplicate definitions }
  RbsRailsGenerator --> SteepCheck : Attachment, Blob
  RbsCollectionActiveStorage --> SteepCheck : Attachment, Blob
```

After: a new `config/rbs_rails.rb` makes the generator skip `ActiveStorage::Attachment` and `ActiveStorage::Blob`, so the collection is their only source. `VariantRecord` stays generated: it has no duplicate.

```ruby
# config/rbs_rails.rb
RbsRails.configure do |config|
  config.ignore_model_if { |klass| %w[ActiveStorage::Attachment ActiveStorage::Blob].include?(klass.name) }
end
```

`rbs_rails` 0.13.1 loads `config/rbs_rails.rb` from `Rails.root` (`RbsRails::CLI#load_config`) and calls its `ignored_model?` filter for each model. This is a trial result from a scratch copy, not a hypothesis: with the file, `sig/rbs_rails/app/models/active_storage/` holds only `variant_record.rbs`.

The collection's `ActiveStorage::Attached::One#attachment` returns `ActiveStorage::Attachment?`, so Steep 2.2.0 then reports one more error that the duplicates had hidden: `app/models/user.rb:30:42 Type (::ActiveStorage::Attachment | nil) does not have method persisted?`. The fix keeps the behaviour and handles nil:

```ruby
# @rbs () -> bool
def avatar_displayable?
  avatar.attachment&.persisted? || false
end
```

`avatar.attachment` is nil exactly when `avatar.attached?` is false, so the method returns the same value as before. Trial results in the scratch copy: `steep _2.2.0_ check` and `steep _2.1.0_ check` both end with `No type error detected.`, and `bin/rubocop` reports no offense on both files. Rejected variants: `avatar.blob.persisted?` (`Attached::One` has no `blob` in the collection) and `!avatar.attachment.new_record?` (same nil error).

`User#avatar_displayable?` — tells whether the avatar is attached and saved; public, used by three views (`admin/users/_form`, `parent/children/edit`, `users/profiles/edit`). Checked by: `steep check`.

Complexity: no new queries; `avatar.attachment` is the same association read as before, and the `avatar.attached?` call that also loaded it is dropped, so the method runs one fewer call.

Invariants:

- The generator never emits a class the RBS collection already defines for the same ActiveStorage model. Enforced by `config/rbs_rails.rb`; proven by the CI `steep` job and by the local `steep check` of the Acceptance criteria (a duplicate raises `RBS::DuplicatedMethodDefinition`). No separate test: the Steep run is the test.
- `User#avatar_displayable?` is true only for an avatar that is attached and saved. Enforced in the method; proven by `UserAvatarTest` (below).

Alternatives:

1. **Skip the two models in the generator (chosen).** One generator config file, no Steepfile, workflow or version change, stays on Steep 2.2.0 which CI installs. Cost: one nil-safe method body.
2. **Pin Steep to 2.1.0 in the workflow or a Gemfile.** Rejected by the coordinator's rule: a Steep pin or workflow edit is a `Decision needed:`, and it hides the duplicate instead of removing it.
3. **Ignore the collection's `activestorage` entry (`gems: - name: activestorage ignore: true` in `rbs_collection.yml`).** Rejected: `bin/rbs … collection install --frozen` ignored the stanza in a trial (the lock file still lists the gem), changing the lock would need a collection re-resolve, and `rbs_rails`-generated models reference `ActiveStorage::Attached::One`, which only the collection defines.
4. **Add a Steepfile `ignore` or `steep:ignore` comment.** Rejected: it weakens the check, which the constraints forbid.
5. **Upgrade `rbs_rails`.** Not possible: 0.13.1 is the newest release (`gem search`, 2026-12-24).

Dependency bumps: no design. Order matters only for proof: bump after the Capybara patch and the Steep fix so each earlier failure is seen red once for its own cause, and run the full CI check set after the last bump, because `selenium-webdriver`, `puma`, `rubocop-eirvandelden`, `herb` and `debug` can change test, lint and system-test behaviour.

## Design decisions

- The patch lives in `test/application_system_test_case.rb`, which only system tests load; there is no `test/support` folder, and `test/test_helper.rb` is loaded by every test.
- The patch is retired by hand: a version tripwire that raises after Capybara 3.40.0 would turn the Dependabot pull request for the Capybara release red. The comment naming the upstream pull request and the removal condition replaces it.
- The new test triggers the reset with `page.driver.reset!` mid-test, so it exercises the patched `reset!` directly, and signs in through the login form, as `SessionsTest` does; the Account landing (`account_path`) proves the sign-out, as `test/integration/account_test.rb` shows a signed-out visitor is sent to `new_session_path`.
- One commit for the patch and its test, after the failing test run is seen.
- The Steep fix and the bumps are separate commits from the Capybara patch: the generator config with `avatar_displayable?` and its tests in one commit; each bump in its own commit; the three advisory fixes in one commit. A Dependabot bump that also moves one of the three advisory gems keeps its own commit.
- Bundler's `--conservative` resolves the newest patch of the same major, not Dependabot's exact version, so the plan says "at least" for versions and the pull request body lists what the lockfile holds.

## Integration points

- Capybara 3.40.0: `ChromeDriver#reset!` (shadowed), and the private `execute_cdp`, `clear_all_storage?`, `storage_types_to_clear`, `uniform_storage_clear?`, `chromedriver_version`, and `Capybara::Selenium::Driver`'s `clear_storage`, `wait_for_empty_page`, `unhandled_alert_errors`, `accept_unhandled_reset_alert` and `current_url`. `Capybara::Selenium::Driver#specialize_driver` extends each driver with `ChromeDriver` when the browser starts, after this file loads, so a module prepended to `ChromeDriver` takes effect.
- Selenium WebDriver 4.54.0 error classes (`InvalidArgumentError`, `UnexpectedAlertOpenError`, `NoSuchAlertError`).
- The reusable workflow `eirvandelden/appkit/.github/workflows/rails-ci.yml@7`, job `system-test`: `bin/rails db:test:prepare test:system`. Read, not changed.
- `rbs_rails` 0.13.1 (`RbsRails::CLI#load_config` reads `config/rbs_rails.rb`; `RbsRails::RakeTask`'s `ignore_model_if` is deprecated), `steep` 2.2.0 and 2.1.0, and the `ruby/gem_rbs_collection` `activestorage` 8.1 entry.
- The CI jobs `scan_ruby` (Bundler Audit, Brakeman) and `scan_js` (`bin/importmap audit`) of the appkit reusable workflow, and the `steep` job of `.github/workflows/ci.yml`. Read, not changed.
- Capybara upstream: teamcapybara/capybara issue #2865, pull request #2868, fix commit `0a1a87bbce`, merge commit `2171fc39b8`.

## Files that change

- `test/application_system_test_case.rb` — new `ClearsChromeStorageWithoutWildcardOrigin` module and its prepend, with a comment naming Chrome 158, teamcapybara/capybara#2868 and "delete once a Capybara release after 3.40.0 is bundled".
- `test/system/session_reset_test.rb` — new: two system tests for session reset isolation.
- `config/rbs_rails.rb` — new: skip `ActiveStorage::Attachment` and `ActiveStorage::Blob` in the RBS generator.
- `app/models/user.rb` — `avatar_displayable?` is nil-safe (one line).
- `test/models/user_avatar_test.rb` — new tests for `User#avatar_displayable?`.
- `Gemfile.lock` — the eight gem and git-revision bumps of "In scope" and the three advisory fixes, plus the transitive dependencies Bundler needs.
- `package-lock.json` — `postcss-selector-parser` 7.2.1, and the removal of `cssesc`.

## Order of work

1. Write `test/system/session_reset_test.rb` with both tests. Run `bin/rails test test/system/session_reset_test.rb`. Watch both error with `InvalidArgumentError: invalid argument: * is not a valid URL` on the local Chrome 159.
2. Add the prepended module to `test/application_system_test_case.rb`. Run the new test file; both pass. Then prove the dialog test catches a misplaced origin read, once, and record it with `delivery-evidence`: move `origin = current_origin` above `begin`, run `bin/rails test test/system/session_reset_test.rb -n test_resetting_the_session_with_a_dialog_open_still_signs_the_visitor_out`, confirm it errors with `Selenium::WebDriver::Error::UnexpectedAlertOpenError`, restore the line and see the test pass again. If it does not error, the dialog test checks less than the Invariants claim: reword that invariant before delivery.
3. Run `bin/rails test test/system/confirm_dialog_test.rb`; 0 errors. Run `bin/rails test test/system/realtime_sticker_test.rb`; the confetti tests pass.
4. Run `SEED=29572 bin/rails test:system` (it keeps `RealtimeStickerTest`'s internal order from the failing CI run; the class order differs because `SessionResetTest` is new), then one unseeded `bin/rails test:system`; expect 31 runs, 0 failures, 0 errors, 0 skips each time.
5. Commit the two Capybara files (`Clear Chrome storage on session reset without the wildcard origin` or similar).
6. Steep. Generate the signatures as CI does (`bin/rbs --collection=rbs_collection.yml collection install --frozen`, then `bin/rails db:prepare rbs_rails:all`) and run `GEM_PATH="$(bundle exec ruby -e 'puts Gem.path.join(":")')" steep _2.2.0_ check`. Watch it fail with the two `DuplicatedMethodDefinition` errors (`record`, `attachments`); `steep _2.1.0_ check` passes. Then add the avatar tests to `test/models/user_avatar_test.rb` and run them (they pass on the current method: they pin the behaviour). Add `config/rbs_rails.rb`, make `avatar_displayable?` nil-safe, regenerate (`rm -rf sig`, then the two commands above) and run steep 2.2.0 and 2.1.0; both end with `No type error detected.`. `sig/` is untracked: leave it out of the commit. Commit the config, the method and the tests together.
7. Advisories. `bundle lock --update action_text-trix crass rubyzip --conservative`, then `bi`; run `bin/bundler-audit` and see 0 vulnerabilities. Commit.
8. Bumps. For each of #229, #228, #227, #226, #225, #223: `bundle lock --update <gem> --conservative`, `bi`, one commit named after the Dependabot title. For #224 and #215: `bundle lock --update <gem> --conservative` and check the lockfile revision is at least `66bb976` and `4ed1b58`, `bi`, one commit each. For #230: `npm update postcss-selector-parser --package-lock-only` (the transitive `^7.1.6` range already allows 7.2.1, so `package.json` needs no edit and no `--save-dev`) and check `package.json` is unchanged and `cssesc` drops out of the lock, then `npm ci`, one commit. After all, diff both lockfiles against main: only the listed gems, the advisory gems and their transitive dependencies may move. A major bump stops the step and becomes `Decision needed:`.
9. Full local CI run after the last bump: `bin/rails test`, `bin/rubocop`, `bin/brakeman --no-pager`, `bin/bundler-audit`, `bin/importmap audit`, `bin/erb_lint --lint-all --allow-no-files`, `npx @herb-tools/linter`, `bundle exec ruby ./bin/check_i18n_normalized`, steep 2.2.0 and 2.1.0 as in step 6, then `SEED=29572 bin/rails test:system` and one unseeded `bin/rails test:system` (31 runs, 0 failures, 0 errors, 0 skips each). Fix any failure a bump caused in the code, never in a config or a test. If a failure needs a skip, a linter config edit or a workflow edit, stop and write `Decision needed:`.
10. Push the branch. A branch push starts no `CI` run; steps 1 to 9 are the evidence before delivery.
11. After `deliver` opens the draft pull request, watch its `CI` run. Check that every job passes (`ci / test`, `lint`, `scan_ruby`, `scan_js`, `system-test`, `steep`, `erb lint`, `i18n normalized`) and that the `ci / system-test` log shows `31 runs, … 0 failures, 0 errors, 0 skips`. The pull request body lists the replaced pull requests #230, #229, #228, #227, #226, #225, #224, #223 and #215 and the versions the lockfiles hold. Then mark the pull request ready.

## Risks

- The prepend redefines `reset!` instead of wrapping it, so a Capybara 3.40.x patch release that changes `reset!` would be shadowed. The comment names the version; the deletion comes with the next Capybara bump. If the patch outlives its use, it still runs upstream's own logic, so nothing breaks.
- The patch calls private Capybara 3.40.0 methods. A Capybara release can rename them; `SessionResetTest` then shows the error coming back or storage leaking.
- With a dialog open at reset, chromedriver dismisses it and Capybara retries after `about:blank`, so the retry reads no browser origin and the fallback clears only cookies, not local storage. Upstream has the same gap; the dialog test checks only the sign-out.
- Like upstream, the fallback clears local storage only for the reset page's browser origin, not for every origin. The app serves one origin in tests.
- Minitest shuffles test order, so a local run can pass while local storage still leaks. `SEED=29572` keeps `RealtimeStickerTest`'s internal order from the failing CI run (Minitest reseeds before it shuffles each class), though the class order differs because a new class is added; `SessionResetTest` checks local storage directly, whatever the order.
- A bump changes behaviour: `selenium-webdriver` 4.55 or `puma` 8.2 can disturb the system tests or the Capybara patch, `rubocop-eirvandelden` can add cops that fail `bin/rubocop`, and `herb` 0.11.3 can add lint annotations that fail `npx @herb-tools/linter`. Step 9 runs everything after the last bump; fixes go in code. The prior Capybara patch is proven again by `SessionResetTest` after the bumps.
- `--conservative` resolves newer patch versions than Dependabot named (puma 8.2.1, debug 1.13.3, bootsnap 1.27.1 in the trial), and `debug` moves two minors. All stay inside the same major. If one fails a check, pin it to Dependabot's exact version through the lockfile resolution in that commit and say so in the pull request body.
- The Steep fix was verified against a scratch copy with the generator output under `sig/rbs_rails/app/models/`. CI installs gems into `vendor/bundle`, so the generated paths differ (`sig/rbs_rails/vendor/bundle/…`). The ignore filter matches by class name, so it holds there too, but only the pull request's `steep` job proves it.
- A new Steep release can find another hidden duplicate. Nothing in this plan guards against it; the next red `steep` job shows it.
- The CI `steep` job installs `steep ~> 2.0` at run time, so its version can move between this plan and the pull request run. The check above covers 2.1.0 and 2.2.0 only.
- Chrome on the runner moves again (Chrome 160 and later). Upstream reports its fix green on 160 canary; nothing in this plan can guard against a future Chrome change.

## Proof

- A system test passes again on Chrome 158 or later → check: `bin/rails test test/system/confirm_dialog_test.rb` locally on Chrome 159 ends with `1 runs, … 0 failures, 0 errors, 0 skips`.
- A session reset signs the parent out and removes the seeded local storage value → `test/system/session_reset_test.rb` `test_resetting_the_session_clears_cookies_and_local_storage`.
- A session reset with a dialog open still signs the parent out → `test/system/session_reset_test.rb` `test_resetting_the_session_with_a_dialog_open_still_signs_the_visitor_out`.
- Confetti tests no longer see an earlier test's celebration → the four confetti tests in `test/system/realtime_sticker_test.rb` named under Invariants, inside check: `SEED=29572 bin/rails test:system` and one unseeded `bin/rails test:system` each end with `31 runs, … 0 failures, 0 errors, 0 skips`.
- The pull request's CI is green → check, after `deliver` opens the draft pull request: `gh pr checks <pr>` shows every `CI` job passing, and `gh run view <run-id> --log` for `ci / system-test` shows `31 runs, … 0 failures, 0 errors, 0 skips`.
- Nothing else regresses → check: the commands of step 9 of "Order of work" (including `bin/bundler-audit`, `bin/importmap audit` and both Steep versions) all exit 0.
- Invariant: a reset never starts a browser that is not running, enforced by the `@browser` guard in `reset!` → check: code review of the diff against upstream commit `0a1a87bbce` (not tested; the suite rarely reaches the guard).
- Invariant: an open dialog at reset does not break it, enforced by reading the browser origin inside the alert-retry block → `test/system/session_reset_test.rb` `test_resetting_the_session_with_a_dialog_open_still_signs_the_visitor_out`, plus the one-time check in step 2 that the test errors with `UnexpectedAlertOpenError` when the read moves outside the block.
- Invariant: a reset on Chrome 158 and later with no dialog open leaves no cookie and no local storage of the reset page's browser origin, enforced by `ClearsChromeStorageWithoutWildcardOrigin#reset!` and `clear_browser_data` → `test/system/session_reset_test.rb` `test_resetting_the_session_clears_cookies_and_local_storage`, and the confetti tests run with `SEED=29572`.
- Invariant: only the wildcard clear falls back, enforced by the rescue's scope in `clear_browser_data` → check: code review of the diff against upstream commit `0a1a87bbce`.

- Steep passes → check: with signatures generated as CI does, `steep _2.2.0_ check` and `steep _2.1.0_ check` each end with `No type error detected.`, and `ls sig/rbs_rails/app/models/active_storage` lists only `variant_record.rbs`; the pull request's `steep` job passes.
- A saved attached avatar is displayable, no avatar is not → `test/models/user_avatar_test.rb` `test_avatar_displayable_is_true_for_a_saved_attached_avatar` and `test_avatar_displayable_is_false_without_an_avatar`.
- Invariant: the generator never emits a class the RBS collection already defines for the same ActiveStorage model, enforced by `config/rbs_rails.rb` → check: the Steep runs above and the pull request's `steep` job.
- Bundler Audit is clean → check: `bin/bundler-audit` reports `No vulnerabilities found`, and `gh pr checks` shows `ci / scan_ruby` passing.
- Every bump is in the branch → check: `git diff origin/main -- Gemfile.lock package-lock.json` shows each listed gem at or above the named version or revision and nothing unrelated; `package.json` and `Gemfile` are unchanged.

Per changed file, the unit tests expected:

- `test/application_system_test_case.rb`: `ClearsChromeStorageWithoutWildcardOrigin#reset!` clears cookies and local storage on Chrome 158 and later and still resets with a dialog open (the two system tests above). The module is test-harness code with no unit test of its own.
- `test/system/session_reset_test.rb`: is itself the test.
- `app/models/user.rb`: `User#avatar_displayable?` is true for a saved attached avatar and false without one. The tests go in `test/models/user_avatar_test.rb`; the saved case attaches `fixture_file_upload("avatar.png", "image/png")` and saves, the empty case uses a user with no avatar. They pass before and after the change: they pin the behaviour, not a bug.
- `config/rbs_rails.rb`, `Gemfile.lock`, `package-lock.json`: configuration and lockfiles, no tests; the CI checks above prove them.

Test setup: the `users(:parent)` fixture with password `password`, signed in through the login form (`visit new_session_path`, fill in "Email" and "Password", click "Sign in", `assert_current_path parent_children_path`), in a private helper of the test class. Local storage is seeded with `execute_script("localStorage.setItem('probe', '1')")`. The reset is `page.driver.reset!`. The check is `visit account_path`, `assert_current_path new_session_path`, and `assert_nil evaluate_script("localStorage.getItem('probe')")`, so local storage written by app or appkit JavaScript cannot fail the test. The dialog is opened with `execute_script("setTimeout(() => confirm('probe'), 0)")`, then `Selenium::WebDriver::Wait.new(ignore: Selenium::WebDriver::Error::NoSuchAlertError).until { page.driver.browser.switch_to.alert }`, so the dialog is open before the reset. Chrome must be 158 or later for step 1 to fail; local Chrome is 159 and CI runs 158.

## Implementation notes

Departures from the plan, found while building, 2026-12-27:

- `test/system/page_structure_test.rb`: its `sign_in` helper returned before the session-transfer redirect landed, so the redirect sometimes overrode the next `visit` and the phone-table test failed in its body on Chrome 159 (hidden until now by the teardown error). The helper now also waits for `assert_no_current_path %r{/session/transfers/}`. One extra commit.
- Bundler Audit listed more advisories than the plan: `kamal` 2.12.0 (fixed in 2.13.0) and `rdoc` 8.1.0 (fixed in 8.2.0), besides the ones fixed by the puma and bootsnap bumps. Both are same-major lockfile bumps; one extra commit. `kamal` 2.13.0 adds the transitive `net-scp` and `net-sftp`.
- `--conservative` resolved puma 8.2.1, debug 1.13.3, thruster 0.1.30, bootsnap 1.27.1 and herb 0.12.0 (a 0.x minor, counted as non-major).
- `bi` ran once after all bumps, not after each one; the lockfile commits are separate.

---
Domain skills applied: ruby-style (method size, rescue naming, inline RBS), rails-testing, glossary, systematic-debugging, dependencies (bumps only, no add or remove).

## Critique

### Round 1 (Claude Opus, fresh session, plan mode)

- Step 7 and the CI proof cannot run in the planned order: `ci.yml` runs only on pull requests and pushes to main, and only `deliver` opens the pull request → fixed (step 7 ends at commit and push; new step 8 watches the pull request's CI after `deliver`; the acceptance criterion and Proof say the CI check follows `deliver`)
- The storage proof depends on Minitest's random order; another seed can pass while local storage still leaks, and all four confetti tests can detect it → fixed (acceptance criterion, step 5, Proof and Invariant use `SEED=29572` plus one unseeded run and name all four confetti tests)
- The bundler-audit claim is false: `Scanner#scan_specs` checks every lockfile spec by name and version, whatever the source → fixed (verified in bundler-audit's scanner; Integration points and Risks now say the git build stays in the check under version 3.40.0 and name the real gap, a version label that no longer describes the code)
- The risks omit the Minitest changes in the 84 commits (`TestContextTracker`, `NodeAssertionsCounter`, moved selector assertions, `clear_storage` rescue) and give no fallback → fixed (new risk item; the stop-and-ask risk names the fork fallback of 3.40.0 plus fix commit `0a1a87bb`)
- Nothing checks the Dockerfile claim that the image still builds → fixed (`docker build .` added to step 6, the acceptance criterion and Proof; the claim now says "should" until checked)
- The release reminder is too weak: Dependabot proposes nothing for a SHA pin and the lockfile still says 3.40.0 → fixed (the Gemfile comment holds a runnable `gh api … compare` check; Risks updated)
- The invariant claims more than the fix does: a session already on `about:blank` gets only its cookies cleared → fixed (Invariants and Proof reworded to the browser origin of the page each session shows when reset, with the second `RealtimeStickerTest` reset named)
- Nit: the plan does not say whether `GLOSSARY.md` changes → fixed (Design decisions: both terms are for this plan only; `GLOSSARY.md` does not change)

### Round 2 (Claude Opus, fresh session, plan mode, on the released-gem patch revision)

- `SEED=29572` does not replay the whole CI order: Minitest shuffles classes and a new class changes their order; only each class's internal order is kept → fixed (Acceptance criteria, step 4 and Risks say the seed keeps `RealtimeStickerTest`'s internal order and that the class order differs)
- Step 5 does not run Steep as CI does: steep is not in the bundle, and CI installs steep 2 and sets `GEM_PATH` → fixed (step 5 copies CI's commands, and the "Nothing else regresses" criterion points to it)
  - CI's `gem install steep` is not copied: steep 2.1.0 is already installed locally, and step 5 says to stop and ask if it is missing, because installing a tool needs Etienne's approval.
- The order in `reset!` differs from upstream: upstream switches windows before the chromedriver-below-73 check → fixed (Signatures and the sequence diagram follow upstream's order; the harmless second window switch on that path is named)
- The proof for "a reset never starts a browser that is not running" checks nothing, because only touched sessions reach `driver.reset!` → fixed (Invariant and Proof now say not tested, checked in code review against `0a1a87bbce`)
- The dialog test's failing run on 3.40.0 does not show that it catches a misplaced origin read, which rests on chromedriver's unobserved dismiss-and-notify behaviour → fixed (step 2 adds a one-time check that moves the read outside the block, expects `UnexpectedAlertOpenError`, restores it, records the result with `delivery-evidence`, and rewords the invariant if it does not error)

### Round 3 (Claude Sonnet, fresh session, plan mode, on revision 3: bumps, advisories and the Steep fix)

- `npm install --save-dev` for #230 contradicts the rule that `package.json` stays unchanged: `postcss-selector-parser` is a transitive dependency only → fixed (step 8 uses `npm update postcss-selector-parser --package-lock-only`, and checks `package.json` is unchanged and `cssesc` drops out)
- The Proof line "Nothing else regresses" still points to step 5, which is now the Capybara commit → fixed (it points to step 9 and names `bin/bundler-audit`, `bin/importmap audit` and both Steep versions)
- The commit granularity for the advisory fixes is inconsistent between Design decisions and step 7 → fixed (one commit for the three advisory gems; a Dependabot bump that also moves one of them keeps its own commit)
