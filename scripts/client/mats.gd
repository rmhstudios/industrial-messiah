class_name Mats
extends RefCounted
## Turns Blender material slots into game materials and caches models split into parts.

## slot: [texture, tint, uv scale, detail, bump, metallic, roughness, dust, seams]
const SLOTS := {
	rind = ["leather", Color("cc1230"), 1.0, 0.1, 0.1, 0.0, 0.12, 0.0, 0.0], pulp = ["leather", Color("ffe9c8"), 1.0, 0.1, 0.1, 0.0, 0.6, 0.0, 0.0], sepal = ["leather", Color("1f7a5c"), 1.0, 0.3, 0.3, 0.0, 0.7, 0.0, 0.0],   # the forbidden fruit: a red that nothing at home has
	iris = ["leather", Color("8a4e30"), 1.5, 0.0, 0.0, 0.0, 0.4, 0.0, 0.0], pupil = ["leather", Color("2a1a20"), 1.5, 0.0, 0.0, 0.0, 0.4, 0.0, 0.0], sclera = ["leather", Color("f4e2d4"), 1.5, 0.0, 0.0, 0.0, 0.5, 0.0, 0.0],
	laurel = ["leather", Color("8fc48a"), 1.0, 0.3, 0.3, 0.0, 0.75, 0.0, 0.0], laurel2 = ["leather", Color("bfe0a8"), 1.0, 0.3, 0.3, 0.0, 0.75, 0.0, 0.0], twig = ["leather", Color("a57862"), 1.0, 0.3, 0.3, 0.0, 0.8, 0.0, 0.0], drupe = ["leather", Color("6e5a8c"), 1.0, 0.1, 0.1, 0.0, 0.45, 0.0, 0.0],
	bloom1 = ["leather", Color("ff9db8"), 1.0, 0.1, 0.1, 0.0, 0.8, 0.0, 0.0], bloom2 = ["leather", Color("fffaf0"), 1.0, 0.1, 0.1, 0.0, 0.8, 0.0, 0.0], bloom3 = ["leather", Color("c9b2f6"), 1.0, 0.1, 0.1, 0.0, 0.8, 0.0, 0.0], pearl = ["leather", Color("fff7f0"), 1.0, 0.0, 0.0, 0.0, 0.25, 0.0, 0.0],
	band = ["cloth", Color("fff6e6"), 1.6, 0.8, 0.9, 0.0, 0.95, 0.3, 0.0], cape = ["cloth", Color("fff6e6"), 1.6, 0.8, 0.9, 0.0, 0.95, 0.4, 0.0],
	lip = ["leather", Color("cc806a"), 1.5, 0.2, 0.2, 0.0, 0.5, 0.0, 0.0], hairlight = ["cloth", Color("bd7a54"), 2.2, 0.9, 1.0, 0.0, 0.75, 0.0, 0.0], stem = ["leather", Color("5dbb7a"), 1.0, 0.3, 0.3, 0.0, 0.75, 0.0, 0.0], wool = ["cloth", Color("f7c496"), 1.0, 0.9, 1.1, 0.0, 0.92, 0.0, 0.0], stubble = ["leather", Color("c08463"), 1.5, 0.25, 0.3, 0.0, 0.7, 0.0, 0.0], hair = ["cloth", Color("ab6a46"), 2.2, 0.9, 1.0, 0.0, 0.75, 0.0, 0.0], halo = ["metal", Color("ffe6a0"), 0.5, 0.0, 0.0, 0.0, 0.6, 0.0, 0.0],
	hull = ["metal", Color("ffd27d"), 0.30, 1.1, 1.3, 0.3, 0.58, 0.6, 1.35], hull2 = ["metal", Color("9d86d6"), 0.30, 0.9, 1.2, 0.3, 0.58, 0.8, 0.9], dark = ["metal", Color("5d4a86"), 0.4, 0.9, 1.0, 0.5, 0.5, 0.55, 0.0],
	bronze = ["metal", Color("a2500f"), 0.6, 0.35, 0.3, 0.55, 0.3, 0.0, 0.0], gilt = ["metal", Color("ffab0a"), 0.6, 0.25, 0.25, 0.7, 0.28, 0.0, 0.0], rose = ["leather", Color("ff2f72"), 1.0, 0.1, 0.1, 0.0, 0.7, 0.0, 0.0], thorn = ["leather", Color("7e1f14"), 1.0, 0.2, 0.2, 0.0, 0.5, 0.0, 0.0], ember = ["metal", Color("2a0c04"), 0.5, 0.0, 0.0, 0.0, 0.5, 0.0, 0.0],   # the trims of the tiers
	steel = ["rust", Color("cfd6ea"), 0.4, 0.6, 0.8, 0.85, 0.38, 0.35, 0.0], concrete = ["concrete", Color("f6d3b0"), 0.16, 1.55, 1.7, 0.0, 0.9, 0.55, 2.4], concrete2 = ["concrete", Color("ec9f8c"), 0.16, 1.55, 1.7, 0.0, 0.9, 0.7, 0.0],
	copper = ["rust", Color("f39d86"), 0.5, 0.5, 0.7, 0.8, 0.42, 0.35, 0.0], gold = ["metal", Color("ffcb5c"), 0.6, 0.4, 0.4, 1.0, 0.28, 0.12, 0.0], rubber = ["leather", Color("655a80"), 0.5, 0.8, 1.5, 0.0, 0.85, 0.95, 0.0],
	glass = ["metal", Color("9be4ee"), 0.5, 0.2, 0.1, 0.4, 0.10, 0.28, 0.0], cloth = ["cloth", Color("fff6e6"), 1.6, 0.8, 0.9, 0.0, 0.95, 0.55, 0.0], cloth2 = ["cloth", Color("a4b6ee"), 1.8, 0.8, 0.9, 0.0, 0.92, 0.45, 0.0],
	leather = ["leather", Color("c07f62"), 1.6, 0.9, 1.0, 0.0, 0.62, 0.3, 0.0], skin = ["leather", Color("ea9f74"), 1.5, 0.25, 0.3, 0.0, 0.58, 0.05, 0.0], worm = ["hide", Color("8fdcc6"), 0.13, 1.5, 3.2, 0.0, 0.74, 0.34, 0.0], wormin = ["hide", Color("ff9db4"), 0.3, 1.0, 1.6, 0.0, 0.42, 0.0, 0.0],
	hoar = ["hide", Color("e8d3bc"), 0.22, 0.9, 1.5, 0.12, 0.42, 0.0, 0.0], hoar2 = ["hide", Color("b9a5d2"), 0.22, 0.9, 1.5, 0.12, 0.46, 0.0, 0.0], hoarbelly = ["hide", Color("f4b98a"), 0.3, 0.8, 1.2, 0.0, 0.55, 0.0, 0.0], hoarcrest = ["hide", Color("7a5cab"), 0.3, 0.8, 1.2, 0.1, 0.45, 0.0, 0.0],   # the crooked serpent: hoary
	hoarunder = ["hide", Color("8a73ab"), 0.3, 1.0, 1.6, 0.0, 0.6, 0.0, 0.0], crownhorn = ["hide", Color("d9a066"), 0.3, 0.9, 1.4, 0.15, 0.4, 0.0, 0.0],
	clay = ["leather", Color("ee8f62"), 0.8, 0.7, 1.1, 0.0, 0.9, 0.0, 0.0], clayslip = ["leather", Color("f3c79a"), 0.8, 0.5, 0.8, 0.0, 0.9, 0.0, 0.0], claycrack = ["leather", Color("4a2420"), 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0],   # servants and their house
	clod = ["sand", Color("a8683c"), 0.3, 1.2, 1.8, 0.0, 0.95, 0.0, 0.0], clod2 = ["sand", Color("8a5a50"), 0.3, 1.2, 1.8, 0.0, 0.95, 0.0, 0.0],
	bare = ["hide", Color("f2899c"), 0.3, 1.0, 1.6, 0.0, 0.42, 0.0, 0.0], scar = ["hide", Color("c89ab8"), 0.5, 0.8, 1.2, 0.0, 0.7, 0.0, 0.0], tusk = ["leather", Color("f4e0b0"), 0.5, 0.6, 0.6, 0.0, 0.38, 0.0, 0.0], maw = ["hide", Color("96507a"), 0.3, 0.8, 1.2, 0.0, 0.5, 0.0, 0.0], sloughed = ["hide", Color("e6d4a8"), 0.4, 1.0, 1.6, 0.0, 0.34, 0.0, 0.0],
	gut = ["hide", Color("7a4f9a"), 0.3, 1.0, 1.6, 0.0, 0.42, 0.0, 0.0], gutrose = ["hide", Color("e58fb0"), 0.3, 1.0, 1.6, 0.0, 0.42, 0.0, 0.0],   # the belly of a serpent
	tooth = ["leather", Color("fffaea"), 0.8, 0.5, 0.5, 0.0, 0.42, 0.05, 0.0], rock = ["rock", Color("f2dacb"), 0.18, 1.3, 2.0, 0.0, 0.95, 0.75, 0.0], cave = ["rock", Color("b9a2c4"), 0.18, 1.3, 2.0, 0.0, 0.95, 0.0, 0.0], spice = ["sand", Color("fff0b8"), 0.8, 1.0, 1.5, 0.0, 0.7, 0.0, 0.0],
	belt = ["leather", Color("8474aa"), 0.7, 0.5, 0.6, 0.0, 0.78, 0.0, 0.0], horn = ["hide", Color("4fb9b4"), 0.16, 1.25, 2.2, 0.0, 0.60, 0.26, 0.0], sail = ["cloth", Color("ffb3a2"), 0.9, 0.7, 0.7, 0.0, 0.9, 0.12, 0.0],
	armour = ["metal", Color("f08a86"), 0.34, 0.8, 0.8, 0.55, 0.44, 0.30, 0.0], armour2 = ["metal", Color("8a76b4"), 0.34, 0.8, 0.8, 0.55, 0.42, 0.34, 0.0], quilt = ["cloth", Color("f9e3bd"), 2.4, 0.9, 1.1, 0.0, 0.9, 0.5, 0.0],
	fawn = ["cloth", Color("c98f5e"), 1.0, 0.9, 1.1, 0.0, 0.92, 0.0, 0.0], russet = ["cloth", Color("e0764a"), 1.0, 0.9, 1.1, 0.0, 0.92, 0.0, 0.0], dusk = ["cloth", Color("5b4678"), 1.0, 0.9, 1.1, 0.0, 0.92, 0.0, 0.0], tawny = ["cloth", Color("f0bd62"), 1.0, 0.9, 1.1, 0.0, 0.92, 0.0, 0.0], ash = ["cloth", Color("8c819d"), 1.0, 0.9, 1.1, 0.0, 0.92, 0.0, 0.0],   # the coats of the beasts
	scarlet = ["leather", Color("e0321f"), 1.2, 0.2, 0.2, 0.0, 0.8, 0.0, 0.0], house = ["cloth", Color("f58a74"), 0.8, 0.7, 0.6, 0.0, 0.85, 0.35, 0.0], wing = ["metal", Color("fffdf8"), 0.6, 0.4, 0.4, 0.35, 0.45, 0.25, 0.0], duck = ["leather", Color("ffd94a"), 0.5, 0.2, 0.2, 0.0, 0.4, 0.15, 0.0], brick = ["concrete", Color("ffd8ac"), 0.4, 1.0, 1.4, 0.0, 0.95, 0.5, 0.2],
	white = ["metal", Color("fffbf2"), 0.5, 0.5, 0.6, 0.1, 0.6, 0.2, 0.0], water = ["metal", Color("86d6ea"), 0.5, 0.2, 0.2, 0.0, 0.1, 0.0, 0.0],
	husk = ["rust", Color("cdbccb"), 0.32, 1.1, 1.3, 0.12, 0.88, 0.95, 1.35], rust = ["rust", Color("e59a82"), 0.45, 1.0, 1.3, 0.35, 0.78, 0.5, 0.0],
	bark = ["hide", Color("b88a78"), 0.35, 1.5, 2.6, 0.0, 0.9, 0.0, 0.0], barkwhite = ["hide", Color("fff3e2"), 0.14, 1.4, 2.6, 0.0, 0.85, 0.0, 0.0], marble = ["concrete", Color("fff6e8"), 0.14, 0.8, 0.9, 0.0, 0.55, 0.12, 0.0],
	peach = ["cloth", Color("ffd2b0"), 1.2, 0.3, 0.3, 0.0, 0.8, 0.0, 0.0], lilac = ["cloth", Color("d6c6ff"), 1.2, 0.3, 0.3, 0.0, 0.8, 0.0, 0.0],
	hollow = ["cloth", Color.BLACK, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0], gild = ["metal", Color("ffca58"), 0.5, 0.5, 0.5, 1.0, 0.30, 0.0, 0.0], feather = ["cloth", Color("e6e1d6"), 1.2, 0.4, 0.4, 0.0, 0.8, 0.0, 0.0], featherdark = ["cloth", Color("17161a"), 1.2, 0.5, 0.5, 0.0, 0.7, 0.0, 0.0], scale = ["hide", Color("86dcc0"), 0.3, 1.2, 2.0, 0.35, 0.36, 0.0, 0.0],
	blood = ["hide", Color("ff8aa2"), 0.3, 0.9, 1.4, 0.0, 0.35, 0.0, 0.0], eye = ["metal", Color("1a1206"), 0.5, 0.0, 0.0, 0.0, 0.2, 0.0, 0.0], stained = ["metal", Color("2a0405"), 0.5, 0.0, 0.0, 0.0, 0.3, 0.0, 0.0],
	strut = ["metal", Color("7d6aa8"), 0.5, 0.7, 0.6, 0.6, 0.42, 0.14, 0.0], pit = ["metal", Color("3d2c5a"), 0.5, 0.5, 0.5, 0.0, 0.95, 0.10, 0.0], stone = ["concrete", Color("fbe0c0"), 0.13, 1.35, 1.6, 0.0, 0.9, 0.6, 0.0],   # stone: concrete whose joints are modelled
	paint = ["metal", Color("fff0d2"), 0.22, 1.3, 1.6, 0.05, 0.86, 0.62, 0.0], paint2 = ["metal", Color("b9a6e4"), 0.22, 1.3, 1.6, 0.1, 0.82, 0.62, 0.0], oxide = ["metal", Color("f4887a"), 0.22, 1.1, 1.6, 0.05, 0.82, 0.32, 0.0],
	armour_a = ["metal", Color("ffeccb"), 0.30, 1.3, 1.6, 0.05, 0.84, 0.62, 1.55], armour_b = ["metal", Color("a996da"), 0.30, 1.3, 1.6, 0.1, 0.80, 0.62, 1.55], armour_c = ["metal", Color("f08274"), 0.30, 1.1, 1.6, 0.05, 0.80, 0.36, 1.55],   # riveted sheets a person can judge the size by
	enamel = ["metal", Color("fffaf0"), 0.5, 0.0, 0.10, 0.0, 0.45, 0.0, 0.0], pane = ["metal", Color("9be4ee"), 0.5, 0.0, 0.0, 0.0, 0.5, 0.0, 0.0], tube = ["metal", Color("9be4ee"), 0.5, 0.0, 0.0, 0.0, 0.1, 0.0, 0.0], paper = ["metal", Color("fff3d8"), 0.5, 0.0, 0.0, 0.0, 0.9, 0.0, 0.0],   # shaders of their own
	cloud = ["cloth", Color("fffcf8"), 0.02, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0], dawn = ["cloth", Color("ffe2a4"), 0.02, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0],   # heaven over the Tower of Babel, and the light in it
	sea = ["leather", Color("9acbf4"), 1.0, 0.3, 0.3, 0.0, 0.7, 0.0, 0.0],
	gleam = ["metal", Color("ffffff"), 0.5, 0.0, 0.0, 0.0, 0.5, 0.0, 0.0], holy = ["metal", Color("ffffff"), 0.5, 0.0, 0.0, 0.0, 0.5, 0.0, 0.0], paneblue = ["metal", Color("8fa8f2"), 0.5, 0.0, 0.0, 0.0, 0.5, 0.0, 0.0], panepink = ["metal", Color("f59bb0"), 0.5, 0.0, 0.0, 0.0, 0.5, 0.0, 0.0], panegold = ["metal", Color("f7cf7c"), 0.5, 0.0, 0.0, 0.0, 0.5, 0.0, 0.0],
	steed = ["metal", Color("ff9a40"), 0.5, 0.0, 0.0, 0.0, 0.5, 0.0, 0.0], wick = ["metal", Color("ff9a40"), 0.5, 0.0, 0.0, 0.0, 0.5, 0.0, 0.0],   # steed.gdshader
	glow = ["metal", Color("1a0d06"), 0.5, 0.0, 0.0, 0.0, 0.5, 0.0, 0.0], glowblue = ["metal", Color("060d1a"), 0.5, 0.0, 0.0, 0.0, 0.5, 0.0, 0.0],
}
## How edges look where they are rubbed: bare metal, pale concrete, faded cloth.
const WEAR := {
	hull = [["wear", 0.36], ["wear_tint", Color("fffaf0")], ["wear_metal", 0.85], ["wear_rough", 0.34]], concrete = [["wear", 0.23], ["wear_tint", Color("fffaf0")], ["wear_metal", 0.0], ["wear_rough", 0.95]],
	cloth = [["wear", 0.16], ["wear_tint", Color("fffaf0")], ["wear_metal", 0.0], ["wear_rough", 0.95]], leather = [["wear", 0.27], ["wear_tint", Color("fffaf0")], ["wear_metal", 0.0], ["wear_rough", 0.5]],
	strut = [["wear", 0.05], ["wear_tint", Color("fffaf0")], ["wear_metal", 0.85], ["wear_rough", 0.36]], rust = [["wear", 0.25], ["wear_tint", Color("fffaf0")], ["wear_metal", 0.15], ["wear_rough", 0.72]],
	armour_a = [["wear", 0.25], ["wear_tint", Color("fffaf0")], ["wear_metal", 0.4], ["wear_rough", 0.6], ["grime", 0.2], ["flake", 0.3]], armour_c = [["wear", 0.25], ["wear_tint", Color("fffaf0")], ["wear_metal", 0.4], ["wear_rough", 0.6], ["grime", 0.2], ["flake", 0.3]],
	paint = [["wear", 0.22], ["wear_tint", Color("fffaf0")], ["wear_metal", 0.4], ["wear_rough", 0.6], ["grime", 0.25]], oxide = [["wear", 0.22], ["wear_tint", Color("fffaf0")], ["wear_metal", 0.4], ["wear_rough", 0.6], ["grime", 0.2]],
	inner = [["wear", 0.00]], blade = [["wear", 0.05], ["wear_tint", Color("fffaf0")], ["wear_metal", 0.85], ["wear_rough", 0.36]], armour = [["wear", 0.25], ["wear_tint", Color("fffaf0")], ["wear_metal", 0.85], ["wear_rough", 0.36]], copper = [["wear", 0.36], ["wear_tint", Color("fffaf0")], ["wear_metal", 0.95], ["wear_rough", 0.28]], white = [["wear", 0.38], ["wear_tint", Color("fffaf0")], ["wear_metal", 0.2], ["wear_rough", 0.6]],
	horn = [["wear", 0.20], ["wear_tint", Color("ffc4dc")], ["wear_metal", 0.0], ["wear_rough", 0.7]], worm = [["wear", 0.09], ["wear_tint", Color("fffaf0")], ["wear_metal", 0.0], ["wear_rough", 0.8]], rock = [["wear", 0.20], ["wear_tint", Color("fffaf0")], ["wear_metal", 0.0], ["wear_rough", 0.95]],
	skin = [["wear", 0.00]], glow = [["wear", 0.00]], glowblue = [["wear", 0.00]], glass = [["wear", 0.04], ["wear_tint", Color("fffaf0")], ["wear_metal", 0.0], ["wear_rough", 0.3]],
}
## Things that grow: tint, second tint, light that shines through, sway, roughness
const LEAF := {pistil = [Color("ffca58"), Color("e0a33a"), 0.1, 1.0, 0.6, 1, 0.0], sun = [Color("ffc93c"), Color("ffe680"), 0.5, 0.6, 1.0, 0, 0.0], seed = [Color("a8684a"), Color("8a5144"), 0.1, 0.6, 1.0, 0, 0.0], leaf = [Color("2f8f56"), Color("7cc860"), 0.35, 1.0, 1.0, 1, 0.0], frond = [Color("3fae72"), Color("a9de7e"), 0.4, 0.6, 0.97, 0, 0.0], leafcrown = [Color("4fb98a"), Color("9fe0a0"), 0.35, 1.0, 0.97, 2, 3.4], blossom = [Color("ff7fa8"), Color("ffc0d2"), 0.4, 1.0, 0.97, 2, 3.0], leafdark = [Color("2f9a8c"), Color("66c4ac"), 0.25, 0.5, 0.97, 2, 5.0], leafgold = [Color("ffc64c"), Color("ffeb9c"), 0.5, 0.35, 0.97, 2, 50.0],
	petal = [Color("ff5c8a"), Color("ffd0dc"), 0.5, 1.0, 1.0, 3, 0.0], petalwhite = [Color("ffffff"), Color("fff0f6"), 0.5, 1.0, 1.0, 0, 0.0], fruit = [Color("ff7f7a"), Color("ff9a86"), 0.3, 0.3, 0.97, 0, 0.0], feather = [Color("ffffff"), Color("fff1f4"), 0.35, 0.0, 0.8, 0, 0.0], featherdark = [Color("c3b2f6"), Color("e4d8ff"), 0.3, 0.0, 0.8, 0, 0.0],
	bloom = [Color("ff6f9a"), Color("ffe3ec"), 0.5, 0.6, 1.0, 3, 0.0], bark = [Color("8a5f6e"), Color("c79aa0"), 0.0, 0.0, 0.8, 4, 0.0],
	bough = [Color("4fb98a"), Color("9fe0a0"), 0.35, 0.6, 0.97, 0, 0.0], boughrose = [Color("ff7fa8"), Color("ffc0d2"), 0.4, 0.6, 0.97, 0, 0.0]}   ## trees that grow on a giant: those of the wood fold up before one
