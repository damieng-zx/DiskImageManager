unit CPCPaletteEditor;

{$MODE Delphi}

interface

uses
  Classes, Forms, Controls, StdCtrls, AmstradScreen;

type
  TCPCInkPreview = procedure(const Inks: TCPCInks) of object;

  TCPCPaletteEditor = class(TForm)
  private
    FInks: array[0..15] of TComboBox;
    FOriginal, FCurrent: TCPCInks;
    FOnPreview: TCPCInkPreview;
    procedure ChangeInk(Sender: TObject);
    procedure DrawInk(Control: TWinControl; Index: integer; ARect: TRect; State: TOwnerDrawState);
    procedure ResetClick(Sender: TObject);
    procedure SetInks(const Values: TCPCInks);
  public
    constructor CreateEditor(OwnerForm: TForm; const Image: TAmstradImage;
      const Original: TCPCInks; const Source: string; Preview: TCPCInkPreview);
  end;

implementation

uses
  SysUtils, Graphics, Types;

const
  InkNames: array[0..26] of string = (
    'Black', 'Blue', 'Bright blue', 'Red', 'Magenta', 'Mauve', 'Bright red',
    'Purple', 'Bright magenta', 'Green', 'Cyan', 'Sky blue', 'Yellow',
    'White', 'Pastel blue', 'Orange', 'Pink', 'Pastel magenta', 'Bright green',
    'Sea green', 'Bright cyan', 'Lime', 'Pastel green', 'Pastel cyan',
    'Bright yellow', 'Pastel yellow', 'Bright white'
  );

constructor TCPCPaletteEditor.CreateEditor(OwnerForm: TForm; const Image: TAmstradImage;
  const Original: TCPCInks; const Source: string; Preview: TCPCInkPreview);
const
  PenCount: array[TAmstradMode] of integer = (16, 4, 2);
var
  I, J, X, Y, Rows: integer;
  Box: TComboBox;
  B: TButton;

  procedure AddLabel(const Text: string; LeftPos, TopPos: integer);
  var
    L: TLabel;
  begin
    L := TLabel.Create(Self);
    L.Parent := Self;
    L.Caption := Text;
    L.SetBounds(Scale96ToForm(LeftPos), Scale96ToForm(TopPos), L.Width, L.Height);
  end;

  function AddButton(const Text: string; LeftPos: integer): TButton;
  begin
    Result := TButton.Create(Self);
    Result.Parent := Self;
    Result.Caption := Text;
    Result.SetBounds(Scale96ToForm(LeftPos), Scale96ToForm(Y), Scale96ToForm(92), Scale96ToForm(27));
  end;

begin
  inherited CreateNew(OwnerForm);
  FOriginal := Original;
  FOnPreview := Preview;
  BorderStyle := bsDialog;
  Position := poOwnerFormCenter;
  Caption := 'CPC palette';
  Rows := PenCount[Image.Mode] div 2;
  ClientWidth := Scale96ToForm(488);
  ClientHeight := Scale96ToForm(86 + Rows * 32);
  AddLabel(Format('Mode %d     |     %s', [Ord(Image.Mode), Source]), 14, 12);
  for I := 0 to PenCount[Image.Mode] - 1 do
  begin
    X := 14 + (I div Rows) * 236;
    Y := 38 + (I mod Rows) * 32;
    AddLabel('Pen ' + IntToStr(I), X, Y + 5);
    Box := TComboBox.Create(Self);
    Box.Parent := Self;
    Box.Style := csOwnerDrawFixed;
    Box.ItemHeight := Scale96ToForm(19);
    Box.DropDownCount := 14;
    Box.SetBounds(Scale96ToForm(X + 46), Scale96ToForm(Y), Scale96ToForm(178), Scale96ToForm(25));
    for J := 0 to High(InkNames) do
      Box.Items.Add(Format('%d  %s', [J, InkNames[J]]));
    Box.OnDrawItem := DrawInk;
    Box.Tag := I;
    Box.OnChange := ChangeInk;
    FInks[I] := Box;
  end;
  SetInks(Image.Inks);
  Y := 46 + Rows * 32;
  B := AddButton('&Defaults', 14);
  B.OnClick := ResetClick;
  B := AddButton('&Original', 112);
  B.Tag := 1;
  B.OnClick := ResetClick;
  B := AddButton('OK', 284);
  B.Default := True;
  B.ModalResult := mrOK;
  B := AddButton('Cancel', 382);
  B.Cancel := True;
  B.ModalResult := mrCancel;
end;

procedure TCPCPaletteEditor.DrawInk(Control: TWinControl; Index: integer;
  ARect: TRect; State: TOwnerDrawState);
var
  Box: TComboBox;
  Swatch: TRect;
  Background: TColor;
begin
  Box := TComboBox(Control);
  with Box.Canvas do
  begin
    FillRect(ARect);
    if Index < 0 then Exit;
    Background := Brush.Color;
    Swatch := ARect;
    InflateRect(Swatch, -Scale96ToForm(2), -Scale96ToForm(2));
    Swatch.Right := Swatch.Left + Scale96ToForm(22);
    Brush.Color := TAmstradScreen.InkColor(Index);
    FillRect(Swatch);
    Brush.Color := clGray;
    FrameRect(Swatch);
    Brush.Color := Background;
    TextOut(Swatch.Right + Scale96ToForm(6), ARect.Top +
      (ARect.Height - TextHeight('Ag')) div 2, Box.Items[Index]);
  end;
end;

procedure TCPCPaletteEditor.SetInks(const Values: TCPCInks);
var
  I: integer;
begin
  FCurrent := Values;
  for I := 0 to High(FInks) do
    if Assigned(FInks[I]) then FInks[I].ItemIndex := Values[I];
end;

procedure TCPCPaletteEditor.ChangeInk(Sender: TObject);
var
  Box: TComboBox;
begin
  Box := TComboBox(Sender);
  if Box.ItemIndex < 0 then Exit;
  FCurrent[Box.Tag] := Box.ItemIndex;
  FOnPreview(FCurrent);
end;

procedure TCPCPaletteEditor.ResetClick(Sender: TObject);
begin
  if TButton(Sender).Tag = 1 then SetInks(FOriginal)
  else SetInks(DefaultInk);
  FOnPreview(FCurrent);
end;

end.
