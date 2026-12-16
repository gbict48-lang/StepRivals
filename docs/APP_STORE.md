# StepRivals: App Store Connect setup

Everything to fill in, in order. IDs must match the code exactly.

## 1. Apple Developer → Identifiers
| Type | Identifier | Capabilities |
|---|---|---|
| App Group | `group.com.gbict48.steprivals` | – |
| App ID | `com.gbict48.steprivals` (StepRivals) | **HealthKit** (with Background Delivery), **Game Center**, **App Groups** → `group.com.gbict48.steprivals` |
| App ID | `com.gbict48.steprivals.widget` (StepRivals Widget) | **App Groups** → `group.com.gbict48.steprivals` |

## 2. GitHub secrets (repo → Settings → Secrets and variables → Actions)
`APPLE_TEAM_ID`, `APP_STORE_CONNECT_API_KEY_ID`, `APP_STORE_CONNECT_ISSUER_ID`, `APP_STORE_CONNECT_API_KEY` (full text of the .p8, including the BEGIN/END lines). Same values as the Truth or Dare repo.

## 3. New app
- Platform iOS · Name **StepRivals: Step Counter Game** (fallback: `StepRivals – Steps with Friends`) · Primary language English (U.S.) · Bundle ID `com.gbict48.steprivals` · SKU `steprivals` · Full access.

### App Information
- Subtitle (EN): `Race friends, walk more` · (NL): `Stappen tegen je vrienden`
- Category: **Health & Fitness** · secondary: **Games → Casual**? No: secondary **Lifestyle**.
- Content rights: does not contain third-party content.
- Age rating: answer **None/No** everywhere → **4+**.
- Privacy policy URL: https://gbict48-lang.github.io/StepRivals/privacy.html

### App Privacy
**Data Not Collected.** Health data stays on the device, Game Center is operated by Apple, no analytics/ads. Privacy choices URL: leave empty.

### Pricing and Availability
Free · all countries.

## 4. Subscriptions
Group: **StepRivals Premium** (localization: display name `StepRivals Premium`).

| Reference name | Product ID | Duration | Price | Intro offer |
|---|---|---|---|---|
| Premium Weekly | `steprivals.premium.weekly` | 1 week | €2.99 / $2.99 | Free trial, 3 days, all countries |
| Premium Yearly | `steprivals.premium.yearly` | 1 year | €24.99 / $24.99 | Free trial, 3 days, all countries |

Level order in the group: Yearly = level 1, Weekly = level 2.
Localization (EN) display name / description: `Premium Weekly` / `All journeys, full history, extra freezes` · `Premium Yearly` / same.
NL: `Premium per week` / `Alle reizen, volledige historie, extra freezes` · `Premium per jaar` / same.
Review screenshot: the paywall (from the `appstore-screenshots` artifact, folder `review/`). Review notes: `Shown on the paywall: Profile tab → Premium banner.`

In-app purchase (Non-Consumable): `Premium Lifetime` · `steprivals.premium.lifetime` · €39.99 / $39.99 · `Unlock everything forever` / NL `Alles voor altijd ontgrendeld`.

## 5. Game Center
On the app's **Services → Game Center** (or Features → Game Center) page: enable Game Center.

### Leaderboards (all: score format **Integer**, submission **Best Score**, sort **High to Low**)
| Reference name | ID | Type | EN name / suffix | NL name / suffix |
|---|---|---|---|---|
| Daily steps | `steprivals.daily` | Recurring, start today 00:00, duration **1 day**, repeats | `Today's steps` / ` steps` | `Stappen vandaag` / ` stappen` |
| Effort | `steprivals.effort` | Recurring, start today 00:00, duration **1 day**, repeats | `Effort (% of your average)` / `%` | `Inzet (% van je gemiddelde)` / `%` |
| Weekly steps | `steprivals.weekly` | Recurring, start next Monday 00:00, duration **1 week**, repeats | `This week` / ` steps` | `Deze week` / ` stappen` |
| All-time steps | `steprivals.alltime` | Classic | `All-time steps` / ` steps` | `Stappen totaal` / ` stappen` |

