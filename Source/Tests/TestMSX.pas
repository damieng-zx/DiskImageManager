unit TestMSX;

{$MODE Delphi}

interface

uses Classes, SysUtils, Graphics, fpcunit, testregistry, DIMUtils,
  FAT12FileSystem, MSXScreen, MSXBasic;

type
  TMSXTest = class(TTestCase)
  private
    Data: TDiskByteArray;
    Pic: TMSXScreen;
    Listing: string;
    procedure VRAM(Count: integer);
    procedure ProgramLine(const Code: array of byte);
    function Decode(Platform: TFAT12Platform = fpMSXDOS): boolean;
  published
    procedure CharacterColours;
    procedure TileBanks;
    procedure Multicolour;
    procedure PackedPixels;
    procedure PaletteAndDirectColour;
    procedure YJKAndPalette;
    procedure RejectBadScreens;
    procedure BasicListing;
    procedure Numbers;
    procedure CommentsAndData;
    procedure ASCIIListing;
    procedure DialectAndCorruption;
  end;

implementation

procedure TMSXTest.VRAM(Count: integer);
begin
  Data := nil;
  SetLength(Data, Count + 7);
  Data[0] := $FE;
  Data[3] := (Count - 1) and $FF;
  Data[4] := (Count - 1) shr 8;
end;

procedure TMSXTest.CharacterColours;
begin
  VRAM($2020);
  Data[7 + $1800] := 65;
  Data[7 + 65 * 8] := $80;
  Data[7 + $2008] := $F1;
  AssertTrue(Pic.Decode('title.sc1', Data));
  AssertEquals(clWhite, Pic.Pixels[0]);
  AssertEquals(clBlack, Pic.Pixels[1]);
end;

procedure TMSXTest.TileBanks;
begin
  VRAM($3800);
  Data[7 + $1800] := 3;
  Data[7 + 24] := $80;
  Data[7 + $2018] := $F1;
  Data[7 + $2800] := $1F;
  Data[7 + $3000] := $F1;
  AssertTrue(Pic.Decode('bex.sc2', Data));
  AssertEquals(256, Pic.Width);
  AssertEquals(192, Pic.Height);
  AssertEquals(clWhite, Pic.Pixels[0]);
  AssertEquals(clBlack, Pic.Pixels[1]);
  AssertEquals(clWhite, Pic.Pixels[64 * 256]);
  AssertEquals(clBlack, Pic.Pixels[128 * 256]);
  AssertTrue(Pic.Decode('test.sc4', Data));
  AssertEquals(clWhite, Pic.Pixels[0]);
end;

procedure TMSXTest.Multicolour;
begin
  VRAM($B00);
  Data[7 + $800] := 5;
  Data[7 + 40] := $F1;
  Data[7 + 41] := $1F;
  AssertTrue(Pic.Decode('blocks.sc3', Data));
  AssertEquals(64, Pic.Width);
  AssertEquals(48, Pic.Height);
  AssertEquals(clWhite, Pic.Pixels[0]);
  AssertEquals(clBlack, Pic.Pixels[1]);
  AssertEquals(clWhite, Pic.Pixels[65]);
end;

procedure TMSXTest.PackedPixels;
begin
  VRAM(128 * 192);
  Data[7] := $F1;
  AssertTrue(Pic.Decode('test.sc5', Data));
  AssertEquals(192, Pic.Height);
  AssertEquals(clWhite, Pic.Pixels[0]);
  AssertEquals(clBlack, Pic.Pixels[1]);
  Data[7] := $9C;
  AssertTrue(Pic.Decode('test.sc6', Data));
  AssertEquals(512, Pic.Width);
  AssertTrue(Pic.Pixels[0] <> Pic.Pixels[2]);
  AssertEquals(clBlack, Pic.Pixels[1]);
  AssertEquals(clBlack, Pic.Pixels[3]);
  VRAM(256 * 212);
  Data[7 + 256] := $1F;
  AssertTrue(Pic.Decode('test.sc7', Data));
  AssertEquals(512, Pic.Width);
  AssertEquals(212, Pic.Height);
  AssertEquals(clWhite, Pic.Pixels[513]);
end;

procedure TMSXTest.PaletteAndDirectColour;
begin
  VRAM($76A0);
  Data[7] := $23;
  Data[7 + $7684] := $70;
  Data[7 + $7687] := 7;
  AssertTrue(Pic.Decode('test.sc5', Data));
  AssertEquals(clRed, Pic.Pixels[0]);
  AssertEquals(clLime, Pic.Pixels[1]);
  VRAM(65536);
  Data[7] := $1C;
  Data[8] := $E0;
  Data[9] := $03;
  AssertTrue(Pic.Decode('test.sc8', Data));
  AssertEquals(clRed, Pic.Pixels[0]);
  AssertEquals(clLime, Pic.Pixels[1]);
  AssertEquals(clBlue, Pic.Pixels[2]);
