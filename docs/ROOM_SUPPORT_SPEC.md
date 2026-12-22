# Room Support — Weekly Room Reward Specification

## Approved reward schedule

Room Support is a per-room weekly reward based on the total value of gifts sent inside that room. Each room tracks its own weekly gift total.

| Weekly room gift target | Room Owner reward | Reward for each of 6 admins |
|---:|---:|---:|
| 5,000,000 | 125,000 | 25,000 |
| 10,000,000 | 250,000 | 50,000 |
| 20,000,000 | 500,000 | 100,000 |
| 40,000,000 | 1,000,000 | 200,000 |
| 60,000,000 | 1,500,000 | 300,000 |
| 80,000,000 | 2,000,000 | 400,000 |
| 100,000,000 | 2,500,000 | 500,000 |
| 130,000,000 | 3,250,000 | 650,000 |
| 160,000,000 | 4,000,000 | 800,000 |
| 200,000,000 | 5,000,000 | 1,000,000 |

The rates are 2.5% of the achieved target for the Room Owner and 0.5% for each of six appointed Room Admins. All seven rewards are credited to each person's Main Balance as reward coins. The reward currency must map to the app's authoritative main-balance coin field; clients must never write balances directly.

## Claim window and required admin IDs

- The weekly claim window opens Monday at 00:00 (the moment Sunday ends).
- The claim window closes Monday at 12:00 noon.
- The Room Owner must claim during this 12-hour window. After Monday 12:00, that week's unclaimed reward expires permanently.
- The Room Support screen must show a live countdown to opening/deadline as appropriate.
- During claim, the Room Owner must submit exactly six distinct Admin public User IDs, selected from any six people currently appointed as Admins of that same room.
- All six IDs must resolve to six distinct accounts and must still be appointed Admins of the room at claim time. Missing, duplicate, invalid, non-appointed, or other-room IDs must reject the claim.
- If the room has fewer than six currently appointed Admins, the claim cannot proceed until six eligible Admins exist.
- The Room Owner is the only person who can submit the claim.

## Integrity requirements

- Gifts count only when the trusted gift transaction succeeds and contains the corresponding room ID. Gifts sent outside a room must not count.
- Track weekly totals independently for each room and weekly period.
- The trusted backend must calculate target achievement and reward amounts. Do not trust client-supplied totals, reward values, Owner IDs, Admin IDs, or claim timestamps.
- Claim processing must be atomic and idempotent: a weekly reward can be paid no more than once for a room and period.
- Credit the Room Owner and six selected Admins atomically, and create immutable wallet ledger entries and an audit record for every payout.
- Keep weekly gift aggregation, eligible target, claim status, selected Admin IDs, payout IDs, and timestamps auditable.
- Firestore client rules must deny direct writes to weekly totals, claim records, wallet balances, reward ledgers, and payout records.
- Admins selected for a completed claim are snapshotted at payout; later admin changes must not rewrite historical payout recipients.

## Product decisions still requiring confirmation before production enforcement

- **Timezone confirmed: Asia/Riyadh (Saudi Arabia, UTC+3).** The weekly Monday 00:00–12:00 claim window and countdown must use this timezone, never the device-local clock.
- Confirm whether crossing multiple milestones in one week pays only the highest achieved tier or pays each milestone cumulatively.
- Confirm the exact Main Balance field/currency for Room Support reward coins before enabling wallet credits.


## Milestone payout selection
If a room reaches multiple gift target milestones in the same weekly period, pay **only the reward for the highest achieved milestone**. Do not add rewards from lower milestones together. The reward percentages remain 2.5% for the Room Owner and 0.5% for each of the six selected Room Admins, calculated from that single highest achieved target.
