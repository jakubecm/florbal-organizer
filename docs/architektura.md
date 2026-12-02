# Architektura

Florbal Organizer je čistě lokální iOS aplikace (SwiftUI + SwiftData, Swift 6 se striktní kontrolou souběhu). Nemá backend ani uživatelské účty v cloudu. Jediná síťová komunikace je stahování avatarů z veřejného API DiceBear, viz [Avatary a DiceBear API](avatary-a-api.md).

Další dokumenty: [Datový model](datovy-model.md) · [Algoritmy](algoritmy.md)

## Přehled systému

```mermaid
flowchart LR
    user(["Organizátor"])

    subgraph device["iPhone"]
        app["Florbal Organizer<br/>(SwiftUI)"]
        store[("SwiftData<br/>default.store")]
        defaults[("UserDefaults<br/>předvolby")]
        files[("Application Support/Avatars<br/>PNG cache")]
        bundle[("App bundle<br/>rules.json, ikona")]
    end

    dicebear["DiceBear HTTP API<br/>api.dicebear.com/11.x"]
    web["Oficiální pravidla<br/>ceskyflorbal.cz, IFF"]

    user -- "klepání, tah" --> app
    app <--> store
    app <--> defaults
    app <--> files
    bundle --> app
    app -- "HTTPS GET PNG" --> dicebear
    app -. "odkaz v Safari" .-> web
```

| Úložiště | Co obsahuje |
|---|---|
| SwiftData | hráči, účet, zápasy, góly, turnaje |
| UserDefaults | výchozí názvy a barvy týmů, filtr statistik, rekord minihry |
| `Application Support/Avatars` | stažené PNG avatary a loga, aby fungovaly offline (iOS je nemaže jako `Caches`) |
| Bundle | `rules.json` s pravidly a tipy, ikona aplikace |

## Vrstvy

Kód je rozdělený do vrstev se směrem závislostí shora dolů. Nižší vrstva nikdy nezná vyšší.

```mermaid
flowchart TB
    subgraph UI["Features/ + Shared/ (SwiftUI)"]
        direction LR
        views["Obrazovky<br/>MatchesView, LiveMatchView,<br/>TournamentDetailView, StatsView, …"]
        vms["@Observable modely<br/>TeamSetupModel, LiveMatchModel"]
        shared["Sdílené komponenty<br/>AvatarView, TeamLogoView,<br/>StrengthComparisonView, …"]
    end

    subgraph M["Models/ (SwiftData)"]
        direction LR
        entities["@Model entity<br/>Player, Match, Goal,<br/>Tournament, UserAccount"]
        glue["Operace nad daty<br/>MatchLifecycle, TournamentProgress,<br/>AccountStore, DataReset, SampleDataLoader"]
        snaps["Adaptéry na snapshoty<br/>Snapshots.swift"]
    end

    subgraph S["Services/ (za protokoly)"]
        direction LR
        avatar["AvatarRepository<br/>AvatarCache, AvatarRequestQueue"]
        http["HTTPClient<br/>URLSessionHTTPClient"]
        rules["RulesRepository"]
        img["ImageDownscaler"]
    end

    subgraph D["Domain/ (čistý Swift, Sendable)"]
        direction LR
        algo["TeamBalancer, BracketEngine,<br/>StatsCalculator, ChemistryCalculator"]
        values["Hodnotové typy<br/>PlayerSnapshot, MatchRecord,<br/>BracketState, MatchClock, …"]
    end

    UI --> M
    UI --> S
    UI --> D
    M --> D
    S --> D
```

| Vrstva | Pravidla |
|---|---|
| `Domain/` | Žádný import SwiftUI, SwiftData ani UIKit. Jen hodnotové typy (`struct`, `enum`), všechny `Sendable`. Náhoda vždy přes injektovaný `RandomNumberGenerator`. Celá vrstva je pokrytá unit testy. |
| `Models/` | SwiftData entity a operace, které mění víc entit najednou (např. potvrzení zápasu posune pavouka). Převádí entity na doménové snapshoty (`Player.snapshot`, `Match.record`). |
| `Services/` | Vše, co sahá mimo proces: síť, soubory, bundle. Každá služba je za protokolem (`AvatarProviding`, `HTTPClient`), takže testy používají mock. |
| `Features/`, `Shared/` | Obrazovky po kartách. Data čtou přes `@Query`, zapisují přes `@Environment(\.modelContext)`. `@Observable` view model jen tam, kde je stav složitější (nastavení zápasu, živý zápas). |
| `App/` | Vstupní bod, vytvoření `ModelContainer`, kořenová navigace, DEBUG seed dat. |

