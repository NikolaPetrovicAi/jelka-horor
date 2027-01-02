# Till Dawn – API ugovor između niti

Verzija 1 · 14.12.2026 · nit T1 (Osnova). Plan: `/mnt/project-files/till_dawn/PLAN_NITI.md`.

Ovo je dogovor o **imenima** modula, funkcija, signala, atributa i remote-ova, da niti talasa 2–4
mogu da rade istovremeno. Sve ispod oznake **(T1, gotovo)** postoji u repou. Sve ostalo je
**ugovor**: nit vlasnik ga pravi baš sa ovim imenima. Ako ti treba nešto drugačije ili novo:
dodaj ili promeni red ovde u istom commit-u i javi koordinatoru (ne menjaj tuđi kod).

## 1. Pravila

- Server odlučuje o svemu što vredi (pare, jele, gaj, hvatanje, Bound). Klijent samo traži i prikazuje.
- Svaki argument sa klijenta se proverava na serveru (`Osnova.Provera`) **pre** bilo kakve radnje.
- Sav tekst koji igrač vidi je na **engleskom**. Kod, komentari i imena u kodu su na srpskom (ASCII).
- Novi moduli `--!strict`. Postojeći kod se ne formatira automatski.
- Brojke (cene, brzine, trajanja) idu u `KonfigJela` / `KonfigCiklusa` ili u konfig tvoje teme, ne u kod.
- Vreme: `os.time()` za čuvanje, `workspace:GetServerTimeNow()` za ono što klijent odbrojava.

## 2. Gde živi kod

| Tema (nit) | Deljeno (klijent + server) | Server | Klijent |
| --- | --- | --- | --- |
| Osnova (T1) | `ReplicatedStorage.TillDawn.Osnova` | `ServerScriptService.TillDawn.Osnova` | – |
| Ciklus (T4) | `ReplicatedStorage.TillDawn.Ciklus` | `ServerScriptService.TillDawn.Ciklus` | `StarterPlayerScripts.TillDawn.Ciklus` |
| Nosenje (T5) | `ReplicatedStorage.TillDawn.Nosenje` | `ServerScriptService.TillDawn.Nosenje` | `StarterPlayerScripts.TillDawn.Nosenje` |
| JeleSuma (jele u rundi) | `ReplicatedStorage.TillDawn.JeleSuma` | `ServerScriptService.TillDawn.JeleSuma` | `StarterPlayerScripts.TillDawn.JeleSuma` |
| Ranac | `ReplicatedStorage.TillDawn.Ranac` | `ServerScriptService.TillDawn.Ranac` | `StarterPlayerScripts.TillDawn.Ranac` |
| Plac (T7) | `ReplicatedStorage.TillDawn.Plac` | `ServerScriptService.TillDawn.Plac` | `StarterPlayerScripts.TillDawn.Plac` |
| UI (T8) | `ReplicatedStorage.TillDawn.UI` | – | `StarterPlayerScripts.TillDawn.UI` |
| Cuvari (T10) | `ReplicatedStorage.TillDawn.Cuvari` | `ServerScriptService.TillDawn.Cuvari` | `StarterPlayerScripts.TillDawn.Cuvari` |
| Noc (T11) | – | `ServerScriptService.TillDawn.Noc` | `StarterPlayerScripts.TillDawn.Noc` |
| Zvuk | `ReplicatedStorage.TillDawn.Zvuk` | – | `StarterPlayerScripts.TillDawn.Zvuk` |
| Napetost (T12) | – | `ServerScriptService.TillDawn.Napetost` | `StarterPlayerScripts.TillDawn.Napetost` |

Fajlovi u repou: `src/<servis>/TillDawn/<Tema>/...` (za klijenta `src/StarterPlayer/StarterPlayerScripts/TillDawn/<Tema>/`).
Svaki novi folder dobija `init.meta.json` sa `{ "ignoreUnknownInstances": true }`.
Folderi `TillDawn` u ReplicatedStorage, ServerScriptService i StarterPlayerScripts već postoje (T1).
Podfoldere svojih tema pravi svaka nit sama.

**Oblik svake serverske teme** (isto za sve, da se zna gde je šta):

```
ServerScriptService/TillDawn/<Tema>/
  init.meta.json
  <Tema>.luau            -- ModuleScript: javni API teme (funkcije + signali), ima pokreni()
  Pokreni.server.luau    -- Script: samo require(script.Parent.<Tema>).pokreni()
```

Script se zove `Pokreni`, ne `<Tema>`: dva deteta istog imena u folderu (ModuleScript i Script) bi
učinila `WaitForChild("<Tema>")` nepouzdanim (T4 i T5 već rade ovako).

`pokreni()` mora biti bezbedno zvati više puta. Druga tema koristi API ovako:

```lua
local SSS = game:GetService("ServerScriptService")
local Ciklus = require(SSS:WaitForChild("TillDawn"):WaitForChild("Ciklus"):WaitForChild("Ciklus"))
```

Ne zovi `pokreni()` tuđe teme. Signali su `Osnova.Signal` (`:Connect`, `:Once`, `:Wait`, `:Fire`).
Dok tuđa tema ne postoji, piši kod tako da radi bez nje (`FindFirstChild` + preskoči) ili napravi
lažnu verziju samo u svom folderu (npr. `T8` radi na lažnim podacima).

## 3. Osnova (T1, gotovo)

### 3.1 `ReplicatedStorage.TillDawn.Osnova`

| Modul | Šta je |
| --- | --- |
| `KonfigJela` | 22 vrste, 7 retkosti, pojasi dubine, čuvari po biomu |
| `KonfigCiklusa` | trajanje dana i noći, Keep/Bound/Sell/offline brojke, autosave |
| `Ekonomija` | čiste funkcije za pare ($/s jele i gaja, offline, cena prodaje, format) |
| `Tipovi` | tipovi `Profil`, `ProfilPregled`, `Jela`, `Mesto`, `PowerupStak`, `Skinovi`, `JelaUGaju`, `KolekcijaUnos`, `Statistika`, `Faza` |
| `KonfigProfila` | brojke šeme v2: ranac 30, mesta 3..10, biomi, `NIVO_MAX` 4 (zvezdice), slotovi skinova |
| `Inventar` | čiste funkcije za ranac, mesta za spajanje, powerupe, pity, skinove (v2) |
| `ProfilSema` | novi profil, migracija, popravka loših podataka (koristi `Profili`) |
| `Signal` | signal između modula iste strane |
| `Provera` | provera argumenata sa klijenta |
| `Remotes` | spisak svih remote-ova i `Remotes.dogadjaj(ime)` / `nepouzdan(ime)` / `funkcija(ime)` |
| `ProfilKlijent` | (samo klijent) poslednji pregled profila za UI, signal `Promenjen` |

**KonfigJela**

- Id vrste = ime modela bez prefiksa: model `Jela_<id>` (T2), npr. `Jela_Meseceva`.
- `KonfigJela.VRSTE[id]`: `{ id, ime (en), opis (en), retkost 1..7, zarada ($/s), biomi, pojasOd 1..3, doba "Uvek"|"Dan"|"Noc", posebnoMesto?, lavirint, maxPoServeru? }`
- `KonfigJela.RETKOSTI[1..7]`: `{ nivo, id, ime (en), boja {r,g,b}, sansa, visina, brzinaNosenja, buka 0..1, svetlo, tesko }`
- `KonfigJela.REDOSLED` (redosled za kolekciju), `KonfigJela.POJASI` (Ivica 400–785, Suma 785–1170, Duboko 1170–1460).
- `KonfigJela.CUVARI` = `{ Sever = "The Listener", Zapad = "The Mourner", Jug = "The Logger", Istok = "The Foreman" }`
- Funkcije: `vrsta(id)`, `retkost(id)`, `jeAktivna(id)`, `mozeSePodici(id, jeDan)`, `budiCuvara(id)`,
  `cuvarZa(id, biomGdeJeNadjena?)`, `vrsteZa(biom, pojas, jeDan)`, `pojasZaDaljinu(r)`.
- `lavirint = true` = vrsta samo za lavirint, nije aktivna dok lavirint ne dođe. Sada nijedna (Nikola 15.12.: Kristalna, Zlatna i Dijamantska su na istoku napolju; lavirint dobija nove vrste kasnije).
- `CUVAR_OD_RETKOSTI = 3`: od Retke naviše čuvar se budi kad podigneš jelu.
- Nošenje u dvoje: brzina `min(1, brzinaNosenja + NOSENJE_U_DVOJE)`, buka `* NOSENJE_U_DVOJE_BUKA`.

| id | ime u igri | retkost | $/s | biom | doba |
| --- | --- | --- | --- | --- | --- |
| Blatnjava | Muddy Fir | Common | 1 | svi | uvek |
| Suva | Withered Fir | Common | 2 | svi | uvek |
| Snezna | Snowcap Fir | Common | 3 | svi | uvek |
| Sisarkasta | Pinecone Fir | Uncommon | 5 | Sever | uvek |
| Ledena | Frost Fir | Uncommon | 7 | Istok | uvek |
| Svetlucava | Flicker Fir | Uncommon | 8 | Jug | uvek |
| Paucinasta | Cobweb Fir | Uncommon | 10 | Zapad | uvek |
| Slatkis | Sugar Fir | Rare | 20 | svi | dan |
| Testera | Sawtooth Fir | Rare | 25 | Jug | uvek |
| Kristalna | Crystal Fir | Rare | 30 | Istok | uvek |
| Kostana | Bone Fir | Rare | 35 | Zapad | uvek |
| Gljivarka | Glowcap Fir | Rare | 40 | Sever | uvek |
| Srebrna | Silver Fir | Epic | 80 | Zapad | dan |
| Vostana | Candle Fir | Epic | 100 | Zapad | uvek |
| Ukleta | Haunted Fir | Epic | 150 | Sever, Zapad | noć |
| Zlatna | Golden Fir | Legendary | 300 | Istok | uvek |
| Aurora | Aurora Fir | Legendary | 450 | Jug | noć |
| Meseceva | Moon Fir | Legendary | 500 | Zapad | noć |
| Senka | Shadow Fir | Legendary | 600 | Sever | noć |
| Galaksija | Galaxy Fir | Mythic | 1500 | Sever | uvek |
| Dijamantska | Diamond Fir | Mythic | 2500 | Istok | uvek |
| Prastara | Elder Fir | Secret | 10000 | bilo koji, duboko | uvek, 1 po serveru |

Engleska imena su predlog i menjaju se samo u `KonfigJela`. Id-jevi se ne menjaju (modeli i podaci zavise od njih).

**KonfigCiklusa**: `DAN_SEKUNDI = 120`, `NOC_SEKUNDI = 360`, `SUMRAK_SEKUNDI = 15`, `ZORA_SEKUNDI = 10`,
`POCETNI_SLOTOVI = 3`, `MAX_SLOTOVA = 40`, `KEEP_MNOZILAC = 3`, `BOUND_MNOZILAC = 1.5`,
`PRODAJA_SEKUNDI = 300`, `OFFLINE_MAX_SEKUNDI = 8 h`, `OFFLINE_MNOZILAC = 0.5`, `AUTOSAVE_SEKUNDI = 60`.

**Ekonomija**: `zaradaJele(jela, keep?)`, `zaradaGaja(gaj, keepUid?)`, `offlineZarada(gaj, sekundi)`,
`cenaProdaje(vrstaId)`, `formatPara(n)` → `"$1.2K"`. Bound se ne množi sa Keep.

