/// <summary>Fenster „Prozesse am Projekt“: Server, Index-Cache, Sperre, Prozesse und ungespeicherte Stände je
/// Arbeitsbereich.</summary>
/// <remarks>
/// Fenster „Prozesse am Projekt“ (#62), ohne Open Tools API:
///   Atlas-Server für &lt;Gruppe&gt;                       [Arbeitsbereich ▾] (ab zwei)
///   Index-Cache   3f9a…\Gruppe.idx
///   Sperre        LSP · Atlas IDE Expert (pid 4711)  [schreibt]
///   Stand         vor 12 s gespeichert · Format 17
///   Art | Client                         | Zustand
///   LSP | Atlas IDE Expert (pid 4711) (dieser Prozess) | baut Index
///   MCP | Claude Code (pid 5120)          | liest Cache
///   Index nur einmal aufgebaut · 412 Units                     3 Prozesse
///   Ungespeicherte Stände bleiben je Prozess getrennt
///   Datei | IDE (dieser Prozess) | MCP-Prozess
///   MCP-Clients sehen den gespeicherten Stand, bis die IDE speichert.
///   Protokoll (Sperr- und Cache-Ereignisse nach Zeit)
///   [Aktualisieren] [Kopieren]                                  [Schließen]
/// Die Daten kommen von atlas.server.processes (TAtlasProcessesView); die
/// ungespeicherten Dateien liefert die IDE-Schicht (Tests setzen eigene).
/// Eine Antwort, die nach dem Schließen eintrifft, wird verworfen.</remarks>
unit Atlas.IDE.Base.Platform.Diagnostics.ProcessesDialog;

interface

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Graphics,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Diagnostics.Processes,
  Atlas.Vcl.Forms.Dialog;

