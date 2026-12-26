# 14. The Village on the Tortoise

**Goal.** Nobody walks behind a friend who drives. And the Behemoth becomes a place to live on.

## Seats
Uses the foundation's seats. E at a vehicle somebody drives, or that stands empty with the driver's place taken: "Ride along".

| | Places |
|---|---|
| Harvester | 3 on the roof |
| Wheel of eyes | 2, on the lower rim |
| Cherub | 3, on its back |
| Serpent (ridden) | 4 in a line behind the rider. Needs no crook. They climb on from its flank at under 12 m/s |
| Leviathan | 6 on the gallery |
| Behemoth | the deck, see below |

Riders look round freely, can use sword, jawbone (on enemies beside them), dye and speak, drop off at any time with the vehicle's speed. They have no thirst in shade as now for drivers. A serpent's rider who throws a turn over 0.8 rad/s for 2 s shakes the last one off: a prank, by the rules, so not with those who opted out.

## The deck
The Behemoth carries a deck of 10 by 7 tiles on its shell with a stair at the back, always there. On it people walk, and build a small village.

**May be built there**: floor is given; wall, window, doorway, roof, bed, shelves, chest, lampstand, watching eye, balm of Gilead, bulwark, trade mast. At most 60 pieces. Same prices, same prompts, ghosts turn with the shell. Nothing else, no streams.

**How it works.** The deck is a small tile grid of its own in shell coordinates: `Deck` in `scripts/sim/deck.gd`, kept in the giant and in the save. It is not part of `Factory`: no power, no streams. Eyes and balm there run on the Behemoth's own fire. Shelves add to the stores only while it stands on the plateau.

**Walking on it.** A person on the deck has their place in shell coordinates (`P.on` = the Behemoth, seat 255, place sent in shell coordinates). Their machine walks them in that frame and carries them with the shell, so on a bad line nobody slides off. Jumping keeps you in the frame until you are over the edge. Then you fall with its speed.

**A bed on the deck** counts as your bed: you wake where the Behemoth is.

**When the Behemoth is mauled** the pieces take no damage. If it is lost, they lie as goods for half their price at the wreck, in the stores. Lifted by the cherub, people on deck stay on.

## Tests
Seat counts, leaving, driver leaves, vehicle lost, vehicle sold. Deck: place, remove, limit, forbidden type, save, wake in its bed, walls block. A client on a bad line walks on a moving deck for 60 s: position in shell coordinates differs from the host's by less than 0.3 m. Lift with people on it. Screenshots: riders on each, a village from afar and from within.