### 3.2 `ServerScriptService.TillDawn.Osnova`

`Osnova.server.luau` pokreće `RemotesServer` i `Profili`. Niko drugi ne menja ovu skriptu.

**Profili** (podaci igrača, DataStore `TillDawn_Profili_v1`, session lock, autosave 60 s, BindToClose)

| Funkcija / signal | Šta radi |
| --- | --- |
| `Profili.dohvati(igrac) -> Profil?` | samo čitanje; nil dok se ne učita |
| `Profili.cekaj(igrac, maxSekundi?) -> Profil?` | čeka učitavanje |
| `Profili.izmeni(igrac, fn(profil)) -> boolean` | **jedini** način da se profil menja (bez yield-a u fn) |
| `Profili.dodajPare(igrac, iznos, razlog) -> boolean` | razlog npr. `"Gaj"`, `"Sell"`, `"Offline"`, `"Odbrana"` |
| `Profili.oduzmiPare(igrac, iznos, razlog) -> boolean` | false ako nema dovoljno, ništa se ne menja |
| `Profili.offlineSekundi(igrac) -> number` | odsutnost pre ovog ulaska (T7 plaća offline rast) |
| `Profili.preIzlaska(fn(igrac, profil))` | sinhrono pre poslednjeg čuvanja |
| `Profili.sacuvajSada(igrac)` | posle kupovine za Robux i sl. |
| `Profili.Ucitan(igrac, profil)` | signal |
| `Profili.Promenjen(igrac, profil)` | signal posle svake izmene |
| `Profili.PareSePromenile(igrac, nove, razlika, razlog)` | signal |

`Profil` (vidi `Tipovi`): `pare`, `ukupnoZaradjeno`, `brojSlotova`, `gaj[slot "1".."N"] = JelaUGaju`,
`kolekcija[vrstaId] = {prvi, broj, bound}`, `kupljeno[dugmeId] = true`, `oprema[id] = true`,
`opremljeno[mesto] = id`, `dubina[biom] = 0..3`, `statistika {noci, uhvacen, odbranjeno, prodato}`,
`poslednjiIzlazak`, `prviUlazak`, `tutorijal[korak] = true`.
`JelaUGaju = { uid, vrsta, bound, posadjena, mutacija? }`. `uid` = `HttpService:GenerateGUID(false)`.
Nošena jela i Keep izbor **nisu** u profilu (žive samo dok traje noć/igra).

#### Šema profila v2 – skrivalica (nit P, 21.12.)

`ProfilSema.VERZIJA = 2`. Stari v1 profili (Till Dawn tycoon) se sami presele pri učitavanju, **bez gubitka**:
sva v1 polja ostaju (označena NASLEĐENO u `Tipovi`, nova igra ih ne koristi), nova kreću prazna.
DataStore isti (`TillDawn_Profili_v1`), session lock i BindToClose isti.

Nova polja (`Tipovi.Profil`), brojke u `Osnova.KonfigProfila`:
- `ranac: { Jela }` – do `RANAC_MAX` 30. `Jela = { id, biom "Sever"|"Istok"|"Jug"|"Zapad", nivo 1..4, sreca?, kupljena? }`.
  Od 1.1.2027 (Nikola) jela nema vrstu: svaka nosi sav loot svog bioma; nivo igrač vidi kao zvezdice (`UIFormat.zvezdice`)
  (`sreca` = bonus u nivoima samo za šanse, od spajanja sa drugom).
- `brojMesta` (3..10) i `mesta["1".."10"] = { jele = {Jela, Jela}, pocetak, kraj, drug? }` – mesta za spajanje; gotovo kad `os.time() >= kraj` (radi i offline, bez tajmera).
- `powerupi[id] = { broj, upotrebe }` (komada + preostale upotrebe načetog), `izabraniPowerup: string?` (1 za rundu kad si tragač) i
  `izabraniCuvar: string?` (1 za rundu kad si čuvar; uloga se ne zna unapred).
- `pity[kljuc] = broj` (npr. `"Skin_Mythic"`), `skinovi = { posedovani[id] = broj, obuceni[slot] = id }`; slotovi `Otisci, Ranac, Fenjer, ListenerCulo, ListenerTelo` (jakna izbačena 22.12.).
- `brojacCuvar` – runde zaredom bez uloge čuvara (čita/piše Runda preko `Profili.izmeni`).
- `statistika` + `runde`, `pobede`, `uhvatio` (`uhvacen` već postoji), `prezivljeno`, `spojeno`, `spojenoDrug`, `najveciNivo` (ciljevi za mesta 4–10).
- Za skrivalicu koristi `brojMesta`, ne nasleđeni `brojSlotova`.

`Osnova.Inventar` – čiste funkcije koje menjaju profil, zovi ih **samo unutar `Profili.izmeni`**:
ranac `dodajJelu / ukloniJelu / nadjiJelu / imaMestaURancu / novaJela`, mesta `staviNaMesto(p, n, idA, idB, sada, trajanje) /
mozeNaMesto / gotovo / preostalo / isprazniMesto / slobodnoMesto / otkljucajMesto`, powerupi `dodajPowerup / upotrebiPowerup /
potrosiKomad / izaberiPowerup / brojPowerupa`, `pity / povecajPity / resetujPity`, `dodajSkin / imaSkin / obuci`. Spisak sa razlozima u zaglavlju modula.
Pravila spajanja/otvaranja i šanse NISU ovde (talas 2); Inventar proverava samo ispravnost podataka (isti biom + isti nivo za mesto).
Migracija nikad ne briše ispravnu jelu: jele sa zaključanog ili pokvarenog mesta vraća u ranac (i preko 30).
Spisak svih 22 skina (id = ključ u `skinovi.posedovani` i ime modela): `ReplicatedStorage.TillDawn.Skinovi.KonfigSkinova`. Studio dugme "All skins" (dole levo) prikazuje sve; modele traži po imenu = id u `ReplicatedStorage.TillDawn.Skinovi` ili `ServerStorage.TillDawn.Skinovi`.
Klijent dobija nova polja u `ProfilPregled` (bez `brojacCuvar`). Studio test kuka: `TillDawn_TestProfil` op `"v2"` i `"v2Primer"`.

Novo polje u profilu: dodaj ga u `Tipovi.Profil`, `ProfilSema.novi` i `ProfilSema.migriraj` (+ test).
Ako menjaš značenje postojećeg polja: `ProfilSema.VERZIJA += 1` i korak migracije.

**RemotesServer**

| Funkcija | Šta radi |
| --- | --- |
| `RemotesServer.slusaj(ime, handler(igrac, ...), opcije?)` | KS događaj; ograničenje poruka, pcall, čeka profil |
| `RemotesServer.odgovaraj(ime, handler(igrac, ...) -> ..., opcije?)` | KS RemoteFunction |
| `RemotesServer.posalji(ime, igrac, ...)` / `posaljiSvima(ime, ...)` | SK |
| `RemotesServer.poruka(igrac?, tekst, vrsta?, trajanje?)` | poruka na ekranu (engleski); igrac nil = svima |

`opcije = { poSekundi = 8, rafal = 16, trebaProfil = true }`. Svaki KS remote ima tačno jedan handler (vlasnik).

### 3.3 Atributi

| Gde | Atribut | Tip | Ko piše |
| --- | --- | --- | --- |
| Player | `TD_Ucitan` | bool | T1 |
| Player | `Novcici` | number (valuta skrivalice, `profil.novcici`) | T1 (i `leaderstats.Coins`) |
| Player | `TD_RundaNovcici` | number? (nađeni u ovoj rundi, još nisu u profilu) | Novcici |
| Player | `Pare` | number (nasleđeno, tycoon) | T1 |
| Player | `TD_Plac` | number 1..10 | T7 |
| Player | `TD_Zarada` | number ($/s gaja sada) | T7 |
| Player | `TD_Oprema_<Mesto>` | string? (id opreme; Noge/Jela/Fenjer/Sanke) | T7 |
| Player | `TD_Nosi` | string? (id vrste) | T5 |
| Player | `TD_Fenjer` | bool | T5 |
| Player | `TD_Cucanj` | bool? (nil = stoji) | T5 |
| Player | `TD_Pomaze` | bool? (true = nosi u dvoje kao pomagač; tada i `TD_Nosi`) | T5 |
| Player | `TD_Uhvacen` | bool (dok traje zatamnjenje) | T10 |
| Humanoid | `BrzinaMnozilac` | number | T5 (već ga čita `KretanjeIgraca`) |
| Humanoid | `PowerupBrzina`, `PowerupBezTrka` | number?, bool? (množi `BrzinaMnozilac` / ne može da trči) | Powerupi |
| Lik | `TD_KorakZvuk`, `TD_PodZemljom` | number? (0 = koraci bez zvuka), bool? | Powerupi, Cuvar |
| Player | `TD_PU`, `TD_PU_Ostalo`, `TD_PU_Do`, `TD_PU_Spreman` | id, broj, vreme, vreme (samo za svoje dugme) | Powerupi |
| Player | `TD_TiheRuke`, `TD_CuvarDomet` | bool?, number? | Powerupi, Cuvar |
| Humanoid | `DodatniCameraOffset` | Vector3 (samo klijent, svoj lik) | T5 čučanj (sabira ga `KameraLjuljanje`) |
| ReplicatedStorage.TillDawn | `Faza` | `"Dan"` / `"Noc"` | T4 (T1 stavlja početno `"Dan"`) |
| ReplicatedStorage.TillDawn | `FazaKraj` | number (`GetServerTimeNow`) | T4 |
| ReplicatedStorage.TillDawn | `BrojNoci` | number | T4 |
| Player | `TD_RundaJele`, `TD_RundaMax` | string?, number? (samo tragač u rundi) | Ranac |
| Model jele u šumi | `TD_Vrsta`, `TD_Biom`, `TD_Zona`, `TD_Talas`, `TD_Niklo`, `TD_Vadi` | string/string/number/number/number/number? | JeleSuma |
| Model jele | `TD_Nosac`, `TD_Pomagac` | number? (UserId) | T5 |

## 4. Remotes (`ReplicatedStorage.TillDawn.Remotes`, pravi T1)

KS = klijent → server (server proverava sve), SK = server → klijent. URE = UnreliableRemoteEvent.

