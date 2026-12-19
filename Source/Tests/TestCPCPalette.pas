unit TestCPCPalette;

{$MODE Delphi}

interface

uses
  Classes, SysUtils, Graphics, fpcunit, testregistry, DskImage, DIMUtils,
  FileSystem, AmstradScreen, CPCPalette;

type
  TCPCPaletteTest = class(TTestCase)
  private
    Image: TAmstradImage;
    procedure PlantLoader;
  protected
    procedure SetUp; override;
  published
    procedure ArtStudio;
    procedure BadPalette;
    procedure EmbeddedLoader;
    procedure RejectUnmarkedData;
    procedure LiteralInks;
    procedure DataLoop;
    procedure IgnoreOtherFiles;
    procedure InvalidLoader;
    procedure SourcePriority;
    procedure AsciiLoader;
    procedure RenderAndReload;
  end;

implementation

procedure TCPCPaletteTest.SetUp;
var
  Blank: TDiskByteArray;
begin
  Blank := nil;
  SetLength(Blank, CPCScreenSize);
  AssertTrue(TAmstradScreen.LoadImage(Blank, Image));
end;

procedure TCPCPaletteTest.ArtStudio;
var
  Pal: array[0..238] of byte;
begin
  FillChar(Pal, SizeOf(Pal), $54);
  Pal[0] := 0;
  Pal[1] := $FF;
  Pal[2] := 25;
  Pal[3] := $4B;
  Pal[4] := $55; // second animation frame, not the next pen
  Pal[3 + 12] := $4C;
  Pal[3 + 15 * 12] := $5F;
  AssertTrue(ApplyArtStudioPalette(Pal, Image));
  AssertTrue(Image.Mode = amMode0);
  AssertEquals(26, Image.Inks[0]);
  AssertEquals(6, Image.Inks[1]);
  AssertEquals(14, Image.Inks[15]);
end;

procedure TCPCPaletteTest.BadPalette;
var
  Pal: array[0..238] of byte;
begin
  FillChar(Pal, SizeOf(Pal), $54);
  AssertFalse(ApplyArtStudioPalette([], Image));
  AssertFalse(ApplyArtStudioPalette(Pal, Image));
  Pal[0] := 2;
  Pal[3 + 15 * 12] := $60;
  AssertFalse(ApplyArtStudioPalette(Pal, Image));
  AssertTrue(Image.Mode = amMode1);
  AssertEquals(DefaultInk[0], Image.Inks[0]);
end;

procedure TCPCPaletteTest.PlantLoader;
const
  Code: array[0..13] of byte = ($3A,$D0,$D7,$CD,$1C,$BD,$21,$D1,$D7,$46,$48,$CD,$38,$BC);
begin
  Move(Code, Image.Data[$7D0], SizeOf(Code));
  Image.Data[$17D0] := 2;
  Image.Data[$17D2] := 26;
end;

procedure TCPCPaletteTest.EmbeddedLoader;
begin
  PlantLoader;
  AssertTrue(ApplyEmbeddedPalette(Image));
  AssertTrue(Image.Mode = amMode2);
  AssertEquals(0, Image.Inks[0]);
  AssertEquals(26, Image.Inks[1]);
end;

procedure TCPCPaletteTest.RejectUnmarkedData;
begin
  AssertFalse(ApplyEmbeddedPalette(Image));
  PlantLoader;
  Image.Data[$17E0] := 27;
  AssertFalse(ApplyEmbeddedPalette(Image));
  SetLength(Image.Data, $17E0);
  AssertFalse(ApplyEmbeddedPalette(Image));
  AssertTrue(Image.Mode = amMode1);
end;

procedure TCPCPaletteTest.LiteralInks;
begin
  AssertTrue(ApplyBasicPalette('10 mode 2: ink 0,0: INK 1,&1A,2' + LineEnding +
    '20 LOAD "!Test.scr",&C000', 'TEST.SCR', Image));
  AssertEquals(0, Image.Inks[0]);
  AssertEquals(26, Image.Inks[1]);
  AssertTrue(Image.Mode = amMode2);
  AssertTrue(ApplyBasicPalette('10 LOAD "TEST.SCR":INK 1,15:RUN "X"', 'test.scr', Image));
  AssertEquals(15, Image.Inks[1]);
end;

procedure TCPCPaletteTest.DataLoop;
begin
  AssertTrue(ApplyBasicPalette(
    '  60 MODE 0:FOR n=0 TO 15:READ a:INK n,a:NEXT:BORDER 0:CALL &BCA7' + LineEnding +
    '  71 LOAD"!chimera.ecr"' + LineEnding +
    '  90 DATA 0,13,26,16,24,9,18,10' + LineEnding +
    ' 100 DATA 20,15,2,11,24,12,3,6', 'CHIMERA.ECR', Image));
  AssertTrue(Image.Mode = amMode0);
  AssertEquals(0, Image.Inks[0]);
  AssertEquals(13, Image.Inks[1]);
  AssertEquals(6, Image.Inks[15]);
end;

