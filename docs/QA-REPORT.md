# QA report – Florbal Organizer

Testováno 2. 12. 2026 v simulátoru iPhone 18 Pro (iOS 27.2), Debug build z commitu `e62f558`. Postup podle `QA.md`. Kód se neměnil, nic se necommitovalo. Před začátkem prošlo 158 unit testů.

Screenshoty a logy jsou v [`docs/qa/`](qa/).

## Shrnutí

| Výsledek | Počet |
|---|---|
| OK | 38 |
| CHYBA | 11 |
| PÁD | 2 |
| JINÉ (omezení, ověřit záměr, nepotvrzené riziko) | 7 |
| Neprovedeno | 3 |
| **Celkem** | **61** |

K tomu 11 dalších nálezů mimo zadání (sekce X na konci).

### 3 nejvážnější nálezy

1. **D6 – PÁD při snížení počtu týmů v nastavení turnaje.** Stačí po dokončeném vyvážení jednou klepnout na „−“ u Počtu týmů. Pád je deterministický, reprodukovaný dvakrát. `Fatal error: Index out of range` v `TeamSplitEditor.warnings` (`TeamSplitEditor.swift:67`): `names` už má nový (menší) počet, ale `model.teams` ještě starý. Crash report: [`qa/D6-crash.ips`](qa/D6-crash.ips).
2. **A4 – PÁD při „Smazat všechna data“, když je na jiné kartě otevřený detail turnaje.** `TournamentDetailView.teams` (řádek 183) čte `Tournament.teams` smazaného objektu. Data se smažou, ale aplikace spadne. Crash report: [`qa/A4-crash.ips`](qa/A4-crash.ips).
3. **B1 – Ztráta dat po zabití aplikace.** Nový hráč uložený 1 s před `simctl terminate` po restartu chybí. Autosave SwiftData zapsal změnu do databáze až po 5–10 s. Týká se všech obrazovek bez explicitního `save()`: soupiska, úprava hráče, archivace.

Další vážné: **A5** (dvojí klepnutí vytvoří 2 zápasy nebo 2 turnaje), **C3** (smazání hráče z rozehraného turnaje), **D1** (zápas proti prázdnému týmu jde spustit i uložit do statistik), **F7** (osiřelé turnajové zápasy nejdou smazat).

### Teoretické chyby od Milana

| Hypotéza | Výsledek |
|---|---|
| Smazání hráče v turnaji | **Potvrzeno** (C3) |
| Prázdný tým jde spustit | **Potvrzeno** (D1) |
| Stejná fotka se znovu nenastaví | **Potvrzeno** (C1) |
| Osiřelé turnajové zápasy nejdou smazat | **Potvrzeno** (F7) |
| „o 6 hráče“, „Počítá se 2 uložené zápasy“ | **Potvrzeno** (D2 v simulátoru, G2 v kódu) |
| Pád při mazání zobrazeného turnaje nebo zápasu | **Vyvráceno** pro mazání přímo z detailu (A1, A2). **Potvrzeno** pro jiný scénář: detail otevřený na jiné kartě při „Smazat všechna data“ (A4) |
| Dvojí klepnutí na „Začít zápas“ / „Vytvořit turnaj“ | **Potvrzeno** (A5) |
| Zabití aplikace hned po úpravě soupisky | **Potvrzeno** (B1) |

## 1. End-to-end scénář