type
  TAtlasProcessesActions = record
    /// <summary>atlas.server.processes im Hintergrund; die Antwort (nil ohne Server) kommt im Hauptthread.</summary>
    Fetch: TProc<TProc<TJSONValue>>;
    /// <summary>Geänderte, nicht gespeicherte Dateien der IDE.</summary>
    ModifiedFiles: TFunc<TArray<string>>;
    /// <summary>Text in die Zwischenablage legen.</summary>
    CopyText: TProc<string>;
  end;

  /// <summary>Lebt, solange das Fenster lebt; Antworten prüfen es vor dem Zugriff.</summary>
  TAtlasProcessesAlive = class(TInterfacedObject)
  private
    FAlive: Boolean;
  public
    /// <summary>True, solange das Fenster lebt.</summary>
    property Alive: Boolean read FAlive write FAlive;
  end;

  TAtlasProcessesDialog = class(TAtlasDialog)
  public const
    cGap = 8;
    cLabelWidth = 90;
  private type
    /// <summary>Steuerelemente des Fensters.</summary>
    TParts = record
      Heading: TLabel;
      Choice: TComboBox;
      CacheValue: TLabel;
      LockValue: TLabel;
      WriterTag: TLabel;
      StateValue: TLabel;
      List: TListView;
      BuiltOnce: TLabel;
      Count: TLabel;
      Dirty: TListView;
      DirtyNote: TLabel;
      Log: TMemo;
      Status: TLabel;
      RefreshButton: TButton;
      CopyButton: TButton;
    end;
  private
    FActions: TAtlasProcessesActions;
    FAlive: TAtlasProcessesAlive;
    FAliveRef: IInterface;
    FWorkspaces: TArray<TAtlasProcessWorkspace>;
    FMarkdown: string;
    FParts: TParts;
    /// <summary>Kopf mit Gruppe und Auswahl, darunter Cache, Sperre und Stand.</summary>
    procedure CreateTop;
    /// <summary>Fuß mit den Knöpfen und dem Status.</summary>
    procedure CreateFoot;
    /// <summary>Protokoll unten.</summary>
    procedure CreateLog;
    /// <summary>Ungespeicherte Stände über dem Protokoll.</summary>
    procedure CreateDirty;
    /// <summary>Zähler und Prozessliste, die den Rest füllt.</summary>
    procedure CreateList;
    /// <summary>Arbeitsbereich gewechselt: zeigt den gewählten.</summary>
    procedure ChoiceChange(Sender: TObject);
    /// <summary>Knopf zum Aktualisieren: liest die Prozesse neu.</summary>
    procedure RefreshClick(Sender: TObject);
    /// <summary>Knopf zum Kopieren: reicht den Bericht als Markdown an die Zwischenablage.</summary>
    procedure CopyClick(Sender: TObject);
    /// <summary>Zeigt den Arbeitsbereich AIndex: Cache, Sperre, Stand, Prozesse und Protokoll.</summary>
    procedure ShowWorkspace(AIndex: Integer);
    /// <summary>Zeigt die ungespeicherten Dateien und den Hinweis, ob ein MCP-Prozess sie liest.</summary>
    procedure ShowDirty;
  public
    /// <summary>Fenster mit den Aktionen AActions; gelesen wird erst mit Reload.</summary>
    constructor CreateDialog(AOwner: TComponent; const AActions: TAtlasProcessesActions);
    destructor Destroy; override;
    /// <summary>Server fragen; die Antwort füllt das Fenster.</summary>
    procedure Reload;
    /// <summary>Antwort von atlas.server.processes anzeigen (nil: Server antwortet nicht).</summary>
    procedure ShowAnswer(const AAnswer: TJSONValue);
    /// <summary>Liest die Prozesse und zeigt das Fenster modal.</summary>
    class procedure Execute(const AActions: TAtlasProcessesActions); static;
    /// <summary>Gelesene Arbeitsbereiche.</summary>
    property Workspaces: TArray<TAtlasProcessWorkspace> read FWorkspaces;
    /// <summary>Bericht als Markdown.</summary>
    property Markdown: string read FMarkdown;
    /// <summary>Überschrift mit der Gruppe.</summary>
    property Heading: TLabel read FParts.Heading;
    /// <summary>Auswahl des Arbeitsbereichs, ab zwei.</summary>
    property Choice: TComboBox read FParts.Choice;
    /// <summary>Wert der Zeile Index-Cache.</summary>
    property CacheValue: TLabel read FParts.CacheValue;
    /// <summary>Wert der Zeile Sperre.</summary>
    property LockValue: TLabel read FParts.LockValue;
    /// <summary>Kennzeichen des schreibenden Prozesses.</summary>
    property WriterTag: TLabel read FParts.WriterTag;
    /// <summary>Wert der Zeile Stand.</summary>
    property StateValue: TLabel read FParts.StateValue;
    /// <summary>Liste der Prozesse.</summary>
    property List: TListView read FParts.List;
    /// <summary>Hinweis, ob der Index schon einmal gebaut wurde.</summary>
    property BuiltOnceLabel: TLabel read FParts.BuiltOnce;
    /// <summary>Zahl der Prozesse.</summary>
    property CountLabel: TLabel read FParts.Count;
    /// <summary>Liste der ungespeicherten Dateien.</summary>
    property Dirty: TListView read FParts.Dirty;
    /// <summary>Hinweis zu den ungespeicherten Dateien.</summary>
    property DirtyNote: TLabel read FParts.DirtyNote;
    /// <summary>Protokoll.</summary>
    property Log: TMemo read FParts.Log;
    /// <summary>Statuszeile.</summary>
    property StatusLabel: TLabel read FParts.Status;
    /// <summary>Knopf zum Kopieren des Berichts.</summary>
    property CopyButton: TButton read FParts.CopyButton;
  end;

implementation

uses
  Atlas.Vcl.Controls.ListView,
  Atlas.Plugin.Diagnostics.Strings,
  Atlas.Vcl.Theme.Service;

