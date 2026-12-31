# Game design

**One garden, one number, no end.** The manna you have ever taken sits at the top of the screen from the first hour on, and it only climbs. It makes your rank. The model is *How They Built the Pyramids*: a huge visible goal, tiny first steps, and each new tool making the last hour's work look quaint. The last rank is a milestone, not an ending: steps come after it for ever, and each makes the market a little deeper.

**Fields recover.** An emptied field fills up again in `Data.REGROW` seconds, `STORM_GROW` times faster in a storm. So a field is something to come back to, not to use up. One field cannot feed a big factory, which is why the next charter still matters.

## The loop

1. Pitch a cottage on the rock where you landed. Nothing else stands in this garden.
2. Carry manna by hand. It is slow on purpose, so the first machine feels like a miracle.
3. Sell, research, automate the step that hurts most.
4. Success raises the threat: digging draws serpents, and angers the house whose field it is.
5. A new prophecy rank opens a field, a machine or a problem.

There are 17 ranks from *Dust of the Ground* to *Keeper of Eden*. They unlock by share of the garden's manna taken (`Data.PROPHECIES`), early ones minutes apart, late ones hours apart.

## The first half hour

`Data` holds the guide: 33 steps, one new idea each, in the order a player needs them. Hands, selling, first miner, stream, fire, power, then refining, assembling, and at last a serpent.

- A step names the goal and marks the place in the world and on the radar. It does not list keys the player has used before.
- A gauge appears when it first matters.
- Nothing waits for the guide. Whoever runs ahead skips the steps already done.
- A new port keeps back goods that buildings are made of (`Data.port_keep`), so nobody ships away the parts for the next step by accident.
- `tests/play.sh` plays all of it with real keys. It should take 30 to 35 minutes.

## Getting better

Whatever does work of its own has higher tiers, raised where it stands with the trowel (`scripts/tiers.gd`, design 31 in `docs/superpowers/specs`). Goods have none. Each kind grows in what it is short of: miners give more out of the same vein, works run quicker for much more power, stores hold more, flowers and fires give more power, eyes and bows choose at the third tier between far and fierce. More of the first tier stays the cheaper way, and a higher one saves ground, room, streams and fuel.

## Fertile land

Ground differs in how fast manna is dug from it (`Data.FERTILE`, grades Stony, Lean, Good, Rich), not in how much it holds or how fast it grows back. The First Meadow is Good all over. The other fields are poor, but Rich beside the rock on their near side, so where a spire stands matters and a field has a place worth holding. Fertile ground is also louder to serpents.

## The deeps

Regions of deep grass, marked on map and radar. A ram's horn planted there always calls a serpent, which is the way to ride one. Anywhere else it draws serpents away from the harvesters.

## Lost harvesters

Five wrecks smoke in the hills, 300 to 820 m from the landing (`Data.WRECKS`). Drive up, hook one on, tow it home. Near the stores it is taken apart: its old manna counts toward your rank, and the parts are yours. The first needs only a harvester and carries a new player from rank 1 to rank 2, where four identical trips used to be. The others hold what the factory cannot make yet, so exploring always pays in manna and parts.

The drag is slow (6.5 m/s) and as loud as digging, and the serpent comes for the harvester, not the wreck. Letting go of the cable keeps the harvester fast. What you leave behind waits where it lies.

## Pillars and how they are served

