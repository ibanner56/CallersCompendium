<!-- release-managed-by: tools/release/compile_changelog_fragments.py -->
# Changelog

All notable changes to Caller's Compendium (the app) are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

Version headings use the semantic `major.minor.patch` version. New releases use
the exact `app/pubspec.yaml` version and select their channel from the tag:
`vX.Y.Z-beta` for beta or `vX.Y.Z` for stable. Store build codes are derived
from that tag, so new entries need no visible or manually maintained suffix.

### Platforms & install

- **Android** — a signed universal `.apk` for direct install (sideload); you may
  need to allow "install unknown apps" for your browser or file manager. The app
  is also in a **Google Play closed test**, which installs and updates through the
  Play Store — ask about joining if you'd prefer that. The Play build and the
  `.apk` are signed with **different keys**, so you can't upgrade between them in
  place; pick one and stick with it (back up before switching).
- **iOS** — delivered through **TestFlight** (public open-beta link, see the
  installation guide); by design there is no `.ipa` on this Releases page.
- **macOS** (universal) — **signed with an Apple Developer ID and notarized**, you
  may see a confirmation on first launch.
- **Linux** (x64) — desktop artifacts are **unsigned**, but Linux generally has no
  signing prompt:
  - The **`.tar.gz`** is the no-setup path — extract and run. The `.AppImage`
    needs a `fusermount`/`fusermount3` binary (package `fuse3` on
    Debian/Ubuntu/Fedora), which some recent distros don't preinstall — without
    it you will see "No suitable fusermount binary found on the $PATH". Install
    it, or launch with `./CallersCompendium-*.AppImage --appimage-extract-and-run`.
- **Windows** (x64) — release artifacts are signed via Azure Trusted Signing but
  may show a **SmartScreen** warning; choose **More info → Run anyway** on the
  blue **Windows protected your PC** prompt.

## [Unreleased]

## [1.0.1] - 2026-12-27

### Added

- **Settings > Program > Repeated dances** chooses what the program builder does when you add a dance the program already has: ask first, add it and mark each slot that holds it ("Also in slot 7"), or just add it. New installations ask first. If you already use the app, it keeps just adding until you change this.

### Changed

- On a phone, the in-app guide now leaves out keyboard shortcuts and other instructions for using a keyboard, and Find no longer turns them up. Tablets and computers still show them.
- The guide's front page no longer ends with a note for people who write the guides.
- In the program builder and in program templates, **Add note or break** is now **Add note**. **Insert break**, beside it, still adds a break in one tap.
- The help at the top of **Add figures from text** now says what happens to a line the app can't recognize: it is kept as you typed it.

### Fixed

- Adding a move wording template to a dialect and saving it unchanged no longer alters how the move reads. Before, some moves lost words (a petronella lost its "balance &", long lines their "forward & back"), and some English country dance moves read oddly when they described another figure ("mad robining" in place of "with a mad robin"). Dialects you saved this way in version 1.0.0 read correctly again, and a template you never changed isn't kept the next time you save the dialect.
- Adding a figure the app can't recognize, with no beat count, now changes the total and the beat warning at once, whether you use **Add figures from text** or have **Free-text entry** on. Before, they left out its 8 beats until your next change. If you saved with the line still in the box, the figure was stored with no beats, and that is fixed too: such a dance, or an unsaved draft like it, now opens with those beats counted.
- Pasting text that isn't JSON into **Import** no longer says "This isn't a JSON file" when you didn't choose a file.
- Device Sync: deleting a walkthrough snippet, resetting a formation's color or clearing a filter in a saved search on one device now does the same on your others. Before, the others kept it, and you were asked to choose which version to keep, even when only one had changed. Update all your devices: one still on 1.0.0 can bring the old entry back.

## [1.0.0] - 2026-12-21

### Added

- Experimental: with Check choreography on, the dance editor shows the same choreography check under a contra dance's figure list, for the dance as it would be saved, and checks again when you change the figures, formation or progression.
- Experimental: Check choreography, turned on in Settings ▸ Experimental ▸ Dance validation. A strip at the bottom of a contra dance's details card, marked with an info icon, shows whether its figures can be danced in order from where the dancers stand and whether the set progresses: Verified, Verified with the progression assumed when the dance doesn't mark it but works with it on the last figure, Doesn't progress, A figure didn't fit, or Can't check yet (including when the dance doesn't mark its progression, because the check won't guess one anywhere else). A progression you mark on a figure inside a meanwhile or modifier counts. The strip is tinted to match: the theme's "done" color (usually green), its error color, or a neutral color. Select the strip to see which figure it found and why. It stores nothing, and what it reports is what it found, not a verdict on the dance.
- On a wide window, a dance's page can show its figures in one column and the rest of the dance beside them, and the dance editor its title and figures beside the credits, formation and music and the notes. Turn it on in Settings ▸ Appearance ▸ Dance details beside the figures; it is off unless you do. The setting syncs to your other devices with Device Sync; a window too narrow to split stays as it is.
- You can choose how a figure's count is written, separately for each dance form, in Settings ▸ Collection ▸ Figure counts: 8 beats, 8 or (8) for contra and square dances, and 4 bars, 8 beats or the bars it spans (5–8) for English dances. Square dances now show (8) unless you choose otherwise. Screen readers, exports and printouts still give the count in words.
- A zig zag can now travel more than one place and say who the dancers end up facing, such as "zig left zag right zig left with partner to third neighbors". Imports from The Caller's Box, ContraDB and Caller's Companion read both, so weaves like the ones in Ahead of the Curve and Valerie's Trip to Portland come in whole instead of leaving the extra places in a note.
- Advanced search can narrow a figure by its yes/no settings, such as a roll away with or without a half sashay, or a box circulate with a balance. A figure that leaves the setting out is found the way its line reads it: a roll away that doesn't say is found by "Yes" for half sashay.
- A roll away can say where the rolled dancer goes (across, along or diagonally across) and whether the guiding dancer stays put. The figure line shows it: "larks roll away partner diagonally across, larks stay put". Searching "roll away along" finds a roll away along the set.
- Importing from The Caller's Box reads "(W roll R, M stay put)" and its siblings: the roll away has no half sashay, and the dancer who stays put is the one guiding the roll.
- A star promenade can say who is in the center and which hand they hold, and shows it as "neighbor star promenade ½, robins by the right in the center".
- A forward and back can now be in any formation: pick "custom" as its formation and type the formation, or the dancers who go, in your own words ("lines of eight", "ones"). Typing a line such as "ones forward and back" fills it in for you.
- A balance can say the shape it is danced in: a ring, star, diamond, facing star, cloverleaf, or long lines in a contra dance, and a ring, line of four, square, diamond, or Becket formation in an English dance, or your own words. When everyone balances, you choose the shape instead of a hand, except in a star.
- Caller's Box lines such as "Balance diamond", "Balance star (RH)" and "Balance wave of six" now import as balances in that shape instead of custom text.
- Moving a dance to English terms keeps a balance's shape, and leaves a balance in a shape English dances do not use as it was.
- English country dances can now hold mirror figures. "Mirror gypsy" and "partners mirror shoulder round" are a shoulder round by opposite shoulders, shown as "mirror shoulder round". "Partners shoulder round, men by the right, women by the left" is one too, with which role takes which shoulder kept as the figure's note. A turn single can turn toward or away from your partner ("turn single away from partner"), chosen in the figure editor beside right, left and cloverleaf. Typing or importing these lines reads them; lines imported before as custom figures are read by Re-check unrecognized figures.
- Mirror figures: an allemande, dosido, pass through, shoulder round, mad robin or pull by can be a mirror, where two pairs do it by opposite hands or shoulders. You can also say which pair splits the other, as in "neighbor mirror allemande 1½, ones split twos". Dances from The Caller's Box that write these figures now import them as figures instead of plain text. A dialect's move wording can place who splits whom with the new optional {center} slot.
- Contra corners can be half a contra corners. Pick “half” for its fraction and it reads “ones contra corners halfway”, 8 beats; typing or pasting that line gives the same figure back. A Caller's Box dance that writes “Ones turn contra corners 1/2” now imports it as that figure instead of keeping the line as text, and Advanced search can find half contra corners.
- An English country dance set can now go to one side only. "Set left" and "set left and right" are now different figures: the figure editor has a switch for it, labelled "and right" when the set goes left and "and left" when it goes right. Typing or importing "set left", "set to the left" or "set left only" reads as one side; "set left and right" or "set L & R" reads as both. Sets already in your library keep their meaning: they go to both sides. So if you import again a file you imported before, a "set left" in it now reads as one side, and the import review shows that figure as changed from the dance you have.
- In an English dance, a figure can end in the place of any dancers you name ("to first corners' place"), in a line of four facing up or down, a square, a diamond or Becket formation, or, for anywhere else, a place you describe in your own words.
- The English line reader reads these destinations, and keeps a place it can't name as your words instead of leaving the line unread.
- In an English dance, every figure that travels can say how the dancers end facing: up, down, in, out, toward the dancers you name ("and face first corners"), or in your own words. A new "face" figure holds a facing on its own, as in "all face up".
- The English line reader reads "and face partner", "end facing up" and "turn to face partner". A turn single saved with the note "end facing partners" or "end facing neighbors" is given that end facing instead, once, when the app opens.
- In an English country dance, you can mark a Mad Robin as double, with both couples moving. A plain Mad Robin is the English standard, with one couple moving round the other. Typing or importing "double Mad Robin" sets it.
- An English country dance's double figure eight can now say which couple crosses and which casts to start, such as "1s & 2s double figure eight, 1s cross and 2s cast to start". The two fields appear once you mark the figure eight as double, and turning double off clears them. Typing or importing that line reads it back when it names the couples, such as 1s and 2s, and so does a line that says the cross and cast first, such as "1s cast and 2s cross up, double figure 8"; a "to start" line that names them other than by couple number, such as "larks cast" or "1st corners cross", is kept as you typed it.
- In an English dance, a figure can name the head couples, and the head or side dancers by role ("head larks cross", in your own role words). Typed and imported lines such as "Heads forward and back", "Head man cross", "Head man and lady set", "Leads cross" and "Head leads cross" are read as figures instead of kept as text, whatever role words you use, and moving a contra dance to English terms now keeps a forward and back by the head couples. An older version of the app shows these figures in the same words.
- English Country Dance has a hey for five, beside the heys for three, four and six. A typed or imported line such as "hey for five", "reel of 5" or "reel-for-5" is read as one, and "reel for" now names the other heys too ("reel for four"). An older version of the app shows a synced hey for five as "ecd_hey_for_five" and keeps it unchanged.
- English Country Dance has a spiral: the set winds in towards the centre of a ring, or out of it. You can record its direction and how far round it goes, and a typed or imported line such as "1s spiral in clockwise once and a half" is read as one. An older version of the app shows a synced spiral as "ecd_spiral" and keeps it unchanged.
- In an English dance, a group of figures (a sequence, a meanwhile or a modifier) can say where the whole group ends, shown after its line: "ones cast down while twos lead up, ending improper". The English line reader gives the group an ending that is everyone's, such as "ending improper" or "into a line of four".
- A line you type in a contra dance that contra's figures can't read is now tried as English figures, and the other way round: `siding` in a contra dance gives the English siding, labelled "siding · English (ECD)", and `star through` in an English dance gives the contra figure. It is taken only when the whole line reads that way and the dance's own type has no figure like any of them; otherwise the line stays an unrecognized figure, as before. Add figures from text, Re-check unrecognized figures, and the spreadsheet, text, Markdown, Dance Organiser, Caller's Box, ContraDB and Caller's Companion imports read lines the same way. Square dances read lines this way too since squares joined borrowing.
- Four more dancer groups: opposite neighbors and trail buddies, for four-facing-four and three-facing-three dances, plus fifth neighbors and fives. Imports from The Caller's Box now read "opposite neighbor" (O, ON), N5 and fives instead of keeping the line as written. A Caller's Box or Dance Organiser "trail buddy" (TB) is the trail buddy in a four-facing-four or three-facing-three dance and the shadow in any other formation the dance states; with no formation stated the line is kept as written. Typing "trail buddy" into a figure always means the trail buddy. The figure editor offers opposite neighbors and trail buddies only in a four-facing-four or three-facing-three dance, or when the figure already uses one. Re-check upgrades a Caller's Box dance's trail buddy lines by the formation the dance records now, so in a dance whose source stated no formation (recorded as duple improper) they become the shadows.
- A walk down or up the hall can end by turning to face someone, such as your neighbor or partner. Pick "face" as how the walk ends, then who you face.
- Caller's Box dances that follow a walk up or down the hall with a line such as "Face neighbor" or "Face center of line of four" now import that line as how the walk ends, instead of a separate custom figure, and "Bend the line; face up" imports as bending the line with "face up" as a note.
- A zig zag can now be half a place: a veer, one slide with no zag, shown as "veer left with partner". Choose ½ for the zig zag's places in the dance editor, or type "veer left with partner". Caller's Box dances with lines like "Veer left with partner" now import them as a figure instead of as text.
- Contra dances have a grand chain figure: more than two couples in a ring, where one role stars in the middle and is courtesy turned by someone new, two places round by default. Dances you import from The Caller's Box now read lines such as "Robins grand chain to Partner" as this figure instead of leaving them as text, and "Re-check unrecognized figures" recognizes most of them in dances you imported earlier. Words after a comma that say how the ring forms or whom you end with, such as "form ring of 8" or "with New Partner", are kept as the figure's note; any other words after a comma still keep the line as text. If you made a figure of your own called "grand chain", its page now offers to rename it or to switch your dances to the app's figure.
- English country dances have their own turn as a couple, California twirl and courtesy turn, each with who dances it, where it ends and which way the dancers end up facing. A courtesy turn can also say its rotation. Typing or importing "turn as a couple", "couples wheel", "wheel around", "California twirl", "Cal twirl" or "partners courtesy turn" reads them, and lines imported before as custom figures are read by Re-check unrecognized figures. A contra figure of one of these names in an English dance becomes the English one when the English one can hold everything it says. A line like "right and left through, courtesy turn" stays as you wrote it, since the right and left through already includes the courtesy turn.
- English country dances now read three more figures from typed and imported lines. A loop, such as "1s loop right", is a turn single to that side. A draw, such as "1s draw 2s", is a draw poussette; this filing is for now and may change. A hole-in-the-wall, with or without "cross", is shown as a "Hole-in-the-wall trade": the pair pass across and turn alone. Lines saved earlier as custom figures are read by Re-check unrecognized figures, and lines the app cannot read in full stay as you wrote them.
- An English dance has a Tempo field, in beats per minute: a whole number from 30 to 300, beside its key. The dance's details, its Perform card, printed and shared cards and the set list show it after the meter and key, such as "Meter: 3/2 · Key: G minor · Tempo: 112 BPM". It does not set the Perform metronome.
- The Filters panel has a Tempo filter: type the slowest and the fastest tempo you want, or only one of them for "at least" or "at most". It appears once a dance has a tempo, and you can hide it under Settings ▸ Collection ▸ Collection filters.
- Dance Organiser's Tempo column, and a Caller's Companion custom column named Tempo, fill an English dance's tempo when they hold a whole number from 30 to 300. Anything else goes where it went before: Dance Organiser's into the calling notes, Caller's Companion's into a custom field.
- The dances spreadsheet export has a Tempo column, and the spreadsheet import reads one back. A value it cannot use as a tempo is kept in the calling notes.
- An English dance has a Counted in field beside its meter: how many beats a bar is counted in, from 1 to 12, for a dance whose source counts it other than its meter says, such as a 4/4 dance counted in 2. Its figures, phrases and bar ranges are then counted in bars of that many beats (it has no effect where the phrases differ in beats per bar, which count phrase by phrase), and changing it rescales the figures and phrases as a Meter edit does, with the same Undo. The dance's details, its Perform card, printed and shared cards and the set list show it after the meter where the two differ, such as "Meter: 4/4 · Counted in 2".
- The dances spreadsheet export has a Beats per bar column, and the spreadsheet import reads one back on an English dance, counting that row's bars and phrases by it. A value it cannot use is kept in the calling notes.
- In an English dance, typing or importing The Caller's Box's numbered dancers reads them: N0 to N4, P0 to P5, S1, S-1 and S2, such as "partners courtesy turn, face N2", "N2 neighbor California twirl" or "P2 partner courtesy turn". Each code names the dancers it names in a contra dance (N2 the second neighbors, S2 the second shadows) and, where it names dancers, reads back in English words ("face second neighbor"). N5 and the codes beyond the ones above stay as you wrote them. In a contra dance, a line such as "ones set to N2" that the contra reader does not read is now taken from English country dance, and "ones cross to N2's place" now names the second neighbors' place instead of the words "n2's place". Lines imported before as custom figures are read by Re-check unrecognized figures.
- A circle or a star can say who does it. The figure editor shows "who" under More options, set to everyone, and a figure that names someone else reads "role1s star left 4 places".
- A cast can go 0 places: a loop, which turns out and comes back to the same place. It shows as "larks cast left", without "back", and the figure editor's places field for a cast takes 0.
- A hey for three can say whether it goes along or across the set, as a hey can. It shows only when it is not across: "hey for three along - start with first role1 passing second role2 by right shoulders".
- Settings has a search bar that finds a setting by name anywhere in Settings and takes you to it: its section opens, so does any closed group it sits in, and the setting scrolls into view.
- Ctrl-F (Cmd-F on a Mac) now puts the cursor in the search box of the tab you are on: the Collection's dance search, the Glossary's move search, or Settings' search. In Programs it still opens Quick search. In Settings opened from Row display… in the Collection's ⋮ menu, or from a dance's calling history, it goes to that page's own search bar, and in the User Guide opened from that page's About, it opens Find.
- In an English dance, a figure can name either dancer of the fifth couple ("fifth lark", "fifth robin", in your own role words), as it already could the first four couples' dancers. Typed and imported lines such as "M5 set to W5" and "fifth role1 fall back" are read as figures instead of kept as text.
- In English country dances, a forward and back can be on the right or left diagonal: choose it in the figure editor, or type "forward and back on the right diagonal". "Advance and retire" now reads as a forward and back too. A diagonal that names no side ("on the diagonal") stays as the text you typed.
- In English country dances, siding, back to back, hand turns and arm turns can now be mirrored too: "mirror siding", "mirror back to back", "neighbors mirror turn" (a hand turn) and "mirror arm". Choose mirror in the figure editor beside right and left. A line naming each role's shoulder after a siding or back to back ("partners siding, men by the right, women by the left") is a mirror, with which role takes which shoulder kept as the figure's note.
- On a computer, you can move the main sections from the left rail to a bar across the top of the window with Horizontal navigation bar in Settings ▸ Appearance, and choose how large it draws them with Navigation bar size. The rail stays the default. Both settings sync to your other devices with Device Sync, so every computer you use has the same choice; a phone or tablet keeps its own navigation.
- A petronella can say who dances it, whether it is a two-person petronella, how many places it travels and which way. All four are under More options. A plain petronella reads as before; otherwise the line shows only what differs, such as “ones two-person petronella 2 places to the left”, and typing or pasting that line gives the same figure back. Caller's Box dances that write a reverse petronella, a two-person petronella (“Partner two-person petronella turn”), a petronella by some of the dancers (“Women petronella turn”) or one of 2 or more places now import as petronellas instead of keeping the line as text, and Caller's Companion's “Balance, petronella to the left” imports as one petronella to the left.
- Square dances can use grand square, the CALLERLAB Mainstream call, as one leg of 16 beats (a half is 8) with a reverse option for retracing it, also 16. A grand square and its reverse are CALLERLAB's 32 counts. An older version of the app shows a synced grand square as "sq_grand_square".
- Square dances can use sweep a quarter, the CALLERLAB Mainstream call. It counts 2 beats when the heads, the sides, the center four or the outside four sweep, and 4 otherwise. An older version of the app shows a synced sweep a quarter as "sq_sweep_a_quarter".
- You can find words in the User Guide: choose Find at the top of a guide, or press Ctrl-F (Cmd-F on a Mac). This guide lists each section of the open guide that contains your words, with an extract and a count; All guides searches the headings of every guide, glossary terms included. Find ignores capitals and accents and works offline. Ctrl-K still opens Quick search.
- Settings ▸ Collection ▸ Collection card fields shows a made-up example row, labelled "Example only · not in your collection", that changes as you turn each detail off or on, so you can see what a switch does before you go back to your dances. It is never saved and can't be opened or selected.
- You can open those settings from the Collection: choose "Row display…" from the ⋮ menu. Going back returns you to your search and the dance you had selected; on a phone, that takes Back twice.
- With Auto-save program changes on, the program editor says when auto-save is paused and why: a blank title, or a pay amount it can't read. The Title field now checks itself as you type, as Pay does, and leaving still asks about a change that hasn't been saved.
- Bold and underline marks (`*bold*`, `_underline_`) in a figure's note or your own figure text now show as bold and underline on the dance page, as they do in Perform. Exports keep the marks as you typed them, and so does copying a selection on a computer.
- In the import review, Review selected shows only the dances Import would bring in, and a note says how many you already brought in with Import and edit, which stay if you leave.
- When you export programs as a spreadsheet, the dialog now tells you what the file holds: how many programs, how many are archived and that notes are included. While Show pay is on, it also says how many have pay recorded, without showing any amounts.
- You can untick Include pay in this file to leave pay out of one programs spreadsheet without turning off Show pay.
- While a filter is on, the Collection and the dance picker name each one as a chip under the search tools, such as "Tag: Workshop". Tap a chip to remove just that filter and keep the rest of your search. Filters that don't fit on the line are counted in "+N more", and By phrase or Advanced, while in use, each show as one chip that opens its panel.

### Changed

- A figure's count now sits just before its words in the dance view, the figure editor and Perform mode, so it stays beside them however wide your window is.
- A roll away is now a roll away with a half sashay unless it says the guiding dancer stays put, and its line says "with a half sashay". Roll aways you already have read this way too. ContraDB imports are always read as half sashays, because ContraDB rarely sets that detail.
- Star promenades imported from ContraDB keep their structure, with the dancers ContraDB names in the center, instead of arriving as custom text. Figures imported as custom text before are left as they are; Re-check unrecognized figures can upgrade some of them.
- A hand typed after "star promenade" ("neighbor star promenade right ½") is kept as the center's hand instead of being dropped.
- A star promenade typed or imported without saying whom the dancers pick up ("star promenade ½") leaves that unstated instead of assuming the larks (or gents, in your dialect).
- Caller's Box imports now read more forward and back lines as a forward and back rather than as free text: lines of other sizes, diagonal lines, a double square, two rings, and a role or couple going forward on its own ("Ones go forward and back", "Women go forward"). The shape is kept in the line's own words. Dances you have already imported read them the same way when you re-check unrecognized figures in Settings, or import them again; until then they are unchanged.
- Typed lines such as "Lines of 4 forward and back" or "lines at sides forward and back" are read as that listed formation, where they stayed free text.
- A forward and back in a custom formation is now read on a side of a "||" line, and of a "while" line you type or import from ContraDB ("Ones forward and back while twos balance"), as it is on a line of its own, where that side stayed free text. Dances you have already imported read such a side the same way when you re-check unrecognized figures in Settings, though a line such as "Ones forward and back while larks roll away neighbors" that was saved as two figures danced at once stays so there; re-import the dance or retype the line to read the roll away as changing the forward and back.
- The dance editor's warning about empty fields no longer says the figures are ones you added, since a figure already in the dance whose formation you set to custom is held back the same way until you type its words.
- Balance the ring is now a balance in a ring. Your dances, dialect names and settings for it are unchanged.
- Caller's Box lines, and Caller's Companion comma lines, such as "Partner balance diamond" now import as a partner balance with "diamond" as its note instead of custom text, and typing one, or re-checking an imported one, reads the same way.
- Caller's Box lines such as "Balance the star", "Balance the star while neighbors swing" and "[Ones+W2] balance ring of three" now import as balances in that shape instead of custom text, and a typed "balance ring of three" is a balance in a ring of three rather than a balance with a note.
- A group in square brackets before a Caller's Box balance in an unusual shape, as in "[Groups of four] balance wave of six (PR,NL)", is now kept in the figure's note beside the hand codes.
- Ungrouping an English group, or removing its sides until one is left, now gives the group's destination to the figure that ends it, when that figure can say the same thing, instead of dropping it.
- Re-check unrecognized figures now upgrades star promenades kept as text in dances imported from ContraDB, The Caller's Box or a Caller's Companion file, reading each the way its source writes it: ContraDB's dancers go in the center, the others' are the dancers you pick up. In a ContraDB dance only a line that is a star promenade and nothing else is upgraded. Star promenades from other sources stay as text.
- A figure line that opens “Center people”, as The Caller's Box writes it, now reads as the centers, the same as “Centers”: “Center people turn contra corners 1/2” imports as half a contra corners for the centers instead of staying text. A line that pairs them with another dancer, such as “Center people and right-end partner swing”, still stays as text.
- Settings ▸ Defaults no longer offers a default for a figure 8's "double" or a Rory O'More's "two places". A plain "figure 8" is a single one and a plain Rory O'More slides one place, so a saved default turned every plain one you typed or picked into a double figure 8 or a two-place Rory O'More. A default you saved for either before is no longer applied; it is not shown, and the rest of that move's defaults still apply.
- An English figure in a contra dance, such as a siding, now opens and edits with its own choices instead of as an unknown move, and the repertoire names it instead of showing its ID. When contra has no figure like it, its row says it is English, as in "siding · English (ECD)", and a contra figure English has nothing like says it is contra in an English dance.
- A figure a contra dance borrows from English country dance, or an English dance from contra, now takes its name and wording from the active dialect of its own type, and its role terms from the dance's: if your English dialect renames a mad robin, a contra dance that uses one shows your English name, in your contra role terms. This holds wherever a dance is shown, its details, the dance editor's rows, Perform, programs, the matrix, calling cards, prints and exports, and in Perform even when a program picks the dance's dialect by name. The built-in dialects rename no figures, so nothing changes until a dialect of your own does. An English dialect's own words for a contra move, such as those copied with Duplicate from another type…, no longer name that figure in English dances: your contra dialect's words do. Likewise a contra dialect's words for an English move no longer name it in contra dances. Typing and the Move box still use the dance's own dialect.
- In a contra dance the figure picker now also offers an English figure contra has nothing like, after contra's own and named as English: typing "siding" offers "siding · English (ECD)". It does so when you type its name exactly, or when nothing of contra's, including your own figures, matches. An English dance offers contra's figures the same way, such as "give & take · Contra". Square calls are offered the same way since squares joined borrowing.
- The warning about figures of another type in a contra or English dance now counts only figures the dance's own type has one of its own for, and says so. A borrowed figure that is labelled with its type is no longer counted.
- Square dances can now use contra and English figures that squares have nothing like, and contra and English dances can use square calls that they have nothing like. In a square dance the figure box offers contra figures and then English ones after the square calls, such as "California twirl · Contra" or "siding · English (ECD)", but not a contra swing or circle, as squares have their own. In a contra or English dance it offers square calls after the other type's figures, such as "grand square · Square".
- Typing, importing or re-checking a line works the same way. In a square dance, a line that isn't just a square call's name is tried as contra figures and then English ones, so "California twirl" gives the contra figure, from every source. A line whose reading is a figure squares have their own of, such as "swing partner", stays as you typed it. In a square dance imported from Caller's Companion or a spreadsheet, such lines used to come in as contra figures; they now stay as written, as typing them already did; a spreadsheet's line keeps the counts its clauses give, and a Caller's Companion line the count it gave the contra figures. In a contra or English dance, a line neither its own type nor the other can read is tried as a square call's name, so "grand square" gives the square call.
- In a square dance, a contra or English figure that squares have nothing like now shows its type on its row, such as "mad robin · Contra", and you can change it with its own type's choices. The dance's warning counts only figures that squares have one of their own for, such as a contra swing, and says so, worded as it is for contra and English dances. Square calls in a contra or English dance are counted only when that type has a figure like them, and otherwise show "· Square" on their row.
- A contra or English figure in a square dance now reads in its own type's dialect, with your square dialect's role terms, and a square call in a contra or English dance in your square dialect. A name your square dialect gives a contra move is no longer used for a contra figure in a square dance.
- "Pass by", contra's other name for its pass through, is no longer offered in an English dance, nor read from a line typed or imported into one: an English dance has a pass through of its own. An English dance that already has a contra pass by keeps it, without the “· Contra” label, and its warning counts it among the figures English has its own of. Another name for a figure now counts as that figure wherever the app checks whether a dance's own type has a figure like it.
- Square's "pass by" is not offered in an English dance either, nor read from a line typed or imported into one: English's pass through stands for it.
- In a square dance, typing a line that is just a square call's name, such as "swing", "grand square" or "allemande left (8)", now gives that square call instead of an unrecognized figure. Your dialect's name for a call works too when you type it. **Re-check unrecognized figures** upgrades such lines in square dances you already have when they use the call's own name; it does not read dialect names. A line that says more than the call's name is tried as contra and then English figures.
- Importing a square dance reads its lines the same way, from every source: a line that is just a square call's name, such as "(16) Grand square", now comes in as that square call, whether the dance comes from Caller's Companion, a spreadsheet, a text file or Dance Organiser. In a square dance imported from Caller's Companion, a spreadsheet or a text file, a line such as "(8) Allemande left" now imports as the square call rather than as a contra figure; its other lines are tried as contra and then English figures.
- A contra figure in an English dance that has an English twin meaning the same, such as a circle, a star, an allemande or a do si do, now becomes that English figure on its own, keeping its beats and note: when you save, import or restore the dance from a backup, and when Device Sync brings it from another device. A contra figure with no count of its own keeps its usual length in the dance's bars (its Counted in, else its meter, else its phrases'), so a pass through, one bar, becomes 3 beats in a dance in 3/4; a step of a sequence with no count of its own still has none, as it shares the sequence's beats. A figure that says something its twin can't stays as it is, and a dance's Type is never changed. The editor's warning about figures of another type no longer counts such a figure. A dance shared with you that still holds such a contra figure is matched to the English dance you already have, and the import review no longer lists that figure as a difference.
- Device Sync no longer asks you to choose between two copies of a dance saved at the same moment when the only difference is a contra figure on one and the English twin it became on the other: it keeps the English one on its own. Another device still on an older version of the app may still ask.
- Changing a dance's Type from Contra to English (ECD) now gives each contra figure that has an English twin its count in the dance's bars, as if it had been picked there: a pass through picked while the dance was contra, 2 beats, becomes 3 beats in 3/4, and an English pass through of 3 beats when you save. A sequence's steps change too, and its length with them, and a meanwhile's or modifier's count with the figures in it. Contra figures with no English twin, figures the twin can't fully stand for and your own combinations keep their counts, and nothing changes in a dance counted in bars of two beats. A converted count stays as it is when you later change the figure's settings. One Undo takes back the Type and the counts together. The counts are converted only the first time you make the dance English while editing it: changing it back to Contra leaves them in English bars, and English again converts none, unless you Undo that first change. A dance already English when you opened it converts none of its counts this way while you edit it, even a figure picked while it is briefly Contra. The app remembers this only while you edit: a converted dance left as Contra and opened again, or restored from its draft, converts its counts again on its next change to English. Changing a Square dance to English changes no count.
- In an English dance, typing "California twirl", "turn as couples" or "courtesy turn" now gives the English figure rather than the contra one, and the figure picker offers the English one. In an English dance, a line with "arky" is no longer read and stays as you wrote it. An English dance that already holds the contra figure shows the editor's warning about figures from another dance type, as for other contra figures with an English counterpart, until the English figure replaces it; one whose values the English figure cannot hold keeps the warning.
- The "Meter, key and Barnes" shared dance field is now "Meter, key, tempo and Barnes".
- Re-importing an English dance from a source that makes it a contra dance now also removes its tempo, and the preview says so.
- A spreadsheet column headed Tempo is now read as the dance's tempo, even if you have a custom field named Tempo, and that custom field is exported as "Tempo (2)". To import an older spreadsheet's Tempo column into your custom field, choose the field for that column before importing.
- Re-importing an English dance from a source that makes it a contra dance now also removes the beats it is counted in, and the preview says so. A re-import takes the incoming phrase structure and count together, and only onto a dance that has the standard phrase structure and states no count; a dance that states one keeps its own phrases and count.
- The Caller's Box lines that name who stars or circles ("role1s star left 1", "role2s circle right 1", "N2 Men star left 1") keep their structure instead of arriving as custom text, with a neighbor number kept as the note. Figures imported as custom text before are left as they are; Re-check unrecognized figures can upgrade some of them.
- Typing a subject before a star or circle ("men star left") is read as who does it, and a displayed line reads back as itself, including a single-file circle and a gripped star.
- An English dance that borrows a circle or star with a stated "who" keeps it.
- A wording of a circle or star that places {who} previews the larks doing it in the dialect editor, and a wording saved before that has no {who} still names who.
- In a contra dance, a line with two things happening at once (written with || or while) now reads a side as an English country dance figure when only that side is one: "Men allemande left 1/2 || Women turn single right" is an allemande beside an English turn single. This applies when you type figures, and to imports from The Caller's Box and Dance Organiser; Re-check already did it.
- A bare "cast left" or "cast right" (no "back" and no count), typed or imported, now reads as a loop; "cast back left" still leaves the distance unstated.
- On a Collection row, the call count chip now reads just ×N beside its megaphone icon; the screen-reader label still says how many times the dance was called.
- Device Sync has its own section in Settings, between Defaults and Updates, instead of a group inside Experimental. Its settings are the same, and it is still an experimental feature that is off until you turn it on.
- In Settings ▸ Dialect, the New dialect and Duplicate buttons line up under the dance-type selector, and Open dance details in canonical terms now sits directly under Canonical figure text, the switch that turns it on.
- The Experimental settings pane no longer has an “Experimental” heading at its top. Its subtitle now reads “New features may appear here while they are still in development. These features are experimental and their results may be mixed.” The subtitle is translated into each language the app is available in.
- In the Glossary, the choice at the top for English dances now reads "ECD" where it read "English (ECD)". Elsewhere in the app, you still see the full name.
- The app language, date format and first day of week now sit at the top of Settings ▸ General, under Language and Formats. The separate Language & region section is gone from the Settings list; searching for a setting still takes you straight to it.
- Settings: Diagnostics now comes after Experimental in the list of sections, just above About. Search results in Settings follow the same order.
- In the Everforest Light theme, text is slightly darker and the Draft, Deprecated, Finalized and Performed status colors are a little deeper, so text, status labels and icons stay easy to read on cards, sheets and dialogs and on a row you have moved to with the keyboard. Broken keeps its coral. Pink As Heck's Performed color is a touch deeper too.
- When you leave Perform and come back while the program is still open, you return to the card you were showing: the same alternate, note or break, with its slot timer, paused state and dance-start mark. While you show an alternate, the position line names it, for example "Slot 2 of 9 · alternate 2 of 2".
- Back in the User Guide now returns you to the paragraph you were reading, not just to the top of the guide or the heading you arrived at.
- The calling history settings in Settings ▸ Program are now in three groups: what counts, how to date and sort, and controls on a program. Every setting keeps its value.
- While a dance's walkthrough is open in program Perform, Previous, Next, the arrow and Page keys and a page-turner pedal change slot as usual, and moving on closes the walkthrough, so it no longer reopens on the next dance. Down and Page Down read a long walkthrough to its end before they move on, as they do a long card. A tap on the card behind the walkthrough, on the screen's edges too, only closes it.
- The walkthrough's text is now the same size as the dance card's, and A− and A+ while it is open change both. If the card was auto-sizing, it goes back to its automatic fit when you close the walkthrough.
- Jump to slot now says when a slot will open the alternate you last showed there, for example "Opens alternate 1 of 2: Petronella".
- The dance page fits its tags on one line, with "+N more" to show the rest, as a Collection row does.
- A related dance with a note now shows as "Title — note", and a screen reader reads the two together, instead of the note taking the title's place.
- A hey's options are named in plain words, such as "starts in the center" and "until meeting", in your language, wherever they appear: the figure editor, the Advanced search panel and the glossary.
- In the program builder, an alternate's Make primary now makes it a planned dance of its own just after its group, keeping the dance it was listed under. The old swap is still there as Swap with primary.
- A program's count names a note slot apart from the dances, such as "6 dances · 1 note", in the Programs list, the builder, the summary and the Add to program sheet. The numbering is unchanged.
- The By phrase inputs now read Contains and Must not contain, and grow with large text so their labels aren't cut short.
- When Mark all performed leaves a position with both its planned dance and an alternate you had marked, its message says so, with Review beside Undo. Both marks stay.
- Settings search finds more of what you type: "performance" finds Perform settings, role names such as "larks" or "robins" find your dialects, "text size" finds the settings that size text, and the names of the apps and files you can import from find Import dances. When you choose a result with the keyboard, focus moves to that setting; when you tap one, it stays in the search field.
- The Import dances row in Settings names everything you can import from: The Caller's Box, ContraDB, a spreadsheet or text file, a Caller's Compendium file, or a Caller's Companion or Dance Organiser library.
- On Linux, the JSON, spreadsheet and calendar export dialogs offer one Save… button instead of a Share button that could only save.
- When a dance appears in a program more than once, its calling history shows that program once, with ×2, ×3 and so on for the times that count under your calling history settings. With Require "mark performed" on, only the slots you marked count. The venue and half counts still count each of those times.
- When two dances share a title and type, the command palette shows who wrote each, how many figures it has and where it came from, so you can tell them apart.
- When you save a dance that your current search or filters leave out, the Collection says "Not in these results" at the top of the list instead of leaving you to wonder where it went. A screen reader reads it out, even if you have scrolled the list past it.
- In Perform, Esc works the same whether you are calling a program or a single dance: each press closes the topmost panel, then the walkthrough, then leaves full screen. It never leaves Perform, wherever the keyboard focus is.
- The dance-start button in program Perform is captioned "Timing only", and Adjust program says "Closing keeps these changes · undo together" once you have changed something.
- When you choose a file to import, the import screen shows its name, kind, size and how many dances it holds, instead of putting its contents in the paste box.
- When you map a spreadsheet's columns, each column shows an example from wherever in the file it first has a value, not only from the first three rows.
- When a dance's figures run onto a new page in the middle of a phrase, the top of that page now shows which phrase you're in, such as "A2 (continued)", in a single dance's PDF and in a set list with figures.
- In Settings search, results that share a name now say which group they belong to, such as "Collection ▸ Collection card fields", so you can tell the Authors setting for dance rows from the one for shared dances before you open it. Screen readers read the group too.
- On a phone held on its side, the Guide button in the side rail now scrolls with the other destinations instead of staying pinned at the bottom, leaving more room for them.
- You can distinguish event dates, performed-mark dates and program edits in calling history, and understand the existing count and inclusion settings without changing your history.
- You can distinguish a shared file's contents from the dances and programs you chose to import, see skipped dances explicitly, and hear a saving status while the shared collection is committed.
- You can see when leaving a walkthrough-step field saves a reusable default, distinguish shared defaults from dance-only wording, and find where to manage your defaults.
- The text under the Alternate dance checkbox in the Edit dance slot dialog now reads "Make an alternate to the row above" in English, a little shorter than before, and is reworded in every language.
- In the program builder, a dance and its alternates now move together: dragging the dance, or moving it up or down, takes its alternates along, and a dance dragged onto the group moves above or below all of it instead of landing between a dance and its alternates. Dragging an alternate reorders it among its dance's alternates; dragging it out of the group, or moving it past either end, asks whether to make it a primary (a planned dance) there or an alternate of the dance just above.
- Dance rows in the Collection and the dance picker are easier to compare at a glance. The title line carries the dance's status (such as Draft) and the Can't be read warning; the authors, formation, level, mixed level, mixer and your rating read as one line of text; and the times-called count, your tags and your list custom fields share one line of chips. Chips that don't fit fold into "+N more", which you can select to show them all on that row and fold back with Show less, and a screen reader hears what it hides. The formation is written out. A formation you gave a color of your own fills the round icon at the start of the row; while you select several dances, it shows as a small dot before the formation instead.
- The ✕ in the search box now says what it clears: the text, every filter, By phrase and Advanced.
- The search tool buttons (Filters, By phrase, Advanced) keep their arrows only when they fit on one row with them, so on a narrow phone they stay on one line, and the open one now has a coloured outline.
- In Perform's Swap, the Keep choices have shorter labels (Same type, Same level or easier, Same formation, No repeats) and fill the sheet's width, on one row when they fit and two rows of two otherwise, with More filters on its own row. A screen reader still hears what each one keeps, and Settings ▸ Program ▸ Perform mode ▸ Swap a dance uses the same names, in the same order.
- You can save a program from the builder's Matrix tab. Save and Ctrl-S (Cmd-S) take you back to the Build tab and save from there; if something needs fixing, such as a missing title, the cursor goes to that field and your dances stay as they were.
- When a program can't be saved because a field needs fixing, the cursor now goes to that field and it scrolls into view.
- On a narrow screen, such as a phone, the dance editor's Delete dance moves into a More actions menu (⋮) beside Save, so a stray tap near Save can no longer start a delete. Wider screens keep the Delete button in the top bar.
- The contra dance icon in your collection and in Quick search is now one hands four, with the next dancer in each line drawn smaller above and below, in place of two plain columns of dots.
- You see the figure eight that marks an English country dance lying on its side, not standing upright.
- In the dance editor, the phrase structure folds into its own Phrase structure panel, summarized as its labels and beats (such as A1 A2 B1 B2 · 64 beats). Every type of dance has the same fields in it: Phrases, Bars per phrase, Beats per bar, and now the Meter; an English dance also keeps Counted in and Name the phrases there.
- An English dance's Key and Tempo now sit above the Phrase structure panel, and its Barnes reference right under its credits. Contra and square dances no longer show a Key field, and only a square dance shows Kind of square, Repeat order, New partner and Singing call; a dance keeps any of these it already has.
- When you untick Alternate dance in Edit slot, the alternate becomes a planned dance of its own just after its group, as Make primary does. The dance it was listed under keeps its other alternates. To trade places with that dance instead, choose Swap with primary from the slot's … menu.
- You see a centered coffee cup and break label at your chosen text size during Perform.
- In Settings, Formation colors now shows each formation as your color shows it: the round icon from dance rows, and the name on the label color of dance detail and the Perform header. A formation you haven't colored shows neither, and says whether set lists still give it its family's tint. The introduction also says that while you select several dances, a small dot before the formation shows the color.
- You now find Collection card fields, Shared dance fields and Collection filters under Settings ▸ Collection, after Saved searches, instead of under Settings ▸ Defaults. Settings search finds them there too.
- The guides no longer describe the app as in beta or tell you to turn on Beta channel to hear about new versions. With it off, you're offered stable releases; turn it on only if you also want to try betas. If you turned it on during the beta, it stays on until you turn it off.

### Fixed

- "Balance ring of three" no longer folds into the petronella after it, on its own line from The Caller's Box or in a Caller's Companion comma line: the balance keeps its ring of three, and the petronella has only the balance its own line states.
- A group in square brackets before a Caller's Box balance in a shape, such as "[Heads (ones+fours)] balance ring of three" or "[Ones+W2] balance star (RH)", is now kept in the figure's note instead of being dropped.
- In Advanced search, a figure's choices now also find the move that names them: a balance whose formation is a ring finds balance the ring, a do si do by the left shoulder finds see saws, and a box the gnat by the left hand finds swat the fleas.
- "Up a double and back, bending the line" no longer reads "bending the lining", and an English set or clap after another figure reads "setting" and "clapping".
- A diagnostics report now leaves out the words of an English figure's or group's custom destination, as it leaves out notes and titles.
- With a screen reader, the drop-down in a Settings row, in the advanced search, under Import's Source, or beside a custom calling-card size now carries its own name (such as "Undo prompt") as well as its value, instead of only its value.
- In an English dance, a mirror figure that describes how another is danced reads as its movement does: "ones lead up, neighbor turning mirror shoulder round", "turning by mirror hands", "siding by mirror shoulders", not "doing a mirror shoulder round" or "mirror arm". A slipping circle there reads "slipping left", not "slip left".
- An English slow circular hey that gives no count of changes reads "a slow circular hey", not "slow a circular hey".
- In an English dance, a figure that describes how another is danced now reads as a caller would say it: "ones lead up, turning single", "with a mad robin" and "turning right hands across", not "turn singling", "mad robining" and "hands across".
- An English shoulder round that names its shoulder reads "right shoulder round", not "right shoulder shoulder round".
- In an English dance, a figure line the app shows now reads back as the figure when you type it again: "a circular hey", "a slow circular hey", "ones dance a right and left through", "ones dance slow rights and lefts". Before, these stayed as unrecognized text. "A" is also read before the other named figures, such as "a mad robin".
- Dances you import from The Caller's Box or Caller's Companion now read "Robins chain to opposite" (and "to opposites", "to corner", "to corners") as a chain with the target kept as its note, as typing the line in and "Re-check unrecognized figures" already did, instead of leaving it as text, so a re-import matches them.
- More Caller's Box wave balances now import as figures instead of plain text. A wave of four with same-role neighbors on its sides or the first or second corners in its center ("Balance wave of four (SRNL,1R)", "(PL,1CR)") is a balance of short waves. A long wave that names who faces in ("Balance long wave (twos face in)") or a couple holding a hand ("(1R)") is a balance of long waves. A wave of two ("Balance wave of two (PR)", "(P2L, women face cw)") is a balance by the pair its code names, with the words "wave of two" kept as the note. Contra corners ("1CC"), "for all in center" and codes the app cannot read still import as text.
- Typing a Caller's Box wave balance, and Re-check unrecognized figures, now read these lines the way an import does. "Balance wave of four (SRNL,1R)", "Balance long wave (twos face in)" and "Balance wave of two (PR)" become the same figures an import makes, instead of a balance of everyone with the words kept as a note. Lines with no code in parentheses, and lines with several figures joined by a semicolon are not read this way. Re-check also leaves a balance straight after a line that forms the wave as it was; typing reads each line on its own, so a balance typed after "Pass the ocean" is read as a wave of its own. A code the import cannot read ("1CC" contra corners, "for all in center") is read as typed entry and Re-check read it before.
- More Caller's Box figures now import as figures instead of plain text: a figure followed by the shape the dancers form or which way they face ("C1 corner swing; form square", "Partner swing; ones face down, others face up", "Ladies chain to neighbor; form diamond (women in center)") keeps that ending as a note, and so does such a line with no counts of its own after a figure ("Face neighbor" after a promenade); a facing line with its own counts stays plain text. A swing or gate followed by the direction it ends facing ("Ones swing; face up") and a courtesy turn followed by whom it ends facing ("Partner courtesy turn; face N3") now record it as the figure's ending facing instead of a note ("face across" is facing in). A "||" line with such an ending on one side ("Ones go up outside || Twos swing; face up") reads the same way. Typing a figure and CSV import read these lines as the import does, and Re-check unrecognized figures reads them as typing does; a swing imported earlier with its facing as a note keeps it.
- Caller's Box broken heys now import as a hey and the turn that interrupts it, instead of plain text: "Broken hey 1/2 (WL;PR;men allemande left 1)" is a hey until the men meet, then the men's allemande left once around. Typing one with its count, "(8) Broken hey 1/2 (…)", reads it too.
- Caller's Box trade the wave lines that explain the figure after a colon, "Trade the wave: Trade places with partner in arc (PR); form new wave (NL,MR), all facing other direction", now import as a trade the wave with the wave they end in, instead of plain text. "Partner modified box the gnat: …" imports as a box the gnat with its explanation as the note. Typing either line, or re-checking unrecognized figures, reads it too.
- Caller's Box lines that are a figure followed by who follows or who separates now import as that figure with the rest as its note, instead of plain text: "Ones cast down to bottom, inverting lines. Others follow" is the ones' cast, and "Partner swing (in center); twos separate" the swing. Typing these figures and Re-check unrecognized figures read them too.
- More Caller's Box figures now import as figures instead of plain text: a hole-in-the-wall trade ("Hole-in-the-wall trade with partner:" over its steps) is a pass through across and a turn alone under that name, with its steps as the note; a pull by that ends with a turn ("Partner pull by right, individually turning counterclockwise 1/2") keeps the turn as its note; a mad robin around a numbered shadow or partner ("mad robin clockwise 1/2 around shadow S2") or around a stationary neighbor reads; slices such as "Reverse-order slice left" and "Slice left with neighbor" keep the extra words as a note; and "As a couple, ones hey for three with twos (ones pass M2R to begin)" is a dolphin hey. A slice with its give and take ("Slice left; men give-and-take neighbor N2"), which imported as two figures, is now one. Typing these figures and Re-check unrecognized figures read them the same way.
- Caller's Box loops, such as "Men loop right", now import as a cast of 0 places instead of plain text. Typing one, or re-checking unrecognized figures, reads it too. A loop around someone stays as text.
- Caller's Box lines with two heys for three at once, "Hey for three along (ones and twos pass right to begin)" and "Hey for three across (ones pass NL to begin) [M1+threes, W1+twos]", now import as the two heys danced together instead of plain text. Typing one, or re-checking unrecognized figures, reads it too.
- An imported petronella whose source gives no balance, such as The Caller's Box's “(4) Petronella turn”, no longer reads “balance & petronella”. Dances imported before this change keep the old reading until you import them again.
- Searching your collection finds a dance whichever apostrophe, quotation mark or dash you type: "Gene’s", as iPhone and iPad keyboards type it, finds "Gene's Genius", "Elsa's" finds a title written "Elsa’s", and "Quarter-Life" finds a title written with an en or em dash. This works in titles, other titles, authors, interpreters and notes, and when adding a dance to a program.
- With Hide alternates in set list on, a program's summary now still shows an alternate you marked performed, since it counts toward calling history. Unmarked alternates stay hidden, and the PDF and exported set lists are unchanged.
- If you edit the program between leaving Perform and coming back, Perform now finds the slot you were on wherever it moved. If its dance was replaced or the slot was removed, its slot timer starts again from zero, the program clock carries on, and a note on the card tells you why, instead of carrying the old slot's time onto a different dance.
- With a large text size, the dates in the "this week" strip above your programs now grow with the text instead of being cut off. When seven dates no longer fit across, the strip wraps onto a second row.
- The colour samples on the theme cards no longer cut off their letter at large text sizes.
- A dance's calling history no longer says it is in no program when it is in programs your calling history settings leave out; it says how many programs hold it and that none counts.
- The two settings that decide what counts as called no longer say they override the settings below them.
- The author details panel now says an author's email, location and deceased mark stay out of anything you share and out of Device Sync, and that your own backup includes them.
- The guide now has a Restore a deleted dance section with the steps, and corrects what it said about a caller note, a new dance's starting figures and which programs a dance's history lists.
- In High contrast and several gallery themes, the text and icons on a highlighted or active row are now readable: the highlighted result in Quick search, the highlighted saved search, the open search tool, the row you are adding a dance next to in the program builder, and the Cancel on its banner. Buttons inside a notice, such as Device Sync's, and on the banner that says a version's support has ended, now take that notice's own colour too.
- Links in the user guide are in your theme's accent colour and underlined, so you can read them and tell them from the text around them in every theme.
- The calling-card layout preview shows the card on white paper, as it prints, instead of black ink on a dark background in dark themes.
- When some dances or programs in a shared file, pasted JSON or a dance code can't be read, the import review tells you how many, and the summary counts them as Couldn't read, separately from the ones you skipped.
- When you have several dances with the same title, such as two editions of one dance, each import choice shows the credit, figure count and source that tell them apart, and the comparison is against the one you pick, so the dance you replace is the one you compared. Dances that look exactly alike aren't offered for replacing or linking.
- The import comparison shows a hey's second pair when the hey states one, so a change of who passes second no longer reads the same on both sides, and Show note lets you read a note an incoming figure carries.
- A dance title written entirely in a script the duplicate check can't compare, such as Japanese, is marked Couldn't check for duplicates in the import review, and Skip all possible matches skips it too.
- A related-dance row now saves the dance it shows. Enter picks the first suggestion, in the phone picker too; changing the text after picking clears the dance; and Save stops on a row with no dance picked instead of quietly dropping it. A blank row is still dropped.
- When a number custom field holds something that isn't a number, the message at the top of the dance editor names the field, Save takes you to it with the cursor in it, and the message goes as you correct it.
- A line you typed in the Type a figure box but hadn't added is kept in the dance editor's draft: if the app closes, restoring the draft puts it back in the box, not yet added.
- Undoing every change back to the dance as you last saved it no longer leaves the editor asking to discard changes, and clears the draft.
- A break can no longer be made an alternate from the builder. A break already saved as one still divides the evening as before.
- The Matrix marks a dance with no structured figures with a dash in each cell, explained in the legend, and screen readers say "no structured figures" instead of "not present".
- When you restore a backup, Replace stays off while the file is still being read. If the file can't be restored, Replace stays off and the dialog tells you why before you try.
- Moving through a list with Tab or the arrow keys scrolls the focused row clear of the floating button, so it is no longer hidden under it.
- A set list PDF with figures no longer splits a dance so that the next page starts partway through with no title. Each dance's card now starts with its number from the set list, such as "3. Petronella". A dance that fits on one page moves whole to the next page, and a longer one repeats its number and title with "(continued)" at the top of the page it runs onto. A phrase label such as B1 now stays on the same page as the figure under it, in a single dance's PDF too.
- In a set list shared or printed with figures, an alternate at the top of the program, with no dance above it, is now marked "Alternate" on its card, as it is in the set list.
- When you import a dance from The Caller's Box or ContraDB and several of your dances have its title and author, you now choose which one it is. Each is listed with the credit, figure count and source that tell them apart, the comparison is against the one you pick, the question that follows says which one that was, and Same dance and Undo change only that dance. Before, the import asked only about the first one it found.
- You can now see keyboard focus and button outlines on the selection highlight. In High contrast the focus ring and the button borders on the pale green highlight, in an information notice and in the program insertion row and its banner, were almost invisible; they now use the highlight's own text color, and so does the border of the Online search button while it's on. A few other themes had the same problem with button outlines or the focus ring on that background.
- Keyboard focus in the program builder moves pane by pane and row by row: with the editor and the dance picker side by side, Tab finishes one pane before the other, and each slot's controls are visited left to right before the next slot's. Tab no longer stops once on the whole window, where nothing showed focus.
- Very long text no longer stops your PDF from being made: in a single dance's PDF and a set list with figures, a figure note, custom figure, title or other text too long for one page continues on the next, with every word printed. In a program matrix, a very long program title or venue line continues on the next page, and a dance title, program heading, formation or column name too long for its cell prints as much as fits in the grid and in full in a “Shortened in the table” list under it, as does one in a column too narrow for its letters when a matrix has a great many moves.
- At large text sizes you can read and use the whole Program builder. The event date keeps its full width, and its Set date or Change button moves below it when the two don't fit on one line, instead of squeezing the date to a few letters a line. The Matrix legend scrolls away as you scroll the matrix instead of staying pinned above it, so on a small phone at the largest text size you can always reach every dance. From a little over twice the default size, the Build and Matrix tabs show their names without icons so the tab bar no longer cuts them, and the tabs scroll sideways when a name is too wide to fit.
- With a large text size, the "this week" strip, the type chips and the program count above your programs now scroll up with the list, so on a phone every program can still be reached instead of the list being squeezed out.
- A screen's floating button, such as New program or New venue, no longer runs off the edge of the screen at large text sizes or in a language with a longer label. When its label won't fit, it shows only its icon; press and hold it, or point at it, to see its name, and screen readers still say it.
- The week strip at the top of the Programs list shows the right dates in the week the clocks change: on a Sunday-start week it no longer repeats or skips a day, and every gig that week gets its dot.
- In the User Guide, a heading you open from Find or a link now stays at the top of the guide while the screenshots above it load, instead of being pushed down out of sight. Scrolling yourself lets go of it straight away.
- Re-check unrecognised figures now reads both halves of a contra line such as “ones swing while twos siding” in one run. Before, the half that borrows an English figure stayed plain text until you ran Re-check a second time.
- Until every device you sync is updated, a device still on version 0.11 may ask you to choose which version to keep of dances the update to version 1.0 tidied once (some roll aways, a star promenade whose center was in its note, English sets, and an English turn single whose note said how it ends facing), even where the two versions look the same there. Keep the other device's version: choose Keep all from the other device, or, when only one item is waiting, Another device, then Keep selected. Keeping the older device's version puts a star promenade's center and a turn single's end facing back into their notes, and a roll away from The Caller's Box in which one dancer stays put reads as a half sashay again; the update doesn't tidy them a second time. The Device Sync guide now says so.
- You can adjust a fitted Perform card from its displayed text size without changing other dances or your saved manual size. Your adjustment stays with that dance until you leave Perform.
- Your program's Perform cards prepare their fitted sizes in the background and appear at their finished size instead of visibly resizing on first display.
- When you select a dance's tag through Quick search over an unsaved editor, you are asked before leaving. Keep editing preserves your work and search; Discard continues to the filtered Collection without another tap.
- You now see a distinct warning in Perform when a dance's stored figures can't be read, instead of "No figures yet." Your usable calling and program-slot notes remain available.
- You now see that the set-list sharing switches affect text only, and shared program files omit pay and the program's Perform dialect. The guide distinguishes share files, your programs spreadsheet and your backup.
- You can distinguish collisions, move debuts and opening moves without relying on colour when Matrix phrase labels are on, in both the grid and compact views.
- You can switch dialects in any performance without changing your app defaults or the program's saved dialect. Each dance type remembers its own choice until you leave Perform, and the menu names the type and says "This performance only" before you choose.
- You can find Collection card fields in English Settings search using row, dance row, dance rows or list details.
- You can recover older dance drafts without silently changing a roll away's movement. If its meaning is uncertain, choose half sashay or guiding dancer stays put before restoring, or cancel to keep the draft for later.
- You can now see in Confirm before delete that difficulty levels and swipe deletes skip the optional prompt; Undo and deletion behavior are unchanged.
- You see neutral summary guidance beside the Programs list instead of being asked to select a program when there may be none.
- You see “No figures” instead of a 0/0 score when reviewing an import with an empty figure list, and can read the complete quality label on narrow screens with larger text.
- When you import only some Dance Organiser dances, a skipped namesake without a confident match keeps its event slots as text instead of giving another dance its calling history.
- Perform now shows your calling notes first when a dance has notes but no figures, with a quieter "No figures yet." after them. Calling notes that are only spaces or blank lines no longer show an empty "Calling notes" heading in Perform or on the dance page.
- Perform now points to a dance's walkthrough with a Show walkthrough button when the dance has a walkthrough but no figures, and the program summary marks a dance that has nothing to call from, or whose figures can't be read, with a short line under its row.
- You no longer get a second draft when a calendar moves one repeating occurrence using an equivalent UTC recurrence ID, or later restores it, while importing in the calendar's local time zone.
- You keep fractional places in Caller's Box single-file promenade instructions as text instead of having them misread as fractions of a turn.
- Your English circular hey and rights and lefts pass lists stay in the figure notes when no matching count of changes is stated.
- You get the same structured center when importing a Caller's Box mirror pass by with a split annotation as with a mirror pass through.
- Leaving Online search, by turning it off or by following a tag or a Repertoire number to your own dances, now closes the online preview in the detail pane along with the results.
- The preview of a dance from The Caller's Box or ContraDB names its author, and a dance whose choreographer asked for larks and robins previews in them, as it reads once imported.
- When you re-import a dance's choreography, the preview now shows the dance's own authors, interpreters and composed and interpreted years, the ones it keeps, instead of leaving them out or showing the source's.
- The spreadsheet (CSV) export dialogs no longer offer to "share it with another app" on Linux, where only Save is available.
- A spreadsheet (CSV) row whose formation says just "Becket" now comes in as Becket (CW), with a note on the review row, instead of Improper.
- When a spreadsheet (CSV) import keeps a value in the calling notes, the review row now says which column it was in.
- The Restore dialog now shows a small backup file's size in KB instead of "0.0 MB".
- The exported programming matrix PDF now marks a dance with no structured figures with a dash in each of its cells and a legend entry, as the Matrix on screen does.
- Perform's planned-time readout now reads "planned 8 min (3 + 5)" for walkthrough plus dance minutes, so it is no longer mistaken for a clock like "3:5" beside the Program and Slot timers.
- The Programs guide now has an Alternates section.
- On a wide screen, the "Program adjusted" Undo bar left behind when you leave Perform no longer covers the Edit program button; it appears in the program's summary, above it.
- German now uses the same word for a program slot as the rest of the app in the empty-slot import note, the message about an alternate with no primary slot before it, and the message when you create a dance from a program note. Dutch does so in the alternate message.
- When you import a Dance Organiser database, the introduction now explains that dances start unselected but events start selected, and reminds you to untick events you imported before.
- You can find Figure counts in Settings search by its heading or a dance form's name in your app language, and go straight to its control.

### Removed

- Settings no longer has Convert English dances. A contra figure in an English dance that an English figure fully stands for already becomes that figure on its own; Re-check unrecognized figures reads an English dance's unrecognized lines with the English figures, and with the contra ones where those don't read them. Other contra figures in an English dance stay as they are. To give an English dance still on a contra formation its English one, choose the English shape in its Formation field in the dance editor, and turn on Starts improper if the dance is improper.
- The app no longer asks, when it opens, whether to convert dances tagged "ECD" to English dances. When you import a Caller's Companion library you can say its dances are English, and you can change any dance's Type in the dance editor.

### Data / Migrations

- Roll aways saved before this version are read as roll aways with a half sashay, as they were always meant: the app clears the old setting from your saved dances once, the first time it opens. A roll away shared from a device that has not been updated reads the same way.
- Dances imported from The Caller's Box before this version with a "(W roll R, M stay put)" roll away are corrected once, the first time the app opens: the roll away has no half sashay, and the dancer who stays put is the one guiding the roll, as a fresh import reads it.
- A star promenade whose note is exactly the center The Caller's Box import wrote ("robins by the right in the center") has that note moved into the figure's center and hand, once, when you open the app.
- The first time the app opens after this update, it rebuilds its search index once. Your dances are not changed. An English dance that reached this device from a newer one before the update, with a double Mad Robin or another figure this update adds words for, is then found by searching for those words.
- The first time the app opens after this update, it turns each contra figure in your English dances that has an English twin meaning the same (such as a circle, a star, an allemande or a do si do) into that English figure, once. Each changed dance is saved as an ordinary edit, so it syncs to your other devices. It happens again after a later update adds or changes a twin.
- The app adds an empty tempo to your saved dances the first time it opens; nothing else changes. A backup or shared file that holds a dance with a tempo can't be restored by an older version of the app, and an older version imports such a shared file without the tempo, after a warning that the file is from a newer version.
- The app adds an empty beats-per-bar count to your saved dances the first time it opens; nothing else changes. A backup or shared file that holds a dance with a count can't be restored by an older version of the app, and an older version imports such a shared file without the count, after a warning that the file is from a newer version.
- Database schema 42 → 43: the first time the app opens, it adds two empty columns to your saved dances, a tempo and a beats-per-bar count. Nothing else in your library changes.
- Contra taxonomy 40 → 41: the app recognizes more of what a contra figure can say, such as where a roll away sends the rolled dancer, whom a hall walk turns to face, the shape a balance is done in, mirror figures, a grand chain, and a formation named in your own words. The version number itself changes nothing in your library; the one-time updates listed here are what do.
- English sets saved before this version are marked, once, the first time the app opens, as going to both sides, which is what they always meant. The figures read and render as before. Device Sync shares the changed dances with your other devices; one still on version 0.11 may ask which version to keep.
- An English turn single whose note says "end facing partners" or "end facing neighbors" gets that end facing instead, once, the first time the app opens, and that part of its note is removed. Every other note is left as it is. Device Sync shares the changed dances with your other devices; one still on version 0.11 may ask which version to keep.

## [0.11.2] - 2026-12-11

### Added

- You can bring your dances across from Dance Organiser: choose **a Dance Organiser database** under **Import dances** and pick your DanceOrg.mdb. Its titles, authors, formats, keys, tunes, notes, collections and instructions come across, and each dance's level goes into a **Dance Organiser level** custom field. Because the file also holds Colin Hume's own repertoire, the review starts with nothing selected and offers filters (dances with instructions, called at least a number of times, format and style) to choose quickly.
- A Dance Organiser import now brings your events across as programs: the title, date, times, fee, band, the programme's dances (linked to the dances you import) and every event note. Past events arrive as performed programs, so they count in calling history; later ones as drafts. With reusable venue records on, each event's venue becomes a venue record with its contact, reusing one you already have with the same name and town. Event notes become ordinary program notes, which sync and can be shared like any other. **Undo** removes the programs and the venues the import added. A file with events and no dances, or whose dances can't be read, imports its events too.

### Changed

- A grand right and left from The Caller's Box now imports as one group titled "Grand right and left" holding its pull bys, instead of separate pull bys with the name on the first, so re-importing a dance that has one changes how it is stored. A plain grand right and left of more than four passes, one longer than the phrase it starts in, or one written as part of a named figure, still imports as separate pull bys; a weave the ring, or a grand right and left with a note or in columns, that is longer than its phrase stays plain text.
- When you import a Caller's Companion file with thousands of sets, its programs are built in the background, so the screen keeps responding.
- Show code packs a dance into a much smaller QR code, so a longer dance fits in a code and more dances keep the logo in the middle. A caller on 0.11.1 or earlier can't open the new codes: their app usually asks them to update, though for a very long dance it says only that the code can't be read. This version still opens codes made by those versions.
- A dance link you paste now carries a check: if a character of it was changed on the way, it's almost always refused as damaged instead of sometimes opening as a slightly different dance.
- On a dance's page, the **Links** section now starts folded away, so a long list of videos and sources no longer pushes the sections below it down. The folded heading says how many links it holds, such as **Links (3)**; select it to open the section.
- Each dance form now has an icon of its own shape in your collection and in Quick search: two long lines of dancers for a contra, a figure eight for an English country dance, and a couple on each side of a square for a square dance.
- More English country dance lines are recognized as figures when you type, import or re-check them. A line of several sentences, or parts split by ";", becomes those figures in order; a trailing ";" no longer keeps a line unrecognized; and three groups dancing at once ("1s cross as 2s cast up as 3s set") are read, as is a line that opens with "As". Callers' shorthand is read too: M and W, M1 or 1M, RHT, LHT, RHA, LHA, Rsh, Lsh, ptr, R-file and L-file, "the" before dancers, "with neighbor" after a figure two dancers share, "circle 6-hands to the right once round" and "hands six halfway", "slip down and back", "lead down the middle and back", "chain and back", "partners balance forward and back", "lines fall back", and where a figure ends after a comma (", ending in original places"). Anything the app can't read exactly is still kept as you typed it.
- Suggestions' Formation balance now steers a contra evening toward the usual mix: about two thirds duple improper and a third Becket, with any other formation once or twice at most. It lowers a third Becket in a row more firmly than a second, no longer marks improper after improper, and no longer raises a formation just because it is new to the program.
- The privacy policy has changed. It now says the update check also runs when you choose Check for updates in Settings, and that only the automatic check is off until you turn it on. An app installed from an app store has no Check for updates button.
- An Undo message the app is bringing back no longer steps aside just for a message that stays until you act on it or close it, such as the new-events message with Review.

### Fixed

- Scrolling your dance or program list at a slant no longer swipes a row open instead of scrolling the list.
- A swiped-open row in your dance or program list now closes smoothly instead of jerking shut.
- In the import review, a dance from your own text or Markdown file now names that file as its source instead of a spreadsheet.
- You now see a balance's hand in its line when the dance states one: "neighbor balance right hand". Balances you imported from The Caller's Box with (RH) or (LH) already carried the hand; it just never showed. You can type or paste "partner balance left hand" and the hand is kept, and your dialect's wording for the balance can place it with `{hand}`.
- When you import a balance with a stated hand that runs into a swing, as in "Neighbor balance right hand, swing", the hand is now kept in the swing's note instead of being lost.
- If your dialect names a move with `%S` (as in "%S hand balance"), the line now states the hand or shoulder once instead of twice, and a figure with no stated side no longer reads "unspecified" in its name.
- More Caller's Box forward and backs now import as figures instead of plain text. That covers going forward without coming back ("In long lines, go forward", "In a big ring, go forward"), forward and back in a square, and a ring of six or eight, which keeps its size as a note. A forward and back in lines of four, in a ring or as couples, danced while partners roll away, now imports as one figure with the roll away, as long lines already did. The same wordings read as figures when you type them in the Move box.
- More Caller's Box figures now import as figures instead of plain text: a weave the ring with its passes ("Weave the ring (P1R;P2L;P3R;P4L)"), as a group titled "Weave the ring" of pass bys; a grand right and left with a bracket naming the dancers ("[with N3]"), which keeps the bracket as a note; a grand right and left in columns with only hands given ("In columns across the hall, grand right and left (R;L)"), which names no dancers; and a weave the line with a numbered neighbor ("Weave the line with neighbor N2 (L;R to S1; R;L to S2)"). Typing a figure, CSV import and Re-check unrecognized figures read these the same way, except that Re-check leaves as it is a grand right and left of more than four passes, a grand right and left or weave the ring that is one part of a figure done at the same time as another, and one longer than the phrase it starts in.
- A 10-count grand right and left of four passes from The Caller's Box, sharing its phrase with one 6-count figure, now imports as 2 counts a pass, and the other figure takes 8 counts, so the phrase still totals 16. On its own, as typed or from a spreadsheet, such a line still imports as plain text.
- Importing from the Caller's Box, a down or up the hall followed by a line that forms a cozy line, forms a cloverleaf, or has one end raise the right hand while the other turns alone now ends the hall that way, instead of leaving the second line as unrecognised text.
- More Caller's Box wave balances now import as figures instead of plain text: "Balance interlocking long waves" becomes a long wave formed in the centre and balanced, and "Balance right diagonal wave of four" or "left diagonal" becomes short waves on that diagonal, balanced. A diagonal wave that does not say which side still imports as text.
- More Caller's Box figures now import as figures instead of plain text: a chain to a numbered shadow or corner ("On right diagonal, ladies chain to shadow S2") and an orbit to a corner, which keep the target as a note; "Do nothing" as a stand still; a cast past couples ("past twos and threes", "past top couple"), and "inverting lines" as a cast's note; a whole hey written "Hey 1", and a hey ending ", straightening out", which keeps that as a note; forward and back in a line of three, in lines of four at the sides or heads, or with a two-step; and "Men allemande left 1 & 1/2, women shift right", which imports as the two at once, as it does when written with ||.
- More Caller's Box figures now import as figures instead of plain text: a role balancing the long wave in the center or a wave of two on one side of a "||" line ("Women balance long wave in center (L;R) || Men balance wave of two (R;L)"); a long wave formed in the center after one role's or couple's allemande or do si do ("Men allemande left 1 & 3/4; form long wave in center", or "N2 men allemande …"), which is now that role's wave instead of the robins', so the men's balance on the next line joins it, even when that balance starts the next part of the dance, where the wave now moves to join it; and that role's balance with a hand ("Ones balance long wave in center (1R)"), which joins the wave and keeps the hand as a note. Typing a figure, call shorthands, CSV import and Caller's Companion import read that wave the same way; the balances are read only when a Caller's Box dance is imported.
- More Caller's Box figures now import as figures instead of plain text: a forward and back in lines of three or four, in a big ring, as couples, or by the heads or sides; "Twos move up" and "Ones sashay down"; "Ones pass through across (1R)"; a square's numbered corners, as in "C1 corner swing"; and a figure after "On right diagonal", which is kept as a note when the figure has no diagonal of its own. The same wordings read as figures when you type them in the Move box.
- More Caller's Box figures now import as figures instead of plain text: a couple or role balancing the long wave in the center with a hand ("Ones balance long wave in center (1R)") or with both hands ("(R;L)", kept as a note), and a role balancing a wave of two, as a balance with that hand; a role's or couple's slide on its own line ("Women slide right (past W)") as their Rory O'More; a shoulder round by "All four" or by a first or second contra corner, and one followed by "; woman one face out", which keeps the facing as a note; a ladies' chain ending ", shifting right to N2", which keeps the shift as a note; a twirl to swap, as turn as couples; a give and take with a numbered neighbor ("Men give-and-take neighbor N2"); an arky right and left through, promenade, courtesy turn or California twirl, which notes the robin on the left and the lark on the right (and who a right and left through is with); a starburst with the couples it arcs past ("Starburst clockwise 2 (arc past N1;N2)"), keeping a trailing "[with shadow]" as a note; and a pass by a numbered partner written "Partner P2 pass right". Typing a figure, and re-checking custom figures, reads the shoulder round, chain, twirl to swap, give and take, pass, arky and starburst wordings the same way; the balances and the slide on its own line are read only when a Caller's Box dance is imported.
- More Caller's Box heys now import as figures instead of plain text: a hey whose first pass is a pull by ("Hey 1/2 (P pull by R;ML;NR;WL)"), which keeps the pull by as a note; a hey along or across the set ("Hey 3/4 (WR;NL;MR;PL;WR;NL) (along the set)"); a "Modified hey", noted "modified"; a ricochet hey whose ones or twos ricochet ("Ricochet hey 1/2 (2 ricochet;SRNR;1 ricochet;SRNR)"), or whose list starts with the ends' pass; an eighth of a hey along the set or with a "[with N2]"; five or seven eighths of a hey, as between half and full with the fraction noted; a hey past one whole hey ("Ricochet hey 1 & 1/4 (…)"), as a full hey and then a hey for the rest; and a dolphin hey ("Dolphin hey 1 & 1/6 (ones pass W2L to begin) [with N2]"), as who starts, the dancer they pass and the shoulder, keeping the fraction and any "[with …]" or diagonal as a note. Typing a figure, and re-checking custom figures, reads most of these heys the same way, including a dolphin hey with no fraction. Some are read only when a Caller's Box dance is imported: a dolphin hey with a fraction, five or seven eighths of a hey, an eighth of a hey, and a hey with a "1 pull by" or "2 pull by" pass. Typing splits a hey past one whole hey only when both parts read, and re-checking never splits it. A ricochet hey whose ricochet names the wrong dancers for its pass is now kept as text instead of being read as someone else's ricochet.
- More Caller's Box figures now import as figures instead of plain text: a figure with a choice ("Ones swing // Neighbor swing (ones' choice)") imports as the first choice, the others kept as a note; "Modified" before a figure ("Modified ladies chain", "Partner modified right shoulder round") and a group before a figure that names no formation ("In lines of three, neighbor do si do", "As couples, partner seesaw") are kept as notes; a contra corners, do si do, star or allemande followed by how it ends ("Ones turn contra corners; ones face first contra corner", "Partner do si do; finish back-to-back with partner", "Hands-across star right 1; form arches") keeps the ending as a note; a partner balance while others cross becomes two figures done at the same time; a right and left through in a triangle keeps the triangle as a note; a grand right and left followed by a facing keeps the facing as a note; and forming a facing star after a figure ("Pass through across (PR); form facing star"), or on a line of its own with no counts, becomes a note on the figure before it; a "Form facing star" line with its own counts stays plain text. A figure kept with such a note is not merged into the figure after it, and a choice is merged with neither neighbor. CSV import reads these lines the same way. Typing a figure and Re-check unrecognized figures read them too, except a choice or note that names another figure or turn amount ("Circle left 3/4 // Circle right 3/4") and a "Form facing star" line on its own, which they keep as plain text; Re-check also leaves as it is an ending written after a semicolon.
- Importing English dances from a Caller's Companion library now keeps "Improper" on a triplet, a quadruplet or an Other formation; before, only a duple minor kept it.
- A Caller's Companion dance typed "Sicilian Circle" now imports as a Sicilian circle instead of a duple minor.
- When you import a Caller's Companion .USR file with sets and no dances to import, or whose dances can't be read, its sets now come across as programs instead of the import stopping there.
- If your custom date format puts different separators side by side, such as `dd - - MM yyyy`, the app no longer freezes while it looks for a date in a program's title when you import a program **From ContraDB** and the title has a long run of spaces, dashes, slashes, dots or commas.
- On Mac, iPhone and iPad, an import or calendar link whose address is a number with a leading zero, such as `0177.0.0.1`, is now refused like any other address on your own device or network, instead of being fetched.
- On Linux without a system D-Bus (some containers, minimal installs and WSL setups), Device Sync no longer adds an error to the diagnostics log each time it checks your connection. If your device takes more than a few seconds to say what kind of connection it's on, sync now goes ahead instead of waiting.
- When the app brings back an Undo message for something nothing else can reverse, a message without an Undo that goes away by itself, shown before that Undo has finished coming back, now goes first even if another message was ahead of the Undo. Before, it went first only if no other message was ahead of the Undo; otherwise it waited behind it, and with a screen reader running the Undo stays until you act on it or close it. It still waits if it would have to wait for you to close another message anyway, or if going first would make an Undo that would otherwise go away by itself wait for you to close one.
- After you close an Undo message for something nothing else can reverse, or it runs out of time, it no longer comes back if another message appears, or the window narrows from two panes to one, while it is going away; and an Undo message that appears then no longer reverses that change too.

## [0.11.1] - 2026-12-05

### Added

- A dance you import from The Caller's Box now links to its page there, to every video the Box lists for it, and to each published source the Box gives a web address for, such as its ContraDB entry. A video of a variant is labelled with what the variant changes. Re-importing a dance you already have does not add them.
- With calling cards turned on, you can print calling cards for dances you select in the Collection: choose Print calling cards from the selection's menu, above Export as CSV.
- The User Guide has two new guides: Device Sync, and Glossary & Custom Figures. The guide's home page now lists the break-glass access record for the hosted sync service.

### Changed

- A dance The Caller's Box marks as deprecated or broken now imports with that status instead of as active.
- A dance imported from The Caller's Box now notes the dances it is based on, and lists each place it appeared with its volume, issue, date and the title it appeared under.
- A dance imported from The Caller's Box now gets the Box's other names as its other titles, and credits the people who interpreted it as its interpreters, instead of listing both in its calling notes.
- Printing calling cards for a program or for selected dances now asks each time whether to print several cards to a page or one card per page. The choice starts on the Several cards to a page setting.
- A square through written with a comma pass list and no count, "Square through (NR, PL, NR)", imports as a square through three with the dancers and hands it lists, as the same line with semicolons already does.
- With the list and a dance side by side, the list scrolls to a new dance you save, or a copy you make with Duplicate on the dance itself, so you can see where it sits, unless your search or filters leave it out.
- On a phone or tablet, the dance editor's level, date month and day, and custom-field options drop-downs are picked from their list: tapping the field's text opens the list instead of the keyboard. On a computer you can still type to narrow them.
- On a phone or tablet, an English figure's Who list no longer has a search box, so opening it never brings up the keyboard; you scroll and check. On a computer the search box is still there.
- On a phone or tablet, a figure's drop-downs (such as who swings), in the dance editor, Settings and the glossary, are picked from their list and never typed in, however long the list: tapping the field's text opens the list instead of the keyboard. On a computer you can still type to narrow them.
- A full backup between 25 and 50 MB saved with a .txt, .md or .csv name is now sent to Settings ▸ General ▸ Restore from a backup, as a backup with any other name is, instead of being called too large.
- A full backup under 25 MB saved with a .txt, .md or .csv name is now sent to Settings ▸ General ▸ Restore from a backup, as a backup with any other name is, instead of being read as a spreadsheet or text file and failing with a parse error.
- A very large backup pasted into Import dances is recognised as a backup from its opening, without reading the whole paste first, so the app stays responsive while it checks.
- A published collection's Covers line names every dance field the app knows, such as Hook or Formation, instead of only calling notes, walkthrough, links and figures.
- Each published collection you can import now shows its dance count and version on one line, its license and permission as labelled lines with dance fields named the way the rest of the app names them, and whether it is already in your library or has an update, instead of internal identifiers and a run-on permission sentence.
- Show glossary and Custom Figures have moved out of Settings ▸ Experimental into a section of their own, Glossary & custom figures, just below Program. It is marked with the Glossary's book icon, as in the navigation.
- In Settings, the Collection section's icon is now the same flipped card stack as Collection in the navigation.
- Dances you import from The Caller's Box read "Single file promenade counterclockwise 1" as once around (four places), the same as "Circle left 1", instead of one place.
- Dances you import from The Caller's Box read "Square through (NR;PL;NR)", which gives no count, as a square through three with the dancers and hands it lists, instead of a square through two with a balance.
- The User Guide has been checked against the app and rewritten in a clearer, more consistent voice. Experimental features are explained in the guide where you use them, each starting with how to turn it on, and the Settings guide lists every setting with its default. The guide's screenshots have been retaken from the current app.

### Fixed

- The backup offered while you connect Device Sync is named by your local date, like every other backup, instead of sometimes carrying tomorrow's or yesterday's date.
- Choosing a backup file with Choose file… on the Import dances screen now tells you it is a backup and to use Settings ▸ General ▸ Restore from a backup, instead of saying no dances were found.
- On a tablet, scrolling the suggestions under a field you are typing in (a move, a venue, a source, a link's name, a choreographer or tune in Filters) no longer closes them on a page that scrolls.
- On a phone or tablet, Search in is now the same height as the search box beside it.
- On a phone or tablet, the Source, Video or Other menu beside each link in the dance editor is now the same height as the URL box.
- In High contrast on a computer, the arrow of a compact menu (such as Search in, or a figure's choices in the editor) is now outlined like other icon buttons.
- On a phone or tablet, scrolling the list of an open drop-down field no longer closes it.
- A backup larger than 25 MB (or 8 MB fetched from a URL), but small enough to restore, is now named a backup and points you to Settings ▸ General ▸ Restore from a backup, wherever you open, choose or fetch it, instead of being called too large.
- On a phone or other narrow window, saving a new dance opens it, as importing one does, instead of leaving you at the list to search for it.
- A backup pasted into the Import dances screen, or fetched there from a URL, is now named a backup and points you to Settings ▸ General ▸ Restore from a backup, instead of an unrelated error such as "No dances found".
- In French, a count of zero now reads as zero instead of one, for example "0 danse" rather than "1 danse".
- A dance's source line shows a licence recorded as NONE as "No license" instead of "NONE".
- A revolving door imported from The Caller's Box now follows the steps listed under it: who turns in the centre, by which hand, and whom they carry, instead of falling back to the default dancers when the line itself doesn't say. A dance you already imported keeps its old reading until you import it again.

## [0.11.0] - 2026-12-03

### Added

- Search themes on the Theme screen by name, or by a color or character word such as purple, warm, pastel or retro. On a computer the search box is ready to type in as soon as the screen opens. Searching shows just the matching themes, without the headings, and says how many match, which screen readers read out as you type.
- A figure of your own made for English offers English's groups of dancers, such as the ends, the top and the corners, for a group or a pair of dancers, as a default and in a dance. Switching an English figure to the app's figure of the same name says that a use of a group of dancers the app's figure lacks keeps its wording instead of switching. An older version of the app can't read an English figure that holds a group only English has: it is marked Needs repair there, and kept as it is.
- An English dance whose tune changes meter, such as an A in 3/4 and a B in 6/8 written as `A:2*4*3 + B:1*8*2`, is timed in bars throughout. Each figure's Bars field, its count on the dance page and in Perform, the dance's warnings, its calling card (Experimental), and its figures when you share, copy or print it count each bar by the phrase it starts in, from where the figure starts, so a figure across the change counts each bar by its own phrase. A count that is not a whole number of half bars where it falls still shows in beats. Each phrase's own beats decide its bars even when the Meter states one meter.
- Each named phrase of an English dance has a Beats per bar field (1 to 12) beside its Bars, so a tune that changes meter, such as an A in 3/4 and a B in 6/8, can be set up without typing the phrase structure by hand. The dance is then counted in bars phrase by phrase. Editing the Meter sets every phrase's beats only when they are all the same and the Meter now states other beats than it did; phrases that differ, a word added after "3/4", or a Meter that names two meters such as "3/4 and 6/8" leave them alone.
- A contra or square dance's phrase structure is now set and read as rows: how many phrases, the bars in each, and the beats in a bar, with the labels the phrases get and the beats in all shown under them. The same rows are in Settings ▸ Defaults for the default phrase structure. The phrase structure field stays under the rows, and you can use either.
- Save a search and use it again. Save this search… in the Collection's ⋮ menu saves the search text, Search in, every filter, the By phrase and Advanced rows and the sort under a name. Tapping the search box, in the Collection or in the program builder's dance list, drops down your saved searches (typing narrows them by name, and Search for "…" keeps the ordinary search); choosing one fills them in and runs it against your collection as it is now, so a dance tagged later shows up in it. A calling-history window is kept as months back from the day you use it ("Not called in the last 12 months"), so the list stays up to date. While one is in use, the ⋮ menu can update it once you change it, save it as a new search, rename it, or delete it with Undo. Settings ▸ Collection lists every saved search to rename or delete; one this version can't read is listed there under Needs attention and never used. If a saved search uses a tag, author, source, level, venue or custom field that has since been deleted, the rest of it still runs and a notice names what is missing; a filter on a custom field you have since deleted, or whose type you changed, shows as a chip under Deleted or changed custom fields in Filters, so you can remove it without clearing your other filters. Saved searches are unavailable while Online search is on.
- With Device Sync on, saved searches sync to your other devices once every device connected to your store has an up-to-date app; until then a note names the device that is holding them back.
- Add several figures at once: in the dance editor, Add figure ▸ Add figures from text… lets you type or paste a dance's figures, one per line. Each line is read as the Move box reads a typed line with Free-text entry on, with your shorthands and dialect, even if that setting is off, and a contra line's A1 or B2 label is left out. A preview shows what each line gives before anything is added.
- Add figures from text ▸ From an image… now works on Windows too: the picture's text is read on the device by Windows' own text recognition, in the languages whose Windows language packs are installed. Nothing is sent or downloaded, and the picture is not kept.
- Add figures from text ▸ From an image… (iPhone, iPad and Mac): choose a picture of an index card or book page, and its text is read on the device by the system's own text recognition and put in the box for you to check. On iPhone and iPad it opens your photos, so a photo or screenshot can be chosen straight from your library; the app doesn't ask for access to your photo library and receives only the picture you choose. A picture kept in the Files app needs saving to Photos first. Nothing is sent or downloaded, and the picture is not kept: only its text reaches the sheet.
- Add figures from text ▸ Take a photo (iPhone and iPad): photograph an index card or book page with the camera, and its text is read on the device and put in the box for you to check. The app asks for the camera only when you tap it. The photo is deleted as soon as it has been read, and is never sent anywhere or added to your photo library.
- In a spreadsheet saved with semicolons (what Excel writes in Danish, German, French and Dutch), a comma is the decimal mark and a dot or space groups thousands, so 3,5 imports as 3.5 and 1.000 as one thousand. A choice cell matches your option whatever accent form it is typed in, and a choice cell with nothing visible in it adds no option.
- You can import dances from your own spreadsheet: save it as CSV UTF-8, then choose Import… ▸ Your own spreadsheet (CSV). A new step lets you say what each column holds (title, authors, figures, tags, a custom field and more, or Ignore), with columns named like a field already chosen. Figures, authors and tags are read as in other imports, a value that doesn't fit its field is kept in the calling notes, and everything goes through the usual review with Undo. Comma-, semicolon- and tab-separated files all work.
- Import ▸ Your own text or Markdown file: bring in dances you typed up as notes in a .txt or .md file. Each heading, or each title after a blank line, starts a dance, and Map labels lets you change where dances start if the app guessed wrong; Label: value lines are a dance's details and one figure per line its figures. Map labels also lets you choose what each label holds, and a label no field takes is kept in the calling notes with its name.
- You can export dances as a spreadsheet (CSV) that opens in Excel, Numbers, LibreOffice or Google Sheets: select dances in the Collection and choose More batch actions ▸ Export as CSV, or export every dance from Settings ▸ General ▸ Backup & restore. Each row holds a dance's details, its figures worded in your dialect and your star rating. Like a shared file, it leaves out authors' private details, your notes on your own figures and custom fields you don't share. A comma inside an author's, interpreter's, tag's or tune's name is written \, so importing the file back keeps the comma in the name (an author's or interpreter's name that holds "and", "with", &, /, + or ;, and a tune name that holds ; or a line break, is still split there), and two custom fields with the same name, or one named like a built-in column such as Title, get distinct column headings (Story, Story (2)) that import back to their own fields.
- You can export your programs as a spreadsheet (CSV): in the Programs list, choose More actions ▸ Export programs as CSV. Each row is one program, with its date, venue name, caller, band, dancer level, pay, notes and dances. It exports the programs the list is showing, archived ones only while Show archived is on. Apart from a backup, it is the one export that includes your pay, and it leaves pay out while Show pay is off; like a shared program, it leaves out the venue's address and contacts and the program's Perform dialect.
- A dance's Export menu now has Show code, which shows the dance as a full-screen QR code with the Caller's Compendium logo in the middle of a short dance's code, and keeps the screen awake while it shows. The code holds the same dance file as Share dance file, with the same private details left out. A dance too long for a code says so and offers the dance file instead.
- You can add a dance someone shows you as a code by pointing your phone's camera app at it and tapping the link: the dance opens in the import review, with nothing added until you commit. You can also paste a dance link into Import.
- Import ▸ Scan a dance code (iPhone, iPad and Android): photograph a dance's QR code from another caller's Show code screen, and the dance opens in the import review, the same as tapping the link in the Camera app. On Android the phone's own camera app takes the photo, so the app asks for no camera permission. The code is read on the device, the photo is deleted as soon as it has been read (on Android, some camera apps also keep their own copy in your gallery), and a code that isn't a dance code is refused, never fetched.
- Import ▸ Dance code from a picture… (every platform): open a dance's QR code from a photo or screenshot you already have, read the same way. On iPhone and iPad it opens your photos, as Add figures from text ▸ From an image… does: the app doesn't ask for access to your photo library and receives only the picture you choose, and a picture kept in the Files app needs saving to Photos first.
- You can keep several program templates, one for each kind of evening you call, in Settings ▸ Defaults ▸ Program defaults ▸ Program templates: add, rename, duplicate, reorder and delete them (with Undo), and choose a Default template or Blank program. The first template you add becomes the default unless you chose Blank program. If you delete your Default template, the first template left in your list takes its place until you choose another, so New program and calendar-import drafts still start from a template; Undo of the delete gives the old default back, unless you have added, duplicated or reordered templates since.
- With two or more templates, New program asks which one to start from, with your Default template first. With one template or none it opens the builder straight away, as before.
- Each template syncs to your other devices as its own setting, so editing two different templates on two devices keeps both edits. Templates wait to sync until every device in the store has a version of the app that knows them.
- A program template can hold a slot rule: Add slot rule gives a slot a label, such as "Easy family opener", and one of your saved searches instead of one dance. A program made from the template starts with a placeholder there, showing the label and marked Placeholder.
- Edit on a slot rule changes its label or its saved search. A rule can't be labelled Break, which marks a break.
- Fill on a placeholder opens the dance picker with the rule's saved search already applied, and the dance you choose fills the slot. A placeholder saved unfilled stays one, on all your synced devices, and offers Fill with the same search later. A placeholder goes into a shared program, the programs CSV, the set list and the PDF as a plain note with its label; the saved search stays with you. Backups keep it, and a backup that holds one needs this version or later to restore.
- If a placeholder's saved search was deleted, can't be opened (saved by a newer version, or damaged), or uses a tag, level or venue that was deleted, Fill shows every dance with a notice saying which and naming what is gone; it never uses part of the search.
- A saved search that a template's slot rule uses can't be deleted; the message names the rule and its template.
- Put a dance exactly where you want it in a program: choose Add a dance before or Add a dance after from a slot's … menu, then pick the dance (or import one from online search). It goes ahead of or after that slot and its alternates, without becoming anyone's alternate, and the next dance you add goes at the end again.
- Settings ▸ Experimental has Event rules, off by default. A rule is a sentence about a program built from one of your saved searches, how many (at most, at least or none) and where (the whole program, before or after the first break, or any two neighboring dances), such as "At most 1 dance matching Becket in any two neighboring dances". Manage rules adds, edits and deletes them (with Undo), and Settings ▸ Program links to it while the feature is on. In the program builder, Rules picks which rules apply to that program, with New rule… at the top; when the program breaks one, a Rules strip names the rule and the dances involved, and those dances are marked. Warnings never stop you saving, performing or exporting, a rule applies to a program only when you pick it there or the program template it starts from carries it, and rules stay out of shared programs, the spreadsheet and the PDF. A saved search a rule uses can't be deleted until no rule uses it. Rules are in your backup, and sync once every device in the store has a version of the app that knows them. Restoring a backup that has no event rules, or one made by a version without them, keeps your rules except those whose saved search the restore removes, and says how many it deleted.
- Event rules (Experimental) can have a nickname, such as "family" or "one petronella": the rule editor's Nickname field, shown as the rule's title above its sentence in Manage rules and in a program's rule picker. With more than eight rules the picker has a search that finds rules by nickname and by the words of their sentence, ignoring capitals and accents; New rule… stays at the top, and when nothing matches it offers to start a rule with what you typed as its nickname. Manage rules can reorder your rules by dragging or with Move up and Move down, and a Rule order setting under Settings ▸ Experimental ▸ Event rules lists the picker's rules in your order or with the ones your programs use most first. Where a dance would break, or breaks, a nicknamed rule, a screen reader reads the rule's sentence after its nickname.
- With the Experimental Event rules feature on, a program template has a Rules row: the same rule picker a program has, with New rule… at the top. A program made from the template, with New program or as a draft a calendar import makes from your Default template, starts with the template's rules, and you can untick them as you would any rule. Changing the template later changes no program already made from it. The Rules row shows a nicknamed rule's sentence beneath its nickname, and marks a rule Needs attention, as Manage rules does, when its saved search was deleted or can't be read, or a newer version of the app made it.
- A rule you delete stays on a template, shown as removed, and isn't added to new programs; Undo of the delete brings it back on the template too. With Event rules off, the Rules row is hidden and new programs get no rules from a template, but the template keeps its rules for when you turn it back on. A program template that carries rules syncs once every device in the store has a version of the app that knows event rules, as well as templates.
- Experimental: turn on Suggest the next dance in Settings ▸ Experimental ▸ Suggestions to add Suggested to the Sort menu of the program builder's dance list. It orders the dances for the end of the program by variety on the matrix, formation balance, the difficulty curve and recent calls at the program's venue, and each dance says why, with Why? listing every reason. It is off by default, and the list still opens in your usual order.
- What suggestions look for, in the same section, sets how much each of those counts (Off, A little or A lot), the shape of the difficulty curve and how far back recent calls go, with Reset to defaults, which offers Undo.
- English dances aren't covered by suggestions yet: they are listed after the ordered dances and say so.
- A dance already in the program, English included, stays in the Suggested list but goes to the very bottom, after the English dances, marked Already in this program.
- Both Suggestions settings are in your backup, and sync to your other devices once every device in the store has a version of the app that knows them.
- Experimental: Suggested now also orders the dances while you add a dance before or after a slot, and in Replace…, for that place in the program: it compares each dance with the dances on both sides (a break between them still separates them), reads the difficulty curve at that point of the evening, and leaves the dance you are replacing out of the comparison.
- A suggestion's reason names the dance it compares with and which side it is on, such as Same partner swing beats as Chorus Jig, after it.
- With both Experimental features Suggestions and Event rules on, the program builder's picker in its Suggested order marks each dance that would break one of the program's rules where the dance will go (at the end, where you are adding before or after a slot, or in the slot you are replacing), with an icon and "Would break:" and the rule, and lists those dances after every other dance. Nothing is hidden, the order without rules shows first while the check runs, and Why? names the rule. With either feature off, no rules on the program, or another sort, the picker lists dances exactly as before.
- Swap a dance in Perform: Adjust program offers Swap this dance for the dance you are calling, and a swap button on each upcoming dance. It is not offered on a dance marked performed, on an alternate whose planned dance is marked performed, on a note, a break or an earlier slot, and swapping an upcoming dance keeps your place.
- The swap sheet opens already searched, with Keep choices taken from the dance: same formation, this level or easier, same type (contra, English or square) in a program that mixes types, not already in tonight's program, and the dance's figures, each with In the same phrase and With what comes before it. A filter hidden in Settings and a free-text figure are not offered. Results change as you go, the slot's alternates are listed first, the dance being swapped is never listed, and More filters shows the same choices in the full search panels.
- A swap keeps the slot's note, guest caller and times and can be undone. The dance swapped in takes the planned slot, so calling history counts it, and the dance swapped out stays as an unmarked alternate, which it does not count: right after the slot, or, when you choose one of the slot's alternates, in that alternate's place. Swapping an alternate shown with Show alternate makes it the planned dance and the old planned dance an alternate, except in a group that starts with a note or a break, where the alternate is swapped in place and stays an alternate.
- If another device changed the program meanwhile so that any change made in Perform's Adjust sheet (a swap, a note, a performed mark) or an Undo would land on the wrong dance, that change is not saved: Perform shows the program as stored, keeping any later change, and says so (on the screen you returned to if Perform has closed), and asks you to make it again if you still want it. An edit in an Adjust sheet that was open meanwhile is put on the program as shown, unless it too would land on the wrong dance, in which case it is not saved and the same message shows.
- For English dances, same formation and the two figure refinements are not offered yet, and the swap sheet says so.
- Settings ▸ Program ▸ Perform mode ▸ Swap a dance chooses which Keep choices start on. It is in your backup, and syncs to your other devices once every device in the store has a version of the app that knows it. If a newer version of the app saved the choices, this version uses its starting choices (all on) and won't overwrite the newer ones; if they can't be read, the screen says so and changes nothing.
- Settings ▸ Experimental ▸ Event rules has Check Perform's Swap this dance, shown while Event rules is on and on by default. With it on and rules on the program, Perform's swap sheet marks each dance that would break one of the program's rules if it took the place of the dance being swapped, with an icon and "Would break:" and the rule, and lists it after the dances that wouldn't, in any order. The dance swapped out counts as the alternate the swap keeps it as, so a petronella can replace the program's one petronella without a marker, and a rule about neighboring dances checks the dances on either side. Your alternates are checked too, and a marked one is listed last among them. Nothing is hidden, a marked dance still swaps in with one tap, and the dances show at once while the check runs. With Event rules or the setting off, or no rules on the program, the swap sheet is as before. The setting is in your backup, and syncs once every device in the store has a version of the app that knows event rules.
- Settings ▸ Experimental ▸ Suggestions has Use in Perform's Swap this dance, shown while Suggest the next dance is on and off by default. With both on, Perform's swap sheet lists its dances after Your alternates in the Suggested order for the place of the dance being swapped (compared with the dances before and after it, leaving out the one being swapped out), with a reason under each. Nothing is left out: the same dances are listed either way, in the usual order until the ranking is ready, and a tap swaps at any time. English dances are listed after the ranked ones, saying suggestions don't cover them yet. The setting is in your backup, and syncs once every device in the store has a version of the app that knows Suggestions.
- Settings ▸ Experimental has Weekends and series, off by default. While it is on, the Programs list's More actions menu offers Select programs: select two or more programs, such as a weekend's dances, and choose Combined view. Its Matrix tab is one matrix across them, each program a block headed by its title and date, in date order (one day's by start time); Introduced here marks a move's first appearance across the set, and the adjacent-dance alert never runs from one program into the next. It prints to PDF with the program headings. Its Repeats tab lists every dance in two or more of the selected programs, with where it appears, and marks a dance that is only an alternate in some. Nothing new is saved. The switch is in your backup, and syncs once every device in the store has a version of the app that knows it.
- A program can now record four optional times for its event: when the dance starts and ends, when the beginner lesson starts, and when you need to arrive at the hall. Set, change or clear each one under More details in the editor, with the time picker. They show on one line on the program's summary, in the clock the time picker uses (24-hour when your device is set to it, otherwise your language's usual form), an end earlier than the start reads as the next day, and you can set them before you know the date.
- When a program is linked to a saved venue with a usual time, the editor shows that time as a hint beside the time fields. It never fills them in or changes the venue.
- The shared set list and the PDF show the start and end times beside the date and the lesson time below it. Arrive by stays off them, but a program file you share keeps it, so a guest caller knows when to arrive.
- When a program has a start or end time, the PDF's venue details leave out the venue's usual time, so the page gives one answer to when the dance runs. The matrix PDF shows the start and end beside its date.
- Restoring an unsaved draft keeps any change another device made to the program's times or linked venue after the draft was saved, for anything you hadn't changed in the draft.
- Exporting a program to your calendar (.ics) now uses its start and end times, so it shows as a timed event instead of all-day, and the event's notes give the lesson and Arrive by times. A program with no start time stays all-day.
- Duplicating a program keeps its times. They sync to your other devices and are kept in backups. An older version of the app won't replace your library with a backup that holds them, and warns when it imports one.
- You can put your programs in your calendar app. A program's Export menu has Add to calendar (.ics) for any program with a date, and the Programs list's More actions menu has Export calendar (.ics), which lists your upcoming programs ticked and, behind Show past programs, earlier ones unticked, and writes them as one file. You choose Save or Share. Each event carries the program's title, date, venue name and status, and a linked venue's time. If a venue has a street address, the app asks first and leaves it out unless you tick Include the venue's address for that export. Contacts, pay and notes are never included. Exporting a program again gives it the same event identity, but calendar apps differ in what they do with a file they have imported before.
- You can import gigs from your online calendar as draft programs. Give the app your calendar's iCal address (From calendar in the Import program menu, or Settings ▸ Program ▸ Calendar ▸ Pull now), choose Fetch events, and pick the events to add. Each draft gets the event's title, date and venue name, your Default template, and your default caller and band; street addresses, descriptions and organiser details are not kept. Events from today up to 6 months ahead are offered (3 or 12 if you prefer, and you can filter by a word in the title); repeating events are read only 30 days ahead. An event you have already imported is not offered again, on any of your devices once they have synced, and Undo moves the drafts you haven't touched to Recently deleted and keeps any you have started filling in. The app reads your calendar only when you ask it to, and your calendar address stays on this device: it is not synced, not put in backups, and removed from diagnostics.
- Settings ▸ Program ▸ Calendar has Import calendar when the app starts, off by default. When on, the app reads your calendar once each time it starts and never at any other time. At startup chooses what it does: Report new events (the default) tells you how many there are and lets you review them, adding nothing; Add them as drafts adds them, with Undo, which moves the untouched drafts to Recently deleted so the next start doesn't add them again. It never changes a program you already have, and only counts events that changed or were canceled. With Device Sync on, it first waits up to 30 seconds for the sync the app runs when it starts, so events another of your devices has already imported and synced aren't added again. If your calendar can't be reached, nothing interrupts you: Settings shows what the last run did, and a quiet notice there after three failures in a row. The README and privacy policy list it beside the automatic update check.
- A calendar import notices when an event you imported has changed or been canceled. Each program you import remembers which calendar it came from, as a scrambled stamp of the address, never the address itself, and an import looks for changes, cancellations and missing events only among programs from the calendar it is reading, so changing the calendar's address, or setting your phone and your laptop to different calendars, leaves the other calendar's programs alone. A changed title, date, location or start and end time is offered in the review, ticked if you haven't touched the draft and unticked if you have, and nothing changes until you choose Import. A canceled event, or one no longer in your calendar, is never deleted or edited: its program is labeled Canceled in your calendar or No longer in your calendar in the Programs list and on its summary, and you can clear the label there. Undo puts back everything an import changed.
- If you don't track pay, turn off Show pay in Settings ▸ Program ▸ Programs to hide the Pay field in the program editor and the pay line on a program's summary. Pay you already entered is kept, and shows again when you turn the setting back on.
- Experimental: a read-only Repertoire page, turned on in Settings ▸ Experimental and opened from the Collection's More actions menu. It shows your most and least called dances, what you have never called, figure frequency by dance type, the authors you call, your formation mix and the dances repeated at each venue, for all time, the last 1, 3 or 6 months, or since a date. Its counts match called ×N, and selecting a row shows those dances in the Collection.
- A Caller's Companion English dance whose Music names meters of different bar lengths, such as "Meter: 3/4 and 6/8", keeps them all as its Meter and counts each bar as 2 beats, and the import review says so.
- Importing from your calendar fills each draft program's start and end times from a timed event, and shows them beside the date in the list before you import, where events on the same day are listed in the order they start. A time your calendar keeps in a time zone is taken as written; a time kept in UTC is shown in your device's time zone, and the review says so. An event imported while you are in another time zone keeps that zone's time. An all-day event gets no times, and the lesson and Arrive by times are never read from an event.
- When a spreadsheet or notes file you import has dances that don't give a type the app reads, the app asks which type they are before you continue.
- Contra dances have a cast figure: up or down the set, or back over the left or right shoulder, with how many places, around whom and where it ends. Dances you import from The Caller's Box now read most of their casts as this figure instead of leaving them as text, with a cast off read as a cast down one place, and "Re-check unrecognized figures" can now recognize most casts in dances you imported earlier.
- When a dance from The Caller's Box says only that one role casts back, the import takes that role's usual shoulder, as it takes a chain's usual hand. Casts you type in, or re-check, keep an unstated shoulder unstated.
- A hand cast is now a figure of its own, a kind of gate. A bare "Hand cast" imported from The Caller's Box reads as one.
- Contra figures can name the threes and fours as their dancers, for triplets, triple minors and four-couple dances. Dances you import from The Caller's Box read "Threes" and "Fours" as those couples, and a single dancer such as "Woman one" as the first robin (in your own dialect's words).
- While an Undo message is showing, Ctrl-Z (Cmd-Z on a Mac) presses its Undo, wherever the keyboard focus is. In a text field it still undoes your typing, and in the dance editor your last edit.
- Traditional square figures: when you edit a dance whose form is Square, the figure picker now offers square calls, such as swing (with or without a balance), promenade, allemande left and right, circle, forward and back, pass through, chain, star, balance, dosido and seesaw, separate, right and left through, lead, face, pass by, pull by, hey, turn alone and shoulder round. Who dances can be the heads or sides, a couple, your corner, opposite or right-hand dancer, and the roles show in your dialect's words. Anything a source leaves out can stay unstated. A line you type as text in a square dance stays as you typed it, because the app can't read square calls from text yet.
- A square dance that holds contra figures, such as one typed as text before this version or imported (imports still read a square dance's lines as contra figures), now shows the note about figures of another form. Those figures are kept and shown as before. A stand still, such as the rows a new dance starts with, isn't counted.
- The Glossary now has a Square list of these calls. They have no written definitions yet.
- A square dance now records what kind of square it is (main part, break or patter), its repeat order (such as heads twice, then sides twice), who the new partner is each time through, and whether it is a singing call. The editor shows these up front for a square, and the dance's page shows each one that is set.
- The dance spreadsheet export (CSV) gains four columns for these, after the Barnes reference, so the columns after it move four places to the right. They are empty for other types of dance, and a shared custom field named like one of them is headed Name (2).
- Importing a square from Caller's Companion reads its repeat order from the SubType, such as "Keeper, H S H S".
- A square dance's formation offers Square, which a new square dance starts on, Circle for a big-circle dance such as a running set, and Other for anything else, instead of the contra formations. Changing a dance's type to square starts it on Square unless its formation is Circle or Other. A square dance imported from Caller's Companion comes in as a square set, a circle when it is danced in a big circle, or Other for a formation such as a hexagon; what Caller's Companion said past "Square" is kept as the formation's description, and a square marked as a circle mixer in a text export stays a mixer.
- A square dance has a Free form switch for patter that follows no phrasing. With it on, the figures get no phrase labels or phrase checks, the phrase structure is hidden but kept, and the figure list shows only the total beats. Patter starts with it on and a main part or break with it off; the dance's page, perform view, prints and text export show a free-form square without phrase headings.
- In a square dance, the editor and the dance's page now warn when a figure runs past the end of a phrase, since a traditional square's calls should fill each phrase exactly. Contra and English dances are not checked this way.
- A square's sequence can take one count for all its calls, as in "forward again and swing the opposite (8)": fill in Beats for all at the top of the sequence and leave the Beats of any call in it empty. It works as an English sequence's Bars for all does, in beats, with the same warnings when the calls' own beats don't fit it.
- A square's right and left through with a full courtesy turn says "with a full turn" in its figure line, and you can search for it by those words. A copy of the call made in the Glossary says it too.
- Settings ▸ About ▸ View licenses now lists CALLERLAB's notice, "Reprinted with permission of CALLERLAB", for the square dance timing the app's default beats follow.
- When you tell the app a Caller's Companion file holds English country dances, a dance typed Square, or with a Square formation, comes across as an English dance in a square set, such as Newcastle; it keeps what Caller's Companion said of its formation and its repeat order, and one in a big circle stays a circle. A formation described only in the caller's own words is a square set when those words start with "Square" or name no other shape (a start such as "improper" is not a shape), so "Sicilian circle; square through to start" stays a Sicilian circle, keeping its words as the description. A dance typed Circle Mixer comes across as a circle marked as a mixer, and one typed Scatter Mixer with a formation described as "Scatter mixer", marked as a mixer.
- Contra dances have a shift figure: one group of dancers, such as the larks or the twos, sidesteps left, right, up or down while the others stay or dance something else. Dances you import from The Caller's Box now read lines such as "Men shift left" as this figure instead of leaving them as text, with a count of places kept as the figure's note, and "Re-check unrecognized figures" can recognize them in dances you imported earlier. A "Shift left" that names no dancers is still read as a slide along the set, where every couple moves.
- A dances spreadsheet you exported comes back in with its composed and interpreted dates, interpreters, mixed level, star rating, Barnes reference and each formation's detail in their own fields, each figure's note on its figure, and a square's kind, repeat order, new partner and singing call and the published sources in the calling notes, under their column names.
- When you map a spreadsheet's columns, Calling notes, with the label is offered for any spreadsheet, and a column named like one of the app's own fields, such as Rating or Composed, starts on that field rather than on a custom field of the same name.
- A dance can now carry other titles it goes by, one per line under More details. The dance page shows them under its title, and searching by Title or All fields finds the dance by any of them.
- An English dance can record where its tune is printed in the Barnes books, book and page in one line, such as BIII p. 92, or NiB when it's not in them. It sits with the meter and key, shows exactly as you typed it on the dance page, its Perform card and printed and shared cards (Auto-convert all discouraged terms leaves a tune named in it, such as Ladies of London, as written), and All fields search finds it. Changing a dance to another type clears it.
- Other titles and the Barnes reference are plain fields in the editor: a word such as "Ladies" in a tune's or dance's name is not struck through as a discouraged term.
- Backups, share files and Device Sync carry both. An older version of the app can't restore a backup that holds them.
- A new Undo prompt setting in Settings ▸ General chooses how long the Undo message stays on screen after you delete or change something: 2, 5, 10 or 15 seconds, or until you close it. It now stays for 10 seconds unless you choose otherwise.
- The Undo message now stays on screen while you point at it with a mouse or move to its Undo button with the keyboard, and starts its time again when you move away.
- Settings ▸ Dialect has Duplicate from another type…, which copies one of your own dialects from another type of dance, such as your contra dialect into English, keeping its name and every word you set in it.
- Each type of dance (contra, English country dance, square) has its own dialects and its own active dialect. Choose the type at the top of Settings ▸ Dialect, and every dance reads in the dialect of its own type. A figure, combination or term of your own reads in the dialect of the type it is made for: in the Glossary, the figure editor and detail, the Custom Figures screen, the program matrix's column for it, and a sync conflict on it; and when you import someone else's figures, the note that a figure's name is already taken checks that dialect. A shorthand, and a walkthrough snippet in Settings or in a sync conflict on it, reads in the dialect of the type of the figure it stands for, and the figure editor shows its fields again in the new dialect when you change the type a figure is made for. A dialect's Move substitutions and Move wording templates offer only your own figures made for its type.
- The new-dance Type setting can be Last used, so a new dance starts as the type of the last new dance you saved.
- Importing a Caller's Companion .USR file asks once whether its dances are English country dances. Yes brings every dance across as an English dance, with its meter and key from the Music field.
- In an English dance, a line that starts with a bar range, such as "1-4 partners set and turn single" or "(5-8) circle left", counts those bars by the dance's meter: 8 beats in 2/2, 12 in 3/2. The bars are the count; a line that also gives a count in beats is kept as written. This applies to typing figures, to Caller's Companion imports, to Re-check unrecognized figures and to Convert English dances. Where the phrases differ in beats per bar, each bar counts by the phrase it falls in, from where the line is placed.
- For an English dance, Interpreted in is a year, beside Interpreted by (under it on a narrow screen or with large text).
- An English (ECD) dialect's editor offers only the built-in English country dance moves. An entry it already holds for a contra move is marked · Contra.
- In the Collection's Advanced search, a Has figure row and a By phrase chip keep a figure's type after you pick it, as in "circle · English (ECD)", so it is not mistaken for contra's figure of the same name.
- English free text, Caller's Companion English imports and Re-check unrecognized figures read more wordings: "Ones pass P by R" is the ones changing places by the right; "Turn single right face P" is a turn single with the note "end facing partners"; passes in brackets after rights and lefts or a circular hey, such as "(PR, NL, PR, NL)" (partner right, neighbor left), name who it starts with and its first side; and "lefts and rights" is read. "Cross and go below", and "cross and go outside below the twos who move up", are a change of places by the right and a cast down one place, with the twos moving up kept as the note.
- English free text, Caller's Companion English imports and Re-check unrecognized figures read callers' wordings as English figures: P and N for partner and neighbor, "First corners trade by right", "Pass P by L", "All Partner Set", "Ones Partner right-hand turn 1.5", "Partner Set Right and Left advancing", "Lines of three go forward and back" and "1s cross and go below". A detail a figure has no option for, such as "forward" in "Turn single right forward", is kept as the figure's note. A Caller's Companion English line that names two figures, each with its own count or bar range, such as "(4) First corners trade by right  (4) Second corners trade by right" or "(1-2) First Corner Set (3-4) First corners right-hand turn half way", comes across as one figure for each count.
- In an English dance, a line with several bar ranges, such as "(5-8) circle left (9-12) circle right", is counted across all of them, and kept as written.
- An English dance imported from Caller's Companion takes its meter only from a real meter in the Music field, not a track number such as "Track 3/4 of CD", and reads "A 3/2 hornpipe" as a hornpipe rather than a tune in A.
- A dance can now record who interpreted it from its original publication, and when, beside its authors and composed date. Interpreters come from the same people list as authors, and backups, share files and Device Sync carry them. An older version of the app can't restore a backup that holds them.
- English dances offer a Longways formation, a longways set of no set number of couples. A Caller's Companion dance read as English that is danced in a Becket formation, and a Becket dance Convert English dances converts, comes across as a longways set described as "Becket" ("Becket CCW" for counterclockwise), still reading a circle "half way" as two places.
- The Collection's filters have Meter and Key sections that offer the meters and keys your dances have, such as 6/8 or D minor.
- Searching a meter, a key or an interpreter's name ignores accents and capitals: emile finds Émile.
- Searching in Author also finds the people who interpreted a dance.
- Settings ▸ General ▸ Import ▸ Convert English dances turns the contra moves of English country dances stored before the app knew English figures into English figures (their English twin, or their words read again as English figures), re-reads their unrecognized lines as English figures, and gives them an English formation. You see what would change in each dance, pick the dances, and confirm first. A move with no clear English meaning, such as a hey, a poussette or a mad robin, stays as it is, and each figure keeps its number of beats.
- Printed cards, PDFs and copied text show an English dance's named phrases the way callers write them, such as AAB (A 4 bars, B 8 bars), with your language's punctuation (full-width in Japanese).
- An English dance's phrases can be named A, B and C, each with its own bars and played once or twice: choose Name the phrases in the dance editor. A=4 played twice and B=8 once labels the figures A1, A2 and B; A, B and C played once each label them A, B and C.
- A Caller's Companion English dance whose sections are labeled A, B and C, with every line counted, comes across with those phrases named and their bars; otherwise one whose meter gives other than two beats a bar gets phrases of that many beats.
- By phrase search offers the phrases your English dances name, such as A, B or C, beside A1, A2, B1 and B2.
- An English dance's shared, copied and printed figures, its warnings and its calling card (Experimental) count in bars, as its page and Perform do.
- A program shows the types of its dances, such as Contra, English (ECD) or both, at the top of its page and on its row in the programs list.
- Chips above the programs list filter it by type: with Only, a chip shows the programs of exactly one mix of types; with Includes, it shows every program that has one type, so Contra also lists programs with both contra and English dances. Searching programs finds them by their types.
- Searching All fields now finds a dance by its meter, its key or the people who interpreted it: type 3/2, D minor or Sharp.
- English Country Dance figures: when you edit a dance whose form is English, the figure picker now offers its own figures, such as set, turn single (including cloverleaf), cast, lead, siding, back-to-back, the heys for three, four and six, contra corners, petronella, pull by, and poussette, pushed or drawn. Who dances can name several groups at once ("twos and threes"), and a figure you pick leaves unstated anything you don't fill in.
- Advanced search can find dances by English figures too. In a Has figure row, in the dance list and in the program builder's dance picker, your own figures are named, offered and found by typing in the dialect of the type each was made for, as the Glossary shows them, while the moves beside them read in contra's dialect. Where two figures of different types share a name, the picker labels each with its type, such as "circle · English (ECD)" or "Hey · Contra", and typing that exact name lists the built-in move first.
- Dances can now be stored in English country dance formations (duple minor, triple minor, a two-couple set, three- to six-couple longways, circle, Sicilian circle and square) and marked improper, and can record the tune's meter and key. Changing a new dance's type to English starts it on Duple minor, and changing a new English dance to contra starts it on Improper when its formation isn't one contra offers; changing a saved dance's type between contra and English keeps what its formation says, as Convert English dances does (Improper becomes Duple minor with Starts improper on, a triplet a three-couple longways set, and back again), a formation both lists have, such as triple minor, is kept, and Undo brings the old formation back. Backups, share files and Device Sync carry them. An older version of the app can't restore a backup that holds them, and a device on an older version skips a synced dance in one of the new formations, with any program or related dance that names it, until it is updated. If that device holds an older copy of the dance, editing it there before that device is updated replaces the newer version on all your devices: see Data / Migrations.
- English country dances are timed in bars: the dance editor takes and shows each figure's length in bars, including half bars where the tune allows them (not in triple time), its running Total and Over by or Under by read in bars wherever they come to whole or half bars, a combination placed in the dance says how many bars it becomes, and the dance's page and Perform show bars too. Bars count by the dance's Meter (two beats a bar in 2/2, 6/8 or 6/4, three in 3/2, 3/4 or 9/4), or by its phrase structure when no meter is given. Typing a Meter such as 3/2 or 4/4, or making a dance that has a Meter English, sets the phrase structure's beats to the bar to match, so a 32-bar dance in 3/2 fits its four 8-bar phrases; a structure whose parts have different beats to the bar is never rewritten. An edit that changes how the figures are counted in bars keeps each figure's length in bars, counted in the bars of the phrase it falls in: a new Meter, a named phrase's Beats per bar, its Bars or whether it plays Once or Twice where the phrases differ in beats to the bar, a phrase structure such as 4*8*3 typed on a dance with no Meter, removing the last named phrase of a dance with no Meter, and Name the phrases on a structure whose parts don't group. A message says so, and its Undo takes back the edit and the counts together. When a count can't keep its bars exactly, no count changes and the message says the figures now read in the new bars.
- An English sequence can take its bars as a whole, as in "A, B and C in bars 1–4": fill in Bars for all, and leave a figure's own bars empty. The editor warns when the figures' bars don't fit.
- The dance editor warns when a dance holds figures of another type than its own, such as English figures in a dance changed to contra.
- The dance editor has fields for the tune's meter and key, and for who interpreted a dance and when. For an English country dance they sit up front, beside the authors and the Composed date, with a Starts improper chip under the formation; for other types of dance they are in More details.
- The Glossary has a choice of Contra or English (ECD) figures, each in its own dialect. Each time you go to it, it shows the type a new dance starts as, until you choose one. Your own figures and terms are listed under the type they were made for, and one you add is made for the type shown. Copying an English figure makes it an English figure of your own.
- Editing an English dialect previews English figures, and editing a square dialect previews square calls, such as a swing of corners and a promenade.
- A sync conflict on your note on an English figure names the figure and shows both versions of the note in your English dialect.
- A program that mixes types of dance names each dance's type in the builder, the program's summary, Perform mode and the set list you copy, share or print, and its matrix (on screen and in the PDF) names each figure's column and each dance's formation details in that type's dialect.
- In a figure of your own made for English, the "other" slot of a group of dancers has a value for four pairs of the groups only English has: the top and the bottom, the ends and the middles, the left file and the right file, and the first and second diagonals. The other groups only English has, such as the couples or the actives, have none. A combination made for English whose parameter is bound to an opposite accepts these groups too.
- On Android, iPhone and iPad, the screen shown when your data is too old to open now offers Share a copy of your data. The copy leaves out what has to stay on your device (unsaved edits, Device Sync settings and the app's own bookkeeping), and the user guide's new section "My data is too old to open on my phone or tablet" walks you through updating it on a computer and restoring it on your phone or tablet. After Back up + reset, the confirmation there offers Share a copy too, in place of a folder you can't open.
- A contra figure's dancers can be the previous or next neighbors' larks or robins, such as "prev larks" and "next robins", worded with your dialect's role terms, and a chain can be by them too. Each is listed straight after its neighbors, and a program's grid counts them in the larks' or robins' column. An older version of the app does not know them: it marks a figure that holds one as invalid, and opening that figure there replaces the value with the default.
- You can turn off the Exit Perform? question in Settings ▸ Program ▸ Perform mode with Confirm before leaving Perform mode, so the close button and Back leave Perform in one tap.
- Shared, copied and printed dance cards now show the year a dance was composed beside its authors, such as "Pat Shaw (1951)", and who interpreted it and when, such as "Interpreted by Cecil Sharp (1916)". This prints with the authors.
- Shared, copied and printed dance cards, and calling cards (Experimental), now show the tune's meter and key and its Barnes reference. A set list shows each dance's meter and key. A new **Meter, key and Barnes** choice in Settings ▸ Defaults turns this on or off. It is on for a new install, and off if you had already changed that list.
- Experimental: calling card layouts have a new `music` block for the meter, key and Barnes reference, and the default layout prints it under the authors.
- You can archive a program you're done with but want to keep: choose Archive from its row's ⋮ menu, or next to Duplicate on its summary or in the builder. It leaves the Programs list without being deleted, still counts in your calling history, and is no longer offered when you add a dance to a program. Search still finds it, marked Archived on screen and to a screen reader, so it can be told from a live program with the same title. Choose Show archived in the Programs ⋮ menu to list archived programs too, and Unarchive to bring one back.
- Archiving syncs to your other devices and is kept in backups. A program you share arrives unarchived.
- Restoring a program from Recently deleted brings it back unarchived, so it shows in your Programs list.
- A Rory O'More can have one role, or the ends of the wave, slide two places across the set while the others slide one: set "two places" in the dance editor, and the line reads "balance & Rory O'More left, robins 2 places". Typing or pasting that line reads it back.
- Dances from The Caller's Box that write the longer slide straight after a wave balance, such as "Slide left, women slide two places" in Leap of Faith, now import it as part of that Rory O'More instead of leaving it as text. A dance imported earlier picks this up when you import it again; "Re-check unrecognized figures" does not join the two lines.
- Every startup error screen now says where to report the problem: Report a bug opens the project's Bug report form on GitHub, and an email link opens a message to compendium@contra.dance.
- A dance's detail view and its Perform card now show the year it was composed beside its authors, such as "Pat Shaw (1951)", and who interpreted it and when on a line of its own, such as "Interpreted by Cecil Sharp (1916)".
- A dance's meter and key now show on its detail view and its Perform card, on one line such as "Meter: 6/8 · Key: G minor".
- A square's forward and back can turn off Go back, for a forward only that reads "forward" and counts 4 beats, as in "forward again and swing".
- A square's promenade has a Direction, counter-clockwise unless you set it to clockwise; only a clockwise promenade says which way it goes.
- With Suggestions on, the reason a dance is suggested ("Same swing beats as the previous dance") names a figure of your own, or an English or square figure, in the dialect of its own type, as its column in the program matrix does. A figure of the app's own that has no type prefix reads in the type of the program's dances when they are all one type.
- An English figure's Who is a drop-down list: the field reads the dancers you picked, in order, and opening it shows every group with a checkbox and a search box.

### Changed

- If the published-collection catalog's signature doesn't match a key the app trusts, the message now says it could not be verified and suggests updating the app if it keeps happening, instead of calling it temporarily unavailable.
- Themes have their own screen. Settings ▸ Appearance now shows a single Theme row naming the theme you're using, so the rest of Appearance no longer sits below several screens of theme cards. Tap it to see the themes grouped as before, with your custom themes after them and a floating + Custom theme button to make a new one.
- A figure of your own made for English no longer offers the two groups only contra has, third corners and opposites; an English figure that already holds one of those needs repair.
- A combination made for English lists English's groups, such as the ends or the top, not contra's, when you choose the value of a group-of-dancers parameter that fills no slot, in a dance or a shorthand. A parameter that fills a slot takes that slot's own groups, as before, and no combination's figures change.
- Settings has a new Collection section, after General. The Dances settings (Ignore leading articles when sorting, Capitalize figures, and the Tags, Authors and Sources managers) moved there from General, above the new Saved searches list.
- A single file promenade along the set always shows which way it goes, for example "single file promenade counterclockwise along", and that wording reads back as the same promenade when you type it in.
- Caller's Box dances read the hand-holds written on a "form long wave" line, like "(P2L, P3R, women face in)", the same way as on the balance after it. A balance that names different holds than its forming line stays as text.
- "Balance long wave for all in center" after a Caller's Box "form long wave" now keeps both lines as text, instead of showing a long wave in the center that only some dancers form.
- Dances imported from The Caller's Box keep more of what they say. An allemande that offers a choice of amounts, like "(1 or 2)", now takes the first amount and notes that either works, instead of showing 1½. "Single file promenade counterclockwise around the major set to N2" is now a single file promenade to your next neighbors, not a three-place circle.
- A Caller's Box "form long wave" now reads as long waves along the sides of the set; "form long wave in center" is still the long wave in the center. The balance that follows it becomes part of the same figure, even when it starts the next part of the dance, and keeps whom each dancer holds by each hand and who faces in, for example "next neighbor by the right, neighbor by the left, robins facing in". Typing "form long wave" after another figure on the same line reads the same way.
- Long waves have a second hand-hold, "whom2": the pair each dancer holds by the other hand. When a dance does not say who faces in, long waves now show no facing rather than a made-up one.
- In the program builder's add-dance list, the Called and Not called filters and the Last called sort no longer count the program you are building as calling history.
- In Replace…, the Called and Not called filters and the Last called sort no longer count the program you are building as calling history, as in the add-dance list.
- Settings ▸ Program ▸ Sharing's "Include date and venue" switch is now "Include date, times and venue", and also covers the start, end and lesson times.
- The privacy policy has changed. In this release it says that on iPhone and iPad the app can ask to use your camera, that a picture you choose with From an image… or Dance code from a picture… is read on your device and never uploaded, lists the calendar import beside the update check and says that a program imported from your calendar keeps a scrambled stamp of the calendar's address, never the address itself, and says that a calendar (.ics) export includes a venue's address when you tick that option. The website's copy now also says, as the store copy did, that a backup file's checksum catches accidental damage but is not encryption. It now also says that your device's own backup can copy the app's data: Android's backup to your Google account and its transfer to a new phone, or on iPhone and iPad an iCloud or computer backup and moving to a new device. That copy includes what the app's own backup file leaves out, such as your calendar address, your Device Sync settings and edits you haven't saved.
- The user guide's Backup & portability page has a new section, Your device's own backup, on what that copy holds and where it is set.
- When part of the app hits an unexpected error, its message now says the diagnostics log is one the app never sends anywhere, instead of one that never leaves your device, since your device's own backup can copy it.
- The About screen has a new tagline, "Your caller's box, in the palm of your hand", translated into every supported language, and the Linux launcher uses it too.
- The About screen shows the full version, including a beta suffix, once under the app name. It is no longer repeated in the line at the bottom or on the licenses page.
- The status line under Check for updates now shows the full version, including a beta suffix, like the About screen does.
- The licence is now written "AGPL-3.0-only" everywhere in the app, including the licenses page and the Windows and macOS app details.
- In the Collection, the Filters, By phrase and Advanced buttons and the count of matching dances now stay at the top of the list as you scroll, and opening one of them from far down the list scrolls back to show it.
- The dance editor gets you to the figures sooner. A dance's credits, type, formation, progression, rating, phrases, meter and key now sit in one panel, Credits, formation and music, that folds to a short summary. It starts folded when you edit a dance and when you start one on a phone, and open when you start one on a wider screen. Inside it, fields sit side by side where there is room, and Starts improper and Mixer are chips you tap on and off.
- On a tablet or computer, a dance's title bar keeps a labelled Perform button, Share and Add to program; the dialect choice, Duplicate, Re-import and Delete move into the ⋮ menu, with Delete last.
- The Progression and Rating fields now stack on a phone so the five rating stars stay on one line.
- A program's status (Draft, Finalized, Performed) now appears as a plain line under its title instead of a button-like chip.
- On a phone the theme gallery shows two columns of theme cards (one column at larger text sizes), and the default themes are listed Light, Dark, Soft dark, High contrast.
- Difficulty levels, custom-field choices and matrix columns now have Move up and Move down buttons beside each item, as well as drag handles.
- A figure you have cut stays at full strength and is marked with a dashed outline and a Cut label instead of fading.
- Small icon buttons on program slots, figure rows and the program matrix, and the bold and underline buttons for notes, are now full-size touch targets on phones and tablets, and the matrix's hide-column eye is no longer faded.
- Dance and program rows share one title style, and dropdown values in the dance and program editors use the same weight as typed text.
- The search box in the Add a dance picker is labelled Find a dance, so the label is no longer cut off on a phone.
- One set of names throughout the app: Custom Figures for your own figures, Perform mode for the calling view, and "library" (your dances, programs and settings) versus "collection" (your dances only). The Settings header over tags, authors and sources is now Dances, and the Program header "Performance" is now Perform mode.
- Error messages now say what happened, whether your work is safe where the app can tell, and what to do next, in plain words with no HTTP codes, ids or byte counts in the main sentence. "Retry" is "Try again" everywhere.
- Buttons that defer or hide something now read Not now, Cancel or Dismiss instead of Later, Decide later or Skip, menu paths use one arrow, and required fields no longer carry an asterisk.
- The startup screen for data that is too old to open now leads, on Windows, macOS and Linux, with a button to the release that can update it, with the two reset options below it under "Start fresh instead".
- The program editor explains "Slots" and the dance editor explains "Hook" with a line of help.
- Saving a custom field no longer can show raw developer text in an error.
- On a new dance, the keyboard's Next key in the Title field now takes you straight to the figures, ready to type the first move, instead of closing the keyboard. On a dance you're editing, or a new one whose figures are all set, the key reads Done.
- Deleting a venue, custom field, shorthand, dialect, custom theme, walkthrough snippet or matrix column now happens at once and offers Undo, like deleting a dance, instead of asking first with no way back.
- Confirm before delete now covers every delete you can undo, including tags, authors and sources, not only dances and programs.
- A delete that can't be undone, such as permanently deleting from Recently deleted or deleting one of your own Glossary entries, always asks first and says "This can't be undone."
- Confirmations that remove, reset, replace or discard something now use the red delete-style button, and the one that replaces an existing dance from Import and edit says Replace instead of Continue.
- After this update, English and square dances start in Larks/Robins until you choose a dialect for them in Settings ▸ Dialect or copy one of yours across with Duplicate from another type…. Your contra dialect is unchanged.
- Re-importing a dance takes its dance form along with its figures, so a Caller's Companion dance first imported as contra and re-imported as English becomes English, and takes the file's meter and key if it had none. When a re-import from the dance's page changes its form, the preview says so at the top, and names the Barnes reference and Starts improper mark that an English dance loses when it becomes a contra dance.
- For an English dance, Composed is now just a year, beside Authors (under them on a narrow screen or with large text). A month and day it already holds are no longer shown, and are removed when you next edit the year.
- The re-import warnings in the import review say that re-importing can change a dance's form. A row set to Re-import onto says when the re-import changes that dance's form and names what that removes, its Barnes reference or Starts improper mark, and the note above Import counts those dances.
- A combination made for English dances offers English figures, can be saved with them, shows in the Glossary as usable, and can be picked in English dances and given a shorthand. An English figure's Who can't come from one of the combination's parameters yet.
- The Glossary marks an English figure of yours Rename needed when one of the app's English figures has its name, as the editor warns, instead of offering to switch it to a contra figure of that name.
- Typing a figure line into an English country dance now reads it as English figures, such as "1st corners set and turn single" or "Right hands across and back by the left", instead of as contra moves. A line it can't read exactly is kept as you typed it.
- A Caller's Companion dance whose Type is English now imports as an English country dance figure by figure, and a Duple Proper or Duple Improper formation becomes a duple minor, proper or improper.
- Re-check unrecognized figures reads an English country dance's unrecognized lines as English figures.
- "Gentleman" and "gentlemen" in an imported or typed figure are now read as the first role, like "gents", and shown in your dialect's words.
- The figure picker in an English dance offers only English figures: it no longer offers contra figures such as the swing. A figure a dance already holds from another type is kept as it is.
- Printed cards, PDFs and copied text put your language's punctuation between a label and its value: a full-width colon in Japanese (フレーズ：AAB) and a no-break space before the colon in French (Formation : …).
- The drop-down fields in editors, dialogs and the Collection's search now look like the text fields beside them, and in High contrast the lists they open have an outline like other menus.
- Drop-down fields with a long list (a dozen entries or more) or one you add to (your dialects, tags, difficulty levels, custom fields and their options, figures) let you type to narrow the list.
- German now addresses you as “du” everywhere, including the camera permission prompt on iPhone and iPad, and Dutch as “je”; screens no longer switch between the formal and informal form part-way through.
- A break in a program now reads in your language (“Pause” in German, French and Danish, “Pauze” in Dutch, “ブレイク” in Japanese) in the program builder, Perform and printed or shared set lists, and pasting a set list into **From title list** reads that word in any of the app’s languages as a break when it is alone on its line, so a set list you shared or printed in your language pastes back with its break. It is still stored as “Break”, so programs, backups, sync and data exports are unchanged.
- Translations use one word for each thing: calling a dance is “callen” in German and Dutch, and slots, beats, levels, formations, custom fields, tags and dance types each keep one name in Danish, German, French, Dutch and Japanese. French uses one kind of apostrophe, and several misspellings and grammar slips in German, Dutch and Danish are fixed.
- In Japanese, more lists and sentences shown on screen use Japanese punctuation instead of an English comma or a space, such as a dance's author line and sync conflict details.
- The app now opens on its own light or dark background with the Caller's Compendium mark on iPhone, iPad and Android 11 and earlier, and on a matching background on Mac, instead of a blank white or black screen. On Android 12 and later it opens on the dark brand colour behind the app icon.
- The brand mark now appears on the startup screens and on the empty Programs list.
- The user guide's footer link to the licence now reads "License (AGPL-3.0-only)", matching how the app names it.
- Authors and Tags in the dance editor are now drop-down lists, as Interpreted by is: the field reads the chosen names, and a screen reader reads an empty one as "Choose…"; opening it shows everyone with a checkbox, a search box, a Create row for a new name, and a pencil to edit a person's details. The row of removable chips is gone.
- Pass by and pass through are now one figure. Both stay in the figure picker under their own names, and a new “Pass type” choice under More options switches a figure between them. Either can now say who passes and in which direction: a pass through can be “neighbor pass through across”, and a pass by can state a direction. Your existing figures read exactly as before.
- When you add a pass by or pass through to a dance, choose who passes and the direction before saving; the figure tells you if either is still empty. Figures you saved earlier, or imported, keep any value they leave unstated.
- Importing from The Caller's Box now keeps the dancer its pass-through lines name: “Pass through along (NR)” becomes neighbors passing right shoulders. Re-importing a dance you imported before offers those pass throughs as a variation, because the new import says more than the saved figure.
- In program Perform, the footer labels its two clocks Program and Slot, and the program title wraps onto a second line instead of being cut short on a phone.
- Perform's footer stops growing at twice its normal size when you use a very large device text size, leaving more room for the card.
- Dances by Rachel ("Rae") Fifer are now always shown, performed, printed and shared with the role terms larks and robins, as she has asked the dance community, whatever role terms your dialect uses, including each dance's formation details in a program's matrix, and however her credit is stored: family name first ("Fifer, Rachel"), with a year, or shared with someone else ("Bob Smith & Rae Fifer"). On her dances, a move name or wording of your own dialect that uses a gendered role word such as "ladies" or "gents" is left out too, and that move reads in the app's own wording (a "ladies chain" reads as the app's chain). The rest of your dialect still applies and is not changed, every other dance still uses it as you wrote it, and the dance's page says when your role terms are set aside.
- Replace… no longer lists the dance the slot already shows, since picking it would change nothing. A second Replace… in the same dialog leaves out your earlier pick and offers the saved dance again.
- On a wide window, a dance's detail page, the dance editor, Settings and the user guide fill the window again, left-aligned, instead of sitting in a centred column with empty margins.
- In High contrast, the lists that open from the small drop-downs at the end of a row in Settings, and from the drop-downs in the dialect editor, import and advanced search, now have an outline like other menus.
- In the dialect editor, the lists for adding a move to rename or reword let you type to narrow them, as other long lists do.
- A figure's detail drop-downs (direction, hand, who and the like) are now as wide as their longest choice, so a choice such as "counterclockwise" is shown in full. With large text on a narrow screen the field takes the whole line, and its clear button moves underneath it.
- With text larger than twice the default size, a Settings row's drop-down sits on its own line under the row's label, even on a wide screen.
- In the dance editor, the Title field no longer strikes through a word such as "Gypsy" as a discouraged term: a title names the dance, and it still shows everywhere as you typed it.
- Times the app stamps itself, such as when a draft was saved, when sync last ran or when a version changed, now follow your device's 24-hour clock setting, as program times do.
- The dance and program editors now have Save at the end of the top bar, as every other editor does, instead of a floating button that covered the form. On a phone it shows as a check mark.
- An empty Collection, Programs list, venues list or custom fields list, and the Collection's first-run card, show their own New button without a second floating one below it; sort controls appear once there is something to sort.
- The Custom Figures and Figure shorthands screens now add a new entry with a floating button at the bottom of the screen, like the other managers, once they have one.
- A figure's next neighbors are now worded "second neighbors" ("second neighbor swing"), to match the third and fourth neighbors, in the figure list, the dialect editor, the pickers and the search filters. The previous neighbors are still "prev neighbors". Nothing stored changes, a dialect word you set for them still wins, and typing "next neighbor" or "second neighbor" in a figure or a wording condition still means the same dancers.
- A sequence must now fit the phrase it starts in, not the longest phrase of the dance. In a dance whose phrases differ in length, such as an A of 4 bars and a B of 8, a sequence in A that is longer than A is flagged, Group with next as sequence and Add next figure stop at A's length, and an import from The Caller's Box groups a named block into a sequence only if it fits its own phrase. A sequence may still start partway through a phrase and run over its end, as long as it is no longer than that phrase.
- When you share or copy a set list with its figures, each dance's figures no longer show their beats, and each phrase label, such as A2, sits on a line of its own above the figures that start in that phrase. A single dance's shared or copied card still puts the phrase label and count beside every figure.
- Empty screens now look and read the same, and say how to add the first item or where entries come from: Custom fields, Shorthands, Saved snippets, Tags, Authors, Sources, Other devices, the program matrix and the Upgrade figures screen. Screen readers announce the heading.
- When a screen can't load, it now shows the same message with a Try again button everywhere, including the Collection, Programs, Venues, Custom fields, Recently deleted, Sync review, the import screens and the online preview. A dance or program that no longer exists offers Back where there is somewhere to go back to, instead of leaving you on a bare message.
- The "Select a program" pane now carries the small Caller's Compendium mark, as the "Select a dance" pane already did.
- The side navigation rail now appears from a window 720 pixels wide instead of 900, so a tablet in portrait (an 11-inch iPad, for one) and most phones turned on their side get the rail instead of a bottom bar. List and detail still sit side by side from 900 pixels. Switching between the bar and the rail keeps your place on every tab, such as the Collection's search, filters and scroll.
- Every screen now changes layout at the same widths. Between 720 and 900 pixels, Settings shows its list of sections and opens each one as its own page, like Collection and Programs, instead of being the only screen with two panes. The program builder and the calling-card layout editor show their second pane from 900 pixels, where they used to start at 820 and 840.
- On a phone held upright, the Collection no longer has a second search button at the top that searched dances and programs together: its own search box is its search. The search button at the top of Programs now finds programs only. With a keyboard attached, Ctrl-K (Cmd-K) still searches both.
- On a wide screen, Settings now opens on General, the first section, instead of Appearance. Its list of sections is now as wide as the longest section name, up to a limit, so names don't wrap at normal text sizes, and a word is never broken across lines; with very large text, Settings opens each section as its own page instead.
- On a phone in landscape, the labelled floating buttons, such as New dance and Edit, now show just their icon so they don't cover the list's buttons. Touch and hold one to see its name.
- The rail's Search and Guide buttons now look like the other rail destinations, with a pill that fills only while Guide is open, instead of always-coloured circles.
- On an iPad or Android tablet, the rail's Search button shows its ⌘K or Ctrl K hint only once you have typed a letter, or pressed Tab, Control, Command or Alt, on a hardware keyboard, rather than when there is no key to press.
- The program matrix now grows its rows and column headers with your system text size, and you can press and hold a clipped dance title or move name to read it in full. The hide-column button now sits above the move name instead of over it, so column headers are taller.
- On phones and tablets, dropdowns and the small buttons in the figure parameter editors, the figure-of-your-own and compound-figure editors, and tappable tag chips in the Collection list are now full-size touch targets.
- After Move up or Move down in the difficulty levels, custom-field choices and matrix columns lists, a screen reader announces the item's new position.
- Spacing, corner radii and font weights across the app now come from shared values. A few paddings moved by up to 4 px to the nearest step (Programs rows, and Collection rows on desktop, are 4 px taller; on phones and tablets Collection rows are taller still, because the row and its tag chips are now full-size touch targets), and the few bits of text that asked for a semi-bold weight the body font does not include now ask for the bold weight it was drawn with.
- A line typed with Free-text entry in a square dance, and a square's unrecognized imported figure that Re-check unrecognized figures re-reads, are no longer turned into contra figures. The app can't read square calls from text yet, so such a line stays as typed until it can.
- Dances you import from The Caller's Box read four more kinds of line as figures instead of text: "Hey 1/8 (WR)" is the robins passing by the right shoulder; "As couples, neighbor do si do" is a neighbor do si do, noted as danced as couples; "Partner Jersey twirl" is a California twirl, noted as a Jersey twirl; and a double slice that goes forward to one neighbor and back to the next is a slice with a diagonal return. A figure you type as "As couples, neighbor do si do" or "Partner Jersey twirl" is read the same way.
- In a Caller's Box dance that forms a wave on one line ("…; form wave of four" or "Pass the ocean"), then balances it with a line such as "Balance wave of four (NR,WL)" and slides, the balance and slide now import as a Rory O'More after the wave, as they already did without the forming line. A two-place slide there ("Slide right, men slide two places") no longer stays as text. A dance imported earlier picks this up when you import it again.
- Dances you import from The Caller's Box read two more kinds of line as figures instead of text: "Men go forward" followed by "Men bring back partner" is one give and take, and "Men balance long wave in center" on its own line is a balance, noted as in a long wave in the center.
- When you import a dance from The Caller's Box, a hey whose last pass is marked "~" (a partial last pass) now keeps that as the note "last pass partial" instead of dropping it.
- Dances you import from The Caller's Box read a neighbor number before the men or the women as a figure instead of text. When two men or two women do the figure together, it names which pair meets: "N2 Men allemande left 3/4" is the next larks (in your dialect's words) allemanding, and "N0 Women swing" the previous robins swinging. When the men or women act by themselves, such as "N2 Men turn alone", it is all the larks, and the number is kept as a note. When the figure is done with a neighbor, the number names the neighbor: "N2 Men roll away neighbor" has the larks roll away their next neighbors. Otherwise, such as "N3 Men allemande" or a figure done with partners, the number is kept as a note. A figure that ends in the number instead, such as "Men allemande left 3/4 [with N2]", reads the same way.
- Dances you import from The Caller's Box read a hey whose passes name same-role neighbors (SRN) as a hey, and keep "with hands" or a trailing "[with N1]" on a hey as a note instead of leaving the line as text.
- Dances you import from The Caller's Box read "Pass the ocean (to wave of four (NR,WL))" as a pass the ocean into that wave.
- Dances you import from The Caller's Box keep the neighbour number on a right and left through: "Right and left through with neighbor N2" now carries the note "with N2" instead of losing it.
- In a dance imported from The Caller's Box, "form long wave" followed by "Men balance long wave in center" is now one figure: the men form a long wave in the center and balance it. Before, the balance stayed as text.
- More shift and slide lines from The Caller's Box now import as figures instead of text. "Men shift right to next man's position" and "Women shift right one step" become a shift, and "Shift left to N2" and "Shift left with neighbor" become a slide along the set, each keeping the destination as the figure's note. "Re-check unrecognized figures" reads these lines in dances imported earlier, one line at a time, so a slide written straight after a wave balance is joined into a Rory O'More only when you import the dance again.
- "Men slide right (past M)" straight after a wave balance in a Caller's Box dance now imports as a Rory O'More danced by the men alone. A dance imported earlier picks this up when you import it again.
- "Turn around" is read as turn alone wherever you type or import a figure: "Women turn around" is the robins turning alone. In dances you import from The Caller's Box, a "; women turn around" after another figure is now a figure of its own instead of a note on that figure. A "[with N2]" at the end of such a line after a star ("Star right 1; women turn around [with N2]") stays with the star, whether you import it or type it. A dancer after the words ("turn around your partner") is who is turned around, so that line stays as text.
- Dances you import from The Caller's Box read "N2 Women chain" as the next robins chaining, and "N2 Men chain" as the next larks, instead of as text.
- Dances you import from The Caller's Box read "N2 Men roll away prev neighbor" as the larks rolling away their previous neighbors, noted "N2 larks".
- When a Caller's Box dance forms a wave at the end of one phrase and balances it at the start of the next, as in “Partner seesaw 1 & 1/4; form wave of four” then “Balance wave of four (PL,WR)”, the imported wave now keeps the hands the balance names. Before, they were lost when a slide followed the balance.
- Cards, bottom sheets, menus, dialogs and text fields now sit on their own shades of the background in every built-in and gallery theme, instead of blending into it; in High contrast, bottom sheets and popup menus also get an outline, as cards and dialogs already did.
- Text and icons drawn in a theme's accent colours, secondary text, the Undo button on a snackbar, and the borders of text fields and chips now meet WCAG AA contrast on the background, cards, menus, dialogs and text fields in every built-in and gallery theme.
- Set-list colour coding uses its brighter tints on every dark theme, not only High contrast, so the row accents stay visible on a dark background.
- Status chips draw their border at full strength, so it stands out from the background.
- To meet those contrast targets, some gallery themes' accent colours are now noticeably darker (on light themes) or lighter (on dark themes), and on several light themes buttons and chips filled with a secondary or tertiary accent now carry white text instead of black. Each colour keeps its hue.
- When you move through the app with the keyboard, the focused control now gets a solid outline just outside it, including list rows, navigation items, checkboxes, switches and radio buttons.
- With Reduce motion on, screens, dialogs, date pickers and bottom sheets appear at once instead of animating in, and expanding sections open without animating. On iPhone and iPad you can still swipe from the edge to go back.
- Screen titles now sit at the left of the title bar on every platform and are set in the app's display typeface, as are dialog titles and the titles of empty screens; the title bar no longer changes colour when content scrolls under it.
- Menus, bottom sheets, tooltips, segmented buttons, expanding sections and the add button now share the app's rounded corners; in High contrast, segmented buttons, expanding sections, the add button, icon buttons, suggestion lists and the date and time pickers are outlined like cards and dialogs, and a rule separates the title bar from the page.
- Lines like “Women walk forward to N2” and “Men walk forward; form wave of four with shadow” now read as a pass through, with who walks kept in the figure's note, instead of as plain text. This covers importing from The Caller's Box and typing a line in the dance editor, where you then choose who passes as for any new pass. A line with words between “walk forward” and where it goes, such as “on side”, stays as text.

### Fixed

- In a combined view's Matrix tab (an experimental feature), a program's heading now takes up to two lines, so two sessions of a weekend whose titles start the same way keep their dates in view; a heading still too long can be touched and held to read it whole.
- A web address that names this device or the local network in another form, such as 2130706433, 0x7f.0.0.1, 0177.0.0.1 or 127.1, is now refused for an import or a calendar address, as 127.0.0.1 already was.
- A dance or program file, spreadsheet, calendar file or backup handed to the share sheet is now deleted the next time you share one of these files or start the app, instead of staying in the app's temporary folder; on Android that includes the copy the share sheet is given. On iPhone, iPad and Android, the copy the file picker makes of a file you import or restore is deleted once it has been read.
- Exporting a large collection as a spreadsheet no longer freezes the app while the sheet is made: a progress dialog shows until it is ready, and a second tap on the export button while one is being made is ignored.
- The scrubbed diagnostics export now also removes a dance's formation detail and link addresses, the Starting program's slot text, the default caller and band names, and the Device Sync ID. It also removes the details this release adds: a dance's other titles, meter, key, Barnes reference and square details, event rules' nicknames, saved searches' names, search text, tunes and field values, program templates' names and slot text, and the calendar title filter.
- A diagnostics log handed to the share sheet on a phone or tablet is now deleted the next time you share a file or start the app, like other shared files, instead of staying in the app's temporary folder. Logs shared by earlier versions are deleted at the next start.
- On an iPad or Android tablet, a hardware keyboard you used is no longer assumed for good: once you leave the app and come back, Settings ▸ Appearance ▸ Theme no longer puts the cursor in its search box (raising the on-screen keyboard), and the rail's Search button hides its ⌘K or Ctrl K hint, until you press a letter, Tab, Control, Command or Alt on a keyboard again.
- A second tap on Export programs as CSV while the spreadsheet is being made is ignored, instead of making it twice.
- Renaming or merging a tag, author or source keeps its Undo when another Undo message replaces its own, as deleting one does; the new message then says "Undo also reverses 1 earlier change."
- On a wide screen showing two panes, an Undo message in a pane for something nothing else can bring back now comes back when the window narrows to one pane, instead of going with the pane.
- A message the app shows right after taking an Undo message away, such as one saying an Undo failed, is no longer held behind that Undo when it comes back, as long as no other message is ahead of the Undo.
- The message about events added from your calendar when the app starts now waits while you are in Perform mode, and shows once you leave it.
- Deleting a venue, custom field, tag, author, source, difficulty level, shorthand, dialect, custom theme, walkthrough snippet, matrix column, program template, event rule or saved search and then doing something else that offers Undo no longer loses the first delete's Undo: the new message says "Undo also reverses 1 earlier change.", and its Undo puts both back. If the app takes that message away itself, the delete's Undo comes back after whatever message shows then.
- The message the startup calendar import shows now waits until a message already on screen has gone, instead of replacing it and taking away the Undo of something you had just deleted.
- Undoing Mark all performed in the program editor after another edit no longer turns a slot for a permanently deleted dance into a plain note.
- With a keyboard, Tab no longer moves into the hidden fields of a collapsed "More details" section in the Dance editor and the Program builder, where the focus ring could not be seen.
- A filter you chose no longer goes on narrowing the list out of sight once no dance has that value: the Filters panel keeps it as a selected chip you can remove, even when the whole section would otherwise be hidden, and a level, author or source that has since been deleted reads Not in your library. A By phrase pick in a phrase no dance has any more keeps its row too, and an Advanced Has tag row keeps its tag instead of silently dropping it.
- With the Tags filter hidden in Settings, an Untagged choice is no longer left narrowing the list out of sight: the section shows while it holds Untagged, and hiding Tags clears it.
- Typing a number into a custom number filter, such as a lone minus sign or the first bound of Between, no longer clears what you typed; Clear all still empties it.
- A dance imported from The Caller's Box whose phrase structure has a note after it, like "4*4*3 (slip jig)", now keeps that structure instead of the standard four phrases of 16 beats, and the note is added to the dance's notes. A dance you already imported keeps the structure it was imported with.
- After you update one device and it syncs again right away, your other devices now pick up that it supports the newest sync features, so data that was being held back (event rules, for example) is no longer left waiting.
- A Caller's Box import now reads a line that says "pass by", such as "role1s pass by" or the app's own "larks pass by right shoulders", as a pass by instead of keeping it as text. Other imports and Re-check unrecognized figures now also read "pass by" with no dancer named, or after a single dancer word such as "neighbor", "partner" or "shadow".
- A side written straight after "pass by", as in "neighbors pass by left" or "pass by L", is now the shoulder the dancers pass. Before, the figure kept the right shoulder and showed the side as a note. A line with more words after the side, such as "ones pass by left hand" or "neighbors pass by L in front", now stays as you wrote it rather than becoming a pass by with a note.
- A pass by or trade by line with a side right after the move that the app can't read as the shoulder, such as "neighbors pass by along left", "neighbors pass by on the left" or "ladles trade by L", now stays as you wrote it. Before, it became a pass by with the right shoulder and the side in a note.
- When you export an English dance as text or a spreadsheet, two figures called with one count share a line, as a contra dance's do, so importing the file again keeps them sharing that count.
- When you export a free-form square, two figures called with one count share a line too, unless that line would be the dance's only one, so importing the file again keeps them sharing that count.
- When you export dances as text or a spreadsheet, two figures called with one count (such as "partner swing; cast down" for 8 beats) share a line, so importing the file again keeps them sharing that count in the program matrix.
- When you paste a contra dance copied from the app's own dance card in English into Add figures from text, each line's count is kept as the card meant it, shared by two figures written on one line, and a progression mark at the end of a line is kept.
- When you export dances as a spreadsheet, an English dance whose phrases differ in meter has its figure counts written in beats, so importing the file again keeps them.
- When you import a spreadsheet or notes document, an English dance's count in bars, such as "(2 bars)", is read as that many bars of the meter its row's Meter column states, such as 3/4, instead of being ignored.
- When you import a spreadsheet or notes document, a line that starts with a numbered dancer, such as "N2 swing", keeps the dancer instead of reading it as a phrase label, and a one-line cell no longer splits a figure at a ";" inside brackets, such as a hey's "(PR;WL;NR;ML)".
- A shorthand seeded from a Caller's Companion insert button that calls two figures with one count (such as "partner swing; cast down" for 8 beats) now inserts them with that count between them, instead of adding the second figure's own count on top.
- When you import a spreadsheet or notes document, a line that gives each of its `;` figures its own count (such as "Partner swing (4 beats); cast down (4 beats)") keeps every count, in your sheet's own word for beats too.
- The program matrix's exact-beat check now places a figure that takes no beats of its own, such as "cast down" after "Partner swing;", at the end of the figure before it, so at a phrase line it agrees with the phrase check: it no longer flags a neighbour's figure that starts just after it, and does flag one that ends there.
- A dance shared or copied as text, and each dance card in a set list shared with figures, now gives its type (Type: English (ECD)) above its formation, so importing the text again brings back an English dance or a square rather than a contra.
- An imported dance that doesn't give its type is English when its formation is one only English dances use, such as Duple minor, or is marked improper.
- An imported dance that doesn't give its type, made English by your answer to that question, comes in with the English formation its contra one names, such as a duple minor, improper for Improper, as other imports do. A dance whose Type column says English keeps its formation as written.
- A spreadsheet's Type of English is read as an English dance, as ECD already was.
- When you import a spreadsheet, an English dance's figures, such as "partners set" or "turn single", come in as English figures instead of unrecognized ones.
- When you import a spreadsheet or notes document, figures worded in your active dialect, as the app's export writes them (such as "follows chain" in Leads/Follows), are read. In a spreadsheet, a named phrase's label on its own, such as "B", is left out of the figure.
- When you import a dance from Caller's Box, Caller's Companion, a spreadsheet or a notes document, and a line calls two figures with one count (such as "(8) Partner swing; cast down"), the program matrix no longer places the figures after that line too late, so your phrase labels and same-figure collision checks match the dance. A dance you imported before this change keeps the old placement until you import it again.
- With the stage theme on in Perform, the keyboard focus outline is now the stage's own bright yellow in Perform and in its dialogs and sheets. With a light app theme it could be faint, or with a dark accent almost invisible, on the dark stage.
- The keyboard focus outline round an Undo message's buttons is now drawn in the message's own accent color. In every theme it used to be hard to see against the message's background.
- An Undo message no longer runs out while you're tabbing toward it: each key you press starts its time again.
- Notes imported from The Caller's Box that name numbered neighbours now use its own words, such as "with N2", instead of an internal name such as "with nextNeighbors".
- On Android, iPhone and iPad, a new phone or tablet set up from a device backup of another one (Android backup or phone-to-phone transfer, an iCloud or computer backup, or iPhone-to-iPhone transfer) no longer syncs as the device it was copied from. The app now notices the restored copy, turns Device Sync off and says why; turn it back on under Settings ▸ Experimental ▸ Device Sync and the new device syncs as a device of its own. This works for backups made by this version or later.
- On a narrow phone with large text, the dance editor's figure list no longer runs off the edge: the beat count warning and the Add figure button wrap, and a figure's beats move below its text when they don't fit beside it.
- Saving a dance whose Title is empty, or whose phrase structure doesn't read, after scrolling far down the form now goes back to the field and shows its message, instead of saying the save failed and to try again.
- Printed and shared cards for an English dance give a phrase structure that has no named phrases in words, such as 4 phrases of 8 bars, instead of as stored, such as 4*8*3.
- Authors and interpreters stored family name first, such as Sharp, Cecil, are now set apart with semicolons when several are joined on one line: in the closed Authors, Interpreted by and Tags fields, the collection list, the dance page, Perform, and printed and program cards.
- Re-importing a dance now also takes the file's phrase structure along with its figures when the dance had the standard one. So a dance first brought in as contra and re-imported as English (for example from Caller's Companion), in 3/2 or with uneven phrases, gets its A and B labels in the right places. A phrase structure you set stays.
- Searching for a figure by another of its names, such as "do si do", now also finds lines you typed in those words, in a dance of any form, as well as every figure of that call.
- A Caller's Companion dance whose title has a date padded onto its end, such as "Jack's Maggot   1702", now imports as "Jack's Maggot" composed in 1702. A date that says more, such as "1703/2009" or "Circa 1800", or a year followed by the tune's key and meter, is kept in the dance's calling notes, and an English dance takes the meter or key its Music does not give from it. Re-importing a dance imported before with **Also update title and credit** takes the title without the date, but keeps neither the date nor a note of it, so note the date down first if you want it. When the app looks for a dance you already have, a title with such a date counts as the same title without it, so pasting a dance you imported before with the date on its title still finds it.
- Adding a dance to a program from the picker no longer sends focus back to the Title field and reopens the keyboard over the slots and the Added message.
- In the colour dialog, Apply now uses the hex code you typed even if you did not press Enter, and says so when the text is not a six-digit colour.
- The dance editor no longer marks your own dialect's role words as discouraged, even when they are on that dialect's list of discouraged terms (a copy of a built-in dialect starts with that list).
- On Android, reopening the app from Recents after the system closed it in the background no longer brings back a link or shared web page you had already imported or dismissed.
- The screen shown when your data is too old to open no longer tells you, on Android, to install the older release that can update it: Android won't install it over this version, and uninstalling to make room deletes your data. It now says your data is still on the device and not to uninstall the app. On iPhone and iPad, where the Releases page has no download, it points to TestFlight's earlier builds instead. Windows, macOS and Linux are unchanged.
- A stray tap outside, Esc or Back no longer throws away what you typed in the restore-backup dialog, the re-import link box, the keep-both name box in sync review, the batch add tags, add tunes and edit custom field dialogs, or the colour editor. Each stays open while it holds your typing; its own Cancel still closes it.
- On the sync pairing screen, Back now asks Discard changes? once you have typed a phrase to connect with, changed the phrase offered for a new store, or changed the server address.
- A hey started by partners, neighbors, shadows, the opposites or a single dancer now calls the other dancers "others" when they ricochet, instead of repeating the starting dancers' name, and typing or pasting that line back keeps its ricochets.
- A half hey started by first or second corners keeps both corners' ricochets when you type or paste it back.
- Importing dances from Caller's Box, ContraDB or Caller's Companion now reads "Proper Triplet", "Improper Triplet", "Triplet" and "Improper Quadruplet" as the triplet and quadruplet formations they are, and "Triple Minor - Improper" or "Triple Minor - Proper" as triple minor, instead of as duple proper, duple improper or the wrong set shape. The "Proper" or "Improper" start, and the order the couples end in, such as "(231)" in "Proper Triplet (231)", are kept in the formation's detail.
- Text you have typed is no longer lost to a stray tap outside a dialog, Esc or Back: the source-details, slot-edit, note, custom-choice, glossary-term edit, rename and dialect-name dialogs stay open while they hold edits, and importing a set list from pasted text or ContraDB asks before discarding what you entered.
- In Settings ▸ Dialect, a preset dialect’s “preset” badge no longer overflows its row on a narrow screen with large text; it moves under the name.
- Closing the Adjust program sheet by swiping it down, tapping outside it, or going back now keeps your reorders and performed marks instead of discarding them.
- With the stage theme on, the Exit Perform? question and the Tap tempo, Jump to slot and Adjust program panels now appear in the dark stage theme instead of the app's theme.
- Auto-size in Perform no longer shrinks the figures or their notes below your device's usual text size; a dance too long to fit at that size scrolls instead.
- In Perform, a note you typed in **Adjust program** but didn’t add is no longer lost when you swipe the sheet away or tap outside it: it is back in the note box the next time you open the sheet, until you add it or clear the box, for as long as you stay in Perform.
- In **From title list**, a pasted “Break” line is labelled as a break in the preview, and **Resolve unmatched online** no longer looks it up as a dance title.
- Turning a figure 8's "double" on and then off in Settings ▸ Defaults no longer saves it as a move default that every new figure 8 then carries.
- In French, a figure's length and the bar total of an English dance now say "1½ mesure", singular below 2 bars, as French does. Before, they read "1½ mesures".
- The import review's "You already have this, by …" and "By …" lines, and the authors and interpreters in a sync conflict, now set names stored family name first apart with semicolons ("Sharp, Cecil; Shaw, Pat"), as the rest of the app does.
- In a dance imported from The Caller's Box, a balance line that names its dancers, such as "Women balance wave of four" after "Pass the ocean", now keeps the dancer word as a note on the wave, shown in your own role words. Before, it was dropped.
- In a dance imported from The Caller's Box, when the balance after "form long wave" says "in center" but can't be read, the "form long wave" line now stays as written. Before, it became a wave in the center with roles and a balance the source didn't state, or, when the balance named a role and said more ("Men balance long wave in center and slide left"), a long wave that kept neither its line as written nor a role.
- The same notice several times in a row, such as "Sync decision applied." after several decisions, now shows once, instead of once for each time, each for its full time.
- With Device Sync on, clearing a program's pay or dialect on one device now clears it on your other devices too, once they are all updated, instead of leaving the old value there and asking you to choose between the two versions.
- In a dance imported from The Caller's Box, a balance line that says more than the balance, such as "Balance long wave in center and slide left" after "form long wave", now keeps its other words ("and slide left") as a note on the wave. Before, they were lost when the balance was joined to the wave. A balance line that names a different wave, such as "Balance short wave in center" after a long wave, now stays as written.
- Status chips and banners draw their icon dark enough to stand out from the chip's tint in every palette; the Broken icon in Everforest Light was slightly too faint.
- Importing a Caller's Companion .USR file again no longer clears the pay or Perform dialect of the programs it updates. A .USR file can't hold them, so the program keeps them, as it keeps its venue, times, archived state, event rules and calendar link.
- If saving a venue fails, the venue editor now stays open with your changes and says the save failed, instead of closing as if it had saved.

### Removed

- The program builder's Perform button. Start Perform from the program's summary, where it already was.

### Data / Migrations

- Your collection can no longer be brought up to date from version 0.7.0, whose support ended on November 30, 2026. If you last opened it with 0.7.0 or earlier, this version won't open it: on Windows, macOS and Linux the startup screen names the release to open it with first (0.10.0 for a collection last opened by 0.7.0); on iPhone and iPad it points to that release among TestFlight's earlier builds; on Android, which can't install that release over this one, it tells you not to uninstall the app and lets you share a copy of your data to update on a computer and restore. On every platform it also offers to back it up and start fresh. Collections last opened by 0.8.0 or later are not affected.
- Schema 41 → 42: the first time this version opens your library, it adds places for what this release can store, all empty to begin with: a program's start, end, lesson and arrival times, whether you archived it, which calendar event it was imported from, which calendar that was, and what the calendar import last saw of that event, the event rules it uses, a placeholder's saved search, and a dance's other titles, Barnes reference, meter, key, improper mark and interpreters, and what a square dance states about itself, such as its repeat order and whether it is a singing call. Event rules and interpreters get tables of their own. Nothing already in your library changes.
- Taxonomy 39 → 40: contra gains the cast, hand cast and shift figures, the threes and fours as dancers, the previous and next neighbors' larks or robins as dancers, a second hand-hold for long waves and long waves that leave who faces in unstated, a Rory O'More in which one group slides two places, and pass by and pass through as one figure that can say who passes and where. No stored figure is changed, and the search index needs no rebuild of its own for it (it is rebuilt once for another reason, below).
- On the first launch after updating, the app rebuilds its search index once, so that English figures and square calls your library may already hold (from a device on a newer version, a backup or a shared file) are found by their names. It also checks the text of your library once more, because this version keeps more kinds of text: as for everything you save, it removes invisible control characters and stores accented letters in one consistent form. Your dances are not otherwise changed.
- Devices still on 0.10.x or older, and the dances you edit there: update every device before you convert or edit English or square dances. A device still on 0.10.x or older can't read a dance in one of the new English or square formations, or one whose phrases are named, so it keeps the copy it had before. If you edit that older copy there, even just a note or a rating, your edit replaces the newer version on all your devices, and its formation, named phrases, meter, key, other details and English or square figures are gone. Don't edit a program that names such a dance there either.
- Devices still on 0.10.x or older show a contra figure whose dancers are the threes or fours, or the previous or next neighbors' larks or robins, with those dancers' internal names, such as "threes" or "next role1s". Opening that figure in the dance editor there and saving the dance replaces them with the default dancers, and that change syncs to all your devices, so update instead.
- Devices still on 0.10.x or older show long waves that leave who faces in unstated with a facing the dance doesn't state (0.10.x reads "unspecified facing in, others facing out"), and opening that figure in the dance editor there and saving the dance fills in a facing the dance never stated, which syncs to all your devices. They show only the first hand-hold of long waves that state two.
- Devices still on 0.10.x or older show a cast, hand cast or shift by its internal name, as an unknown move, and keep it as it is. They show English figures and square calls as unknown moves, and keep them as they are.
- Devices still on 0.10.x or older show a Rory O'More without its "2 places", and a pass by or pass through that says who passes or where without it, or with the word "unspecified". A figure of your own that holds either is marked Needs repair there, and repairing it there can remove that detail from all your devices, so update instead.
- English country dances stored before this version keep their contra moves and formation until you convert them: Settings ▸ General ▸ Import ▸ Convert English dances shows what would change in each dance and converts the ones you pick. Nothing converts them for you. Update every device first, because a converted dance gets an English formation.
- A backup that holds an archived program, a program imported from your calendar, an event rule, or a placeholder that keeps its saved search is written as backup version 3, so versions 0.5.2 to 0.10.0 refuse to replace your library with it, instead of restoring it without them: archived programs unarchived, imported programs without the calendar events they came from (offering those events again), and no rules or placeholder searches.
- If you run your own sync server, update it before you update any device. This version sends things an older server refuses: new dance and program details, event rules, and new settings, such as the type of the last dance you added. Once the server refuses one, that device stops sending any of its changes, though it still receives the other devices' changes, and says "The sync server refused what this device sent." until the server is updated. Your changes stay safe on the device.
- A Starting program you had set up becomes your first program template, named "Starting program", and your Default template, so New program starts the same way it did. The old setting is kept as it was, so a device still on an older version keeps its starting program.
- A figure of your own made for English in 0.10.x whose default group of dancers is third corners or opposites, two groups only contra has, is marked Needs repair after the update until you choose another group for it. Uses of it already in your dances keep their wording.

## [0.10.0] - 2026-11-16

### Added

- A figure 8 or poussette can now be danced an amount none of quarter, half, three quarter or full states, such as one and a half: pick “other amount…” in the dance editor and set the amount. It shows in the figure's line (“ones 1½ figure 8 up between twos”), and a 1½ figure 8 is counted as 24 beats.
- Imported figure 8 and poussette lines that state an amount such as “1 1/2” keep it, instead of losing it or being kept only as text.
- Experimental: calling cards set the figures apart as Yona Appletree's Contra Card does — the move in bold dark red, the dancers in bold, and amounts such as ½ or 3 places in blue-gray, in your dialect's words. The default card layout does this; add highlight to the figures line of a layout of your own to have it there.
- Experimental: print calling cards on ordinary paper. Turn on Several cards to a page in Settings › Experimental › Calling cards, and the cards are laid out as many to a page as fit on the paper you choose when printing, with marks to cut along — four 3 × 5 cards to a Letter page, four A6 or eight A7 to an A4 page.
- Experimental: print a dance, or every dance in a program, as calling cards to hold while you call — one small card per dance, 3 × 5 inches unless you choose another size, with the title, formation and authors at the top and the figures phrase by phrase below, after the design of Yona Appletree's Contra Card. Turn on Print calling cards in Settings › Experimental › Calling cards, then choose Print calling card from a dance's Export menu or Print calling cards from a program's.
- Experimental: lay out your calling cards in Settings › Experimental › Calling cards › Card layout. Each line of the layout is one row of the card; the editor lists any line it can't read, shows a sample dance on your card as you type, and has the blocks and options to tap in, with four example layouts to start from. A card too full for its size shrinks to fit, down to half size.
- A meanwhile, modifier or sequence group can have a name. Type it in Group title (optional) at the top of the group, and the group's line starts with it, followed by a dash: “Flutterwheel - robins allemande right ½ and neighbor star promenade ½”. The name shows wherever the line does, comes before your own wording if you customize it, and is found by search. A group inside another group has its own title.
- A figure of your own can now have a plain number parameter (0 to 99) that reads as the digits alone. The existing places parameter always adds the word "place" or "places".
- A figure 8 can now be marked “double”. It reads “ones lead a double half figure 8 up between twos, twos cast down the outside”: the first pass is mirrored by the other pair, who cast the opposite way (up becomes down, down becomes up, and across becomes “cast to follow”). Lines in that wording are read back as a double figure 8.
- A new figure, forward and back, names the formation dancers go forward and back in: long lines, in squares, lines of three, four, five or six, as couples, head couples, side couples, in a ring, in lines at heads or in lines at sides. It shows in the figure's line (“lines of three forward & back”, or “in a ring forward” when the dancers don't come back), and typing that line into the dance editor reads it back as the figure.
- A new figure, hey for three: three dancers weave past one another along a figure-eight path. It takes the same choices as the dolphin hey and reads like it, “hey for three - start with second robin passing first lark by right shoulders”, in your own role words, except that the dancer who starts is one dancer, chosen from the same list as the dancer they pass. Typing that line, or just “hey for three” or “hey for 3”, into the dance editor reads it as the figure.
- You can select, search, color, and export Progressed improper formations.
- Settings › Program has a new Sharing section with three switches: include the program title, the caller and band, and the date and venue when you share a set list. All three are on, as before. Turning one off leaves it out of the set list you share or copy as text (the title also leaves the share subject); sharing the whole program as a .ccshare or JSON file always includes everything.
- A new figure, starburst: dancers trace a zig zag's path without hands, arcing out of the set around one or more couples and back in on the side they started. It reads like “starburst clockwise around 2, robins lead partner out of the set”, in your own role words, a search for “dolphin loop” finds it, and typing that line into the dance editor reads it back as the figure.
- A combination of figures can now have a plain number parameter, since starburst's count of couples passed is one.
- You can name one dancer of the third or fourth couple: the dancer list now ends with the third and fourth couples' dancers, after the first and second, and they read in your dialect's role words (“third lark”, “fourth robin”). Typing one in the dance editor, as in “third lark swing”, reads it as that dancer. A figure 8's lead and a dolphin hey's dolphin can be any of them too.
- The Caller's Box's M3, W3, M4 and W4 now read as the third and fourth couples' dancers, as M1, W1, M2 and W2 read as the first and second couples'. A line an earlier import kept as text for one of them becomes the figure when you re-check unrecognized figures.
- A new figure, trade the wave: from short waves, everyone steps forward, faces the other way and passes right shoulders with the dancer facing the same way, reforming the waves with centers and ends swapped. Choose the wave it ends in (who is in the center and by which hand, who is on the sides), the direction everyone faces, and whether it ends with a balance. Typing the figure's line, or just “trade the wave”, into the dance editor reads it as the figure.

### Changed

- A figure 8 or poussette saved before this version as “other” with no amount now reads “an unstated amount of figure 8” instead of “other figure 8”, and the dance editor asks you to choose the amount. Nothing is filled in for you.
- Figures of your own no longer offer “other” for a fraction, because the amount could not be carried through to the figure they become, and nor do the per-figure defaults in Settings, which have no amount to go with it. A figure of your own that already uses “other” keeps working, as an unstated amount; an “other” default already saved in Settings is no longer applied to new figures.
- The spoken (verbose) wording of a poussette now spells out its fraction (“three quarters poussette”), as a figure 8's already did.
- The privacy policy and the break-glass access record now say that a Device Sync operator's break-glass access logs what it reads — which device's index of synced items, or which synced item by a hash of its content — before reading it, and never the content itself. Those identifiers, and the store version, are removed from the log after 30 days, the same as the sync storage path.
- A Caller's Box compound written as a name over its indented parts, such as “(8) Neighbor flutterwheel:”, now imports as one sequence titled with that name, instead of its parts in separate rows with the name in the first one's note. A compound whose parts fold into a neighboring line, that has more than four parts, or that is longer than one phrase of the dance, imports as before.
- When a dance is compared with one you already have, on import or when importing a program, figures grouped into a sequence now count the same as those figures in separate rows. Grouping or naming figures alone no longer makes a dance a variation, so a copy you already have from another source, or entered by hand, still matches a Caller's Box import that groups its figures.
- Long lines is now forward and back in long lines. Your long lines figures are unchanged and still read “long lines”; changing a long lines figure's formation turns it into a forward and back, and a forward and back set to long lines is saved as long lines.
- Typing just “forward and back” into the dance editor now reads it as long lines, the usual formation, instead of keeping it as text.
- A dialect's own name or wording for long lines keeps applying to it, and a name you give forward and back does not rename long lines. The dialect editor, Advanced search's Has figure and the per-figure defaults in Settings still offer long lines on its own.
- A program matrix column you built on long lines keeps counting long lines, and opens in the column editor as forward and back in long lines.
- If you made a figure of your own called hey for three, its Glossary page now offers to rename it or switch its uses to the app's figure, as for any built-in figure that shares a name with one of yours. Nothing switches until you choose to.
- Choosing a .ccshare or .usr file in Import now switches the import source to match, so you no longer have to change it yourself first.
- Shared program text and exported program PDFs no longer add a “[performed]” marker to slots you have marked performed.
- Version 0.7.0 now says, when it checks for updates, that its support ends on November 30, 2026, and asks you to update before then. Versions before 0.7.0 can't show this notice; they are already retired.
- A figure of your own named starburst now shares its name with the app's, and its Glossary page offers to rename it or switch its uses to the app's starburst. A glossary entry named “dolphin loop” now shares starburst's search keyword.
- If you made a figure of your own called trade the wave, its page now offers **Switch to the app's figure**, as for any built-in figure that shares a name with one of yours. A figure with the same parameter names as the built-in one (sides, center, centerHand, axis and balance) has each matched for you. Nothing switches until you choose to.
- In the dance editor, a circle's or a star's places can now be left empty, for a dance that doesn't say how far to go. The field shows “not stated” instead of an error, and the figure reads “circle left” or “star right” with no count. A new circle or star still starts with its usual count. A combination of figures whose circle or star leaves its places unstated can leave that argument unstated too.
- Switching a figure of your own to the app's figure of the same name can now turn a places parameter into a plain number parameter, which takes every count places can. So a starburst figure of your own whose count is in places can now switch to the app's starburst. Each dance keeps its count, and the line then reads as the app's starburst does: “around 2”, with no “places”.

### Fixed

- Marking a dance as performed in a program no longer scrolls the program back to the top.
- When you name a parameter of a figure of your own something it can't be saved with, such as “center hand” with a space, the editor now says what's wrong under that parameter as soon as you move on from its name, instead of only in the list after you tap Save. The help under the wording no longer offers that name as `{center hand}` or in its list of what a condition can test, so it no longer suggests a slot that then fails as one.
- When Save refuses a figure of your own, a combination or a term, the field you were typing in keeps the focus, so what you type next goes there instead of into another field, such as the first parameter's name.

### Data / Migrations

- Taxonomy 38 → 39: figure 8 and poussette gain an `amount`, used when their fraction is “other”. On first launch a one-time rebuild of the search index re-derives the text of every stored figure; your dances themselves are not changed, and an “other” saved without an amount stays that way, because the original amount was never stored and cannot be recovered.
- Devices still on 0.9.x: a figure 8 or poussette with an amount syncs, shares and restores there unchanged, reading as “other figure 8” without the amount. A combination of your own that uses one is marked Needs repair on such a device and can't be used there until it is updated; repairing it there would remove the amount from all your devices, so update instead.
- Group titles: no migration and no index rebuild. A title is stored with the group's figures, and groups you already have have none. Devices still on an older version keep a group's title when they sync it, but do not show it.
- Taxonomy 39: no migration and no index rebuild; long lines figures you already have are stored, shown and searched exactly as before.
- Devices still on 0.9.x show a forward and back figure by its internal name, as they do any figure added since. Long lines figures entered on this version read there exactly as before.
- Taxonomy 39: no migration and no index rebuild for this figure. Devices still on 0.9.x show a hey for three by its internal name, as they do any figure added since.
- Your collection can no longer be brought up to date from a version before 0.7.0. If you last opened it with 0.6.0 or earlier, this version won't open it: the startup screen names the release to open it with first (0.9.2 for a collection last opened by 0.4.0 to 0.6.0), and offers to back it up and start fresh. Collections last opened by 0.7.0 or later are not affected.
- Taxonomy 39: no migration and no index rebuild. Devices still on 0.9.x show a starburst by its internal name, as they do any figure added since.
- Taxonomy 39, the third and fourth couples' dancers: no migration and no index rebuild.
- Devices still on 0.9.x show a third or fourth couple's dancer by its internal name (“threes role1”), and opening the figure in their dance editor replaces it with that setting's default, or with “not stated” where that is the default.
- Taxonomy 39, trade the wave: no migration and no index rebuild for this figure.
- Devices still on 0.9.x show a trade the wave figure by its internal name, as they do any figure added since.
- Taxonomy 39: no migration and no index rebuild. Devices still on 0.9.x show a circle or star with no count with the word “unspecified” in place of the count, and there a combination of figures that contains one can't be used.

## [0.9.2] - 2026-11-12

### Changed

- When the sync server can't store more, Device Sync now says "The sync server can't store more right now" instead of blaming your store, since the server itself may be short of space.
- When a Device Sync store is no longer there, the main choice is now Set up with a new phrase, which disconnects this device and opens Connect. Reconnect, which creates a new store at the same address, is the second choice. Deleting the store now explains that, to keep syncing somewhere else, you set up a new phrase on each device.
- The notice that another device uses a newer version of the app now warns that editing those records here before you update may discard that device's changes to them.
- The message shown after copying your sync phrase now says that anyone who has it can open your shared library, rather than that it unlocks your store.

### Fixed

- Importing a Caller's Box dance whose Circulate line ends in [with N2], [with shadow] or [around N2] now gives you a box circulate again, with the balance before it folded in, instead of an unrecognised figure.
- At large text sizes, long custom-field names and options, difficulty level names, program statuses and matrix column move names no longer overflow their dropdowns; they are cut short with an ellipsis in the closed field, and long custom-field options, level names, program statuses and move names wrap in the open list so you can read them.
- At large text sizes, the Month and Day fields in the dance editor and the Cancel and Save buttons in the custom field form no longer overflow.
- Deleting a dance or program from its ⋮ menu with the keyboard now leaves focus on the next row's ⋮ button (the previous row's at the end of the list), instead of dropping it to the top of the page; Undo returns focus to the restored row.
- While the app is closing, keystrokes no longer reach a text field that had focus behind the "Closing…" notice.
- Screen readers no longer stop on an extra, unlabelled item for every row in the Collection and Programs lists.
- At large text sizes on a phone, the Done button in Perform's Adjust program sheet stays on screen instead of being pushed off the edge.
- At large text sizes, the dance editor's Type and Formation fields and the Tags and References sort row no longer overflow.
- The Authors and Tags pickers in the dance editor now have a spoken name on phones.
- The Filters, By phrase and Advanced buttons above the Collection now grow to fill the row, with the extra width as padding inside each button, instead of staying small and spreading apart with uneven gaps.
- Scrolling through ContraDB results no longer gets stuck on a spinner when you edit the search after a page failed or was still loading, and a failed page of an apostrophe search (such as Mary's) now shows Try again instead of quietly ending the list early.
- The published-collection catalog now offers only the newest version of each collection, and an older version can no longer be imported over a newer one you already have. Text from the catalog is also cleaned of invisible direction-override characters before it is shown or recorded.
- A free-text figure inside a sequence now shows its own Beats field, like every other step. Before, it was quietly given the default count with no way to see or change it, which threw off the sequence's total.
- Restoring an older backup on a device that uses Device Sync no longer undoes, on all your devices, the changes you made elsewhere since the backup. Tags, authors and venues renamed or deleted, and glossary terms, figure notes and synced settings changed, on another device now come back from it at the next sync, and the restore dialog says so when this device is connected.
- After a successful Reconnect for a Device Sync store that was no longer there, the question no longer comes straight back. Answering it again could report a failure that hadn't happened, or pause sync that had just started working again.
- The app now saves its automatic recovery snapshot before an update runs a one-time repair over your saved dances, not only before it changes how your data is stored, so a repair that goes wrong can be undone too.
- The app no longer saves a recovery snapshot that is missing your most recent changes when another app has your library open at that moment. It asks you what to do instead, and tells you to close that app and reopen Caller's Compendium.

## [0.9.1] - 2026-11-10

### Added

- The Advanced builder can ask for any figure instead of a chosen move, on a figure row or on either side of a Sequence (then), so "a swing then anything" can be searched, in your library and on ContraDB.
- The Advanced panel now sends the figure details you can pick there, such as the dancers or the hand, to ContraDB where ContraDB has them. A detail ContraDB doesn't have is left out, and the line above the results says some Advanced conditions were left out.
- You can use the Advanced panel while searching ContraDB online: groups of figure conditions (all of, any of, none of) and Sequence (then) rows find dances by the figures they contain, alone or together with the text you typed. A query with something ContraDB cannot run, such as a tag, tells you so instead of searching with it left out.
- A ContraDB search with more matches than the 20 shown now says how many matched in all, for example "Showing 20 of 143 online results".
- A ContraDB search now loads 20 results at a time and fetches the next 20 as you scroll toward the end of the list, with a Try again button if a page fails.
- When a ContraDB search fills its first page of 20 results and ContraDB does not say how many matched in all, the line above the results now says there may be more and to narrow your search, instead of giving a plain count.
- On a computer, Ctrl-A (Cmd-A on a Mac) selects every dance in the Collection's current results while the keyboard focus is in the list. In the search box it still selects the text.
- The card that shows while the sample dance is your only dance now has a Browse published collections button.
- Performing a single dance, the arrow keys and Page Up / Page Down now scroll a long card, as they do in a program.
- A program slot whose dance is in Recently deleted now offers Restore: from the slot's … menu in the program builder, or from the Restore button on its row in the program summary. Perform mode does not offer it.
- A tag's menu in the Tags manager has Show dances, which closes Settings and adds that tag to your collection's filter.
- Four new settings under Settings > Program > Recency and history order control how calling history is dated: whether the Called filter's time windows count only dated programs, whether they count only slots marked performed, and whether the history order and the Last called sort ignore undated programs or slots not marked performed. They only change dating and order, never "called x N" or which dances count as called.

### Changed

- The Filters, By phrase and Advanced buttons above the Collection now share the full width of the screen instead of leaving a gap at the end of the row.
- A figure with details no longer stops an Advanced search of ContraDB. Only a tag, a section, or a move ContraDB has no exact match for still does, and the message now says "section" instead of "details".
- A Sequence (then) row now finds a move that comes directly after the first one, the way ContraDB does, instead of any move that comes later in the dance. The dance counts as a loop, so the first move comes right after the last one.
- The message shown when ContraDB cannot run an Advanced query now says some moves have no exact match on ContraDB, since a few moves it does have are refused too.
- Repeating an identical ContraDB search within a minute no longer asks ContraDB again.
- A Sequence (then) row now matches a dance made of a single figure when that figure fits both sides, as ContraDB does.
- Choosing ContraDB as the online source now removes "Has tag" conditions from the Advanced query and greys out "Has tag" in the Add menu, instead of leaving a tag behind that made the ContraDB search fail.
- Tag conditions taken out of the Advanced query while you search ContraDB now come back, with the tag you picked, when you return to your own library.
- English text now uses plain straight quotes and apostrophes ("like this" and don't) instead of curly ones.
- Going back from the import review screen before you have imported asks whether to discard the import, instead of throwing the list away without asking.
- After you import an online dance as the Same dance as one you already had, the message says Updated instead of Imported.
- Setting a level or rating, adding or clearing tunes, or editing a custom field on a very large selection of dances takes less time.
- Importing a ContraDB program now brings in a dance you already have under the same name and author, but with different figures, as a variation of yours, linked back to it, instead of as a separate copy.
- In the Add to program sheet, the title is hidden while the keyboard is up, so "Create a new program with this dance" stays in view even at large text sizes.
- When you choose a file to import that isn't a share file or readable text, the message now says so, and explains how to resave a text file as UTF-8.
- On Windows, the app no longer opens a share file that sits inside a folder linked to another location (a symbolic link or junction), the same way it already refuses a link to the file itself.
- Adding or removing a tag on many dances at once reads the selected dances in one step instead of one by one, so it is much faster on a large selection.
- You can see the program editor's Save button always reads "Save", no longer switching to "Save changes" while you have unsaved edits.
- The Reset database option in Developer options now has a warning icon in place of the trash can.
- The move boxes in Advanced search and By phrase now find moves by your dialect's own names for them, as the dance editor does.
- By default the Called filter's time windows ("within 3 months") now count only programs that have an event date, so a slot marked performed in an undated program no longer falls in a window. To date an undated program by when its slot was marked performed, or else by its last edit, turn off "Recency only counts dated programs" in Settings > Program.
- The descriptions of "Require mark performed" and "Require an event date" now say they decide what counts as called and override the new settings.
- On a program's own screen, Export, Mark all performed, Duplicate and Delete are now in the top bar next to the title "Program", and the program's name has its own line below. On narrow screens, the last three stay in the ⋮ menu.

### Fixed

- Typing or pasting "neighbor balance & box the gnat" or "larks balance & Rory O'More right", the way the figure list shows a box the gnat or Rory O'More with its balance, now gives that figure instead of unrecognized text. A box the gnat typed with its balance and no count gets 8 beats, unless it is one of several figures on the line.
- Typing or pasting a figure whose dancers are named the way the figure list names them now gives that figure instead of unrecognized text: "prev neighbor swing", "third partner allemande left once", "second shadow balance", "same roles dosido once", "centers two hand turn once", "first lark two hand turn once". An imported "Next Neighbor Left Shoulder Round" is read too.
- Typing or pasting a gate the way the figure list shows it now gives that gate, with its direction, turn, ending facing and who walks forward ("gate counterclockwise", "gate to face up the hall", "neighbor gate, larks forward"); a gate that names dancers and a direction but not the turn ("neighbor gate clockwise") is still not read, as before, and a courtesy turn reads back with its ending facing and the dancers it turns, as the figure list shows them ("partner courtesy turn to face second shadow", "partner courtesy turn larks"). An imported line that names a second dancer is still not read as one, as before. Any dancers the figure list names can now come before a move's name ("third corners gate", "same roles arch and dive").
- Typing or pasting a hey, circular hey or dolphin hey the way the figure list shows it now gives that figure: a hey keeps its direction ("robins start a half hey on right diagonal - …") and its partial length ("… - until someone meets"), a full circular hey shown as "circular hey, neighbors pass right across" is read as the full four changes, and "dolphin hey - start with neighbor passing first lark by right shoulders" is a dolphin hey.
- In the Leads/Follows wording, typing or pasting a figure the way the figure list shows it now gives that figure when the line names the leads or the follows: a poussette, revolving door, box circulate, zig-zag, facing star, figure 8, cross trails, pass the ocean, form long waves or form a long wave. Before, these lines kept the role words as a note, or did not read at all.
- Typing or pasting a poussette, zig-zag, figure 8 or box circulate the way the figure list shows it now gives that figure, with its dancers, fraction, direction, ender and who leads. So does a swing with the way it ends facing, a promenade on a diagonal or facing a way, a single file circle, a facing star counterclockwise, and a revolving door, give and take, down the hall or up the hall that names third corners, opposites or a single neighbor, partner or shadow; "forward then backward" in a hall figure is read too. "Bend the line" at the end of a hall figure is still kept as a note. A poussette imported from ContraDB now turns the way ContraDB says: "back then left" is clockwise. The import read it the other way round before, so a ContraDB poussette you imported earlier may show the opposite turn; importing that dance again corrects it. Searching ContraDB for a poussette's direction now finds the direction you chose.
- Typing or pasting a pass through, right left through, chain or pull by with a direction the way the figure list shows it ("pass through on right diagonal", "pull by right facing in") now keeps the direction instead of dropping it. A pass by, a cross trails and a slice read back with their dancers, shoulders, directions and slice details too, for example "neighbor pass by left shoulders" and "slice right one dancer and diagonal back".
- Typing or pasting a square through, mad robin or butterfly whirl the way the figure list shows it now gives that figure: "square through two - neighbor balance & pull by left, then shadow pull by right", "mad robin clockwise 1½ around neighbor, robins in front" and "butterfly whirl counterclockwise" keep their dancers, hands, balance, turn and spin. A bare "mad robin" still gives the move with its usual options.
- Typing or pasting a pass the ocean, form short waves, form long waves or form a long wave the way the figure list shows it now gives that figure, with its dancers, hands, direction and balance, instead of unrecognized text or a different move. For example, "pass through to an ocean wave - robins catch left hands in the center, neighbors take right hands on the sides" is a pass the ocean, not a pass through. The whole line "robins form a long wave in the center", which was read as the robins dancing in to the wave with a balance, is now read as forming the wave in place, as the figure list means it.
- On a tablet or desktop, where the list and detail pane are side by side, the dance open in the detail pane is now marked in the list by a colored bar down its left edge and a colored title, so you can see at a glance which one you are looking at. Programs and online search results mark the open row the same way. While you are selecting dances, on any screen size, the dances you have checked get the bar as well as their checkmark.
- On a Windows, macOS or Linux computer, scrolling a list with a trackpad no longer takes the focus out of the box you are typing in, so Quick search's arrow keys and Enter keep working while you scroll its results. Dragging a list on an Android or iOS phone or tablet still puts the on-screen keyboard away.
- When you delete a program, the number of dances that lose it from their calling history no longer counts a dance that was already permanently deleted.
- With a dialect that calls a move by another built-in move's name, picking the built-in move in Advanced or By phrase now searches that move, not the dialect's.
- Renaming an author in Edit details to another author's name written with different capitals or spacing now offers to merge them, as Rename does, instead of saving a second author.
- After you merge authors while a dance is open in the editor, the editor lists the dance's authors in the order the merge saved.
- Restoring an unsaved dance draft after one of its authors or tags was merged now credits the author or tag it was merged into, and leaves out one that was deleted, instead of saving a credit that never shows.
- A Caller's Companion program whose date does not exist, such as 2021-02-30, is imported with no event date and a warning, instead of on a different day.
- An imported or typed "Box circulate with balance" reads as a box circulate again, and "Box circulate, no balance" no longer gets its balance turned on.
- The Last backup date and the date of a backup file you pick to restore now follow your Regional date format.
- The Advanced panel now works for moves of more than one word, such as do si do and box circulate, when searching ContraDB online. Before, every such move was refused.
- You can see a pull by with a direction read "pull by right across", not "pull by across right", and a slide along the set read "slide left along set", not "slide along set left". A dialect that renames the slide keeps its own name, with the side after it.
- You can see a direction read the same way on every built-in figure that shows one: "pull by right on left diagonal", "robins chain facing in", "robins start a half hey along", "pass through to an ocean wave on right diagonal". Cross trails says "passing" before the shoulders: "partner across the set passing right shoulders". A balance before a Rory O'More now follows its dancers: "larks balance & Rory O'More right". A wording of your own that uses {where} shows these words too; a figure of your own keeps the plain direction.
- You can see dancers read in the plural where the verb that follows is plural, such as "neighbors take right hands on the sides" in pass the ocean, and in revolving door, box circulate, poussette, hey and form a long wave. A dancer named in front of a move still reads in the singular, as in "neighbor swing". In a wording of your own for revolving door, box circulate, poussette or hey, {who} now reads in the plural too, and so does {subject} for form a long wave.
- Sharing a program whose slot cites a dance permanently deleted on another device now sends that slot as the words "Deleted dance" instead of an empty dance titled "—", and the PDF's figure pages leave that dance out.
- If Check for updates can't reach the server, the update it found earlier is no longer forgotten. The banner and the download stay available, and the status line says the check failed.
- You can type a move name into a figure's Move box in a combination or shorthand and tap Save without pressing Enter: the move is kept, as it already was in the dance editor.
- Saving a dance with a missing title or other invalid field now scrolls to the first field that needs fixing.
- A tap outside the parameterized matrix column dialog no longer discards what you chose or typed in it.
- Importing a program from ContraDB now links a slot to a dance you already have, when The Caller's Box fallback finds one with the same figures, instead of leaving the dance as a note.
- With venues turned on, re-importing a Caller's Companion file onto a program whose venue was removed entirely now links the program's location to a venue again instead of keeping a dead link.
- Saving a dialect you were editing no longer adds a second copy if it was renamed meanwhile, or brings it back if it was deleted; you see a message that your changes weren't saved.
- Restoring a dance or program from Recently deleted no longer says "restored" when another device had permanently deleted it in the meantime.
- Searching custom number fields no longer matches a stray "0" for whole numbers such as 3, and a trashed dance's search entry no longer keeps text from a custom field that was deleted and recreated.
- The Advanced query builder's figure rows, section menus and parameter menus fit a 360 dp phone at large text sizes; long section names are shortened instead of running off the screen.
- Device Sync notices and the sync pairing screen's disclosures now sit in tinted boxes with an icon, like other notices in the app.
- Perform's Jump to slot list numbers dances only, matching your set list: a break takes no number.
- Copied and PDF set lists now name the authors of a dance in Recently deleted when one of them is in Recently deleted too, in credit order, as Perform already did.
- A new program now offers back the unsaved draft you saved last, not whichever draft sorts first.
- Draft-saved times, Device Sync's last-synced time and sync conflict dates now follow your Regional date format instead of always using the app language's month names. The database copy dates on the startup recovery screen use your device region's date.
- A tap outside the compound matrix column dialog no longer discards the steps or label you chose or typed in it.
- The program editor's Copy set list and PDF exports now name the authors of a dance in Recently deleted when one of them is in Recently deleted too, in credit order, as the program summary and Perform already do.
- A custom field with a whole-number value shows as 3, not 3.0, on the dance detail screen, in the dance list's custom columns and in the dance editor.
- Danish: the Defaults settings now say "taktslag" where they mean beats, instead of "takter". A native speaker has not reviewed these strings yet.
- A program slot whose dance was permanently deleted on another device now reads "Deleted dance" in the builder, the summary, Perform mode and the set lists you print, copy or share, instead of a dash.
- With Device Sync, a "renamed onto a name this device already uses" review no longer stays in the list after the clash has gone, for example once you rename one of the two by hand.
- With Device Sync, when another device changes a custom field's type or removes one of its choices, the dances in Recently deleted on this device lose the values that no longer fit, as they already did on the device that made the change. Before, such a dance could fail to restore.
- Permanently deleting a dance or program, by hand or when its time in Recently deleted runs out, now also removes any Device Sync review still waiting about it, which held a copy of its content.
- When Perform found a program changed elsewhere while the builder held unsaved edits, saving the builder later put back the old title, band or other details you had not edited. Those details now keep the change from elsewhere, and the ones you edited keep your edit.
- The hint under Settings › Defaults › Shared dance fields now says that tunes, the hook and sources are hidden until you turn them on and everything else is shown by default. It used to mention only authors and tunes.
- The hint for repeated venues under Settings › Program now tells you to choose Don't show to hide the summary, the option's name in the list, instead of setting it to 0.

## [0.9.0] - 2026-11-02

### Added

- Amounts written as decimals or hyphenated numbers are now read: "1.0", "0.5", "1-1/2", and "Circle Left 5/4" as five places.
- "Square through 3 without hands (NR, PL, NR)" in a Caller's Companion library now imports as a circular hey. Without the pass list it imports as a square through noting "without hands".
- Source and video web addresses, a dance's Caller's Box page, and a book reference with its page now come across from Caller's Companion as links and a published-source citation.
- "Third corners" and "opposites" are new dancers you can pick for a figure. In the list, the corners and opposites now come after the fourth neighbors.
- On Windows, macOS and Linux you can select and copy part of a dance's page: drag across the title, hook, figures, calling notes or links, then press Ctrl-C (Cmd-C on macOS), or right-click for Copy and Select all. A copy is the text as the page shows it, so it differs from Copy dance when Always show verbose figure text, figure capitalization or Show turns as decimals is on. Tag chips and beat counts are left out. Phones and Perform are unchanged.
- The Add to program sheet marks a program that already holds the dance, even only as an alternate, with "In this program" (and ×N when it appears more than once), and asks "Add it again?" before adding it a second time. Cancel keeps the sheet open.
- "Create a new program with this dance" is now the first row of the Add to program sheet however many programs you have, not only when you have none.
- The four startup screens that stop the app (newer data, data too old to open, a backup that couldn't be made, data that couldn't be moved) now have a **Copy details** button and a link to the Releases page. The newer-data screen also shows which storage versions are involved, and every one of them tells you to reopen the app once the problem is fixed.
- After you convert your "ECD"-tagged dances to English (ECD) at startup, you can Undo it. Undo gives each dance back its type and tag, and leaves alone any dance whose type or tags you have changed since.
- Settings › Program › Calling history › Require an event date for calling history (off by default). When on, a program with no event date counts nowhere calling history is read: the called count, the Called filter, a dance's history list, the Last called sort, and the repeated-venues and half summaries.
- The page footer on exported PDFs is translated into every app language.
- Printed and shared dance cards can now show a dance's hook and its published sources (title, author, year, page and number). Both are off by default; turn them on under Settings › Defaults › Shared dance fields.
- Perform mode fills the whole screen on phones and tablets, hiding the status and navigation bars until you exit. On a computer, the Full screen button, or F11 (Ctrl-Cmd-F on macOS), takes Perform over the whole display, and Esc or exiting Perform puts the window back.
- When you turn on reusable venue records, or add a venue, the app offers to link earlier programs whose typed venue matches it, so calling history counts a typed "Grange" and a saved "Grange" as one hall. The typed text is kept, and programs in Recently deleted are left as they were.
- Collection selection mode can delete every selected dance at once, from the bottom of More batch actions. The dances go to Recently deleted together or not at all, the message says how many, and Undo brings them all back, with any level or custom field you deleted meanwhile. It asks first only when Confirm before delete is on, and then says how many dances your search hides.
- Collection selection mode can set the status (Active, Deprecated, Broken, Draft or Variation) on every selected dance at once, from More batch actions. Dances that already have it are left alone, and Undo puts each dance's own status back.
- Collection selection mode has Select all, which picks every dance in the list you are looking at (and Deselect all to undo it). On a narrow screen it is the first entry of More batch actions.
- When a search hides dances you had selected, the line under the search says how many (for example "14 selected (9 not shown)") and offers Deselect those not shown.
- Settings ▸ Experimental has a new Developer Options section with a Reset database button that wipes the app back to a clean install. It asks you to confirm, and if this device is connected to a Device Sync store it removes itself from the store first.
- The Collection search bar understands your dialect's own names for the built-in figures: if your dialect calls the swing a "buzz", searching "buzz" finds every dance with a swing.
- The dance picker you use while building a program now has the Collection's Search in and Sort controls. It opens in your Collection sort order, and a sort you choose while picking lasts until you close the picker.
- Online search in the dance picker can now search by author or figure as well as title, chosen with Search in, as in the Collection.
- A row set to Re-import onto in the import review now offers Also update title and credit. It is off by default, applies to that row only, and is not remembered between imports. Ticked, the dance also takes the incoming title and author credit, so a corrected title or credit in a newer version of a published collection can reach a dance you already have. Its rating, tags, notes, links and status still never change.
- The Calling history filter in Collection and in the dance picker now has At venue and Within. Pick a venue to see only dances called there, or not called there, and set a window of 1, 3 or 6 months back from today, or since a date you choose, to find dances you have not called lately. Choose Not called with no window to list dances you have never called. Both choices apply once you choose Called or Not called.
- A Tags manager, under Settings › General › Library › Tags, lists every tag with the number of dances that use it. You can search it, show only the tags no dance uses, and sort by name or by number of dances. From a tag's menu you can rename it, merge it into another tag, change or remove its colour, or delete it. Each change happens at once; a rename, merge or delete offers Undo.
- Renaming a tag to a name another tag already has offers to merge the two instead of making a duplicate.
- Deleting a tag takes it off every dance that has it and says how many dances that was. Undo puts it back on them; once the message has gone, re-creating the tag starts it with no dances.
- Renaming, merging or deleting a tag in the Tags manager also updates the tags given to dances you import (Settings › Defaults › Import defaults).
- Authors and Sources managers, under Settings › General › Library, list every author and every published source with the number of dances that use it. As in the Tags manager you can search, show only the entries no dance uses, and sort by name or by number of dances. From an entry's menu you can rename it, merge it into another, or edit its details; an entry no dance uses can also be deleted. Rename, merge and delete offer Undo.
- Merging two authors or two sources keeps the details of the one you merge into and fills any it leaves empty from the other. Where both hold different values, the app lists the ones it will drop and asks first. For a source, a dance that cited both keeps one citation, with the page and number it had for the source you merged into, and an empty one filled from the other.
- A source's row shows its author and year, so sources with the same title can be told apart.
- Each dance row on a saved program's summary, alternates included, now has a toggle to mark that dance performed or not without opening the editor, with an Undo. This is how you mark an alternate you called, since an alternate only counts toward calling history once it is marked.
- A new Settings › Program › Calling history option, **Show mark-performed toggles** (on by default), hides those toggles; rows then only show whether a dance was performed.
- On Windows, the installer registers `.ccshare` share files, so double-clicking one opens it in import review. On Linux, the downloads carry the file type and launcher you can install to do the same, and you can run the app with a share file's path. If the app is already open, the file opens in the window you have, and nothing is imported until you confirm.
- On a computer, Ctrl-S (Cmd-S) saves the dance or program you're editing, Ctrl-N starts a new dance, Ctrl-F puts the cursor in the Collection's search box (Quick search anywhere else), Ctrl-, opens Settings, and Esc or Ctrl-W goes back, asking first if you have unsaved changes. A mouse's Back button goes back too.
- Right-clicking a dance in the Collection, or a program in Programs, opens its ⋮ menu.
- On a Mac, the menu bar has Settings…, a File menu with New Dance, Import Dances… and Close, the system's full-screen item, and Help › User Guide.
- You can join two to four figures into a sequence that reads as one line, such as "ones balance and swing", and use it as one side of a meanwhile: "ones balance and swing while twos box the gnat, pull by right, and orbit clockwise ½". Choose Group with next as sequence, Add sequence, or type sequence in a figure's Move box. Each figure keeps its own beats, and the sequence must fit in one phrase.
- Removing a difficulty level in Settings offers Undo, which puts it back in its place.

### Changed

- When you edit a down the hall or up the hall figure, the ender now shows without opening More options, and the moving option is now under More options.
- "Single file promenade clockwise" (or counterclockwise) is now read as a single-file circle left (or right), with any amount as places.
- A dancer tag in brackets, such as "(N2)" in "(N2) Right-hand star 1.0", is now kept as the figure's note instead of being dropped.
- Form short waves without a balance now takes no beats; with a balance it takes 4. A form short waves in your collection that never stated its beats now counts 0 rather than 4.
- When you leave a dance out of a Caller's Companion import, its place in your programs shows the dance's title instead of a "Dance not imported" note. If the dance could not be written, the slot shows its title as well as the note; if it could not be read from the file, just the note.
- A program slot for a dance you deleted in Caller's Companion is left out when you import the set, and the import result notes it. Its first alternate moves up to take its place, and so does an empty slot's.
- A program you import from a Caller's Companion set is named the way Caller's Companion names it, by date and location, such as "2024/04/20 - NEFFA Contra Party".
- When you import a Caller's Companion set you called throughout, with your name on the set first name first, your name is no longer repeated on every slot. You keep slot callers when the set's slots name more than one caller, when a slot names someone other than the set's own caller, or when the set is called by several people.
- The Discard changes? prompt now highlights Keep editing, the safe choice, and shows Discard as red text instead of the other way round. The dialect editor's prompt does the same for Exit without saving.
- Sorting by title or author, in the Collection and in the Programs list, now ignores accents, so a title starting with É sorts with E instead of after Z.
- The Add to program sheet now lists the programs you can still plan first, soonest event at the top, with each program's status on its row. Programs already marked Performed are collapsed under a Performed row, which opens by itself when a search matches only them. With more than eight programs a search field appears; it finds a program by title or venue, ignoring case and accents. The sheet also resizes to stay usable while the on-screen keyboard is up.
- Selecting a tag chip on a dance now adds that tag to the Collection's Tags filter instead of replacing your whole search, so the words you typed, your other filters, By phrase and Advanced all stay.
- Once you pick two or more tags, the Tags filter lets you choose between All tags, where a dance must have every tag, and Any tag, where one is enough. All tags is the starting choice each time you pick a second tag; tags after that follow whichever choice is showing.
- Importing a dance from online search now offers Undo on the message that confirms it. Undo takes the dance back out, or puts your own version back if you chose to update a dance you already had. A dance you have changed since, or added to a program, is kept.
- A scrubbed diagnostics export now keeps the short, fixed description of a failed update download, online import or published-collection download, so a report can tell a timeout from a 404. Other error messages are still left out.
- The FAQ now lists where the diagnostics log is on Windows, macOS, Linux, Android and iOS.
- A file someone shared with you now ends its import with the same summary as any other import: what happened to each dance and to its programs, any dance that could not be imported, and Undo until you choose Done. It used to show one count of everything, with Undo for a few seconds.
- The dances a shared file adds now get your default import tags, as every other import from the import screen does.
- After seeding figure shorthands from a Caller's Companion file, the message offers Undo.
- Duplicating a program now clears its event date, as it already cleared the status, performed marks and pay. The copy no longer adds a second calling-history entry on the original's date.
- A program someone shares with you now arrives as a Draft, with the sender's performed marks and event date cleared, so their gig no longer shows up as your calling history.
- Receiving an updated version of a program you already have now adds it as a new program beside yours. It used to overwrite your copy, including your own date, marks and edits.
- Calling history dates each call by its program's event date, however late you mark the dances performed. Marking Saturday's dances on Monday no longer records them on Monday, and changing a program's date moves its history with it. A program with no event date is still dated by when you marked the slot performed. The Last called sort follows the same date.
- Dance and program share files, and Export JSON, no longer include your program pay, your Perform dialect or your star ratings. They still travel with Device Sync and in your backup.
- In set lists, a formation you have given your own colour now keeps that colour on the row, instead of the built-in tint for its formation family. Formations you have not coloured keep the family tint, and mixers always keep the mixer accent.
- In Perform mode, the down and Page Down keys scroll a card that is too long to fit before moving to the next slot, so a keyboard or page-turner pedal can read to the end of a long dance. Up and Page Up scroll back to the top before going back.
- The More batch actions menu is now grouped: rating and status, then tunes and custom field, with a divider between.
- New circle figures now start at 3 places, new allemande figures start at 1½ turns, new star figures start with the left hand, new poussette figures start with the larks (first roles), and new square through figures start at 2 places and 8 beats. Roll away and orbit now start with the larks, arch and dive with the twos, box the gnat with the neighbors, and figure 8 with a direction of above. New box the gnat, box circulate, pass the ocean and long waves figures start balanced, with the beats to match. Saved figures that never stated one of these values now show the new default (balance stays off for a figure that did not state it); figures that stated a value keep it.
- Turning on Online search now ends selection mode instead of leaving a hidden selection behind.
- A selected dance that is deleted, or removed by another device, now leaves the selection instead of still being counted.
- Wording is now consistent in US English with sentence case: "Color" instead of "Colour", "canceled", "recognize", "customize", and labels such as "Developer options", "Back up + reset" and "Soft dark" instead of Title Case.
- Each thing now has one name in English. Text the app could not read as a figure is an "unrecognized figure" (your own figures under Custom Figures keep that name), deleted dances and programs are in "Recently deleted" rather than "the trash" or "Deleted items", the people who wrote a dance are "authors" everywhere (including the "Author details" dialog), "Add note / waltz" is "Add note or break", and the large-print screen is "Perform mode".
- The User Guide and its App terms page use the same names, and App terms gains entries for Author, Recently deleted, Share file and Unrecognized figure.
- Leaving a figure's Move box without pressing Enter now uses what you typed when it is exactly a move's name, or one of your shorthands. Anything else goes back to the figure's move. In the dance editor, Save, closing the figure and opening another one do the same, and going back with such a name or shorthand still in the box asks before discarding it.
- A figure row that is not complete enough to be saved, such as a meanwhile group with one side filled in, now says so on the row and under Warnings in the dance editor, instead of being left out of the saved dance without a word.
- With Free-text entry on, the Done button under the Type a figure box is now Finish adding. It adds a line still in the box before closing it, instead of throwing the line away.
- An alternate dance counts as called only once you mark that slot performed. Listing a dance as an alternate no longer raises its "called ×N" count, puts it under the Called filter, adds it to its calling history or venue repeats, or makes it the evening's closer in the half stats.
- Mark all performed, in the program builder and on a program's summary, no longer marks alternates, and neither does setting a program's status to Performed. When an alternate is left unmarked, the confirmation says so; mark the alternate you used yourself.
- The Collection search bar now finds dances that contain all of your words, wherever they appear: "Kaynor petronella" finds a Bob Kaynor dance with a petronella in it, where before it looked for that exact phrase and found nothing. Figure and role names of several words, such as "do si do", still count as one word.
- Settings › Defaults › Collection card fields now also chooses what the program dance picker's rows show.
- Mark all performed now also sets the program's status to Performed, so a finished gig no longer stays a Draft on the Programs list. This is on by default: turn off Mark all performed sets the status in Settings › Program › Calling history to keep the status separate. Undo puts the marks and the status back together.
- The status field in the program editor now says what saving a change to Performed does: it marks every unmarked dance except alternates, and changing the status back keeps the marks.
- Re-import onto in the import review now replaces only a dance's figures, formation and progression, as Re-import choreography on a dance already did, whatever the file or source: a share file, a Caller's Compendium file, a published collection, a Caller's Companion .USR file, ContraDB or The Caller's Box. If the incoming version has no figures the app can read, your figures are kept. Your title, authors, notes, walkthrough, status, rating, tags, links, tunes, custom fields and source citations stay as they are. Before, a re-import replaced the whole dance, and a Caller's Box or ContraDB re-import erased your rating, tags and links.
- The import review no longer says a re-import will overwrite a dance. A note above Import says how many dances a re-import will update (their figures, formation and progression, and how many also take the title and credit), and Import and edit on a re-import row asks to re-import onto the dance rather than to replace it. Same dance — replace still warns that it overwrites.
- Settings › Appearance › Tag colours now opens the Tags manager, where a tag's colour is set from its menu.
- Renaming an author to a name another author already has, in the dance editor or the Authors manager, now offers to merge the two instead of refusing. The dance being edited follows the merge, and Undo puts both authors back.
- Notes on imported dances, update checks, Device Sync decisions and custom-field setup now use plain words instead of developer terms such as "stub", "taxonomy default", "sha256", "peer record" and "machine key". A custom field's Boolean type is now called Yes/No.
- The program editor's Save button reads "Save changes" instead of "Save *" when there are unsaved changes, and "Wi-Fi" is spelled the same way throughout Device Sync.
- App language, Reduce motion, Auto-size Perform cards and the Perform stage theme now stay on each device instead of syncing, so connecting your phone to Device Sync no longer changes the language or Perform look on the laptop you call from. Your theme still syncs, and a backup still restores all four. Until you update every device, one still on an older version may say an updated device isn't taking some of its changes; updating the older device clears it.
- With Confirm before delete on, deleting a program now says how many dances lose it from their calling history, for example "3 dances will lose this program from their calling history". The count follows your calling-history settings. The prompt is still opt-in, and swiping a row in the programs list still deletes without it.
- On the Collection and in the program editor's dance picker, Online search is now an icon at the end of the row of search tools instead of a switch inside the Advanced panel; hover over it or press and hold for its description. Filters and Advanced are greyed out while Online search is on, and a full-width source selector appears under the row.
- The "Use advanced query" switch is gone: the Advanced panel's query editor is always available, and any condition you add applies straight away. To set a query aside, delete its conditions.
- Group by category now stays on while you select dances, so the list keeps its sections instead of flattening. Each section header has a checkbox that selects or clears that section's dances in the list; it shows a dash when only some are selected, and it leaves any selected dance that a search is hiding alone. Screen readers announce each header with how many of its dances are selected.
- Deleting a dialect, theme, shorthand, walkthrough snippet, custom field or custom figure now shows a "Deleted" message once it is gone, so you can see the delete went through. Cancelling, or a delete that fails, shows no such message.
- A dance in Recently deleted no longer keeps you from removing a difficulty level, changing a custom field's type, or removing one of a choice field's options. Every such check now counts only the dances and programs you haven't deleted, as venues, tags and the others already did. If you change a field's type, or remove an option, a deleted dance whose value no longer fits loses it. A deleted dance whose level you then removed is backed up without a level, and shared in a program without it unless the level ships with the app.
- Warnings and errors in the dance and program editors, the import review and the theme editor now share one flat notice style, and warnings use the same outlined warning icon throughout.
- Buttons that take an item out of a list show a minus-circle icon, the bin is kept for deleting a record, and the copy button in the figure menu uses the outlined copy icon.
- While the sample dance is the only dance in your Collection, a "Bring your dances in" card offers Import dances and New dance.
- The empty Collection, Programs, Venues, Custom figures and Recently deleted lists now show an icon, a title and a short explanation, with a button to add the first item where there is one.
- "No dances match your search" now has a Clear search and filters button.
- On a wide window, a dance's detail page, the dance editor, Settings and the user guide now keep their text in a centred column instead of stretching edge to edge, so a figure's beats stay next to its words.
- In the dance editor, Type and Formation are labelled inside their fields, like Title, instead of by a heading above them.
- Section headings in Settings and the dialect editor now keep their capitalisation instead of being forced to upper case, and screen readers announce them as headings. Snackbar messages now float above the screen's controls everywhere, as the Undo messages already did.

### Fixed

- Device Sync checks whether an author, tag, source or custom field you deleted on another device is still in use faster on a large collection, so a sync pass spends less time on those checks.
- A figure line that states an amount the app cannot read, such as "Circle Left 3/4, form ring", now stays as your text instead of becoming a figure with a different amount ("Circle Left 3/4, make short waves" used to save circle left 4 places).
- "Larks allemande Left 1.5 (face P)" and similar lines with words after the amount now keep the amount you wrote instead of "once".
- "Neighbor 2 Do-si-do" now reads as a do-si-do with your next neighbor, not a do-si-do twice, and "Neighbor 1 allemande Left 3/4" turns ¾, not 1¾.
- "Pass through along (NR) (optional)" keeps the right shoulder alongside the note "optional".
- A failed update download now says why: a server error, a full disk, or a folder the app cannot write to, instead of always blaming your connection. A failure during the transfer or while saving the file is also recorded in Diagnostics.
- Published collections now tell you whether you are offline, need a newer app version, or the catalog is unavailable, and offer Retry. Failures are recorded in Diagnostics.
- The loader shown while an online dance preview is fetched can now be cancelled.
- A Caller's Companion library now brings each dance's formation across as it was recorded: counterclockwise Beckets stay counterclockwise, and four facing four, triplets, triple minors and longways keep their shape instead of becoming duple improper.
- Circle and scatter mixers from Caller's Companion are now marked as mixers, and your own description of a dance's starting position is kept as the formation's detail.
- Alternates in Caller's Companion sets now come across as alternates instead of ordinary dances.
- A Caller's Companion dance with more than one level checked, such as Easy and Intermediate, now comes in with a level of its own named "Easy/Intermediate", placed between Beginner and Intermediate in your list of levels, instead of with no level. A level you already have with that name is used, and undoing the import removes a level it added unless one of your dances uses it. The import review says which level will be added.
- A Caller's Companion library now brings across each dance's calling notes, other notes and where it came from, which were lost before.
- Dances you marked with a break in Caller's Companion are now followed by a Break slot in the imported program, and sets that hid their alternates keep them hidden.
- "Circle L", "Larks pull by L", "Slice L", "Larks pass R shoulder", "Neighbor alle R 1.5" and "Zig L, Zag R", as Caller's Companion writes them, now come in as the figure with its direction, hand or shoulder instead of text, and "R&L" as a right and left through. This applies to imports and to figures you type, and Re-check unrecognized figures picks it up for dances already imported. A lone L or R anywhere else, such as in a note about who stands where, stays as written.
- A Caller's Companion line that names several figures separated by commas, such as "Slide Left, Circle Left 3/4" or "N1 pull by R, N2 pull by L", now comes in as those figures, instead of text or one figure noting the rest. Each keeps its usual beats and the last takes what is left, except that a figure that takes no beats, such as a form short waves without its balance, takes none; a line where nothing is left stays as text.
- From Caller's Companion, "Partner R-hand balance, box the gnat" comes in as one box the gnat with its balance, "Circle Left 3/4, Partner Roll Away with half sashay" as a circle with the roll away during it, and "Partner swing, face down" as a swing ending facing down. A closing "face new Neighbors" is kept as the figure's note.
- "Partner R-hand balance" and "Neighbor RH-balance" now come in as a balance with its hand, in imports and in figures you type.
- A hey written as Caller's Companion does, such as "Half Hey, Robins start right shoulder", "1/4 Hey, Partner start Right shoulder" or "Left diagonal Half Hey, …", now comes in as a hey with who starts, the shoulder and the length, instead of text. A ricochet on a half hey that Larks or Robins start is kept too. This applies to imports and to figures you type.
- "New Neighbor swing" and "Corner allemande Left 1.0", as Caller's Companion writes them, now come in as a swing with your next neighbor and an allemande with your first corner, instead of text. "1st corner" and "2nd corner" work too. This applies to every import and to figures you type.
- "Ring balance, spin to the right", as Caller's Companion writes it, now comes in as a petronella with its balance instead of text, and a bare "Ring balance" as balance the ring. This applies to imports and to figures you type. A line that adds another clause after a comma ("…, face new Neighbors") still comes in as text for now.
- "Neighbor Roll Away" and "Partners roll away" now come in as a roll away with your neighbor or partner, instead of one where the neighbors roll each other away. "Neighbor rollaway w/ half sashay", as Caller's Companion writes it, now comes in as a roll away too, and a note like "(Robins roll R, Larks step L)" sets who rolls the others away. This applies to imports, to figures you type, and to figures Re-check unrecognized figures reads again; roll aways already structured in your collection are unchanged.
- A box circulate on a line of its own, imported or typed, now includes its balance in 8 beats and leaves it out in 4. Before, a box circulate that did not say either way always showed a balance.
- A Caller's Box line that names its subject in a leading bracket, such as "[Ones] Box circulate", no longer shows that subject as assumed.
- "Balance wave and slide to the right", as Caller's Companion writes it, now comes in as one Rory O'More with its balance, instead of a balance noting the slide. "Wave balance, circulate" comes in as one box circulate with its balance instead of text, and "(Larks cross, Robins loop R)" after it says who crosses. This applies to imports and to figures you type.
- In Settings, turning the balance on or off in a default for form short waves, a Rory O'More or a petronella now saves the beats that go with it.
- "make short waves", "make short wave" and "make wave of 4" now read as form short waves, so "Circle Left 3/4, make short waves" from Caller's Companion comes in as the circle followed by the wave.
- A square through on a line of its own, imported or typed, now includes its balance when its beats leave room for one (square through 2 in 8 beats) and leaves it out when they do not (square through 2 in 4, or 3 in 8). A line that says "without hands" still has none.
- "Partner R-hand balance, square through 2" and "Neighbor Right-hand balance and square through two", as Caller's Companion writes them, now come in as one square through with its balance, started by that pair with that hand, instead of text. A pass list after it, such as "(PR, N2L)" or "(Neighbor R, Partner L)", says who comes second, and "to new Neighbors" is kept as a note.
- A Caller's Companion pass list on a square through with hands, such as "Square through 3 (NL, PR, NL)", now sets who passes and by which hand. Before, the list was dropped and the square through showed partners by the right; one that looks like a pass list but cannot be read is now kept as a note.
- Squares imported from The Caller's Box keep the corners in their pass lists: C1, C2 and C3 come in as first corners, opposites and third corners, so a grand right and left or a hey that names them keeps its figures instead of becoming text, and a square through, cross trails or wave balance that names them keeps who it is with. Caller's Companion's "Corner 1", "Corner 2" and "Corner 3", "third corner" and "opposite" are read the same way, in imports and in figures you type, including a roll away with your opposite.
- A Caller's Companion dance credited to someone "and others" no longer creates a choreographer called "Others". You get the named choreographers, and a "Choreography: … and others" line in the dance's calling notes.
- When you import a Caller's Companion title filed with its article at the end, such as "Baby Rose, The", you get "The Baby Rose". This covers The, A, An, La, Le, Les and L'.
- When you import a dance you already have, "Bastringue, La" and "La Bastringue" now count as the same title.
- On Android, a saved `.ccshare` file can now be opened with Open with or picked from Settings › General › Import…, even when the phone labels it as a generic file. The app checks the file and says so if it isn't a share file.
- The program matrix no longer flags the last dance before a break and the first dance after it as sharing beats with an adjacent dance (or sharing a phrase). A break separates two dances; a waltz or a note between two dances does not.
- "Box circulate (Larks cross)" and "Circulate (Robins cross, Larks loop L)", as Caller's Companion writes them, now say who crosses and which way the others loop, instead of keeping the bracket only as a note. This applies to imports and to figures you type.
- "Box circulate, balance the wave" now stays as text, instead of becoming a box circulate that shows its balance first. From Caller's Companion, "Box circulate, balance the ring" comes in as the box circulate followed by the balance.
- Importing a dance from online search, including while adding one to a program, no longer adds a silent second copy of a dance you typed in yourself with the same figures: the app asks first, as it does for a dance from another archive.
- Importing a program from ContraDB now uses a dance you already have with the same figures instead of adding a second copy of it.
- A dance in Recently deleted keeps its title, marked "(deleted dance)", in a program's builder, matrix and summary, as it already did in Perform. Its figures stay in the matrix, the printed and shared set list shows its title instead of "Untitled dance", and sharing a program with its dances includes it.
- Every view of a program now gives the same count: the number of dances it is planned for, without alternates or the break. The builder, the summary's Set list heading and the Add to program sheet show it in dances, as the Programs list does.
- The set list, its text and PDF, and the builder number only the dances, so a break no longer takes a number such as "5. Break".
- Cutting or moving a dance that has alternates makes its first alternate the primary in its place, instead of quietly turning its alternates into alternates of the slot above. Screen readers announce which alternate took its place.
- The matrix's Show alternates and Show phrase labels buttons now show whether they are on, and screen readers report their state.
- A change you make in Perform no longer overwrites a change to the program that arrived while Perform was open, for example from Device Sync. Your change is saved on top of it, Perform switches to the newer program, and it tells you so. Undo, during Perform or just after, takes back only your change.
- Undo after adding a dance to a program takes that dance back out without undoing other changes made to the program since.
- Deleting a program from the builder saves your unsaved edits first, so the program in Recently deleted, and the one Undo brings back, is the one you were editing.
- Each new program now keeps its own draft, so two new programs no longer overwrite each other's. A draft left by a new program you never saved is offered back by its title, as another new program.
- Rotating a tablet while performing a program no longer loses your place: when you leave Perform, Perform this program still picks up where you left off.
- The import summary now lists its notes, such as a link to a related dance that was left out because that dance was not imported, or a program slot whose dance is not in the file.
- Settings › General › Import… now offers published collections, as the Collection's Import dances does.
- Choosing a file to import that isn't UTF-8 text, or that can't be opened, now says so instead of doing nothing.
- Opening a full backup with the app now says it is a backup and points to Restore from a backup, instead of saying the file had no dances.
- The app now opens even when its startup clean-up of deleted items past their keep period fails, for example on a nearly full disk. The clean-up is tried again the next time you open the app.
- Closing the app while a sync is running now says "Closing…", saves open editors' drafts first, and waits at most ten seconds for the sync instead of until it finishes.
- On a phone or tablet, a dance or program you are editing has its draft saved as soon as you switch away from the app, so your last few keystrokes are kept even if the phone closes the app in the background.
- The prompt to restore an unsaved draft now says when the draft was saved, and warns you when the dance has changed since, so restoring it doesn't silently replace a tag, rating, sync or re-check that came later.
- Each new dance now keeps its own draft. A draft left by a new dance you never saved is offered back by its title, as another new dance, instead of as the dance you just started, and a dance started from a program slot no longer offers one.
- A beat count you typed by hand stays protected from automatic recalculation after Undo, Redo or restoring a draft, as it is when you open the dance.
- Figure notes and unrecognized figure text in a restored draft, or on screen when you change dialects while editing, are saved with the right roles, so a custom dialect's role words are no longer stored as plain words.
- Your Move defaults now apply to figures you type with Free-text entry, as they do to a move you pick, except for what you type in the line: with a full-hey default, "hey" gives a full hey and "half hey" still a half hey.
- Pressing Enter in a figure's Move box now chooses the move named exactly by what you typed ("star" is a star, not a star through), then your shorthand with that token, before the first move whose name merely contains it.
- Retyping a figure in its Move box, in a dance or in your default figures in Settings, now keeps its note, walkthrough step and progression mark, as picking a new move does.
- A meanwhile group's shared beats now follow its longest side, and a modifier group's its core, until you type a count for the group, however the group was made. Before, a group took its first side's count when grouped or added (so a 4-beat balance grouped with an 8-beat swing got 4), or 0 when typed or made in a shorthand.
- Deleting one of your own figures or combinations now says how many of your shorthands are for it, and that typing them will be read as ordinary lines.
- With Free-text entry, a turn amount spelled out ("petronella two times", "allemande left three quarters") now keeps the line as an unrecognized figure, as the same amount in figures does.
- A note on one side of a meanwhile group, or on one figure of a modifier group, now shows in brackets after that figure in the list, on the dance's page, in Perform and when printed.
- With Free-text entry, a line such as "petronella twice" or "circle left 3/4 and pass through" is now kept as an unrecognized figure instead of becoming a figure with the wrong turn or beats and the rest hidden in its note. Re-check unrecognized figures follows the same rule.
- With Free-text entry, a count in bars ("neighbor swing 2 bars") is now kept as a note on the figure for every move, as the guide says.
- A dance's page now warns, as the editor does, when its figures' beats don't add up to its phrase structure.
- Rewriting the text of an unrecognized figure the app couldn't read now removes its "couldn't parse" badge, and Re-check unrecognized figures leaves it as you wrote it.
- Printed and saved PDFs now use the paper size you pick in the print dialog instead of always A4, so a Letter printer no longer shrinks or clips the page. The programming matrix PDF is landscape on that paper.
- A set-list or dance PDF now has "Page x of y" on every page and the title running along the top from page two. The programming matrix repeats its heading row on every page.
- "Set list and figures" now adds a card for a dance that has calling notes or a walkthrough but no structured figures, when you've selected those fields.
- Backup file names are dated by your device's clock rather than UTC, so an evening backup is no longer named for the next day.
- Shared dance and program files keep the letters of the title in any script, such as "Contredanse à la française" or a Japanese title, and no longer end in a stray underscore.
- The programming matrix PDF now suggests its own name, the program title followed by "Programming matrix", so it no longer collides with the set-list PDF. Program files and PDFs also end with the event date.
- Leaving a figure shorthand, a custom theme, a venue or a custom field with unsaved changes now asks "Discard changes?" first, as the dance and program editors do, instead of losing what you typed. The venue and custom-field sheets no longer close when swiped down; close them with Cancel, or with Back or a tap outside, which ask first when there are changes.
- The dance and program editors now show a "Draft not saved" icon in the top bar when they cannot write your autosave draft (for example, when the disk is full), and the first such failure each session is noted in Diagnostics by error type only. Before, a failed draft write was silent.
- Choosing "Same dance — replace" for an imported dance no longer clears the star rating you gave it when the incoming file has no rating. A rating the file does carry still replaces yours.
- Closing the app while its window is full screen no longer makes it reopen at full-screen size.
- On a phone or tablet, closing the share sheet without choosing a destination no longer reports "Backup exported." or silences the overdue-backup reminder. The same goes for exporting the diagnostics log.
- A backup that holds pay or a Perform dialect on any program now needs version 0.8.0 or later to restore. Versions 0.5.2 to 0.5.4 used to restore it without those details; they now refuse it instead. Versions 0.6.0 and 0.7.0, which restored it in full, now refuse it too, because a backup can't tell them apart from 0.5.x.
- On a Mac, saving a backup over an older one checks for free space first. If the disk is too full, the app says how much the backup needs and how much is free, and leaves your earlier backup unchanged instead of overwriting it with a cut-off file.
- Import and edit no longer says "Couldn't import that dance to edit." for a Caller's Companion dance that has a value in one of your custom columns.
- A Caller's Companion dance brought in with Import and edit now keeps its place in your programs and related dances when you import the rest of the file, instead of showing as "Dance not imported".
- Renaming a dialect now carries the new name to every program that uses it, including programs in Recently deleted, so they keep their Perform dialect instead of falling back to your active one.
- Saving a dance with a line still in the Type a figure box adds that figure first, as pressing Enter would. Leaving the editor with a line in the box asks before discarding it.
- The beat Total no longer counts a meanwhile or modifier group that is not complete enough to be saved.
- A figure row with no move but a note is saved as an unrecognized figure holding the note, instead of being dropped with its note.
- Undo pressed straight after typing undoes the typing, instead of losing it and undoing the change before it.
- A load error now offers Retry on the tag colours screen, the Collection search, the dance editor and the program editor, so a passing failure no longer means leaving the screen and coming back.
- A dance that fails to load says "Couldn't load this dance" with Retry. Before, it said "Dance not found", as if the dance had been deleted.
- Device Sync shows "Couldn't check for conflicts" with Retry when the check fails. Before, the row was hidden, which looked the same as having no conflicts.
- When deleting a Device Sync store succeeds but this device can't disconnect from it, a dialog now says so and points to Disconnect this device. Before, the message was a snackbar that disappeared after ten seconds.
- Deleting a custom field that fails for any reason other than being in use now says it couldn't delete the field. Before, nothing happened.
- A dance marked performed by setting a program's status to Performed no longer shows the day before the event in its calling history for callers west of UTC.
- Your Date format setting now applies to calling history and to printed and emailed set lists and PDFs, and System default now includes the year.
- When Undo can't be completed (a full disk, a locked database), the app now says so instead of failing silently. This covers every Undo prompt, including Undo after importing a program.
- Clear log in Diagnostics now tells you when the log can't be cleared, and keeps the entries listed.
- Changing level, rating, tunes or a custom field on many dances at once now says when the change can't be saved. Their Undo is now all-or-nothing, and undoing a custom field puts back only that field.
- The batch Edit custom field dialog now has the same + button as the dance editor for adding a new option to a choice field.
- Duplicating a dance is now a single save, so it can't leave behind a twin with the original title. The copy keeps its related-dance groups, and the dances it relates to link back to it.
- Tapping an online search result again after Cancel no longer starts a second download while the first is still running.
- The custom themes note in Settings now says they sync to your other devices, instead of claiming they stay on this device.
- Leaving Perform on a single dance no longer promises you can resume where you left off, because the next session starts fresh.
- The error card no longer says the app "recovered", and the Copy details button on the startup error screen now removes file paths from the stack trace, as the error card does.
- The Undo, Redo and Search tooltips show the shortcut for your platform (Cmd on macOS and iOS, Ctrl elsewhere).
- The macOS and Windows app details now credit Caller's Compendium contributors under the AGPL-3.0 instead of "All rights reserved".
- macOS, Android 13+ and the Windows installer now list the app's languages (Danish, Dutch, English, French, German, Japanese).
- Shorthand previews, your figures' shorthand rows, the shorthand seed list, the combination editor, the import-review figure comparison and sync-conflict shorthand values now show a figure's balance, hall direction and hey length, and follow Show turns as decimals and Auto-convert all discouraged terms, so two different figures no longer look identical.
- The Programs list now follows Ignore leading articles when sorting, so "The Spring Fling" files under S.
- Quick search (Ctrl-K / Cmd-K) ignores accents, lists an exact or starting-with title ahead of other matches, and orders titles without regard to case or a leading article.
- Typing the first letters of a name such as "Roodman" or "Rolling" no longer matches nearly every dance through hidden role text in the figures, while real moves such as "roll away" are still found.
- The Reduce motion switch, when on, now also turns off the fade between themes and the app's own animations, and the program matrix's column-hide button no longer fades when it is on.
- The Last called sort now follows the same rules as the "called ×N" count: it honours Require "mark performed" and Track calling history for all callers, and dates a dance by its program's event date when no slot is marked performed, instead of leaving it among the never-called dances.
- Changing the default caller in Settings, or receiving a change by sync, updates Collection's "called ×N" counts straight away instead of after a restart.
- Check for updates now says "Couldn't check for updates right now" when it can't reach or verify the update service, instead of "No update found". If the update service has a release in a form this version can't read, it says a newer version is available from the Releases page. The automatic check on start-up still stays quiet.
- Turning a custom field's Searchable setting off now keeps its values out of the search bar as well as the Filters panel, so a private note no longer turns up in an All fields search.
- Searching for "true" or "false" no longer matches every dance that has a yes/no field set. Find a yes/no value with its filter instead.
- The **System default** date format now follows your device's language and region instead of the app language, so an English-language app on a phone set to Danish shows `15.7.2026`. It uses all-numbers dates, which keep the year. A region with no single date order (Belgium, say) uses your device language's default; pick a fixed format if you want another.
- When the app is set to a language other than English, every User guide page now starts with a one-line notice that the guide is in English.
- The **System default** date format now follows your device's region even when your device language has no variant for it. An English-language phone in Denmark, Sweden or the Netherlands shows `15.7.2026`, `2026-07-15` or `15-7-2026` instead of US order.
- German now calls a beat a "Schlag" (plural "Schläge") everywhere a figure's length is shown, instead of "Takt", which means a bar. Affects figure lengths, the dance editor's totals, the programming matrix, exports and the settings texts.
- Setting a program's status to Performed no longer loses its performed marks when you save the program again or adjust it in Perform.
- An adjustment in Perform, opened from the program builder, now saves only that adjustment. Your other unsaved edits in the builder stay unsaved until you save or discard them, unless Auto-save program changes is on.
- Importing a Caller's Companion .USR file again, or opening a shared program that uses a dance you already have, no longer turns that dance's places in your programs into "Dance not imported" notes. A dance the review recognises as one you already have stays linked in every program that uses it when you leave it at Skip.
- A shared file now imports when it has a custom field with the same key as one of yours but another name or other display settings, such as Caller's Companion's "Card" and "card". Your field is used as it is, with your name, choice order, Show in list, Searchable and Include in sharing settings. Before, the whole import failed with "Couldn't complete the import."
- When a shared file's custom field has the same key as yours but another type or other choices, its values now go into the field with your key plus "_2", or the next free number (added the first time, and used again when the same file comes back), and import review says so before you import. Your own field is not changed. Before, the whole import failed.
- Importing a shared file no longer brings back a tag, custom field or published source you had deleted, or adds a new one, when only a dance you re-imported or skipped used it.
- A Caller's Companion .USR dance you re-imported with Import and edit no longer gets the file's related-dance links when you then import the rest, as a re-imported dance never does.
- A Caller's Companion .USR re-import no longer notes a related-dance link left out for a dance you re-imported, which gets no links from the file anyway.
- Dragging down on any screen, dialog or sheet now dismisses the on-screen keyboard on mobile, in every text field rather than only some of them.
- Permanently deleting a dance or program that Device Sync has shared now removes it from Recently deleted. Before, it stayed there for good, with all its content, even though the app said it was deleted. Its names, notes and other content are erased from this device, from backups you make from now on, and from your other devices when they next sync; only a small deletion record is kept, so those devices delete it too. A program that included the dance keeps its title as a line of text. A device still on an older version shows the deletion record as an untitled "—" entry in Recently deleted until it is updated; don't restore it there. Items you permanently deleted in an earlier version are cleaned up the next time the app starts; one a program or another dance still includes keeps its title until nothing does, and those are left as they are.
- A dance or program that Device Sync has shared is now cleared when it has been in Recently deleted longer than your "Keep recently deleted items for" setting, instead of staying there for good. As with Permanently delete, its content is erased on all your devices and only a small deletion record is kept; a dance that a program or another dance still includes keeps its title until nothing does. The setting syncs, so it applies on all your devices. If one of your devices still runs an older version, Device Sync may show a notice about the item on each sync until that device is updated; nothing is lost.
- Searching for a published source's new title or author finds the dances that cite it as soon as you edit the source.
- Device Sync no longer asks you about another device's rename onto a name that a deleted tag or author holds here. The deleted one gives the name up and the rename goes ahead. It also stops asking while the record holding the name is already on its way to another name; the rename waits until it has moved, then applies.
- Emptying old dances from Recently deleted no longer erases a tag with a colour, an author with contact details or a deceased mark, or a source with an author, year, link or notes, just because the purged dances were the last to use it. The entry stays in your collection as unused; the managers that show it as Not used arrive in a later release. Entries with no details are still cleaned up.
- The import review now says a dance matches an existing one by title and author, which is what it actually compares, instead of title and caller.
- The Device Sync storage warning's button now carries the same name as the setting it turns on, Skip unused imported dances.
- After Back Up + Reset saves your backup, the final confirmation button says Reset rather than repeating Back Up + Reset.
- The startup error screen no longer shows an internal error type name; Copy details still includes it.
- A custom number field's "Enter a number" message, Yes/No custom-field values on a dance's page and the file-type names in the system open and save dialogs now follow the app's language.
- Import review counts for program notes, failed records and unreadable records now read correctly for one item and for several, in every language, instead of "(s)".
- The app now knows how it was installed. Copies from the App Store, TestFlight or Google Play no longer offer updates (the store updates them), and Settings › Updates says so. They still warn you about an end of support if Check automatically is on, and Get update on that warning opens the store. If you run the Windows zip or the Linux tar.gz, the update message now tells you to download the new archive from the release, instead of offering an installer that would put a second copy on your computer.
- Undo after importing a program from a title list or from ContraDB now also removes the dances it imported for that program, and leaving the title-list screen without importing removes the dances it looked up online.
- Importing a program while offline now says it couldn't reach the online archives, instead of reporting every dance as not found. The online lookup stops at the first connection failure, shows its progress, can be cancelled, and stops when you leave the screen; an offline or cancelled ContraDB import creates no program.
- Resolving a program's titles online no longer imports a Caller's Box dance that has no figures, matching Collection's list-of-titles import.
- A dance picked on the review screen for a program's ambiguous title no longer gets your default import tags, as Settings describes.
- Restoring a dance from Recently deleted brings back its level and any custom field it uses, if you deleted them while the dance was there. Before, the dance came back with its field values hidden, and saving it could fail. Restoring a program brings back its saved venue the same way, instead of leaving it without one.
- Duplicating a program whose saved venue has been deleted works again; before, nothing happened. The copy keeps the program's typed venue, if it has one.
- A shared dance or program whose dances have a related-dance link now imports. Before, that dance was left out, a program slot showed "Dance not imported", and the message still said the import succeeded. A related link now comes along when its dance is imported from the same file, or when you received that dance in an earlier file and it is in this one too or the sender added it by hand.
- A dance with a video or web link imports when it comes back to a library that already has that link, such as a dance you shared and a friend sent back.
- After importing a shared file, the message says how many dances could not be imported, if any.
- Choosing Permanently delete in Recently deleted now removes only the item you picked. Previously it also erased every other dance or program that had been in Recently deleted for more than 30 days, even if Keep recently deleted items for was set to 90 days or Never.
- The Recently deleted programs screen now follows the retention setting, as the automatic cleanup already did, instead of always counting down from 30 days. The setting is now labelled Keep recently deleted items for.
- On a phone, the Add a dance picker no longer draws its add, view and in-program buttons over the dance title; the title now has its own room.
- In Perform, the beats label beside each figure stops growing past a fixed size at large text, so the figure keeps its width.
- The Tap tempo sheet scrolls when the screen is too short for it, instead of overflowing, and its title wraps at large text.
- At large text on a phone, Settings rows with a button (Import dances, Re-check unrecognized figures, Back up, Restore) put the button under the description instead of squeezing the title.
- The advanced-search group headers wrap at large text instead of running off the screen, and a long dance title in the program matrix chips is shortened with an ellipsis.
- The import-gap warning icon is easier to tap, and the desktop sidebar's Search and User guide entries are announced as buttons by screen readers.
- On a phone, a program slot's row in the builder no longer squeezes its title to a few letters or runs off the screen for an alternate. Each row keeps its drag handle and **…** menu, and the menu now holds **Move up**, **Move down**, **View details** and **Cut**, so you can still reorder without dragging.
- On a phone, the program builder and a saved program's summary (and the summary pane wherever it is narrow) keep **Perform** and **Export** on their toolbar and move **Mark all performed**, **Duplicate** and **Delete** into a **More actions** (⋮) menu, as a dance's detail screen already does, so the program's title has room.
- Importing a Caller's Companion .USR file again to pick up new sets now works when you already have every dance in it. Import was unavailable when every dance was left at Skip; the review now also says how many programs the file includes.
- A stray tap outside, Escape or Back no longer throws away what you typed in the small edit dialogs: adding a difficulty level, editing a walkthrough snippet, a figure's notes in the Glossary, an author's details, and renaming a matrix column. Once the text has changed they stay open; Cancel and Save still close them.
- A problem with a figure shorthand's token now shows on the token field, and a problem with its figures shows beside the figure list and scrolls into view, instead of appearing in a line at the top of a page you have scrolled down.
- If Device Sync had a conflict waiting about App language, Reduce motion, Auto-size Perform cards or the Perform stage theme from before you updated, it no longer appears or fails when you try to resolve it. These settings stay on each device now, so there is nothing to choose.

### Removed

- On a Mac, the menu bar no longer has an Edit menu. Cmd-C, Cmd-X, Cmd-V, Cmd-Z and Cmd-A still work in text, and right-clicking text offers Copy.

### Data / Migrations

- Database schema v41 adds lookup indexes over the author, tag, source and custom-field columns of the dance join tables. No data is changed.
- After updating, the search text for your saved figures is refreshed once so it matches the new defaults. Your dances themselves are not changed.
- On first launch after updating, the search index is rebuilt for the dances holding a value in a yes/no field or in a field with Searchable off. No dance data is changed.
- On startup, any shared dance or program you permanently deleted in an earlier version, which stayed in Recently deleted, is reduced to its deletion record and hidden.
- The database moves from schema v40 → 41: adds lookup indexes over the author, tag, source and custom-field columns of the dance join tables. No data is changed.
- The Contra taxonomy moves from v37 → 38: a documentary version marker only, so your database is not rewritten. Recognition changes: the third-corners and opposites tokens are now recognised, and the editor's defaults for new figures are updated (for example a new box circulate starts balanced and 8 beats long). Existing figures keep the values they already have.

## [0.8.1] - 2026-10-26

### Added

- Re-import choreography can now take a Caller's Box or ContraDB link or ID number, so a dance whose title is spelled differently at the source (A-1 Reel against your A1 Reel) can still be refreshed.
- When an imported dance may be one you already have under a differently written title (A-1 Reel {variant} against your A1 Reel (Imp Var), by the same choreographer), the import review and single-dance online import offer to replace that dance. Nothing is replaced unless you choose it.
- Experimental settings now has a **Your figures** row that opens your own figures, where you can add, edit and delete them, as the figure shorthands do.
- You can now sync from the Glossary: a Sync now button sits beside the add button, as on Collection and Programs.
- A custom figure's who and whom parameters now offer partners as the opposite of neighbors (including next, third and other neighbors), and neighbors as the opposite of partners.
- Move wording templates and the wording of your own figures can now word a move differently in some cases: write `[if who is neighbors then neighbor swing else {who} swing]`. A condition can test a value, a list of values with `is in (…)`, whether a detail is filled in, or a number, and join tests with `and`, `or` and `not`. When a condition can't be read, the message under the field says what is wrong and how to fix it.

### Changed

- When Re-import choreography cannot reach a source, or the dance does not exist there, it now says which, instead of a general "could not load" message.
- Re-import choreography now refuses a dance that arrives without any figures (The Caller's Box withholds them for some dances), instead of replacing your figures with an empty list.
- Device Sync does less work on a large collection: when it checks your collection again during the same sync, it reuses what it worked out for records that have not changed, instead of preparing every record again.
- Device Sync writes less to your device's storage when a sync has nothing new: it now updates its record of what your devices share only for the items that changed, instead of rewriting all of them on every sync.
- The Collection tab now uses a flipped stack-of-cards icon, so it no longer looks like the Glossary's open book.
- The Collection's search controls take much less room, so more dances fit on screen: Search in now sits beside the search bar, and Filters, By phrase and Advanced are a row of buttons that each open their panel. Everything is still one tap away, and a closed panel's button shows that it is still narrowing the results — how many filters are active, or “Advanced (on)”. The program builder's dance picker works the same way.
- A figure or term of your own's **Description** is now called **More Details**, and it's optional.
- Custom Figures no longer needs Show Glossary: you can turn it on, edit your figures and use them in dances with the Glossary hidden.
- If you turned Custom Figures on in an earlier version and later turned the Glossary off, the setting was greyed out but kept its "on". It now takes effect, so your own figures show again everywhere Custom Figures shows them. Turn Custom Figures off in Settings › Experimental to hide them again; nothing is deleted either way.
- A Finalized program's status chip is now green in every theme, so it no longer looks like a warning beside Broken.
- Buttons that delete, discard, reset or replace your data now all look the same: red, so they never look like an ordinary confirm.
- Dialogs no longer stretch across a wide desktop window; long messages wrap at a comfortable reading width.
- The Programs toolbar's ⋮ menu is now at the end of the toolbar, as it is in the Collection.
- A disabled text field now keeps the same rounded corners as the fields around it.
- A parameter of your own figure can no longer be named `if`, `then`, `else`, `not`, `and`, `or` or `is`. A figure that already has one is marked **Needs repair** until you rename it.
- The message under a move wording template that can't be read now says what is wrong and where, instead of only that it is invalid.
- Square brackets in a wording that start with the word “if” now hold a condition. A template saved earlier with such brackets reads as before: the editor shows them starting with an empty `[]`, which keeps them as words.

### Fixed

- The "Same dance (update existing)" warning in single-dance online import no longer says your custom fields will be replaced (they are kept), and now says the title will be.
- "Left-hand star" and "Right hand star" (with or without a turn amount such as "3/4" or "once") are now read as a star left or star right when you type them or import them, instead of becoming a custom figure.
- Caller's Companion imports also recognize a single move written with a hyphenated hand, such as "Left-hand allemande" or "Right-hand pull by". A line where that would be a guess stays a custom figure, for example "Allemande your right-hand lady", a line with more than one move, or one that would need a note. Dances you imported before this keep those lines as custom figures unless you import them again; for stars, "Re-check custom figures" in Settings also picks them up.
- Saving an edit while Device Sync is bringing in changes from another device waits less on a large collection: sync no longer reads your whole collection a second time, just to check for edits you made, before applying.
- When a Device Sync pass brings in changes from another device and then fails, for example because the connection drops while it finishes, those changes now show straight away, settings included, instead of only after the app is restarted. Before, editing one of those settings in the meantime could put the old value back on every device.
- Saving an edit while Device Sync is running no longer waits for sync to read through your whole collection, which on a very large collection could take long enough for the save to fail with "database is locked". A save can still wait while sync applies changes from another device, and, rarely, while sync reads your collection again because a record was deleted or merged at the moment it was preparing what to share.
- Device Sync no longer rebuilds the whole search index each time it brings in changes from your other devices. It now updates only the dances those changes affect, and when nothing it brought in feeds search — a setting or a program, say — it leaves the index alone. A save you make while a sync brings in a few changes no longer waits for your whole library to be reindexed.
- Moving or resizing the window on desktop no longer starts a Device Sync pass when nothing has changed that another device would need.
- With Device Sync on and a large library, the app pauses much less as each sync starts and finishes.
- If Device Sync had to replace a missing sync store a second time in one session, the app no longer asks you to confirm twice.
- Importing a dance that arrives without any figures (The Caller's Box withholds them for some dances) can no longer replace one of your dances with an empty one. The import review and single-dance online import no longer offer **Same dance** or **Same dance under another title** for such a record; it can still be imported as a new dance, and a note says why.
- Re-import choreography's Link or ID now starts on the source the dance was imported from, so a ContraDB dance's ID is no longer looked up on The Caller's Box (and the reverse) unless you switch the source yourself.
- While the Device Sync review screen applies one of your choices, every decision's buttons are disabled until it finishes, so a decision can no longer be submitted twice by tapping another one in the meantime.
- The last item in your Collection, Programs, venues, a dance, a program summary and the editors now scrolls clear of the floating New, Edit or Save button instead of staying hidden underneath it.
- On a short window or a phone turned sideways, the left navigation rail now scrolls instead of cutting off the Guide button.
- Recently deleted now shows an error with a Retry button if it can't load, instead of wrongly saying there is nothing in the trash.
- The “Your choices are saved” message after resolving a sync conflict now goes away on its own, instead of staying until dismissed and hiding later messages.
- A dance's status (Deprecated, Broken, Draft, Variation) now shows the same icon and color on the dance page and in Perform as it does in the Collection list, and wraps instead of running off the screen at large Perform text sizes.
- Added and removed figures in import review now stay readable in dark and custom themes; removed lines are also struck through.

### Removed

- Perform no longer has a separate “Show canonical terms” button, which looked identical to Switch dialect beside it. To see the shared wording in Perform, choose Canonical under Switch dialect; unless the program has its own dialect, that changes your active dialect for the whole app, so switch back afterwards. If you had the old button turned on, Perform now opens in your dialect.

## [0.8.0] - 2026-10-17

### Added

- Importing a Caller's Companion .USR file says when some of its glossary terms were too long to keep, or couldn't be read, and were left out.
- Importing a Caller's Companion .USR file now offers its own glossary terms, while the Glossary is shown: each is added as a term in your Glossary, with its source and notes, after you check it. A term's description starts as its definition; one with no definition, or whose name is already taken, is left out unless you edit it. A term's page shows its source.
- With Custom Figures on, your new figures for the dance's form are offered when you choose a figure's move in the dance editor, inside meanwhile and modifier groups too. A figure you pick reads with its own wording; open it to choose the value of each of its parameters and its beats. A dance that uses one follows later edits to its wording.
- With Custom Figures on, a figure of your own in the Glossary can now be a new figure with its own wording, not only a combination of built-in figures: give it parameters (including options you name and on/off parameters), write how it reads with each parameter in braces, and see how it reads with its defaults. Choose its dance form and its default beats.
- Deleting one of your new figures says how many dances use it; each keeps the wording it shows now, as plain text.
- With Show Glossary on, you can add your own terms to the Glossary: words you define, with no figure, each with a definition, a description, other names and the dance form it's for. Terms need only Show Glossary, not Custom Figures.
- With Custom Figures on, a term can be given a figure: Make it a figure turns it into a new figure with your own wording, keeping its name and other fields.
- With Device Sync on, your new figures, your terms and your shorthands for your new figures now sync to your other devices, once every device connected to your store has this version of the app. Until then they stay on each device, and Device Sync names the device holding them back.
- With Custom Figures on, a figure that comes with the app has Copy as your own figure in the Glossary: it opens the editor on a new figure of your own with its definition, beats, wording and parameters, which you change and save. The built-in figure is never changed, and the copy says what it was copied from.
- With Custom Figures on, the starting, meanwhile and modifier default figures in Settings › Defaults offer your own new figures for the default dance form, and Move defaults links to each of your figures, where its own defaults are set.
- Deleting one of your new figures leaves your default figures with its current wording as plain text, and its confirmation says how many dances in the Trash use it, which keep the line each last stored, and whether your default figures use it.
- With Custom Figures on, a dialect can give one of your own new figures a name or a wording template of its own, starting from the figure's own wording and using its parameters as slots. A program matrix column for the figure takes the dialect's name too.
- Deleting one of your new figures removes its name and wording from every dialect, and its column's place, name and hiding from Matrix columns.
- With Custom Figures on, a Has figure row in the Collection's Advanced search offers your own new figures, to find the dances that use one.
- With Custom Figures on, each of your own new figures that a program's dances use gets a matrix column of its own, which Settings › Program › Matrix columns lists so you can move, rename or remove it.
- A shared dance or program file carries the new figures of your own its dances use, each one's name, description, parameters and wording, but not your notes on it.
- After you import a shared file whose dances use the sender's own new figures, Figures in this file offers them: add the new ones, keep yours or use theirs where they differ, and add a copy where this device has used a figure's id before. Undo takes it all back.
- With Custom Figures on, a shorthand for one of your own figures can stand for a new figure too, with its values and beats: typing it as a whole line in the dance editor adds a use of that figure.
- When a later version of the app comes with a figure named like one of your new figures, the figure's Glossary page offers Rename mine, or Switch to the app's: you choose what each of your parameters and options becomes in the app's figure, then, after a confirmation that counts the dances using yours, those dances, your default figures and your shorthands use the app's figure instead, with the same beats, and yours is removed.
- Settings ▸ Defaults has an Ascending / Descending choice under the Collection and Programs sort orders, so a list can always open descending (for example Programs by event date, newest first). It starts in each sort's natural direction, picking a different sort order puts it back there, and it is hidden under Last used.
- Under Last used, the sort order's description now says it opens with the sort and direction you last used.
- Importing a Caller's Companion .USR file now brings its custom columns across as custom fields, one per column name and filled in on each dance, instead of lines in the calling notes. An existing text field whose key matches the column name (lower case, punctuation as underscores) is reused. Dances imported earlier keep the text in their notes.
- A circular hey can now name the dancers passed second, shown after the first pass (for example "neighbors pass right across, shadows pass left").
- A new Show Glossary switch under Settings > Experimental adds a Glossary to the navigation, between Programs and Settings. It lists the figures built into the app in your dialect, with an example of each, its parameters and its other names, and you can search it by a figure's name, an older name for it, or a word from its definition. Each figure has a short definition and a description of how it's danced. It is off by default.
- With Custom Figures on, Figure shorthands can also stand for one of your own figures with values you choose: typing the shorthand during free-text entry adds that figure, which becomes the figures it stands for when you save the dance.
- With Custom Figures on, the dance editor offers your own figures when you choose a figure's move. A row that is one of yours shows its name and the values you chose, and is replaced by the figures it stands for when you save the dance; if your figure has been deleted or can no longer be expanded, the row is kept as a custom figure with its name.
- You can keep your own notes on any built-in figure in the Glossary.
- With the new Custom Figures setting under Show Glossary, you can build your own figures in the Glossary from the built-in ones: give one parameters such as who and which hand, choose which of each figure's settings they fill (or fill with their opposite), and see what it expands to. Your figures are marked Custom and can be edited or deleted; turning the setting off hides them without deleting them.
- Device Sync now carries your own figures from the Glossary, your notes on built-in figures, the Custom Figures setting and your shorthands for your own figures, once every device connected to your store has this version of the app or a later one. Until then changes to them aren't sent to your other devices, and Device Sync names the device holding them back. Because of this, the screen for connecting a device now says that every device needs an up-to-date app: one on an earlier version may not be able to connect.
- The in-app User Guide now shows the screenshots the guides describe, offline, instead of only a line of italic text. Screen readers announce each picture by its description, and if a picture ever fails to load the description is shown in its place.

### Changed

- The dance editor offers only your combinations for the dance's form.
- The sync conflict view shows a new figure of your own by its wording, and a term by its dance form, instead of as from a newer version.
- A shared file made by a newer version of the app is no longer refused: the import review opens it, imports what this version understands, and says that some details may be left out.
- With Free-text entry on, typing a line into a figure that is already in the dance and pressing Enter now replaces that figure with what the line reads as, in its place, and a line that reads as several figures replaces it with all of them. Anything unrecognized becomes a custom figure marked unparsed, which Re-check custom figures can pick up later. Typing a move's name and choosing it works as before, and with Free-text entry off a typed line is still kept as a custom figure.
- With Free-text entry on, a new dance starts with no figures instead of eight stand stills, unless you have saved your own starting figures. Dances you already saved are not changed.
- When the shorthand you are creating or editing is a word that already adds a figure when typed on its own (such as `swing`), the editor now warns that saving it will replace that figure whenever you type it. You can still save it.
- With Free-text entry, "hey for four" (or "hey for 4") now adds a full hey of 16 beats instead of a half hey. Give it a count of 8, as in "(8) hey for four", and it is a half hey.
- The user guide's word list is now called App terms, so it isn't confused with the new Glossary of dance figures. It points to the Glossary for figure definitions.
- Importing from The Caller's Box now brings a "square through without hands" in as a circular hey, with who passes first, who passes second, the shoulder and the number of changes, instead of as custom text. Dances you imported earlier keep their custom text.
- A courtesy turn now turns counterclockwise unless it says otherwise, which is the usual way it's danced; clockwise is the mirrored turn, mostly when the larks chain. A courtesy turn with no direction stored (one imported from text or a file, or arriving from another device) is now understood as counterclockwise: it looks the same, but a device that has not updated yet still reads it as clockwise. Courtesy turns you picked in the editor were stored as clockwise, so they keep that meaning and now say "clockwise" in the text. The app rebuilds its search index once after updating so searches match.
- The Experimental Glossary section is now called Glossary and Custom Figures.
- If another of your devices runs a newer version that syncs a kind of data this one doesn't know yet, this device still syncs everything else from it and asks you to update, instead of skipping that device's changes entirely.
- On macOS, the notice shown when the app is running from a read-only location now says the app "may" not be installed instead of claiming it isn't, and names both causes: the downloaded disk image or archive, or a temporary read-only location that macOS set up for it. It asks you to move or copy the app into Applications in Finder and open it from there, and tells you that if the app is already in Applications you can dismiss the notice.
- On Windows and Linux, the app now deletes update downloads that are over a week old from your system's temporary folder each time it starts (never the copy you are running), so installers from earlier updates no longer pile up there.
- The guide screenshots were retaken from the current app, and the descriptions beside them were updated to match.

### Fixed

- Seeding figure shorthands from a Caller's Companion import now saves the ones you ticked and shows the confirmation, even after you press Done on the import summary.
- A figure typed in with Free-text entry and no beat count, such as "neighbor balance & swing", now shows the figure's usual beats in the editor instead of 0, and counts them in the beat total. This applies to figures you add from now on; dances you already saved are not changed.
- The Add figure menu can now be used from the keyboard. Opening it with Space or Enter puts focus on its first choice, so Enter picks Add figure and the arrow keys reach Add meanwhile and Add modifier, instead of moving to the fields behind the menu.
- Figure shorthands: when you already have the 500 the app keeps, New shorthand now says so instead of letting you save one that disappears the next time the app starts, and importing a Companion file tells you when it could not add shorthands for the same reason.
- Free-text entry no longer glues words together when you paste text with a line break: the break becomes a space. A count in brackets, such as `(16) swing` or `[8] circle left`, is now read as the figure's beats instead of being silently dropped, and a line kept as a custom figure keeps your words as you typed them, count included.
- Free-text entry now reads every move's own name typed on its own, such as `hey`, `mad robin`, `contra corners` or `give & take`, and your dialect's own move names, instead of keeping them as custom figures. It also reads `hey for four`, `half hey`, `full hey`, `turn as a couple`, turn amounts in words such as `allemande right once and a half` (which used to come out as once), older role words such as `ravens` by what they mean, and a count that says `beats`, such as `neighbor swing (16 beats)`.
- A figure shorthand now still works when you give it a beat count (`16 pbs` or `pbs (16)`) or put it in a `;` list (`pbs; ladies chain`). Before, any of these was added as a plain custom figure. A shorthand for one figure takes the count as that figure's beats; a shorthand for several figures is added as saved and the count is ignored.
- With Device Sync on, a setting changed on another device now shows here as soon as a sync brings it in, instead of after you restart the app. Before, editing one of your shorthands, themes, dialects or walkthrough snippets in the meantime saved this device's old list back over the one sync had brought in.
- The shorthand editor no longer shows phrase labels such as A1 or an "Under by N beats" warning: a shorthand is a snippet, not a whole dance.
- On a phone, the help under the free-text figure box is no longer cut off: the Add and Done buttons now sit beneath the box instead of squeezing it.
- Seeding shorthands from a Caller's Companion file now says how many call buttons were left out because they do not read as figures, and, when the list has fewer free slots than there are buttons, how many more it can take.
- When seeding reaches the limit of 500 shorthands, one message now says how many were added and how many were not, instead of two separate messages.
- A figure's ⋮ actions menu can now be used from the keyboard. Space or Enter on the ⋮ button opens it (they used to open the figure instead), focus lands on the first available action, the arrow keys move between actions, and Enter runs the one you pick.
- Free-text entry now reads a dancer followed by a move's name, such as `neighbor pass by` or `ones arch and dive`, as that move with those dancers, and a move's name with a full stop, comma or exclamation mark after it, such as `hey.`, instead of keeping them as custom figures. A move that does not take dancers that way (`hey`) with a dancer in front of it, and any line with an unrecognized word in the dancer's place, is still kept as a custom figure.
- A shorthand for one of your own figures or for a combination now still works when you give it a beat count (`16 zm` or `zm (16)`), in the free-text box and in a row's Move box. Before, it was added as a plain custom figure. Your own figure takes the count as its beats; a combination is added as saved and the count is ignored.
- Typing a figure with a count too long to be beats (`circle left 10000 beats`) in free-text entry now gives the figure with its usual beats, and the number is kept in its note, instead of a custom figure with no beats.
- A shorthand for one of your own figures or for a combination now works as one part of a `;` list (`zm; ladies chain`, `16 zm; ladies chain`), in the free-text box and in a row's Move box, as a plain shorthand already did. Before, the whole line was added as one custom figure. Each part takes its own count, and if any part can't be read the whole line is still added as one custom figure.
- The dance editor's Progression field no longer overflows its row on a phone-width screen; a long choice is shortened with an ellipsis instead.
- In free-text entry, a beat count typed after a figure in a `;` list (`circle left (8); turn alone`) now stays on that figure, and a count on a later figure no longer lands on the first one. A count the app cannot place keeps the whole line as a custom figure, as typed.
- A figure shorthand typed with a count over 64 beats, like `pbs (100)`, no longer expands to a figure with that many beats. The line is kept as a custom figure with your text, as for any other figure typed with such a count. A count of five digits or more, like `pbs (10000)`, is kept in the figure's note with the beats the shorthand was saved with.
- Importing a dance again no longer clears the custom-field values you added to it since the last import.
- With Auto-convert all discouraged terms on, a custom dialect's own role words are no longer swapped for the other role: in a dialect whose role is "Raven", a note saying "Ravens cross" no longer shows as the other role crossing.
- Restoring a backup that holds a setting nested far deeper than the app ever writes no longer stops part-way and reports failure: that setting is skipped and the rest of the restore applies.
- When applying settings fails during a backup restore and Retry succeeds, the message now says how many problems the restore skipped, instead of only "Settings applied."
- Removing a device under Device Sync's Other devices now also removes its record of what that device's app can read, on every device, instead of leaving it to sync forever.
- The Save, Import and Switch buttons at the top of the shorthand, dialect and theme editors, the plain-text and ContraDB program imports, and the switch to an app figure no longer run off a narrow phone's screen at large text sizes: when the word doesn't fit, the button shows an icon instead, still named for screen readers and in its tooltip.
- On the desktop Collection view, the screen title is no longer cut off to "Collec…": Select dances, Manage custom fields and Recently deleted now live in a three-dots menu, and the sort, import and group-by buttons move into it only when they do not fit beside the title. Having a tagged dance no longer collapses the whole toolbar into that menu. Recently deleted on the Programs view moved into a three-dots menu to match.
- With a screen reader, the free-text figure box is now announced as just "Type a figure" instead of being read together with the section help, the beat total and any warnings.
- When you add figures by typing a line, a message under the box now says how many were added. It used to be announced to screen readers only.
- A garbled sentence in the Glossary text for Petronella is fixed. Arch and dive now says the other couple dives and that the named couple is usually the ones (it said often). Dolphin hey, Facing star and Star promenade are reworded in the project's own words, with the same meaning.
- Settings now says that the built-in Glossary definitions and descriptions are in English whatever language the app is set to; only the Glossary's labels and buttons are translated.
- The Glossary editor's toolbar no longer runs off the screen on a narrow phone with large text, as in French at twice the text size: when the Save button's word doesn't fit, it shows a check mark instead, still named Save for screen readers and in its tooltip.
- Your own figures and your notes on built-in figures now share a size limit, which keeps what you add from growing too large to back up. Reaching it says so and asks you to delete or shorten something. Figures and notes that arrive by Device Sync or from a restored backup are always kept, so a Glossary over the limit still opens, backs up and restores whole; it can be edited down but not added to.
- A note that is refused on a built-in figure (too long, or the Glossary is full) no longer closes the dialog and loses what you typed; the reason shows in the dialog and the text stays.
- Offering a backup before connecting a sync store now says when the collection is too large to back up, with the sizes, instead of a generic failure.
- On Linux, the backup, diagnostics-log and export file dialogs now also show files whose extension is in upper case (such as Backup.JSON or crash.LOG) instead of hiding them.
- On Linux, the import file chooser no longer hides files with an upper-case extension: your Caller's Companion library (for example CallersCompanion2.USR) and shared files (.CCSHARE, .JSON) now show up alongside lower-case ones.
- If another device you sync with runs a newer version of the app, restoring a backup no longer makes Device Sync lose the details that version added to your records. Before, the restore wiped what this device was keeping for them while marking the restored records as the newest copies, so the next sync removed those details on your other devices.
- With Free-text entry on, typing a shorthand for a combination or for one of your own figures into an existing figure's Move box and pressing Enter now replaces that figure with what the shorthand stands for, in place, as other typed lines already do. Before, the box kept the typed text as a custom figure.
- When two devices disagree about a record and one of them is on a newer version of the app, Device Sync no longer lists versions that look the same to you as separate choices because of details this version can't show. The conflict screen also no longer names such a detail as the difference for a source, custom field or difficulty level.
- Importing a collection no longer makes Device Sync lose the details a newer version of the app added to your other records. Before, the import wiped what this device was keeping for those records, so your next edit to one of them removed the details on every device.
- Device Sync no longer gets stuck after you make a custom field private when a device running a newer version of the app had shared extra details about it. The private field is simply no longer shared, and if you make it shareable again, devices on the newer version lose the extra details they had added to it.
- After an update that starts syncing a detail another device had added, the app could fail to open, with a Retry that never worked, if the kept copy of that detail was no longer readable (for example a pay amount that is not a number). The app now opens, and leaves out the unreadable detail.
- Cancelling an update download no longer appears stuck for up to a minute when Windows is still holding the partly downloaded file open (for example while antivirus scans it). Cancel now takes effect within a few seconds and you can start the download again.

### Data / Migrations

- The database moves from schema v39 → 40 to hold your own glossary entries and your notes on built-in figures. Nothing in your library changes.
- The Contra taxonomy moves from v36 → 37: a courtesy turn now reads as counterclockwise unless a direction is stated, and a circular hey can name the group passed second. Your dances are not changed; the app rebuilds its search index once after updating.

## [0.7.0] - 2026-10-14

### Added

- Dances imported from The Caller's Box now recognize "two-hand turn" however it is written (hyphenated or not, partner before or after) and "Ones arch, twos dive", instead of keeping those lines as unrecognized text. A stated turn direction, which a two-hand turn has no setting for, is kept as a note.
- A new Capitalize figures switch under Settings > General > Library starts each figure in the dance view, Perform mode and the figure editor with a capital letter. It is off by default, so figures are shown as written (built-in figures start in lower case, as in ContraDB).
- Contra dances can now include a circular hey (also called a square hey): choose who passes first, which shoulder, across or along the set, and how many changes it runs (four is the full circuit, shown as "3/4 circular hey, neighbors pass right across" for three). Typing that same wording into a figure is recognized as a circular hey.
- On macOS, opening the app straight from the disk image (instead of dragging it to Applications first) now shows a notice explaining how to install it.
- When an update check finds that your version of the app has an announced end-of-support date, a banner tells you the date you need to update by. The notice also appears in Settings ▸ Updates and stays visible offline. Choosing "Later" hides the banner until you next open the app. Versions up to and including 0.6.0-beta cannot show these notices.
- The version comparison shows where a dance was imported from and its licence.

### Changed

- Caller's Box imports now recognise same-role neighbor figures ("Same-role neighbor swing") and numbered shadows ("S1 shadow allemande left 1", "S2 shadow swing"), so about 200 more figure lines import as structured moves instead of free text.
- Opening the macOS disk image now shows a laid-out installer window: the app and your Applications folder side by side, an arrow between them, and short instructions on what to drag and how to open the app afterwards.
- Imported figures with a turn amount in thirds or eighths, such as "Star left 7/8" or "allemande right 1 & 2/3", now import as structured figures rounded to the nearest quarter, with the original amount kept in the figure's note.
- Connecting a device to a large library with Device Sync now fetches records from your other devices in batches, so it usually finishes in one sync instead of carrying on minute by minute for a quarter of an hour or more. Against a self-hosted sync server that hasn't been updated yet, Device Sync carries on fetching one record at a time, as before.
- Device Sync now sends a large library of this device's own records in batches, so the first sync of a well-stocked device takes far fewer tries instead of carrying on minute by minute. Against a self-hosted sync server that hasn't been updated yet, Device Sync carries on sending one record at a time, as before.
- The first Device Sync after you open the app no longer downloads every other device's full list of records again. This device remembers each list and only fetches one that has changed since.
- When another device runs a newer version of the app and shares records with details this version cannot keep in place, Device Sync now says so in the "update the app on this device" notice, with a count of each kind of record waiting (for example "2 programs, 1 setting"). Details this version can retain are kept and shown as information instead. Previously records with unrecognized details were listed in the general "records were skipped" notice alongside records skipped for unrelated reasons, which told you to check your other devices instead.
- Sending a large library to an updated Device Sync server for the first time now takes a few minutes rather than a quarter of an hour or more: the server lets each device send several requests a second instead of one.
- When another device runs a newer version of the app, Device Sync no longer skips records that carry details this version doesn't know about. It keeps those details, syncs the records, and shares them back unchanged, so editing a record on this device no longer loses what the newer version added. A notice lists these records as information. Records whose newer details this build cannot keep in place still wait for an update; the update notice marks any such record as containing fields only a newer version can read, including dances whose figures a newer version changed.
- Device Sync sends much less when nothing has changed. A sync with nothing new to share no longer re-checks every record with the sync server or re-sends this device's list of records, which also spares your other devices from downloading that list again. A device that's in use still sends it in full at least every 12 hours.
- Device Sync no longer downloads again records this device already has but doesn't share: imported dances that **Skip unused imported dances** keeps back, and records you've deleted whose deletion hasn't reached your other devices yet.

### Fixed

- A Caller's Box "Balance wave of four" line whose hand notation could not be read, such as "(C2R,WL)", is no longer merged into the preceding wave and lost; it stays as free text.
- Caller's Box promenades written "around the major set" followed by a note in parentheses or brackets, such as "(backwards)", now keep that note and the "around the major set" wording instead of dropping both.
- Caller's Box promenades that end at a named dancer, such as "Partner promenade clockwise around the major set to N2", now import as promenades with their destination instead of as custom text.
- A Caller's Box figure that gives each role a different turn amount, such as "allemande left (M 1 & 1/2, W 2)", now stays as free text instead of importing with a turn amount neither role dances.
- The figure editor's move picker no longer lists several identical "pull by" entries; aliases that read the same as a move already offered are hidden.
- A program's pay now shows in its summary, alongside the band, caller and level.
- Choosing which version to keep no longer asks about versions that look exactly the same, such as a choreographer added on two devices before they synced: one is kept for you, the same one on every device. Such choices already waiting are no longer listed.
- A choice between versions of a record that sync had merged from two devices is now saved, instead of failing with "The saved peer change is no longer current" whichever version you picked.
- When the sync server has a problem reading what one of your other devices shared, connecting a device no longer stops with a warning telling you to check your other devices. It shows "Waiting to sync" and tries again by itself.
- The same server problem during an ordinary sync no longer shows the "records from another device couldn't be used and were skipped" notice. Changes to records your devices already share wait until the server can send that list again, so the status shows "Waiting to sync" and the app keeps trying by itself rather than saying everything is synced.
- Connecting a device to a large library no longer reports most of it as "records from another device couldn't be used and were skipped". When the sync server asks the device to slow down part-way through, Device Sync keeps what it has fetched, shows "Waiting to sync", and carries on by itself every minute until everything is here.
- A sync that loses its connection or times out while fetching from your other devices keeps what it had already fetched, instead of starting again from the beginning next time.
- The Device Sync part of the diagnostics export now says which HTTP status each skipped-record notice came from, such as "[HTTP 404 ×3]".
- Connecting a device that holds a large library of its own no longer slows to a crawl when the sync server asks it to slow down. Each try keeps what it sent, and while it is still getting further Device Sync tries again every minute instead of waiting longer each time.
- A sync that loses its connection or times out while sending this device's changes now says it stopped while uploading, instead of not saying which step.
- Importing from The Caller's Box no longer turns a balance in a wave or a ring, followed by a swing, into a "balance and swing" for the swinging pair. The wave or ring balance now stays its own figure, so the dancers who balance and the hands they hold are kept.
- Online search and title import now find a dance whose title you typed with a curly apostrophe or quote (’ “ ”) or a dash (– —) when the archive spells it with a straight one, and the other way round. Previously "Rory O’More" found nothing in The Caller's Box, and "Eleanor's Reel" found nothing in ContraDB.
- A Caller's Box search for a title or author with accented letters, such as "Déjà vu", now finds it. Previously any accented letter made the search find nothing.
- Checking for updates now reaches the update server directly over HTTPS, so new releases are offered instead of the check quietly finding nothing.
- On Windows, a cancelled or failed update download no longer leaves an empty download folder behind in the temp directory.

### Removed

- Support for collections last opened by v0.3.1-beta or earlier. Caller's Compendium will no longer open a collection file that old; it stops rather than upgrading it halfway, which would leave the file quietly incomplete. Every tester is on v0.4.0-beta ("Allemande Left") or later, so in practice no collection is affected. If you do still have an older file, open it once with v0.6.0-beta and it will be upgraded normally, after which this release can open it.

### Data / Migrations

- The database moves from schema v38 → 39 for Device Sync bookkeeping: it retains newer fields, remembers the last published manifest, and remembers each peer's last verified manifest; existing library data is preserved.
- The Contra taxonomy moves from v35 → 36 to recognise circular hey figures and their canonical forms; this is a documentary marker only and does not rewrite the database.
- This version's database update also keeps the record lists of your other devices for Device Sync (schema v39). Nothing in your library changes.
- Adds a table that holds details from newer app versions alongside the records they belong to (schema v39).
- This version's database update also remembers what this device last shared with Device Sync (schema v39). Nothing in your library changes.

## [0.6.0] - 2026-10-06

### Added

- You can record what you are paid for a program (an amount and a currency) under More details in the program editor. Pay syncs between your devices and is included in your archive exports; it is not printed in the shared program text or PDF.
- You can set a dialect on a program, under Perform dialect in its details, and Perform uses it for that program without you switching your active dialect first. The editor, summary and exports keep your active dialect. Switching dialect inside Perform then affects only that time in Perform, and if you rename or delete the dialect the program quietly goes back to your active dialect.
- Perform now has a dance-start button on slots with a walkthrough length: tap it when the walkthrough really ends. "Walkthrough complete" and "over" then follow your mark for that slot, and the timing line shows how far the walkthrough ran from its plan. Tap again to undo. Slots you never mark behave exactly as before.
- A progress bar while a backup is exported or restored.
- When your chosen backup reminder is overdue, the app now shows a reminder with an Export backup button on the main screen once per launch, not only inside Settings.
- In a move wording template, put a ! in front of a slot, like {!hand}, to always show it. A chain's hand, for example, is normally left out when the role implies it, but {who} {!hand} {move} still reads "robins right-hand chain".
- Free-text entry recognises more everyday phrasings: a hey with a starting pair and shoulder ("half hey, ladies start by the right"), "N" and "neighbours" for neighbors, and "allemande left 1 1/2 with neighbor".
- Import review: set every matched dance to Re-import or Skip in one tap, and skip all possible matches at once.
- On Linux and Windows, Settings ▸ About ▸ View licenses now lists PDFium, the PDF library the app uses there to print and preview, with the notices of the libraries built into it.
- When both devices changed your dialects, custom themes, figure shorthands or walkthrough snippets, you can now choose Combine both to keep everything from both devices, picking a version only of items both changed.
- After you save sync choices, Undo reopens them with the versions you chose between, so you can choose again. Nothing changes until you do.
- When Device Sync asks you to choose between versions, it now shows exactly what's different: which dialects, themes, shorthands or snippets are only on one device or differ, what differs inside a dialect or theme, which details of a dance, program, tag or venue differ (with figures compared line by line, and links and published sources shown in full), and which dances a program's versions don't share. With several items, choose Show differences on one to see its comparison. Each version also says when it was last changed.

### Changed

- The app opens faster on large libraries: the database integrity check now runs after the first screen appears instead of before it. A problem still shows the same warning banner.
- Import review: the row button is now 'Import and edit', and it asks before replacing a matched dance; the guide explains that it imports immediately and is not covered by the batch Undo.
- Choosing a backup file shows a summary (date, dances, programs, size) instead of pasting the whole file into the text box.
- Turning a figure's balance option on now adds 4 beats to its timing, and turning it off takes 4 beats away, even if you had set the beats yourself.
- When part of the app shows "Something went wrong here", Copy details now copies the error's type and its stack trace with folder names, email addresses and phone numbers removed, and leaves out the error's message, which could contain your own content. The full error is still saved to the on-device diagnostics log.
- Importing a large batch now shows how many dances have been written so far instead of a spinner.
- Linux: the installation guide now states the minimum system: glibc 2.35 or newer with GTK 3 (Ubuntu 22.04, Debian 12, Fedora 36 and later). Linux releases are now built on Ubuntu 22.04, so that minimum no longer moves up when the build machines are upgraded to a newer Ubuntu.
- You can now set a program's event date up to 10 years in the past in the program editor, instead of 5, so you can record older events.

### Fixed

- The difficulty-level editor now explains in plain language why a level can't be deleted, renamed or left blank, in your language.
- Search with the default title sort, and undoing a very large import, no longer fail on libraries with more than ~32,000 dances.
- Restoring a backup no longer briefly switches the app to the default theme and language before applying yours.
- A setting that can't be read at startup now falls back to its default instead of blocking the app on the error screen, and a restore that can't read one part of your saved data no longer leaves it half-applied.
- Exporting or restoring a backup no longer freezes the app while the file is encoded or read.
- The app no longer writes a backup larger than it can restore; export stops with a message instead.
- Linux: sharing a program or dance file, or a JSON export, now saves the file through the system dialog instead of failing with 'Couldn't share'.
- Setting a level, rating or tunes on many selected dances at once is much faster on large libraries.
- Linux: after using Perform and switching windows, the screen can sleep and lock again as soon as you exit.
- Search: a person's full name (for example 'Robin Hayden'), a source, a custom field value or a note is now found even when it contains a word the app treats as a dancer role.
- Perform: Undo on 'Program adjusted' now works even after you have left Perform.
- Perform: the clock and position line at the bottom fit at large system text sizes.
- Importing a pasted title list while offline now stops after the first connection failure and says so once, instead of trying every title.
- If copying a dance from the Export menu fails, you now see an error message instead of nothing happening.
- Settings › Defaults no longer reloads your whole collection on every redraw after a failed load, and opens faster on large libraries.
- Settings rows with a dropdown (Language, Date format, Defaults, Backup reminder, Venue call count and others) no longer clip or hide their label at larger text sizes on phones.
- Sync no longer deletes a difficulty level that a dance in Recently Deleted still uses, so restoring that dance never leaves it un-editable.
- A dance you import from an online search in the program editor's dance picker now gets your "Tags for imported dances".
- On Linux, the third button in the JSON export dialog now says "Save as…" instead of "Share", because it saves the file through the system dialog.
- Perform now shows the author line for a program dance that is in Recently deleted even when its choreographer was deleted too.
- Linux AppImage: the app no longer looks for its system libraries in the folder you launched it from, so a library file saved next to the AppImage (for example in Downloads) can't be loaded into the app.
- The 'too large' backup messages are now translated.
- A dance's calling history shows the day you called it in your own time zone. An evening dance in the Americas was listed under the next day.
- Saving a program or marking a dance performed no longer reloads your whole collection on large libraries, so the Collection and Perform screens stay responsive.
- ContraDB pages imported from HTML now read corner, same-role, centre and single-dancer subjects the same way the JSON import does, so the two no longer look like different dances.
- Custom figure text typed in the editor is now saved in the neutral role form and shown in your active dialect, and role searches find it. Existing custom text updates the next time the dance is saved with the same dialect active.
- After moving your library out of Documents, the app leaves a folder with a note in its old place, so opening an older version shows an error instead of starting a new, empty library there.
- If your library has not been moved yet and the Documents folder can't be found (for example a disconnected network folder or drive letter), the app now stops and says so instead of starting an empty library.
- When saved data is found in more than one place, the startup screen now lists each copy's size and when it last changed, so you can tell which one is your library.
- The one-time move of your library out of Documents now waits if another copy of the app is already moving it, and no longer moves it while another program (such as an older version of the app left running) still has it open; it stops and leaves the old copy untouched instead.
- Large imports no longer freeze the app while matching incoming dances against your collection.
- Free-text figure entry understands the role words of your active dialect, e.g. "Follows chain" under Leads/Follows.
- Free-text entry no longer turns a line like "ladies chain over and back" or "neighbors swing 16" into a figure with the wrong beats and the rest hidden in a note: a leftover that is only another move, "and back" or a bare number is now marked unparsed. "give and take" still needs a giver and a target.
- When a Caller's Compendium import can't be read, the button now says "Try again" for pasted text or a URL and "Try another file" only when you chose a file.
- Importing from The Caller's Box or ContraDB by id or link no longer says "Check the URL" when the service is slow or sends back nothing: the message names the service and says what to do next.
- Linux: the app window now shows the Caller's Compendium icon, and desktops that group windows under their launcher (such as GNOME) no longer show the running app as a separate entry with a generic icon.
- Linux: the tar.gz download now includes a desktop launcher file and the app icon, so you can add the app to your applications menu. See Installation in the User Guide.
- Importing a previewed online dance now always goes through the source the preview came from, even if you switched between The Caller's Box and ContraDB while the preview was open.
- Section headers, text buttons and error text are now readable on every gallery theme.
- "counter clockwise", "counter-clockwise", "anti-clockwise" and "ccw" are now understood for gates, facing stars and poussettes when you import or type a figure, and clockwise/counterclockwise are understood for circles (clockwise is a circle left, counterclockwise a circle right).
- Perform timers no longer lose time while the app is in the background or the device is asleep, for example after switching to your music app on iPhone or iPad. Pause timers still stops them.
- Perform opens even if a deleted dance in the program can't be read; that slot then shows as unavailable instead of Perform not opening.
- Perform: tapping Undo on 'Program adjusted' after leaving Perform no longer overwrites changes made to the program since. If the program has changed, the undo is refused with a message instead.
- If turning on screen keep-awake failed unexpectedly when Perform opened, the screen could stay awake after leaving Perform.
- Changing the paper size in the print dialog for a program PDF no longer fails once the export menu has closed.
- Figure notes and custom figure text keep the move name "mad robin" instead of saving it as a role (it read "mad follow" under Leads and Follows). It is saved in lower case, the same as imported text, so a typed "Mad Robin" comes back as "mad robin".
- Under Leads and Follows, "lead" and "follow" used as verbs in figure notes and custom figure text ("Ones lead down the hall", "follow your partner") are kept as you typed them instead of being saved as roles. Text saved by an earlier version is not repaired automatically.
- Searching for "mad robin" finds dances with a mad robin figure.
- Ctrl-K (Cmd-K on macOS) now opens search from a dance's detail page and from the editors, not only from the main tabs. It stays off while you are performing a program or a single dance.
- On Linux and Windows, launching the app while it is already running now brings the existing window to the front. Before, installed builds started a second copy on the same library: the check that prevents this stopped working about half a second after launch.
- On macOS, saving an update over an earlier download and choosing Replace now works. It used to fail with a message blaming your connection. If a folder or a symbolic link already has that name, the app now asks you to choose another name or folder.
- On Android, a web page can no longer ask the app to open a file. Opening a bundle with "Open with" from a file manager, or sending it from another app's Share menu, works as before.
- When you choose which version of your dialects, custom themes, figure shorthands or walkthrough snippets to keep, the device where you chose no longer asks again, even before your other device syncs or when an old copy of this device is still listed under Other devices. Another device that also changed that set asks you once more, unless you kept its set.
- If the app cannot read its saved Device Sync settings at startup, Settings now says so instead of leaving Device Sync silently off.
- Theme names, theme descriptions and the custom-theme editor are now translated: Settings › Appearance and the colour-role, group and contrast labels in the theme editor follow the app language instead of staying in English.
- Cancelling an update download while the disk is slow to write no longer reports that the install failed, and the partial download is removed on Windows too.
- The Windows app now starts on PCs that don't have the Microsoft Visual C++ Redistributable installed. The installer and the portable zip now include the runtime files the app needs, instead of failing with "VCRUNTIME140_1.dll was not found".

### Data / Migrations

- Programs gain optional pay fields (schema 36 -> 38); existing programs are unchanged.
- On Windows and Linux your library now lives in the app's own data folder instead of Documents, so OneDrive folder backup no longer syncs a live database and Linux no longer leaves it loose in your home folder. The first launch after updating moves it (and the automatic safety copies in its db_backups folder) once, deleting the old copy only after the new one is verified; if anything looks wrong the app stops and leaves both copies untouched. After the move, going back to an older version (0.5.4 or earlier on Windows, 0.5.3 or earlier on Linux) stops on its startup error screen: your data is still in the new folder.

## [0.5.4] - 2026-10-02

### Added

- Settings ▸ Defaults ▸ Import defaults lets you choose tags that are added automatically to each new dance you import on its own, such as a "no card" tag. Dances created while importing a program, restored from a Compendium archive, or updated by a re-import are not tagged.
- When the same item was changed differently on two of your devices and the app can't tell which change to keep, Device Sync now asks you: choose This device or Another device for each item, then Keep selected. Settings are shown by name with their values. The Sync now button shows how many items are waiting and opens the choice after a sync that finds new ones.
- Device Sync tries again by itself after a dropped connection, a timeout or a server hiccup, waiting a little longer each time, and syncs when you come back to the app.
- Device Sync warns you when your sync store is almost full, and offers to stop syncing imported dances.
- When another device is using a newer version of the app, Device Sync says so and asks you to update this device, instead of reporting skipped records.
- Every Device Sync warning has a Copy details button that copies a short code you can paste into a request for help. Nothing is sent anywhere.
- The diagnostics export includes a short Device Sync section, without your sync phrase, titles or anything identifying a device or record.
- Other devices now shows each device by a short tag, this device's own tag so you can match them up, when each one last shared changes (to the day), and how many of your changes are waiting for it.

### Changed

- If both devices changed your dialects, custom themes, figure shorthands or walkthrough snippets, you now choose which device's set to keep instead of the most recent edit silently replacing the other.
- Sync decisions has moved from General to Device Sync settings.
- When you disconnect a device from Device Sync, it only removes itself from the store if another connected device has shared everything it had since it last shared. An old entry from this device's own earlier connection no longer counts, so its changes can't end up held only by an entry you might remove next.
- Each time a device connects to Device Sync, it makes up a new identifier for itself instead of reusing the one from its last connection, so moving to a new sync phrase no longer carries the same device identifier into your new store. The server can still see the content you sync, so this removes one link between your stores, not every link. If you disconnect and reconnect to the same store, the earlier connection can stay under Other devices until you remove it there.
- A sync that can't finish for a reason that sorts itself out now reads "Waiting to sync. Your changes are saved here." instead of an error.
- When the sync server refuses what this device sent, the advice now says whether you need to do anything: on the Caller's Compendium server your changes wait safely until the server is updated, and on your own server you're asked to update it.
- Disconnecting a device now also removes it from the sync store, when your other devices already have everything from it, so it no longer stays behind under Other devices.
- The notice about changes not reaching your other devices now appears only for a device that is syncing but not taking them, names that device by its tag, and is marked as needing you. A device that simply hasn't been opened no longer raises it.
- Status icons use the outlined weight, and the English country dance form and dancer level have their own icons.

### Fixed

- Choosing a backup file that can't be read in Settings → Restore now shows a message instead of doing nothing.
- Export no longer runs twice when tapped twice, and a failed export or restore always shows a message.
- On phones, a failed Share, Copy or PDF export of a dance now shows a message instead of doing nothing.
- Importing a Caller's Companion .USR file that was only partly copied now warns that the file looks incomplete, instead of reporting a successful import of whatever was readable. Files from a newer version of the app also show a single "update first" warning.
- Importing the wrong kind of file, an empty file, text that isn't JSON, a file that is too large, or a Caller's Box id with no dance now says what was wrong and what to choose instead of "This record couldn't be found.". Online and pasted imports offer "Try again", and an unexpected import failure no longer shows raw error text.
- Import review now warns that choosing "Same dance" on a possible match overwrites the existing dance, and the option is labelled "Same dance — replace" instead of "Link to".
- Import network errors now say what to do. A Caller's Box or ContraDB id that doesn't exist says there is no dance with that id, a busy or rate-limited server says to try again in a minute, going offline names the source instead of "that URL", and raw "HTTP 404" codes are gone. A file that is too large now names the size limit.
- On Linux systems without xdg-user-dirs, the app now starts instead of stopping at "Could not prepare the collection." It keeps your library in its own data folder.
- If your device language isn't one the app is translated into, it now opens in English instead of Danish.
- A failed matrix PDF export now shows a message instead of doing nothing.
- Typing straight after New dance now goes into the title.
- PDF export now draws Japanese text (set-list headings and labels in Japanese, and Japanese program or dance titles) instead of empty boxes.
- PDF export no longer fails on very long program notes, dance calling notes, walkthroughs or slot notes; they continue onto the next page.
- Perform now shows the figures for a program slot whose dance was deleted (it is still in Recently deleted) and marks it "(deleted dance)" in Jump to slot, instead of showing only your teaching note. A dance that no longer exists at all now says "Dance unavailable" rather than showing the note or "Untitled slot".
- Sharing or exporting a program as JSON no longer fails when "Hide alternates" hides the only dance with a custom difficulty level.
- When the app can't prepare your collection at startup, the error screen now shows the kind of error, offers Copy details, and points to the diagnostics log. The failure is recorded in the log, and Retry now reopens the database so it recovers once the cause is fixed, without relaunching the app.
- When the first sync with a store stopped near the end, Device Sync now says why it stopped, instead of only that it failed.
- Dutch, German and Japanese wording: Dutch now says "notitie" for notes (not the musical "noot") and "Hook" for the Hook field, German calls the Perform settings section "Perform-Modus", and Japanese editor and Settings text no longer mixes in English "Modifier", "Figure" and "Perform".
- The hint on the Programs tab when no program is selected is now readable (contrast).

## [0.5.3] - 2026-10-02

### Changed

- When Device Sync fails, Settings now tells you why — the server couldn't be reached or took too long, had a problem of its own, your store is full, the server refused what was sent or your sync phrase, and so on — with what you can do about it and a Details line (the step that stopped and the server's HTTP status) you can quote when reporting it.
- Connecting a device, loading Other devices, removing a device and deleting the store now say why they failed instead of a generic "not available right now".
- The Sync now button on the Collection and Programs pages now tells you when a sync didn't finish, and why.
- Device Sync notices now list the records they are about — dances, programs, choreographers, tags and venues by name, so "edit one of them" tells you which — and say how many other devices skipped records came from.

## [0.5.2] - 2026-10-01

### Changed

- Importing dances is much faster: figure text is now read several times faster, and a Caller's Companion library with thousands of dances that took tens of seconds to prepare for review now takes a few.
- You can now import a Caller's Companion file of up to 256 MB (up from 64 MB), enough for a library of around 20,000 dances.
- Importing a large Caller's Companion file no longer freezes the app while it reads, and the import screen now shows real progress instead of an endless spinner.
- Importing a very large Caller's Companion library (tens of thousands of dances) is several times faster and uses far less memory.

### Fixed

- Restoring a backup can no longer quietly wipe your preferences, themes or dialects. A restore that replaces your data now refuses a backup made by a newer version of the app, or one with no app-settings section, and leaves everything unchanged. Any part of a backup's settings, themes or dialects that the file doesn't describe is left as it is.
- Saving a dance no longer reports "Couldn't save the dance" when the dance was saved but tidying up its autosaved draft failed. Previously the editor stayed open and saving again created a second copy of a new dance; now the editor closes and the dance is saved once.
- A dance whose figure line had a note after a walk-forward and a later figure could fail to import; it now imports, and such a note stays with the figure it follows.
- When a dance in an import or re-import can't be saved, the authors it would have added are no longer left behind in your author list, and a variation whose link back to the original can't be saved no longer leaves the new dance behind.
- Editing a large pasted or picked archive in the import screen no longer stalls on every keystroke; the archive is read once when you review the import.
- An archive whose `dances` key is written with JSON Unicode escapes now imports its tags, custom fields, and difficulty levels like any other archive.
- Sharing or opening a very large file, or sharing a very long piece of text to the iOS Share Extension, is now refused once it crosses the size limit, instead of being copied or read in full first (the iOS Share Extension still has to load shared text into memory before it can measure it). A file that is too large now shows the "too large to import" message on Android, iOS and macOS.
- Typing or importing an absurdly large phrase structure (for example `100000000*1*1`) no longer freezes the app or exhausts memory. Phrase structures are now limited to 1,000 phrases, and a Caller's Box import with a structure beyond that falls back to the standard one with a warning (other import formats skip the affected dance as unreadable).
- Sharing a program no longer includes custom-field values you turned "Include in sharing" off for. The shared file now also carries the tags, sources, and shareable custom fields its dances use, so the recipient can import those dances completely.
- Adding a new option to a choice custom field from the dance editor no longer turns its "Include in sharing" setting back on.
- The scrubbed diagnostics export no longer includes the text of error messages, so a value that was never saved or was later deleted can't appear in it. Error types, sources and file names are still included.
- Making a custom field private or shareable on one device now reaches your other synced devices: dances that use the field are updated there instead of staying out of step with a sync conflict.
- If you delete a tag, edit a dance that had it, and then restore the tag, the dance now has the tag again instead of losing it when it was edited.
- A full backup now keeps tags you have deleted, so restoring the backup and then restoring a deleted tag brings back the dances it was on.
- Downloading an update to a slow disk no longer builds up a large amount of memory, and a download that fails while saving now closes and removes its partial file, including on Windows.

## [0.5.1] - 2026-09-29

### Added

- The Advanced search builder has a new "Has tag" condition. Put two of them in an "All of" group to find dances that carry both tags, or mix a tag with figure conditions in the same group.
- You can add tags to a single dance from the ⋮ menu on its row in your collection, without entering selection mode.
- The dance editor now has a **Type** field (contra, English, or square), so you can set or correct a dance's type by hand. Settings ▸ Defaults now calls the same setting **Type**.
- You can choose which filters appear in the Collection page's Filters panel and when you pick dances for a program. Untick the ones you do not use under Settings → Defaults → Collection filters; every filter is still shown by default.
- The Collection filters (and the dance picker) have a new Tunes filter. Type a tune, a key, or a time signature, pick a suggestion or press Enter, and it becomes a chip. A dance must match every chip you add, so Dmaj and 6/8 finds only dances that have both among their tunes.
- A Sync now icon on the Collection and Programs toolbars starts a Device Sync pass without a trip to Settings. It appears only while Device Sync is on and a store is connected.
- You can now filter the Collection to dances that have no tag. The Tags filter has a new Untagged chip, shown whenever the Tags section is, that lists dances with no tag, including dances whose only tag you deleted. Combine it with tag chips to see untagged dances plus dances with those tags.
- The Settings › Defaults dance-field checkboxes now take effect on every PDF export: a program's numbered set list gains the same author suffix its text export got, and a program's "Set list and figures" appendix card now shows the same formation/level/mixer/status/phrase/calling-notes/walkthrough/tunes fields a single dance's own PDF already did, instead of just its title and figures.
- A new Settings › Defaults section lets you choose the dance details (author, formation, level, mixer, status, phrase, calling notes, walkthrough, and suggested tunes) for shared/exported programs and dances. Authors is on by default; suggested tunes is off.
- Sharing or copying a program's plain set list now shows each dance's author right on the numbered line, even for a dance with no figures entered. The other Settings › Defaults checkboxes (formation, level, mixer, status, phrase, calling notes, walkthrough, tunes) now take effect on the richer per-dance card in a program's "Set list and figures" text export, and on a single dance's own text card.
- The Licenses page now credits the EFF long wordlist used for sync IDs and ContraDB's figure wording.
- If your collection has dances tagged "ECD" that aren't already the English (ECD) form, you're now offered on launch to convert them to English (ECD) and remove the tag. Decline any time, or check "Don't show this again" to opt out for good.

### Changed

- The built-in User Guide has been revised for the open beta. It now explains that you need to turn on Beta channel for the update check to find new releases, what to do when a Linux AppImage won't open, and where Device Sync fits in.
- You can now import a Caller's Companion file of up to 64 MB. Files over 25 MB, which used to be refused as too large, now import.

### Fixed

- In the programming matrix, a dance and its alternate are no longer flagged as repeating each other's figures, and each alternate is now checked against the dances on either side of its slot, so a repeat that could happen depending on which one you call is flagged.
- The slot count on the Programs list no longer includes alternates or the break, so it shows how many dances the program is planned for.
- Caller's Box lines like "Weave the line with partner (R;L to N2)" now import with the slide direction the bracket gives (R;L slides right, L;R slides left) instead of always sliding left.
- Lines like "In long lines, go forward and back while N2 neighbor roll away" now import as one figure with the roll away as a modifier, instead of one unparsed custom figure. Contra DB lines of the same kind (long lines or a slice while a roll away or a give and take) import the same way, and re-parsing older custom figures picks up the change.
- On macOS, Export / print PDF for a dance or a program no longer freezes the app.
- Tapping Delete twice in quick succession on a dance or a program no longer deletes it twice or backs you out one screen too far — on a phone, the second tap could leave the app on a blank screen.
- In Perform mode for a program, the arrow and page keys no longer change your slot while the walkthrough overlay is open: the up, down and page keys scroll the walkthrough instead, and Esc closes it.
- The tap-tempo metronome now follows the in-app Reduce motion switch, in either direction, as the guide says it does — previously it read only the system setting.
- The Beats and count fields in the figure editor now show an error under the field when you type something that is not a whole number in range, instead of silently keeping the previous value.
- Backing out of Device Sync pairing while it is still contacting the server no longer records a spurious error in the diagnostics log.
- The clear button inside a custom text-field filter on the Collection page now has a tooltip and a screen-reader name.
- The quick-search palette announces the highlighted result as you move through it with the arrow keys, and reports the result count as you type, for screen readers.
- The red, green and blue sliders in the colour editor are announced by name to screen readers.
- Pull-by figures imported before 0.4.0 no longer read "pull by along right": the implied "along" direction the migration recorded on them is silent again, so they display exactly like a freshly imported "pull by right".
- Searching for "take" now finds text such as "take hands four" in figures and notes; the word was being rewritten to "give & take" before the search ran.
- A turn written as "2 1/2", "2 & 1/2" or "2½" (for example "allemande left 2 1/2") now parses as a structured figure instead of a custom one. Settings → Re-check custom figures upgrades figures already imported that way.
- Re-checking custom figures keeps a walkthrough note you wrote on a figure that gets upgraded, instead of dropping it.
- Typing a long-s character (ſ, as in "Ladieſ") next to a role or move word no longer raises an error in the dance editor or on save; the text is left as written.
- The Collection's recently added and recently edited orders now break same-second ties by title, so a batch of imported dances keeps a stable order.
- The dialect editor now flags a role plural that spells another role's term or a move word, not only the singular.
- Shared programs whose dances came from two sources with the same id (for example ContraDB #457 and The Caller's Box #457) no longer point a slot at the wrong dance; bundles you already received still match as re-imports.
- Dances with non-Latin or punctuation-only titles are no longer flagged as possible duplicates of each other.
- When a source lists the same dance twice in one import, only one copy is imported and the kept row says so.
- Undo after linking two import rows to one dance restores that dance to its state before the import, not an in-between one.
- Restoring a backup in replace mode clears stale published-collection import status.
- A failed database upgrade now rolls back instead of leaving the collection unopenable.
- The scrubbed diagnostics export now removes venue names, addresses and contacts, choreographer names and locations, published-source authors, dance walkthroughs and link labels, and no longer keeps a username when a file path ends at your home folder.
- The scrubbed diagnostics export also now removes venue websites, schedule and price text, published-source URLs, and difficulty-level labels, and no longer lets a two-character value (a state code, a country code, a short name) through unredacted.
- Your backup-reminder cadence (off, weekly or monthly) now travels in backups and is restored with them.

## [0.5.0] - 2026-09-24

### Added

- A dance whose saved figures or tunes cannot be read now says so, on the dance itself and as a marker in your collection, instead of appearing to have none. Nothing has been deleted: what was saved is kept exactly as it is, and editing anything else about the dance will not replace it.
- Device Sync now tells you when a dance is being held back because its saved figures or tunes can't be read, instead of leaving it quietly missing from your other devices. The notice says nothing has been deleted and points at the only thing that fixes it: entering those figures or tunes again.
- Connecting a device to Device Sync now says plainly that anyone holding the sync phrase can read everything you sync, change or delete it on every connected device, and delete the whole store from the server. It appears on both the create and connect paths.
- Typing your own sync phrase instead of keeping the generated one now warns you to keep personal information out of it. Like the strength warning beside it, it never stops you using the phrase you chose.
- The Device Sync section now shows the server it is syncing with as a full address, whether that is the Caller's Compendium server or your own. A server that isn't the default one is still flagged.
- Device Sync settings now list the other devices connected to your store and let you remove one you no longer use, so it stops taking up one of the store's 32 places. A removed device can connect again with the sync phrase.
- Device Sync settings can now disconnect every device and delete the store from the server. This cannot be undone, and it is the only way to immediately remove what a leaked sync phrase still opens.
- Settings ▸ About ▸ View licenses now includes the license of fmptools, the open-source project the Caller's Companion importer is based on.
- Experimental settings now include Device Sync, which is off until you turn it on. It shows sync status, waits for WiFi by default, and reminds you that sync is not a backup.
- Device Sync now has a Connect flow: create a new store or connect to an existing one by phrase, with an optional one-time backup offer and clear disclosures about sharing and the phrase's no-recovery guarantee. If a previously connected store has gone missing, you're asked before it's replaced.
- Device Sync gains a 'Skip unused imported dances' setting to trim what a device with a large imported collection uploads (a dance used in a program or linked from another dance is always included), and a note on a venue whose address and contact details didn't come across when it synced from another device.
- You can review saved sync decisions in Settings and either merge a supported peer deletion or keep both records with a distinct local name; invalid or stale decisions remain safely retained.
- You can disconnect a device from its Device Sync store with Disconnect this device. It forgets the phrase and the server it was using and stops syncing on that device only, without changing your library, the store, or your other devices. Turning Device Sync off and on still keeps you connected.
- When you connect Device Sync, a Server field shows which sync server you're using. It's pre-filled with the Caller's Compendium server, and you can change it if you run your own. The app warns you before you use a different server and keeps showing it on the sync status.
- The Device Sync status now starts with the sync phrase this device is connected with, so you can add another device later without having written the phrase down when you first connected. It stays hidden until you tap Show, and Copy works without revealing it.

### Changed

- Inbound dance and program sync now uses the trusted sync envelope timestamps instead of conflicting metadata embedded in the record body.
- In the program builder, the scissors button on a slot now removes that slot from the program, and the redundant Remove slot entry has left the slot's ... menu. Removing a slot never deletes the dance from your collection.
- The screen shown when connecting finishes now says what actually happened to the first sync — that it has finished, that it didn't finish and will retry, or that it is waiting for WiFi or for a connection. It used to say the first sync was running now, which was never true by the time you could read it.
- That screen also repeats that sync is not a backup, which it previously left out.
- Duplicate dances merged when a device first attaches to a store are now reported on the Device Sync status surface, not only in the dialog shown after pairing. Reconnecting a store that went missing, rejoining a store that was replaced, and a first sync that had to wait for WiFi all report their merges now.
- The sync phrase disclosure no longer says that moving every device to a new phrase is the only fix for a leaked one: it leaves the old store readable by whoever has the leaked phrase, and deleting the store is the only thing that removes that at once.
- The "Skip unused imported dances" setting now says that turning it off uploads the skipped dances again, alongside what it already said about turning it on.
- Device Sync now converges steady-state edits through one guarded pass, queues at most one follow-up, protects newer local edits and records created during a pass from stale inbound snapshots, negotiates only final-manifest blobs after apply, rejects inbound non-shareable custom-field data, skips malformed relation records and dependent cascades when an inbound parent cannot be persisted, settles pending work before shutdown, stops before publication until local attach state exists, reuses unchanged peer manifests and verified blobs across isolated passes, and pauses for confirmation instead of silently recreating a missing collection. Malformed persisted Device Sync configuration no longer prevents the rest of the app from starting.
- Your synced deletions remain safe while cited records stay in use, and conflicting shared names now reconcile without silently losing references.
- Device Sync now fresh-attaches by unioning both sides before applying deterministic dance deduplication, rewiring references and preserving actionable review candidates for same-title dances with different choreography. Those ambiguities can be merged or kept distinct from the Sync decisions screen. Attaching to an empty store publishes through one guarded continuation, while stale manifest conflicts retry fresh attach on the next trigger and create conflicts stop without silently joining an existing store.
- Device Sync now quarantines records with implausible future timestamps, repairs timestamps only from permitted peer evidence, and keeps unsafe quarantined values and their enforced dependents out of publication until an agreed fallback is available.
- Backup restore and shared archive import now invalidate stale sync conclusions and rerun shareable-text normalization over restored data.
- In Settings > Experimental, Device Sync is now a section you can open and close. It starts closed while sync is off and open while it's on.
- Restoring a backup now pauses Device Sync until the restore finishes, preventing an in-flight sync pass from overwriting restored data.
- When you create a Device Sync store you can now type your own sync phrase instead of using the generated one. It still has to be four words separated by hyphens, and if the phrase you pick looks easy to guess the screen warns you without stopping you.
- Inbound Device Sync changes now refresh the open screens that depend on the updated records without requiring navigation or an unrelated edit.

### Fixed

- Device Sync now tells you to update the sending device instead of silently rewriting noncanonical inbound record content under the peer's timestamp.
- Startup no longer re-checks your whole collection on every launch once a single name has been left for later. Renaming a tag, choreographer or custom field to a name another one already holds is enough to trigger it, and the check then repeated forever; it now re-tries just the affected entries and stops once they are resolved.
- Searching by author or by a cited source now finds dances whose choreographer, source or custom-field text was repaired by the one-time text clean-up. The search index was left holding the old text, so those dances could not be found by it.
- Settings, Re-check custom figures now opens normally when a dance's stored figures cannot be read. Previously a single such dance made the screen show its error message, and Try again failed the same way every time. The unreadable dance is left out of the list, and nothing about it is rewritten.
- A dance whose stored figures cannot be read no longer stops the app from opening. The dance still appears in your collection, and its stored transcription is kept exactly as it is rather than being replaced with an empty one.
- A dance whose stored tune list cannot be read no longer stops the app from opening. The dance still appears in your collection, and its stored tune list is kept exactly as it is rather than being replaced with an empty one.
- Renaming a choreographer or a custom field to a name that is already taken now says so, instead of appearing to work and reverting the next time the screen is opened.
- Re-importing an archive no longer fails on a difficulty level whose label differs from another level only in how the accents are stored.
- Saving a setting whose entries differ only in how their accents are stored no longer fails; both entries are kept.
- Creating a custom field whose key another field already uses now tells you so and leaves the existing field alone. It used to fail without a message, so the new field simply never appeared.
- Reconnecting a Device Sync store that is no longer there now follows Sync only on WiFi: on mobile data with that setting on, nothing is sent and the app points you at the setting, with the question still waiting for you. A reconnection that doesn't go through now says so on the question instead of quietly reappearing, and a store that another of your devices has already recreated is joined rather than asked about again and again.
- Connecting a new device to a sync store no longer fails outright when one record from another device cannot be downloaded or is refused. That record is skipped and retried on a later sync, and the rest of the library arrives, so a single missing record or a device on an older app version no longer blocks the new device from syncing. Connecting still stops without saving anything when another device's record list cannot be read at all.
- Device Sync no longer skips a record because one other device sent a copy with an implausible clock. The offending copy is still refused and reported, and the record now arrives from any device that sent a sound one, along with the dances and programs citing it.
- A record held back on this device for an implausible clock no longer stops the dances and programs that cite it from receiving other devices' edits and deletions. Only the held-back record itself sits out, so an edit made on another device now arrives instead of waiting for this device's clock to be corrected.
- The choreographer details kept only on your own device — email, location, and the deceased marker — are no longer deleted when two of your devices rename two different people to the same name and both renames arrive in one sync. Both records are kept as they were, and the clash is recorded for review instead of the two people being merged into one record.
- When another of your devices renames a choreographer, tag, custom field, or difficulty level onto a name a different record on this device already uses, Settings → Sync decisions now offers Merge and Keep both for it. Until now the clash was listed with no action available, and the other device's change was skipped on every sync, so that record quietly stopped syncing with nothing telling you why. Merging two choreographers warns you first, because the email address, location, and deceased marker on the record that is not kept are stored only on this device and cannot be recovered.
- A custom field you marked private no longer causes the same field to be renamed on your other devices. Previously, receiving a shared field whose key matched a private field of your own renamed the shared one everywhere, on account of a field only this device had; now the private field is the one renamed, and it never leaves this device.
- Editing a record that another device has deleted, but that this device still uses, now keeps your edit and cancels the pending deletion. Previously the edit was discarded and the record was deleted once nothing referenced it any more.
- Undoing an import no longer erases a venue that a deleted program still points at, so restoring that program from Recently Deleted brings back its venue too.
- Undoing an import no longer destroys a deleted dance's author, tag, citation or custom field value. The association is kept, and the author, tag, source or field is kept as a deleted record rather than being erased, so restoring both the dance and that record brings the association back. Restoring the dance on its own does not, because a deleted author, tag, source or field stays hidden until it is restored too.
- Undoing an import can no longer silently strip a tag from a dance you still have. Removing a tag as part of an import rollback now stops rather than taking the tag off every dance that carries it.
- Search no longer finds a dance by the value of a custom field you have deleted. Previously, deleting a dance, then deleting a custom field that no remaining dance used, then restoring the dance from Recently deleted left the dance matching the deleted field's value in the search box, even though the dance's own page no longer showed that field. Restoring the field and then editing the dance makes its value searchable again.
- Deleting a Device Sync store no longer reports that nothing was changed when the store was in fact deleted. If the store is removed from the server but this device cannot disconnect from it, the app now says so and tells you how to finish, instead of inviting you to retry a deletion that already succeeded.
- The Device Sync device list no longer says that removing another device stops it syncing. Removing a device frees the place it used in the store, but a device that is still running publishes again the next time it syncs; the confirmation and the user guide now say so.
- The Filters heading now counts Level, Mixed level, Mixer and Minimum rating filters, so a collapsed panel no longer reads as if nothing is filtered — in the Collection and in the dance picker.
- If exporting or sharing a program hits an unexpected internal error, you now see an error message instead of nothing happening.
- The startup warning about a failed database integrity check, and its Dismiss button, now appear in your chosen language instead of always in English.
- Update download errors (no place to download to, incomplete or refused downloads, a failed security check, a failed install) now appear in your chosen language instead of always in English.
- The Device Sync status now tells you when a sync had something to report — records that differ on two devices and could not be resolved, a local creation kept from a peer's deletion, something on this device whose date the app can't trust, records from another device skipped as unusable, a suspect clock, an update deferred by your own edit, or changes that haven't reached your other devices. These notices block nothing and need no dismissal, and they clear by themselves once a sync stops finding the condition — at the latest the next time you open the app.
- Declining to replace a store that no longer exists now says sync is paused, and how to reconsider, instead of continuing to show the date of the last successful sync with the store that has gone.
- Undoing an import no longer leaves behind a choreographer the import created. When the imported dance had already been shared to another device it is kept as a deletion record, and those records no longer count as crediting the choreographer.
- Undoing a shared archive import no longer removes a venue that a retained program still points at.
- Device Sync now protects records before publishing their blobs, so undoing an import during synchronization preserves deletion evidence instead of losing the record permanently.
- Large device sync updates no longer fail when a dance or program has many relationships.
- Sync review decisions now stay safely pending when the affected local record was edited after the review was queued.
- If Device Sync cannot finish applying an incoming dance or program, it now leaves that record exactly as it was instead of keeping half of the incoming version. A half-applied record could otherwise stay different from your other devices indefinitely.
- Connecting Device Sync no longer fails with "Device Sync isn't available right now" on builds that were never given a sync server address.
- An incoming tag, author or custom field whose name is already taken by a different record is now reported instead of being quietly stored under the wrong name or merged into the record you had deleted.
- Device Sync no longer runs a pointless extra sync pass after every pass that applied changes.
- Restoring a backup or a shared archive right after turning Device Sync on no longer risks a sync pass starting while the restore is still writing.
- An unexpected database error while applying one incoming record no longer stops the whole sync pass, and no longer repeats on every later pass.
- Device Sync keeps what it learned from a pass that failed partway, so the warning about records no other device has picked up is no longer reset by an unreliable connection.
- Screens now refresh after a sync pass that only repaired timestamps, or that renamed a shared tag, author, source or level.
- A record you deleted that is still in use somewhere no longer takes edits back from a device that has not learned about the deletion yet.
- A synced program whose linked venue was deleted (or hadn't arrived yet on this device) no longer gets stuck reporting the same sync conflict forever. The program keeps its venue link as received from the other device instead of having it silently cleared.
- Device Sync no longer asks you to resolve a naming conflict it can settle itself. A peer's older deletion of a record you still have no longer raises a review you could only clear by renaming.
- A record you kept because something still uses it now receives edits from your other devices instead of reporting, on every sync, that it changed locally when it did not.
- Device Sync no longer forgets which records it has already merged when no other device is currently attached, so a device returning later no longer re-creates duplicates that were already resolved.
- Merging a saved sync decision about a difficulty level that was already merged away once now resolves onto the surviving level instead of failing and leaving the decision stuck.
- A clock-implausible peer record is now reported as quarantined rather than malformed, so it reads as a clock problem instead of a corrupt record.
- A saved sync decision no longer becomes permanently unresolvable after you edit the record it is about: the decision is re-queued against the current version instead of keeping the one captured when it was first raised.
- When another device brings back a record whose deletion this device was still holding — because something here was using it — the record now stays. It could previously disappear again on its own once the last thing using it was removed.
- The Device Sync status line no longer keeps showing a stale "Last synced" time after a sync attempt fails, finds the store has changed, or finds a previously connected store can no longer be reached; each is now named on the status line, with the last successful time still shown separately when there is one.
- A sync pass that hits an internal error is now recorded as a failed pass instead of surfacing as an unhandled error.
- Turning Device Sync off and back on no longer risks swallowing the next settings-only change instead of syncing it.
- The user guide's Sync decisions section now explains both kinds of conflict Device Sync can ask you to resolve, in plain language, instead of describing only one and naming an internal engineering work unit.
- Synced deletions are no longer applied on the strength of a companion deletion that the same pass then declines to apply, and a renamed difficulty level that was already merged away once is reconciled onto the surviving level instead of being reported as a conflict.
- Device Sync no longer stops applying changes after a peer deletes a dance that used a difficulty level this device had already deleted. The incoming deletion used to fail every pass and roll back the whole batch with it, so no further record could sync.
- Device Sync no longer re-derives the slow, salted sync-identity check on every step of a sync pass. Once a pass has confirmed prior use, later steps reuse that answer instead of repeating several seconds of CPU work per configured identity, including inside a held write lock.
- Saving while Device Sync is applying changes in the background no longer fails with a database error: both connections now use write-ahead logging and wait for each other.

### Removed

- Cut and paste reordering of program slots is gone; drag a slot by its handle, or use its move up and move down buttons, to reorder. Cut and paste for figures in the dance editor is unchanged.

### Data / Migrations

- Collections that already completed the one-time text clean-up rebuild their search index once on first launch, with the usual progress indicator, to repair entries left stale by it.
- Schema 35 -> 36: add the nullable queue-time local wire hash to Device Sync review rows so resolving a review can detect edits made after it was queued; existing review rows retain null hashes.

## [0.4.1] - 2026-09-19

### Added

- You can search Caller's Box and ContraDB online by figure text from Collection; ContraDB uses complete canonical move names.

### Changed

- The About page and GitHub Pages landing page now show the 0.4.0 release codename, “Allemande Left,” alongside the app version.
- You can more easily distinguish the Program defaults and Dance-authoring defaults sections in the Defaults pane.

### Fixed

- When you import or restore an archive with malformed content, the problem is reported as an archive error instead of an uncaught failure.
- Importing shared metadata no longer fails when an incoming tag or custom field matches one you already have but is written in a different Unicode form; the existing entry is reused instead.
- Private copies of files you share into the app are now removed after validation or dismissal.
- Saving a backup on Windows or Linux now writes to a temporary file and swaps it into place, so an interrupted save can no longer destroy your previous backup.
- Restoring a backup now resets settings missing from that backup to their defaults immediately.
- You no longer lose your newest dance or program editor changes when the app closes before autosave finishes.

## [0.4.0] - 2026-09-11

### Added

- You can track elapsed time and pause or resume while performing a single dance, with an opt-out under Program > Performance.
- You can search your Collection and online dance archives by author, including Caller's Box and ContraDB author searches.
- You can add an editable meanwhile container from the dance editor's Add menu and configure the side figures used to seed it in Settings.
- You can author ordered modifier containers, use bounded meanwhile/modifier containers in shorthand mappings, preserve them through backups and exports, and configure the figures seeded by Add modifier in Settings.
- You can now define, rename, reorder, and remove your own ordered dance difficulty levels from Settings > Defaults; existing dance assignments stay attached when a level is renamed, and levels in use cannot be removed.
- You can configure a default starting program template for manually created programs.
- You can now plan walkthrough and dance minutes separately for each program slot, with Perform showing each timing phase.
- You can show per-slot caller notes above dance titles while performing a program; the new Program > Performance setting is on by default.
- Program matrix rows now show numbered sections such as 1st, 2nd, and 3rd when breaks divide an evening into multiple sections.
- You can temporarily hide alternate rows in the program matrix without changing the saved program or its exports.
- Calling history can show the venues where a dance was called repeatedly, with a configurable number of results.
- You can show the phrases where each comparable move starts directly in the program matrix.

### Changed

- Align figure parameter names and pull-by variants across imports, rendering, and editing.
- Imported formations now keep recognized shape and source detail separate, so formation names are not duplicated in dance details.
- You can select, search, color, and export Reverse progression improper formations.
- You can show supported discouraged dance terms as canonical wording in dance details, notes, Perform mode, and exports. This display setting is on by default and never changes saved text.
- Releases now carry a memorable codename that can continue across versions or change with a new release.

### Fixed

- Dismissing the mobile figure picker now leaves an existing stand still figure unchanged and no longer reopens the picker after you enter a new one.
- You can undo marking all dances performed from a program without clearing earlier performed history or later edits.
- CallersBox imports now preserve the crossing dancers and explicit loop direction in Circulate figures.
- You now see “backing up” instead of “who” for the facing star dancer parameter in figure entry, search, defaults, and matrix controls.
- You now get the non-rolling role and relationship assigned correctly when you import a CallersBox roll-away annotation.
- When you import a mad robin from Callers Box, the app no longer invents which pair steps in front when the source does not say.
- You can import ContraDB hey ricochets with their structured timing and dancer-position flags.
- You no longer see tags in the dance or Collection pickers after removing their last live-dance association; newly created tags are saved together with the dance that uses them and survive an autosave restore.
- You can now sort the Program editor and Perform dance pickers by the first meaningful word when "Ignore leading articles when sorting" is enabled, including while a picker is open.
- You can read the complete move-substitution guidance on narrow screens.
- When you preview a dance in the Program editor, only one close control is shown.
- When you make an alternate primary, you now swap it with the nearest preceding primary while keeping the remaining alternates grouped.
- Related-dance links to temporarily deleted dances are hidden until the target is restored, instead of appearing as missing dances.
- ContraDB dances now preserve hall enders as structured figure details when you import them.
- The program editor now labels the note option “Add note / waltz”.

### Data / Migrations

- Upgrade existing v34 figure data and saved snippet signatures to the v35 taxonomy while preserving nested figures and snippet conflicts.
- When you first launch after this update, your legacy assumed mad robin subjects are corrected only when their source figure omitted an explicit subject, and your canonical and search indexes are rebuilt.
- The schema 32 to 33 migration adds a nullable purge-caption marker for program slots; existing rows keep their legacy ambiguity and are preserved losslessly.
- Existing program-slot planned times are retained as dance minutes.
- Schema 32 -> 35: add the purge-caption marker and configurable difficulty vocabulary with sync tombstones, then split program-slot planned minutes into nullable walkthrough and dance minutes while preserving existing planned values as dance minutes.
- Taxonomy 33 -> 35: normalize legacy mad-robin subjects only when the source omitted one, rename persisted parameter keys, consolidate pull-by aliases recursively through nested figures, and rebuild derived figure and search rows.

## [0.3.1] - 2026-09-03

### Added

- **JSON export delivery choices** — choose to save, copy the raw JSON, share
  through the OS, or cancel when exporting a dance or program as JSON.
- **Dialect dance-detail settings** — manage canonical figure text availability,
  dance-detail opening terms, free-text entry, figure shorthands, and walkthrough
  snippets together under Dialect. Canonical figure text is off by default.

- **Dance choreography re-import** — refresh figures, formation, and progression
  from every saved dance detail view, including read-only Program Editor previews,
  without replacing your saved metadata.

### Fixed

- **Program editor dance previews** — closing a wide preview no longer exits the
  editor.

- **CallersBox imports** — recognize 16-beat heys without an explicit duration
  and preserve supported bracketed balance-wave annotations.
- **Dance figures** — correct shared rendering, taxonomy defaults, and
  CallersBox/ContraDB imports reported in issue #1160.
- **Program dance picker** — remove the misleading detail chevron from rows
  whose tap action adds or replaces a dance.

### Data / Migrations

- **Schema 31 → 32** — add local Device Sync state tables for baselines, aliases,
  pending tombstones, review candidates, and publication history; existing user
  data is unchanged by these additive tables.
- **Taxonomy 32 → 33** — correct figure defaults and canonical figure-eight
  wording, rebuilding derived canonical and full-text rows once without changing
  stored figure JSON or the SQLite schema. This taxonomy marker is documentary;
  it does not trigger a database migration.

## [0.3.0] - 2026-09-01

### Changed

- **Privacy policy** — disclose that credited choreographers, authors, callers,
  and bands can be personal data about third parties, while documenting the
  configured sync service and local-only contact fields.

### Fixed

- **Windows Settings navigation** — use an update icon that renders correctly
  for the Updates section.
  
- **Shareable text normalization** — sanitize before NFC composition and
  re-repair existing values that were left decomposed by the previous order.
  
- **Related dance links** — manually saved relationships now stay synchronized
  in both directions, including retargeting and removal.
- **Transitive related-dance groups** — optionally keep a related-dance group
  synchronized across all of its members, with group-wide removal that
  preserves unrelated ordinary links.

### Data / Migrations

- **Schema 29 → 30** — remove redundant normalization collision snapshots;
  existing skip identities are retained automatically and no user content or
  timestamps are changed.
- **Schema 30 → 31** — add an optional transitive marker to related-dance links;
  existing links remain ordinary by default.

## [0.2.0] - 2026-08-31

### Added

- **Program dance previews** — inspect saved or online dance details from the
  program builder without adding or importing them. Hold a result or dance slot
  for a temporary wide-screen preview, or use **View details** for a
  keyboard-accessible read-only preview.

- **Dance statuses** — Draft and Variation are now available in the dance
  editor, status filters, and status presentations.
  
### Changed

- **Privacy policy** — the published policy now discloses optional Device Sync,
  the content its operator can access, venue fields that remain local, the
  freeform-note limitation, and break-glass access-log retention.
  
- **Import review** — review rows now show author, formation, and source
  attribution; pasted title lists with multiple exact matches now offer a
  grouped choice instead of discarding the candidates.
  
- **Dance file exports** — the dance **Export** menu now offers privacy-safe
  `.ccshare` and `.json` files containing the dance and its referenced,
  shareable metadata. Recipients review the import before committing it and can
  undo a successful import.
  
- **Desktop in-app updates** — verified Windows installers now start directly
  after **Download & install**. On macOS, choose whether to update immediately;
  the disk image opens before the app closes so you can replace it in
  **Applications**, or defer with **Update and restart**.

### Fixed

- **Text input sanitization** — Normalize and sanitize shareable text on local 
  writes, including existing collections repaired safely on database open.

- **Meanwhile groups in the dance editor** — beat totals and section labels now
  update immediately when you group figures, before saving the dance.

- **macOS shutdown** — quitting from the Dock, menu, or Command-Q now waits for
  the local database to close before macOS tears down the app.

- **Windows shutdown** — closing the app now completes Flutter's native window
  teardown before the runner releases COM resources, preventing a crash on exit.

### Data / Migrations

- **Schema 28 → 29** — add the `normalisation_skips` table so collisions found
  during shareable-text normalization are recorded safely for later retry
  without losing existing data.

## [0.1.3] - 2026-08-26

### Changed

- **Collection and Programs picker** — filter dances by whether they have been
  called in the active caller and performed-history scope.
  
### Fixed
  
- **macOS app name** — Finder and release bundles now use a branded name instead
  of the internal `compendium_app` build name.
  
- **Caller's Box bracket annotations now preserve stated dancer context.**
  Supported square-bracket dancer sets populate an otherwise unstated figure
  subject; supported context is retained as a dialect-aware note when the
  subject is already explicit or the move has no subject slot. Non-duple and
  unrecognised dancer descriptions remain custom figures rather than being
  silently dropped.

- **Caller's Box imports** — selected fall-back and formation clauses now import
  as existing figures instead of making the whole source line custom.

## [0.1.2] - 2026-08-25

### Changed

- **Collection import** — browse signed Published collections from the Import
  dances source picker, and open custom fields or recently deleted dances in
  the desktop detail pane.

- **Program editor** — keep Event date visible while grouping the remaining
  event metadata under **More details**; mobile import actions now state what
  each source imports.

- **Navigation icons** — align Program, Experimental, and Collection actions
  with their destinations.
  
### Fixed

- **macOS in-app updates** — choosing **Download & install** now opens a Save
  As dialog before downloading the disk image, so macOS records user-approved
  download provenance and can launch the installed notarized app.

- **Dialect move wording templates** — long-wave and promenade branches now
  appear only after choosing those moves, while a single circle template keeps
  the automatic **single file** prefix.

## [0.1.1] - 2026-08-24

### Changed

- **Dialect editor** — organize dialect settings into collapsible sections,
  keep the preview visible, and confirm before discarding edits or resetting
  wording templates and discouraged terms.

### Fixed

- **Figure alias editor previews** — changing a shoulder or hand parameter now
  immediately updates the inverse-pair move name in the editor.
  
- **Compact do-si-do and see-saw names** — canonical figure text now uses
  `dosido` and `seesaw`, while imports and full-text search continue accepting
  the legacy spaced and hyphenated spellings. (issue #1056)
  
- **AirDrop `.ccshare` files** — iOS and macOS now identify shared program
  bundles as Caller's Compendium files instead of generic JSON/text.

- **Parameter-aware dialect move wording** — global wording now has separate,
  complete templates for parameter branches of long waves, promenades, and
  circles, preventing single-file and in/out choreography from being lost.

- **Gate previews** no longer show the internal `unspecified` label when you
  add a gate without filling in its subject. (issue #1038)

- **Dialect wording templates** — the dialect editor now blocks malformed or
  oversized move wording templates instead of saving settings the renderer will
  ignore. (issue #1043)

- **Imported walkthroughs** — preserve dance walkthrough text when committing
  published collections and generic archive/JSON imports. (issue #1040)

- **Program auto-commit** — edits made while an auto-commit clears its recovery
  draft are no longer overwritten by the older committed snapshot.
- **Programming Matrix PDF privacy** — linked venue postal addresses are now
  removed from the exported matrix header while the public venue name remains.

- **User-guide navigation** — Settings and import instructions now match the
  current section layout, and the guide now covers signed published collections.

- **Database reset recovery** — resetting an unsupported database now reloads
  the app in-process with a fresh runtime instead of leaving the recovery dialog
  visible until the application is reopened.

- **Complete backups** — backups now preserve custom fields and their values even
  when **Include in sharing** is turned off; that setting still keeps them out of
  files you share with other people.

- **macOS shutdown stability** — the database now closes before the native
  window is destroyed, preventing an intermittent crash during application exit.

### Added

- **iOS browser sharing** — share supported Caller's Box and ContraDB dance
  links, or ContraDB program links, to queue them for review in Caller's
  Compendium. The share extension confirms the queueing result in the app's
  selected language; open the app to review and import the link.

- **Experimental settings** — a new section provides a home for features that
  are still in development.

- **Program picker online search** — search The Caller's Box or ContraDB from
  the program builder, then import and add a result directly. Non-break note
  slots can also be replaced with a selected dance from their edit dialog.

### Data / Migrations

- **Taxonomy 31 -> 32** — canonical figure names for do-si-do and see-saw are
  now `dosido` and `seesaw`; legacy spellings remain accepted and normalized at
  the full-text query boundary. Existing stored figure JSON and SQLite schema
  are unchanged; derived FTS rows rebuild once.

## [0.1.0] - 2026-08-21

Flutter build: `0.1.0+1`.

This section covers the `0.1.0` line. **`v0.1.0-beta.9`** (this pre-release) builds
on **`v0.1.0-beta.8`** and covers the latest improvements since that release.
The changes since beta.8 are grouped first; the standing feature overview and
install notes follow.

### Added

- **Signed published collections** — discover and import immutable dance
  collections from the trusted Compendium Analect catalog after detached
  signature and archive digest verification, with collection-level consent and
  provenance tracking. (issue #862)

- **Re-import choreography from a dance detail** — choose Caller's Box,
  ContraDB, or a single-dance Caller's Compendium JSON file, review the parsed
  dance, then update only its figures, formation, and progression. Your notes,
  ratings, tags, links, authors, citations, and other collection metadata stay
  intact. (issue #990)

- **Directed promenades** now import their stated rotation sense into the
  existing `promenade.turn` parameter. TCB `clockwise`/`counterclockwise`
  qualifiers no longer force the whole line to custom, and ContraDB's
  `on the left`/`on the right` wording is promoted from a note to
  `clockwise`/`counterclockwise` respectively. Unrelated source tails remain
  notes. (issue #771)

- **Parameterized program-matrix columns** — define taxonomy-move columns with
  optional exact parameter constraints, with most-specific matching and unified
  reorder, rename, hide, and delete controls. Matching figures replace their
  ordinary built-in column, and unmatched parameterized columns stay out of the
  matrix. (issue #935)

- **Compound program-matrix columns** — define named, per-dance columns for
  strictly-adjacent sequences of at least two exact taxonomy moves. Matching is
  additive, so figures retain their built-in or parameterized memberships;
  compounds appear only when their contiguous sequence is present and never
  participate in adjacent-dance collision warnings. (issue #935)

- **Edit the program-matrix columns** — a new **Settings → Program → Matrix
  columns** editor lets you reorder, rename, and remove the matrix's built-in
  columns app-wide. Changes apply live on screen and in the PDF export. Removed
  columns stay listed so you can restore them, and two reset controls bring back
  removed columns (keeping your renames) or restore the shipped defaults behind
  a confirm. (issue #935)

- **Configurable program-matrix columns (foundation)** — the program matrix can
  now honour an app-wide column configuration: built-in columns can be hidden,
  reordered, and renamed, applied live wherever the matrix is shown (on-screen
  and in the PDF export). The configuration is stored as a preference that
  travels in local backups and is validated on restore, so a malformed blob is
  dropped rather than applied. No editor UI is exposed yet — this PR lands the
  model, persistence, and wiring only. (issue #935)

- **`promenade.destination`** — single-file promenade figures can now carry a
  structured destination param (e.g. "to next neighbors", "to neighbors"). The
  ContraDB importer recognises `to new neighbors`, `to the same neighbors`, and
  `to {dancer-set}` tails; these are stored as `destination` instead of the
  figure note. The param uses the existing dancer-set vocabulary
  (`nextNeighbors`, `neighbors`, `partners`, …) and defaults to `unspecified`
  (= "not stated"), so existing figures are unaffected. Destinations appear in
  display, search, and filter. (taxonomy v29, issue #921)

- **`promenade.turn`** — promenades can now record a rotation sense
  (`clockwise`/`counterclockwise`), the slot the ContraDB/TCB parser
  extensions in issue #771 are blocked on. Editable in the dance editor;
  hidden and automatically reset to "not stated" whenever `dir` is
  `in`/`out`/`up`/`down`, where a rotation sense doesn't apply. (taxonomy v30,
  issue #989)

### Changed

- **Numeric custom fields** — reject `NaN`, infinity, and overflowed numeric
  input instead of allowing values that cannot be encoded in JSON.

- **Dialect move wording templates** — optionally customize the display sentence
  for each taxonomy move in Settings → Dialect. Templates support computed move
  slots, warn about omitted slots, and require confirmation before saving
  incomplete templates. They are bounded and sanitized on import; canonical
  text, search, and deduplication remain unchanged.

- **Dance editor figure wording** — add an optional per-dance wording override
  for structured figures. The override is previewed with the active dialect and
  affects display only; canonical search and deduplication remain unchanged.

- **Collection search** — search can now be scoped to **All fields**, **Title**,
  or **Figure**. Short prefixes and longer literal substrings, including
  punctuation-spanning title text, use derived local indexes; online search
  remains title-only.

- **Program editor auto-save** — enable **Settings → Program → Auto-save program
  changes** to commit valid edits as you work and avoid the discard warning when
  leaving the editor. It is off by default, so explicit Save remains unchanged
  until you opt in.

- **Windows release artifacts are now signed via Azure Trusted Signing** when the
  release workflow's repository variables are configured: the portable bundle
  binaries and generated installer are signed through the WUS2 endpoint.
  Releases retain an unsigned fallback when that configuration is absent.

- **Settings → Program** — a new **Program** settings section now holds the
  program-facing preferences that previously lived under **General**: the reusable
  **Venues** toggle and venue manager, the programming-matrix **Flag exact beat
  overlap only** toggle, the **Auto-size Perform cards** toggle, and the two
  **Calling history** toggles. Nothing about what these settings do changed —
  only where they live. (issue #935)

- **Single-file circle wording** now matches the rest of the app: `turn` is
  shown as `left`/`right` (was previously shown as
  `clockwise`/`counterclockwise`) in both the dance view and search text.
  (taxonomy v30, issue #989)

- **`promenade.destination` now appears on any promenade whose direction is
  stated as something other than the default** (previously it only appeared
  on single-file promenades). A single-file promenade with an unstated (i.e.
  default `across`) direction that already had a destination set will no
  longer show that destination in the rendered text — the stored value is
  kept, not deleted, in case direction support is added for it later.
  (taxonomy v30, issue #989)

- One-time startup migration: existing promenade and single-file-circle
  figures are re-indexed for search once, to pick up the wording and
  rendering changes above. This is automatic and does not require any user
  action. (taxonomy v30, issue #989)

### Fixed

- Import dedupe now treats canonically equivalent NFC/NFD title and author
  spellings as the same comparison key, preventing duplicate dances and
  choreographer rows. (issue #1021)

- Archive re-imports no longer link programs to soft-deleted venues; an exact
  provenance match restores the venue before the program is persisted. (issue
  #1016)

### Data / Migrations

- **Schema 25 → 28** — schema v26 adds venue provenance for reliable shared-bundle
  deduplication, v27 records published-collection import history, and v28 adds
  scoped Collection prefix and substring indexes. Existing derived indexes are
  rebuilt automatically; existing user data is preserved.

- **Taxonomy 28 → 31** — versions v29–v31 add structured promenade destinations
  and rotation senses, revise promenade and single-file-circle wording, and add
  standalone turn figures. This is a documentary marker: it is not read at
  runtime and does not itself rewrite the database.

### Compacting beta.N changelogs

Previous releases under the 0.1.0-beta.N tagging scheme made in-place edits to
this changelog. The changelogs for each checkpoint can be found in the published
changelog for each previous beta tag:
- [v0.1.0-beta.8 (2026-08-14::7f5ca12)](https://github.com/ibanner56/CallersCompendium/blob/7f5ca1214766757eabc2f2f2d2c9cb9698af3215/app/CHANGELOG.md)
- [v0.1.0-beta.7 (2026-08-12::0e2d664)](https://github.com/ibanner56/CallersCompendium/blob/0e2d664c7dbd2ffcdcfff8c8587b35ccd68f7d63/app/CHANGELOG.md)
- [v0.1.0-beta.6 (2026-08-01::3d6a476)](https://github.com/ibanner56/CallersCompendium/blob/3d6a476bbf5f82511980ed017fe2ac6e3cc5278d/app/CHANGELOG.md)
- [v0.1.0-beta.5 (2026-07-29::8e3ca47)](https://github.com/ibanner56/CallersCompendium/blob/8e3ca4758aef24975f5ad11bd2b7150b95eabcc6/app/CHANGELOG.md)
- [v0.1.0-beta.4 (2026-07-22::208c54b)](https://github.com/ibanner56/CallersCompendium/blob/208c54b76791a8f4bd2f83d54c57dfa5928cd248/app/CHANGELOG.md)
- [v0.1.0-beta.3 (2026-07-20::a23dd01)](https://github.com/ibanner56/CallersCompendium/blob/ee25bdf359884d1278f018cc896fec6e781bcc1c/app/CHANGELOG.md)
- [v0.1.0-beta.2 (2026-07-19::dcda0c9)](https://github.com/ibanner56/CallersCompendium/blob/dcda0c935d8d7a097ba31e2f6b9c6155bae684ee/app/CHANGELOG.md)
- [v0.1.0-beta.1 (2026-07-17::276e14a)](https://github.com/ibanner56/CallersCompendium/blob/d2871a031e6998f685dfb65cf862aacacfc6082e/app/CHANGELOG.md)
- [000 CHANGELOG (2026-07-15::fe4376b)](https://github.com/ibanner56/CallersCompendium/blob/fe4376b7fb57ff926ac490cf74def6b178aeb89f/app/CHANGELOG.md)
