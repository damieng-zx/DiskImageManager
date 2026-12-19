unit FAT12FileSystem;

{$MODE Delphi}

{ FAT12 on an unpartitioned floppy. The image reader supplies the sectors.
  The BPB and FAT determine whether they hold a FAT12 volume. }

interface

uses Classes, SysUtils, Math, FGL, DskImage, DIMUtils, RawImage;

const
  FAT12FormatName = 'FAT12';

type
  TFAT12Platform = (fpUnknown, fpMSXDOS, fpMSDOS, fpAtariST);

  TFAT12Layout = record
    Geometry: TRawGeometry;
    FirstID, SectorsPerCluster, FATStart, FATCount, FATSize: integer;
    RootStart, RootEntries, DataStart, Clusters: integer;
    function Identify(Disk: TDSKDisk): boolean;
    function ClusterSize: integer;
    function Platform(Disk: TDSKDisk): TFAT12Platform;
  end;

  TFAT12File = class(TDiskFile)
  private
    EntrySector: TDSKSector;
    EntryOffset: integer;
    HasLongName: boolean;
    Chain: array of word;
    Sectors: array of TDSKSector;
  public
    Path, ShortName: string;
    Size: longword;
    Attributes: byte;
    FirstCluster: integer;
    Damaged: boolean;
    function HasHeader: boolean; override;
    function GetData(WithHeader: boolean): TDiskByteArray; override;
    function Description: string;
  end;

  TFAT12Files = TFPGObjectList<TFAT12File>;

  TFAT12FileSystem = class
  private
    FDisk: TDSKDisk;
    FLayout: TFAT12Layout;
    FFiles: TFAT12Files;
    FDirectories: TStringList;
    FUsed: array of boolean;
    FCanEdit: boolean;
    function Sector(LBA: integer): TDSKSector;
    function FATByte(Offset: integer; Table: integer = 0): PByte;
    function NextCluster(Cluster: integer): integer;
    procedure FreeCluster(Cluster: integer);
    procedure ReadChain(Item: TFAT12File);
    procedure ReadDirectory(const Path: string; const Sectors: array of TDSKSector;
      EntryCount, Depth: integer);
    procedure CheckEditable(Item: TFAT12File);
  public
    constructor Create(Disk: TDSKDisk);
    destructor Destroy; override;
    procedure Refresh;
    function RenameFile(Item: TFAT12File; const NewName: string): boolean;
    procedure DeleteFile(Item: TFAT12File);
    property Files: TFAT12Files read FFiles;
    property Layout: TFAT12Layout read FLayout;
    property CanEdit: boolean read FCanEdit;
  end;

function IsFAT12Disk(Disk: TDSKDisk): boolean;

implementation

function TFAT12Layout.ClusterSize: integer;
begin
  Result := SectorsPerCluster * Geometry.SectorSize;
end;

function TFAT12Layout.Identify(Disk: TDSKDisk): boolean;
var
  Boot, FAT: TDSKSector;
  Media: byte;
begin
  Result := False;
  if (Disk = nil) or (Disk.Sides = 0) or (Disk.Side[0].Tracks = 0) then exit;
  Boot := Disk.Side[0].Track[0].GetFirstLogicalSector;
  if (Boot = nil) or (Boot.DataSize < 36) or not Geometry.FromBPB(Boot.Data) then exit;
  FirstID := Boot.ID;
  SectorsPerCluster := Boot.Data[13];
  FATStart := ReadWordLE(Boot.Data, 14);
  FATCount := Boot.Data[16];
  RootEntries := ReadWordLE(Boot.Data, 17);
  Media := Boot.Data[21];
  FATSize := ReadWordLE(Boot.Data, 22);
  if (SectorsPerCluster = 0) or ((SectorsPerCluster and (SectorsPerCluster - 1)) <> 0)
    or (FATStart = 0) or not (FATCount in [1, 2]) or (FATSize = 0)
    or (RootEntries = 0) or ((Media <> $F0) and (Media < $F8)) then exit;
  RootStart := FATStart + FATCount * FATSize;
  DataStart := RootStart + (RootEntries * 32 + Geometry.SectorSize - 1) div Geometry.SectorSize;
  if DataStart >= Geometry.SectorCount then exit;
  Clusters := (Geometry.SectorCount - DataStart) div SectorsPerCluster;
  // Two reserved 12-bit entries precede the data clusters.
  if (Clusters < 1) or (Clusters >= 4085) or
    ((Clusters + 2) * 12 > FATSize * Geometry.SectorSize * 8) or
    not Geometry.Matches(Disk, FirstID, True) then exit;

  // MSX disks need not end their boot sector with a PC's 55 AA signature.
  FAT := Geometry.SectorAt(Disk, FATStart, FirstID);
  Result := (FAT.Data[0] = Media) and (FAT.Data[1] = $FF) and (FAT.Data[2] = $FF);
