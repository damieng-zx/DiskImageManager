# Disk copy protections

Disk Image Manager examines side 0 of a disk image. It can recognise a loader by a **signature** (specific bytes in a sector) or by a **fingerprint** (a pattern of sector headers, sizes and controller flags). Both checks run automatically. Check the edition and side when comparing results. The same title can use different loaders on different releases.

| Protection | Platforms | What distinguishes it |
| --- | --- | --- |
| [Alkatraz](#alkatraz) | ZX Spectrum +3, Amstrad CPC | 18 small sectors with unusual addresses |
| [Speedlock](#speedlock) | ZX Spectrum +3, Amstrad CPC | Deleted data, weak sectors or oversized sectors |
| [Hexagon](#hexagon) | ZX Spectrum +3, Amstrad CPC | Ten sectors on the boot track, then one per track |
| [Frontier](#frontier) | ZX Spectrum +3, Amstrad CPC | One 4 KB sector per data track |
| [Paul Owens](#paul-owens) | ZX Spectrum +3 | Scrambled track numbers and gaps |
| [Three Inch Loader](#three-inch-loader) | ZX Spectrum +3 | Three variants of the loader credit |
| [Laser Load](#laser-load) | Amstrad CPC | A change from nine sectors to eight |
| [W.R.M Disc Protection](#wrm-disc-protection) | Amstrad CPC | A tenth sector from track 8 |
| [P.M.S. Loader](#pms-loader) | Amstrad CPC | An empty track after the boot track |
| [DiscLoc and Studio B](#discloc-and-studio-b) | Amstrad CPC | Similar layouts, different loader credits |
| [DiscSYS](#discsys) | ZX Spectrum +3, Amstrad CPC | All four sector address fields count up together |
| [Players](#players) | ZX Spectrum +3 | Sector ID and size code count up together |
| [Mean Protection System](#mean-protection-system) | Amstrad CPC | DiscSYS headers with a Mean credit |
| [ERE / Rémi Herbulot](#ere-and-remi-herbulot) | Amstrad CPC | Loader credit, sometimes alongside KBI |
| [KBI-19](#kbi-19) and [CAAV](#caav) | Amstrad CPC | 19 overlapping sectors |
| [KBI-10](#kbi-10) | Amstrad CPC | A weak tenth sector on track 39 |
| [Infogrames / Loriciel](#infogrames-and-loriciel) | Amstrad CPC | Five marker bytes after the data CRC |
| [Rainbow Arts](#rainbow-arts) | Amstrad CPC | A weak sector on track 40 |
| [Amsoft / EXOPAL](#amsoft-and-exopal) | Amstrad CPC | Unusual sector IDs on track 3 |
| [ARMOURLOC](#armourloc) | Amstrad CPC | A misleading directory message |
| [Disc Manager](#disc-manager) | Amstrad CPC | Three gap bytes on track 1 |
| [Kobrahsoft](#kobrahsoft) | ZX Spectrum +3 | Two unusual sector headers on the boot track |

## Reading the maps

Tracks run left to right. Sector positions run upwards from zero. **T8/S9** means the tenth sector stored on track 8. Its ID in the sector header can be quite different. Each cell represents one sector regardless of its byte length.

| Map colour | Meaning |
| --- | --- |
| White or grey | Ordinary sector. The map darkens blank or filler sectors. |
| Orange | Deleted data mark (DDAM). The controller uses a different marker to read this data. |
| Red | The controller reported a data error. A weak sector can return different bytes on successive reads. Damage can produce the same flag. |
| Yellow | Both a data error and a deleted data mark |
| Blue-grey background | No sector at this position. A whole empty column means an unformatted track. |

The maps come from [Disk Image Manager’s map control](Source/DiskMap.pas). Captions name the disk used. **Reference diagrams** show only the relevant layout on an otherwise regular disk. They do not represent a particular release.

## How matching works

- The [detector](Source/FormatAnalysis.pas) needs at least two tracks and 128 stored bytes in T0/S0. It checks loader credits, distinctive headers and gap bytes even when every track has the same sector count and nominal size.
- Text matches are case-sensitive and confined to each sector’s stored bytes. A signed Speedlock year takes priority over the layout. Most checks stop at the first match, but the app can report an Infogrames/Loriciel gap alongside a signed KBI-19 or CAAV track.
- Clean, uniform sides normally give no further matches. The app still checks 8 × 512 and 5 × 1,024 data layouts and ten-sector boot tracks. It ignores empty trailing tracks when checking uniformity. An interior gap counts. A deleted mark alone does not count as a controller error.
- The four header fields **C, H, R, N** are cylinder, head, sector ID and size code. The nominal length is `128 × 2^N` bytes. The image may store a different length. **ST1** and **ST2** are controller status bytes. Values prefixed with `0x` are hexadecimal.
- When choosing between CPC and +3 variants, some rules treat a first sector ID of `0x41` or higher as CPC. A shared release can use CPC numbering on a +3 disk. Platform names above describe known releases.
- **Probably** indicates a likely match. **Maybe** means other formats can easily produce the same pattern. A distinctive layout can earn an unqualified name even without text. **Unknown copy protection** means the side has both irregular geometry and controller errors after the named checks fail. A blank result means no rule matched.

## Alkatraz

The loader reads a dedicated track with 18 individually addressed 256-byte sectors. On *California Games* the headers claim cylinder 233 on physical track 33. The loader checks the expected fill byte of each sector. Copying the file contents alone loses those addresses.

- **Signature.** T0/S0 contains ` THE ALKATRAZ PROTECTION SYSTEM   (C) 1987  Appleby Associates` including the leading space, three spaces before `(C)` and two before `Appleby`.
- **Fingerprint.** An 18-sector track with a 256-byte first sector, stored or nominal, identifies the CPC layout on T0 or in the T2–T41 search. On an 18-sector T0, `ST2=0x40` on T1/S0 also qualifies. With neither clue, an 18-sector T0 is labelled `18-sector track (maybe, unknown scheme)`.
- **Data tracks.** If T0 is 8 × 512 and T1 has eight sectors starting with a 512-byte sector, the detector looks ahead for the 18-sector track and uses the first ID to choose CPC or +3. Eight 512-byte sectors alone give at most **maybe** on +3.

**Examples** include *California Games* and *H.A.T.E.* on +3, and *720°* on CPC.

*California Games* (+3, side A). The eight-sector stretch ends just before the tall column at T33.

![California Games on +3 with 18 sectors at track 33](screenshots/protections/alkatraz-plus3.png)

*720°* (CPC). Here the extra sectors appear much earlier, at T7.

![720 Degrees on CPC with 18 sectors at track 7](screenshots/protections/alkatraz.png)

## Speedlock

Early loaders use deleted marks and sometimes a weak area whose contents change between reads. Later loaders use tracks that advertise more data than a normal revolution can hold. The detector reads the saved controller results. It does not repeat the physical reads.

**Signature.** The detector searches every sector on T0 for `SPEEDLOCK DISC PROTECTION SYSTEMS (C)`, `SPEEDLOCK DISC PROTECTION SYSTEMS COPYRIGHT` or `SPEEDLOCK +3 DISC PROTECTION SYSTEM COPYRIGHT`, followed by a year from 1987 to 1990 and `SPEEDLOCK ASSOCIATES`. The explicit +3 credit takes priority over sector numbering.

### Speedlock 1987 and 1988

- **Fingerprint.** Look for deleted data among at least seven T0 sectors and five sectors on T1 with the first advertising 1,024 bytes. On a nine-sector T0, ST2 values of `0x40/0x00` at S6/S8 suggest 1987 and `0x40/0x40` suggest 1988. Otherwise the detector can report both years.
- **Other layouts.** The +3 1987 variant called `9x512` combines a 512-byte sector with ID `0x80–0xC0`, a 128-byte sector with a data error on T0, and deleted data somewhere on T4–T39. Five-sector data tracks starting with a 1,024-byte sector can suggest Speedlock even without a protected boot track. Ordinary formats can share the layout, as on an Acorn 800 KB disk.

**Examples** include *Batman: The Caped Crusader* and *Action Force* on +3, and *Target Renegade* on CPC. [SAMdisk describes the weak sectors on +3](https://simonowen.com/samdisk/sys_plus3/).

*Batman: The Caped Crusader* (+3). The error and deleted marks are concentrated in the first column. Five-sector tracks follow. The layout suggests 1987, but the detector reports 1988 from the credit in T0/S0.

![Batman on +3 with a marked boot track and five-sector data tracks](screenshots/protections/speedlock.png)

*Action Force* (+3). Side A of *4 Top Games* shows the same pattern. The 9 × 512 variant has a small error sector on T0 and extensive deleted data later on the disk.

![Action Force with a flagged sector on the boot track and many orange sectors later](screenshots/protections/action-force.png)

### Speedlock 1989 and 1990

- **Fingerprint.** Ten sectors on T0, 512 stored bytes in S8 and a deleted mark anywhere on T0 take priority over the earlier pattern. CPC numbering suggests Speedlock 1989. With +3 numbering, T1 must also contain a single sector with `ST1=0x20`.
- **Shared layout.** A single sector with `N=6` and `ST1=0x20` on T0 or in the T2–T41 search suggests Speedlock 1989/1990 on +3 or Hexagon on CPC. The T1 check needs only one sector with `ST1=0x20`. If an image lost its error flags, eight or more T0 sectors, over 40 tracks and one `N=6` sector on T1 can still suggest the same pair.

**Examples** include the Palace Software release of *Barbarian II: The Dungeon of Drax* on +3, and *Flimbo’s Quest* and *F-16 Combat Pilot* on CPC.

On *Double Dragon II* (+3), side A has a 1989 Speedlock credit and single-sector tracks at T32 and T33. Side B has 40 regular nine-sector tracks and gives no match.

*Flimbo’s Quest* (CPC, side A). Orange cells on T0 distinguish this layout from the Hexagon example below. The detector reports 1990 from the T0/S7 credit, even though the track layout also occurs on 1989 releases.

![Flimbo’s Quest with deleted marks on track 0 and single sectors on tracks 1 to 5](screenshots/protections/speedlock-late.png)

## Hexagon

A ten-sector boot track leads into long sectors. Each claims 8,192 bytes even when the image holds only about 6,300. The +3 loader in *Ultimate: The Complete Works* checks the size code returned by the controller.

- **Signature.** With ten sectors on T0, 512 stored bytes in S8 and no deleted marks on T0, the detector searches T0–T3 for `HEXAGON DISK PROTECTION c 1989` or `HEXAGON Disk Protection c 1989`.
- **Fingerprint.** During that same search, one sector occupying a whole track with `N=6`, `ST1=0x20` and `ST2=0x60` suggests Hexagon. Less specific long-sector matches depend on the first ID, as described under [Speedlock](#speedlock-1989-and-1990).

**Examples** include *Ultimate: The Complete Works* and *Wheels of Fire* on +3, and *E-SWAT* on CPC.

*E-SWAT: Cyber Police* (CPC, 64K side A). The signature is in T0/S8. The yellow row shows one flagged sector per data track.

![E-SWAT with ten unmarked boot sectors followed by single flagged sectors](screenshots/protections/hexagon.png)

*Wheels of Fire* (+3, disk 2, side A). This unsigned example has the same ten-sector start and flagged single sectors. Its identification comes from the layout alone.

![Wheels of Fire with an unsigned Hexagon layout on the Spectrum +3](screenshots/protections/wheels-of-fire.png)

## Frontier

New Frontier Soft uses large data blocks. The boot side of *North & South* starts with nine ordinary sectors, then switches to a single 4,096-byte sector per track. A data side can start directly with large sectors.

- **Signature.** Any sector on T1 can contain `NEW DISK PROTECTION SYSTEM. (C) 1990 BY NEW FRONTIER SOFT.`
- **Fingerprint.** With at least 11 tracks, a single sector on T9 and 4,096 stored bytes with `ST1=0` in T0/S0 suggest Frontier. The detector checks the T1 credit first.

**Examples** are *North & South* (+3, signed side A) and *Hostages* (CPC, disk 2, probable layout match only).

![North and South on +3 side A with one sector per track after the boot track](screenshots/protections/frontier.png)

## Paul Owens

Ocean’s loader leaves gaps, varies sector sizes and gives tracks logical numbers unrelated to their physical positions. In *Chase H.Q.* the headers on T2 claim cylinder 17.

- **Signature.** With T1 empty, T2 present and nine sectors on T0, T0/S2 contains `PAUL OWENS`, byte `0x80`, then `PROTECTION SYS`.
- **Fingerprint.** With T1 empty, six sectors on T2 and 256 stored bytes in T2/S0 suggest Paul Owens. The detector does not have to reconstruct the scrambled order.

**Examples** include *Chase H.Q.*, *Batman: The Movie* and *Cabal* on +3.

*Chase H.Q.* (+3). T1, T6 and T8 are empty. The shorter columns and changes of colour show how the layout varies.

![Chase H.Q. with missing tracks, mixed sector counts and deleted data](screenshots/protections/paul-owens.png)

## Three Inch Loader

Three Inch Software used several versions of a custom +3 loader. Some editions separate groups of data tracks with unformatted areas or use deleted marks. The identifying feature is the loader credit.

- **Signature.** Types 1 and 2 start with `***Loader Copyright Three Inch Software 1988, All Rights Reserved.` Type 1 continues with the Kingston upon Thames address in T0/S0 or T0/S7 (labelled `1-0-7`). Type 2 uses the telephone number `01-546 2754` in T0/S0. Type `3-1-4` has `Loader `, byte `0x7F` and `1988 Three Inch Software` in T1/S4.
- **Fingerprint.** None. The detector checks the credits even on a uniform disk such as *Xenon*.

**Examples** are *Samurai Warrior: The Battles of Usagi Yojimbo* (type 1), *Xenon* (type 2) and *MicroProse Soccer* (type 3), all on +3.

*Samurai Warrior* (+3). Only T0–T2, T20–T21 and T30–T39 have sectors.

![Samurai Warrior with three separated groups of tracks](screenshots/protections/three-inch.png)

## Laser Load

C. J. Pink’s loader for Consult Computer Systems switches from the CPC system format to its own data layout. In *War in Middle Earth*, T0–T2 have nine sectors with IDs starting at `0x41`. T3 onwards has eight sectors numbered 1–8.

- **Signature.** T0/S2 contains `Laser Load   By C.J.Pink For Consult Computer    Systems`, with three spaces after `Load` and four after `Computer`.
- **Fingerprint.** None. An eight-sector data track is shared with other loaders.

*War in Middle Earth* (CPC) is the one verified disk title. The row for S8 stops after T2.

![War in Middle Earth changes from nine sectors to eight at track 3](screenshots/protections/laser-load.png)

## WRM Disc Protection

Martech’s W.R.M Disc Protection uses a tenth sector beyond the usual nine on a CPC system track. The extra sector carries the protection credit at the start of the ten-sector region.

- **Signature.** On a side with at least ten tracks, T8/S9 must contain more than 128 bytes, start with `W.R.M Disc` and also contain `Protection` and `System (c) 1987`.
- **Fingerprint.** None. Ten sectors alone cannot identify W.R.M.

[CPC releases](https://cpcrulez.fr/info-protect-wrm.htm) include *The Armageddon Man* and *Catch 23*.

*The Armageddon Man* (CPC). Look for the step up at T8.

![The Armageddon Man expands to ten sectors per track at track 8](screenshots/protections/wrm.png)

## PMS Loader

The P.M.S. loader can leave T1 unformatted between the boot track and the rest of the disk. Some releases also put unexpected values in the cylinder fields. On *The Living Daylights*, the first cylinder value on T18 is 84.

- **Signature.** In T0/S0 the detector recognises `[C] P.M.S. 1986`, `P.M.S. LOADER [C]1986` (v1), `P.M.S.LOADER [C]1986` (v2) or `P.M.S.LOADER [C]1987`.
- **Fingerprint.** A used T0 followed by an empty T1 gives **maybe** if the more specific Paul Owens, DiscLoc, Mean and DiscSYS checks fail. The layout alone cannot distinguish 1986 from 1987.

**Examples** are *Trivial Pursuit: Genus Edition* (1986) and *007: The Living Daylights* (1987) on CPC.

![The Living Daylights on CPC with a gap between the boot track and track 2](screenshots/protections/pms.png)

## DiscLoc and Studio B

Both CPC loaders can leave T1 empty. The location of the credit tells them apart.

| Loader | Signature | Unsigned fingerprint | Titles |
| --- | --- | --- | --- |
| [DiscLoc by Oddball](https://cpcrulez.fr/info-protect-discloc.htm) | With T1 empty, `DISCLOC` in T2/S0 identifies the loader when data resumes. | None specific. The gap alone can suggest P.M.S. | *Hustler*, *Hi Rise* |
| [Studio B Disc format](https://cpcrulez.fr/GamesTest/info-protect-disc_format.htm) | `Disc format (c) 1986 Studio B Ltd.` in T0/S0 identifies Stephen Cargill’s format before any gap check. | None. The signature does not require a gap. | *The Lord of the Rings: Game One* is the only verified title. |

**Reference diagram.** The empty T1 sits between two formatted tracks. The map cannot show whether the credit is on T0 or T2. The TOSEC copies of *Hustler* and *The Lord of the Rings: Game One* have a formatted T1 and lack the credits above.

![Reference layout shared by DiscLoc and Studio B with an unformatted track 1](screenshots/protections/example-t1-gap.png)

## DiscSYS

A special track has 16 sector headers. At each position from 0 to 15, **all four** fields C, H, R and N equal that position. The nominal sizes soon exceed anything that would fit on a track.

- **Signature.** Optional. For a match on T0, the detector reads 22 bytes starting at offset 85 in T2/S4 if it stores more than 160 bytes. A `DiscSYS` or `Multi-` prefix can supply version information such as 2, 2.5 or 3.
- **Fingerprint.** The complete sequence on T0, T1 or a track in T2–T41 identifies DiscSYS. Without version text the detector reports the track. A [15-sector sequence on T39](#fifteen-sector-pattern) gives a tentative result.

**Examples** include *All Points Bulletin* and *Predator* on CPC and *Tetris* on +3.

*All Points Bulletin* (CPC). The red column at T25 is the 16-sector track.

![All Points Bulletin with a single 16-sector track at 25](screenshots/protections/discsys.png)

## Players

The Players test checks a less specific version of the 16-sector pattern. Only **R and N** must count from 0 to 15 together. C and H can differ.

- **Signature.** None. The publisher’s name plays no part in detection.
- **Fingerprint.** If only the shorter pattern matches on a track from T0 to T41, the result is **maybe Players**. The complete four-field sequence takes precedence and gives **DiscSYS**.

The +3 *Zap-Pak* releases from Players Software pairing *Joe Blade* with *Xanthius* and *Cybernation* with *Riding the Rapids* demonstrate the overlap. Both satisfy the stronger DiscSYS test, as does *Ballblazer* on CPC. None of these establishes a Players-only match.

*Joe Blade & Xanthius* (+3). The 16-sector track at T36 sits beyond the ordinary data. The map shows the count, but the sector headers decide the label.

![Players Zap-Pak with an isolated 16-sector DiscSYS track at 36](screenshots/protections/players.png)

## Mean Protection System

Mean uses the same unusual sector addresses as DiscSYS. A credit on the boot track identifies which loader is using them.

- **Signature.** `MEAN PROTECTION SYSTEM` in any T0 sector plus a full DiscSYS sequence on T0, T1 or, with T1 empty, T2.
- **Fingerprint.** No separate unsigned Mean result. Without the credit, a full sequence on T0, T1 or T2 identifies DiscSYS, even when T1 is empty.

[CPC examples](https://www.cpc-power.com/index.php?lenom=Meanpro+Disc+-+Track+1&page=protection&stafftype=1) include *GFL Championship Football*, *Pack of Aces* and *La Trilogie du Temple d’Apshai*.

**Reference diagram.** The tall second column shows the T1 variant. This diagram illustrates the header count alone. *Compilation Disk 230* contains the Mean credit away from T0 and has no 16-sector track, so the app leaves it unlabelled.

![Reference layout for Mean with a 16-sector track 1](screenshots/protections/example-mean.png)

## ERE and Remi Herbulot

ERE’s loader can combine mixed-size data tracks with a separate protection track. Some releases also use [KBI-style gaps](https://www.cpc-power.com/index.php?num=2195&onglet=dumps&page=detail). The loader credit wins over a later track match.

- **Signature.** With at least seven sectors on T0, any one can contain `PROTECTION      Remi HERBULOT` (six spaces) or `PROTECTION  V2.1Remi HERBULOT` (two spaces).
- **Fingerprint.** None specific to ERE. Other features on the same disk can still match another family.

**Examples** are *Get Dexter*, *Oxphar* and *Sram 2* on CPC.

*Oxphar* (CPC, side A). The version 2.1 credit on T0 takes priority over the 18 sectors on T4 and 19 on T40.

![Oxphar with unusual tracks at 4 and 40 and a run of five-sector tracks](screenshots/protections/herbulot.png)

## KBI-19

[Nineteen 512-byte sectors cannot fit independently on a normal CPC track](https://simonowen.com/samdisk/sys_cpc/#kbi-19). KBI overlaps them so later headers and gaps also form part of earlier sectors’ data.

- **Signature.** On a 19-sector track at T0–T41, S1 contains `(c) 1986 for KBI ` including the final space.
- **Fingerprint.** If neither credit survives, 19 sectors all advertising 512 bytes on T0 or T2–T41 suggest **KBI-19 or CAAV**. The detector does not reconstruct overlaps. Both *Robot-PD 18218* disks have 19 sectors on T3, but each advertises only 256 bytes, so they fail this test.

**Examples** include *Titan*, *Fugitif* and *Knight Force* on CPC.

*Titan* (CPC). The protection is on T14, well before the usual T40.

![Titan with a 19-sector track at 14 among single-sector tracks](screenshots/protections/kbi-19.png)

## CAAV

Génération 5 also used 19 sectors with [overlapping gaps](https://www.cpc-power.com/index.php?lenom=Overlap+Gap2+CAAV&page=protection&stafftype=1). A sector count cannot tell these disks apart from KBI-19.

- **Signature.** On the same 19-sector tracks, S0 contains `ALAIN LAURENT GENERATION 5 1989`. The detector checks KBI’s S1 first.
- **Fingerprint.** The same shared **KBI-19 or CAAV** result applies when neither signature survives.

[CPC examples](https://www.cpc-power.com/index.php?lenom=CAAV&page=protection&stafftype=1) include *Challenge Foot – Senior*, *À la conquête de l’orthographe* and *Deutsches Geheimnis*.

*Challenge Foot – Senior* (CPC). T40 stands above the nine-sector data tracks.

![Challenge Foot Senior with a 19-sector track at 40](screenshots/protections/caav.png)

## KBI-10

The [KBI-10 loader](https://simonowen.com/samdisk/sys_cpc/#kbi-10-weak-sector) expects a small area in the extra sector to vary between reads while other bytes remain stable.

- **Signature.** No text check in Disk Image Manager.
- **Fingerprint.** T38 has nine sectors, T39 has ten and T39/S9 has `ST1=ST2=0x20`. This gives **probably KBI-10**. The image need not contain multiple readings.

**Examples** include *Globe-Trotter*, *Objectif France* and *Astérix et la Potion magique* on CPC.

*Globe-Trotter* (CPC, side A). Several tracks have ten sectors. The red cell above T39 singles out the one the detector checks.

![Globe-Trotter with a flagged tenth sector at track 39](screenshots/protections/kbi-10.png)

## Infogrames and Loriciel

[Infogrames and Loriciel](https://simonowen.com/samdisk/sys_cpc/) loaders look for bytes in the gap after a sector, outside the nominal data field.

- **Signature.** None.
- **Fingerprint.** On a nine-sector track from T39 to T41, a sector advertising 512 bytes (`N=2`) must store five `0xF7` bytes at offsets 514–518, immediately after the CRC. A dump that omits these bytes cannot confirm the pattern.

**Examples** include *Jim Power*, *Skweek* and *Mach 3* on CPC.

*Mach 3* (CPC). T39/S0 stores 540 bytes, including the five gap markers. The tall column at T40 also carries a KBI-19 signature in S1. The detector reports both protections.

![Mach 3 with a regular-looking track 39 and a 19-sector track 40](screenshots/protections/mach-3.png)

*Skweek* (CPC) has the same 540-byte record and gap pattern on T39. The marker is visible to the detector even though all 40 tracks have nine nominal 512-byte sectors and no controller errors.

*Jim Power* (CPC, side A). The grid looks regular because it counts sectors. The detector finds the marker in the 606 bytes stored for T40/S0.

![Jim Power with nine sectors per track and gap data hidden from the grid on track 40](screenshots/protections/gap.png)

## Rainbow Arts

The [Rainbow Arts loader](https://simonowen.com/samdisk/sys_cpc/#rainbow-arts-weak-sector) checks for changing bytes in a weak sector beyond the usual 40 tracks. A dump ending at T39 omits the evidence.

- **Signature.** None. A publisher credit in the game data is insufficient.
- **Fingerprint.** On a nine-sector T40, sector **ID** `0xC6` (198) with `ST1=ST2=0x20` gives **probably Rainbow Arts**. It can be at any position.

**Examples** include *Bad Cat*, *Rock ’n Roll* and *Spherical* on CPC.

**Reference diagram.** The red cell is the weak sector at T40/S1 in the layout documented by SAMdisk. Both TOSEC *Bad Cat* disks marked `[cr CACH]` retain ID `0xC6` there, but both status bytes are zero, so the rule does not match.

![Reference layout with a weak second sector on track 40](screenshots/protections/example-rainbow.png)

## Amsoft and EXOPAL

Amsoft’s loader can change sector IDs without changing the number or size of sectors. In *Macrocosmica*, T3 uses IDs `0x7B–0x83` where the preceding tracks use `0xC1–0xC9`.

- **Signature.** T3/S0 must store exactly 512 bytes. The first occurrence of `Amsoft disc protection system` must start after byte offset 1 and `EXOPAL` must occur in the same sector.
- **Fingerprint.** None. The detector finds both strings on *Macrocosmica* and two French TOSEC copies of *Sorcery+*. Both *Sorcery+* copies have the Amsoft credit at offset 378 in T3/S0. The sector ID is `0x22` in one and `0xA5` in the `[a]` variant.

**Examples** include *Macrocosmica*, [*Sorcery+*](https://www.cpc-power.com/index.php?num=1989&onglet=dumps&page=detail) and *3D Boxing* on CPC.

*Macrocosmica* (CPC). Inspect the headers on T3 to see the change of numbering hidden by the regular grid.

![Macrocosmica with nine sectors per track including the renumbered track 3](screenshots/protections/exopal.png)

## ARMOURLOC

A directory message makes the disk appear full. *The Mystery of the Nile* also uses sector IDs `0xF7–0xFF` on T1. The app describes this as anti-hacker protection.

- **Signature.** T0 must have nine sectors. The first occurrence of `0K free` must start exactly two bytes into T0/S0.
- **Fingerprint.** None. The T1 numbering is a clue for a human reader, but the app does not check it.

[CPC examples](https://cpcrulez.fr/info-protect-armourloc.htm) include *The Mystery of the Nile* and *Elite*. [CPC-Power also lists *Bubble Bobble*](https://www.cpc-power.com/index.php?lenom=Armourloc&page=protection&stafftype=1).

*The Mystery of the Nile* (CPC). The detector identifies the message at offset 2 even though every track has the same geometry.

![The Mystery of the Nile with nine sectors per track despite the unusual IDs on track 1](screenshots/protections/armourloc.png)

## Disc Manager

**Amstrad CPC.** Goldmark Systems’ *Disc Manager* checks data in the gaps on T1. The [SAMdisk description](https://simonowen.com/samdisk/sys_cpc/#disc-manager-by-goldmark-systems) explains why three otherwise ordinary sectors matter.

- **Signature.** None.
- **Fingerprint.** T1 must have nine sectors. IDs 65, 66 and 67 must advertise 512 bytes and each store at least 547 bytes. At offset 546, the outer two must contain `0x4E` and the middle one must differ. Sector order does not matter.

*Disc Manager* (CPC). The three bytes are `0x4E`, `0xF7` and `0x4E`. The map shows nine cells on T1 because the extra bytes belong to existing sectors. The switch to single sectors at T26 is a separate feature of the layout.

![Disc Manager with nine sectors on track 1 and single-sector tracks from track 26](screenshots/protections/disc-manager.png)

## Kobrahsoft

**ZX Spectrum +3.** [Kobrahsoft’s SP5, SP6 and SP7](https://wiki.speccy.org/hardware/unidad_de_disco_de_3p_en_pc) use an unusual sector size code. The same two red cells appear on T0 on both sides of all three utilities examined here.

- **Signature.** None.
- **Fingerprint.** T0 must contain nine sectors. T0/S7 has the header `C=0xCB H=0xFD R=0xBC N=0xDD`. The size code is outside the range the detector can translate to a byte length.
- T0/S8 has `C=0 H=0 R=9 N=0`. Both sectors must have `ST1=ST2=0x20`. The detector checks the headers and flags independently of the stored lengths.

*SP5* (+3, side A). The two flagged sectors at the top left distinguish this otherwise regular-looking layout.

![Kobrahsoft SP5 with two flagged sectors at the top of track 0](screenshots/protections/kobrahsoft.png)

## Fifteen-sector pattern

**Amstrad CPC.** In `ffb.dsk` the C, H, R and N fields on T39 all count from **1 to 15**. The detector reports **probably [DiscSYS](#discsys)** for this exact 15-sector pattern. A complete DiscSYS sequence starts at 0. There is no separate loader signature to confirm the attribution.

![Fifteen sector headers on track 39 of ffb.dsk](screenshots/protections/ffb-15.png)
