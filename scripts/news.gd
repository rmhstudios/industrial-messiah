class_name News
## What each version brought, in the words of the player: what they see, not what was done to the code. The menu shows it once after an
## update and under "What's new". The newest comes first, and `Data.VERSION` must have a row, see `test_news`.
## What players should hear of goes on top, into a row called "next". It collects until somebody raises `Data.VERSION`, and then gets that as its name.
## In the pre-release it is called "latest" until then (tools/ci/stamp.sh).
const SHOWN := 5   ## the menu has a tab for so many
## [version, [[name, what a player could not guess from it, or ""], ...]]
const ALL := [
	["next", [
		["A free camera over your base", "Tab lets you fly over it with W A S D while the mouse points, builds and takes down. Hold the right mouse button to turn the view."],
		["Tablets are carved and laid from up there", "A short press of the right mouse button still ends it."],
		["Choose your own keys", "Settings, Keys. Every hint on screen follows them."],
		["A short menu", "Invite friends, Your likeness and World rules are under Crew. Beasts, Chronicles and Tablets are in the Journal."],
		["Your worlds on your account", "Signed in with RMH Studios, you go on with them on any computer. The ones you have go there by themselves."],
		["Every world has its picture", "Continue shows what you saw last there. Drag your worlds into any order, or sort them."],
		["What everybody has done", "The page of a world counts for each player: time, serpents, raiders, deaths, the way they walked. It starts with your next save."],
		["Rename, duplicate, export, import, delete", "Press the three dots beside a world. A save from elsewhere can be dropped on the window."],
		["A discerning eye for five goods", "Or for all but these. Press E on it."],
		["One side goes first", "Press E on a parting of waters or where streams meet. The others get what is left."],
		["Power for what matters first", "Press E on anything that needs power: first, normal or last. Eyes, bows and balms are first by themselves."],
		["See what a stream carries", "Look at one: its goods, how many a minute and how full it is."],
	]],
	["0.5.7", [
		["Full stores cost you nothing", "What does not fit when you unload by hand stays in your pack."],
		["A stream does not run through others", "Drawn in red across them it is not laid. It used to turn or replace them."],
	]],
	["0.5.6", [
		["You dodge what you see", "A blow counts by how you stood when it reached you on your own screen, however far away the host is."],
		["One file for a Mac", "The download is a disk image now. Open it and pull the game into Applications."],
	]],
	["0.5.5", [
		["Worlds online", "Sign in with RMH Studios and start a world, or put one of your own online. It runs while somebody is in it, and nobody needs a server."],
		["Join with a code or a link", "Or pick a world from the list. A world can have a password, and nobody sees the internet address of another."],
		["The host may leave", "Another player's computer takes over, and everybody goes on where they stood."],
		["Friends can come at any time", "There is no choice of solo or group any more. A new world grows once a second person has played in it for an hour."],
		["Earlier saves of an online world", "Its owner can go back to one of the last ten, or keep a copy on this computer."],
		["Everybody needs this version", "Older versions cannot join. Worlds in your own network and dedicated servers work as before."],
	]],
	["0.5.4", [
		["Swift feet", "Speed is yours to keep. Jump as you land and you lose none of it. In the air, turn your view to the side you are stepping to and you gain more, without end."],
		["Dash and slide", "Alt dashes, also in the air, for one of three breaths. Ctrl slides once you are fast, faster downhill."],
		["Along walls, up ledges, down cliffs", "Leap at a wall and run along it, then jump off. Jump at a ledge to climb it. Steep slopes carry you if you lean into them."],
		["Scarlet cords", "Posts tie themselves to each other. Jump at a cord to ride it, let go with the speed you have."],
		["Swimming", "In lakes and rivers. Ctrl dives, Space rises, and at the top it leaps out. Serpents do not hear you there."],
		["Holding jump no longer hops for you", "Press it anew for every hop. The option in Settings is gone."],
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