end;

function IsFAT12Disk(Disk: TDSKDisk): boolean;
var
  Layout: TFAT12Layout;
begin
  Result := Layout.Identify(Disk);
end;

constructor TFAT12FileSystem.Create(Disk: TDSKDisk);
begin
  inherited Create;
  FDisk := Disk;
  FFiles := TFAT12Files.Create(True);
  FDirectories := TStringList.Create;
  Refresh;
end;

destructor TFAT12FileSystem.Destroy;
begin
  FDirectories.Free;
  FFiles.Free;
  inherited;
end;

function TFAT12FileSystem.Sector(LBA: integer): TDSKSector;
begin
  Result := FLayout.Geometry.SectorAt(FDisk, LBA, FLayout.FirstID);
end;

function TFAT12FileSystem.FATByte(Offset, Table: integer): PByte;
begin
  with FLayout do
    Result := @Sector(FATStart + Table * FATSize + Offset div Geometry.SectorSize)
      .Data[Offset mod Geometry.SectorSize];
end;

function TFAT12FileSystem.NextCluster(Cluster: integer): integer;
var
  Offset: integer;
begin
  Offset := Cluster + Cluster div 2;
  // These bytes can be in different sectors.
  Result := FATByte(Offset)^ or (integer(FATByte(Offset + 1)^) shl 8);
  if Odd(Cluster) then Result := Result shr 4
  else Result := Result and $FFF;
end;

procedure TFAT12FileSystem.FreeCluster(Cluster: integer);
var
  Offset, Table, Start: integer;
  A, B: PByte;
begin
  Offset := Cluster + Cluster div 2;
  for Table := 0 to FLayout.FATCount - 1 do
  begin
    A := FATByte(Offset, Table);
    B := FATByte(Offset + 1, Table);
    if Odd(Cluster) then
    begin
      A^ := A^ and $0F;
      B^ := 0;
    end
    else
    begin
      A^ := 0;
      B^ := B^ and $F0;
    end;
    Start := FLayout.FATStart + Table * FLayout.FATSize;
    Sector(Start + Offset div FLayout.Geometry.SectorSize).IsChanged := True;
    Sector(Start + (Offset + 1) div FLayout.Geometry.SectorSize).IsChanged := True;
  end;
end;

procedure TFAT12FileSystem.ReadChain(Item: TFAT12File);
var
  C, I, N, LBA, Count: integer;
begin
  C := Item.FirstCluster;
  Count := FLayout.SectorsPerCluster;
  // One visited map for the whole volume bounds cycles, directory recursion
  // and cross-linked files. Never free a chain which another entry might use.
  if (C <> 0) or (Item.Size <> 0) or ((Item.Attributes and $10) <> 0) then
    repeat
      if (C < 2) or (C >= $FF0) or (C > FLayout.Clusters + 1) or FUsed[C] then
      begin
        Item.Damaged := True;
        break;
      end;
      FUsed[C] := True;
      N := Length(Item.Chain);
      SetLength(Item.Chain, N + 1);
      Item.Chain[N] := C;
      SetLength(Item.Sectors, (N + 1) * Count);
      LBA := FLayout.DataStart + (C - 2) * Count;
      for I := 0 to Count - 1 do
        Item.Sectors[N * Count + I] := Sector(LBA + I);
      C := NextCluster(C);
    until C >= $FF8;
  if Length(Item.Sectors) > 0 then Item.FirstSector := Item.Sectors[0];
  if ((Item.Attributes and $10) = 0) and
    ((int64(Item.Size) + FLayout.ClusterSize - 1) div FLayout.ClusterSize <> Length(Item.Chain)) then
    Item.Damaged := True;
  if Item.Damaged then FCanEdit := False;
end;

function ShortFileName(S: TDSKSector; Offset: integer): string;
var
  Ext: string;
  I: integer;
begin
  // FAT uses the high bit for character data, unlike CP/M's attribute bits.
  // Show an unknown OEM character as '?' instead of decoding it as a control.
  Result := '';
  for I := 0 to 10 do
    if S.Data[Offset + I] in [32..126] then
      Result := Result + Chr(S.Data[Offset + I])
    else
      Result := Result + '?';
  Ext := TrimRight(Copy(Result, 9, 3));
  Result := TrimRight(Copy(Result, 1, 8));
  if Ext <> '' then Result := Result + '.' + Ext;
