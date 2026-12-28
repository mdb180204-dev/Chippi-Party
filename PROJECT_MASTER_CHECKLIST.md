# Chippi Party — Master Project Checklist

**Audit date:** 2026-12-27  
**Repository:** `mdb180204-dev/Chippi-Party`  
**Purpose:** Single source of truth for work status and to prevent duplicate implementation.

> This is an inventory and control checklist, not a claim that every feature is complete. An open PR is not integrated code. A green CI build proves only the checks in that workflow; it does not prove production Firebase deployment or real-device behavior.

## Working rules (effective immediately)

1. Before starting a task, search this checklist, open PRs, branches, and recent commits.
2. One feature area gets one integration owner/branch at a time. Do not create another PR for the same feature unless it fixes a clearly identified defect or is a deliberate follow-up with a documented dependency.
3. Prefer extending the existing canonical PR/branch. Close or supersede stale duplicates only after checking their unique commits and dependencies.
4. Do not merge stacked PRs out of order. Review base/head ancestry and changed files first.
5. A feature is **Done** only after code review, relevant automated tests, security-rule/emulator tests, and required real Android/Firebase/Agora verification. Mark deployment separately.
6. No production Firebase rules/functions/config changes are assumed or performed by a successful GitHub build.
7. Keep scope Android + audio rooms only. No video live rooms or PK Battle.
8. Do not add unapproved commission, exchange, or Diamond-to-USD rates. Keep wallet currencies to CC, Diamonds, and USD.

## Current repository audit

