class_name News
## What each version brought, in the words of the player: what they see, not what was done to the code. The menu shows it once after an
## update and under "What's new". The newest comes first, and `Data.VERSION` must have a row, see `test_news`.
const SHOWN := 5   ## the menu has a tab for so many
## [version, [[name, what a player could not guess from it, or ""], ...]]
const ALL := [
	["0.6.0", [
		["Raise your machines", "Take the trowel, Shift+X or View and Menu on a controller. It makes miners, forges, stores, flowers, walls and watching eyes better where they stand."],
		["Tablets remember how high the machines were raised", ""],
		["The silver dove", "From rank 5 on, bought at a nest. It flies by beating its wings, and that costs breath. Gliding gives it back. Leaves that climb show where the air does."],
		["The great eagle", "From rank 9 on. A friend rides on its back, and its claws seize raiders and friends."],
		["Some land is richer", "Rich ground gives up its manna faster, and it lies beside the rocks of the outer fields. Switch on Fertility on the map to see it. Serpents hear you sooner there."],
		["Each house is a friend or an enemy", "Gifts and filled contracts win it over, digging in its fields angers it. What one house gains, its rival takes from you."],
		["Each house attacks in its own way", "A siege, an ambush by night, a toll with archers behind it, or sabotage from several sides."],
		["Raiders guard, step aside and surround you", "Whoever only swings loses. Guard, parry and choose the moment."],
	]],
	["0.5.3", [
		["Raids come from what you do", "Harvesting a house's field, buying its charter or missing a contract angers it. The market shows how angry each house is. At 100 % it raids."],
		["Raiders can chain a harvester", "It stands still until whoever holds it has fallen, or has taken its load."],
		["Merchants camp in the garden", "From rank 2 on. Bring them 20 of one thing you make, and its price rises."],
		["Buildings are solid where you see them", "Walk under arches and between pillars, and stand on ledges and roofs."],
		["A steadier view in first person", ""],
		["The health gauge is filled again above 60", ""],
		["The rank bar is no longer black at its right end", ""],
		["A server that saves nothing starts again after an update", ""],
	]],
	["0.5.2", [
		["Raids and serpents come sooner", "Two raiders come after half an hour, then a raid every 20 to 30 minutes. Serpents that hunt buildings come from rank 4 on."],
		["The Tower of Babel reaches unto heaven", "Its top stands in a cloud no one can fly up to. What you sell climbs it in baskets of light."],
		["Hopping", "Hold jump and you land without losing speed. Turn the view to the side you are stepping to and you gain more. Can be turned off in Settings, Game."],
		["The paint lies on the world", "Ground, walls and creatures have brush strokes of their own."],
		["Paint texture can be Off, Screen or World", "Settings, World. Colours and outlines stay."],
		["The sword stays in sight", "In first person it left the picture in the middle of a blow."],
		["Everybody moves and holds their tools again", "After a look at Your likeness, or in the second game of an evening, people stood still with empty hands."],
		["The garden grows around you in third person", "Grass, trees and water were thinned out around the camera."],
		["The autopilot unloads at the cottage", "When there is no harvester pad, or every pad is full. A marker over the harvester says why it stands still."],
		["Tablets can be mirrored", "Z before you lay it, LT on a controller."],
		["Softer footsteps, and a quieter game", "Music and effects are half as loud at the same setting. Voices stay as they were."],
		["Mute in background", "Settings, Sound."],
		["The game keeps itself up to date", "It loads the next version while you play. Can be turned off in Settings, Game."],
		["Discord shows your friends what you are doing", "Can be turned off in Settings, Game."],
		["A developer console", "The key left of 1. find and cvarlist show what there is. Cheats need sv_cheats 1 from the host, and a world in which one was used gives no more deeds."],
		["The Windows game has its own icon", ""],
	]],
	["0.5.1", [
		["Windows as one single file", ""],
		["Joining says what is wrong", "It used to say Connecting for ever when a host did not answer."],
		["Invite friends shows your internet address", "It also names the port to forward, and you can choose another."],
		["Loaded worlds can be opened to others", "Load, Let others join."],
	]],
	["0.5.0", [
		["The Flood", "After the last rank, build a gopher ark, call the rain and begin again under one of eight covenants."],
		["The village on the Behemoth", "Friends ride along on vehicles and serpents, and you can build on the Behemoth's back."],
		["The multitude", "Pilgrims live at your shrines and follow whoever impresses them."],
		["Four plagues", "From rank 4 on. Each has its own answer."],
		["Beasts to name and to tame", ""],
		["The seventh day", "Vote to rest: three games, then faster machines."],
		["Chariots of fire", "Freight on golden tracks, from rank 6 on."],
		["Swallowed and fallen", "Friends can cut you out of a serpent and carry you home."],
		["Living and withered land", "Machines wither the land, olive groves heal it."],
		["The forbidden fruit, the chronicle and the scapegoat", ""],
		["The jawbone and the bells", ""],
	]],
]
