unit FileSystem;

{$MODE Delphi}

{
  Disk Image Manager -  Virtual CP/M (+3/PCW/CPC) file system

  Copyright (c) Damien Guard. All rights reserved.
  Licensed under the Apache License, Version 2.0 (the "License");
  you may not use this file except in compliance with the License.
  You may obtain a copy of the License at http://www.apache.org/licenses/LICENSE-2.0
}

interface

uses
  DSKImage, DIMUtils,
  Classes, SysUtils, Math, FGL;

type
  TCPMFile = class;

  TCPMFileSystem = class(TObject)
  private
    FParentDisk: TDSKDisk;
    FEntryAllocationSize: TDSKAllocationSize;

    procedure TryPlus3DOSHeader(Data: array of byte; DiskFile: TCPMFile);
    procedure TryAMSDOSHeader(Data: array of byte; DiskFile: TCPMFile);
  public
    DiskLabel: string;

    property EntryAllocationSize: TDSKAllocationSize read FEntryAllocationSize;

    function ReadLabelEntry(Data: array of byte; Offset: integer): string;
    function ReadFileEntry(Data: array of byte; Offset: integer): TCPMFile;
    function Directory: TFPGList<TCPMFile>;
    function RenameFile(DiskFile: TCPMFile; const NewFileName: string): boolean;

    constructor Create(ParentDisk: TDSKDisk);
    destructor Destroy; override;
  end;

  TCPMFile = class(TDiskFile)
  private
    FParentFileSystem: TCPMFileSystem;
  public
    Blocks: TFPGList<integer>;
    SizeOnDisk: integer;
    User: byte;
    ReadOnly: boolean;
    System: boolean;
    Archived: boolean;
    EntryIndex: integer;
    Extent: integer;

    HeaderType: string;
    Checksum: boolean;
    Size: integer;
    HeaderSize: integer;
    Meta: string;
    // Where a +3DOS or AMSDOS header says the data loads and runs from, or -1
    LoadAddress: integer;
    ExecAddress: integer;

    function HasHeader: boolean; override;
    function GetData(WithHeader: boolean): TDiskByteArray; override;
    // As the header says, or &100 for a CP/M program, which has none
    procedure GetAddresses(out Load, Exec: integer); override;
    // For the Spectrum's files, those with a +3DOS header naming a BASIC type
    function GetTapeFile(out Tape: TTapeFile): boolean; override;

    constructor Create(ParentFileSystem: TCPMFileSystem);
    destructor Destroy; override;
  end;


implementation

// File system

constructor TCPMFileSystem.Create(ParentDisk: TDSKDisk);
begin
  inherited Create;
  FParentDisk := ParentDisk;
end;

destructor TCPMFileSystem.Destroy;
begin
  FParentDisk := nil;
  inherited Destroy;
end;

const
  FILENAME_OFFSET: integer = 1;
  EXTENSION_OFFSET: integer = 9;
  READONLY_OFFSET: integer = 9;
  SYSTEM_OFFSET: integer = 10;
  ARCHIVED_OFFSET: integer = 11;
  EXTENT_LOW: integer = 12;
  EXTENT_HIGH: integer = 14;
  BYTES_IN_LAST_RECORD_OFFSET: integer = 13;
  RECORD_COUNT_OFFSET: integer = 15;
  ALLOCATION_OFFSET: integer = 16;

function CompareByExtent(const Item1, Item2: TCPMFile): integer;
begin
  Result := Item1.Extent - Item2.Extent;
end;

function TCPMFileSystem.Directory: TFPGList<TCPMFile>;
const
  DIR_ENTRY_SIZE: integer = 32;
var
  MaxEntries: integer;
  Sector: TDSKSector;
  Track: TDSKTrack;
  Spec: TDSKSpecification;
  Entry: TDSKDirEntry;
  Extents: TFPGList<TCPMFile>;
  PrimaryDiskFile, ExtentEntry, DiskFile: TCPMFile;
