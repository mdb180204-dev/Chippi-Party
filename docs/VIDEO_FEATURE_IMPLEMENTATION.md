# Chippi Party — Video Reference Feature Plan

This plan translates the four supplied Fofochat reference videos into Chippi Party features. The videos are design/behavior references, not a request to copy another app's branding or to override Chippi Party's established product rules.

## Product constraints that remain in force

- Android only; audio rooms only. Do not add video live rooms, video rooms, or video calls.
- Do not add PK Battle.
- Keep the purple/pink neon dark visual identity.
- Wallet displays CC, Diamonds, and USD only. Do not introduce BDT as a wallet balance or a Game Coins / Crystal wallet.
- Existing Chippi Party economy and role hierarchy remain authoritative. Video examples with different currencies, rates, or role behavior must be adapted, not copied.
- Room seat sizes remain 3 / 5 / 10 / 16 / 20 / 30.
- Room Admins are appointed/removed only by the room Host; Admins can moderate ordinary members but cannot appoint other Admins.
- The Manager remains the only platform-wide authority. Assistant is a visual frame/badge only and has no permissions.
- User IDs remain unique 7-digit IDs; users cannot change them. Only the Manager can change a User ID, and the replacement must remain unique.
- Gift cashback, Diamond conversion, payout split, commissions, and scoped USD visibility must follow the latest Chippi Party rules already defined for this project.

## Features extracted from the supplied videos

### 1. Main navigation and discovery
- Room home with live audio-room listings and room categories/filters.
- Game area and Discover area, adapted to audio-only Chippi Party and without PK Battle.
- Message area with Fans / Following / Friends style lists.
- Profile area with shortcuts to wallet, invite, levels, CP Space, store, agency/host, support, and feedback.

### 2. Room experience
- Live room discovery cards and room entry.
- Host/room identity, room ID copy, seat layout, room announcements/chat, and member interactions.
- Keep all room controls and moderation rules already defined for Chippi Party.

### 3. Profile and social graph
- Editable avatar/photos, display name and styling, gender, birthday, country, and signature.
- Follow / fans / following lists and profile visitor history.
- Profile visitors must show visitor identity and exact visit date/time; do not count the owner viewing their own profile.
- Keep the assigned 7-digit User ID immutable to ordinary users and unique across accounts.
- Gift Wall / received-gift display on profile.

### 4. Wallet, recharge, and gifting
- CC, Diamonds, and USD wallet presentation only.
- Recharge packages and transaction history.
- Gift catalog, gift sending, received-gift history, Gift Wall, and gift inventory.
- Apply Chippi Party's latest economy rules on the trusted backend; do not trust client-side balance changes.

### 5. Invite and rewards
- Unique invitation code, share actions, invite tracking, eligibility rules, reward history, and referral summaries.
- Rewards must be recorded once per eligible invite and protected against self-referral / duplicate claims.

### 6. Wealth, Grade, Charm, and medals
- Separate Wealth / Grade / Charm views with progress, level milestones, rank lists, and unlocked medals.
- Progress must be derived from verified server-side transactions and events, not editable client values.

### 7. Store and Backpack
- Store categories based on the reference: Headwear, Vehicle, Noble/VIP, Background, Bubble, Mic, and profile/room cosmetics.
- Backpack shows owned items, active/expired status, duration, and equip/unequip actions.
- Purchases and ownership must be validated server-side; do not create free fake purchases.

### 8. CP Space
- Couple/relationship space inspired by the reference, with invitations, acceptance, status, and permitted cosmetic privileges.
- This is not PK Battle and must not grant platform or room-admin authority.

### 9. Agency / Host and support entry points
- Profile shortcuts for Agency, Host, online support, and feedback.
- Role dashboards must preserve the established hierarchy and branch-limited USD visibility.

## Delivery sequence

1. Audit existing screens, services, Firestore rules, and server endpoints; remove conflicting video-only leftovers and duplicate placeholder navigation.
2. Build the social/profile foundations: unique User ID support, follow/fans, visitor tracking, and profile Gift Wall.
3. Build wallet/recharge/gift flows using trusted server-side transactions and the established economy.
4. Build invite/referral and Wealth/Grade/Charm/medal progression.
5. Build Store/Backpack inventory and cosmetics.
6. Build CP Space and connect all profile shortcuts.
7. Finish Room/Home/Discover/Message integration and visual polish.
8. Run static analysis and tests, then one consolidated signed Android release build and verify the APK artifact.

## Acceptance standard

A screen is not considered complete merely because it looks like the video. Each action must have a real data source, authorization checks, loading/empty/error states, and a working interaction. No sample balances, fake users, pretend rewards, or client-only privileged operations should be presented as live functionality.
