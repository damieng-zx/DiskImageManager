# Disk Image Manager

Disk Image Manager lets you examine and edit floppy disk images, including raw MSX-DOS disks and the Standard and Extended DSK images used by Spectrum, Amstrad PCW and CPC emulators. It also supports MGT +D, DISCiPLE and SAM Coupe (.mgt, .img, .sad), Opus Discovery (.opd, .opu) and Teledisk (.td0) images.

To explore an MSX disk, open the .dsk file directly and select **Files**. Double-click a recognised BASIC program or screen dump to view it, or right-click and choose **View as Hex** to inspect the original bytes.

Many of this tool's features and functions were driven by the Spectrum Disk Preservation team which used this format and tool to help manage the selection and testing of disk images archived to The World of Spectrum and The TZX Vault.

These images are traditionally created with CPDRead under DOS but Simon Owen's modern [SamDisk](http://simonowen.com/samdisk/) works great under Windows and provides for much more advanced imaging especially around copy-protected disks.

## Features

### Images

* Conversion between standard and extended image formats
* Open and save raw MSX .dsk images. Disk Image Manager distinguishes these from Standard and Extended DSK images automatically.
* Read and save other linear raw floppy images (.img, .ima, .st and .raw). Geometry comes from the BIOS parameter block or a conventional floppy size. Raw export writes sectors in ID order and cannot preserve controller metadata.
* Read and save MGT +D, DISCiPLE and SAM Coupe disk images in .mgt, .img and .sad form
* Read and save Opus Discovery disk images (.opd, .opu)
* Read and save Teledisk (.td0) images, including advanced compression
* Open images packed in .gz files, and every image held in a .zip
* Identification of tool that created the image
* List all ASCII strings found on a disk image
* Copy a disk image's full path to the clipboard

### Analysis

* Display of extended disk parameter block (XDPB)
* Boot compatibility: Amstrad PCW 9512, Amstrad PCW 8256, Amstrad CPC 664/6128, Sinclair Spectrum +3
* Visual customisable map of space utilisation, track structure and controller flags
* Interactive disk map: hover a sector or track for its details and click to jump to it in the tree
* Save visual map to bitmap
* Hex and ASCII display of sector data
* Search sector data for ASCII data
* Navigate back and forward through visited locations with the mouse buttons, toolbar arrows or Alt+Left/Right
* Recovery of Extended DSK images that are missing their track-size table

### File viewers

* Sinclair BASIC viewer with syntax highlighting
* Amstrad (Locomotive) BASIC viewer with syntax highlighting
* MSX BASIC viewer with syntax highlighting for tokenised .bas and .ldr programs, plus support for line-numbered ASCII .bas files
* MSX BSAVE screen viewer for SCREEN 1–8 and 10–12 (.sc1 to .sc8, .sca, .scb, .scc) with zoom and embedded palette support. The viewer displays the background without sprites or display register effects.
* Character (string) array viewer listing +3DOS DATA arrays
* Plain text viewer for +3DOS custom file types
* Spectrum SCREEN$ viewer with FLASH animation and zoom
* Amstrad CPC screen viewer for modes 0, 1 and 2 with automatic mode detection, zoom and editable inks
* The CPC viewer checks for a matching Art Studio .PAL file, a recognised embedded palette, then a BASIC loader that names the screen. It uses firmware defaults when none is found and shows the first colour of flashing inks.
* Choose **Palette** to preview ink changes. **Original** restores the detected colours and **Defaults** selects the firmware colours. Saving a PNG or BMP uses the selected inks and leaves the disk image unchanged.
* Hex, text and Z80 disassembly viewer for any file, starting at its load address, with a jump to its execute address
* Advanced OCP Art Studio compressed screens (MJH run-length encoding) and window (.WIN) clips
* Save displayed Spectrum, CPC and MSX images to PNG or BMP at native resolution

### Disk format identification

Capable of identifying the following original disk formats even when de-skewed by image tools.

* Amstrad PCW 9512
* Amstrad PCW 8256 (CF2/CF2DD variants)
* Amstrad CPC system
* Amstrad CPC data
* Spectrum +3
* Ultra 208 (Chris Pile)
* HiForm 208/203 (Ian Collier)
* Supermat 192/XCF2
* MGT +D/DISCiPLE
* MGT SAM Coupe BDOS
* MGT SAM Coupe SAMDOS
* MGT SAM Coupe MasterDOS
* Opus Discovery
* Timex TS2068
* FAT12 floppies, including MSX-DOS disks, in any supported image format

### Copy protection identification

Identification of copy-protection schemes both signed and somtimes unsigned:

* Alkatraz +3/CPC
* Frontier
* Hexagon
* Paul Owens
* Speedlock +3/CPC
* Three Inch Loader type 1/2/3
* Laser Load
* W.R.M Disc Protection (Martech)
* P.M.S. Loader 1986/1987
* Players 16-sector
* ERE/Remi HERBULOT
* KBI-19/KBI-10/CAAV
* DiscSYS 2/2.5/3/Mean
* Amsoft EXOPAL
* ARMORLOC
* Studio B Disc format
* DiscLoc by Oddball

