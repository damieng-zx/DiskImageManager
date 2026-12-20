unit TestCPMFileSystem;

{$mode objfpc}{$H+}

{
  Disk Image Manager - Unit tests for the CP/M (+3/PCW/CPC) file system.

  Builds a blank PCW/+3 disk in code, then plants directory entries and file
  headers straight into the sectors, so the file system can be pointed at
  sizes no real disk could hold.
}

interface

uses
  Classes, SysUtils, FGL, fpcunit, testregistry, DIMUtils, DskImage, FileSystem;

type
  TDirectory = specialize TFPGList<TCPMFile>;

  TCPMFileSystemTest = class(TTestCase)
  private
    function MakePCWDisk: TDSKImage;
    function DirSector(Img: TDSKImage): TDSKSector;
    function DataSector(Img: TDSKImage): TDSKSector;
    procedure WriteAscii(Sec: TDSKSector; Offset: integer; const Text: string);
    procedure PlantDirEntry(Img: TDSKImage; RecordCount, BytesInLast, FirstBlock: byte);
    procedure PlantPlus3DOSHeader(Sec: TDSKSector; FileSize: longword);
    procedure PlantAMSDOSHeader(Sec: TDSKSector; PayloadSize: longword);
    procedure FreeDirectory(Files: TDirectory);
  published
    procedure TestPlus3DOSHeaderCarriesOverToTape;
    procedure TestOnlySpectrumFilesGoToTape;
    procedure TestTruncatedBasicTapeLength;
    procedure TestPlus3DOSHeaderSizeClampedToCapacity;
    procedure TestZeroPrefixIsNotAnAMSDOSHeader;
    procedure TestPlus3DOSZeroChecksumIsValid;
    procedure TestPlus3DOSBadChecksumDoesNotClaimHeader;
    procedure TestPlus3DOSGetDataClampedToBlocks;
    procedure TestPlus3DOSExactSizeKept;
    procedure TestExtractionStopsAfterPartialSector;
    procedure TestAMSDOSHeaderSizeClampedToCapacity;
    procedure TestHeadersGiveAddresses;
    procedure TestExtentSizeFlooredAtZero;
    procedure TestEmptyFileWithoutBlocksIsListed;
    procedure TestRenameUpdatesCPMDirectoryEntry;
    procedure TestRenameRejectsInvalidCPMNameWithoutEditing;
    procedure TestRenameRefusesAUsedName;
    procedure TestRenameToTheSameNameChangesNothing;
    procedure TestDirectoryWalkContinuesIntoNextSector;
    procedure TestDirectorySkipsDeletedAndUnnamedEntries;
    procedure TestDirectoryUsesEntryAttributesAndUserNumbers;
    procedure TestExtentHighByteJoinsPrimaryFile;
    procedure TestHeaderLengthIsNotSummedAcrossExtents;
  end;

implementation

// Format 0 = Amstrad PCW/Spectrum +3: 40T SS, 9 x 512, one reserved track,
// two directory blocks and 1KB allocation blocks
function TCPMFileSystemTest.MakePCWDisk: TDSKImage;
var
  Spec: TDSKFormatSpecification;
begin
  Result := TDSKImage.Create;
  Spec := TDSKFormatSpecification.Create(0);
  try
    Result.Disk.Format(Spec);
  finally
    Spec.Free;
  end;
end;

// The directory starts on the first sector of the first track past the
// reserved one
function TCPMFileSystemTest.DirSector(Img: TDSKImage): TDSKSector;
begin
  Result := Img.Disk.Side[0].Track[1].Sector[0];
end;

// Block 2 is the first a file can use (the two directory blocks take 0 and
// 1); at 1KB a block it starts four sectors along the same track
function TCPMFileSystemTest.DataSector(Img: TDSKImage): TDSKSector;
begin
  Result := Img.Disk.Side[0].Track[1].Sector[4];
end;

procedure TCPMFileSystemTest.WriteAscii(Sec: TDSKSector; Offset: integer;
  const Text: string);
var
  Idx: integer;
begin
  for Idx := 1 to Length(Text) do
    Sec.Data[Offset + Idx - 1] := Ord(Text[Idx]);
end;

// One primary extent (EX=0) for TESTFILE.BAS under user 0
procedure TCPMFileSystemTest.PlantDirEntry(Img: TDSKImage;
  RecordCount, BytesInLast, FirstBlock: byte);
var
  Sec: TDSKSector;
