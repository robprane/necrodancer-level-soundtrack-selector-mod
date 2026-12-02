local LevelSoundtrack = {}

local Boss = require "necro.game.level.Boss"
local CurrentLevel = require "necro.game.level.CurrentLevel"
local DropdownMenu = require "necro.menu.generic.DropdownMenu"
local GameState = require "necro.client.GameState"
local Menu = require "necro.menu.Menu"
local Music = require "necro.audio.Music"
local MusicAlternateRhythm = require "necro.audio.MusicAlternateRhythm"
local Player = require "necro.game.character.Player"
local PlayerList = require "necro.client.PlayerList"
local Settings = require "necro.config.Settings"
local Soundtrack = require "necro.game.data.Soundtrack"
local TextFormat = require "necro.config.i18n.TextFormat"
local Theme = require "necro.config.Theme"
local Translation = require "necro.config.i18n.Translation"
local UI = require "necro.render.UI"

local Color = require "system.utils.Color"
local Entities = require "system.game.Entities"
local Enum = require "system.utils.Enum"
local FileIO = require "system.game.FileIO"
local Random = require "system.utils.Random"
local Utilities = require "system.utils.Utilities"

LevelSoundtrack.CHARACTER_DEFAULT = 0

local isPreviewing = false
local currentPreviewSignature = nil
local currentPreviewTrackGroup = nil
local pendingPreviewResetTime = false
local previewSessionSeed = 1337

local function isRussian()
	return Translation.getSessionTranslation() == Translation.Language.RUSSIAN
end

local function tr(en, ru, key)
	if isRussian() then
		return ru
	end
	return L(en, key)
end

local function hashString(str)
	local h = 0
	if type(str) == "string" then
		for i = 1, #str do
			h = (h * 31 + str:byte(i)) % 1000003
		end
	end
	return h
end

-- Default playlist preset:
-- 1-1: Random, 1-2: OC ReMix, 1-3: A_Rival
-- 2-1: FamilyJules7X, 2-2: A_Rival, 2-3: Girlfriend Records
-- 3-1 Cold/Hot: A_Rival, 3-2 Cold/Hot: FamilyJules7X, 3-3 Cold/Hot: Danny B
-- 4-1: A_Rival, 4-2: Girlfriend Records, 4-3: Danny B
-- 5-1: Random, 5-2: A_Rival, 5-3: Danny B
-- Bosses & Lobby: Random
function LevelSoundtrack.getDefaultLevelArtists()
	local A = Soundtrack.Artist
	return {
		["lobby"] = A.RANDOM,
		["1-1"] = A.RANDOM,
		["1-2"] = A.OC_REMIX,
		["1-3"] = A.A_RIVAL,
		["2-1"] = A.FAMILYJULES7X,
		["2-2"] = A.A_RIVAL,
		["2-3"] = A.GIRLFRIEND_RECORDS,
		["3-1_c"] = A.A_RIVAL,
		["3-1_h"] = A.A_RIVAL,
		["3-2_c"] = A.FAMILYJULES7X,
		["3-2_h"] = A.FAMILYJULES7X,
		["3-3_c"] = A.DANNY_B,
		["3-3_h"] = A.DANNY_B,
		["4-1"] = A.A_RIVAL,
		["4-2"] = A.GIRLFRIEND_RECORDS,
		["4-3"] = A.DANNY_B,
		["5-1"] = A.RANDOM,
		["5-2"] = A.A_RIVAL,
		["5-3"] = A.DANNY_B,
		["boss_1"] = A.RANDOM,
		["boss_2"] = A.RANDOM,
		["boss_3"] = A.RANDOM,
		["boss_4"] = A.RANDOM,
		["boss_9"] = A.RANDOM,
		["boss_5"] = A.RANDOM,
		["boss_6"] = A.RANDOM,
		["boss_7"] = A.RANDOM,
		["boss_8"] = A.RANDOM,
		["boss_10"] = A.RANDOM,
		["boss_11"] = A.RANDOM,
	}