const SAME := {clay = "skin", clayslip = "skin", claycrack = "skin", hoar = "worm", hoar2 = "worm", hoarunder = "worm", crownhorn = "skin", hoarbelly = "worm", hoarcrest = "worm", bare = "skin", scar = "skin", tusk = "skin", maw = "skin", sloughed = "worm", clod = "rock", clod2 = "rock", bronze = "skin", gilt = "skin", rose = "skin", thorn = "skin", ember = "glow", rind = "skin", pulp = "skin", sepal = "skin", laurel = "skin", laurel2 = "skin", twig = "leather", drupe = "skin", bloom1 = "skin", bloom2 = "skin", bloom3 = "skin", band = "cloth", cape = "cloth", pearl = "skin", cloud = "skin", dawn = "skin", paint2 = "paint", armour_b = "armour_a", pit = "skin", stone = "concrete", hollow = "skin", iris = "skin", pupil = "skin", sclera = "skin", lip = "skin", hairlight = "leather", stem = "leather", sea = "leather", wool = "cloth", fawn = "cloth", russet = "cloth", dusk = "cloth", tawny = "cloth", ash = "cloth", stubble = "skin", halo = "glow", holy = "glow", gleam = "glow", paneblue = "glow", panepink = "glow", panegold = "glow", hair = "leather", sash = "cloth", barkwhite = "worm", marble = "concrete", gild = "glass", feather = "skin", peach = "skin", lilac = "skin", featherdark = "skin", scale = "glass", blood = "skin", eye = "skin", stained = "skin", steed = "glow", wick = "glow", armour2 = "armour", husk = "concrete", cloth2 = "cloth", quilt = "cloth", house = "cloth", sail = "cloth", concrete2 = "concrete", brick = "concrete", rubber = "leather", belt = "leather", duck = "skin", tooth = "skin", wormin = "skin", gut = "skin", gutrose = "skin", water = "skin", spice = "skin"}
## what each part does, see clockwork() in surf.gdshaderinc. 9: the body has small moving parts of its own, made with M.rig in models.py
const ANIM := {"belt1/body": 6, "belt2/body": 6, "belt3/body": 6, "sorter/body": 6, "tunnel/body": 6, "corner_l/body": 7, "corner_r/body": 8, "derrick/drill": 12, "miner/drill": 11, "sandpump/fan": 1, "turbine/rotor": 2, "assembler/arm": 4, "assembler/body": 9, "thumper/ram": 3, "thumper/call": 26, "hub/dish": 5, "repair/arm": 16, "turret/head": 13, "harpoon/head": 18, "solar/panel": 14, "seller/pod": 15, "seller/cloud": 33, "catapult/arm": 17, "door/leaf": 19, "harvester/tread": 10,
	"altar/body": 9, "rod/lamp": 9, "smelter/body": 9, "refinery/body": 9, "generator/body": 9, "reactor/body": 9, "windtrap/body": 9, "splitter/body": 9,
	"track_switch/body": 27, "track_cross/body": 27, "track_curve/body": 28, "steed/leg": 29, "steed/body": 30, "chariot/body": 30, "chariot_wheel/body": 30, "cart/body": 30, "cart_load/body": 30, "stop/goods": 31, "seine/crop": 34, "field/crop": 34, "vineyard/crop": 34, "table/dishes": 34, "hive/bees": 35, "bakehouse/body": 9,
	"garage/gate": 20, "study/orrery": 21, "study/sand": 22, "workshop/ram": 23, "workshop/stone": 24, "airfield/sock": 25, "pennon/cloth": 25, "trophy_veils/cloth": 36,
	"beast_lamb/body": 32, "beast_hart/body": 32, "beast_fox/body": 32, "beast_hare/body": 32, "beast_dove/body": 32, "beast_raven/body": 32, "beast_ass/body": 32, "beast_lion/body": 32, "servant/body": 37, "potter/wheel": 38}
