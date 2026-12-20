unit TestFormatAnalysis;

{$mode objfpc}{$H+}

{
  Disk Image Manager - Unit tests for the format and copy-protection analysis.

  Disks are formatted synthetically with a TDSKFormatSpecification, then damaged
  in the specific way each test is about, so the analyser is driven by real
  geometry rather than a hand-built blob.

  Format indices passed to TDSKFormatSpecification.Create (see DskImage.pas):
    0 = Amstrad PCW/Spectrum +3 (40T, SS, 9 x 512)
}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, DskImage, FormatAnalysis;

type
  TFormatAnalysisTest = class(TTestCase)
  private
    function MakeFormatted(FormatIndex: integer): TDSKImage;
    function BuildUniform(Sides, Tracks, Sectors, SectorSize, FirstID: integer): TDSKImage;
    procedure BreakSector(Sector: TDSKSector);
  published
    procedure TestKobrahsoftNeedsBothDamagedHeaders;
    procedure TestDiscManagerUsesInterleavedGapBytes;
    procedure TestGapRequiresFiveStoredBytesAfterCRC;
    procedure TestMach3ReportsGapAndSignedKBI;
    procedure TestUnsigned19SectorNeedsOversizedTrack;
    procedure TestShortDiscSysRampIsTentative;
    procedure TestEmptyTrackDoesNotHideDiscSysOrMean;
    procedure TestUniformHexagonCredit;
    procedure TestSpeedlockCreditOverridesGeometry;
    procedure TestSpeedlockCopyrightVariants;
    procedure TestUniformBootCredits;
    procedure TestUniformLaterCredits;
    procedure TestDiscLocRequiresEmptyTrack1;
    procedure TestRainbowArtsNeedsBothErrorFlags;
    procedure TestCleanUniformDiskIsUnprotected;
    procedure TestSignatureBeyondSectorLengthIsIgnored;
    procedure TestUniformDiskWithBadSectorIsUnprotected;
    procedure TestUniformDiskWithUnformattedTailIsUnprotected;
    procedure TestGenuinelyNonUniformDiskWithErrorsIsReported;
    procedure TestEmptyTrack1IsStillProtection;
    procedure TestBadHighTracksAreNotProtection;
    procedure TestSupermat192XCF2StillDetected;
    procedure TestSupermat192TwoEightyTwoVariantDetected;
    procedure TestUnknownXDPBReportsCapacity;
    procedure TestUnknownNonXDPBStaysBlank;
    procedure TestInterleaveOneForSequentialIDs;
    procedure TestInterleaveThreeForSkewedIDs;
    procedure TestInterleaveRejectsShortAndNonSequentialTracks;
    procedure TestAnalyseFormatForEmptyAndRecognizedImages;
  end;

implementation

function TFormatAnalysisTest.MakeFormatted(FormatIndex: integer): TDSKImage;
var
  Spec: TDSKFormatSpecification;
begin
  Result := TDSKImage.Create;
  Spec := TDSKFormatSpecification.Create(FormatIndex);
  try
    Result.Disk.Format(Spec);
  finally
    Spec.Free;
  end;
end;

// A uniform single/double sided disk built by hand, sector IDs running up from
// FirstID so the logically-first sector is index 0. Lets a test set the boot
// sector's spec bytes without depending on a stored image.
function TFormatAnalysisTest.BuildUniform(Sides, Tracks, Sectors, SectorSize, FirstID: integer): TDSKImage;
var
  SIdx, TIdx, EIdx: integer;
  Trk: TDSKTrack;
  Sec: TDSKSector;
begin
  Result := TDSKImage.Create;
  Result.Disk.Sides := Sides;
  for SIdx := 0 to Sides - 1 do
  begin
    Result.Disk.Side[SIdx].Side := SIdx;
    Result.Disk.Side[SIdx].Tracks := Tracks;
    for TIdx := 0 to Tracks - 1 do
    begin
      Trk := Result.Disk.Side[SIdx].Track[TIdx];
      Trk.Track := TIdx;
      Trk.Side := SIdx;
      Trk.Logical := (SIdx * Tracks) + TIdx;
      Trk.Sectors := Sectors;
      Trk.SectorSize := SectorSize;
      for EIdx := 0 to Sectors - 1 do
      begin
        Sec := Trk.Sector[EIdx];
        Sec.Sector := EIdx;
        Sec.Track := TIdx;
        Sec.Side := SIdx;
        Sec.ID := FirstID + EIdx;
        Sec.FDCSize := GetFDCSectorSize(SectorSize);
        Sec.DataSize := SectorSize;
        Sec.AdvertisedSize := SectorSize;
      end;
    end;
  end;
