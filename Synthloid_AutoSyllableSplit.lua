-- Synthloid — Auto Syllable Split
-- Synthesizer V Studio 1 Pro (Lua scripting API)
-- MIT License

local TITLE = "Synthloid — Auto Syllable Split"

local DEBUG_LOG = false
local LOG_BASENAME = "Synthloid.log"
local LOG_FILE = nil

local function logCandidates()
  local candidates = {}

  pcall(function()
    local source = debug.getinfo(1, "S").source or ""
    if source:sub(1, 1) == "@" then
      source = source:sub(2)
    end
    local directory = source:match("^(.*)[/\\][^/\\]+$")
    if directory ~= nil and directory ~= "" then
      candidates[#candidates + 1] = directory .. "\\" .. LOG_BASENAME
    end
  end)

  local home = os.getenv("USERPROFILE") or os.getenv("HOME")
  if home ~= nil then
    local base = home .. "\\Documents\\Dreamtonics\\Synthesizer V Studio\\scripts\\"
    candidates[#candidates + 1] = base .. LOG_BASENAME
    candidates[#candidates + 1] = base .. "Utilities\\" .. LOG_BASENAME
    candidates[#candidates + 1] = home .. "\\OneDrive\\Documents\\Dreamtonics\\Synthesizer V Studio\\scripts\\" .. LOG_BASENAME
  end

  local appdata = os.getenv("APPDATA")
  if appdata ~= nil then
    candidates[#candidates + 1] = appdata .. "\\" .. LOG_BASENAME
  end

  local temp = os.getenv("TEMP") or os.getenv("TMP")
  if temp ~= nil then
    candidates[#candidates + 1] = temp .. "\\" .. LOG_BASENAME
  end

  candidates[#candidates + 1] = LOG_BASENAME
  return candidates
end

local function getLogFile()
  if LOG_FILE ~= nil then
    return LOG_FILE
  end
  for _, path in ipairs(logCandidates()) do
    local ok, file = pcall(io.open, path, "a")
    if ok and file ~= nil then
      pcall(function()
        file:close()
      end)
      LOG_FILE = path
      return LOG_FILE
    end
  end
  return nil
end

local function log(message)
  if not DEBUG_LOG then
    return
  end
  local path = getLogFile()
  if path == nil then
    return
  end
  local ok, file = pcall(io.open, path, "a")
  if not ok or file == nil then
    return
  end
  pcall(function()
    file:write(os.date("[%Y-%m-%d %H:%M:%S] ") .. tostring(message) .. "\n")
    file:close()
  end)
end

log("script file loaded")

local SPEAKER_KEYS = {
  "all",
  "gumi_both",
  "teto_both",
  "gumi",
  "teto",
  "both",
}

local SPEAKER_LABELS = {
  "All lines",
  "GUMI + Both",
  "Teto + Both",
  "GUMI only",
  "Teto only",
  "Both only",
}

local DURATION_MODES = {
  "equal",
  "first_longer",
  "last_longer",
  "stress",
  "custom",
}

local DURATION_LABELS = {
  "Equal Split",
  "First Longer",
  "Last Longer",
  "Stress 2-1",
  "Custom Weights",
}

local MIN_LENGTH_LABELS = {
  "None",
  "1/32 note",
  "1/16 note",
  "1/8 note",
  "1/4 note",
}

local MIN_LENGTH_DIVISORS = {
  0,
  8,
  4,
  2,
  1,
}

local GRID_LABELS = {
  "None",
  "1/4 note",
  "1/8 note",
  "1/16 note",
  "1/32 note",
}

local GRID_DIVISORS = {
  0,
  1,
  2,
  4,
  8,
}

local AUTO_SYLLABLE_LABELS = {
  "Off",
  "Add missing + (English estimate)",
}

local FEWER_LYRICS_LABELS = {
  "Refuse",
  "Merge extra notes",
}

local function trim(text)
  return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function splitLines(text)
  text = text:gsub("\r\n", "\n"):gsub("\r", "\n")
  local lines = {}
  for line in (text .. "\n"):gmatch("(.-)\n") do
    lines[#lines + 1] = line
  end
  return lines
end

local function normalizeLyricsToken(token)
  token = token:gsub("\226\128\153", "'")
  token = token:gsub("\226\128\152", "'")
  token = token:gsub("\226\128\147", "-")
  token = token:gsub("\226\128\148", "-")
  token = token:gsub("\226\136\146", "-")

  local normalized = {}
  for part in token:gmatch("[^-]+") do
    part = part:gsub("\194\160", " ")
    part = part:gsub("^%s+", ""):gsub("%s+$", "")
    part = part:gsub("^%p+", ""):gsub("%p+$", "")

    for _, char in ipairs({ "…", "“", "”", "„", "«", "»" }) do
      part = part:gsub("^" .. char, "")
      part = part:gsub(char .. "$", "")
    end

    if part ~= "" then
      normalized[#normalized + 1] = part
    end
  end
  return normalized
end

local function classifySpeaker(text)
  local lower = text:lower()
  if lower:find("both", 1, true) ~= nil then
    return "BOTH"
  end
  local hasGumi = lower:find("gumi", 1, true) ~= nil
  local hasTeto = lower:find("teto", 1, true) ~= nil
  if hasGumi and hasTeto then
    return "BOTH"
  end
  if hasTeto then
    return "TETO"
  end
  if hasGumi then
    return "GUMI"
  end
  return nil
end

local function extractSpeaker(rawLine)
  local speaker = nil
  local cleaned = rawLine:gsub("%[([^%]]*)%]", function(inner)
    local found = classifySpeaker(trim(inner))
    if found ~= nil then
      speaker = found
    end
    return " "
  end)
  return cleaned, speaker
end

local function speakerAllowed(speaker, filter)
  if speaker == nil then
    return true
  end
  if filter == "all" then
    return true
  end
  if filter == "gumi_both" then
    return speaker == "GUMI" or speaker == "BOTH"
  end
  if filter == "teto_both" then
    return speaker == "TETO" or speaker == "BOTH"
  end
  if filter == "gumi" then
    return speaker == "GUMI"
  end
  if filter == "teto" then
    return speaker == "TETO"
  end
  if filter == "both" then
    return speaker == "BOTH"
  end
  return true
end

local function filterSpeakerLines(lines, filter)
  local kept = {}
  for _, line in ipairs(lines) do
    if speakerAllowed(line.speaker, filter) then
      kept[#kept + 1] = line
    end
  end
  return kept
end

local function parseLyrics(text, speakerFilter)
  text = text:gsub("^\239\187\191", "")
  text = text:gsub("\194\160", " ")

  local lines = {}
  for number, rawLine in ipairs(splitLines(text)) do
    local cleaned, speaker = extractSpeaker(rawLine)
    local trimmed = trim(cleaned)
    if trimmed:sub(1, 1) ~= "#" and trimmed:sub(1, 2) ~= "//" then
      lines[#lines + 1] = {
        text = cleaned,
        speaker = speaker,
        number = number,
      }
    end
  end

  local kept = filterSpeakerLines(lines, speakerFilter)
  local words = {}

  for _, line in ipairs(kept) do
    local lastWord = nil
    for token in line.text:gmatch("%S+") do
      if token:match("^%++$") then
        if lastWord == nil then
          return nil, string.format(
            "Invalid lyrics syntax on line %d: '+' has no preceding word.",
            line.number
          )
        end
        for _ = 1, #token do
          lastWord.segments[#lastWord.segments + 1] = "+"
        end
      elseif token:match("^%-+$") then
        if lastWord == nil then
          return nil, string.format(
            "Invalid lyrics syntax on line %d: '-' has no preceding word.",
            line.number
          )
        end
        for _ = 1, #token do
          lastWord.segments[#lastWord.segments + 1] = "-"
        end
      else
        for _, word in ipairs(normalizeLyricsToken(token)) do
          local entry = {
            word = word,
            segments = { word },
            line = line.number,
            speaker = line.speaker,
          }
          words[#words + 1] = entry
          lastWord = entry
        end
      end
    end
  end

  if #words == 0 then
    return nil, "No lyric words were found. Check the pasted lyrics and the speaker filter."
  end

  return words
end

local function estimateEnglishSyllables(word)
  local lower = word:lower():gsub("[^a-z']", "")
  if #lower == 0 then
    return 0
  end

  local groups = 0
  local inVowel = false
  for index = 1, #lower do
    local char = lower:sub(index, index)
    local isVowel = char == "a"
      or char == "e"
      or char == "i"
      or char == "o"
      or char == "u"
      or (char == "y" and index > 1)
    if isVowel and not inVowel then
      groups = groups + 1
    end
    inVowel = isVowel
  end

  if lower:sub(-1) == "e" and groups > 1 then
    groups = groups - 1
  end
  if lower:match("[^aeiouy]le$") and groups < 2 then
    groups = groups + 1
  end
  if groups < 1 then
    groups = 1
  end
  return groups
end

local function applyAutoSyllables(words, enabled)
  if not enabled then
    return words, {}
  end

  local applied = {}
  for _, word in ipairs(words) do
    if #word.segments == 1
      and word.word:match("^%a[%a']*$") ~= nil
      and #word.word >= 2 then
      local syllables = estimateEnglishSyllables(word.word)
      if syllables > 1 then
        for _ = 2, syllables do
          word.segments[#word.segments + 1] = "+"
        end
        applied[#applied + 1] = {
          word = word.word,
          count = syllables,
        }
      end
    end
  end

  return words, applied
end

local function getLyricsFromClipboard()
  local ok, value = pcall(function()
    return SV:getHostClipboard()
  end)
  if ok and type(value) == "string" then
    return value
  end
  return ""
end

local function getSelectedNotes()
  local okEditor, editor = pcall(function()
    return SV:getMainEditor()
  end)
  if not okEditor or editor == nil then
    return nil, nil, "No piano roll editor is available."
  end

  local okGroup, currentGroup = pcall(function()
    return editor:getCurrentGroup()
  end)
  if not okGroup or currentGroup == nil then
    return nil, nil, "No active Piano Roll group. Open a track and select a group first."
  end

  local okSelection, selection = pcall(function()
    return editor:getSelection()
  end)
  if not okSelection or selection == nil then
    return nil, nil, "The piano roll selection is unavailable."
  end

  local okNotes, notes = pcall(function()
    return selection:getSelectedNotes()
  end)
  if not okNotes or notes == nil or #notes == 0 then
    return nil, nil, "No notes are selected. Select one note per lyric word and try again."
  end

  table.sort(notes, function(a, b)
    local onsetA = a:getOnset()
    local onsetB = b:getOnset()
    if onsetA ~= onsetB then
      return onsetA < onsetB
    end
    local pitchA = a:getPitch()
    local pitchB = b:getPitch()
    if pitchA ~= pitchB then
      return pitchA < pitchB
    end
    return a:getDuration() < b:getDuration()
  end)

  return notes, selection, nil
end

local function validateSelection(notes)
  if #notes == 0 then
    return nil, "No notes are selected."
  end

  local firstParent = notes[1]:getParent()
  if firstParent == nil then
    return nil, "A selected note is not attached to a NoteGroup."
  end

  local groupUUID = firstParent:getUUID()
  for index, note in ipairs(notes) do
    local parent = note:getParent()
    if parent == nil or parent:getUUID() ~= groupUUID then
      return nil, string.format(
        "Selected notes belong to different NoteGroups (note %d is the first mismatch). " ..
        "Select notes from a single group and try again.",
        index
      )
    end
  end

  return firstParent, nil
end

local function blicksFromDivisor(divisor)
  if divisor == nil or divisor <= 0 then
    return 0
  end
  local quarter = SV.QUARTER or 705600000
  return math.floor(quarter / divisor)
end

local function parseCustomWeights(text)
  local weights = {}
  for token in tostring(text or ""):gmatch("[^,;%s]+") do
    local value = tonumber(token)
    if value == nil or value <= 0 then
      return nil, "Custom weights must be positive numbers separated by commas."
    end
    weights[#weights + 1] = value
  end
  if #weights == 0 then
    return nil, "Custom weights are empty. Enter values such as 1, 1, 2."
  end
  return weights, nil
end

local function buildWeights(mode, customWeights, count)
  local weights = {}
  if mode == "first_longer" then
    for index = 1, count do
      weights[index] = index == 1 and 2 or 1
    end
  elseif mode == "last_longer" then
    for index = 1, count do
      weights[index] = index == count and 2 or 1
    end
  elseif mode == "stress" then
    for index = 1, count do
      weights[index] = index % 2 == 1 and 2 or 1
    end
  elseif mode == "custom" then
    if customWeights == nil or #customWeights == 0 then
      return nil, "Custom weights are empty."
    end
    for index = 1, count do
      weights[index] = customWeights[(index - 1) % #customWeights + 1]
    end
  else
    for index = 1, count do
      weights[index] = 1
    end
  end
  return weights, nil
end

local function allocateDurations(duration, weights, minBlicks, gridBlicks)
  local count = #weights
  local minimum = math.max(1, math.floor(minBlicks or 0))

  if count == 1 then
    return { duration }, nil
  end

  if duration < count * minimum then
    return nil, string.format(
      "Cannot fit %d notes into %d blicks with a minimum length of %d blicks.",
      count,
      duration,
      minimum
    )
  end

  local totalWeight = 0
  for index = 1, count do
    totalWeight = totalWeight + weights[index]
  end
  if totalWeight <= 0 then
    return nil, "Duration weights must be positive."
  end

  local active = {}
  local target = {}
  for index = 1, count do
    active[index] = true
  end

  local remaining = duration
  local activeCount = count

  while activeCount > 0 do
    local activeWeight = 0
    for index = 1, count do
      if active[index] then
        activeWeight = activeWeight + weights[index]
      end
    end
    if activeWeight <= 0 then
      return nil, "Duration weights must be positive."
    end

    local below = {}
    for index = 1, count do
      if active[index] then
        local value = remaining * weights[index] / activeWeight
        if value < minimum - 1e-9 then
          below[#below + 1] = index
        end
      end
    end

    if #below == 0 then
      for index = 1, count do
        if active[index] then
          target[index] = remaining * weights[index] / activeWeight
        end
      end
      break
    end

    for _, index in ipairs(below) do
      target[index] = minimum
      active[index] = false
      remaining = remaining - minimum
      activeCount = activeCount - 1
    end
    if remaining < 0 then
      return nil, "The minimum note length is too large for this source note."
    end
  end

  local base = {}
  local fractions = {}
  local order = {}
  local allocated = 0
  for index = 1, count do
    base[index] = math.floor(target[index] + 1e-9)
    fractions[index] = target[index] - base[index]
    allocated = allocated + base[index]
    order[index] = index
  end

  local leftover = duration - allocated
  if leftover < 0 then
    return nil, "Duration allocation failed due to rounding."
  end
  if leftover > count then
    leftover = count
  end

  table.sort(order, function(a, b)
    if fractions[a] ~= fractions[b] then
      return fractions[a] > fractions[b]
    end
    return a > b
  end)

  for index = 1, leftover do
    base[order[index]] = base[order[index]] + 1
  end

  if gridBlicks ~= nil and gridBlicks > 1 then
    local boundaries = {}
    local cursor = 0
    for index = 1, count - 1 do
      cursor = cursor + base[index]
      local snapped = math.floor((cursor + gridBlicks / 2) / gridBlicks) * gridBlicks
      if snapped <= 0 or snapped >= duration then
        return nil, "Grid snapping would move a note outside the source note. Use a finer grid or disable snapping."
      end
      boundaries[index] = snapped
    end

    local previous = 0
    for index = 1, count - 1 do
      if boundaries[index] <= previous then
        return nil, "Grid snapping would create a zero-length note. Use a finer grid or disable snapping."
      end
      if boundaries[index] - previous < minimum then
        return nil, "Grid snapping would violate the minimum note length. Use a finer grid, a smaller minimum, or disable snapping."
      end
      previous = boundaries[index]
    end
    if duration - previous < minimum then
      return nil, "Grid snapping would make the final note shorter than the minimum. Use a finer grid, a smaller minimum, or disable snapping."
    end

    local result = {}
    previous = 0
    for index = 1, count do
      local boundary = (index == count) and duration or boundaries[index]
      result[index] = boundary - previous
      previous = boundary
    end
    return result, nil
  end

  return base, nil
end

local function flattenLyricSegments(words)
  local sequence = {}
  for _, word in ipairs(words) do
    for _, lyric in ipairs(word.segments) do
      sequence[#sequence + 1] = lyric
    end
  end
  return sequence
end

local function allocateSegmentCounts(notes, requiredCount)
  local sourceCount = #notes
  local counts = {}
  local durations = {}
  local totalDuration = 0

  for index, note in ipairs(notes) do
    local duration = math.floor(note:getDuration() + 0.5)
    if duration <= 0 then
      return nil, nil, string.format(
        "Selected note %d has an invalid duration of %d blicks.",
        index,
        duration
      )
    end
    durations[index] = duration
    totalDuration = totalDuration + duration
    counts[index] = 1
  end

  local remaining = requiredCount - sourceCount
  if remaining < 0 then
    return nil, nil, "fewer-lyrics"
  end
  if remaining == 0 then
    return counts, durations, nil
  end
  if totalDuration <= 0 then
    return nil, nil, "The selected notes have no usable duration."
  end

  local fractions = {}
  local assigned = 0
  for index = 1, sourceCount do
    local quota = remaining * durations[index] / totalDuration
    local base = math.floor(quota)
    counts[index] = counts[index] + base
    fractions[index] = quota - base
    assigned = assigned + base
  end

  local order = {}
  for index = 1, sourceCount do
    order[index] = index
  end
  table.sort(order, function(a, b)
    if fractions[a] ~= fractions[b] then
      return fractions[a] > fractions[b]
    end
    if durations[a] ~= durations[b] then
      return durations[a] > durations[b]
    end
    return a < b
  end)

  local leftover = remaining - assigned
  for index = 1, leftover do
    counts[order[index]] = counts[order[index]] + 1
  end

  return counts, durations, nil
end

local function addWordSplits(plan, words)
  for _, word in ipairs(words) do
    if #word.segments > 1 then
      plan.splits[#plan.splits + 1] = {
        word = word.word,
        count = #word.segments,
      }
    end
  end
end

local function buildSplitPlan(notes, words, settings, autoApplied)
  local sequence = flattenLyricSegments(words)
  local requiredCount = #sequence
  local sourceCount = #notes
  settings = settings or {}

  local plan = {
    originals = notes,
    entries = {},
    splits = {},
    sourceSplits = {},
    mergedGroups = {},
    autoSyllables = autoApplied or {},
    resultCount = 0,
    wordCount = #words,
    segmentCount = requiredCount,
    sourceCount = sourceCount,
    settings = settings,
  }

  if requiredCount < sourceCount then
    if settings.fewerMode ~= "merge" then
      return nil, string.format(
        "Not enough lyrics for the selected notes.\n\n" ..
        "Parsed lyric words: %d\nRequired lyric notes: %d\nSelected source notes: %d\n\n" ..
        "Choose 'Merge extra notes' in the dialog to combine the selected source notes, " ..
        "select %d notes or fewer, or add more lyrics.",
        #words,
        requiredCount,
        sourceCount,
        requiredCount
      )
    end

    local groupCount = requiredCount
    local baseSize = math.floor(sourceCount / groupCount)
    local extra = sourceCount % groupCount
    local noteIndex = 1
    local lyricIndex = 1

    for groupIndex = 1, groupCount do
      local size = baseSize + (groupIndex <= extra and 1 or 0)
      local firstNote = notes[noteIndex]
      local lastNote = notes[noteIndex + size - 1]
      local onset = math.floor(firstNote:getOnset() + 0.5)
      local lastEnd = math.floor(lastNote:getOnset() + lastNote:getDuration() + 0.5)
      local duration = lastEnd - onset

      if duration <= 0 then
        return nil, string.format("Merged note %d has an invalid duration.", groupIndex)
      end

      local lyric = sequence[lyricIndex]
      plan.entries[#plan.entries + 1] = {
        source = firstNote,
        sourceIndex = noteIndex,
        lyric = lyric,
        onset = onset,
        duration = duration,
        pitch = firstNote:getPitch(),
        first = true,
        isMarker = lyric == "+" or lyric == "-",
        originalLyric = firstNote:getLyrics(),
      }
      plan.resultCount = plan.resultCount + 1
      plan.mergedGroups[#plan.mergedGroups + 1] = {
        firstIndex = noteIndex,
        lastIndex = noteIndex + size - 1,
        count = size,
      }

      noteIndex = noteIndex + size
      lyricIndex = lyricIndex + 1
    end

    plan.mode = "merge"
    addWordSplits(plan, words)
    return plan, nil
  end

  local counts, durations, allocationError = allocateSegmentCounts(notes, requiredCount)
  if counts == nil then
    return nil, tostring(allocationError)
  end

  plan.mode = requiredCount == sourceCount and "one-to-one" or "auto-expand"

  local lyricIndex = 1
  for index, note in ipairs(notes) do
    local count = counts[index]
    local duration = durations[index]
    local onset = math.floor(note:getOnset() + 0.5)
    local pitch = note:getPitch()
    local originalLyric = note:getLyrics()

    local weights, weightError = buildWeights(
      settings.durationMode or "equal",
      settings.customWeights,
      count
    )
    if weights == nil then
      return nil, weightError
    end

    local segmentDurations, durationError = allocateDurations(
      duration,
      weights,
      settings.minBlicks or 0,
      settings.gridBlicks or 0
    )
    if segmentDurations == nil then
      return nil, string.format("Source note %d: %s", index, durationError)
    end

    local cursor = onset
    for segment = 1, count do
      local segmentDuration = segmentDurations[segment]
      local lyric = sequence[lyricIndex]
      plan.entries[#plan.entries + 1] = {
        source = note,
        sourceIndex = index,
        lyric = lyric,
        onset = cursor,
        duration = segmentDuration,
        pitch = pitch,
        first = segment == 1,
        isMarker = lyric == "+" or lyric == "-",
        originalLyric = originalLyric,
      }
      plan.resultCount = plan.resultCount + 1
      lyricIndex = lyricIndex + 1
      cursor = cursor + segmentDuration
    end

    if count > 1 then
      plan.sourceSplits[#plan.sourceSplits + 1] = {
        index = index,
        count = count,
      }
    end
  end

  addWordSplits(plan, words)
  return plan, nil
end

local function copyOptionalProperty(source, target, getterName, setterName)
  local hasGetter = false
  local hasSetter = false
  pcall(function()
    hasGetter = type(source[getterName]) == "function"
    hasSetter = type(target[setterName]) == "function"
  end)
  if not hasGetter or not hasSetter then
    return
  end
  local okGet, value = pcall(function()
    return source[getterName](source)
  end)
  if okGet and value ~= nil then
    pcall(function()
      target[setterName](target, value)
    end)
  end
end

local SV1_ATTRIBUTE_KEYS = {
  "tF0Offset",
  "tF0Left",
  "tF0Right",
  "dF0Left",
  "dF0Right",
  "tF0VbrStart",
  "tF0VbrLeft",
  "tF0VbrRight",
  "dF0Vbr",
  "pF0Vbr",
  "fF0Vbr",
  "tNoteOffset",
  "exprGroup",
}

local function copyAttributes(source, target)
  if type(source.getAttributes) ~= "function" or type(target.setAttributes) ~= "function" then
    return
  end

  local ok, attributes = pcall(function()
    return source:getAttributes()
  end)
  if not ok or attributes == nil then
    return
  end

  local clean = {}

  if type(attributes) == "table" then
    pcall(function()
      for key, value in pairs(attributes) do
        if key ~= "alt" and key ~= "dur" then
          clean[key] = value
        end
      end
    end)
  else
    for _, key in ipairs(SV1_ATTRIBUTE_KEYS) do
      local okValue, value = pcall(function()
        return attributes[key]
      end)
      if okValue and value ~= nil then
        clean[key] = value
      end
    end
  end

  if next(clean) == nil then
    return
  end

  pcall(function()
    target:setAttributes(clean)
  end)
end

local function createGeneratedNote(entry)
  local note = nil

  local canClone = entry.first
    and not entry.isMarker
    and entry.lyric == entry.originalLyric

  if canClone then
    local ok, clone = pcall(function()
      return entry.source:clone()
    end)
    if ok and clone ~= nil then
      note = clone
    end
  end

  if note == nil then
    note = SV:create("Note")
    note:setPitch(entry.pitch)
    copyAttributes(entry.source, note)
    copyOptionalProperty(entry.source, note, "getPitchAutoMode", "setPitchAutoMode")
    copyOptionalProperty(entry.source, note, "getMusicalType", "setMusicalType")
    copyOptionalProperty(entry.source, note, "getLanguageOverride", "setLanguageOverride")
    copyOptionalProperty(entry.source, note, "getDetune", "setDetune")

    if entry.first and not entry.isMarker and entry.lyric == entry.originalLyric
      and type(entry.source.getPhonemes) == "function"
      and type(note.setPhonemes) == "function" then
      local okPhonemes, phonemes = pcall(function()
        return entry.source:getPhonemes()
      end)
      if okPhonemes and type(phonemes) == "string" and phonemes ~= "" then
        pcall(function()
          note:setPhonemes(phonemes)
        end)
      end
    end
  end

  note:setTimeRange(entry.onset, entry.duration)
  note:setLyrics(entry.lyric)

  return note
end

local function removeNoteIndices(group, indices)
  local sorted = {}
  for _, index in ipairs(indices) do
    sorted[#sorted + 1] = index
  end
  table.sort(sorted, function(a, b)
    return a > b
  end)
  for _, index in ipairs(sorted) do
    group:removeNote(index)
  end
end

local function applyPlan(plan, group, selection)
  local okProject, project = pcall(function()
    return SV:getProject()
  end)
  if not okProject or project == nil then
    return nil, "No project is open."
  end

  log("apply: creating generated notes")
  local generated = {}
  for _, entry in ipairs(plan.entries) do
    local ok, note = pcall(createGeneratedNote, entry)
    if not ok or note == nil then
      log("apply: note creation failed: " .. tostring(note))
      return nil, "Failed to create a replacement note: " .. tostring(note)
    end
    generated[#generated + 1] = note
  end
  log("apply: generated notes created: " .. #generated)

  local backups = {}
  for index, note in ipairs(plan.originals) do
    local ok, clone = pcall(function()
      return note:clone()
    end)
    if ok and clone ~= nil then
      backups[index] = clone
    end
  end

  local originalIndices = {}
  for index, note in ipairs(plan.originals) do
    local ok, noteIndex = pcall(function()
      return note:getIndexInParent()
    end)
    if not ok or type(noteIndex) ~= "number" then
      return nil, string.format(
        "Could not locate original note %d inside its NoteGroup. No project changes were made.",
        index
      )
    end
    originalIndices[#originalIndices + 1] = noteIndex
  end

  log("apply: calling newUndoRecord")
  project:newUndoRecord()
  log("apply: removing originals")

  local okRemove, removeError = pcall(function()
    removeNoteIndices(group, originalIndices)
  end)
  if not okRemove then
    return nil, "Failed to remove the original notes: " .. tostring(removeError) ..
      "\nPress Ctrl+Z to restore the project."
  end

  log("apply: adding generated notes")
  local added = 0
  local okAdd, addError = pcall(function()
    for _, note in ipairs(generated) do
      group:addNote(note)
      added = added + 1
    end
  end)

  if not okAdd then
    pcall(function()
      local addedIndices = {}
      for index = 1, added do
        local okIndex, noteIndex = pcall(function()
          return generated[index]:getIndexInParent()
        end)
        if okIndex and type(noteIndex) == "number" then
          addedIndices[#addedIndices + 1] = noteIndex
        end
      end
      removeNoteIndices(group, addedIndices)
    end)
    pcall(function()
      for index = 1, #plan.originals do
        if backups[index] ~= nil then
          group:addNote(backups[index])
        end
      end
    end)
    return nil, "Failed to insert replacement notes: " .. tostring(addError) ..
      "\nThe original notes were restored where possible. Press Ctrl+Z if the project looks wrong."
  end
  log("apply: added generated notes: " .. added)

  if selection ~= nil then
    pcall(function()
      selection:clearNotes()
      for _, note in ipairs(generated) do
        selection:selectNote(note)
      end
    end)
  end

  return generated, nil
end

local function buildPreview(plan)
  local mapping = "One-to-one"
  if plan.mode == "auto-expand" then
    mapping = "Auto expand"
  elseif plan.mode == "merge" then
    mapping = "Merge extra notes"
  end

  local lines = {
    "Selected source notes: " .. #plan.originals,
    "Parsed lyric words: " .. plan.wordCount,
    "Required lyric notes: " .. plan.segmentCount,
    "Original notes: " .. #plan.originals,
    "Resulting notes: " .. plan.resultCount,
    "Mapping: " .. mapping,
  }

  if plan.settings ~= nil then
    lines[#lines + 1] = ""
    lines[#lines + 1] = "Duration mode: " .. (plan.settings.durationLabel or "Equal Split")
    lines[#lines + 1] = "Minimum length: " .. (plan.settings.minLabel or "None")
    lines[#lines + 1] = "Grid snap: " .. (plan.settings.gridLabel or "None")
    lines[#lines + 1] = "Auto syllables: " .. (plan.settings.autoSyllables and "On" or "Off")
    lines[#lines + 1] = "Fewer lyrics: " ..
      (plan.settings.fewerMode == "merge" and "Merge extra notes" or "Refuse")
  end

  if #plan.autoSyllables > 0 then
    lines[#lines + 1] = ""
    lines[#lines + 1] = "Auto syllable estimate:"
    local limit = math.min(#plan.autoSyllables, 20)
    for index = 1, limit do
      local item = plan.autoSyllables[index]
      lines[#lines + 1] = "- " .. item.word .. ": " .. item.count .. " notes"
    end
    if #plan.autoSyllables > limit then
      lines[#lines + 1] = "- ... and " .. (#plan.autoSyllables - limit) .. " more"
    end
  end

  if #plan.mergedGroups > 0 then
    lines[#lines + 1] = ""
    lines[#lines + 1] = "Source note merge:"
    local limit = math.min(#plan.mergedGroups, 20)
    for index = 1, limit do
      local group = plan.mergedGroups[index]
      lines[#lines + 1] = "- Notes " .. group.firstIndex .. "-" .. group.lastIndex .. ": 1 note"
    end
    if #plan.mergedGroups > limit then
      lines[#lines + 1] = "- ... and " .. (#plan.mergedGroups - limit) .. " more"
    end
  end

  if #plan.sourceSplits > 0 then
    lines[#lines + 1] = ""
    lines[#lines + 1] = "Source note expansion:"
    local limit = math.min(#plan.sourceSplits, 20)
    for index = 1, limit do
      local split = plan.sourceSplits[index]
      lines[#lines + 1] = "- Note " .. split.index .. ": " .. split.count .. " notes"
    end
    if #plan.sourceSplits > limit then
      lines[#lines + 1] = "- ... and " .. (#plan.sourceSplits - limit) .. " more"
    end
  end

  if #plan.splits > 0 then
    lines[#lines + 1] = ""
    lines[#lines + 1] = "Detected syllable splits:"
    local limit = math.min(#plan.splits, 20)
    for index = 1, limit do
      local split = plan.splits[index]
      lines[#lines + 1] = "- " .. split.word .. ": " .. split.count .. " notes"
    end
    if #plan.splits > limit then
      lines[#lines + 1] = "- ... and " .. (#plan.splits - limit) .. " more"
    end
  end

  if #lines > 40 then
    local truncated = {}
    for index = 1, 40 do
      truncated[index] = lines[index]
    end
    truncated[#truncated + 1] = "... preview truncated ..."
    lines = truncated
  end

  return table.concat(lines, "\n")
end

local function valueAccepted(value)
  if value == true or value == 1 then
    return true
  end
  if value == false or value == nil or value == 0 then
    return false
  end
  local text = tostring(value):lower()
  return text == "ok" or text == "true" or text == "yes" or text == "1"
end

local function dialogAccepted(result)
  if result == nil then
    return false
  end
  return valueAccepted(result.status)
end

local function resolveSpeakerFilter(answer)
  if type(answer) == "number" then
    return SPEAKER_KEYS[answer + 1] or "all"
  end
  if type(answer) == "string" then
    for index, label in ipairs(SPEAKER_LABELS) do
      if label == answer then
        return SPEAKER_KEYS[index]
      end
    end
  end
  return "all"
end

local function comboIndex(answer, count, fallback)
  local index = tonumber(answer)
  if index == nil then
    return fallback or 0
  end
  index = math.floor(index)
  if index < 0 or index >= count then
    return fallback or 0
  end
  return index
end

local function run()
  log("run start")

  local okProject, project = pcall(function()
    return SV:getProject()
  end)
  if not okProject or project == nil then
    log("no project: " .. tostring(project))
    SV:showMessageBox(TITLE, "No project is open. Open a project in Synthesizer V Studio first.")
    return
  end

  local notes, selection, selectionError = getSelectedNotes()
  if notes == nil then
    log("selection error: " .. tostring(selectionError))
    SV:showMessageBox(TITLE, selectionError)
    return
  end
  log("selected notes: " .. #notes)

  local group, groupError = validateSelection(notes)
  if group == nil then
    log("group error: " .. tostring(groupError))
    SV:showMessageBox(TITLE, groupError)
    return
  end

  local clipboard = getLyricsFromClipboard()
  log("clipboard length: " .. #clipboard)
  local message = string.format(
    "Selected source notes: %d\n\n" ..
    "Synthloid creates the notes required by the lyrics. " ..
    "Lyrics are pre-loaded from the clipboard when available.",
    #notes
  )

  local form = {
    title = TITLE,
    message = message,
    buttons = "OkCancel",
    widgets = {
      {
        name = "lyrics",
        type = "TextArea",
        label = "Lyrics",
        height = 140,
        default = clipboard,
      },
      {
        name = "speaker",
        type = "ComboBox",
        label = "Speaker filter",
        choices = SPEAKER_LABELS,
        default = 0,
      },
      {
        name = "duration_mode",
        type = "ComboBox",
        label = "Duration mode",
        choices = DURATION_LABELS,
        default = 0,
      },
      {
        name = "custom_weights",
        type = "TextBox",
        label = "Custom weights (custom mode only)",
        default = "1, 1, 2",
      },
      {
        name = "min_length",
        type = "ComboBox",
        label = "Minimum note length",
        choices = MIN_LENGTH_LABELS,
        default = 0,
      },
      {
        name = "grid",
        type = "ComboBox",
        label = "Grid snap (interior boundaries)",
        choices = GRID_LABELS,
        default = 0,
      },
      {
        name = "auto_syllables",
        type = "ComboBox",
        label = "Auto syllables (English estimate)",
        choices = AUTO_SYLLABLE_LABELS,
        default = 0,
      },
      {
        name = "fewer",
        type = "ComboBox",
        label = "If lyrics need fewer notes",
        choices = FEWER_LYRICS_LABELS,
        default = 0,
      },
    },
  }

  local result = SV:showCustomDialog(form)
  log("custom dialog result type: " .. type(result))
  if result ~= nil then
    log("custom dialog status type: " .. type(result.status) .. ", value: " .. tostring(result.status))
  end
  if not dialogAccepted(result) then
    log("custom dialog cancelled")
    return
  end

  local answers = result.answers or {}
  local lyrics = answers.lyrics
  log("lyrics type: " .. type(lyrics) .. ", length: " .. tostring(type(lyrics) == "string" and #lyrics or -1))
  if type(lyrics) ~= "string" or trim(lyrics) == "" then
    SV:showMessageBox(TITLE, "No lyrics were provided. Paste or type the lyrics and try again.")
    return
  end

  local speakerFilter = resolveSpeakerFilter(answers.speaker)
  log("speaker answer type: " .. type(answers.speaker) .. ", value: " .. tostring(answers.speaker) .. ", filter: " .. speakerFilter)

  local durationIndex = comboIndex(answers.duration_mode, #DURATION_LABELS, 0)
  local minIndex = comboIndex(answers.min_length, #MIN_LENGTH_LABELS, 0)
  local gridIndex = comboIndex(answers.grid, #GRID_LABELS, 0)
  local autoIndex = comboIndex(answers.auto_syllables, #AUTO_SYLLABLE_LABELS, 0)
  local fewerIndex = comboIndex(answers.fewer, #FEWER_LYRICS_LABELS, 0)

  local durationMode = DURATION_MODES[durationIndex + 1] or "equal"
  local customWeights = nil
  if durationMode == "custom" then
    local weightError = nil
    customWeights, weightError = parseCustomWeights(answers.custom_weights)
    if customWeights == nil then
      log("custom weight error: " .. tostring(weightError))
      SV:showMessageBox(TITLE, weightError)
      return
    end
  end

  local settings = {
    durationMode = durationMode,
    durationLabel = DURATION_LABELS[durationIndex + 1] or "Equal Split",
    customWeights = customWeights,
    minBlicks = blicksFromDivisor(MIN_LENGTH_DIVISORS[minIndex + 1] or 0),
    minLabel = MIN_LENGTH_LABELS[minIndex + 1] or "None",
    gridBlicks = blicksFromDivisor(GRID_DIVISORS[gridIndex + 1] or 0),
    gridLabel = GRID_LABELS[gridIndex + 1] or "None",
    autoSyllables = autoIndex == 1,
    fewerMode = fewerIndex == 1 and "merge" or "refuse",
  }
  log("settings: duration=" .. settings.durationMode ..
    ", min=" .. settings.minLabel ..
    ", grid=" .. settings.gridLabel ..
    ", auto=" .. tostring(settings.autoSyllables) ..
    ", fewer=" .. settings.fewerMode)

  local words, parseError = parseLyrics(lyrics, speakerFilter)
  if words == nil then
    log("parse error: " .. tostring(parseError))
    SV:showMessageBox(TITLE, parseError)
    return
  end
  log("parsed words: " .. #words)

  local autoApplied = {}
  words, autoApplied = applyAutoSyllables(words, settings.autoSyllables)
  if #autoApplied > 0 then
    log("auto syllable words: " .. #autoApplied)
  end

  local plan, planError = buildSplitPlan(notes, words, settings, autoApplied)
  if plan == nil then
    log("plan error: " .. tostring(planError))
    SV:showMessageBox(TITLE, planError)
    return
  end
  log("plan entries: " .. plan.resultCount)

  local confirmed = SV:showOkCancelBox(TITLE, buildPreview(plan))
  log("preview confirm type: " .. type(confirmed) .. ", value: " .. tostring(confirmed))
  if not valueAccepted(confirmed) then
    log("preview cancelled")
    return
  end

  local generated, applyError = applyPlan(plan, group, selection)
  if generated == nil then
    log("apply error: " .. tostring(applyError))
    SV:showMessageBox(TITLE, applyError)
    return
  end
  log("apply done, generated notes: " .. #generated)

  SV:showMessageBox(TITLE, string.format(
    "Done. %d original notes were replaced with %d notes.\n" ..
    "The generated notes remain selected. Use Ctrl+Z to undo.",
    #plan.originals,
    #generated
  ))
end

function getClientInfo()
  log("getClientInfo called")
  return {
    name = TITLE,
    category = "Synthloid",
    author = "Synthloid contributors",
    versionNumber = 2,
    minEditorVersion = 0,
  }
end

function main()
  log("main entered")
  local ok, errorMessage = pcall(run)
  if not ok then
    log("unexpected error: " .. tostring(errorMessage))
    pcall(function()
      SV:showMessageBox(TITLE, "Unexpected error:\n" .. tostring(errorMessage))
    end)
  end
  pcall(function()
    SV:finish()
  end)
end
