unit MSXBasic;

{$MODE Delphi}

{ MSX BASIC disk SAVE files. See the MSX Wiki, Internal Structure Of BASIC
  listing. The saved links are memory addresses, not offsets in the file. }

interface

uses Classes, SysUtils, DIMUtils, FAT12FileSystem;

function DecodeMSXBasic(const Name: string; const Data: TDiskByteArray;
  Platform: TFAT12Platform; const Font: string; out Listing: string): boolean;

implementation

const
  Tokens: array[$81..$FC] of string = (
    'END','FOR','NEXT','DATA','INPUT','DIM','READ','LET','GOTO','RUN','IF','RESTORE','GOSUB','RETURN','REM',
    'STOP','PRINT','CLEAR','LIST','NEW','ON','WAIT','DEF','POKE','CONT','CSAVE','CLOAD','OUT','LPRINT','LLIST','CLS',
    'WIDTH','ELSE','TRON','TROFF','SWAP','ERASE','ERROR','RESUME','DELETE','AUTO','RENUM','DEFSTR','DEFINT','DEFSNG','DEFDBL','LINE',
    'OPEN','FIELD','GET','PUT','CLOSE','LOAD','MERGE','FILES','LSET','RSET','SAVE','LFILES','CIRCLE','COLOR','DRAW','PAINT',
    'BEEP','PLAY','PSET','PRESET','SOUND','SCREEN','VPOKE','SPRITE','VDP','BASE','CALL','TIME','KEY','MAX','MOTOR','BLOAD',
    'BSAVE','DSKO$','SET','NAME','KILL','IPL','COPY','CMD','LOCATE','TO','THEN','TAB(','STEP','USR','FN','SPC(',
    'NOT','ERL','ERR','STRING$','USING','INSTR','''','VARPTR','CSRLIN','ATTR$','DSKI$','OFF','INKEY$','POINT','>','=',
    '<','+','-','*','/','^','AND','OR','XOR','EQV','IMP','MOD','\');
  Functions: array[$81..$B0] of string = (
    'LEFT$','RIGHT$','MID$','SGN','INT','ABS','SQR','RND','SIN','LOG','EXP','COS','TAN','ATN','FRE',
    'INP','POS','LEN','STR$','VAL','ASC','CHR$','PEEK','VPEEK','SPACE$','OCT$','HEX$','LPOS','BIN$','CINT','CSNG',
    'CDBL','FIX','STICK','STRIG','PDL','PAD','DSKF','FPOS','CVI','CVS','CVD','EOF','LOC','LOF','MKI$','MKS$','MKD$');

function Escape(C: byte): string;
begin
  case C of
    9: Result := '\tab ';
    92, 123, 125: Result := '\' + Chr(C);
    0..8, 10..31, 127..255: Result := '\''' + IntToHex(C, 2);
    else Result := Chr(C);
  end;
end;

function Keyword(const Word: string): string;
begin
  if Word[1] in ['A'..'Z', 'a'..'z'] then
    Result := '{\cf2\b ' + Word + '}'
  else
    Result := Escape(Ord(Word[1]));
end;

// Keep decimal digits as text to avoid losing double precision or picking
// up the host's decimal separator.
function Decimal(const Data: TDiskByteArray; Start, Count: integer): string;
var
  I, E, N: integer;
  Digits, Suffix: string;
begin
  Result := '';
  if Count = 4 then Suffix := '!' else Suffix := '#';
  if Data[Start] = 0 then exit('0' + Suffix);
  E := (Data[Start] and $7F) - 65;
  Digits := '';
  for I := Start + 1 to Start + Count - 1 do
  begin
    N := Data[I];
    if (N shr 4 > 9) or (N and 15 > 9) then exit;
    Digits := Digits + Chr(48 + (N shr 4)) + Chr(48 + (N and 15));
  end;
  while (Length(Digits) > 1) and (Digits[Length(Digits)] = '0') do
    SetLength(Digits, Length(Digits) - 1);
  if (E < -3) or (E >= (Count - 1) * 2) then
  begin
    if Length(Digits) > 1 then Insert('.', Digits, 2);
    if Count = 4 then Suffix := 'E' else Suffix := 'D';
    Suffix := Suffix + IntToStr(E);
  end
  else if E < 0 then Digits := '0.' + StringOfChar('0', -1 - E) + Digits
  else if E + 1 < Length(Digits) then Insert('.', Digits, E + 2)
  else Digits := Digits + StringOfChar('0', E + 1 - Length(Digits));
  Result := Digits + Suffix;
  if Data[Start] >= $80 then Result := '-' + Result;
end;

function ReadNumber(const Data: TDiskByteArray; var P: integer; Code: byte): string;
var
  Count, Value: integer;
begin
  Result := '';
  case Code of
    $11..$1A: exit(IntToStr(Code - $11));
    $0F: Count := 1;
    $0B, $0C, $0E, $1C: Count := 2;
    $1D: Count := 4;
    $1F: Count := 8;
    else exit;
  end;
  if P + Count > Length(Data) then exit;
  if Count = 1 then Result := IntToStr(Data[P])
  else if Count = 2 then
  begin
    Value := ReadWordLE(Data, P);
    case Code of
      $0B: begin
        repeat
          Result := Chr(48 + Value mod 8) + Result;
          Value := Value div 8;
        until Value = 0;
        Result := '&O' + Result;
      end;
      $0C: Result := '&H' + IntToHex(Value, 1);
      $0E: Result := IntToStr(Value);
      $1C: Result := IntToStr(SmallInt(Value));
    end;
  end
  else Result := Decimal(Data, P, Count);
  Inc(P, Count);
end;

function ReadLine(const Data: TDiskByteArray; var P: integer; out Line: string): boolean;
var
  Quoted, Comment, Literal: boolean;
  C: byte;
  Start: integer;
  Number: string;
begin
  Result := False;
  Line := '';
  Start := P;
  Quoted := False;
  Comment := False;
  Literal := False;
  while (P < Length(Data)) and (P - Start < 1024) do
  begin
    C := Data[P];
    Inc(P);
    if C = 0 then
    begin
      if Quoted or Comment then Line := Line + '}';
      exit(True);
    end;
    if Comment then Line := Line + Escape(C)
    else if C = 34 then
    begin
      if Quoted then Line := Line + '"}' else Line := Line + '{\cf3 "';
      Quoted := not Quoted;
    end
    else if Quoted then Line := Line + Escape(C)
    else if C = Ord(':') then
    begin
      Literal := False;
      // ELSE and the apostrophe comment have implicit separators.
      if (P < Length(Data)) and (Data[P] = $A1) then continue;
      if (P + 1 < Length(Data)) and (Data[P] = $8F) and (Data[P + 1] = $E6) then
      begin
        Inc(P, 2);
        Comment := True;
        Line := Line + '{\cf4 ''';
      end
      else Line := Line + ':';
    end
    else if Literal or (C in [32..127, 9]) then Line := Line + Escape(C)
    else if C = $FF then
    begin
      if (P >= Length(Data)) or not (Data[P] in [$81..$B0]) then exit;
      Line := Line + Keyword(Functions[Data[P]]);
      Inc(P);
    end
    else if C in [$81..$FC] then
    begin
      Line := Line + Keyword(Tokens[C]);
      Literal := C = $84;
      Comment := C in [$8F, $E6];
      if Comment then Line := Line + '{\cf4 ';
    end
    else
    begin
      Number := ReadNumber(Data, P, C);
      if Number = '' then exit;
      Line := Line + Number;
    end;
  end;
end;

function DecodeMSXBasic(const Name: string; const Data: TDiskByteArray;
  Platform: TFAT12Platform; const Font: string; out Listing: string): boolean;
var
  P, Last, Num, Link, Start, I: integer;
  Tokenised, Ended, StandardLinks: boolean;
  Line, Ext: string;
  Lines: TStringList;
begin
  Result := False;
  Listing := '';
  Ext := UpperCase(ExtractFileExt(Name));
  if ((Ext <> '.BAS') and (Ext <> '.LDR')) or (Length(Data) < 3) or
    (Length(Data) > 65536) then exit;
  Tokenised := Data[0] = $FF;
  if Tokenised then P := 1 else P := 0;
  if not Tokenised and (Ext <> '.BAS') then exit;
  Last := -1;
  Ended := False;
  StandardLinks := True;
  Lines := TStringList.Create;
  try
    Lines.LineBreak := '\par ';
    while P < Length(Data) do
    begin
      if Tokenised then
      begin
        if P + 2 > Length(Data) then exit;
        Link := ReadWordLE(Data, P);
        Inc(P, 2);
        if Link = 0 then
        begin
          Ended := True;
          break;
        end;
        if P + 2 > Length(Data) then exit;
        Num := ReadWordLE(Data, P);
        Inc(P, 2);
        if not ReadLine(Data, P, Line) then exit;
        // A standard MSX SAVE starts at &H8001. Other BASIC dialects
        // also start with FF, so require MSX links on unidentified media.
        if Link <> $8000 + P then StandardLinks := False;
      end
      else
      begin
        if Data[P] = $1A then break;
        if Data[P] in [10, 13] then
        begin
          Inc(P);
          continue;
        end;
        Num := 0;
        Start := P;
        while (P < Length(Data)) and (Data[P] in [48..57]) do
        begin
          Num := Num * 10 + Data[P] - 48;
          if Num > 65529 then exit;
          Inc(P);
        end;
        if Start = P then exit;
        if (P < Length(Data)) and (Data[P] = 32) then Inc(P);
        Line := '';
        while (P < Length(Data)) and not (Data[P] in [10, 13, $1A]) do
        begin
          if (P - Start > 1024) or ((Data[P] < 32) and (Data[P] <> 9)) then exit;
          Line := Line + Escape(Data[P]);
          Inc(P);
        end;
      end;
      if (Num <= Last) or (Num > 65529) then exit;
      Lines.Add('{\cf1 ' + IntToStr(Num) + '} ' + Line);
      Last := Num;
    end;
    if (Lines.Count = 0) or (Tokenised and not Ended) then exit;
    if Tokenised and (Platform <> fpMSXDOS) and not StandardLinks then exit;
    if not Tokenised and (Platform in [fpMSDOS, fpAtariST]) then exit;
    for I := P to High(Data) do
      if not (Data[I] in [0, $1A, 10, 13, 32]) then exit;
    Listing := '{\rtf1\ansi\deff0{\fonttbl{\f0\fmodern ' + Font + ';}}' +
      '{\colortbl;\red112\green112\blue112;\red0\green0\blue170;' +
      '\red170\green0\blue0;\red0\green128\blue0;}\f0\fs26 ' + Lines.Text + '}';
    Result := True;
  finally
    Lines.Free;
  end;
end;

end.
