/// <summary>Fenster „Arbeitskopien“: Wurzel einer Gruppe mit ihren svn:externals bzw. Git-Submodulen, Kontextmenü und
/// Knopfleiste.</summary>
/// <remarks>
/// Tabelle „Arbeitskopien“ (#1292): die Wurzel einer Gruppe und ihre
/// svn:externals bzw. Git-Submodule, eingerückt unter dem Ordner darüber:
///   Arbeitskopie        Pfad im Repository         Revision        Geändert  Neu auf dem Server
///   Kasse               ^/Kasse/branches/KASSE-42  r48231          2         auf Klick
///   └ Packages\Basis    ^/Packages/Basis/trunk     r48190 · fest   0         auf Klick
/// Die IDE-Schicht füllt die Zeilen nacheinander (SetList, dann SetRow je
/// Zeile); bis dahin steht „wird ermittelt …“. „Neu auf dem Server“ fragt den
/// Server nur auf Klick („Server prüfen“, je Zeile „prüft …“). Doppelklick
/// öffnet den Ordner; das Kontextmenü bietet „Aktualisieren“ (mit den
/// Externals darunter), „Nur diese aktualisieren“ (--ignore-externals),
/// „Revision festschreiben …“ (nur Externals ohne feste Revision mit bekannter
/// Revision) und „Ordner öffnen“. Ausgeführt wird nicht hier: Die Ereignisse
/// gehen an die IDE-Schicht, die fragt, im Hintergrund arbeitet und SetBusy
/// setzt. Git kennt weder „Server prüfen“ noch „Nur … aktualisieren“.</remarks>
unit Atlas.IDE.VersionControl.WorkingCopies.Hosting.Dialog;

// Aufbau: Knopfleiste (TAtlasWorkingCopiesButtons) und Kontextmenü
// (TAtlasWorkingCopiesMenu) sind eigene Steuerelemente; ihre Ereignisse gehen
// über den Dialog an die IDE-Schicht.

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Menus,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.WorkingCopies,
  Atlas.IDE.VersionControl.WorkingCopies.Hosting.Cells,
  Atlas.Vcl.Forms.Dialog;

