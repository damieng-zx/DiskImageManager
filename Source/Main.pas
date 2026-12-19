unit Main;

{$MODE Delphi}

{
  Disk Image Manager -  Main window

  Copyright (c) Damien Guard. All rights reserved.
  Licensed under the Apache License, Version 2.0 (the "License");
  you may not use this file except in compliance with the License.
  You may obtain a copy of the License at http://www.apache.org/licenses/LICENSE-2.0
}

interface

uses
  DiskMap, DskImage, DIMUtils, Utils, NavigationHistory, About, Options, SectorProperties,
  TrackProperties, Settings, FileSystem, MGTFileSystem, OpusFileSystem, FAT12FileSystem, ListViewPresenter,
  Comparers, FileViewer, SinclairBasic, ZXScreenViewer, SpectrumScreen,
  CPCScreenViewer, AmstradScreen, MSXScreenViewer, MSXScreen, MSXBasic,
  ShellDragDrop, DiskArchive, DataViewer, TapeImage,
  Classes, Graphics, SysUtils, Forms, Dialogs, Menus,
  ComCtrls, ExtCtrls, Controls, Contnrs,
  Clipbrd, StdCtrls, FileUtil, StrUtils, LazFileUtils, LConvEncoding, CommCtrl;

type
  { TfrmMain }

  TfrmMain = class(TForm)
    itmCopyDetailsClipboard1: TMenuItem;
    itmCopySep1: TMenuItem;
    itmOpenRecent: TMenuItem;
    itmSaveAllFiles: TMenuItem;
    itmSaveAllFilesTo: TMenuItem;
    itmSaveAllFilesWithHeadersTo: TMenuItem;
    itmSaveAllFilesWithoutHeadersTo: TMenuItem;
    itmTrackProperties: TMenuItem;
    itmTrackUnformat: TMenuItem;
    memo: TMemo;
    itmSaveFile: TMenuItem;
    itmSaveSelectedFiles: TMenuItem;
    itmCopyMapToClipboard: TMenuItem;
    itmToolbar: TMenuItem;
    itemSaveFileWithHeader: TMenuItem;
    itmSaveFileWithoutHeader: TMenuItem;
    itmSaveSelectedWithHeader: TMenuItem;
    itmSaveSelectedWithoutHeader: TMenuItem;
    itmFileSector: TMenuItem;
    itmRenameFile: TMenuItem;
    itmDeleteFATFile: TMenuItem;
    itmSaveHeaderlessFile: TMenuItem;
    itmSaveSelectedHeaderlessFiles: TMenuItem;
    itmExportTape: TMenuItem;
    dlgSaveTape: TSaveDialog;
    itmCollapseAll: TMenuItem;
    itmExpandAll: TMenuItem;
    itmCollapseChildren: TMenuItem;
    itmExpandChildren: TMenuItem;
    itmCloseAllExcept: TMenuItem;
    itmCloseAllExceptModified: TMenuItem;
    itmCloseAllExceptCopyProtected: TMenuItem;
    itmCloseAllExceptV5: TMenuItem;
    itmCloseAllExceptCPC: TMenuItem;
    itmCloseAllExceptZXPlus3: TMenuItem;
    itmCloseAllExceptBootSectors: TMenuItem;
    itmCloseAllExceptDoubleSided: TMenuItem;
    itmCloseAllExceptFDCError: TMenuItem;
    itmViewFile: TMenuItem;
    itmViewHex: TMenuItem;
    mnuMain: TMainMenu;
    itmDisk: TMenuItem;
    itmOpen: TMenuItem;
    itmNew: TMenuItem;
    N1: TMenuItem;
    itmSaveCopyAs: TMenuItem;
    N2: TMenuItem;
    itmExit: TMenuItem;
    itmView: TMenuItem;
    itmHelp: TMenuItem;
    itmAbout: TMenuItem;
    dlgOpen: TOpenDialog;
    N8: TMenuItem;
    pnlMemo: TPanel;
    pnlLeft: TPanel;
    dlgSaveBinary: TSaveDialog;
    dlgSelectDirectory: TSelectDirectoryDialog;
    popFileSystem: TPopupMenu;
    popTrack: TPopupMenu;
    Separator1: TMenuItem;
    itmCopySep: TMenuItem;
    Separator2: TMenuItem;
    Separator3: TMenuItem;
    Separator4: TMenuItem;
    Separator5: TMenuItem;
    splVertical: TSplitter;
    statusBar: TStatusBar;
    pnlRight: TPanel;
    pnlListLabel: TPanel;
    toolbar: TToolBar;
    tbnNew: TToolButton;
    tbnOpen: TToolButton;
    tbnSave: TToolButton;
    ToolButton2: TToolButton;
    ToolButton4: TToolButton;
    tbnCopy: TToolButton;
    tbnFind: TToolButton;
    tbnCloseAll: TToolButton;
    tbnBack: TToolButton;
    tbnForward: TToolButton;
    tbnNavSep: TToolButton;
    itmNavigate: TMenuItem;
    itmBack: TMenuItem;
    itmForward: TMenuItem;
    tvwMain: TTreeView;
    lvwMain: TListView;
    imlSmall: TImageList;
    pnlTreeLabel: TPanel;
    N4: TMenuItem;
    itmClose: TMenuItem;
    itmOptions: TMenuItem;
    DiskMap: TSpinDiskMap;
    itmCloseAll: TMenuItem;
    dlgSave: TSaveDialog;
    popDiskMap: TPopupMenu;
    itmSaveMapAs: TMenuItem;
    dlgSaveMap: TSaveDialog;
    itmDarkBlankSectorsPop: TMenuItem;
    itmStatusBar: TMenuItem;
    N3: TMenuItem;
    N5: TMenuItem;
    itmDarkUnusedSectors: TMenuItem;
    itmSave: TMenuItem;
    popSector: TPopupMenu;
    itmSectorResetFDC: TMenuItem;
    itmSectorBlankData: TMenuItem;
    itmSectorUnformat: TMenuItem;
    N6: TMenuItem;
    itmSectorProperties: TMenuItem;
    itmEdit: TMenuItem;
    itmEditCopy: TMenuItem;
    itmEditSelectAll: TMenuItem;
    popListItem: TPopupMenu;
    popDiskImage: TPopupMenu;
    itmDiskClose: TMenuItem;
    itmDiskCloseSep: TMenuItem;
    itmDiskCopyPath: TMenuItem;
    itmCopyDetailsClipboard: TMenuItem;
    N7: TMenuItem;
    itmFind: TMenuItem;
    itmFindNext: TMenuItem;
    dlgFind: TFindDialog;
    procedure itmCloseAllExceptClick(Sender: TObject);
    procedure itmCloseAllExceptCopyProtectedClick(Sender: TObject);
    procedure itmCollapseAllClick(Sender: TObject);
    procedure itmCollapseChildrenClick(Sender: TObject);
    procedure itmCopyMapToClipboardClick(Sender: TObject);
    procedure itmDiskCopyPathClick(Sender: TObject);
    procedure itmExpandAllClick(Sender: TObject);
    procedure itmExpandChildrenClick(Sender: TObject);
    procedure itmFileSectorClick(Sender: TObject);
    procedure itmOpenClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure itmOpenRecentClick(Sender: TObject);
    procedure itmRenameFileClick(Sender: TObject);
    procedure itmDeleteFATFileClick(Sender: TObject);
    procedure itmSaveAllFilesToClick(Sender: TObject);
    procedure itmSaveAllFilesWithHeadersToClick(Sender: TObject);
    procedure itmSaveAllFilesWithoutHeadersToClick(Sender: TObject);
    procedure itmSaveFileWithHeaderAsClick(Sender: TObject);
    procedure itmSaveSelectedFilesToClick(Sender: TObject);
    procedure itmSaveFileAsClick(Sender: TObject);
    procedure itmSaveSelectedFilesWithHeadersToClick(Sender: TObject);
    procedure itmToolbarClick(Sender: TObject);
    procedure itmTrackPropertiesClick(Sender: TObject);
    procedure itmTrackUnformatClick(Sender: TObject);
    procedure ShowFile(Sender: TObject);
    procedure itmViewHexClick(Sender: TObject);
    procedure itmExportTapeClick(Sender: TObject);
    // The selected files, in the order listed, that a Spectrum tape can hold
    function SelectedTapeFiles: TList;
    // Each shows a file in the viewer made for what it holds, if there is one
    function ShowCPMFile(DiskFile: TCPMFile; const DiskName: string): boolean;
    function ShowMGTFile(DiskFile: TMGTFile; const DiskName: string): boolean;
    function ShowOpusFile(DiskFile: TOpusFile; const DiskName: string): boolean;
    procedure lvwMainCompare(Sender: TObject; Item1, Item2: TListItem;
      Data: integer; var Compare: integer);
    procedure MenuItem1Click(Sender: TObject);
    procedure popFileSystemPopup(Sender: TObject);
    procedure popListItemPopup(Sender: TObject);
    procedure tvwMainChange(Sender: TObject; Node: TTreeNode);
    procedure DiskMapSectorClick(Sender: TObject; Sector: TDSKSector);
    procedure DiskMapTrackClick(Sender: TObject; Track: TDSKTrack);
    procedure itmAboutClick(Sender: TObject);
    procedure itmCloseClick(Sender: TObject);
    procedure itmExitClick(Sender: TObject);
    procedure itmOptionsClick(Sender: TObject);
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
    procedure itmCloseAllClick(Sender: TObject);
    procedure itmSaveCopyAsClick(Sender: TObject);
    procedure itmSaveMapAsClick(Sender: TObject);
    procedure itmDarkBlankSectorsPopClick(Sender: TObject);
    procedure popDiskMapPopup(Sender: TObject);
    procedure itmNewClick(Sender: TObject);
    procedure itmDarkUnusedSectorsClick(Sender: TObject);
    procedure itmStatusBarClick(Sender: TObject);
    procedure itmSaveClick(Sender: TObject);
    procedure itmSectorResetFDCClick(Sender: TObject);
    procedure itmSectorBlankDataClick(Sender: TObject);
    procedure itmSectorUnformatClick(Sender: TObject);
    procedure itmSectorPropertiesClick(Sender: TObject);
    procedure itmEditCopyClick(Sender: TObject);
    procedure itmEditSelectAllClick(Sender: TObject);
    procedure itmFindClick(Sender: TObject);
    procedure dlgFindFind(Sender: TObject);
    procedure itmFindNextClick(Sender: TObject);
    procedure tvwMainDblClick(Sender: TObject);
    procedure tvwMainMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: integer);
    procedure tvwMainMouseMove(Sender: TObject; Shift: TShiftState; X, Y: integer);
    procedure tvwMainMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: integer);
    procedure lvwMainMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: integer);
    procedure lvwMainMouseMove(Sender: TObject; Shift: TShiftState; X, Y: integer);
    procedure lvwMainMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: integer);
    procedure itmBackClick(Sender: TObject);
    procedure itmForwardClick(Sender: TObject);
    procedure lvwMainSelectItem(Sender: TObject; Item: TListItem;
      Selected: boolean);
    procedure NavMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: integer);
    procedure FormDestroy(Sender: TObject);
  private
    NextNewFile: integer;
    FPresenter: TListViewPresenter;
    FNavHistory: TObjectList;
    FNavIndex: integer;
    FNavigating: boolean;
    // The tree reports a selection change by message rather than during the
    // assignment that made it, so a navigation that sets the selection has a
    // change still to come after it has finished. That one change is the
    // navigation's own and is not a new place to record.
    FNavChangePending: boolean;
    // Drag-out gesture: which control armed it on mouse-down, and from where, so
    // a move past the threshold can begin an Explorer-style file drag.
    FDragArmedTree: boolean;
    FDragArmedList: boolean;
    FDragStart: TPoint;
    function BuildNavLocation: TNavLocation;
    function ResolveNavLocation(Loc: TNavLocation): TTreeNode;
    function SameNavLocation(A, B: TNavLocation): boolean;
    procedure NavigateTo(Loc: TNavLocation);
    procedure GoBack;
    procedure GoForward;
    procedure UpdateNavButtons;
    procedure RecordNavLocation;
    procedure RestoreNavHistory;
    procedure SaveNavHistory;
    procedure ApplyMenuState;
    function AddTree(Parent: TTreeNode; Text: string; ImageIdx: integer;
      NodeObject: TObject): TTreeNode;
    function GetSelectedData(Sender: TObject; AClass: TClass): TObject;
    function GetSelectedSector(Sender: TObject): TDSKSector;
    function GetSelectedTrack(Sender: TObject): TDSKTrack;
    function GetTitle(Data: TTreeNode): string;
    function GetOwningImageNode(Node: TTreeNode): TTreeNode;
    function GetCurrentImage: TDSKImage;
    function IsDiskNode(Node: TTreeNode): boolean;
    procedure FreeNodeFileSystems(DiskNode: TTreeNode);
    function CloseImageNode(Node: TTreeNode; Buttons: TMsgDlgButtons): boolean;
    procedure DetachImageProperties(Image: TDSKImage);
    function FindTreeNodeFromData(Node: TTreeNode; Data: TObject): TTreeNode;

    procedure SaveExtractedFile(WithHeader: boolean);
    procedure SaveExtractedFilesToFolder(WithHeader: boolean; AllFiles: boolean);
    function DraggableImageFile(Node: TTreeNode; out FileName: string): boolean;
    procedure StartTreeFileDrag;
    procedure StartListFileDrag;
    procedure OnApplicationDropFiles(Sender: TObject; const FileNames: array of string);
    procedure UpdateRecentFilesMenu;
  public
    Settings: TSettings;

    procedure AddWorkspaceImage(Image: TDSKImage; Expand: boolean = True);
    procedure CloseImage(Image: TDSKImage);
    procedure LoadFiles(FileNames: array of string);
    function SaveImage(Image: TDSKImage): boolean;
    function SaveImageAs(Image: TDSKImage; Copy: boolean; NewName: string): boolean;
    procedure SetTrackSectors(Track: TDSKTrack; NewSectors: byte);
    procedure AnalyseMap(Side: TDSKSide);
    procedure RefreshList;
    procedure RefreshStrings(Disk: TDSKDisk);
    procedure UpdateMenus;

    function CloseAll(AllowCancel: boolean): boolean;
    function ConfirmChange(Action: string; Upon: string): boolean;
    function LoadImage(FileName: TFileName; Expand: boolean = True): boolean;
    function LoadZip(FileName: TFileName; Expand: boolean): boolean;
    function GetNextNewFile: integer;
  end;