### Proč snapshoty

Algoritmy nepracují přímo se SwiftData objekty. Ty jsou vázané na `MainActor` a `ModelContext`, takže by se špatně testovaly. Místo toho dostávají jednoduché hodnoty:

```mermaid
flowchart LR
    P["Player (@Model)"] -- ".snapshot" --> PS["PlayerSnapshot"]
    Mt["Match + Goal (@Model)"] -- ".record" --> MR["MatchRecord / GoalRecord"]
    T["Tournament.bracketData (JSON)"] -- "decode" --> BS["BracketState"]

    PS --> TB["TeamBalancer"]
    MR --> SC["StatsCalculator"]
    MR --> CC["ChemistryCalculator"]
    BS --> BE["BracketEngine"]
    BE -- "nový stav" --> T
```

Výsledky výpočtů se neukládají (statistiky, chemie, síla týmů). Výjimkou je stav pavouka: ten se po každé změně zakóduje zpět do `Tournament.bracketData`.

## Navigace

```mermaid
flowchart TB
    root{"RootView<br/>existuje UserAccount?"}
    root -- ne --> onb["OnboardingView<br/>jméno, fotka, propojení s hráčem"]
    onb -- "uloží účet" --> root
    root -- ano --> tabs["MainTabView"]

    tabs --> t1["Zápasy"]
    tabs --> t2["Turnaj"]
    tabs --> t3["Statistiky"]
    tabs --> t4["Soupiska"]
    tabs --> t5["Více"]

    t1 --> pick["Výběr hráčů"] --> setup["Rozdělení do týmů"] --> live["Živý zápas"] --> sum["Souhrn"]
    t1 --> sum
    t2 --> tsetup["Nový turnaj"] --> tdetail["Detail turnaje + pavouk"]
    tdetail --> live
    t3 --> prof["Profil hráče"]
    t4 --> prof
    t4 --> edit["Úprava hráče"]
    t5 --> rules["Pravidla a tipy"]
    t5 --> game["Minihra"]
    t5 --> settings["Nastavení"]
```

`RootView` sleduje entitu `UserAccount` přes `@Query`. Jakmile ji onboarding vytvoří, zobrazí se karty. Po „Smazat všechna data“ účet zmizí a aplikace se sama vrátí na onboarding.

## Klíčové toky

### Životní cyklus zápasu

```mermaid
stateDiagram-v2
    [*] --> live: Začít zápas
    live --> live: gól / úprava / undo / stopky
    live --> finished: Ukončit
    finished --> live: Pokračovat v zápase
    finished --> confirmed: Uložit do statistik
    finished --> [*]: Zahodit zápas
    confirmed --> [*]: Smazat zápas
```

- **`live`**: probíhá hra. Každá změna (gól, stopky) se hned uloží (`LiveMatchModel.save()`), takže zápas přežije i násilné ukončení aplikace. Čas se neukládá každou sekundu. Ukládá se `accumulatedSeconds` a `runningSince` a aktuální čas se dopočítá (`MatchClock`).
- **`finished`**: hra skončila, stopky stojí, zápas čeká na potvrzení. V tomhle stavu se do statistik nepočítá.
- **`confirmed`**: „Uložit do statistik“. Jen tyto zápasy vstupují do `StatsCalculator` a `ChemistryCalculator`.

Přechody řídí `MatchLifecycle` (`finish`, `reopen`, `confirm`, `discard`).

### Zápas v turnaji

Živý zápas je pro přátelák i turnaj stejný (`LiveMatchView`). Turnajový zápas je obyčejný `Match` s vyplněnými poli `tournamentID`, `bracketMatchID` a `tournamentTeamIDs`.

