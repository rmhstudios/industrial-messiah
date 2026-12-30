## Agag's two entrances, as data for `Scene`, see scenes/og.gd for the rows. The frame of the gate of the house of veils: its pillars stand 3 m to each side at z -6
## and -16, the inner gate at z -22, the court behind it to z -42, and he waits at -36.

## The house of veils: wind, and then none. The eye goes over the empty forecourt as the lights fail, one step on the cloth is always further on, and the last veil falls.
const GATE := {keep = "agag", len = 14.0, enter = 1.6, out = 2.4,
	cam = [
		[0.0, Vector3(2.0, 3.0, 16.0), Vector3(0.0, 5.0, 0.0), 66.0],
		[3.5, Vector3(0.6, 2.2, 5.0), Vector3(0.0, 2.2, -10.0), 58.0],
		[7.0, Vector3(-0.8, 1.6, -5.0), Vector3(0.6, 1.8, -18.0), 54.0],
		[10.0, Vector3(0.8, 1.4, -11.0), Vector3(-0.3, 0.6, -18.0), 48.0],
		[14.0, Vector3(0.0, 2.0, -2.0), Vector3(0.0, 1.8, -20.0), 60.0]],
	cues = [
		[0.0, "dusk", 14.0, 0.76],
		[0.2, "sound", "cloth", Vector3(-3.0, 4.0, -4.0), 1.0, 0.5], [1.4, "sound", "cloth", Vector3(3.0, 4.0, -8.0), 0.9, 0.6], [2.6, "sound", "cloth", Vector3(0.0, 4.0, -12.0), 0.8, 0.45],
		[4.5, "sound", "clang", Vector3(-2.0, 1.0, -12.0), 0.35, 2.4], [5.8, "sound", "clang", Vector3(2.0, 1.0, -16.0), 0.4, 2.4], [7.4, "sound", "clang", Vector3(0.0, 1.0, -20.0), 0.45, 2.4],
		[8.6, "dark", 10.8], [9.8, "sound", "cloth", Vector3(0.0, 3.0, -16.0), 1.0, 0.35], [10.4, "dust", Vector3(0.0, 0.3, -17.0)],
		[11.4, "sound", "ark_door", Vector3(0.0, 2.0, -22.0), 0.9, 0.9]],
	title = [8.0, 13.2, "Surely the bitterness of death is past."]}

## He stands bowed between two veils, his bangles ring, and he rises on the tips of his feet. As long as `Data.KEEPS.waking`.
const WAKE := {keep = "agag", len = 8.0, enter = 1.2, out = 1.6,
	cam = [
		[0.0, Vector3(2.5, 2.2, -26.0), Vector3(0.0, 1.8, -36.0), 56.0],
		[2.8, Vector3(3.2, 0.7, -33.0), Vector3(0.0, 1.0, -36.0), 52.0],
		[5.6, Vector3(-3.0, 1.4, -32.0), Vector3(0.0, 2.2, -36.0), 56.0],
		[8.0, Vector3(-1.0, 2.2, -27.0), Vector3(0.0, 1.8, -36.0), 64.0]],
	cues = [
		[0.0, "pose", "sit"], [1.0, "sound", "cloth", Vector3(0.0, 2.0, -36.0), 0.9, 0.6],
		[2.6, "pose", "rise"], [3.0, "sound", "clang", Vector3(0.0, 0.5, -36.0), 0.6, 2.4], [3.9, "sound", "clang", Vector3(0.0, 0.5, -36.0), 0.6, 2.4],
		[5.4, "pose", "free"], [5.6, "sound", "sword_draw", Vector3(0.0, 1.5, -36.0), 1.0, 1.2]],
	title = []}