const
  TAB = #9;
  CR = #13;
  LF = #10;
  CRLF = CR + LF;

var
  frmMain: TfrmMain;

function GetListViewAsText(ForListView: TListView): string;

implementation

{$R *.lfm}

uses New;

procedure TfrmMain.FormCreate(Sender: TObject);
var
  FileNames: TStringList;
  Idx: integer;
begin
  Settings := TSettings.Create(self);
  Settings.Load(Application.HasOption('c', 'clear'));
  FPresenter := TListViewPresenter.Create(lvwMain, Settings);

  // The library otherwise makes an input box a quarter of the monitor wide;
  // without that it keeps to its fixed width, scaled for the screen
  cInputQueryEditSizePercents := 0;

  NextNewFile := 0;
  Caption := Application.Title;
  itmAbout.Caption := 'About ' + Application.Title;
  itmDarkUnusedSectors.Checked := DiskMap.DarkBlankSectors;
  DiskMap.OnSectorClick := DiskMapSectorClick;
  DiskMap.OnTrackClick := DiskMapTrackClick;
  Application.AddOnDropFilesHandler(OnApplicationDropFiles);

  // Drag files out to other applications, like dragging from Explorer.
  // lvwMain's OnMouseDown is routed through NavMouseDown (below) so the same
  // control can both arm a drag (left button) and navigate history (x1/x2).
  tvwMain.OnMouseMove := tvwMainMouseMove;
  tvwMain.OnMouseUp := tvwMainMouseUp;
  lvwMain.OnMouseMove := lvwMainMouseMove;
  lvwMain.OnMouseUp := lvwMainMouseUp;

  // Navigation history (browser-style back/forward)
  FNavHistory := TObjectList.Create(True);
  FNavIndex := -1;
  FNavigating := False;
  FNavChangePending := False;
  lvwMain.OnSelectItem := lvwMainSelectItem;
  // Route physical mouse back/forward buttons from across the window
  OnMouseDown := NavMouseDown;
  lvwMain.OnMouseDown := NavMouseDown;
  DiskMap.OnMouseDown := NavMouseDown;
  memo.OnMouseDown := NavMouseDown;
  pnlRight.OnMouseDown := NavMouseDown;
  pnlLeft.OnMouseDown := NavMouseDown;

  FileNames := TStringList.Create();
  try
    for Idx := 1 to ParamCount do
      if (not ParamStr(Idx).StartsWith('--')) then
        FileNames.Add(ParamStr(Idx));
    LoadFiles(FileNames.ToStringArray());
  finally
    FileNames.Free;
  end;

  // The workspace (and any command-line files) are now loaded, so the tree
  // exists and stored history entries can be resolved back to nodes.
  RestoreNavHistory;
end;

procedure TfrmMain.FormDestroy(Sender: TObject);
begin
  FNavHistory.Free;
  // A plain TObject with no owner to collect it
  Settings.Free;
end;

procedure TfrmMain.LoadFiles(FileNames: array of string);
var
  FileName: string;
begin
  tvwMain.BeginUpdate;
  try
    for FileName in FileNames do
      if FileExistsUTF8(FileName) then
        if LoadImage(FileName) then
          Settings.AddRecentFile(FileName);
  finally
    tvwMain.EndUpdate;
  end;
  UpdateRecentFilesMenu;
  Settings.Save;
end;

procedure TfrmMain.itmOpenRecentClick(Sender: TObject);
var
  FileName: string;
  Idx: integer;
begin
  if Sender is TMenuItem then
  begin
    FileName := (Sender as TMenuItem).Caption;
    // The list is written and read as UTF-8, and LoadFiles tests it this way
    // too, so a path with anything outside the system code page in it was
    // reported missing here and then opened perfectly well from the dialog
    if FileExistsUTF8(FileName) then
      LoadFiles([FileName])
    else
    if MessageDlg('File does not exist',
      SysUtils.Format('Can not find file %s. Remove from recent list?', [FileName]),
      mtConfirmation, mbYesNo, 0) = mrYes then
    begin
      Idx := Settings.RecentFiles.IndexOf(FileName);
      // Deleting -1 is an error in its own right, and the caption is not
      // guaranteed to still be in the list by the time this is answered
      if Idx >= 0 then
        Settings.RecentFiles.Delete(Idx);
      UpdateRecentFilesMenu;
    end;
  end;
end;

procedure TfrmMain.itmDeleteFATFileClick(Sender: TObject);
var
  Item: TFAT12File;
begin
  if (lvwMain.Selected = nil) or (tvwMain.Selected = nil) or
    not (TObject(lvwMain.Selected.Data) is TFAT12File) or
    not (TObject(tvwMain.Selected.Data) is TFAT12FileSystem) then exit;
  Item := TFAT12File(lvwMain.Selected.Data);
  if MessageDlg('Delete file', Format('Delete %s from the disk image?', [Item.FileName]),
    mtConfirmation, [mbYes, mbNo], 0) <> mrYes then exit;
  try
    TFAT12FileSystem(tvwMain.Selected.Data).DeleteFile(Item);
    RefreshList;
  except
    on E: EConvertError do MessageDlg('Cannot delete file', E.Message, mtWarning, [mbOK], 0);
  end;
end;

procedure TfrmMain.itmRenameFileClick(Sender: TObject);
var
  DiskFile: TDiskFile;
  FileSystem: TObject;
  SystemName, Prompt, NewFileName: string;
  Renamed: boolean;
begin
  if (lvwMain.Selected = nil) or (lvwMain.Selected.Data = nil) or
    (tvwMain.Selected = nil) or (tvwMain.Selected.Data = nil) then
    Exit;

  DiskFile := TDiskFile(lvwMain.Selected.Data);
  FileSystem := TObject(tvwMain.Selected.Data);
  if (DiskFile.ClassType = TCPMFile) and (FileSystem.ClassType = TCPMFileSystem) then
  begin
    SystemName := 'CP/M';
    Prompt := 'New filename (NAME.EXT):';
  end
  else if (DiskFile.ClassType = TMGTFile) and
    (FileSystem.ClassType = TMGTFileSystem) then
  begin
    SystemName := 'MGT';
    Prompt := 'New filename (up to 10 characters):';
  end
  else if (DiskFile is TFAT12File) and (FileSystem is TFAT12FileSystem) then
  begin
    SystemName := 'FAT12';
    Prompt := 'New filename (NAME.EXT):';
  end
  else if (DiskFile.ClassType = TOpusFile) and
    (FileSystem.ClassType = TOpusFileSystem) then
  begin
    SystemName := 'Opus';
    Prompt := 'New filename (up to 10 characters):';
  end
  else
    Exit;

  if DiskFile is TFAT12File then
    NewFileName := TFAT12File(DiskFile).ShortName
  else
    NewFileName := DiskFile.FileName;
  if not InputQuery(SysUtils.Format('Rename %s file', [SystemName]), Prompt,
    NewFileName) then
    Exit;

  try
    if FileSystem is TCPMFileSystem then
      Renamed := TCPMFileSystem(FileSystem).RenameFile(TCPMFile(DiskFile), NewFileName)
    else if FileSystem is TFAT12FileSystem then
      Renamed := TFAT12FileSystem(FileSystem).RenameFile(TFAT12File(DiskFile), NewFileName)
    else if FileSystem is TMGTFileSystem then
      Renamed := TMGTFileSystem(FileSystem).RenameFile(TMGTFile(DiskFile), NewFileName)
    else
      Renamed := TOpusFileSystem(FileSystem).RenameFile(TOpusFile(DiskFile), NewFileName);
    if Renamed then
      RefreshList;
  except
    on E: EConvertError do
      MessageDlg(SysUtils.Format('Invalid %s filename', [SystemName]), E.Message,
        mtWarning, [mbOK], 0);
  end;
end;

procedure TfrmMain.itmSaveAllFilesToClick(Sender: TObject);
begin
  SaveExtractedFilesToFolder(True, True);
end;

procedure TfrmMain.itmSaveAllFilesWithHeadersToClick(Sender: TObject);
begin
  SaveExtractedFilesToFolder(True, True);
end;

procedure TfrmMain.itmSaveAllFilesWithoutHeadersToClick(Sender: TObject);
begin
  SaveExtractedFilesToFolder(False, True);
end;

procedure TfrmMain.itmSaveSelectedFilesWithHeadersToClick(Sender: TObject);
begin
  SaveExtractedFilesToFolder(True, False);
end;

procedure TfrmMain.itmToolbarClick(Sender: TObject);
begin
  toolbar.Visible := not itmToolbar.Checked;
  itmToolbar.Checked := toolbar.Visible;
end;

procedure TfrmMain.itmTrackPropertiesClick(Sender: TObject);
var
  Track: TDSKTrack;
begin
  Track := GetSelectedTrack(popTrack.PopupComponent);

  if Track <> nil then
    TfrmTrackProperties.Create(Self, Track);

  UpdateMenus;
end;

procedure TfrmMain.itmTrackUnformatClick(Sender: TObject);
var
  Track: TDSKTrack;
begin
  Track := GetSelectedTrack(popTrack.PopupComponent);

  if (Track <> nil) and (ConfirmChange('unformat', 'track')) then
  begin
    // Unformatting frees every sector on the track, so it goes the same way as
    // any other change to the count: the tree node for each one and any window
    // open on one are let go with them
    SetTrackSectors(Track, 0);
    Track.MarkChanged;
  end;

  RefreshList;
  UpdateMenus;
end;

procedure TfrmMain.lvwMainCompare(Sender: TObject; Item1, Item2: TListItem;
  Data: integer; var Compare: integer);
begin
  Compare := CompareItems(Item1, Item2, lvwMain);
end;

procedure TfrmMain.MenuItem1Click(Sender: TObject);
begin

end;

procedure TfrmMain.popFileSystemPopup(Sender: TObject);
var
  AllHeaderlessFilesSelected: boolean;
  ListItem: TListItem;
begin
  AllHeaderlessFilesSelected := True;
  for ListItem in lvwMain.Items do
    // Info rows carry no file object, and reading a class off one is reading it
    // off nothing. The list popup checks this; this one did not.
    if (ListItem.Data <> nil) and
      (TObject(ListItem.Data) is TDiskFile) and
      TDiskFile(ListItem.Data).HasHeader then
    begin
      AllHeaderlessFilesSelected := False;
      Break;
    end;

  itmSaveAllFiles.Visible := not AllHeaderlessFilesSelected;
  itmSaveAllFilesTo.Visible := AllHeaderlessFilesSelected;
end;

procedure TfrmMain.itmSaveSelectedFilesToClick(Sender: TObject);
begin
  SaveExtractedFilesToFolder(False, False);
end;

procedure TfrmMain.SaveExtractedFilesToFolder(WithHeader: boolean; AllFiles: boolean);
var
  SaveCount, SkipCount: integer;
  ListItem: TListItem;
  Folder, Target: string;
  Stream: TStream;
  DiskFile: TDiskFile;
  Data: TDiskByteArray;
  // Whether to overwrite without asking again, and whether to stop asking at all
  OverwriteAll, SkipAll, Cancelled: boolean;