type
  TAtlasWorkingCopyEvent = procedure(Sender: TObject; AIndex: Integer) of object;
  TAtlasWorkingCopyUpdateEvent = procedure(Sender: TObject; AIndex: Integer; AIgnoreExternals: Boolean) of object;

  TAtlasWorkingCopiesDialog = class;

  /// <summary>Kontextmenü der Tabelle: Aktualisieren, Nur diese aktualisieren, Revision festschreiben, Ordner
  /// öffnen.</summary>
  TAtlasWorkingCopiesMenu = class(TPopupMenu)
  private
    FDialog: TAtlasWorkingCopiesDialog;
    FUpdateItem: TMenuItem;
    FUpdateOnlyItem: TMenuItem;
    FPinItem: TMenuItem;
    FOpenItem: TMenuItem;
    /// <summary>Neuer Menüeintrag mit Beschriftung ACaption und Klick AOnClick.</summary>
    function AddItem(const ACaption: string; const AOnClick: TNotifyEvent): TMenuItem;
    /// <summary>Vor dem Öffnen: Einträge nach gewählter Zeile, Lauf und Art (SVN) sichtbar bzw. freigeben.</summary>
    procedure MenuPopup(Sender: TObject);
    /// <summary>„Aktualisieren“ und „Nur diese aktualisieren“ (Sender).</summary>
    procedure UpdateItemClick(Sender: TObject);
    /// <summary>„Revision festschreiben …“: meldet die gewählte Zeile über OnPin, wenn sie festgeschrieben werden
    /// kann.</summary>
    procedure PinItemClick(Sender: TObject);
    /// <summary>„Ordner öffnen“: meldet die gewählte Zeile über OnOpenFolder.</summary>
    procedure OpenItemClick(Sender: TObject);
  public
    /// <summary>Kontextmenü für ADialog mit den vier Einträgen; „Ordner öffnen“ ist der Standard.</summary>
    constructor CreateFor(ADialog: TAtlasWorkingCopiesDialog);
    /// <summary>Eintrag „Aktualisieren“ (mit den Externals darunter).</summary>
    property UpdateItem: TMenuItem read FUpdateItem;
    /// <summary>Eintrag „Nur diese aktualisieren“ (--ignore-externals); nur bei SVN sichtbar.</summary>
    property UpdateOnlyItem: TMenuItem read FUpdateOnlyItem;
    /// <summary>Eintrag „Revision festschreiben …“; nur bei SVN sichtbar.</summary>
    property PinItem: TMenuItem read FPinItem;
    /// <summary>Eintrag „Ordner öffnen“.</summary>
    property OpenItem: TMenuItem read FOpenItem;
  end;

  /// <summary>Knopfleiste unten: Server prüfen, Alle aktualisieren, Nur … aktualisieren, Schließen.</summary>
  TAtlasWorkingCopiesButtons = class(TPanel)
  private
    FDialog: TAtlasWorkingCopiesDialog;
    FCheckButton: TButton;
    FUpdateAllButton: TButton;
    FUpdateOnlyButton: TButton;
    /// <summary>Neuer Knopf an ALeft mit Breite AWidth (unskaliert), Beschriftung ACaption und Klick
    /// AOnClick.</summary>
    function AddButton(ALeft, AWidth: Integer; const ACaption: string; const AOnClick: TNotifyEvent): TButton;
    /// <summary>„Server prüfen“: meldet über OnCheckServer, solange kein Lauf läuft.</summary>
    procedure CheckClick(Sender: TObject);
    /// <summary>„Alle aktualisieren“ und „Nur … aktualisieren“ (Sender).</summary>
    procedure UpdateClick(Sender: TObject);
  public
    /// <summary>AName: Name der Gruppe bzw. des Projekts für „Nur … aktualisieren“.</summary>
    constructor CreateFor(ADialog: TAtlasWorkingCopiesDialog; const AName: string);
    /// <summary>Git: kein „Server prüfen“, kein „Nur … aktualisieren“; Pull statt Aktualisieren.</summary>
    procedure ShowKind(ASvn, ASeveral: Boolean);
    /// <summary>Knöpfe für Prüfen und Aktualisieren freigeben bzw. sperren.</summary>
    procedure SetReady(AReady: Boolean);
    /// <summary>Knopf „Server prüfen“ (nur SVN).</summary>
    property CheckButton: TButton read FCheckButton;
    /// <summary>Knopf „Alle aktualisieren“ (Git: Pull).</summary>
    property UpdateAllButton: TButton read FUpdateAllButton;
    /// <summary>Knopf „Nur … aktualisieren“ (nur SVN mit mehreren Arbeitskopien).</summary>
    property UpdateOnlyButton: TButton read FUpdateOnlyButton;
  end;

  TAtlasWorkingCopiesDialog = class(TAtlasDialog)
  public const
    cColumnCount = TAtlasVcsWorkingCopyCells.cColumnCount;
  private
    FName: string;
    FList: TAtlasVcsWorkingCopyList;
    FHasList: Boolean;
    FChecking: TArray<Boolean>;
    FBusy: Boolean;
    FView: TListView;
    FMenu: TAtlasWorkingCopiesMenu;
    FButtons: TAtlasWorkingCopiesButtons;
    FOnCheckServer: TNotifyEvent;
    FOnUpdate: TAtlasWorkingCopyUpdateEvent;
    FOnPin: TAtlasWorkingCopyEvent;
    FOnOpenFolder: TAtlasWorkingCopyEvent;
    /// <summary>Hinweistext über der Knopfleiste anlegen.</summary>
    procedure AddHint;
    /// <summary>Tabelle mit den Spalten Arbeitskopie, Pfad, Revision, Geändert und Neu auf dem Server
    /// anlegen.</summary>
    procedure AddView;
    /// <summary>Tabelle neu füllen: alle Zeilen der Liste bzw. „wird ermittelt …“; ohne Fenster nichts.</summary>
    procedure Fill;
    /// <summary>Spalten der Zeile AIndex neu schreiben; außerhalb der Tabelle nichts.</summary>
    procedure FillRow(AIndex: Integer);
    /// <summary>Knopfleiste freigeben, wenn die Liste da ist, kein Lauf läuft und die Abfrage gelang.</summary>
    procedure UpdateButtons;
    /// <summary>Index der gewählten Zeile; -1 ohne Auswahl oder ohne Liste.</summary>
    function Selected: Integer;
    /// <summary>Ist die Arbeitskopie SVN?</summary>
    function IsSvn: Boolean;
    /// <summary>Doppelklick: meldet die gewählte Zeile über OnOpenFolder.</summary>
    procedure ViewDblClick(Sender: TObject);
  protected
    procedure CreateWnd; override;
  public
    /// <summary>AName: Name der Gruppe bzw. des Projekts (Zeile der Wurzel, Titel).</summary>
    constructor CreateDialog(AOwner: TComponent; const AName: string);
    /// <summary>Zeilen aus Collect; Revisionen und Änderungen der Externals folgen mit SetRow.</summary>
    procedure SetList(const AList: TAtlasVcsWorkingCopyList);
    /// <summary>Zeile AIndex neu (Revision, Änderungen, „Neu auf dem Server“).</summary>
    procedure SetRow(AIndex: Integer; const ARow: TAtlasVcsWorkingCopyRow);
    /// <summary>„prüft …“ in der Spalte „Neu auf dem Server“ von AIndex.</summary>
    procedure SetChecking(AIndex: Integer; AChecking: Boolean);
    /// <summary>Während eines Laufs (Aktualisieren, Festschreiben, Server prüfen) sind die Knöpfe gesperrt.
    /// </summary>
    procedure SetBusy(ABusy: Boolean);
    /// <summary>Texte der Spalten einer Zeile.</summary>
    class function Cells(AKind: TAtlasVcsKind; const ARow: TAtlasVcsWorkingCopyRow; const AName: string;
      AChecking: Boolean): TArray<string>; static;
    /// <summary>Liste der Arbeitskopien, wie zuletzt mit SetList und SetRow gesetzt.</summary>
    property List: TAtlasVcsWorkingCopyList read FList;
    /// <summary>Ein Lauf läuft; Knöpfe und Menü sind gesperrt.</summary>
    property Busy: Boolean read FBusy;
    /// <summary>Tabelle der Arbeitskopien.</summary>
    property View: TListView read FView;
    /// <summary>Kontextmenü der Tabelle.</summary>
    property Menu: TAtlasWorkingCopiesMenu read FMenu;
    /// <summary>Knopfleiste unten.</summary>
    property Buttons: TAtlasWorkingCopiesButtons read FButtons;
    /// <summary>„Server prüfen“ geklickt.</summary>
    property OnCheckServer: TNotifyEvent read FOnCheckServer write FOnCheckServer;
    /// <summary>AIndex: Zeile (0 = Wurzel); AIgnoreExternals: ohne die Externals darunter.</summary>
    property OnUpdate: TAtlasWorkingCopyUpdateEvent read FOnUpdate write FOnUpdate;
    /// <summary>„Revision festschreiben …“ für die Zeile AIndex.</summary>
    property OnPin: TAtlasWorkingCopyEvent read FOnPin write FOnPin;
    /// <summary>„Ordner öffnen“ oder Doppelklick auf die Zeile AIndex.</summary>
    property OnOpenFolder: TAtlasWorkingCopyEvent read FOnOpenFolder write FOnOpenFolder;
  end;

