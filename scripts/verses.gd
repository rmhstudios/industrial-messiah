class_name Verses
## What the chronicle says, in the words of the King James Bible or as if it were. A new happening gets a row here, or a place in
## QUIET, see `test_verses`.
## {who}: who did it. {other}: the second name, the last thing told. {what}: the thing. {n}: how often. {day}: the ordinal.
## Every row has a wording without a name and without a number, for when there is none. {what} may be one thing or many, with an article or
## without ("the shelves", "frogs", "Refining"), so no "was" and no "it" leans on it. Read a new line aloud with all it can be filled with.

## key -> [weight, wordings]. Weight 0: never chosen at dusk, only said by `Chronicles.tell`. A row with a reference behind it has a
## line with words from there, letter for letter and comma for comma, see `test_wordings`. Never "improve" those.
const ROWS := {
	starved = [100, ["And it came to pass in the {day} day, that {who} removed the stream, and the fires went cold.", "And {who} took away the water, and knew not what drank thereof; and the hearths were still.", "Then said the fires one to another, Where is our bread? For {who} had taken it away.", "And the fires went out, and every man looked upon his neighbour."]],
	horn_eaten = [100, ["And {who} sounded the ram's horn, and the serpent hearkened; and it had respect unto the harvester.", "And {who} called, and he that was called came hungry.", "There was a horn, and there was a serpent, and there was a harvester; and the horn remained, and the serpent also."]],
	ate = [100, ["And {who} did eat, and {what} came upon them all.", "And {who} saw that the fruit was pleasant to the eyes; and they that ate not paid also.", "And they said unto {who}, What is this that thou hast done unto us?", "And the fruit was good for food, and the price thereof was told them afterward."]],   # Judg 15:11
	vision = [55, ["And {who} kneeled down in the night, and saw visions; and the thing was true.", "And there was a light in the field, and {who} turned aside to see it.", "And {who} was a great while upon the ground, and arose, and told the thing.", "Where there is no vision, the people perish; but {who} had seen one.", "And there was a light in the field by night, and it told the truth."]],   # Prov 29:18
	wall = [70, ["And {who} smote the wall, and the wall fell down flat.", "And the wall stood upon clay, and {who} knew it.", "And there was a sound of stones; and {who} went up straight before them.", "And one stretch of the wall stood upon clay, and it fell down flat."]],   # Josh 6:20
	flood = [90, ["And the rain was upon the earth forty days and forty nights.", "And {who} said, It will be but a shower.", "And the waters prevailed, and the cottage was a boat, and not a good one."]],   # Gen 7:12
	giant_lost = [70, ["And {what} went down into the deep grass, and came not up.", "And they mourned for {what} many days, for the price thereof was great.", "How are the mighty fallen in the midst of the battle!"]],   # 2 Sam 1:25
	friend_sold = [65, ["And {who} sold {other} for twenty pieces of silver, and thought it a fair price.", "And {other} was brought down to the Tower; and {who} counted the silver twice.", "And {who} knew not {other}, for there was silver in the matter.", "And one was sold that had come to supper as a friend."]],
	named = [60, ["And {who} called it {other}; and that was the name thereof.", "And the beast was brought unto {who}, and answered to {other} ever after, having no choice.", "And {who} looked upon it and said, {other}. And no man could unsay it.", "And the beast received a name, and went on eating.", "Therefore is the name of it called {other}; and nobody asked the beast."]],
	offering = [45, ["And in the {day} day {who} brought the last of the offering, and it was enough.", "And {who} laid the work of their hands upon the table, and nothing was wanting.", "And the offering was made whole, and they went away with empty carts and a glad heart."]],
	grown = [80, ["Two are better than one; because they have a good reward for their labour. And {who} asked where the half of it was.", "And {who} was a stranger no more; and the garden yielded twofold, and the merchants heard of it, and asked twofold.", "And the garden saw that they were many, and gave the more; and they that hated it saw also."]],   # Eccl 4:9
	rank = [55, ["And their name was called {what} from that day.", "And they wrote over the door in large letters, {what}.", "In the {day} day they were exalted, and asked whether there was a hat."]],
	worm_slain = [55, ["And {who} smote the serpent, and it fled, and the grass had peace.", "And the serpent left its skin, a hundred cubits long, and {who} stood upon it to be seen.", "And {who} put the serpent to flight, and spake of it at supper, and the day after also.", "And the serpent fled, and they measured its skin twice; and the second time it was longer."]],
	serpent_woken = [70, ["And {who} sounded the horn over the great deep, and that which lay there lifted up its head.", "And {who} said, Surely it sleepeth. And it slept not.", "And the crooked serpent awoke, and no man asked who had called it."]],
	serpent_tamed = [95, ["And {who} laid a hand upon the crooked serpent, and it bowed its head, and did not take it up again.", "And the crooked serpent was overcome, and not slain; and {who} called it friend, from a little way off.", "And that which none could bind followed after {who} like a lamb, and ate considerably more.", "And the crooked serpent bowed its head, and there was great silence in the garden."]],
	called = [50, ["And {who} cried with a loud voice; and {other} came forth, and asked what day it was.", "And {other} was carried home of {who}, who complained of the weight.", "And {other} lived; and {who} will not let it be forgotten.", "And one came back that had been mourned, and his supper was already eaten."]],
	swallowed = [50, ["And the serpent swallowed up {who}, and liked it not.", "And {who} was in the belly, and spake much, and the serpent was troubled.", "And they sought {who}, and found the serpent smiling.", "And the serpent opened its mouth, and one went in that had not purposed it."]],
	freed = [40, ["And {who} was cast out upon the dry land, and no man stood near.", "And the serpent repented of {who}.", "And {who} came forth, and washed, and washed again.", "And the serpent opened its mouth, and gave back that which it had taken."]],
	temple = [75, ["There was neither hammer nor axe nor any tool of iron heard in the house, while it was in building; but all the shouting was heard.", "And they finished {what}, and the masons stood back, and spake each of his own stone.", "Then came a stranger, and said, Behold, the half was not told me: and they led him round about {what}.", "And in the {day} day they had finished {what}, and there remained certain stones, and no man would say whence they came."]],   # 1 Kings 6:7, 10:7
	raid_lost = [50, ["And {what} went through the garden as through standing corn.", "And they fled, and called it a going back.", "Pride goeth before destruction, and an haughty spirit before a fall."]],   # Prov 16:18
	worm_ridden = [45, ["And {who} sat upon the serpent, and they went whither the serpent would.", "And {who} rode, and the beasts of the field stood still to see it.", "And {who} said, It is quite tame; and was seen no more until evening.", "And the serpent bare a rider, and neither was content."]],
	game = [45, ["And {who} had the wreath, and wore it to meat.", "And they that lost said that the race is not to the swift, nor the battle to the strong, and {who} let them say it.", "And {who} prevailed, and was humble for the space of an hour.", "And they contended until evening, and they that lost spake of the wind."]],   # Eccl 9:11
	raid_won = [40, ["And {what} came up against them, and went home fewer.", "And {what} came one way, and fled seven ways.", "And they that came up against the garden were scattered, and supper was yet warm."]],
	plague = [40, ["And {what} came upon all the garden, and {who} stood in the midst.", "And {what} came unbidden, and departed unthanked.", "And they had their fill of {what}, and no man wondered any more."]],
	rested = [35, ["And on the seventh day they laid down their tools, and the garden was heard.", "To every thing there is a season, and a time to every purpose under the heaven: and they sat down.", "And they rested; and {who} slept until noon."]],   # Eccl 3:1
	season = [30, ["And {what} came upon the garden, according to the promise: seedtime and harvest, and cold and heat.", "While the earth remaineth, seedtime and harvest shall not cease; and {what} came in the night.", "And they looked out in the morning, and behold, {what}."]],   # Gen 8:22
	eaten = [35, ["And the serpent took a harvester, and left not a wheel.", "And {who} went out full, and came home on foot.", "And they counted the harvesters, and counted again; and the serpent was content."]],
	fell = [16, ["And {who} fell {n} times, and rose, and said it was the ground.", "For a just man falleth seven times, and riseth up again: and {who} was on the way to be just.", "And {who} stood where it was not good to stand, and was moved.", "And one lay down in the grass, and not to sleep."]],   # Prov 24:16
	research = [14, ["And {who} read by night, and in the morning cried, {what}! And the house awoke.", "For in much wisdom is much grief: and he that increaseth knowledge increaseth sorrow. And {who} increased it.", "And it was written in the book, {what}; and some understood."]],   # Eccl 1:18
	joined = [14, ["And there came one out of the east whose name was {who}, and asked where the water was.", "And {who} was added unto them.", "And {who} came into the garden, and touched all things.", "And there was one more in the garden, and the same was hungry."]],
	prayed = [15, ["And {who} fell upon their knees, and the raiders were yet a great way off.", "And {who} prayed, and rose up, and was not afraid.", "And there was light about {who}, and it was not the light of a lamp.", "And there was prayer in the garden before the battle, and the grass was still."]],
	sword = [8, ["And {who} lifted up their eyes, and a sword of light came down.", "And they that came against {who} looked up, and it was too late.", "And the sword fell, and the earth rang with it.", "And there was light above the field, and one stood there no more."]],
	horn = [10, ["And {who} blew the horn, that the serpent might know the hour.", "And the horn was sounded of {who}, and it was not music.", "And {who} lifted up the horn {n} times.", "And the horn was heard in all the garden, and under it."]],
	lost = [9, ["And there was smoke where {what} had been.", "And they counted what was left, and it was soon done.", "And, lo, the smoke of the country went up as the smoke of a furnace."]],   # Gen 19:28
	toll = [30, ["And {who} gave {what} that which they asked, and they went, and spake well of {who}.", "A gift in secret pacifieth anger: and this was not in secret, neither was it a gift.", "And {what} went home heavier than they came, and smote no man."]],   # Prov 21:14
	pact = [35, ["Agree with thine adversary quickly, whiles thou art in the way with him. And {who} agreed, and asked for it in writing.", "And {who} made a covenant with {what}, and they did eat bread together.", "Can two walk together, except they be agreed? And {who} walked with {what} a little way.", "And there was a bargain with {what}, and each went home thinking that he had the better part."]],   # Matt 5:25, Amos 3:3
	demand = [25, ["And a messenger came from {what}, and went home with an answer, and bread for the road.", "And {what} sent to {who} with a word, and {who} sent a word back.", "And {what} asked, and waited at the door until {who} had answered.", "There came one from {what}, and he went not away until {who} had spoken."]],
	council = [25, ["And the elders of the houses sat in the gate and spake long, and chose {what}.", "And a decree went out from the council, and it was called {what}.", "And they took counsel together from morning until evening, and brought forth {what}."]],
	war = [45, ["For by wise counsel thou shalt make thy war: and in multitude of counsellors there is safety. And {who} asked no one.", "And {who} sent word unto {what}, that they might make ready.", "To every thing there is a season: and {who} said that this was the season for war.", "And war was proclaimed against {what}, and they sat down to supper early."]],   # Prov 24:6, Eccl 3:1
	war_on = [45, ["And {what} sent word that there should be war, and asked for no reply.", "For the tribute came not; and {what} took down their swords from the wall.", "And they that had asked for silver said that iron would serve."]],
	crown = [75, ["And by {what} they had the upper hand over all the great houses.", "And the houses saw that the crew had prevailed by {what}, and held their peace.", "Behold, they are exalted above the houses by {what}."]],
	fealty = [50, ["We are thy servants, said {what}. And {who} believed them.", "And {what} made a covenant to serve, and they did eat bread together.", "And {what} brought a gift unto the door, and stayed to supper."]],   # Josh 9:8
	rebels = [60, ["Twelve years they served, and in the thirteenth year they rebelled. So did {what}, and waited not so long.", "And {what} took back their word, and took down their swords from the wall.", "And they that had said, We are thine, said it no more; and {what} shut the gate."]],   # Gen 14:4
	field_taken = [40, ["Cursed be he that removeth his neighbour's landmark. Yet {what} set the landmark further off.", "And {what} took the field, and gave the field their own name.", "And they that had the field went out of it; and {what} came in, and sat down."]],   # Deut 27:17
	field_held = [30, ["Let there be no strife, I pray thee, between me and thee. So it was said, and {what} stood in the field till evening.", "And {what} kept their field, and counted every stone.", "And they came to take the field, and went home; and {what} slept in the field."]],   # Gen 13:8
	treachery = [60, ["The words of his mouth were smoother than butter, but war was in his heart: his words were softer than oil, yet were they drawn swords.", "And they smote {what} without a word; and all the houses heard.", "And no herald went before; and {what} shall not forget.", "And that which should have been said first was not said at all."]],   # Ps 55:21
	raid = [7, ["And {what} stood afar off, and sharpened that which they had.", "And a noise was heard, and {what} were behind it.", "And {what} came uninvited, as is their way."]],
	party = [8, ["And {what} met them in the way, and asked not after their health.", "And {what} looked over the hill, and saw that which belonged to others.", "Go not forth hastily to strive: and they had gone forth, and here was the strife."]],   # Prov 25:8
	party_won = [12, ["And {what} came for a harvester, and went home without their sandals.", "And {what} came few, and went home fewer.", "And they strove in the field, and the field was theirs that ploughed it."]],
	stronghold = [45, ["And {who} cut down the banner, and {what} came no more unto the rock.", "And {what} dwelt upon the rock; and they dwell there no more.", "And they came up against the camp, and the fire in it was yet warm when they sat down by it."]],
	works = [30, ["And {who} brake the great wheel, and {what} drew no more manna thereby.", "And {who} overturned the vats of {what}, and gathered up that which ran out.", "And the wheel stood still, and {what} heard the silence."]],
	bearer = [50, ["And until even did {who} bear the standard of {what}.", "And they strove together, and at the last {who} had the ensign of {what}.", "And until even they bare the standard of {what}.", "And {who} girded on the colour of {what}, and went about therein until the seventh day."]],
	captain = [75, ["And {what} fell, and the wall of his house stood no more as aforetime.", "How are the mighty fallen! For {what} stood in the midst, and standeth not.", "And {who} smote {what}, and they that stood with him took the spoil.", "And they that had feared {what} came near, and looked upon him, and held their peace."]],
	squatters = [28, ["And {who} came unto them that sat upon the vein, and they sat there no longer.", "And there were men upon the ore that had not asked; and they went without asking also.", "And the vein was given back unto the garden, with a tent or two."]],
	retaken = [26, ["And {what} came again unto the rock, for no man had built thereon.", "And the ground lay empty, and it lay not empty long.", "And a banner stood in the morning where none had stood at evening."]],
	robbed = [30, ["And {what} filled their sacks from the hopper, and gave no thanks.", "And there was a load of manna, and it went home with {what}.", "The robbers came, and they were not in haste."]],
	smote = [18, ["And {who} smote {other} with the jawbone of an ass, and {other} flew.", "And {other} had said a thing, and {who} had a jawbone.", "With the jawbone of an ass, heaps upon heaps, and {other} lay at the bottom.", "And a jawbone was lifted up in jest, and came down in earnest."]],   # Judg 15:16
	thrown = [15, ["And {who} cast {other} forth, as out of the middle of a sling.", "And {other} was lifted up as with the wings of eagles, and came down without them.", "And {who} took up {other}, and let go again.", "And one flew that had no wings; and the ground remembered it."]],   # 1 Sam 25:29
	borne = [20, ["And {who} bare {other} on eagles' wings, and brought {other} whither no man had asked to go.", "As an eagle stirreth up her nest, fluttereth over her young, spreadeth abroad her wings, taketh them, beareth them on her wings: so {who} took {other}, and let go.", "And {other} was lifted up, and beheld all the garden, and liked it better from below.", "And one was borne up that had not purposed it, and came down sooner than he looked for."]],   # Deut 32:11
	belled = [22, ["And {who} had hanged bells upon {other}, and {other} knew it not.", "And {other} went forth with a sound of bells, and marvelled at the silence of men.", "And all heard {other} coming; and {who} said nothing.", "And there was a sound of bells in the garden, and one man only asked whence it came.", "A golden bell and a pomegranate, a golden bell and a pomegranate, upon the hem of the robe round about; and {other} asked who was coming."]],   # Exod 28:34
	run_over = [18, ["And the driving is like the driving of Jehu the son of Nimshi; for he driveth furiously.", "And {who} drove by, and {other} was moved out of the way, and out of the sandals.", "And {other} stood upon the golden track to see whether the horses would stay. And they stayed not.", "And there was one upon the track, and then there was none."]],   # 2 Kings 9:20
	chariot_bought = [16, ["And, behold, there appeared a chariot of fire, and horses of fire, and parted them both asunder; and {who} had but asked for a ride home.", "And, behold, the mountain was full of horses and chariots of fire, and no man could find a place to walk.", "And {who} brought forth a chariot, and named it {other}, and was the last to get out.", "And the horses were fed with fire, and left nothing over."]],   # 2 Kings 2:11, 6:17
	chariot_bitten = [30, ["And the serpent bit at {other}, and the fire was brought low.", "And the serpent rose up beneath a chariot, and burned its mouth, and both repented.", "And {other} stood still upon the way, and smoked, and no man would sit thereon.", "And the horses of fire were embers for a season, and they that rode went on foot."]],
	feast = [22, ["A feast is made for laughter, and wine maketh merry: and {who} laughed at that which was not yet said.", "And they did eat, and were filled; and {who} asked whether there was yet bread.", "And {who} sat down at the table, and rose not up in haste.", "And they brake bread together, and no man spake of plates and gears until the evening."]],   # Eccl 10:19, Mark 6:42
	stater = [24, ["Go thou to the sea, and cast an hook, and take up the fish that first cometh up; and when thou hast opened his mouth, thou shalt find a piece of money.", "And {who} opened the mouth of a fish, and it was better furnished than the storehouse.", "And there was silver in the fish, and {who} looked upon all fishes otherwise from that day.", "And {who} cast an hook, and drew up the wages of another man."]],   # Matt 17:27
	great_fish = [60, ["Now the LORD had prepared a great fish; and {who} had prepared a line.", "Canst thou draw out leviathan with an hook? And {who} said, This was but a fish.", "And {who} drew up a great fish out of the deep, and the boat was afraid.", "And the great fish was brought to land, and all that had doubted came to look upon it."]],   # Jonah 1:17, Job 41:1
	ship_sent = [12, ["Cast thy bread upon the waters: for thou shalt find it after many days.", "And {who} laded a ship for {other}, and stood upon the quay until there was nothing to be seen.", "And {who} sent forth a ship with that which they had too much of, and called it a kindness.", "And a ship went down the river, and the garden was the lighter."]],   # Eccl 11:1
	ship_traded = [18, ["Once in three years came the navy of Tharshish, bringing gold, and silver, ivory, and apes, and peacocks.", "And there was peace between them and {other}, and much writing of lists.", "And a ship came in from {other}, and there were no apes in it, and some were sorry.", "And a ship came in, and all found that they had need of what was in it."]],   # 1 Kings 10:22
	wonder = [38, ["And {who} stretched out a hand; and, behold, {what}.", "And {who} called, and it was so; and they that stood by said that they had meant to do it themselves.", "What manner of man is this? And {who} knew not either, but was pleased.", "And all men saw {what} in the {day} day, and no man had his dinner in time."]],
	sample = [12, ["As cold waters to a thirsty soul, so is good news from a far country.", "And, behold, a company of Ishmeelites came from Gilead with their camels bearing spicery and balm and myrrh; and {who} gave them {what} besides.", "And {who} stood among the merchants, and praised {what} until the evening.", "And the merchants spake of {what} in every city, and of {who} in none."]],   # Prov 25:25, Gen 37:25
	dreamed = [20, ["And {who} dreamed a dream, and told it, and every man had another meaning for it.", "Behold, this dreamer cometh; and it was {who}, and the porridge was cold.", "And {who} slept, and dreamed of kine, and called it labour.", "Do not interpretations belong to God? And they interpreted it nevertheless."]],   # Gen 37:19, 40:8
	famine = [20, ["And the famine was over all the face of the earth; and they opened the storehouses, and sold.", "And they that had none came unto them that had, and asked for {what}, and weighed out silver.", "And the lean kine did eat up the fat kine, and it could not be known that they had eaten them."]],   # Gen 41:56, 41:21
	commanded = [20, ["And {who} wrote upon the tables, {what}. And no machine asked why.", "And {who} said unto the machines, {what}. And they murmured not, having no mouths.", "And {who} came down with a new commandment, and men asked who should feed the fires.", "And there was one commandment more, and all kept it, save the serpent."]],
	anointed = [14, ["And {who} anointed {what}, and wrote upon the blade.", "Gird thy sword upon thy thigh, O most mighty: and {who} girded it, and looked about.", "And {who} took {what} from the bench, and everybody in the shop stood back.", "And there was a smell of hot iron from the bench, and the men of the houses slept ill."]],   # Ps 45:3
	parry = [6, ["And {who} turned aside the blade {n} times, and smiled.", "And they struck at {who}, and struck brass.", "And {who} was not where the sword was.", "And iron met iron, and no man was the worse for it."]],
	removed = [5, ["Remove not the ancient landmark, which thy fathers have set.", "And {who} took away {what}, and gave no reason.", "And that which was built was unbuilt; ask of {who}."]],   # Prov 22:28
	sold = [5, ["It is naught, it is naught, saith the buyer: but when he is gone his way, then he boasteth.", "And {who} came down from the market with {what}, and went softly.", "And {who} sold, and the merchants smiled also."]],   # Prov 20:14
	built = [4, ["And {who} made {what}, and stood back to be praised.", "And they said, Go to, let us build us a city and a tower, whose top may reach unto heaven; and they began with {what}.", "And {who} builded {n} works, and swept up after none."]],   # Gen 11:4
	shaft = [35, ["He putteth forth his hand upon the rock; he overturneth the mountains by the roots.", "And {who} digged, and the ground had an end, and there was more ground beneath it.", "And {who} went down into the lower parts of the earth, and took a lamp, being wise.", "And they asked {who} what was beneath, and {who} said, Dark."]],   # Job 28:9
	ladder = [60, ["And he dreamed, and behold a ladder set up on the earth, and the top of it reached to heaven.", "And {who} set up a ladder, and the top of it was not seen from the foot.", "And {who} went up into the clouds, and came down another way, and in haste.", "And they asked {who} who should hold it, and no man answered."]],   # Gen 28:12
	cavein = [25, ["Whoso diggeth a pit shall fall therein: and there wanted but a pillar.", "And the rock came down where no pillar stood, and it was as though none had digged there.", "And there was a great noise beneath, and they counted one another, and dug again."]],   # Prov 26:27
	scroll = [34, ["And {who} found a jar that was sealed, and therein a book; and {who} read it twice, and understood it once.", "And {who} brake the seal of the jar, and read what was written, and looked toward the north.", "They had been told to put them in an earthen vessel, that they may continue many days; and {who} opened it nevertheless.", "And {who} came upon an old jar, and in it no oil, neither meal, but writing.", "A jar that had been long sealed was opened, and it spake of another."]],   # Jer 32:14
	treasury = [95, ["I will give thee the treasures of darkness, and hidden riches of secret places: so it was written, and so {who} found it.", "And {who} rolled away the stone, and went in, and came out heavier.", "And the treasury that was lost was found, and {who} stood before it, and for once said nothing.", "And there was in the hill much gold and a pot of manna, and {who} had not brought a cart.", "And the stone was rolled away from the treasury, and the hill kept its secret no longer."]],   # Isa 45:3
	goat = [0, ["And the lot fell upon {who}; and the horns were ready.", "And they laid it all upon {who}, who had it coming, or had not.", "And all the hands pointed one way, and {who} stood at the end of them.", "And they sought one to bear it, and a goat was found."]],
	vindicated = [0, ["And the goat bore their iniquities, and was not found wanting.", "And the horns fell from {who}, and no man lifted up his eyes.", "And they that had pointed at {who} looked upon their sandals."]],
}
const NOTHING := "And the evening and the morning were the {day} day."   ## Gen 1:5
const PROPER := ["Tower of Babel", "Colossus of the Messiah"]   ## buildings that keep their capital in a sentence
const _SAID := {sweat = "the sweat of the face", room = "a whole room", jacob = "Jacob's ladder", trophy_bed = "the bed of Og", trophy_veils = "the veils of Agag", trophy_antlers = "the antlers of Nimrod", trophy_anvil = "the anvil of Tubal-cain", trophy_skin = "the skin of the crooked serpent", trophy_manna = "the golden pot of manna"}   ## what its name on the button would not read well as
const _WARES := {plate = "iron plates", gear = "gearsets", circuit = "circuits", canned = "pots of manna", motor = "motors", frame = "heavy frames", tooth = "serpent scales", core = "logic cores"}   ## goods that are counted. The others are called as they are
## What stands for a good in a dream of the years to come, see `Years`. Each fits another good nearly as well. Goods without a row are never dreamed of.
const DREAMS := {
	plate = ["seven breastplates, and no man in them", "seven broad leaves, that rang when the wind smote them"], wire = ["seven red threads, each as long as a river", "seven harps, strung and not played"],
	glass = ["seven windows, and no house", "seven still waters, and a bird flew against them"], refined = ["seven ears of corn, and every grain was gold", "seven honeycombs that no bee had made"],
	fuel = ["seven lamps, that asked for no oil", "seven burning bushes, and the fire was green"], gear = ["seven wheels, and their rings were full of teeth", "seven mouths, that bit nothing but each other"],
	circuit = ["seven green fields, and the roads in them were copper", "seven cities, seen from an high mountain"], steel = ["seven swords, that would not bend", "seven men in a furnace, and not an hair of them was singed"],
	canned = ["seven round pots, and their lids danced", "seven jars, sealed against the seventh day"], feed = ["seven mangers, and that which ate from them had no feet", "seven tables, spread for no man"],
	motor = ["seven oxen, that turned a mill and lay not down", "seven hearts, that beat and had no blood"], frame = ["seven ribs, as of a ship, or of a whale", "seven doorposts, that no man could lift"],
	bile = ["seven blue cups, and they were bitter", "seven springs, that no beast would drink of"], tooth = ["seven shields, that had been shed", "seven white stones, out of a mouth that was shut"],
	core = ["seven wise men, that spake all at once", "seven small chambers, and a thought in every one"], essence = ["seven coals, that smelled of bread", "seven red drops, and each was heavier than a loaf"],
	elixir = ["seven cups, and they were never empty", "seven pools, and an old man went in and a child came out"]}