static var _tex := {}; static var _mat := {}; static var _model := {}
static var guise: ImageTexture   ## see Figures.wear
static var joints: ImageTexture; static var capes: ImageTexture

static func tex(n: String) -> Texture2D:
	if not _tex.has(n): _tex[n] = _fit(load("res://assets/textures/%s.png" % n))
	return _tex[n]
static func kind(m: Material) -> String:   ## the name `slot` made it by
	for k in _mat: if _mat[k] == m: return String(k).get_slice("/", 0)
	return ""
## Half size on the lowest setting: the biggest level is left out. A processor that has to draw by itself (screenshots on
## machines without a graphics card) gets them unpacked, because it would unpack every texel at every read.
static func _fit(t: Texture2D) -> Texture2D:
	if DisplayServer.get_name() == "headless": return t
	var soft := RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_CPU
	if not soft and Settings.v.tex > 0: return t
	var i := t.get_image()
	@warning_ignore("integer_division")
	if Settings.v.tex == 0 and i.has_mipmaps(): i = Image.create_from_data(i.get_width() / 2, i.get_height() / 2, i.get_mipmap_count() > 1, i.get_format(), i.get_data().slice(i.get_mipmap_offset(1)))
	if soft and i.is_compressed(): i.decompress()
	return ImageTexture.create_from_image(i)