begin
  Sec := DirSector(Img);
  FillChar(Sec.Data[0], 32, 0);
  WriteAscii(Sec, 1, 'TESTFILE');
  WriteAscii(Sec, 9, 'BAS');
  Sec.Data[12] := 0;
  Sec.Data[13] := BytesInLast;
  Sec.Data[15] := RecordCount;
  Sec.Data[16] := FirstBlock;
end;

procedure SetPlus3DOSChecksum(Sec: TDSKSector);
var
  Idx, Sum: integer;
begin
  Sum := 0;
  for Idx := 0 to 126 do
    Inc(Sum, Sec.Data[Idx]);
  Sec.Data[127] := Sum mod 256;
end;

// A PLUS3DOS header whose length field claims FileSize, checksum correct so
// only the size itself is under test
procedure TCPMFileSystemTest.PlantPlus3DOSHeader(Sec: TDSKSector;
  FileSize: longword);
begin
  FillChar(Sec.Data[0], 128, 0);
  WriteAscii(Sec, 0, 'PLUS3DOS');
  Sec.Data[8] := $1A;
  Sec.Data[11] := byte(FileSize and $FF);
  Sec.Data[12] := byte((FileSize shr 8) and $FF);
  Sec.Data[13] := byte((FileSize shr 16) and $FF);
  Sec.Data[14] := byte((FileSize shr 24) and $FF);
  Sec.Data[15] := 3; // CODE

  SetPlus3DOSChecksum(Sec);
end;

// An AMSDOS header whose payload length claims PayloadSize, checksum correct
procedure TCPMFileSystemTest.PlantAMSDOSHeader(Sec: TDSKSector;
  PayloadSize: longword);
var
  Idx: integer;
  Checksum: word;
begin
  FillChar(Sec.Data[0], 128, 0);
  Sec.Data[18] := 2; // binary
  Sec.Data[64] := byte(PayloadSize and $FF);
  Sec.Data[65] := byte((PayloadSize shr 8) and $FF);
  Sec.Data[66] := byte((PayloadSize shr 16) and $FF);

  Checksum := 0;
  for Idx := 0 to 66 do
    Checksum := Checksum + Sec.Data[Idx];
  Sec.Data[67] := Checksum and $FF;
  Sec.Data[68] := Checksum shr 8;
end;

procedure TCPMFileSystemTest.FreeDirectory(Files: TDirectory);
var
  DiskFile: TCPMFile;
begin
  for DiskFile in Files do
    DiskFile.Free;
  Files.Free;
end;

// A BASIC program of ten bytes, eight before its variables, run from line 20
procedure TCPMFileSystemTest.TestPlus3DOSHeaderCarriesOverToTape;
var
  Img: TDSKImage;
  Sec: TDSKSector;
  FSys: TCPMFileSystem;
  Files: TDirectory;
  Tape: TTapeFile;
  Name: string;
  Idx: integer;

  function TapeName: string;
  begin
    SetString(Result, PAnsiChar(@Tape.Name[0]), SizeOf(Tape.Name));
  end;

begin
  Img := MakePCWDisk;
  try
    PlantDirEntry(Img, 2, 0, 2);
    Sec := DataSector(Img);
    PlantPlus3DOSHeader(Sec, 138);
    Sec.Data[15] := 0;   // program
    Sec.Data[16] := 10;  // length
    Sec.Data[18] := 20;  // autorun line
    Sec.Data[20] := 8;   // where the variables start
    SetPlus3DOSChecksum(Sec);
    for Idx := 0 to 9 do
      Sec.Data[128 + Idx] := 100 + Idx;

    FSys := TCPMFileSystem.Create(Img.Disk);
    try
      Files := FSys.Directory;
      try
        AssertTrue('a tape can hold it', Files[0].GetTapeFile(Tape));
        AssertEquals('type', Ord(tfProgram), Ord(Tape.FileType));
        AssertEquals('autorun', 20, Tape.Param1);
        AssertEquals('program length', 8, Tape.Param2);
        AssertEquals('data length', 10, Length(Tape.Data));
        AssertEquals('first byte', 100, Tape.Data[0]);
        AssertEquals('last byte', 109, Tape.Data[9]);
        // TESTFILE.BAS is too long for a tape, so it does without its extension
        Name := TapeName;
        AssertEquals('long name', 'TESTFILE  ', Name);
        Files[0].FileName := 'GAME.BAS';
        AssertTrue(Files[0].GetTapeFile(Tape));
        Name := TapeName;
        AssertEquals('short name kept whole', 'GAME.BAS  ', Name);
      finally
        FreeDirectory(Files);
      end;
    finally
      FSys.Free;
    end;
  finally
    Img.Free;
  end;