| ID | Výsledek | Popis | Screenshot / log |
|---|---|---|---|
| E1 | OK | Onboarding s volbou „Přidat se na soupisku“ (scénář ještě počítal se starým „To jsem já“). Milan je na soupisce se štítkem „Já“. Viz i X1. | `qa/X-avatar-muz-drdol.png` |
| E2 | OK | Alert „Přidáno 14 hráčů a 6 uložených zápasů“, v databázi 15 hráčů a 6 potvrzených zápasů. | `qa/E2-alert.png` |
| E3 | OK | Hráč s fotkou a rolí Oboje, přejmenování se propsalo. Fotka se ale načítá ~5 s bez indikátoru (viz C2, X8). | `qa/E3-photo-wait.png`, `qa/E3-renamed.png` |
| E4 | OK | 10 hráčů, 2 brankáři, síla 52 : 52. Ruční přesun ukáže „Týmy se liší o 2 hráče“. | `qa/E4-teams.png`, `qa/E4-warning.png` |
| E5 | OK | Góly po 70 s mají minutu 2, skóre i seznam sedí, lišta karet je skrytá. | `qa/E5-goal-editor.png`, `qa/E5-live.png` |
| E6 | OK | Dialog „Vrátit poslední gól (Žlutí, 2. min)?“ vrátí naposledy zadaný gól. Úprava střelce a minuty i smazání tažením fungují. Při změně střelce na dosavadního asistenta se asistence sama vynuluje. | `qa/E6-*.png` |
| E7 | OK | Po `terminate` a 30 s je zápas v „Rozehrané“, gól zůstal, čas 03:29 zahrnuje i dobu, kdy aplikace neběžela. | `qa/E7-relaunch.png`, `qa/E7-resumed.png` |
| E8 | OK | Souhrn „Zatím neuloženo“, „Pokračovat v zápase“, znovu ukončit, „Uloženo do statistik“. Pozn.: „Pokračovat“ nechá stopky stát. | `qa/E8-summary.png`, `qa/E8-saved.png` |
| E9 | OK | G a A sedí s databází (Bára 7/2, David 5/1, Marek 2/3). Řazení se druhým klepnutím otočí. Profil i chemie se otevřou. | `qa/E9-*.png` |
| E10 | OK | „5 týmů po 2 hráčích“, „3 týmy postoupí volným losem“, 3. místo se zapne samo, v „Na řadě“ je čtvrtfinále i semifinále. Viz X2 a X7. | `qa/E10-*.png` |
| E11 | OK | Vítěz postoupí a aplikace se vrátí na pavouka. U remízy „Kdo postupuje?“ a neaktivní uložení, postoupí vybraný tým. | `qa/E11-*.png`, `qa/F3-summary-00.png` |
| E12 | OK | Po finále je turnaj stále `active`, po zápase o 3. místo `finished`. Pódium 1.–3., v historii „Vítěz: Červení“. | `qa/E12-*.png` |
| E13 | OK | Kategorie pravidel se otevře, odkaz otevře v Safari pravidla Českého florbalu. Rekord v minihře zůstane i po návratu. | `qa/E13-*.png` |
| E14 | OK | Výběrový průchod tmavým režimem (statistiky, pavouk, úprava účtu, onboarding): nic nečitelného. | `qa/E14-*.png` |
| E15 | OK* | Po smazání a restartu se ukáže onboarding, databáze, avatary i předvolby (názvy týmů, filtr, rekord) jsou pryč. *Samotné smazání ale spadlo, viz A4.* | `qa/E15-*.png` |

## 2. Okrajové případy

### A. Pády při mazání zobrazených dat

| ID | Výsledek | Popis | Screenshot / log |
|---|---|---|---|
| A1 [riziko] | OK – **vyvráceno** | (a) bez zápasů, (b) s rozehraným zápasem, (c) dohraný turnaj: žádný pád, návrat na seznam. Při (b) rozehraný zápas zmizel. | `qa/A1a-after-delete.png`, `qa/A1b-detail-live.png`, `qa/A1c-after-delete.png` |
| A2 [riziko] | OK – **vyvráceno** | „Smazat zápas“ u uloženého i „Zahodit zápas“ u neuloženého: bez pádu, v databázi nezůstaly osiřelé góly. | `qa/A2-after-delete.png` |
| A3 [riziko] | OK – **vyvráceno** | Profil hráče s 0 zápasy otevřený ve Statistikách, hráč smazán na Soupisce. Bez pádu, profil zůstane jako prázdná bílá obrazovka s tlačítkem zpět. | `qa/A3-stats-after.png` |
| A4 | **PÁD** | Kroky: Turnaj → otevřít detail turnaje → Zápasy → otevřít souhrn → Více → Nastavení → Smazat všechna data → Smazat vše. Pád v `TournamentDetailView.teams` (`TournamentDetailView.swift:183`), čtení `Tournament.teams` smazaného modelu. Data se smažou, po restartu se ukáže onboarding. | `qa/A4-crash.ips`, `qa/E15-after.png` |
| A5 [riziko] | **CHYBA – potvrzeno** | Dvojí klepnutí na „Začít zápas“ vytvořilo 2 rozehrané zápasy (s odstupem 1 s), na „Vytvořit turnaj“ 2 turnaje s různým losem. Onboarding „Začít“ je v pořádku, obrazovka se hned vymění. | `qa/A5-double-start.png`, `qa/A5-double-tournament.png` |

### B. Ztráta dat po zabití aplikace

