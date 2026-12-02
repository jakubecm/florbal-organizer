# Datový model

Data se ukládají lokálně přes SwiftData do souboru `Library/Application Support/default.store` v kontejneru aplikace. Schéma je na jednom místě v `Models/AppSchema.swift`: `Player`, `UserAccount`, `Match`, `Goal`, `Tournament`.

Zpět na [Architekturu](architektura.md).

## Hlavní zásady

1. **Odkazy přes UUID, ne relace.** Zápasy, góly a turnaje odkazují na hráče a týmy jen jejich `id`. Jediná SwiftData relace je `Match` → `Goal` (cascade). Díky tomu:
   - výpočty pracují s čistými hodnotami,
   - archivace nebo úprava hráče nerozbije historii zápasů,
   - smazaný hráč se v historii zobrazí jako „Smazaný hráč“ a nic nespadne.
2. **Statistiky se neukládají.** Góly, asistence, body, výhry ani chemie nemají v databázi žádné pole. Vždy se znovu spočítají z událostí (`Goal`) v zápasech se stavem `confirmed`. Oprava gólu se tak okamžitě promítne všude.
3. **Odvozené hodnoty se počítají za běhu.** Skóre zápasu (počet gólů týmu), síla týmu (součet schopností), aktuální čas stopek.

## ER diagram

Plná čára je SwiftData relace, přerušovaná je odkaz přes UUID (bez cizího klíče v databázi).

```mermaid
erDiagram
    UserAccount {
        String name
        Data photoData "volitelné, externí úložiště"
        UUID linkedPlayerID "volitelný odkaz na Player"
        Date createdAt
    }
    Player {
        UUID id PK
        String name
        Data photoData "volitelné"
        String avatarStyle "notionists, lorelei, …"
        String avatarSeed "výchozí = id"
        String avatarLookRaw "random / masculine / feminine"
        String roleRaw "field / goalie / both"
        Dictionary skillValues "klíč Skill.rawValue → 0…5"
        Bool isArchived
        Date createdAt
    }
    Match {
        UUID id PK
        Date createdAt
        String statusRaw "live / finished / confirmed"
        StringArray teamNames
        StringArray teamColorHexes
        ParticipantArray participants "playerID, teamIndex, isGoalie"
        Double accumulatedSeconds
        Date runningSince "nil = stopky stojí"
        Date confirmedAt
        UUID tournamentID "jen turnajový zápas"
        UUID bracketMatchID
        UUIDArray tournamentTeamIDs
        Int winnerOverrideIndex "postupující po remíze"
    }
    Goal {
        UUID id PK
        Int teamIndex "0 nebo 1"
        UUID scorerID "volitelné"
        UUID assistID "volitelné"
        Int minute
        Date createdAt
    }
    Tournament {
        UUID id PK
        String name
        Date createdAt
        String statusRaw "active / finished"
        TeamArray teams "TournamentTeam jako Codable"
        Data bracketData "BracketState jako JSON"
        UUID winnerTeamID
        Date finishedAt
    }

    Match ||--o{ Goal : "goals (cascade)"
    UserAccount |o..o| Player : "linkedPlayerID"
    Match }o..o{ Player : "participants[].playerID"
    Goal }o..o| Player : "scorerID, assistID"
    Tournament |o..o{ Match : "Match.tournamentID"
    Tournament }o..o{ Player : "teams[].playerIDs"
```

## Entity

### Player – hráč soupisky

| Pole | Typ | Popis |
|---|---|---|
| `id` | `UUID` (unique) | Stabilní identita, na kterou odkazují zápasy a góly. |
| `name` | `String` | Celé jméno. |
| `photoData` | `Data?` | Vlastní fotka jako JPEG zmenšený na max. 512 px (`ImageDownscaler`). Má přednost před avatarem. |
| `avatarStyle` | `String` | Styl DiceBear (`AvatarStyle`), výchozí `notionists`. |
| `avatarSeed` | `String` | Seed pro DiceBear. Výchozí je `id`, „Přegenerovat“ ho nahradí novým UUID. |
| `avatarLookRaw` | `String` | `AvatarLook`: vzhled avataru Muž / Žena / Náhodně. Ovlivňuje jen kresbu (vlasy, vousy), nikde jinde se nepoužívá. Pole má výchozí hodnotu `random`, takže úložiště z dřívějších verzí se převede samo (lehká migrace SwiftData). |
| `roleRaw` | `String` | `PlayerRole`: `field` (pole), `goalie` (brankář), `both` (pole i brána). |
| `skillValues` | `[String: Int]` | Hodnocení schopností 0–5, klíčem je `Skill.rawValue` (`shooting`, `passing`, `technique`, `speed`). |
| `isArchived` | `Bool` | Archivovaný hráč se nenabízí do nových zápasů, ale zůstává ve statistikách. |

**Rozšiřitelnost schopností:** nová schopnost je jen nový `case` v `Skill`. Ve slovníku chybějící klíč znamená 0, takže není potřeba migrace a stávající hráči fungují dál.

**Mazání:** hráče, který se účastnil nějakého zápasu, nelze smazat, jen archivovat (`PlayerDeletionPolicy`).

### UserAccount – lokální účet organizátora

Nejvýš jeden záznam. To, jestli existuje, rozhoduje o zobrazení onboardingu. `linkedPlayerID` volitelně propojuje organizátora s jeho hráčem na soupisce (v nastavení „Na soupisce jako …“, na soupisce odznak „Já“).