end;

// A sector the controller could not read: data error in ST1, data error in
// data field in ST2, which is what an imager records for a bad sector.
procedure TFormatAnalysisTest.BreakSector(Sector: TDSKSector);
begin
  Sector.FDCStatus[1] := $20;
  Sector.FDCStatus[2] := $20;
end;

procedure PutCredit(S: TDSKSector; Offset: integer; const Credit: string);
begin
  Move(Credit[1], S.Data[Offset], Length(Credit));
end;

procedure SetDiscSysHeaders(Track: TDSKTrack; First: integer);
var
  I: integer;
  S: TDSKSector;
begin
  Track.Sectors := 16 - First;
  for I := First to 15 do
  begin
    S := Track.Sector[I - First];
    S.Track := I;
    S.Side := I;
    S.ID := I;
    S.FDCSize := I;
  end;
end;

procedure TFormatAnalysisTest.TestKobrahsoftNeedsBothDamagedHeaders;
var
  Img: TDSKImage;
  A, B: TDSKSector;
begin
  Img := BuildUniform(1, 40, 9, 512, 1);
  try
    A := Img.Disk.Side[0].Track[0].Sector[7];
    B := Img.Disk.Side[0].Track[0].Sector[8];
    A.Track := $CB;
    A.Side := $FD;
    A.ID := $BC;
    A.FDCSize := $DD;
    BreakSector(A);
    B.FDCSize := 0;
    B.DataSize := 384;
    AssertEquals('one damaged header is insufficient', 0,
      Pos('Kobrahsoft', DetectProtection(Img.Disk.Side[0])));
    BreakSector(B);
    AssertEquals('SP5, SP6 and SP7', 1, Pos('Kobrahsoft', DetectProtection(Img.Disk.Side[0])));
    A.ID := $BD;
    AssertEquals('both headers must agree', 0, Pos('Kobrahsoft', DetectProtection(Img.Disk.Side[0])));
  finally
    Img.Free;
  end;
end;

procedure TFormatAnalysisTest.TestDiscManagerUsesInterleavedGapBytes;
const
  IDs: array[0..8] of byte = ($41, $46, $42, $47, $43, $48, $44, $49, $45);
var
  Img: TDSKImage;
  T1: TDSKTrack;
  I: integer;
begin
  Img := BuildUniform(1, 40, 9, 512, $41);
  try
    T1 := Img.Disk.Side[0].Track[1];
    for I := 0 to 8 do
    begin
      T1.Sector[I].ID := IDs[I];
      if IDs[I] <= $43 then
      begin
        T1.Sector[I].DataSize := 547;
        T1.Sector[I].Data[546] := $4E;
      end;
    end;
    AssertEquals('ordinary gap fill', '', DetectProtection(Img.Disk.Side[0]));
    T1.Sector[2].Data[546] := $F7;
    AssertEquals('Goldmark', 1, Pos('Disc Manager', DetectProtection(Img.Disk.Side[0])));
    T1.Sector[4].DataSize := 546;
    AssertEquals('missing final byte for ID $43', '', DetectProtection(Img.Disk.Side[0]));
  finally
    Img.Free;
  end;
end;

procedure TFormatAnalysisTest.TestGapRequiresFiveStoredBytesAfterCRC;
var
  Img: TDSKImage;
  S: TDSKSector;
begin
  Img := BuildUniform(1, 41, 9, 512, $C1);
  try
    S := Img.Disk.Side[0].Track[39].Sector[0];
    S.DataSize := 540;
    FillChar(S.Data[514], 4, $F7);
    S.Data[518] := $4E;
    AssertEquals('length alone is insufficient', '', DetectProtection(Img.Disk.Side[0]));
    S.Data[518] := $F7;
    AssertEquals('Skweek', 'Infogrames/Loriciel (probably, gap data sector T39/S0)',
      DetectProtection(Img.Disk.Side[0]));
    S.DataSize := 518;
    AssertEquals('fifth byte is outside the record', '', DetectProtection(Img.Disk.Side[0]));
    S := Img.Disk.Side[0].Track[40].Sector[0];
    S.DataSize := 606;
    FillChar(S.Data[514], 5, $F7);
    AssertEquals('Jim Power', 'Infogrames/Loriciel (probably, gap data sector T40/S0)',
      DetectProtection(Img.Disk.Side[0]));
  finally
    Img.Free;
  end;