## A knight of the houses is drawn with two materials whatever its parts are made of: smoke and fire, and a sword.
static func _wraith(steel: bool) -> ShaderMaterial:
	var key := "wraith/%s" % steel
	if _mat.has(key): return _mat[key]
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/wraith.gdshader"); m.set_shader_parameter("steel", steel); var all := [m]
	if not steel: var a := ShaderMaterial.new(); a.shader = load("res://shaders/wraith_aura.gdshader"); m.next_pass = a; all.append(a)
	for q: ShaderMaterial in all: q.set_shader_parameter("noise_t", tex("noise")); q.set_shader_parameter("joints", joints); q.set_shader_parameter("capes", capes)
	_mat[key] = m; return m
static func slot(n: String, anim := 0, figure := false, flies := false) -> ShaderMaterial:
	var key := "%s/%d/%s/%s" % [n, anim, figure, flies]
	if _mat.has(key): return _mat[key]
	if n == "pilgrim":   # the multitude, see features/multitude.gd
		var cm := ShaderMaterial.new(); cm.shader = load("res://shaders/crowd.gdshader"); cm.set_shader_parameter("clips", ImageTexture.create_from_image(Image.create_from_data(48, 408, false, Image.FORMAT_RGBAH, NativeFigures.bake()))); cm.set_shader_parameter("noise_t", tex("noise")); _mat[key] = cm; return cm
	if LEAF.has(n):
		var L: Array = LEAF[n]; var lm := ShaderMaterial.new(); lm.shader = load("res://shaders/leaf.gdshader"); for p in [["tint", L[0]], ["tint2", L[1]], ["through", L[2]], ["sway", L[3]], ["rough", L[4]], ["form", L[5]], ["heart", L[6]], ["swell", 0.20 if n == "leafdark" else 0.37], ["metallic", 0.0], ["glow_power", 0.0], ["glow", Color.BLACK], ["noise_t", tex("noise")]]: lm.set_shader_parameter(p[0], p[1])
		_mat[key] = lm; return lm
	var s: Array = SLOTS.get(n, SLOTS.hull); var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % ("flame" if n == "flame" else ("gleam_figure" if figure else "gleam") if n == "gleam" else "figure" if figure else "steed" if n in ["steed", "wick"] else (n if n in ["pane", "tube", "paper"] else "surf")))
	for p in [["det", tex(s[0])], ["det_n", tex(s[0] + "_n")], ["tint", s[1]], ["uv_scale", s[2]], ["detail", s[3] * 0.35], ["bump", s[4] * 0.35], ["metallic", s[5] * 0.35], ["rough", lerpf(s[6], 0.7, 0.4)], ["dust", s[7] * 0.2], ["seams", s[8]], ["anim", anim]]: m.set_shader_parameter(p[0], p[1])
	for p in WEAR[SAME.get(n, n if WEAR.has(n) else "hull")]: m.set_shader_parameter(p[0], p[1])
	if n == "glow": m.set_shader_parameter("glow", Color(1.0, 0.44, 0.13)); m.set_shader_parameter("glow_power", 2.6)
	elif n == "halo": m.set_shader_parameter("glow", Color(1.0, 0.86, 0.52)); m.set_shader_parameter("glow_power", 2.6); m.set_shader_parameter("light", true)
	elif n in ["skin", "lip", "stubble"]: m.set_shader_parameter("glow", Color(1.0, 0.62, 0.42)); m.set_shader_parameter("glow_power", 0.21)
	elif n in ["feather", "peach", "lilac"]: m.set_shader_parameter("glow", {feather = Color(1.0, 0.95, 0.86), peach = Color(1.0, 0.60, 0.40), lilac = Color(0.62, 0.48, 1.0)}[n]); m.set_shader_parameter("glow_power", {feather = 0.16, peach = 0.30, lilac = 0.30}[n])   # light comes through them
	elif n == "bare": m.set_shader_parameter("glow", Color(1.0, 0.42, 0.40)); m.set_shader_parameter("glow_power", 0.22)   # what lies under the scales is soft, and lit
	elif n in ["gut", "gutrose"]: m.set_shader_parameter("glow", Color(0.62, 0.40, 0.92) if n == "gut" else Color(1.0, 0.55, 0.70)); m.set_shader_parameter("glow_power", 0.12)
	elif n == "eye": m.set_shader_parameter("tint", Color("ffab14")); m.set_shader_parameter("rough", 0.9); m.set_shader_parameter("glow", Color(1.0, 0.50, 0.03)); m.set_shader_parameter("glow_power", 0.30)
	elif n in ["rind", "pulp"]: m.set_shader_parameter("glow", Color(0.9, 0.03, 0.08) if n == "rind" else Color(1.0, 0.84, 0.62)); m.set_shader_parameter("glow_power", 0.18 if n == "rind" else 0.60)   # ripe: as if there were a light in it
	elif n == "dawn": m.set_shader_parameter("glow", Color(1.0, 0.70, 0.30)); m.set_shader_parameter("glow_power", 0.55)
	elif n == "stained": m.set_shader_parameter("glow", Color(1.0, 0.05, 0.03)); m.set_shader_parameter("glow_power", 2.2)
	elif n == "holy": m.set_shader_parameter("glow", Color(1.0, 0.985, 0.95)); m.set_shader_parameter("glow_power", 1.1 if figure else 2.6)   # the open eyes of whoever is holy. A face stays gentle: by night all that glows is three times as bright
	elif n.begins_with("pane") and n != "pane": m.set_shader_parameter("glow", {paneblue = Color(0.42, 0.55, 1.0), panepink = Color(1.0, 0.42, 0.52), panegold = Color(1.0, 0.72, 0.30)}[n]); m.set_shader_parameter("glow_power", 0.45)   # stained glass
	elif n == "glowblue": m.set_shader_parameter("glow", Color(0.22, 0.55, 1.0)); m.set_shader_parameter("glow_power", 2.4)
	elif n == "ember": m.set_shader_parameter("glow", Color(1.0, 0.09, 0.02)); m.set_shader_parameter("glow_power", 2.2)
	m.set_shader_parameter("noise_t", tex("noise")); m.set_shader_parameter("joint", 1 if n == "concrete" else (2 if n.begins_with("hull") or n.begins_with("armour_") else 0)); m.set_shader_parameter("macro", 0.0 if n.begins_with("glow") or n in ["glass", "belt", "water"] else (1.5 if n.begins_with("concrete") else 1.0))
	if n == "steed": m.set_shader_parameter("leg", anim == 29)
	elif n == "wick": m.set_shader_parameter("lamp", true)
	if n == "belt": m.set_shader_parameter("chevrons", true); m.set_shader_parameter("detail", 0.0); m.set_shader_parameter("bump", 0.0); m.set_shader_parameter("dust", 0.0); m.set_shader_parameter("wear", 0.0)
	if flies or anim == 32 or n in ["horn", "worm", "wormin", "gut", "gutrose", "tooth", "sail", "blade", "inner", "bark", "barkwhite", "gild", "feather", "featherdark", "scale", "blood"]: m.set_shader_parameter("settle", 0.0)
	if n in ["paint", "paint2", "oxide", "armour_a", "armour_b", "armour_c"]: m.set_shader_parameter("settle", 0.6)
	if anim == 32: m.set_shader_parameter("wear", 0.0); m.set_shader_parameter("moon", 0.30 if n == "band" else 0.08)   # nobody rubs the edge of an ear, and white wool is white at night
	if n == "sail": m.set_shader_parameter("through", 0.55)
	if figure:
		m.set_shader_parameter("flesh", n == "skin")
		m.set_shader_parameter("joints", joints); m.set_shader_parameter("capes", capes); m.set_shader_parameter("house_slot", n == "house"); m.set_shader_parameter("uv_scale", s[2] * 2.0)
		if n.begins_with("cloth") or n in ["house", "band", "cape"]: m.set_shader_parameter("soft", true)
		m.set_shader_parameter("dust", s[7] * 0.1)
	_mat[key] = m; return m

