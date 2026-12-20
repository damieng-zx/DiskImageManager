unit TestDskImage;

{$mode objfpc}{$H+}

{
  Disk Image Manager - Unit tests for the core TDSKImage model.

  Fixtures are generated synthetically in-code: a blank image is formatted with
  a known TDSKFormatSpecification, then saved and reloaded to prove the
  load/save round-trip preserves geometry. No binary blobs are committed.

  Format indices passed to TDSKFormatSpecification.Create (see DskImage.pas):
    0 = Amstrad PCW/Spectrum +3 (40T, SS, 9 x 512)
    1 = Amstrad PCW CF2DD       (80T, DS, 9 x 512)
    8 = MGT Sam Coupe           (80T, DS, 10 x 512)
}

interface

uses
  Classes, SysUtils, FGL, ZStream, fpcunit, testregistry, DskImage, DSKFormat, DIMUtils, MGTFileSystem;

type
  TMGTFileList = specialize TFPGList<TMGTFile>;

  TDskImageTest = class(TTestCase)
  private
    function MakeFormatted(FormatIndex: integer): TDSKImage;
    function TempName(const Ext: string): string;
    function FileLen(const FileName: string): int64;
    procedure WriteText(Sector: TDSKSector; Offset: integer; const Text: string);
    function CountOf(List: TStringList; const Text: string): integer;
    function HasMessageLike(List: TStringList; const Text: string): boolean;
  published
    procedure TestFormatGeometryPCW;
    procedure TestFormatRejectsExcessiveGeometry;
    procedure TestFormatSectorData;
    procedure TestFormattedCapacity;
    procedure TestTrackSizeAbove64KiB;
    procedure TestRoundTripExtendedDSK;
    procedure TestStandardSaveChecksPaddedSize;
    procedure TestRoundTripStandardDSK;
    procedure TestRawSaveRequiresMGTLayout;
    procedure TestRoundTripMGT;
    procedure TestLoadUppercaseGzippedMGT;
    procedure TestMGTLogicalSectorWalkReachesSideOne;
    procedure TestMGTDeletedEntryIsNotAFile;
    procedure TestMGTDirectoryDecodesProtectedHiddenMetadata;
    procedure TestDetectFormatNotEmpty;
    procedure TestLoadUnformattedExtendedDSK;
    procedure TestLoadTruncatedOffsetInfo;
    procedure TestRecoverExtendedTrackWithMissingSizeEntry;
    procedure TestLoadTruncatedDiskInfo;
    procedure TestGetAllStringsDropsDuplicates;
    procedure TestGetAllStringsKeepsDifferentCase;
    procedure TestGetAllStringsOnEmptyDisk;
    procedure TestGetAllStringsSkipsEmptySectorAndFlushesLastRun;
    procedure TestHighTrackCountOnEmptySide;
    procedure TestIdentifyOnEmptyDisk;
    procedure TestLoadClampsSectorCount;
    procedure TestSectorLayoutUnchangedWhenNumberingFromZero;
    procedure TestSectorLayoutUnchangedWhenNumberingWraps;
    procedure TestSectorIDsSurviveANegativeTrackSkew;
    procedure TestSectorIDsSurviveAnInterleaveWiderThanTheTrack;
    procedure TestToDataRateRejectsValuesOutsideTheEnum;
    procedure TestToRecordingModeRejectsValuesOutsideTheEnum;
    procedure TestLoadClampsTrackDataRateAndRecordingMode;
    procedure TestFinalTrackPadding;
    procedure TestRoundTripExtendedOffsetInfo;
    procedure TestLoadWarnsTooManyTrackSizes;
    procedure TestReloadEmptyStandardDSK;
    procedure TestLoadTruncatedSectorData;
    procedure TestFormatClampsSectorSize;
    procedure TestFindText;
    procedure TestImageFindIncludesStartButFindNextSkipsIt;
    procedure TestExtendedDSKPadsTracksToTrackSizeTable;
    procedure TestStandardDSKSizesTracksByTheLargest;
    procedure TestSaveRefusesSidesWithDifferentTrackCounts;
    procedure TestIdentifyOnASectorTooShortToHoldASpec;
    procedure TestFDCSizeBytesRejectsUnknownCodes;
    procedure TestCopyCountOnUnknownFDCSize;
    procedure TestTrackSizeUniformOnSideWithNoTracks;
    procedure TestLoadImageWithNoTracks;
    procedure TestBootableOnDiskWithNoSides;
    procedure TestIdentifyRejectsImpossibleBlockShift;
    procedure TestIdentifyAcceptsLargeXDpbSector;
    procedure TestIdentifyCPCSystemAndDataSpecs;
    procedure TestIdentifyMGTSpecFromGeometry;
    procedure TestGetSectorByAllocationBlock;
    procedure TestDiskUniformityAndFdcErrors;
    procedure TestBootableOnRecognizesChecksumsAndCPC;
    procedure TestVariantAndOffsetFeatures;
    procedure TestSpecificationDefaultsAndWriteRoundTrip;
    procedure TestLoadedImageIsNotChanged;
    procedure TestSectorEditMarksImageChanged;
    procedure TestFormattingAnEmptySectorUsesFillByte;
    procedure TestSectorFillMarksImageChanged;
    procedure TestTrackUnformatMarksImageChanged;
    procedure TestStandardSaveWritesLengthedSectorsAtTheirSizeCode;
    procedure TestSaveKeepsTrackWhoseSectorsHoldNoData;
    procedure TestSpecificationSizeCodeMatchesASectorSize;
    procedure TestSpecificationCapacitySurvivesAnImpossibleXDpb;
    procedure TestSavingACopyAsStandardDSKLeavesTheImageAlone;
  end;

implementation

procedure TDskImageTest.TestStandardSaveChecksPaddedSize;
var
  Img: TDSKImage;
  Track: TDSKTrack;
begin
  Img := MakeFormatted(0);
  try
    Track := Img.Disk.Side[0].Track[0];
    Track.Sector[0].FDCSize := 8;
    AssertTrue('one large size code fits', Img.CanSave(diStandardDSK));
    Track.Sector[1].FDCSize := 8;
    AssertFalse('two padded sectors exceed the size word', Img.CanSave(diStandardDSK));
    AssertTrue('extended stores the actual lengths', Img.CanSave(diExtendedDSK));
  finally
    Img.Free;
  end;
end;

procedure TDskImageTest.TestRawSaveRequiresMGTLayout;
const
  Formats: array[0..2] of TDSKImageFormat = (diRawMGT, diRawIMG, diRawSAD);
var
  Img: TDSKImage;
  Fmt: TDSKImageFormat;
  Track: TDSKTrack;
begin
  Img := MakeFormatted(3); // CPC Data, sector IDs start at $C1
  try
    for Fmt in Formats do
      AssertFalse('CPC data would be discarded', Img.CanSave(Fmt));
  finally
    Img.Free;
  end;

  Img := MakeFormatted(8);
  try
    Track := Img.Disk.Side[1].Track[79];
    for Fmt in Formats do
    begin
      AssertTrue('complete MGT', Img.CanSave(Fmt));
      Track.Sector[0].ID := Track.Sector[1].ID;
      AssertFalse('duplicate ID', Img.CanSave(Fmt));
      Track.Sector[0].ID := 1;
      Track.Sector[0].DataSize := 511;
      AssertFalse('short sector', Img.CanSave(Fmt));
      Track.Sector[0].DataSize := 513;
      AssertFalse('long sector', Img.CanSave(Fmt));
      Track.Sector[0].DataSize := 512;
    end;
    Track.Sectors := 11;
    AssertFalse('extra sector', Img.CanSave(diRawMGT));
    Track.Sectors := 9;
    AssertFalse('missing sector', Img.CanSave(diRawMGT));
  finally
    Img.Free;
  end;
end;

function TDskImageTest.MakeFormatted(FormatIndex: integer): TDSKImage;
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

function TDskImageTest.TempName(const Ext: string): string;
begin
  // A unique-ish name in the temp directory; the test name keeps parallel
  // suites from colliding.
  Result := IncludeTrailingPathDelimiter(GetTempDir) +
    'dim_test_' + TestName + Ext;
end;

// Plant readable text in a sector. A formatted sector is filled with E5, which
// is outside the printable range, so the text is terminated at both ends.
procedure TDskImageTest.WriteText(Sector: TDSKSector; Offset: integer;
  const Text: string);
var
  Idx: integer;
begin
  for Idx := 1 to Length(Text) do
    Sector.Data[Offset + Idx - 1] := Ord(Text[Idx]);
end;

function TDskImageTest.CountOf(List: TStringList; const Text: string): integer;
var
  Idx: integer;
begin
  Result := 0;
  for Idx := 0 to List.Count - 1 do
    if List[Idx] = Text then Inc(Result);
end;

function TDskImageTest.HasMessageLike(List: TStringList; const Text: string): boolean;
var
  Idx: integer;
begin
  Result := True;
  for Idx := 0 to List.Count - 1 do
    if Pos(Text, List[Idx]) > 0 then exit;
  Result := False;
end;

function TDskImageTest.FileLen(const FileName: string): int64;
var
  Stream: TFileStream;
begin
  Stream := TFileStream.Create(FileName, fmOpenRead or fmShareDenyNone);
  try
    Result := Stream.Size;
  finally
    Stream.Free;
  end;
end;

procedure TDskImageTest.TestFormatGeometryPCW;
var
  Img: TDSKImage;
begin
  Img := MakeFormatted(0);
  try
    AssertEquals('sides', 1, Img.Disk.Sides);
    AssertEquals('tracks', 40, Img.Disk.Side[0].Tracks);
    AssertEquals('sectors per track', 9, Img.Disk.Side[0].Track[0].Sectors);
  finally
    Img.Free;
  end;
end;

procedure TDskImageTest.TestFormatRejectsExcessiveGeometry;
var
  Img: TDSKImage;
  Spec: TDSKFormatSpecification;
begin
  Img := TDSKImage.Create;
  Spec := TDSKFormatSpecification.Create(0);
  try
    Spec.TracksPerSide := 255;
    Spec.SectorsPerTrack := 255;
    Spec.Sides := dsSideDoubleAlternate;
    try
      Img.Disk.Format(Spec);
      Fail('an oversized format must be rejected before allocating sectors');
    except
      on E: ERangeError do
        AssertEquals('no sides were allocated', 0, Img.Disk.Sides);
    end;
    AssertFalse('the rejected format has not changed the disk', Img.IsChanged);
  finally
    Spec.Free;
    Img.Free;
  end;
end;

procedure TDskImageTest.TestFormatSectorData;
var
  Img: TDSKImage;
  Sec: TDSKSector;
