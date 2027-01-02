class_name Rows
## The places in the lists that go over the line or into what the host tells: `row[Rows.Crew.NAME]`. Values, order and bytes are those of the lists, so a new field goes to the end.

## A thing that moves: `Sim.views.ent_snapshot`, `Wire.pack_ents`.
enum Ent {
	ID,
	KIND,
	SUB,
	X,        ## metres
	Z,        ## metres
	YAW,      ## radians
	STATE,
	T,        ## seconds in that state
	HEALTH,   ## share of the full one, 0 to 1
	DRIVER,   ## peer, 0 is nobody
	HOPPER,
	HIGH,     ## metres. Of a harvester that waits for its airlifter a countdown, see `ent_snapshot`
	FLAG,     ## digs (harvester), has no heart (enemy), else: rogue
	HOUSE,
	AUTO,
}

## A person who moves: `Sim.views.player_snapshot`, `Wire.pack_people`.
enum Person {
	PEER,
	POS,         ## Vector3. On the deck of a hull it counts from the hull, as `YAW` and `LOOK` do
	YAW,         ## radians
	PITCH,       ## radians
	ANIM,
	VEHICLE,     ## id, 0 is none
	WORM,        ## id, 0 is none
	DEAD,
	SHIELD,      ## the halo is up
	STAMP,       ## seconds on the clock of their own machine
	STEER,       ## Vector3, where what they steer is
	STEER_YAW,   ## radians
	LOOK,        ## radians, where the eyes go
	ON,          ## what holds or carries them, see `Sim.P.on`
	SEAT,
	ARM,         ## weapon in hand, see `Arms.byte`
	ONLY,        ## what only that weapon does, or a sign
}

## One of the crew in the state of the world: `players` of `Sim.views.slow_state`, read with `World.stat`.
enum Crew {
	PEER,
	NAME,
	HP,
	PACK,      ## item -> count
	DEAD,      ## seconds left until they rise, 0 while alive
	SHIELD,    ## what the halo still takes
	SPARE,     ## always 100.0: a free place
	SEQ,       ## number of their last request that the host has handled
	PRESS,     ## item the hand press works on, "" is none
	PRESS_T,   ## seconds left
	FAIR,      ## takes part in pranks
}

## What a player sees of themselves: message `me`, `Sim.views.me`. The same order as `Crew` from `HP` to `SEQ`.
enum Me {
	HP,
	PACK,
	DEAD,     ## seconds
	SHIELD,
	SPARE,
	SEQ,
}

## The word of where somebody is: `Net.send_state`, `Wire.stands`, `Net._apply_state`.
enum Stands {
	POS,           ## Vector3. On a deck this, `YAW` and `LOOK` count from the hull
	YAW,           ## radians
	PITCH,         ## radians
	ANIM,
	FLAGS,         ## bits: run, sneak, block, -, moving, mining, dodge
	VEHICLE_POS,   ## Vector2
	VEHICLE_Y,     ## metres
	VEHICLE_YAW,   ## radians
	DIG,
	TIME,          ## seconds on the clock of their own machine
	STEERED,       ## id of the vehicle or worm being steered
	LOOK,          ## radians, where the eyes go
	DECK,          ## the Behemoth on whose deck they walk, 0 is none
	ARM,           ## `Arms.byte`
	ONLY,
}

## A building: message `badd`, `World.placed`.
enum Built {
	ID,
	TYPE,
	POS,      ## tile
	ROT,      ## quarter turns
	HP,
	RECIPE,   ## "" is none
	FILTER,   ## "" is none
}

## What has changed about a building: message `bupd`.
enum Changed {
	ID,
	ROT,
	HP,
	RECIPE,
	FILTER,
	PEER,   ## who changed it, 0 is nobody
	SEQ,    ## number of their request, 0 if nobody
}

## A piece that has come on the back of the Behemoth: message `dadd`.
enum DeckAdded {
	ID,
	TYPE,
	POS,    ## tile
	ROT,
	PEER,   ## who built it
	SEQ,    ## number of their request
	TIER,
}

## A piece among all that stand there: `Deck.rows`.
enum DeckPiece {
	ID,
	TYPE,
	POS,     ## tile
	ROT,
	CHEST,   ## item -> count
	TIER,
}

## A blow that reaches you: message `strike`, `World.struck`. `NAME` and `ACT` only from a captain.
enum Strike {
	AMOUNT,
	FROM,    ## Vector2
	MELEE,
	BY,      ## id of who struck, 0 is nothing that can be looked for
	REACH,   ## metres
	TIME,    ## seconds on the host's clock
	NAME,    ## which captain
	ACT,     ## what he does
}

## The name of a kind of beast: message `named`.
enum Named {
	KIND,
	NAME,    ## "" takes it away
	BY,      ## who has just done it
	NAMER,   ## who gave the name first
	DAY,     ## the day it was given
}

## What a captain does: message `captain`.
enum Captain {
	ID,
	ACT,
	X,         ## metres
	Z,         ## metres
	YAW,       ## radians
	SECONDS,   ## how long ago it began
	WHOM,      ## peer
}

## A captain as who joins is told of him, in the state of the part `captains`: who he is, then the fields of `Captain`.
enum CaptainState {
	WHO,
	ID,
	ACT,
	X,
	Z,
	YAW,
	SECONDS,
	WHOM,
}

## The crooked serpent: message `serpent`.
enum SerpentWord {
	ACT,
	GONE,    ## metres its head has gone along the ring
	X,       ## metres, where it goes
	Z,
	RING,    ## metres
	SINCE,   ## seconds
	WHOM,    ## peer
}

## The head of a tablet: message `tablets`, `Tablets.heads`.
enum Tablet {
	ID,
	NAME,
	BY,
	WIDE,        ## tiles
	DEEP,        ## tiles
	PIECES,
	WHOLE,
	HOLDER,      ## peer, 0 is nobody
	MAY_ERASE,   ## for whom it is told
}

## A pin on the map: message `pins`.
enum Pin {
	ID,     ## below 0: the host has not numbered it yet
	AT,     ## Vector2
	NAME,
	SIGN,
	OWN,    ## only its owner sees it
	WHO,    ## name
	MINE,
}

## A task: message `tasks`.
enum Task {
	ID,        ## below 0: the host has not numbered it yet
	TEXT,
	AT,        ## Vector2 or null
	BY,        ## name
	ON,        ## names of those who have taken it on
	MINE,      ## you are one of them
	DONE,      ## when, 0.0 while open
	DONE_BY,   ## name
}

## A keep in the state of the part `keep`.
enum KeepState {
	INDEX,     ## in `Keeps.IDS`
	FLAGS,     ## bits of `KeepRules`
	BANDED,    ## bit for each chamber whose band is out
	CLEARED,   ## bit for each chamber that is cleared
	CASKETS,   ## bit for each chamber whose casket is open
	LIVING,    ## how many live in it
	CAPTAIN,   ## asleep, waking, fighting or down: `SLEEPS` to `DOWN` of `KeepRules`
}

## A band of raiders in the state of the part `wrath`.
enum BandState {
	ID,
	KIND,
	HOUSE,
	X,       ## metres
	Z,       ## metres
	LIVE,    ## how many live
	AFTER,   ## id of what they are after
}
