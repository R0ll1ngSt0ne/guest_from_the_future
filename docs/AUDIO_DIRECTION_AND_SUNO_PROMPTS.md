# Audio Direction & Suno.ai Prompt Bible — *Guest from the Future* (2084)

> **Source Study:** Full DSP & listening analysis of all **26 original MP3 cues** from Alexander Zatsepin's 1981 animated feature score ***Тайна третьей планеты* (*The Mystery of the Third Planet*)** (`research_materials/Soundtrack/`).
> **Adaptation Mandate:** Translate the iconic emotional DNA of 1981 Soviet retro-futurist cinema into a **grounded, modern, realistic, tactile cinematic adventure score** matching our **Style A** hand-painted 1970s European dip-pen & sunlit translucent watercolor visuals — **zero slapstick cartoon sound effects, zero cheap synth boings, zero dated MIDI tinny brass**.

---

## 1. Sonic Adaptation Philosophy (1981 Cartoon → Modern-Realistic Adventure)

### What We Preserve (Timeless Zatsepin DNA)
- **Bittersweet European/Russian lyricism:** Singing strings, warm French horn, solo oboe/flute/muted flugelhorn melodies that feel optimistic yet quietly wistful — childhood wonder carrying real emotional stakes.
- **Crystalline cosmic shimmer:** Subtle vibraphone, celesta, glass harp, and soft analog poly-synth harmonics evoking sunlit 2084 orbital optimism rather than cold cyberpunk dystopia.
- **Tactile chamber grooves:** Clean hollow-body/nylon guitar, warm Rhodes electric piano, brushed acoustic drums, upright/muted electric bass, and noir-spy harmonic tension during mystery and investigation beats.

### What We Modernize & Remove (Leaving Cartoon Tropes Behind)
- **Drop cartoon SFX & slapstick timbres:** Remove rubber-band synth squelches, laser-zap glissandos, comical tuba/bassoon stomps, slide-whistle chases, and abrasive tin-can percussion (game SFX live cleanly in Godot `AudioDirector`).
- **Replace brittle 1981 midrange mix (`~90%` mid, `~2%` bass) with realistic acoustic depth:** Add live warm low-end (`cello`, `double bass`, `soft felt piano`, `warm Prophet/Juno sub-layer`) and natural concert-room air — **Joe Hisaishi + Alexandre Desplat + Thomas Newman + restrained Vangelis warmth**.
- **Seamless interactive loopability:** Point-and-click scenes need breathing room for dialogue VO (`eleven_v4`) — steady, unhurried harmonic beds with gentle phrasing and clean loop points rather than 45-second Mickey-Mousing picture-cut hits.

---

## 2. Complete Track-by-Track Analysis (All 26 Original 1981 Cues)

Measured directly via STFT onset autocorrelation (`BPM`), Krumhansl–Schmuckler chromagram (`Key`), spectral brightness (`Centroid Hz`), dynamic range (`dB`), 3-act energy arc, and direct listening across flagship cues:

| # | Original Title (RU) | English Title / Scene Situation | Dur | BPM | Est. Key | Sonic / Dramatic Profile | Modern-Realistic Adaptation |
| :---: | :--- | :--- | :---: | :---: | :--- | :--- | :--- |
| **01** | Главная тема (титры) | Main Theme (Opening Titles) | 2:29 | 172 (86) | C maj | Iconic brass/trumpet nostalgic motif → sweeping strings → 2nd-half cartoon synth laser showcase (`dyn 11.8 dB`). | Keep the warm horn/string soaring theme & celesta intro; drop the 2nd-half laser-arpeggio SFX; score as a lush acoustic-hybrid overture. |
| **02** | Перелёт и посадка на Луну | Flight & Moon Landing | 0:51 | 68 | Ab maj | Shimmering celesta/vibes + space sweeps blooming into heroic warm string/horn fanfare. | Preserve the crystalline vibraphone/celesta pulse + warm French horn swell; replace synth slide with real bowed glass/harmonics. |
| **03** | Сквозь астероиды к планете Капитанов | Through the Asteroids to Planet of Captains | 1:09 | 123 | B min | Tense driving minor-key momentum with urgent rhythmic pulse (`cent 1233 Hz`, warm-dark). | Evolve into taut modern chamber-strings ostinato (`spiccato celli/violas`) + understated analog pulse (think *Arrival* / *Interstellar* restraint). |
| **04** | Доктор Верховцев | Doctor Verkhovtsev | 1:11 | 61.5 | C# maj/min | Opens as haunting clean-guitar/Rhodes detective noir, then cuts into comic heavy footsteps & mocking tuba/bassoon (`dyn 13.5 dB`). | **Keep the noir electric-guitar/Rhodes mystery opening**; replace comic tuba with sleek muted upright bass, bass clarinet, and dry brushed snare. |
| **05** | Планета Блук | Planet Bluk | 0:44 | 92 | Bb min | Playful Soviet jazz-funk groove (wah guitar, synth boings, cheeky sax/violin) ending in frantic gypsy-violin & zap. | Keep the worldly cosmopolitan acoustic-jazz curiosity (nylon guitar, clarinet, marimba, warm upright bass); drop synth boings & cartoon rush. |
| **06** | Странные новости и авария | Strange News & Accident | 0:33 | 172 (86) | A min | Sharp dynamic spike (`16.3 dB`), sudden shock transition from intrigue to mishap. | Short adaptive stinger / tension transition cue: low cello swell, piano cluster, muted percussion pulse (no cartoon crash). |
| **07** | Зелёный | Mechanic Zelyony | 0:16 | 143 (72) | F min | Very short dry dark-midrange character vignette (`cent 1044 Hz`, huge silence/dynamic dip). | Expand into a wry, affectionate acoustic character leitmotif: dry bassoon/cello pizzicato + warm weary Rhodes chords (grumpy realist heart of gold). |
| **08** | В поисках доктора Верховцева | Searching for Dr. Verkhovtsev | 0:42 | 172 (86) | Eb maj | Brisk investigative pacing (`pulse 0.65`), bright inquisitive motif. | Modernize into a focused point-and-click detective loop (~96 BPM): plucked acoustic bass, marimba, muted piano, soft brushed hi-hat. |
| **09** | Межпланетная ярмарка животных | Interplanetary Animal Market | 4:16 | 129 | Ab maj | Longest upbeat showcase (`4:16`), sparkling bright (`2491 Hz`), bustling exotic carnival/bazaar energy, steady loopable arc (`1.00→1.07→0.93`). | Turn into a vibrant, sunlit European-cosmopolitan market suite: acoustic guitar, accordion/flute touches, hand percussion, marimba, light strings — colorful without carnival kitsch. |
| **10** | Нападение роботов | Robot Attack | 0:48 | 129 | C# maj/chrom | Chaotic mechanical alarm (`2648 Hz`, `20%` high energy), harsh metallic percussion & frantic cartoon sirens. | Ground into realistic mechanical danger: tight industrial-acoustic percussion, pulsing analog bass synth, sharp bowed metallic cello scrapes (zero cartoon sirens). |
| **11** | Сообщение Говоруна | Chatterbox's Message | 1:52 | 72 | C min | Steady contemplative mystery (`pulse 0.56`, warm midrange), unfolding clue-revelation mood. | Ideal clue-discovery / journal-reading cue: felt piano, warm Rhodes, soft cello harmonics, delicate ticking pulse. |
| **12** | Сигнал SOS на пути к системе Медузы | SOS Signal en Route to Medusa System | 1:27 | 70 | Ab maj/min | Slow, suspended deep-space distress atmosphere (`bass 1.7%`), haunting distance & urgency. | Deep-space radio-distress ambient cue: bowed strings, distant muted brass swell, subtle radio-harmonic shimmer, deep warm sub-drone. |
| **14** | Миражи второй планеты | Mirages of the Second Planet | 2:04 | 63 | Bb maj | Slow hypnotic shimmer (`high 11.4%`, `pulse 0.63`), surreal dreamlike desert/illusion float. | Ethereal, realistic sci-fi surrealism: harp, glass marimba, warm tape-saturated pads, airy alto flute, slow unhurried pulse. |
| **15** | Третья планета | The Third Planet | 2:22 | 68 | C min | Expansive, ominous yet poetic alien-world exploration (`2:22`, even arc `1.06→0.95→0.99`). | Flagship uncharted-planet exploration bed: wide atmospheric strings, low woodwinds, subtle modular analog texture, sparse resonant piano notes. |
| **16** | Птица Крок | The Bird Krok | 1:05 | 144 (72) | C min | Piercing high-frequency aerial swoops (`2510 Hz`, `high 28%`), breathless predatory danger. | Cinematic airborne predator chase: rapid tremolo strings, taut frame drums, urgent brass swells, soaring woodwind runs — visceral, not cartoony. |
| **17** | Рассказ Алисы | Alisa's Story | 0:50 | 117.5 | C# min | Dreamy synth-bubble intro melting into warm, bittersweet 1970s Soviet lounge-rock groove (clean electric guitar, Rhodes, brushed kit, wistful lead). | **Pure gold for quiet dialogue & character moments!** Acoustic/clean electric guitar, Rhodes, soft brushed drums, warm solo flute/cello — intimate, earnest, never saccharine. |
| **18** | Вслед за Говоруном | Following Chatterbox | 0:38 | 112 | F# min | Crisp rhythmic pursuit (`key_conf 0.83`, balanced bass `11.9%`), purposeful stealthy curiosity. | Modern investigative/tracking underscore: stealthy pizzicato strings, warm electric bass groove, light rimshot/shaker propulsion. |
| **19** | Цветок-зеркало | The Mirror Flower | 1:06 | 72 | C min | Haunting celesta & wistful horn/flute opening abruptly twisting into eerie theremin wails, tolling bells & distorted fuzz-guitar dread. | **Signature mystery/revelation dual-layer track:** Layer A (celesta, solo horn, translucent strings) for wonder; Layer B (low bowed contrabass, dark brass & subtle analog grit) when the pirate truth surfaces! |
| **20** | Перелёт на зеркальную поляну | Flight to the Mirror Glade | 0:36 | 172 (86) | Bb min | Driving urgent transit (`pulse 0.72`), breathless forward propulsion toward discovery. | Short cinematic travel/transition cue: driving acoustic-hybrid arpeggio, surging strings, crisp modern orchestral percussion. |
| **21** | В пиратской ловушке | In the Pirate Trap | 2:17 | 61.5 | Eb maj/min | Long brooding suspense (`2:17`, building late arc `0.95→0.92→1.14`), claustrophobic waiting & tension. | Stealth / trapped-puzzle bed: minimalist low strings, muted ticking percussion, sparse dark Rhodes chords, slowly tightening harmonic tension. |
| **22** | Прибытие помощи и схватка | Rescue & Showdown | 1:16 | 123 | B min | High-energy heroic rock-orchestral confrontation (`bass 12.3%`) with goofy surf/wah interludes & comic brass fanfare. | Strip the surf-comedy licks; elevate into sleek modern cinematic showdown: taut live strings, bold French horns, driving live drums + analog bass pulse. |
| **23** | Капитан Буран | Captain Buran | 1:48 | 68 | C# maj | Broad noble heroic poise (`1:48`), spacious stately phrasing (`pulse 0.24`). | Dignified modern space-explorer theme: warm low brass, noble solo cello & French horn, sweeping acoustic strings — quiet gravitas, not bombast. |
| **24** | Снова вместе | Together Again | 0:57 | 144 (72) | C min→maj | Emotional relief & reunion (`key_conf 0.81`), heartfelt melodic resolution. | Warm acoustic-orchestral reunion cue: solo violin/cello duet rising into warm full strings, gentle acoustic guitar arpeggios, felt piano. |
| **25** | Бегство и участь Весельчака У | Escape & Fate of Jolly Man U | 0:46 | 117.5 | C# min | Frantic comic chase (`pulse 0.78`, sharp fadeout arc `1.54→1.08→0.37`, `dyn 18.4 dB`). | Sleek caper/pursuit tension cue: nimble upright bass & percussion, sharp staccato woodwinds & strings, crisp cadence (clever caper rather than slapstick). |
| **26** | Домой (финал) | Homeward Bound (Finale) | 1:29 | 74 | C min→maj | Gorgeous pulsing sonar chimes + warm acoustic guitar/Rhodes blooming into a sweeping, deeply moving string & oboe finale. | **Core emotional blueprint for our game's ending & homecoming!** Live strings, oboe, nylon guitar, Rhodes, crystalline chimes — triumphant yet gently bittersweet. |
| **27** | Главная тема (аранжировка А. Ерохина) | Main Theme (Andrey Erokhin Modern Arr.) | 3:59 | 76 | F maj | Modernized electronic/ambient-downtempo reimagining (`bass 66%`), proves how well the melody translates to contemporary groove (though club-heavy). | Use as proof-of-concept for modern warmth & fuller low-end, while keeping **our** game mix more organic/acoustic-orchestral (less club sub-bass) to fit hand-painted watercolor art. |

