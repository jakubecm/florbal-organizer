# CLAUDE.md – Florbal Organizer

Lokální iOS aplikace pro organizátora amatérského florbalu. **Kompletní plán, datový model, algoritmy a checklist jsou v [PLAN.md](PLAN.md)** – před prací si ho přečti, pokračuj podle prvního nezaškrtnutého kroku a po dokončení kroku ho zaškrtni (součást commitu).

## Prostředí
- Xcode 27.2, Swift 6 (strict concurrency), iOS deployment target 27.0, jen iPhone, portrait.
- Projekt se generuje XcodeGenem z `project.yml`. `.xcodeproj` je v `.gitignore` – nikdy ho needituj ručně, po změně souborů/targetů spusť `xcodegen generate`.
- Simulátor: **iPhone 18 Pro** (`549F8202-A996-41DB-85CE-B366668980BA`, iOS 27.2).

## Příkazy
```bash
xcodegen generate
xcodebuild test -project FlorbalOrganizer.xcodeproj -scheme FlorbalOrganizer -destination 'platform=iOS Simulator,id=549F8202-A996-41DB-85CE-B366668980BA' -derivedDataPath build/DerivedData 2>&1 | grep -E "error:|✘|Test run|TEST (SUCCEEDED|FAILED)"
```
(`test` zahrnuje build; s `-quiet` xcodebuild výsledek testů nevypíše, proto grep. Grep skrývá varování – před commitem je zkontroluj přes `grep -E "warning:"`.)
Postavená aplikace pro spuštění v simulátoru: `build/DerivedData/Build/Products/Debug-iphonesimulator/FlorbalOrganizer.app` (`build/` je v `.gitignore`).
UI kontroluj v simulátoru (launch + screenshot), u nových obrazovek ve světlém i tmavém režimu.
Rychlá testovací data v DEBUG buildu – účet + ukázková data (14 hráčů, 6 zápasů), jen do prázdného úložiště; `xcodebuild test` data smaže, případně `simctl uninstall`:
```bash
xcrun simctl install 549F8202-A996-41DB-85CE-B366668980BA build/DerivedData/Build/Products/Debug-iphonesimulator/FlorbalOrganizer.app
xcrun simctl launch 549F8202-A996-41DB-85CE-B366668980BA cz.florbalorganizer.FlorbalOrganizer -seedDebugRoster
```
Homebrew byl opraven (přepnut z `master` na `main`), XcodeGen 2.49.0 je nainstalovaný.

## Architektura a pravidla
- SwiftUI + SwiftData, žádný backend, **žádné knihovny třetích stran** (bez domluvy).
- Vrstvy: `Domain/` (čisté Swift typy, `Sendable`, **bez importu SwiftUI/SwiftData/UIKit**) → `Models/` (SwiftData `@Model` + adaptéry na snapshoty) → `Services/` (síť, cache, soubory, za protokoly) → `Features/` (UI) + `Shared/`.
- Logika (vyvažování týmů, pavouk, statistiky, chemie) patří do `Domain/` a má unit testy (Swift Testing, `import Testing`, `@Test`, `#expect`).
- Náhodnost vždy přes injektovaný `RandomNumberGenerator` (v testech seedovaný).
- Hráče a týmy v zápasech/gólech odkazuj přes **UUID**, ne přes SwiftData relace.
- **Statistiky se nikdy neukládají** – počítají se z událostí (`Goal`) v zápasech se statusem `confirmed`.
- Hráče s odehraným zápasem nemaž, jen archivuj.
- Síť jen DiceBear (`https://api.dicebear.com/11.x/<style>/png`), seed = stabilní ID hráče/týmu, cache v Application Support, při 429 retry s backoffem, fallback iniciály.
- `@Observable` view modely jen pro složitější stav (nastavení zápasu, živý zápas); jinak `@Query` a `@Environment(\.modelContext)`.
- Podpora světlého i tmavého režimu – používej sémantické barvy, žádné natvrdo bílé/černé pozadí.

## Jazyk
- **UI česky** (texty přímo v kódu), **kód, komentáře a commit zprávy anglicky**.

## Git
- Větev `main`, repo `florbal-organizer` (public, přes `gh`).
- Conventional Commits: `feat:`, `fix:`, `docs:`, `refactor:`, `test:`, `chore:`, `style:`.
- Každá feature = samostatný commit (klidně víc menších), nikdy celý projekt najednou.
- **Před každým commitem musí projít build i testy.** Po dokončení každé feature `git push`.

## Náročné kroky
Kroky v PLAN.md označené ⚠️ (vyvažování týmů, živý zápas, turnajový pavouk) jsou algoritmicky/architektonicky citlivé – implementuj je pečlivě podle specifikace v PLAN.md a pokryj testy uvedené tamtéž.
