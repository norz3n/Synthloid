# Testing

## Status

- Current automated suite: **89 assertions passed, 0 failed** under Lua 5.4.6.
- The suite covers auto-expand, merge, one-to-one mapping, duration modes, grid steps, minimum length, grid snapping, vowel estimation, dictionary plus phoneme syllabification, syllable text, saved settings, parser rules, tag stripping, markers, attributes, phonemes, timing, undo count, selection, cancellation and error paths.
- In-host status: the script is confirmed to load and run in Synthesizer V Sharp 1.0.3 (a repack of Synthesizer V Studio 1.11.2). The host returns `showCustomDialog` status as boolean `true`, which the script handles. The new auto-expand apply path still needs a manual in-host run.

The automated harness loads the real `Synthloid_AutoSyllableSplit.lua`, stubs the Synthesizer V Lua API and drives `main()` with queued dialog answers. The stub simulates the Studio 1 API surface and omits Studio 2-only methods such as `Note:getPitchAutoMode`, `Note:getMusicalType`, `Note:getLanguageOverride` and `Note:getDetune`. The harness is a temporary development artifact and is not shipped.

## Automated test matrix

| ID | Input | Selected source notes | Expected | Result |
| --- | --- | --- | --- | --- |
| T1 | `love sky I'm through` | 4 | 4 notes, one-to-one; apostrophe preserved | PASS |
| T2 | `beautiful + +` | 1, 300 blicks | 3 notes, 100 blicks each | PASS |
| T3 | `That payline + payline + let it roll` | 6 | 8 notes, exact lyric order | PASS |
| T4 | `don't stop believing + +` | 3 | 5 notes | PASS |
| T5 | `twenty-one` | 2 | 2 notes: `twenty`, `one` | PASS |
| T5b | `twenty-one` | 1 | Auto-expand to 2 notes | PASS |
| T6 | `[Verse] One two` / `[Chorus] three` | 1 | 3 notes; tags stripped, all lines processed | PASS |
| T7 | `beautiful + +` | 2 | Auto-expand to 3 notes, allocated 2/1 | PASS |
| T8 | `beautiful + +` | 1, 2 blicks | Too-short error; project unchanged | PASS |
| T9 | `I'm feeling lucky` | 3 | `I'm` preserved | PASS |
| T10 | `beautiful + +` | 1, pitch 72, attributes | Pitch and attributes preserved; `alt`/`dur` excluded from `+` notes | PASS |
| T11 | Undo/redo after a split | 1 | Undo restores original; redo restores generated | PASS |
| T12 | `[Chorus]` + CRLF + punctuation | 4 | `Hello`, `world`, `I'm`, `here` | PASS |
| T13 | `beautiful -` | 1 | 2 notes: `beautiful`, `-` | PASS |
| T14 | `+ beautiful` | 1 | Syntax error; project unchanged | PASS |
| T15 | `- beautiful` | 1 | Syntax error; project unchanged | PASS |
| T16 | Clipboard prefill | 1 | Lyrics field default equals clipboard | PASS |
| T17 | Notes from two NoteGroups | 1 + 1 | Mixed-group error; project unchanged | PASS |
| T18 | Empty selection | 0 | Clear error; project unchanged | PASS |
| T18b | No active Piano Roll group | - | Clear error | PASS |
| T19 | No open project | - | Clear error | PASS |
| T20 | 10-blick note, 3 segments | 1 | Durations `3, 3, 4`; remainder on final segment | PASS |
| T21 | `beautiful + +` | 1 | All 3 generated notes selected afterwards | PASS |
| T22 | Cancel at preview | 1 | Project unchanged; no undo record created | PASS |
| T23 | `That payline + payline + let it roll` | 1 | Auto-expand to 8 notes, same pitch, exact range | PASS |
| T24 | `a b c d e` | 2 (100 and 300 blicks) | Counts 2/3, durations 50/50 and 100/100/100 | PASS |
| T25 | `only` | 2, Refuse | Fewer-lyrics error; project unchanged | PASS |
| T26 | `beautiful + +` | 2, word spans both | 3 notes; marker notes carry no stale phonemes | PASS |
| T27 | `That now` | 1 with old lyric `la` and phonemes | 2 notes; stale phonemes cleared; sanitized attributes copied | PASS |
| T28 | `a b c d` | 1 | One undo record; 4 generated notes selected | PASS |
| T29 | `a b c` | 1, 400 blicks, First Longer | `200, 100, 100` | PASS |
| T30 | `a b c` | 1, 400 blicks, Last Longer | `100, 100, 200` | PASS |
| T31 | `a b c` | 1, 400 blicks, Stress 2-1 | `160, 80, 160` | PASS |
| T32 | `a b c` | 1, 400 blicks, Custom `1, 2, 1` | `100, 200, 100` | PASS |
| T33 | `a b c` | 1, Custom `0` | Invalid weights error; project unchanged | PASS |
| T34 | `a b c` | 1, 1500 blicks, Last Longer, min 1/8 | `500, 500, 500` | PASS |
| T35 | `a b c` | 1, 1200 blicks, grid 1/8 | `500, 500, 200` | PASS |
| T36 | `a b c` | 1, 1000 blicks, grid 1/8 | Grid conflict error; project unchanged | PASS |
| T37 | `beautiful payline love` | 1, auto syllables | 6 notes: `beautiful, +, +, payline, +, love` | PASS |
| T38 | `beautiful + + love` | 1, auto syllables | 4 notes; explicit markers unchanged | PASS |
| T39 | Combined tags and comment line | 1 | `One`, `two`, `three`, `four`; tags stripped, comment ignored | PASS |
| T40 | `hello` | 2, Merge extra notes | 1 note spans 0..500, pitch of first source | PASS |
| T41 | `a b c` | 1, 10 blicks | `3, 3, 4` | PASS |
| T42 | `beautiful + +` | 5, Merge extra notes | 3 merged notes with group spans 200/200/100 | PASS |
| T43 | `beautiful payline love` | 1, Dictionary + phoneme rules | 6 notes; dictionary and phoneme counts agree | PASS |
| T44 | `business` | 1, Dictionary + phoneme rules | 2 notes; dictionary wins and the preview reports phoneme 3 | PASS |
| T45 | `florping` | 1, Dictionary + phoneme rules | 2 notes from phoneme rules; preview reports the source | PASS |
| T46 | `amazing story` | 1, Dictionary + phoneme rules | 5 notes from common dictionary words | PASS |
| T47 | `a b c` | 1, 1500 blicks, Grid Steps, grid 1/8 | `500, 500, 500` | PASS |
| T48 | `a b c` | 1, 1600 blicks, Grid Steps, grid 1/8 | `500, 500, 600`; source end preserved | PASS |
| T49 | `a b c` | 1, 1000 blicks, Grid Steps, grid 1/8 | Grid-step error; project unchanged | PASS |
| T50 | `a b c` | 1, Grid Steps, grid None | Grid-required error; project unchanged | PASS |
| T51 | `beautiful + +` | 1, Syllable text | `beau`, `ti`, `ful` | PASS |
| T52 | `beautiful + +` | 1, Syllable text | Preview shows `beau | ti | ful` | PASS |
| T53 | `amazing + +` | 1, Syllable text | `a`, `maz`, `ing` after count adjustment | PASS |
| T54 | `beautiful payline love` | 1, Dictionary + phoneme rules + Syllable text | `beau`, `ti`, `ful`, `pay`, `line`, `love` | PASS |
| T55 | `beautiful -` | 1, Syllable text | Continuation marker stays `-` | PASS |
| T56 | `hmm +` | 1, Syllable text | Unreliable split keeps `+`; preview reports it | PASS |
| T57 | Successful apply with non-default dialog values | 1 | All eight values are written to the settings file | PASS |
| T58 | Second run after T57 | 1 | Dialog defaults match the saved values | PASS |