begin
  if Settings.LastSaveFolder <> '' then
    dlgSelectDirectory.InitialDir := Settings.LastSaveFolder;
  if not dlgSelectDirectory.Execute then exit;
  Settings.LastSaveFolder := dlgSelectDirectory.FileName;

  SaveCount := 0;
  SkipCount := 0;
  OverwriteAll := False;
  SkipAll := False;
  Cancelled := False;
  Folder := IncludeTrailingPathDelimiter(dlgSelectDirectory.FileName);
  for ListItem in lvwMain.Items do
  begin
    if Cancelled then Break;
    // Info rows carry no Data, so there is nothing to take a file from
    if (AllFiles or ListItem.Selected) and (ListItem.Data <> nil) and
      (TObject(ListItem.Data) is TDiskFile) then
    begin
      DiskFile := TDiskFile(ListItem.Data);
      // A name off the disk is eleven bytes of anything printable, so it can
      // hold path separators and climb out of the folder the user picked
      Target := Folder + SafeFileName(DiskFile.FileName);

      if FileExists(Target) and not OverwriteAll then
      begin
        if SkipAll then
        begin
          Inc(SkipCount);
          Continue;
        end;
        case MessageDlg('File exists',
          SysUtils.Format('%s already exists. Replace it?', [ExtractFileName(Target)]),
          mtConfirmation, [mbYes, mbNo, mbYesToAll, mbNoToAll, mbCancel], 0) of
          mrYesToAll: OverwriteAll := True;
          mrNoToAll:
          begin
            SkipAll := True;
            Inc(SkipCount);
            Continue;
          end;
          mrNo:
          begin
            Inc(SkipCount);
            Continue;
          end;
          mrCancel:
          begin
            Cancelled := True;
            Break;
          end;
        end;
      end;

      Stream := TFileStream.Create(Target, fmCreate);
      try
        Data := DiskFile.GetData(WithHeader);
        if Length(Data) > 0 then
          Stream.WriteBuffer(Pointer(Data)^, Length(Data));
      finally
        Stream.Free;
      end;
      Inc(SaveCount);
    end;
  end;

  if SkipCount > 0 then
    statusBar.SimpleText := Format('%d files saved to %s, %d skipped',
      [SaveCount, dlgSelectDirectory.FileName, SkipCount])
  else
    statusBar.SimpleText := Format('%d files saved to %s',
      [SaveCount, dlgSelectDirectory.FileName]);
end;

procedure TfrmMain.itmSaveFileWithHeaderAsClick(Sender: TObject);
begin
  SaveExtractedFile(True);
end;

procedure TfrmMain.itmSaveFileAsClick(Sender: TObject);
begin
  SaveExtractedFile(False);
end;

procedure TfrmMain.SaveExtractedFile(WithHeader: boolean);
var
  DiskFile: TDiskFile;
  Data: TDiskByteArray;
  Stream: TStream;
begin
  if (lvwMain.Selected = nil) or (lvwMain.Selected.Data = nil) or
    not (TObject(lvwMain.Selected.Data) is TDiskFile) then
    exit;

  DiskFile := TDiskFile(lvwMain.Selected.Data);

  // The dialog will not take a name with a path separator or a wildcard in it,
  // and a disk can hold one
  dlgSaveBinary.FileName := SafeFileName(DiskFile.FileName);
  if Settings.LastSaveFolder <> '' then
    dlgSaveBinary.InitialDir := Settings.LastSaveFolder;
  if not dlgSaveBinary.Execute then exit;
  Settings.LastSaveFolder := ExtractFilePath(dlgSaveBinary.FileName);

  Stream := TFileStream.Create(dlgSaveBinary.FileName, fmCreate);
  try
    Data := DiskFile.GetData(WithHeader);
    if Length(Data) > 0 then
      Stream.WriteBuffer(Pointer(Data)^, Length(Data));
  finally
    Stream.Free;
  end;

  statusBar.SimpleText := Format('File %s saved as %s',
    [DiskFile.FileName, dlgSaveBinary.FileName]);
end;

procedure TfrmMain.popListItemPopup(Sender: TObject);
var
  DiskFile: TDiskFile;
  AllHeaderlessFilesSelected: boolean;
  ListItem: TListItem;
  DataSelect: TObject;
  TapeFiles: TList;
begin
  itmSaveFile.Visible := False;
  itmSaveHeaderlessFile.Visible := False;
  itmRenameFile.Visible := False;
  itmDeleteFATFile.Visible := False;
  itmViewHex.Visible := False;

  if (lvwMain.SelCount = 1) and (lvwMain.Selected.Data <> nil) and
    (TObject(lvwMain.Selected.Data) is TDiskFile) then
  begin
    DiskFile := TDiskFile((lvwMain.Selected).Data);
    // Every file system can rename
    itmRenameFile.Visible := True;
    itmDeleteFATFile.Visible := DiskFile is TFAT12File;
    itmViewHex.Visible := True;
    itmSaveFile.Visible := DiskFile.HasHeader;
    itmSaveFile.Caption := Format('Save %s', [DiskFile.FileName]);

    itmSaveHeaderlessFile.Visible := not DiskFile.HasHeader;
    itmSaveHeaderlessFile.Caption := Format('Save %s as...', [DiskFile.FileName]);
  end;

  // In the case of multiple files selected we need to know if any have headers
  AllHeaderlessFilesSelected := True;
  for ListItem in lvwMain.Items do
    if (ListItem.Selected) and (ListItem.Data <> nil) then
    begin
      DataSelect := TObject(ListItem.Data);
      if (DataSelect is TDiskFile) and
        TDiskFile(ListItem.Data).HasHeader then
      begin
        AllHeaderlessFilesSelected := False;
        Break;
      end;
    end;

  itmSaveSelectedFiles.Visible := not AllHeaderlessFilesSelected;
  itmSaveSelectedFiles.Caption := Format('Save %d selected files', [lvwMain.SelCount]);

  itmSaveSelectedHeaderlessFiles.Visible := AllHeaderlessFilesSelected;
  itmSaveSelectedHeaderlessFiles.Caption :=
    Format('Save %d selected files to...', [lvwMain.SelCount]);

  TapeFiles := SelectedTapeFiles;
  try
    itmExportTape.Visible := TapeFiles.Count > 0;
    if TapeFiles.Count = 1 then
      itmExportTape.Caption :=
        Format('Export %s to TAP...', [TDiskFile(TapeFiles[0]).FileName])
    else
      itmExportTape.Caption := Format('Export %d files to TAP...', [TapeFiles.Count]);
  finally
    TapeFiles.Free;
  end;
end;

function TfrmMain.SelectedTapeFiles: TList;
var
  ListItem: TListItem;
  Tape: TTapeFile;
begin
  Result := TList.Create;
  for ListItem in lvwMain.Items do
    if ListItem.Selected and (ListItem.Data <> nil) and
      (TObject(ListItem.Data) is TDiskFile) and
      CanSaveToTape(TDiskFile(ListItem.Data), Tape) then
      Result.Add(ListItem.Data);
end;

procedure TfrmMain.itmExportTapeClick(Sender: TObject);
var
  Files: TList;
  Tape: TTapeFile;
  Stream: TMemoryStream;
  Image: TDSKImage;
  Suggested, Exported: string;
  Idx, LeftOut: integer;
begin
  Image := GetCurrentImage;
  Files := SelectedTapeFiles;
  try
    if (Files.Count = 0) or (Image = nil) then exit;
    LeftOut := lvwMain.SelCount - Files.Count;

    // One file names the tape after itself, several after their disk
    if Files.Count = 1 then
    begin
      Suggested := TDiskFile(Files[0]).FileName;
      if TObject(Files[0]) is TCPMFile then
        Suggested := ChangeFileExt(Suggested, '');
      Suggested := SafeFileName(Suggested);
    end
    else
    begin
      Suggested := Image.UnpackedName;
      if Suggested = '' then
        Suggested := Image.FileName;
      Suggested := ChangeFileExt(ExtractFileName(Suggested), '');
    end;
    dlgSaveTape.FileName := Suggested + '.tap';
    if Settings.LastSaveFolder <> '' then
      dlgSaveTape.InitialDir := Settings.LastSaveFolder;
    if not dlgSaveTape.Execute then exit;
    Settings.LastSaveFolder := ExtractFilePath(dlgSaveTape.FileName);

    // Read every file before writing, so a failure leaves no half-made tape
    Stream := TMemoryStream.Create;
    try
      for Idx := 0 to Files.Count - 1 do
        if CanSaveToTape(TDiskFile(Files[Idx]), Tape) then
          WriteTapeFile(Stream, Tape);
      Stream.SaveToFile(dlgSaveTape.FileName);
    finally
      Stream.Free;
    end;

    if Files.Count = 1 then
      Exported := TDiskFile(Files[0]).FileName
    else
      Exported := Format('%d files', [Files.Count]);
    Exported := Format('%s exported to %s', [Exported, dlgSaveTape.FileName]);
    if LeftOut > 0 then
      Exported := Exported +
        Format(', %d skipped that a Spectrum tape cannot hold', [LeftOut]);
    statusBar.SimpleText := Exported;
  finally
    Files.Free;
  end;
end;

function TfrmMain.FindTreeNodeFromData(Node: TTreeNode; Data: TObject): TTreeNode;
var
  ChildNode, FoundInChildNode: TTreeNode;
begin
  Result := nil;
  if Node.HasChildren then
  begin
    ChildNode := Node.GetFirstChild;
    repeat
      if ChildNode.Data = Data then
      begin
        Result := ChildNode;
        exit;
      end;
      FoundInChildNode := FindTreeNodeFromData(ChildNode, Data);
      if FoundInChildNode <> nil then
      begin
        Result := FoundInChildNode;
        exit;
      end;
      ChildNode := Node.GetNextChild(ChildNode);
    until ChildNode = nil;
  end;
end;

// Build a descriptor for the currently selected tree node + detail-list row.
// Returns nil if there is no selection or no owning disk image.
function TfrmMain.BuildNavLocation: TNavLocation;
var
  Node, DiskNode: TTreeNode;
  Depth, Idx: integer;
begin
  Result := nil;
  Node := tvwMain.Selected;
  if Node = nil then
    Exit;

  // Walk up to the owning disk root, counting depth
  DiskNode := Node;
  Depth := 0;
  while (DiskNode <> nil) and not IsDiskNode(DiskNode) do
  begin
    DiskNode := DiskNode.Parent;
    Inc(Depth);
  end;
  if (DiskNode = nil) or (DiskNode.Data = nil) or
    (TObject(DiskNode.Data).ClassType <> TDSKImage) then
    Exit;

  Result := TNavLocation.Create;
  Result.ImageFile := TDSKImage(DiskNode.Data).FileName;

  // Record child indices from the disk root down to the selected node
  SetLength(Result.NodePath, Depth);
  Node := tvwMain.Selected;
  for Idx := Depth - 1 downto 0 do
  begin
    Result.NodePath[Idx] := Node.Index;
    Node := Node.Parent;
  end;

  if lvwMain.Selected <> nil then
    Result.ListRow := lvwMain.Selected.Index
  else
    Result.ListRow := -1;
end;

// Resolve a descriptor back to a live tree node, or nil if it no longer exists
// (image closed, sector deleted, etc.).
function TfrmMain.ResolveNavLocation(Loc: TNavLocation): TTreeNode;
var
  Node, Candidate: TTreeNode;
  Idx: integer;
begin
  Result := nil;
  if Loc = nil then
    Exit;

  // Find the matching disk root by file name
  Candidate := nil;
  for Node in tvwMain.Items do
    if IsDiskNode(Node) and (Node.Data <> nil) and
      (TObject(Node.Data).ClassType = TDSKImage) and
      (TDSKImage(Node.Data).FileName = Loc.ImageFile) then
    begin
      Candidate := Node;
      Break;
    end;
  if Candidate = nil then
    Exit;

  // Follow the recorded child indices down
  for Idx := 0 to High(Loc.NodePath) do
  begin
    if (Loc.NodePath[Idx] < 0) or (Loc.NodePath[Idx] >= Candidate.Count) then
      Exit;
    Candidate := Candidate.Items[Loc.NodePath[Idx]];
  end;
  Result := Candidate;
end;

// Two locations are "the same place" if they point at the same node (ignoring
// the detail-list row, so re-picking a file in the same list isn't new history).
function TfrmMain.SameNavLocation(A, B: TNavLocation): boolean;
var
  Idx: integer;