begin
  Spec := FParentDisk.Specification;
  // Directory entries = directory blocks * block size / 32 bytes per entry.
  // For CPC Data and System this is 2 * 1024 / 32 = 64, matching AMSDOS.
  MaxEntries := Spec.DirectoryBlocks * Spec.GetBlockSize() div DIR_ENTRY_SIZE;

  Result := TFPGList<TCPMFile>.Create;
  Extents := nil;
  try
    try
      Track := FParentDisk.GetLogicalTrack(Spec.ReservedTracks);
      if Track = nil then exit;
      Sector := Track.GetFirstLogicalSector();
      if Sector = nil then exit;

      Extents := TFPGList<TCPMFile>.Create;

      for Entry in FParentDisk.DirectoryEntries(Sector, DIR_ENTRY_SIZE, MaxEntries) do
      begin
        if Entry.Sector.Data[Entry.Offset] < 32 then
        begin
          DiskFile := ReadFileEntry(Entry.Sector.Data, Entry.Offset);
          DiskFile.EntryIndex := Entry.Index;
          // A primary entry with no records or blocks is still an empty file.
          if (DiskFile.FileName <> '') and
            ((DiskFile.Blocks.Count > 0) or ((DiskFile.Extent = 0) and (DiskFile.Size = 0))) then
          begin
            if DiskFile.Extent = 0 then
              Result.Add(DiskFile)
            else
              Extents.Add(DiskFile);
          end
          else
            DiskFile.Free;
        end;

        if Entry.Sector.Data[Entry.Offset] = 32 then
          DiskLabel := ReadLabelEntry(Entry.Sector.Data, Entry.Offset);
      end;

      Extents.Sort(CompareByExtent);

      while Extents.Count > 0 do
      begin
        ExtentEntry := Extents.First;
        Extents.Remove(ExtentEntry);
        for PrimaryDiskFile in Result do
        begin
          // The name alone does not say which file an extent belongs to: the same
          // name under another user number is another file, and matching on the
          // name only handed one user's extents to whoever held the name first
          if (PrimaryDiskFile.User = ExtentEntry.User) and
            (PrimaryDiskFile.FileName = ExtentEntry.FileName) then
          begin
            PrimaryDiskFile.Blocks.AddList(ExtentEntry.Blocks);
            PrimaryDiskFile.SizeOnDisk := PrimaryDiskFile.SizeOnDisk + ExtentEntry.SizeOnDisk;
            // PLUS3DOS/AMSDOS headers already give the whole file's length;
            // directory record counts only need summing for headerless files.
            if PrimaryDiskFile.HeaderType = 'None' then
              PrimaryDiskFile.Size := PrimaryDiskFile.Size + ExtentEntry.Size;
            break;
          end;
        end;
        ExtentEntry.Free;
      end;
    finally
      // The merge loop frees every extent as it consumes it, so on the happy
      // path Extents is empty here. On an aborted build the unmerged extents and
      // the partial result would otherwise leak.
      if Extents <> nil then
      begin
        for DiskFile in Extents do
          DiskFile.Free;
        Extents.Free;
      end;
    end;
  except
    for DiskFile in Result do
      DiskFile.Free;
    Result.Free;
    raise;
  end;
end;

function TCPMFileSystem.ReadLabelEntry(Data: array of byte; Offset: integer): string;
begin
  Result := StrBlockClean(Data, Offset + FILENAME_OFFSET, 11);
end;

function TCPMFileSystem.RenameFile(DiskFile: TCPMFile;
  const NewFileName: string): boolean;
var
  Entry: TDSKDirEntry;
  Track: TDSKTrack;
  Sector: TDSKSector;
  Spec: TDSKSpecification;
  NamePart, ExtensionPart, UpperName, NewName, OldName, CurrentName: string;
  DotPos, Idx, MaxEntries: integer;
  Matched: boolean;
  // An entry's name as the directory listing shows it
  function EntryName(const Found: TDSKDirEntry): string;
  var
    Extension: string;
  begin
    Result := StrBlockClean(Found.Sector.Data,
      Found.Offset + FILENAME_OFFSET, 8).TrimRight();
    Extension := StrBlockClean(Found.Sector.Data,
      Found.Offset + EXTENSION_OFFSET, 3).TrimRight();
    if Extension <> '' then
      Result := Result + '.' + Extension;
  end;
  procedure CheckPart(const Part: string; MaxLength: integer);
  var
    CharIdx: integer;
    C: char;
  begin
    if (Length(Part) > MaxLength) then
      raise EConvertError.CreateFmt('CP/M name component exceeds %d characters.', [MaxLength]);
    for CharIdx := 1 to Length(Part) do
    begin
      C := Part[CharIdx];
      if not (((C >= 'A') and (C <= 'Z')) or ((C >= '0') and (C <= '9')) or
        (Pos(C, '!#$%&''()-@^_`{}~') > 0)) then
        raise EConvertError.Create('CP/M names may contain only letters, digits, and CP/M punctuation.');
    end;
  end;
