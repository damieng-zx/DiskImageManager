unit MSXScreenViewer;

{$MODE Delphi}

interface

uses Classes, SysUtils, Forms, Controls, ExtCtrls, StdCtrls, Graphics, Math,
  MSXScreen, Utils, DIMUtils;

type
  TMSXScreenViewer = class(TForm)
  private
    FScreen: TMSXScreen;
    FName: string;
    FZoom: TComboBox;
    FImage: TImage;
    procedure ZoomChanged(Sender: TObject);
    procedure SaveClick(Sender: TObject);
    procedure CloseViewer(Sender: TObject; var Action: TCloseAction);
  public
    constructor CreateScreen(const Image: TMSXScreen; const Name, DiskName: string);
  end;

implementation

constructor TMSXScreenViewer.CreateScreen(const Image: TMSXScreen; const Name, DiskName: string);
var
  Bar: TPanel;
  Save: TButton;
  Area: TScrollBox;
  Info: TLabel;
  I: integer;
begin
  inherited CreateNew(Application);
  FScreen := Image;
  FName := Name;
  Caption := Format('%s on %s - MSX SCREEN %d', [Name, DiskName, Image.Mode]);
  OnClose := CloseViewer;
  Position := poScreenCenter;
  Bar := TPanel.Create(Self);
  Bar.Parent := Self;
  Bar.Align := alTop;
  Bar.BevelOuter := bvNone;
  Bar.Height := Scale96ToForm(38);
  FZoom := TComboBox.Create(Self);
  FZoom.Parent := Bar;
  FZoom.Style := csDropDownList;
  FZoom.SetBounds(Scale96ToForm(8), Scale96ToForm(7), Scale96ToForm(76), Scale96ToForm(24));
  for I := 1 to 4 do FZoom.Items.Add(IntToStr(I) + 'x');
  FZoom.ItemIndex := 0;
  FZoom.OnChange := ZoomChanged;
  Info := TLabel.Create(Self);
  Info.Parent := Bar;
  Info.Left := Scale96ToForm(96);
  Info.Top := Scale96ToForm(10);
  Info.Caption := Format('SCREEN %d   %d x %d', [Image.Mode, Image.Width, Image.Height]);
  Save := TButton.Create(Self);
  Save.Parent := Bar;
  Save.Caption := 'Save...';
  Save.Align := alRight;
  Save.BorderSpacing.Around := Scale96ToForm(5);
  Save.Width := Scale96ToForm(80);
  Save.OnClick := SaveClick;
  Area := TScrollBox.Create(Self);
  Area.Parent := Self;
  Area.Align := alClient;
  Area.BorderStyle := TFormBorderStyle.bsNone;
  FImage := TImage.Create(Self);
  FImage.Parent := Area;
  FImage.AutoSize := True;
  ZoomChanged(nil);
end;

procedure TMSXScreenViewer.ZoomChanged(Sender: TObject);
var
  Zoom, ScaleX, ScaleY: integer;
begin
  // A 512-pixel mode has half-width pixels. Show every mode at a common
  // display width, but export the original pixel grid.
  Zoom := FZoom.ItemIndex + 1;
  ScaleX := Zoom * (512 div FScreen.Width);
  ScaleY := ScaleX;
  if FScreen.Width = 512 then ScaleY := 2 * ScaleX;
  FScreen.Render(FImage.Picture.Bitmap, ScaleX, ScaleY);
  ClientWidth := Min(FImage.Picture.Width, Screen.WorkAreaWidth - 48);
  ClientHeight := Min(FImage.Picture.Height + FZoom.Parent.Height, Screen.WorkAreaHeight - 80);
end;

procedure TMSXScreenViewer.SaveClick(Sender: TObject);
var
  Bitmap: TBitmap;
begin
  Bitmap := TBitmap.Create;
  try
    FScreen.Render(Bitmap, 1, 1);
    SaveBitmapWithDialog(Self, Bitmap, ChangeFileExt(SafeFileName(FName), '.png'));
  finally
    Bitmap.Free;
  end;
end;

procedure TMSXScreenViewer.CloseViewer(Sender: TObject; var Action: TCloseAction);
begin
  Action := caFree;
end;

end.
