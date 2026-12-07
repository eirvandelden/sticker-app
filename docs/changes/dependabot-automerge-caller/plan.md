# Plan: Auto-merge patch and minor Dependabot updates

Author: Claude. Status: accepted (2026-12-07). Type: chore. Delivery: step-by-step.

## Problem

Dependabot patch and minor pull requests in sticker-app wait for a manual merge. The homelab auto-deploy work needs these updates to merge on their own once CI is green. The appkit apps share one reusable workflow for this, and sticker-app does not call it yet.

## Proposed outcome

`.github/workflows/dependabot-automerge.yml` calls `eirvandelden/appkit/.github/workflows/dependabot-automerge.yml@7`. A Dependabot patch or minor update gets auto-merge enabled and merges when the required checks pass. Major and git-SHA updates stay open. `main` is protected, so auto-merge waits for CI.

## Affected users and systems

- Etienne, who reviews Dependabot pull requests in this repository.
- The repository settings: "Allow auto-merge" and the branch protection on `main`.
- appkit's reusable workflow at the moving major tag `7`.

## Constraints

- Approved by Etienne: edit `.github/workflows/` (rule 13); turn on "Allow auto-merge" and protect `main` for this repository (done on 2026-12-02).
- Branch protection on `main`: required checks `ci / lint`, `ci / scan_ruby`, `ci / scan_js`, `ci / test`, `ci / system-test`, `i18n normalized`, `steep` and `erb lint`, branch up to date before merge, no review required, admins may bypass, no force push, no deletion. This mirrors journal_administration, plus this repository's two extra jobs.
- The caller keeps `merge_method: merge` (the repository allows merge commits).
- This app pins appkit to a git SHA (`ref: d82b9c7…`, appkit 3.0.3 era). The reusable workflow does not depend on the pinned gem, so no gem update is needed.

## In scope

- Add the caller workflow.
- Record the settings that were changed.

## Out of scope

- `ci.yml`, which still calls `rails-ci.yml@main`.
- Moving the appkit pin to a release tag.
- Major updates.
- Deployment.

## Acceptance criteria

- A Dependabot pull request that bumps one gem from 1.2.3 to 1.2.4 gets auto-merge enabled, and merges after the eight required checks pass.
- A Dependabot pull request that bumps a gem from 1.x to 2.0 stays open with no auto-merge.
- A pull request with a failing required check does not merge.

## Flagged concerns

- Auto-merge made with `GITHUB_TOKEN` starts no `push` workflow on `main`, so it does not trigger a deploy workflow. This repository has none (`ci.yml` only). Chosen side: accept, as appkit's README records.
- The required checks are the names that ran green on `main` on 2026-12-02. A renamed job would block every pull request until the protection is updated. Chosen side: accept and update the protection with the rename.

## Decisions

- Use the shared workflow at `@7` — Etienne asked for it to be supplied to each appkit app.
- Enable branch protection with required checks — Etienne: "happiness and sticker should be configured with branch protection, enable that for me."
- Enable "Allow auto-merge" in the repository — without it the workflow's merge step fails.

## Open questions

None.

## Design

### Domain terms

Not affected: no domain terms change.

### Diagrams

Not affected: a workflow file changes, no objects.

### Signatures

Not affected: no Ruby changes.

Not checked: this change has no Ruby code.

### Complexity

Not affected: one job per Dependabot pull request.

### Invariants

Not affected: the rules are enforced by the appkit workflow and tested there.

### Alternatives

A copy of the workflow in this repository. Rejected: it would drift from the other apps.

## Design decisions

None.

## Integration points

- `eirvandelden/appkit/.github/workflows/dependabot-automerge.yml@7`, released as appkit 7.0.0.
- GitHub repository settings (already applied) and branch protection (already applied).

## Files that change

- `.github/workflows/dependabot-automerge.yml` — new 13-line caller.

## Order of work

1. Add the caller (done on branch `dependabot-automerge-caller`, commit `1554e4a`).
2. Run the checks below.
3. Review, then `deliver`.

## Risks

- Required checks that do not run on a pull request block it. All eight are jobs of `ci.yml`, which runs on every pull request.
- The tag `7` moves with each 7.x release.
- `pull_request_target` runs with a write token. The appkit workflow checks out no pull request code and skips forks.

## Proof

- The caller is valid → check: `ruby -ryaml -e 'puts YAML.load_file(".github/workflows/dependabot-automerge.yml").dig("jobs","automerge","uses")'` prints the appkit `@7` reference.
- The file lints → check: `yamllint .github/workflows/dependabot-automerge.yml` shows no error (a `document-start` warning is accepted).
- The setting is on → check: `gh api repos/eirvandelden/sticker-app --jq .allow_auto_merge` prints `true`.
- The protection holds → check: `gh api repos/eirvandelden/sticker-app/branches/main/protection --jq '.required_status_checks.contexts'` lists the eight checks.
- The pull request's checks stay green → check: all required checks pass on the pull request, `steep` and `erb lint` included.
- The behaviour holds on a real Dependabot pull request → check: the first patch or minor Dependabot pull request after merge shows auto-merge enabled. This cannot be run before merge.

Test setup: none, a configuration change has no tests.

---
Domain skills applied: None.