| Pillar | Mechanics |
|---|---|
| Hands first, then machines | Sifter, driveable harvester, autopilot. Streams, refiner's fires, refineries, craftsmen's halls, Tower of Babel |
| The garden is alive | Machines and running rouse serpents. Rock is safe. Broken steps are silent. Serpents can be fled, killed, fed in pits, ridden. The giant harvesters wake the old one: call the one cherub in time. The leviathan dies of one strike, the behemoth limps home |
| People want what you have | Four houses with their own raid mix, two fields each. Each thinks of the crew somewhere between sworn enemy and ally, and that decides what it sends. Digging on its land lowers it, contracts and gifts raise it and cost its rival, so nobody has more than two allies |
| A low price is an errand, not a wait | From rank 2 on merchants are camped somewhere in the garden. Bring them 20 of one thing and its price rises at once, up to 125 % of its value. Then they move on, and never take the same thing twice in a row, so nobody lives off one product. Waiting works as well, and nobody has to go |
| A famine can be foretold | From rank 3 on whoever wakes in bed is sometimes told a dream with a riddle for each of two goods. For seven years of two minutes the houses pay 40 % for them, for seven more three times their value. Granaries and reading dreams pay, and whoever does neither loses next to nothing |
| Home is what you build | Cottage, then floors, walls, windows, doors and roofs, or a whole room at once. Rooms keep the storm and the sun out. A bed is where you wake. Shelves and granaries are your stores, a mast brings the buyers |
| Nobody has to walk behind | Whatever one of you drives or flies takes friends along, with their hands free: they fight, look and leap off when they like, and keep its speed. On a serpent it is a game: hold it back so that they can climb on, turn hard for long and the last one flies off |
| Home can walk | The Behemoth bears a deck with room for a small village: walls, a roof, a bed, shelves, chests, watching eyes. You walk about on it while it drives or hangs from the cherub, fall and wake there. It is no fortress: only 60 pieces, no streams and no works. If the Behemoth is lost, half the price of the village comes back |
| Wings are a skill | The silver dove from rank 5 and the great eagle from rank 9 do not hang in the air as the wheel of eyes does. Beating costs breath, gliding gives it back, a stoop buys speed with height, and air rises over windward slopes and over the crew's own fires: a factory that smokes carries its people into the sky. Slow or careless flying costs height and nothing else |
| Freight has a road | Golden tracks, stops, signal lamps, and chariots of fire that go by orders. Fast over distance, no faster than streams near home. They do not stop for friends. A serpent's bite makes the fire burn low for a minute, and whoever rides is neither hurt nor swallowed: only on foot are they its prey. A chariot that goes to and fro in a dead end keeps all others out of it, so give a stop a loop. Where several wait for each other in a ring, one goes up by a whirlwind and passes over them |
| Handwork has an end | From rank 9 on servants of clay do what was done by hand until then: they empty and fill chests, lay plans, raise rubble and restock the defences near their house. They want water, and somebody has to say what they do. Slow and few, so streams still carry the factory |
| Moving is a skill | From the start, for everybody, without a limit of speed. What you win you keep: hops timed by hand, turns in the air, slides, three dashes, ramps to glide along, walls to run along, ledges to climb. Simply running is as easy as it was. Steep land is a road for whoever knows how, and serpents hear every fast foot on open ground, but none on a wall, a ramp or a cord. Burdened, bound or thirsty you walk, jump and climb |
| A cord beats a path | Scarlet cords, from the start (Joshua 2:18). A post ties itself to the nearest one within 80 m that it sees, four cords to a post, and anybody unties and ties them by hand. Hold on anywhere, from a leap or out of the water too: 14 m/s, or as fast as you came, more downhill. It goes over from cord to cord the way you look, and keeps your speed when you let go. Machines in the way throw you off, so lead it over them. A raid that breaks a post breaks the road |
| Work has a place | Reading is free everywhere, doing needs its station: learning at the scriptorium, harvesters at an ark, wheels of eyes and giants at a landing flower, personal gear at a carpenter's shop. Materials always come out of the stores, stations need no power and nothing can break them, so nobody is ever locked out. `Sim._at` is the one check |
| Good work is done once | A tablet keeps a part of what you built, up to 1024 pieces, and lays it again anywhere, turned or mirrored, for the price of its pieces, with their tiers, lower where they are not learned or cannot be paid. Within 20 s all of it can be taken back. Only its carver or the host erases one, and everybody reads who did. As text it goes to friends in other gardens |
| The factory keeps a law | Up to ten rules for the whole crew, each one sentence out of menus: when a good is over or under a number, when power is short, at night, in a raid, let something rest. Ten and no more, so that each is a choice. They only ever stop machines, none is made faster, and everybody reads on two tables of stone who carved which |
| A stone can break, a pattern cannot | The list belongs to the crew, and anyone can lay from it without the stone. Whoever carries the stone holds the pattern in their hands and can give it to a friend |
| Clumsy is funny, not costly | A blow or a hard landing breaks the stone in your hands, and all read by whom. Five seconds on your knees carve it again |
| Damage is a chore, not a loss | Raiders and serpents break walls and machines, never a bunk or what is in your stores. Rubble marks what stood there, and mending raises it again for half its price |
| Fighting is timing | Halos stop fast cuts. A held, slow blade gets through. Late guards parry. A dash dodges. The jawbone of an ass hardly hurts, it throws: a wall or a machine in the way does the harm, and takes none. A late guard turns it upon whoever swung it |
| A weapon is a way to fight | The part `arms`: sword, Gideon's sword, Abishai's spear, rock breaker and Rahab's Fang, five tiers each, made and raised at the carpenter's shop. Damage a second is within a tenth, what differs is reach, risk and the answer to a halo. Imbuements from spoils move between weapons. The patterns lie in the strongholds |
| Not every trouble wants a sword | Four plagues from rank 4 on, each with an omen, its own harm and its own answer. They break and take nothing, and whoever did most against one wears a wreath. Frogs stop the stream they sit on: carry them to the water or over the edge, or set one on a friend's head. Locusts eat what the wind flowers, sunflowers and dew lilies give: smoke, a ram's horn or a blade drives them off. Blood spoils the water: bitter wood heals the three springs, and any tree has it. The darkness puts out every lampstand, and seven that burn near home end it: light them again by hand, or set up new ones. One further off gives light and nothing else: it is not marked and earns no wreath |
| Goods can become a moment | An altar takes glass, fuel, canned manna and steel, and one of you calls a wonder out in the field: a dry road through a river, a longer day, a spring, a cloud that shades and hides everybody. Each once a day, so that it stays an event, and none makes the campaign shorter |
| Nobody gets stuck | Dismantling refunds everything. The hand press in the cottage makes plates, wire and gears out of ore. A trade mast sells basics at four times value. Dying costs time, not progress |
| You wear the garden | Hold a key over any colour, a lily, the evening, a friend, and the robe takes it when you let go or click. It costs nothing and does nothing else. Only colours the painting bears: no pure white, no black, nothing glaring. The linen takes a paler wash of it, so you see it on your own sleeves. Skin, faces and lights keep theirs |
| What you name is yours | Whoever first meets a kind of beast names it for the whole crew. A tame one follows and helps a little, and none is needed |
| Bring friends | More people means a bigger garden, dearer research, larger raids. Anyone may join or leave at any time. A friend can be carried, thrown, laid in a stream and sold at the Tower of Babel, struck with the jawbone, or belled from behind. It costs them seconds, never progress. After a prank nobody can lift, strike or run them over or shake them off a serpent for 6 s, and with every further one within a minute for twice as long, up to 96 s. Everybody reads who did it, of bells only when they come off. A serpent swallows before it bites: wound it, sound a horn, or ride it and kneel. Whoever falls can be carried home and called forth with the whole pack, or raised where they lie with half. Alone all is as before |
| Bells call | They ring with every step, and in the grass serpents hear them. Only who takes part in pranks can be belled, and nobody tells them: they come off after two seconds on their knees. A serpent the bells have called leaves everyone a quarter of their life. A crew that wants a serpent sends somebody with bells into the grass, on their own back if nobody else will |

