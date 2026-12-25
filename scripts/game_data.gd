class_name GameData
extends RefCounted

# Original parody car archetypes (IP-safe, playful Gas vs. Electric rivalry).
# Starter cars (2) are unlocked from day 1; the other 6 are hard-earned milestones.
const CARS := {
	"volt_hatch": {
		"id": "volt_hatch",
		"name": "Cyber EV",
		"team": "EV",
		"subtitle": "Stainless Cyber Wedge",
		"starter": true,
		"shape": "cyber",
		"body_color": Color("#cbd5e1"),
		"accent_color": Color("#22d3ee"),
		"glow_color": Color("#4af2ff"),
		"max_speed": 324.0,
		"accel": 170.0,
		"brake": 245.0,
		"handling": 1.12,
		"energy_drain": 1.92,
		"regen_rate": 4.4,
		"draft_efficiency": 1.0,
		"unlock_hint": "Starter Cyber EV",
	},
	"pony_gt": {
		"id": "pony_gt",
		"name": "Pony GT",
		"team": "GAS",
		"subtitle": "Classic V8 Coupe",
		"starter": true,
		"body_color": Color("#e63946"),
		"accent_color": Color("#f8fafc"),
		"glow_color": Color("#ff8811"),
		"max_speed": 346.0,
		"accel": 112.0,
		"brake": 190.0,
		"handling": 0.96,
		"energy_drain": 2.08,
		"regen_rate": 0.0,
		"draft_efficiency": 0.58,
		"unlock_hint": "Starter Gas",
	},
	"dolphin_z": {
		"id": "dolphin_z",
		"name": "Dolphin Z",
		"team": "EV",
		"subtitle": "Sleek China EV Sedan",
		"starter": false,
		"unlock_hint": "Clear Stage 2 + 25 near-misses",
	},
	"m_flash_7": {
		"id": "m_flash_7",
		"name": "M-Flash 7",
		"team": "EV",
		"subtitle": "Tech Giant Super-EV",
		"starter": false,
		"unlock_hint": "1,500 coins + Finish >=40% batt",
	},
	"cyber_wedge": {
		"id": "cyber_wedge",
		"name": "Cyber Wedge",
		"team": "EV",
		"subtitle": "Stainless Aero EV",
		"starter": false,
		"unlock_hint": "10 stage clears + 0 crashes",
	},
	"tayk_e": {
		"id": "tayk_e",
		"name": "Tayk-E",
		"team": "EV",
		"subtitle": "German Electric GT",
		"starter": false,
		"unlock_hint": "3,500 coins + Beat Coast Ghost",
	},
	"stuttgart_9": {
		"id": "stuttgart_9",
		"name": "Stuttgart 9",
		"team": "GAS",
		"subtitle": "Rear-Engine Flat-6",
		"starter": false,
		"unlock_hint": "3,500 coins + Top speed 20s",
	},
	"v10_scream": {
		"id": "v10_scream",
		"name": "V10 Scream",
		"team": "GAS",
		"subtitle": "Exotic Screamer",
		"starter": false,
		"unlock_hint": "Beat all 4 biomes dry-free",
	},
}

const EV_ROASTS := [
	"NO CHARGER?",
	"NICE SMOG!",
	"DINOSAUR JUICE!",
	"LOUD = SLOW",
	"OIL DRIPPER!",
	"SILENT. BYE.",
	"FREE TORQUE!",
]

const GAS_ROASTS := [
	"RANGE ANXIETY?",
	"COLD WEATHER?",
	"WIFI UPDATE?",
	"HEAR THAT V8?",
	"40 MIN STOP!",
	"BATTERY AT 1%!",
	"WAIT FOR PLUG!",
]

const TAKEDOWN_EV_ROASTS := [
	"SCRAPPED!",
	"OUT OF SERVICE!",
	"TOWED!",
	"OIL SPILL!",
	"RUST IN PEACE!",
	"NOISE CANCELLED!",
]

