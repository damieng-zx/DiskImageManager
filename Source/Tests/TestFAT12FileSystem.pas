unit TestFAT12FileSystem;

{$MODE Delphi}

interface

uses Classes, SysUtils, fpcunit, testregistry, DskImage, DIMUtils, FAT12FileSystem;

type
  TFAT12Test = class(TTestCase)
  private
    Bytes: TDiskByteArray;
    Image: TDSKImage;
    FS: TFAT12FileSystem;
    procedure Mount(const Name: string);
    procedure CheckPayload;
    procedure RoundTrip(Kind: TDSKImageFormat);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure PlatformHints;
    procedure MSXRaw;
    procedure StandardDSK;
    procedure ExtendedDSK;
    procedure TeleDisk;
    procedure RawRoundTrip;
    procedure GeometryOnly;
    procedure RejectTruncatedBPB;
    procedure RejectSmallFAT;
    procedure CheckSectorIDs;
    procedure RejectMissingSector;
    procedure DamagedChains;
    procedure MismatchedCopies;
    procedure RenameAndDelete;
    procedure DuplicateName;
    procedure LongNameAlias;
    procedure DirectoryNameCollision;
    procedure AmbiguousRawImages;
    procedure ExtraTracks;
    procedure PCFloppy;
  end;

implementation

const
  Root = 7 * 512;
  DataStart = 14 * 512;

procedure TFAT12Test.SetUp;
  procedure Entry(Offset: integer; const Name: AnsiString; Attributes, Cluster, Size: integer);
  begin
    Move(Name[1], Bytes[Offset], 11);
    Bytes[Offset + 11] := Attributes;
    Bytes[Offset + 26] := Cluster;
    Bytes[Offset + 28] := Size and 255;
    Bytes[Offset + 29] := Size shr 8;
  end;
begin
  // 720 KiB, two 3-sector FATs, 112 entries and no PC boot signature.
  Bytes := nil;
  SetLength(Bytes, 737280);
  Bytes[0] := $EB;
  Bytes[12] := 2;
  Bytes[13] := 2;
  Bytes[14] := 1;
  Bytes[16] := 2;
  Bytes[17] := 112;
  Bytes[19] := $A0;
  Bytes[20] := 5;
  Bytes[21] := $F9;
  Bytes[22] := 3;
  Bytes[24] := 9;
  Bytes[26] := 2;
  Bytes[512] := $F9;
  Bytes[513] := $FF;
  Bytes[514] := $FF;
  // 2 -> 341 -> 5 -> end. Entry 341 spans two sectors.
  Bytes[515] := $55;
  Bytes[516] := $F1;
  FillChar(Bytes[517], 4, $FF);
  Bytes[1023] := $50;
  Move(Bytes[512], Bytes[2048], 1536);
  Entry(Root, 'TEST VOLUME', 8, 0, 0);
  Entry(Root + 32, 'BEX     COM', $20, 2, 2051);
  Bytes[Root + 64] := $E5;
  Entry(Root + 96, 'SUB        ', $10, 4, 0);
  Entry(Root + 128, 'EMPTY      ', 0, 0, 0);
  Entry(DataStart + 2048, '.          ', $10, 4, 0);
  Entry(DataStart + 2080, '..         ', $10, 0, 0);
  Entry(DataStart + 2112, 'INNER   TXT', 0, 3, 1);
  Bytes[DataStart] := $11;
  Bytes[DataStart + 1024] := $22;
  Bytes[DataStart + 339 * 1024] := $33;
  Bytes[DataStart + 3074] := $44;
end;

procedure TFAT12Test.TearDown;
begin
  FreeAndNil(FS);
  FreeAndNil(Image);
end;

procedure TFAT12Test.Mount(const Name: string);
var
  Stream: TBytesStream;
begin
  Stream := TBytesStream.Create(Bytes);
  try
    Image := TDSKImage.CreateFromArchive(Stream, 'test.zip', Name);
  finally
    Stream.Free;
  end;
end;

procedure TFAT12Test.CheckPayload;
var
  Data: TDiskByteArray;
begin
  AssertEquals('FAT12', Image.Disk.DetectFormat);
  AssertEquals('', Image.Disk.BootableOn);
  Image.Disk.Specification.Identify;
  AssertTrue(Image.Disk.Specification.Format = dsFormatInvalid);
  AssertFalse(Image.Disk.Specification.Write);
  FS := TFAT12FileSystem.Create(Image.Disk);
  AssertTrue(FS.CanEdit);
  AssertEquals(3, FS.Files.Count);
  AssertEquals('BEX.COM', FS.Files[0].FileName);
  Data := FS.Files[0].GetData(False);
  AssertEquals(2051, Length(Data));
  AssertEquals($11, Data[0]);
  AssertEquals($33, Data[1024]);
  AssertEquals($44, Data[2050]);
  AssertEquals('SUB/INNER.TXT', FS.Files[1].FileName);
  AssertEquals($22, FS.Files[1].GetData(True)[0]);
  AssertEquals(0, Length(FS.Files[2].GetData(False)));
end;

