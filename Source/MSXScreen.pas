unit MSXScreen;

{$MODE Delphi}

{ MSX BASIC BSAVE screen dumps. Addresses below are VRAM addresses relative
  to the start of a page. Sprites and display registers are not part of the
  background image. }

interface

uses Graphics, SysUtils, Math, DIMUtils;

type
  TMSXScreen = record
    Mode, Width, Height: integer;
    Pixels: array of TColor;
    function Decode(const Name: string; const Data: TDiskByteArray): boolean;
    procedure Render(Bitmap: TBitmap; ScaleX, ScaleY: integer);
  end;

implementation

type
  TPalette = array[0..15] of TColor;

function RGB3(R, G, B: integer): TColor;
begin
  Result := RGBToColor(R * 255 div 7, G * 255 div 7, B * 255 div 7);
end;

function ReadPalette(const Data: TDiskByteArray; Address: integer; out Palette: TPalette): boolean;
var
  I, RB, G: integer;
  AnyColour: boolean;
  Temp: TPalette;
begin
  Result := False;
  Inc(Address, 7);
  if Address + 32 > Length(Data) then exit;
  AnyColour := False;
  for I := 0 to 15 do
  begin
    RB := Data[Address + I * 2];
    G := Data[Address + I * 2 + 1];
    if ((RB and $88) <> 0) or (G > 7) then exit;
    if (RB <> 0) or (G <> 0) then AnyColour := True;
    Temp[I] := RGB3(RB shr 4, G, RB and 7);
  end;
  if not AnyColour then exit;
  Palette := Temp;
  Result := True;
end;

function ScreenPalette(Mode: integer; const Data: TDiskByteArray): TPalette;
const
  // MSX2 initial palette in GRB order, three bits per component.
  Default: array[0..15] of word = (
    $000,$000,$611,$733,$117,$327,$151,$627,
    $171,$373,$661,$664,$411,$265,$555,$777);
var
  I, Address: integer;
begin
  case Mode of
    1, 3: Address := $2020;
    5, 6: Address := $7680;
    7, 10, 11: Address := $FA80;
    else Address := $1B80;
  end;
  if ReadPalette(Data, Address, Result) then exit;
  if (Mode = 4) and ReadPalette(Data, $1E80, Result) then exit;
  for I := 0 to 15 do
    Result[I] := RGB3((Default[I] shr 4) and 7, Default[I] shr 8, Default[I] and 7);
end;

// The four consecutive pixels share two signed 6-bit chroma values.
// SCREEN 10 and 11 can select a palette entry for individual pixels.
function YJK(const Data: TDiskByteArray; Offset: integer; Mode: integer;
  const Palette: TPalette): TColor;
var
  Y, J, K, Group: integer;
  function Component(N: integer): byte;
  begin
    Result := EnsureRange(N, 0, 31) * 255 div 31;
  end;
  function Chroma(P: integer): integer;
  begin
    Result := (Data[P] and 7) or ((Data[P + 1] and 7) shl 3);
    if Result >= 32 then Dec(Result, 64);
  end;
begin
  if (Mode <> 12) and ((Data[Offset] and 8) <> 0) then
    exit(Palette[Data[Offset] shr 4]);
  Group := Offset - ((Offset - 7) mod 4);
  Y := Data[Offset] shr 3;
  K := Chroma(Group);
  J := Chroma(Group + 2);
  Result := RGBToColor(Component(Y + J), Component(Y + K),
    Component((5 * Y - 2 * J - K + 2) div 4));
end;

function TMSXScreen.Decode(const Name: string; const Data: TDiskByteArray): boolean;
var
  Ext: string;
  Start, Count, RowBytes, X, Y, Tile, Address, Index, B: integer;
  Palette: TPalette;
  Colour: TColor;
