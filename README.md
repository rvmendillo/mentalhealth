# Renewed Mind

A Christ-centered mental-wellness app for iPhone and iPad. It combines Scripture-based affirmations, cognitive behavioral therapy (CBT) thought reframing, and evidence-based practices for the whole person — spiritual, emotional, mental, physical, social, and purpose.

> “Be transformed by the renewing of your mind.” — Romans 12:2

## What it does

- **Renew a thought.** Write down a painful or negative thought. Renewed Mind validates the feeling, names the thinking patterns involved (12 common CBT distortions), asks Socratic questions, and offers a balanced, truthful, hopeful perspective with a verified verse and word study.
- **Christ-based affirmations with healthy etymology.** 89 first-person affirmations across 15 themes. Each is anchored in an exact Berean Standard Bible verse and includes a Hebrew or Greek word study (Strong's number, lemma, meaning, insight). 25 English word-history cards (health, whole, and holy; comfort; anxiety; salvation; and more) — told carefully, without popular myths.
- **Evidence-based practices.** 20 practices — breath prayer (~6 breaths/min), cyclic sighing, Three Good Things, gratitude letters, acts of kindness, savoring, best possible self, self-compassion, movement, time in nature, reaching out, sleep wind-down, lament writing, Scripture meditation, the Examen, behavioral activation, strengths, forgiveness (REACH), Sabbath rest, and grounding. Each lists its research with DOIs.
- **A personalized "happiness algorithm."** Recommendations blend what you report today (check-ins), what has helped you before (Bayesian Thompson sampling over your "did this help?" ratings, with priors set by strength of evidence), variety to prevent hedonic adaptation, balance across wellness dimensions, and time of day.
- **Insights.** Mood trends, a weekly flourishing profile, the WHO-5 Well-Being Index, and what helps you most.
- **Affirmations that name their source.** Every affirmation names God or Christ as the source of strength ("I can do all things through Christ who strengthens me"), not self-generated confidence. A content test enforces this.
- **Daily audio.** Five spoken sequences (morning, identity, peace, strength, evening), each affirmation followed by its verse. Plays with the screen locked, with lock-screen and headphone controls. Adjustable length, pace, and verse reading. Uses the device's built-in voices (works offline).
- **Energy and mood stability.** Check-ins can log energy, sleep, and stress. A "body battery"-style score (0–100) estimates today's energy from sleep, energy, stress, mood, and restoring practices. Mood stability uses the mean squared successive difference (MSSD) of daily mood, the measure used in affective-instability research (Jahng 2008). Note: this is inspired by wearable energy scores but is not Garmin's proprietary algorithm, which uses heart-rate variability from a watch.
- **Growth readings.** Four plans of short, practical readings on Christ-centered habits, in the spirit of habit books like Atomic Habits but written fresh for this app: "Habits of grace" (identity in Christ, small beginnings, when-then plans, surroundings, grace to restart, rest) and one plan each for highly sensitive people, people of high character, and a radiant presence. Each reading has a big idea, an exact BSB verse, the research (with DOIs), a two-minute habit, a habit stack, an environment tip, and a journal reflection.
- **Scripture and every field.** How Scripture connects with 27 fields across the formal, natural, life, and social sciences, the arts, and applied fields. Each has an exact BSB verse, an analysis, a practice, people of faith in that field, and a plain statement of what the connection does not claim. Includes a meditation on lim (x → 0⁺) 1/x = +∞ with John 3:30: as the self decreases, life in Christ increases.
- **Companion chat.** An ongoing conversation with a caring, Christ-centered companion (Claude, Apple's on-device model, or a fully offline companion built on the reframing engine). Every message is screened for crisis language first; crisis messages are never sent to AI and show crisis lines right in the chat.
- **Journal.** Free writing with a mood tag and 22 reflective prompts (gratitude, honest lament, identity in Christ, hope, people, rest). The suggested prompt adapts to your mood.
- **Milestones.** 14 badges for consistency (streaks, renewed thoughts, practices, gratitude, journaling). Missing a day never costs a badge.
- **Home Screen and Lock Screen widget.** The day's affirmation and its reference, updated at midnight.
- **Who God made you to be.** Portraits of highly sensitive people (Aron's sensory processing sensitivity research), people of high character (VIA character strengths), and people with a radiant "high vibration" presence, plus what they share. Each covers characteristics, healthy habits, lifestyle, what to watch out for, and identity in Christ. We say plainly that auras and "vibrations" have no scientific support; the section instead draws on research about emotional contagion and well-being spreading through social networks.
- **Import from Daylio.** In Settings › Import from Daylio, pick a Daylio backup (`.daylio`, from iOS or Android). It is read on your device only and never uploaded. Moods map by Daylio's mood group (rad → 5 … awful → 1, custom moods through their group), with each entry's time and activity names; importing the same backup again adds nothing twice. Imported entries count in Insights. A **Daylio report** in Insights shows the overview (entries, days, date range, average, longest run and Daylio's own longest chain), mood by month, mood count, Year in Pixels, mood stability overall and by month, mood by weekday and time of day, activities and mood, and goals and achievements. Daylio's own stability formula is not public, so the report uses the same MSSD measure as Insights.
- **Safety first.** An on-device crisis screen runs before any AI. Crisis language is never sent to an AI model; the app leads with crisis lines and emergency numbers for your region (US 988, UK/IE Samaritans, AU Lifeline, NZ 1737, Canada 988, Philippines NCMH, India Tele-MANAS, and findahelpline.com elsewhere).
- **Encrypted on the device.** Everything the app saves is sealed with AES-256-GCM under a random data key, the same way as Basic Bodice's native app: the key is kept only wrapped by a Secure Enclave P-256 key (HKDF-SHA256), in the Keychain, this device only. Turn on **Lock with Face ID** in Settings to require Face ID before the app opens; if Face ID is changed or reset, the data can no longer be opened, so export first. "Export my data" stays readable JSON. Files from earlier versions are read and encrypted on the next save.

## AI models

The reflection guide works in three tiers, chosen automatically or in Settings:

1. **Claude (Anthropic)** — add your own API key in Settings (stored in the iOS Keychain). Defaults to **Claude Fable 5.2**, Anthropic's most capable model, with automatic fallback to Claude Opus 5.5 if your account can't use Fable. Also selectable: Opus 5.5, Sonnet 5.5, Haiku 5.5. Requests use structured outputs; the model chooses a verse only from the app's verified catalog, so Scripture text is never generated by AI.
2. **Apple Intelligence (on-device)** — on iOS 26+ devices with Apple Intelligence, reflections are generated privately on the device.
3. **Offline guide** — a deterministic, fully offline CBT engine that always works.

## Install the IPA

The IPA from CI is **unsigned**. To install it on your iPhone, re-sign it with your Apple ID using a sideloading tool such as [Sideloadly](https://sideloadly.io) or [AltStore](https://altstore.io), or sign it with your Apple Developer account. Requires iOS 17 or later; Apple Intelligence features require iOS 26 and a supported device.

## Build from source

Requirements: macOS with Xcode 26.

```sh
open RenewedMind.xcodeproj
```

The Xcode project is generated from `project.yml` with [XcodeGen](https://github.com/yonaskolb/XcodeGen). After changing `project.yml`, regenerate it with `brew install xcodegen && xcodegen generate`.

## Tests

- `Packages/RenewedMindKit`: 100+ unit tests for the crisis screen, distortion detection, reframing, recommendations, WHO-5 scoring, storage, the Claude client, and content integrity (`swift test`).
- `RenewedMindUITests`: end-to-end UI tests that drive the real app and capture screenshots.
- `Tools/validate_content.py`: checks every verse word-for-word against the BSB text and every Hebrew/Greek word against Strong's dictionary and the BSB interlinear.
- CI (`.github/workflows/ios.yml`) runs all of the above on iOS 26 and iOS 18 simulators and packages the unsigned IPA.

## Sources

- Scripture: Berean Standard Bible (BSB), dedicated to the public domain.
- Word studies: Strong's Exhaustive Concordance (public domain), checked against the Berean interlinear tables.
- Research citations: see the in-app "The science" page.

Renewed Mind is for encouragement and growth. It is not a medical device and does not diagnose or treat any condition. If you are in crisis, call your local emergency number (in the US, call or text 988).