begin
  Img := MakeFormatted(0);
  try
    Sec := Img.Disk.Side[0].Track[0].Sector[0];
    AssertEquals('sector size', 512, Sec.DataSize);
    // A freshly formatted PCW/+3 sector is filled with E5 (229)
    AssertEquals('filler byte', 229, Sec.Data[0]);
  finally
    Img.Free;
  end;
end;

procedure TDskImageTest.TestFormattedCapacity;
var
  Img: TDSKImage;
begin
  Img := MakeFormatted(0);
  try
    // 40 tracks x 9 sectors x 512 bytes = 184320 bytes of sector data
    AssertEquals(40 * 9 * 512, Img.Disk.FormattedCapacity);
  finally
    Img.Free;
  end;
end;

procedure TDskImageTest.TestTrackSizeAbove64KiB;
var
  Img: TDSKImage;
  Track: TDSKTrack;
begin
  Img := TDSKImage.Create;
  try
    Img.Disk.Sides := 1;
    Img.Disk.Side[0].Tracks := 1;
    Track := Img.Disk.Side[0].Track[0];
    Track.Sectors := 2;
    Track.Sector[0].DataSize := MaxSectorSize;
    Track.Sector[1].DataSize := MaxSectorSize;
    AssertEquals('track holds both large sectors', 65536, Track.Size);
    AssertEquals('capacity uses the whole track', 65536, Img.Disk.FormattedCapacity);
    AssertEquals('largest track is not truncated', 65536,
      Img.Disk.Side[0].GetLargestTrackSize);
  finally
    Img.Free;
  end;
end;

procedure TDskImageTest.TestRoundTripExtendedDSK;
var
  Img, Reloaded: TDSKImage;
  FileName: string;
begin
  FileName := TempName('.dsk');
  Img := MakeFormatted(1); // 80T DS
  try
    Img.Creator := '';
    AssertTrue('save succeeded',
      Img.SaveFile(FileName, diExtendedDSK, False, False));
    AssertEquals('creator after save', CreatorSig, Img.Creator);
  finally
    Img.Free;
  end;

  Reloaded := TDSKImage.CreateFromFile(FileName);
  try
    AssertFalse('not corrupt', Reloaded.Corrupt);
    AssertEquals('format', Ord(diExtendedDSK), Ord(Reloaded.FileFormat));
    AssertEquals('creator from header', CreatorSig, Reloaded.Creator);
    AssertEquals('sides', 2, Reloaded.Disk.Sides);
    AssertEquals('tracks', 80, Reloaded.Disk.Side[0].Tracks);
    AssertEquals('sectors', 9, Reloaded.Disk.Side[0].Track[0].Sectors);
    AssertEquals('sector size', 512, Reloaded.Disk.Side[0].Track[0].Sector[0].DataSize);
    // The track header carries a sector size of its own, which came back as 0
    // and was written back out as a size code meaning 128 bytes
    AssertEquals('track sector size', 512, Reloaded.Disk.Side[0].Track[0].SectorSize);
  finally
    Reloaded.Free;
    DeleteFile(FileName);
  end;
end;

procedure TDskImageTest.TestRoundTripStandardDSK;
var
  Img, Reloaded: TDSKImage;
  FileName: string;
begin
  FileName := TempName('.dsk');
  Img := MakeFormatted(0); // 40T SS
  try
    AssertTrue('save succeeded',
      Img.SaveFile(FileName, diStandardDSK, False, False));
  finally
    Img.Free;
  end;

  Reloaded := TDSKImage.CreateFromFile(FileName);
  try
    AssertFalse('not corrupt', Reloaded.Corrupt);
    AssertEquals('format', Ord(diStandardDSK), Ord(Reloaded.FileFormat));
    AssertEquals('sides', 1, Reloaded.Disk.Sides);
    AssertEquals('tracks', 40, Reloaded.Disk.Side[0].Tracks);
    AssertEquals('sectors', 9, Reloaded.Disk.Side[0].Track[0].Sectors);
  finally
    Reloaded.Free;
    DeleteFile(FileName);
  end;
end;

procedure TDskImageTest.TestRoundTripMGT;
var
  Img, Reloaded: TDSKImage;
  FileName: string;
begin
  FileName := TempName('.mgt');
  Img := MakeFormatted(8); // MGT Sam Coupe, 80T DS 10 x 512
  try
    AssertTrue('save a copy', Img.SaveFile(FileName, diRawMGT, True, False));
    AssertEquals('copy leaves creator alone', CreatorSig, Img.Creator);
    AssertTrue('save succeeded',
      Img.SaveFile(FileName, diRawMGT, False, False));
    AssertEquals('raw save clears creator', '', Img.Creator);
  finally
    Img.Free;
  end;

  // Raw MGT images are recognised by extension + exact size (819200 bytes)
  AssertEquals('raw MGT size', MGTRawSize, FileLen(FileName));

  Reloaded := TDSKImage.CreateFromFile(FileName);
  try
    AssertFalse('not corrupt', Reloaded.Corrupt);
    AssertEquals('format', Ord(diRawMGT), Ord(Reloaded.FileFormat));
    AssertEquals('raw MGT has no creator', '', Reloaded.Creator);
    AssertEquals('sides', 2, Reloaded.Disk.Sides);
    AssertEquals('tracks', 80, Reloaded.Disk.Side[0].Tracks);
    AssertEquals('sectors', 10, Reloaded.Disk.Side[0].Track[0].Sectors);
  finally
    Reloaded.Free;
    DeleteFile(FileName);
  end;
end;

procedure TDskImageTest.TestLoadUppercaseGzippedMGT;
var
  Img, Reloaded: TDSKImage;
  RawFile, GzFile: string;
  Input: TFileStream;
  Output: TGZFileStream;
begin
  RawFile := TempName('.mgt');
  GzFile := TempName('.MGT.GZ');
  Img := MakeFormatted(8);
  try
    AssertTrue('raw image saved', Img.SaveFile(RawFile, diRawMGT, False, False));
  finally
    Img.Free;
  end;

  Input := TFileStream.Create(RawFile, fmOpenRead);
  try
    Output := TGZFileStream.Create(GzFile, gzopenwrite);
    try
      Output.CopyFrom(Input, 0);
    finally
      Output.Free;
    end;
  finally
    Input.Free;
  end;

  try
    Reloaded := TDSKImage.CreateFromFile(GzFile);
    try
      AssertFalse('decompressed MGT is valid', Reloaded.Corrupt);
      AssertEquals('detected as raw MGT', Ord(diRawMGT), Ord(Reloaded.FileFormat));
      AssertEquals('compressed path retained', GzFile, Reloaded.FileName);
    finally
      Reloaded.Free;
    end;
  finally
    DeleteFile(RawFile);
    DeleteFile(GzFile);
  end;
end;

procedure TDskImageTest.TestMGTLogicalSectorWalkReachesSideOne;
var
  Img: TDSKImage;
  LastOnSideZero, FirstOnSideOne: TDSKSector;
begin
  Img := TDSKImage.Create;
  try
    Img.FileFormat := diRawMGT;
    Img.Disk.Sides := 2;
    Img.Disk.Side[0].Tracks := 80;
    Img.Disk.Side[1].Tracks := 1;
    Img.Disk.Side[0].Track[79].Logical := 79;
    Img.Disk.Side[0].Track[79].Sectors := 1;
    LastOnSideZero := Img.Disk.Side[0].Track[79].Sector[0];
    LastOnSideZero.ID := 10;
    Img.Disk.Side[1].Track[0].Logical := 128;
    Img.Disk.Side[1].Track[0].Sectors := 1;
    FirstOnSideOne := Img.Disk.Side[1].Track[0].Sector[0];
    FirstOnSideOne.ID := 1;
    AssertTrue('the logical walk reaches side 1',
      Img.Disk.GetNextLogicalSector(LastOnSideZero) = FirstOnSideOne);
  finally
    Img.Free;
  end;
end;

procedure TDskImageTest.TestMGTDeletedEntryIsNotAFile;
var
  Img: TDSKImage;
  FSys: TMGTFileSystem;
  Sec: TDSKSector;
begin
  Img := TDSKImage.Create;
  try
    Img.Disk.Sides := 1;
    Img.Disk.Side[0].Tracks := 1;
    Img.Disk.Side[0].Track[0].Sectors := 1;
    Sec := Img.Disk.Side[0].Track[0].Sector[0];
    Sec.ID := 1;
    Sec.Data[0] := 0; // erased, but retains a name and one allocated sector
    Sec.Data[1] := Ord('D');
    Sec.Data[12] := 1;
    Sec.Data[14] := 1;
    FSys := TMGTFileSystem.Create(Img.Disk);
    try
      AssertTrue('erased entry is not a file', FSys.ReadFileEntry(Sec.Data, 0) = nil);
    finally
      FSys.Free;
    end;
  finally
    Img.Free;
  end;
end;

procedure TDskImageTest.TestMGTDirectoryDecodesProtectedHiddenMetadata;
var
  Img: TDSKImage;
  FSys: TMGTFileSystem;
  Files: TMGTFileList;
  FileItem: TMGTFile;
  Sec: TDSKSector;
begin
  Img := MakeFormatted(8);
  try
    Sec := Img.Disk.GetFirstSector;
    Sec.AdvertisedSize := 512; // raw MGT sectors advertise their on-disk size
    Sec.Data[0] := 1 or 64 or 128; // BASIC, protected and hidden
    FillChar(Sec.Data[1], 10, Ord(' '));
    WriteText(Sec, 1, 'PROGRAM');
    Sec.Data[11] := 0;
    Sec.Data[12] := 2; // two sectors allocated, big-endian
    Sec.Data[13] := 0; // first logical track
    Sec.Data[14] := 1; // first sector ID
    Sec.Data[219] := $FF; // no autostart line

    FSys := TMGTFileSystem.Create(Img.Disk);
    try
      Files := FSys.Directory;
      try
        AssertEquals('one live directory entry', 1, Files.Count);
        FileItem := Files[0];
        AssertEquals('filename', 'PROGRAM', FileItem.FileName);
        AssertEquals('metadata flags', 'BASIC (protected) (hidden)', FileItem.Meta);
        AssertEquals('sector count', 2, FileItem.SectorsAllocated);
        AssertEquals('allocated bytes', 1024, FileItem.AllocatedSize);
        AssertTrue('first sector resolved', FileItem.FirstSector = Sec);
      finally
        for FileItem in Files do FileItem.Free;
        Files.Free;
      end;
    finally
      FSys.Free;
    end;
  finally
    Img.Free;
  end;
end;

procedure TDskImageTest.TestDetectFormatNotEmpty;
var
  Img: TDSKImage;
begin
  Img := MakeFormatted(0);
  try
    // We don't pin the exact string, only that detection produces something
    AssertTrue('format detected', Trim(Img.Disk.DetectFormat) <> '');
  finally
    Img.Free;
  end;
