# Synthloid

Version 4 is one Lua script for Synthesizer V Studio 1 Pro. It splits a melody note or a selected phrase into the notes your lyrics need, using the native `+` and `-` syntax. One source note can become a full phrase; several source notes keep their pitch contour and are expanded proportionally.

## Requirements

- Synthesizer V Studio 1 Pro (Windows 10/11).
- Scripting enabled. This is a Pro feature.
- Runs without external apps, Lua packages, network access or clipboard tools.
- Uses the Studio 1.x Lua API. Studio 2-only methods are optional and guarded.

## Installation

1. Open Synthesizer V Studio 1 Pro.
2. Select **Scripts → Open Scripts Folder**.
3. Copy `Synthloid_AutoSyllableSplit.lua` into that folder. For the best syllable coverage, also copy `Synthloid_English.dict` next to it. The dictionary is optional.
4. Select **Scripts → Rescan** or restart the application.
5. Run **Synthloid — Auto Syllable Split** from the Scripts menu.

To assign a keyboard shortcut, open **Settings → Keyboard** and bind a key to the script.

## Quick start

1. In the Piano Roll, create the melody. One note is enough for a short phrase.
2. Copy the lyrics to the system clipboard.
3. Select the source notes that cover the phrase, in any order.
4. Run **Synthloid — Auto Syllable Split**.
5. Check the lyrics, settings and preview.
6. Press OK to apply, or Cancel to leave the project untouched.

Example:

```text
That payline + payline + let it roll
```

Selected source notes: 1.

Result: 8 notes with lyrics:

```text
That  payline  +  payline  +  let  it  roll
```

The source note is split across all required lyric notes. If you select six notes instead, the same lyrics map one-to-one and produce the same eight notes. Generated notes inherit their source note's pitch and preserve each source note's time range. The generated notes stay selected, and the whole edit is one undo step.

## Dialog options

| Option | Values | Default |
| --- | --- | --- |
| Lyrics | Clipboard prefill or manual text | Clipboard |
| Speaker filter | All lines, GUMI + Both, Teto + Both, GUMI only, Teto only, Both only | All lines |
| Duration mode | Equal Split, First Longer, Last Longer, Stress 2-1, Custom Weights, Grid Steps | Equal Split |
| Custom weights | Positive numbers such as `1, 1, 2` | `1, 1, 2` |
| Minimum note length | None, 1/32, 1/16, 1/8, 1/4 note | None |
| Grid step / snap | None, 1/4, 1/8, 1/16, 1/32 note | None |
| Syllable source | Off, Vowel estimate, Dictionary + phoneme rules | Off |
| Lyric text | Markers (+), Syllable text | Markers (+) |
| If lyrics need fewer notes | Refuse, Merge extra notes | Refuse |

## Note mapping

- At least one source note must be selected, and all selected notes must belong to the same NoteGroup. Notes are sorted by onset, then pitch, then duration.
- Lyrics flatten into required notes: one per word, plus one per `+` or `-` marker.
- Equal counts map one-to-one.
- More lyric notes than source notes: every source note gets at least one result note, and extra notes are allocated by source duration using the largest-remainder method.
- Fewer lyric notes with **Refuse**: the script stops and changes nothing.
- Fewer lyric notes with **Merge extra notes**: adjacent source notes form groups. Each group becomes one note from the first onset to the last end, using the first note's pitch. Gaps inside a group are filled.
- Every source note must be long enough to give each assigned segment at least one blick.

## Duration modes

For a source note that produces `count` notes:

| Mode | Weights |
| --- | --- |
| Equal Split | `1, 1, 1, ...` |
| First Longer | `2, 1, 1, ...` |
| Last Longer | `1, 1, ..., 2` |
| Stress 2-1 | `2, 1, 2, 1, ...` |
| Custom Weights | The entered pattern, cycled to fit `count` |
| Grid Steps | Whole grid steps, allocated as evenly as possible |