implementation

uses
  Atlas.Vcl.Controls.ListView,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.WorkingCopies.Hosting.Texts,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Theme.Scaling;

const
  cGap = 8;
  cButtonWidth = 180;
  cCheckWidth = 120;
  cCloseWidth = 100;
  cButtonTop = 8;
  cButtonHeight = 28;
  /// <summary>Höhe der Leiste mit den Knöpfen.</summary>
  cButtonBarHeight = 44;
  /// <summary>Anfangs- und Mindestgröße des Fensters.</summary>
  cDialogWidth = 860;
  cDialogHeight = 380;
  cDialogMinWidth = 560;
  cDialogMinHeight = 240;

{ TAtlasWorkingCopiesMenu }

constructor TAtlasWorkingCopiesMenu.CreateFor(ADialog: TAtlasWorkingCopiesDialog);
begin
  inherited Create(ADialog);
  FDialog := ADialog;
  OnPopup := MenuPopup;
  FUpdateItem := AddItem(TAtlasVcsWorkingCopiesTexts.Text(TAtlasVcsWorkingCopiesTextId.VcsWorkingCopiesMenuUpdate),
    UpdateItemClick);
  FUpdateOnlyItem := AddItem(TAtlasVcsWorkingCopiesTexts.Text(
    TAtlasVcsWorkingCopiesTextId.VcsWorkingCopiesMenuUpdateOnly), UpdateItemClick);
  FPinItem := AddItem(TAtlasVcsWorkingCopiesTexts.Text(TAtlasVcsWorkingCopiesTextId.VcsWorkingCopiesMenuPin),
    PinItemClick);
  FOpenItem := AddItem(TAtlasVcsWorkingCopiesTexts.Text(TAtlasVcsWorkingCopiesTextId.VcsWorkingCopiesMenuOpenFolder),
    OpenItemClick);
  FOpenItem.Default := True;