const
  // Breite der Knöpfe „Aktualisieren“ und „Schließen“ in der Fußleiste.
  cFootButtonWidth = 110;
  cButtonHeight = 28;
  // Höhe einer Textzeile und ihr Abstand nach oben und unten.
  cLabelHeight = 18;
  cLabelGap = 2;
  // Fenstergröße bei 96 dpi und kleinste Größe.
  cDialogWidth = 760;
  cDialogHeight = 680;
  cDialogMinWidth = 520;
  cDialogMinHeight = 480;
  // Kopf: Überschrift (zwei Punkt größer) und Auswahl des Arbeitsbereichs.
  cHeadHeight = 36;
  cHeadingWidth = 400;
  cHeadingHeight = 20;
  cHeadingGrowth = 2;
  cChoiceWidth = 260;
  cChoiceHeight = 24;
  // Zeilen „Cache“, „Sperre“, „Stand“.
  cInfoRowHeight = 22;
  cInfoRows = 3;
  // Fußleiste: Status rechts neben den beiden Knöpfen.
  cFootHeight = 44;
  cStatusLeft = 3 * TAtlasProcessesDialog.cGap + 2 * cFootButtonWidth;
  cStatusTop = 14;
  cStatusWidth = 300;
  // Höhen von Protokoll und ungespeicherten Ständen.
  cLogHeight = 150;
  cLogFontName = 'Consolas';
  cLogFontSize = 9;
  cDirtyHeight = 140;
  cDirtyFileWidth = 260;
  cDirtyVersionWidth = 180;
  // Zählzeile unter der Prozessliste und Spalten der Liste.
  cCountsHeight = 24;
  cCountsTop = 4;
  cBuiltOnceWidth = 400;
  cCountWidth = 200;
  cKindWidth = 60;
  cClientWidth = 380;
  cStateWidth = 160;

function NewLabel(AOwner: TComponent; AParent: TWinControl; const ACaption: string): TLabel;
begin
  Result := TLabel.Create(AOwner);
  Result.Parent := AParent;
  Result.AlignWithMargins := True;
  Result.Margins.SetBounds(Result.ScaleValue(TAtlasProcessesDialog.cGap), Result.ScaleValue(cLabelGap),
    Result.ScaleValue(TAtlasProcessesDialog.cGap), Result.ScaleValue(cLabelGap));
  Result.Caption := ACaption;
end;

/// <summary>Zeile „Name  Wert“ ab ATop (logische Pixel, 96 dpi); liefert die Beschriftung des Werts.</summary>
function NewRow(AOwner: TComponent; AParent: TWinControl; ACaption: TAtlasDiagnosticsTextId; ATop: Integer): TLabel;
var
  mName: TLabel;
begin
  mName := NewLabel(AOwner, AParent, TAtlasDiagnosticsStrings.Text(ACaption));
  mName.SetBounds(mName.ScaleValue(TAtlasProcessesDialog.cGap), mName.ScaleValue(ATop + cLabelGap),
    mName.ScaleValue(TAtlasProcessesDialog.cLabelWidth), mName.ScaleValue(cLabelHeight));
  TAtlasUiTheme.UseFontColor(mName, clGrayText);
  Result := NewLabel(AOwner, AParent, '');
  Result.Left := Result.ScaleValue(TAtlasProcessesDialog.cGap + TAtlasProcessesDialog.cLabelWidth +
    TAtlasProcessesDialog.cGap);
  Result.Top := Result.ScaleValue(ATop + cLabelGap);
end;

/// <summary>Knopf der Fußleiste an ALeft (logische Pixel, 96 dpi).</summary>
function NewButton(AOwner: TComponent; AParent: TWinControl; const ACaption: string; ALeft: Integer;
  const AClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(AOwner);
  Result.Parent := AParent;
  Result.SetBounds(Result.ScaleValue(ALeft), Result.ScaleValue(TAtlasProcessesDialog.cGap),
    Result.ScaleValue(cFootButtonWidth),
    Result.ScaleValue(cButtonHeight));
  Result.Caption := ACaption;
  Result.OnClick := AClick;
end;

/// <summary>Panel ohne Rahmen; AHeight in logischen Pixeln (96 dpi), skaliert über das Panel.</summary>
function NewPanel(AOwner: TWinControl; AAlign: TAlign; AHeight: Integer): TPanel;
begin
  Result := TPanel.Create(AOwner);
  Result.Parent := AOwner;
  Result.Align := AAlign;
  Result.Height := Result.ScaleValue(AHeight);
  Result.BevelOuter := bvNone;
end;

/// <summary>Liste in Berichtsansicht, nur zum Lesen.</summary>
function NewList(AOwner: TComponent; AParent: TWinControl): TListView;
begin
  Result := TAtlasListView.Create(AOwner);
  Result.Parent := AParent;
  Result.Align := alClient;
  Result.AlignWithMargins := True;
  Result.ViewStyle := vsReport;
  Result.ReadOnly := True;
  Result.RowSelect := True;
  // Klick auf den Spaltenkopf sortiert (#3878).
  TAtlasListView.MakeSortable(Result);
end;

/// <summary>Spalte ACaption mit der Breite AWidth (logische Pixel, 96 dpi); skaliert über AList.</summary>
procedure AddColumn(AList: TListView; ACaption: TAtlasDiagnosticsTextId; AWidth: Integer);
var
  mColumn: TListColumn;
begin
  mColumn := AList.Columns.Add;
  mColumn.Caption := TAtlasDiagnosticsStrings.Text(ACaption);
  mColumn.Width := AList.ScaleValue(AWidth);
end;

/// <summary>Eine Zeile je Prozess: Art, Client (mit Marke für den eigenen), Zustand.</summary>
procedure FillProcesses(AList: TListView; const ARows: TArray<TAtlasProcessRow>);
var
  mRow: TAtlasProcessRow;
  mItem: TListItem;
  mClient: string;
begin
  AList.Items.BeginUpdate;
  try
    for mRow in ARows do
    begin
      mItem := AList.Items.Add;
      mItem.Caption := mRow.Kind;
      mClient := mRow.Caption;
      if mRow.Own then
      begin
        mClient := mClient + TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ProcessesOwn);
      end;
      mItem.SubItems.Add(mClient);
      mItem.SubItems.Add(mRow.State);
    end;
  finally
    AList.Items.EndUpdate;
  end;