Durations are proportional to the weights. Integer blicks are assigned with the largest-remainder method, so the sum matches the source duration. Equal weights put the remainder on the final segment.

Minimum note length is applied before rounding. Segments below the minimum are raised, and the extra time comes from the longer segments. If the minimum cannot fit, the script names the source note and stops.

Grid Steps uses the value from **Grid step / snap**. Each segment gets whole grid steps counted from the source note onset, and any leftover blicks go to the final note so the source end is preserved. If the note has fewer grid steps than required syllables, the script stops and asks for a finer grid.

Grid snap in the other duration modes moves only interior boundaries and keeps the source start and end fixed. If snapping would create a zero-length segment or break the minimum, the script reports the conflict and stops.

## Syllable sources

The **Syllable source** option controls how missing `+` markers are added. Words with explicit `+` or `-` markers are never changed.

- **Off**: only explicit markers are used.
- **Vowel estimate**: counts vowel groups and handles common endings. Fast and self-contained, but it ignores stress, irregular spellings and many silent letters.
- **Dictionary + phoneme rules**: looks up the word in `Synthloid_English.dict`, runs a phoneme-rule estimate, and compares both. If they agree, that count is used. If they disagree, the dictionary count wins and the preview marks the word. Unknown words use the phoneme rules; the vowel estimate is the final fallback.

The dictionary file covers about 3,000 common English words. It is optional. Without it, the script uses a smaller built-in core and the phoneme rules. The dictionary is generated from the CMU Pronouncing Dictionary; see `THIRD_PARTY_NOTICES.md`.

Example counts:

| Word | Notes |
| --- | --- |
| beautiful | 3 |
| payline | 2 |
| love | 1 |
| little | 2 |

The preview lists changed words, their source, and any dictionary/phoneme disagreement, up to 20 entries.

## Syllable text

The **Lyric text** option controls what the generated notes contain.

- **Markers (+)**: the first note keeps the word and the rest receive `+` or `-`, which Synthesizer V interprets natively.
- **Syllable text**: `+` markers are replaced with the actual syllable chunks, for example `beau | ti | ful` or `busi | ness`. `-` continuation markers stay `-`.

The splitter first uses hyphenation data from the dictionary. If the hyphenation count does not match the syllable count, it adjusts the chunks by splitting or merging at vowel boundaries. Unknown words fall back to spelling rules. When no reliable split exists, the word keeps its `+` markers and the preview lists it.

Text splitting changes pronunciation because SynthV sings each chunk independently. Check the **Syllable text** preview before applying.

## Supported lyric syntax

```text
beautiful + +
don't
twenty one
I'm feeling lucky
The house gets paid before you win
[GUMI] That payline + payline + let it roll
[Teto] Cute little + bells collect + the toll
[GUMI & Teto] Shared line
[Chorus: GUMI] One more time
# a comment line
[Chorus]
```

| Syntax | Behavior |
| --- | --- |
| Whitespace | Separates lexical words. Tabs and multiple spaces are accepted. |
| `+` | Adds one extra syllable note to the previous word. Consecutive markers are supported. |
| `-` | Adds one continuation note to the previous syllable. The note receives `-`. |
| `++` / `--` | Shorthand for two consecutive markers. |
| Apostrophes | Preserved inside words: `don't`, `I'm`, `you're`. Curly apostrophes are normalized to `'`. |
| Hyphens | Split a word into lexical words: `twenty-one` becomes `twenty` and `one`. |
| Punctuation | Removed at word edges. It never creates notes. |
| `[GUMI]`, `[Teto]`, `[Both]` | Speaker tags. Case-insensitive. |
| `[GUMI & Teto]`, `[GUMI + Teto]`, `[GUMI/Teto]` | Recognized as Both. |
| `[Chorus: GUMI]`, `[Verse: Teto]` | The speaker inside the tag is recognized. |
| Other `[tags]` | Ignored as section headings and never treated as lyrics. |
| `#` or `//` at line start | Comment line, ignored. |
| Blank lines, CRLF, LF | Accepted. |
| Unicode BOM and non-breaking spaces | Accepted. |