| Ime | Vrsta | Smer | Argumenti | Handler piše |
| --- | --- | --- | --- | --- |
| `Profil_Stanje` | RE | SK | `(pregled: ProfilPregled)` | klijent: `ProfilKlijent` (T1) |
| `Profil_Zahtev` | RF | KS | `() -> ProfilPregled?` | T1 |
| `Poruka` | RE | SK | `(tekst, vrsta: "Info"/"Upozorenje"/"Server"/"Nagrada", trajanje?)` | klijent: T8 |
| `Nosenje_Podigni` | RE | KS | `(jela: Model)` | T5 |
| `Nosenje_Spusti` | RE | KS | `()` | T5 |
| `Nosenje_Posadi` | RE | KS | `(slot: number)` | T5 (poziva `Plac.posadi`) |
| `Nosenje_Pomozi` | RE | KS | `(jela: Model)` nošenje u dvoje | T5 |
| `Fenjer_Stanje` | RE | KS | `(upaljen: boolean)` | T5 |
| `Kretanje_Cucanj` | RE | KS | `(cuci: boolean)` | T5 |
| `Plac_Kupi` | RE | KS | `(dugmeId: string)` | T7 |
| `Plac_Odluka` | RE | KS | `(uid: string, izbor: "Keep" / "Sell")` | T7 |
| `Plac_PitajOdluku` | RE | SK | `(uid, vrstaId, cuvar, rokSekundi)` | klijent: T8 |
| `Plac_Prodaj` | RE | KS | `(uid: string)` Peddler | T7 |
| `Plac_Spoji` | RF | KS | `(mesto, idA, idB) -> (ok, razlog?)` 2 jele iz ranca na slobodan panj | Spajanje |
| `Plac_SpojiSve` | RF | KS | `() -> (koliko, razlog?)` | Spajanje |
| `Plac_Uzmi` | RF | KS | `(mesto, otvori: boolean) -> (jela?, razlog?)` gotova jela u ranac | Spajanje |
| `Plac_DrugStavi` | RE | KS | `(vlasnikUserId, jelaId \| "")` jela na panj kod ulaza / skini | Spajanje |
| `Plac_DrugPotvrdi` | RE | KS | `(vlasnikUserId, potvrda: boolean)` | Spajanje |
| `Plac_Powerup` | RE | KS | `(strana "Tragac"/"Cuvar", id \| "")` | Spajanje |
| `Skin_Kupi` | RF | KS | `(id) -> (ok, razlog?)` skin za novčiće, van runde; odmah ga i obuče. Razlozi: `NemaNovcica`, `Imas`, `Runda`, `Zahtev` | Skinovi |
| `Skin_Obuci` | RE | KS | `(slot, id \| "")` samo posedovan skin, van runde | Skinovi |
| `Oprema_Opremi` | RE | KS | `(opremaId: string)` | T7 |
| `Cuvar_Smer` | URE | SK | `(cuvar: string, ugaoStepeni: number?)` nil = nema; **svetski** ugao igrač→čuvar, 0 = sever (−Z), 90 = istok (+X): `UI.Kompas.svetskiUgao(igracPoz, cuvarPoz)` | klijent: T8 (šalju T10/T11) |
| `Hvatanje` | RE | SK | `(cuvar: string)` | klijent: T8 (šalje T10) |
| `Cuvar_Zgrabi` | RE | KS | `()` čuvar hvata; server bira metu | L |
| `Cuvar_ProbaStudio` | RE | KS | `("Listener" \| "Biom")` samo Studio: taster L = postani čuvar / nazad, N = sledeći biom (atribut igrača `TD_Proba`) | L |
| `Napetost_Nivo` | URE | SK | `(nivo: 0..1)` | klijent: T12 |
| `BukaTalas` | URE | SK | `(pozicija: Vector3, jacina: 0..1)` samo klijentima čuvara u dometu | klijent: nit L (šalje nit B) |
| `Cuvar_Znak` | RE | SK | `(vrsta: "Pucanje" \| "Trag", pozicija: Vector3)` samo čuvaru | klijent: nit L (šalju Buka i PomocCuvara) |
| `Buka_Granje` | URE | SK | `(jacina: 0..1, pozicija: Vector3, izvorUserId)` tragaču koji je prošao kroz granje i drugim tragačima do 60 studova | klijent: nit B (zvuk šuškanja, skok merača buke) |
| `Skrivanje_Pomoc` | RE | KS | `(oboren: Player, drzi: boolean)` drži/pusti "Help up" | nit B |
| `Runda_Preskoci` | RE | KS | `(da: boolean)` na placu: preskoči / ne preskoči sledeću rundu; u rundi `true` = izađi na plac | R |
| `Runda_Glas` | RE | KS | `(biom: string)` glas za biom (samo faza Glasanje) | R |
| `Powerup_Upotrebi` | RE | KS | `(smerKamere: Vector3)` pritisak na dugme powerupa; server proverava sve | Powerupi |
| `Powerup_Efekat` | RE | SK | `(efekat: string, podaci: {})` šta da se nacrta; efekat koji odaje tragača ne ide čuvaru | klijent: Powerupi |
| `Powerup_Pozicije` | URE | SK | `("Cuvar" / "Tragaci", mesta: {Vector3})` 10x u sekundi dok traje Miner's Ear / Open Eyes, samo tom igraču | klijent: Powerupi |
| `Jele_Vadi` | RE | KS | `(jela: Model, drzi: boolean)` drži/pusti "Pull out" | JeleSuma |
| `Ranac_Nagrada` | RE | SK | `(jele: {Jela}, razlog: "Zora"/"Ispao"/"Cuvar", nijeStalo: number)` | klijent: Ranac |
| `Otvaranje_Otvori` | RF | KS | `(ids: {string}) -> { ok, razlog?, rezultati }` 1 do 3 jele iz ranca, van runde | Otvaranje |
| `Otvaranje_Vidjeno` | RE | KS | `(jelaId: string)` karta je na ekranu (tad ide objava) | Otvaranje |
| `Otvaranje_Objava` | RE | SK | `({ igrac, userId, retkost, ime, plac?, drugiServer })` Legendary i ređe | klijent: Otvaranje |
| `Otvaranje_ProbaStudio` | RE | KS | `(biom, retkost)` samo Studio, dugme "Test trees" | Otvaranje |

Novi remote = novi red u `Osnova/Remotes.luau` (`LISTA`) + red ovde, u istom commit-u.

## 5. Ugovori tema talasa 2–4 (prave ih navedene niti)

### T4 Ciklus – `ServerScriptService.TillDawn.Ciklus.Ciklus`
- **UGAŠENO 21.12. (nit R):** nema ciklusa dan/noć. Serverski folder `Ciklus` je obrisan (signali Sumrak/Noc/Zora/Dan više ne postoje).
  Ostaju `SvetloFaze` (+ `SvetloFaze.runda`) i `Svetlo.client.luau`, koji sada prate rundu. Atribut `Faza` ("Dan"/"Noc") i dalje piše Runda
  (Noc i Svitanje = "Noc"), `FazaKraj` je stalno 0. Opis ispod je istorija.
- `Ciklus.faza() -> "Dan" | "Noc"`, `Ciklus.jeDan() -> boolean`, `Ciklus.preostalo() -> sekundi`, `Ciklus.brojNoci() -> number`
- Signali: `Ciklus.Sumrak()` (SUMRAK_SEKUNDI pre noći), `Ciklus.Noc(brojNoci)`, `Ciklus.PredZoru()` (ZORA_SEKUNDI pre kraja),
  `Ciklus.Zora(brojNoci)` (noć je gotova: **prvo** se okida Zora, T11 tu dodeljuje Bound, pa tek onda počinje dan), `Ciklus.Dan()`.
- Piše atribute `Faza`, `FazaKraj`, `BrojNoci` na `ReplicatedStorage.TillDawn`. Klijent čita atribute (nema remote-a).
- Samo za Studio: `Ciklus.preskoci()` (odmah sledeća faza) za probe. U toku Play iz Studija može i atribut
  `Ciklus_Preskoci = true` na `ReplicatedStorage.TillDawn` (server ga vraća na false).
- **(T4, gotovo)** Fajlovi: server `ServerScriptService/TillDawn/Ciklus/{Ciklus.luau, Pokreni.server.luau}`,
  deljeno `ReplicatedStorage/TillDawn/Ciklus/{CiklusLogika, SvetloFaze, CiklusKlijent}`,
  klijent `StarterPlayerScripts/TillDawn/Ciklus/Svetlo.client.luau`. Testovi: `python3 testovi/ciklus.py <luau>`.
- Klijent (T8 i ostali): `ReplicatedStorage.TillDawn.Ciklus.CiklusKlijent`: `faza()`, `jeDan()`, `preostalo()`, `brojNoci()`,
  `tekstTajmera()` (`"Night falls in 1:35"` / `"Dawn in 4:12"`), `formatVreme(s)`, signal `Promenjena(faza, brojNoci)`.
- Svetlo i magla se menjaju **na klijentu** (`Svetlo.client.luau`, preseti Dan/Sumrak/Noc/Zora u `SvetloFaze`).
  Ko privremeno hoće svoje svetlo (Studio probe, ProbaSenke „Daylight”): `Lighting:SetAttribute("Ciklus_Pauza", true)`,
  posle `false`. Server ne menja `Lighting`, pa server ne zna koliko je svetlo; T10/T11 koriste `Ciklus.faza()`.

### T5 Nosenje – `ServerScriptService.TillDawn.Nosenje.Nosenje` **(T5, gotovo)**
- `Nosenje.nosi(igrac) -> Model?` (i za pomagača), `Nosenje.nosioci(jela) -> { Player }` (glavni prvi), `Nosenje.glavniNosac(jela) -> Player?`
- `Nosenje.ispusti(igrac, razlog: "Spustio" | "Uhvacen" | "Izasao" | "Zora")` (T10 zove pri hvatanju)
  - `Spustio`/`Zora`: jela ostaje usidrena na tlu ispred igrača. `Uhvacen`/`Izasao`: ako je pomagač blizu (16 studova),
    on preuzme jelu (signal `Preuzeta`); inače `JeleSuma.vrati(jela)` (dok T6 ne postoji, jela ostaje na tlu).
  - Pomagač koji je uhvaćen ili traži Spusti samo pusti; glavni nastavlja sam. Smrt lika i izlazak = `Izasao`.
- `Nosenje.buka(igrac) -> 0..1` (koraci + jela + čučanj; T10 Listener), `Nosenje.fenjer(igrac) -> 0..1` jačina svetla (T10/T11)
- Signali: `Nosenje.Podignuta(igrac, jela, vrstaId)` (T10 budi čuvara ako `KonfigJela.budiCuvara`),
  `Nosenje.Ispustena(igrac, jela, razlog)` (razlog još može biti `"Preuzeta"` ili `"Nestala"` = model uništen dok se nosi),
  `Nosenje.Preuzeta(novi, jela, stari)` (čuvar sada juri novog nosača), `Nosenje.Posadjena(igrac, jelaUGaju, slot)`
- Provera na serveru: jela je u `workspace.TillDawn_Jele` (može podfolder) sa ispravnim `TD_Vrsta`, igrač živ, nije `TD_Uhvacen`,
  blizu (10 studova od pivota), `KonfigJela.mozeSePodici(id, Ciklus.jeDan())`, niko je već ne nosi.
- Sadnja: `Nosenje_Posadi(slot?)` (nil/0 = server bira) radi samo glavni nosač na svom placu (`Plac.placIgraca` + 6 studova),
  zove `Plac.posadi(igrac, vrstaId, slot)`, pa `JeleSuma.ukloni(jela)` (ili `Destroy`).
- Šta T5 očekuje od drugih: T2 model ima Attachment `Ruke` (hvatište; opciono `Ruke2` za pomagača), pivot na dnu grudve.
  T6 jele drži usidrene (posle spuštanja T5 ih usidri). T7 `Plac.placIgraca` vraća Model placa.
- Fenjer: model `TD_Fenjer` u liku, klon od `ServerStorage.TillDawn.Nosenje.Fenjer` (uvezen `Fenjer_Rucni_01`, vidi
  `/mnt/project-files/till_dawn/T5_nosenje/fenjer/PROCITAJ.md`; dok ga nema, jednostavan od delova). PointLight u `*_SvetloTacka`.
  U desnoj ruci samo dok svetli u rundi; na trgu, ugašen ili dok nosiš jelu: na desnom kuku (i slabiji). Brojke: `ReplicatedStorage.TillDawn.Nosenje.KonfigNosenja`.