end;

procedure TFormatAnalysisTest.TestMach3ReportsGapAndSignedKBI;
var
  Img: TDSKImage;
  S: TDSKSector;
  T40: TDSKTrack;
  Detection: string;
begin
  Img := BuildUniform(1, 41, 9, 512, $41);
  try
    S := Img.Disk.Side[0].Track[39].Sector[0];
    S.DataSize := 540;
    FillChar(S.Data[514], 5, $F7);
    T40 := Img.Disk.Side[0].Track[40];
    T40.Sectors := 19;
    PutCredit(T40.Sector[1], 0, '(c) 1986 for KBI ');
    Detection := DetectProtection(Img.Disk.Side[0]);
    AssertTrue('gap', Pos('Infogrames/Loriciel', Detection) > 0);
    AssertTrue('KBI-19', Pos('KBI-19', Detection) > 0);
    AssertTrue('signed track', Pos('signed T40/S1', Detection) > 0);
    T40.Sector[1].DataSize := 16;
    AssertEquals('truncated credit', 0, Pos('KBI-19', DetectProtection(Img.Disk.Side[0])));
  finally
    Img.Free;
  end;
end;

procedure TFormatAnalysisTest.TestUnsigned19SectorNeedsOversizedTrack;
var
  Img: TDSKImage;
  T3: TDSKTrack;
  I: integer;
begin
  Img := BuildUniform(1, 4, 9, 512, $41);
  try
    T3 := Img.Disk.Side[0].Track[3];
    T3.Sectors := 19;
    for I := 0 to 18 do
    begin
      T3.Sector[I].FDCSize := 1;
      T3.Sector[I].DataSize := 256;
    end;
    AssertEquals('Robot-PD 19 x 256', '', DetectProtection(Img.Disk.Side[0]));
    for I := 0 to 18 do T3.Sector[I].FDCSize := 2;
    AssertEquals('unsigned 19 x 512', 1, Pos('KBI-19 or CAAV', DetectProtection(Img.Disk.Side[0])));
    PutCredit(T3.Sector[0], 0, 'ALAIN LAURENT GENERATION 5 1989');
    AssertEquals('signed CAAV', 'CAAV (signed T3/S0)', DetectProtection(Img.Disk.Side[0]));
  finally
    Img.Free;
  end;
end;

procedure TFormatAnalysisTest.TestShortDiscSysRampIsTentative;
var
  Img: TDSKImage;
  T39: TDSKTrack;
  I: integer;
begin
  Img := BuildUniform(1, 41, 9, 512, $41);
  try
    T39 := Img.Disk.Side[0].Track[39];
    SetDiscSysHeaders(T39, 1);
    for I := 1 to 14 do BreakSector(T39.Sector[I]);
    AssertEquals('ffb.dsk', 'DiscSYS (probably, 15-sector CHRN ramp at T39 (1 to 15))',
      DetectProtection(Img.Disk.Side[0]));
    T39.Sector[14].Side := 0;
    AssertEquals('partial header match', 0, Pos('DiscSYS', DetectProtection(Img.Disk.Side[0])));
    SetDiscSysHeaders(T39, 0);
    AssertEquals('standard DiscSYS', 'DiscSYS (16-sector CHRN ramp at T39)',
      DetectProtection(Img.Disk.Side[0]));
  finally
    Img.Free;
  end;
end;

procedure TFormatAnalysisTest.TestEmptyTrackDoesNotHideDiscSysOrMean;
var
  Img: TDSKImage;
begin
  Img := BuildUniform(1, 4, 9, 512, $41);
  try
    Img.Disk.Side[0].Track[1].Sectors := 0;
    SetDiscSysHeaders(Img.Disk.Side[0].Track[2], 0);
    AssertEquals('full ramp outweighs empty T1', 1, Pos('DiscSYS', DetectProtection(Img.Disk.Side[0])));
    PutCredit(Img.Disk.Side[0].Track[0].Sector[3], 16, 'MEAN PROTECTION SYSTEM');
    AssertEquals('signed Mean', 1, Pos('Mean Protection System', DetectProtection(Img.Disk.Side[0])));
  finally
    Img.Free;
  end;