| ID | Výsledek | Popis | Screenshot / log |
|---|---|---|---|
| B1 [riziko] | **CHYBA – potvrzeno** | Nový hráč „Kill Test“, Uložit, za 1 s `terminate`, spustit: hráč v databázi ani na soupisce není. Měřením zápis po 5–10 s. Úpravu jména, archivaci a „Zrušit“ jsem zvlášť nezkoušel, používají stejný autosave. | `qa/B1-roster-after-kill.png` |
| B2 | OK | Gól se do databáze vkládá až při „Uložit“ v editoru (podle kódu), zápas po `terminate` zůstal v pořádku. | – |
| B3 | OK | Zápasy se zastavenými stopkami měly po zabití a 30 s pořád 00:00. | `qa/E7-relaunch.png` |

### C. Hráči a soupiska

| ID | Výsledek | Popis | Screenshot / log |
|---|---|---|---|
| C1 [pravděp. chyba] | **CHYBA – potvrzeno** | Po „Odebrat“ zůstane fotka v pickeru označená. První klepnutí ji odznačí, druhé zavře picker, ale fotka se nenastaví ani po 15 s. Jiná fotka se nastaví normálně. Nastavení → Můj účet má stejný kód (`AccountFormSections`). | `qa/C1-same-photo*.png`, `qa/C1-other-photo.png` |
| C2 | JINÉ – riziko | Přímo nezkoušeno. Načtení fotky ale trvá ~5 s bez indikátoru a tlačítko Uložit je po celou dobu aktivní, takže uložení v té chvíli fotku ztratí. | `qa/E3-photo-wait.png` |
| C3 [pravděp. chyba] | **CHYBA – potvrzeno** | „Tomas Test“ (bez zápasů, v turnaji) šel smazat. Dialog říká jen „Hráč zatím neodehrál žádný zápas“. V Týmech pak „? (B)“, mezi čipy střelců chybí, v sestavě je „Smazaný hráč“. | `qa/C3-*.png` |
| C4 | OK | Archivovaného hráče jde v rozehraném zápase dál vybrat (podle kódu se pracuje se všemi hráči). Ve Statistikách je šedý, dokud se nezapne filtr. | `qa/E9-*`, `qa/G3-*` |
| C5 [pravděp. chyba] | JINÉ – **potvrzeno** | Po archivaci hráče „Já“ ukazuje Můj účet „Na soupisce jako“ s prázdnou hodnotou. Uložení beze změny propojení zachová. | `qa/C5-account-archived.png` |
| C6 [ověřit záměr] | CHYBA (UX) | Čipy střelců ukazují jen křestní jméno (`firstName`). Po trojím načtení ukázkových dat jsou tři „Adam Rychlý“, rozlišit jdou jen podle avataru. Ve statistikách jsou duplicitní řádky „Bára Přesná“ bez rozlišení. | `qa/C6-picker-duplicates.png`, `qa/C6-goal-chips.png`, `qa/E14-stats-dark.png` |
| C7 | OK | „Uložit“ je neaktivní, dokud je jméno po oříznutí prázdné (kód i UI). | – |
| C8 | OK | Jména se všude berou z aktuálního `Player` (souhrn, statistiky), takže přejmenování se propíše i do historie. | `qa/E3-renamed.png` |

### D. Sestavení týmů

| ID | Výsledek | Popis | Screenshot / log |
|---|---|---|---|
| D1 [chybí kontrola] | **CHYBA – potvrzeno** | Všichni hráči do Barevných: „Začít zápas“ je aktivní a zápas se spustí. Pro Žluté nabídne jen „Bez střelce“, souhrn ukáže „Sestava (0)“ a zápas jde uložit do statistik. Turnaj s prázdným týmem nezkoušen, kód kontrolu nemá. | `qa/D1-*.png`, `qa/E-5-draw-00.png` |
| D2 [pravděp. chyba] | **CHYBA – potvrzeno** | „Týmy se liší o 6 hráče.“ (a stejně „o 8 hráče“, „o 10 hráče“). Viz i X3. | `qa/D2-warning-6.png`, `qa/D1-empty-team.png` |
| D3 [riziko] | JINÉ – nereprodukováno | U 10 hráčů míchání doběhne dřív, než jde klepnout. U 40 hráčů je seznam během výpočtu skrytý (spinner), takže ručně přesunout nejde. Riziko v kódu (výsledek `Task.detached` přepíše model) trvá, z UI se k němu ale prakticky nedostat. | `qa/D3-before.png` |
| D4 | Neprovedeno | V simulátoru nezkoušeno, pokrývají ho unit testy `TeamBalancer`. | – |
| D5 | **CHYBA** | 40 hráčů, 8 týmů: vyvažování trvá 12–16 s (Debug, simulátor). Spinner „Vyvažuji týmy…“ se ukáže a UI nezamrzne. Release build by měl být rychlejší, neměřeno. | `qa/D5-12s-still-spinning.png`, `qa/D5-done.png` |
| D6 | **PÁD** | Nastavení turnaje → počkat na vyvážení → „−“ u počtu týmů. Okamžitě `Index out of range` v `TeamSplitEditor.warnings` (`TeamSplitEditor.swift:67`). Reprodukováno s 40 hráči (8→6) i se 6 hráči (3→2). | `qa/D6-crash.ips`, `qa/D6-crash-log.txt`, `qa/D6-repro-*.png` |