- Klijent (`StarterPlayerScripts.TillDawn.Nosenje`): ProximityPrompt "Pick up" / "Help carry" (E, gamepad X; ređa jela = duže držanje),
  G/B "Drop", E "Plant" na placu, F/Y "Lantern", C/Ctrl/R3 "Crouch". Ako postoji `UI.UIDogadjaji` (T8), dugmad na telefonu pravi T8
  i T5 sluša `Grab` (dok nosiš: Plant na placu, inače Drop), `Crouch`, `Lantern`; bez T8 dugmad pravi ContextActionService.
- Čiste funkcije: `ReplicatedStorage.TillDawn.Nosenje.NosenjeLogika`; testovi `python3 testovi/pokreni_nosenje.py <luau>`.

### JeleSuma – jele u rundi, `ServerScriptService.TillDawn.JeleSuma.JeleSuma` **(23.12., zamenjuje stari T6; čeka probu u Studiju)**
- Runda.Pocela → 4 talasa u biomu runde: 0:00 (4 po tragaču), 0:45 (2), 1:30 (2), 2:10 (1,5, samo duboko); 9 tragača = 86 jela, najmanje 48.
  U svakom talasu po jedna nikne 60–110 studova od svakog pravog tragača koji nema jelu blizu i ima mesta u torbi (28.12.).
  U svitanju nema novih, na kraju runde sve nestanu. Brojke: `KonfigSuma`; čiste funkcije: `Raspored`.
- U svetu je samo nevidljiv znak: Model `Jela_<n>` (deo `Koren`, pivot na dnu grudve) u `workspace.TillDawn_Jele`, atributi
  `TD_Vrsta` (`"Tragac"`/`"Cuvar"`/`"Skin"`), `TD_Biom`, `TD_Zona` 1..3, `TD_Talas` 1..4, `TD_Niklo` (server vreme),
  `TD_Vadi` (UserId onog ko je vadi, nil = niko). Pravi model (`ReplicatedStorage.TillDawn.ModeliJela`) crta svaki klijent blizu
  sebe u `workspace.TillDawn_JeleVid`: tragač u boji bioma, čuvar siv oblik bez vrha.
- Vađenje: klijent šalje `Jele_Vadi(jela, true/false)`; server meri 3 s, razdaljinu, `TD_Stanje == "Aktivan"` i mesto u torbi. Buka kao hod.
- API: `jele()`, `slobodne()`, `uzmiBot(bot, jela) -> boolean` (bot kreće da vadi, isto kao igrač), `pusti(ko)`, `vadi(ko) -> Model?`,
  `ukloni(jela)`. Signali: `Pojavila(jela)`, `Nestala(jela)`, `Izvadjena(ko, { biom })`.
- Bot = tabela koja glumi Player (`typeof(p) ~= "Instance"`): ima `UserId`, `Character`, `GetAttribute`. Nema profil ni ranac.
- **Nikad ne ostavljaj ugašen Highlight u svetu: Roblox broji i ugašene, najviše 255 po igraču.**
- Testovi (i za Ranac): `python3 testovi/pokreni_jelesuma.py <luau>`.

### Ranac – torba za rundu i nagrada, `ServerScriptService.TillDawn.Ranac.Ranac` **(23.12., čeka probu u Studiju)**
- Tragač izvadi najviše 3 jele po rundi (`KonfigRanca.PO_RUNDI`). Idu u `profil.ranac` (uvek stanu, i preko 30; Nikola 28.12.) kad svane, kad prestane da bude
  tragač (`TD_Uloga`: ispao, umro, sam izašao) ili kad napusti igru. Odatle ih uzimaju Otvaranje i Spajanje.
- Uhvaćen zadržava `KonfigRanca.UHVACEN_ZADRZI` jela (sada 3 = sve što je imao). Čuvar posle runde dobija 3 jele nivoa 2.
- Atributi igrača u rundi: `TD_RundaJele` = `"Tragac,Skin"`, `TD_RundaMax` = koliko najviše može ove runde (uvek `PO_RUNDI`).
- Prozor ranca (klijent): `Ranac/RanacProzor` crta polja (`SlikeJela`: pozadina, sjaj, jela) i papir; puni ga `Otvaranje.client.luau`. Spolja: `UIDogadjaji.TraziProzor:Fire("Otvaranje")`; dugme Merge šalje `TraziProzor:Fire("Spajanje")` (sluša `PlacProzori`).
- `Ranac_Nagrada(jele: {Jela}, razlog "Zora"/"Ispao"/"Cuvar", nijeStalo)`: šta je stvarno upisano u ranac; stiže dok je igrač još u šumi.
- API: `mozeDaUzme(igrac) -> (bool, "Pune"?)`, `dodaj(igrac, { biom }) -> bool`, `torba(igrac)`; signal `Dodeljeno(igrac, jele, razlog)`.

### Plac skrivalice (22.12.) – spajanje, ciljevi, bina **(kod gotov; čeka probu u Studiju)**
- Predlog koji je Nikola odobrio: https://claude.ai/artifact/KAZoccin9evJ6Qfgssu9ng. Test: `python3 testovi/spajanje.py <luau>`.
- Server `Plac/Spajanje` (svi zahtevi, ciljevi) i `Plac/PlacPrikaz` (čvrsti delovi i atributi). Deljeno `Plac/{KonfigSpajanja (brojke), SpajanjeLogika}`.
  Klijent `Plac/{PlacSvet (jele, tajmeri, dugmad na placu), PlacProzori, Skrivalica.client}`; dugmad levo "Grove" i "Cabin".
- Signali: `Spajanje.Spojeno(igrac, jela, saDrugom)`, `Spajanje.MestoOtvoreno(igrac, mesto)`.
- `Plac_N.Skriv`: `Mesto_1..10` (`TD_Mesto`, `TD_Stanje` `Prazno|Raste|Zakljucano`, `TD_Jela` = `"biom|nivo|sreca"`, `TD_Pocetak`, `TD_Kraj` unix s),
  `Drug_1` (vlasnik), `Drug_2` (gost) (`TD_Jela`, `TD_Ime`, `TD_Potvrdio`), `Bina_1..3` (`TD_Jela`, `TD_JelaId`, `TD_Otvara`). Plac: `TD_Stepen` 0 (slobodan) do 4.
  Server ne pravi modele jela; klijent crta prave samo u blizini.
- Modeli idu u `ServerStorage.TillDawn.Plac.Modeli`: `Plac_Stepen_1..4`, `Plac_Panj`, `Plac_Panj_Kamen`, `Plac_Zakljucano`, `Plac_Bina`,
  `Plac_Koliba`, `Plac_Sto_Ogledalo`, `Plac_Panj_Drug`, `Plac_Slobodan`. Dok modela nema, prave se prosti delovi (atribut `TD_Privremeno`).
  Sudar uvek prave nevidljivi delovi iz `PlacPrikaz` (tabela `SUDAR`); modeli se uvoze sa `CanCollide = false`.
- Lokalno na placu: `-Z` = ulaz ka trgu, `+X` = LEVO od igrača koji ulazi. Mere su u `KonfigPlaca`.
- Bina (24.12.): jele iz ranca čekaju na 3 mesta (`SpajanjeLogika.naBinu`; jele iz runde odmah zauzmu sva mesta), E otvara baš tu jelu,
  na prazno mesto dođe sledeća. Pad, trzanje i senke nagrada crta `Plac/BinaMamac`. Prozora posle runde nema: na ekranu pobede iskoče slike dobijenih jela i novčića (`Ranac/NagradePrikaz`, Nikola 29.12.: slike, ne tekst).
- `UIDogadjaji.OtvoriJele:Fire(jele)` pušta otvaranje (1 do 3 jele), `UIDogadjaji.TraziProzor:Fire("Otvaranje")` otvara prozor.

### Novčići (25.12.) – valuta koja ubrzava spajanje **(kod gotov; čeka probu u Studiju)**
- Nikola izabrao: sa poda u šumi + nagrada za rundu; na placu novčići skrate 25 % čekanja, jednom po jeli (Nikola 28.12.; 1 novčić = 2 s). Celu jelu odmah završi samo Robux ("Finish now").
- Spajaju se samo dve iste jele (isti biom i nivo), najviše do 4 zvezdice. Trajanje: 2 zvezdice = 1 min, 3 = 2, 4 = 4. Brojke: `KonfigSpajanja`.
- Šansa za jake powerupe raste sa zvezdicama (bar duplo po spajanju): `KonfigOtvaranja.TEZINE_POWERUP[biom].poNivou`. Prikaz igraču računa isto: `OtvaranjeLogika.jaki / sansaJakih / putaBolje`.
- Fajlovi: deljeno `Novcici/{KonfigNovcica (brojke), NovciciLogika}`, server `Novcici/{Novcici, Pokreni.server}`, klijent `Novcici/Novcici.client`.
  Test: `python3 testovi/pokreni_novcici.py <luau>`; ubrzavanje je u `testovi/spajanje.py`.
- `profil.novcici` (kreće od 0; stare `pare` se ne prenose). Menja se samo kroz `Profili.izmeni`. HUD gore levo = `Novcici` + `TD_RundaNovcici`.
- Runda: server rasporedi grupe po biomu i pošalje spisak tragačima (`Novcici_Mesta`), sam meri dodir i javi `Novcici_Uzet`. Nema delova u svetu.
  Nađeno ide u profil kad igrač izađe iz runde; `Novcici_Nagrada(iznos)` javi klijentu koliko je upisano (kartica na kraju runde). Botovi ne skupljaju, Listener ih ne vidi.
- Nagrada: svako 10, preživeo +15, Listener do +40 po udelu uhvaćenih i +15 za sve. Ko sam izađe dobija samo nađeno.
- `Plac_Ubrzaj(mesto) -> (ok, razlog?)`; cena `SpajanjeLogika.cena(ostalo)`, `KonfigSpajanja.SKRACENJE` i `SEKUNDI_PO_NOVCICU`. Razlozi: `NemaNovcica`, `VecSkraceno` (`Mesto.skraceno`, atribut `TD_Skraceno`).
- **Skinovi se kupuju novčićima, iz jela više ne ispadaju (Nikola 1.1.2027).** Jela daje samo powerupe (`KonfigOtvaranja.UDEO` 53/47). Cene po retkosti: `KonfigSkinova.CENA`,
  `K.cena(skin)` je nil za ono što se ne prodaje (`NIJE_NA_PRODAJU`: Listener Sense, dok ga pogled čuvara ne crta). Skine i upiše `Inventar.kupiSkin`. Prozor: koliba, kartica Skins.
- Slika samo novčića: `SlikeUI.novcic(roditelj)`; broj sa zarezima: `UIFormat.novcici(n)`.

### Tutorijal (25.12.) – nov igrač uči dok igra **(čeka probu u Studiju)**
- Fajlovi: deljeno `Tutorijal/{KonfigTutorijala (tekstovi, brojke), TutorijalLogika (redosled koraka)}`, server `Tutorijal/{Tutorijal, Pokreni.server}`,
  klijent `Tutorijal/{Tutorijal.client, Kartica (tekst zadatka malo ispod sredine ekrana, bez podloge), Strelica}`. Test: `python3 testovi/pokreni_tutorijal.py <luau>`.
- `profil.tutorijal`: `Tut_Poklon` (nov igrač, dobio prvu jelu), `Tut_Runda` (prva runda kao tragač), `Tut_Cuvar` (bio Listener), `Tut_Kraj`.
  Ko je igrao pre tutorijala dobije sve odmah i ne vidi ništa.
