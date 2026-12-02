# Florbal Organizer

iOS aplikace pro organizátora amatérského florbalu. Vede soupisku hráčů, rozdělí je do vyrovnaných týmů, zapisuje góly a asistence přímo během zápasu, počítá statistiky a chemii hráčů a zvládne i vyřazovací turnaj. Všechna data zůstávají v zařízení – aplikace nemá žádný backend ani účet v cloudu.

<p>
  <img src="docs/screenshots/05-teams-light.png" width="200" alt="Vyrovnané týmy">
  <img src="docs/screenshots/06-live-dark.png" width="200" alt="Živý zápas">
  <img src="docs/screenshots/08-tournament-light.png" width="200" alt="Turnajový pavouk">
  <img src="docs/screenshots/03-stats-dark.png" width="200" alt="Statistiky">
</p>

## Funkce

- **Soupiska** – hráči s fotkou nebo generovaným avatarem, rolí (pole / brankář / oboje) a hodnocením schopností 0–5 (střela, přihrávka, technika, rychlost). Hráče s odehraným zápasem nelze smazat, jen archivovat.
- **Vyrovnané týmy** – rozdělení vybraných hráčů do 2 a více týmů: brankáři po jednom do každého týmu, velikosti týmů se liší nejvýš o 1, minimalizuje se rozdíl celkové síly i jednotlivých schopností. „Zamíchat“ nabídne jiné, stejně vyrovnané rozdělení; hráče jde ručně přesouvat.
- **Živý zápas** – velké skóre, stopky s pauzou, gól jedním klepnutím, volitelně střelec, asistent a minuta, úprava a mazání gólů, vrácení posledního gólu. Displej během zápasu nezhasíná a rozehraný zápas přežije i ukončení aplikace.
- **Souhrn a statistiky** – po zápase souhrn a „Uložit do statistik“. Tabulka s kanadským bodováním (Z, G, A, B, B/Z) řaditelná podle libovolného sloupce. Statistiky se nikdy neukládají, vždy se počítají z gólů v potvrzených zápasech.
- **Profil hráče** – osobní statistiky a chemie: kdo hráči nejčastěji nahrává, komu nahrává on a s kým má nejvyšší procento výher.
- **Turnaj** – rozdělení do N týmů s vlastními názvy, barvami a logy, vyřazovací pavouk s volnými losy, volitelný zápas o 3. místo, při remíze výběr postupujícího, historie turnajů.
- **Pravidla a tipy** – vlastní shrnutí pravidel a rady k technice, střelbě, přihrávkám, taktice a chytání (`rules.json`) s odkazy na oficiální pravidla.
- **Minihra** – žonglování s míčkem na hokejce (SpriteKit), každých 5 dotyků roste obtížnost, ukládá se nejlepší skóre.
- **Nastavení** – výchozí názvy a barvy týmů, úprava účtu, ukázková data, smazání všech dat, atribuce.

Celé UI je česky a podporuje světlý i tmavý režim.

## Snímky obrazovky

| | Světlý režim | Tmavý režim |
|---|---|---|
| Zápasy | <img src="docs/screenshots/01-matches-light.png" width="220"> | <img src="docs/screenshots/01-matches-dark.png" width="220"> |
| Soupiska | <img src="docs/screenshots/02-roster-light.png" width="220"> | <img src="docs/screenshots/02-roster-dark.png" width="220"> |
| Statistiky | <img src="docs/screenshots/03-stats-light.png" width="220"> | <img src="docs/screenshots/03-stats-dark.png" width="220"> |
| Profil hráče | <img src="docs/screenshots/04-profile-light.png" width="220"> | <img src="docs/screenshots/04-profile-dark.png" width="220"> |
| Vyrovnané týmy | <img src="docs/screenshots/05-teams-light.png" width="220"> | <img src="docs/screenshots/05-teams-dark.png" width="220"> |
| Živý zápas | <img src="docs/screenshots/06-live-light.png" width="220"> | <img src="docs/screenshots/06-live-dark.png" width="220"> |
| Zápis gólu | <img src="docs/screenshots/07-goal-light.png" width="220"> | <img src="docs/screenshots/07-goal-dark.png" width="220"> |
| Turnaj | <img src="docs/screenshots/08-tournament-light.png" width="220"> | <img src="docs/screenshots/08-tournament-dark.png" width="220"> |
| Pravidla a tipy | <img src="docs/screenshots/09-rules-light.png" width="220"> | <img src="docs/screenshots/09-rules-dark.png" width="220"> |
| Minihra | <img src="docs/screenshots/10-minigame-light.png" width="220"> | <img src="docs/screenshots/10-minigame-dark.png" width="220"> |