## Cases from the specification

| Spec test | Coverage |
| --- | --- |
| Test 1: `love sky I'm through` | T1 |
| Test 2: `beautiful + +` | T2 |
| Test 3: `That payline + payline + let it roll` | T3, T23 |
| Test 4: `don't stop believing + +` | T4 |
| Test 5: `twenty-one` | T5, T5b |
| Test 6: tag stripping | T6, T39 |
| Test 7: word/note count mismatch | Replaced by auto-expand and merge: T7, T23, T24, T25, T40 |
| Test 8: insufficient source duration | T8 |
| Test 9: apostrophe preservation | T1, T9 |
| Test 10: pitch and attributes | T10, T27 |

Additional automated coverage: exact time-range preservation, proportional allocation, duration modes, minimum-length redistribution, grid snapping, auto syllable estimation, marker crossing between source notes, stale-phoneme removal, merge grouping, one undo record per apply, mixed groups, empty selection, missing group, missing project, clipboard prefill, cancel safety and generated selection.

## Manual runtime checklist

Run these in the host after the automated suite.

- [x] Script appears in **Scripts** after **Rescan**.
- [x] Script reaches validation and reports selection problems instead of failing silently.
- [ ] One selected note with `That payline + payline + let it roll` produces 8 notes.
- [ ] Two selected notes with `a b c d e` produce 5 notes with counts 2/3.
- [ ] Cancel at the settings dialog changes nothing.
- [ ] Cancel at the preview changes nothing.
- [ ] Equal Split produces the expected durations.
- [ ] First Longer, Last Longer and Stress produce visibly different durations.
- [ ] Custom Weights with `1, 2, 1` produces the expected pattern.
- [ ] Invalid custom weights are rejected.
- [ ] Minimum length redistributes shorter segments.
- [ ] Grid Steps produces whole grid steps and preserves the source end.
- [ ] Grid Steps rejects a source note with too few grid steps.
- [ ] Grid Steps asks for a grid when Grid step / snap is None.
- [ ] Grid snap moves interior boundaries to the chosen grid in other modes.
- [ ] An impossible grid snap is rejected with a clear message.
- [ ] Vowel estimate adds `+` markers and lists the estimated words in the preview.
- [ ] Dictionary + phoneme rules uses the dictionary for known words and reports agreement or disagreement.
- [ ] Dictionary + phoneme rules falls back to phoneme rules for an unknown word.
- [ ] Explicit `+` markers are not modified by any syllable source.
- [ ] Syllable text turns `beautiful + +` into `beau`, `ti`, `ful`.
- [ ] Syllable text shows the chunks in the preview.
- [ ] Syllable text keeps `-` continuation markers.
- [ ] An unreliable text split keeps `+` markers and is reported in the preview.
- [ ] A successful apply saves the dialog values.
- [ ] The next run opens with the saved values.
- [ ] Deleting `Synthloid_Settings.txt` restores the built-in defaults.
- [ ] Fewer lyrics with Refuse changes nothing.
- [ ] Fewer lyrics with Merge produces merged notes.
- [ ] Clipboard lyrics prefill the text area.
- [ ] Manual lyrics work when the clipboard is empty.
- [ ] Bracket tags such as `[Verse]`, `[Chorus]` and `[Bridge]` are stripped, and all lines are processed.
- [ ] `# comment` lines are ignored.
- [ ] `I'm` is preserved.
- [ ] A note with a non-default pitch keeps its pitch and applicable attributes.
- [ ] A source note too short for the requested split shows an error and changes nothing.
- [ ] Generated notes are selected after the operation.
- [ ] No gaps or overlaps appear at split boundaries.
- [ ] Undo restores the exact original note structure.
- [ ] Redo restores the generated structure.
- [ ] Closing and reopening the project does not break the script.
- [ ] A keyboard shortcut assigned in Settings runs the script.

## Known limitations

- At least one source note must be selected. The script does not invent a melody or a timeline position from an empty selection.
- Merge mode fills gaps inside merged groups and uses the first note's pitch. It is opt-in and destructive.
- The syllable dictionary covers about 3,000 common words. Unknown words use phoneme rules, which can still be wrong. Explicit `+` markers always win.
- Syllable text uses dictionary hyphenation where available and spelling rules elsewhere. The preview shows every chunk, and unreliable splits keep `+` markers.
- Grid Steps counts grid steps from the source note onset. Off-grid notes keep their offset.
- Grid snapping uses note-value divisions of a quarter note. Overlapping source notes are preserved as-is.
- Saved settings are global for the user, not per project. Delete `Synthloid_Settings.txt` to reset them.
- All bracket tags are stripped. There is no tag-based filtering; the script uses the selected notes in the current NoteGroup.
- A `+` or `-` marker must follow a word on the same line.
- Full-width and other non-ASCII punctuation is not stripped unless covered by the apostrophe, dash and quote normalization.
- Settings persistence between runs is not implemented.