procedure TFAT12Test.PlatformHints;
var
  Layout: TFAT12Layout;
  Boot, Dir: TDSKSector;
  I, Sum: integer;
  procedure RootFile(Index: integer; const Name: AnsiString);
  begin
    Move(Name[1], Dir.Data[Index * 32], 11);
  end;
begin
  Mount('test.st');
  AssertTrue(Layout.Identify(Image.Disk));
  Boot := Image.Disk.Side[0].Track[0].Sector[0];
  Dir := Image.Disk.Side[0].Track[0].Sector[7];
  Boot.Data[510] := $55;
  Boot.Data[511] := $AA;
  AssertTrue(Layout.Platform(Image.Disk) = fpUnknown);
  RootFile(1, 'MSXDOS  SYS');
  AssertTrue(Layout.Platform(Image.Disk) = fpMSXDOS);
  RootFile(1, 'IO      SYS');
  RootFile(4, 'MSDOS   SYS');
  AssertTrue(Layout.Platform(Image.Disk) = fpMSDOS);
  RootFile(2, 'MSXDOS2 SYS');
  AssertTrue(Layout.Platform(Image.Disk) = fpUnknown);
  RootFile(1, 'DESKTOP INF');
  Dir.Data[64] := $E5;
  AssertTrue(Layout.Platform(Image.Disk) = fpAtariST);
  Dir.Data[32] := 0;
  Boot.Data[0] := $60;
  Sum := 0;
  for I := 0 to 254 do Inc(Sum, ReadWordBE(Boot.Data, I * 2));
  Sum := ($1234 - Sum) and $FFFF;
  Boot.Data[510] := Sum shr 8;
  Boot.Data[511] := Sum and $FF;
  AssertTrue(Layout.Platform(Image.Disk) = fpAtariST);
end;

procedure TFAT12Test.MSXRaw;
begin
  Mount('test.dsk');
  AssertTrue(Image.FileFormat = diRawLinear);
  AssertEquals(80, Image.Disk.Side[1].Tracks);
  AssertEquals(1, Image.Disk.Side[1].Track[0].Logical);
  CheckPayload;
end;

procedure TFAT12Test.RoundTrip(Kind: TDSKImageFormat);
var
  Name: string;
  Saved: TMemoryStream;
begin
  Mount('test.img');
  Name := GetTempFileName(GetTempDir, 'fat');
  try
    AssertTrue(Image.CanSave(Kind));
    AssertTrue(Image.SaveFile(Name, Kind, True, False));
    FreeAndNil(Image);
    Saved := TMemoryStream.Create;
    try
      Saved.LoadFromFile(Name);
      if Kind = diRawLinear then
      begin
        AssertEquals(Length(Bytes), Saved.Size);
        AssertTrue(CompareMem(@Bytes[0], Saved.Memory, Length(Bytes)));
      end;
      Image := TDSKImage.CreateFromArchive(Saved, 'test.zip', 'test.dsk');
    finally
      Saved.Free;
    end;
    AssertTrue(Image.FileFormat = Kind);
    CheckPayload;
  finally
    DeleteFile(Name);
  end;
end;

procedure TFAT12Test.StandardDSK;
begin
  RoundTrip(diStandardDSK);
end;

procedure TFAT12Test.ExtendedDSK;
begin
  RoundTrip(diExtendedDSK);
end;

procedure TFAT12Test.TeleDisk;
begin
  RoundTrip(diTeleDisk);
end;

procedure TFAT12Test.RawRoundTrip;
begin
  RoundTrip(diRawLinear);
end;

procedure TFAT12Test.GeometryOnly;
begin
  Bytes[512] := 0;
  Mount('test.st');
  AssertTrue(Image.FileFormat = diRawLinear);
  AssertFalse(IsFAT12Disk(Image.Disk));
  FreeAndNil(Image);
  FillChar(Bytes[0], 512, 0);
  Mount('blank.ima');
  AssertTrue(Image.FileFormat = diRawLinear);
  AssertFalse(IsFAT12Disk(Image.Disk));
end;

procedure TFAT12Test.RejectTruncatedBPB;
begin
  SetLength(Bytes, 368640);
  Mount('short.dsk');
  AssertTrue(Image.Corrupt);
end;

procedure TFAT12Test.RejectSmallFAT;
begin
  Bytes[22] := 1;
  Mount('small.img');
  AssertFalse(IsFAT12Disk(Image.Disk));
end;

procedure TFAT12Test.CheckSectorIDs;
var
  Temp: TDSKSector;
begin
  Mount('test.raw');
  with Image.Disk.Side[0].Track[0] do
  begin
    Temp := Sector[0];
    Sector[0] := Sector[7];
    Sector[7] := Temp;
  end;
  CheckPayload;
end;

procedure TFAT12Test.RejectMissingSector;
begin
  Mount('test.raw');
  Image.Disk.Side[1].Track[45].Sector[0].ID := 2;
  AssertFalse(IsFAT12Disk(Image.Disk));
  AssertFalse(Image.CanSave(diRawLinear));
end;

