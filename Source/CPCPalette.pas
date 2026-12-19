unit CPCPalette;

{$MODE Delphi}

{ Recover the mode and inks without executing code from the disk. }

interface

uses
  AmstradScreen, DskImage, FileSystem;

function ApplyArtStudioPalette(const Data: array of byte; var Image: TAmstradImage): boolean;
function ApplyEmbeddedPalette(var Image: TAmstradImage): boolean;
function ApplyBasicPalette(const Listing, ScreenName: string; var Image: TAmstradImage): boolean;
// Return the source for display in the viewer.
function FindCPCPalette(Disk: TDSKDisk; Picture: TCPMFile; var Image: TAmstradImage): string;

implementation

uses
  Classes, SysUtils, FGL, DIMUtils, AmstradBasic;

function ApplyArtStudioPalette(const Data: array of byte; var Image: TAmstradImage): boolean;
const
  // Gate array colour commands, including the five duplicate hardware colours.
  Firmware: array[$40..$5F] of byte = (
    13, 13, 19, 25, 1, 7, 10, 16, 7, 25, 24, 26, 6, 8, 15, 17,
    1, 19, 18, 20, 0, 2, 9, 11, 4, 22, 21, 23, 3, 5, 12, 14
  );
var
  Pen, Code: integer;
  Inks: TCPCInks;
begin
  Result := False;
  // Advanced OCP Art Studio .PAL, optionally padded to a CP/M record.
  // https://oldwiki.cpcwiki.eu/index.php/Format:Advanced_OCP_Art_Studio_File_Formats
  // Three control bytes, 12 frames per pen, border and ink protection flags.
  if (Length(Data) <> 239) and (Length(Data) <> 256) then Exit;
  if Data[0] > 2 then Exit;
  for Pen := 0 to High(Inks) do
  begin
    Code := Data[3 + Pen * 12];
    if not (Code in [$40..$5F]) then Exit;
    Inks[Pen] := Firmware[Code];
  end;
  Image.Mode := TAmstradMode(Data[0]);
  Image.Inks := Inks;
  Result := True;
end;

function ApplyEmbeddedPalette(var Image: TAmstradImage): boolean;
const
  // Standard screen loaded at &C000. This loader in the first scanline gap
  // reads the mode at &D7D0 and the ink table at &D7D1.
  // https://grafx2.gitlab.io/grafX2/doxygen/html/group__cpcformats.html
  Loader: array[0..13] of byte = ($3A,$D0,$D7,$CD,$1C,$BD,$21,$D1,$D7,$46,$48,$CD,$38,$BC);
  CodeOffset = $07D0;
  ModeOffset = $17D0;
var
  Pen: integer;
begin
  Result := False;
  if not Image.Interleaved or (Length(Image.Data) < ModeOffset + 17) then Exit;
  if not CompareMem(@Image.Data[CodeOffset], @Loader[0], SizeOf(Loader)) then Exit;
  if Image.Data[ModeOffset] > 2 then Exit;
  for Pen := 0 to 15 do
    if Image.Data[ModeOffset + 1 + Pen] > 26 then Exit;
  Image.Mode := TAmstradMode(Image.Data[ModeOffset]);
  Move(Image.Data[ModeOffset + 1], Image.Inks, SizeOf(Image.Inks));
  Result := True;
end;

// Split decoded Locomotive BASIC into statements. Quoted colons, comments and
// line numbers must not turn into apparent LOAD, INK or DATA statements.
procedure SplitListing(const Listing: string; Statements: TStrings);
var
  Lines: TStringList;
  Line, S: string;
  I, Start: integer;
  Quoted: boolean;