end;

procedure TMSXTest.YJKAndPalette;
begin
  VRAM(256 * 212);
  Data[7] := $F8;
  Data[9] := 7;
  Data[10] := 7;
  AssertTrue(Pic.Decode('test.scc', Data));
  AssertEquals(RGBToColor(30 * 255 div 31, 255, 255), Pic.Pixels[0]);
  AssertTrue(Pic.Decode('test.sca', Data));
  AssertEquals(clWhite, Pic.Pixels[0]);
  AssertTrue(Pic.Decode('test.scb', Data));
  AssertEquals(clWhite, Pic.Pixels[0]);
end;

procedure TMSXTest.RejectBadScreens;
begin
  VRAM($3800);
  AssertFalse(Pic.Decode('test.bin', Data));
  Data[0] := $FF;
  AssertFalse(Pic.Decode('test.sc2', Data));
  Data[0] := $FE;
  Data[4] := $38;
  AssertFalse(Pic.Decode('test.sc2', Data));
  VRAM($37FF);
  AssertFalse(Pic.Decode('test.sc2', Data));
  AssertFalse(Pic.Decode('test.sc7', Data));
end;

procedure TMSXTest.ProgramLine(const Code: array of byte);
begin
  Data := nil;
  SetLength(Data, Length(Code) + 8);
  Data[0] := $FF;
  Data[1] := Length(Code) + 6;
  Data[2] := $80;
  Data[3] := 10;
  Move(Code[0], Data[5], Length(Code));
end;

function TMSXTest.Decode(Platform: TFAT12Platform): boolean;
begin
  Result := DecodeMSXBasic('game.bas', Data, Platform, 'Consolas', Listing);
end;

procedure TMSXTest.BasicListing;
begin
  ProgramLine([$C5,32,$13,58,$91,32,$FF,$96,40,$0F,65,41]);
  AssertTrue(Decode(fpUnknown));
  AssertTrue(Pos('SCREEN} 2:', Listing) > 0);
  AssertTrue(Pos('PRINT}', Listing) > 0);
  AssertTrue(Pos('CHR$}(65)', Listing) > 0);
  AssertTrue(DecodeMSXBasic('loader.LDR', Data, fpMSXDOS, 'Consolas', Listing));
end;

procedure TMSXTest.Numbers;
begin
  ProgramLine([$91,$0C,0,128,44,$0B,8,0,44,$1C,$FF,$FF,44,$0E,0,1,44,
    $1D,$41,$12,$30,0,44,$1F,$C0,$25,0,0,0,0,0,0]);
  AssertTrue(Decode);
  AssertTrue(Listing, Pos('&H8000,&O10,-1,256,1.23!,-0.25#', Listing) > 0);
  ProgramLine([$91,$1D,$47,$12,0,0]);
  AssertTrue(Decode);
  AssertTrue(Pos('1.2E6', Listing) > 0);
end;

procedure TMSXTest.CommentsAndData;
begin
  ProgramLine([$84,32,34,58,$91,34,58,$C5,$13,58,$8F,$E6,123,92,125,$C5]);
  AssertTrue(Decode);
  AssertTrue(Pos('PRINT', Listing) = 0);
  AssertTrue(Pos('SCREEN}2', Listing) > 0);
  AssertTrue(Pos('\{\\\}', Listing) > 0);
  AssertTrue(Pos('REM', Listing) = 0);
  ProgramLine([$8B,32,65,$EF,$12,32,$DA,32,$12,58,$A1,32,$13]);
  AssertTrue(Decode);
  AssertTrue(Pos('ELSE', Listing) > 0);
  AssertTrue(Pos(':', Listing) = 0);
end;

procedure TMSXTest.ASCIIListing;
const
  Code: AnsiString = '10 SCREEN 2'#13#10'20 PRINT "Hello"'#13#10#26;
begin
  SetLength(Data, Length(Code));
  Move(Code[1], Data[0], Length(Code));
  AssertTrue(Decode);
  AssertTrue(Pos('SCREEN 2', Listing) > 0);
  AssertTrue(Pos('PRINT "Hello"', Listing) > 0);
  AssertFalse(Decode(fpMSDOS));
  Data[0] := 0;
  AssertFalse(Decode);
end;

procedure TMSXTest.DialectAndCorruption;
begin
  ProgramLine([$91,$11]);
  Data[2] := 1;
  AssertFalse(Decode(fpUnknown));
  AssertFalse(Decode(fpMSDOS));
  AssertTrue(Decode(fpMSXDOS));
  SetLength(Data, Length(Data) - 1);
  AssertFalse(Decode);
  ProgramLine([$FF,$C0]);
  AssertFalse(Decode);
  ProgramLine([$91,$1F,0]);
  AssertFalse(Decode);
  ProgramLine([$91,$1D,$41,$FA,0,0]);
  AssertFalse(Decode);
end;

initialization
  RegisterTest(TMSXTest);
end.