## To dress it or to subdue it

"And the LORD God took the man, and put him into the garden of Eden to dress it and to keep it" (Genesis 2:15). "Be fruitful, and multiply, and replenish the earth, and subdue it" (Genesis 1:28). Both are commanded, and both win. Smoke, digging and the manna that is taken let the land wither, place by place. An olive grove heals it within 26 m, in ten minutes from dead to alive. What the land does goes by how much of it lives where a thing stands (`Data.LAND`):

| | Living, over 0.65 | Withered, under 0.25 |
|---|---|---|
| Crafting machines | 6 % more comes out of the same goods | 12 % faster |
| Dew lilies, wind flowers | 20 % more | 20 % less |
| Fields, vines, bees, flocks | Bear | Nothing |
| Fields | Grow back 25 % faster | |
| Streams | | Thorns, half as fast under each |
| People | Water lasts, wounds heal slowly | By day thirst as in full sun, in the shade too |
| Shrines | | Half of their pilgrims stay away |

From 0.65 down to 0.45 the gifts of living land fade, from there to 0.25 those of withered land come in. No place has both.

**Thorns** grow over a stream about once in four minutes for every hundred streams on withered land, never over more than 6 % of them. One blow with anything clears one, the jawbone three, and a balm of Gilead those in its reach. None grows near a grove or under a roof, nor on the seventh day.

**Milk and honey** is what only the first way has. Wheat, vines, bees and flocks (`Data.FARM`) go by the life of the land alone, by neither power nor faith, so a green base has something to build that a smoky one cannot. They begin with a visit by hand and a full pack, and end with streams in and out. Bees want blossoms near them and fields want bees, so the pieces belong together. What they bear sells, and at the feast table it is for people: bread, wine and honey make everybody at the table swifter and stronger (`Data.FEAST`), longer for each further guest and never anything for a machine.