---

## 3. Ready-to-Use Suno.ai Prompts (Modern-Realistic Game Soundtrack Suite)

> **Suno Settings:** Toggle **Instrumental ON** on all prompts below. Target **Suno v4 / v4.5**. Use the **Exclude Styles** field strictly to keep cartoon slapstick and modern EDM/cyberpunk cliché out of the mix.

### 1. Scene 01 — CosmoZoo Arrival Terrace (Flagship Daytime Exploration — *Recommended First Generation!*)
- **Inspired by:** Tracks `01` (Main Theme), `02` (Moon Flight), `17` (Alisa's Story), `26` (Homeward Bound)
- **Godot `AudioDirector` Theme:** `terrace` (`scene_01_terrace`)
- **Target:** ~92 BPM | C Major / A Minor warm sunlit lift | Seamless gentle loop feel, dialogue-friendly midrange
- **Suno Style Prompt:**
  > `Modern cinematic acoustic-hybrid video game exploration score, warm sunlit retro-futuristic 2084 optimism, inspired by European storybook cinema and lyrical orchestral jazz-chamber music. Delicate celesta and vibraphone shimmer, warm nylon-string acoustic guitar arpeggios, soft Fender Rhodes electric piano, gentle brushed acoustic snare, warm upright bass, lyrical solo oboe and French horn melody backed by lush intimate chamber strings, subtle vintage analog poly-synth air pad. Calm, curious, sunlit, bittersweet wonder, spacious natural concert-room acoustics, seamless steady looping groove at 92 BPM, instrumental.`
- **Exclude Styles:**
  > `vocals, lyrics, singing, cartoon sound effects, laser zaps, comedic tuba, slapstick, heavy EDM, dubstep, harsh cyberpunk bass, distortion, metal, dramatic trailer horns`

### 2. Main Title Overture — *Moscow 2084*
- **Inspired by:** Tracks `01` (Main Theme) & `27` (Modern Arrangement)
- **Godot Theme:** `main_title`
- **Target:** ~88 BPM | C Major → F Major soaring arc
- **Suno Style Prompt:**
  > `Cinematic modern orchestral-hybrid main title theme for a hand-painted sci-fi adventure game, nostalgic European 1970s retro-futuristic spirit updated with lush realistic studio acoustics. Opens with crystalline vibraphone chimes and solo muted flugelhorn over warm Rhodes chords, expanding into sweeping live strings, noble French horns, warm acoustic bass, light rhythmic brushed percussion, and subtle sparkling vintage Juno synth harmonics. Uplifting, adventurous, heartfelt, emotionally timeless, film score production, 88 BPM, instrumental.`
- **Exclude Styles:**
  > `vocals, lyrics, cartoon effects, laser sounds, chiptune, synthwave cliché, club beat, aggressive percussion, epic brass braams`

### 3. Orbital Transit & Spaceport Departure
- **Inspired by:** Tracks `02` (Moon Landing), `12` (SOS en Route), `20` (Flight to Mirror Glade)
- **Godot Theme:** `space_transit`
- **Target:** ~74 BPM | Ab Major spacious float
- **Suno Style Prompt:**
  > `Atmospheric modern sci-fi film score for sunlit orbital space travel, realistic warm acoustic-electronic hybrid. Crystalline celesta and glass-marimba pulsing arpeggios, deep warm cello and sub-bass swell, soaring legato string orchestra, distant noble French horn motif, airy solo flute, warm analog tape-pad textures. Sense of weightless awe, human optimism, wide panoramic stereo space, serene yet adventurous, 74 BPM, instrumental.`
- **Exclude Styles:**
  > `vocals, lyrics, sci-fi laser effects, theremin clichés, dark horror drone, techno, heavy drums`

### 4. Interplanetary CosmoZoo & Alien Bazaar (Bustling Exploration)
- **Inspired by:** Tracks `09` (Animal Market) & `05` (Planet Bluk)
- **Godot Theme:** `zoo_bazaar`
- **Target:** ~112 BPM | Ab Major / F Minor sunlit lively chamber groove
- **Suno Style Prompt:**
  > `Playful, sophisticated modern acoustic chamber-jazz exploration music for a sunlit futuristic botanical bazaar and alien wildlife sanctuary. Crisp nylon guitar rhythm, warm marimba and wooden vibraphone patterns, nimble upright bass walking groove, light hand percussion and brushed kit, expressive clarinet and solo violin trading warm lyrical phrases, subtle Rhodes warmth. Cosmopolitan, curious, charming, sunlit European adventure game score, realistic live studio players, 112 BPM, instrumental.`
- **Exclude Styles:**
  > `vocals, lyrics, circus carnival, clown music, cartoon boings, wah-wah slapstick, synth zaps, chaotic brass, fast frantic tempo`

### 5. Alisa's Quiet Reflection & Companion Dialogue
- **Inspired by:** Track `17` (Alisa's Story)
- **Godot Theme:** `alisa_reflection`
- **Target:** ~96 BPM | C# Minor / E Major intimate warm lounge-chamber
- **Suno Style Prompt:**
  > `Intimate, warm modern indie-cinema character theme for quiet conversation and investigation. Soft clean hollow-body electric guitar chords, warm Rhodes electric piano, gentle felt piano counterpoint, subtle upright bass, whisper-soft brushed drums, wistful solo flute and warm cello melody. Thoughtful, resourceful, tender, gently nostalgic 1970s European warmth with crisp modern studio realism, understated mix leaving space for voice dialogue, 96 BPM, instrumental.`
- **Exclude Styles:**
  > `vocals, lyrics, loud drums, brass fanfare, sad melodrama, lo-fi vinyl crackle, heavy synth leads`

### 6. Detective Investigation & Following Clues
- **Inspired by:** Tracks `04` (Doctor Verkhovtsev), `08` (Searching), `11` (Chatterbox's Message), `18` (Following Chatterbox)
- **Godot Theme:** `investigation`
- **Target:** ~100 BPM | C Minor / F# Minor sleek subtle noir
- **Suno Style Prompt:**
  > `Sleek modern neo-noir mystery underscore for a point-and-click detective adventure game. Muted clean electric guitar harmonics, sparse dark Rhodes chords, stealthy plucked double bass ostinato, crisp dry rimshot and soft shaker pulse, inquisitive bass clarinet and pizzicato viola motifs, restrained ambient tension pad. Clever, intriguing, grounded cinematic realism, steady loopable bed, 100 BPM, instrumental.`
- **Exclude Styles:**
  > `vocals, lyrics, goofy cartoon sneaking, comedic tuba, heavy horror jump scares, loud orchestral hits, aggressive rock`

### 7. Mirror Flower & Alien World Wonder (Poetic Sci-Fi Mystery)
- **Inspired by:** Tracks `14` (Mirages), `15` (Third Planet), `19` (Mirror Flower)
- **Godot Theme:** `mirror_mystery`
- **Target:** ~68 BPM | C Minor translucent haunting beauty
- **Suno Style Prompt:**
  > `Hauntingly beautiful modern cinematic sci-fi mystery score for an uncharted alien world. Delicate celesta and harp ostinato, ethereal bowed glass harmonics, plaintive solo French horn and alto flute, translucent chamber strings, deep resonant bowed contrabass swells, subtle analog synth shimmer with a faint undercurrent of melancholy and hidden danger. Hypnotic, poetic, deeply realistic acoustic-hybrid film score, 68 BPM, instrumental.`
- **Exclude Styles:**
  > `vocals, lyrics, cheesy theremin, distorted rock guitar, loud metal chords, horror screeching, upbeat drums`

### 8. Pirate Trap & High-Stakes Stealth
- **Inspired by:** Track `21` (In the Pirate Trap) & Track `03` (Through the Asteroids)
- **Godot Theme:** `pirate_stealth`
- **Target:** ~84 BPM | B Minor / Eb Minor taut restrained suspense
- **Suno Style Prompt:**
  > `Tense, grounded modern stealth and puzzle-solving thriller score for a sci-fi adventure game. Tight muted cello and viola rhythmic ostinato, soft metallic ticking percussion, deep pulsing analog sub-bass, sparse brooding felt piano notes, hushed dark woodwind breaths, gradual harmonic tension without overwhelming loudness. Focused, suspenseful, sleek contemporary film thriller acoustics, 84 BPM, instrumental.`
- **Exclude Styles:**
  > `vocals, lyrics, loud action brass, cartoon villain music, pirate sea shanty, accordion, rock guitars, sudden scream jumpscares`

### 9. Showdown, Escape & Rescue (Urgent Action Set-Piece)
- **Inspired by:** Tracks `10` (Robot Attack), `16` (Bird Krok), `22` (Rescue & Showdown), `25` (Jolly Man U Escape)
- **Godot Theme:** `action_escape`
- **Target:** ~128 BPM | B Minor driving kinetic acoustic-hybrid
- **Suno Style Prompt:**
  > `Driving modern cinematic escape and rescue score for a realistic sci-fi adventure game. Urgent spiccato string ensemble, punchy acoustic frame drums and tight live drum kit, pulsing analog bass synth, soaring heroic French horn countermelody, nimble staccato woodwinds, crisp cinematic percussion. High-stakes, agile, heroic momentum without cartoonish comedy, clean modern orchestral-hybrid mix, 128 BPM, instrumental.`
- **Exclude Styles:**
  > `vocals, lyrics, cartoon chase music, sirens, laser sound effects, surf rock, slapstick brass, dubstep drops, heavy metal screaming`

### 10. Homecoming Finale & Reunion (*Homeward Bound*)
- **Inspired by:** Tracks `23` (Captain Buran), `24` (Together Again), `26` (Homeward Bound)
- **Godot Theme:** `finale_home`
- **Target:** ~76 BPM | C Minor → C Major cathartic resolution
- **Suno Style Prompt:**
  > `Deeply moving modern orchestral-acoustic finale theme for a European sci-fi adventure game. Opens with warm resonant bell chimes, fingerpicked acoustic guitar, and gentle Rhodes piano, blooming into a sweeping lyrical melody carried by solo violin, warm oboe, and full lush studio strings with noble French horns and soft timpani swells. Bittersweet relief, friendship, wonder, triumphant peaceful homecoming, 76 BPM, instrumental.`
- **Exclude Styles:**
  > `vocals, lyrics, pop ballads, EDM build-ups, cheesy 80s synth drums, melodramatic trailer horns`