begin
  Result := False;
  if (A = nil) or (B = nil) then
    Exit;
  if A.ImageFile <> B.ImageFile then
    Exit;
  if Length(A.NodePath) <> Length(B.NodePath) then
    Exit;
  for Idx := 0 to High(A.NodePath) do
    if A.NodePath[Idx] <> B.NodePath[Idx] then
      Exit;
  Result := True;
end;

// Record the current selection as a new history entry, dropping any forward
// branch. Called from tvwMainChange when not navigating programmatically.
procedure TfrmMain.RecordNavLocation;
var
  Loc: TNavLocation;
begin
  Loc := BuildNavLocation;
  if Loc = nil then
    Exit;

  // Skip if it's the same place we're already sitting on (the detail-list row
  // for the current entry is maintained separately by lvwMainSelectItem).
  if (FNavIndex >= 0) and (FNavIndex < FNavHistory.Count) and
    SameNavLocation(Loc, TNavLocation(FNavHistory[FNavIndex])) then
  begin
    Loc.Free;
    Exit;
  end;

  // Drop the forward branch, then append
  while FNavHistory.Count > FNavIndex + 1 do
    FNavHistory.Delete(FNavHistory.Count - 1);
  FNavHistory.Add(Loc);
  FNavIndex := FNavHistory.Count - 1;
  UpdateNavButtons;
end;

// Select the node/row described by Loc, letting the normal refresh flow rebuild
// the detail pane. Guarded so it doesn't record itself as new history.
//
// The tree does not report a new selection as it is made: the change arrives
// later, by message. Waiting for it would leave the list holding the previous
// node's rows, so the navigation would pick its row out of the wrong list and
// then have it wiped by the refresh the change finally brings. Rebuild the
// list here instead, pick the row against that, and let the change that is
// still on its way be recognised as this navigation's own.
procedure TfrmMain.NavigateTo(Loc: TNavLocation);
var
  Node: TTreeNode;
begin
  Node := ResolveNavLocation(Loc);
  if Node = nil then
    Exit;

  FNavigating := True;
  try
    // Only a selection that actually moves the tree owes a change; asking for
    // the node already selected is answered without one
    FNavChangePending := tvwMain.Selected <> Node;
    Node.Selected := True;
    Node.MakeVisible;
    RefreshList;
    if (Loc.ListRow >= 0) and (Loc.ListRow < lvwMain.Items.Count) then
    begin
      lvwMain.Selected := lvwMain.Items[Loc.ListRow];
      lvwMain.Selected.MakeVisible(False);
    end;
  finally
    FNavigating := False;
  end;
  UpdateNavButtons;
end;

procedure TfrmMain.GoBack;
begin
  // Skip over any entries that no longer resolve (e.g. closed images)
  while FNavIndex > 0 do
  begin
    Dec(FNavIndex);
    if ResolveNavLocation(TNavLocation(FNavHistory[FNavIndex])) <> nil then
    begin
      NavigateTo(TNavLocation(FNavHistory[FNavIndex]));
      Exit;
    end;
  end;
  UpdateNavButtons;
end;

procedure TfrmMain.GoForward;
begin
  while FNavIndex < FNavHistory.Count - 1 do
  begin
    Inc(FNavIndex);
    if ResolveNavLocation(TNavLocation(FNavHistory[FNavIndex])) <> nil then
    begin
      NavigateTo(TNavLocation(FNavHistory[FNavIndex]));
      Exit;
    end;
  end;
  UpdateNavButtons;
end;

procedure TfrmMain.UpdateNavButtons;
var
  CanBack, CanForward: boolean;
begin
  CanBack := FNavIndex > 0;
  CanForward := FNavIndex < FNavHistory.Count - 1;
  tbnBack.Enabled := CanBack;
  tbnForward.Enabled := CanForward;
  itmBack.Enabled := CanBack;
  itmForward.Enabled := CanForward;
end;

// Parse persisted history entries and drop any that no longer resolve
procedure TfrmMain.RestoreNavHistory;
var
  Line: string;
  Loc: TNavLocation;
  Dropped, Saved, Idx: integer;
begin
  FNavHistory.Clear;
  // The saved index counts entries in the saved list, and entries that no
  // longer resolve are dropped on the way in. Without counting the ones dropped
  // before it, the index came back pointing at whatever had moved down into
  // that place, so back and forward carried on from somewhere the user had
  // never been.
  Dropped := 0;
  Saved := Settings.NavHistoryIndex;
  Idx := 0;
  for Line in Settings.NavHistoryRaw do
  begin
    Loc := TNavLocation.Deserialize(Line);
    if (Loc <> nil) and (ResolveNavLocation(Loc) <> nil) then
      FNavHistory.Add(Loc)
    else
    begin
      Loc.Free;
      if Idx <= Saved then
        Inc(Dropped);
    end;
    Inc(Idx);
  end;

  FNavIndex := Saved - Dropped;
  if FNavIndex >= FNavHistory.Count then
    FNavIndex := FNavHistory.Count - 1;
  if FNavIndex < 0 then
    FNavIndex := FNavHistory.Count - 1;
  UpdateNavButtons;
end;

// Serialize the in-memory history into Settings for persistence
procedure TfrmMain.SaveNavHistory;
var
  Idx: integer;
begin
  Settings.NavHistoryRaw.Clear;
  for Idx := 0 to FNavHistory.Count - 1 do
    Settings.NavHistoryRaw.Add(TNavLocation(FNavHistory[Idx]).Serialize);
  Settings.NavHistoryIndex := FNavIndex;
end;

procedure TfrmMain.itmBackClick(Sender: TObject);
begin
  GoBack;
end;

procedure TfrmMain.itmForwardClick(Sender: TObject);
begin
  GoForward;
end;

// Physical mouse back/forward buttons anywhere in the window
procedure TfrmMain.NavMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: integer);
begin
  if Button = mbExtra1 then
    GoBack
  else if Button = mbExtra2 then
    GoForward
  else if (Sender = lvwMain) and (Button = mbLeft) then
    // The list view's left-button handler arms the drag-out gesture, and shares
    // this single OnMouseDown delegate with the navigation buttons.
    lvwMainMouseDown(Sender, Button, Shift, X, Y);
end;

// Keep the current history entry's detail-list row up to date as the user
// selects rows, so navigating away remembers exactly what was highlighted.
procedure TfrmMain.lvwMainSelectItem(Sender: TObject; Item: TListItem;
  Selected: boolean);
begin
  if FNavigating or not Selected then
    Exit;
  if (FNavIndex >= 0) and (FNavIndex < FNavHistory.Count) and (Item <> nil) then
    TNavLocation(FNavHistory[FNavIndex]).ListRow := Item.Index;
end;

procedure TfrmMain.UpdateRecentFilesMenu;
var
  MenuItem: TMenuItem;
  RecentFile: string;
begin
  itmOpenRecent.Clear;
  for RecentFile in Settings.RecentFiles do
  begin
    MenuItem := TMenuItem.Create(itmOpenRecent);
    MenuItem.OnClick := itmOpenRecentClick;
    MenuItem.Caption := RecentFile;
    itmOpenRecent.Add(MenuItem);
  end;
end;

procedure TfrmMain.itmOpenClick(Sender: TObject);
begin
  if Settings.LastOpenFolder <> '' then
    dlgOpen.InitialDir := Settings.LastOpenFolder;
  if dlgOpen.Execute then
  begin
    Settings.LastOpenFolder := ExtractFilePath(dlgOpen.FileName);
    LoadFiles(dlgOpen.Files.ToStringArray());
  end;
end;

procedure TfrmMain.itmCopyMapToClipboardClick(Sender: TObject);
var
  MapImage: TBitmap;
begin
  MapImage := DiskMap.CreateImage(Settings.SaveDiskMapWidth, Settings.SaveDiskMapHeight);
  try
    Clipboard.Assign(MapImage);
  finally
    MapImage.Free;
  end;
end;

procedure TfrmMain.itmExpandAllClick(Sender: TObject);
var
  Node: TTreeNode;
begin
  tvwMain.Items.BeginUpdate;
  try
    Node := tvwMain.Items.GetFirstNode;
    while Node <> nil do
    begin
      Node.Expand(True);  // Recursively expands this node and all children
      Node := Node.GetNextSibling;  // Move to next sibling, not next in hierarchy
    end;
  finally
    tvwMain.Items.EndUpdate;
  end;
end;

procedure TfrmMain.itmExpandChildrenClick(Sender: TObject);
begin
  if tvwMain.Selected <> nil then
    tvwMain.Selected.Expand(True);
end;

procedure TfrmMain.itmCollapseAllClick(Sender: TObject);
var
  Node: TTreeNode;
begin
  tvwMain.Items.BeginUpdate;
  try
    Node := tvwMain.Items.GetFirstNode;
    while Node <> nil do
    begin
      Node.Collapse(True);
      Node := Node.GetNextSibling;
    end;
  finally
    tvwMain.Items.EndUpdate;
  end;
end;

procedure TfrmMain.itmCloseAllExceptClick(Sender: TObject);
var
  Current: TTreeNode;
  CurrentImage: TDSKImage;
  ShouldClose: boolean;
  Format: string;
  i: integer;
  NodesToClose: TList;
begin
  Cursor := crHourGlass;
  Application.ProcessMessages;  // Allow cursor to update

  NodesToClose := TList.Create;
  try
    // First pass: decide only. Nothing is freed while the tree still holds
    // these nodes, since a node whose image had gone is one the selection could
    // land on as its neighbours are deleted.
    for i := 0 to tvwMain.Items.Count - 1 do
    begin
      Current := tvwMain.Items[i];

      if IsDiskNode(Current) then
      begin
        CurrentImage := TDSKImage(Current.Data);
        ShouldClose := True;

        if Sender = itmCloseAllExceptModified then
          ShouldClose := not CurrentImage.IsChanged;
        if Sender = itmCloseAllExceptV5 then
          ShouldClose := not CurrentImage.HasV5Extensions;
        if Sender = itmCloseAllExceptCopyProtected then
          ShouldClose := CurrentImage.Disk.DetectCopyProtection() = '';
        if Sender = itmCloseAllExceptBootSectors then
          ShouldClose := CurrentImage.Disk.BootableOn = '';
        if Sender = itmCloseAllExceptDoubleSided then
          ShouldClose := CurrentImage.Disk.Sides <> 2;
        if Sender = itmCloseAllExceptFDCError then
          ShouldClose := not CurrentImage.Disk.HasFDCErrors;

        if (Sender = itmCloseAllExceptCPC) or (Sender = itmCloseAllExceptZXPlus3) then
        begin
          Format := CurrentImage.Disk.DetectFormat();
          ShouldClose := ((Sender = itmCloseAllExceptCPC) and
            (not Format.Contains('CPC')) or
            (Sender = itmCloseAllExceptZXPlus3) and (not Format.Contains('+3')));
        end;

        if ShouldClose then
          NodesToClose.Add(Current);
      end;
    end;

    // Second pass: close each image and take its node with it, offering to save
    // any unsaved changes rather than discarding them silently
    if NodesToClose.Count > 0 then
    begin
      tvwMain.BeginUpdate;
      try
        for i := 0 to NodesToClose.Count - 1 do
          if not CloseImageNode(TTreeNode(NodesToClose[i]), [mbYes, mbNo, mbCancel]) then
            Break;
      finally
        tvwMain.EndUpdate;
      end;
    end;
  finally
    NodesToClose.Free;
    Cursor := crDefault;
  end;
end;

procedure TfrmMain.itmCloseAllExceptCopyProtectedClick(Sender: TObject);
begin

end;

procedure TfrmMain.itmCollapseChildrenClick(Sender: TObject);
begin
  if tvwMain.Selected <> nil then
    tvwMain.Selected.Collapse(True);
end;

procedure TfrmMain.itmFileSectorClick(Sender: TObject);
var
  FoundNode: TTreeNode;
  FirstSector: TDSKSector;
begin
  FirstSector := nil;

  // Info rows carry no Data, so there is nothing to jump to from one
  if (lvwMain.Selected = nil) or (lvwMain.Selected.Data = nil) then exit;

  // Jump to the first sector for this file
  if TObject(lvwMain.Selected.Data) is TDiskFile then
    FirstSector := TDiskFile((lvwMain.Selected).Data).FirstSector;

  if FirstSector = nil then exit;

  FoundNode := FindTreeNodeFromData(tvwMain.Selected.Parent, FirstSector);
  if FoundNode <> nil then
    tvwMain.Selected := FoundNode;
end;

function TfrmMain.LoadImage(FileName: TFileName; Expand: boolean = True): Boolean;
var
  NewImage: TDSKImage;