end;

function TFAT12Layout.Platform(Disk: TDSKDisk): TFAT12Platform;
var
  Boot, S: TDSKSector;
  I, Offset, Sum: integer;
  Name: string;
  MSX, PC, Atari, HasIO, HasDOS: boolean;
  Text: AnsiString;
begin
  // Call only after Identify. Geometry and .COM files are shared by several
  // systems. Look for boot code and root entries specific to a platform.
  Boot := Geometry.SectorAt(Disk, 0, FirstID);
  SetString(Text, PAnsiChar(@Boot.Data[0]), 512);
  MSX := (Copy(Text, $20 + 1, 6) = 'VOL_ID') or
    (Pos('MSXDOS  SYS', Text) > 0) or (Pos('MSXDOS2 SYS', Text) > 0);
  PC := (Pos('IO      SYS', Text) > 0) and (Pos('MSDOS   SYS', Text) > 0);
  Sum := 0;
  for I := 0 to 255 do
    Inc(Sum, ReadWordBE(Boot.Data, I * 2));
  Atari := (Sum and $FFFF = $1234) and (Boot.Data[0] = $60);
  HasIO := False;
  HasDOS := False;
  S := nil;
  for I := 0 to RootEntries - 1 do
  begin
    Offset := I * 32 mod Geometry.SectorSize;
    if Offset = 0 then
      S := Geometry.SectorAt(Disk, RootStart + I * 32 div Geometry.SectorSize, FirstID);
    if S.Data[Offset] = 0 then break;
    if (S.Data[Offset] = $E5) or ((S.Data[Offset + 11] and $18) <> 0) then continue;
    Name := UpperCase(ShortFileName(S, Offset));
    if (Name = 'MSXDOS.SYS') or (Name = 'MSXDOS2.SYS') then MSX := True;
    if Name = 'IO.SYS' then HasIO := True;
    if Name = 'MSDOS.SYS' then HasDOS := True;
    if (Name = 'DESKTOP.INF') or (Name = 'NEWDESK.INF') then Atari := True;
  end;
  PC := PC or (HasIO and HasDOS);
  // A PC-style jump or 55 AA alone is inconclusive, as are mixed system files.
  if MSX and not (PC or Atari) then exit(fpMSXDOS);
  if PC and not (MSX or Atari) then exit(fpMSDOS);
  if Atari and not (MSX or PC) then exit(fpAtariST);
  Result := fpUnknown;
end;

procedure TFAT12FileSystem.ReadDirectory(const Path: string;
  const Sectors: array of TDSKSector; EntryCount, Depth: integer);
var
  S: TDSKSector;
  Offset: integer;
  Item: TFAT12File;
  LongName: boolean;
  Attr: byte;
begin
  LongName := False;
  for S in Sectors do
  begin
    Offset := 0;
    while Offset < S.DataSize do
    begin
      if (EntryCount = 0) or (S.Data[Offset] = 0) then exit;
      Dec(EntryCount);
      Attr := S.Data[Offset + 11];
      if (S.Data[Offset] <> $E5) and ((Attr and $08) = 0) and
        (S.Data[Offset] <> Ord('.')) then
      begin
        Item := TFAT12File.Create;
        Item.EntrySector := S;
        Item.EntryOffset := Offset;
        Item.HasLongName := LongName;
        Item.Attributes := Attr;
        Item.Path := Path;
        Item.ShortName := ShortFileName(S, Offset);
        Item.FileName := Path + Item.ShortName;
        Item.FirstCluster := ReadWordLE(S.Data, Offset + 26);
        Item.Size := Read32LE(S.Data, Offset + 28);
        ReadChain(Item);
        if (Attr and $10) = 0 then
          FFiles.Add(Item)
        else
        begin
          try
            FDirectories.Add(Item.FileName);
            if Depth < 32 then
              ReadDirectory(Item.FileName + '/', Item.Sectors, MaxInt, Depth + 1)
            else
              FCanEdit := False;
          finally
            Item.Free;
          end;
        end;
      end;
      LongName := (Attr = $0F) and (S.Data[Offset] <> $E5);
      Inc(Offset, 32);
    end;
  end;
end;

procedure TFAT12FileSystem.Refresh;
var
  Root: array of TDSKSector;
  I: integer;