## Gen 41:2-4. Which riddle stands for each of the goods.
static func dream(goods: Array, signs: Array) -> String:
	var l := []; for i in mini(goods.size(), signs.size()): if DREAMS.has(goods[i]): l.append(DREAMS[goods[i]][signs[i] % DREAMS[goods[i]].size()])
	return "Behold, there stood by the river %s. And seven lean kine came up out of the river, and did eat them up." % "; and ".join(l)
const QUIET := ["rose", "ripe", "swung", "felled", "fed", "raised", "undone"]   ## never told, not even counted
const GREAT := ["rank", "raid_won", "worm_slain", "serpent_tamed", "worm_ridden", "ate", "friend_sold", "named", "flood", "temple", "captain", "treasury", "crown"]   ## each makes a page the moment it happens
const _FIRST := ["", "first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth", "tenth", "eleventh", "twelfth", "thirteenth", "fourteenth", "fifteenth", "sixteenth", "seventeenth", "eighteenth", "nineteenth"]
const _TENS := ["", "", "twent", "thirt", "fort", "fift", "sixt", "sevent", "eight", "ninet"]
const _COUNT := ["none", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"]

## Goes through the wording once: what a name brings along in braces is never filled in again.
static func fill(line: String, d: Dictionary) -> String:
	var out := ""; var i := 0
	while i < line.length():
		var a := line.find("{", i); var b := line.find("}", a) if a >= 0 else -1
		if b < 0: out += line.substr(i); break
		out += line.substr(i, a - i) + str(d.get(line.substr(a + 1, b - a - 1), "")); i = b + 1
	return out.left(1).to_upper() + out.substr(1)
static func ordinal(n: int) -> String:
	if n > 0 and n < 20: return _FIRST[n]
	if n > 0 and n < 100: return _TENS[n / 10] + ("ieth" if n % 10 == 0 else "y-" + _FIRST[n % 10])
	return "%d%s" % [n, "th" if n % 100 / 10 == 1 else {1: "st", 2: "nd", 3: "rd"}.get(n % 10, "th")]
static func count(n: int) -> String: return _COUNT[n] if n >= 0 and n < _COUNT.size() else str(n)
static func clean(name: String) -> String: var t := _tidy(name); return "a certain labourer" if t == "" else t
static func _tidy(name: String) -> String:
	var t := Pattern.seen(name).strip_edges(); return t if t.length() <= 24 else t.left(24) + "…"
static func _low(name: String) -> String: return name.left(1).to_lower() + name.substr(1)   # the names after it, Babel and Gilead, stay large
## The thing it was about, in words. Whatever it does not know stands for itself.
static func what(key: String, data: Array) -> String:
	if data.is_empty(): return "strangers" if key.begins_with("raid") or key.begins_with("party") or key in ["robbed", "stronghold", "works", "retaken", "toll", "pact", "demand", "war", "war_on", "fealty", "rebels", "field_taken", "field_held", "treachery", "bearer"] else "a thing without a name"
	var x: Variant = data[-1]
	match key:
		"built", "removed", "lost":
			x = data[0]; if not Data.BUILDINGS.has(x): return str(x)   # after it: how many
			var name: String = Data.BUILDINGS[x].name; return _SAID.get(x, "the " + (name if name in PROPER else _low(name)))
		"anointed":
			if not Data.WEAPONS.has(x): return "the sword"
			var w: String = Data.WEAPONS[x].get("top", Data.WEAPONS[x].name); return w if "'" in w else "the " + _low(w)
		"rank": return Data.PROPHECIES[x].title if x is int and x >= 0 and x < Data.PROPHECIES.size() else str(x)
		"research": return Data.TECHS[x].name if Data.TECHS.has(x) else str(x)
		"raid", "raid_won", "raid_lost", "party", "party_won", "robbed", "stronghold", "works", "retaken", "toll": return "the men of the " + Data.HOUSES[x].name if x is int and x >= 0 and x < Data.HOUSES.size() else "strangers"
		"bearer", "pact", "demand", "war", "war_on", "fealty", "rebels", "field_taken", "field_held", "treachery": return "the " + Data.HOUSES[x].name if x is int and x >= 0 and x < Data.HOUSES.size() else "strangers"
		"council": return _low(Data.COUNCIL.decrees[x].name) if Data.COUNCIL.decrees.has(x) else "a rule of their own"
		"crown": return {sword = "the sword", gold = "gold", peace = "peace"}.get(str(x), "a better way")
		"captain": return Data.KEEPS.captains[x] if x is int and x >= 0 and x < Data.KEEPS.captains.size() else "a mighty one"
		"sold":
			if not (x is float or x is int): return str(x)
			var t := Data.fmt(x); return {"0": "not one whole talent", "1": "one talent"}.get(t, t + " talents")
		"giant_lost": return "the " + str(x)
		"ate": return _SAID.get(x, _low(Data.FRUIT.curses[x].name)) if Data.FRUIT.curses.has(x) else str(x)
		"sample", "famine": return _WARES.get(x, _low(Data.ITEMS[x].name)) if Data.ITEMS.has(x) else str(x)
		"temple": return _low(Data.TEMPLE.stages[x - 1].name) if x is int and x > 0 and x <= Data.TEMPLE.stages.size() else str(x)
		"commanded": return str(x).left(1).to_upper() + str(x).substr(1)
		"wonder": return {waters = "a dry way in the midst of the waters", sun = "light when it should have been evening", rock = "water out of the rock", cloud = "a cloud that went before them"}.get(str(x), "that which no man had looked for")
		"plague": return Data.PLAGUE.names.get(str(x), _low(str(x)))
	return str(x)
static func words(key: String, who: String, data: Array, n: int, day: int) -> Dictionary:
	return {who = clean(who), what = what(key, data), other = clean(str(data[-1]) if data else ""), n = count(n), day = ordinal(day)}
## The wordings that can be filled. Nobody is made up where no name is known, and once is no number to boast of.
static func fit(key: String, who: String, data: Array, n: int) -> Array:
	var no := []; if _tidy(who) == "": no.append("{who}")
	if data.is_empty() or _tidy(str(data[-1])) == "": no.append("{other}")
	if n < 2: no.append("{n}")
	return ROWS[key][1].filter(func(t): return not no.any(func(q): return t.contains(q)))
static func say(key: String, who: String, data: Array, n: int, day: int, r: RandomNumberGenerator) -> String:
	if not ROWS.has(key): return nothing(day)
	var l := fit(key, who, data, n); return fill(l[r.randi() % l.size()], words(key, who, data, n, day))
## Whether a line of this kind speaks of `other`, whoever it was. "": of anything that has a name.
static func speaks(key: String, line: String, other: String) -> bool: return ROWS[key][1].any(func(t: String): return t.contains("{other}") and _reads(t.replace("{other}", clean(other) if other else "{who}"), line))
## Whether a line can be this wording, with something else for each {who}.
static func _reads(t: String, line: String) -> bool:
	var l := t.split("{who}"); var last := line.length() - l[-1].length(); if not line.begins_with(l[0]) or not line.ends_with(l[-1]): return false
	var at := l[0].length(); if l.size() == 1: return line == t
	for bit in l.slice(1, -1):
		at = line.find(bit, at); if at < 0: return false
		at += bit.length()
	return at <= last
static func nothing(day: int) -> String: return fill(NOTHING, {day = ordinal(day)})
