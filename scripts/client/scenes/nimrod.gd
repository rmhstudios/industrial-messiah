## Nimrod's two entrances, as data for `Scene`. The frame of the gate and the shape of a cue: see og.gd. His court begins 18 m in, he sits 32 m in.

## The hunter's lodge: a drum far off, the eye rides an arrow over the wall and into the halls, turns, and stands trembling in the post beside your head.
const GATE := {keep = "nimrod", len = 13.0, enter = 1.6, out = 2.2,
	cam = [
		[0.0, Vector3(6.0, 14.0, 24.0), Vector3(0.0, 4.0, -20.0), 62.0],
		[3.5, Vector3(1.0, 12.5, 4.0), Vector3(0.0, 3.0, -20.0), 70.0],
		[6.5, Vector3(0.0, 8.0, -12.0), Vector3(0.0, 2.0, -32.0), 66.0],
		[9.0, Vector3(0.0, 3.0, -10.0), Vector3(0.0, 2.4, 4.0), 55.0],
		[10.0, Vector3(0.0, 2.3, -4.0), Vector3(1.0, 2.0, 6.0), 40.0],
		[13.0, Vector3(0.0, 2.2, 2.0), Vector3(0.0, 2.2, -16.0), 62.0]],
	cues = [
		[0.0, "dusk", 13.0, 0.76],
		[0.2, "sound", "drum", Vector3(0.0, 8.0, -40.0), 0.5, 1.30], [1.4, "sound", "drum", Vector3(0.0, 8.0, -40.0), 0.6, 1.30],
		[2.6, "sound", "dart", Vector3(-8.0, 9.0, -2.0), 1.0, 0.6], [2.6, "sound", "drum", Vector3(0.0, 8.0, -40.0), 0.7, 1.30],
		[3.8, "sound", "drum", Vector3(0.0, 8.0, -40.0), 0.8, 1.30], [5.0, "sound", "drum", Vector3(0.0, 8.0, -36.0), 0.9, 1.30], [6.2, "sound", "drum", Vector3(0.0, 6.0, -36.0), 1.0, 1.30],
		[9.6, "sound", "hit", Vector3(0.6, 2.2, 1.0), 1.0, 0.7], [9.6, "dust", Vector3(0.6, 1.8, 0.6)],
		[11.0, "sound", "ark_door", Vector3(0.0, 2.0, -18.0), 0.9, 0.7]],
	title = [8.6, 12.4, "He was a mighty hunter before the LORD."]}

## He rises from among the hides and cuts the lamps down. As long as `Data.KEEPS.waking`.
const WAKE := {keep = "nimrod", len = 8.0, enter = 1.2, out = 1.6,
	cam = [
		[0.0, Vector3(3.0, 3.4, -22.0), Vector3(-1.0, 2.2, -32.0), 58.0],
		[2.6, Vector3(3.6, 3.2, -27.0), Vector3(-1.0, 1.4, -32.0), 55.0],
		[5.4, Vector3(-4.6, 3.3, -26.5), Vector3(-1.0, 2.6, -32.0), 60.0],
		[8.0, Vector3(-1.5, 3.3, -22.0), Vector3(-1.0, 2.4, -32.0), 66.0]],
	cues = [
		[0.0, "pose", "sit"],
		[2.2, "pose", "rise"], [2.6, "sound", "drum", Vector3(0.0, 4.0, -40.0), 0.9, 1.30], [3.6, "sound", "drum", Vector3(0.0, 4.0, -40.0), 1.0, 1.30],
		[5.2, "pose", "rage"], [6.5, "sound", "sword_draw", Vector3(-1.0, 3.0, -32.0), 1.0, 0.8], [6.6, "dark", 8.0], [6.7, "dust", Vector3(-1.0, 0.2, -30.0)]],
	title = []}