end;

procedure TFormatAnalysisTest.TestUniformHexagonCredit;
var
  Img: TDSKImage;
begin
  Img := BuildUniform(1, 4, 10, 512, 1);
  try
    AssertEquals('unsigned 10-sector disk', '', DetectProtection(Img.Disk.Side[0]));
    PutCredit(Img.Disk.Side[0].Track[0].Sector[8], 28, 'HEXAGON DISK PROTECTION c 1989');
    AssertEquals('Coin-Op Hits credit', 'Hexagon (signed T0/S8)', DetectProtection(Img.Disk.Side[0]));
  finally
    Img.Free;
  end;
end;

procedure TFormatAnalysisTest.TestSpeedlockCreditOverridesGeometry;
var
  Img: TDSKImage;
  T0: TDSKTrack;
begin
  Img := BuildUniform(1, 4, 10, 512, $41);
  try
    T0 := Img.Disk.Side[0].Track[0];
    AssertEquals('clean 10-sector layout', '', DetectProtection(Img.Disk.Side[0]));
    T0.Sector[0].FDCStatus[2] := $40;
    AssertEquals('deleted mark alone on a uniform side', '', DetectProtection(Img.Disk.Side[0]));
    Img.Disk.Side[0].Track[1].Sectors := 1;
    PutCredit(T0.Sector[7], 32, 'SPEEDLOCK DISC PROTECTION SYSTEMS (C) 1990 SPEEDLOCK ASSOCIATES');
    AssertEquals('Flimbo''s Quest', 'Speedlock (CPC) 1990 (signed T0/S7)', DetectProtection(Img.Disk.Side[0]));
    T0.Sector[7].DataSize := 90;
    AssertEquals('truncated credit leaves the unsigned rule', 1,
      Pos('Speedlock 1989 (probably', DetectProtection(Img.Disk.Side[0])));
  finally
    Img.Free;
  end;
end;

procedure TFormatAnalysisTest.TestSpeedlockCopyrightVariants;
var
  Img: TDSKImage;
  S: TDSKSector;
begin
  Img := BuildUniform(1, 4, 9, 512, $41);
  try
    S := Img.Disk.Side[0].Track[0].Sector[0];
    PutCredit(S, 129, 'SPEEDLOCK DISC PROTECTION SYSTEMS COPYRIGHT 1987 SPEEDLOCK ASSOCIATES');
    AssertEquals('Target Renegade', 'Speedlock (CPC) 1987 (signed T0/S0)', DetectProtection(Img.Disk.Side[0]));
    PutCredit(S, 129, 'SPEEDLOCK +3 DISC PROTECTION SYSTEM COPYRIGHT 1988 SPEEDLOCK ASSOCIATES');
    AssertEquals('explicit +3 credit', 'Speedlock +3 1988 (signed T0/S0)', DetectProtection(Img.Disk.Side[0]));
    S.ID := 1;
    PutCredit(S, 129, 'SPEEDLOCK DISC PROTECTION SYSTEMS (C) 1989 SPEEDLOCK ASSOCIATES');
    AssertEquals('Double Dragon II', 'Speedlock +3 1989 (signed T0/S0)', DetectProtection(Img.Disk.Side[0]));
    S.DataSize := 180;
    AssertEquals('incomplete credit on regular disk', '', DetectProtection(Img.Disk.Side[0]));
  finally
    Img.Free;
  end;
end;

procedure TFormatAnalysisTest.TestUniformBootCredits;
var
  Img: TDSKImage;
  S: TDSKSector;
begin
  Img := BuildUniform(1, 4, 9, 512, $41);
  try
    S := Img.Disk.Side[0].Track[0].Sector[0];
    PutCredit(S, 3, '0K free');
    AssertEquals('wrong ARMOURLOC offset', '', DetectProtection(Img.Disk.Side[0]));
    PutCredit(S, 2, '0K free');
    AssertEquals('The Mystery of the Nile', 1, Pos('ARMOURLOC', DetectProtection(Img.Disk.Side[0])));
    PutCredit(S, 0, '***Loader Copyright Three Inch Software 1988, All Rights Reserved. 01-546 2754');
    AssertEquals('Xenon', 1, Pos('Three Inch Loader type 2', DetectProtection(Img.Disk.Side[0])));
    PutCredit(S, 0, 'Disc format (c) 1986 Studio B Ltd.');
    AssertEquals('Studio B', 1, Pos('Studio B Disc format', DetectProtection(Img.Disk.Side[0])));
  finally
    Img.Free;
  end;