Neither way is the right one, and nobody is told off for either. Whoever dresses the garden pays in water, room and patience, whoever subdues it walks about with a blade. A crew can do both: groves at the shrines, smoke at the smelters. `tests/balance.sh` plays both ways for every crew and fails when one takes over 12 % longer than the other.

## The beasts

"And whatsoever Adam called every living creature, that was the name thereof" (Genesis 2:19). Eight kinds of beasts live where the land lives, in small groups, away from machines and out of sight when they come. Whoever withers the land round their home sees them only further out. They run from whoever runs, and nobody can hurt them.

**The first one comes by itself.** As long as no kind has a name one of them, never the lion, comes to somebody who stands or walks in the open, stops 4 m from them, looks at them and is afraid of no step of theirs: "and brought them unto Adam to see what he would call them". One at a time in the whole world, by day, and not in a raid, in a game or while a question is asked. When they walk away it stays behind, and a while later another comes. Nothing is said about it, neither in the guide nor in a message.

**Naming.** Whoever first meets a kind without running is asked for its name, and has 40 s to find it. A friend who asks meanwhile reads who is at it. The name then holds for everybody: in prompts, messages, the chronicle, on the map and on the page *Beasts*, with who gave it and when. The chief can put it right there or take it away. Then nobody is said to have given it, and the chronicle has the new name in its old evenings as well, or loses the line. No name may contain the name of somebody who stays out of pranks as a word, however it is written and also while they are away.

**Taming.** Three seconds on your knees beside one that has a name, with five raw manna in the pack, and it follows you. One for each person. It comes along on foot and over a friend's shoulder, waits while you ride, sit or lie fallen, sleeps beside your bed, and leaves and comes back with you. Each kind helps in its own way (`Data.HELPS`):

| In code | What it does for its person |
|---|---|
| `ass` | Carries 60 more |
| `dove` | Shows the richest manna within 150 m when you kneel |
| `raven` | Cries 8 s before a serpent rises within 120 m of you |
| `fox` | Brings 3 ore every 5 minutes on open land, later sometimes gears |
| `hart` | You run 12 % faster beside it |
| `hare` | Hears a raid 60 s before its horn |
| `lamb` | Mends 3 health a second while you stand still beside it |
| `lion` | Raiders within 8 m of you lose their first blow |

**The words in the first column never stand on screen.** Until somebody has given it a name, a kind is "a beast without a name". So the name on screen is a joke the crew made itself, and the game never spoils it by saying what the thing really is.

A world's very first beast does not come to anybody in a plague, whose picture it would take. Once one has a name, all others are met as ever. Wild ones flee the locusts as they flee fire. The rest goes on, in the darkness as well, where a beast is seen no farther than anything else.

On the seventh day they live as on any other. Only the fox does not search, and goes on where it was. While somebody plays a game their beast waits where they were called away from: beside them it would tell where they hide. Nobody names or tames one during a game.

None of them is needed, and none makes a crew much faster: with an ass for everybody from the first minute on, every campaign still takes over 30 hours (`tests/balance.sh all ass=1`).

## Raids

No clock sends anybody. Every house has one relationship with the crew, `Sim.rep` from -100 to 100, and each decision moves it once (`Data.BONDS`). Friends and allies send nobody, neutral houses parties, hostile ones raids as well, and a sworn enemy raids sooner and with more. **How it stands says what may come, a second number says when:** whatever lowers the relationship also stirs that house up (`Data.WRATH`), and only when that is full does it come. Players are not shown it. Whoever builds, plans or trades at home is left alone, even by a sworn enemy.

Two pairs of rivals keep it at two allies: next to a friend its rival is neutral at most, in whatever order things happen (`Wrath.move`). Gifts double for each further one to the same house and fall back a step an hour, so talents alone do not buy peace for good.

- **A party** comes to where they were angered, for a load you dug, a charter, a giant set down or a lost harvester on your cable, at any rank and at most once in five minutes. It wants the harvester, not you: chains hold it for three minutes, then its load is gone. Drive off before they are there, fell them, or give it up. The very first are two. The map rings every field in the colour of the house whose land it is, and the market says how each of them stands with you.
- **A raid** comes for the base when a hostile house has had enough, from rank 3 on and at most once in half an hour, 20 minutes for a sworn enemy. The first follows four minutes after rank 3, from whoever likes the crew least, though nobody may be hostile: it is the lesson. The more friends stand at the walls, the more come in a second wave. An empty base meets what it always met.