procedure TCPCPaletteTest.IgnoreOtherFiles;
begin
  AssertFalse(ApplyBasicPalette('10 INK 0,4:LOAD "OTHER.SCR"', 'TEST.SCR', Image));
  AssertFalse(ApplyBasicPalette('10 REM INK 0,4:LOAD "TEST.SCR"', 'TEST.SCR', Image));
  AssertFalse(ApplyBasicPalette('10 PRINT "X:INK 0,4":LOAD "TEST.SCR"', 'TEST.SCR', Image));
  AssertFalse(ApplyBasicPalette('10 INK 0,4:LOAD "TEST.SCR"+A$', 'TEST.SCR', Image));
  AssertEquals(DefaultInk[0], Image.Inks[0]);
end;

procedure TCPCPaletteTest.InvalidLoader;
begin
  AssertFalse(ApplyBasicPalette('MODE 2:INK 0,3:INK 1,27:LOAD "A"', 'A', Image));
  AssertFalse(ApplyBasicPalette('INK 16,0:LOAD "A"', 'A', Image));
  AssertFalse(ApplyBasicPalette('FOR i=0 TO 3:READ j:INK i,j:NEXT i:LOAD "A":DATA 1,2', 'A', Image));
  AssertTrue(Image.Mode = amMode1);
  AssertEquals(DefaultInk[0], Image.Inks[0]);
end;

// A headerless .PAL padded to two CP/M records, alongside a picture with
// embedded inks. Switching CP/M user must prevent a same-name match.
procedure TCPCPaletteTest.SourcePriority;
var
  DiskImage: TDSKImage;
  Spec: TDSKFormatSpecification;
  Dir, Data: TDSKSector;
  Picture: TCPMFile;
const
  Entry: AnsiString = 'TEST    PAL';
begin
  DiskImage := TDSKImage.Create;
  Spec := TDSKFormatSpecification.Create(0);
  Picture := TCPMFile.Create(nil);
  try
    DiskImage.Disk.Format(Spec);
    Dir := DiskImage.Disk.Side[0].Track[1].Sector[0];
    Data := DiskImage.Disk.Side[0].Track[1].Sector[4];
    FillChar(Dir.Data[0], 32, 0);
    Move(Entry[1], Dir.Data[1], 11);
    Dir.Data[15] := 2;
    Dir.Data[16] := 2;
    FillChar(Data.Data[0], 256, $54);
    Data.Data[0] := 0;
    Picture.FileName := 'test.scr';
    Picture.User := 0;
    PlantLoader;
    AssertEquals('TEST.PAL', FindCPCPalette(DiskImage.Disk, Picture, Image));
    AssertTrue(Image.Mode = amMode0);
    Picture.User := 1;
    AssertEquals('Embedded palette', FindCPCPalette(DiskImage.Disk, Picture, Image));
    AssertTrue(Image.Mode = amMode2);
  finally
    Picture.Free;
    Spec.Free;
    DiskImage.Free;
  end;
end;

procedure TCPCPaletteTest.AsciiLoader;
const
  Entry: AnsiString = 'LOADER  BAS';
  Listing: AnsiString = '10 MODE 0:INK 0,6:LOAD "!demo.scr"'#13#10#26;
var
  DiskImage: TDSKImage;
  Spec: TDSKFormatSpecification;
  Dir, Data: TDSKSector;
  Picture: TCPMFile;
begin
  DiskImage := TDSKImage.Create;
  Spec := TDSKFormatSpecification.Create(0);
  Picture := TCPMFile.Create(nil);
  try
    DiskImage.Disk.Format(Spec);
    Dir := DiskImage.Disk.Side[0].Track[1].Sector[0];
    Data := DiskImage.Disk.Side[0].Track[1].Sector[4];
    FillChar(Dir.Data[0], 32, 0);
    Move(Entry[1], Dir.Data[1], 11);
    Dir.Data[15] := 1;
    Dir.Data[16] := 2;
    Move(Listing[1], Data.Data[0], Length(Listing));
    Picture.FileName := 'DEMO.SCR';
    Picture.User := 1;
    AssertEquals('Firmware defaults', FindCPCPalette(DiskImage.Disk, Picture, Image));
    Picture.User := 0;
    AssertEquals('LOADER.BAS', FindCPCPalette(DiskImage.Disk, Picture, Image));
    AssertEquals(6, Image.Inks[0]);
    AssertTrue(Image.Mode = amMode0);
  finally
    Picture.Free;
    Spec.Free;
    DiskImage.Free;
  end;
end;

procedure TCPCPaletteTest.RenderAndReload;
var
  Bitmap: TBitmap;
  Clip: array[0..5] of byte;
begin
  FillChar(Clip, SizeOf(Clip), 0);
  Clip[0] := $80;
  Clip[2] := 8;
  Clip[4] := 1;
  AssertTrue(TAmstradScreen.LoadImage(Clip, Image));
  Image.Mode := amMode2;
  Image.Inks[1] := 6;
  Bitmap := TBitmap.Create;
  try
    TAmstradScreen.RenderImage(Image, Bitmap, 1);
    AssertEquals(clRed, Bitmap.Canvas.Pixels[0, 0]);
    TAmstradScreen.RenderImage(Image, Bitmap, 2);
    AssertEquals(clRed, Bitmap.Canvas.Pixels[1, 0]);
  finally
    Bitmap.Free;
  end;
  AssertTrue(TAmstradScreen.LoadImage(Clip, Image));
  AssertEquals(DefaultInk[1], Image.Inks[1]);
end;

initialization
  RegisterTest(TCPCPaletteTest);
end.
