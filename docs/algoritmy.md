# Algoritmy

Veškerá logika je v `Domain/` jako čisté funkce nad hodnotovými typy. Náhoda jde vždy přes injektovaný `RandomNumberGenerator`, takže testy se seedovaným `SplitMix64` dávají deterministické výsledky.

Zpět na [Architekturu](architektura.md).

## Vyvažování týmů (`TeamBalancer`)

**Vstup:** vybraní hráči (`PlayerSnapshot`) a počet týmů N.
**Výstup:** N týmů (`BalancedTeam`), každý s nejvýš jedním brankářem a hráči v poli.

### Pravidla

1. **Brankáři:** nejdřív čistí brankáři (`goalie`), pak hráči „pole i brána“ (`both`), náhodně mezi rovnocennými, nejvýš jeden na tým. Brankář se do síly týmu nepočítá, do velikosti týmu ano. Nadbyteční brankáři hrají v poli podle svých polních schopností.
2. **Velikosti:** týmy se liší nejvýš o jednoho hráče (`teamSizes`). Větší jsou týmy s brankářem, aby počty hráčů v poli vyšly co nejrovněji.
3. **Cena rozdělení** (čím menší, tím vyrovnanější):

   ```
   cena = 3 · (max − min součtu všech schopností týmů)
        + Σ přes schopnosti 1 · (max − min součtu dané schopnosti)
   ```

   Celková síla váží víc, ale hlídá se i to, aby jeden tým neměl všechny střelce a druhý všechny rychlíky.

### Hledání

```mermaid
flowchart TB
    start(["balance(hráči, N)"]) --> loop{{"300× restart"}}
    loop --> g["Vyber brankáře"]
    g --> greedy["Hladový start:<br/>hráči podle síly sestupně (šum ±0,5),<br/>každý do nejslabšího týmu s volným místem"]
    greedy --> ls["Lokální prohledávání:<br/>zkus všechny výměny dvou hráčů v poli<br/>mezi různými týmy, proveď nejlepší zlepšení"]
    ls --> better{"zlepšilo se?"}
    better -- ano --> ls
    better -- ne --> pool["Lokální optimum → pool<br/>(bez duplicit podle složení týmů)"]
    pool --> loop
    loop -- hotovo --> best(["Seřaď podle ceny → nejlepší"])
```

- Součty týmů se při výměnách aktualizují přírůstkově, takže 300 restartů proběhne pro běžný počet hráčů zlomek sekundy. UI je přesto spouští mimo hlavní vlákno.
- Dvě rozdělení jsou stejná, pokud mají týmy stejné složení bez ohledu na pořadí (`canonicalKey`).
- **Zamíchat** vybere náhodně jiné rozdělení s cenou nejvýš o 1 horší než nejlepší. Pokud žádné takové není, vezme nejlevnější jiné rozdělení z poolu nebo z jedné výměny od aktuálního.
- **Ruční přesun** hráče mezi týmy nebo do brány velikosti nevynucuje. Síla se jen přepočítá a UI upozorní na tým bez brankáře nebo na rozdíl velikostí větší než 1.

Příklad z testů: čtyři hráči se silou 5, 5, 1, 1 do dvou týmů dají vždy 6 : 6.

## Turnajový pavouk (`BracketEngine`)

Vyřazovací systém pro libovolný počet týmů N ≥ 2.

1. **Velikost pavouka** P = nejbližší mocnina dvou ≥ N, **volné losy** = P − N.
2. **Nasazení:** týmy se náhodně zamíchají (jsou už vyvážené) a rozmístí standardním pořadím seedů. Pro P = 8 je to `[1, 8, 4, 5, 2, 7, 3, 6]`. Volné losy tak dostanou nejvýše nasazení a dva volné losy se nikdy nepotkají.
3. **Volný los:** tým bez soupeře rovnou postoupí, zápas se nehraje.
4. **Postup:** vítěz zápasu `(kolo, pozice)` jde do `(kolo + 1, pozice / 2)`. Při sudé pozici je doma, při liché venku.
5. **O 3. místo:** jen při N ≥ 4. Poražení semifinalisté se do něj zapíšou automaticky a hraje se před finále.
6. **Konec:** po finále (a případném zápase o 3. místo) je turnaj hotový a zná vítěze, druhé i třetí místo.

