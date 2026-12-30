## Og's two entrances, as data for `Scene`. Places are in the frame of the gate of his keep, in metres: x to the right as one walks in, y above its floor,
## z towards the field, so what is inside has z < 0. The inner gate stands at z -16, the middle of the court at -26, his bed at -40.7.
## cam: [second, where the eye is, what it looks at, degrees]. enter, out: seconds from your own eyes to the first of them and back.
## cues: [second, "sound", name, where or null, how loud, how high] | [second, "dust", where] | [second, "print", where, degrees turned] |
## [second, "pose", pose of the captain] | [from, "dusk", to, clock] | [from, "dark", to, how black: 0.62]. title: [from, to, line of scripture], the name is that of the keep.

## The king's bedchamber: low over the grass along footprints as long as you are, up at the gate while the horns of the crown sound, two steps, and the fires die.
const GATE := {keep = "og", len = 15.0, enter = 1.6, out = 2.4,
	cam = [
		[0.0, Vector3(3.0, 0.9, 25.0), Vector3(0.0, 0.3, 17.0), 62.0],
		[3.5, Vector3(1.6, 0.8, 16.0), Vector3(0.0, 0.8, 7.0), 60.0],
		[6.0, Vector3(1.0, 2.6, 11.0), Vector3(0.0, 6.5, 0.0), 68.0],
		[8.5, Vector3(0.4, 2.8, 5.0), Vector3(0.0, 2.6, -16.0), 55.0],
		[11.5, Vector3(0.0, 2.6, -2.5), Vector3(0.0, 2.4, -20.0), 50.0],
		[15.0, Vector3(0.0, 2.2, 2.0), Vector3(0.0, 2.2, -16.0), 62.0]],
	cues = [
		[0.0, "dusk", 15.0, 0.735],
		[0.0, "print", Vector3(-0.8, 0, 22.0), 6.0], [0.0, "print", Vector3(0.8, 0, 18.5), -5.0], [0.0, "print", Vector3(-0.8, 0, 15.0), 3.0], [0.0, "print", Vector3(0.8, 0, 11.5), -4.0], [0.0, "print", Vector3(-0.8, 0, 8.0), 5.0], [0.0, "print", Vector3(0.8, 0, 4.5), -3.0],
		[4.0, "sound", "drum", Vector3(-6.6, 9.0, 0.0), 0.7, 0.60], [4.8, "sound", "drum", Vector3(6.6, 9.0, 0.0), 0.8, 0.70], [5.6, "sound", "drum", Vector3(0.0, 9.0, -30.0), 1.0, 0.50],
		[6.4, "sound", "bump", Vector3(0.0, 0.0, -36.0), 0.6, 0.45], [6.5, "dust", Vector3(-6.0, 5.5, 0.0)], [6.6, "dust", Vector3(4.0, 5.8, 0.0)],
		[7.9, "sound", "bump", Vector3(0.0, 0.0, -24.0), 1.0, 0.40], [8.0, "dust", Vector3(-3.0, 4.0, 0.0)], [8.05, "dust", Vector3(6.5, 3.0, 0.0)], [8.1, "dust", Vector3(2.0, 6.0, 0.0)],
		[9.6, "dark", 11.6], [9.6, "sound", "gulp", Vector3(0.0, 2.0, -14.0), 0.9, 0.55],
		[11.6, "sound", "ark_door", Vector3(0.0, 2.0, -16.0), 0.9, 0.7]],
	title = [8.8, 14.2, "Behold, his bedstead was a bedstead of iron."]}

## He sits in the middle of his court, where the host seats him (26 m in), sets one foot down, and takes up the bedpost. As long as `Data.KEEPS.waking`.
const WAKE := {keep = "og", len = 8.0, enter = 1.2, out = 1.6,
	cam = [
		[0.0, Vector3(3.5, 2.6, -17.8), Vector3(-1.0, 2.4, -26.0), 58.0],
		[2.6, Vector3(5.0, 0.9, -21.0), Vector3(-1.0, 1.6, -26.0), 60.0],
		[5.4, Vector3(-5.5, 1.6, -19.5), Vector3(-1.0, 3.2, -26.0), 62.0],
		[8.0, Vector3(-2.0, 2.4, -17.8), Vector3(-1.0, 2.8, -26.0), 66.0]],
	cues = [
		[0.0, "pose", "sit"],
		[2.2, "pose", "rise"], [2.7, "sound", "bump", Vector3(-1.0, 0.0, -24.0), 1.0, 0.40], [2.75, "dust", Vector3(0.0, 0.3, -24.0)],
		[3.0, "sound", "clang", Vector3(3.0, 3.0, -30.0), 0.8, 0.6], [3.25, "sound", "clang", Vector3(-3.0, 3.0, -34.0), 0.8, 0.5], [3.1, "dust", Vector3(10.0, 2.0, -32.0)], [3.3, "dust", Vector3(-10.0, 2.0, -36.0)],
		[4.6, "pose", "free"], [5.3, "sound", "sword_draw", Vector3(-1.0, 2.5, -26.0), 1.0, 0.5]],
	title = []}