procedure TFAT12Test.DamagedChains;
begin
  Bytes[515] := 2;
  Bytes[516] := $F0;
  Move(Bytes[512], Bytes[2048], 1536);
  FillChar(Bytes[Root + 32 + 28], 4, $FF);
  Mount('loop.dsk');
  FS := TFAT12FileSystem.Create(Image.Disk);
  AssertFalse(FS.CanEdit);
  AssertTrue(FS.Files[0].Damaged);
  AssertEquals(1024, Length(FS.Files[0].GetData(False)));
end;

procedure TFAT12Test.MismatchedCopies;
begin
  Bytes[2051] := 0;
  Mount('different.dsk');
  FS := TFAT12FileSystem.Create(Image.Disk);
  AssertFalse(FS.CanEdit);
  try
    FS.DeleteFile(FS.Files[0]);
    Fail('delete should have failed');
  except
    on E: EConvertError do AssertFalse(Image.IsChanged);
  end;
end;

procedure TFAT12Test.RenameAndDelete;
var
  I: integer;
begin
  Mount('test.dsk');
  FS := TFAT12FileSystem.Create(Image.Disk);
  AssertTrue(FS.RenameFile(FS.Files[0], 'game.com'));
  FS.Refresh;
  AssertEquals('GAME.COM', FS.Files[0].FileName);
  AssertTrue(Image.IsChanged);
  FS.DeleteFile(FS.Files[0]);
  FS.Refresh;
  AssertEquals(2, FS.Files.Count);
  AssertTrue(FS.CanEdit);
  AssertEquals('SUB/INNER.TXT', FS.Files[0].FileName);
  for I in [1, 4] do
    with Image.Disk.Side[0].Track[0].Sector[I] do
    begin
      AssertEquals(0, Data[3]);
      AssertEquals($F0, Data[4]);
      AssertEquals($0F, Data[7]);
      AssertEquals(0, Data[8]);
      AssertEquals(0, Data[511]);
    end;
end;

procedure TFAT12Test.DuplicateName;
begin
  Mount('test.dsk');
  FS := TFAT12FileSystem.Create(Image.Disk);
  try
    FS.RenameFile(FS.Files[0], 'empty');
    Fail('duplicate filename');
  except
    on E: EConvertError do AssertFalse(Image.IsChanged);
  end;
end;

procedure TFAT12Test.LongNameAlias;
begin
  Bytes[Root + 11] := $0F;
  Mount('test.dsk');
  FS := TFAT12FileSystem.Create(Image.Disk);
  try
    FS.RenameFile(FS.Files[0], 'new');
    Fail('must preserve long name');
  except
    on E: EConvertError do AssertFalse(Image.IsChanged);
  end;
end;

procedure TFAT12Test.DirectoryNameCollision;
begin
  Mount('test.dsk');
  FS := TFAT12FileSystem.Create(Image.Disk);
  try
    FS.RenameFile(FS.Files[0], 'sub');
    Fail('directory name collision');
  except
    on E: EConvertError do AssertFalse(Image.IsChanged);
  end;
end;

procedure TFAT12Test.AmbiguousRawImages;
begin
  SetLength(Bytes, MGTRawSize);
  Bytes[19] := $40;
  Bytes[20] := 6;
  Bytes[24] := 10;
  Mount('disk.dsk');
  AssertTrue(Image.FileFormat = diRawLinear);
  CheckPayload;
  FreeAndNil(FS);
  FreeAndNil(Image);
  Mount('disk.img');
  AssertTrue(Image.FileFormat = diRawLinear);
  CheckPayload;
  FreeAndNil(FS);
  FreeAndNil(Image);
  FillChar(Bytes[0], Length(Bytes), 0);
  Mount('disk.img');
  AssertTrue(Image.FileFormat = diRawIMG);
  AssertFalse(IsFAT12Disk(Image.Disk));
end;

procedure TFAT12Test.ExtraTracks;
begin
  Mount('test.dsk');
  Image.Disk.Side[0].Tracks := 82;
  Image.Disk.Side[1].Tracks := 82;
  CheckPayload;
  AssertFalse(Image.CanSave(diRawLinear));
end;

procedure TFAT12Test.PCFloppy;
begin
  SetLength(Bytes, 1474560);
  FillChar(Bytes[512], Length(Bytes) - 512, 0);
  Bytes[13] := 1;
  Bytes[17] := 224;
  Bytes[19] := $40;
  Bytes[20] := $0B;
  Bytes[21] := $F0;
  Bytes[22] := 9;
  Bytes[24] := 18;
  Bytes[510] := $55;
  Bytes[511] := $AA;
  Bytes[512] := $F0;
  Bytes[513] := $FF;
  Bytes[514] := $FF;
  Move(Bytes[512], Bytes[5120], 3);
  Mount('pc.img');
  AssertTrue(Image.FileFormat = diRawLinear);
  AssertEquals('FAT12', Image.Disk.DetectFormat);
  FS := TFAT12FileSystem.Create(Image.Disk);
  AssertEquals(0, FS.Files.Count);
  AssertEquals(2847, FS.Layout.Clusters);
  AssertTrue(FS.CanEdit);
end;

initialization
  RegisterTest(TFAT12Test);
end.