const TAKEDOWN_GAS_ROASTS := [
	"UNPLUGGED!",
	"0% DEAD!",
	"BRICKED!",
	"OUT OF WARRANTY!",
	"CALL A TOW!",
	"BATTERY FRIED!",
]

# Proportionally slimmer traffic cars + Armored FSD Heavies ("cyber")
const TRAFFIC_ARCHETYPES := [
	{"name": "EcoPod", "team": "EV", "shape": "hatch", "color": Color("#f1f5f9"), "roof": Color("#334155"), "w": 33.0, "h": 56.0, "speed_min": 148.0, "speed_max": 192.0, "hp": 1, "heavy": false, "fsd": false},
	{"name": "SunBreeze", "team": "EV", "shape": "sedan", "color": Color("#38bdf8"), "roof": Color("#0f172a"), "w": 34.0, "h": 64.0, "speed_min": 172.0, "speed_max": 222.0, "hp": 1, "heavy": false, "fsd": false},
	{"name": "MuscleBee", "team": "GAS", "shape": "muscle", "color": Color("#facc15"), "roof": Color("#1e293b"), "w": 36.0, "h": 67.0, "speed_min": 182.0, "speed_max": 235.0, "hp": 1, "heavy": false, "fsd": false},
	{"name": "CargoVan", "team": "GAS", "shape": "van", "color": Color("#0d9488"), "roof": Color("#115e59"), "w": 40.0, "h": 78.0, "speed_min": 122.0, "speed_max": 156.0, "hp": 2, "heavy": true, "fsd": false},
	{"name": "CrimsonGT", "team": "GAS", "shape": "sport", "color": Color("#f97316"), "roof": Color("#431407"), "w": 35.0, "h": 63.0, "speed_min": 198.0, "speed_max": 250.0, "hp": 1, "heavy": false, "fsd": false},
	{"name": "TechLux", "team": "EV", "shape": "sedan", "color": Color("#94a3b8"), "roof": Color("#0f172a"), "w": 34.0, "h": 64.0, "speed_min": 188.0, "speed_max": 238.0, "hp": 1, "heavy": false, "fsd": true},
	{"name": "CyberWedge", "team": "EV", "shape": "cyber", "color": Color("#cbd5e1"), "roof": Color("#1e293b"), "w": 40.0, "h": 74.0, "speed_min": 176.0, "speed_max": 224.0, "hp": 3, "heavy": true, "fsd": true},
	{"name": "IronHog", "team": "GAS", "shape": "cyber", "color": Color("#57534e"), "roof": Color("#1c1917"), "w": 41.0, "h": 75.0, "speed_min": 170.0, "speed_max": 216.0, "hp": 3, "heavy": true, "fsd": false},
]