begin
  Lines := TStringList.Create;
  try
    Lines.Text := UpperCase(Listing);
    for Line in Lines do
    begin
      Start := 1;
      while (Start <= Length(Line)) and (Line[Start] in [' ', '0'..'9', #9]) do Inc(Start);
      Quoted := False;
      for I := Start to Length(Line) + 1 do
      begin
        if (I <= Length(Line)) and (Line[I] = '"') then Quoted := not Quoted;
        if Quoted then Continue;
        if (I <= Length(Line)) and not (Line[I] in [':', '''']) then Continue;
        S := Trim(Copy(Line, Start, I - Start));
        if S.StartsWith('REM') then Break;
        if S <> '' then Statements.Add(S);
        if (I <= Length(Line)) and (Line[I] = '''') then Break;
        Start := I + 1;
      end;
    end;
  finally
    Lines.Free;
  end;
end;

function Number(const S: string; Limit: integer; out N: integer): boolean;
var
  Value: string;
begin
  Value := Trim(S);
  if Value.StartsWith('&') then
    Value := '$' + Copy(Value, 2, MaxInt);
  Result := TryStrToInt(Value, N) and (N >= 0) and (N <= Limit);
end;

function LoadsFile(const Statement, ScreenName: string): boolean;
var
  Name: string;
  I: integer;
begin
  Result := False;
  Name := Trim(Copy(Statement, 5, MaxInt));
  if not Name.StartsWith('"') then Exit;
  Delete(Name, 1, 1);
  I := Pos('"', Name);
  if I = 0 then Exit;
  if (I < Length(Name)) and not Trim(Copy(Name, I + 1, MaxInt)).StartsWith(',') then Exit;
  SetLength(Name, I - 1);
  if Name.StartsWith('!') then Delete(Name, 1, 1);
  Result := SameText(Name, ScreenName);
end;

function Compact(const S: string): string;
begin
  Result := StringReplace(S, ' ', '', [rfReplaceAll]);
end;

// Recognise FOR p=0 TO 15 : READ c : INK p,c : NEXT p, including short
// ranges used by mode 1 and 2 loaders. Only literal DATA values are accepted.
function ReadInkLoop(Statements: TStrings; Index: integer; const Values: TStringArray;
  var Cursor: integer; var Inks: TCPCInks): boolean;
var
  S, Counter, Colour: string;
  Eq, Stop, First, Last, Pen, Ink: integer;
begin
  Result := False;
  if Index + 3 >= Statements.Count then Exit;
  S := Compact(Statements[Index]);
  Eq := Pos('=', S);
  Stop := Pos('TO', S, Eq + 1);
  if (Eq < 5) or (Stop = 0) then Exit;
  Counter := Copy(S, 4, Eq - 4);
  if not Number(Copy(S, Eq + 1, Stop - Eq - 1), 15, First) or
     not Number(Copy(S, Stop + 2, MaxInt), 15, Last) or (First > Last) then Exit;
  S := Compact(Statements[Index + 1]);
  if not S.StartsWith('READ') or (Length(S) <= 4) then Exit;
  Colour := Copy(S, 5, MaxInt);
  if Compact(Statements[Index + 2]) <> 'INK' + Counter + ',' + Colour then Exit;
  S := Compact(Statements[Index + 3]);
  if (S <> 'NEXT') and (S <> 'NEXT' + Counter) then Exit;
  for Pen := First to Last do
  begin
    if (Cursor >= Length(Values)) or not Number(Values[Cursor], 26, Ink) then Exit;
    Inks[Pen] := Ink;
    Inc(Cursor);
  end;
  Result := True;
end;

function ApplyBasicPalette(const Listing, ScreenName: string; var Image: TAmstradImage): boolean;
var
  Statements: TStringList;
  S, Data: string;
  Values, Args: TStringArray;
  I, Mode, Cursor, Pen, Ink: integer;
  Inks: TCPCInks;
  HaveInks, Loaded: boolean;
begin
  Result := False;
  Statements := TStringList.Create;
  try
    if Pos(UpperCase(ScreenName), UpperCase(Listing)) = 0 then Exit;
    SplitListing(Listing, Statements);
    Data := '';
    for S in Statements do
      if S.StartsWith('DATA') then
        Data := Data + Copy(S, 5, MaxInt) + ',';
    Values := Data.Split([',']);
    Cursor := 0;
    Mode := Ord(Image.Mode);
    Inks := Image.Inks;
    HaveInks := False;
    Loaded := False;
    I := 0;
    while I < Statements.Count do
    begin
      S := Statements[I];
      if S.StartsWith('LOAD') then
      begin
        if Loaded then Break;
        Loaded := LoadsFile(S, ScreenName);
        if Loaded and HaveInks then Break;
      end;
      if S.StartsWith('RUN') or (S = 'END') or (S = 'STOP') or
         (Loaded and S.StartsWith('CALL')) then Break;
      if S.StartsWith('MODE') then
      begin
        if not Number(Copy(S, 5, MaxInt), 2, Mode) then Exit;
      end
      else if S.StartsWith('INK') and not S.StartsWith('INKEY') then
      begin
        Args := Copy(S, 4, MaxInt).Split([',']);
        if (Length(Args) < 2) or (Length(Args) > 3) or
           not Number(Args[0], 15, Pen) or not Number(Args[1], 26, Ink) then Exit;
        Inks[Pen] := Ink;
        HaveInks := True;
      end
      else if S.StartsWith('FOR') and ReadInkLoop(Statements, I, Values, Cursor, Inks) then
      begin
        Inc(I, 3);
        HaveInks := True;
      end
      else if S = 'RESTORE' then Cursor := 0
      else if S.StartsWith('READ') or S.StartsWith('RESTORE') then
        Exit; // The DATA position is no longer known.
      Inc(I);
    end;
    if Loaded and HaveInks then
    begin
      Image.Mode := TAmstradMode(Mode);
      Image.Inks := Inks;
      Result := True;
    end;
  finally
    Statements.Free;
  end;
end;

function ReadLoader(Parser: TAmstradBasicParser; Disk: TDSKDisk; F: TCPMFile): string;
var
  Bytes: TDiskByteArray;
  I: integer;
begin
  Result := '';
  if (F.Size <= 0) or (F.Size > 65536) then Exit;
  if (F.HeaderType = 'AMSDOS') and F.Meta.StartsWith('BASIC') then
    Exit(Parser.DecodeFile(Disk, F));

  // SAVE ...,A programs can have an ASCII header or just CP/M record padding.
  if not SameText(ExtractFileExt(F.FileName), '.BAS') or
     not ((F.HeaderType = 'None') or (F.Meta = 'ASCII')) then Exit;
  Bytes := F.GetData(False);
  I := 0;
  while (I < Length(Bytes)) and (Bytes[I] <> $1A) and (Bytes[I] <> 0) do
  begin
    if not (Bytes[I] in [9, 10, 13, 32..126]) then Exit;
    Inc(I);
  end;
  if I > 0 then SetString(Result, PAnsiChar(@Bytes[0]), I);
end;

function FindCPCPalette(Disk: TDSKDisk; Picture: TCPMFile; var Image: TAmstradImage): string;
var
  FS: TCPMFileSystem;
  Files: TFPGList<TCPMFile>;
  F: TCPMFile;
  Parser: TAmstradBasicParser;
  PaletteName, Listing: string;
begin
  Result := 'Firmware defaults';
  PaletteName := ChangeFileExt(Picture.FileName, '.PAL');
  FS := TCPMFileSystem.Create(Disk);
  try
    Files := FS.Directory;
    try
      for F in Files do
        if (F.User = Picture.User) and SameText(F.FileName, PaletteName) and
           (F.Size <= 256) and ApplyArtStudioPalette(F.GetData(False), Image) then
          Exit(F.FileName);

      if ApplyEmbeddedPalette(Image) then Exit('Embedded palette');

      Parser := TAmstradBasicParser.Create;
      try
        for F in Files do
          if F.User = Picture.User then
          begin
            Listing := ReadLoader(Parser, Disk, F);
            if (Listing <> '') and ApplyBasicPalette(Listing, Picture.FileName, Image) then
              Exit(F.FileName);
          end;
      finally
        Parser.Free;
      end;
    finally
      for F in Files do F.Free;
      Files.Free;
    end;
  finally
    FS.Free;
  end;
end;

end.