end

levelArtists = Settings.user.table({
	id = "levels",
	name = "Level soundtracks",
	visibility = Settings.Visibility.HIDDEN,
	default = LevelSoundtrack.getDefaultLevelArtists(),
	serializer = function(tbl)
		local result = {}
		local defaults = LevelSoundtrack.getDefaultLevelArtists()
		if type(tbl) == "table" then
			for k, v in pairs(tbl) do
				if v ~= defaults[k] then
					if v == LevelSoundtrack.CHARACTER_DEFAULT or v == "CHARACTER" then
						result[k] = "CHARACTER"
					elseif Soundtrack.Artist.names[v] then
						result[k] = Soundtrack.Artist.names[v]
					end
				end
			end
		end
		return result
	end,
	deserializer = function(tbl)
		local result = LevelSoundtrack.getDefaultLevelArtists()
		if type(tbl) == "table" then
			for k, v in pairs(tbl) do
				if v == "CHARACTER" or v == LevelSoundtrack.CHARACTER_DEFAULT then
					result[k] = LevelSoundtrack.CHARACTER_DEFAULT
				elseif Soundtrack.Artist[v] then
					result[k] = Soundtrack.Artist[v]
				elseif type(v) == "number" and Soundtrack.Artist.names[v] then
					result[k] = v
				end
			end
		end
		return result
	end,
})

levelSoundtrackAction = Settings.user.action({
	id = "openMenu",
	name = "Change level soundtrack",
	order = 1,
	action = function()
		Menu.open("levelSoundtrack")
	end,
})

local function refreshLobbyMusicIfNeeded()
	if not isPreviewing and GameState.isInLobby() and Music.isActive() and Music.getParameters() then
		Music.setMusic(Music.getParameters(), 0.6)
	end
end

function LevelSoundtrack.getLevelArtist(levelKey)
	if type(levelArtists) == "table" and levelArtists[levelKey] ~= nil then
		return levelArtists[levelKey]
	end
	local defaults = LevelSoundtrack.getDefaultLevelArtists()
	return defaults[levelKey] or LevelSoundtrack.CHARACTER_DEFAULT
end

function LevelSoundtrack.setLevelArtist(levelKey, artist)
	if type(levelArtists) ~= "table" then
		levelArtists = LevelSoundtrack.getDefaultLevelArtists()
	end
	if artist == nil then
		artist = LevelSoundtrack.CHARACTER_DEFAULT
	end
	levelArtists[levelKey] = artist
	refreshLobbyMusicIfNeeded()
end

function LevelSoundtrack.resetToModDefaults()
	local defaults = LevelSoundtrack.getDefaultLevelArtists()
	if type(levelArtists) ~= "table" then
		levelArtists = {}
	end
	for k in pairs(levelArtists) do
		levelArtists[k] = nil
	end
	for k, v in pairs(defaults) do
		levelArtists[k] = v
	end
	currentPreviewSignature = nil
	refreshLobbyMusicIfNeeded()
end

function LevelSoundtrack.resetAllToCharacterDefault()
	local defaults = LevelSoundtrack.getDefaultLevelArtists()
	if type(levelArtists) ~= "table" then
		levelArtists = {}
	end
	for k in pairs(defaults) do
		levelArtists[k] = LevelSoundtrack.CHARACTER_DEFAULT
	end
	currentPreviewSignature = nil
	refreshLobbyMusicIfNeeded()
end

