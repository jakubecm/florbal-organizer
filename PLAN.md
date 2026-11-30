# Florbal Organizer – plán implementace

## Kontext
Semestrální projekt: lokální iOS aplikace pro organizátora amatérského florbalu (soupiska, vyrovnané týmy, živý zápis zápasu, statistiky a chemie hráčů, vyřazovací turnaj, pravidla, minihra). Plán musí být samonosný: implementaci může dělat jiný model nebo nová relace bez dalšího kontextu. Kroky označené **⚠️ NÁROČNÉ** jsou algoritmicky/architektonicky citlivé, ty má dělat silnější model a pečlivě testovat.

## Ověřené prostředí (2026-11-30)
- Xcode 27.2 (27B52), Swift 6.4.2, runtime iOS 27.2.
- Simulátor pro build/testy/screenshoty: **iPhone 18 Pro** (`549F8202-A996-41DB-85CE-B366668980BA`).
- Homebrew ano, `gh` nainstalovaný, ale **nepřihlášený** → uživatel spustí `gh auth login`. GitHub connector se nepřipojil → používáme `gh`.
- XcodeGen chybí → schváleno `brew install xcodegen`.
- DiceBear: aktuální HTTP API **11.x**, `https://api.dicebear.com/11.x/<style>/png?seed=<seed>&size=<n>` (PNG max 256 px), limit **10 req/s pro PNG**, nad limitem HTTP 429. Zdarma pro nekomerční použití.
- Pravidla: IFF `https://inside.floorball.sport/governance/rules-of-the-game/` (edice platná od 1. 7. 2026, existují i pravidla 3v3). Web ceskyflorbal.cz vracel 403 – při implementaci zkusit znovu v prohlížeči, jinak odkazovat jen na IFF.

## Rozhodnutí
- iOS 27.0+, **jen iPhone, portrait**. Kód + commity anglicky, UI česky (development region `cs`, texty přímo v kódu česky, bez lokalizačních souborů).
- Brankář **nemá vlastní hodnocení** – jen se rozděluje po jednom do týmů, do síly týmu se nepočítá.
- Čas zápasu: **stopky nahoru s pauzou**, bez pevné délky.
- Repozitář: veřejný `florbal-organizer`, větev `main`.
- `.xcodeproj` se **necommituje** (generuje se `xcodegen generate`), README to vysvětlí.
- Hráče/týmy v zápasech a gólech ukládáme jako **UUID**, ne SwiftData relace → jednoduché čisté výpočty, žádné kaskádové problémy.
- Navigace: 5 karet dle zadání (Zápasy, Turnaj, Statistiky, Soupiska, Více → Pravidla a tipy, Minihra, Nastavení). Tab API z iOS 18+ (`TabView { Tab(...) }`).
- Projekt nebude v dočasné složce: před prvním souborem si uživatel vybere složku (`request_directory`), tam `git init`.

## Architektura
SwiftUI + SwiftData, `@Observable` view modely jen tam, kde je stav složitější (nastavení zápasu, živý zápas). Tři vrstvy:

1. **Domain** (čisté Swift typy, `Sendable`, bez SwiftUI/SwiftData importu) – testované Swift Testing:
   - `TeamBalancer`, `BracketEngine`, `StatsCalculator`, `ChemistryCalculator`, `SampleDataFactory` (generuje hodnoty).
   - Vstupy jsou hodnotové snapshoty (`PlayerSnapshot`, `MatchRecord`, `GoalRecord`), mapování z SwiftData modelů dělá tenký adaptér `Models/Snapshots.swift`.
   - Náhoda přes injektovaný `RandomNumberGenerator` (v testech seedovaný `SplitMix64`).
2. **Persistence** (SwiftData `@Model`).
3. **Services**: `AvatarProviding` protokol + `DiceBearAvatarService` + `AvatarCache` (actor) + `AvatarRequestQueue` (actor). V testech `MockAvatarProvider` / `MockHTTPClient`.

### Struktura souborů
```
project.yml
FlorbalOrganizer/
  App/            FlorbalOrganizerApp.swift, RootView.swift (onboarding vs. tabs), AppTab.swift
  Models/         Player.swift, Skill.swift, PlayerRole.swift, UserAccount.swift, Match.swift,
                  Goal.swift, Tournament.swift, TeamSettings.swift, Snapshots.swift
  Domain/         TeamBalancer.swift, BracketEngine.swift, StatsCalculator.swift,
                  ChemistryCalculator.swift, SeededRandom.swift, SampleDataFactory.swift
  Services/       AvatarProviding.swift, DiceBearAvatarService.swift, AvatarCache.swift,
                  AvatarRequestQueue.swift, ImageDownscaler.swift, RulesRepository.swift
  Features/
    Onboarding/ Roster/ PlayerProfile/ Matches/ LiveMatch/ Stats/ Tournament/
    More/ Rules/ MiniGame/ Settings/
  Shared/         AvatarView.swift, TeamColor.swift, StrengthBar.swift, ColorHex.swift
  Resources/      Assets.xcassets (AppIcon, AccentColor), rules.json
FlorbalOrganizerTests/   TeamBalancerTests, BracketEngineTests, StatsCalculatorTests,
                         ChemistryCalculatorTests, AvatarServiceTests, RulesJSONTests
```