## The same material as part of a pilgrim: in a colour they chose. `part` and `hang` as in surf.gdshaderinc
const DYE := {skin = 0, lip = 1, stubble = 2, hair = 3, hairlight = 4, cloth = 5, wool = 6, leather = 7, cape = 8, band = 9, halo = 10}
static func dyed(n: String, part: int, hang := 0.0) -> ShaderMaterial:
	var key := "%s/0/true/%d/%.3f" % [n, part, hang]; if _mat.has(key): return _mat[key]
	var m: ShaderMaterial = slot(n, 0, true).duplicate(); _mat[key] = m; if n == "flame": return m
	m.set_shader_parameter("part", part); m.set_shader_parameter("hang", hang); m.set_shader_parameter("guise", guise); m.set_shader_parameter("dye", -1 if part == 1 and n == "leather" else DYE.get(n, -1)); return m
## -> [{name, mesh, xf}] with materials assigned. What people build has `shade` too: all that casts its shadow, see tools/shade_import.gd
static func model(n: String, figure := false, part := 0, hang := 0.0) -> Array:
	if _model.has(n): return _model[n]
	var r := []; var root: Node = (load("res://assets/models/%s.glb" % n) as PackedScene).instantiate()
	var of := n.substr(5, n.rfind("_") - 5) if n.begins_with("trim_") else n   # what the trim of a tier is laid over moves like the building, part for part
	var shades: Dictionary = {} if figure else root.get_meta("shades", {})
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var x := mi.transform; var q := mi.get_parent()
		while q is Node3D and q != root: x = q.transform * x; q = q.get_parent()
		var a: int = ANIM.get(of + "/" + mi.name, 34 if mi.name == "lamp" and of != n else 35 if mi.name == "light" and of != n else 0)
		for i in mi.mesh.get_surface_count():
			var om := mi.mesh.surface_get_material(i); if n == "lily" and om and om.resource_name == "gild": mi.mesh.surface_set_material(i, slot("pistil")); continue   # of gold leaf it would hang in the air when somebody treads the flower down
			mi.mesh.surface_set_material(i, _wraith(om != null and om.resource_name == "steel") if n in ["trooper", "champion"] and figure else dyed(om.resource_name, part, hang) if part else slot(om.resource_name if om else "hull", a, figure, n in Lifter.KIT))
		r.append({name = String(mi.name), mesh = mi.mesh, xf = x}); var shade: ArrayMesh = shades.get(String(mi.name)); if shade == null: continue
		r[-1].shade = shade; for i in shade.get_surface_count(): shade.surface_set_material(i, slot(shade.surface_get_material(i).resource_name, a))
	root.free(); _model[n] = r; return r

