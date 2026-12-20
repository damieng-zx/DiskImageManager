# Automated tests

Unit tests for Disk Image Manager, built on **FPCUnit** — the xUnit-style
framework that ships with Free Pascal and Lazarus (no external dependencies).

## What's covered

Most tests target non-UI domain logic; the small `Utils` suite covers font
configuration helpers. Forms and viewers are out of scope.

| Test unit | Unit under test | Notes |
|---|---|---|
| `TestDIMUtils.pas` | `DIMUtils.pas` | portable string / byte / hex / size helpers |
| `TestUIUtils.pas` | `Utils.pas` | font-description parsing |
| `TestComparers.pas` | `Comparers.pas` | file-size parsing & column sorting |
| `TestSinclairBasic.pas` | `SinclairBasic.pas` | Spectrum BASIC detokeniser |
| `TestAmstradBasic.pas` | `AmstradBasic.pas` | Locomotive BASIC detokeniser |
| `TestDskImage.pas` | `DskImage.pas` | format / save / reload round-trips |
| `TestCPMFileSystem.pas` | `filesystem.pas` | directory parsing, header size clamping |
| `TestFormatAnalysis.pas` | `FormatAnalysis.pas` | disk format and protection identification |
| `TestMSX.pas` | `MSXScreen.pas`, `MSXBasic.pas` | BSAVE graphics modes and palettes, tokenised and ASCII listings, malformed files |
| `TestFAT12FileSystem.pas` | `RawImage.pas`, `fat12filesystem.pas` | raw geometry, FAT12 detection across containers, fragmented files, damage and edits |
| `TestMGTFileSystem.pas` | `mgtfilesystem.pas`, `DskImage.pas` | MGT/SAM layouts, directories and file contents against sample disks |
| `TestDiskArchive.pas` | `DiskArchive.pas`, `DskImage.pas` | images read from .gz and .zip files |
| `TestOpusFileSystem.pas` | `opusfilesystem.pas`, `DskImage.pas` | Opus Discovery images, catalogues, file headers and formatting |
| `TestLZHuf.pas` | `LZHuf.pas` | Teledisk LZHUF compression and decompression |
| `TestTeleDisk.pas` | `TeleDisk.pas` | CRC, header validation, sector encoding |
| `TestNavigationHistory.pas` | `NavigationHistory.pas` | location serialization and malformed input |

The BASIC tests feed hand-built tokenised byte streams straight into the
decoders. The `DskImage` tests generate their fixtures **synthetically in
code**: a blank image is formatted with a known `TDSKFormatSpecification`, then
saved and reloaded to prove the load/save round-trip preserves geometry.

The MGT and archive tests are the exception and use real files, in `data/mgtdisklib`.
They come from the test suite of Simon Owen's
[mgtdisklib](https://github.com/simonowen/mgtdisklib) under the MIT licence
beside them, and the expected values are the ones that suite asserts. The runner
looks for them next to its own executable.

## Running

The test project and both application build modes enable range and overflow
checks. The projects have separate compiler settings. When a disk format
requires arithmetic to wrap, calculate in a wider type and keep the bits
the format stores.

From this directory:

```powershell
# Build (the win32 widgetset links the LCL bits the logic units pull in;
# the runner is a console app and never opens a window)
lazbuild --ws=win32 DiskImageManagerTests.lpi

# Run everything (plain text)
.\DiskImageManagerTests.exe

# JUnit-style XML (for tooling)
.\DiskImageManagerTests.exe --format=xml --file=results.xml

# List or run a single suite/test
.\DiskImageManagerTests.exe --suite=TDskImageTest
```

Or use the helper to build and run the suite. Pass `-Xml` to also write
`results.xml`:

```powershell
.\run-tests.ps1
.\run-tests.ps1 -Xml
```

## Continuous integration

[GitHub Actions](../../.github/workflows/ci.yml) runs `run-tests.ps1` on Windows
with Lazarus 4.8 for every pull request and merge queue build.

To block merges until the suite passes, select **Lazarus tests** under
**Require status checks to pass** in the ruleset for `main` after the first
successful run. Keep the job name in sync with the required check.

## Adding tests

1. Create `TestXxx.pas` with a `TTestCase` descendant and `published` test
   methods, calling `RegisterTest(TXxxTest)` in the unit's `initialization`.
2. Add the unit to the `uses` clause of `DiskImageManagerTests.lpr` and to the
   `<Units>` list in `DiskImageManagerTests.lpi`.

> **Naming gotcha:** don't name a test unit `TestUtils` — `fcl-fpcunit` already
> ships a unit called `testutils`, and Pascal unit names are case-insensitive,
> so it collides and breaks the `fpcunit` build. (That's why the Utils tests
> live in `TestDIMUtils.pas`.)

## Why win32, not nogui

The portable helpers live in `DIMUtils`, but the suite still links UI-dependent
code: `Comparers.CompareItems` accepts LCL list-view objects, `Utils` contains
visual helpers, and `DskImage` currently depends on LCL dialogs. Those
dependencies require widgetset classes that `nogui` does not implement, so the
build fails at link time
(`Undefined symbol: WSRegister...`). Linking the native win32 widgetset resolves
them; the runner remains a console app and never creates a window. Decoupling
those UI adapters and diagnostics from the tested logic would allow the suite
to use `nogui`.