```mermaid
flowchart LR
    subgraph QF["Čtvrtfinále"]
        a["Modří — volný los"]
        b["Zelení — Fialoví"]
        c["Červení — volný los"]
        d["Žlutí — volný los"]
    end
    subgraph SF["Semifinále"]
        e["Modří — vítěz Z/F"]
        f["Červení — Žlutí"]
    end
    subgraph F["Finále"]
        g["vítěz — vítěz"]
    end
    third["O 3. místo<br/>poražení semifinalisté"]
    a --> e
    b --> e
    c --> f
    d --> f
    e --> g
    f --> g
    e -. poražený .-> third
    f -. poražený .-> third
```

*(5 týmů: P = 8, tedy 3 volné losy.)*

**Ochrana konzistence:**

- Zápas jde spustit, jen když zná oba soupeře, a jen jednou (`notReady`, `alreadyStarted`).
- Výsledek jde opravit, dokud navazující zápas nezačal. Pak by oprava rozbila pavouka (`followingMatchStarted`).
- Remíza v turnajovém zápase se nedá potvrdit, dokud organizátor nevybere postupujícího.

## Statistiky (`StatsCalculator`)

Počítají se znovu při každém zobrazení ze všech zápasů se stavem `confirmed`:

| Sloupec | Výpočet |
|---|---|
| Z | počet zápasů, ve kterých byl hráč v sestavě |
| V / R / P | výhra / remíza / prohra jeho týmu (remíza v turnaji zůstává remízou) |
| G | góly, kde je `scorerID` hráč |
| A | góly, kde je `assistID` hráč |
| B | G + A (kanadské bodování) |
| B/Z | body na zápas, 0 při 0 zápasech |

Výchozí řazení je podle bodů sestupně. Klepnutím na hlavičku jde řadit podle libovolného sloupce. Shody rozhoduje: body ↓, góly ↓, jméno (česká abeceda). Archivované hráče jde skrýt.

## Chemie hráčů (`ChemistryCalculator`)

V profilu hráče, ze stejných potvrzených zápasů:

- **Kdo nahrává na góly:** nejčastější asistenti na góly hráče (top 3).
- **Komu nahrává:** nejčastější střelci po jeho asistenci.
- **Nejlepší spoluhráči:** procento výher se spoluhráči ze stejného týmu, jen dvojice s aspoň 3 společnými zápasy. Shody: procento ↓, počet společných zápasů ↓, výhry ↓.

## Stopky (`MatchClock`)

```
uplynulo = accumulatedSeconds + (běží ? teď − runningSince : 0)
minuta gólu = uplynulo / 60 + 1
```

Start uloží `runningSince = teď`, pauza přičte úsek do `accumulatedSeconds` a `runningSince` vynuluje. Stav jsou dvě hodnoty v `Match`, takže stopky správně „běží“ i při zavřené aplikaci.

## Minihra (`JuggleRules` + SpriteKit)

- Fyziku míčku obstarává SpriteKit (`JuggleScene`, odrazivost 0,8). Hokejka sleduje prst: vodorovně volně, svisle ve spodní části hřiště.
- Dotyk se počítá při kontaktu míčku s čepelí. Opakované kontakty do 0,15 s se berou jako jeden a míček musí padat nebo stoupat jen pomalu.
- Po zásahu dostane míček rychlost vzhůru na 45–60 % výšky hřiště. Vodorovnou složku určuje místo zásahu na čepeli, pohyb hokejky a malá náhoda, aby nehybná hokejka nežonglovala donekonečna.
- **Obtížnost:** každých 5 dotyků je nová úroveň. Gravitace +10 % (max. 14 m/s²), čepel −5 % (min. 56 bodů).
- Pád míčku pod spodní okraj hru ukončí. Nejlepší skóre se ukládá v UserDefaults (`minigame.best`).