end;

// Headerless files and Amstrad ones stay behind
procedure TCPMFileSystemTest.TestOnlySpectrumFilesGoToTape;
var
  DiskFile: TCPMFile;
  Tape: TTapeFile;
begin
  DiskFile := TCPMFile.Create(nil);
  try
    DiskFile.HeaderType := 'None';
    AssertFalse('no header', DiskFile.GetTapeFile(Tape));
    DiskFile.HeaderType := 'AMSDOS';
    AssertFalse('Amstrad', DiskFile.GetTapeFile(Tape));
  finally
    DiskFile.Free;
  end;
end;

procedure TCPMFileSystemTest.TestTruncatedBasicTapeLength;
var
  Img: TDSKImage;
  Sec: TDSKSector;
  FSys: TCPMFileSystem;
  Files: TDirectory;
  Tape: TTapeFile;
begin
  Img := MakePCWDisk;
  FSys := TCPMFileSystem.Create(Img.Disk);
  try
    // One allocated 1 KiB block, including the 128-byte header.
    PlantDirEntry(Img, 8, 0, 2);
    Sec := DataSector(Img);
    PlantPlus3DOSHeader(Sec, 2048);
    Sec.Data[15] := 0;
    Sec.Data[16] := $80;
    Sec.Data[17] := $07; // 1920 bytes including variables
    Sec.Data[18] := 20;
    Sec.Data[21] := $07; // 1792 bytes of program
    SetPlus3DOSChecksum(Sec);

    Files := FSys.Directory;
    try
      AssertTrue(Files[0].GetTapeFile(Tape));
      AssertEquals('autorun preserved', 20, Tape.Param1);
      AssertEquals('available payload', 896, Length(Tape.Data));
      AssertEquals('variables start within payload', Length(Tape.Data), Tape.Param2);
    finally
      FreeDirectory(Files);
    end;
  finally
    FSys.Free;
    Img.Free;
  end;
end;

// The length field is four untrusted bytes; stored in an integer a value
// above 2GB wraps negative and GetData would size an allocation with it
procedure TCPMFileSystemTest.TestPlus3DOSHeaderSizeClampedToCapacity;
var
  Img: TDSKImage;
  FSys: TCPMFileSystem;
  Files: TDirectory;
  DiskFile: TCPMFile;
begin
  Img := MakePCWDisk;
  try
    PlantDirEntry(Img, 2, 0, 2);
    PlantPlus3DOSHeader(DataSector(Img), $FFFFFF7F);

    FSys := TCPMFileSystem.Create(Img.Disk);
    try
      Files := FSys.Directory;
      try
        AssertEquals('one file found', 1, Files.Count);
        DiskFile := Files[0];
        AssertEquals('recognised as PLUS3DOS', 'PLUS3DOS', DiskFile.HeaderType);
        AssertTrue('size not negative', DiskFile.Size >= 0);
        AssertTrue('size kept to what the disk can hold',
          DiskFile.Size <= Img.Disk.FormattedCapacity);
      finally
        FreeDirectory(Files);
      end;
    finally
      FSys.Free;
    end;
  finally
    Img.Free;
  end;
end;

procedure TCPMFileSystemTest.TestZeroPrefixIsNotAnAMSDOSHeader;
var
  Img: TDSKImage;
  FSys: TCPMFileSystem;
  Files: TDirectory;
  Data: TDiskByteArray;
begin
  Img := MakePCWDisk;
  FSys := TCPMFileSystem.Create(Img.Disk);
  try
    PlantDirEntry(Img, 2, 0, 2);
    FillChar(DataSector(Img).Data[0], 128, 0);
    DataSector(Img).Data[128] := 42;
    Files := FSys.Directory;
    try
      AssertEquals(1, Files.Count);
      AssertFalse('zero prefix', Files[0].HasHeader);
      Data := Files[0].GetData(False);
      AssertEquals('both records kept', 256, Length(Data));
      AssertTrue('contents unchanged', CompareMem(@Data[0], @DataSector(Img).Data[0], 256));
    finally
      FreeDirectory(Files);
    end;
  finally
    FSys.Free;
    Img.Free;
  end;
end;

procedure TCPMFileSystemTest.TestPlus3DOSZeroChecksumIsValid;
var
  Img: TDSKImage;
  FSys: TCPMFileSystem;
  Files: TDirectory;