end;

// An Extended DSK that declares tracks but carries no track data at all (a
// 256-byte header with an all-zero track-size table, as emitted by HxC for an
// unformatted disk). Loading one used to crash in format detection when it
// dereferenced the non-existent first sector; it should now load cleanly and
// report itself as unformatted.
procedure TDskImageTest.TestLoadUnformattedExtendedDSK;
var
  Header: TDSKInfoBlock;
  Stream: TFileStream;
  FileName: string;
  Img: TDSKImage;
begin
  FileName := TempName('.dsk');
  FillChar(Header, SizeOf(Header), 0);
  Move(DiskInfoExtended[1], Header.DiskInfoBlock, Length(DiskInfoExtended));
  Header.Disk_NumTracks := 43;
  Header.Disk_NumSides := 1;
  // Disk_ExtTrackSize left all zero: every declared track is unformatted.

  Stream := TFileStream.Create(FileName, fmCreate);
  try
    Stream.WriteBuffer(Header, SizeOf(Header));
  finally
    Stream.Free;
  end;

  try
    Img := TDSKImage.CreateFromFile(FileName);
    try
      AssertEquals('sides', 1, Img.Disk.Sides);
      AssertEquals('tracks', 43, Img.Disk.Side[0].Tracks);
      AssertEquals('no formatted sectors', 0, Img.Disk.Side[0].Track[0].Sectors);
      // Regression: this call previously dereferenced a nil first sector.
      AssertEquals('format', 'Unformatted', Img.Disk.DetectFormat);
    finally
      Img.Free;
    end;
  finally
    DeleteFile(FileName);
  end;
end;

procedure TDskImageTest.TestLoadTruncatedOffsetInfo;
var
  Header: TDSKInfoBlock;
  OffsetInfo: TOFFInfoBlock;
  Stream: TFileStream;
  FileName: string;
  Img: TDSKImage;
  CompleteMarker: integer;
begin
  FileName := TempName('.dsk');
  FillChar(Header, SizeOf(Header), 0);
  Move(DiskInfoExtended[1], Header.DiskInfoBlock, Length(DiskInfoExtended));
  Header.Disk_NumTracks := 1;
  Header.Disk_NumSides := 1;
  FillChar(OffsetInfo, SizeOf(OffsetInfo), 0);
  Move(DiskSectorOffsetBlock[1], OffsetInfo.OFF_Marker, Length(DiskSectorOffsetBlock));

  try
    for CompleteMarker := 0 to 1 do
    begin
      Stream := TFileStream.Create(FileName, fmCreate);
      try
        Stream.WriteBuffer(Header, SizeOf(Header));
        if CompleteMarker = 1 then
          Stream.WriteBuffer(OffsetInfo, SizeOf(OffsetInfo))
        else
          Stream.WriteBuffer(OffsetInfo, 1);
      finally
        Stream.Free;
      end;
      Img := TDSKImage.CreateFromFile(FileName);
      try
        AssertTrue('short Offset-Info must be marked corrupt', Img.Corrupt);
      finally
        Img.Free;
      end;
    end;
  finally
    DeleteFile(FileName);
  end;
end;

procedure TDskImageTest.TestRecoverExtendedTrackWithMissingSizeEntry;
var
  Header: TDSKInfoBlock;
  TrackInfo: TTRKInfoBlock;
  SectorInfo: TSCTInfoBlock;
  Payload: array[0..127] of byte;
  Stream: TFileStream;
  FileName: string;
  Img: TDSKImage;
  Idx: integer;
begin
  FileName := TempName('.dsk');
  FillChar(Header, SizeOf(Header), 0);
  Move(DiskInfoExtended[1], Header.DiskInfoBlock, Length(DiskInfoExtended));
  Header.Disk_NumTracks := 1;
  Header.Disk_NumSides := 1;
  // Extended track-size table intentionally left zero despite following data.

  FillChar(TrackInfo, SizeOf(TrackInfo), 0);
  Move(DiskInfoTrack[1], TrackInfo.TrackData, Length(DiskInfoTrack));
  TrackInfo.TIB_TrackNum := 0;
  TrackInfo.TIB_SideNum := 0;
  TrackInfo.TIB_DataRate := 1;
  TrackInfo.TIB_RecordingMode := 1;
  TrackInfo.TIB_SectorSize := 0;
  TrackInfo.TIB_NumSectors := 1;
  FillChar(SectorInfo, SizeOf(SectorInfo), 0);
  SectorInfo.SIB_TrackNum := 0;
  SectorInfo.SIB_SideNum := 0;
  SectorInfo.SIB_ID := 1;
    SectorInfo.SIB_Size := 0;
    SectorInfo.SIB_DataLength := SizeOf(Payload);
  for Idx := 0 to High(Payload) do Payload[Idx] := Idx xor $A5;
  Move(SectorInfo, TrackInfo.SectorInfoList[0], SizeOf(SectorInfo));

  Stream := TFileStream.Create(FileName, fmCreate);
  try
    Stream.WriteBuffer(Header, SizeOf(Header));
    Stream.WriteBuffer(TrackInfo, SizeOf(TrackInfo));
    Stream.WriteBuffer(Payload, SizeOf(Payload));
  finally
    Stream.Free;
  end;

  try
    Img := TDSKImage.CreateFromFile(FileName);
    try
      AssertFalse('recovered track is valid', Img.Corrupt);
      AssertTrue('recovery is reported', HasMessageLike(Img.Messages, 'recovered 1 track'));
      AssertEquals('one sector recovered', 1, Img.Disk.Side[0].Track[0].Sectors);
      AssertEquals('sector length from its size code', 128,
        Img.Disk.Side[0].Track[0].Sector[0].DataSize);
      AssertEquals('sector payload recovered', Payload[127],
        Img.Disk.Side[0].Track[0].Sector[0].Data[127]);
    finally
      Img.Free;
    end;
  finally
    DeleteFile(FileName);
  end;
end;

procedure TDskImageTest.TestLoadTruncatedDiskInfo;
var
  Stream: TFileStream;
  FileName: string;
  Img: TDSKImage;
begin
  FileName := TempName('.dsk');
  Stream := TFileStream.Create(FileName, fmCreate);
  try
    Stream.WriteBuffer(DiskInfoStandard[1], Length(DiskInfoStandard));
  finally
    Stream.Free;
  end;
  try
    Img := TDSKImage.CreateFromFile(FileName);
    try
      AssertTrue('a recognized but incomplete header is corrupt', Img.Corrupt);
      AssertEquals('no geometry was allocated', 0, Img.Disk.Sides);
    finally
      Img.Free;
    end;
  finally
    DeleteFile(FileName);
  end;
end;

procedure TDskImageTest.TestGetAllStringsDropsDuplicates;
var
  Img: TDSKImage;
  Sec: TDSKSector;
  Strings: TStringList;
begin
  Img := MakeFormatted(0);
  try
    Sec := Img.Disk.Side[0].Track[0].Sector[0];
    WriteText(Sec, 100, 'HELLO WORLD');
    WriteText(Sec, 200, 'HELLO WORLD');
    WriteText(Sec, 300, 'GOODBYE CRUEL WORLD');

    Strings := Img.Disk.GetAllStrings(5, 4);
    try
      AssertEquals('repeated string listed once', 1,
        CountOf(Strings, 'HELLO WORLD'));
      AssertEquals('other strings kept', 1,
        CountOf(Strings, 'GOODBYE CRUEL WORLD'));
    finally
      Strings.Free;
    end;
  finally
    Img.Free;
  end;
end;

procedure TDskImageTest.TestGetAllStringsKeepsDifferentCase;
var
  Img: TDSKImage;
  Sec: TDSKSector;
  Strings: TStringList;
begin
  Img := MakeFormatted(0);
  try
    Sec := Img.Disk.Side[0].Track[0].Sector[0];
    WriteText(Sec, 100, 'HELLO WORLD');
    WriteText(Sec, 200, 'hello world');

    // Different bytes on the disk, so both are worth reporting
    Strings := Img.Disk.GetAllStrings(5, 4);
    try
      AssertEquals('upper kept', 1, CountOf(Strings, 'HELLO WORLD'));
      AssertEquals('lower kept', 1, CountOf(Strings, 'hello world'));
    finally
      Strings.Free;
    end;
  finally
    Img.Free;
  end;
end;

// A disk with no sides at all has no first sector to start the walk from.
// GetAllStrings used to reach straight for Side[0].Track[0].Sector[0].
procedure TDskImageTest.TestGetAllStringsOnEmptyDisk;
var
  Img: TDSKImage;
  Strings: TStringList;
begin
  Img := TDSKImage.Create;
  try
    AssertEquals('no sides to walk', 0, Img.Disk.Sides);
    Strings := Img.Disk.GetAllStrings(5, 4);
    try
      AssertEquals('nothing found', 0, Strings.Count);
    finally
      Strings.Free;
    end;
  finally
    Img.Free;
  end;
end;

procedure TDskImageTest.TestGetAllStringsSkipsEmptySectorAndFlushesLastRun;
var
  Img: TDSKImage;
  Strings: TStringList;
begin
  Img := TDSKImage.Create;
  try
    Img.Disk.Sides := 1;
    Img.Disk.Side[0].Tracks := 1;
    Img.Disk.Side[0].Track[0].Sectors := 2;
    with Img.Disk.Side[0].Track[0] do
    begin
      Sector[0].ID := 1;
      Sector[0].Data[0] := Ord('X');
      Sector[0].DataSize := 0;
      Sector[1].ID := 2;
      Sector[1].DataSize := 5;
      WriteText(Sector[1], 0, 'HELLO');
    end;
    Strings := Img.Disk.GetAllStrings(5, 4);
    try
      AssertEquals('last text run emitted without a delimiter', 1,
        CountOf(Strings, 'HELLO'));
      AssertEquals('no byte from an empty sector', 1, Strings.Count);
    finally
      Strings.Free;
    end;
  finally
    Img.Free;
  end;
end;

// A side can exist with no tracks on it. GetHighTrackCount counts down from
// Tracks, and used to read the track before testing the count, so an empty
// side indexed Track[-1] on its way to answering 0.
procedure TDskImageTest.TestHighTrackCountOnEmptySide;
var
  Img: TDSKImage;
begin
  Img := TDSKImage.Create;
  try
    Img.Disk.Sides := 1;
    AssertEquals('side has no tracks', 0, Img.Disk.Side[0].Tracks);
    AssertEquals('high track count', 0, Img.Disk.Side[0].HighTrackCount);
  finally
    Img.Free;
  end;
end;

// Identify fingerprints the first logical sector, but an image need not have a
// logical track 0 to take one from; it used to dereference the missing track.
procedure TDskImageTest.TestIdentifyOnEmptyDisk;
var
  Img: TDSKImage;