begin
  Result := False;
  if (DiskFile = nil) or (DiskFile.FileName = '') then exit;

  OldName := DiskFile.FileName;
  // An unchanged name is left as it is, even one that could not be typed anew
  if Trim(NewFileName) = OldName then exit;
  UpperName := UpperCase(Trim(NewFileName));
  DotPos := LastDelimiter('.', UpperName);
  if DotPos > 0 then
  begin
    if Pos('.', Copy(UpperName, 1, DotPos - 1)) > 0 then
      raise EConvertError.Create('CP/M filenames may have only one extension separator.');
    NamePart := Copy(UpperName, 1, DotPos - 1);
    ExtensionPart := Copy(UpperName, DotPos + 1, MaxInt);
  end
  else
  begin
    NamePart := UpperName;
    ExtensionPart := '';
  end;
  if NamePart = '' then
    raise EConvertError.Create('A CP/M filename must have a name.');
  CheckPart(NamePart, 8);
  CheckPart(ExtensionPart, 3);
  NewName := NamePart;
  if ExtensionPart <> '' then
    NewName := NewName + '.' + ExtensionPart;
  if NewName = OldName then exit;

  Spec := FParentDisk.Specification;
  Track := FParentDisk.GetLogicalTrack(Spec.ReservedTracks);
  if Track = nil then exit;
  Sector := Track.GetFirstLogicalSector();
  if Sector = nil then exit;

  MaxEntries := Spec.DirectoryBlocks * Spec.GetBlockSize() div 32;

  // Two files of one name and user would have their extents read as one file's,
  // so look for that before anything is written
  for Entry in FParentDisk.DirectoryEntries(Sector, 32, MaxEntries) do
    if Entry.Sector.Data[Entry.Offset] = DiskFile.User then
    begin
      CurrentName := EntryName(Entry);
      if (CurrentName <> OldName) and SameText(CurrentName, NewName) then
        raise EConvertError.CreateFmt('User %d already has a file called %s.',
          [DiskFile.User, NewName]);
    end;

  Matched := False;
  for Entry in FParentDisk.DirectoryEntries(Sector, 32, MaxEntries) do
    if Entry.Sector.Data[Entry.Offset] = DiskFile.User then
    begin
      if EntryName(Entry) = OldName then
      begin
        Matched := True;
        for Idx := 0 to 7 do
          if Idx < Length(NamePart) then
            Entry.Sector.Data[Entry.Offset + FILENAME_OFFSET + Idx] := Ord(NamePart[Idx + 1])
          else
            Entry.Sector.Data[Entry.Offset + FILENAME_OFFSET + Idx] := Ord(' ');
        for Idx := 0 to 2 do
        begin
          if Idx < Length(ExtensionPart) then
            Entry.Sector.Data[Entry.Offset + EXTENSION_OFFSET + Idx] :=
              (Entry.Sector.Data[Entry.Offset + EXTENSION_OFFSET + Idx] and $80) or
              Ord(ExtensionPart[Idx + 1])
          else
            Entry.Sector.Data[Entry.Offset + EXTENSION_OFFSET + Idx] :=
              (Entry.Sector.Data[Entry.Offset + EXTENSION_OFFSET + Idx] and $80) or Ord(' ');
        end;
        Entry.Sector.IsChanged := True;
      end;
    end;
  if Matched then
  begin
    DiskFile.FileName := NewName;
    Result := True;
  end;
end;

function TCPMFileSystem.ReadFileEntry(Data: array of byte; Offset: integer): TCPMFile;
var
  Extension: string;
  AllocBlock, AllocOffset: integer;
  Spec: TDSKSpecification;