begin
  Img := MakePCWDisk;
  FSys := TCPMFileSystem.Create(Img.Disk);
  try
    PlantDirEntry(Img, 2, 0, 2);
    // The signature, $1A marker, length 134 and CODE type sum to $0300.
    PlantPlus3DOSHeader(DataSector(Img), 134);
    AssertEquals('only the low byte is stored', 0, DataSector(Img).Data[127]);
    Files := FSys.Directory;
    try
      AssertEquals(1, Files.Count);
      AssertEquals('valid header', 'PLUS3DOS', Files[0].HeaderType);
      AssertEquals('exact size', 134, Files[0].Size);
    finally
      FreeDirectory(Files);
    end;
  finally
    FSys.Free;
    Img.Free;
  end;
end;

procedure TCPMFileSystemTest.TestPlus3DOSBadChecksumDoesNotClaimHeader;
var
  Img: TDSKImage;
  FSys: TCPMFileSystem;
  Files: TDirectory;
begin
  Img := MakePCWDisk;
  try
    PlantDirEntry(Img, 2, 0, 2);
    PlantPlus3DOSHeader(DataSector(Img), 228);
    DataSector(Img).Data[127] := DataSector(Img).Data[127] xor 1;
    FSys := TCPMFileSystem.Create(Img.Disk);
    try
      Files := FSys.Directory;
      try
        AssertEquals('header rejected', 'None', Files[0].HeaderType);
        AssertEquals('directory length kept', 256, Files[0].Size);
        AssertEquals('header is not stripped', 256, Length(Files[0].GetData(False)));
      finally
        FreeDirectory(Files);
      end;
    finally
      FSys.Free;
    end;
  finally
    Img.Free;
  end;
end;

// Extraction sizes its buffer from the same length; it must come back no
// bigger than the blocks the directory entry actually holds
procedure TCPMFileSystemTest.TestPlus3DOSGetDataClampedToBlocks;
var
  Img: TDSKImage;
  FSys: TCPMFileSystem;
  Files: TDirectory;
  DiskFile: TCPMFile;
  Data: TDiskByteArray;
begin
  Img := MakePCWDisk;
  try
    PlantDirEntry(Img, 2, 0, 2);
    PlantPlus3DOSHeader(DataSector(Img), $7FFFFFFF); // just under 2GB

    FSys := TCPMFileSystem.Create(Img.Disk);
    try
      Files := FSys.Directory;
      try
        DiskFile := Files[0];
        Data := DiskFile.GetData(True);
        AssertEquals('buffer held to the file''s one 1KB block', 1024,
          Length(Data));
        Data := DiskFile.GetData(False);
        AssertEquals('payload stays the header short of that', 1024 - 128,
          Length(Data));
      finally
        FreeDirectory(Files);
      end;
    finally
      FSys.Free;
    end;
  finally
    Img.Free;
  end;
end;

// A length the disk can hold and the blocks can supply comes back unchanged,
// header and all
procedure TCPMFileSystemTest.TestPlus3DOSExactSizeKept;
var
  Img: TDSKImage;
  FSys: TCPMFileSystem;
  Files: TDirectory;
  DiskFile: TCPMFile;
  Data: TDiskByteArray;
begin
  Img := MakePCWDisk;
  try
    PlantDirEntry(Img, 2, 0, 2);
    PlantPlus3DOSHeader(DataSector(Img), 228); // 128 header + 100 payload
    DataSector(Img).Data[128] := $5A; // a marker where the payload starts

    FSys := TCPMFileSystem.Create(Img.Disk);
    try
      Files := FSys.Directory;
      try
        DiskFile := Files[0];
        AssertEquals('honest size kept', 228, DiskFile.Size);

        Data := DiskFile.GetData(True);
        AssertEquals('with header', 228, Length(Data));

        Data := DiskFile.GetData(False);
        AssertEquals('without header', 100, Length(Data));
        AssertEquals('payload marker came back', $5A, Data[0]);
      finally
        FreeDirectory(Files);
      end;
    finally
      FSys.Free;
    end;
  finally
    Img.Free;
  end;
end;

procedure TCPMFileSystemTest.TestExtractionStopsAfterPartialSector;
var
  Img: TDSKImage;
  FSys: TCPMFileSystem;
  Files: TDirectory;
  Data: TDiskByteArray;