## Datový model (SwiftData)
- **`Skill`** (enum `String`, `CaseIterable`): `shooting`, `passing`, `technique`, `speed` + `displayName` česky. **Rozšiřitelnost**: hráč ukládá `skills: [String: Int]` (klíč = rawValue); chybějící klíč = 0. Nová schopnost = nový case, žádná migrace.
- **`PlayerRole`**: `field`, `goalie`, `both`.
- **`Player`**: `id: UUID` (unique), `name`, `photoData: Data?` (JPEG, zmenšené na max 512 px), `avatarStyle: String`, `avatarSeed: String` (výchozí `id.uuidString`; přegenerování = nový UUID string), `roleRaw`, `skills`, `isArchived`, `createdAt`. Computed `totalSkill`.
- **`UserAccount`**: `name`, `photoData?`, `linkedPlayerID: UUID?`. Existence = onboarding hotový.
- **`Match`**: `id`, `createdAt`, `statusRaw` (`live`, `finished`, `confirmed`), `teamNames: [String]` (2), `teamColorHexes: [String]`, `participants: [Participant]` (Codable struct `playerID, teamIndex, isGoalie`), `accumulatedSeconds: Double`, `runningSince: Date?`, `goals` (relace na `Goal`, cascade), `tournamentID: UUID?`, `bracketMatchID: UUID?`, `tournamentTeamIDs: [UUID]?`, `winnerOverrideIndex: Int?` (remíza v turnaji).
- **`Goal`**: `id`, `teamIndex`, `scorerID: UUID?`, `assistID: UUID?`, `minute: Int`, `createdAt`.
- **`Tournament`**: `id`, `name`, `createdAt`, `statusRaw` (`active`, `finished`), `hasThirdPlace`, `teams: [TournamentTeam]` (Codable: `id, name, colorHex, playerIDs, goalieIDs`), `bracket: BracketState` (Codable z `BracketEngine`), `winnerTeamID?`.
- Statistiky **nikdy neukládáme** – počítají se z `Match` se statusem `confirmed` + jejich `Goal`.
- Výchozí názvy/barvy týmů (Žlutí `#F5C518`, Barevní `#7B3FE4`) v `@AppStorage` (`TeamSettings`).
- Mazání hráče: pokud je v participants nějakého `confirmed`/`live` zápasu → jen archivace; jinak hard delete.

## Algoritmy

### ⚠️ NÁROČNÉ: `TeamBalancer`
API: `func balance(players: [PlayerSnapshot], teamCount: Int, using rng: inout some RandomNumberGenerator) -> [[PlayerSnapshot]]` + `func alternatives(..., count: Int)` pro „Zamíchat“ + `func strength(of team:) -> TeamStrength` (total + per-skill).
1. **Brankáři**: kandidáti = role `goalie` (přednost), pak `both`. Vyber `min(teamCount, kandidáti)` brankářů (náhodně mezi rovnocennými), každému týmu max 1. Brankář do síly týmu nepřispívá (počítá se ale do velikosti týmu). Nadbyteční čistí brankáři a nevybraní `both` se vyvažují jako hráči v poli podle svých polních schopností. Týmy bez brankáře → UI varování „Tým nemá brankáře“.
2. **Velikosti**: `n / teamCount`, prvních `n % teamCount` týmů o 1 větší (rozdíl ≤ 1, včetně brankářů – tým s brankářem tedy dostane o pole méně, pokud brankáři nejsou ve všech týmech).
3. **Cena** = `W_total * (max−min součtu)` + `Σ_skill W_skill * (max−min skill součtu)`, kde `W_total = 3`, `W_skill = 1`. Hard constraint velikostí.
4. **Hledání**: K = 300 restartů; každý = randomizovaný greedy (seřazení podle total sestupně s náhodným tie-breakem/šumem ±0.5, přiřazení do nejslabšího týmu s volnou kapacitou) → lokální search: zkoušej všechny výměny dvojic hráčů v poli mezi týmy, beri nejlepší zlepšení, dokud se zlepšuje.
5. **Zamíchat**: drž pool řešení s cenou ≤ `best + tolerance` (tolerance = 1), deduplikuj kanonickou formou (množiny ID, nezávislé na pořadí týmů), vrať jiné než aktuální; když jiné není, vrať to s nejbližší vyšší cenou.
6. Ruční přesun v UI: přepočet `strength` okamžitě (čistá funkce), constraint velikostí se při ručním přesunu nevynucuje, jen se zobrazí rozdíl.
Testy: 0/1/2/3+ brankářů, `both` hráči, N = 2..6, lichý počet, rozdíl velikostí ≤ 1, deterministický výsledek se seedem, výsledek u jasného případu optimální (např. 4 hráči 5,5,1,1 → 6/6), Zamíchat vrací odlišný rozklad, prázdný vstup, méně hráčů než týmů.