## A Node3D with one MeshInstance3D per part.
static func node(n: String) -> Node3D:
	var r := Node3D.new(); r.name = n
	for p in model(n): var m := MeshInstance3D.new(); m.name = p.name; m.mesh = p.mesh; m.transform = p.xf; r.add_child(m)
	if n == "thopter": Flyer.pose(r, 0.0, 0.0, 0.0, 0.0, 0.0)
	if n in Flyer.BIRDS: Flyer.wings(r, 0.0, 0.0, 0.0, 0.0, 1.0, 1.0, Vector2.ZERO)
	if n == "harvester": EntView.treads(r)
	if n in Lifter.KIT: Lifter.dress(r)
	return r
## The same mesh with fewer triangles: the simpler shapes made at import, none further than `off` metres from the true one.
static func plainer(mesh: ArrayMesh, off: float) -> ArrayMesh:
	var all: Array = mesh.get("_surfaces"); var r := ArrayMesh.new(); var out := []
	for d: Dictionary in all:
		var q := d.duplicate(); var lods: Array = d.get("lods", []); q.erase("lods"); var wide := 2 if d.vertex_count <= 65536 else 4   # [distance, indices, distance, indices ..]
		if lods and lods[0] > 0.0001: for i in range(0, lods.size(), 2): if lods[i] <= off: q.index_data = lods[i + 1]; q.index_count = lods[i + 1].size() / wide
		out.append(q)
	r.set("_surfaces", out); return r