begin
  Img := MakePCWDisk;
  try
    PlantDirEntry(Img, 5, 0, 2); // 640 bytes, but two 1 KiB blocks allocated
    DirSector(Img).Data[17] := 3;
    FillChar(Img.Disk.Side[0].Track[1].Sector[4].Data, 512, $41);
    FillChar(Img.Disk.Side[0].Track[1].Sector[5].Data, 512, $42);
    FillChar(Img.Disk.Side[0].Track[1].Sector[6].Data, 512, $43);
    FSys := TCPMFileSystem.Create(Img.Disk);
    try
      Files := FSys.Directory;
      try
        Data := Files[0].GetData(True);
        AssertEquals('only recorded data returned', 640, Length(Data));
        AssertEquals('last partial sector kept', $42, Data[639]);
      finally
        FreeDirectory(Files);
      end;
    finally
      FSys.Free;
    end;
  finally
    Img.Free;
  end;
end;

// AMSDOS lengths are 24-bit and cannot wrap an integer, but they can still
// promise more than the disk holds
procedure TCPMFileSystemTest.TestAMSDOSHeaderSizeClampedToCapacity;
var
  Img: TDSKImage;
  FSys: TCPMFileSystem;
  Files: TDirectory;
  DiskFile: TCPMFile;
begin
  Img := MakePCWDisk;
  try
    PlantDirEntry(Img, 2, 0, 2);
    PlantAMSDOSHeader(DataSector(Img), $00FFFFFF); // the 24-bit maximum

    FSys := TCPMFileSystem.Create(Img.Disk);
    try
      Files := FSys.Directory;
      try
        AssertEquals('one file found', 1, Files.Count);
        DiskFile := Files[0];
        AssertEquals('recognised as AMSDOS', 'AMSDOS', DiskFile.HeaderType);
        AssertTrue('size kept to what the disk can hold',
          DiskFile.Size <= Img.Disk.FormattedCapacity);
      finally
        FreeDirectory(Files);
      end;
    finally
      FSys.Free;
    end;
  finally
    Img.Free;
  end;
end;

// A +3DOS CODE header says where the file loads; an AMSDOS binary one says
// that and where it runs from
procedure TCPMFileSystemTest.TestHeadersGiveAddresses;

  procedure Expect(Plus3: boolean; WantedLoad, WantedExec: integer);
  var
    Img: TDSKImage;
    FSys: TCPMFileSystem;
    Files: TDirectory;
    Sec: TDSKSector;
    Idx, Sum, Load, Exec: integer;
  begin
    Img := MakePCWDisk;
    try
      PlantDirEntry(Img, 2, 0, 2);
      Sec := DataSector(Img);
      if Plus3 then
      begin
        PlantPlus3DOSHeader(Sec, 256);
        // Load address &8000
        Sec.Data[18] := $00;
        Sec.Data[19] := $80;
        SetPlus3DOSChecksum(Sec);
      end
      else
      begin
        PlantAMSDOSHeader(Sec, 128);
        // Load at &4000, run from &4005
        Sec.Data[21] := $00;
        Sec.Data[22] := $40;
        Sec.Data[26] := $05;
        Sec.Data[27] := $40;
        Sum := 0;
        for Idx := 0 to 66 do
          Inc(Sum, Sec.Data[Idx]);
        Sec.Data[67] := Sum and $FF;
        Sec.Data[68] := (Sum shr 8) and $FF;
      end;

      FSys := TCPMFileSystem.Create(Img.Disk);
      try
        Files := FSys.Directory;
        try
          AssertEquals('one file found', 1, Files.Count);
          Files[0].GetAddresses(Load, Exec);
          AssertEquals('load', WantedLoad, Load);
          AssertEquals('execute', WantedExec, Exec);
        finally
          FreeDirectory(Files);
        end;
      finally
        FSys.Free;
      end;
    finally
      Img.Free;
    end;
  end;

begin
  Expect(True, $8000, -1);
  Expect(False, $4000, $4005);
end;

// RC=0 with BYTES_IN_LAST_RECORD=100 used to compute 0*128 - 128 + 100 = -28
procedure TCPMFileSystemTest.TestExtentSizeFlooredAtZero;
var
  Img: TDSKImage;
  FSys: TCPMFileSystem;
  Files: TDirectory;
  DiskFile: TCPMFile;
  Data: TDiskByteArray;
begin
  Img := MakePCWDisk;
  try
    PlantDirEntry(Img, 0, 100, 2);
    // No header planted: the block keeps its E5 filler, so this reads as a
    // headerless file

    FSys := TCPMFileSystem.Create(Img.Disk);
    try
      Files := FSys.Directory;
      try
        AssertEquals('one file found', 1, Files.Count);
        DiskFile := Files[0];
        AssertEquals('size floored at nothing', 0, DiskFile.Size);
        Data := DiskFile.GetData(True);
        AssertEquals('nothing to extract', 0, Length(Data));
      finally
        FreeDirectory(Files);
      end;
    finally
      FSys.Free;
    end;
  finally
    Img.Free;
  end;