end;

function TAtlasWorkingCopiesMenu.AddItem(const ACaption: string; const AOnClick: TNotifyEvent): TMenuItem;
begin
  Result := TMenuItem.Create(Owner);
  Result.Caption := ACaption;
  Result.OnClick := AOnClick;
  Items.Add(Result);
end;

procedure TAtlasWorkingCopiesMenu.MenuPopup(Sender: TObject);
var
  mRow: Integer;
  mReady: Boolean;
begin
  mRow := FDialog.Selected;
  mReady := (mRow >= 0) and not FDialog.FBusy;
  FUpdateItem.Enabled := mReady;
  FUpdateOnlyItem.Visible := FDialog.IsSvn;
  FUpdateOnlyItem.Enabled := mReady;
  FPinItem.Visible := FDialog.IsSvn;
  FPinItem.Enabled := mReady and FDialog.FList.Rows[mRow].CanPin;
  FOpenItem.Enabled := mRow >= 0;
end;

procedure TAtlasWorkingCopiesMenu.UpdateItemClick(Sender: TObject);
begin
  if not FDialog.FBusy and (FDialog.Selected >= 0) and Assigned(FDialog.FOnUpdate) then
  begin
    FDialog.FOnUpdate(FDialog, FDialog.Selected, Sender = FUpdateOnlyItem);
  end;
end;

procedure TAtlasWorkingCopiesMenu.PinItemClick(Sender: TObject);
begin
  if not FDialog.FBusy and (FDialog.Selected >= 0) and FDialog.FList.Rows[FDialog.Selected].CanPin and
    Assigned(FDialog.FOnPin) then
  begin
    FDialog.FOnPin(FDialog, FDialog.Selected);
  end;
end;

procedure TAtlasWorkingCopiesMenu.OpenItemClick(Sender: TObject);
begin
  if (FDialog.Selected >= 0) and Assigned(FDialog.FOnOpenFolder) then
  begin
    FDialog.FOnOpenFolder(FDialog, FDialog.Selected);
  end;
