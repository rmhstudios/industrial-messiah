## Tubal-cain's two entrances, as data for `Scene`, in the frame of the gate of the first forge as in og.gd. The inner gate stands at z -20, the middle
## of the court at -31, the anvil at -39 and the furnace behind it at -45.

## Black, a blow, sparks: and again nearer. On the third the furnace breaks out, the dust runs down both channels, and the camera goes back before it.
const GATE := {keep = "tubal", len = 14.0, enter = 1.6, out = 2.4,
	cam = [
		[0.0, Vector3(2.0, 3.0, 8.0), Vector3(0.0, 3.0, -20.0), 62.0],
		[3.0, Vector3(1.0, 10.0, -14.0), Vector3(0.0, 1.0, -39.0), 52.0],
		[6.0, Vector3(3.5, 4.0, -31.0), Vector3(0.0, 1.4, -39.0), 56.0],
		[8.5, Vector3(0.0, 9.5, -26.0), Vector3(0.0, 2.0, -42.0), 62.0],
		[11.0, Vector3(0.0, 10.5, -10.0), Vector3(0.0, 0.0, -26.0), 64.0],
		[14.0, Vector3(0.0, 3.0, 7.0), Vector3(0.0, 4.0, -2.0), 62.0]],
	cues = [
		[0.0, "dusk", 14.0, 0.93],
		[0.0, "dark", 8.0, 0.93],
		[2.4, "sound", "clang", Vector3(0.0, 2.0, -39.0), 0.6, 0.55], [2.45, "dust", Vector3(0.0, 1.6, -39.0)],
		[4.6, "sound", "clang", Vector3(0.0, 2.0, -39.0), 0.8, 0.55], [4.65, "dust", Vector3(0.6, 1.8, -39.0)], [4.7, "dust", Vector3(-0.6, 1.4, -39.0)],
		[6.8, "sound", "clang", Vector3(0.0, 2.0, -39.0), 1.0, 0.50], [6.85, "dust", Vector3(0.0, 2.2, -39.0)],
		[8.0, "sound", "explode", Vector3(0.0, 2.0, -44.0), 1.0, 0.45], [8.1, "dust", Vector3(-8.0, 0.4, -34.0)], [8.1, "dust", Vector3(8.0, 0.4, -34.0)],
		[9.0, "dust", Vector3(-8.0, 0.4, -24.0)], [9.0, "dust", Vector3(8.0, 0.4, -24.0)], [10.0, "dust", Vector3(-8.0, 0.4, -14.0)], [10.0, "dust", Vector3(8.0, 0.4, -14.0)],
		[11.0, "sound", "explode", Vector3(0.0, 1.0, -6.0), 0.7, 0.7], [11.8, "sound", "ark_door", Vector3(0.0, 2.0, -20.0), 0.9, 0.7]],
	title = [8.6, 13.4, "An instructer of every artificer in brass and iron."]}

## He does not look up. He finishes the blade he is at, holds it to the light, breaks it over his knee, and takes the hammer. As long as `Data.KEEPS.waking`.
const WAKE := {keep = "tubal", len = 8.0, enter = 1.2, out = 1.6,
	cam = [
		[0.0, Vector3(3.0, 2.6, -29.0), Vector3(-1.0, 1.6, -34.0), 56.0],
		[2.6, Vector3(3.6, 1.4, -37.0), Vector3(-1.0, 1.7, -34.0), 56.0],
		[5.4, Vector3(-5.0, 1.8, -30.0), Vector3(-1.0, 2.2, -34.0), 60.0],
		[8.0, Vector3(-1.5, 2.4, -26.0), Vector3(-1.0, 2.0, -34.0), 64.0]],
	cues = [
		[0.0, "pose", "sit"],
		[0.7, "sound", "clang", Vector3(-1.0, 1.0, -34.0), 0.5, 1.1], [1.6, "sound", "clang", Vector3(-1.0, 1.0, -34.0), 0.5, 1.1],
		[2.2, "pose", "rise"], [4.0, "sound", "clang", Vector3(-1.0, 1.0, -34.0), 1.0, 1.6], [4.05, "dust", Vector3(-1.0, 1.0, -34.0)],
		[5.2, "pose", "walk"], [5.4, "sound", "bump", Vector3(-1.0, 0.0, -34.0), 0.8, 0.5]],
	title = []}