# Handcrafted coastal palettes with richer layered water & warm beach tones
const STYLES := {
	"VECTOR": {
		"label": "DAY",
		"sand": Color("#f1d59a"),
		"sand_dune": Color("#e4c17a"),
		"sand_wet": Color("#cca35e"),
		"water_shallow": Color("#5eead4"),
		"ocean_mid": Color("#22d3ee"),
		"ocean_azure": Color("#0284c7"),
		"ocean_deep": Color("#0369a1"),
		"foam": Color("#f0fdfa"),
		"road": Color("#424954"),
		"road_shoulder": Color("#323842"),
		"lane": Color("#f8fafc"),
		"palm_leaf": Color("#2ca34c"),
		"palm_dark": Color("#1b6b33"),
		"palm_trunk": Color("#855528"),
		"hud_bg": Color(0.06, 0.1, 0.16, 0.86),
		"hud_border": Color(0.8, 0.88, 0.96, 0.35),
		"hud_text": Color("#f8fafc"),
		"lamp_glow": false,
	},
	"SYNTH": {
		"label": "DUSK",
		"sand": Color("#453144"),
		"sand_dune": Color("#362537"),
		"sand_wet": Color("#5e3d50"),
		"water_shallow": Color("#e879f9"),
		"ocean_mid": Color("#8b5cf6"),
		"ocean_azure": Color("#3b2d64"),
		"ocean_deep": Color("#1e1b38"),
		"foam": Color("#fdba74"),
		"road": Color("#262430"),
		"road_shoulder": Color("#1b1923"),
		"lane": Color("#cbd5e1"),
		"palm_leaf": Color("#264653"),
		"palm_dark": Color("#142730"),
		"palm_trunk": Color("#4a2e2b"),
		"hud_bg": Color(0.05, 0.07, 0.14, 0.88),
		"hud_border": Color(0.22, 0.74, 0.97, 0.45),
		"hud_text": Color("#f8fafc"),
		"lamp_glow": true,
	},
	"PIXEL": {
		"label": "RETRO",
		"sand": Color("#ebd694"),
		"sand_dune": Color("#d8bd72"),
		"sand_wet": Color("#b8974e"),
		"water_shallow": Color("#67e8f9"),
		"ocean_mid": Color("#06b6d4"),
		"ocean_azure": Color("#2563eb"),
		"ocean_deep": Color("#1d4ed8"),
		"foam": Color("#ffffff"),
		"road": Color("#5c6370"),
		"road_shoulder": Color("#434954"),
		"lane": Color("#f8fafc"),
		"palm_leaf": Color("#16a34a"),
		"palm_dark": Color("#14532d"),
		"palm_trunk": Color("#78350f"),
		"hud_bg": Color(0.06, 0.08, 0.13, 0.92),
		"hud_border": Color(0.98, 0.8, 0.08, 0.6),
		"hud_text": Color("#fef08a"),
		"lamp_glow": false,
	},
	"DAWN": {
		"label": "DAWN",
		"sand": Color("#f3d3b3"),
		"sand_dune": Color("#e6bd9b"),
		"sand_wet": Color("#c79a80"),
		"water_shallow": Color("#bfe3dc"),
		"ocean_mid": Color("#8fc7d4"),
		"ocean_azure": Color("#6d9fc4"),
		"ocean_deep": Color("#5a7fb0"),
		"foam": Color("#fff6ee"),
		"road": Color("#565464"),
		"road_shoulder": Color("#444252"),
		"lane": Color("#fff1e4"),
		"palm_leaf": Color("#4f9a6b"),
		"palm_dark": Color("#35704f"),
		"palm_trunk": Color("#8a5f45"),
		"hud_bg": Color(0.06, 0.1, 0.16, 0.86),
		"hud_border": Color(1.0, 0.86, 0.76, 0.4),
		"hud_text": Color("#f8fafc"),
		"lamp_glow": false,
	},
	"RAIN": {
		"label": "RAIN",
		"sand": Color("#b9ab8b"),
		"sand_dune": Color("#a59676"),
		"sand_wet": Color("#857657"),
		"water_shallow": Color("#8fb9b8"),
		"ocean_mid": Color("#5f8f9b"),
		"ocean_azure": Color("#41697d"),
		"ocean_deep": Color("#345468"),
		"foam": Color("#dfeaec"),
		"road": Color("#353b45"),
		"road_shoulder": Color("#282d36"),
		"lane": Color("#d5dde6"),
		"palm_leaf": Color("#2f7a50"),
		"palm_dark": Color("#1f5538"),
		"palm_trunk": Color("#5f4632"),
		"hud_bg": Color(0.06, 0.1, 0.16, 0.86),
		"hud_border": Color(0.7, 0.8, 0.9, 0.35),
		"hud_text": Color("#f8fafc"),
		"lamp_glow": false,
	},
}

# DAY drifts towards this as you near the finish. Only the colours that change are listed.
const GOLDEN := {
	"sand": Color("#f0bd84"),
	"sand_dune": Color("#dfa06a"),
	"sand_wet": Color("#b97a52"),
	"water_shallow": Color("#f6c39a"),
	"ocean_mid": Color("#e58f86"),
	"ocean_azure": Color("#8f6a9c"),
	"ocean_deep": Color("#5b5387"),
	"foam": Color("#fff1dc"),
	"road": Color("#494553"),
	"road_shoulder": Color("#38333f"),
	"lane": Color("#ffeed6"),
	"palm_leaf": Color("#5f8c45"),
	"palm_dark": Color("#3c5a35"),
	"palm_trunk": Color("#7d4a2c"),
}