At rank 3 a raid is three or four people. In your first one nobody has a halo, because nothing has asked for the slow blade yet. `Data.raid_size` sets the curve. `tests/raid.sh` sends two fighters who are alone with an up-to-date sword: one only runs up and swings, wins the first raid and loses most from rank 5 on. The other guards and parries, and wins four of five.

## Held ground

Some of the ground you want is somebody's already. Whoever wants it goes there when they are ready, so this is a fight you choose, and the only one before rank 3 that you can.

- **Squatters** sit on four of the seven veins at home, one to three raiders each. The three nearest veins are free, so the first machines go up as ever.
- **Strongholds** stand on the rocks beside the first three fields that need a charter. How many are in one hangs on the field and not on you, so they grow easier. Further people bring more of them out.
- **They wait.** Nobody comes after you from there, they see 26 m, and on tiptoe you come within 12 m. Fell them all, hold {use} at the banner for three seconds, and the ground is yours, with what lay in the camp.
- **It stays yours while something of yours stands on it.** Left empty for 20 minutes, it is held again. The camp has nothing more to give then.

Who falls may leave a broken blade, a shroud, a quill, an ember or a seal. Which one hangs on who it was, and that on whose land you fight. They sell for next to nothing.

## The chronicle and the goat

At dusk the garden says who did what that day, at most four lines, in King James words. What was foolish together weighs most: a stream removed and the fires cold, a horn sounded and a harvester eaten.

After a disaster (a raid lost, eight buildings within two minutes, a giant lost) the crew votes who shall bear it. Never during a raid, because the question would take the digits from somebody fighting: a raid that was lost or saw a disaster brings one question when it is over. Elsewhere five minutes lie between two.

Whoever is chosen wears horns until the next raid is over, an hour at most. Raiders want them first, they are hurt a quarter less and hit a quarter harder. So blame is a job, and whoever still stands at the end is cleared in the chronicle.

It is a prank, so everybody reads who voted for whom, nobody loses progress, and the host or anyone for themselves can stay out of it.

## Ships of Tarshish

"For the king had at sea a navy of Tharshish with the navy of Hiram." Every garden used to be alone. A harbour lets friends who cannot play on the same evening do something for each other: one loads what they have too much of, the other finds a ship at the quay.

- **It is an offer, not a parcel.** The other crew may agree, haggle or send it back. A gift is an offer that asks for nothing.
- **It never costs the game its length.** Goods of friends come ashore at a pace that fits the rank, and are of use for building but not for money.
- **Nobody is a stranger.** There is no list of gardens and no market for all. Whoever has the code is a friend.

## The multitude

- Ten pilgrims live at every shrine, up to 240 are seen. They walk about, talk, sit, and sing at dusk with lights in their hands. When raiders or serpents come near they hide.
- Deeds impress them: a champion struck down or most raiders in a raid, a serpent ridden or called, a blow turned aside before their eyes, a rank, ten pots of manna at a shrine, and a little a plague that was answered. Selling a friend or bearing the blame does the opposite.
- Whoever impressed them most has up to fifty of them behind them for 12 minutes. They copy what they see: kneel, lie down, jump, creep, in a wave from the first row to the last. They also carry home what their leader gathers, to stores on the ground, all but as much raw manna as a beast asks for. When their leader climbs onto the deck of a giant they wait below.
- In a plague of darkness they stand where they are and do not sing. Frogs and locusts do not trouble them.
- All of it fades by half in 20 minutes, and nobody can hoard it, so another can always come first.

Nothing on screen says whom they follow or why. The crew has to find that out.

## The tree

- One tree stands near the landing, and every rank ripens one fruit on it.
- The fruit gives everybody one gift for good. What it is can be read beside it. None comes a second time before all eight have come.
- It also brings one curse for 20 minutes, which slows the crew, forbids it to run, fly or wear a halo, or only turns all robes to fig leaves. Nothing is ever taken away.
- Any one person decides that for all, and everybody reads who did eat.
- The host may keep the tree for himself.
- Nothing in the guide speaks of curses. Whoever bites finds out.

## The seventh day

