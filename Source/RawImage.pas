unit RawImage;

{$MODE Delphi}

{ Linear floppy images contain just the sector data, one cylinder at a time.
  A DOS BIOS parameter block (BPB) can describe the geometry even when the
  file system is not FAT12. }

interface

uses Classes, SysUtils, DskImage;

type
  TRawGeometry = record
    Sides, Tracks, PerTrack, SectorSize: integer;
    function SectorCount: integer;
    function FromBPB(const Boot: array of byte): boolean;
    function Matches(Disk: TDSKDisk; FirstID: integer; AllowExtraTracks: boolean = False): boolean;
    function SectorAt(Disk: TDSKDisk; LBA, FirstID: integer): TDSKSector;
  end;

function LoadLinearImage(Stream: TStream; const Extension: string; Disk: TDSKDisk): boolean;
function WriteLinearImage(Disk: TDSKDisk; Stream: TStream): boolean;

implementation

uses DIMUtils, DSKFormat;

function TRawGeometry.SectorCount: integer;
begin
  Result := Sides * Tracks * PerTrack;
end;

function TRawGeometry.FromBPB(const Boot: array of byte): boolean;
var
  Total: longword;
begin
  Result := False;
  if Length(Boot) < 36 then exit;
  SectorSize := ReadWordLE(Boot, 11);
  PerTrack := ReadWordLE(Boot, 24);
  Sides := ReadWordLE(Boot, 26);
  Total := ReadWordLE(Boot, 19);
  if Total = 0 then Total := Read32LE(Boot, 32);
  if (SectorSize < 512) or (SectorSize > 4096) or
    ((SectorSize and (SectorSize - 1)) <> 0) or
    (Sides < 1) or (Sides > 2) or (PerTrack < 1) or (PerTrack > 63) or
    (Total = 0) or (Total > MaxImageSectors) or
    (Total mod (Sides * PerTrack) <> 0) then exit;
  Tracks := Total div (Sides * PerTrack);
  Result := Tracks * Sides <= MaxTracks;
end;

// Use sector IDs, not their physical order or the file system's track numbering.
function TRawGeometry.SectorAt(Disk: TDSKDisk; LBA, FirstID: integer): TDSKSector;
var
  Index: integer;
begin
  Result := nil;
  if (LBA < 0) or (LBA >= SectorCount) then exit;
  Index := LBA div PerTrack;
  Result := Disk.Side[Index mod Sides].Track[Index div Sides].GetLogicalSectorByID(
    FirstID + LBA mod PerTrack);
end;

function TRawGeometry.Matches(Disk: TDSKDisk; FirstID: integer; AllowExtraTracks: boolean): boolean;
var
  Side: TDSKSide;
  Sector: TDSKSector;
  T, LBA: integer;
begin
  Result := False;
  if (Disk.Sides <> Sides) or (FirstID + PerTrack > 256) then exit;
  for Side in Disk.Side do
  begin
    // A container can have extra cylinders beyond the end of the volume.
    // Raw export must account for every track.
    if (Side.Tracks < Tracks) or ((Side.Tracks > Tracks) and not AllowExtraTracks) then exit;
    for T := 0 to Tracks - 1 do
      if Side.Track[T].Sectors <> PerTrack then exit;
  end;
  for LBA := 0 to SectorCount - 1 do
  begin
    Sector := SectorAt(Disk, LBA, FirstID);
    if (Sector = nil) or (Sector.DataSize <> SectorSize) then exit;
  end;
  Result := True;
end;

function DetectGeometry(const Boot: array of byte; Size: int64;
  const Extension: string; out G: TRawGeometry): boolean;
begin
  Result := False;
  if (Extension <> '.dsk') and (Extension <> '.img') and
    (Extension <> '.ima') and (Extension <> '.st') and (Extension <> '.raw') then exit;
  if G.FromBPB(Boot) then
    exit(Size = G.SectorCount * G.SectorSize);

  // No BPB. Use only conventional exact sizes. In particular, 800 KiB .img
  // already denotes a side-sequential DISCiPLE dump.
  G.SectorSize := 512;
  case Size of
    163840, 184320: begin G.Tracks := 40; G.Sides := 1; end;
    327680, 368640: begin G.Tracks := 40; G.Sides := 2; end;
    655360, 737280, 1228800, 1474560: begin G.Tracks := 80; G.Sides := 2; end;
    else exit;
  end;
  G.PerTrack := Size div (G.SectorSize * G.Tracks * G.Sides);
  Result := True;
end;

function LoadLinearImage(Stream: TStream; const Extension: string; Disk: TDSKDisk): boolean;
var
  Boot: array[0..35] of byte;
  G: TRawGeometry;
  S, T, I: integer;
  Track: TDSKTrack;
  Sector: TDSKSector;
begin
  Stream.Position := 0;
  Result := (Stream.Read(Boot, SizeOf(Boot)) = SizeOf(Boot)) and
    DetectGeometry(Boot, Stream.Size, Extension, G);
  if not Result then exit;
  Stream.Position := 0;
  Disk.Sides := G.Sides;
  for S := 0 to G.Sides - 1 do
  begin
    Disk.Side[S].Side := S;
    Disk.Side[S].Tracks := G.Tracks;
  end;
  for T := 0 to G.Tracks - 1 do
    for S := 0 to G.Sides - 1 do
    begin
      Track := Disk.Side[S].Track[T];
      Track.Track := T;
      Track.Side := S;
      Track.Logical := T * G.Sides + S;
      Track.Sectors := G.PerTrack;
      Track.SectorSize := G.SectorSize;
      Track.GapLength := $17;
      for I := 0 to G.PerTrack - 1 do
      begin
        Sector := Track.Sector[I];
        Sector.Sector := I;
        Sector.Track := T;
        Sector.Side := S;
        Sector.ID := I + 1;
        Sector.FDCSize := GetFDCSectorSize(G.SectorSize);
        Sector.DataSize := G.SectorSize;
        Sector.AdvertisedSize := G.SectorSize;
        Stream.ReadBuffer(Sector.Data, G.SectorSize);
      end;
    end;
end;

// A nil stream checks whether the result could be opened again.
function WriteLinearImage(Disk: TDSKDisk; Stream: TStream): boolean;
var
  Boot, Sector: TDSKSector;
  G: TRawGeometry;
  LBA: integer;
begin
  Result := False;
  if (Disk.Sides = 0) or (Disk.Side[0].Tracks = 0) then exit;
  Boot := Disk.Side[0].Track[0].GetFirstLogicalSector;
  if (Boot = nil) or (Boot.DataSize < 36) or
    not DetectGeometry(Boot.Data, Disk.FormattedCapacity, '.dsk', G) or
    not G.Matches(Disk, 1) then exit;
  if Stream <> nil then
    for LBA := 0 to G.SectorCount - 1 do
    begin
      Sector := G.SectorAt(Disk, LBA, 1);
      Stream.WriteBuffer(Sector.Data, G.SectorSize);
    end;
  Result := True;
end;

end.