const STAGE_COAST_DISTANCE := 7500.0 # Longer, breathing coastal stage

# The road along the coast. "heat" is how hard it starts and ends: 0 is an empty morning road, 1 is rush hour.
# Optional: cars (extra cars at once), oil (share of hazards that are oil), heavy and hot (how common trucks and hotheads are).
const LEVELS := [
	{"name": "SUNNY MILE", "look": "VECTOR", "length": 3000.0, "heat": [0.0, 0.2], "boss": 2.0},
	{"name": "PALM BAY", "look": "DAWN", "length": 3600.0, "heat": [0.05, 0.3], "boss": 2.0},
	{"name": "PIXEL PIER", "look": "PIXEL", "length": 4200.0, "heat": [0.1, 0.45], "boss": 3.0},
	{"name": "NIGHT SWIM", "look": "SYNTH", "length": 4800.0, "heat": [0.2, 0.55], "boss": 3.0},
	{"name": "WET ROAD", "look": "RAIN", "length": 5000.0, "heat": [0.25, 0.6], "boss": 3.0, "oil": 0.92},
	{"name": "TRUCK DAY", "look": "VECTOR", "length": 5500.0, "heat": [0.35, 0.7], "boss": 4.0, "heavy": 0.5},
	{"name": "EARLY BIRD", "look": "DAWN", "length": 6000.0, "heat": [0.4, 0.8], "boss": 4.0},
	{"name": "HOT HEADS", "look": "PIXEL", "length": 6000.0, "heat": [0.45, 0.85], "boss": 4.0, "hot": 0.8},
	{"name": "MIDNIGHT", "look": "SYNTH", "length": 6500.0, "heat": [0.5, 0.95], "boss": 5.0},
	{"name": "STORM", "look": "RAIN", "length": 7000.0, "heat": [0.6, 1.0], "boss": 5.0, "oil": 0.92},
	{"name": "RUSH HOUR", "look": "VECTOR", "length": 7500.0, "heat": [0.7, 1.1], "boss": 5.0, "cars": 1},
	{"name": "LAST COAST", "look": "SYNTH", "length": 8000.0, "heat": [0.8, 1.2], "boss": 6.0, "cars": 1},
]

# What the boss card says, from the first boss to the last.
const BOSS_GRADES: Array[String] = ["EASY", "TOUGH", "MEAN", "BRUTAL", "INSANE"]

static func boss_grade(life: float) -> int:
	return clampi(roundi(life) - 1, 1, 5)

# Places whose road signs are in miles an hour. The time zone says where the phone is, its language does not.
const MPH_ZONES: Array[String] = ["US/", "America/New_York", "America/Detroit", "America/Chicago", "America/Denver", "America/Boise", "America/Phoenix", "America/Los_Angeles",
	"America/Anchorage", "America/Juneau", "America/Sitka", "America/Nome", "America/Yakutat", "America/Metlakatla", "America/Adak", "America/Menominee", "America/Indiana/",
	"America/Kentucky/", "America/North_Dakota/", "America/Puerto_Rico", "America/St_Thomas", "Pacific/Honolulu", "Pacific/Guam", "Europe/London", "Europe/Belfast", "Europe/Jersey",
	"Europe/Guernsey", "Europe/Isle_of_Man", "GB", "America/Nassau", "America/Belize", "America/Cayman", "Africa/Monrovia"]

static func uses_mph(zone: String, locale: String, minutes: int) -> bool:
	if zone != "":
		for place in MPH_ZONES:
			if zone.begins_with(place):
				return true
		return false
	# No zone name (a computer): trust the language only where the clock agrees
	return (locale.contains("_US") and minutes <= -240) or (locale.contains("_GB") and minutes >= 0 and minutes <= 60)