### ⚠️ NÁROČNÉ: `BracketEngine`
- `BracketState`: `rounds: [[BracketMatch]]`, `thirdPlace: BracketMatch?`. `BracketMatch`: `id`, `round`, `slot`, `homeTeamID?`, `awayTeamID?`, `winnerTeamID?`, `isBye`, `matchID: UUID?`.
- Vytvoření: `P` = nejbližší mocnina 2 ≥ N, `byes = P − N`. Pořadí nasazení = náhodné (týmy jsou vyvážené), standardní rozmístění seedů (1 vs P, … rekurzivně), byes dostávají nejvyšší seedy → soupeř „volný los“, vítěz okamžitě postupuje (bye nikdy proti bye).
- `recordResult(bracketMatchID, winner)` → vítěz do `(round+1, slot/2)`, pozice `slot%2`; poražení semifinalisté do zápasu o 3. místo (pokud zapnuto). Po finále (a případně o 3. místo) → turnaj hotový.
- Oprava výsledku: povolit jen pokud navazující zápas ještě nezačal (`matchID == nil`).
- N = 2 → jen finále, zápas o 3. místo nedává smysl (vypnout). N = 3 → 1 bye.
Testy: N = 2,3,4,5,6,8; počet byes; postup; 3. místo; dokončení turnaje; zákaz opravy po začátku navazujícího zápasu.

### `StatsCalculator` + `ChemistryCalculator` (střední náročnost)
- Vstup: `[MatchRecord]` (jen confirmed; participants, goals, výsledek – u turnaje s remízou `winnerOverrideIndex` se pro W/D/L počítá jako remíza, v pavouku postupuje vybraný).
- Řádek hráče: zápasy, V/R/P, góly, asistence, body, body/zápas (0 když 0 zápasů). Řazení: body ↓, góly ↓, jméno; libovolný sloupec přes `SortKey`.
- Chemie: `topAssistersTo(player)` (kdo mu nahrává), `topAssistedBy(player)` (komu nahrává), `bestWinRatePartners(player, minGames: 3)` (spoluhráči ve stejném týmu, % výher, tie-break počet zápasů).
Testy na ručně spočítané dataset.

## Avatary (DiceBear)
- `protocol AvatarProviding: Sendable { func image(style: AvatarStyle, seed: String, size: Int) async throws -> Data }`.
- `HTTPClient` protokol (wrapper `URLSession.data(for:)`) → mock v testech.
- `AvatarRequestQueue` (actor): max ~5 req/s, sériově; na 429 respektuj `Retry-After`, jinak exponenciální backoff 1 s, 2 s, 4 s, max 3 pokusy.
- `AvatarCache` (actor): soubory v `Application Support/Avatars/<style>-<seed>-<size>.png` (ne Caches – musí fungovat offline). In-memory `NSCache` navrch.
- `AvatarView`: vlastní fotka → cache → stáhnout → fallback **iniciály** na barevném kruhu (barva z hashe ID).
- Styly hráčů (CC0, ověřit na dicebear.com/licenses při implementaci): `notionists` (výchozí), `lorelei`, `open-peeps`, `thumbs`, `pixel-art`. Logo týmů: `shapes` (CC0). Atribuce v Nastavení i README: „Avatary generuje DiceBear (dicebear.com). Styly: Notionists – remix Notionists od Zoish, Lorelei – remix od Lisa Wischofsky, Open Peeps – remix od Pablo Stanley (CC0 1.0); Thumbs, Pixel Art, Shapes – DiceBear (CC0 1.0).“
- Testy: správná URL, retry po 429, cache hit nevolá síť, chyba → throw.