end;

{ TAtlasWorkingCopiesButtons }

constructor TAtlasWorkingCopiesButtons.CreateFor(ADialog: TAtlasWorkingCopiesDialog; const AName: string);
var
  mClose: TButton;
begin
  inherited Create(ADialog);
  FDialog := ADialog;
  Parent := ADialog;
  Align := alBottom;
  Height := ScaleValue(cButtonBarHeight);
  BevelOuter := bvNone;
  FCheckButton := AddButton(cGap, cCheckWidth, TAtlasVcsWorkingCopiesTexts.Text(
    TAtlasVcsWorkingCopiesTextId.VcsWorkingCopiesCheckServer),
    CheckClick);
  FUpdateAllButton := AddButton(cGap + cCheckWidth + cGap, cButtonWidth,
    TAtlasVcsWorkingCopiesTexts.Text(TAtlasVcsWorkingCopiesTextId.VcsWorkingCopiesUpdateAll), UpdateClick);
  FUpdateOnlyButton := AddButton(cGap + cCheckWidth + cGap + cButtonWidth + cGap, cButtonWidth,
    TAtlasVcsWorkingCopiesTexts.Fmt(TAtlasVcsWorkingCopiesTextId.VcsWorkingCopiesUpdateOnly, [AName]), UpdateClick);
  mClose := AddButton(0, cCloseWidth, TAtlasVcsWorkingCopiesTexts.Text(
    TAtlasVcsWorkingCopiesTextId.VcsWorkingCopiesClose), nil);
  mClose.Left := Width - ScaleValue(cCloseWidth + cGap);
  mClose.Anchors := [akTop, akRight];
  mClose.Cancel := True;
  mClose.ModalResult := mrCancel;
end;