- Runda: `TutorijalLogika.prvaRunda(tutorijal)` = težina za čuvara 0 (Listener može da bude samo ako su svi u rundi novi).
- Prva runda: posle prve jele korak „Grab the coins“ (server preko `Novcici.dodajBlizu(igrac)` stavi grupu blizu), pa objašnjenje; svaki tekst u rundi ima rok (`KonfigTutorijala.TRAJE`).
- Posle prve runde server dopuni ranac do jednog para; prvo spajanje (`PrvoSpajanje`) = 20 novčića i kraj. `Tutorijal_Preskoci()` = kraj bez nagrade.
- Proba u Studiju: `workspace.TD_BezCuvanja = true` pre Play-a (svaki put nov profil).
- Dugme "Test tutorial" (privremeno, samo Studio i vlasnik igre): `Tutorijal_Proba(da)` -> `Profili.proba(igrac, da)`. Dok traje, igrač ima prazan profil koji se ne čuva, a pravi čeka i samo se on čuva. Gasi se sa `KonfigTutorijala.PROBA_DUGME = false`. Kad stigne prodaja za Robux, kupovina u probi mora u pravi profil.

### T7 Plac – `ServerScriptService.TillDawn.Plac.Plac` **(T7, gotovo)**
- Fajlovi: server `ServerScriptService/TillDawn/Plac/{Plac.luau, Pokreni.server.luau}`, deljeno
  `ReplicatedStorage/TillDawn/Plac/{KonfigPlaca, PlacLogika, PlacKlijent}`, klijent `StarterPlayerScripts/TillDawn/Plac/Plac.client.luau`.
  Testovi: `python3 testovi/plac_pokreni.py <luau>`.
- **Nova igra (20.12.):** 10 placeva 60 × 60 u bazi 4 × 4 (plan trga v3), centri i smer kapije u `KonfigPlaca.PLACEVI`.
  Koriste se samo dodela i spawn kod ulaza (mesta za spajanje: odeljak iznad). Stari gaj (`STARI_GAJ`), dugmići, zarada $/s, offline i Keep/Sell su isključeni
  (`KonfigPlaca.DUGMAD_UKLJUCENA / ZARADA_UKLJUCENA / ODLUKE_UKLJUCENE = false`); opis ispod važi kad se uključe.
- U igri: `workspace.TillDawn_Placevi.Plac_1..10` (Model; pivot = centar placa na tlu, napred `-Z` = ulaz, gleda ka trgu;
  PrimaryPart `Centar` = nevidljiva ploča 60 × 60, pa `GetBoundingBox()` = ceo plac). Atributi `TD_Broj`, `TD_Vlasnik` (UserId, 0 = slobodan).
  Podfolderi `Gaj` (oznake `Slot_N` + jele `Jela_<vrsta>` sa `TD_Uid`, `TD_Vrsta`, `TD_Slot`, `TD_Bound`, `TD_Keep`, `TD_Vlasnik`),
  `Kupljeno` (`<dugmeId>` modeli), `Dugmad` (`Dugme_<id>`, atribut `TD_Dugme`). Centar placa: `KonfigPlaca.PLACEVI` (više ne blokaut).
- `Plac.placIgraca(igrac) -> Model?`, `Plac.vlasnik(plac) -> Player?`
- `Plac.posadi(igrac, vrstaId, slot?) -> JelaUGaju?` (upis u gaj + kolekciju; nil = gaj pun ili nema placa; za Retku+ šalje `Plac_PitajOdluku`)
- `Plac.ukloni(igrac, uid) -> JelaUGaju?` (kopija; pamti slot) · `Plac.vrati(igrac, jela) -> boolean` (isti slot ako je slobodan)
- `Plac.postaviBound(igrac, uid) -> boolean` (T11 u `Ciklus.Zora`; skida Keep, kolekcija `bound += 1`)
- `Plac.jeKeep(igrac, uid) -> boolean`, `Plac.najredjaNezasticena(igrac) -> JelaUGaju?` (nije Bound; retkost, pa zarada, pa starija)
- `Plac.zaradaPoSekundi(igrac) -> number` (gaj + Keep + bonusi placa), `Plac.modelJele(igrac, uid) -> Model?`,
  `Plac.naPlac(igrac)` (postavi lik na spawn placa; T10 „buđenje u bazi”), `Plac.efekti(igrac) -> Efekat` (zbir kupljenog za T11:
  `zid`, `svetlo`, `upozorenje`, `zamka`, `zvono`, `krug`, `radnik`), `Plac.oprema(igrac) -> { [mesto]: Efekat }` (T5: `bukaKoraka`,
  `bukaJele`, `fenjerPrivlaci`, `brzinaNosenja`).
- Signali: `Plac.Dodeljen(igrac, plac)`, `Plac.Kupljeno(igrac, dugmeId)`, `Plac.Odluka(igrac, uid, "Keep" | "Sell")`
- Isplata gaja na `KonfigPlaca.ISPLATA_SEKUNDI` (2 s, razlog `"Gaj"`); Player atribut `TD_Zarada` = $/s sada (UI broji glatko).
  Offline rast pri ulasku (`PlacLogika.offlineIsplata`: Ekonomija.offlineZarada × bonusi, do 8 h), razlog `"Offline"`, poruka igraču.
- Keep: traje do `Ciklus.Dan` (briše se). Ako T11 (`Noc`) ne postoji, T7 sam u `Ciklus.Zora` daje Bound svim Keep jelama (za probu).
  Bez odgovora za `ODLUKA_SEKUNDI` (20 s) = Keep.
- Kupovina: dodir dugmeta (samo vlasnik) ili `Plac_Kupi(id)` (12 studova od dugmeta). Dugmići i brojke: `KonfigPlaca.DUGMICI`
  (23 dugmeta; oprema ima polje `oprema` = mesto `Noge`/`Jela`/`Fenjer`/`Sanke`, ide u `profil.oprema`, prva se sama opremi).
  `Oprema_Opremi(id)` opremi kupljenu. Player atributi `TD_Oprema_<Mesto>` = id.
- Peddler: `TD_Peddler` sa mape ili `workspace.TillDawn_Placevi.Peddler`; ProximityPrompt sa atributom `TD_Peddler`.
  `Plac_Prodaj(uid)` radi do 16 studova od Peddlera. Prozor Peddlera (lista jela, Sell, potvrda za Bound) pravi T7 klijent
  (`TD_PlacRezervni`); signal `ReplicatedStorage.TillDawn.Plac.PlacKlijent.PeddlerOtvoren` za druge. Keep/Sell prozor je T8;
  T7 ima rezervni samo dok `ReplicatedStorage.TillDawn.UI` ne postoji.
- Šabloni: `ServerStorage.TillDawn.Plac.Modeli.<dugmeId>` | `Dugme` | `SlotOznaka` | `Peddler` | `Saksija` | `Saksija_Bound` (T9),
  jele `ServerStorage.TillDawn.Jele.Jela_<id>` (T2). Dok ih nema, T7 pravi privremene delove. Spisak: `/mnt/project-files/till_dawn/T7_plac/MODELI_ZA_T9.md`.

### T8 UI – klijent, `StarterPlayerScripts.TillDawn.UI` **(T8, gotovo)**
- Fajlovi: klijent `StarterPlayerScripts/TillDawn/UI/` (`Pokreni.client.luau` + moduli Hud, Poruke, KompasPrikaz, Kolekcija,
  Dugmad, KeepSell, Hvatanje, Stil, Stanje, Demo); deljeno `ReplicatedStorage/TillDawn/UI/{UIDogadjaji, Kompas, UIFormat}`.
  Testovi: `python3 testovi/pokreni_ui.py <luau>`.
- Šta se vidi: `UI/KonfigPrikaza` (sakriveno od 23.12.: podešavanje hoda, kamera, Collection). Sitan FPS: `FpsPrikaz.client`.
- ScreenGui-ji: `TillDawn_UI` (DisplayOrder 10), `TillDawn_Dugmad` (6, dugmad na dodir), `TillDawn_Hvatanje` (100), `TillDawn_UIDemo` (samo Studio).
- Čita: `ProfilKlijent` (pare/s, kolekcija), atribute `Pare`, `Faza`, `FazaKraj`, `BrojNoci`, `TD_Nosi`, `TD_Pomaze`, `TD_Cucanj`,
  `TD_Fenjer`, `TD_Uhvacen`; remote-ove `Poruka`, `Plac_PitajOdluku`, `Cuvar_Smer`, `Hvatanje`.
- Šalje serveru samo `Plac_Odluka(uid, "Keep" | "Sell")` iz prozora Keep/Sell. Kad rok istekne prozor se samo zatvori:
  **T7 odlučuje šta je podrazumevano** (predlog: Keep). Kupovine (`Plac_Kupi`, `Plac_Prodaj`, `Oprema_Opremi`) ostaju T7
  (dugmići na placu / Peddler); ako T7 zatreba prozor, dogovor ide ovde.
- `ReplicatedStorage.TillDawn.UI.UIDogadjaji` (samo klijent): `Grab(jela: Model?)`, `Crouch(cuci: boolean)`, `Lantern(upaljen: boolean)`
  okidaju **samo dugmad na telefonu** (tastaturu, gamepad i prompt "Pick up" drži T5). Grab se vidi samo dok nosiš (Drop/Plant).
  `OtvorenProzor(ime?)` ("Kolekcija" / "KeepSell" / nil), `Poruka:Fire(tekst, vrsta?, trajanje?)` = lokalna poruka istog izgleda kao remote `Poruka`.
- `ReplicatedStorage.TillDawn.UI.Kompas` (čista matematika): `svetskiUgao(od, ka)`, `naEkranu(ugao, lookX, lookZ)`, `opisSmera(ugao)`.
- Hvatanje: mirno zatamnjenje ~0,8 s, tekst "<Cuvar> found you." / "You wake up back at camp.", drži se dok je `TD_Uhvacen` (najviše +4 s).
  Zvuk hvatanja pušta T10/T12, UI ga ne pušta.
- Demo (samo u Studiju, dugme "UI demo" levo): lažni dan/noć, profil, Keep/Sell, kompas, hvatanje, poruke; samo lokalno.

### Skrivalica nit B – Buka i Skrivanje **(nit B, gotovo 22.12., čeka probu u Studiju)**
- Fajlovi: server `ServerScriptService/TillDawn/Buka/{Buka.luau, Pokreni.server.luau}` i `.../Skrivanje/{Skrivanje.luau, Pokreni.server.luau}`,
  deljeno `ReplicatedStorage/TillDawn/Buka/{KonfigBuke, BukaLogika}` i `ReplicatedStorage/TillDawn/Skrivanje/KonfigSkrivanja`,
  klijent `StarterPlayerScripts/TillDawn/Buka/BukaZnak.client.luau` i `.../Skrivanje/Skrivanje.client.luau`. Testovi: `python3 testovi/pokreni_buka.py <luau>`.