### Achievements (not hidden, not repeatable; image = `steprivals.ach.<id>.png`, 512×512)
| ID | Points | EN title | EN description (pre-earned = earned) | NL title | NL description |
|---|---|---|---|---|---|
| steprivals.ach.first_goal | 10 | First goal | Reach your daily goal for the first time. | Eerste doel | Haal voor het eerst je dagdoel. |
| steprivals.ach.steps_10k | 20 | 10K club | Walk 10,000 steps in one day. | 10K-club | Loop 10.000 stappen op één dag. |
| steprivals.ach.steps_20k | 50 | On fire | Walk 20,000 steps in one day. | On fire | Loop 20.000 stappen op één dag. |
| steprivals.ach.steps_30k | 100 | Unstoppable | Walk 30,000 steps in one day. | Onstuitbaar | Loop 30.000 stappen op één dag. |
| steprivals.ach.streak_3 | 10 | Warming up | A 3-day streak. | Opwarmen | Een streak van 3 dagen. |
| steprivals.ach.streak_7 | 25 | Full week | A 7-day streak. | Volle week | Een streak van 7 dagen. |
| steprivals.ach.streak_30 | 75 | Habit made | A 30-day streak. | Gewoonte | Een streak van 30 dagen. |
| steprivals.ach.streak_100 | 150 | Centurion | A 100-day streak. | Centurion | Een streak van 100 dagen. |
| steprivals.ach.total_100k | 25 | 100K steps | Walk 100,000 steps in total. | 100K stappen | Loop in totaal 100.000 stappen. |
| steprivals.ach.total_1m | 100 | Millionaire | Walk 1,000,000 steps in total. | Miljonair | Loop in totaal 1.000.000 stappen. |
| steprivals.ach.early_bird | 25 | Early bird | Walk 5,000 steps before 9:00. | Vroege vogel | Loop 5.000 stappen voor 9:00. |
| steprivals.ach.night_owl | 25 | Night owl | Walk 2,000 steps after 21:00. | Nachtuil | Loop 2.000 stappen na 21:00. |
| steprivals.ach.weekend_warrior | 30 | Weekend warrior | Reach your goal on Saturday and Sunday. | Weekendstrijder | Haal je doel op zaterdag en zondag. |
| steprivals.ach.journey_done | 50 | Explorer | Finish a journey. | Ontdekker | Voltooi een reis. |
| steprivals.ach.rival_win | 50 | Rival slayer | Be #1 among your friends after 20:00 with your goal reached. | Rivalenverslinder | Sta na 20:00 op #1 bij je vrienden met je doel gehaald. |
| steprivals.ach.chest_gold | 40 | Jackpot | Find gold in the mystery chest. | Jackpot | Vind goud in de mystery chest. |

Total: 785 points (max 1000).

## 6. Version 1.0 page
**Promotional text (EN):** `Turn every walk into a game: beat your friends, keep your streak alive and walk Everest, the Camino and Route 66 with your real steps.`
**NL:** `Maak van elke wandeling een game: versla je vrienden, houd je streak in leven en loop de Everest, de Camino en Route 66 met je echte stappen.`

**Description (EN):**
```
Walking, but make it a game.

StepRivals turns your daily steps into a friendly competition. Race your friends, protect your streak, complete quests and walk the world's most famous routes, all with the steps you already take.

RACE YOUR FRIENDS
• Daily and weekly friend leaderboards with Game Center, no new account needed
• The Effort board: today's steps as % of your own average, so anyone can win
• Weekly leagues from Bronze to Diamond
• See exactly how many steps you need to overtake the next friend

PLAY EVERY DAY
• Three fresh quests every day
• A mystery chest when you hit your goal
• XP, levels and ranks from Rookie to Legend
• 16 badges to collect
• Bronze, silver and gold days when you go past your goal

KEEP YOUR STREAK
• Streak freezes you earn by playing, so one bad day doesn't ruin everything
• Smart reminders when your goal or streak is at risk

WALK THE WORLD
• Amsterdam canals, the New York Marathon, Everest Base Camp, London to Paris, the Tōkaidō, the Camino de Santiago, Route 66 and the Pacific Crest Trail
• Real milestones along the way

SEE YOUR PROGRESS
• Today's steps live, distance, calories and floors
• Hour-by-hour chart and pace indicator
• Week, month and year trends, personal records and insights
• Share your week as a card
• Home Screen and Lock Screen widgets

PRIVATE BY DESIGN
Steps come from Apple Health and stay on your iPhone. No ads, no tracking, no account.

STEPRIVALS PREMIUM
Free to use. Premium unlocks all journeys, your full history, 2 extra streak freezes every month and double chest rewards. Weekly or yearly subscription with a 3-day free trial, or a one-time lifetime purchase. Payment is charged to your Apple ID. Subscriptions renew automatically unless cancelled at least 24 hours before the end of the period. Manage them in your App Store account settings.

Terms: https://gbict48-lang.github.io/StepRivals/terms.html
Privacy: https://gbict48-lang.github.io/StepRivals/privacy.html
```

