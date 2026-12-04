# Character Dossiers & Scene-Planning Reference (`guest_from_the_future`)

> **Living Narrative & Casting Reference** — Complete bios, personalities, canonical lore facts, communication styles, voice direction, and inter-character relationships for all 12 locked characters. Companion to [`ART_AND_DESIGN_BIBLE.md`](ART_AND_DESIGN_BIBLE.md).
>
> **World Tone:** Optimistic, sunlit 22nd-century post-scarcity Earth and open-access interstellar exploration inspired by Kir Bulychyov's *Alisa Seleznyova* books. Zero Soviet ideological iconography; English primary script & ElevenLabs `eleven_v4` VO.

---

## Quick Cast & World-Height Matrix

> **Mandatory Perspective Scaling Rule:** All heights below are mirrored in [`tools/game_pipeline.py:CANONICAL_HEIGHT_M`](../tools/game_pipeline.py). Every scene defines its vanishing horizon (`horizon_y`) and architectural ruler (`ref_y`, `ref_px_per_m`) so standing, seated, kneeling, and distance-foreshortened heights are computed mathematically via `compute_perspective_height_px()` and checked within `±8%` via `verify_scene_perspective_scales()`.

| # | Character (`char_id`) | Reference Sheet | Standing (`m`) | Seated / Kneeling (`m`) | Head Frac | Ratio vs. Alisa | Role in POC |
| :-: | :--- | :--- | :---: | :---: | :---: | :---: | :--- |
| 1 | **Alisa Seleznyova** (`alisa`) | [`char_alisa.png`](reference_art/char_alisa.png) | **`1.38 m`** | `1.02 m` / `0.86 m` | `15.5%` | `1.00×` | Playable protagonist |
| 2 | **Professor Rrrr** (`prof_rrrr`) | [`char_prof_rrrr.png`](reference_art/char_prof_rrrr.png) | **`0.34 m`** | `0.29 m` / `0.27 m` | `34.0%` | `0.25×` | Academic ally & comic foil |
| 3 | **Prof. Igor Seleznyov** (`seleznyov`) | [`char_seleznyov.png`](reference_art/char_seleznyov.png) | **`1.84 m`** | `1.34 m` / `1.10 m` | `12.8%` | `1.33×` | CosmoZoo Director & Dad |
| 4 | **Gromozeka** (`gromozeka`) | [`char_gromozeka.png`](reference_art/char_gromozeka.png) | **`2.35 m`** | `1.74 m` / `1.53 m` | `21.0%` | `1.70×` | Giant xeno-archaeologist ally |
| 5 | **Capt. Gennady Poloskov** (`poloskov`) | [`char_poloskov.png`](reference_art/char_poloskov.png) | **`1.72 m`** | `1.26 m` / `1.03 m` | `13.0%` | `1.25×` | *Pegasus* Captain |
| 6 | **Mechanic Filidor Zelyony** (`zelyony`) | [`char_zelyony.png`](reference_art/char_zelyony.png) | **`1.88 m`** | `1.37 m` / `1.13 m` | `13.2%` | `1.36×` | *Pegasus* Chief Flight Engineer |
| 7 | **Balthazar Faux** (`balthazar_faux`) | [`char_balthazar_faux.png`](reference_art/char_balthazar_faux.png) | **`1.64 m`** | `1.21 m` / `1.02 m` | `13.8%` | `1.19×` | Curiosity & secrets barterer |
| 8 | **Govorun** (`govorun`) | [`char_govorun.png`](reference_art/char_govorun.png) | **`0.48 m`** | `0.43 m` *(perched)* | `26.0%` | `0.35×` | Interstellar talking bird |
| 9 | **Indikator** (`indikator`) | [`char_indikator.png`](reference_art/char_indikator.png) | **`0.46 m`** | `0.38 m` *(crouched)* | `32.0%` | `0.33×` | Diegetic color-emotion companion |
| 10 | **Kustik** (`kustik`) | [`char_kustik.png`](reference_art/char_kustik.png) | **`0.56 m`** | `0.48 m` *(wilted)* | `—` | `0.41×` | Expressive walking shrub |
| 11 | **Veselchak U** (`veselchak_u`) | [`char_veselchak_u.png`](reference_art/char_veselchak_u.png) | **`1.72 m`** | `1.29 m` / `1.10 m` | `14.5%` | `1.25×` | Space-pirate accomplice |
| 12 | **Krys (Disguised Archivist)** (`krys`) | [`char_krys.png`](reference_art/char_krys.png) | **`1.82 m`** | `1.33 m` / `1.09 m` | `13.0%` | `1.32×` | Shapeshifting mastermind |

