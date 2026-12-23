-- Generated from game/build/goobers.mjs — bone hierarchies and idle animations for all 20 Goobers.
return {
	Bananchik = {
		Bones = {
			{ Name = "Body", Pivot = Vector3.new(0, 0.43, 0), Parent = 0, Anims = { { "swayZ", 6, 2.2, 0 }, { "bob", 0.0602, 4.4, 0 } } },
			{ Name = "ArmL", Pivot = Vector3.new(-1.505, 2.752, 0), Parent = 1, Anims = { { "swayZ", 9, 2.2, 1 } } },
			{ Name = "ArmR", Pivot = Vector3.new(0.688, 2.666, 0), Parent = 1, Anims = { { "swayZ", 26, 6.5, 0 } } },
		},
	},
	Jelly = {
		Bones = {
			{ Name = "Body", Pivot = Vector3.new(0, 0.086, 0), Parent = 0, Anims = { { "hop", 0.473, 3.1, 0 }, { "squash", 0.09, 6.2, -1.2 } } },
			{ Name = "Cherry", Pivot = Vector3.new(0.086, 4.214, 0), Parent = 1, Anims = { { "swayZ", 12, 6.2, 0 } } },
		},
	},
	PotatoDude = {
		Bones = {
			{ Name = "Body", Pivot = Vector3.new(0, 0.47, 0), Parent = 0, Anims = { { "swayZ", 5, 2.8, 0 }, { "swayX", 3, 2.1, 0 } } },
			{ Name = "Cap", Pivot = Vector3.new(0.188, 4.136, 0.188), Parent = 1, Anims = { { "swayX", 4, 2.8, 1 } } },
			{ Name = "Feet", Pivot = Vector3.new(0, 0, 0), Parent = 0, Anims = {  } },
			{ Name = "ArmL", Pivot = Vector3.new(-1.504, 2.444, 0), Parent = 1, Anims = { { "swayZ", 10, 2.8, 0 } } },
			{ Name = "ArmR", Pivot = Vector3.new(1.598, 2.538, 0), Parent = 1, Anims = { { "swayZ", -10, 2.8, 0 } } },
		},
	},
	MushroomMan = {
		Bones = {
			{ Name = "Body", Pivot = Vector3.new(0, 0.392, 0), Parent = 0, Anims = { { "bob", 0.0784, 2.6, 0 } } },
			{ Name = "Cap", Pivot = Vector3.new(0, 2.94, 0), Parent = 1, Anims = { { "swayZ", 5, 1.9, 0 }, { "swayX", 4, 2.6, 0 } } },
			{ Name = "Feet", Pivot = Vector3.new(0, 0, 0), Parent = 0, Anims = {  } },
			{ Name = "ArmL", Pivot = Vector3.new(-1.225, 1.666, 0), Parent = 1, Anims = { { "swayZ", 8, 2.6, 0 } } },
			{ Name = "Cane", Pivot = Vector3.new(1.666, 1.372, -0.392), Parent = 1, Anims = { { "swayX", 7, 2.6, 0 } } },
		},
	},
	SockGoblin = {
		Bones = {
			{ Name = "Body", Pivot = Vector3.new(0, 0, 0), Parent = 0, Anims = {  } },
			{ Name = "Sock", Pivot = Vector3.new(0, 0.258, 0), Parent = 0, Anims = { { "swayZ", 3, 2.1, 0 } } },
			{ Name = "Head", Pivot = Vector3.new(0, 2.924, 0.387), Parent = 2, Anims = { { "bob", 0.2752, 1.7, 0 }, { "swayY", 12, 1.1, 0 } } },
		},
	},
	PeaKing = {
		Bones = {
			{ Name = "Pod", Pivot = Vector3.new(0, 0, 0), Parent = 0, Anims = { { "swayZ", 3, 2.4, 0 } } },
			{ Name = "Body", Pivot = Vector3.new(0, 0.86, 0), Parent = 1, Anims = { { "bob", 0.086, 2.4, 0 } } },
			{ Name = "PeaL", Pivot = Vector3.new(-1.763, 0.86, 0.172), Parent = 1, Anims = { { "hop", 0.258, 3.4, 0 } } },
			{ Name = "PeaR", Pivot = Vector3.new(1.763, 0.86, 0.172), Parent = 1, Anims = { { "hop", 0.258, 3.4, 1.4 } } },
			{ Name = "Crown", Pivot = Vector3.new(0, 3.526, 0), Parent = 2, Anims = { { "bob", 0.1032, 4.8, 0 }, { "swayZ", 5, 2.4, 0 } } },
			{ Name = "Scepter", Pivot = Vector3.new(1.376, 1.634, -0.688), Parent = 2, Anims = { { "swayX", 9, 2.4, 0 } } },
		},
	},
	BubblegumRhino = {
		Bones = {
			{ Name = "Body", Pivot = Vector3.new(0, 1.2, 0.48), Parent = 0, Anims = { { "bob", 0.064, 2.6, 0 }, { "swayZ", 2, 1.8, 0 } } },
			{ Name = "Tail", Pivot = Vector3.new(0, 2.4, 2.24), Parent = 1, Anims = { { "swayY", 24, 5, 0 } } },
			{ Name = "Feet", Pivot = Vector3.new(0, 0, 0), Parent = 0, Anims = {  } },
			{ Name = "Head", Pivot = Vector3.new(0, 2.56, -0.96), Parent = 1, Anims = { { "swayX", 5, 1.9, 0 }, { "swayY", 6, 1.2, 0 } } },
			{ Name = "Bubble", Pivot = Vector3.new(0, 2.08, -3), Parent = 4, Anims = { { "pulse", 0.38, 1.6, 0 } } },
		},
	},
	ToastGhost = {
		Bones = {
			{ Name = "Body", Pivot = Vector3.new(0, 2.944, 0), Parent = 0, Anims = { { "bob", 0.368, 1.7, 0 }, { "swayZ", 5, 1.3, 0 }, { "swayX", 6, 1.1, 0 } } },
			{ Name = "Drip0", Pivot = Vector3.new(-1.3064, 2.024, 0), Parent = 1, Anims = { { "swayX", 14, 2.2, 0 } } },
			{ Name = "Drip1", Pivot = Vector3.new(-0.4416, 2.024, 0), Parent = 1, Anims = { { "swayX", 14, 2.2, 1.1 } } },
			{ Name = "Drip2", Pivot = Vector3.new(0.46, 2.024, 0), Parent = 1, Anims = { { "swayX", 14, 2.2, 2.2 } } },
			{ Name = "Drip3", Pivot = Vector3.new(1.3064, 2.024, 0), Parent = 1, Anims = { { "swayX", 14, 2.2, 3.3 } } },
			{ Name = "ArmL", Pivot = Vector3.new(-1.656, 3.496, 0), Parent = 1, Anims = { { "swayZ", -16, 3.2, 0 } } },
			{ Name = "ArmR", Pivot = Vector3.new(1.656, 3.496, 0), Parent = 1, Anims = { { "swayZ", 16, 3.2, 0 } } },
		},
	},
	CactusCat = {
		Bones = {
			{ Name = "Pot", Pivot = Vector3.new(0, 0, 0), Parent = 0, Anims = {  } },
			{ Name = "Body", Pivot = Vector3.new(0, 1.472, 0), Parent = 1, Anims = { { "swayZ", 4, 2, 0 }, { "swayX", 2, 1.4, 0 } } },
			{ Name = "EarL", Pivot = Vector3.new(-0.736, 4.876, 0), Parent = 2, Anims = { { "swayZ", -5, 4.1, -1 } } },
			{ Name = "EarR", Pivot = Vector3.new(0.736, 4.876, 0), Parent = 2, Anims = { { "swayZ", 5, 4.1, 1 } } },
			{ Name = "ArmL", Pivot = Vector3.new(-1.288, 2.852, 0), Parent = 2, Anims = { { "swayZ", 5, 2.6, 0 } } },
			{ Name = "ArmR", Pivot = Vector3.new(1.288, 2.484, 0), Parent = 2, Anims = { { "swayZ", -5, 2.6, 0.6 } } },
			{ Name = "Tail", Pivot = Vector3.new(0, 1.656, 1.012), Parent = 1, Anims = { { "swayZ", 14, 2.4, 0 }, { "swayX", 6, 1.7, 0 } } },
			{ Name = "Flower", Pivot = Vector3.new(0.138, 5.29, -0.092), Parent = 2, Anims = { { "spinY", 0, 0.7, 0 } } },
		},
	},
	WaffleSlug = {
		Bones = {
			{ Name = "Body", Pivot = Vector3.new(0, 0.184, 0), Parent = 0, Anims = { { "moveZ", 0.1472, 1.6, 0 } } },
			{ Name = "Head", Pivot = Vector3.new(0, 1.288, -1.656), Parent = 1, Anims = { { "swayX", 5, 1.6, 0 }, { "swayY", 9, 1, 0 } } },
			{ Name = "StalkL", Pivot = Vector3.new(-0.46, 2.944, -2.162), Parent = 2, Anims = { { "swayZ", 9, 2.3, -1 }, { "swayX", 7, 1.9, -2 } } },
			{ Name = "StalkR", Pivot = Vector3.new(0.46, 2.944, -2.162), Parent = 2, Anims = { { "swayZ", 9, 2.3, 1 }, { "swayX", 7, 1.9, 2 } } },
			{ Name = "Shell", Pivot = Vector3.new(0, 1.104, 0.828), Parent = 1, Anims = { { "swayX", 4, 1.6, 1 } } },
		},
	},
	PuddingKnight = {
		Bones = {
			{ Name = "Plate", Pivot = Vector3.new(0, 0, 0), Parent = 0, Anims = {  } },
			{ Name = "Body", Pivot = Vector3.new(0, 0.3, 0), Parent = 1, Anims = { { "squash", 0.045, 5.2, 0 }, { "swayZ", 3, 2.6, 0 } } },
			{ Name = "Crown", Pivot = Vector3.new(0, 3.5, 0), Parent = 2, Anims = { { "bob", 0.08, 5.2, 0 }, { "swayZ", 6, 2.6, 0 } } },
			{ Name = "Lance", Pivot = Vector3.new(2.2, 1.8, -0.6), Parent = 2, Anims = { { "swayX", 7, 2.6, 0 }, { "bob", 0.1, 2.6, 0 } } },
			{ Name = "Shield", Pivot = Vector3.new(-2.1, 1.7, -0.7), Parent = 2, Anims = { { "swayY", 8, 2.1, 0 } } },
		},
	},
	DiscoDuck = {
		Bones = {
			{ Name = "Body", Pivot = Vector3.new(0, 0.656, 0), Parent = 0, Anims = { { "swayZ", 9, 4.6, 0 }, { "hop", 0.1476, 4.6, 0 } } },
			{ Name = "Head", Pivot = Vector3.new(0, 2.46, -0.246), Parent = 1, Anims = { { "swayX", 9, 9.2, 0 }, { "swayY", 12, 2.3, 0 } } },
			{ Name = "WingL", Pivot = Vector3.new(-1.189, 2.132, 0.328), Parent = 1, Anims = { { "swayZ", -26, 9.2, 0 } } },
			{ Name = "WingR", Pivot = Vector3.new(1.189, 2.132, 0.328), Parent = 1, Anims = { { "swayZ", 26, 9.2, 0 } } },
			{ Name = "Feet", Pivot = Vector3.new(0, 0, 0), Parent = 0, Anims = {  } },
			{ Name = "Ball", Pivot = Vector3.new(0, 6.027, -0.328), Parent = 0, Anims = { { "spinY", 0, 1.6, 0 }, { "bob", 0.0984, 2.3, 0 } } },
		},
	},
	NoodleDragon = {
		Bones = {
			{ Name = "Body", Pivot = Vector3.new(0, 0, 0), Parent = 0, Anims = {  } },
			{ Name = "Bowl", Pivot = Vector3.new(0, 0, 0), Parent = 0, Anims = { { "swayZ", 1.5, 1.4, 0 } } },
			{ Name = "N0", Pivot = Vector3.new(0.741, 1.677, 0.663), Parent = 2, Anims = { { "moveX", 0.0936, 2.2, 0 } } },
			{ Name = "N1", Pivot = Vector3.new(0.663, 2.34, 0.585), Parent = 2, Anims = { { "moveX", 0.1326, 2.2, -0.75 } } },
			{ Name = "N2", Pivot = Vector3.new(0.156, 2.925, 0.429), Parent = 2, Anims = { { "moveX", 0.1716, 2.2, -1.5 } } },
			{ Name = "N3", Pivot = Vector3.new(-0.429, 3.432, 0.273), Parent = 2, Anims = { { "moveX", 0.2106, 2.2, -2.25 } } },
			{ Name = "N4", Pivot = Vector3.new(-0.429, 4.056, 0.039), Parent = 2, Anims = { { "moveX", 0.2496, 2.2, -3 } } },
			{ Name = "N5", Pivot = Vector3.new(0.039, 4.524, -0.195), Parent = 2, Anims = { { "moveX", 0.2886, 2.2, -3.75 } } },
			{ Name = "Head", Pivot = Vector3.new(0.039, 4.602, -0.234), Parent = 2, Anims = { { "moveX", 0.3276, 2.2, -4.4 }, { "swayY", 12, 1.1, 0 }, { "swayX", 5, 2.2, 0 } } },
		},
	},
	MoonHamster = {
		Bones = {
			{ Name = "Body", Pivot = Vector3.new(0, 2.706, 0), Parent = 0, Anims = { { "bob", 0.082, 4, 0 }, { "swayZ", 4, 2, 0 } } },
			{ Name = "Moon", Pivot = Vector3.new(0, 1.394, 0), Parent = 0, Anims = { { "spinX", 0, -0.8, 0 } } },
			{ Name = "Star", Pivot = Vector3.new(0, 3.28, -1.394), Parent = 1, Anims = { { "swayZ", 14, 3, 0 }, { "bob", 0.0492, 4, 0 } } },
		},
	},
	SodaCyclops = {
		Bones = {
			{ Name = "Body", Pivot = Vector3.new(0, 0.672, 0), Parent = 0, Anims = { { "swayZ", 5, 3.2, 0 }, { "bob", 0.0588, 6.4, 0 } } },
			{ Name = "ArmL", Pivot = Vector3.new(-1.344, 2.436, 0), Parent = 1, Anims = { { "swayZ", -16, 3.2, 0 }, { "swayX", 10, 2.4, 0 } } },
			{ Name = "ArmR", Pivot = Vector3.new(1.344, 2.436, 0), Parent = 1, Anims = { { "swayZ", 16, 3.2, 0 }, { "swayX", 10, 2.4, 0 } } },
			{ Name = "Feet", Pivot = Vector3.new(0, 0, 0), Parent = 0, Anims = {  } },
			{ Name = "Fizz0", Pivot = Vector3.new(-1.596, 3.528, -0.504), Parent = 0, Anims = { { "rise", 1.848, 0.42, 0 } } },
			{ Name = "Fizz1", Pivot = Vector3.new(1.68, 3.864, 0.252), Parent = 0, Anims = { { "rise", 1.848, 0.42, 0.36 } } },
			{ Name = "Fizz2", Pivot = Vector3.new(-0.588, 5.208, -0.672), Parent = 0, Anims = { { "rise", 1.848, 0.42, 0.7 } } },
		},
	},
	LaserLlama = {
		Bones = {
			{ Name = "Body", Pivot = Vector3.new(0, 1.64, 0.492), Parent = 0, Anims = { { "bob", 0.0656, 2.4, 0 }, { "swayZ", 2, 1.6, 0 } } },
			{ Name = "Feet", Pivot = Vector3.new(0, 0, 0), Parent = 0, Anims = {  } },
			{ Name = "Head", Pivot = Vector3.new(0, 3.28, -0.574), Parent = 1, Anims = { { "swayX", 5, 2.4, 0 }, { "swayY", 16, 1.2, 0 } } },
			{ Name = "GunL", Pivot = Vector3.new(-0.984, 4.018, 0.738), Parent = 1, Anims = { { "swayX", 6, 1.7, -1 }, { "swayY", 6, 1.3, -1 } } },
			{ Name = "GunR", Pivot = Vector3.new(0.984, 4.018, 0.738), Parent = 1, Anims = { { "swayX", 6, 1.7, 1 }, { "swayY", 6, 1.3, 1 } } },
		},
	},
	KingBublik = {
		Bones = {
			{ Name = "Body", Pivot = Vector3.new(0, 0.792, 0), Parent = 0, Anims = { { "swayZ", 7, 2.1, 0 }, { "bob", 0.0704, 4.2, 0 } } },
			{ Name = "Crown", Pivot = Vector3.new(0, 5.808, 0), Parent = 1, Anims = { { "bob", 0.1056, 4.2, 0 }, { "swayZ", 5, 2.1, 0 } } },
			{ Name = "Feet", Pivot = Vector3.new(0, 0, 0), Parent = 0, Anims = {  } },
			{ Name = "ArmL", Pivot = Vector3.new(-2.2, 2.992, 0), Parent = 1, Anims = { { "swayZ", 12, 2.1, 0 } } },
			{ Name = "Scepter", Pivot = Vector3.new(2.288, 2.904, 0), Parent = 1, Anims = { { "swayX", 8, 2.1, 0 } } },
		},
	},
	VolcanoPenguin = {
		Bones = {
			{ Name = "Body", Pivot = Vector3.new(0, 0.344, 0), Parent = 0, Anims = { { "swayZ", 7, 2.6, 0 }, { "swayY", 5, 2.6, 1.5 } } },
			{ Name = "Volcano", Pivot = Vector3.new(0, 4.214, 0), Parent = 1, Anims = { { "swayZ", 3, 5.2, 0 } } },
			{ Name = "Bomb0", Pivot = Vector3.new(-0.43, 6.364, 0.086), Parent = 2, Anims = { { "hop", 0.774, 3.4, 0 }, { "spinX", 0, 3, 0 } } },
			{ Name = "Bomb1", Pivot = Vector3.new(0.387, 6.536, 0.086), Parent = 2, Anims = { { "hop", 0.774, 3.4, 0.99 }, { "spinX", 0, 3, 0 } } },
			{ Name = "Bomb2", Pivot = Vector3.new(0, 6.708, 0.086), Parent = 2, Anims = { { "hop", 0.774, 3.4, 1.98 }, { "spinX", 0, 3, 0 } } },
			{ Name = "WingL", Pivot = Vector3.new(-1.376, 2.924, 0), Parent = 1, Anims = { { "swayZ", -22, 5.2, 0 } } },
			{ Name = "WingR", Pivot = Vector3.new(1.376, 2.924, 0), Parent = 1, Anims = { { "swayZ", 22, 5.2, 0 } } },
			{ Name = "Feet", Pivot = Vector3.new(0, 0, 0), Parent = 0, Anims = {  } },
		},
	},
	RainbowGoober = {
		Bones = {
			{ Name = "Cloud", Pivot = Vector3.new(0, 0, 0), Parent = 0, Anims = { { "swayY", 6, 0.9, 0 } } },
			{ Name = "Body", Pivot = Vector3.new(0, 0.88, 0), Parent = 1, Anims = { { "hop", 0.308, 2.4, 0 }, { "swayZ", 4, 2.4, 0 } } },
			{ Name = "HornL", Pivot = Vector3.new(-0.44, 5.192, 0), Parent = 2, Anims = { { "swayZ", 12, 4.8, -0.6 } } },
			{ Name = "HornR", Pivot = Vector3.new(0.44, 5.192, 0), Parent = 2, Anims = { { "swayZ", 12, 4.8, 0.6 } } },
			{ Name = "WingL", Pivot = Vector3.new(-1.496, 3.168, 0.792), Parent = 2, Anims = { { "swayY", -20, 4.8, 0 } } },
			{ Name = "WingR", Pivot = Vector3.new(1.496, 3.168, 0.792), Parent = 2, Anims = { { "swayY", 20, 4.8, 0 } } },
			{ Name = "Arch", Pivot = Vector3.new(0, 0.528, 1.672), Parent = 1, Anims = { { "bob", 0.0704, 1.8, 0 } } },
			{ Name = "Orbit", Pivot = Vector3.new(0, 2.992, 0), Parent = 1, Anims = { { "spinY", 0, 1.1, 0 } } },
		},
	},
	CosmicPotato = {
		Bones = {
			{ Name = "Body", Pivot = Vector3.new(0, 3.6, 0), Parent = 0, Anims = { { "bob", 0.315, 1.3, 0 }, { "swayZ", 5, 0.9, 0 }, { "swayX", 4, 1.1, 0 } } },
			{ Name = "ArmL", Pivot = Vector3.new(-1.71, 3.24, 0), Parent = 1, Anims = { { "swayZ", -9, 1.3, 0 } } },
			{ Name = "ArmR", Pivot = Vector3.new(1.71, 3.24, 0), Parent = 1, Anims = { { "swayZ", 9, 1.3, 0 } } },
			{ Name = "Portal", Pivot = Vector3.new(0, 0.09, 0), Parent = 0, Anims = { { "spinY", 0, -0.8, 0 } } },
			{ Name = "OrbitA", Pivot = Vector3.new(0, 3.6, 0), Parent = 1, Anims = { { "spinY", 0, 0.9, 0 } } },
			{ Name = "OrbitB", Pivot = Vector3.new(0, 3.6, 0), Parent = 1, Anims = { { "spinY", 0, -0.65, 0 } } },
		},
	},
}