```mermaid
sequenceDiagram
    actor O as Organizátor
    participant TD as TournamentDetailView
    participant TP as TournamentProgress
    participant BE as BracketEngine
    participant DB as SwiftData
    participant LV as LiveMatchView
    participant ML as MatchLifecycle

    O->>TD: Hrát (zápas pavouka)
    TD->>TP: startMatch(bracketMatchID)
    TP->>BE: start(bracketMatchID, matchID)
    BE-->>TP: BracketState s matchID
    TP->>DB: insert Match (live), uložit bracketData
    TD->>LV: otevře zápas
    O->>LV: góly, Ukončit
    LV->>ML: finish → finished
    O->>LV: Uložit a posunout pavouka
    LV->>ML: confirm
    ML->>DB: status = confirmed
    ML->>TP: applyResult(match)
    TP->>BE: recordResult(vítěz)
    BE-->>TP: vítěz postoupil, poražený semifinalista do boje o 3. místo
    TP->>DB: uložit bracketData, případně turnaj = finished
    LV-->>TD: návrat na pavouka
```

Remíza: turnajový zápas nejde potvrdit, dokud organizátor nevybere postupující tým (`winnerOverrideIndex`, třeba po nájezdech). Ve statistikách se zápas dál počítá jako remíza.

### Mazání dat

| Akce | Chování |
|---|---|
| Smazat hráče | Jen pokud nehrál žádný zápas (`PlayerDeletionPolicy`), jinak archivace, aby statistiky zůstaly úplné. |
| Zahodit / smazat zápas | Ze souhrnu zápasu. Smaže zápas i góly (cascade), uložený zápas tím zmizí i ze statistik. U nepotvrzeného turnajového zápasu uvolní slot v pavouku (`TournamentProgress.unlink`). |
| Smazat turnaj | Smaže turnaj a jeho nepotvrzené zápasy. Potvrzené zůstanou ve statistikách. |
| Smazat všechna data | `DataReset`: smaže všechny entity po jedné (dávkové mazání SwiftData selhává na vztahu Goal ↔ Match), předvolby v UserDefaults, cache avatarů na disku i v paměti. |

## Souběh (Swift 6)

- UI, `ModelContext` a všechny operace nad entitami běží na `MainActor` (`MatchLifecycle`, `TournamentProgress`, `LiveMatchModel` jsou `@MainActor`).
- Doménové typy jsou `Sendable` hodnoty, takže je jde bezpečně předávat mezi vlákny. Vyvažování týmů (300 restartů lokálního prohledávání) proto `TeamSetupModel` spouští mimo hlavní vlákno přes `Task.detached` a na `MainActor` vrací jen výsledek.
- Síť a disk obsluhují `actor`y: `AvatarRepository` (sdílí rozběhnutá stahování), `AvatarRequestQueue` (řadí požadavky a hlídá limit API) a `AvatarCache` (soubory). `AvatarImageMemo` drží dekódované obrázky na `MainActor`, aby řádky seznamů vykreslily známý avatar hned.

## Testování

Testy jsou ve `FlorbalOrganizerTests/` (Swift Testing, `@Test`, `#expect`):

- **Doména**: vyvažování týmů (brankáři, velikosti, determinismus se seedem, „Zamíchat“), pavouk (volné losy, postup, 3. místo, oprava výsledku), statistiky, chemie, stopky, minihra, české tvary slov.
- **Modely**: SwiftData v paměti (`AppSchema.makeContainer(inMemory: true)`), například životní cyklus zápasu, turnaj, ukázková data, mazání dat a účet.
- **Služby**: DiceBear s `MockHTTPClient` (URL, retry po 429, cache, chyby) a dekódování `rules.json`.

## Struktura projektu

```
project.yml                  XcodeGen konfigurace (app + test target)
FlorbalOrganizer/
  App/                       vstupní bod, RootView, karty, DEBUG seed
  Domain/                    algoritmy a hodnotové typy
  Models/                    SwiftData entity a operace nad nimi
  Services/                  DiceBear, cache, HTTP, rules.json, zmenšení fotek
  Features/<Obrazovka>/      UI podle karet
  Shared/                    sdílené SwiftUI komponenty
  Resources/                 Assets.xcassets, rules.json
FlorbalOrganizerTests/       unit testy
scripts/                     generátor ikony aplikace
docs/                        dokumentace a screenshoty
```