### Match – zápas

| Pole | Popis |
|---|---|
| `statusRaw` | `MatchStatus`: `live` → `finished` → `confirmed`, viz [životní cyklus](architektura.md#životní-cyklus-zápasu). |
| `teamNames`, `teamColorHexes` | Názvy a barvy dvou týmů zkopírované při založení. Pozdější změna výchozích názvů v nastavení historii nepřepíše. |
| `participants` | Pole `MatchParticipant { playerID, teamIndex, isGoalie }`, uložené jako Codable atribut. Určuje sestavy. |
| `accumulatedSeconds`, `runningSince` | Stav stopek. Uplynulý čas = `accumulatedSeconds + (teď − runningSince)`, pokud stopky běží. Přežije restart aplikace bez ukládání každou sekundu. |
| `goals` | Relace na `Goal`, smazání zápasu smaže i góly. |
| `tournamentID`, `bracketMatchID`, `tournamentTeamIDs` | Vyplněné jen u turnajového zápasu. Spojují zápas s políčkem pavouka a s týmy turnaje (index 0/1 → `TournamentTeam.id`). |
| `winnerOverrideIndex` | Tým vybraný k postupu po remíze v turnaji. Ve statistikách zůstává remíza. |

### Goal – gól

Událost, ze které se počítá všechno ostatní. `teamIndex` říká, který tým skóroval. Střelec i asistent jsou volitelní („Neznámý střelec“). Při uložení se ověří, že patří do týmu, který skóroval, že asistent není zároveň střelec a že asistence bez střelce se zahodí (`GoalDraft.normalized`). `minute` se předvyplní ze stopek a jde upravit.

### Tournament – turnaj

| Pole | Popis |
|---|---|
| `teams` | Pole `TournamentTeam { id, name, colorHex, playerIDs, goalieID }`. Loga se generují z DiceBear stylu `shapes` se seedem `id`. |
| `bracketData` | `BracketState` zakódovaný jako JSON. Ukládá se jako `Data`, protože hluboce vnořené Codable atributy SwiftData nesnáší dobře. Přístup přes vypočtenou vlastnost `bracket`. |
| `statusRaw` | `active` / `finished`. Po finále (a případném zápase o 3. místo) se doplní `winnerTeamID` a `finishedAt`. |

#### Struktura `BracketState`

```mermaid
classDiagram
    class BracketState {
        rounds: [[BracketMatch]]
        thirdPlace: BracketMatch?
        teamCount: Int
        champion: UUID?
        runnerUp: UUID?
        playableMatches: [BracketMatch]
    }
    class BracketMatch {
        id: UUID
        round: Int
        slot: Int
        homeTeamID: UUID?
        awayTeamID: UUID?
        winnerTeamID: UUID?
        isBye: Bool
        matchID: UUID?
        isThirdPlace: Bool
    }
    BracketState "1" *-- "many" BracketMatch
```

`matchID` spojuje políčko pavouka s odehraným `Match`. Políčko s vyplněným `matchID` už nejde spustit podruhé a výsledek předchozího kola se pak nedá změnit.

## Doménové snapshoty

Algoritmy v `Domain/` dostávají místo entit hodnotové kopie (`Models/Snapshots.swift`):

| Snapshot | Zdroj | Použití |
|---|---|---|
| `PlayerSnapshot { id, name, role, skills }` | `Player.snapshot` | `TeamBalancer`, síla týmů |
| `BalancedTeam { goalie, fieldPlayers }` | výstup balanceru | nastavení zápasu a turnaje → `Match(teams:…)`, `TournamentTeam.make` |
| `MatchRecord { participants, goals, teamCount, advancingTeamOverride }` | `Match.record` | `StatsCalculator`, `ChemistryCalculator`, souhrn zápasu |
| `GoalRecord { teamIndex, scorerID, assistID, minute }` | `Goal` | součást `MatchRecord` |
| `MatchClock { accumulatedSeconds, runningSince }` | `Match.clock` | stopky, minuta gólu |

## Data mimo SwiftData

| Kde | Klíč / cesta | Obsah |
|---|---|---|
| UserDefaults | `team0Name`, `team1Name`, `team0Color`, `team1Color` | Výchozí názvy a barvy týmů pro nový zápas (Žlutí `#F5C518`, Barevní `#7B3FE4`). |
| UserDefaults | `stats.hideArchived` | Přepínač „Skrýt archivované“ ve statistikách. |
| UserDefaults | `minigame.best` | Nejlepší skóre minihry. |
| Soubory | `Application Support/Avatars/<styl>-<seed>-256.png` | Cache avatarů a log, viz [Avatary a DiceBear API](avatary-a-api.md). |
| Bundle | `rules.json` | Pravidla a tipy (kategorie → položky) a odkazy na oficiální pravidla. Jen pro čtení. |

## Ukázková data

`Nastavení → Načíst ukázková data` (`SampleDataLoader` + `SampleDataFactory`) přidá 14 smyšlených hráčů s různými rolemi, schopnostmi a vzhledem avataru podle jména a 6 potvrzených zápasů s góly. Generují se deterministicky z injektovaného `RandomNumberGenerator`. V DEBUG buildu je jde načíst i spouštěcím argumentem `-seedDebugRoster`, který založí i účet. Funguje to jen do prázdného úložiště.