end;

{ TAtlasProcessesDialog }

constructor TAtlasProcessesDialog.CreateDialog(AOwner: TComponent; const AActions: TAtlasProcessesActions);
begin
  inherited CreateDialog(AOwner, '', 0);
  FActions := AActions;
  FAlive := TAtlasProcessesAlive.Create;
  FAlive.Alive := True;
  FAliveRef := FAlive;
  Caption := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ProcessesTitleNone);
  BorderStyle := bsSizeable;
  Width := ScaleValue(cDialogWidth);
  Height := ScaleValue(cDialogHeight);
  Constraints.MinWidth := ScaleValue(cDialogMinWidth);
  Constraints.MinHeight := ScaleValue(cDialogMinHeight);
  CreateTop;
  CreateFoot;
  // Protokoll unten, darüber die ungespeicherten Stände; die Prozessliste füllt den Rest.
  CreateLog;
  CreateDirty;
  CreateList;
  ShowDirty;
end;

destructor TAtlasProcessesDialog.Destroy;
begin
  // Spät eintreffende Antworten fassen das Fenster nicht mehr an.
  FAlive.Alive := False;
  FAliveRef := nil;
  FWorkspaces := nil;
  inherited Destroy;
end;

procedure TAtlasProcessesDialog.CreateTop;
var
  mHead, mInfo: TPanel;
begin
  // Kopf: Gruppe und (ab zwei Arbeitsbereichen) die Auswahl.
  mHead := NewPanel(Self, alTop, cHeadHeight);
  FParts.Heading := NewLabel(Self, mHead, TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ProcessesTitleNone));
  FParts.Heading.SetBounds(FParts.Heading.ScaleValue(cGap), FParts.Heading.ScaleValue(cGap + cLabelGap),
    FParts.Heading.ScaleValue(cHeadingWidth), FParts.Heading.ScaleValue(cHeadingHeight));
  FParts.Heading.Font.Style := [fsBold];
  FParts.Heading.Font.Size := FParts.Heading.Font.Size + cHeadingGrowth;
  FParts.Choice := TComboBox.Create(Self);
  FParts.Choice.Parent := mHead;
  FParts.Choice.Style := csDropDownList;
  FParts.Choice.SetBounds(mHead.Width - FParts.Choice.ScaleValue(cChoiceWidth + cGap), FParts.Choice.ScaleValue(cGap),
    FParts.Choice.ScaleValue(cChoiceWidth), FParts.Choice.ScaleValue(cChoiceHeight));
  FParts.Choice.Anchors := [akTop, akRight];
  FParts.Choice.Visible := False;
  FParts.Choice.OnChange := ChoiceChange;

  // Cache, Sperre, Stand.
  mInfo := NewPanel(Self, alTop, cInfoRows * cInfoRowHeight + cGap);
  mInfo.Top := mHead.Top + mHead.Height;
  FParts.CacheValue := NewRow(Self, mInfo, TAtlasDiagnosticsTextId.ProcessesCache, 0);
  FParts.LockValue := NewRow(Self, mInfo, TAtlasDiagnosticsTextId.ProcessesLock, cInfoRowHeight);
  FParts.WriterTag := NewLabel(Self, mInfo, TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ProcessesWrites));
  FParts.WriterTag.Font.Style := [fsBold];
  FParts.WriterTag.Visible := False;
  FParts.StateValue := NewRow(Self, mInfo, TAtlasDiagnosticsTextId.ProcessesState, 2 * cInfoRowHeight);