- The repository has many open PRs and feature branches. Several concern the same broad areas (especially room security/access, profile/wallet UI, and identity), so the risk of overlapping work is real.
- Several PR descriptions explicitly say they are stacked on another PR or still need emulator/device checks. These must not be treated as independent completed features.
- A successful Android CI run exists for the recent account-status diagnostic branch (run #52106613977, as previously checked). This does not resolve the actual sign-in failure until the diagnostic is tested on the user's Android device and its returned error is understood.
- The README contains only the project name; this checklist is the first central project-status document.
- No PR is declared merged or deployed by this checklist.

## Canonical workstream checklist

| Workstream | Current known work / PR references | Status | Next acceptance gate |
|---|---|---|---|
| Login and account status | #50 diagnostics; related account-status/Firestore branches | In progress | Install latest signed APK, reproduce login, capture exact callable error, fix root cause; test sign-in/sign-out and restricted accounts |
| Public User ID / Room ID | #11 identity foundation; #49 retired-ID tombstones; custom format policy | In progress | Emulator tests for custom numeric/text IDs, separate namespaces, uniqueness, retired-ID rejection, migration and Owner-only changes |
| Audio room core and UI | #3, #6, #39 | Overlapping / consolidate | Select one canonical room implementation; verify create/join/leave/rejoin, seat counts 3/5/10/16/20/30, chat, gifts, sharing and lifecycle on real Android |
| Room access, Firestore rules and Agora | #14, #15, #30, #36, #40, #43, #47 plus related fix branches | High overlap / security-critical | Compare diffs and dependencies; retain one coherent rules/auth path; pass emulator adversarial tests and real Agora join/kick/leave tests |
| Room music / YouTube / phone audio | #44, #46 and music rule fixes | In progress | Verify Owner/Admin authorization, sync behavior, local audio mixing and reconnect on real Android; confirm no video-room feature |
| Inbox follow-back rules | #45 | Backend work in progress | Emulator tests: first 3 combined text/voice messages, follow-back unlock, unfollow immediate block; then build secure messaging UI |
| Wallet / gift settlement | #35 and gift/accounting commits; #42 UI | Split backend/UI work | Verify Owner treasury → Manager/Super Admin → Seller → user; CC/Diamond/USD only; 20% receiver cashback; 1:1 gift CC-to-Diamonds; 60/40 split only where approved; idempotent retries and ledger tests |
| Rocket event | #48 specification only | Spec only; runtime pending | Confirm exact milestone/reward policy and implement backend idempotent settlement, app-wide announcement, VIP frame/entry effect, and leftover-coin discard; test boundary cases |
| Profile and social features | #4, #5, #9, #41, #42 | Overlapping / incomplete | Consolidate profile source; verify photo path without assuming Firebase Storage is enabled; visitors privacy, follow/unfollow and six-account/device requirements |
| Roles, Owner controls and bans | #11, #37 and related Owner/Seller branches | In progress / deployment pending | Verify role hierarchy and server authorization; Owner-only assignment, ban/unban and Assistant badge-only; test every role boundary |
| Daily Sign-in | #33 | Draft / incomplete | Verify reference design and reward sequence; no coin rewards; test Riyadh day boundary, idempotency, inventory and synchronized room entry effect |
| Room Support / weekly rewards | #32 and related branch | Foundation only | Confirm authoritative Main Balance schema, room gift aggregation, eligibility, six-admin rule, highest milestone only, atomic payout and countdown |
| Home / Discover / Game / Message | #38, #41, #42 | UI work split across PRs | Consolidate navigation and verify live data; do not present fake chats or nonfunctional transactions |
| Release / deployment | Android CI and Firebase/Render/Agora setup | Partial | Final signed APK install; confirm Firebase Functions/rules, Render token service, Agora webhook/config and secrets separately |

## PR overlap register — review before any new implementation

- **Audio room authorization/security:** #30, #36, #40, #43, #47 and fixes #14/#15. These are related layers, not six separate feature requests. Review their diffs and stack order together.
- **Audio room UI/core:** #3, #6, #39. Compare changed files and retain one integrated room flow.
- **Profile / wallet / app navigation:** #4, #5, #9, #41, #42. Avoid redoing profile or wallet UI until the canonical branch is chosen.
- **Music authorization:** #44 and #46 plus music rule-fix branches. Keep playback feature and authorization changes aligned.
- **Identity:** #11 and #49. #49 explicitly depends on identity-service work; do not merge it ahead of its base.
- **Rocket:** #48 is a specification only; do not count it as implemented.
- **Inbox:** #45 describes backend enforcement; its own description says private messaging UI is still pending.

## Required test record for every feature

Record each result as **Pass / Fail / Not run**, with commit SHA, workflow run or emulator output, device/build version where applicable, and any defect reference:

- Flutter analyze and unit tests
- Cloud Functions syntax/unit tests
- Firestore Emulator security-rule tests (including unauthorized and boundary cases)
- Android signed release build
- Real Android device test
- Firebase/Render/Agora deployment and live integration test (when required)

## Immediate next sequence

1. Freeze new feature branches while the overlap review is performed.
2. Map each open PR to its base branch, head SHA, changed files, unique commits, CI status, and dependencies.
3. Choose a canonical integration chain for identity, room security/core, inbox, wallet/gifts, and UI.
4. Mark superseded PRs only after confirming their unique work has been carried forward; do not delete or close branches blindly.
5. Fix and verify login first, then consolidate room access/security, then continue the remaining feature gates.
6. Publish a short status update against this checklist after each verified gate; do not repeat completed tasks.

## Product rules that must remain unchanged

- Android only; audio rooms only; no video live/video rooms and no PK Battle.
- User ID and Room ID are separate namespaces; default 7 digits, Owner can assign custom numeric or text IDs; uniqueness applies within each namespace; retired IDs cannot be reused.
- Room seat choices: 3, 5, 10, 16, 20, 30.
- Wallet displays CC, Diamonds, USD only; no BDT or Crystal.
- Gift recipient cashback: 20%, including self-gifting; gift conversion: 1,000 CC sent = 1,000 Diamonds; Host/App split: 60/40. Do not invent a Diamond-to-USD rate.
- Rocket-event leftover/unallocated coins are discarded, not carried forward.
- Inbox first-three-message allowance applies to combined text/voice per sender-recipient pair when there has been no unfollow; unfollow blocks both immediately.
- Assistant is a badge only, not a permission-bearing role.

## Detailed audit update — 2026-12-27

### Verified repository facts
- Open PR count at audit time: **44**. Main points to `ab2ba21f81e897c21974ff262aabf3b38ee2e72c` (the checklist commit).
- PR #50 is a one-commit login diagnostic change limited to `lib/main.dart`, stacked on #49. Its Android Build #52106613977 passed, but the actual login root cause remains unknown until the diagnostic is exercised on-device.
- PR #49 is a broad 16-file identity/retired-ID change with many follow-up commits, Firestore syntax repairs and emulator test wiring. End-to-end migration tests are still required.
- PR #48 changes only `docs/rocket-event-spec.md`; it is a specification, not a runtime Rocket feature.
- PR #45 and #46 are a confirmed divergence/overlap: both have 43 commits, both touch the same 11 files and share base `feat/room-music-youtube`. Their tips diverge by one unique commit on each side. #45 contains Inbox follow/unfollow message counter and block logic; #46 contains a different music-rule revision and Inbox changes too. Do not merge blindly; reconcile Firestore rules and preserve all tests/behavior in one canonical branch.
- PR #47 is a 10-commit targeted follow-up stacked on #44, touching room entry, Firestore rules and emulator tests.
- PR #43 is stacked on #42 and has 59 commits touching security, roles, private inbox, photo/voice messaging, room membership and rules; it is not a small isolated rules patch.
- PR #42 is stacked on #41 and changes nine UI files including Home, Profile, Wallet and Audio Room.
- PR #40 is an 8-commit secure Agora follow-up stacked on #39; #39 is room UI, #38 Home, #37 Owner configuration.
- PR #36 adds trusted Agora webhook membership/server-verified presence and still needs live webhook configuration and tests.
- PR #33 is a 40-commit Daily Sign-in implementation stacked on #32; final branded assets, real-device synchronized entry-effect behavior, tests and deployment remain.
- PR #32 is only a timezone/specification foundation; weekly Room Support payout workflow is not implemented.
- PRs #22–#28 form a recharge/reversal chain with dependencies; review ancestry before merge.
- PR #19 is a Crystal-era implementation. Later changes removed Crystal and obsolete Diamond-to-USD estimates; reconcile before any merge.
- PR #11 is a broad identity/roles/treasury implementation and #49 depends on it. Inspect current final state against newer wallet/currency rules.
- PR #4 and #5 overlap substantially in profile onboarding/shared room-seat foundation; avoid duplicating shared commits.
- PR #3 is initial shared-seat work; #6 expanded room controls/chat. #9/#10 are early social/reference layers and need unique-requirement review.

### Current CI result and diagnosed failure
- Verify run **52159484550**: Functions check **passed**; Flutter dependency install and `flutter analyze` passed (“No issues found”); debug APK build was still running at last poll.
- Android Build run **52159484541** on the same main commit: setup, dependencies and Flutter analyze passed, but signed Release APK build failed during Gradle dependency resolution. Exact error: Maven Central HTTP **429 Too Many Requests** resolving Kotlin 1.9.23 artifacts. This is an external dependency rate-limit/network failure, not a Dart analyzer/source compilation error.
- GitHub accepted a retry of the failed Android job. At last poll, the retry was queued; result **pending**. Do not mark release build passed until completion and artifact upload.
- Earlier Android Build #52106613977 (#50) and #52103112836 (#49) passed; these do not replace emulator/device/production verification.

### Audit conclusion
- Duplicate/overlapping work is confirmed, especially #45/#46 and stacked chains #37–#43 and #41–#47.
- No PRs were merged, closed or deleted during this audit. No production Firebase/Render/Agora deployment was performed.
- Main is not yet a complete integration of all requested features. Analyzer success or a branch APK does not prove that.
- Next priority: finish main CI retry; reconcile #45/#46 into one Inbox + Room Music branch; validate room-access chain #37–#47 in dependency order; validate identity #11/#49/#50; reconcile recharge/wallet legacy PRs with current currency rules.

## Consolidation work started — 2026-12-27

- PR #45 is now the proposed canonical branch for Inbox + Room Music rule integration.
- Its latest commit is `d45cf69285f23ee1492d12c90d59aa077fc9636a`. The two distinct final rules changes from #45 and #46 were reconciled in one `firestore.rules` implementation: keep #45's follow/unfollow message counter and block logic; retain #46's active room + admitted member + non-kicked Admin music-control restriction; preserve validated YouTube/phone command fields and only the `music/playback` document.
- PR #45 description updated to document that it supersedes the overlapping rules-only purpose of #46. PR #46 remains open and unchanged until CI and diff review pass; it has not been merged or closed.
- CI runs triggered on the consolidated branch: Functions/Firestore run **52160262033**, Android Build **52160261969**, and duplicate Functions/Firestore run **52160256114**. At the time of this update, all were still in progress; no result is claimed.
- Next gate: inspect all emulator test results (including Inbox first 3 text+voice messages, follow-back, explicit unfollow block, room Owner/Admin/member music permissions), Android build, and then decide whether #46 can safely be closed as superseded.

## Profile + public User ID policy update — 2026-12-28

- PR #53 adds the missing optional `signature` field to Firestore profile create/update allowlists and waits for `IdentityService.ensureUserId()` before saving profile edits. It remains Draft, open, unmerged, and undeployed.
- `IdentityService` currently defines `defaultDigits = 7`, allocates a candidate numeric ID, checks the `userIds` registry in a Firestore transaction, and writes the registry entry and initial user profile together. Existing non-empty IDs are preserved; an existing ID with a missing registry entry is re-registered, while a conflicting registry entry fails closed.
- Product acceptance rule: every newly registered user receives a unique 7-digit numeric public User ID automatically; existing users retain their current ID; only the Owner may change any user's ID later. User ID and Room ID remain separate namespaces.
- Profile Save and ID initialization must be tested together: first-time profile creation, existing profile save, concurrent new-user ID allocation, collision/retry behavior, existing-ID preservation, registry consistency, and unauthorized self-ID changes.
- Current code inspection confirms the intended default 7-digit generator and transactional registry check, but these acceptance tests have **not** been run. Do not mark the ID policy or Profile Save complete until emulator tests, CI, and Android device verification pass.
- Firestore rules deployment has **not** occurred. The updated rules in PR #53 must be reviewed and tested before any deployment.