begin
  Result := False;
  Pixels := nil;
  Ext := UpperCase(ExtractFileExt(Name));
  if (Length(Ext) <> 4) or (Copy(Ext, 1, 3) <> '.SC') then exit;
  case Ext[4] of
    '1'..'8': Mode := Ord(Ext[4]) - Ord('0');
    'A'..'C': Mode := 10 + Ord(Ext[4]) - Ord('A');
    else exit;
  end;
  if (Length(Data) < 7) or (Data[0] <> $FE) then exit;
  Start := ReadWordLE(Data, 1);
  Count := Length(Data) - 7;
  if (ReadWordLE(Data, 3) - Start + 1 <> Count) then exit;
  Width := 256;
  Height := 192;
  case Mode of
    1: if (Start <> 0) or (Count < $2020) or (Count > $4000) then exit;
    2, 4: if (Start <> 0) or (Count < $3800) or (Count > $4000) then exit;
    3: begin
      if (Start <> 0) or (Count < $B00) or (Count > $4000) then exit;
      Width := 64;
      Height := 48;
    end;
    else
    begin
      if Mode in [6, 7] then Width := 512;
      if Mode in [5, 6] then RowBytes := 128 else RowBytes := 256;
      if (Start mod (RowBytes * 256) <> 0) or (Count > RowBytes * 256) then exit;
      if Count >= RowBytes * 212 then Height := 212
      else if Count <> RowBytes * 192 then exit;
    end;
  end;

  Palette := ScreenPalette(Mode, Data);
  SetLength(Pixels, Width * Height);
  for Y := 0 to Height - 1 do
    for X := 0 to Width - 1 do
    begin
      Index := Y * Width + X;
      case Mode of
        1, 2, 4:
        begin
          Tile := Data[7 + $1800 + (Y div 8) * 32 + X div 8];
          Address := 7 + Tile * 8 + Y mod 8;
          if Mode = 1 then
            B := Data[7 + $2000 + Tile div 8]
          else
          begin
            Inc(Address, (Y div 64) * $800);
            B := Data[Address + $2000];
          end;
          if Data[Address] and ($80 shr (X mod 8)) <> 0 then
            Colour := Palette[B shr 4]
          else
            Colour := Palette[B and 15];
        end;
        3:
        begin
          Tile := Data[7 + $800 + (Y div 2) * 32 + X div 2];
          B := Data[7 + Tile * 8 + Y mod 8];
          Colour := Palette[(B shr (4 - (X mod 2) * 4)) and 15];
        end;
        5, 7:
        begin
          B := Data[7 + Index div 2];
          Colour := Palette[(B shr (4 - (X mod 2) * 4)) and 15];
        end;
        6:
        begin
          B := Data[7 + Index div 4];
          Colour := Palette[(B shr (6 - (X mod 4) * 2)) and 3];
        end;
        8:
        begin
          B := Data[7 + Index];
          Colour := RGBToColor(((B shr 2) and 7) * 255 div 7, (B shr 5) * 255 div 7,
            (B and 3) * 85);
        end;
        else Colour := YJK(Data, 7 + Index, Mode, Palette);
      end;
      Pixels[Index] := Colour;
    end;
  Result := True;
end;

procedure TMSXScreen.Render(Bitmap: TBitmap; ScaleX, ScaleY: integer);
var
  X, Y, Left: integer;
  Colour: TColor;
begin
  if Length(Pixels) = 0 then exit;
  Bitmap.SetSize(Width * ScaleX, Height * ScaleY);
  for Y := 0 to Height - 1 do
  begin
    X := 0;
    while X < Width do
    begin
      Left := X;
      Colour := Pixels[Y * Width + X];
      repeat Inc(X) until (X = Width) or (Pixels[Y * Width + X] <> Colour);
      Bitmap.Canvas.Brush.Color := Colour;
      Bitmap.Canvas.FillRect(Left * ScaleX, Y * ScaleY, X * ScaleX, (Y + 1) * ScaleY);
    end;
  end;
end;

end.