begin
  if IsZipFileName(FileName) then
    exit(LoadZip(FileName, Expand));

  Result := False;
  NewImage := nil;

  try
    NewImage := TDSKImage.CreateFromFile(FileName);

    if NewImage <> nil then
    begin
      AddWorkspaceImage(NewImage, Expand);
      Result := True;
    end;
  except
    on E: Exception do
    begin
      // Clean up if creation partially succeeded
      if NewImage <> nil then
        NewImage.Free;

      MessageDlg('Error loading ' + FileName, e.Message, mtError, [mbOK], 0);
    end;
  end;
end;

// Open every disk image in a zip, then say which of its entries would not open
function TfrmMain.LoadZip(FileName: TFileName; Expand: boolean): boolean;
const
  MostListed = 10;
var
  Images: TDSKImageList;
  Problems: TStringList;
  Idx, Added, Unlisted: integer;
begin
  Added := 0;
  Images := TDSKImageList.Create;
  Problems := TStringList.Create;
  try
    try
      LoadZipImages(FileName, Images, Problems);
      while Added < Images.Count do
      begin
        AddWorkspaceImage(Images[Added], Expand);
        Inc(Added);
      end;

      Unlisted := Problems.Count - MostListed;
      if Unlisted > 0 then
      begin
        while Problems.Count > MostListed do
          Problems.Delete(MostListed);
        Problems.Add(SysUtils.Format('... and %d more', [Unlisted]));
      end;
      if Problems.Count > 0 then
        MessageDlg('Some of ' + ExtractFileName(FileName) + ' did not open',
          Problems.Text, mtWarning, [mbOK], 0)
      else if Added = 0 then
        MessageDlg('No disk images', FileName + ' holds no disk images.',
          mtInformation, [mbOK], 0);
    except
      on E: Exception do
        MessageDlg('Error loading ' + FileName, E.Message, mtError, [mbOK], 0);
    end;
  finally
    // Those in the tree belong to it now
    for Idx := Added to Images.Count - 1 do
      Images[Idx].Free;
    Images.Free;
    Problems.Free;
  end;
  Result := Added > 0;
end;

// Expand says whether to open the image's node up. Restoring a workspace of
// several images can leave the tree unusably long, which is what the option to
// leave them shut is for; anything the user opens themselves is opened up.
procedure TfrmMain.AddWorkspaceImage(Image: TDSKImage; Expand: boolean = True);
var
  SIdx, TIdx, EIdx: integer;
  ImageNode, SideNode, TrackNode, TracksNode, SpecsNode, SectorNode, MapNode: TTreeNode;
begin
  SideNode := nil;
  tvwMain.Items.BeginUpdate;
  try
    if Image.Corrupt then
      ImageNode := AddTree(nil, Image.DisplayName, Ord(itDiskCorrupt), Image)
    else
      ImageNode := AddTree(nil, Image.DisplayName, Ord(itDisk), Image);

    tvwMain.Selected := ImageNode;

    if Image.Disk.Sides > 0 then
    begin
      // Optional specification
      Image.Disk.Specification.Identify;
      if Image.Disk.Specification.Format <> dsFormatInvalid then
      begin
        SpecsNode := AddTree(ImageNode, 'Specification', Ord(itSpecification),
          Image.Disk.Specification);
        if Settings.OpenView = 'Specification' then
          tvwMain.Selected := SpecsNode;
      end;

      // Add the sides
      for SIdx := 0 to Image.Disk.Sides - 1 do
      begin
        SideNode := AddTree(ImageNode, Format('Side %d', [SIdx + 1]),
          Ord(itSide0) + SIdx, Image.Disk.Side[SIdx]);
        if (SIdx = 0) and (Settings.OpenView = 'Track list') then
          tvwMain.Selected := SideNode;

        MapNode := AddTree(SideNode, 'Map', Ord(itAnalyse), Image.Disk.Side[SIdx]);
        if (SIdx = 0) and (Settings.OpenView = 'Map') then
          tvwMain.Selected := MapNode;

        // Add the tracks
        TracksNode := AddTree(SideNode, 'Tracks', Ord(itTracksAll), Image.Disk.Side[SIdx]);
        with Image.Disk.Side[SIdx] do
          for TIdx := 0 to Tracks - 1 do
          begin
            TrackNode := AddTree(TracksNode, Format('Track %d', [TIdx]),
              Ord(itTrack), Track[TIdx]);
            if (SIdx = 0) and (TIdx = 0) and (Settings.OpenView = 'First track') then
              tvwMain.Selected := TrackNode;

            // Add the sectors
            with Image.Disk.Side[SIdx].Track[TIdx] do
              for EIdx := 0 to Sectors - 1 do
              begin
                SectorNode := AddTree(TrackNode, SysUtils.Format('Sector %d', [EIdx]),
                  Ord(itSector), Sector[EIdx]);
                if (SIdx = 0) and (TIdx = 0) and (EIdx = 0) and
                  (Settings.OpenView = 'First sector') then
                  tvwMain.Selected := SectorNode;
              end;
          end;
      end;

      if IsFAT12Disk(Image.Disk) then
        AddTree(ImageNode, 'Files', Ord(itFiles), TFAT12FileSystem.Create(Image.Disk))
      else if (Image.Disk.DetectFormat().StartsWith('MGT')) then
        AddTree(ImageNode, 'Files', Ord(itFiles), TMGTFileSystem.Create(Image.Disk))
      // An .opd image is an Opus disk even if its contents do not show it
      else if (Image.FileFormat = diRawOPD) or
        (Image.Disk.DetectFormat() = OpusFormatName) then
        AddTree(ImageNode, 'Files', Ord(itFiles), TOpusFileSystem.Create(Image.Disk))
      else
        AddTree(ImageNode, 'Files', Ord(itFiles), TCPMFileSystem.Create(Image.Disk));
      AddTree(ImageNode, 'Strings', Ord(itStrings), Image.Disk);

      if Image.Messages.Count > 0 then
        AddTree(ImageNode, 'Messages', Ord(itMessages), Image.Messages);
    end;
  finally
    tvwMain.Items.EndUpdate;
  end;

  ImageNode.Expanded := Expand;
  if Expand and (Image.Disk.Sides = 1) and (SideNode <> nil) then
    SideNode.Expanded := True;
end;

function TfrmMain.AddTree(Parent: TTreeNode; Text: string; ImageIdx: integer;
  NodeObject: TObject): TTreeNode;
var
  NewTreeNode: TTreeNode;
begin
  NewTreeNode := tvwMain.Items.AddChild(Parent, Text);
  with NewTreeNode do
  begin
    ImageIndex := ImageIdx;
    SelectedIndex := ImageIdx;
    Data := NodeObject;
  end;
  Result := NewTreeNode;
end;

procedure TfrmMain.tvwMainChange(Sender: TObject; Node: TTreeNode);
begin
  if FNavigating then
    Exit;
  // A change still owed by NavigateTo: the detail pane and the history entry
  // are already in place, so acting on it again would only undo them
  if FNavChangePending then
  begin
    FNavChangePending := False;
    ApplyMenuState;
    Exit;
  end;
  UpdateMenus;
  RecordNavLocation;
end;

// Jump the treeview to the sector clicked on the disk map
procedure TfrmMain.DiskMapSectorClick(Sender: TObject; Sector: TDSKSector);
var
  Node: TTreeNode;
begin
  for Node in tvwMain.Items do
    if Node.Data = Pointer(Sector) then
    begin
      Node.Selected := True;
      Node.MakeVisible;
      tvwMain.SetFocus;
      Exit;
    end;
end;

// Jump the treeview to the (unformatted) track clicked on the disk map
procedure TfrmMain.DiskMapTrackClick(Sender: TObject; Track: TDSKTrack);
var
  Node: TTreeNode;
begin
  for Node in tvwMain.Items do
    if Node.Data = Pointer(Track) then
    begin
      Node.Selected := True;
      Node.MakeVisible;
      tvwMain.SetFocus;
      Exit;
    end;
end;

// The menu and popup state that follows whatever the tree has selected, which
// the detail list is then rebuilt for
procedure TfrmMain.UpdateMenus;
begin
  ApplyMenuState;
  RefreshList;
  UpdateNavButtons;
end;

// UpdateMenus without rebuilding the detail list, for a caller that has just
// built it and put a row in it
procedure TfrmMain.ApplyMenuState;
var
  AllowImageFile: boolean;
  ObjectData: TObject;
begin
  AllowImageFile := False;
  tvwMain.PopupMenu := nil;

  // Decide what class operating on
  if (tvwMain.Selected <> nil) and (tvwMain.Selected.Data <> nil) then
  begin
    AllowImageFile := True;
    ObjectData := TObject(tvwMain.Selected.Data);
    if ObjectData.ClassType = TDSKImage then
      tvwMain.PopupMenu := popDiskImage;
    if ObjectData.ClassType = TDSKSector then
      tvwMain.PopupMenu := popSector;
    if ObjectData.ClassType = TDSKTrack then
      tvwMain.PopupMenu := popTrack;
    if (ObjectData.ClassType = TCPMFileSystem) or
      (ObjectData.ClassType = TFAT12FileSystem) or
      (ObjectData.ClassType = TOpusFileSystem) then
      tvwMain.PopupMenu := popFileSystem;
    if ItemType(tvwMain.Selected.ImageIndex) = itAnalyse then
      tvwMain.PopupMenu := popDiskMap;
  end;

  // Set main menu options
  itmClose.Enabled := AllowImageFile;
  itmSave.Enabled := AllowImageFile;
  itmSaveCopyAs.Enabled := AllowImageFile;

  // Hide disk map if no longer selected
  if (lvwMain.Selected = nil) then
  begin
    DiskMap.Visible := False;
    pnlMemo.Visible := False;
    lvwMain.Visible := True;
  end;
end;

function TfrmMain.GetTitle(Data: TTreeNode): string;
var
  CurNode: TTreeNode;
begin
  Result := '';
  CurNode := Data;
  while CurNode <> nil do
  begin
    if (CurNode.ImageIndex <> 2) or (CurNode = tvwMain.Selected) then
      Result := CurNode.Text + ' > ' + Result;
    CurNode := CurNode.Parent;
  end;
  Result := Copy(Result, 0, Length(Result) - 3);
end;

procedure TfrmMain.RefreshList;
var
  OldViewStyle: TViewStyle;
begin
  with lvwMain do
  begin
    PopupMenu := popListItem;
    OldViewStyle := ViewStyle;
    Items.BeginUpdate;
    try
      ViewStyle := vsList;
      // Clearing the items drops the Data pointers to any file objects the last
      // Files view produced, so release them before they become unreachable
      FPresenter.ClearOwnedFiles;
      Items.Clear;
      Columns.BeginUpdate;
      try
        Columns.Clear;

        ParentFont := True;
        ShowColumnHeaders := True;

        // Every view builds its own columns, so drop any sort the last one left
        // behind and let the first header click here sort ascending
        SortType := stText;
        SortColumn := -1;
        SortDirection := sdAscending;

        if tvwMain.Selected <> nil then
          with tvwMain.Selected do
          begin
            pnlListLabel.Caption :=
              ' ' + AnsiReplaceStr(GetTitle(tvwMain.Selected), '&', '&&');
            lvwMain.Visible := (ItemType(ImageIndex) <> itAnalyse) and
              (Caption <> 'Strings');
            lvwMain.ReadOnly := True;
            DiskMap.Visible := ItemType(ImageIndex) = itAnalyse;
            pnlMemo.Visible := Caption = 'Strings';
            if Data <> nil then
            begin
              case ItemType(ImageIndex) of
                itDisk, itDiskCorrupt: FPresenter.RefreshImage(Data);
                itSpecification: FPresenter.RefreshSpecification(Data);
                itTracksAll:
                  begin
                    lvwMain.PopupMenu := popTrack;
                    FPresenter.RefreshTrack(Data);
                  end;
                itTrack:
                  begin
                    lvwMain.PopupMenu := popSector;
                    FPresenter.RefreshSector(Data);
                  end;
                itAnalyse: AnalyseMap(Data);
                itStrings: RefreshStrings(Data);
                itMessages: FPresenter.RefreshMessages(Data);
                else
                  if TObject(Data).ClassType = TDSKSide then
                  begin
                    lvwMain.PopupMenu := popTrack;
                    FPresenter.RefreshTrack(TDSKSide(Data));
                  end;
                  if TObject(Data).ClassType = TDSKSector then
                    FPresenter.RefreshSectorData(TDSKSector(Data));
                  if TObject(Data) is TFAT12FileSystem then
                    FPresenter.RefreshFilesFAT12(TFAT12FileSystem(Data));
                  if (TObject(Data).ClassType = TCPMFileSystem) then
                    FPresenter.RefreshFiles(TCPMFileSystem(Data));
                  if (TObject(Data).ClassType = TMGTFileSystem) then
                    FPresenter.RefreshFilesMGT(TMGTFileSystem(Data));
                  if (TObject(Data).ClassType = TOpusFileSystem) then
                    FPresenter.RefreshFilesOpus(TOpusFileSystem(Data));
              end;
            end;
          end
        else
          pnlListLabel.Caption := '';

        ViewStyle := OldViewStyle;
      finally
        Columns.EndUpdate;
      end;
      AutoResizeListView(lvwMain);
    finally
      Items.EndUpdate;
    end;
  end;