begin
  Img := TDSKImage.Create;
  try
    AssertTrue('no logical track 0', Img.Disk.GetLogicalTrack(0) = nil);
    Img.Disk.Specification.Identify;
    AssertTrue('format left invalid',
      Img.Disk.Specification.Format = dsFormatInvalid);
  finally
    Img.Free;
  end;
end;

// A track states its sector count in a byte, but a 256-byte Track-Info block
// only has room to describe MaxTrackInfoSectors of them. Reading the entries a
// malformed count claimed ran off the end of the block, a local on the stack.
procedure TDskImageTest.TestLoadClampsSectorCount;
var
  Header: TDSKInfoBlock;
  TrackInfo: TTRKInfoBlock;
  Stream: TFileStream;
  FileName: string;
  Img: TDSKImage;
begin
  FileName := TempName('.dsk');

  FillChar(Header, SizeOf(Header), 0);
  Move(DiskInfoExtended[1], Header.DiskInfoBlock, Length(DiskInfoExtended));
  Header.Disk_NumTracks := 1;
  Header.Disk_NumSides := 1;
  Header.Disk_ExtTrackSize[0] := 2; // 512: the Track-Info block, and no sectors

  FillChar(TrackInfo, SizeOf(TrackInfo), 0);
  Move(DiskInfoTrack[1], TrackInfo.TrackData, Length(DiskInfoTrack));
  TrackInfo.TIB_NumSectors := 255;
  // SectorInfoList left zero, so the entries there really are read as empty

  Stream := TFileStream.Create(FileName, fmCreate);
  try
    Stream.WriteBuffer(Header, SizeOf(Header));
    Stream.WriteBuffer(TrackInfo, SizeOf(TrackInfo));
  finally
    Stream.Free;
  end;

  try
    Img := TDSKImage.CreateFromFile(FileName);
    try
      AssertEquals('sectors capped at what a track can describe',
        MaxTrackInfoSectors, Img.Disk.Side[0].Track[0].Sectors);
    finally
      Img.Free;
    end;
  finally
    DeleteFile(FileName);
  end;
end;

// The Extended header holds one track size per track per side, so a double
// sided image can only carry half as many tracks as the table has entries. The
// guard tested the track count on its own and let the rest index past it.
procedure TDskImageTest.TestLoadWarnsTooManyTrackSizes;
var
  Header: TDSKInfoBlock;
  Stream: TFileStream;
  FileName: string;
  Img: TDSKImage;
begin
  FileName := TempName('.dsk');

  FillChar(Header, SizeOf(Header), 0);
  Move(DiskInfoExtended[1], Header.DiskInfoBlock, Length(DiskInfoExtended));
  Header.Disk_NumTracks := 200;
  Header.Disk_NumSides := 2; // 400 track sizes wanted, from a table holding 204
  // Disk_ExtTrackSize left zero, so there is no track data to go looking for

  Stream := TFileStream.Create(FileName, fmCreate);
  try
    Stream.WriteBuffer(Header, SizeOf(Header));
  finally
    Stream.Free;
  end;

  try
    Img := TDSKImage.CreateFromFile(FileName);
    try
      AssertTrue('warned that the header holds fewer track sizes than that',
        HasMessageLike(Img.Messages, 'track sizes a header holds'));
    finally
      Img.Free;
    end;
  finally
    DeleteFile(FileName);
  end;
end;

// A standard image with nothing formatted on it records a track size of 0,
// which is what this app writes for one. Reading it back took the 256 byte
// Track-Info block off that, and the size is unsigned, so the track came back
// as 65280 bytes long and the load ran off the end of its own output.
procedure TDskImageTest.TestReloadEmptyStandardDSK;
var
  Img: TDSKImage;
  FileName: string;
begin
  FileName := TempName('.dsk');
  try
    Img := TDSKImage.Create;
    try
      Img.Disk.Sides := 1;
      Img.Disk.Side[0].Tracks := 40; // declared, but never formatted
      AssertTrue('saved', Img.SaveFile(FileName, diStandardDSK, True, False));
    finally
      Img.Free;
    end;

    Img := TDSKImage.CreateFromFile(FileName);
    try
      AssertEquals('tracks', 40, Img.Disk.Side[0].Tracks);
      AssertEquals('still unformatted', 0, Img.Disk.Side[0].Track[0].Sectors);
    finally
      Img.Free;
    end;
  finally
    DeleteFile(FileName);
  end;
end;

// A track can promise more sector data than the file has left. The truncation
// was noticed and reported, but the read went ahead for the whole sector
// anyway and raised instead.
procedure TDskImageTest.TestLoadTruncatedSectorData;
const
  Written = 100; // of the 512 the sector claims
var
  Header: TDSKInfoBlock;
  TrackInfo: TTRKInfoBlock;
  SectorInfo: TSCTInfoBlock;
  Stream: TFileStream;
  FileName: string;
  Img: TDSKImage;
  Pad: array[0..Written - 1] of byte;
begin
  FileName := TempName('.dsk');

  FillChar(Header, SizeOf(Header), 0);
  Move(DiskInfoExtended[1], Header.DiskInfoBlock, Length(DiskInfoExtended));
  Header.Disk_NumTracks := 1;
  Header.Disk_NumSides := 1;
  Header.Disk_ExtTrackSize[0] := 3; // 768: the Track-Info block and 512 of data

  FillChar(TrackInfo, SizeOf(TrackInfo), 0);
  Move(DiskInfoTrack[1], TrackInfo.TrackData, Length(DiskInfoTrack));
  TrackInfo.TIB_NumSectors := 1;

  FillChar(SectorInfo, SizeOf(SectorInfo), 0);
  SectorInfo.SIB_ID := 1;
  SectorInfo.SIB_Size := 2;
  SectorInfo.SIB_DataLength := 512;
  Move(SectorInfo, TrackInfo.SectorInfoList[0], SizeOf(SectorInfo));

  FillChar(Pad, SizeOf(Pad), 0);

  Stream := TFileStream.Create(FileName, fmCreate);
  try
    Stream.WriteBuffer(Header, SizeOf(Header));
    Stream.WriteBuffer(TrackInfo, SizeOf(TrackInfo));
    Stream.WriteBuffer(Pad, SizeOf(Pad)); // the sector cut short
  finally
    Stream.Free;
  end;

  try
    Img := TDSKImage.CreateFromFile(FileName);
    try
      AssertEquals('sector cut to what the file had left', Written,
        Img.Disk.Side[0].Track[0].Sector[0].DataSize);
      AssertEquals('size it claimed kept as advertised', 512,
        Img.Disk.Side[0].Track[0].Sector[0].AdvertisedSize);
    finally
      Img.Free;
    end;
  finally
    DeleteFile(FileName);
  end;
end;

// A sector's buffer is a fixed MaxSectorSize but a format specification states
// its sector size in a word, and formatting filled each sector to that size
// without checking it fit.
procedure TDskImageTest.TestFormatClampsSectorSize;
var
  Img: TDSKImage;
  Spec: TDSKFormatSpecification;
begin
  Img := TDSKImage.Create;
  try
    Img.Disk.Sides := 1;
    Img.Disk.Side[0].Tracks := 1;

    Spec := TDSKFormatSpecification.Create(0);
    try
      Spec.SectorSize := High(word);
      Img.Disk.Side[0].Track[0].Format(Spec);
    finally
      Spec.Free;
    end;

    AssertEquals('sector size capped at the buffer', MaxSectorSize,
      Img.Disk.Side[0].Track[0].Sector[0].DataSize);
  finally
    Img.Free;
  end;
end;

procedure TDskImageTest.TestFindText;
var
  Img: TDSKImage;
  Sec: TDSKSector;
begin
  Img := MakeFormatted(0);
  try
    Sec := Img.Disk.Side[0].Track[0].Sector[0];
    WriteText(Sec, 100, 'AAB');
    WriteText(Sec, 200, 'HELLO');

    // The search walked the data once and restarted the needle on a mismatch
    // without retrying the byte it failed on, so a match whose start repeats
    // its own first byte was stepped over: AB really is in AAB, at 101.
    AssertEquals('AB found in AAB', 102, Sec.FindText('AB', True));

    AssertEquals('plain match', 204, Sec.FindText('HELLO', True));
    AssertEquals('matches without case', 204, Sec.FindText('hello', False));
    AssertEquals('case sensitive misses', -1, Sec.FindText('hello', True));
    AssertEquals('absent text', -1, Sec.FindText('NOTHERE', True));
    // Text[1] of an empty needle is not a character at all
    AssertEquals('empty needle finds nothing', -1, Sec.FindText('', True));
  finally
    Img.Free;
  end;
end;

// An extended image's track size table is written in whole 256-byte blocks and
// rounded up to reach one, but only the sectors were written, so the file fell
// short of what the table promised and every track after a short one sat
// somewhere other than where the table said.
procedure TDskImageTest.TestExtendedDSKPadsTracksToTrackSizeTable;
var
  Img: TDSKImage;
  FileName: string;
  Header: TDSKInfoBlock;
  Stream: TFileStream;
  Promised: int64;
  Idx: integer;
begin
  FileName := TempName('.dsk');
  try
    Img := MakeFormatted(0); // 40 tracks, 1 side, 9 x 512
    try
      // Leave track 0 short of filling its last block
      Img.Disk.Side[0].Track[0].Sector[0].DataSize := 300;
      AssertTrue('saved', Img.SaveFile(FileName, diExtendedDSK, True, False));
    finally
      Img.Free;
    end;

    Stream := TFileStream.Create(FileName, fmOpenRead or fmShareDenyNone);
    try
      Stream.ReadBuffer(Header, SizeOf(Header));
    finally
      Stream.Free;
    end;

    Promised := SizeOf(Header);
    for Idx := 0 to (Header.Disk_NumTracks * Header.Disk_NumSides) - 1 do
      Promised := Promised + (Header.Disk_ExtTrackSize[Idx] * TrackBlockSize);
    AssertEquals('file holds every byte the track size table promises',
      Promised, FileLen(FileName));

    Img := TDSKImage.CreateFromFile(FileName);
    try
      AssertEquals('short sector kept its length', 300,
        Img.Disk.Side[0].Track[0].Sector[0].DataSize);
      AssertEquals('the track after it is still whole', 9,
        Img.Disk.Side[0].Track[1].Sectors);
      AssertEquals('and holds its own data', 512,
        Img.Disk.Side[0].Track[1].Sector[0].DataSize);
    finally
      Img.Free;
    end;
  finally
    DeleteFile(FileName);
  end;
end;