end;

procedure TCPMFileSystemTest.TestEmptyFileWithoutBlocksIsListed;
var
  Img: TDSKImage;
  FSys: TCPMFileSystem;
  Files: TDirectory;
begin
  Img := MakePCWDisk;
  try
    PlantDirEntry(Img, 0, 0, 0);
    FSys := TCPMFileSystem.Create(Img.Disk);
    try
      Files := FSys.Directory;
      try
        AssertEquals('empty file is present', 1, Files.Count);
        AssertEquals('empty file has no blocks', 0, Files[0].Blocks.Count);
        AssertEquals('empty file has no data', 0, Length(Files[0].GetData(True)));
      finally
        FreeDirectory(Files);
      end;
    finally
      FSys.Free;
    end;
  finally
    Img.Free;
  end;
end;

procedure TCPMFileSystemTest.TestRenameUpdatesCPMDirectoryEntry;
var
  Img: TDSKImage;
  FSys: TCPMFileSystem;
  Files: TDirectory;
begin
  Img := MakePCWDisk;
  try
    PlantDirEntry(Img, 1, 0, 2);
    DirSector(Img).Data[9] := Ord('B') or $80; // read-only attribute
    FillChar(DirSector(Img).Data[32], 32, 0);
    WriteAscii(DirSector(Img), 33, 'TESTFILE');
    WriteAscii(DirSector(Img), 41, 'BAS');
    DirSector(Img).Data[44] := 1; // continuation extent of the same file
    DirSector(Img).Data[47] := 1;
    DirSector(Img).Data[48] := 3;
    FSys := TCPMFileSystem.Create(Img.Disk);
    try
      Files := FSys.Directory;
      try
        AssertEquals('one file before rename', 1, Files.Count);
        AssertTrue('rename succeeds', FSys.RenameFile(Files[0], 'newname.txt'));
        AssertEquals('model has new name', 'NEWNAME.TXT', Files[0].FileName);
        AssertEquals('directory basename written', 'NEWNAME',
          TrimRight(StrBlockClean(DirSector(Img).Data, 1, 8)));
        AssertEquals('directory extension written', 'TXT',
          TrimRight(StrBlockClean(DirSector(Img).Data, 9, 3)));
        AssertEquals('continuation extent renamed too', 'NEWNAME',
          TrimRight(StrBlockClean(DirSector(Img).Data, 33, 8)));
        AssertEquals('continuation extension renamed too', 'TXT',
          TrimRight(StrBlockClean(DirSector(Img).Data, 41, 3)));
        AssertEquals('read-only attribute preserved', 128, DirSector(Img).Data[9] and $80);
        AssertTrue('disk marked changed', Img.IsChanged);
      finally
        FreeDirectory(Files);
      end;
    finally
      FSys.Free;
    end;
  finally
    Img.Free;
  end;
end;

procedure TCPMFileSystemTest.TestRenameRejectsInvalidCPMNameWithoutEditing;
var
  Img: TDSKImage;
  FSys: TCPMFileSystem;
  Files: TDirectory;
  Rejected: boolean;
begin
  Img := MakePCWDisk;
  try
    PlantDirEntry(Img, 1, 0, 2);
    Img.IsChanged := False;
    FSys := TCPMFileSystem.Create(Img.Disk);
    try
      Files := FSys.Directory;
      try
        Rejected := False;
        try
          FSys.RenameFile(Files[0], 'BAD/NAME.TXT');
        except
          on E: EConvertError do Rejected := True;
        end;
        AssertTrue('path separators are rejected', Rejected);
        AssertEquals('directory name is unchanged', 'TESTFILE.BAS', Files[0].FileName);
        AssertEquals('directory bytes are unchanged', 'TESTFILE',
          TrimRight(StrBlockClean(DirSector(Img).Data, 1, 8)));
        AssertFalse('rejected rename does not dirty the image', Img.IsChanged);
      finally
        FreeDirectory(Files);
      end;
    finally
      FSys.Free;
    end;
  finally
    Img.Free;
  end;
end;