### E. Živý zápas

| ID | Výsledek | Popis | Screenshot / log |
|---|---|---|---|
| E-1 [ověřit záměr] | JINÉ | Seznam gólů je v pořadí zadání (nejnovější nahoře), ne podle minuty: gól upravený na 3. minutu zůstane pod gólem z 2. minuty. | `qa/E6-swipe.png` |
| E-2 | OK | Gól bez spuštěných stopek má minutu 1. | `qa/C3-goal-chips.png` |
| E-3 | OK | Tři rozehrané zápasy najednou, každý má vlastní čas i góly. | `qa/E7-relaunch.png` |
| E-4 | OK | Bez gólů je „Vrátit“ neaktivní. Vrací se naposledy zadaný gól (kód řadí podle `createdAt`). | `qa/A5-double-start.png` |
| E-5 | OK | 0 : 0 ukazuje „Remíza“. Připočtení R +1 po uložení jsem neověřoval, pokrývají ho unit testy. | `qa/E-5-draw-00.png` |
| E-6 | JINÉ | Dlouhý název se zkrátí trojtečkou a zmenší, je čitelný. Stejnou barvu obou týmů nic nehlídá. Bílou barvu jsem nezkoušel, text na tlačítku volí kontrast podle jasu (`contrastingText`). | `qa/E-6-long-name-live.png` |

### F. Turnaj

| ID | Výsledek | Popis | Screenshot / log |
|---|---|---|---|
| F1 | OK | 4 hráči: 2 týmy, ± neaktivní, přepínač o 3. místo neaktivní s vysvětlením. | `qa/F1-four-players.png` |
| F2 | OK | Remíza, výběr Ruching, pokračovat, gól Červeným, uložit: postoupili Červení. | `qa/F2-*.png` |
| F3 | OK | 0 : 0, „Uložit a posunout pavouka“ je neaktivní do výběru. | `qa/F3-summary-00.png` |
| F4 | OK | Zahozené finále jde znovu „Hrát“. | `qa/F4-*.png` |
| F5 | OK | Dvě semifinále rozehraná naráz (obě „Pokračovat“), uložena v opačném pořadí. Zápas o 3. místo Žlutí (doma) – Fialoví (venku) sedí. | `qa/F5-*.png` |
| F6 [ověřit záměr] | JINÉ – **potvrzeno omezení** | Chybný výsledek uloženého turnajového zápasu nejde opravit. Klepnutí v pavouku otevře souhrn, menu „…“ je prázdné, góly nejdou upravit. | `qa/F6-*.png` |
| F7 [pravděp. chyba] | **CHYBA – potvrzeno** | Po smazání turnaje zůstane 5 uložených zápasů v historii. „Turnajový zápas“ má prázdné menu „…“ (nic se neotevře), smazat nejde. | `qa/F7-*.png` |
| F8 | OK | Turnaj s rozehraným finále smazán, zápas zmizel i ze Zápasů. | `qa/A1b-detail-live.png` |
| F9 | Neprovedeno | – | – |

### G. Statistiky

| ID | Výsledek | Popis | Screenshot / log |
|---|---|---|---|
| G1 | OK | Patička „Počítá se 13 uložených zápasů“ = 13 potvrzených v databázi (vč. turnajových). G a A ověřeny SQL dotazem. | `qa/A3-stats-bottom.png` |
| G2 [pravděp. chyba] | **CHYBA – potvrzeno v kódu** | `StatsView.swift:75` napíše „Počítá se 2 uložené zápasy“ (sloveso je pevně v jednotném čísle). Pro 7 a 13 je text správně. | `qa/E9-footer.png` |
| G3 | OK | „Skrýt archivované“ přežije restart. Po smazání dat je klíč pryč. | `qa/G3-*.png` |
| G4 | OK | Profil bez zápasů ukazuje prázdné stavy chemie. | `qa/X-avatar-muz-drdol.png` |

