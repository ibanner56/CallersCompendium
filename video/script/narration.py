# Narration for the Caller's Compendium intro videos.
# Pitch: v4, the originally recorded script updated for app 1.0 with the
# maintainer's corrections and the wording of their final takes. The version
# number is left out on purpose, so the video does not date.
# Tour: v4, v3 (the plainer, friendlier voice) updated for app 1.0 with the
# maintainer's pitch corrections: general sharing instead of the QR code,
# "figures" rather than "moves", Device Sync on its own Settings page, and
# "out now" instead of the open beta. Lines already recorded carry the narrator's own wording.
# Original copy written for this project. Each scene: (id, title, on-screen, [(line_id, text)]).

PITCH = [
    ("p_hook", "Open", "Title card.", [
        ("p_hook_1", "Your dances live everywhere: index cards, notebooks, old emails, and the back of your head."),
        ("p_hook_2", "Caller's Compendium brings them together."),
    ]),
    ("p_collect", "Your collection", "The collection; a short list of titles pasted into Import and found online; a search by figure, then saved.", [
        ("p_collect_1", "It's a free, open-source dance organizer for contra callers, with English country and square dances too."),
        ("p_collect_2", "Paste in a list of titles, and it looks them up online for you."),
        ("p_collect_3", "Then search your library by title, by author, or by the figures themselves, and save the searches you use most."),
    ]),
    ("p_program", "Programs", "A draft program with a break and an alternate, then its Matrix tab.", [
        ("p_program_1", "Plan the evening with programs: put your dances in order, mark the break, and keep an alternate ready."),
        ("p_program_2", "The matrix shows the shape of the night at a glance, and flags back-to-back dances that repeat themselves."),
    ]),
    ("p_perform", "Perform", "A program in Perform mode; the next slot; then Swap this dance.", [
        ("p_perform_1", "When it's time to call, Perform mode gives you big, high-contrast cards made to be read at a glance."),
        ("p_perform_2", "And if you need to make a change at the last minute, swap in a better fit without stepping away from the stage."),
    ]),
    ("p_dialect", "Dialect", "Leads/Follows chosen, and a dance's figures reword themselves.", [
        ("p_dialect_1", "Call in your own words: Larks and Robins, Leads and Follows, or a dialect you build yourself."),
    ]),
    ("p_more", "More, and everywhere", "The Share menu, the calendar export, Settings ▸ Device Sync, and the Soft dark theme.", [
        ("p_more_1", "Share dances and programs with other callers, put your gigs in your calendar, and try experimental features like Device Sync, which keeps your devices in step without requiring an account."),
        ("p_more_2", "It runs on Windows, Mac, Linux, iPhone, iPad and Android. It works offline, and it never tracks you."),
    ]),
    ("p_cta", "Call to action", "End card with platforms and the download link.", [
        ("p_cta_1", "Caller's Compendium is out now. Download it free, and help shape what comes next."),
    ]),
]