end;

// Menu: Help > About
procedure TfrmMain.itmAboutClick(Sender: TObject);
begin
  frmAbout := TfrmAbout.Create(Self);
  frmAbout.ShowModal;
  frmAbout.Free;
end;

// Find a disk image and remove it from the tree
procedure TfrmMain.CloseImage(Image: TDSKImage);
var
  Previous, Current: TTreeNode;
begin
  Previous := nil;
  for Current in tvwMain.Items do
  begin
    if IsDiskNode(Current) then
    begin
      if Current.Data = Image then
      begin
        DetachImageProperties(Image);
        FreeNodeFileSystems(Current);
        TDSKImage(Current.Data).Free;
        Current.Delete;
        if tvwMain.Selected = nil then
          if Previous <> nil then
            Previous.Selected := True
          else
          if tvwMain.Items.Count > 0 then
            tvwMain.Items[0].Selected := True;
        exit;
      end;
      Previous := Current;
    end;
  end;
end;

// Walk up from a tree node to the TDSKImage node that owns it, or nil
function TfrmMain.GetOwningImageNode(Node: TTreeNode): TTreeNode;
begin
  Result := Node;
  while (Result <> nil) and (TObject(Result.Data).ClassType <> TDskImage) do
    Result := Result.Parent;
end;

// Get the current image
function TfrmMain.GetCurrentImage: TDSKImage;
var
  Node: TTreeNode;
begin
  Result := nil;
  Node := GetOwningImageNode(tvwMain.Selected);
  if Node <> nil then
    Result := TDskImage(Node.Data);
end;

procedure TfrmMain.itmCloseClick(Sender: TObject);
var
  Node: TTreeNode;
begin
  // Route through CloseImageNode so a modified image prompts to save, the same
  // path used by Close All, rather than discarding changes silently.
  Node := GetOwningImageNode(tvwMain.Selected);
  if Node <> nil then
    CloseImageNode(Node, [mbYes, mbNo, mbCancel]);
  Settings.Save();
end;

procedure TfrmMain.itmDiskCopyPathClick(Sender: TObject);
var
  Image: TDSKImage;
begin
  Image := GetCurrentImage;
  if Image = nil then exit;
  // For an image in a zip, the path that exists is the zip's
  if Image.ArchiveName <> '' then
    Clipboard.AsText := Image.ArchiveName
  else
    Clipboard.AsText := Image.FileName;
end;

procedure TfrmMain.itmExitClick(Sender: TObject);
begin
  Close;
end;

// Show the disk map
procedure TfrmMain.AnalyseMap(Side: TDSKSide);
begin
  lvwMain.Visible := False;
  DiskMap.Side := Side;
  DiskMap.Visible := True;
end;

procedure TfrmMain.RefreshStrings(Disk: TDSKDisk);
var
  Strings: TStringList;
begin
  Strings := Disk.GetAllStrings(Settings.StringMinLength, 4);
  try
    memo.Clear;
    lvwMain.Hide;

    if Settings.StringSort = 'Alpha' then
      Strings.Sort;
    if Settings.StringSort = 'Size' then
      Strings.CustomSort(CompareByLength);

    memo.Lines.Assign(Strings);
    pnlMemo.Show;
  finally
    Strings.Free;
  end;
end;

// Menu: View > Options
procedure TfrmMain.itmOptionsClick(Sender: TObject);
begin
  TfrmOptions.Create(self, Settings).Show;
  RefreshList;
end;

procedure TfrmMain.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  SaveNavHistory;
  Settings.Save;
  if CloseAll(True) then
  begin
    FPresenter.Free;
    Action := caFree;
  end
  else
    Action := caNone;
end;

procedure TfrmMain.itmCloseAllClick(Sender: TObject);
begin
  CloseAll(True);
end;

function TfrmMain.IsDiskNode(Node: TTreeNode): boolean;
begin
  Result := (node.ImageIndex = Ord(itDisk)) or (node.ImageIndex = Ord(itDiskCorrupt));
end;

// The Files node owns the file system built for it in AddImageTree, and nothing
// else refers to it, so it has to go when the image it describes is closed.
procedure TfrmMain.FreeNodeFileSystems(DiskNode: TTreeNode);
var
  Child: TTreeNode;
begin
  Child := DiskNode.GetFirstChild;
  while Child <> nil do
  begin
    if (Child.Data <> nil) and
      ((TObject(Child.Data).ClassType = TCPMFileSystem) or
      (TObject(Child.Data).ClassType = TFAT12FileSystem) or
      (TObject(Child.Data).ClassType = TMGTFileSystem) or
      (TObject(Child.Data).ClassType = TOpusFileSystem)) then
    begin
      TObject(Child.Data).Free;
      Child.Data := nil;
    end;
    Child := Child.GetNextSibling;
  end;
end;

// Everything outside the tree that holds part of an image has to let go of it
// before it is freed: the properties windows are modeless and hold a track or
// a sector, and the disk map holds a side along with a hit region per sector
// on it. The map was never told, so closing an image while its map was shown
// left it drawing, hit-testing and clicking through freed memory.
procedure TfrmMain.DetachImageProperties(Image: TDSKImage);
var
  Idx: integer;
  Form: TForm;
begin
  for Idx := Screen.FormCount - 1 downto 0 do
  begin
    Form := Screen.Forms[Idx];
    if (Form is TfrmTrackProperties) and
      (TfrmTrackProperties(Form).ParentImage = Image) then
      TfrmTrackProperties(Form).Detach;
    if (Form is TfrmSectorProperties) and
      (TfrmSectorProperties(Form).ParentImage = Image) then
      TfrmSectorProperties(Form).Detach;
  end;

  if (DiskMap.Side <> nil) and (DiskMap.Side.ParentDisk <> nil) and
    (DiskMap.Side.ParentDisk.ParentImage = Image) then
  begin
    DiskMap.Side := nil;
    DiskMap.Visible := False;
  end;
end;

// Change how many sectors a track holds, and put everything that points at them
// back in step. Lowering the count frees the sectors dropped, and the tree kept
// a node for each of them while a Sector Properties window could still be open
// on one: clicking the node, or Apply on the window, went through freed memory.
// Raising it adds sectors the tree had never heard of, so the children are
// rebuilt either way.
procedure TfrmMain.SetTrackSectors(Track: TDSKTrack; NewSectors: byte);
var
  Idx, SIdx: integer;
  Form: TForm;
  TrackNode, Node: TTreeNode;
begin
  if (Track = nil) or (Track.Sectors = NewSectors) then exit;

  // Done before the sectors go, while there is still something to compare with
  for Idx := Screen.FormCount - 1 downto 0 do
  begin
    Form := Screen.Forms[Idx];
    if Form is TfrmSectorProperties then
      for SIdx := NewSectors to Track.Sectors - 1 do
        if TfrmSectorProperties(Form).ParentSector = Track.Sector[SIdx] then
          TfrmSectorProperties(Form).Detach;
  end;

  Track.Sectors := NewSectors;

  TrackNode := nil;
  for Node in tvwMain.Items do
    if Node.Data = Pointer(Track) then
    begin
      TrackNode := Node;
      Break;
    end;
  if TrackNode = nil then exit;

  tvwMain.Items.BeginUpdate;
  try
    // The selection landing on a node about to be deleted would move it
    // somewhere unrelated, so bring it up to the track first
    if (tvwMain.Selected <> nil) and tvwMain.Selected.HasAsParent(TrackNode) then
      tvwMain.Selected := TrackNode;

    TrackNode.DeleteChildren;
    for SIdx := 0 to Track.Sectors - 1 do
      AddTree(TrackNode, SysUtils.Format('Sector %d', [SIdx]), Ord(itSector),
        Track.Sector[SIdx]);
  finally
    tvwMain.Items.EndUpdate;
  end;
end;

// Close one open image: offer to save it first if it has unsaved changes, then
// release it along with everything that describes it. The node goes with the
// image so that the tree is never left holding a node whose image has been
// freed, which the selection could land on as siblings are removed. False only
// if the user cancelled.
function TfrmMain.CloseImageNode(Node: TTreeNode; Buttons: TMsgDlgButtons): boolean;
var
  Image: TDSKImage;
begin
  Result := True;
  Image := TDSKImage(Node.Data);

  if Image.IsChanged and not Image.Corrupt then
    case MessageDlg(SysUtils.Format('Save unsaved image "%s" ?', [Image.FileName]),
        mtWarning, Buttons, 0) of
      // Answering Yes and then backing out of the Save As dialog - or out of one
      // of the warnings about what the chosen format cannot hold - leaves the
      // image unwritten. Closing anyway threw away exactly the changes the user
      // had just asked to keep, so an unfinished save cancels the close too.
      mrYes:
        if not SaveImage(Image) then
        begin
          Result := False;
          exit;
        end;
      mrCancel:
      begin
        Result := False;
        exit;
      end;
    end;

  DetachImageProperties(Image);
  FreeNodeFileSystems(Node);
  Image.Free;
  Node.Delete;
end;

function TfrmMain.CloseAll(AllowCancel: boolean): boolean;
var
  Buttons: TMsgDlgButtons;
  Node: TTreeNode;
begin
  Result := True;
  if AllowCancel then
    Buttons := [mbYes, mbNo, mbCancel]
  else
    Buttons := [mbYes, mbNo];

  tvwMain.BeginUpdate;
  try
    Node := tvwMain.Items.GetFirstNode;
    while (Node <> nil) and IsDiskNode(Node) do
    begin
      if not CloseImageNode(Node, Buttons) then
      begin
        Result := False;
        Break;
      end;
      Node := tvwMain.Items.GetFirstNode;
    end;
  finally
    tvwMain.EndUpdate;
  end;

  RefreshList;
  UpdateMenus;
end;

procedure TfrmMain.itmSaveCopyAsClick(Sender: TObject);
begin
  if tvwMain.Selected <> nil then
    SaveImageAs(GetCurrentImage, True, '');
end;

// True only if the image was actually written: the user can back out at the
// file dialog, or at one of the warnings about what the chosen format cannot
// hold, and a close that offered to save has to know the difference.
function TfrmMain.SaveImageAs(Image: TDSKImage; Copy: boolean; NewName: string): boolean;
var
  AbandonSave: boolean;