- **Buka** (`ServerScriptService.TillDawn.Buka.Buka`): server meri pređeni put lika svakih 0,1 s (ne veruje klijentu), broji korake
  i prijavljuje buku po koraku: trk 0.85 > hod 0.35 > čučanj 0.04 (čučanj važi samo uz `TD_Cucanj` I stvarno sporo kretanje).
  Doskok sa visine 0.6. Granje: server indeksira `workspace.Mapa.Objekti` (atribut `Vrsta`: Mlada, Obicna, Suva, ZbunS/K/Suvi,
  poluprečnici u `KonfigBuke.GRANJE_VRSTE`); prolaz kroz granje = buka (čučanj 0.3, hod 0.55, trk 0.8) + `Buka_Granje`
  (zvuk šuškanja iz atlasa `KonfigBuke.GRANJE_ZVUK_ID`, merač buke skoči i zatrese se; bez natpisa, Nikola 22.12.).
  - `Buka.prijavi(pozicija, jacina, izvor?, vrsta?, domet?) -> boolean` (bilo koji zvuk: powerupi, botovi; vrsta "Korak"/"Granje"/"Doskok"/"Vadjenje"/"Powerup";
    domet = studova umesto po jačini; false = powerup ga utišao), `Buka.filter` (postavlja samo Powerupi), `Buka.poslednja(igrac)`, `Buka.brzina(igrac)`, signal `Buka.Zvuk(pozicija, jacina, izvor, domet?)`.
  - Čuvar čuje do `KonfigBuke.DOMET_SLUHA * jacina` studova (140: trk ~119, hod ~49, čučanj ~6). `BukaTalas` ide samo igračima
    sa `TD_Uloga == "Cuvar"` u tom dometu; zvuk samog čuvara se ne šalje.
  - Buku prave `TD_Uloga == "Tragac"` sa `TD_Stanje` Aktivan (Pao puzi sa 0.06). Bez runde (`TD_Runda_Faza` nil) svi osim čuvara.
  - Studio: `workspace:SetAttribute("TD_BukaProba", true)` = svaki zvuk se vidi kao kugla dometa.
- **Skrivanje** (`ServerScriptService.TillDawn.Skrivanje.Skrivanje`): `obori(igrac, cuvar?) -> boolean` (false ako nije Tragac+Aktivan),
  `podigni(igrac, pomagac?) -> boolean`, `ispadni(igrac)`, `stanje(igrac)`; signali `Oboren(igrac, cuvar?)`, `Podignut(igrac, pomagac?)`, `Ispao(igrac)`.
  - Oboren puzi 20 s (`KonfigSkrivanja.PUZANJE_SEKUNDI`), brzina × 0.45, bez skoka i čučnja. Player atributi `TD_Stanje`, `TD_PaoDo`
    (GetServerTimeNow kad ispada), `TD_Dize` (UserId pomagača) i `TD_DizeOd`. Humanoid `TD_Puzanje` dok puzi.
  - Drugi tragač drži "Help up" (prompt na klijentu, `Skrivanje_Pomoc`) 2,5 s do 9 studova; server meri vreme i razdaljinu.
    Dok ga diže, odbrojavanje stoji. Podignut nastavlja bez posledica.
  - Ispadanje: `TD_Stanje = "Ispao"`, signal `Ispao`, remote `Hvatanje("The Listener")` + `TD_Uhvacen` (UI.Hvatanje zatamni),
    pa `Plac.naPlac(igrac)` (ili `LoadCharacter`). Bez runde se posle vraća na Aktivan (proba).
  - `TD_Stanje` se vraća na "Aktivan" kad se promeni `TD_Uloga` (Runda postavlja uloge na početku i kraju).
  - Studio: `igrac:SetAttribute("TD_ProbaObori", true)` sa servera obori tog igrača.
- Iz Nosenje (T5) je ugašeno podizanje jela i sadnja (`KonfigNosenja.PODIZANJE_UKLJUCENO = false`); čučanj i fenjer rade, čučanj ne radi dok puziš.

### Skrivalica nit R – Runda **(nit R, gotovo 22.12., čeka probu u Studiju)**
- Fajlovi: server `ServerScriptService/TillDawn/Runda/{Runda.luau, Pokreni.server.luau}`, deljeno
  `ReplicatedStorage/TillDawn/Runda/{KonfigRunde, RundaLogika, RundaKlijent}`, klijent `StarterPlayerScripts/TillDawn/Runda/RundaHud.client.luau`.
  Testovi: `python3 testovi/runda.py <luau>`.
- Tok: `Plac` (40 s, čeka `MIN_PRAVIH` igrača; botovi popune do `MIN_UCESNIKA` = 3) -> `Glasanje` (15 s, 2 random bioma) -> `Noc` (svi u biom; čuvar na sredini, tragači
  raštrkani ≥320 studova od njega) -> `Svitanje` (zadnjih 30 s od 180) -> `Kraj` (5 s ekran pobede) -> svi `Plac.naPlac`.
- API: `Runda.faza()`, `Runda.biom()`, `Runda.uloga(igrac)`, `Runda.ucesnici()` (još u rundi), `Runda.cuvar()`, `Runda.ispadni(igrac, razlog?)`,
  `Runda.preskoci()` (Studio). Signali `Pocela(biom, cuvar: Player?, tragaci)`, `Svice()`, `Zavrsena("Tragaci"|"Cuvar")`, `FazaPromenjena(faza)`.
- workspace atributi: `TD_Runda_Faza`, `TD_Runda_FazaKraj` (kraj trenutne faze, 0 = čeka igrače), `TD_Runda_Biom`, `TD_Runda_Kraj`,
  `TD_Runda_SvitanjeOd`, `TD_Runda_Opcije` ("Sever,Jug"), `TD_Runda_Glasovi` ("3,2"), `TD_Runda_Pobednik`, `TD_Runda_Preostalo`,
  `TD_Runda_Ukupno`, `TD_Runda_Uhvaceno` / `TD_Runda_Treba` (od 4 tragača čuvar pobeđuje kad u zoru ima bar pola uhvaćenih; ko tad stoji je ipak preživeo), `TD_Runda_Cekanje` ("1/2"), `TD_Runda_Broj`, `TD_Runda_Ishod` (JSON spisak za ekran kraja, čita se sa `RK.ishod()`). Player: `TD_Uloga`, `TD_Glas`. Čitanje: `Runda.RundaKlijent`.
- Preskakanje (23.12.): dugme pod tajmerom / taster K. Van runde Player atribut `TD_Preskace = true` (važi za jednu rundu, `spremni()` ga izostavi).
  U rundi "Leave round" -> signal `Runda.Preskocio(igrac)` pa `Runda.ispadni(igrac, "Preskocio")`; ta runda se ne broji u statistiku.
  Čuvar ne može da izađe osim u Studiju i vlasnika igre (tada tragači pobeđuju).
- Prijatelji (24.12.): tragači koji su Roblox prijatelji stvore se jedan pored drugog (`PRIJATELJ_RAZMAK` 8–14 studova; i preko zajedničkog
  prijatelja, `RundaLogika.grupisi`). Čuvar je uvek sam. Studio: `workspace.TD_Runda_Prijatelji = true` = svi su prijatelji.
- Remote `Runda_Glas(biom)` KS: samo u fazi Glasanje, samo ponuđen biom.
- Čuvar: težina `1 + brojacCuvar` (profil v2), može 2x zaredom. Sa 1 igračem (Studio) nema čuvara.
- Kraj: Čuvar pobeđuje kad nijedan tragač nije `Aktivan`; kad svane pobeđuju tragači ako bar jedan nije `Ispao` (i onaj koji puzi).
  Čuvar izađe iz igre = tragači pobeđuju. Tragač umre (reset) = ispada.
- Granice: u rundi sektor ±46° oko ose bioma i r 380–1490 (server vraća na poslednju dobru tačku).
  Igrač vidi ledenu barijeru umesto teksta: `Runda/Barijera.client` + `BarijeraLogika`, 4 studa unutar granice, čvrsta samo kod tog igrača; van runde igrač ostaje u bazi
  (kvadrat ±175), inače `Plac.naPlac`. Plac ne vraća na plac lik igrača čija je uloga Tragac/Cuvar (novi lik u rundi).
- Veze: zove `Cuvar.postavi` na početku i `Cuvar.skini` na kraju; sluša `Skrivanje.Ispao`; svetlo je lično (na placu dan i dok traje runda).
- Studio: `workspace.TD_Runda_Preskoci = true` (sledeća faza; sa 1 igračem pokreće rundu), `workspace.TD_Runda_Min = n`.

### Botovi (skrivalica) – `ServerScriptService.TillDawn.Botovi` **(22.12., čeka probu u Studiju)**
- Fajlovi: server `ServerScriptService/TillDawn/Botovi/{Botovi, BotLik, BotKretanje, BotTragac, BotCuvar, Pokreni.server}`, deljeno
  `ReplicatedStorage/TillDawn/Botovi/{KonfigBota (brojke), BotLogika, BotIgrac, Ucesnici}`. Testovi: `python3 testovi/pokreni_botovi.py <luau>`
  (i simulacija 240 noći bez prepreka).
- **U rundi ima učesnika koji nisu Player.** Bot je tabela koja glumi Player (`Character`, `Parent`, `UserId` < 0, `DisplayName` "[BOT] ...",
  `GetAttribute`/`SetAttribute`/`GetAttributeChangedSignal`). Dolazi u `Runda.ucesnici()`, `Runda.cuvar()`, `Runda.Pocela` i u signalima
  Skrivanje/Cuvar/Buka. Nema profil, plac ni ekran (`RemotesServer.posalji` ga preskače). `typeof(bot) ~= "Instance"`.
- `ReplicatedStorage.TillDawn.Botovi.Ucesnici` (server i klijent): `svi()` = igrači + botovi (**umesto `Players:GetPlayers()`** za sve što
  važi za učesnike runde), `botovi()`, `jeBot(p)`, `odVrednosti(v)`, `zaSlanje(p)` (bot preko remote-a ide kao model), `poId(userId)`, `pratiBotove(fn)`.
- Model bota je u `workspace.TillDawn_Botovi`, oznaka CollectionService `TD_Bot`; na njemu su atributi `TD_Uloga`, `TD_Stanje`, `TD_Cucanj`...
- workspace atribut `TD_Runda_CuvarBot` = true kad je čuvar ove runde bot (HUD treba da ga označi).
- Uloge deli Runda isto kao igračima. Botovi se prave na početku noći i nestanu na kraju ili kad ispadnu, pa ih pravi igrač zameni sledeće runde.
  Kad u rundi ostanu samo botovi, runda se odmah završava (pobeda čuvara).
- Bot tragač: jele preko `JeleSuma.slobodne / uzmiBot / vadi / pusti` (dok toga nema, luta), beži ili čuči kad je čuvar blizu, diže oborene
  preko `Skrivanje.pomozi(pomagac, oboren, drzi)`. Bot čuvar: samo `Buka.Zvuk` (isti domet kao igrač, sa greškom) i `Cuvar.zgrabi(bot)`.
- Studio: `workspace.TD_Runda_Botova = n` (tačan broj, 0 = bez), `workspace.TD_Runda_Cuvar = "Bot" | "Igrac"`.

### Skrivalica – Otvaranje jela **(22.12., čeka probu u Studiju)**
- Fajlovi: server `ServerScriptService/TillDawn/Otvaranje/{Otvaranje.luau, Pokreni.server.luau}`, deljeno
  `ReplicatedStorage/TillDawn/Otvaranje/{KonfigOtvaranja, OtvaranjeLogika}` i `ReplicatedStorage/TillDawn/Powerupi/KonfigPowerupa`,
  klijent `StarterPlayerScripts/TillDawn/Otvaranje/{Otvaranje.client, RezervnaPredstava}`. Testovi: `python3 testovi/otvaranje.py <luau>`.