begin
  Result := TCPMFile.Create(self);
  Spec := FParentDisk.Specification;

  with Result do
  begin
    User := Data[Offset];
    FileName := StrBlockClean(Data, Offset + FILENAME_OFFSET, 8).TrimRight();
    Extension := StrBlockClean(Data, Offset + EXTENSION_OFFSET, 3).TrimRight();
    if FileName = '' then exit;
    if Extension <> '' then
      FileName := FileName + '.' + Extension;

    ReadOnly := Data[Offset + READONLY_OFFSET] > 127;
    System := Data[Offset + SYSTEM_OFFSET] > 127;
    Archived := Data[Offset + ARCHIVED_OFFSET] > 127;
    HeaderSize := 0;

    // EX wraps after 32 extents; S2 carries the higher part of the number.
    Extent := (Data[Offset + EXTENT_LOW] and $1F) +
      (Data[Offset + EXTENT_HIGH] * 32);
    AllocOffset := Offset + ALLOCATION_OFFSET;
    repeat
      begin
        if Spec.AllocationSize = asByte then
        begin
          AllocBlock := Data[AllocOffset];
          AllocOffset := AllocOffset + 1;
        end
        else
        begin
          AllocBlock := ReadWordLE(Data, AllocOffset);
          AllocOffset := AllocOffset + 2;
        end;
        if AllocBlock > 0 then
          Result.Blocks.Add(AllocBlock);
      end;
    until (AllocBlock = 0) or (AllocOffset = Offset + 32);

    SizeOnDisk := Blocks.Count * Spec.GetBlockSize();
    Size := Data[Offset + RECORD_COUNT_OFFSET] * 128;
    if Data[Offset + BYTES_IN_LAST_RECORD_OFFSET] > 0 then
      Size := Size - 128 + Data[Offset + BYTES_IN_LAST_RECORD_OFFSET];
    // A zero record count with a partial record still claimed gives a size
    // below zero, and nothing can hold less than nothing
    if Size < 0 then
      Size := 0;

    if Blocks.Count > 0 then
    begin
      HeaderType := 'None';
      FirstSector := FParentDisk.GetSectorByBlock(Blocks[0]);
      if FirstSector <> nil then
      begin
        TryPlus3DOSHeader(FirstSector.Data, Result);
        TryAMSDOSHeader(FirstSector.Data, Result);
      end;
    end;
  end;
end;

procedure TCPMFileSystem.TryAMSDOSHeader(Data: array of byte; DiskFile: TCPMFile);
var
  CalcCheckSum: word;
  Idx: integer;
  ExecAddr, LoadAddr: word;
  RawSize: longword;
begin
  CalcChecksum := 0;
  for Idx := 0 to 66 do
    CalcChecksum := CalcChecksum + Data[Idx];
  // An all-zero prefix satisfies the checksum but carries no header fields.
  if (CalcCheckSum = 0) or (CalcCheckSum <> ReadWordLE(Data, 67)) then exit;

  DiskFile.Checksum := True;
  DiskFile.HeaderType := 'AMSDOS';
  // A header's length is a promise, and a corrupt or hostile image promises
  // anything: cap it at what the whole disk can hold so it cannot describe a
  // file bigger than its home
  RawSize := Read24LE(Data, 64);
  if RawSize > longword(FParentDisk.FormattedCapacity) then
    DiskFile.Size := FParentDisk.FormattedCapacity
  else
    DiskFile.Size := integer(RawSize);
  DiskFile.HeaderSize := 128;

  LoadAddr := ReadWordLE(Data, 21);
  ExecAddr := ReadWordLE(Data, 26);

  case Data[18] of
    0: DiskFile.Meta := 'BASIC';
    1: DiskFile.Meta := 'BASIC (protected)';
    2: DiskFile.Meta := Format('BINARY &%s EXEC &%s', [IntToHex(LoadAddr, 4), IntToHex(ExecAddr, 4)]);
    3: DiskFile.Meta := Format('BINARY (protected) &%s EXEC &%s', [IntToHex(LoadAddr, 4), IntToHex(ExecAddr, 4)]);
    4: DiskFile.Meta := 'SCREEN';
    5: DiskFile.Meta := 'SCREEN (protected)';
    6: DiskFile.Meta := 'ASCII';
    7: DiskFile.Meta := 'ASCII (protected)';
    else
      DiskFile.Meta := Format('Custom 0x%x', [Data[18]]);
  end;

  // Binaries and screens say where they load, and may say where to run from
  if Data[18] in [2..5] then
  begin
    DiskFile.LoadAddress := LoadAddr;
    if ExecAddr <> 0 then
      DiskFile.ExecAddress := ExecAddr;
  end;

  // Screens are normally saved as a plain binary loading at &C000, not as the
  // (rarely used) SCREEN type, so flag the likely ones for the file list.
  if ((Data[18] = 2) or (Data[18] = 3)) and (LoadAddr = $C000) and
     (DiskFile.Size = 16384) then
    DiskFile.Meta := DiskFile.Meta + ' (screen)';