begin
  Result := False;
  if NewName <> '' then
    dlgSave.FileName := NewName
  else if Image.UnpackedName <> '' then
    dlgSave.FileName := Image.UnpackedName
  else
    dlgSave.FileName := Image.FileName;

  case Image.FileFormat of
    diStandardDSK: dlgSave.FilterIndex := 1;
    diRawMGT: dlgSave.FilterIndex := 3;
    diTeleDisk: dlgSave.FilterIndex := 4;
    diRawIMG: dlgSave.FilterIndex := 5;
    diRawSAD: dlgSave.FilterIndex := 6;
    diRawOPD: dlgSave.FilterIndex := 7;
    diRawLinear: dlgSave.FilterIndex := 8;
    else
      dlgSave.FilterIndex := 2;
  end;
  // A disk made new as an Opus one is named for it
  if (Image.FileFormat = diNotYetSaved) and
    SameText(ExtractFileExt(Image.FileName), '.opd') then
    dlgSave.FilterIndex := 7;

  if Settings.LastSaveFolder <> '' then
    dlgSave.InitialDir := Settings.LastSaveFolder;
  if dlgSave.Execute then
  begin
    Settings.LastSaveFolder := ExtractFilePath(dlgSave.FileName);
    case dlgSave.FilterIndex of
      4:
      begin
        // Teledisk keeps one copy of each sector and nothing of a track's
        // layout past its sectors
        if (not Settings.WarnConversionProblems) or
          not (Image.HasOffsetInfo or Image.HasVariantSectors) or
          (MessageDlg(
          'This image has weak sectors or SAMdisk OffsetInfo which "Teledisk" does not support. ' +
          'Save anyway and lose this information?', mtWarning, [mbYes, mbNo], 0) = mrYes) then
          Result := Image.SaveFile(dlgSave.FileName, diTeleDisk, Copy, False);
      end;
      8:
        if not Image.CanSave(diRawLinear) then
          MessageDlg('Cannot save as a raw image', Image.Messages[Image.Messages.Count - 1],
            mtWarning, [mbOK], 0)
        else if (Image.FileFormat = diRawLinear) or not Settings.WarnConversionProblems or
          (MessageDlg('A raw image keeps sector data only. Discard track layout and controller information?',
            mtWarning, [mbYes, mbNo], 0) = mrYes) then
          Result := Image.SaveFile(dlgSave.FileName, diRawLinear, Copy, False);
      3: Result := Image.SaveFile(dlgSave.FileName, diRawMGT, Copy, False);
      5: Result := Image.SaveFile(dlgSave.FileName, diRawIMG, Copy, False);
      6: Result := Image.SaveFile(dlgSave.FileName, diRawSAD, Copy, False);
      7:
        // Few disks fit an Opus image, so say why this one does not
        if Image.CanSave(diRawOPD) then
          Result := Image.SaveFile(dlgSave.FileName, diRawOPD, Copy, False)
        else
          MessageDlg('Cannot save as an Opus Discovery image',
            Image.Messages[Image.Messages.Count - 1], mtWarning, [mbOK], 0);
      2: Result := Image.SaveFile(dlgSave.FileName, diExtendedDSK, Copy,
          Settings.RemoveEmptyTracks);
      1:
      begin
        AbandonSave := False;
        if Image.HasV5Extensions and
          (MessageDlg(
          'This image has modulation, data rate that "Standard DSK format" does not support. ' +

          'Save anyway and lose this information?', mtWarning, [mbYes, mbNo], 0) <> mrYes) then
          AbandonSave := True;

        if Image.HasOffsetInfo and
          (MessageDlg(
          'This image has SAMdisk OffsetInfo which "Standard DSK format" does not support. ' +
          'Save anyway and lose this information?', mtWarning, [mbYes, mbNo], 0) <> mrYes) then
          AbandonSave := True;

        if (not Image.Disk.IsTrackSizeUniform) and Settings.WarnConversionProblems and
          (MessageDlg(
          'This image has variable track sizes that "Standard DSK format" does not support. ' +
          'Save anyway using largest track size?', mtWarning, [mbYes, mbNo], 0) <> mrYes) then
          AbandonSave := True;

        if not AbandonSave then
          Result := Image.SaveFile(dlgSave.FileName, diStandardDSK, Copy, False);
      end;
    end;
  end;
end;

procedure TfrmMain.itmSaveMapAsClick(Sender: TObject);
var
  DefaultFileName: string;
begin
  // The map has no side once the image showing it was closed
  if (DiskMap.Side = nil) or (DiskMap.Side.ParentDisk = nil) then exit;

  DefaultFileName := DiskMap.Side.ParentDisk.ParentImage.UnpackedName;
  if DefaultFileName = '' then
    DefaultFileName := DiskMap.Side.ParentDisk.ParentImage.FileName;
  if DiskMap.Side.Side > 0 then
    DefaultFileName := DefaultFileName + ' Side ' + StrInt(DiskMap.Side.Side);
  dlgSaveMap.FileName := ExtractFileNameOnly(DefaultFileName);
  if Settings.LastSaveFolder <> '' then
    dlgSaveMap.InitialDir := Settings.LastSaveFolder;
  if dlgSaveMap.Execute then
  begin
    Settings.LastSaveFolder := ExtractFilePath(dlgSaveMap.FileName);
    DiskMap.SaveMap(dlgSaveMap.FileName, Settings.SaveDiskMapWidth,
      Settings.SaveDiskMapHeight);
  end;
end;

// Both menus toggle the same thing, and both used to move only the control, so
// the choice was gone by the next run and the Options dialog showed the old one
procedure TfrmMain.itmDarkBlankSectorsPopClick(Sender: TObject);
begin
  Settings.DarkBlankSectors := not itmDarkBlankSectorsPop.Checked;
  DiskMap.DarkBlankSectors := Settings.DarkBlankSectors;
  itmDarkBlankSectorsPop.Checked := Settings.DarkBlankSectors;
  itmDarkUnusedSectors.Checked := Settings.DarkBlankSectors;
end;

procedure TfrmMain.popDiskMapPopup(Sender: TObject);
begin
  itmDarkBlankSectorsPop.Checked := DiskMap.DarkBlankSectors;
end;

procedure TfrmMain.itmNewClick(Sender: TObject);
begin
  TfrmNew.Create(Self).Show;
end;

function TfrmMain.GetNextNewFile: integer;
begin
  NextNewFile := NextNewFile + 1;
  Result := NextNewFile;
end;

procedure TfrmMain.itmDarkUnusedSectorsClick(Sender: TObject);
begin
  Settings.DarkBlankSectors := not itmDarkUnusedSectors.Checked;
  DiskMap.DarkBlankSectors := Settings.DarkBlankSectors;
  itmDarkUnusedSectors.Checked := Settings.DarkBlankSectors;
  itmDarkBlankSectorsPop.Checked := Settings.DarkBlankSectors;
end;

procedure TfrmMain.itmStatusBarClick(Sender: TObject);
begin
  statusBar.Visible := not itmStatusBar.Checked;
  itmStatusBar.Checked := statusBar.Visible;
end;

procedure TfrmMain.itmSaveClick(Sender: TObject);
var
  selectedImage: TDSKImage;
  Node: TTreeNode;
begin
  Node := GetOwningImageNode(tvwMain.Selected);
  if Node <> nil then
  begin
    selectedImage := GetCurrentImage;
    SaveImage(selectedImage);
    Node.Text := selectedImage.DisplayName;
  end;
end;

function TfrmMain.SaveImage(Image: TDSKImage): boolean;
begin
  // Nothing here writes gzip or zip, so an image read from one needs saving
  // under another name, as a new one needs its first
  if (Image.FileFormat = diNotYetSaved) or (Image.UnpackedName <> '') then
    Result := SaveImageAs(Image, False, '')
  else
    Result := Image.SaveFile(Image.FileName, Image.FileFormat, False,
      (Settings.RemoveEmptyTracks and (Image.FileFormat = diExtendedDSK)));

  RefreshList();
end;

procedure TfrmMain.itmSectorResetFDCClick(Sender: TObject);
var
  Sector: TDSKSector;
begin
  Sector := GetSelectedSector(popSector.PopupComponent);

  // The sector the menu was raised on, which from the sector list is not what
  // the tree has selected: that is the track holding it
  if (Sector <> nil) and (ConfirmChange('reset FDC flags for', 'sector')) then
    Sector.ResetFDC;

  if (popSector.PopupComponent = tvwMain) and (tvwMain.Selected <> nil) and
    (tvwMain.Selected.Data <> nil) then
    if (TObject(tvwMain.Selected.Data).ClassType = TDSKTrack) and
      (ConfirmChange('reset FDC flags for', 'track')) then
      for Sector in TDSKTrack(tvwMain.Selected.Data).Sector do
        Sector.ResetFDC;

  RefreshList;
  UpdateMenus;
end;

// The list holds whatever the current view put there, which is a file or an
// info row as often as the object wanted, so it is worth as much of a check as
// the tree. Returns the selection of Sender (the list or the tree) only when it
// is of the wanted class.
function TfrmMain.GetSelectedData(Sender: TObject; AClass: TClass): TObject;
begin
  Result := nil;
  if (Sender = lvwMain) and (lvwMain.Selected <> nil) and
    (lvwMain.Selected.Data <> nil) then
    if TObject(lvwMain.Selected.Data).ClassType = AClass then
      Result := TObject(lvwMain.Selected.Data);
  if (Sender = tvwMain) and (tvwMain.Selected <> nil) and
    (tvwMain.Selected.Data <> nil) then
    if TObject(tvwMain.Selected.Data).ClassType = AClass then
      Result := TObject(tvwMain.Selected.Data);
end;

function TfrmMain.GetSelectedSector(Sender: TObject): TDSKSector;
begin
  Result := TDSKSector(GetSelectedData(Sender, TDSKSector));
end;

function TfrmMain.GetSelectedTrack(Sender: TObject): TDSKTrack;
begin
  Result := TDSKTrack(GetSelectedData(Sender, TDSKTrack));
end;

procedure TfrmMain.itmSectorBlankDataClick(Sender: TObject);
var
  Sector: TDSKSector;
  BlankSize: word;
begin
  Sector := GetSelectedSector(popSector.PopupComponent);
  if (Sector <> nil) and (ConfirmChange('format', 'sector')) then
  begin
    // A track need not state a size of its own - a Teledisk track states each
    // sector's instead - and taking that as the sector's new size blanked
    // nothing and erased the sector. A sector already holding data keeps its
    // length, and only one that has none has to fall back to what the size
    // code says it should be.
    BlankSize := Sector.ParentTrack.SectorSize;
    if BlankSize = 0 then
      BlankSize := Sector.DataSize;
    if BlankSize = 0 then
      BlankSize := GetFDCSizeBytes(Sector.FDCSize);
    Sector.DataSize := BlankSize;
    Sector.FillSector(Sector.ParentTrack.Filler);
    // FillSector only notices a change when the fill byte differs, and the size
    // was set here regardless, so mark it either way
    Sector.IsChanged := True;
  end;

  // TODO: Format track would require more details

  UpdateMenus;
  RefreshList;
end;

procedure TfrmMain.itmSectorUnformatClick(Sender: TObject);
var
  Sector: TDSKSector;
begin
  Sector := GetSelectedSector(popSector.PopupComponent);

  if (Sector <> nil) and (ConfirmChange('unformat', 'sector')) then
    Sector.Unformat;

  RefreshList;
  UpdateMenus;
end;

procedure TfrmMain.itmSectorPropertiesClick(Sender: TObject);
var
  Track: TDSKTrack;
  Sector: TDSKSector;
begin
  Sector := GetSelectedSector(popSector.PopupComponent);

  if Sector <> nil then
    TfrmSectorProperties.Create(Self, Sector);

  if (popSector.PopupComponent = tvwMain) and (tvwMain.Selected <> nil) and
    (tvwMain.Selected.Data <> nil) then
    if TObject(tvwMain.Selected.Data).ClassType = TDSKTrack then
    begin
      Track := TDSKTrack(tvwMain.Selected.Data);
      for Sector in Track.Sector do
        TfrmSectorProperties.Create(Self, Sector);
    end;

  UpdateMenus;
end;

function TfrmMain.ConfirmChange(Action: string; Upon: string): boolean;
begin
  if not Settings.WarnSectorChange then
  begin
    Result := True;
    exit;
  end;
  Result := MessageDlg('You are about to ' + Action + ' this ' +
    Upon + '. ' + CR + CR + 'Do you know what you are doing?', mtWarning,
    [mbYes, mbNo], 0) = mrYes;
end;

function GetListViewAsText(ForListView: TListView): string;
var
  CIdx: integer;
  Item: TListItem;
  SubItem: string;
  SelectAll: boolean;
begin
  Result := '';
  // Headings
  for CIdx := 0 to ForListView.Columns.Count - 1 do
    Result := Result + ForListView.Columns[CIdx].Caption + TAB;
  Result := Result + CRLF;

  // Details
  SelectAll := ForListView.Selected = nil;
  for Item in ForListView.Items do
    if Item.Selected or SelectAll then
    begin
      Result := Result + Item.Caption + TAB;
      for SubItem in Item.SubItems do
        Result := Result + SubItem + TAB;
      Result := Result + CRLF;
    end;
end;

procedure TfrmMain.itmEditCopyClick(Sender: TObject);
begin
  if DiskMap.Visible then
    itmCopyMapToClipboardClick(Sender)
  else
    Clipboard.AsText := GetListViewAsText(lvwMain);
end;

procedure TfrmMain.itmEditSelectAllClick(Sender: TObject);
begin
  lvwMain.SelectAll;
end;

procedure TfrmMain.itmFindClick(Sender: TObject);
begin
  dlgFind.Execute;
end;

procedure TfrmMain.dlgFindFind(Sender: TObject);
var
  StartSector, FoundSector: TDSKSector;
  Node: TTreeNode;
  Obj: TObject;
begin
  if (tvwMain.Selected = nil) or (tvwMain.Selected.Data = nil) then exit;

  // Find out where to start searching. Each starting point may hold nothing to
  // search: an image with no sectors, an empty side, an unformatted track.
  Obj := TObject(tvwMain.Selected.Data);
  StartSector := nil;
  if Obj.ClassType = TDSKImage then
    StartSector := TDSKImage(Obj).Disk.GetFirstSector();
  if Obj.ClassType = TDSKDisk then
    StartSector := TDSKDisk(Obj).GetFirstSector();
  if Obj.ClassType = TDSKSide then
    with TDSKSide(Obj) do
      if (Tracks > 0) and (Track[0].Sectors > 0) then
        StartSector := Track[0].Sector[0];
  if Obj.ClassType = TDSKTrack then
    if TDSKTrack(Obj).Sectors > 0 then
      StartSector := TDSKTrack(Obj).Sector[0];
  if Obj.ClassType = TDSKSector then
    StartSector := TDSKSector(Obj);

  if StartSector = nil then
    exit;

  FoundSector := StartSector.ParentTrack.ParentSide.ParentDisk.ParentImage.FindText(
    StartSector, dlgFind.FindText, frMatchCase in dlgFind.Options,
    Sender <> itmFindNext);

  if FoundSector <> nil then
  begin
    for Node in tvwMain.Items do
      if Node.Data = FoundSector then
        tvwMain.Selected := Node;
  end;
