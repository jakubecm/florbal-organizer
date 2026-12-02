# Avatary a DiceBear API

Jediná síťová komunikace aplikace je stahování generovaných obrázků z veřejného HTTP API [DiceBear](https://www.dicebear.com). Hráči bez vlastní fotky dostanou kreslený avatar, týmy v turnaji abstraktní logo. Aplikace nic neodesílá kromě názvu stylu a seedu v URL: žádná jména, fotky ani data o zápasech.

Zpět na [Architekturu](architektura.md).

## Endpoint

```
GET https://api.dicebear.com/11.x/<styl>/png?seed=<seed>&size=256
```

| Parametr | Hodnota |
|---|---|
| `<styl>` | `notionists` (výchozí pro hráče), `lorelei`, `open-peeps`, `thumbs`, `pixel-art`, pro loga týmů `shapes` |
| `seed` | `Player.avatarSeed` (výchozí je UUID hráče) nebo `TournamentTeam.id`. Stejný seed vrací vždy stejný obrázek. |
| `size` | vždy 256 px, což je maximum PNG výstupu API. Jedna velikost zjednodušuje cache, zmenšení řeší SwiftUI. |
| `tags` + volby doplňků | jen pro vzhled Muž / Žena, viz níže. Při „Náhodně“ se neposílají. |

### Vzhled avataru (Muž / Žena)

DiceBear nemá parametr pohlaví. Podle [jejich doporučení](https://www.dicebear.com/customize/gender/) se vzhled řídí filtrem variant přes štítky (`tags`). Seed dál určuje všechno ostatní, takže přepnutí vzhledu změní jen vlasy a vousy, obličej zůstane.

| Vzhled | Parametry |
|---|---|
| Muž | `tags=hairLength:short,hairLength:bald`, u Lorelei navíc `hairAccessoriesProbability=0&earringsProbability=0`, u Pixel Art `accessoriesProbability=0` |
| Žena | `tags=hairLength:long,!facialHair` |
| Náhodně | nic navíc |

Ověřeno vykreslením: spolehlivě funguje u **Notionists** (výchozí) a **Pixel Art**. U **Lorelei** občas vyjde drdol, protože ho DiceBear vede jako krátké vlasy. **Open Peeps** štítky v praxi ignoruje a **Thumbs** a **Shapes** vlasy nemají, takže se jim parametry neposílají (`AvatarStyle.supportsLook`) a UI na to upozorní.

Odpověď je PNG obrázek. Aplikace ověří PNG signaturu (`89 50 4E 47`) a jiný obsah, třeba chybovou HTML stránku, zahodí jako `AvatarError.notAnImage`.

Limit API pro PNG je 10 požadavků za sekundu. Při překročení vrací HTTP 429.

URL skládá `DiceBearAPI.pngURL(style:seed:)`, styly a jejich atribuce jsou v `AvatarStyle`.

## Komponenty

```mermaid
flowchart LR
    AV["AvatarView<br/>(SwiftUI, MainActor)"]
    MEMO["AvatarImageMemo<br/>dekódované UIImage v paměti"]
    REPO["AvatarRepository<br/>actor, AvatarProviding"]
    CACHE["AvatarCache<br/>actor"]
    DISK[("Application Support/<br/>Avatars/*.png")]
    QUEUE["AvatarRequestQueue<br/>actor"]
    HTTP["HTTPClient<br/>URLSessionHTTPClient"]
    API["api.dicebear.com"]

    AV -- "1. synchronně" --> MEMO
    AV -- "2. cachedAvatarPNG" --> REPO
    AV -- "3. avatarPNG" --> REPO
    REPO --> CACHE
    CACHE <--> DISK
    REPO --> QUEUE
    QUEUE --> HTTP
    HTTP -- HTTPS --> API
```

| Komponenta | Odpovědnost |
|---|---|
| `AvatarView` | Rozhoduje, co zobrazit: vlastní fotka → avatar → iniciály. Načítání spouští přes `.task(id:)`, takže se při změně stylu nebo seedu načte znovu. |
| `AvatarImageMemo` | Sdílená paměť už dekódovaných obrázků na `MainActor`. Řádek seznamu vykreslí známý avatar hned v prvním snímku, bez probliknutí iniciál. Vymaže se při smazání všech dat. |
| `AvatarRepository` | Fasáda pro UI (`AvatarRepository.shared`). Nejdřív se zeptá cache. Souběžné požadavky na stejný obrázek spojí do jednoho stahování (`inFlight`). Po stažení obrázek uloží. |
| `AvatarCache` | Soubory `<styl>-<seed>-256.png` (pro vzhled Muž/Žena `<styl>-<seed>-<vzhled>-256.png`) plus slovník v paměti. Leží v Application Support (ne v Caches), takže je iOS nesmaže a avatary fungují offline. |
| `AvatarRequestQueue` | Řadí požadavky za sebe s rozestupem 200 ms (≈ 5 req/s, pod limitem API) a řeší opakování po chybách. |
| `HTTPClient` | Tenká abstrakce nad `URLSession` (timeout 15 s), v testech nahrazená `MockHTTPClient`. |

## Průběh načtení avataru

```mermaid
sequenceDiagram
    participant V as AvatarView
    participant M as AvatarImageMemo
    participant R as AvatarRepository
    participant C as AvatarCache
    participant Q as AvatarRequestQueue
    participant API as DiceBear API

    V->>M: image(styl|seed)
    alt už dekódovaný
        M-->>V: UIImage (hned)
    else neznámý
        V->>R: cachedAvatarPNG
        R->>C: data(klíč)
        alt na disku
            C-->>V: PNG
        else chybí
            V->>R: avatarPNG
            R->>Q: fetch(url)
            Q->>API: GET /11.x/notionists/png?seed=…&size=256
            API-->>Q: 200 image/png
            Q-->>R: Data
            R->>C: store (disk + paměť)
            R-->>V: PNG
        end
        V->>M: store(UIImage)
    end
```

Dokud obrázek není, zobrazí se **iniciály** na barevném kruhu. Barva se odvozuje z UUID hráče, takže je pro hráče vždy stejná. Při chybě sítě nebo offline iniciály zůstanou a příště se stahování zkusí znovu.

## Omezení rychlosti a opakování

```mermaid
flowchart TB
    start(["fetch(url)"]) --> slot["Počkej na volný slot<br/>(min. 200 ms od předchozího startu)"]
    slot --> req["GET"]
    req --> code{"Odpověď"}
    code -- "2xx" --> ok(["vrať data"])
    code -- "429" --> ra{"Retry-After?"}
    ra -- ano --> waitRA["počkej Retry-After (max 30 s)"]
    ra -- ne --> waitB["počkej 1 s · 2^pokus"]
    code -- "5xx / chyba sítě" --> waitB
    code -- "jiný 4xx" --> fail(["chyba, bez opakování"])
    waitRA --> retry{"pokus < 3?"}
    waitB --> retry
    retry -- ano --> slot
    retry -- ne --> fail
```

- Slot se rezervuje ještě před čekáním, takže souběžná volání se seřadí správně a nepředbíhají se.
- Exponenciální backoff: 1 s, 2 s, 4 s. Po třech neúspěšných opakováních vrátí `AvatarError.rateLimited` nebo `httpStatus`.
- Zrušené požadavky (`URLError.cancelled`) se neopakují.
- Hodiny i čekání jsou injektované (`sleep`, `now`), takže testy ověří retry bez skutečného čekání.

## Kdy se avatar mění

| Událost | Výsledek |
|---|---|
| Nový hráč | Seed = UUID hráče, styl `notionists`. |
| Úprava hráče → výběr stylu | Jiný styl → jiný klíč cache → nové stažení. |
| Úprava hráče / onboarding → Muž / Žena / Náhodně | Stejný seed, jiné štítky → jiný klíč cache → nové stažení. |
| „Přegenerovat avatar“ | Nový náhodný seed (`regenerateAvatarSeed`). |
| Vlastní fotka | Avatar se nestahuje, fotka má přednost. Po jejím odebrání se avatar vrátí. |
| Smazat všechna data | Smaže se složka `Avatars` i paměťová cache. |

## Licence a atribuce

Všechny použité styly mají licenci CC0 1.0 (ověřeno na <https://www.dicebear.com/licenses/>). Přesto jsou uvedené v **Nastavení → Atribuce** a v [README](../README.md):

- Notionists – remix „Notionists“ od Zoish
- Lorelei – remix „Lorelei“ od Lisa Wischofsky
- Open Peeps – remix „Open Peeps“ od Pablo Stanley
- Thumbs, Pixel Art, Shapes – DiceBear

## Testy

`FlorbalOrganizerTests/AvatarServiceTests.swift` s `MockHTTPClient` ověřuje:

- správné složení URL a atribuci všech stylů,
- opakování po 429 s `Retry-After` i s exponenciálním backoffem,
- vzdání se po vyčerpání pokusů,
- že se jiná 4xx chyba neopakuje a přechodná síťová chyba ano,
- rozestupy mezi požadavky,
- že cache hit nevolá síť a že cache přežije novou instanci repozitáře,
- zahození odpovědi, která není PNG, a ošetření seedu v klíči cache.