end;

procedure TCPMFileSystem.TryPlus3DOSHeader(Data: array of byte; DiskFile: TCPMFile);
var
  Sig: string;
  CalcChecksum: word;
  Idx: integer;
  Param1: word;
  RawSize: longword;
begin
  Sig := StrBlockClean(Data, 0, 8);
  if Sig <> 'PLUS3DOS' then exit;

  CalcChecksum := 0;
  for Idx := 0 to 126 do
    CalcChecksum := CalcChecksum + Data[Idx];

  // +3DOS stores only the low byte of the sum of the first 127 bytes.
  DiskFile.Checksum := (CalcChecksum and $FF) = Data[127];
  if not DiskFile.Checksum then exit;
  DiskFile.HeaderType := Sig;
  // A header's length is a promise, and a corrupt or hostile image promises
  // anything: above 2GB the 32-bit value wraps negative once stored in an
  // integer, and GetData would size an allocation with it. Cap it at what the
  // whole disk can hold so it cannot describe a file bigger than its home
  RawSize := Read32LE(Data, 11);
  if RawSize > longword(FParentDisk.FormattedCapacity) then
    DiskFile.Size := FParentDisk.FormattedCapacity
  else
    DiskFile.Size := integer(RawSize);
  DiskFile.HeaderSize := 128;

  Param1 := ReadWordLE(Data, 18);

  case Data[15] of
    0: begin
      if Param1 <> $8000 then
        DiskFile.Meta := Format('BASIC LINE %d', [Param1])
      else
        DiskFile.Meta := 'BASIC';
    end;
    1: DiskFile.Meta := Format('DATA %s(%d)', [char(Data[19] - 64), ReadWordLE(Data, 129)]);
    2: DiskFile.Meta := Format('DATA %s$(%d)', [char(Data[19] - 128), ReadWordLE(Data, 129)]);
    3: DiskFile.Meta := Format('CODE %d,%d', [Param1,  ReadWordLE(Data, 16)]);
    else
      DiskFile.Meta := Format('Custom 0x%x', [Data[15]]);
  end;
  if Data[15] = 3 then
    DiskFile.LoadAddress := Param1;
end;

// File

constructor TCPMFile.Create(ParentFileSystem: TCPMFileSystem);
begin
  inherited Create;
  FParentFileSystem := ParentFileSystem;
  Blocks := TFPGList<integer>.Create;
  LoadAddress := -1;
  ExecAddress := -1;
end;

procedure TCPMFile.GetAddresses(out Load, Exec: integer);
begin
  Load := LoadAddress;
  Exec := ExecAddress;
  if (HeaderType = 'None') and SameText(ExtractFileExt(FileName), '.COM') then
  begin
    Load := $100;
    Exec := $100;
  end;
end;

function TCPMFile.GetTapeFile(out Tape: TTapeFile): boolean;
const
  // Where a +3DOS header keeps what a tape header holds
  phType = 15;
  phLength = 16;
  phParam1 = 18;
  phParam2 = 20;
var
  Stored: TDiskByteArray;
  Name: string;