## Obrazovky (stručně)
- **Onboarding**: jméno, volitelná fotka (PhotosPicker + `ImageDownscaler`), volitelně „To jsem já“ (výběr hráče nebo vytvoření hráče se stejným jménem).
- **Soupiska**: seznam (aktivní / archivovaní), přidání/úprava (jméno, fotka, role, Stepper/segment 0–5 pro každý `Skill.allCases`), swipe archivovat/smazat dle pravidla výše.
- **Profil hráče**: avatar (přegenerovat, výběr stylu), schopnosti, statistiky, chemie.
- **Zápasy**: historie (confirmed + rozehraný nahoře „Pokračovat“), „Nový zápas“ → výběr účastníků → `MatchSetupView` (2 sloupce, síla celkem + per-skill bar, drag/tap přesun, „Zamíchat“) → „Začít“.
- **Živý zápas** (`LiveMatchView`, sdílený pro turnaj): velké skóre, tlačítka „Gól“ v barvách týmů, stopky Start/Pauza, sheet výběru střelce (volitelný) + asistenta (volitelný, ne střelec), seznam gólů s úpravou/smazáním, „Vrátit poslední gól“, `isIdleTimerDisabled = true` po dobu zobrazení, každá změna hned uložena do SwiftData (přežije zabití aplikace; čas = `accumulatedSeconds + now − runningSince`). „Ukončit“ s potvrzením → souhrn → „Uložit do statistik“ (status `confirmed`); u turnaje s remízou výběr postupujícího.
- **Statistiky**: tabulka (Grid/`Table` se sortovatelnými sloupci; na iPhonu vlastní header s tapem na sloupec), přepínač „Skrýt archivované“, tap → profil.
- **Turnaj**: aktivní turnaj / historie; založení (účastníci, počet týmů, náhled „N týmů po ~k“, balancer, ruční úpravy, názvy, barvy, logo `shapes` se seed = team ID, přepínač o 3. místo) → pavouk (horizontální ScrollView s koly) → tap na zápas → `LiveMatchView`. Historie: vítěz + read-only pavouk.
- **Více**: Pravidla a tipy (kategorie z `rules.json` → detail, odkaz na oficiální pravidla), Minihra, Nastavení.
- **Minihra** (SpriteKit v `SpriteView`): hokejka = `SKShapeNode` (kreslená v kódu) ovládaná tahem (x volně, y ve spodní třetině), míček s fyzikou (restituce ~0.8), počítání dotyků přes `SKPhysicsContactDelegate` s cooldownem 0.15 s, pád pod spodní hranu = konec. Obtížnost: každých 5 dotyků gravitace +10 %, čepel hokejky −5 % (min. limit). Nejlepší skóre `@AppStorage`.
- **Nastavení**: názvy+barvy dvou týmů (ColorPicker → hex), úprava účtu, „Načíst ukázková data“ (14 smyšlených hráčů, 2–3 brankáři, 1 `both`, ~6 confirmed zápasů s góly; když data existují, potvrzení), „Smazat všechna data“ (potvrzení, smaže modely i avatar cache, vrátí na onboarding), O aplikaci + atribuce DiceBear.

## Pořadí feature = pořadí commitů
Před každým commitem: `xcodegen generate` + build + testy zelené. Po každé feature `git push`. Po UI feature screenshot ze simulátoru pro kontrolu.

- [x] 0. Prostředí: složka `~/Desktop/floorballer`, XcodeGen 2.49.0, `gh` přihlášený, repo https://github.com/jakubecm/florbal-organizer (credential helper `gh` nastavený lokálně v repu).
- [x] 1. `chore: scaffold Xcode project with XcodeGen` – project.yml (app + test target, iOS 27.0, iPhone, cs), .gitignore, prázdný TabView s 5 kartami, `docs: add PLAN.md and CLAUDE.md`. `gh repo create florbal-organizer --public --source . --push`.
- [x] 2. `feat: add player model and roster` – Skill/Role/Player, seznam, přidání/úprava, archivace.
  - Pozn.: `Skill`, `SkillRatings`, `PlayerRole`, `NameFormatting` jsou čisté typy v `Domain/` (používá je balancer). `Player.skillValues: [String: Int]` + computed `skills: SkillRatings`. `InitialsAvatar` (Shared) je zatím jediný avatar – v kroku 4 ho obalí `AvatarView`. Tap na hráče zatím otevírá `PlayerEditView`; v kroku 10 nahradit profilem.
  - **TODO pro krok 7:** doplnit `PlayerDeletionPolicy.canDelete` (Features/Roster) – vrátit `false`, pokud je hráč v participants jakéhokoli zápasu.