LONG = [
    ("l_intro", "Welcome", "The demo library, a dance, a program, and Perform mode, as a preview.", [
        ("l_intro_1", "Hi there, and welcome to Caller's Compendium, a free, open-source dance organizer for callers."),
        ("l_intro_2", "Over the next few minutes, we'll bring in some dances, take a close look at one, write one of our own, plan an evening, and then call it from the stage."),
        ("l_intro_3", "Along the way we'll pick up some newer tools, like saved searches and program templates, and we'll finish with the experimental features that are still being worked out."),
        ("l_intro_4", "Everything here works offline, on Windows, Mac, Linux, iPhone, iPad and Android, and your dances stay on your own device."),
    ]),
    ("l_tour", "A quick tour", "A fresh install: the navigation rail, Ctrl+K search, the built-in guide, and the sample dance.", [
        ("l_tour_1", "Down the side are the main parts of the app: Collection, where your dances live; Programs, your set lists; and Settings."),
        ("l_tour_2", "Search is one keystroke away from anywhere, and the whole user guide is built in, so it's there with you even in a hall with no signal."),
        ("l_tour_3", "A new install isn't empty, either. There's one sample dance, The Baby Rose, so you've got something to explore."),
    ]),
    ("l_import", "Bring your dances in", "Import dances, the source menu, a pasted list of titles, the review screen (to import, already have, not found), then Import.", [
        ("l_import_1", "Most callers already have their dances somewhere. Choose Import dances, and pick where they're coming from."),
        ("l_import_2", "That could be the Caller's Box or ContraDB, a spreadsheet, notes you've typed up, a file from another caller, or your whole library from Caller's Companion."),
        ("l_import_3", "Got a list of favorites, or an old set list? Choose a list of titles and paste them in, one per line."),
        ("l_import_4", "It checks against your collection first, then looks online for the rest."),
        ("l_import_5", "Nothing's added until you've had a look, and each dance shows who wrote it, where it came from, and how much of the choreography the app understood."),
        ("l_import_6", "Dances you already have, and ones it couldn't find, get their own lists. It never guesses."),
        ("l_import_7", "Choose Import, and they're in."),
    ]),
    ("l_published", "Published collections", "Browse published collections: the catalog of ready-made collections.", [
        ("l_published_1", "Starting from scratch? Have a look at the published collections: ready-made sets of dances that you can bring in all at once."),
    ]),
    ("l_search_online", "Search the archives", "Online search against ContraDB; one result is previewed and imported.", [
        ("l_search_online_1", "You can also search online by title, choreographer, or even by figures."),
        ("l_search_online_2", "Pick a result to preview it, and if it's the one you're after, import it with just one click."),
    ]),
    ("l_dance", "Read a dance", "A dance in detail: figures by phrase, details, links and videos, calling history, and the toolbar.", [
        ("l_dance_1", "Pick a dance to see the whole thing. The figures are laid out phrase by phrase, A1 through B2, with the beats for each one."),
        ("l_dance_2", "Alongside them you'll find the formation and progression, who wrote it and where it came from, and room for your own calling notes, tags and rating."),
        ("l_dance_3", "A dance from the Caller's Box links back to its page there, and to any videos posted online."),
        ("l_dance_4", "Its calling history shows every time that you've called it, and where it fell in the program."),
        ("l_dance_5", "From here you can edit the dance, add it to a program, share or print it, or open it straight into performance mode."),
    ]),
    ("l_share", "Share a dance", "Export, Share dance file, sent to another caller; it opens in their app for review before anything is added.", [
        ("l_share_1", "To hand a dance to another caller, share it however you'd like. The dance opens in their app, ready for review before they add it to their collection."),
    ]),
    ("l_author", "Write a dance", "Simplicity Swing (Becky Hill): New dance opens with its starting figures; a figure is opened, its move picked from the suggestions and its details set, then a few more; the beat total; the rest pasted with Add figures from text; then saved. Free-text entry stays off, as it is by default.", [
        ("l_author_1", "Of course, not every dance is online. To add one yourself, choose New dance, and give it a title. It starts with eight placeholder figures, ready to fill in."),
        ("l_author_2", "Open a slot, type the first few letters of the figure, and pick it out from the list."),
        ("l_author_3", "Then set the details: who's dancing it, how far they go, and for how many beats they're moving. You only see the choices that fit that figure, and a running count shows whether the beats add up for the dance."),
        ("l_author_4", "Already have the dance written out? Add figures from text to bring in a whole list at once, one figure per line."),
        ("l_author_5", "On an iPhone, an iPad, a Mac or Windows, it can even read them off a photo of an index card."),
        ("l_author_6", "Anything it doesn't recognize is kept word for word and marked for you. Add your notes and save, with undo and redo if you change your mind."),
    ]),
    ("l_types", "English and square dances", "The dance editor switched to English country (formations, meter and key) and to square (its calls); nothing is saved.", [
        ("l_types_1", "The app isn't just for contra, either. Set a dance's type to English country or squares, and the editor speaks that dance's language, too."),
        ("l_types_2", "English dances have their own formations, a meter and a key, and their timing is in bars. Squares have heads and sides, corners, partners, and calls all of their own."),
    ]),
    ("l_find", "Find the right dance", "A text search, filters, By-phrase search, then Save this search and the saved search in the search box.", [
        ("l_find_1", "As your collection grows, the search box looks through titles, authors, figures and notes."),
        ("l_find_2", "Filters narrow it down by formation, rating, tags, author, or calling history."),
        ("l_find_3", "And because the figures are structured, you can search the choreography itself. By phrase lets you ask what happens in each part of the dance."),
        ("l_find_4", "When you've built a search you'll want to use again, save it. It'll be waiting in the search box next time, and it always runs against your collection as it is right then."),
    ]),
    ("l_program", "Plan an evening", "A new program: title, date and times, dances added, a break, an alternate, the Matrix tab, and the Export menu.", [
        ("l_program_1", "Now let's plan an evening. In Programs, we start a new one, give it a date, a venue, a band, and start and end times."),
        ("l_program_2", "Add dances from your collection, put them in order, and drop in a break, a waltz, or a note to yourself."),
        ("l_program_3", "Mark a dance as an alternate, and you've got a backup ready right then on the night."),
        ("l_program_4", "The Matrix tab turns the program into a grid worked out from the choreography: dances down the side, figures across the top."),
        ("l_program_5", "It marks where each figure first shows up in your program, and flags neighboring dances that have the same figures at the same time."),
        ("l_program_6", "When your program is ready, print it, email it, share it along with every dance in the program, or put it on your calendar."),
    ]),
    ("l_templates", "Program templates", "Settings, Program templates: a template with a slot rule; a new program from it and Fill; Import program, From calendar.", [
        ("l_templates_1", "If you call the same kind of evening over and over, you can make it a template, in Settings, under Defaults."),
        ("l_templates_2", "A template can hold dances and breaks, plus rules: a placeholder, like an easy opener, tied to one of your saved searches."),
        ("l_templates_3", "Start a program from your template, choose Fill, and the app offers just the dances that fit."),
        ("l_templates_4", "And if your bookings live in an online calendar, the app can turn each gig into a draft program for you automatically."),
    ]),
    ("l_perform", "Perform mode", "Perform mode: next slots, clocks, tap tempo, the walkthrough-done button, then Swap this dance.", [
        ("l_perform_1", "When it's time to call, open performance mode. Each dance gets a big, high-contrast card that fills your whole screen, made to be read at a glance."),
        ("l_perform_2", "Step through your program with the arrows on your keyboard or taps. Clocks keep track of your evening and of each dance, and the screen always stays awake."),
        ("l_perform_3", "Need a tempo? You can tap it out on the silent metronome. And when the walkthrough is done, one tap starts your dance clock."),
        ("l_perform_4", "If the floor isn't ready for the next dance that you have planned, swap in a better fit without stepping away from the stage. The swap opens already searching for dances like the one that you had planned, and the one you swapped out stays there as an alternate if you want to go back."),
    ]),
    ("l_dialect", "Your dialect", "Settings, Dialect: a new Larks and Ravens dialect with its live preview, then applied to a dance, and chosen for a program.", [
        ("l_dialect_1", "Now, callers don't all use the same words, and Caller's Compendium doesn't make you."),
        ("l_dialect_2", "Your dialect sets the role names, how each figure is called, and which terms get flagged."),
        ("l_dialect_3", "Larks and Robins is the default, and Leads and Follows is built in. You can also build your own dialect, with a live preview as you go."),
        ("l_dialect_4", "Under the hood, every dance uses one standard vocabulary, so search keeps working and your library stays portable. Each type of dance has its own dialect, and a program can have its own set for a particular hall."),
    ]),
    ("l_lab", "Glossary", "Settings, Glossary & custom figures: Show glossary on; the Glossary entry for dosido.", [
        ("l_lab_1", "In Settings, the Glossary and custom figures turns on two more tools."),
        ("l_lab_2", "The Glossary covers every figure the app knows, for contra, English and square dances: what they mean, and how they're danced, and what else it might be called. You can add your own notes to any of them."),
    ]),
    ("l_custom", "Custom Figures", "Custom Figures on; a new combination figure in the editor, saved.", [
        ("l_custom_1", "Custom Figures lets you teach the app figures of your own."),
        ("l_custom_2", "You can combine figures that it already knows, or you can make a brand-new one with its own wording and parameters."),
        ("l_custom_3", "Once it's saved, you can use it in any dance."),
    ]),
    ("l_exp", "Experimental: Repertoire", "Settings, Experimental; Repertoire turned on and opened from the Collection.", [
        ("l_exp_1", "Now for the experimental features. They're under Settings, Experimental, and each one stays off until you decide to turn it on."),
        ("l_exp_2", "Repertoire shows you your most and least called dances, the ones you've never called, and the figures and authors that you often lean on."),
    ]),
    ("l_validate", "Experimental: Dance validation", "Check choreography turned on; a dance's details ending in the Verified strip; the same dance in the editor, one figure changed, and the status chip turning to A figure didn't fit; the chip is clicked and the explanation opens, naming the figure, and stays up long enough to read. The change is discarded.", [
        ("l_validate_1", "Dance validation checks the choreography of your contra dances. It runs the figures in order, to see whether each one works from where the dancers are standing, and whether the dance itself actually progresses."),
        ("l_validate_2", "The result shows up in the dance detail card, and it's in the editor, too, so that while you're writing or changing a dance, you can follow along as you go."),
        ("l_validate_3", "If a figure doesn't fit, or something's not quite right, tap the result, and the app explains what went wrong, and at which figure."),
        ("l_validate_4", "It's still learning, of course, so take it as a second pair of eyes, not a verdict on the dance."),
    ]),
    ("l_suggest", "Experimental: Suggestions and Event rules", "Suggestions on; the program builder's dance list sorted by Suggested, with Why?; then an event rule made from the builder's Rules button, and a program that breaks it.", [
        ("l_suggest_1", "Suggestions can rank the next dance for your program, weighing variety, formation, difficulty, and what you've called lately at that venue."),
        ("l_suggest_2", "Each suggestion tells you why it's there."),
        ("l_suggest_3", "Event rules let you write down your own programming guidelines, like at most one Becket dance in a row, and the program builder warns you when your program breaks one."),
    ]),
    ("l_weekend", "Experimental: Weekends and series", "Weekends and series on; two programs selected and shown in Combined view.", [
        ("l_weekend_1", "Weekends and series lets you put several programs into one matrix, so you can see where a dance weekend repeats itself."),
    ]),
    ("l_cards", "Experimental: Calling cards", "Calling cards on; the card layout editor with live preview.", [
        ("l_cards_1", "Calling cards lets you print dances onto index cards, laid out the way that you'd like, for one dance, a whole program, or a handful that you pick."),
    ]),
    ("l_sync", "Device Sync and backups", "Settings, Device Sync, on two devices side by side: one creates a sync store, the other joins with the phrase and receives the library; then Backup & restore.", [
        ("l_sync_1", "Device Sync is experimental, too, but it has its own page in the settings. It keeps your library connected across your devices, with no account and no sign-in."),
        ("l_sync_2", "On your first device, turn it on and choose Create a new store. The app comes up with a random four-word sync phrase."),
        ("l_sync_2b", "On another device, choose Connect to an existing store, and enter that same phrase."),
        ("l_sync_2c", "A moment later, your whole library shows up."),
        ("l_sync_3", "Now, Sync isn't a backup, so keep making those. Export your whole library, programs and settings to one file, and you can restore it on any other device."),
    ]),
    ("l_outro", "Private, accessible, yours", "Settings, Appearance: the High contrast theme for a moment, then Soft dark; App language; and back to the collection, still in Soft dark.", [
        ("l_outro_1", "The whole app is designed for accessibility, with keyboard shortcuts, screen reader support, and high-contrast themes, and it's packaged with six languages."),
        ("l_outro_2", "There's no analytics, no tracking, and no telemetry. It only goes online when you ask it to."),
        ("l_outro_3", "Caller's Compendium is out now. Download it free, and help shape what comes next, and hey, happy calling!"),
    ]),
]

# Lines with a finished take: the teleprompter leaves them out. That is now the
# whole pitch, which is finished.
REUSED = {lid for _sid, _title, _onscreen, lines in PITCH for lid, _text in lines}