procedure TCPMFileSystemTest.TestRenameRefusesAUsedName;
var
  Img: TDSKImage;
  FSys: TCPMFileSystem;
  Files: TDirectory;
  Before: array[0..95] of byte;

  // An entry of one record, in the slot given
  procedure Plant(Slot, User, Block: integer; const Name: string);
  var
    Offset: integer;
  begin
    Offset := Slot * 32;
    FillChar(DirSector(Img).Data[Offset], 32, 0);
    DirSector(Img).Data[Offset] := User;
    WriteAscii(DirSector(Img), Offset + 1, Name);
    WriteAscii(DirSector(Img), Offset + 9, 'BAS');
    DirSector(Img).Data[Offset + 15] := 1;
    DirSector(Img).Data[Offset + 16] := Block;
  end;

  procedure Refused(const NewName: string);
  begin
    try
      FSys.RenameFile(Files[0], NewName);
      Fail('accepted ' + NewName);
    except
      on EConvertError do ;
    end;
    AssertEquals('name kept', 'FIRST.BAS', Files[0].FileName);
    AssertTrue('directory untouched',
      CompareMem(@Before, @DirSector(Img).Data[0], SizeOf(Before)));
    AssertFalse('image untouched', Img.IsChanged);
  end;

begin
  Img := MakePCWDisk;
  try
    Plant(0, 0, 2, 'FIRST   ');
    Plant(1, 0, 3, 'SECOND  ');
    Plant(2, 1, 4, 'THIRD   ');
    Move(DirSector(Img).Data[0], Before, SizeOf(Before));
    Img.IsChanged := False;
    FSys := TCPMFileSystem.Create(Img.Disk);
    try
      Files := FSys.Directory;
      try
        AssertEquals('three files', 3, Files.Count);
        AssertEquals('FIRST.BAS', Files[0].FileName);
        Refused('SECOND.BAS');
        Refused('second.bas');
        // Another user's name is free to use
        AssertTrue(FSys.RenameFile(Files[0], 'THIRD.BAS'));
        AssertEquals('THIRD.BAS', Files[0].FileName);
      finally
        FreeDirectory(Files);
      end;
    finally
      FSys.Free;
    end;
  finally
    Img.Free;
  end;
end;

procedure TCPMFileSystemTest.TestRenameToTheSameNameChangesNothing;
var
  Img: TDSKImage;
  FSys: TCPMFileSystem;
  Files: TDirectory;
begin
  Img := MakePCWDisk;
  try
    PlantDirEntry(Img, 1, 0, 2);
    Img.IsChanged := False;
    FSys := TCPMFileSystem.Create(Img.Disk);
    try
      Files := FSys.Directory;
      try
        AssertFalse('as it is', FSys.RenameFile(Files[0], 'TESTFILE.BAS'));
        AssertFalse('in another case', FSys.RenameFile(Files[0], 'testfile.bas'));
        AssertFalse('image untouched', Img.IsChanged);
      finally
        FreeDirectory(Files);
      end;
    finally
      FSys.Free;
    end;
  finally
    Img.Free;
  end;
end;

procedure TCPMFileSystemTest.TestDirectoryWalkContinuesIntoNextSector;
var
  Img: TDSKImage;
  FSys: TCPMFileSystem;
  Files: TDirectory;
  Sec: TDSKSector;
begin
  Img := MakePCWDisk;
  try
    Sec := DirSector(Img).ParentTrack.Sector[1];
    FillChar(Sec.Data[0], 32, 0);
    WriteAscii(Sec, 1, 'SECOND');
    WriteAscii(Sec, 9, 'DAT');
    Sec.Data[15] := 1;
    Sec.Data[16] := 2;

    FSys := TCPMFileSystem.Create(Img.Disk);
    try
      Files := FSys.Directory;
      try
        AssertEquals('entry in the next directory sector is found', 1, Files.Count);
        AssertEquals('name decoded across sector boundary', 'SECOND.DAT', Files[0].FileName);
      finally
        FreeDirectory(Files);
      end;
    finally
      FSys.Free;
    end;
  finally
    Img.Free;
  end;
end;

procedure TCPMFileSystemTest.TestDirectorySkipsDeletedAndUnnamedEntries;
var
  Img: TDSKImage;
  FSys: TCPMFileSystem;
  Files: TDirectory;
  Sec: TDSKSector;
begin
  Img := MakePCWDisk;
  try
    Sec := DirSector(Img);
    FillChar(Sec.Data[0], 96, 0);
    Sec.Data[0] := $E5; // erased slot, old name and allocation are retained
    WriteAscii(Sec, 1, 'OLDNAME');
    Sec.Data[15] := 1;
    Sec.Data[16] := 2;
    Sec.Data[32] := 0; // active user number but blank name is not a file
    Sec.Data[32 + 15] := 1;
    Sec.Data[32 + 16] := 2;
    Sec.Data[64] := 0;
    WriteAscii(Sec, 65, 'LIVE');
    Sec.Data[64 + 15] := 1;
    Sec.Data[64 + 16] := 2;

    FSys := TCPMFileSystem.Create(Img.Disk);
    try
      Files := FSys.Directory;
      try
        AssertEquals('only the named live file is listed', 1, Files.Count);
        AssertEquals('live name', 'LIVE', Files[0].FileName);
      finally
        FreeDirectory(Files);
      end;
    finally
      FSys.Free;
    end;
  finally
    Img.Free;
  end;
