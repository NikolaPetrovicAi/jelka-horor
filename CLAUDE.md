# Pravila za ovaj repozitorijum (za sve niti)

Projekat: Roblox horor jelka tycoon. Sa Nikolom se prica na srpskom (latinica).
Sav tekst koji igrac vidi u igri (UI, natpisi, table) je na **engleskom**.

## Skripte zive SAMO ovde
- Svaka Luau skripta igre je fajl u `src/`. Rojo je ubacuje u Studio.
- **Ne menjaj kod skripti direktno u Studiju** (script edit / execute_luau koji menja `.Source`).
  Rojo ce to prepisati pri sledecoj izmeni fajla, a izmena se gubi.
- Nova skripta = novi fajl na pravom mestu u `src/`. Brisanje skripte = brisanje fajla.
- Novi folder u `src/` mora dobiti `init.meta.json` sa `{ "ignoreUnknownInstances": true }`,
  inace bi Rojo obrisao modele koji u tom folderu postoje samo u Studiju.
- Ako folder sa istim imenom vec postoji u Studiju, mora biti iste klase (Folder).

## Kako vise niti radi istovremeno
1. `git pull --rebase` pre rada.
2. Menjaj samo fajlove svoje teme. Ne preformatiraj tudje fajlove.
3. Mali commit-ovi sa jasnom porukom na srpskom (npr. `Kretanje: sprint troši manje izdržljivosti`).
4. `git pull --rebase && git push` direktno na `main`. Ako rebase prijavi konflikt u tudjem fajlu,
   ne razresavaj ga nagadjanjem – javi koordinatoru.
5. Nikolin PC sam povlaci `main` svakih 15 s (`Pokreni Rojo.bat`) i Rojo to ubacuje u Studio.

## Studio i dalje sluzi za
- uvoz i postavljanje modela, teren, svetlo, delove mape (to nije u ovom repou),
- Play test i snimke.
Studio na Nikolinom PC-u moze da koristi samo jedna nit u isto vreme.
Pre testa u Studiju proveri da je tvoj commit stigao (Output u Studiju / Rojo prozor).

## Konvencije
- Postojeci kod ne ide kroz automatsko formatiranje (da diff ostane citljiv).
- Novi moduli: `--!strict` gde je moguce.
- Server ne veruje klijentu (RemoteEvent provere na serveru).