// A standard image gives every track the one size, and it was taken from track
// 0 alone: the test meant to raise it for a larger track compared sector data
// against a size that counts the track header too, so it never fired. The
// tracks were written at their own sizes regardless, so nothing after the first
// one differing landed where the header said.
procedure TDskImageTest.TestStandardDSKSizesTracksByTheLargest;
var
  Img: TDSKImage;
  FileName: string;
  Header: TDSKInfoBlock;
  Stream: TFileStream;
begin
  FileName := TempName('.dsk');
  try
    Img := MakeFormatted(0); // 40 tracks, 1 side, 9 x 512
    try
      // Make track 0 the smallest, so the largest track is not the one asked
      Img.Disk.Side[0].Track[0].Sector[0].FDCSize := 1; // 256 bytes
      Img.Disk.Side[0].Track[0].Sector[0].DataSize := 256;
      AssertTrue('saved', Img.SaveFile(FileName, diStandardDSK, True, False));
    finally
      Img.Free;
    end;

    Stream := TFileStream.Create(FileName, fmOpenRead or fmShareDenyNone);
    try
      Stream.ReadBuffer(Header, SizeOf(Header));
    finally
      Stream.Free;
    end;

    AssertEquals('track size fits the largest track', 4864, Header.Disk_StdTrackSize);
    AssertEquals('every track takes the size the header gives',
      SizeOf(Header) + (Header.Disk_NumTracks * Header.Disk_NumSides *
      Header.Disk_StdTrackSize), FileLen(FileName));

    Img := TDSKImage.CreateFromFile(FileName);
    try
      AssertEquals('the largest track is still whole', 9,
        Img.Disk.Side[0].Track[39].Sectors);
      AssertEquals('and holds its own data', 512,
        Img.Disk.Side[0].Track[39].Sector[0].DataSize);
    finally
      Img.Free;
    end;
  finally
    DeleteFile(FileName);
  end;
end;

// A sector's FDC size code is a raw byte off the disk, and the sector
// properties window will set any of the 256 of them. Only nine are defined, so
// the rest have no size to report and must not be looked up in the table.
procedure TDskImageTest.TestFDCSizeBytesRejectsUnknownCodes;
begin
  AssertEquals('code 0 is 128 bytes', 128, GetFDCSizeBytes(0));
  AssertEquals('code 2 is 512 bytes', 512, GetFDCSizeBytes(2));
  AssertEquals('code 8 is the largest defined', MaxSectorSize, GetFDCSizeBytes(8));
  AssertEquals('one past the last defined code', 0, GetFDCSizeBytes(9));
  AssertEquals('the largest a byte holds', 0, GetFDCSizeBytes(255));
end;

procedure TDskImageTest.TestCopyCountOnUnknownFDCSize;
var
  Img: TDSKImage;
  Sec: TDSKSector;
begin
  Img := MakeFormatted(0);
  try
    Sec := Img.Disk.Side[0].Track[0].Sector[0];
    Sec.FDCSize := 200;
    AssertEquals('a size code with no size declares one copy', 1, Sec.GetCopyCount);
    AssertEquals('and the whole record is that copy', Sec.DataSize, Sec.GetCopySize);
  finally
    Img.Free;
  end;
end;

// A header can claim a side and no tracks at all. Reading the size of the first
// of none went through a track array that had never been allocated.
procedure TDskImageTest.TestTrackSizeUniformOnSideWithNoTracks;
var
  Img: TDSKImage;
begin
  Img := TDSKImage.Create;
  try
    Img.Disk.Sides := 1;
    AssertEquals('a side with no tracks has nothing to disagree about',
      True, Img.Disk.IsTrackSizeUniform);
  finally
    Img.Free;
  end;
end;

procedure TDskImageTest.TestLoadImageWithNoTracks;
var
  Header: TDSKInfoBlock;
  Stream: TFileStream;
  FileName: string;
  Img: TDSKImage;
begin
  FileName := TempName('.dsk');

  FillChar(Header, SizeOf(Header), 0);
  Move(DiskInfoExtended[1], Header.DiskInfoBlock, Length(DiskInfoExtended));
  Header.Disk_NumTracks := 0;
  Header.Disk_NumSides := 1;

  Stream := TFileStream.Create(FileName, fmCreate);
  try
    Stream.WriteBuffer(Header, SizeOf(Header));
  finally
    Stream.Free;
  end;

  try
    Img := TDSKImage.CreateFromFile(FileName);
    try
      AssertEquals('the side the header claimed', 1, Img.Disk.Sides);
      AssertEquals('with no tracks on it', 0, Img.Disk.Side[0].Tracks);
      // What the image view asks of every image it opens
      AssertEquals('track size is uniform', True, Img.Disk.IsTrackSizeUniform);
      AssertEquals('nothing formatted', 0, Img.Disk.FormattedCapacity);
      AssertEquals('and no largest track', 0, Img.Disk.Side[0].GetLargestTrackSize);
    finally
      Img.Free;
    end;
  finally
    DeleteFile(FileName);
  end;
end;

procedure TDskImageTest.TestImageFindIncludesStartButFindNextSkipsIt;
var
  Img: TDSKImage;
  First, Second: TDSKSector;
begin
  Img := MakeFormatted(0);
  try
    First := Img.Disk.Side[0].Track[0].Sector[0];
    Second := Img.Disk.Side[0].Track[0].Sector[1];
    WriteText(First, 0, 'SEARCH');
    WriteText(Second, 0, 'SEARCH');
    AssertTrue('a new find includes its first sector',
      Img.FindText(First, 'SEARCH', True, True) = First);
    AssertTrue('find next starts after its previous match',
      Img.FindText(First, 'SEARCH', True, False) = Second);
  finally
    Img.Free;
  end;
end;

procedure TDskImageTest.TestBootableOnDiskWithNoSides;
var
  Header: TDSKInfoBlock;
  Stream: TFileStream;
  FileName: string;
  Img: TDSKImage;
begin
  FileName := TempName('.dsk');
  FillChar(Header, SizeOf(Header), 0);
  Move(DiskInfoStandard[1], Header.DiskInfoBlock, Length(DiskInfoStandard));
  Header.Disk_NumTracks := 1;
  Header.Disk_NumSides := 0;
  Stream := TFileStream.Create(FileName, fmCreate);
  try
    Stream.WriteBuffer(Header, SizeOf(Header));
  finally
    Stream.Free;
  end;

  try
    Img := TDSKImage.CreateFromFile(FileName);
    try
      AssertEquals('header has no sides', 0, Img.Disk.Sides);
      AssertEquals('no boot sector to inspect', '', Img.Disk.BootableOn);
    finally
      Img.Free;
    end;
  finally
    DeleteFile(FileName);
  end;
end;

// The block shift is a raw byte off the boot sector. Past MaxBlockShift the
// block size shifted out of a 32-bit integer and came back 0, which the block
// count then divided by.
procedure TDskImageTest.TestIdentifyRejectsImpossibleBlockShift;
var
  Img: TDSKImage;
  Sec: TDSKSector;
begin
  Img := MakeFormatted(0);
  try
    Sec := Img.Disk.Side[0].Track[0].Sector[0];
    Sec.Data[0] := 0;   // PCW single sided
    Sec.Data[1] := 0;   // single sided, single track
    Sec.Data[2] := 40;  // tracks per side
    Sec.Data[3] := 9;   // sectors per track
    Sec.Data[4] := 2;   // 512 byte sectors
    Sec.Data[5] := 1;   // reserved tracks
    Sec.Data[6] := 25;  // block shift: 2 shl 31 is 0
    Sec.Data[7] := 2;   // directory blocks
    Sec.Data[8] := 42;
    Sec.Data[9] := 82;

    Img.Disk.Specification.Identify;

    AssertEquals('an impossible shift is not believed', True,
      Img.Disk.Specification.BlockShift <= MaxBlockShift);
    AssertEquals('so there is always a block size to divide by', True,
      Img.Disk.Specification.GetBlockSize > 0);
    // Would have raised EDivByZero on a block size of 0
    AssertEquals('and a block count to report', True,
      Img.Disk.Specification.GetBlockCount > 0);
  finally
    Img.Free;
  end;
end;

procedure TDskImageTest.TestIdentifyAcceptsLargeXDpbSector;
var
  Img: TDSKImage;
  Sec: TDSKSector;
begin
  Img := MakeFormatted(0);
  try
    Sec := Img.Disk.Side[0].Track[0].Sector[0];
    Sec.Data[0] := 0;
    Sec.Data[1] := 0;
    Sec.Data[2] := 40;
    Sec.Data[3] := 9;
    Sec.Data[4] := 3; // 1024-byte XDPB sector
    Sec.Data[5] := 1;
    Sec.Data[6] := 3;
    Sec.Data[7] := 2;
    Img.Disk.Specification.Identify;
    AssertEquals('size from XDPB retained', 1024, Img.Disk.Specification.SectorSize);
  finally
    Img.Free;
  end;
end;

procedure TDskImageTest.TestIdentifyCPCSystemAndDataSpecs;
var
  Img: TDSKImage;
begin
  Img := MakeFormatted(2);
  try
    Img.Disk.Specification.Identify;
    AssertEquals('CPC system sector ID identifies the format',
      Ord(dsFormatCPC_System), Ord(Img.Disk.Specification.Format));
    AssertEquals('CPC system reserves two tracks', 2,
      Img.Disk.Specification.ReservedTracks);
  finally
    Img.Free;
  end;

  Img := MakeFormatted(3);
  try
    Img.Disk.Specification.Identify;
    AssertEquals('CPC data sector ID identifies the format',
      Ord(dsFormatCPC_Data), Ord(Img.Disk.Specification.Format));
    AssertEquals('CPC data reserves no tracks', 0,
      Img.Disk.Specification.ReservedTracks);
  finally
    Img.Free;
  end;
end;

procedure TDskImageTest.TestIdentifyMGTSpecFromGeometry;
var
  Img: TDSKImage;
begin
  Img := MakeFormatted(8);
  try
    Img.Disk.Specification.Identify;
    AssertEquals('MGT geometry identifies the specification', Ord(dsFormatMGT),
      Ord(Img.Disk.Specification.Format));
    AssertEquals('full 80-track MGT geometry retained', 80,
      Img.Disk.Specification.TracksPerSide);
    AssertEquals('MGT sides are sequential', Ord(dsSideDoubleSuccessive),
      Ord(Img.Disk.Specification.Side));
    AssertEquals('MGT has four directory blocks', 4,
      Img.Disk.Specification.DirectoryBlocks);
  finally
    Img.Free;
  end;
end;

procedure TDskImageTest.TestGetSectorByAllocationBlock;
var
  Img: TDSKImage;
  Spec: TDSKSpecification;
