# Chippi Party Rocket Event

## Rocket milestones
A room's cumulative eligible gift value (CC) advances its rocket event through these milestones:

| Rocket | Trigger threshold | Total reward pool | Highest contributor (40%) | Each of the next 10 (6% each) |
|---|---:|---:|---:|---:|
| 1 | 5,000,000 CC | 200,000 CC | 80,000 CC | 12,000 CC |
| 2 | 10,000,000 CC | 300,000 CC | 120,000 CC | 18,000 CC |
| 3 | 20,000,000 CC | 400,000 CC | 160,000 CC | 24,000 CC |

The 40% winner is the user with the highest cumulative gift contribution to that room's current rocket cycle. The remaining 60% is divided equally among the next 10 highest contributors. Only those 11 contributors receive the reward. If fewer than 11 distinct eligible contributors exist, the event must not silently redistribute or discard shares; the payout policy needs an explicit product decision before production activation.

## App-wide announcement and room entry
- When a milestone is reached, publish a prominent rocket announcement banner at the top of every app board/screen.
- The announcement identifies the room where the rocket fired.
- Tapping the rocket/banner navigates directly into that specific audio room.
- The announcement must be delivered from server-backed event data so users across devices see the same event and cannot spoof a banner or destination.
- Keep the banner visible according to a configurable display duration; the exact duration is a product setting still to be chosen.

## Integrity and settlement requirements
- Count only successfully settled gifts sent to the room during the relevant rocket cycle; do not count failed, duplicate, refunded, or replayed gift requests.
- Calculate contributor totals and determine the top 11 on the trusted backend, not in the Android client.
- Settle each rocket milestone exactly once using a transaction/idempotency key. Concurrent gifts crossing a threshold must not trigger duplicate rockets or duplicate rewards.
- Credit CC rewards through the trusted wallet ledger and record an auditable reward transaction for every recipient.
- Preserve the room ID, rocket number, trigger total, contributor ranking, gift totals, reward amounts, and settlement timestamp in the event record.
- A tie for the highest contribution or the 11th position must use a deterministic rule. Proposed default: earlier timestamp at which the tied contribution total was reached ranks first; confirm before production.
- Never allow the client to write reward balances or mark an event as paid.

## Release gates / decisions
- Confirm whether the 10,000,000 CC and 20,000,000 CC thresholds mean cumulative room gift totals for the second and third milestones, or additional new gift totals after the previous rocket. Current wording treats them as cumulative thresholds.
- Confirm the behavior when fewer than 11 distinct users contribute.
- Confirm tie-break rule and banner display duration.
- Deploy backend settlement and global announcement delivery only after emulator tests cover concurrent threshold crossing, duplicate requests, ties, insufficient contributor count, and wallet-ledger idempotency.
