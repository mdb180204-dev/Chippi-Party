# Owner-only Device Account Visibility and Animated Role Frames

## Scope
This change records the approved product requirements for implementation. It does not claim the runtime features are already active.

## Owner-only device account count
- Maintain a server-side device-installation registry linking an installation identifier to authenticated Firebase UIDs that have signed in on that installation.
- The count is private to the Owner. No Manager, Super Admin, Admin Leader, Admin, BD, Agency, Host, or ordinary user endpoint or UI may expose it.
- Owner can enable/disable visibility in Owner settings; hiding the display must not delete the underlying registry.
- Enforce Owner authorization on the server for reading and changing visibility. Never rely on client-side role hiding.
- Do not expose raw device identifiers in ordinary admin lists or user profiles.
- Record registration and Owner visibility changes in an audit log.
- Treat reinstall/reset identifiers carefully; explain that device identity is an installation-level signal, not guaranteed physical-device proof.

## Animated role frames
- Add distinct, lightweight, continuously animated profile frames for Manager (gold), Super Admin (royal purple), BD (blue), and Agency (pink).
- Animation surrounds the profile avatar/name without obscuring the photo or text.
- Use efficient Flutter animations/assets, respect reduced-motion preferences where possible, and avoid continuous high-cost rendering.
- Role assignment remains server-authoritative. Frame display is presentation only and must never grant permissions.
- Do not alter the separate Assistant badge/frame policy.

## Acceptance checks
- A non-Owner cannot read device-account counts by direct API request or Firestore access.
- Owner can show/hide the count; hidden state is persisted server-side.
- Multiple signed-in accounts from one installation are associated with the same installation key.
- No account count is visible on public profiles or to other platform roles.
- Each of the four roles renders its own distinct animation; role changes update the frame.
- Android build and backend authorization tests pass before merge/deployment.

## Deployment note
No production deployment, APK release, or live activation is implied by this requirements change. Runtime implementation and verification must be completed in follow-up commits.