end;

procedure TCPMFileSystemTest.TestDirectoryUsesEntryAttributesAndUserNumbers;
var
  Img: TDSKImage;
  FSys: TCPMFileSystem;
  Files: TDirectory;
  Sec: TDSKSector;
begin
  Img := MakePCWDisk;
  try
    Sec := DirSector(Img);
    FillChar(Sec.Data[0], 64, 0);
    Sec.Data[0] := 1;
    WriteAscii(Sec, 1, 'USERONE');
    WriteAscii(Sec, 9, 'TXT');
    Sec.Data[9] := Sec.Data[9] or $80; // read-only is encoded in extension bit 7
    Sec.Data[10] := Sec.Data[10] or $80; // system file
    Sec.Data[12] := 0;
    Sec.Data[15] := 1;
    Sec.Data[16] := 2;

    Sec.Data[32] := 2;
    WriteAscii(Sec, 33, 'USERTWO');
    WriteAscii(Sec, 41, 'TXT');
    Sec.Data[32 + 12] := 0;
    Sec.Data[32 + 15] := 1;
    Sec.Data[32 + 16] := 3;

    FSys := TCPMFileSystem.Create(Img.Disk);
    try
      Files := FSys.Directory;
      try
        AssertEquals('same names belonging to different users remain distinct',
          2, Files.Count);
        AssertEquals('first user', 1, Files[0].User);
        AssertTrue('read-only attribute decoded', Files[0].ReadOnly);
        AssertTrue('system attribute decoded', Files[0].System);
        AssertEquals('second user', 2, Files[1].User);
        AssertFalse('attributes do not leak between entries', Files[1].ReadOnly);
        AssertFalse('system flag does not leak', Files[1].System);
      finally
        FreeDirectory(Files);
      end;
    finally
      FSys.Free;
    end;
  finally
    Img.Free;
  end;
end;

procedure TCPMFileSystemTest.TestExtentHighByteJoinsPrimaryFile;
var
  Img: TDSKImage;
  FSys: TCPMFileSystem;
  Files: TDirectory;
  Sec: TDSKSector;
begin
  Img := MakePCWDisk;
  try
    PlantDirEntry(Img, 8, 0, 2);
    Sec := DirSector(Img);
    Move(Sec.Data[0], Sec.Data[32], 32);
    Sec.Data[32 + 14] := 1; // S2=1, EX=0 means extent 32
    Sec.Data[32 + 16] := 3;
    FSys := TCPMFileSystem.Create(Img.Disk);
    try
      Files := FSys.Directory;
      try
        AssertEquals('continuation did not become a second file', 1, Files.Count);
        AssertEquals('continuation blocks were merged', 2, Files[0].Blocks.Count);
      finally
        FreeDirectory(Files);
      end;
    finally
      FSys.Free;
    end;
  finally
    Img.Free;
  end;
end;

procedure TCPMFileSystemTest.TestHeaderLengthIsNotSummedAcrossExtents;
var
  Img: TDSKImage;
  FSys: TCPMFileSystem;
  Files: TDirectory;
  Sec: TDSKSector;
begin
  Img := MakePCWDisk;
  try
    PlantDirEntry(Img, 8, 0, 2);
    Sec := DirSector(Img);
    Move(Sec.Data[0], Sec.Data[32], 32);
    Sec.Data[32 + 12] := 1;
    Sec.Data[32 + 16] := 3;
    PlantPlus3DOSHeader(DataSector(Img), 1500);
    FSys := TCPMFileSystem.Create(Img.Disk);
    try
      Files := FSys.Directory;
      try
        AssertEquals('one file with two extents', 1, Files.Count);
        AssertEquals('header length stays authoritative', 1500, Files[0].Size);
        AssertEquals('both blocks still available', 2, Files[0].Blocks.Count);
      finally
        FreeDirectory(Files);
      end;
    finally
      FSys.Free;
    end;
  finally
    Img.Free;
  end;
end;

initialization
  RegisterTest(TCPMFileSystemTest);
end.