- `Otvaranje.otvori(igrac, { jelaId, ... })`, signali `Otvaranje.Otvoreno(igrac, rezultat)` i `Otvaranje.Vidjeno(igrac, jelaId)`. Server izvuče nagradu i upiše je u profil
  **pre** animacije. Ko dodaje jele igraču: samo `Inventar.dodajJelu` u `Profili.izmeni`, UI ih sam prikaže.
- **Šanse, sreća po nivou i pity su samo u `KonfigOtvaranja`.** Prozor pokazuje iste brojke koje server koristi.
  Pity ključevi u profilu: `Jela_Rare` (svi biomi zajedno), `Jela_<biom>_Legendary|Mythic`.
- `KonfigPowerupa.POWERUPI` = spisak 24 powerupa (id, ime, opis, strana, biom, retkost, pasivni, upotrebe). Efekti: odeljak "Powerupi u rundi".
- Predstavu crta tema `OtvaranjeFX` (druga nit). Dok je nema ili ako pukne, radi `RezervnaPredstava` (prosta karta).
- Početak runde ne prekida otvaranje (24.12.): igrač se normalno prebaci u biom, započete jele otvori do kraja, pa nastavi. Ako još nije
  tapnuo, nagrada se traži 3 s pre runde (server u rundi odbija `Otvaranje_Otvori`). Prekidaju ga samo smrt i `TD_Stanje == "Pao"`.
  Dok traje, **lokalni** atribut igrača `TD_Otvara = true` (vidi ga samo njegov klijent): RundaHud i Cuvar čekaju da se završi.
- Objava: tek kad je karta viđena. Legendary/Mythic ovaj server, Secret svi serveri (MessagingService `TillDawn_RetkoOtvaranje`).
- Player atributi `TD_ManjeTresenja`, `TD_PreskociAnimaciju` (Settings meni, čuva `PodesavanjaServer`).
  `profil.tutorijal`: `Otvaranje_Prvo`, `Otvaranje_Vidjeno_<retkost>` (Legendary+ se preskače tek kad je jednom viđen).

### Powerupi u rundi – `ServerScriptService.TillDawn.Powerupi.Powerupi` **(23.12., čeka probu u Studiju)**
- Fajlovi: server `Powerupi/{Powerupi, EfektiTragaca, EfektiCuvara, Radnje}.luau`, deljeno `ReplicatedStorage/TillDawn/Powerupi/{KonfigPowerupa
  (spisak), KonfigEfekata (sve brojke), PowerupLogika}`, klijent `StarterPlayerScripts/TillDawn/Powerupi/{Powerupi.client (dugme), PowerupTegla (izgled dugmeta), VizEfekti (crtanje, zvuk)}`.
  Dugme je tegla iz kolibe: spreman svetli, efekat = svetlo koje curi, hlađenje = ikonica se puni odozdo, pečat = preostali pritisci. Stanje računa `PowerupLogika.prikaz`.
  Test: `python3 testovi/pokreni_powerupi.py <luau>`.
- Svako nosi izbor iz kolibe za svoju ulogu (`izabraniPowerup` / `izabraniCuvar`), jedan komad po rundi. Pritisak (Q, L1, dodir) troši upotrebu tek kad
  efekat uspe. Pasivni troši jednu upotrebu kad se runda završi za tog igrača. Botovi ih nemaju. Oboren: njegovi efekti prestaju.
- `Powerupi.upotrebi(igrac, smer)`, `Powerupi.stanje(igrac)`, signal `Upotrebljen(igrac, id)`.
- Kuke koje su dodate u druge teme: `Buka.filter`; `Skrivanje.izmakni(igrac, cuvar) -> boolean` (true = `obori` vraća false);
  `Cuvar.omami(igrac, s)`, `Cuvar.sledeciDomet(igrac, mnozilac)`, `Cuvar.podZemlju(igrac, da, zgrabiPosle?)`;
  `Runda.premesti(igrac, oko?, daljina) -> Vector3?`.
- `workspace.TillDawn_Powerupi` = nevidljivi znaci `Zamka` i `Vrana` (klijent crta model). Phantom Twin je lik sa oznakom i atributom `TD_Dvojnik`,
  obučen preko `Cuvar.postavi`; nije u `Ucesnici`, ali JESTE u `Cuvar.cuvari()` dok traje.
- Lokalni atributi (piše klijent sebi): `TD_BukaNajvise` (merač buke), `TD_VidiJeleDo`, `TD_VidiJeleKrug` (JeleSumaKlijent).
- Zvuk: `KonfigEfekata.ZVUK_ID` prazan dok se `izvoz/powerupi_zvuk` ne uveze; do tada slični zvuci iz otvaranja.
- Studio: `igrac:SetAttribute("TD_ProbaPowerup", "DeadAir")` sa servera = taj powerup odmah, bez trošenja (nil = skini).

### L Cuvar (skrivalica) – `ServerScriptService.TillDawn.Cuvar.Cuvar`
- Fajlovi: server `ServerScriptService/TillDawn/Cuvar/{Cuvar.luau, Pokreni.server.luau}`, deljeno
  `ReplicatedStorage/TillDawn/Cuvar/{KonfigCuvara, CuvarLogika}`, klijent `StarterPlayerScripts/TillDawn/Cuvar/Cuvar.client.luau`.
  Testovi: `python3 testovi/pokreni_cuvar.py <luau>`. Uvoz modela/animacija: `izvoz/listener/PROCITAJ.md`.
- `Cuvar.postavi(igrac) -> boolean` (Runda na početku runde: igrač postaje The Listener), `Cuvar.skini(igrac)`
  (pre vraćanja na plac), `Cuvar.jeCuvar(igrac)`, `Cuvar.cuvari() -> { Player }`. Ako se `TD_Uloga` promeni u nešto
  drugo od `"Cuvar"`, Cuvar sam zove `skini`. Novi lik (smrt/LoadCharacter) dok je čuvar = ponovo obučen.
- Signali: `Cuvar.Zgrabio(cuvar, tragac)` (statistika „uhvatio“), `Cuvar.Promasio(cuvar)`.
- Izgled: lik igrača ostaje (kolizija, kretanje), ali je nevidljiv svima (i svetla/čestice u njemu ugašene);
  model `ServerStorage.TillDawn.Cuvar.TheListener` zavaren za koren (dok ga nema: zamenski od delova).
  Animacije pušta server po brzini (`KonfigCuvara.ANIMACIJE`, id-jevi posle Publish).
  Atribut lika `TD_Listener = true`; Humanoid `BrzinaMnozilac = KonfigCuvara.BRZINA_MNOZILAC` (posle čučnja se vraća).
- Zgrabi: remote `Cuvar_Zgrabi()` (KS). Server: najbliži `Tragac` sa `TD_Stanje` "Aktivan" (ili nil) u dometu
  (`ZGRABI_DOMET` + tolerancija, visina, ugao ispred). Pogodak -> `Skrivanje.obori(tragac, cuvar)`
  (bez teme Skrivanje: samo `TD_Stanje = "Pao"`), čuvar stoji `ZGRABI_TRAJANJE`. Promašaj -> stoji `PROMASAJ_STOJI` (2 s).
  Stajanje = `HumanoidRootPart.Anchored` na serveru; Player atribut `TD_CuvarStojiDo` (GetServerTimeNow).
- Pogled (klijent, samo dok je `TD_Listener`), od 22.12. pravi 3D svet umesto crnog ekrana:
  `CuvarSvet` = crno-siv svet (crna magla, `KonfigCuvara.POGLED`), `CuvarTlo` = mreža linija po snegu (`TLO_*`) + Highlight obrisi po pravom
  obliku najbližeg drveća, kamenja i zgrada; pauzira `Svetlo.client` preko `Ciklus_Pauza`.
  `CuvarSkriva` = lokalno sakrije sve što odaje tragače (likovi, senke, fenjeri, čestice, imena, oblačići četa, otisci) i
  `TillDawn_Jele`. **Ko doda nešto novo u svet što odaje tragače van njihovog lika, dodaje folder u `CuvarSkriva.FOLDERI`.**
  Tragač sa `TD_Stanje == "Pao"` se vidi stalno, kroz sve. 2D linije: talasi iz `BukaTalas` (`(pozicija, jacina 0..1)`).
  Dugme Grab: E / levi klik / R2 / dugme na telefonu (ContextActionService).
  `CuvarKamera` = prvo lice iz kosti Glava (`KonfigCuvara.KAMERA`; poštuje `CameraEffects` i `TD_ManjeTresenja`), nikad ne menja LookVector.
  Drži FOV samo od `Camera + 2` do `Camera - 2` sledećeg kadra. `CuvarKameraPanel` = dugme/taster V sa klizačima (Studio i vlasnik). `CuvarBoja` = treće lice: kopija modela u ViewportFrame-u, da skin bude
  u boji dok je sve ostalo sivo (`SKIN_BOJA`).
- **Pomoć bez powerupa** (`PomocCuvara`, Nikola 25.12.; važi i za bot čuvara; brojke `KonfigCuvara.SLUSA_*`, `TRAG_*`, `ZNAK_*`):
  - Slušanje: stoji 2 s -> `Buka.sluh` = 2,5x domet (trk ~300, hod ~120, čučanj ~14), dok ne krene. Player atribut `TD_Slusa`.
    Ne važi dok stoji posle hvatanja/promašaja ni pod zemljom; zvuk sa zadatim dometom se ne množi.
  - Pucanje jele: `JeleSuma` prijavi `Buka.prijavi(poz, 1, ko, "Pucanje", KonfigSuma.PUCANJE_DOMET)` (350) kad jela izađe. Quiet Hands ga utiša.
  - Trag: **čim se juriš otključa** (`TD_JuriSpremno`), nikad dok ne može da juri (Nikola 2.1.). Ako juriš ne iskoristi, opet na svakih `CuvarLogika.tragPauza(tragača)` s (1 tragač 20 s, minus 1,5 s za svakog sledećeg, najmanje 8; svež zvuk ga odloži do 6 s; samo Noc i Svitanje; runda koja je počela sa 1/2/3 tragača: 40/35/28 s (`TRAG_MALO`), i dok se najbliži šunja vreme teče upola sporije (`TRAG_SUNJANJE`)) -> `Cuvar_Znak("Trag")` 20–40 studova od najbližeg tragača na nogama;
    ide kroz `Buka.filter` (Dead Air, Not Me). Signal `PomocCuvara.Trag(cuvar, pozicija)` za bota.
  - Ko računa šta čuvar čuje zove `Buka.cuje(cuvar, pozCuvara, pozicija, jacina, domet?)`, ne `BukaLogika.cuje`.
- **Juriš preko mape** (`Jurnjava`, Nikola 27.12., kao Jason; važi i za bot čuvara; brojke `KonfigCuvara.JURI`, `MAPA`):
  - Klijent: mini mapa je uvek na ekranu (računar dole levo, na dodir gore levo); klik na nju / M / strelica gore otvori veliku mapu bioma (`CuvarMapa`). `Cuvar_Znak` pali crven okvir mini mape (`MAPA.ALARM` s); na njoj je čuvar i ono što je već čuo. Dodir mesta -> `Cuvar_Juri(x, z)`.
  - Server: `Jurnjava.spremna(igrac)`, `Jurnjava.kreni(igrac, x, z) -> (ok, razlog?)`, signali `Pocela(igrac, trajanje)`, `Stigao(igrac)`.
    Traži slobodno tlo do 40 studova oko mesta, usidri koren i vodi ga po tlu (~230 studova/s, 1,4–6 s), kroz drveće.
  - Dok juri: atribut lika `TD_Juri`, nevidljiv, ne hvata (još 1 s po dolasku), ne troši powerup, granica ga ne vraća. Deafening Bell ga zaustavi.
  - Hlađenje posle dolaska: 35 s minus 2,5 s za svakog tragača preko prvog (najmanje 15); prvi put 10 s od početka noći. Runda koja je počela sa 1/2/3 tragača: 60/55/50 s, prvi put 25 s. Hlađenje koje bi isteklo u poslednjih 35 s runde ističe 35 s pre kraja (`POSLEDNJI`, za sve runde). Igrač atribut `TD_JuriSpremno`.
  - Klijent dobije `Cuvar_JuriPut(put, od, trajanje)` i sam vodi kameru (`CuvarJuris`). Tragači vide sneg i čuju udar do 150 studova (`JurnjavaVid`).