begin
  Img := MakeFormatted(0);
  try
    Spec := Img.Disk.Specification;
    AssertTrue('the first data block resolves',
      Img.Disk.GetSectorByBlock(0) = Img.Disk.Side[0].Track[1].Sector[0]);
    AssertTrue('the second 1KB block starts two sectors later',
      Img.Disk.GetSectorByBlock(1) = Img.Disk.Side[0].Track[1].Sector[2]);
    AssertTrue('a block beyond the disk has no sector',
      Img.Disk.GetSectorByBlock(Spec.GetBlockCount + 1) = nil);
  finally
    Img.Free;
  end;
end;

procedure TDskImageTest.TestDiskUniformityAndFdcErrors;
var
  Img: TDSKImage;
  Sec: TDSKSector;
begin
  Img := MakeFormatted(0);
  try
    AssertTrue('freshly formatted geometry is uniform', Img.Disk.IsUniform(False));
    AssertFalse('no initial FDC errors', Img.Disk.HasFDCErrors);
    Sec := Img.Disk.Side[0].Track[0].Sector[0];
    Sec.FDCStatus[1] := $80; // not an error according to the controller
    AssertFalse('the status-only bit is ignored', Img.Disk.HasFDCErrors);
    Sec.FDCStatus[1] := $20;
    AssertTrue('ST1 data error is reported', Img.Disk.HasFDCErrors);
    Sec.FDCStatus[1] := 0;
    Sec.FDCStatus[2] := $40;
    AssertTrue('ST2 deleted-data flag is reported', Img.Disk.HasFDCErrors);

    Img.Disk.Side[0].Track[10].Sectors := 0;
    AssertFalse('an empty track changes strict uniformity', Img.Disk.IsUniform(False));
    AssertTrue('empty tracks may be ignored for uniformity', Img.Disk.IsUniform(True));
  finally
    Img.Free;
  end;
end;

procedure TDskImageTest.TestBootableOnRecognizesChecksumsAndCPC;
var
  Img: TDSKImage;
  Sec: TDSKSector;
begin
  Img := MakeFormatted(0);
  try
    Sec := Img.Disk.Side[0].Track[0].Sector[0];
    FillChar(Sec.Data, Sec.DataSize, 0);
    Sec.Data[0] := 1;
    AssertEquals('checksum 1 indicates PCW 9512', 'Amstrad PCW 9512',
      Img.Disk.BootableOn);
    Sec.Data[0] := 3;
    AssertEquals('checksum 3 indicates Spectrum +3', 'Spectrum +3',
      Img.Disk.BootableOn);
    Sec.Data[0] := 254;
    Sec.Data[1] := 1;
    AssertEquals('checksum 255 indicates PCW 8256', 'Amstrad PCW 8256',
      Img.Disk.BootableOn);

  finally
    Img.Free;
  end;

  Img := MakeFormatted(2);
  try
    Sec := Img.Disk.Side[0].Track[0].Sector[0];
    FillChar(Sec.Data, Sec.DataSize, 0);
    Sec.Data[0] := 1;
    Sec.Data[1] := 255;
    AssertEquals('CPC system boot sector uses its sector ID', 'Amstrad CPC 664/6128',
      Img.Disk.BootableOn);
    Sec.FDCStatus[1] := $20;
    AssertEquals('controller error marks boot status as suspect',
      'Amstrad CPC 664/6128 (Corrupt?)', Img.Disk.BootableOn);
  finally
    Img.Free;
  end;
end;

procedure TDskImageTest.TestVariantAndOffsetFeatures;
var
  Img: TDSKImage;
  Sec: TDSKSector;
begin
  Img := MakeFormatted(0);
  try
    Sec := Img.Disk.Side[0].Track[0].Sector[0];
    AssertFalse('single-copy sector is not variant', Img.HasVariantSectors);
    AssertFalse('no index offsets initially', Img.HasOffsetInfo);
    AssertEquals('single copy', 1, Sec.GetCopyCount);

    Sec.DataSize := 1024;
    Sec.Data[0] := $11;
    Sec.Data[512] := $22;
    AssertEquals('two copies inferred from doubled data length', 2, Sec.GetCopyCount);
    AssertEquals('copy size', 512, Sec.GetCopySize);
    AssertEquals('second copy starts at its own data', $22, Sec.GetCopy(1)^);
    AssertTrue('variant copy marks the image as V5', Img.HasVariantSectors);
    AssertTrue('variant copy implies V5 extensions', Img.HasV5Extensions);

    Sec.IndexPointOffset := 17;
    AssertTrue('index point offsets are reported', Img.HasOffsetInfo);
  finally
    Img.Free;
  end;
end;

procedure TDskImageTest.TestSpecificationDefaultsAndWriteRoundTrip;
var
  Img: TDSKImage;
  Spec: TDSKSpecification;
  Sec: TDSKSector;
begin
  Img := MakeFormatted(0);
  try
    Spec := Img.Disk.Specification;
    AssertEquals('default block size', 1024, Spec.GetBlockSize);
    AssertEquals('default usable capacity', 179712, Spec.GetUsableCapacity);
    AssertEquals('default block count', 175, Spec.GetBlockCount);
    AssertEquals('default records per track', 36, Spec.GetRecordsPerTrack);

    Spec.Format := dsFormatPCW_SS;
    Spec.Side := dsSideSingle;
    Spec.Track := dsTrackSingle;
    Spec.TracksPerSide := 40;
    Spec.SectorsPerTrack := 9;
    Spec.SectorSize := 512;
    Spec.ReservedTracks := 1;
    Spec.BlockShift := 3;
    Spec.DirectoryBlocks := 2;
    Spec.GapReadWrite := 42;
    Spec.GapFormat := 82;
    Spec.Checksum := $5A;
    AssertTrue('specification writes into a full sector', Spec.Write);
    Sec := Img.Disk.Side[0].Track[0].Sector[0];
    AssertEquals('format byte written', 0, Sec.Data[0]);
    AssertEquals('track count written', 40, Sec.Data[2]);
    AssertEquals('checksum byte written', $5A, Sec.Data[15]);

    Spec.Identify;
    AssertEquals('format read back', Ord(dsFormatPCW_SS), Ord(Spec.Format));
    AssertEquals('checksum read back', $5A, Spec.Checksum);
    AssertEquals('sector size read back', 512, Spec.SectorSize);
  finally
    Img.Free;
  end;
end;

// Only the image is asked whether there is anything worth saving, so an edit
// that marks a sector but not the image was thrown away on close without a
// prompt. These pin both halves: loading marks nothing, editing marks the image.

procedure TDskImageTest.TestLoadedImageIsNotChanged;
var
  Img, Reloaded: TDSKImage;
  FileName: string;
begin
  FileName := TempName('.dsk');
  Img := MakeFormatted(0);
  try
    Img.SaveFile(FileName, diExtendedDSK, False, False);
  finally
    Img.Free;
  end;

  try
    Reloaded := TDSKImage.CreateFromFile(FileName);
    try
      AssertEquals('an image straight off disk has nothing to save',
        False, Reloaded.IsChanged);
    finally
      Reloaded.Free;
    end;
  finally
    DeleteFile(FileName);
  end;
end;

procedure TDskImageTest.TestSectorEditMarksImageChanged;
var
  Img: TDSKImage;
begin
  Img := MakeFormatted(0);
  try
    // Formatting marks the image, which is the state the New dialog leaves it
    // in; start from saved so the edit below is the only thing under test
    Img.IsChanged := False;
    Img.Disk.Side[0].Track[0].Sector[0].IsChanged := True;
    AssertEquals('a changed sector is a changed image', True, Img.IsChanged);
  finally
    Img.Free;
  end;
end;

procedure TDskImageTest.TestFormattingAnEmptySectorUsesFillByte;
var
  Img: TDSKImage;
  Sec: TDSKSector;
  Idx: integer;
begin
  Img := MakeFormatted(0);
  try
    Sec := Img.Disk.Side[0].Track[0].Sector[0];
    Sec.Data[200] := 42;
    Sec.Unformat;
    Img.IsChanged := False;
    Sec.ResizeData(512, $A5, $FF);
    AssertTrue('image changed', Img.IsChanged);
    AssertEquals('formatted length', 512, Sec.DataSize);
    for Idx := 0 to 511 do
      AssertEquals('filled from the first byte', $A5, Sec.Data[Idx]);

    Sec.Data[0] := 42;
    Sec.ResizeData(256, $A5, $FF);
    Sec.ResizeData(512, $A5, $FF);
    AssertEquals('old data kept', 42, Sec.Data[0]);
    AssertEquals('end of old data', $A5, Sec.Data[255]);
    AssertEquals('first new byte padded', $FF, Sec.Data[256]);
    AssertEquals('last new byte padded', $FF, Sec.Data[511]);
  finally
    Img.Free;
  end;
end;

procedure TDskImageTest.TestSectorFillMarksImageChanged;
var
  Img: TDSKImage;
  Sec: TDSKSector;
begin
  Img := MakeFormatted(0);
  try
    Img.IsChanged := False;
    Sec := Img.Disk.Side[0].Track[0].Sector[0];
    Sec.FillSector(Sec.ParentTrack.Filler + 1);
    AssertEquals('refilling a sector is a change to the image', True, Img.IsChanged);
  finally
    Img.Free;
  end;
end;

procedure TDskImageTest.TestTrackUnformatMarksImageChanged;
var
  Img: TDSKImage;
begin
  Img := MakeFormatted(0);
  try
    Img.IsChanged := False;
    Img.Disk.Side[0].Track[0].Unformat;
    AssertEquals('the track is gone', 0, Img.Disk.Side[0].Track[0].Sectors);
    // Nothing on a track carries a changed flag, so this is the only place the
    // fact that it was unformatted can be recorded
    AssertEquals('and the image knows it', True, Img.IsChanged);
  finally
    Img.Free;
  end;
end;

// A track's data rate and recording mode are single bytes on the disk cast
// straight to four- and three-value enums. An ordinal the enum has no value for
// then indexes past DSKDataRate/DSKRecordingMode, which are arrays of strings,
// so the "name" that comes back is whatever follows the table read as a string.

procedure TDskImageTest.TestToDataRateRejectsValuesOutsideTheEnum;
begin
  AssertEquals('0 is unknown', Ord(drUnknown), Ord(ToDataRate(0)));
  AssertEquals('1 is single/double', Ord(drSingleOrDoubleDensity), Ord(ToDataRate(1)));
  AssertEquals('3 is the last defined', Ord(drExtendedDensity), Ord(ToDataRate(3)));
  AssertEquals('4 is past the end', Ord(drUnknown), Ord(ToDataRate(4)));
  AssertEquals('a whole byte', Ord(drUnknown), Ord(ToDataRate(255)));
  // What a combo box answers with nothing picked
  AssertEquals('-1 from a combo box', Ord(drUnknown), Ord(ToDataRate(-1)));
end;