- [x] 3. `feat: add local account onboarding` – UserAccount, onboarding, propojení s hráčem, základ Nastavení (úprava účtu).
  - Pozn.: `AccountStore` (Models) ukládá jediný účet; `AccountPlayerLink` = `.none` / `.existing(id)` / `.createNew` (nový hráč se `SkillRatings.defaultForNewPlayer`). Sdílený formulář `AccountFormSections` (Onboarding) používá i `AccountEditView` (Settings). `RootView` přepíná onboarding ↔ `MainTabView` podle existence účtu. Soupiska zobrazuje u propojeného hráče štítek „Já“.
  - **Testy se SwiftData:** `ModelContainer` musí žít déle než jeho `mainContext` (drž ho v property testu), jinak SwiftData spadne na `EXC_BREAKPOINT`.
- [x] 4. `feat: add DiceBear avatar service with offline cache` + `test:` mock testy – AvatarView, výběr stylu, přegenerování v úpravě hráče. *(střední: concurrency/actor, Swift 6 strict concurrency)*
  - Pozn.: `Services/`: `AvatarStyle` (styly + atribuce), `DiceBearAPI` (URL, `size=256`), `HTTPClient` + `URLSessionHTTPClient`, `AvatarRequestQueue` (actor: rozestup 200 ms, retry 429 s `Retry-After` / backoff 1-2-4 s, retry 5xx a přechodných `URLError`), `AvatarCache` (actor, Application Support/Avatars + paměť, `removeAll()` pro mazání dat), `AvatarRepository.shared` (cache-first, sdílené běžící stažení, kontrola PNG signatury). `Shared/AvatarView` (fotka → DiceBear → iniciály) bere provider z `@Environment(\.avatarProvider)`; `AvatarView(player:)`.
  - Pro loga týmů v turnaji (krok 13) použij `AvatarView(name:colorSeed:style: .teamLogo, seed: team.id.uuidString)`.
  - `xcodebuild test` přeinstaluje aplikaci v simulátoru a smaže její data – po testech se znovu ukáže onboarding.
- [x] 5. ⚠️ `feat: add team balancing engine` + `test: cover team balancing`.
  - Pozn. (odchylka od API výše): `Domain/TeamModels.swift` – `PlayerSnapshot`, `BalancedTeam { goalie?, fieldPlayers }` (brankář je vyznačený, u role `both` jinak nejde poznat), `TeamStrength` (jen hráči v poli), `[BalancedTeam].canonicalKey`. `TeamBalancer` (Domain): `balance(_:teamCount:using:) -> [BalancedTeam]`, `shuffle(_:teamCount:current:using:)`, `candidates(...)`, `cost(of:)` (pro přepočet po ručním přesunu), `teamSizes(...)`. Brankáři jdou do prvních (větších) týmů, aby počty hráčů v poli byly co nejvyrovnanější.
  - „Zamíchat“: náhodné jiné lokální optimum v toleranci; když je optimum jediné, vezme nejlevnějšího souseda (výměna dvou hráčů) aktuálního rozdělení.
  - **Výkon:** 24 hráčů ≈ 1 s v Debug (300 restartů). V UI (krok 6) volej `balance`/`shuffle` mimo main actor (`Task.detached` / `@concurrent`), zobraz `ProgressView`; `TeamBalancer` i snapshoty jsou `Sendable`.
- [x] 6. `feat: add match setup with balanced teams` – výběr účastníků, síla týmů, přesuny, Zamíchat, výchozí názvy/barvy týmů v Nastavení.
  - Pozn.: modely `Match` + `Goal` + `MatchParticipant` (Models/Match.swift) vznikly už tady – „Začít zápas“ zakládá `Match` se statusem `.live`. `Match(teams:names:colorHexes:)` a `Player.snapshot` jsou v Models/Snapshots.swift. `PlayerDeletionPolicy` už kontroluje účast v zápasech (TODO z kroku 2 je hotové).
  - Znovupoužitelné pro turnaj (krok 13): `ParticipantPickerView` (generický `destination`), `TeamSetupModel` (N týmů, balancování přes `Task.detached`), `TeamSplitEditor` (Menu: přesun / do brány / do pole; varování). Ruční úpravy jsou čisté funkce v `Domain/TeamEditing.swift`.
  - `TeamSettings` (Models) čte výchozí názvy/barvy z UserDefaults; Nastavení má sekci „Týmy v zápase“. `Color(hex:)`, `.hexString`, `.contrastingText` v Shared/ColorHex.swift.
  - **Krok 7:** nahradit `MatchDetailPlaceholder` (Features/Matches/MatchesView.swift) obrazovkou živého zápasu / detailem uloženého zápasu.
  - DEBUG: spuštění s argumentem `-seedDebugRoster` naplní prázdné úložiště 12 hráči + účtem (App/DebugSeeding.swift) – viz CLAUDE.md.