### H. Nastavení, data a vzhled

| ID | Výsledek | Popis | Screenshot / log |
|---|---|---|---|
| H1 | OK | Ukázková data načtena 3× (42 hráčů, 25 zápasů), bez pádu. Duplicitní jména nejde rozlišit (C6). | `qa/H1-second-load.png` |
| H2 | OK | Prázdný název týmu se nahradí „Barevní“. | `qa/H2-*.png` |
| H3 | **CHYBA** | Accessibility XXXL: tabulka statistik se rozpadne, sloupce se překrývají, čísla se lámou po znacích na výšku, jména se zkrátí na „Bár…“. | `qa/H3-stats-xxxl.png` |
| H4 | JINÉ | Přepnutí na pozadí uprostřed hry: bez pádu, hra ale běžela dál a skončila („Konec hry“). Kód pauzuje jen v `onDisappear`, `scenePhase` neřeší. Rekord se zapsal správně (1). | `qa/H4-after-background.png` |
| H5 | Neprovedeno | Ruční test bez sítě (volitelný). | – |

## X. Další nálezy mimo zadání

| ID | Závažnost | Popis | Screenshot |
|---|---|---|---|
| X1 | Vzhled | Avatar „Muž“ (nová funkce): Notionists vrací i drdoly. DiceBear je zřejmě vede jako `hairLength:short`. Milan a Igor Pomalý mají drdol. | `qa/X-avatar-muz-drdol.png` |
| X2 | Text | Pole pro názvy týmů (nastavení turnaje i Nastavení) mají zapnuté automatické opravy: „Rychli“ → „Ruching“, „Velmi dlouhy nazev tymu“ → „Velma slouchy mazes tummy“. Pravděpodobně i u jmen hráčů. | `qa/E10-setup-teams.png`, `qa/H2-settings-names.png` |
| X3 | Text | „Zelení nemá brankáře.“ / „Barevní nemá brankáře.“, názvy týmů jsou v množném čísle, má být „nemají“. | `qa/F5-setup.png`, `qa/H2-setup-names.png` |
| X4 | UX | List s nastavením zápasu jde zavřít přejetím dolů bez potvrzení, výběr hráčů i ruční úpravy se zahodí. | `qa/X-sheet-swipe-dismissed.png` |
| X5 | Vzhled | Potvrzovací dialogy se ukazují jako bubliny ukazující na střed obrazovky, ne na tlačítko (např. „Přidat ukázková data?“ ukazuje na řádek účtu). | `qa/E15-alert.png`, `qa/F4-discard-dialog.png` |
| X6 | Vzhled | V úpravě účtu má iniciála účtu při každém otevření jinou barvu (`@State avatarSeed = UUID()`), v Nastavení je pořád zelená. | `qa/C5-account-archived.png` |
| X7 | Text | Nápověda „Hraje se 3 + brankář na hřišti, ostatní střídají.“ se ukazuje i u týmů po 2 hráčích. | `qa/E10-setup-5.png` |
| X8 | UX | Výběr fotky nemá indikátor načítání (~5 s), uživatel neví, že se něco děje. | `qa/E3-photo-wait.png` |
| X9 | UX | Dialog smazání hráče nezmiňuje turnaj (C3) ani propojení s účtem „Já“. Po smazání propojeného hráče Nastavení korektně ukáže „bez propojení se soupiskou“. | `qa/A3-delete-dialog.png`, `qa/A3-settings-unlinked.png` |
| X10 | Vzhled | Při vzestupném řazení statistik má hráč s nejhorší hodnotou pořadí „1.“. | `qa/E9-sort-g2.png` |
| X11 | UX | Plné přejetí řádku na soupisce rovnou archivuje bez potvrzení (standard iOS, vratné). | `qa/C5-swipe.png` |

## Poznámky k testování

- Kontrola `~/Library/DiagnosticReports`: před testem 0 souborů `FlorbalOrganizer*.ips`, po testu 3. Dva jsou z D6 (20:34 a 20:35, druhý je záměrná reprodukce), jeden z A4 (20:38). Žádný jiný pád.
- Kontrola dat probíhala SQL dotazy nad `default.store` v kontejneru simulátoru.
- Během E3 se jednou uložilo zkrácené jméno „Toma“. Šlo o artefakt nástroje (uložení před dopsáním textu), napodruhé s pauzou se uložilo celé jméno.