procedure TDskImageTest.TestToRecordingModeRejectsValuesOutsideTheEnum;
begin
  AssertEquals('0 is unknown', Ord(rmUnknown), Ord(ToRecordingMode(0)));
  AssertEquals('1 is FM', Ord(rmFM), Ord(ToRecordingMode(1)));
  AssertEquals('2 is the last defined', Ord(rmMFM), Ord(ToRecordingMode(2)));
  AssertEquals('3 is past the end', Ord(rmUnknown), Ord(ToRecordingMode(3)));
  AssertEquals('a whole byte', Ord(rmUnknown), Ord(ToRecordingMode(255)));
  AssertEquals('-1 from a combo box', Ord(rmUnknown), Ord(ToRecordingMode(-1)));
end;

procedure TDskImageTest.TestLoadClampsTrackDataRateAndRecordingMode;
var
  Header: TDSKInfoBlock;
  TrackInfo: TTRKInfoBlock;
  Stream: TFileStream;
  FileName: string;
  Img: TDSKImage;
  Track: TDSKTrack;
begin
  FileName := TempName('.dsk');

  FillChar(Header, SizeOf(Header), 0);
  Move(DiskInfoExtended[1], Header.DiskInfoBlock, Length(DiskInfoExtended));
  Header.Disk_NumTracks := 1;
  Header.Disk_NumSides := 1;
  Header.Disk_ExtTrackSize[0] := 2; // the Track-Info block, and no sectors

  FillChar(TrackInfo, SizeOf(TrackInfo), 0);
  Move(DiskInfoTrack[1], TrackInfo.TrackData, Length(DiskInfoTrack));
  TrackInfo.TIB_NumSectors := 0;
  TrackInfo.TIB_DataRate := 200;      // no such data rate
  TrackInfo.TIB_RecordingMode := 99;  // no such recording mode

  Stream := TFileStream.Create(FileName, fmCreate);
  try
    Stream.WriteBuffer(Header, SizeOf(Header));
    Stream.WriteBuffer(TrackInfo, SizeOf(TrackInfo));
  finally
    Stream.Free;
  end;

  try
    Img := TDSKImage.CreateFromFile(FileName);
    try
      Track := Img.Disk.Side[0].Track[0];
      AssertEquals('an undefined data rate reads as unknown',
        Ord(drUnknown), Ord(Track.DataRate));
      AssertEquals('and so does an undefined recording mode',
        Ord(rmUnknown), Ord(Track.RecordingMode));
      // Both are within their tables, so the names can be looked up at all
      AssertEquals('Unknown', DSKDataRate[Track.DataRate]);
      AssertEquals('Unknown', DSKRecordingMode[Track.RecordingMode]);
      AssertEquals('and the image says it saw them', True,
        HasMessageLike(Img.Messages, 'does not define'));
    finally
      Img.Free;
    end;
  finally
    DeleteFile(FileName);
  end;
end;

procedure TDskImageTest.TestFinalTrackPadding;
var
  Img, Reloaded: TDSKImage;
  FileName: string;
  Track: TDSKTrack;
  WithOffsets: boolean;
begin
  FileName := TempName('.dsk');
  Img := MakeFormatted(0);
  try
    Track := Img.Disk.Side[0].Track[39];
    for WithOffsets := False to True do
    begin
      // One padding byte alone looks like a truncated marker. A longer
      // run of padding hides a real marker if the reader starts too early.
      if WithOffsets then
      begin
        Track.Sector[8].DataSize := 384;
        Track.BitLength := 48000;
        Track.Sector[1].IndexPointOffset := 99;
      end
      else
        Track.Sector[8].DataSize := 511;
      AssertTrue(Img.SaveFile(FileName, diExtendedDSK, True, False));
      Reloaded := TDSKImage.CreateFromFile(FileName);
      try
        AssertFalse(Reloaded.Messages.Text, Reloaded.Corrupt);
        AssertEquals('offset block', WithOffsets, Reloaded.HasOffsetInfo);
        AssertEquals('bit length', Track.BitLength, Reloaded.Disk.Side[0].Track[39].BitLength);
        AssertEquals('sector offset', Track.Sector[1].IndexPointOffset,
          Reloaded.Disk.Side[0].Track[39].Sector[1].IndexPointOffset);
      finally
        Reloaded.Free;
      end;
    end;
  finally
    Img.Free;
    DeleteFile(FileName);
  end;
end;

procedure TDskImageTest.TestRoundTripExtendedOffsetInfo;
var
  Img, Reloaded: TDSKImage;
  FileName: string;
  Track: TDSKTrack;
begin
  FileName := TempName('.dsk');
  Img := MakeFormatted(0);
  try
    Track := Img.Disk.Side[0].Track[2];
    Track.BitLength := 6250;
    Track.Sector[3].IndexPointOffset := 137;
    Track.Sector[7].IndexPointOffset := 4095;
    AssertTrue('extended image with offsets saved',
      Img.SaveFile(FileName, diExtendedDSK, False, False));
  finally
    Img.Free;
  end;

  try
    Reloaded := TDSKImage.CreateFromFile(FileName);
    try
      AssertFalse('saved image is valid', Reloaded.Corrupt);
      AssertTrue('offset information detected', Reloaded.HasOffsetInfo);
      AssertEquals('track bit length restored', 6250,
        Reloaded.Disk.Side[0].Track[2].BitLength);
      AssertEquals('first sector offset restored', 137,
        Reloaded.Disk.Side[0].Track[2].Sector[3].IndexPointOffset);
      AssertEquals('last sector offset restored', 4095,
        Reloaded.Disk.Side[0].Track[2].Sector[7].IndexPointOffset);
    finally
      Reloaded.Free;
    end;
  finally
    DeleteFile(FileName);
  end;
end;

// Whatever the interleave and skew do to the order, a track has to end up
// holding each of its sector IDs exactly once. The table used to say a position
// was free by the ID stored there being 0, so writing the ID 0 left its
// position looking free and a later sector took it: an ID went missing, another
// appeared twice, and one that should not exist at all turned up.
//
// Asserted through GetSectorID, which is what TDSKTrack.Format calls, rather
// than reaching into the table it builds.

// Collect the IDs a format hands out for one track, in physical order
function CollectIDs(Spec: TDSKFormatSpecification; LogicalTrack: word;
  Side: byte): TStringList;
var
  Idx: integer;
begin
  Result := TStringList.Create;
  for Idx := 0 to Spec.SectorsPerTrack - 1 do
    Result.Add(IntToStr(Spec.GetSectorID(Side, LogicalTrack, Idx)));
end;

// The IDs a format hands out with FirstSector set to Start
function LayoutFrom(Start: byte; Interleave: shortint; SectorsPerTrack: byte;
  SkewTrack: shortint; LogicalTrack: word): TStringList;
var
  Spec: TDSKFormatSpecification;
begin
  Spec := TDSKFormatSpecification.Create(0);
  try
    Spec.SectorsPerTrack := SectorsPerTrack;
    Spec.FirstSector := Start;
    Spec.Interleave := Interleave;
    Spec.SkewTrack := SkewTrack;
    Spec.SkewSide := 0;
    Result := CollectIDs(Spec, LogicalTrack, 0);
  finally
    Spec.Free;
  end;
end;

// Which physical sector gets which ID is decided by the interleave alone, so
// starting the numbering somewhere else must shift every ID and move nothing.
// Starting at 1 is the case that always worked, so it is the shape to compare
// against.

procedure TDskImageTest.TestSectorLayoutUnchangedWhenNumberingFromZero;
var
  FromOne, FromZero: TStringList;
  Idx: integer;
begin
  // Ten sectors at 2:1, the layout the +3 formats use, but numbered from 0 as
  // the TS2068 format this app identifies elsewhere does
  FromOne := LayoutFrom(1, 2, 10, 0, 0);
  FromZero := LayoutFrom(0, 2, 10, 0, 0);
  try
    AssertEquals('one ID per sector', 10, FromZero.Count);
    for Idx := 0 to 9 do
      AssertEquals(Format('sector %d is one lower than numbering from 1', [Idx]),
        StrToInt(FromOne[Idx]) - 1, StrToInt(FromZero[Idx]));
  finally
    FromOne.Free;
    FromZero.Free;
  end;
end;

procedure TDskImageTest.TestSectorLayoutUnchangedWhenNumberingWraps;
var
  FromOne, FromHigh: TStringList;
  Idx, Expected: integer;
begin
  // High enough that the numbering runs past 255 and wraps onto 0
  FromOne := LayoutFrom(1, 2, 10, 0, 0);
  FromHigh := LayoutFrom(250, 2, 10, 0, 0);
  try
    AssertEquals('one ID per sector', 10, FromHigh.Count);
    for Idx := 0 to 9 do
    begin
      Expected := (StrToInt(FromOne[Idx]) - 1 + 250) mod 256;
      AssertEquals(Format('sector %d keeps its place across the wrap', [Idx]),
        Expected, StrToInt(FromHigh[Idx]));
    end;
  finally
    FromOne.Free;
    FromHigh.Free;
  end;
end;

// A negative track skew made the index negative, because Pascal's mod keeps the
// sign of what it divides, and the table was read from before its start
procedure TDskImageTest.TestSectorIDsSurviveANegativeTrackSkew;
var
  IDs: TStringList;
  Idx, ID, Seen: integer;
begin
  // Track 5 at a skew of -2 is what sent the index below the start of the table
  IDs := LayoutFrom(1, 1, 9, -2, 5);
  try
    AssertEquals('one ID per sector', 9, IDs.Count);
    for ID := 1 to 9 do
    begin
      Seen := 0;
      for Idx := 0 to IDs.Count - 1 do
        if IDs[Idx] = IntToStr(ID) then Inc(Seen);
      AssertEquals(Format('ID %d used exactly once', [ID]), 1, Seen);
    end;
  finally
    IDs.Free;
  end;
end;

// An interleave as wide as the track or wider steps clean off the end of the
// sector table instead of onto another sector. The step was normalised by one
// track at most, and Pascal's mod keeps the sign of what it divides, so the
// index went negative and the table was read and written before its start. The
// New disk dialog offers -127..127, so a plain nine-sector track can be asked
// for it.
procedure TDskImageTest.TestSectorIDsSurviveAnInterleaveWiderThanTheTrack;
const
  Interleaves: array[0..3] of shortint = (-20, -9, 9, 20);
var
  IDs: TStringList;
  Idx, ID, Seen: integer;
  Interleave: shortint;
begin
  for Interleave in Interleaves do
  begin
    IDs := LayoutFrom(1, Interleave, 9, 0, 0);
    try
      AssertEquals(Format('interleave %d: one ID per sector', [Interleave]),
        9, IDs.Count);
      for ID := 1 to 9 do
      begin
        Seen := 0;
        for Idx := 0 to IDs.Count - 1 do
          if IDs[Idx] = IntToStr(ID) then Inc(Seen);
        AssertEquals(Format('interleave %d: ID %d used exactly once',
          [Interleave, ID]), 1, Seen);
      end;
    finally
      IDs.Free;
    end;
  end;