end;

procedure TAtlasProcessesDialog.CreateFoot;
var
  mFoot: TPanel;
  mClose: TButton;
begin
  mFoot := NewPanel(Self, alBottom, cFootHeight);
  FParts.RefreshButton := NewButton(Self, mFoot,
    TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ProcessesRefresh), cGap,
    RefreshClick);
  FParts.CopyButton := NewButton(Self, mFoot, TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ProcessesCopy),
    2 * cGap + cFootButtonWidth,
    CopyClick);
  FParts.CopyButton.Enabled := False;
  mClose := NewButton(Self, mFoot, TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ProcessesClose), 0, nil);
  mClose.Left := mFoot.Width - mClose.ScaleValue(cFootButtonWidth + cGap);
  mClose.Anchors := [akTop, akRight];
  mClose.Cancel := True;
  mClose.ModalResult := mrCancel;
  FParts.Status := NewLabel(Self, mFoot, '');
  FParts.Status.SetBounds(FParts.Status.ScaleValue(cStatusLeft), FParts.Status.ScaleValue(cStatusTop),
    FParts.Status.ScaleValue(cStatusWidth), FParts.Status.ScaleValue(cLabelHeight));
end;

procedure TAtlasProcessesDialog.CreateLog;
var
  mBox: TPanel;
begin
  mBox := NewPanel(Self, alBottom, cLogHeight);
  NewLabel(Self, mBox, TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ProcessesLog)).Align := alTop;
  FParts.Log := TMemo.Create(Self);
  FParts.Log.Parent := mBox;
  FParts.Log.Align := alClient;
  FParts.Log.AlignWithMargins := True;
  FParts.Log.Margins.SetBounds(FParts.Log.ScaleValue(cGap), FParts.Log.ScaleValue(cLabelGap),
    FParts.Log.ScaleValue(cGap), 0);
  FParts.Log.ReadOnly := True;
  FParts.Log.ScrollBars := ssBoth;
  FParts.Log.WordWrap := False;
  FParts.Log.Font.Name := cLogFontName;
  FParts.Log.Font.Size := cLogFontSize;
end;

procedure TAtlasProcessesDialog.CreateDirty;
var
  mBox: TPanel;
begin
  mBox := NewPanel(Self, alBottom, cDirtyHeight);
  NewLabel(Self, mBox, TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ProcessesDirtyCaption)).Align := alTop;
  FParts.DirtyNote := NewLabel(Self, mBox, TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ProcessesDirtyNote));
  FParts.DirtyNote.Align := alBottom;
  FParts.Dirty := NewList(Self, mBox);
  FParts.Dirty.Margins.SetBounds(FParts.Dirty.ScaleValue(cGap), FParts.Dirty.ScaleValue(cLabelGap),
    FParts.Dirty.ScaleValue(cGap), FParts.Dirty.ScaleValue(cLabelGap));
  AddColumn(FParts.Dirty, TAtlasDiagnosticsTextId.ProcessesDirtyFile, cDirtyFileWidth);
  AddColumn(FParts.Dirty, TAtlasDiagnosticsTextId.ProcessesDirtyIde, cDirtyVersionWidth);
  AddColumn(FParts.Dirty, TAtlasDiagnosticsTextId.ProcessesDirtyMcp, cDirtyVersionWidth);
end;

procedure TAtlasProcessesDialog.CreateList;
var
  mCounts: TPanel;
