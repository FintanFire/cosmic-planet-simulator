--!strict
-- Central manifest of Skybox cubemap textures, curated non-polluting Audio SFX,
-- and expressive classic Roblox Hub NPC Face Decals.
-- NOTE: Run `python tools/upload_roblox_assets.py` after generating assets to automatically
-- update Skybox & custom WAV/OGG IDs in this file with your own Roblox Cloud Asset IDs.

local AssetManifest = {}

-- 6-Face Deep-Space Nebula + Starfield Cubemap (defaulting to verified space skybox until cubemap faces upload)
AssetManifest.Skybox = {
	Bk = "rbxassetid://91532886681234",
	Dn = "rbxassetid://91532886681234",
	Ft = "rbxassetid://91532886681234",
	Lf = "rbxassetid://91532886681234",
	Rt = "rbxassetid://91532886681234",
	Up = "rbxassetid://91532886681234",
}

-- Expressive Classic Roblox Face Decals for Hub NPCs (zero ugly visors!)
AssetManifest.NPCFaces = {
	Smile = "rbxassetid://144075659",
	WinningSmile = "rbxassetid://616380929",
	CoolShades = "rbxassetid://10444970",
	Confident = "rbxassetid://10144942",
	Determined = "rbxassetid://10344445",
	Wink = "rbxassetid://10714151",
	EpicGrin = "rbxassetid://229313524",
	Chill = "rbxassetid://10724855",
	SillyFun = "rbxassetid://2035264",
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
	UIClick = { Id = "rbxassetid://6895079853", Volume = 0.18, Pitch = 1.0, Cooldown = 0.04, Category = "SFX" },
	UIPop = { Id = "rbxassetid://3398620867", Volume = 0.16, Pitch = 1.0, Cooldown = 0.05, Category = "SFX" },
	Purchase = { Id = "rbxassetid://138129320", Volume = 0.24, Pitch = 1.0, Cooldown = 0.08, Category = "SFX" },
	CoinPickup = { Id = "rbxassetid://138129320", Volume = 0.15, Pitch = 1.24, Cooldown = 0.07, Category = "SFX" },
	SpinTick = { Id = "rbxassetid://6895079853", Volume = 0.15, Pitch = 1.38, Cooldown = 0.035, Category = "SFX" },
	SpinWin = { Id = "rbxassetid://2686079706", Volume = 0.34, Pitch = 1.15, Cooldown = 0.30, Category = "SFX" },

	-- Progression & Events
	LevelUp = { Id = "rbxassetid://2686079706", Volume = 0.32, Pitch = 1.0, Cooldown = 0.25, Category = "SFX" },
	ClassEvolve = { Id = "rbxassetid://2686079706", Volume = 0.36, Pitch = 1.14, Cooldown = 0.40, Category = "SFX" },
	ContractComplete = { Id = "rbxassetid://2686079706", Volume = 0.30, Pitch = 1.22, Cooldown = 0.30, Category = "SFX" },
	ComboChime = { Id = "rbxassetid://3398620867", Volume = 0.20, Pitch = 1.26, Cooldown = 0.10, Category = "SFX" },
	PortalLaunch = { Id = "rbxassetid://2686079706", Volume = 0.28, Pitch = 0.92, Cooldown = 0.40, Category = "SFX" },
	BossWarning = { Id = "rbxassetid://186772924", Volume = 0.30, Pitch = 0.56, Cooldown = 1.00, Category = "SFX" },
	KillConfirmed = { Id = "rbxassetid://2686079706", Volume = 0.32, Pitch = 1.08, Cooldown = 0.20, Category = "SFX" },

	-- Combat & Weapons (Strict Cooldowns Prevent Stacking / Audio Pollution!)
	LaserRapid = { Id = "rbxassetid://4499400560", Volume = 0.10, Pitch = 1.36, Cooldown = 0.09, Category = "SFX" },
	LaserStandard = { Id = "rbxassetid://4499400560", Volume = 0.14, Pitch = 1.06, Cooldown = 0.08, Category = "SFX" },
	LaserHeavy = { Id = "rbxassetid://186772924", Volume = 0.20, Pitch = 0.84, Cooldown = 0.14, Category = "SFX" },
	LaserSniper = { Id = "rbxassetid://4499400560", Volume = 0.19, Pitch = 1.56, Cooldown = 0.10, Category = "SFX" },
	HitMarker = { Id = "rbxassetid://160432334", Volume = 0.13, Pitch = 1.08, Cooldown = 0.085, Category = "SFX" },
	ExplosionSmall = { Id = "rbxassetid://3802269741", Volume = 0.18, Pitch = 1.18, Cooldown = 0.13, Category = "SFX" },
	ExplosionBig = { Id = "rbxassetid://186772924", Volume = 0.26, Pitch = 0.88, Cooldown = 0.18, Category = "SFX" },
	BoostWhoosh = { Id = "rbxassetid://3398620867", Volume = 0.18, Pitch = 0.62, Cooldown = 0.38, Category = "Thruster" },

	-- Continuous Atmospheric Loops
	ThrusterLoop = { Id = "rbxassetid://186772924", Volume = 0.06, Pitch = 0.45, Cooldown = 0.0, Looped = true, Category = "Thruster" },
	SpaceAmbient = { Id = "rbxassetid://1848354536", Volume = 0.09, Pitch = 1.0, Cooldown = 0.0, Looped = true, Category = "Music" },
} :: { [string]: AudioCueSpec }

return AssetManifest