## Light that is added to what lies behind it, without shading.
static func additive(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.albedo_color = c; return m
## One triangle with the vertex layout of a mesh that is built later, to draw behind the loading cover.
static func triangle(coloured := true) -> ArrayMesh:
	var l := []; l.resize(Mesh.ARRAY_MAX); l[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP]); l[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK]); l[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1])
	if coloured: l[Mesh.ARRAY_COLOR] = PackedColorArray([Color.RED, Color.RED, Color.RED])
	var a := ArrayMesh.new(); a.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, l); return a
## A copy of a building, a little larger, all in one material: the glow on what the crosshair is on. Added to `into`.
static func glow_copy(into: Node, shape: String, xf: Transform3D, mat: Material) -> Array[MultiMeshInstance3D]:
	var l: Array[MultiMeshInstance3D] = []
	for part in model(shape):
		var n := multi(part.mesh, 1, false); n.material_override = mat; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; into.add_child(n); l.append(n)
		n.multimesh.set_instance_transform(0, xf.scaled_local(Vector3.ONE * 1.02) * part.xf); n.multimesh.visible_instance_count = 1
	return l
static func multi(mesh: Mesh, cap: int, custom := true, colors := false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = custom; mm.use_colors = colors; mm.mesh = mesh; mm.instance_count = cap; mm.visible_instance_count = 0
	var i := MultiMeshInstance3D.new(); i.multimesh = mm; return i