begin
  mCounts := NewPanel(Self, alBottom, cCountsHeight);
  FParts.BuiltOnce := NewLabel(Self, mCounts, '');
  FParts.BuiltOnce.SetBounds(FParts.BuiltOnce.ScaleValue(cGap), FParts.BuiltOnce.ScaleValue(cCountsTop),
    FParts.BuiltOnce.ScaleValue(cBuiltOnceWidth), FParts.BuiltOnce.ScaleValue(cLabelHeight));
  FParts.Count := NewLabel(Self, mCounts, '');
  FParts.Count.Alignment := taRightJustify;
  FParts.Count.AutoSize := False;
  FParts.Count.SetBounds(mCounts.Width - FParts.Count.ScaleValue(cCountWidth + cGap),
    FParts.Count.ScaleValue(cCountsTop),
    FParts.Count.ScaleValue(cCountWidth), FParts.Count.ScaleValue(cLabelHeight));
  FParts.Count.Anchors := [akTop, akRight];

  FParts.List := NewList(Self, Self);
  FParts.List.Margins.SetBounds(FParts.List.ScaleValue(cGap), 0, FParts.List.ScaleValue(cGap), 0);
  AddColumn(FParts.List, TAtlasDiagnosticsTextId.ProcessesColumnKind, cKindWidth);
  AddColumn(FParts.List, TAtlasDiagnosticsTextId.ProcessesColumnClient, cClientWidth);
  AddColumn(FParts.List, TAtlasDiagnosticsTextId.ProcessesColumnState, cStateWidth);
end;

procedure TAtlasProcessesDialog.ChoiceChange(Sender: TObject);
begin
  ShowWorkspace(FParts.Choice.ItemIndex);
end;

procedure TAtlasProcessesDialog.RefreshClick(Sender: TObject);
begin
  Reload;
end;

procedure TAtlasProcessesDialog.CopyClick(Sender: TObject);
begin
  if Assigned(FActions.CopyText) and (FMarkdown <> '') then
  begin
    FActions.CopyText(FMarkdown);
  end;
end;

procedure TAtlasProcessesDialog.ShowWorkspace(AIndex: Integer);
var
  mWorkspace: TAtlasProcessWorkspace;
  mLine: TAtlasProcessLogLine;
begin
  FParts.List.Items.BeginUpdate;
  FParts.Log.Lines.BeginUpdate;
  try
    FParts.List.Items.Clear;
    FParts.Log.Lines.Clear;
    if (AIndex < 0) or (AIndex > High(FWorkspaces)) then
    begin
      FParts.CacheValue.Caption := '';
      FParts.LockValue.Caption := '';
      FParts.StateValue.Caption := '';
      FParts.WriterTag.Visible := False;
      FParts.BuiltOnce.Caption := '';
      FParts.Count.Caption := '';
      Exit;
    end;
    mWorkspace := FWorkspaces[AIndex];
    FParts.CacheValue.Caption := mWorkspace.Cache;
    if mWorkspace.LockHolder = '' then
    begin
      FParts.LockValue.Caption := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ProcessesFree);
    end
    else
    begin
      FParts.LockValue.Caption := mWorkspace.LockHolder;
    end;
    // Marke „schreibt“ hinter dem Halter der Sperre; das Label misst sich selbst (AutoSize, ohne Fenster).
    FParts.WriterTag.Visible := mWorkspace.LockHolder <> '';
    FParts.WriterTag.Left := FParts.LockValue.Left + FParts.LockValue.Width + FParts.WriterTag.ScaleValue(2 * cGap);
    FParts.WriterTag.Top := FParts.LockValue.Top;
    FParts.StateValue.Caption := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.ProcessesSaved, [mWorkspace.Saved,
      mWorkspace.Format]);
    FillProcesses(FParts.List, mWorkspace.Processes);
    if mWorkspace.BuiltOnce then
    begin
      FParts.BuiltOnce.Caption := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.ProcessesBuiltOnce,
        [mWorkspace.Units]);
    end
    else
    begin
      FParts.BuiltOnce.Caption := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.ProcessesUnits,
        [mWorkspace.Units]);
    end;
    FParts.Count.Caption := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.ProcessesCount,
      [Length(mWorkspace.Processes)]);
    for mLine in mWorkspace.Events do
    begin
      FParts.Log.Lines.Add(mLine.Time + '  ' + mLine.Text);
    end;
  finally
    FParts.Log.Lines.EndUpdate;
    FParts.List.Items.EndUpdate;
    TAtlasListView.ResortList(FParts.List);
  end;
end;