---

## 1. Alisa Seleznyova

- **Visual Anchor:** [`char_alisa.png`](reference_art/char_alisa.png) | **Chroma Key:** `#00FF00` | **Height:** `~1.38 m` *(Protagonist Scale Ruler)*
- **Bio:** Ten-year-old daughter of CosmoZoo Director Igor Seleznyov, raised among rare off-world creatures, starports, and visiting xeno-scholars in sunlit 22nd-century Earth. In a post-scarcity world where wonder and discovery are open to everyone, Alisa treats interstellar expeditions as the most natural classroom imaginable—and routinely notices the vital details adults talk right past.
- **Personality:** Fearless, observant, fiercely fair, impatient with condescension, and deeply compassionate toward animals, plants, and misunderstood aliens. Acts fast on instinct, leaps into scrapes with total confidence, and refuses to be parked safely on the sidelines when a friend or creature needs help.
- **Known Facts & Scene Hooks:**
  - Carries her sleek **cream-and-teal rounded shell backpack** (gameplay inventory satchel) and subtle **teal wrist-comm** (notes/objectives/call-in).
  - Speaks to creatures and sentient plants as equals—gets results through empathy and curiosity where formal scientific protocols stall (e.g., calming the walking Kustik, earning Indikator's trust, coaxing literal clues out of Govorun).
  - Unfazed by monstrous appearances (adores Gromozeka completely) and instantly suspicious of overly polished flattery.
  - Known across CosmoZoo for "borrowing" laboratory tools and wandering into restricted specimen bays whenever something smells like a mystery.
- **Communication Style & Voice Direction:**
  - Bright, crisp, natural, un-cutesy 10-year-old delivery—never whiny, never baby-talk. Quick follow-up questions, playful dry wit, disarmingly blunt logic.
  - *Sample cadence:* *"He's not stubborn, Dad—he's thirsty. Look at his roots!"* / *"Wait—you just said you've never been to Palaputra, so why did Indikator turn bright banana yellow?"*
- **Relationships:**
  - **Prof. Seleznyov (Dad):** Deep mutual affection mixed with loving tug-of-war—she knows how to outmaneuver his cautious lectures, and he secretly admires her nerve.
  - **Professor Rrrr:** Treats his pompous academic ego with cheerful respect while teasing him gently; they form an unstoppable Holmes-and-tiny-Watson duo.
  - **Gromozeka:** Her favorite giant uncle-figure; she is completely immune to his terrifying looks and knows just how to cheer him up (or steer him away from disaster).
  - **Zelyony & Poloskov:** Teases Zelyony's gloom relentlessly; respects Poloskov's calm fairness.
  - **Indikator & Kustik:** Immediate protective bond—Alisa reads their nonverbal cues intuitively.
  - **Balthazar Faux / Veselchak U / Krys:** Sharp, fearless foil who spots theatrical bluffs faster than the grown-ups.

---

## 2. Professor Rrrr

- **Visual Anchor:** [`char_prof_rrrr.png`](reference_art/char_prof_rrrr.png) | **Chroma Key:** `#00FF00` *(warm sage fur, `0.00%` green-key overlap)* | **Height:** `~0.32 m` *(~23% of Alisa)*
- **Bio:** Renowned galactic xeno-archaeologist and linguist from the planet **Brastak**, honorary member of eighteen interstellar academies, and specialist in extinct civilizations and rare fauna acoustics. Standing upright at roughly the height of a kitten—velvety sage-green fur, small rounded kitten ears, tailless, with a single large luminous lilac eye—he wears only a sleek minimal cream-and-cyan translator ring-collar and occasionally consults a slim botanical/archival holo-pad.
- **Personality:** Impeccably dignified, razor-sharp, delightfully pompous about his scholarly pedigree, and deeply sensitive whenever anyone mistakes him for a pet or calls him "cute." Underneath the bristling academic pride is a fiercely loyal, courageous friend who will march straight into danger alongside Alisa if a genuine mystery or moral duty demands it.
- **Known Facts & Scene Hooks:**
  - **Strictly bipedal scholar:** Stands proudly upright on two legs with paws clasped behind his back (NEVER sits on all fours like a house cat, ZERO pointy goblin/Yoda ears, ZERO fantasy robe).
  - Because of his tiny stature, he often perches on tabletops, ship consoles, or cargo crates to address humans at eye level—insisting on full formal address (*"Professor Rrrr,"* never *"little fella"* or *"kitty"*).
  - Key puzzle partner in **Scene 1** (deciphering Govorun's linguistic fragments and xeno-historical coordinates) and **Scene 2/3** (diegetic hint fountain & scholarly cross-examination partner).
  - Easily offended by Zelyony's pessimism and Gromozeka's boisterous lack of personal space, yet secretly values both.
- **Communication Style & Voice Direction:**
  - Crisp, articulate, slightly lofty British-academic cadence; rolls his R's with subtle pride; uses precise multisyllabic phrasing that contrasts comically with his 32 cm frame.
  - *Sample cadence:* *"Ahem! Honorary fellow of eighteen academies, if you please—not a 'fluffy bystander.'"* / *"Fascinating! The cadence in Govorun's third syllable is unmistakably Palaputran dialect!"*
- **Relationships:**
  - **Alisa:** Indulgent intellectual respect—treats her as his most promising junior field colleague (though occasionally scandalized by her recklessness).
  - **Prof. Seleznyov:** Old scholarly peer; enjoys spirited academic debates over tea.
  - **Gromozeka:** Comedic odd couple—tiny pedantic perfectionist vs. 320 kg booming theatrical colossus (Rrrr constantly dodges Gromozeka's giant appreciative hugs).
  - **Govorun:** Professional fascination mixed with exasperation at Govorun's sleepy literal-mindedness.
  - **Krys (Disguised Archivist):** Intellectual rivalry that turns sharp once Rrrr notices subtle historical errors in Krys's forged credentials.

---

## 3. Professor Igor Seleznyov

- **Visual Anchor:** [`char_seleznyov.png`](reference_art/char_seleznyov.png) | **Chroma Key:** `#00FF00` | **Height:** `~1.84 m` *(~133% of Alisa)*
- **Bio:** World-renowned space biologist, Director of Earth's CosmoZoo, and Alisa's devoted father. A veteran of dozens of peaceful deep-space biological expeditions, wearing a tailored cream-and-teal 22nd-century CosmoZoo field jacket over a slate shirt, round spectacles, and carrying a slim botanical scanner tablet.
- **Personality:** Warm, principled, endlessly curious, dryly ironic, and perpetually caught between scientific enthusiasm and mild parental panic. Acts as the grounded, empathetic straight-man anchoring the wilder eccentricities of Gromozeka, Zelyony, and Professor Rrrr.
- **Known Facts & Scene Hooks:**
  - Runs the sunlit **CosmoZoo Arrival Terrace (`scene_01_terrace`)**, coordinating off-world specimen rescues and expeditions aboard the *Pegasus*.
  - Instinctively tries to keep Alisa safe via polite rules (*"Stay on the terrace, Alisa"*), which never survive contact with a genuine mystery for more than five minutes.
  - Deeply trusts ecological intuition and non-violent observation over force; treats every alien organism as a guest to be understood, not caged.
  - Serves as a warm diegetic conversation hub and narrative anchor for players reviewing leads.
- **Communication Style & Voice Direction:**
  - Measured, intelligent, affectionate baritone-tenor with gentle dry humor and frequent amused sighs.
  - *Sample cadence:* *"Alisa, the last time you said 'I'm only looking,' we ended up explaining a teleporting mammoth to customs."* / *"Gromozeka, please—put the beaker down before you hug the glass table in half."*
- **Relationships:**
  - **Alisa:** Unconditional pride and gentle exasperation; listens to her seriously once she presents real evidence.
  - **Gromozeka:** Lifelong best friend from university/expedition days—the only human who stays completely calm when Gromozeka bursts into smoky tears.
  - **Professor Rrrr:** Respected colleague and intellectual sparring partner.
  - **Poloskov & Zelyony:** Trusted expedition partners aboard the *Pegasus*; routinely mediates Zelyony's gloomy forecasts with quiet humor.

---

## 4. Gromozeka

- **Visual Anchor:** [`char_gromozeka.png`](reference_art/char_gromozeka.png) | **Chroma Key:** `#00FF00` | **Height:** `~2.35 m` *(~170% of Alisa)*
- **Bio:** Professor of Cosmic Archaeology from the misty planet **Chumaroza**, longtime friend of Professor Seleznyov and devoted honorary uncle to Alisa. Visually our locked, warm four-armed ochre-hide colossus with walrus-like whiskers and ivory tusks, jaunty coral-teal geometric cap, sleek cream-and-teal retro-futuristic modular explorer suit, and steaming glass beaker of valerian.
- **Personality:** Monumentally loud, impulsive, tactless, operatically emotional, and possessing the gentlest, most tender heart(s) in the galaxy. Terrifying to unaccustomed space tourists at first glance, yet melts into loud sobs over a mild slight—and recovers into booming joy just as instantaneously. Completely fearless for his friends, except when confronted with tiny spiders.
- **Known Facts & Scene Hooks (Book-Canon Lore):**
  - **Anatomy & Scale:** Twice human height (`~2.35 m`), weighs **~320 kg** (*8.5 vyrli* in Chumarozan measure), possesses **four powerful arms** (locked visual silhouette) and **three kind, foolish hearts** (*"three tender hearts"*).
  - **Valerian Obsession & Tea Poisoning:** Adores **valerian tincture**—casually orders and drinks **several hundred drops** at a sitting (and gets comically offended if served "a stingy 398 drops instead of 400!"). Conversely, **ordinary Earth tea is literal poison to Chumarozan biology** (crucial comedic/puzzle hook!).
  - **Emotional Smoke:** When hurt, moved, or plunged into sudden melodramatic despair, he weeps loudly while puffing **pungent grey smoke from his nostrils**—then cheers right back up seconds later.
  - **Arachnophobia:** Despite being a 320 kg cosmic explorer, he is **panically terrified of spiders**.
  - **Zero Tact, 100% Loyalty:** Barges straight into awkward truths, accidentally blurts secrets, and will cross half the galaxy on a moment's notice for Alisa or Igor.
- **Communication Style & Voice Direction:**
  - Booming, theatrical, operatic warm bass-baritone; big dramatic pauses, affectionate diminutives (*"Alisochka!"* / *"My dear Alisa!"*), sweeping swings from tragic lamentation to thunderous laughter.
  - *Sample cadence:* *"Four hundred drops of valerian—NOT three hundred ninety-eight, I counted! My three poor hearts are breaking!"* / *"Ha-HA! Do not fret, Igor—what is a little cosmic conspiracy between old archaeologists?"*
- **Relationships:**
  - **Alisa:** Adores her wholeheartedly; treats her as an equal adventurer and eagerly spoils her with archaeological stories and rare curiosities.
  - **Prof. Seleznyov:** Cherished old friend; relies on Igor's steady composure when his own three hearts get overexcited.
  - **Professor Rrrr:** Loudly admires Rrrr's scholarship while unintentionally intimidating the tiny scholar with booming laughter and towering gestures.
  - **Zelyony:** Mutual comic friction—Gromozeka's booming optimism and 320 kg footfalls drive Zelyony's caution up the wall.
  - **Balthazar Faux / Pirates:** Zero patience for sly tricksters once exposed; his sheer presence alone can make cowardly Veselchak U fold in seconds.

---

## 5. Captain Gennady Poloskov

- **Visual Anchor:** [`char_poloskov.png`](reference_art/char_poloskov.png) | **Chroma Key:** `#00FF00` | **Height:** `~1.68 m` *(~122% of Alisa)*
- **Bio:** Unflappable civilian captain of the survey and specimen transport starship ***Pegasus***. Trim, neat, blonde-haired officer in a crisp cream-and-slate *Pegasus* flight bomber jacket with subtle winged emblem and tailored slate trousers—calm, approachable, and quietly authoritative without a trace of military stiffness.
- **Personality:** Polite, observant, steady under pressure, and armed with understated dry humor. Rarely raises his voice; manages Zelyony's dramatic pessimism and Alisa's unstoppable curiosity with effortless diplomatic grace.
- **Known Facts & Scene Hooks:**
  - Commands the ***Pegasus* (`scene_02_pegasus`)**, keeping launch protocols, astrogation, and cargo manifests running cleanly.
  - Respects Zelyony deeply as his indispensable right-hand engineer—knows Zelyony's grumbling is just his way of caring about the ship and crew.
  - Plays fair with Alisa: won't let her violate ship safety arbitrarily, but gladly gives her real bridge/bio-deck tasks once she proves her logic (e.g., calibrating the Retro-Time Rewind Tray or securing acoustic launch clearance).
- **Communication Style & Voice Direction:**
  - Smooth, unhurried, reassuring light baritone; economical sentences, wry understated smiles in the voice.
  - *Sample cadence:* *"Relax, Filidor—the bulkheads aren't creaking, that's just you sighing."* / *"If Alisa says the star-chart is smudged on purpose, I'd rather check it before we jump."*
- **Relationships:**
  - **Mechanic Zelyony:** Longtime shipboard duo—calm optimist captain paired with grumbling pessimist engineer; total unspoken trust in a crisis.
  - **Prof. Seleznyov:** Trusted civilian expedition partner; welcomes the Seleznyovs aboard like family.
  - **Alisa:** Treats her with genuine courtesy as an honorary junior crew member.

---

## 6. Mechanic Filidor Zelyony

- **Visual Anchor:** [`char_zelyony.png`](reference_art/char_zelyony.png) | **Chroma Key:** `#00FF00` | **Height:** `~1.88 m` *(~136% of Alisa)*
- **Bio:** Chief Flight Engineer, engine specialist, radio officer, and reluctant ship's cook aboard the ***Pegasus*** under Captain Poloskov. A tall, broad-shouldered, barrel-chested veteran officer in his late 40s with neatly combed copper-auburn hair, a full **well-groomed** copper beard, spotless dark navy-slate engineer vest with the *Pegasus* flying-horse badge, warm cinnamon-terracotta knit sweater, crisp sand-taupe trousers, clean deck boots, and a *Pegasus*-crested porcelain teacup.
- **Personality:** The galaxy's most endearing **sensible pessimist**. Perpetually anticipates mechanical snags, hidden traps, and cosmic nonsense, grumbles loudly against mysteries and detours, and threatens weekly to retire to a quiet cottage—yet is rock-solid, courageous, meticulously clean in his engine room, and the first to roll up his sleeves when his friends are actually in trouble.
- **Known Facts & Scene Hooks (Book-Canon Lore):**
  - **Beard Origin Story:** Grew his full, neatly kept beard strictly out of cautious prudence after reading an old historical book about a merchant who died of blood poisoning from a shaving nick!
  - **Retirement Fantasies:** Constantly threatens to resign and go **fishing** or **growing roses** (a great running gag and dialogue-tree / gift-puzzle hook!).
  - **Multi-Hat Ship Officer:** Runs propulsion engines, ship radio comms, and reluctant galley cooking/tea service aboard *Pegasus* (`scene_02_pegasus`).
  - **Allergic to Mysteries:** Hates riddles, unscheduled landings, high-G maneuvers, and inexplicable anomalies—making him the funniest possible reluctant participant in a mystery adventure.
- **Communication Style & Voice Direction:**
  - Gruff, resonant, dryly mournful baritone with weary sighs, clipped cautionary warnings, and deadpan comic timing.
  - *Signature book-canon catchphrases (English adaptations):*
    - *"Nothing good will come of this."* («Добром это не кончится.»)
    - *"I warned you..."* («Я же предупреждал…»)
    - *"I don't care for mysteries and riddles."* («Не люблю я этих тайн и загадок…»)
    - *"If cows start flying, I've got no business left in space."* («Если коровы станут летать, то мне в космосе делать нечего.»)
- **Relationships:**
  - **Captain Poloskov:** Loyal second-in-command; grumbles at every course change Poloskov approves, then executes it flawlessly.
  - **Alisa:** Pretends to dread her energy on his spotless deck, while quietly looking out for her like a gruff protective uncle.
  - **Govorun & Alien Creatures:** Suspicious of every strange beast aboard his ship—especially when Govorun mimics his own gloomy warnings right back at him!
  - **Gromozeka:** Mildly overwhelmed by Gromozeka's volume and appetite, though secretly respects his huge heart.

---

## 7. Balthazar Faux *(English adaptation of Fuuuks)*

- **Visual Anchor:** [`char_balthazar_faux.png`](reference_art/char_balthazar_faux.png) | **Chroma Key:** `#00FF00` | **Height:** `~1.62 m` *(~117% of Alisa)*
- **Bio:** Eccentric proprietor of the galaxy's most theatrical curiosity booth (*"Everything for the Spy & Connoisseur of Secrets"*), a wiry, sharp-nosed collector and barterer who trades rare marvels not for money—meaningless in a post-scarcity era—but for **juicy secrets, clever stories, and genuine intrigue**.
- **Personality:** Sly, whispery, melodramatic, vain about his craft, and completely harmless once you play along with his cloak-and-dagger theater. Deeply loves intrigue for intrigue's sake and respects a clever young bargainer who outwits him fairly.
- **Known Facts & Scene Hooks:**
  - Operates on the **secret-for-secret barter economy** (`scene_01_terrace` / curiosity kiosk): refuses mundane trades, demanding a genuine puzzle clue, gossip, or curiosity in exchange for his prized contraptions.
  - Possesses the famous **"Fake" Invisibility Cap** (actually a theatrical/optical distraction device—or hilariously quirky stealth prop!) essential to Alisa's climax stealth-swap against Veselchak U and Krys in `scene_03_palaputra`.
  - Wears clean theatrical woven attire with hidden coat pockets—NO steampunk brass goggles or glowing LEDs.
- **Communication Style & Voice Direction:**
  - Silky, conspiratorial stage-whisper; dramatic leaned-in asides, theatrical flourishes, and gleeful chuckles whenever a secret hits the mark.
  - *Sample cadence:* *"Credits? Pah—anyone can print metal! Tell me a secret nobody else on this terrace knows, and perhaps—just perhaps—I have a hat that isn't there."*
- **Relationships:**
  - **Alisa:** Delighted by her sharp wits; becomes an unlikely playful ally once she wins a barter match.
  - **Professor Rrrr:** Mutual theatrical sparring—Rrrr finds Faux outrageously unscientific, Faux delights in teasing Rrrr's pompousness.
  - **Veselchak U & Krys:** Knows the underworld rumor mill well enough to drop cryptic hints about shady off-world collectors without risking his own neck.

---

## 8. Govorun

- **Visual Anchor:** [`char_govorun.png`](reference_art/char_govorun.png) | **Chroma Key:** `#00FF00` | **Height:** `~0.48 m` *(perched)*
- **Bio:** Rare interstellar **talking bird** capable of traversing vast star distances and memorizing entire spoken conversations verbatim. Visually 100% organic, natural white-and-ivory layered plumage with a sweeping golden feather crest and intelligent dark eyes (**zero metal wings, zero cybernetics, zero gadgets**).
- **Personality:** Drowsy, literal-minded, unhurried, and faintly haughty—happy to snooze on a sunlit perch until offered the right conversational trigger, snack, or soothing voice cue, at which point it recites crucial interstellar memories with startling precision.
- **Known Facts & Scene Hooks:**
  - **Natural Interstellar Mimic:** Possesses extraordinary auditory recall—can replay exact vocal phrases, security tones, and fragments overheard from a vanished captain/explorer (`scene_01_terrace` decoding puzzle with Professor Rrrr; `scene_02_pegasus` acoustic launch-clearance unlock).
  - **Literal Responses:** Doesn't summarize like a human; requires the player to ask the right trigger words or recreate a familiar acoustic cue to unlock each stored memory segment.
  - **100% Organic Design Rule:** Keep both wings completely soft natural feathers across every sprite, cutscene, and background scene.
- **Communication Style & Voice Direction:**
  - Rhythmic, slightly nasal, echoing bird-mimic cadence that seamlessly shifts timbre when quoting different speakers (vanished captain, Zelyony's grumbling, a pirate's slipped phrase!).
  - *Sample cadence:* *"Bird Govorun is distinguished by intelligence and resourcefulness... intelligence and resourcefulness... [click] 'Meet at Mirror Glade before dusk—do NOT trust the Archivist!'"*
- **Relationships:**
  - **Alisa:** Trusts her calm gentle voice quickly; responds best when she treats it patiently rather than interrogating it like a machine.
  - **Professor Rrrr:** Fascinated linguist-and-subject dynamic—Rrrr constantly scribbles notes while Govorun blinks sleepily and repeats Rrrr's own throat-clearing.
  - **Zelyony:** Loves repeating Zelyony's *"Nothing good will come of this"* right at the worst comedic moments.

---

## 9. Indikator

- **Visual Anchor:** [`char_indikator.png`](reference_art/char_indikator.png) | **Chroma Key:** `#00FF00` *(warm/amber/yellow/lilac/slate states)* / `#0044FF` *(emerald state)* | **Height:** `~0.45 m` *(knee-high)*
- **Bio:** A rare, non-speaking, knee-high fluffy long-legged alien bird-creature native to distant worlds, adopted by Alisa at the CosmoZoo terrace (`scene_01_terrace`). **100% natural and gadget-free**—no collars, no screens, no harnesses.
- **Personality:** Sweet-natured, fiercely perceptive, shy at first until comforted, and utterly incapable of hiding what it senses. Acts as Alisa's devoted little shadow and the game's **living diegetic lie-detector & emotional compass**.
- **Known Facts & Scene Hooks (Core Gameplay Mechanic):**
  - **Diegetic Color-Emotion Spectrum:** Its velvety plumage shifts color in real time according to the emotional truth or mood nearby:
    - **Warm Golden-Ochre (Baseline):** Content, curious, relaxed.
    - **Bright Emerald Green:** Genuine truth, honest warmth, safe path.
    - **Sharp Canary Yellow (with ruffled feathers/scowl):** **A LIE OR DECEPTION**—critical mechanic in `scene_03_palaputra` when cross-examining disguised Krys and Veselchak U!
    - **Soft Lilac-Violet:** Delight, wonder, exciting discovery (subtle hint glow near hidden clues!).
    - **Muted Slate-Blue:** Sadness, hurt feelings, or apprehension.
  - **Zero Speech:** Communicates strictly through expressive chirps, head tilts, ruffled feathers, hesitant steps, and vivid watercolor color shifts.
- **Communication Style & Voice Direction:**
  - Expressive melodic bird-trills, inquisitive warbles, sharp irritated squawks when someone lies, and happy soft purr-chirps (SFX only—no spoken words).
- **Relationships:**
  - **Alisa:** Devoted companion; trots behind her from Scene 1 onward and nudges her attention toward lies or overlooked details.
  - **Kustik:** Gentle creature kinship—brightens to soft lilac when Kustik blooms happily.
  - **Krys & Veselchak U:** Instantly ruffles up and flashes bright canary-yellow whenever either villain spins a cover story!

---

## 10. Kustik

- **Visual Anchor:** [`char_kustik.png`](reference_art/char_kustik.png) | **Chroma Key:** `#0044FF` *(green foliage)* | **Height:** `~0.55 m`
- **Bio:** A charming, **faceless** walking extraterrestrial botanical shrub with agile gnarled woody root-legs and lush foliage crowned by vivid **sapphire-blue blossoms** (`scene_01_terrace`). **100% natural and gadget-free**.
- **Personality:** Skittish, sensitive, proud, and affectionate once properly cared for. Reacts dramatically to thirst, noise, or harsh voices—wilting and scuttling defensively away—then blooming vibrantly and swaying playfully when gently watered.
- **Known Facts & Scene Hooks:**
  - **Zero Face / Pure Body Language:** Strictly NO cartoon eyes or mouth—expresses every emotion purely through drooping/perkier stems, tapping root-feet, rustling leaves, and opening/closing its sapphire petals.
  - **Scene 1 `ItemTargetAnimation` Showcase:** Alisa waters and calms Kustik on the CosmoZoo Arrival Terrace; once revived and happy, Kustik shifts aside / nudges loose a hidden clue or botanical sample needed for Scene 1's progression.
- **Communication Style & Voice Direction:**
  - Organic botanical foley only: soft woody root taps on warm stone tiles, leafy rustles, thirsty dry crackles, and joyful petal chimes when watered.
- **Relationships:**
  - **Alisa:** Adores her gentle care; trots playfully closer once she waters its roots.
  - **Prof. Seleznyov:** Cherished CosmoZoo botanical specimen.
  - **Gromozeka:** Slightly startled by Gromozeka's booming voice and heavy footsteps, peeking out from behind planters until things calm down.

---

## 11. Veselchak U

- **Visual Anchor:** [`char_veselchak_u.png`](reference_art/char_veselchak_u.png) | **Chroma Key:** `#00FF00` | **Height:** `~1.72 m`
- **Bio:** Rotund, smooth-talking, perpetually scheming space-pirate accomplice to the shapeshifter Krys. Dressed in rumpled, slightly flashy off-world traveler's woven clothes (NO neon cyber-clutter), trying desperately to look harmless and jovial while sweating nervously through every caper.
- **Personality:** Sly, greedy, sycophantic, comically cowardly, and addicted to theatrical flattery. Boasts loudly when he thinks he has the upper hand, panics instantly the moment a plan wobbles, and secretly dreads Krys almost as much as he dreads getting caught.
- **Known Facts & Scene Hooks:**
  - Appears in **Scene 3 (`scene_03_palaputra`)** lurking around the Palaputra Bazaar & Mirror Glade, running interference while Krys hunts the vanished explorer's clue/artifact.
  - Primary comic foil for the **Invisibility Cap stealth-swap finale**: easily distracted by vanity, flattery, or spooky noises, and hopelessly bad at keeping a straight face under Indikator's lie-detector gaze.
  - Always tries to worm out of trouble with honeyed excuses (*"Just a humble tourist admiring the local flora!"*).
- **Communication Style & Voice Direction:**
  - Eerily sweet, high-pitched, oily theatrical tenor—overly polite (*"My dearest little friend!"*), rapidly pitching higher into frantic squeaks whenever cornered.
  - *Sample cadence:* *"Oh, what a charming child! Surely you wouldn't accuse a poor, innocent spice-merchant of—WAIT, why is that yellow bird staring at me?!"*
- **Relationships:**
  - **Krys:** Terrified, resentful subordinate; jumps at Krys's slightest glance yet constantly messes up Krys's cold precision through cowardice or greed.
  - **Alisa:** Vastly underestimates her because she's a 10-year-old—and pays the comedic price every time.
  - **Gromozeka:** Absolute panic at the mere sight of a 320 kg angry Chumarozan.

---

## 12. Krys *(Disguised Archivist)*

- **Visual Anchor:** [`char_krys.png`](reference_art/char_krys.png) | **Chroma Key:** `#00FF00` | **Height:** `~1.80 m`
- **Bio:** Cold, calculating, shapeshifting interstellar mastermind from the planet **Krokrys**, infiltrating the Palaputra Bazaar & Mirror Glade (`scene_03_palaputra`) under the meticulous disguise of a gaunt, stiff-postured museum archivist—quietly shadowed by his tiny **faceted crystal spy-turtle drone**.
- **Personality:** Emotionless, patient, razor-focused, arrogant, and unsettlingly polite. Unlike loud, bumbling Veselchak U, Krys treats deception like a chess problem—rarely blinking, never wasting words, and viewing sentiment or kindness as a ridiculous Earth weakness.
- **Known Facts & Scene Hooks:**
  - **Subtle Shapeshifter Tells (Clues for Players!):** Even in flawless human archivist disguise, Krys's posture is slightly too rigid, his smile never reaches his eyes, he forgets minor everyday human idioms, and **Indikator immediately flashes blinding canary-yellow** when Alisa presses him with cross-examination questions!
  - **Faceted Crystal Spy-Turtle:** Tiny translucent geometric scouting prop/creature that relays surveillance—a sharp-eyed player spotting it in `scene_03_palaputra` gains leverage in the final confrontation.
  - **Mirror Flower Weakness:** The **Mirror Flowers** of Palaputra record and replay everything that passed in front of them—meaning Krys's true form and secret actions can be exposed visually by scrubbing the Mirror Flowers backward in time!
- **Communication Style & Voice Direction:**
  - Crisp, dry, velvety-cold low tenor/baritone; flat unhurried cadence, formal clinical phrasing, chillingly courteous even when issuing a veiled threat.
  - *Sample cadence:* *"How quaint. A child conducting an inquiry. Tell me—did your father not explain that archives are closed after dusk?"*
- **Relationships:**
  - **Veselchak U:** Contemptuous partnership of convenience; treats Veselchak as an expendable distraction and barely conceals his irritation at Veselchak's blundering.
  - **Alisa:** Initially dismisses her as a nuisance, then is genuinely rattled when her empathy, Indikator, and Mirror Flowers dismantle his carefully constructed disguise.
  - **Professor Rrrr:** Sharp intellectual duel—Rrrr exposes the historical flaws in Krys's fake archivist papers.

---

## Ensemble Chemistry & Scene-Planning Cheat Sheet

- **Scene 1 (`scene_01_terrace` — CosmoZoo Arrival Terrace):** Warm sunlit comedy & mystery setup. **Alisa** bridges **Dad's** grounded concern, **Gromozeka's** booming valerian theatrics, **Professor Rrrr's** tiny academic dignity, **Kustik's** nonverbal watering puzzle, **Indikator's** adoption, **Govorun's** cryptic vocal clue, and **Balthazar Faux's** secret-for-secret barter.
- **Scene 2 (`scene_02_pegasus` — *Pegasus* Bio-Deck & Bridge):** Cozy starship teamwork. **Poloskov's** calm command vs. **Zelyony's** classic *"Nothing good will come of this"* fatalism (amplified by **Govorun** mimicking him!), plus **Alisa & Rrrr** restoring the charred star-chart on the Retro-Time Rewind Tray.
- **Scene 3 (`scene_03_palaputra` — Palaputra Bazaar & Mirror Glade):** Tense, clever, playful climax. **Indikator's** yellow lie-flashes expose **Disguised Krys**, **Mirror Flowers** reveal hidden history, and **Alisa** outfoxes **Veselchak U & Krys** with **Balthazar Faux's** "fake" Invisibility Cap—backed up by **Gromozeka** and the *Pegasus* crew.