- [x] 7. ⚠️ `feat: add live match screen` – góly, střelec/asistent, stopky, undo/úprava, persistence rozehraného zápasu, idle timer. *(architektonicky citlivé: znovupoužití v turnaji, obnova stavu)*
  - Pozn.: čistá logika `Domain/MatchClock.swift` (`MatchClock` – elapsed z `accumulatedSeconds` + `runningSince`, minuta = floor(s/60)+1; `GoalDraft.normalized` – jen hráči týmu, asistence jen se střelcem a ≠ střelec). `Match.clock` / `Match.orderedGoals` v Models/Snapshots.swift.
  - `Features/LiveMatch/LiveMatchModel` (@Observable; každá změna hned `save()`; injektovatelné `now` pro testy) + `LiveMatchView(match:context:)` (TimelineView po 1 s, skrytý tab bar, `isIdleTimerDisabled`, potvrzení „Vrátit poslední gól“) + `GoalEditorView` / `PlayerChipGrid` (mřížka čipů; střelec zůstává v mřížce asistence zašedlý, aby se čipy neposouvaly).
  - Hodiny se po startu zápasu nespouští samy (00:00, tlačítko ▶︎). Čas běží dál i při zavřené aplikaci (ověřeno zabitím procesu v simulátoru).
  - **Krok 8:** tlačítko „Ukončit zápas“ (s potvrzením) do `LiveMatchView` toolbaru → status `.finished` → souhrn → „Uložit do statistik“ (`.confirmed`, `confirmedAt`). Nahradit `MatchDetailPlaceholder`.
  - Pomalý start (~4 s bílá obrazovka) je jen Debug build v simulátoru; Release se vykreslí do ~2 s.
- [x] 8. `feat: add match summary and history` – ukončení, souhrn, potvrzení do statistik.
  - Pozn.: `Domain/MatchRecord.swift` – `MatchRecord` / `GoalRecord` (snapshot zápasu: `scores`, `outcome` .win/.draw, `advancingTeam` s `advancingTeamOverride` pro remízu v turnaji, `scorerLines(team:)`). `Match.record` v Models/Snapshots.swift. **Krok 9 má počítat statistiky z `[MatchRecord]`** (jen `status == .confirmed`).
  - `Models/MatchLifecycle.swift`: `finish` (zastaví čas → `.finished`), `reopen` (`.finished` → `.live`), `confirm` (→ `.confirmed` + `confirmedAt`), `discard` (smaže zápas i góly).
  - `LiveMatchView` má „Ukončit“ s potvrzením; `MatchSummaryView` (Features/Matches) – skóre, výsledek, góly, střelci G/A, sestavy, „Uložit do statistik“, menu „Pokračovat v zápase“ / „Zahodit/Smazat zápas“. `MatchesView`: `.live` → živý zápas, jinak souhrn.
  - Turnajová remíza (výběr postupujícího) se doplní v kroku 13 do `MatchSummaryView`.
- [x] 9. `feat: add stats calculator and scoring table` + `test:` – kanadské bodování, řazení, skrytí archivovaných.
  - Pozn.: `Domain/StatsCalculator.swift` – `PlayerStatLine` (Z, V/R/P, G, A, body, body/zápas), `StatSortKey` (české zkratky Hráč/Z/G/A/B/B/Z), `StatsCalculator.lines(from: [MatchRecord], playerIDs:)` a `sorted(_:by:ascending:names:)` (shoda → body ↓, góly ↓, jméno dle české kolace). Vstup jsou jen `confirmed` zápasy – view používá `@Query(filter: #Predicate<Match> { $0.statusRaw == "confirmed" })`.
  - `StatsView` – plain List s připnutou hlavičkou, klepnutí na sloupec řadí (opakované otočí směr), menu Filtr → „Skrýt archivované“ (`@AppStorage("stats.hideArchived")`).
  - `Features/PlayerProfile/PlayerProfileView` vznikl už tady (hlavička, dlaždice statistik, schopnosti, „Upravit“). Soupiska i Statistiky na něj navigují přes `navigationDestination(for: UUID.self)`. **Krok 10 do něj přidá jen chemii** (+ přegenerování avataru je už v editoru).
  - DEBUG seed nově vloží i 3 potvrzené zápasy (deterministicky, `SplitMix64(seed: 2026)`).
- [x] 10. `feat: add player profile stats and chemistry` + `test:`.
  - Pozn.: `Domain/ChemistryCalculator.swift` – `topAssisters(to:)` (kdo nahrává na góly hráče), `topScorersAssisted(by:)` (komu nahrává), `bestTeammates(of:minimumGames: 3)` (% výher ve stejném týmu; shoda → více společných zápasů → více výher), `teammateRecords(of:)`. `Features/PlayerProfile/ChemistrySection` – partneři jsou odkazy na jejich profil.
  - UI texty o hráči piš genderově neutrálně (nevíme, jestli je hráč muž nebo žena): „Kdo nahrává na góly“, ne „Kdo mu nahrává“.