begin
  Result := inherited GetTapeFile(Tape);
  if HeaderType <> 'PLUS3DOS' then exit;
  Stored := GetData(True);
  if (Length(Stored) < HeaderSize) or (Stored[phType] > Ord(High(TTapeFileType))) then
    exit;

  // +3DOS numbers the types as a tape does
  Tape.FileType := TTapeFileType(Stored[phType]);
  Tape.Param1 := ReadWordLE(Stored, phParam1);
  // The length of the data as BASIC knows it, as far as the file goes
  Tape.Data := Copy(Stored, HeaderSize,
    Min(ReadWordLE(Stored, phLength), Length(Stored) - HeaderSize));
  if Tape.FileType = tfProgram then
    Tape.Param2 := Min(ReadWordLE(Stored, phParam2), Length(Tape.Data));

  // A tape name has ten characters, so a longer one does without its extension
  Name := FileName;
  if Length(Name) > Length(Tape.Name) then
    Name := ChangeFileExt(Name, '');
  if Name <> '' then
    Move(Name[1], Tape.Name, Min(Length(Name), Length(Tape.Name)));
  Result := True;
end;

destructor TCPMFile.Destroy;
begin
  FParentFileSystem := nil;
  Blocks.Free;
  inherited Destroy;
end;

function TCPMFile.HasHeader: boolean;
begin
  Result := HeaderType <> 'None';
end;

function TCPMFile.GetData(WithHeader: boolean): TDiskByteArray;
var
  Block, BytesLeft, TargetIdx, BlockSize, SectorsLeft, SectorsPerBlock: integer;
  TotalSize, MaxBytes: integer;
  Disk: TDSKDisk;
  Sector: TDSKSector;
  FileData: TDiskByteArray;
begin
  FileData := nil;

  // PLUS3DOS records the whole file length (its 128-byte header included) in
  // Size, whereas AMSDOS and headerless files record only the payload. Derive
  // the true on-disk length so we neither over-read past the file nor treat
  // the trailing header-sized run of bytes as content.
  if HeaderType = 'PLUS3DOS' then
    TotalSize := Size
  else
    TotalSize := Size + HeaderSize;

  Disk := FParentFileSystem.FParentDisk;
  BlockSize := Disk.Specification.GetBlockSize();
  SectorsPerBlock := BlockSize div Disk.Specification.SectorSize;

  // The length came from a header or directory entry, which an untrusted
  // image can fill with whatever it likes: hold it to what the file's blocks
  // can actually supply so it cannot size a buffer the disk has no room for
  MaxBytes := Blocks.Count * BlockSize;
  if TotalSize < 0 then
    TotalSize := 0;
  if TotalSize > MaxBytes then
    TotalSize := MaxBytes;

  SetLength(FileData, TotalSize);

  BytesLeft := TotalSize;
  TargetIdx := 0;

  // Extract the full data out
  for Block in Blocks do
  begin
    if BytesLeft <= 0 then break;
    Sector := Disk.GetSectorByBlock(Block);
    if Sector = nil then break;
    SectorsLeft := SectorsPerBlock;
    repeat
      begin
        // Final (possibly partial) sector
        if (BytesLeft < Sector.GetCopySize) then
        begin
          Move(Sector.Data, FileData[TargetIdx], BytesLeft);
          BytesLeft := 0;
          SectorsLeft := 0;
        end
        else
        begin
          // Full sector
          Move(Sector.Data, FileData[TargetIdx], Sector.GetCopySize);
          BytesLeft := BytesLeft - Sector.GetCopySize;
          TargetIdx := TargetIdx + Sector.GetCopySize;
          Sector := Disk.GetNextLogicalSector(Sector);
          Dec(SectorsLeft);
        end;
      end
    until (SectorsLeft = 0) or (Sector = nil);
    // A block can run past the last sector of a truncated image, leaving the
    // rest of FileData as the zeroes SetLength gave it rather than crashing
    if Sector = nil then break;
  end;

  // Strip any header: the headerless copy takes the payload that follows the
  // header, i.e. everything after the first HeaderSize bytes of the file.
  if (not WithHeader) and ((HeaderType = 'PLUS3DOS') or (HeaderType = 'AMSDOS')) then
    Result := Copy(FileData, HeaderSize, TotalSize - HeaderSize)
  else
    Result := Copy(FileData, 0, TotalSize);
end;

end.