function TAtlasWorkingCopiesButtons.AddButton(ALeft, AWidth: Integer; const ACaption: string;
  const AOnClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(Owner);
  Result.Parent := Self;
  TAtlasControlScaling.Place(Result, ALeft, cButtonTop, AWidth, cButtonHeight);
  Result.Caption := ACaption;
  Result.OnClick := AOnClick;
end;

procedure TAtlasWorkingCopiesButtons.CheckClick(Sender: TObject);
begin
  if not FDialog.FBusy and Assigned(FDialog.FOnCheckServer) then
  begin
    FDialog.FOnCheckServer(FDialog);
  end;
end;

procedure TAtlasWorkingCopiesButtons.UpdateClick(Sender: TObject);
begin
  if not FDialog.FBusy and FDialog.FHasList and Assigned(FDialog.FOnUpdate) then
  begin
    FDialog.FOnUpdate(FDialog, 0, Sender = FUpdateOnlyButton);
  end;
end;

procedure TAtlasWorkingCopiesButtons.ShowKind(ASvn, ASeveral: Boolean);
begin
  FCheckButton.Visible := ASvn;
  FUpdateOnlyButton.Visible := ASvn and ASeveral;
  if ASvn then
  begin
    FUpdateAllButton.Caption := TAtlasVcsWorkingCopiesTexts.Text(
      TAtlasVcsWorkingCopiesTextId.VcsWorkingCopiesUpdateAll);
  end
  else
  begin
    FUpdateAllButton.Caption := TAtlasStrings.Text(TAtlasTextId.WelcomeQuickPull);
  end;
end;

procedure TAtlasWorkingCopiesButtons.SetReady(AReady: Boolean);
begin
  FCheckButton.Enabled := AReady;
  FUpdateAllButton.Enabled := AReady;
  FUpdateOnlyButton.Enabled := AReady;
end;

{ TAtlasWorkingCopiesDialog }

constructor TAtlasWorkingCopiesDialog.CreateDialog(AOwner: TComponent; const AName: string);
begin
  inherited CreateDialog(AOwner, '', 0);
  FName := AName;
  FList := TAtlasVcsWorkingCopyList.Empty;
  Caption := TAtlasVcsWorkingCopiesTexts.Fmt(TAtlasVcsWorkingCopiesTextId.VcsWorkingCopiesTitle, [AName]);
  BorderStyle := bsSizeable;
  BorderIcons := [biSystemMenu];
  Width := ScaleValue(cDialogWidth);
  Height := ScaleValue(cDialogHeight);
  Constraints.MinWidth := ScaleValue(cDialogMinWidth);
  Constraints.MinHeight := ScaleValue(cDialogMinHeight);
  // Unten zuerst: die Knöpfe bleiben beim Verkleinern sichtbar.
  FButtons := TAtlasWorkingCopiesButtons.CreateFor(Self, AName);
  AddHint;
  FMenu := TAtlasWorkingCopiesMenu.CreateFor(Self);
  AddView;
  UpdateButtons;
end;

procedure TAtlasWorkingCopiesDialog.CreateWnd;
begin
  inherited;
  // Zeilen einer Liste brauchen ein Fenster: hier (und bei jedem neuen Fenster) füllen.
  Fill;
end;

procedure TAtlasWorkingCopiesDialog.AddHint;
var
  mHint: TLabel;
begin
  mHint := TAtlasWrapLabel.Create(Self);
  mHint.Parent := Self;
  mHint.Align := alBottom;
  mHint.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(mHint, cGap, 2, cGap, 2);
  mHint.Caption := TAtlasVcsWorkingCopiesTexts.Text(TAtlasVcsWorkingCopiesTextId.VcsWorkingCopiesHint);
end;

procedure TAtlasWorkingCopiesDialog.AddView;
const
  // Breiten der Spalten Kopie, Pfad, Revision, Geändert, Eingehend.
  cColumnWidths: array[0..4] of Integer = (200, 260, 120, 70, 130);
var
  mColumn: TListColumn;
  mIndex: Integer;
  mCaptions: TArray<TAtlasVcsWorkingCopiesTextId>;
begin
  FView := TAtlasListView.Create(Self);
  FView.Parent := Self;
  FView.Align := alClient;
  FView.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FView, cGap, cGap, cGap, 0);
  FView.ViewStyle := vsReport;
  FView.ReadOnly := True;
  FView.RowSelect := True;
  FView.HideSelection := False;
  FView.PopupMenu := FMenu;
  FView.OnDblClick := ViewDblClick;
  mCaptions := TArray<TAtlasVcsWorkingCopiesTextId>.Create(TAtlasVcsWorkingCopiesTextId.VcsWorkingCopiesColumnCopy,
    TAtlasVcsWorkingCopiesTextId.VcsWorkingCopiesColumnPath,
      TAtlasVcsWorkingCopiesTextId.VcsWorkingCopiesColumnRevision,
    TAtlasVcsWorkingCopiesTextId.VcsWorkingCopiesColumnChanged,
      TAtlasVcsWorkingCopiesTextId.VcsWorkingCopiesColumnIncoming);
  for mIndex := 0 to High(mCaptions) do
  begin
    mColumn := FView.Columns.Add;
    mColumn.Caption := TAtlasVcsWorkingCopiesTexts.Text(mCaptions[mIndex]);
    mColumn.Width := FView.ScaleValue(cColumnWidths[mIndex]);
  end;
end;

procedure TAtlasWorkingCopiesDialog.Fill;
var
  mIndex: Integer;