- [x] 11. `feat: add sample data loader` – SampleDataFactory, Nastavení.
  - Pozn.: `Domain/SampleDataFactory.swift` (čisté hodnoty: 14 hráčů – 2 brankáři, 1 „oboje“; 6 týdenních zápasů s 10–14 účastníky rozdělenými balancerem; 3–10 gólů, silnější tým skóruje častěji, střelce váží střela, asistenta přihrávka, ~1/12 gólů bez střelce). `Models/SampleDataLoader.swift` ukládá jako `confirmed` zápasy. Nastavení → sekce „Data“ → „Načíst ukázková data“ (když už data existují, ptá se a data **přidá**; nahrazení = až „Smazat všechna data“ v kroku 16).
  - DEBUG `-seedDebugRoster` teď volá `SampleDataLoader` (seed 2026) + vytvoří účet „Organizátor“.
- [x] 12. ⚠️ `feat: add knockout bracket engine` + `test: cover bracket progression`.
  - Pozn.: `Domain/BracketEngine.swift` – `BracketMatch` (id, round, slot, home/away/winner team ID, `isBye`, `matchID`, `isThirdPlace`, `isReady`, `loserTeamID`), `BracketState` (Codable; `rounds`, `thirdPlace`, `final`, `champion`, `runnerUp`, `thirdPlaceTeam`, `isFinished`, `playableMatches` – zápas o 3. místo před finále, `roundName` česky), `BracketError`.
  - `BracketEngine.create(seededTeamIDs:includeThirdPlace:)` – pořadí = nasazení (pro náhodný los pole předem zamíchej). 3. místo jen při ≥ 4 týmech (`supportsThirdPlace`). `start(_:withMatch:in:)` naváže odehraný `Match` (jen `isReady`), `recordResult(_:winner:in:)` zapíše/opraví vítěze, `canChangeResult` – oprava jen dokud navazující zápas (i o 3. místo) nezačal.
  - **Krok 13:** po skončení turnajového zápasu vítěz = `MatchRecord.advancingTeam` (při remíze `Match.winnerOverrideIndex` vybraný uživatelem) → `recordResult`. Index týmu v zápase mapuj na tournament team ID přes `Match.tournamentTeamIDs`.
- [x] 13. `feat: add tournament creation and bracket UI` – loga týmů, živé zápasy, remízy, historie.
  - Pozn.: `Domain/TournamentTeam.swift` (tým: id, název, barva, hráči, brankář; paleta 8 výchozích názvů/barev; `make(from: [BalancedTeam]...)`, `maxTeamCount`). `Models/Tournament.swift` (`teams` jako Codable pole, pavouk jako JSON `bracketData` + computed `bracket`). `Models/TournamentProgress.swift`: `create` (náhodný los nasazení), `startMatch` (založí `Match` s `tournamentID`/`bracketMatchID`/`tournamentTeamIDs` a naváže ho v pavouku), `needsAdvancingTeam`, `applyResult` (volá ho `MatchLifecycle.confirm`), `unlink` (volá `discard`), `delete` (potvrzené zápasy nechá ve statistikách).
  - `MatchLifecycle.canConfirm` – turnajová remíza vyžaduje `winnerOverrideIndex` (výběr „Kdo postupuje?“ v `MatchSummaryView`). Potvrzený turnajový zápas nejde smazat. Po uložení turnajového zápasu se souhrn sám zavře zpět na pavouka.
  - UI: `Features/Tournament/` – `TournamentView` (aktivní + historie, `TournamentRoute`), `TournamentSetupView` (počet týmů, názvy, barvy, 3. místo jen od 4 týmů, `TeamSplitEditor`), `TournamentDetailView` („Na řadě“, pavouk, pódium, týmy; jeden `.alert` pro start i chyby), `BracketView` / `BracketMatchCard`. `Shared/TeamLogoView` (DiceBear `shapes`, seed = ID týmu). `Features/Matches/MatchDestinationView` (živý zápas vs. souhrn podle stavu) používají Zápasy i Turnaj.
  - `BracketEngine.start` nově hlásí `alreadyStarted` (dvojí start stejného zápasu odhalil test).
