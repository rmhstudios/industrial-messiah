# 2. Sold into Egypt

**Goal.** Pick up a friend, carry them, throw them, or lay them in a stream and let the factory take them. At the Tower of Babel they are sold for twenty pieces of silver. (Genesis 37:28)

**Approaches.** A physics engine for limp bodies (there is none, and one for this is too much), full ragdoll in Rust (large), **the player as a ballistic point with four new poses** (chosen: throwing already exists as the catapult's `launch`).

## Design

**Lift.** Look at a friend within 2.2 m on foot, E: "Carry NAME". They go over the shoulder (`P.on = -peer`). The carrier walks at 0.7 speed, cannot run, fight, build or dodge. They need free hands: not in a vehicle, not carried themselves. No chains: a carrier cannot be carried.

**Get off.** The one carried breaks free with six presses of jump, and always after 8 s. The prompt says so with a bar. After breaking free nobody can lift them again for 6 s.

**Throw, set down.** LMB throws where the carrier looks: 11 m/s ahead and 6 up, plus the carrier's own speed. They tumble until they land, unhurt. E sets them down one step ahead.

**The stream.** Whoever lands on a running stream lies down in it and floats: the stream moves them at its own speed, round its bends, through partings (the way the look points, else the first exit) and over burrows as a hidden passage. Any movement key stands them up again, after 0.5 s. You may lie down by yourself too: hold kneel on a stream. Machines do not take people: at a machine's mouth they are spat to its side with 5 m/s up.

**The Tower of Babel.** Floating into one sells them. They vanish for 3 s ("*And they sold NAME for twenty pieces of silver.*", with the name of whoever threw or set them down in the last 120 s: "NAME sold NAME …"), 20 talents go to the crew, and they fall from the sky over the trade mast, or home if there is none, from 60 m, tumbling, unhurt, with everything they carried. The same person can be sold for silver once in 120 s, and is spat out in between. Selling yourself works, and is a deed.

**Refusal.** Lifting asks `may_prank`. Lying in a stream by yourself is no prank and is always allowed. Carrying somebody fallen (spec 7) is help and is never refused.

## Numbers
In `Data.CARRY`: reach 2.2, pace 0.7, kicks 6, most 8.0, rest 6.0, throw Vector2(11, 6), silver 20, again 120.0, gone 3.0, height 60.0.

## Who decides
The carrier's machine asks for the lift and shows it at once. The one carried is held by the seat rule. When thrown, **their own machine** flies them, from the start and speed the carrier's machine sends, so both feel instant. Floating and being sold is decided by the floater's machine and checked by the host: a Tower within 6 m.

## Edge cases
Carrier falls, leaves or is hit: both stand. Carried when dying: set down first. Thrown at a wall: slide down it. Thrown off the map or into deep water: the existing limits hold. Host and client on a bad line: `tests/net.sh` ends with nobody attached to anybody who is gone.

## Tests
Lift, refuse when opted out, refuse a second lift, break free at 6 kicks and at 8 s, throw gives the speed above, sale pays once per 120 s and keeps the pack, disconnect of either side frees the other. A real client floats a loop with bends, parting and burrow and is sold. Strips of the four poses looked at.

**Not here.** Carrying raiders, throwing things.