begin
  // Die Liste braucht ein Fenster; hat der Dialog schon eines, auch die Liste anlegen.
  if not FView.HandleAllocated then
  begin
    if not HandleAllocated then
    begin
      Exit;
    end;
    FView.HandleNeeded;
  end;
  FView.Items.BeginUpdate;
  try
    FView.Items.Clear;
    if FHasList then
    begin
      for mIndex := 0 to High(FList.Rows) do
      begin
        FView.Items.Add;
        FillRow(mIndex);
      end;
    end
    else
    begin
      FView.Items.Add.Caption := TAtlasVcsWorkingCopiesTexts.Text(TAtlasVcsWorkingCopiesTextId.VcsWorkingCopiesLoading);
    end;
  finally
    FView.Items.EndUpdate;
  end;
  if FView.Items.Count > 0 then
  begin
    FView.Items[0].Selected := True;
  end;
end;

procedure TAtlasWorkingCopiesDialog.FillRow(AIndex: Integer);
var
  mCells: TArray<string>;
  mItem: TListItem;
  mColumn: Integer;
  mChecking: Boolean;
begin
  if not FView.HandleAllocated or (AIndex < 0) or (AIndex >= FView.Items.Count) or (AIndex > High(FList.Rows)) then
  begin
    Exit;
  end;
  mChecking := (AIndex <= High(FChecking)) and FChecking[AIndex];
  mCells := Cells(FList.Kind, FList.Rows[AIndex], FName, mChecking);
  mItem := FView.Items[AIndex];
  mItem.Caption := mCells[0];
  mItem.SubItems.BeginUpdate;
  try
    mItem.SubItems.Clear;
    for mColumn := 1 to High(mCells) do
    begin
      mItem.SubItems.Add(mCells[mColumn]);
    end;
  finally
    mItem.SubItems.EndUpdate;
  end;
end;

procedure TAtlasWorkingCopiesDialog.UpdateButtons;
begin
  FButtons.SetReady(FHasList and not FBusy and (FList.Outcome = TAtlasVcsOutcome.Ok));
end;

function TAtlasWorkingCopiesDialog.Selected: Integer;
begin
  Result := -1;
  if FHasList and (FView.Selected <> nil) and (FView.Selected.Index <= High(FList.Rows)) then
  begin
    Result := FView.Selected.Index;
  end;
end;

function TAtlasWorkingCopiesDialog.IsSvn: Boolean;
begin
  Result := FList.Kind = TAtlasVcsKind.Svn;
end;

procedure TAtlasWorkingCopiesDialog.ViewDblClick(Sender: TObject);
begin
  if (Selected >= 0) and Assigned(FOnOpenFolder) then
  begin
    FOnOpenFolder(Self, Selected);
  end;
end;

procedure TAtlasWorkingCopiesDialog.SetList(const AList: TAtlasVcsWorkingCopyList);
begin
  FList := AList;
  FList.Rows := Copy(AList.Rows);
  FHasList := True;
  SetLength(FChecking, Length(FList.Rows));
  FButtons.ShowKind(IsSvn, FList.Several);
  Fill;
  UpdateButtons;
end;

procedure TAtlasWorkingCopiesDialog.SetRow(AIndex: Integer; const ARow: TAtlasVcsWorkingCopyRow);
begin
  if (AIndex < 0) or (AIndex > High(FList.Rows)) then
  begin
    Exit;
  end;
  FList.Rows[AIndex] := ARow;
  FillRow(AIndex);
end;

procedure TAtlasWorkingCopiesDialog.SetChecking(AIndex: Integer; AChecking: Boolean);
begin
  if (AIndex < 0) or (AIndex > High(FChecking)) then
  begin
    Exit;
  end;
  FChecking[AIndex] := AChecking;
  FillRow(AIndex);
end;

procedure TAtlasWorkingCopiesDialog.SetBusy(ABusy: Boolean);
begin
  FBusy := ABusy;
  UpdateButtons;
end;

class function TAtlasWorkingCopiesDialog.Cells(AKind: TAtlasVcsKind; const ARow: TAtlasVcsWorkingCopyRow;
  const AName: string; AChecking: Boolean): TArray<string>;
begin
  Result := TAtlasVcsWorkingCopyCells.Cells(AKind, ARow, AName, AChecking);
end;

end.