- [x] 14. `feat: add rules and tips` – rules.json (vlastní texty, kategorie: Pravidla, Technika, Střelba, Přihrávky, Taktika, Brankář), odkaz IFF, test dekódování JSON.
  - Pozn.: `Resources/rules.json` (6 kategorií po 4–6 položkách, `officialLinks`), `Domain/RulesBook.swift` (Codable), `Services/RulesRepository.load(from:)`, `Features/Rules/RulesView` + `RulesCategoryView` (Více → Pravidla a tipy). Oficiální odkazy: Český florbal https://www.ceskyflorbal.cz/document/?root=31 (pravidla edice 2026, ověřeno v prohlížeči 30. 11. 2026) a IFF https://inside.floorball.sport/governance/rules-of-the-game/.
- [x] 15. `feat: add stick juggling mini game`.
  - Pozn.: `Domain/JuggleRules.swift` (úroveň po 5 dotycích, gravitace +10 %/úroveň s limitem, čepel −5 %/úroveň s minimem, `launchSpeed` z výšky a gravitace, boční rychlost dle místa zásahu a pohybu hokejky). `Features/MiniGame/`: `JuggleGame` (@Observable stav: ready/playing/over, skóre, úroveň, `onGameOver`), `JuggleScene` (SKScene; vše kreslené `SKShapeNode`; kontakt čepel–míček jen přes `contactTestBitMask`, rychlost odrazu nastavuje kód + malá náhodná odchylka, cooldown 0,15 s; otevřené dno = konec hry), `MiniGameView` (`SpriteView`, skóre/rekord/úroveň, karta „Konec hry“, rekord v `@AppStorage("minigame.best")`, skrytý tab bar).
- [x] 16. `feat: complete settings` – smazání dat, O aplikaci, atribuce.
  - Pozn.: `Models/DataReset.deleteAll(in:defaults:avatars:)` – maže po objektech (hromadné `context.delete(model:)` padá na vazbě Goal ↔ Match), smaže klíče `DataReset.preferenceKeys` z UserDefaults a cache avatarů; bez účtu se `RootView` vrátí na onboarding. Nastavení: sekce Data („Načíst ukázková data“, „Smazat všechna data“ s alertem), `Features/Settings/AboutSection` (verze, popis, atribuce DiceBear stylů + odkazy na licence, poznámka k pravidlům).
  - Dialogy v Nastavení jsou `.alert` / jeden `.confirmationDialog` – víc `confirmationDialog` na jednom view se pere.
- [x] 17. `style:`/`fix:` průchod tmavým režimem a drobnostmi.
  - Hotovo: ikona aplikace (generuje `scripts/generate-app-icon.swift` přes CoreGraphics), `CzechPlural` (1 / 2–4 / 5+) + testy, oprava tvarů („5 týmů“, „dotyky“), červená ikona mazání dat, odstraněn `PlaceholderView`, build bez varování (Sendable u `PhotosPicker`, nepoužitý výsledek `withAnimation`). Ověřeno v tmavém režimu: onboarding, statistiky, nastavení, turnaj; souhrn turnajového zápasu se po uložení sám vrátí na pavouka.
- [x] 18. `docs: add README with screenshots` – popis, požadavky, `brew install xcodegen && xcodegen generate`, spuštění, atribuce, `docs/screenshots/*.png` (světlý i tmavý).
  - Hotovo: README (česky) s funkcemi, požadavky, spuštěním, architekturou a atribucí; 10 obrazovek × světlý/tmavý v `docs/screenshots/` (603 px, status bar 9:41 přes `simctl status_bar`). Při focení nalezena a opravena chyba: avatar v řádku seznamu mohl zůstat na iniciálách po zrušení načítací úlohy → `AvatarImageMemo` (sdílená paměť dekódovaných avatarů na main actoru).

## Verifikace
- Generování: `xcodegen generate`
- Testy: `xcodebuild test -project FlorbalOrganizer.xcodeproj -scheme FlorbalOrganizer -destination 'platform=iOS Simulator,id=549F8202-A996-41DB-85CE-B366668980BA' -quiet`
- Spuštění: build + `mcp__Claude_Code_iOS_Simulator__control` (`attach`, `launch`, `screenshot`), u UI feature kontrola ve světlém i tmavém režimu (`set_appearance`).
- End-to-end scénář před README: onboarding → ukázková data → nový zápas (10 hráčů) → 3 góly, undo, úprava → zabít app uprostřed zápasu → pokračovat → uložit → statistiky/profil/chemie → turnaj 5 týmů (bye) s remízou → vítěz v historii → minihra → smazat data.

## Po schválení
Uložit tento plán (s checklistem) do `PLAN.md` a konvence do `CLAUDE.md` (architektura vrstev, pravidlo „Domain bez UI importů“, Conventional Commits, build+test před commitem, push po feature, UI česky/kód anglicky, UUID místo relací, statistiky jen z událostí, iPhone 18 Pro simulátor, příkazy výše, označení ⚠️ kroků).