- Samo Studio: `Cuvar.proba(igrac?)`, `Cuvar.probaTalas(pozicija, jacina)`, atribut `Cuvar_Proba = true/false`
  na `ReplicatedStorage.TillDawn` (prvi igrač postaje / prestaje da bude čuvar).

### OtvaranjeFX – predstava otvaranja jele, samo klijent **(22.12., čeka uvoz modela i probu u Studiju)**
- Fajlovi: `StarterPlayerScripts/TillDawn/OtvaranjeFX/{OtvaranjeFX, ScenaFX, NagradaFX, NatpisFX, ZvukFX, StubFX}`, deljeno
  `ReplicatedStorage/TillDawn/OtvaranjeFX/{KonfigFX, TokFX, MereFX, ModelJele}`. Testovi: `python3 testovi/pokreni_otvaranje_fx.py <luau>`.
  Uvoz modela, slika i zvuka: `izvoz/otvaranje_fx/PROCITAJ.md`. Bez uvoza radi sa prostim delovima i bez zvuka.
- `OtvaranjeFX.pusti({ jela = {biom, nivo}, brzo?, smePreskok? }) -> p` (bez yield-a; sme preko stare predstave, scena ostaje).
  `p:postaviNagradu({ tip, id, retkost, ime, opis, ikona?, nov?, slot?, smePreskok? })` (važi samo prva nagrada),
  `p:zatvori()`, `p:otkazi()` (uvek, više puta), signali `p.Karta`, `p.Kraj("Zatvoreno" | "Otkazano")`.
  Bez nagrade 10 s posle trećeg tapa predstava se sama otkaže. Greška u crtanju je takođe otkazuje (warn u Output).
  `p.Krenulo` = prvi tap (tek tad klijent traži nagradu od servera), `p.cekaTap` = još čeka igrača; jela se nikad ne otvara sama.
- Tok (23.12.): 3 tapa -> lestvica boja (jela i kamera se trzaju na svako zvonce) -> pukne -> crn model nagrade sa belim obrisom, `KonfigFX.RETKOST[r].zvona`
  udaraca zvonca -> otkrije se uz svetlo odozdo u boji retkosti (`p.Karta`). Nagrada je 3D model `Modeli.Nag_<id>` ili kopija skina.
- Više jela („Open 3“): `pusti({ jela = jele[i], grupa = jele, red = i })` redom. Koja jela puca: `nagrada.mesto` (red 1) / `mesto` u zahtevu (red > 1). Red 1: sve stoje jedna pored druge i tapovi tresu sve,
  pa puca samo prva; red > 1: kamera pređe na sledeću, bez novih tapova. `p.Dodir` = tap dok karta stoji. Svaka ima punu animaciju.
- `OtvaranjeFX.uToku() -> boolean`, `OtvaranjeFX.stub(centarPlaca, retkost)` (Legendary, Mythic, Secret; ostale ništa).
- `ModelJele.napravi(biom, nivo, rast?) -> Model` pravi jelu runde (telo i boja sjaja = biom, prstenovi = nivo, rast = koliko je veća po zvezdici).
- Scena je na `KonfigFX.SCENA`, daleko od mape, samo kod tog igrača; dok traje, `Lighting.Ciklus_Pauza = true`. Lik ostaje na placu.
- Atributi igrača: `TD_ManjeTresenja`, `TD_PreskociAnimaciju`. ScreenGui `TillDawn_OtvaranjeFX` (90), donjih 18 % ekrana je prazno.

### T10 Cuvari – `ServerScriptService.TillDawn.Cuvari.Cuvari`
- `Cuvari.probudi(cuvarIme, meta: { igrac: Player, jela: Model?, uid: string?, cilj: "Nosac" | "Gaj" })`
- `Cuvari.smiri(cuvarIme, meta)` (zora, jela prodata), `Cuvari.aktivni() -> { CuvarStanje }`
- `Cuvari.cuje(pozicija, glasnoca, izvor)` (za druge zvuke: zvono, kamen), `Cuvari.vidiSvetlo(pozicija, jacina)`
- Signali: `Cuvari.Uhvatio(igrac, cuvarIme)` (pa `Nosenje.ispusti(igrac, "Uhvacen")`, `Hvatanje` remote, buđenje u bazi),
  `Cuvari.UzeoJelu(cuvarIme, igracVlasnik, uid)`, `Cuvari.IspustioJelu(cuvarIme, uid)`
- Model čuvara: `ServerStorage.TillDawn.Cuvari.<Ime bez razmaka>` (npr. `TheListener`, T3 model).

### T11 Noc – `ServerScriptService.TillDawn.Noc.Noc`
- `Noc.meta(igrac) -> uid?` (koju jelu napadaju), `Noc.najredjaNaServeru() -> (Player?, uid?)`
- Signali: `Noc.Bound(igrac, uid)`, `Noc.Opsada(igrac, cuvarIme)`, `Noc.Odbranjeno(igrac, uid, pomagaci: { Player })`

### T12 Napetost – `ServerScriptService.TillDawn.Napetost.Napetost`
- `Napetost.dodaj(igrac, iznos, razlog)`, `Napetost.nivo(igrac) -> 0..1`, `Napetost.tisina(igrac, sekundi)`
- Šalje `Napetost_Nivo` klijentu. Mild granice: bez jump scare-a, bez krvi.

## 6. Testovi

- Čisti moduli Osnove: `python3 testovi/pokreni.py <putanja do luau>` (luau CLI sa github.com/luau-lang/luau/releases).
  Proverava tipove (`luau-analyze`) i pokreće `testovi/osnova.spec.luau`.
- Ako tvoja tema ima čiste funkcije (bez `game`), stavi ih u poseban modul i dodaj svoj `testovi/<tema>.spec.luau`.
- Čuvanje u Studiju: Game Settings → Security → Enable Studio Access to API Services, pa Play, promeni pare, Stop, Play.

### Zvuk – zvučna slika igre, samo klijent **(23.12., čeka upload i probu u Studiju)**
- Fajlovi: `StarterPlayerScripts/TillDawn/Zvuk/Zvuk.client`, deljeno `ReplicatedStorage/TillDawn/Zvuk/{KonfigZvuka (id-jevi, brojke), ZvukLogika}`.
  Fajlovi zvuka i uvoz: `izvoz/zvuk_igre/PROCITAJ.md`. Test: `python3 testovi/pokreni_zvuk.py <luau>`.
- **Tuđi kod ne mora ništa da zove.** Svako dugme (`GuiButton`) u PlayerGui samo dobije klik (van runde). `UIDogadjaji.OtvorenProzor` = otvori/zatvori,
  poruka vrste `Upozorenje` = greška, `TD_Glas` = glas, `TD_RundaJele` poraste = nagrada, `statistika.spojeno` poraste = spojeno.
- Svaki `Sound` bez `SoundGroup` u workspace-u ili SoundService-u sam ide u grupu `TillDawn_Zvuci` (klizač Sounds). Muzika neka sama uzme
  `SoundService.TillDawn_Muzika` (klizač Music). Player atributi `TD_GlasMuzike`, `TD_GlasZvuka` 0..100 (nil = 100), čuva `PodesavanjaServer`.
- Napetost: po daljini do učesnika sa `TD_Uloga == "Cuvar"` (igrač ili bot), 120 -> 20 studova. Ćuti dok je Listener pod zemljom (`TD_PodZemljom`).
  Listener ne čuje muziku straha. Tragač čuje 3D klik Listenera na 8–14 s. Remote `Napetost_Nivo` se ne koristi.

## 7. Otvorena pitanja (za Nikolu / T13)

- ODLUČENO 15.12.: Kristalna, Zlatna i Dijamantska su na istoku napolju (pojasi 2/3/3), lavirint kasnije dobija nove vrste.
- Engleska imena jela su predlog (Flicker Fir umesto „jelka sa lampicama”, jer nema novogodišnjih ukrasa).
- Brojke za Sell (300 s zarade) i offline (50%, do 8 h) su početne; balans T13.

## Prodavnica (Robux, 28.12.)

- Šta se prodaje i id-jevi sa sajta: `RS/TillDawn/Prodavnica/KonfigProdavnice`. Id 0 = još ne postoji (igrač vidi "Soon", u Studiju se kupovina glumi). `UKLJUCENA = false` -> prodavnicu vide samo vlasnik igre i Studio.
- Cene se NE pišu u kod, čitaju se sa Roblox-a (razlikuju se po zemlji).
- Samo `SSS/TillDawn/Prodavnica/Prodavnica` sme da postavi `MarketplaceService.ProcessReceipt`. Roblox-u kaže "isporučeno" tek kad je profil stvarno snimljen; isti račun se ne isporučuje dvaput (`profil.kupovine`).
- Kupljena jela ima `kupljena = true`: otvara se i spaja kao svaka, ali ne sa drugom. Oznaka ostaje i posle spajanja.
- Profil: `kupovine, starterKupljen, velikiRanac, cuvarZeton, prodavnicaBiom`. Veličinu ranca UVEK čitati sa `Inventar.ranacMax(profil)` (30, sa Big Backpack 60).
- `Profili.sacuvajSada` vraća true samo ako je stvarno upisano.
- Starter Pack (Nikola 1.1.2027): 12 jela, po 3 iz svakog bioma (`sviBiomi`), jednom. Sve kupljene jele imaju najviše zvezdica (`K.NIVO` = `KonfigProfila.NIVO_MAX`). Predlozi svih cena: `K.PREDLOG_CENA`.
- Novčići (Nikola 1.1. i 2.1.2027): `Novcici1`..`Novcici4` (300 / 800 / 2000 / 6000), idu u `profil.novcici`; najskuplji se najviše isplati. Ne nude se ako `TD_ShopSreca` nije true, jer ubrzavaju jele sa slučajnom nagradom.
- Be The Listener: `cuvarZeton` = vreme kupovine. `Runda` pita `Prodavnica.uzmiCuvara(lista)`; ne ide dve noći zaredom, prva noć novog igrača ostaje tragač.
- Atributi igrača: `TD_Shop` (vidi dugme), `TD_ShopSreca` (Roblox mu dozvoljava plaćenu sreću), `TD_VIP`, `TD_CuvarRed`. Na workspace: `TD_CuvarCeka`.
- `TextChatService.OnIncomingMessage` koristi klijent prodavnice ([VIP]); drugi neka dopune tu funkciju, ne nov callback.
- "Finish now" (proizvod `Zavrsi`, predlog 19): `Prodavnica_Zavrsi(mesto)` iz prozora jele koja raste. Ako jela poraste pre uplate, plaćeno čeka u `profil.zavrsenja` i sledeće je besplatno.
- Test: `python3 testovi/pokreni_prodavnica.py`.