### File system

* Can list a CP/M file system such as used on +3, PCW and CPC & Tatung Einstein
* Understands +3 DOS and AMSDOS (CPC) file headers, decoding load/exec addresses and file type
* Binary export/saving available for individual or all files with & without headers
* Export Spectrum files to .tap tape images, keeping their type, autorun line, load address and array name
* Rename files in place (CP/M)
* Show the likely FAT12 platform (MSX-DOS, MS-DOS or Atari ST) from boot code and system files. Conflicting or inconclusive evidence leaves the platform unknown.
* Browse and extract MSX-DOS and other unpartitioned FAT12 files from the root directory and subdirectories
* Rename or delete FAT12 files with 8.3 names. Long filenames appear under their short aliases and are read-only. Damaged chains or mismatched FAT copies disable editing.
* Can list and extract files from MGT +D, DISCiPLE, SAMDOS, MasterDOS and BDOS disks, recovering what it can from damaged sector chains
* Can list and extract files from Opus Discovery disks, decoding their headers, and view their BASIC, string array and SCREEN$ files

### Modification

* Manipulation of controller flags, actual sector sizes and indicated FDC size
* Formatting and unformatting of specific sectors & tracks
* Compress out unused tracks and sectors option 

### Creation

* Formatting of new disk images to known formats
* Formatting of new disk images to custom tailored formats: Sides, tracks per side, sectors per track, sector size, first sector ID, interleave, reverse tracks, skew tracks, skew sides, gap read/write, gap format, directory blocks, block size, filler byte
* Writing of disk boot sectors as part of the image formatting process 

## Building

This application requires the [Lazarus development system](http://www.lazarus.freepascal.org/) and was tested using Lazarus IDE v4.8 on Windows 11 with high DPI support.

To be able to build and visually edit the forms you will need to install the supplied DIMComponents package. To do that:

1. Go to **Package > Open a Package File...**
2. Select the **DIMComponents.lpk** file from the DiskImageManager **Source** folder and press **Open**
3. Press the **Compile** button on the window "Package DimComponents" 
4. Once complete press the **Use >>** button and choose **Install**
5. On completion a DIM tab should appear next to the RTTI tab in the components area below the Lazarus main menu

## Screenshots

### Disk image analysis

![Disk image analysis — California Games](screenshots/analysis.png)

### Disk format specification

![Disk format specification — California Games](screenshots/specification.png)

### Visual track and sector map

![Chase HQ disk map with a tooltip showing ID and data CRC errors on track 11, sector 6](screenshots/map.png)

### Track list

![Track list — After Burner](screenshots/tracks.png)

### Sector list

![Sector list — After Burner](screenshots/sectors.png)

### Sector hex and ASCII

![Sector hex and ASCII — BPOPEX](screenshots/hex.png)

### Track properties

![Track properties — After Burner](screenshots/track-properties.png)

### Sector properties

![Sector properties — After Burner](screenshots/sector-properties.png)

### New disk formatter

![New disk formatter — Advanced tab](screenshots/formatter.png)

### MSX disk analysis

![MSX disk analysis — BPOPEX](screenshots/msx-analysis.png)

### FAT12 files

![FAT12 files — BPOPEX](screenshots/msx-files.png)

### MSX SCREEN 2 viewer

![MSX SCREEN 2 viewer — BEX.SC2](screenshots/msx-screen.png)

### ZX Spectrum SCREEN$ viewer

![Pac-Mania loading screen at 2× zoom](screenshots/spectrum-screen.png)

### Amstrad CPC screen viewer

![Chimera loading screen in Mode 0](screenshots/cpc-screen.png)

### Sinclair BASIC viewer

![The game selection menu from 4 Soccer Simulators](screenshots/spectrum-basic.png)

### Locomotive BASIC viewer

![INVAD.BAS from 3D Quark Invaders](screenshots/cpc-basic.png)

### MSX BASIC viewer

![STARS.BAS from the Starburst demo disk](screenshots/msx-basic.png)

### Z80 disassembly

![FORMAT.BIN from 3D Construction Kit at address $8000](screenshots/z80-disassembly.png)

## Future plans

- File property sheet to view/modify directory entry and headers
- Optimize disk (+3, CPC) (defrag + interleave)
- Add files to disk
- Add/remove headers

## AI Disclosure

While this project was originally hand-written several AI agents & models have been subsequently used to add test coverage and implement some features like the BASIC parsers and CPC screen decoding as well as fixing bugs.

## Licence

Copyright 2002-2026 Damien Guard.

Licensed under the Apache License, Version 2.0 (the "License"); you may not use this file except in compliance with the License. You may obtain a copy of the License at

http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the specific language governing permissions and limitations under the License.

Some icons courtesy of Mark James (FamFamFam) Silk Icon Pack licensed under a [Creative Commons Attribution 2.5 License](http://creativecommons.org/licenses/by/2.5/)