Markers must follow a word on the same line. A line starting with `+` or `-` is reported as invalid syntax.

## Speaker filtering

Speaker tags apply to the whole line. Lines without a speaker tag are included in every mode.

| Mode | Lines processed |
| --- | --- |
| All lines | Every line. |
| GUMI + Both | GUMI, Both and untagged lines. |
| Teto + Both | Teto, Both and untagged lines. |
| GUMI only | GUMI and untagged lines. |
| Teto only | Teto and untagged lines. |
| Both only | Both and untagged lines. |

## Preview

The preview is built from the parsed lyrics and the current selection. It shows the source, word, required and resulting counts; the mapping mode and active settings; syllable-source decisions; syllable text chunks; source expansion or merge groups; and per-word splits. Nothing is modified until you confirm.

## Property preservation

- The first word of a source note is created with `Note:clone()` when its lyric matches the source note's existing lyric. This keeps the source properties, attributes and user phonemes.
- When the lyric differs, or when the segment is a `+` or `-` continuation, a fresh note is created with `SV:create("Note")`. It copies pitch, sanitized note attributes and any Studio 2 optional properties that exist in the host.
- Phoneme arrays (`alt`, `dur`) are not copied to new or continuation notes. Those notes are created without user phonemes so Synthesizer V's native lyric conversion and syllable continuation work.
- Pitch auto mode, musical type, language override and detune are copied only when those methods exist.
- All generated notes stay in the original NoteGroup.

## Safety

- All validation and plan calculation happen before editing.
- Replacement notes are created before any original note is removed.
- Only selected notes are removed. No other note, track, group, voice database, tempo, time signature, automation or unrelated project parameter is modified.
- The edit is wrapped in a native undo record.
- If insertion fails, the script attempts to restore the originals and tells the user to use Ctrl+Z.
- Cancel at either dialog leaves the project unchanged.

## Deliverables

- `Synthloid_AutoSyllableSplit.lua`: installation-ready script.
- `Synthloid_English.dict`: optional English syllable dictionary, about 3,000 words.
- `README.md`: this file.
- `TESTING.md`: test cases, automated results and runtime checklist.
- `THIRD_PARTY_NOTICES.md`: CMU Pronouncing Dictionary license.
- `LICENSE`: MIT.

## Known limitations

- At least one source note must be selected. The script does not invent a melody or a start position.
- Merge mode fills gaps inside each merged group and keeps the first note's pitch. It replaces the selected notes, so enable it deliberately.
- The syllable dictionary covers about 3,000 common words. Unknown words use phoneme rules, which can still be wrong. Explicit `+` markers always win.
- Syllable text uses hyphenation data for part of the dictionary; other words use a spelling heuristic. The preview shows every chunk, and unreliable splits keep their `+` markers.
- Grid Steps counts grid steps from the source note onset, so an off-grid source note keeps its offset.
- Grid snap uses quarter-note divisions. Overlapping source notes are preserved as they are.
- Speaker tags cover GUMI, Teto and Both, including combined forms.
- Untagged lines are included in every speaker filter.
- A marker must follow a word on the same line.
- Full-width and other non-ASCII punctuation is not stripped unless covered by the apostrophe, dash and quote normalization.
- Settings do not persist between runs.

## Development

The script is one Lua file for the Synthesizer V Studio loader. It uses no `require`, network calls or external processes. The optional `Synthloid_English.dict` file is read from the scripts folder, with fallbacks to Documents, Utilities and APPDATA. Debug logging is off by default; set `DEBUG_LOG` to `true` to write `Synthloid.log` in the scripts folder.

`TESTING.md` covers the automated harness and the in-host checklist.

## License

MIT. See `LICENSE`.