- **The question.** At dawn of every seventh day the crew votes whether it rests. The question itself says what that costs and gives, for nobody has read this page. A tie works on, and so does a crew that says nothing. Nobody is asked in the middle of a raid or a plague.
- **The rest.** Five minutes in which whatever works by itself stands still, and everything that threatens or presses with it. So the land rests, too: nothing smokes, no thorn grows, and groves heal. Chariots halt where they are, and one in the air comes down first. Building and research go on. All clocks go on afterwards where they stood. "Work on" ends it early, by another vote.
- **The blessing.** Whoever rests to the end has machines that run 8 % faster until the next seventh day. It is meant to make up for the rest, not to pay for it, see `docs/BALANCE.md`.
- **Serpent race.** Young serpents, eight gates round the plateau. Alone you race your own best time.
- **Harvester derby.** Borrowed harvesters in a ring that shrinks. Alone you meet three that drive by themselves.
- **Hide and seek** near the cottage, for two or more. Nothing on the seeker's screen gives anybody away, and seekers have only their own eyes: no view from above or behind. What they had chosen comes back after the game.
- **The wreath.** Winners wear one until the next seventh day, and so does whoever did most against a plague. It does nothing else.

Nothing in a game is anybody's own, so nothing can be lost in one. Whoever joins takes part in pranks for as long as it lasts, unless the host has switched them off.

## The flood

"And the rain was upon the earth forty days and forty nights" (Genesis 7:12). The last thing a crew builds in its garden is the end of it. Nobody has to: a finished world goes on for as long as they like.

- **The table.** After the last rank a stone table stands beside the tree. It asks everybody who is there, and it rains only when all of them say yes. Silence is no, and a no still counts when whoever said it goes. The question says who asks and what it costs, and after a no the table rests for 5 minutes. Before the first drop the world is kept as "NAME before the flood", and everybody reads under which name and with whom: whoever runs the world can open it, a guest cannot.
- **On a server** nobody drowns behind their back what others have built. Whoever has played in this garden for an hour or more in all and was there within the last 7 days has to be there and agree, or the question is not put, and whoever asks reads who is missing. So a crew that somebody has left for good waits a week. When all of them have been away for that long, strangers alone still cannot let it rain: somebody with that hour has to be there, however long ago it was. Where somebody plays on the machine that runs the world they are always asked themselves, and alone one voice is enough.
- **The gopher ark** is laid down near home and wants three storeys: plates and frames, glass and motors, then pots of manna, cores and living water. The crew has 20 minutes.
- **The water** takes the low grass at 8 minutes, the plateau at 14 and the hills in the last two. What is under it stands still. Raids and plagues stay away, people swim, and nobody drowns.
- **Eight places** for everything a crew owns: a kind of beast that has a name, a building nobody can make yet over there, a psalm, a gift of the tree, a tablet, goods, pilgrims, gear. Six with one storey, seven with two, three on a raft without any. Everybody may take out what another put in. That argument is what the whole thing is for.
- **Nobody is left behind.** Whoever is still in the water when the door shuts sits aboard a moment later, and everybody reads who it was.
- **The hold.** Rain on wood, dark, a dove, a leaf, light. Then the crew chooses one of three covenants, which depend on the seed.
- **The next garden** has 1.7 times the manna, and raids there are 35 % larger, of raiders who take and deal 35 % more. The covenant holds there for good, and everybody wears what they wore.

| Covenant | What it changes |
|---|---|
| Long summer | Days three times as long, nights as before, no storms |
| The narrow way | Streams cost double, golden tracks and chariots half |
| Giants in the earth | Old serpents roam from the first day, their scales bring double |
| The full ear | Fields twice as rich and half as many |
| Swords into plowshares | No raids. Markets pay a tenth less |
| Every man under his vine | Land and fields heal twice as fast. Withered machines gain nothing |
| Tongues of fire | Machines a fifth faster, power a third dearer |
| The first garden | Nothing. The world as it was |

A covenant changes how a crew plays, not how long: see `docs/BALANCE.md`. One that everybody or nobody would take is a mistake in its number.

## Tone

Deadpan scripture. The prophecy is about throughput, and nobody in the game finds that odd. The garden is beautiful in earnest, the factory is earnest about ruining it. Text is short and never explains the joke. Quotes are King James wording. God is never shown, and nobody says who the messiah is.

## Secrets (spoilers)

Walk with broken steps for a minute. Kneel to the duck. Find the pyramid, the box and the monkey. Die ten times. Enter an old code. Arrive with a famous name. Stand on the highest rock at midnight. After the last rank, go and look beside the tree: there stands a stone table that was not there before.