**Description (NL):**
```
Wandelen, maar dan als game.

StepRivals maakt van je dagelijkse stappen een vriendschappelijke wedstrijd. Versla je vrienden, bescherm je streak, voltooi quests en loop de beroemdste routes ter wereld, allemaal met de stappen die je toch al zet.

VERSLA JE VRIENDEN
• Dagelijkse en wekelijkse ranglijsten met vrienden via Game Center, geen nieuw account nodig
• De Inzet-ranglijst: je stappen als % van je eigen gemiddelde, zodat iedereen kan winnen
• Wekelijkse leagues van Brons tot Diamant
• Zie precies hoeveel stappen je nodig hebt om de volgende vriend in te halen

ELKE DAG SPELEN
• Elke dag drie nieuwe quests
• Een mystery chest als je je doel haalt
• XP, levels en rangen van Rookie tot Legend
• 16 badges om te verzamelen
• Bronzen, zilveren en gouden dagen als je verder gaat dan je doel

HOUD JE STREAK VAST
• Streak freezes die je verdient door te spelen: één slechte dag verpest niet alles
• Slimme herinneringen als je doel of streak in gevaar is

LOOP DE WERELD ROND
• Amsterdamse grachten, de New York Marathon, Everest Base Camp, Londen–Parijs, de Tōkaidō, de Camino de Santiago, Route 66 en de Pacific Crest Trail
• Echte mijlpalen onderweg

ZIE JE VOORUITGANG
• Live stappen, afstand, calorieën en trappen
• Grafiek per uur en tempo-indicator
• Trends per week, maand en jaar, persoonlijke records en inzichten
• Deel je week als kaart
• Widgets voor beginscherm en toegangsscherm

PRIVACY VOOROP
Stappen komen uit Apple Gezondheid en blijven op je iPhone. Geen advertenties, geen tracking, geen account.

STEPRIVALS PREMIUM
Gratis te gebruiken. Premium ontgrendelt alle reizen, je volledige geschiedenis, elke maand 2 extra streak freezes en dubbele chest-beloningen. Abonnement per week of per jaar met 3 dagen gratis proberen, of een eenmalige lifetime-aankoop. De betaling loopt via je Apple ID. Abonnementen verlengen automatisch, tenzij je minstens 24 uur voor het einde van de periode opzegt. Beheer ze in je App Store-accountinstellingen.

Voorwaarden: https://gbict48-lang.github.io/StepRivals/terms.html
Privacy: https://gbict48-lang.github.io/StepRivals/privacy.html
```

**Keywords (EN, ≤100):** `pedometer,step counter,walking,steps,challenge,friends,fitness,walk,streak,leaderboard,tracker`
**Keywords (NL):** `stappenteller,wandelen,stappen,lopen,uitdaging,vrienden,fitness,streak,ranglijst,beweging`

- Support URL: https://gbict48-lang.github.io/StepRivals/support.html
- Marketing URL: https://gbict48-lang.github.io/StepRivals/
- Copyright: `2026 GBICT`
- Game Center: **on** · add the 4 leaderboards and 16 achievements to this version.
- In-App Purchases and Subscriptions: add all 3.
- Build: the newest TestFlight build.
- Sign-in required: **No**.

**Review notes:**
```
StepRivals is a step-counter game. Steps are read from Apple Health (read-only) and Core Motion; data stays on the device and is never used for advertising.

Friends and leaderboards use Game Center (Rivals tab). Without Game Center sign-in everything else works.

Premium (subscriptions and lifetime) is shown in the Profile tab → Premium banner, or by tapping a locked journey in the Journeys tab. The first screen after onboarding is the paywall with a clear "Continue for free" button.

On a simulator or a device without step history, the app shows 0 steps; walk a few steps or add steps in the Health app to see the game react.
```