end;

procedure TfrmMain.itmFindNextClick(Sender: TObject);
begin
  dlgFindFind(Sender);
end;

procedure TfrmMain.tvwMainDblClick(Sender: TObject);
var
  Sector: TDSKSector;
begin
  // Ask the tree what was double clicked rather than going through the sector
  // popup, which points at wherever it was last raised: another control
  // entirely, or nothing at all if it has yet to be used
  Sector := GetSelectedSector(tvwMain);
  if Sector <> nil then
    TfrmSectorProperties.Create(Self, Sector);
end;

// Select the node under the cursor on right-click so context-menu actions
// operate on the clicked node rather than the previously selected one
procedure TfrmMain.tvwMainMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: integer);
var
  Node: TTreeNode;
  FileName: string;
begin
  if Button = mbRight then
  begin
    Node := tvwMain.GetNodeAt(X, Y);
    if Node <> nil then
      Node.Selected := True;
  end
  else if Button = mbExtra1 then
    GoBack
  else if Button = mbExtra2 then
    GoForward
  else if Button = mbLeft then
  begin
    // Arm a possible drag-out of the disk image under the cursor. The drag only
    // begins if the mouse then moves past the threshold, so a plain click still
    // just selects.
    Node := tvwMain.GetNodeAt(X, Y);
    FDragArmedTree := (Node <> nil) and DraggableImageFile(Node, FileName);
    FDragStart := Point(X, Y);
  end;
end;

procedure TfrmMain.tvwMainMouseMove(Sender: TObject; Shift: TShiftState; X, Y: integer);
begin
  if FDragArmedTree and (ssLeft in Shift) then
    if (Abs(X - FDragStart.X) >= Mouse.DragThreshold) or
      (Abs(Y - FDragStart.Y) >= Mouse.DragThreshold) then
    begin
      FDragArmedTree := False;
      StartTreeFileDrag;
    end;
end;

procedure TfrmMain.tvwMainMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: integer);
begin
  FDragArmedTree := False;
end;

// The disk image a node stands for, when it can be dragged out: a disk node
// whose image is saved to a file that is still there. An unsaved or changed
// image has no on-disk file to hand over, so it is not draggable.
function TfrmMain.DraggableImageFile(Node: TTreeNode; out FileName: string): boolean;
var
  Image: TDSKImage;
begin
  FileName := '';
  Result := False;
  if (Node = nil) or (Node.Data = nil) or not IsDiskNode(Node) then exit;
  if not (TObject(Node.Data) is TDSKImage) then exit;
  Image := TDSKImage(Node.Data);
  if Image.IsChanged or (Image.FileName = '') or not FileExists(Image.FileName) then exit;
  FileName := Image.FileName;
  Result := True;
end;

procedure TfrmMain.StartTreeFileDrag;
var
  FileName: string;
begin
  if (tvwMain.Selected <> nil) and DraggableImageFile(tvwMain.Selected, FileName) then
    DragFilesAsCopy([FileName]);
end;

procedure TfrmMain.lvwMainMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: integer);
var
  Item: TListItem;
begin
  if Button <> mbLeft then exit;
  Item := lvwMain.GetItemAt(X, Y);
  FDragArmedList := (Item <> nil) and (Item.Data <> nil) and
    (TObject(Item.Data) is TDiskFile);
  FDragStart := Point(X, Y);
end;

procedure TfrmMain.lvwMainMouseMove(Sender: TObject; Shift: TShiftState; X, Y: integer);
begin
  if FDragArmedList and (ssLeft in Shift) then
    if (Abs(X - FDragStart.X) >= Mouse.DragThreshold) or
      (Abs(Y - FDragStart.Y) >= Mouse.DragThreshold) then
    begin
      FDragArmedList := False;
      StartListFileDrag;
    end;
end;

procedure TfrmMain.lvwMainMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: integer);
begin
  FDragArmedList := False;
end;

// Extract every selected file to a fresh temporary folder and drag those out.
// A file inside an image is not a file on disk, so it has to be written before
// another application can be handed it.
procedure TfrmMain.StartListFileDrag;
var
  ListItem: TListItem;
  DiskFile: TDiskFile;
  Data: TDiskByteArray;
  Stream: TFileStream;
  TempRoot, Path: string;
  Paths: array of string;
begin
  Paths := nil;
  TempRoot := GetTempFileName('', 'DIM');
  DeleteFile(TempRoot);              // reuse the unique name as a folder
  if not ForceDirectories(TempRoot) then exit;

  for ListItem in lvwMain.Items do
    if ListItem.Selected and (ListItem.Data <> nil) and
      (TObject(ListItem.Data) is TDiskFile) then
    begin
      DiskFile := TDiskFile(ListItem.Data);
      // The same name off the same disk as the extract paths use, and it needs
      // the same treatment: a name holding a separator would put the file
      // outside the folder about to be dragged, and one holding a character
      // Windows will not take threw into the except below and vanished from the
      // drag without a word
      Path := TempRoot + PathDelim + SafeFileName(DiskFile.FileName);
      try
        Stream := TFileStream.Create(Path, fmCreate);
        try
          Data := DiskFile.GetData(False);
          if Length(Data) > 0 then
            Stream.WriteBuffer(Pointer(Data)^, Length(Data));
        finally
          Stream.Free;
        end;
        SetLength(Paths, Length(Paths) + 1);
        Paths[High(Paths)] := Path;
      except
        // A file that will not extract is simply left out of the drag
      end;
    end;

  // DoDragDrop does not return until the target has taken its copy, so by here
  // the files have been read and the folder can go. Left behind, every drag
  // added another one to the temp directory for good.
  try
    if Length(Paths) > 0 then
      DragFilesAsCopy(Paths);
  finally
    DeleteDirectory(TempRoot, False);
  end;
end;

function ShowMSXFile(Item: TFAT12File; Image: TDSKImage): boolean;
var
  Data: TDiskByteArray;
  Picture: TMSXScreen;
  Layout: TFAT12Layout;
  Listing, Ext: string;
begin
  Result := False;
  if Item.Damaged or (Item.Size > 65536 + 7) then exit;
  Ext := UpperCase(ExtractFileExt(Item.ShortName));
  if not (Ext.StartsWith('.SC') or (Ext = '.BAS') or (Ext = '.LDR')) then exit;
  Data := Item.GetData(False);
  if Picture.Decode(Item.ShortName, Data) then
  begin
    TMSXScreenViewer.CreateScreen(Picture, Item.FileName, Image.DisplayName).Show;
    exit(True);
  end;
  if Layout.Identify(Image.Disk) and
    DecodeMSXBasic(Item.ShortName, Data, Layout.Platform(Image.Disk), MonoFontName, Listing) then
  begin
    ShowMSXBasicViewer(Item.FileName, Image.DisplayName, Listing);
    exit(True);
  end;
end;

// Show the selected file in the viewer made for what it holds, or else show
// its bytes
procedure TfrmMain.ShowFile(Sender: TObject);
var
  DiskFile: TObject;
  DiskImage: TDSKImage;
  Shown: boolean;
begin
  if (lvwMain.Selected = nil) or (lvwMain.Selected.Data = nil) then
    Exit;
  DiskFile := TObject(lvwMain.Selected.Data);
  // The disk image gives the viewer its title
  DiskImage := GetCurrentImage;
  if not (DiskFile is TDiskFile) or (DiskImage = nil) then
    Exit;

  Shown := False;
  if DiskFile is TFAT12File then
    Shown := ShowMSXFile(TFAT12File(DiskFile), DiskImage)
  else if DiskFile is TOpusFile then
    Shown := ShowOpusFile(TOpusFile(DiskFile), DiskImage.DisplayName)
  else if DiskFile is TMGTFile then
    Shown := ShowMGTFile(TMGTFile(DiskFile), DiskImage.DisplayName)
  else if DiskFile is TCPMFile then
    Shown := ShowCPMFile(TCPMFile(DiskFile), DiskImage.DisplayName);

  if not Shown then
    ShowDataViewer(TDiskFile(DiskFile), DiskImage.DisplayName);
end;

procedure TfrmMain.itmViewHexClick(Sender: TObject);
var
  DiskImage: TDSKImage;
begin
  if (lvwMain.Selected = nil) or (lvwMain.Selected.Data = nil) then
    Exit;
  DiskImage := GetCurrentImage;
  if (TObject(lvwMain.Selected.Data) is TDiskFile) and (DiskImage <> nil) then
    ShowDataViewer(TDiskFile(lvwMain.Selected.Data), DiskImage.DisplayName);
end;

function TfrmMain.ShowCPMFile(DiskFile: TCPMFile; const DiskName: string): boolean;
var
  Disk: TDSKDisk;
begin
  Disk := GetCurrentImage.Disk;
  Result := True;

  // Amstrad (AMSDOS) tokenized BASIC files
  if (DiskFile.HeaderType = 'AMSDOS') and DiskFile.Meta.StartsWith('BASIC') then
    ShowBasicViewer(Disk, DiskFile, DiskName)

  // Amstrad CPC screen dumps: roughly 16K files (raw screen RAM carries no
  // header, and some carry a few extra bytes spilling into a 17th block), plus
  // Advanced OCP Art Studio screens and .WIN window clips (both optionally
  // MJH-compressed). Compressed files fail the size check, so confirm the data
  // decodes to a screen or window. PLUS3DOS files go to the Spectrum viewers.
  else if (DiskFile.HeaderType <> 'PLUS3DOS') and
    (TAmstradScreen.IsValidScreenSize(DiskFile.Size) or
    TAmstradScreen.CanDisplay(DiskFile.GetData(False))) then
    ShowCPCScreenViewer(Disk, DiskFile, DiskName)

  else if DiskFile.HeaderType <> 'PLUS3DOS' then
    Result := False

  // A SCREEN$ file (6912 bytes with color, 6144 bytes without)
  else if TSpectrumScreen.IsValidScreenSize(DiskFile.Size - DiskFile.HeaderSize) then
    ShowZXScreenViewer(Disk, DiskFile, DiskName)

  else if DiskFile.Meta.StartsWith('BASIC') then
    ShowBasicViewer(Disk, DiskFile, DiskName)

  // Character (string) array, e.g. DATA a$(10) - list one string per line
  else if DiskFile.Meta.StartsWith('DATA ') and (Pos('$(', DiskFile.Meta) > 0) then
    ShowStringArrayViewer(Disk, DiskFile, DiskName)

  // Custom PLUS3DOS type 0x04 - show the payload in the plain text viewer
  else if DiskFile.Meta = 'Custom 0x4' then
    ShowTextViewer(Disk, DiskFile, DiskName)

  else
    Result := False;
end;

function TfrmMain.ShowMGTFile(DiskFile: TMGTFile; const DiskName: string): boolean;
var
  Disk: TDSKDisk;
begin
  Disk := GetCurrentImage.Disk;
  Result := True;
  case DiskFile.ViewKind of
    mvScreen: ShowZXScreenViewer(Disk, DiskFile, DiskName);
    mvBasic: ShowBasicViewer(Disk, DiskFile, DiskName);
    mvStringArray: ShowStringArrayViewer(Disk, DiskFile, DiskName);
    else Result := False;
  end;
end;

// The Opus files that have a viewer of their own: SCREEN$ dumps saved as CODE,
// BASIC programs and character arrays
function TfrmMain.ShowOpusFile(DiskFile: TOpusFile; const DiskName: string): boolean;
var
  Disk: TDSKDisk;
begin
  Disk := GetCurrentImage.Disk;
  Result := True;
  case DiskFile.FileType of
    oftCode:
      if TSpectrumScreen.IsValidScreenSize(DiskFile.Size) then
        ShowZXScreenViewer(Disk, DiskFile, DiskName)
      else
        Result := False;
    oftBasic: ShowBasicViewer(Disk, DiskFile, DiskName);
    oftStringArray: ShowStringArrayViewer(Disk, DiskFile, DiskName);
    else Result := False;
  end;
end;

procedure TfrmMain.OnApplicationDropFiles(Sender: TObject;
  const FileNames: array of string);
begin
  LoadFiles(FileNames);
end;

end.