## Požadavky

- macOS s **Xcode 27** (Swift 6, iOS SDK 27)
- iPhone nebo simulátor s **iOS 27.0+** (aplikace je jen pro iPhone, na výšku)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) – Xcode projekt se generuje z `project.yml` a není v repozitáři
- Internet je potřeba jen pro první stažení avatarů; pak fungují offline

Žádné knihovny třetích stran.

## Spuštění

```bash
brew install xcodegen
```

```bash
git clone https://github.com/jakubecm/florbal-organizer.git && cd florbal-organizer
```

```bash
xcodegen generate && open FlorbalOrganizer.xcodeproj
```

V Xcode vyber schéma **FlorbalOrganizer**, simulátor iPhonu a spusť (⌘R). Po prvním spuštění se vytvoří lokální účet; v **Více → Nastavení → Načíst ukázková data** přibude 14 smyšlených hráčů a několik odehraných zápasů.

Testy (Swift Testing) z příkazové řádky:

```bash
xcodebuild test -project FlorbalOrganizer.xcodeproj -scheme FlorbalOrganizer -destination 'platform=iOS Simulator,name=iPhone 18 Pro'
```

Po přidání nebo odebrání souborů je potřeba znovu spustit `xcodegen generate`.

## Architektura

SwiftUI + SwiftData, bez backendu.

| Vrstva | Obsah |
|---|---|
| `Domain/` | Čistá logika bez UI a persistence: vyvažování týmů (`TeamBalancer`), pavouk (`BracketEngine`), statistiky a chemie, stopky, pravidla minihry. Náhoda přes injektovaný `RandomNumberGenerator`. |
| `Models/` | SwiftData modely (`Player`, `Match`, `Goal`, `Tournament`, `UserAccount`) a převod na hodnotové snapshoty pro doménu. Hráči jsou v zápasech odkazovaní přes UUID. |
| `Services/` | DiceBear API, fronta požadavků s retry při HTTP 429, cache avatarů v Application Support, načítání `rules.json`. Vše za protokoly kvůli testům. |
| `Features/`, `Shared/` | Obrazovky podle karet a sdílené komponenty. |

Doménová logika a služby jsou pokryté unit testy ve `FlorbalOrganizerTests/`. Podrobný plán a rozhodnutí jsou v [PLAN.md](PLAN.md).

Podrobná dokumentace se schématy je ve složce [docs/](docs/README.md): [architektura](docs/architektura.md), [datový model](docs/datovy-model.md), [avatary a DiceBear API](docs/avatary-a-api.md) a [algoritmy](docs/algoritmy.md).

Ikona aplikace se generuje skriptem `swift scripts/generate-app-icon.swift`.

## Atribuce

Avatary hráčů a loga týmů generuje služba [DiceBear](https://www.dicebear.com) (HTTP API 11.x). Použité styly:

- Notionists – remix „Notionists“ od Zoish (CC0 1.0)
- Lorelei – remix „Lorelei“ od Lisa Wischofsky (CC0 1.0)
- Open Peeps – remix „Open Peeps“ od Pablo Stanley (CC0 1.0)
- Thumbs, Pixel Art, Shapes – DiceBear (CC0 1.0)

Licence stylů: <https://www.dicebear.com/licenses/>

Texty v sekci Pravidla a tipy jsou vlastní zjednodušené shrnutí. Platná pravidla vydávají [Český florbal](https://www.ceskyflorbal.cz/document/?root=31) a [IFF](https://inside.floorball.sport/governance/rules-of-the-game/).

Jména hráčů v ukázkových datech jsou smyšlená.