end;

procedure TFormatAnalysisTest.TestUniformLaterCredits;
var
  Img: TDSKImage;
  S: TDSKSector;
begin
  Img := BuildUniform(1, 4, 9, 512, $41);
  try
    S := Img.Disk.Side[0].Track[3].Sector[0];
    S.ID := $A5;
    PutCredit(S, 378, 'Amsoft disc protection system');
    AssertEquals('both credits required', '', DetectProtection(Img.Disk.Side[0]));
    PutCredit(S, 420, 'EXOPAL');
    AssertEquals('Sorcery+', 'Amsoft/EXOPAL (signed T3/S0)', DetectProtection(Img.Disk.Side[0]));
    S.Data[420] := 0;
    PutCredit(Img.Disk.Side[0].Track[1].Sector[4], 8, 'Loader ' + #127 + '1988 Three Inch Software');
    AssertEquals('Three Inch type 3', 'Three Inch Loader type 3-1-4 (signed T1/S4)',
      DetectProtection(Img.Disk.Side[0]));
  finally
    Img.Free;
  end;
end;

procedure TFormatAnalysisTest.TestDiscLocRequiresEmptyTrack1;
var
  Img: TDSKImage;
begin
  Img := BuildUniform(1, 4, 9, 512, $41);
  try
    PutCredit(Img.Disk.Side[0].Track[2].Sector[0], 0, 'DISCLOC');
    AssertEquals('no empty track', '', DetectProtection(Img.Disk.Side[0]));
    Img.Disk.Side[0].Track[1].Sectors := 0;
    AssertEquals('DiscLoc', 'DiscLoc/Oddball (signed T2/S0)', DetectProtection(Img.Disk.Side[0]));
  finally
    Img.Free;
  end;
end;

procedure TFormatAnalysisTest.TestRainbowArtsNeedsBothErrorFlags;
var
  Img: TDSKImage;
  S: TDSKSector;
begin
  Img := BuildUniform(1, 41, 9, 512, $C1);
  try
    S := Img.Disk.Side[0].Track[40].Sector[5];
    S.FDCStatus[1] := $20;
    AssertEquals('one status flag', '', DetectProtection(Img.Disk.Side[0]));
    BreakSector(S);
    AssertEquals('ID $C6 with both flags', 1, Pos('Rainbow Arts', DetectProtection(Img.Disk.Side[0])));
  finally
    Img.Free;
  end;
end;

procedure TFormatAnalysisTest.TestCleanUniformDiskIsUnprotected;
var
  Img: TDSKImage;
begin
  Img := MakeFormatted(0);
  try
    AssertEquals('nothing to report on a clean disk', '',
      DetectProtection(Img.Disk.Side[0]));
  finally
    Img.Free;
  end;
end;

procedure TFormatAnalysisTest.TestSignatureBeyondSectorLengthIsIgnored;
const
  Signature = ' THE ALKATRAZ PROTECTION SYSTEM   (C) 1987  Appleby Associates';
var
  Img: TDSKImage;
  Sector: TDSKSector;
begin
  Img := MakeFormatted(0);
  try
    Sector := Img.Disk.Side[0].Track[0].Sector[0];
    Move(Signature[1], Sector.Data[128], Length(Signature));
    Sector.DataSize := 128;
    AssertEquals('padding after the data does not certify protection', '',
      DetectProtection(Img.Disk.Side[0]));
  finally
    Img.Free;
  end;
end;

// Bad sectors are damage, not protection: every track still has the shape
// every other track has, so there is nothing to say about the disk.
procedure TFormatAnalysisTest.TestUniformDiskWithBadSectorIsUnprotected;
var
  Img: TDSKImage;
begin
  Img := MakeFormatted(0);
  try
    BreakSector(Img.Disk.Side[0].Track[10].Sector[3]);
    BreakSector(Img.Disk.Side[0].Track[11].Sector[0]);
    AssertEquals('bad sectors alone are not protection', '',
      DetectProtection(Img.Disk.Side[0]));
  finally
    Img.Free;
  end;
end;

// The tracks a disk never formatted are not part of its shape. A 40 track
// disk imaged as 42 is still uniform, and its bad sectors are still damage.
procedure TFormatAnalysisTest.TestUniformDiskWithUnformattedTailIsUnprotected;
var
  Img: TDSKImage;
begin
  Img := MakeFormatted(0);
  try
    Img.Disk.Side[0].Tracks := 42; // the two added tracks are unformatted
    BreakSector(Img.Disk.Side[0].Track[10].Sector[3]);
    AssertEquals('an unformatted tail does not make a disk non-uniform', '',
      DetectProtection(Img.Disk.Side[0]));
  finally
    Img.Free;
  end;
end;

// A formatted track that really is a different shape is another matter, and
// with errors alongside it there is still something worth saying.
procedure TFormatAnalysisTest.TestGenuinelyNonUniformDiskWithErrorsIsReported;
var
  Img: TDSKImage;
begin
  Img := MakeFormatted(0);
  try
    Img.Disk.Side[0].Track[20].Sectors := 4; // a real change of shape
    BreakSector(Img.Disk.Side[0].Track[10].Sector[3]);
    AssertTrue('a disk that is really not uniform still reports',
      DetectProtection(Img.Disk.Side[0]) <> '');
  finally
    Img.Free;
  end;
end;

// An unformatted track with formatted tracks still after it is a hole, not a
// tail, and an empty track 1 is how the P.M.S. and Paul Owens loaders show up.
// Ignoring the tail must not go so far as to ignore those.
procedure TFormatAnalysisTest.TestEmptyTrack1IsStillProtection;
var
  Img: TDSKImage;
begin
  Img := MakeFormatted(0);
  try
    Img.Disk.Side[0].Track[1].Sectors := 0;
    AssertTrue('an empty track 1 is not just a gap',
      DetectProtection(Img.Disk.Side[0]) <> '');
  finally
    Img.Free;
  end;
end;

// The worn-out end of a disk: the last tracks damaged, and read badly enough
// that sectors were lost off them as well. The shape still says nothing a
// formatter would not produce, so there is nothing to report.
procedure TFormatAnalysisTest.TestBadHighTracksAreNotProtection;
var
  Img: TDSKImage;
begin
  Img := MakeFormatted(0);
  try
    BreakSector(Img.Disk.Side[0].Track[38].Sector[0]);
    BreakSector(Img.Disk.Side[0].Track[39].Sector[0]);
    AssertEquals('damaged high tracks are not protection', '',
      DetectProtection(Img.Disk.Side[0]));
  finally
    Img.Free;
  end;
end;

// The original XCF2 variant: three directory blocks, format gap 23.
procedure TFormatAnalysisTest.TestSupermat192XCF2StillDetected;
var
  Img: TDSKImage;
  Sec: TDSKSector;
begin
  Img := BuildUniform(1, 40, 10, 512, 1);
  try
    Sec := Img.Disk.Side[0].Track[0].GetFirstLogicalSector;
    Sec.Data[2] := 40;
    Sec.Data[7] := 3;
    Sec.Data[9] := 23;
    AssertEquals('Supermat 192/XCF2', 'Supermat 192/XCF2', Img.Disk.DetectFormat);
  finally
    Img.Free;
  end;
end;

// The other variant Ian Cull's 192K Format program writes: two directory
// blocks and the standard +3 format gap. Same program, same boot banner, but
// the XDPB differs, so it was falling through to nothing.
procedure TFormatAnalysisTest.TestSupermat192TwoEightyTwoVariantDetected;
var
  Img: TDSKImage;
  Sec: TDSKSector;
begin
  Img := BuildUniform(1, 40, 10, 512, 1);
  try
    Sec := Img.Disk.Side[0].Track[0].GetFirstLogicalSector;
    Sec.Data[2] := 40;
    Sec.Data[7] := 2;
    Sec.Data[9] := 82;
    AssertEquals('Supermat 192 2/82', 'Supermat 192 2/82', Img.Disk.DetectFormat);
  finally
    Img.Free;
  end;
end;

// An unrecognised disk whose boot sector is nonetheless a valid disk
// specification is described by its usable capacity rather than left blank.
// (40 - 1 reserved) x 9 x 256 = 89856 bytes = 87KB, and 9 x 256 names nothing.
procedure TFormatAnalysisTest.TestUnknownXDPBReportsCapacity;
var
  Img: TDSKImage;
  Sec: TDSKSector;
begin
  Img := BuildUniform(1, 40, 9, 256, 1);
  try
    Sec := Img.Disk.Side[0].Track[0].GetFirstLogicalSector;
    Sec.Data[0] := 0;   // PCW single-sided spec id
    Sec.Data[2] := 40;  // tracks per side
    Sec.Data[3] := 9;   // sectors per track
    Sec.Data[4] := 1;   // sector size code: 128 shl 1 = 256
    Sec.Data[5] := 1;   // reserved tracks
    AssertEquals('usable capacity named from the spec block', 'Unknown 87KB XDPB format',
      Img.Disk.DetectFormat);
  finally
    Img.Free;
  end;
end;

// The capacity fallback speaks only for a real spec block. A disk whose boot
// sector is not one is still reported as nothing rather than guessed at.
procedure TFormatAnalysisTest.TestUnknownNonXDPBStaysBlank;
var
  Img: TDSKImage;
  Sec: TDSKSector;
begin
  Img := BuildUniform(1, 40, 9, 256, 1);
  try
    Sec := Img.Disk.Side[0].Track[0].GetFirstLogicalSector;
    Sec.Data[0] := 200;  // not a spec id, so not an XDPB
    AssertEquals('no spec block, no guess', '', Img.Disk.DetectFormat);
  finally
    Img.Free;
  end;
end;

// Sector IDs running up in physical order are a 1:1 interleave.
procedure TFormatAnalysisTest.TestInterleaveOneForSequentialIDs;
var
  Img: TDSKImage;
begin
  Img := BuildUniform(1, 1, 9, 512, 0);
  try
    AssertEquals('sequential IDs are a 1:1 interleave', '1',
      DetectInterleave(Img.Disk.Side[0].Track[0]));
  finally
    Img.Free;
  end;
end;

// A 1:3 interleave places the IDs 0,3,6,1,4,7,2,5,8 into physical order. The
// analyser used to reject any interleave above 1: it confirmed the result by
// walking physical order and expecting sequential IDs, which never holds for an
// interleaved track.
procedure TFormatAnalysisTest.TestInterleaveThreeForSkewedIDs;
const
  Layout: array[0..8] of byte = (0, 3, 6, 1, 4, 7, 2, 5, 8);
var
  Img: TDSKImage;
  EIdx: integer;
begin
  Img := BuildUniform(1, 1, 9, 512, 0);
  try
    for EIdx := 0 to 8 do
      Img.Disk.Side[0].Track[0].Sector[EIdx].ID := Layout[EIdx];
    AssertEquals('1:3 interleave is detected', '3',
      DetectInterleave(Img.Disk.Side[0].Track[0]));
  finally
    Img.Free;
  end;
end;

procedure TFormatAnalysisTest.TestInterleaveRejectsShortAndNonSequentialTracks;
var
  Img: TDSKImage;
  Idx: integer;
begin
  Img := BuildUniform(1, 1, 2, 512, 1);
  try
    AssertEquals('a two-sector track cannot establish interleave', ' Too few sectors',
      DetectInterleave(Img.Disk.Side[0].Track[0]));
  finally
    Img.Free;
  end;

  Img := BuildUniform(1, 1, 4, 512, 1);
  try
    for Idx := 0 to 3 do
      Img.Disk.Side[0].Track[0].Sector[Idx].ID := 1 + Idx * 2;
    AssertEquals('IDs without a consecutive pair have no interleave',
      'Non-sequential IDs', DetectInterleave(Img.Disk.Side[0].Track[0]));
  finally
    Img.Free;
  end;
end;

procedure TFormatAnalysisTest.TestAnalyseFormatForEmptyAndRecognizedImages;
var
  Img: TDSKImage;
begin
  Img := TDSKImage.Create;
  try
    AssertEquals('no sectors means unformatted', 'Unformatted', AnalyseFormat(Img.Disk));
  finally
    Img.Free;
  end;

  Img := MakeFormatted(0);
  try
    AssertTrue('recognized format is included in the analysis summary',
      Pos('Amstrad PCW/Spectrum +3 CF2', AnalyseFormat(Img.Disk)) = 1);
  finally
    Img.Free;
  end;
end;

initialization
  RegisterTest(TFormatAnalysisTest);
end.