begin
  FFiles.Clear;
  FDirectories.Clear;
  FCanEdit := False;
  if not FLayout.Identify(FDisk) then exit;
  FCanEdit := True;
  with FLayout do
  begin
    if FATCount = 2 then
      for I := 0 to FATSize - 1 do
        if not CompareMem(@Sector(FATStart + I).Data, @Sector(FATStart + FATSize + I).Data,
          Geometry.SectorSize) then FCanEdit := False;
    SetLength(FUsed, Clusters + 2);
    FillChar(FUsed[0], Length(FUsed) * SizeOf(boolean), 0);
    Root := nil;
    SetLength(Root, DataStart - RootStart);
    for I := 0 to High(Root) do Root[I] := Sector(RootStart + I);
    ReadDirectory('', Root, RootEntries, 0);
  end;
end;

procedure TFAT12FileSystem.CheckEditable(Item: TFAT12File);
begin
  if not FCanEdit or (FFiles.IndexOf(Item) < 0) then
    raise EConvertError.Create('Cannot edit a damaged volume or mismatched FAT copies.');
  if Item.HasLongName or ((Item.Attributes and 1) <> 0) then
    raise EConvertError.Create('Cannot change a read-only file or a VFAT long filename.');
  if (ShortFileName(Item.EntrySector, Item.EntryOffset) <> Item.ShortName) or
    (ReadWordLE(Item.EntrySector.Data, Item.EntryOffset + 26) <> Item.FirstCluster) then
    raise EConvertError.Create('The directory has changed. Refresh the file list.');
end;

function EncodeName(const Name: string): string;
var
  Base, Ext: string;
  P: integer;
  C: char;
begin
  Base := UpperCase(Name);
  Ext := '';
  P := Pos('.', Base);
  if P > 0 then
  begin
    Ext := Copy(Base, P + 1, MaxInt);
    SetLength(Base, P - 1);
  end;
  if (Length(Base) = 0) or (Length(Base) > 8) or (Length(Ext) > 3) or
    ((P > 0) and (Ext = '')) then
    raise EConvertError.Create('Use an 8.3 filename such as PROGRAM.COM.');
  for C in Base + Ext do
    if (C < '!') or (C > '~') or (Pos(C, '"*+,./:;<=>?[\]|') > 0) then
      raise EConvertError.Create('Invalid character in FAT12 filename.');
  Result := Copy(Base + '        ', 1, 8) + Copy(Ext + '   ', 1, 3);
end;

function TFAT12FileSystem.RenameFile(Item: TFAT12File; const NewName: string): boolean;
var
  Stored: string;
  Other: TFAT12File;
begin
  CheckEditable(Item);
  Stored := EncodeName(NewName);
  Result := not SameText(Item.ShortName, NewName);
  if not Result then exit;
  if FDirectories.IndexOf(Item.Path + NewName) >= 0 then
    raise EConvertError.Create('That name is already used by a directory.');
  for Other in FFiles do
    if SameText(Other.FileName, Item.Path + NewName) then
      raise EConvertError.Create('That filename is already in use.');
  Move(Stored[1], Item.EntrySector.Data[Item.EntryOffset], 11);
  Item.EntrySector.IsChanged := True;
  Item.ShortName := UpperCase(NewName);
  Item.FileName := Item.Path + Item.ShortName;
end;

procedure TFAT12FileSystem.DeleteFile(Item: TFAT12File);
var
  C: word;
begin
  CheckEditable(Item);
  for C in Item.Chain do FreeCluster(C);
  Item.EntrySector.Data[Item.EntryOffset] := $E5;
  Item.EntrySector.IsChanged := True;
  FFiles.Remove(Item);
end;

function TFAT12File.HasHeader: boolean;
begin
  Result := False;
end;

function TFAT12File.GetData(WithHeader: boolean): TDiskByteArray;
var
  S: TDSKSector;
  Offset, N: integer;
begin
  Result := nil;
  if Length(Sectors) = 0 then exit;
  // Cap even a corrupt 32-bit directory size at the readable chain.
  SetLength(Result, Min(int64(Size), int64(Length(Sectors)) * Sectors[0].DataSize));
  Offset := 0;
  for S in Sectors do
  begin
    N := Min(Length(Result) - Offset, integer(S.DataSize));
    if N <= 0 then break;
    Move(S.Data[0], Result[Offset], N);
    Inc(Offset, N);
  end;
end;

function TFAT12File.Description: string;
begin
  Result := '';
  if Attributes and 1 <> 0 then Result := Result + 'R';
  if Attributes and 2 <> 0 then Result := Result + 'H';
  if Attributes and 4 <> 0 then Result := Result + 'S';
  if Attributes and $20 <> 0 then Result := Result + 'A';
  if HasLongName then Result := Result + ' (VFAT alias)';
  if Damaged then Result := Result + ' (damaged chain)';
end;

end.