local function getRandomArtistForLevel(salt, customSeed)
	local list = {}
	for artist, data in Enum.dataPairs(Soundtrack.Artist) do
		if not data.internal and not data.excludeFromRandom and Soundtrack.isArtistAvailable(artist) then
			list[#list + 1] = artist
		end
	end
	if #list == 0 then
		return Soundtrack.Artist.DANNY_B
	end
	local seed = customSeed or CurrentLevel.getSeed() or 0
	local num = (CurrentLevel.getNumber() or 0) + (salt or 0)
	return list[Random.noise2(seed, num, #list) + 1] or Soundtrack.Artist.DANNY_B
end

local function getFirstPlayerCharacterType()
	local entity = Player.getPlayerEntity(1) or Player.getPlayerEntity(PlayerList.getLocalPlayerID())
	if entity and entity.name then
		return entity.name
	end
	return Player.getCharacterType(1)
		or Player.getCharacterType(PlayerList.getLocalPlayerID())
		or PlayerList.getCharacter(1)
		or PlayerList.getCharacter()
end

local function getCharacterConfiguredArtist(charType)
	if charType then
		local charArtist = Soundtrack.getCharacterArtist(charType)
		if charArtist then
			return charArtist
		end
		local defaultMap = Soundtrack.getDefaultArtists()
		if type(defaultMap) == "table" and defaultMap[charType] then
			return defaultMap[charType]
		end
	end
	return Soundtrack.getDefaultArtist() or Soundtrack.Artist.DANNY_B
end

local function resolveFirstPlayerCharacterArtist(levelKey, randomSalt, customSeed)
	local charType = getFirstPlayerCharacterType()
	local artist = getCharacterConfiguredArtist(charType)
	if artist == Soundtrack.Artist.RANDOM then
		return getRandomArtistForLevel((randomSalt or 0) + hashString(levelKey) + hashString(charType), customSeed)
	end
	if Soundtrack.isArtistAvailable(artist) then
		return artist
	end
	return Soundtrack.getDefaultArtist() or Soundtrack.Artist.DANNY_B
end

local function resolveConfiguredArtist(levelKey, fallbackArtist, randomSalt, customSeed)
	local configured = LevelSoundtrack.getLevelArtist(levelKey)
	if not configured or configured == LevelSoundtrack.CHARACTER_DEFAULT then
		return resolveFirstPlayerCharacterArtist(levelKey, randomSalt, customSeed) or fallbackArtist
	end
	if configured == Soundtrack.Artist.RANDOM then
		return getRandomArtistForLevel((randomSalt or 0) + hashString(levelKey), customSeed)
	end
	if Soundtrack.isArtistAvailable(configured) then
		return configured
	end
	return fallbackArtist
end

local function resolvePreviewArtist(levelKey, rawArtist)
	if not rawArtist or rawArtist == LevelSoundtrack.CHARACTER_DEFAULT then
		return resolveFirstPlayerCharacterArtist(levelKey, 0, previewSessionSeed)
	end
	if rawArtist == Soundtrack.Artist.RANDOM then
		return getRandomArtistForLevel(hashString(levelKey), previewSessionSeed)
	end
	if Soundtrack.isArtistAvailable(rawArtist) then
		return rawArtist
	end
	return resolveFirstPlayerCharacterArtist(levelKey, 0, previewSessionSeed)
end

-- Override artist before variant/zone/boss/special track resolution
event.musicTrack.add("applyLevelSoundtrack", { order = "alternateRhythm", sequence = -10 }, function(ev)
	if ev.levelSoundtrackPreview then
		return
	end
	if ev.type == Soundtrack.TrackType.ZONE then
		local zone = tonumber(ev.zone) or 1
		local floor = tonumber(ev.floor or ev.level) or 1
		if zone == 3 then
			local hotKey = string.format("3-%d_h", floor)
			local coldKey = string.format("3-%d_c", floor)
			local hotArtist = resolveConfiguredArtist(hotKey, ev.artist, 0)
			local coldArtist = resolveConfiguredArtist(coldKey, ev.artist, 100)
			ev.artist = hotArtist
			if coldArtist ~= hotArtist then
				ev.levelSoundtrackColdArtist = coldArtist
			end
		else
			local levelKey = string.format("%d-%d", zone, floor)
			ev.artist = resolveConfiguredArtist(levelKey, ev.artist, 0)
		end
	elseif ev.type == Soundtrack.TrackType.BOSS and ev.boss then
		local bossKey = string.format("boss_%d", tonumber(ev.boss) or 0)
		ev.artist = resolveConfiguredArtist(bossKey, ev.artist, 0)
	elseif ev.type == Soundtrack.TrackType.LOBBY and GameState.isInLobby() then
		ev.artist = resolveConfiguredArtist("lobby", ev.artist, 0)
	end
end)

-- If Zone 3 Cold and Hot have different artists selected, update the Cold layer right after "zone" builds ev.layers
event.musicTrack.add("applyZone3ColdLayer", { order = "zone", sequence = 1 }, function(ev)
	if ev.levelSoundtrackPreview then
		return
	end
	if ev.type ~= Soundtrack.TrackType.ZONE or ev.zone ~= 3 or not ev.levelSoundtrackColdArtist then
		return
	end
	local coldArtist = ev.levelSoundtrackColdArtist
	if MusicAlternateRhythm.isAlternateRhythmArtist(coldArtist) and not MusicAlternateRhythm.isPermitted(coldArtist) then
		local def = Soundtrack.getDefaultArtist()
		coldArtist = not MusicAlternateRhythm.isAlternateRhythmArtist(def) and def or Soundtrack.Artist.DANNY_B
	end
	if coldArtist == ev.artist or type(ev.layers) ~= "table" then
		return
	end

	local floor = tonumber(ev.floor or ev.level) or 1
	local coldData = Soundtrack.Artist.data[coldArtist] or Soundtrack.Artist.data[Soundtrack.Artist.DANNY_B]
	local hotData = Soundtrack.Artist.data[ev.artist] or Soundtrack.Artist.data[Soundtrack.Artist.DANNY_B]
	if not coldData or not hotData then
		return
	end

	local coldFile = string.format("ext/music/zone3_%d%sc.ogg", floor, coldData.suffix or "")
	if not FileIO.exists(coldFile) then
		coldFile = string.format("ext/music/zone3_%dc.ogg", floor)
		coldData = Soundtrack.Artist.data[Soundtrack.Artist.DANNY_B]
	end

	local hotVolume = hotData.volume or 0.5
	local coldVolume = coldData.volume or 0.5
	local volumeRatio = (hotVolume > 0) and (coldVolume / hotVolume) or 1
	local coldBeatmap = string.format("ext/music/zone3_%d%s.txt", floor, coldData.suffix or "")

	for _, layer in ipairs(ev.layers) do
		if layer.type and bit.band(layer.type, Soundtrack.LayerType.COLD) ~= 0 and bit.band(layer.type, Soundtrack.LayerType.MAIN) ~= 0 then
			layer.file = coldFile
			layer.volume = (layer.volume or 0.5) * volumeRatio
			if (coldData.alternateRhythm or hotData.alternateRhythm) and FileIO.exists(coldBeatmap) then
				layer.beatmap = coldBeatmap
			end
		end
	end
end)

-- For in-menu previews of Zone 3 Cold/Hot, isolate the previewed variant layer so it plays at 100% in the Lobby/Menu
event.musicTrack.add("previewIsolateZone3Layer", { order = "zone", sequence = 2 }, function(ev)
	if not ev.levelSoundtrackPreview or ev.type ~= Soundtrack.TrackType.ZONE or ev.zone ~= 3 or type(ev.layers) ~= "table" then
		return
	end
	local targetFlag = (ev.levelSoundtrackPreviewVariant == "c") and Soundtrack.LayerType.COLD or Soundtrack.LayerType.HOT
	local filtered = {}
	for _, layer in ipairs(ev.layers) do
		if layer.type and bit.band(layer.type, targetFlag) ~= 0 and bit.band(layer.type, Soundtrack.LayerType.MAIN) ~= 0 then
			layer.type = Soundtrack.LayerType.MAIN
			layer.volume = 1
			filtered[#filtered + 1] = layer
		end
	end
	if #filtered > 0 then
		ev.layers = filtered
	end
end)

-- For in-menu previews of Bosses (Coral Riff instruments, Fortissimole rap), activate extra layers as MAIN layers
event.musicTrack.add("previewActivateBossExtraLayers", { order = "extraLayers", sequence = 2 }, function(ev)
	if not ev.levelSoundtrackPreview or ev.type ~= Soundtrack.TrackType.BOSS or type(ev.layers) ~= "table" then
		return
	end
	local tentacleMask = bit.bor(
		Soundtrack.LayerType.TENTACLE_DRUMS,
		Soundtrack.LayerType.TENTACLE_HORNS,
		Soundtrack.LayerType.TENTACLE_STRINGS,
		Soundtrack.LayerType.TENTACLE_KEYTAR
	)
	for _, layer in ipairs(ev.layers) do
		if layer.type then
			if bit.band(layer.type, tentacleMask) ~= 0 then
				layer.type = Soundtrack.LayerType.MAIN
				layer.volume = 0.75
			elseif bit.band(layer.type, Soundtrack.LayerType.FORTISSIMOLE) ~= 0 then
				layer.type = Soundtrack.LayerType.MAIN
			end
		end
	end
end)

local function buildPreviewTrackParams(levelKey, resolvedArtist)
	if levelKey == "lobby" then
		return {
			type = Soundtrack.TrackType.LOBBY,
			artist = resolvedArtist,
			levelSoundtrackPreview = true,
		}, "lobby"
	end

	local z3Floor, z3Variant = levelKey:match("^3%-(%d)_([ch])$")
	if z3Floor and z3Variant then
		return {
			type = Soundtrack.TrackType.ZONE,
			zone = 3,
			floor = tonumber(z3Floor) or 1,
			artist = resolvedArtist,
			levelSoundtrackPreview = true,
			levelSoundtrackPreviewVariant = z3Variant,
		}, "3-" .. z3Floor
	end

	local zoneStr, floorStr = levelKey:match("^(%d)%-(%d)$")
	if zoneStr and floorStr then
		return {
			type = Soundtrack.TrackType.ZONE,
			zone = tonumber(zoneStr) or 1,
			floor = tonumber(floorStr) or 1,
			artist = resolvedArtist,
			levelSoundtrackPreview = true,
		}, levelKey
	end

	local bossStr = levelKey:match("^boss_(%d+)$")
	if bossStr then
		return {
			type = Soundtrack.TrackType.BOSS,
			boss = tonumber(bossStr) or 1,
			artist = resolvedArtist,
			levelSoundtrackPreview = true,
		}, levelKey
	end

	return nil, nil
end

local function canPreviewInCurrentState()
	return GameState.isInLobby() or not GameState.isInGame()
end

local function stopPreviewAndRestoreMusic()
	if not isPreviewing then
		return
	end
	isPreviewing = false
	currentPreviewSignature = nil
	currentPreviewTrackGroup = nil
	if GameState.isInLobby() then
		Music.setMusic({ type = Soundtrack.TrackType.LOBBY }, 0.5)
	elseif not GameState.isInGame() then
		Soundtrack.playMenuMusic(0.5)
	end
end

local function updateMenuPreview()
	if not Menu.isNamedOpen("levelSoundtrack") or not canPreviewInCurrentState() then
		if isPreviewing then
			stopPreviewAndRestoreMusic()
		end
		return
	end

	local mainMenu = Menu.getNonPopup()
	if not mainMenu or not mainMenu.isLevelSoundtrackMenu then
		return
	end

	local mainEntry = Menu.getSelectedEntry(mainMenu)
	local levelKey = mainEntry and mainEntry.levelKey
	if not levelKey then
		return
	end

	local rawArtist = nil
	local popup = Menu.getPopup()
	if popup then
		local popupID = Menu.getSelectedID(popup)
		if type(popupID) == "number" then
			rawArtist = popupID
		end
	end
	if rawArtist == nil then
		rawArtist = LevelSoundtrack.getLevelArtist(levelKey)
	end

	local resolvedArtist = resolvePreviewArtist(levelKey, rawArtist)
	local signature = string.format("%s:%s", levelKey, tostring(resolvedArtist))
	if signature == currentPreviewSignature then
		return
	end

	local params, trackGroup = buildPreviewTrackParams(levelKey, resolvedArtist)
	if not params then
		return
	end

	local isNewTrackGroup = (trackGroup ~= currentPreviewTrackGroup)
	currentPreviewSignature = signature
	currentPreviewTrackGroup = trackGroup
	isPreviewing = true
	pendingPreviewResetTime = isNewTrackGroup

	Music.setMusic(params, 0.35)
end

-- Reset musicTime to 0 right before Music's playAudioStreams initializes fadeInStartTime and resyncs sources
event.musicPlay.add("resetPreviewMusicTime", { order = "playAudio", sequence = -1 }, function(ev)
	if pendingPreviewResetTime then
		pendingPreviewResetTime = false
		Music.setMusicTime(0)
	end
end)

event.tick.add("updateLevelSoundtrackPreview", { order = "menu", sequence = 1 }, updateMenuPreview)

local function isExcludedArtist(artist)
	local data = Soundtrack.Artist.data[artist]
	return not data or data.excludeFromOptions
end

local function compareArtists(a1, a2)
	local o1 = tonumber(Soundtrack.Artist.data[a1] and Soundtrack.Artist.data[a1].order) or a1
	local o2 = tonumber(Soundtrack.Artist.data[a2] and Soundtrack.Artist.data[a2].order) or a2
	return o1 < o2
end

local function getRawArtistName(artist)
	return tostring(Soundtrack.Artist.names[artist] or "???"):gsub("_", " ")
end

local function getDropdownValueName(artist)
	if not artist or artist == LevelSoundtrack.CHARACTER_DEFAULT then
		local charType = getFirstPlayerCharacterType()
		local charArtist = getCharacterConfiguredArtist(charType)
		local charArtistName = getRawArtistName(charArtist)
		return string.format("%s (%s)", tr("By Character", "По персонажу", "byCharacter"), charArtistName)
	end
	return getRawArtistName(artist)
end

local function getBossDisplayName(bossType, fallbackEn, fallbackRu)
	local data = Boss.Type.data[bossType]
	if data then
		if data.fullName then
			return data.fullName
		end
		if data.entity then
			local proto = Entities.getEntityPrototype(data.entity)
			if proto and proto.friendlyName and proto.friendlyName.name then
				return proto.friendlyName.name
			end
		end
	end
	return isRussian() and fallbackRu or fallbackEn
end

local function createSectionHeader(labelEn, labelRu, key)
	return {
		label = TextFormat.color(tr(labelEn, labelRu, key), Color.hsv(0.14, 0.45, 0.95)),
		font = UI.Font.SMALL,
		selectable = false,
		height = 20,
	}
end

local function unmuffleMenuMusic(filter)
	if GameState.isInLobby() then
		filter.music.gain = 1
		filter.music.gainHF = 1
	end
end

event.menu.add("levelSoundtrackMenu", "levelSoundtrack", function(ev)
	previewSessionSeed = (previewSessionSeed * 1103515245 + 12345) % 2147483647

	local artists = Utilities.sort(
		Utilities.removeIf(Utilities.arrayCopy(Soundtrack.Artist.valueList), isExcludedArtist),
		compareArtists
	)

	local artistEntries = {
		{
			id = LevelSoundtrack.CHARACTER_DEFAULT,
			label = getDropdownValueName(LevelSoundtrack.CHARACTER_DEFAULT),
		},
	}

	for _, artist in ipairs(artists) do
		if Soundtrack.isArtistAvailable(artist) then
			artistEntries[#artistEntries + 1] = {
				id = artist,
				label = getRawArtistName(artist),
			}
		end
	end

	local defaults = LevelSoundtrack.getDefaultLevelArtists()
	local entries = {}

	local function addLevelEntry(levelKey, labelText)
		entries[#entries + 1] = DropdownMenu.createEntry({
			id = "lvl_" .. levelKey,
			label = labelText,
			fallbackLabel = getDropdownValueName,
			entries = artistEntries,
			default = defaults[levelKey] or LevelSoundtrack.CHARACTER_DEFAULT,
			get = function()
				return LevelSoundtrack.getLevelArtist(levelKey)
			end,
			set = function(value)
				if value == Soundtrack.Artist.RANDOM then
					previewSessionSeed = (previewSessionSeed + 997) % 2147483647
					currentPreviewSignature = nil
				end
				LevelSoundtrack.setLevelArtist(levelKey, value)
			end,
		}, {
			levelKey = levelKey,
		})
	end

	-- Lobby
	entries[#entries + 1] = createSectionHeader("--- Lobby ---", "--- Лобби ---", "headerLobby")
	addLevelEntry("lobby", tr("Lobby", "Лобби", "levelLobby"))
	entries[#entries + 1] = { height = 0 }

	-- Zone 1
	entries[#entries + 1] = createSectionHeader("--- Zone 1 ---", "--- Зона 1 ---", "headerZone1")
	addLevelEntry("1-1", "1-1")
	addLevelEntry("1-2", "1-2")
	addLevelEntry("1-3", "1-3")
	entries[#entries + 1] = { height = 0 }

	-- Zone 2
	entries[#entries + 1] = createSectionHeader("--- Zone 2 ---", "--- Зона 2 ---", "headerZone2")
	addLevelEntry("2-1", "2-1")
	addLevelEntry("2-2", "2-2")
	addLevelEntry("2-3", "2-3")
	entries[#entries + 1] = { height = 0 }

	-- Zone 3 (Cold & Hot)
	entries[#entries + 1] = createSectionHeader("--- Zone 3 (Cold & Hot) ---", "--- Зона 3 (Cold & Hot) ---", "headerZone3")
	addLevelEntry("3-1_c", "3-1 Cold")
	addLevelEntry("3-1_h", "3-1 Hot")
	addLevelEntry("3-2_c", "3-2 Cold")
	addLevelEntry("3-2_h", "3-2 Hot")
	addLevelEntry("3-3_c", "3-3 Cold")
	addLevelEntry("3-3_h", "3-3 Hot")
	entries[#entries + 1] = { height = 0 }

	-- Zone 4
	entries[#entries + 1] = createSectionHeader("--- Zone 4 ---", "--- Зона 4 ---", "headerZone4")
	addLevelEntry("4-1", "4-1")
	addLevelEntry("4-2", "4-2")
	addLevelEntry("4-3", "4-3")
	entries[#entries + 1] = { height = 0 }

	-- Zone 5
	entries[#entries + 1] = createSectionHeader("--- Zone 5 ---", "--- Зона 5 ---", "headerZone5")
	addLevelEntry("5-1", "5-1")
	addLevelEntry("5-2", "5-2")
	addLevelEntry("5-3", "5-3")
	entries[#entries + 1] = { height = 0 }

	-- Main Bosses
	entries[#entries + 1] = createSectionHeader("--- Bosses ---", "--- Основные боссы ---", "headerBosses")
	addLevelEntry("boss_1", getBossDisplayName(Boss.Type.KING_CONGA, "King Conga", "Король Конга"))
	addLevelEntry("boss_2", getBossDisplayName(Boss.Type.DEATH_METAL, "Death Metal", "Смертельный Метал"))
	addLevelEntry("boss_3", getBossDisplayName(Boss.Type.DEEP_BLUES, "Deep Blues", "Глубокий Блюз"))
	addLevelEntry("boss_4", getBossDisplayName(Boss.Type.CORAL_RIFF, "Coral Riff", "Коралловый Рифф"))
	addLevelEntry("boss_9", getBossDisplayName(Boss.Type.FORTISSIMOLE, "Fortissimole", "Фортиссикрот"))
	entries[#entries + 1] = { height = 0 }

	-- Story Bosses
	entries[#entries + 1] = createSectionHeader("--- Story Bosses ---", "--- Сюжетные боссы ---", "headerStoryBosses")
	addLevelEntry("boss_5", getBossDisplayName(Boss.Type.DEAD_RINGER, "Dead Ringer", "Звонарь"))
	addLevelEntry("boss_6", getBossDisplayName(Boss.Type.NECRODANCER, "The NecroDancer", "Некротанцор"))
	addLevelEntry("boss_7", getBossDisplayName(Boss.Type.NECRODANCER_2, "Return of the NecroDancer", "Возвращение Некротанцора"))
	addLevelEntry("boss_8", getBossDisplayName(Boss.Type.GOLDEN_LUTE, "The Golden Lute", "Золотая Лютня"))
	addLevelEntry("boss_10", getBossDisplayName(Boss.Type.FRANKENSTEINWAY, "Frankensteinway", "Франкенштейнвей"))
	addLevelEntry("boss_11", getBossDisplayName(Boss.Type.CONDUCTOR, "The Conductor", "Дирижёр"))
	entries[#entries + 1] = { height = 0 }

	-- Preset / Reset actions
	entries[#entries + 1] = {
		id = "_resetModPreset",
		label = TextFormat.color(
			tr("Reset to default playlist", "Сбросить к плейлисту мода по умолчанию", "resetModPreset"),
			Theme.Color.HIGHLIGHT
		),
		action = function()
			LevelSoundtrack.resetToModDefaults()
			Menu.update()
		end,
	}

	entries[#entries + 1] = {
		id = "_resetAllCharacter",
		label = tr("Set all levels to: By Character", "Установить для всех уровней: По персонажу", "resetAllCharacter"),
		action = function()
			LevelSoundtrack.resetAllToCharacterDefault()
			Menu.update()
		end,
	}

	entries[#entries + 1] = { height = 0 }

	entries[#entries + 1] = {
		id = "_done",
		label = L("Done", "done"),
		sound = "UIBack",
		action = Menu.close,
	}

	ev.menu = {
		label = tr("Change level soundtrack", "Саундтрек по уровням", "menuTitle"),
		entries = entries,
		searchable = true,
		isLevelSoundtrackMenu = true,
		audioFilter = unmuffleMenuMusic,
	}
end)

-- Keep music unmuffled even while the composer dropdown popup is open on top of our menu
event.menu.add("levelSoundtrackDropdownUnmuffle", { key = "dropdown", sequence = 1 }, function(ev)
	if ev.menu and Menu.isNamedOpen("levelSoundtrack") then
		ev.menu.audioFilter = unmuffleMenuMusic
	end
end)

-- Inject button into the native "Change soundtrack" menu so players can open it directly from there
event.menu.add("levelSoundtrackButtonInChangeSoundtrack", { key = "changeSoundtrack", sequence = 1 }, function(ev)
	if ev.menu and type(ev.menu.entries) == "table" then
		local insertIndex = #ev.menu.entries
		for i, entry in ipairs(ev.menu.entries) do
			if entry.id == "_default" then
				insertIndex = i + 1
				break
			end
		end
		table.insert(ev.menu.entries, insertIndex, {
			id = "_levelSoundtrack",
			label = TextFormat.color(
				tr("Level soundtracks...", "Саундтрек по уровням...", "openLevelSoundtracks"),
				Theme.Color.HIGHLIGHT
			),
			action = function()
				Menu.open("levelSoundtrack")
			end,
		})
	end
end)

return LevelSoundtrack