procedure TAtlasProcessesDialog.ShowDirty;
var
  mNames: TArray<string>;
  mName, mMcp: string;
  mItem: TListItem;
  mHasMcp: Boolean;
  mWorkspace: TAtlasProcessWorkspace;
begin
  mNames := nil;
  if Assigned(FActions.ModifiedFiles) then
  begin
    mNames := TAtlasProcessesView.DirtyNames(FActions.ModifiedFiles());
  end;
  mHasMcp := False;
  for mWorkspace in FWorkspaces do
  begin
    mHasMcp := mHasMcp or mWorkspace.HasMcp;
  end;
  // Ohne MCP-Prozess gibt es niemanden, der den gespeicherten Stand liest.
  mMcp := '';
  if mHasMcp then
  begin
    mMcp := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ProcessesDirtyMcpText);
  end;
  FParts.Dirty.Items.BeginUpdate;
  try
    FParts.Dirty.Items.Clear;
    for mName in mNames do
    begin
      mItem := FParts.Dirty.Items.Add;
      mItem.Caption := mName;
      mItem.SubItems.Add(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ProcessesDirtyIdeText));
      mItem.SubItems.Add(mMcp);
    end;
  finally
    FParts.Dirty.Items.EndUpdate;
    TAtlasListView.ResortList(FParts.Dirty);
  end;
  if Length(mNames) = 0 then
  begin
    FParts.DirtyNote.Caption := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ProcessesDirtyNone);
  end
  else if mHasMcp then
  begin
    FParts.DirtyNote.Caption := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ProcessesDirtyNote);
  end
  else
  begin
    FParts.DirtyNote.Caption := '';
  end;
end;

procedure TAtlasProcessesDialog.Reload;
var
  mAlive: TAtlasProcessesAlive;
  mKeep: IInterface;
begin
  FParts.Status.Caption := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ProcessesAsking);
  ShowDirty;
  if not Assigned(FActions.Fetch) then
  begin
    Exit;
  end;
  mAlive := FAlive;
  mKeep := FAliveRef;
  FActions.Fetch(
    procedure(AAnswer: TJSONValue)
    begin
      // Keep hält die Marke am Leben, bis die Antwort da ist.
      if Assigned(mKeep) and mAlive.Alive then
      begin
        ShowAnswer(AAnswer);
      end;
    end);
end;

procedure TAtlasProcessesDialog.ShowAnswer(const AAnswer: TJSONValue);
var
  mIndex: Integer;
begin
  FWorkspaces := TAtlasProcessesView.Parse(AAnswer);
  FMarkdown := TAtlasProcessesView.Markdown(AAnswer);
  FParts.CopyButton.Enabled := FMarkdown <> '';
  if AAnswer = nil then
  begin
    FParts.Status.Caption := TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer);
  end
  else if Length(FWorkspaces) = 0 then
  begin
    FParts.Status.Caption := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ProcessesEmpty);
  end
  else
  begin
    FParts.Status.Caption := '';
  end;
  if TAtlasProcessesView.GroupName(FWorkspaces) = '' then
  begin
    FParts.Heading.Caption := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.ProcessesTitleNone);
  end
  else
  begin
    FParts.Heading.Caption := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.ProcessesTitle,
      [TAtlasProcessesView.GroupName(FWorkspaces)]);
  end;
  Caption := FParts.Heading.Caption;
  FParts.Choice.Items.BeginUpdate;
  try
    FParts.Choice.Items.Clear;
    for mIndex := 0 to High(FWorkspaces) do
    begin
      FParts.Choice.Items.Add(FWorkspaces[mIndex].Name);
    end;
  finally
    FParts.Choice.Items.EndUpdate;
  end;
  FParts.Choice.Visible := Length(FWorkspaces) > 1;
  if Length(FWorkspaces) > 0 then
  begin
    FParts.Choice.ItemIndex := 0;
  end;
  ShowWorkspace(0);
  ShowDirty;
end;

class procedure TAtlasProcessesDialog.Execute(const AActions: TAtlasProcessesActions);
var
  mDialog: TAtlasProcessesDialog;
begin
  mDialog := TAtlasProcessesDialog.CreateDialog(nil, AActions);
  try
    mDialog.Reload;
    mDialog.ShowModal;
  finally
    mDialog.Free;
  end;
end;

end.