end;

// Neither DSK format can say that one side holds more tracks than another, so
// the count was taken from side 0 and used to index every side. A side with
// fewer tracks was read past the end of, and whatever that found went into the
// file as a track.
procedure TDskImageTest.TestSaveRefusesSidesWithDifferentTrackCounts;
var
  Img: TDSKImage;
begin
  // Asked of CanSave rather than SaveFile: a refused save puts a dialog on the
  // screen, which there is no window station for here
  Img := MakeFormatted(1); // 80 tracks, two sides
  try
    AssertEquals('both sides start equal', Img.Disk.Side[0].Tracks,
      Img.Disk.Side[1].Tracks);
    AssertEquals('as saved as extended', True, Img.CanSave(diExtendedDSK));
    AssertEquals('and as standard', True, Img.CanSave(diStandardDSK));

    // Shorten side 1, which the format has no way of recording
    Img.Disk.Side[1].Tracks := 40;

    AssertEquals('extended save refuses', False, Img.CanSave(diExtendedDSK));
    AssertEquals('and says why', True,
      HasMessageLike(Img.Messages, 'one track count'));
    AssertEquals('standard save refuses too', False, Img.CanSave(diStandardDSK));
  finally
    Img.Free;
  end;
end;

// The spec block runs through byte 15, including its checksum.
procedure TDskImageTest.TestIdentifyOnASectorTooShortToHoldASpec;
var
  Img: TDSKImage;
  Sec: TDSKSector;
begin
  Img := MakeFormatted(0);
  try
    Sec := Img.Disk.Side[0].Track[0].Sector[0];
    Sec.DataSize := 11;

    // Eleven bytes hold the initial fields, but not the checksum.
    Img.Disk.Specification.Identify;
    AssertEquals('no complete spec can be read from eleven bytes',
      Ord(dsFormatInvalid), Ord(Img.Disk.Specification.Format));
    AssertFalse('cannot write a spec beyond the logical data', Img.Disk.Specification.Write);
    AssertEquals('checksum byte was not changed', $E5, Sec.Data[15]);
  finally
    Img.Free;
  end;
end;

// A standard image has no per-sector length field, so the loader sizes every
// sector from its FDC size code. A sector holding fewer bytes than its code
// promises therefore has to be padded out to that length in the file: writing
// only what it holds slid every later sector on the track forward, and the
// loader read one sector's data back as the tail of the one before it.
procedure TDskImageTest.TestStandardSaveWritesLengthedSectorsAtTheirSizeCode;
var
  Img: TDSKImage;
  FileName: string;
  Track: TDSKTrack;
begin
  FileName := TempName('.dsk');
  try
    Img := MakeFormatted(0);
    try
      Track := Img.Disk.Side[0].Track[0];
      // Code 2 promises 512 bytes but the sector holds 256, as the Sector
      // Properties window can leave it
      Track.Sector[0].FDCSize := 2;
      Track.Sector[0].DataSize := 256;
      FillChar(Track.Sector[0].Data[0], 256, $AA);
      FillChar(Track.Sector[1].Data[0], 512, $BB);
      AssertTrue('saved', Img.SaveFile(FileName, diStandardDSK, True, False));
    finally
      Img.Free;
    end;

    Img := TDSKImage.CreateFromFile(FileName);
    try
      Track := Img.Disk.Side[0].Track[0];
      AssertEquals('sector 0 reloads at its size code', 512,
        Track.Sector[0].DataSize);
      AssertEquals('and keeps its own data', $AA, Track.Sector[0].Data[0]);
      AssertEquals('padded to its size code with the track filler',
        Track.Filler, Track.Sector[0].Data[256]);
      AssertEquals('the next sector starts where its header says', $BB,
        Track.Sector[1].Data[0]);
      AssertEquals('later sectors are untouched', 512,
        Track.Sector[8].DataSize);
    finally
      Img.Free;
    end;
  finally
    if FileExists(FileName) then DeleteFile(FileName);
  end;
end;

// A track is formatted whenever it holds sectors, whatever those sectors'
// data fields hold. A sector with no data field is a state a real image can
// describe - Teledisk's "skipped" and "no data" flags load as exactly that -
// and both writers used the amount of data on the track to decide whether the
// track was there at all. A track of such sectors was dropped by an extended
// save and had its sector entries zeroed by a standard one, losing every ID,
// size code and FDC flag on it.
procedure TDskImageTest.TestSaveKeepsTrackWhoseSectorsHoldNoData;
var
  Img: TDSKImage;
  FileName: string;
  Track: TDSKTrack;
  Idx: integer;
  Fmt: TDSKImageFormat;
begin
  for Fmt := diStandardDSK to diExtendedDSK do
  begin
    FileName := TempName('.dsk');
    try
      Img := MakeFormatted(0);
      try
        Track := Img.Disk.Side[0].Track[3];
        // Every sector an ID with no data field, as a Teledisk image of an
        // unallocated track leaves them
        for Idx := 0 to Track.Sectors - 1 do
        begin
          Track.Sector[Idx].DataSize := 0;
          Track.Sector[Idx].FDCStatus[1] := $01;
        end;
        AssertTrue('saved', Img.SaveFile(FileName, Fmt, True, False));
      finally
        Img.Free;
      end;

      Img := TDSKImage.CreateFromFile(FileName);
      try
        Track := Img.Disk.Side[0].Track[3];
        AssertEquals(Format('%s: the track keeps its sector count', [DSKImageFormats[Fmt]]),
          9, Track.Sectors);
        AssertEquals('and their FDC status', $01, Track.Sector[0].FDCStatus[1]);
        AssertEquals('and the track after it is whole', 9,
          Img.Disk.Side[0].Track[4].Sectors);
      finally
        Img.Free;
      end;
    finally
      if FileExists(FileName) then DeleteFile(FileName);
    end;
  end;
end;

// The disk specification names a sector's size only by the FDC size code, and
// that stands for a power of two. The code was worked out with Log2, which
// rounds down for a size between two codes: the New dialog offers 6912, and it
// was written as the 4096-byte code, describing a disk smaller than the one
// that had just been formatted. A size of 0 divided by zero instead.
procedure TDskImageTest.TestSpecificationSizeCodeMatchesASectorSize;
var
  Img: TDSKImage;
  Spec: TDSKSpecification;
  Sec: TDSKSector;
  Sizes: array[0..2] of word;
  Idx: integer;
begin
  Sizes[0] := 512;
  Sizes[1] := 6912;   // between codes 5 (4096) and 6 (8192)
  Sizes[2] := 32768;  // the largest code there is
  Img := MakeFormatted(0);
  try
    Spec := Img.Disk.Specification;
    Sec := Img.Disk.Side[0].Track[0].Sector[0];
    for Idx := 0 to High(Sizes) do
    begin
      Spec.Format := dsFormatPCW_SS;
      Spec.TracksPerSide := 40;
      Spec.SectorsPerTrack := 9;
      Spec.SectorSize := Sizes[Idx];
      AssertTrue('specification written', Spec.Write);
      AssertEquals(Format('code for a %d byte sector names a size at least as big',
        [Sizes[Idx]]), True,
        GetFDCSizeBytes(Sec.Data[4]) >= Sizes[Idx]);
      // 6912 is the one that used to round down; it has to round up to 8192
      if Sizes[Idx] = 6912 then
        AssertEquals('and rounds up to the next code, not down', 6, Sec.Data[4]);
    end;

    // A spec that names no size cannot divide by zero on the way out
    Spec.SectorSize := 0;
    AssertTrue('a zero size is still written', Spec.Write);
    AssertEquals('as the code for no size', 0, Sec.Data[4]);
  finally
    Img.Free;
  end;
end;

// The fields Identify reads from a boot sector are each plausible on their own
// - 204 tracks a side is the maximum the app accepts, 255 sectors a track and
// a 32 KiB sector size are both values the format defines - but their product
// overflows an integer. A wrapped negative capacity then divided into a block
// count far past anything a directory entry could hold.
procedure TDskImageTest.TestSpecificationCapacitySurvivesAnImpossibleXDpb;
var
  Img: TDSKImage;
  Sec: TDSKSector;
  Spec: TDSKSpecification;
begin
  Img := MakeFormatted(0);
  try
    Sec := Img.Disk.Side[0].Track[0].Sector[0];
    FillChar(Sec.Data[0], 16, 0);
    Sec.Data[0] := 0;    // PCW single-sided format id
    Sec.Data[1] := 1;    // double sided
    Sec.Data[2] := 204;  // tracks per side
    Sec.Data[3] := 255;  // sectors per track
    Sec.Data[4] := 8;    // 32 KiB sectors
    Sec.Data[5] := 0;    // reserved tracks
    Sec.Data[6] := 8;    // block shift
    Sec.Data[7] := 2;    // directory blocks

    Spec := Img.Disk.Specification;
    Spec.Identify;
    AssertTrue('the spec is still recognised', Spec.Format <> dsFormatInvalid);
    AssertTrue('capacity is not negative', Spec.GetUsableCapacity >= 0);
    AssertTrue('and is clamped to what an integer holds',
      Spec.GetUsableCapacity = High(integer));
    AssertEquals('block count fits the word a directory entry has for it',
      High(word), Spec.GetBlockCount);
  finally
    Img.Free;
  end;
end;

// A save must not edit what it is saving. A standard image has no field for a
// track's data rate or recording mode, and the writer used to clear them on the
// track instead of simply not writing them - so "save a copy as Standard DSK"
// stripped the v5 information out of the image that stayed open. Saving a copy
// does not mark the image unchanged, so nothing then warned about the loss.
procedure TDskImageTest.TestSavingACopyAsStandardDSKLeavesTheImageAlone;
var
  Img: TDSKImage;
  FileName: string;
  Track: TDSKTrack;
begin
  FileName := TempName('.dsk');
  try
    Img := MakeFormatted(0);
    try
      Track := Img.Disk.Side[0].Track[0];
      Track.DataRate := drHighDensity;
      Track.RecordingMode := rmFM;

      AssertTrue('saved', Img.SaveFile(FileName, diStandardDSK, True, False));

      Track := Img.Disk.Side[0].Track[0];
      AssertEquals('the track keeps its data rate', Ord(drHighDensity),
        Ord(Track.DataRate));
      AssertEquals('and its recording mode', Ord(rmFM),
        Ord(Track.RecordingMode));
    finally
      Img.Free;
    end;
  finally
    if FileExists(FileName) then DeleteFile(FileName);
  end;
end;

initialization
  RegisterTest(TDskImageTest);
end.
