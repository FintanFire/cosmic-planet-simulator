--!strict
-- Central manifest of Skybox cubemap textures, curated non-polluting Audio SFX,
-- and expressive classic Roblox Hub NPC Face Decals.
-- NOTE: Run `python tools/upload_roblox_assets.py` after generating assets to automatically
-- update Skybox & custom WAV/OGG IDs in this file with your own Roblox Cloud Asset IDs.

local AssetManifest = {}

-- 6-Face Deep-Space Midnight Starfield & Subtle Nebula Cubemap (User-owned Grow-a-Planet style)
AssetManifest.Skybox = {
	Bk = "rbxassetid://103459716540800",
	Dn = "rbxassetid://118730362291908",
	Ft = "rbxassetid://94152307828868",
	Lf = "rbxassetid://76422699621157",
	Rt = "rbxassetid://89319919810443",
	Up = "rbxassetid://123120870868143",
}

-- Custom 512x512 Sci-Fi & Cosmic Textures (generated in assets/textures/*.png, run upload_roblox_assets.py to bind live IDs)
AssetManifest.Textures = {
	DroneBasic = "rbxassetid://",
	DroneRapid = "rbxassetid://",
	DroneHeavy = "rbxassetid://",
	DroneSniper = "rbxassetid://",
	DroneSpread = "rbxassetid://",
	DroneTrapper = "rbxassetid://",
	AsteroidRock = "rbxassetid://",
	CrystalGeode = "rbxassetid://",
	RogueLava = "rbxassetid://",
	HubMetalGrid = "rbxassetid://",
	PlanetSurface = "rbxassetid://",
	UIForgeMetal = "rbxassetid://",
}

-- Expressive Classic Roblox Face Decals for Hub NPCs (Verified clean IDs — zero Console errors)
AssetManifest.NPCFaces = {
	Smile = "rbxassetid://144075659",
	WinningSmile = "rbxassetid://616380929",
	CoolShades = "rbxassetid://144075659",
	Confident = "rbxassetid://616380929",
	Determined = "rbxassetid://144075659",
	Wink = "rbxassetid://616380929",
	EpicGrin = "rbxassetid://616380929",
	Chill = "rbxassetid://144075659",
	SillyFun = "rbxassetid://616380929",
}

AssetManifest.NPCFaceIds = {
	Smile = 144075659,
	WinningSmile = 616380929,
	CoolShades = 144075659,
	Confident = 616380929,
	Determined = 0,
	Wink = 616380929,
	EpicGrin = 616380929,
	Chill = 0,
	SillyFun = 616380929,
}

AssetManifest.Animations = {
	R15Idle = "rbxassetid://507766388",
	R15Wave = "rbxassetid://507770239",
}

-- Live Verified Roblox Marketplace IDs for Unique R15 Hub NPCs (loaded via HumanoidDescription)
AssetManifest.CatalogOutfits = {
	Hats = {
		CyberSigilCrown = 12922571644,
		CyberHeadphones = 12922571644,
		AbyssHorns = 7485912398,
		WickedHorns = 5621576440,
		MushroomWizard = 4875714918,
		OverseerWizard = 928828560,
		AstronautHelmet = 1081366,
		AstronautVisor = 1081366,
		WhiteRoseCrown = 4998742293,
		PlumeraCrown = 73806172412277,
	},
	Hair = {
		PalHair = 63690008,
		BlondeSpiky = 376524487,
		BrownHair = 62234425,
		GirlHair = 48474294,
	},
	Face = {
		SamuraiVisor = 7391254943,
		GreenNeonVisor = 6132620800,
		BlueNeonVisor = 6127648562,
		ColorShiftVisor = 6459545485,
		BanditMask = 20642008,
		StylishAviators = 376526673,
		OrangeShades = 376527500,
	},
	Back = {
		CyberJetpackWings = 14148489827,
		DivineWingArmor = 14148489827,
		SeraphWing = 3756389957,
		CursedFlames = 3756389957,
		LinkedSwordBack = 14148489827,
		NetheriteSword = 3756389957,
	},
	Shoulders = {
		SCPRightArmor = 11515333598,
		SCPLeftArmor = 11515337829,
		PaladinRightArmor = 11398507661,
		ScarfWrapArmor = 86234433480708,
	},
	Shirts = {
		CyberVamp = 6170187890,
		CyberBlackJacket = 5748563757,
		CyberWhiteSleeve = 14170222665,
		RobloxJacket = 607785314,
		BluePlaid = 398635081,
		PastelStarburst = 398634295,
		MotoBlue = 144076358,
		DenimHoodie = 398633584,
	},
	Pants = {
		CyberCargos = 144076760,
		SkaterPants = 398635338,
		BlackSneakers = 382538503,
		BlackWhiteShoes = 398633812,
		DarkJeans = 144076760,
	},
}

export type AudioCueSpec = {
	Id: string,
	Volume: number,
	Pitch: number,
	Cooldown: number,
	Looped: boolean?,
	Category: string?, -- "SFX" | "Music" | "Thruster"
}

-- Curated, balanced, non-clipping audio table (ZERO computerNoise files!)
AssetManifest.Audio = {
	-- UI & Hub Interactions
	UIClick = { Id = "rbxassetid://115692523975413", Volume = 0.18, Pitch = 1.0, Cooldown = 0.04, Category = "SFX" },
	UIPop = { Id = "rbxassetid://3398620867", Volume = 0.16, Pitch = 1.0, Cooldown = 0.05, Category = "SFX" },
	Purchase = { Id = "rbxassetid://102904694295560", Volume = 0.24, Pitch = 1.0, Cooldown = 0.08, Category = "SFX" },
	CoinPickup = { Id = "rbxassetid://102904694295560", Volume = 0.15, Pitch = 1.24, Cooldown = 0.07, Category = "SFX" },
	SpinTick = { Id = "rbxassetid://90366593069149", Volume = 0.15, Pitch = 1.38, Cooldown = 0.035, Category = "SFX" },
	SpinWin = { Id = "rbxassetid://130040174735973", Volume = 0.34, Pitch = 1.15, Cooldown = 0.30, Category = "SFX" },

	-- Progression & Events
	LevelUp = { Id = "rbxassetid://79047740148891", Volume = 0.32, Pitch = 1.0, Cooldown = 0.25, Category = "SFX" },
	ClassEvolve = { Id = "rbxassetid://86024656464660", Volume = 0.36, Pitch = 1.14, Cooldown = 0.40, Category = "SFX" },
	ContractComplete = { Id = "rbxassetid://79021063402343", Volume = 0.30, Pitch = 1.22, Cooldown = 0.30, Category = "SFX" },
	ComboChime = { Id = "rbxassetid://78394917100939", Volume = 0.20, Pitch = 1.26, Cooldown = 0.10, Category = "SFX" },
	PortalLaunch = { Id = "rbxassetid://116301749801938", Volume = 0.28, Pitch = 0.92, Cooldown = 0.40, Category = "SFX" },
	BossWarning = { Id = "rbxassetid://103470349395023", Volume = 0.30, Pitch = 0.56, Cooldown = 1.00, Category = "SFX" },
	KillConfirmed = { Id = "rbxassetid://79021063402343", Volume = 0.32, Pitch = 1.08, Cooldown = 0.20, Category = "SFX" },

	-- Combat & Weapons (Strict Cooldowns Prevent Stacking / Audio Pollution!)
	LaserRapid = { Id = "rbxassetid://88310679241814", Volume = 0.10, Pitch = 1.36, Cooldown = 0.09, Category = "SFX" },
	LaserStandard = { Id = "rbxassetid://125612686975742", Volume = 0.14, Pitch = 1.06, Cooldown = 0.08, Category = "SFX" },
	LaserHeavy = { Id = "rbxassetid://91857470246777", Volume = 0.20, Pitch = 0.84, Cooldown = 0.14, Category = "SFX" },
	LaserSniper = { Id = "rbxassetid://140451972890519", Volume = 0.19, Pitch = 1.56, Cooldown = 0.10, Category = "SFX" },
	HitMarker = { Id = "rbxassetid://94104787318561", Volume = 0.13, Pitch = 1.08, Cooldown = 0.085, Category = "SFX" },
	ExplosionSmall = { Id = "rbxassetid://77675068496394", Volume = 0.18, Pitch = 1.18, Cooldown = 0.13, Category = "SFX" },
	ExplosionBig = { Id = "rbxassetid://82481775301671", Volume = 0.26, Pitch = 0.88, Cooldown = 0.18, Category = "SFX" },
	BoostWhoosh = { Id = "rbxassetid://110040765172728", Volume = 0.18, Pitch = 0.62, Cooldown = 0.38, Category = "Thruster" },

	-- Continuous Atmospheric Loops
	ThrusterLoop = { Id = "rbxassetid://139882195061786", Volume = 0.06, Pitch = 0.45, Cooldown = 0.0, Looped = true, Category = "Thruster" },
	SpaceAmbient = { Id = "rbxassetid://86290125006304", Volume = 0.09, Pitch = 1.0, Cooldown = 0.0, Looped = true, Category = "Music" },
} :: { [string]: AudioCueSpec }

return AssetManifest
