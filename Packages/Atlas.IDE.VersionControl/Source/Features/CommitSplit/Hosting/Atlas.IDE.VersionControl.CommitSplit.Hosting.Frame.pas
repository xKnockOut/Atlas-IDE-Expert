/// <summary>Inhalt des Fensters „Atlas-Commits aufteilen“ (#2589), reine VCL: Befehle, Meldung, Baum der Gruppen,
/// Status- und Tastenzeile, darunter die Nachricht der gewählten Gruppe bzw. die Zeilen des gewählten Blocks.</summary>
/// <remarks>
/// Verschoben wird mit der Maus, über „Verschieben nach“ oder mit Strg+M, umbenannt mit F2 in der Nachricht. Die Tasten
/// stehen als Kürzel im Kontextmenü des Baums, weil die IDE sonst ihre eigenen vorzieht. Was gilt, entscheidet der
/// Ablauf (Hosting.Session) über die Rückrufe und zeigt den neuen Stand mit ShowView. Wird das Fenster niedrig, gibt
/// zuerst die Nachricht Höhe ab. Die DFM ist leer, weil TCustomFrame.Create für abgeleitete Frames eine Ressource
/// verlangt. Der Baum hält seine Knoten im Fenster: gefüllt wird erst mit Fenster (CreateWnd).</remarks>
unit Atlas.IDE.VersionControl.CommitSplit.Hosting.Frame;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Forms,
  Vcl.Menus,
  Atlas.Vcl.Controls.EmptyNote,
  Atlas.Vcl.Controls.StatusLine,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.IDE.VersionControl.CommitSplit.Contract,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Cells,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.MessageEdit,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Tree;

type
  /// <summary>Was das Fenster auslöst; setzt der Ablauf. Indizes meinen TAtlasCommitSplitData.Blocks bzw. Groups.
  /// </summary>
  TAtlasCommitSplitHandlers = record
    /// <summary>„Commits anlegen“.</summary>
    Apply: TProc;
    /// <summary>„Rückgängig“.</summary>
    Undo: TProc;
    /// <summary>„Neu vorschlagen“.</summary>
    Propose: TProc;
    /// <summary>„Abbrechen“ beim Laden.</summary>
    Stop: TProc;
    /// <summary>Blöcke in eine Gruppe verschieben (cAtlasSplitSkipped: nicht aufnehmen).</summary>
    Move: TProc<TArray<Integer>, Integer>;
    /// <summary>Blöcke in eine neue Gruppe verschieben.</summary>
    Group: TProc<TArray<Integer>>;
    /// <summary>Gruppe früher (-1) oder später (1) einordnen.</summary>
    Shift: TProc<Integer, Integer>;
    /// <summary>Neue Nachricht einer Gruppe.</summary>
    Word: TProc<Integer, string>;
    /// <summary>Block im Editor öffnen.</summary>
    Open: TProc<Integer>;
  end;

  /// <summary>Was das Fenster zeigt.</summary>
  TAtlasCommitSplitView = record
    /// <summary>Aufteilung.</summary>
    Data: TAtlasCommitSplitData;
    /// <summary>Name des Projekts für die Statuszeile.</summary>
    Name: string;
    /// <summary>Angelegte Commits bzw. Änderungslisten je Gruppe; nil davor.</summary>
    Commits: TArray<string>;
    /// <summary>Meldung über dem Baum.</summary>
    Note: TAtlasSplitNote;
    /// <summary>Text statt des Baums (lädt, Fehler); '' zeigt den Baum.</summary>
    Notice: string;
    /// <summary>Anlegen oder Zurücknehmen läuft: alles gesperrt.</summary>
    Busy: Boolean;
    /// <summary>Der Server rechnet noch: „Commits anlegen“ gesperrt.</summary>
    Waiting: Boolean;
    /// <summary>Die letzte Aufteilung lässt sich zurücknehmen.</summary>
    CanUndo: Boolean;
  end;

  /// <summary>Frame des Fensters „Atlas-Commits aufteilen“.</summary>
  TAtlasCommitSplitFrame = class(TFrame)
  private type
    /// <summary>Steuerelemente des Frames.</summary>
    TParts = record
      Commands: TFlowPanel;
      Apply: TButton;
      Undo: TButton;
      Move: TButton;
      Group: TButton;
      Propose: TButton;
      Note: TAtlasWrapLabel;
      /// <summary>Baum mit Status- und Tastenzeile; nimmt den übrigen Platz.</summary>
      Body: TPanel;
      Tree: TTreeView;
      Rows: TAtlasCommitSplitTree;
      Empty: TAtlasEmptyNote;
      Status: TAtlasStatusLabel;
      Keys: TAtlasWrapLabel;
      /// <summary>Überschrift und Text unter dem Teiler.</summary>
      Side: TPanel;
      Caption: TLabel;
      Memo: TMemo;
      Message: TAtlasCommitSplitMessageEdit;
      Menu: TPopupMenu;
      MenuOpen: TMenuItem;
      MenuRename: TMenuItem;
      MenuMove: TMenuItem;
      MenuUp: TMenuItem;
      MenuDown: TMenuItem;
      MenuSkip: TMenuItem;
      /// <summary>Ziele von „Verschieben nach“; wird bei jedem Öffnen neu gefüllt.</summary>
      Targets: TPopupMenu;
      /// <summary>Kennung der Stände, für die Targets gefüllt ist.</summary>
      TargetStamp: string;
    end;

    /// <summary>Ereignisse der Steuerelemente; gehört dem Frame.</summary>
    TEvents = class(TComponent)
    private
      FFrame: TAtlasCommitSplitFrame;
    public
      /// <summary>Erzeugt die Ereignisse des Frames AFrame; der Frame ist Besitzer.</summary>
      constructor Create(AFrame: TAtlasCommitSplitFrame); reintroduce;
      /// <summary>„Commits anlegen“.</summary>
      procedure ApplyClick(Sender: TObject);
      /// <summary>„Rückgängig“.</summary>
      procedure UndoClick(Sender: TObject);
      /// <summary>„Neu vorschlagen“.</summary>
      procedure ProposeClick(Sender: TObject);
      /// <summary>„Verschieben nach“ als Knopf: Ziele darunter.</summary>
      procedure MoveClick(Sender: TObject);
      /// <summary>„Verschieben nach“ im Menü bzw. Strg+M: Ziele unter der Zeile.</summary>
      procedure MoveKey(Sender: TObject);
      /// <summary>Gilt der Eintrag Sender noch? Ein Ziel von „Verschieben nach“ nicht mehr, wenn seit dem Öffnen eine
      /// andere Aufteilung kam: Auswahl und Nummern der Gruppen sind dann andere.</summary>
      function IsCurrent(Sender: TObject): Boolean;
      /// <summary>Ziel gewählt oder „Nicht aufnehmen“ im Kontextmenü; Tag des Eintrags ist die Gruppe.</summary>
      procedure TargetClick(Sender: TObject);
      /// <summary>„Neue Gruppe“ als Knopf und als Ziel.</summary>
      procedure GroupClick(Sender: TObject);
      /// <summary>„Im Editor öffnen“.</summary>
      procedure OpenClick(Sender: TObject);
      /// <summary>„Umbenennen“.</summary>
      procedure RenameClick(Sender: TObject);
      /// <summary>„Nach oben“ und „Nach unten“; Tag des Eintrags ist die Richtung.</summary>
      procedure ShiftClick(Sender: TObject);
      /// <summary>Gezogene Höhe der Nachricht merken.</summary>
      procedure SplitterMoved(Sender: TObject);
    end;
  private
    FParts: TParts;
    FView: TAtlasCommitSplitView;
    FHandlers: TAtlasCommitSplitHandlers;
    /// <summary>Zuletzt gezogene Höhe der Nachricht samt Überschrift, Pixel.</summary>
    FSideWanted: Integer;
  protected
    /// <summary>Füllt den Baum, der seine Knoten im Fenster hält.</summary>
    procedure CreateWnd; override;
    /// <summary>Höhe der Nachricht an den Platz anpassen.</summary>
    procedure Resize; override;
    /// <summary>Gemerkte Höhe der Nachricht mitskalieren.</summary>
    procedure ChangeScale(AM, AD: Integer; AIsDpiChange: Boolean); override;
  public
    /// <summary>Baut die Steuerelemente; ohne Bind bleibt das Fenster leer.</summary>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Rückrufe des Ablaufs einsetzen.</summary>
    procedure Bind(const AHandlers: TAtlasCommitSplitHandlers);
    /// <summary>Rückrufe lösen (beim Anhalten des Moduls); danach bewirkt kein Klick mehr etwas.</summary>
    procedure Unbind;
    /// <summary>AView zeigen; Auswahl und aufgeklappte Gruppen bleiben, solange die Stände dieselben sind.</summary>
    procedure ShowView(const AView: TAtlasCommitSplitView);
    /// <summary>Titel und Nachricht der Gruppe AGroup aus AData übernehmen, ohne den Baum neu aufzubauen.</summary>
    procedure SetWords(const AData: TAtlasCommitSplitData; AGroup: Integer);
    /// <summary>Gruppe AGroup auswählen und ihren Titel zum Ändern anbieten.</summary>
    procedure EditTitle(AGroup: Integer);
    /// <summary>Fokus in den Baum, wenn möglich.</summary>
    procedure FocusTree;
    /// <summary>Gezeigter Stand.</summary>
    property View: TAtlasCommitSplitView read FView;
    /// <summary>Baum.</summary>
    property Tree: TTreeView read FParts.Tree;
    /// <summary>Nachricht bzw. Zeilen.</summary>
    property Memo: TMemo read FParts.Memo;
    /// <summary>Überschrift darüber.</summary>
    property MemoCaption: TLabel read FParts.Caption;
    /// <summary>Knopf „Commits anlegen“.</summary>
    property ApplyButton: TButton read FParts.Apply;
    /// <summary>Knopf „Rückgängig“.</summary>
    property UndoButton: TButton read FParts.Undo;
    /// <summary>Knopf „Verschieben nach“.</summary>
    property MoveButton: TButton read FParts.Move;
    /// <summary>Knopf „Neue Gruppe“.</summary>
    property GroupButton: TButton read FParts.Group;
    /// <summary>Knopf „Neu vorschlagen“, beim Laden „Abbrechen“.</summary>
    property ProposeButton: TButton read FParts.Propose;
    /// <summary>Meldung über dem Baum.</summary>
    property NoteLabel: TAtlasWrapLabel read FParts.Note;
    /// <summary>Text statt des Baums.</summary>
    property EmptyNote: TAtlasEmptyNote read FParts.Empty;
    /// <summary>Statuszeile.</summary>
    property StatusLabel: TAtlasStatusLabel read FParts.Status;
    /// <summary>Kontextmenü des Baums.</summary>
    property TreeMenu: TPopupMenu read FParts.Menu;
    /// <summary>Ziele von „Verschieben nach“.</summary>
    property TargetMenu: TPopupMenu read FParts.Targets;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  System.UITypes,
  Vcl.Graphics,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Theme.Service,
  Atlas.Vcl.Controls.BarCustomizer,
  Atlas.Vcl.Controls.Helpers,
  Atlas.Vcl.Controls.Menus,
  Atlas.Vcl.Controls.SplitPane,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Texts;

{$R *.dfm}

const
  /// <summary>Breiten der Knöpfe bei 96 dpi: längster Text beider Sprachen plus Rand.</summary>
  cApplyWidth = 180;
  cUndoWidth = 95;
  cMoveWidth = 135;
  cGroupWidth = 105;
  cProposeWidth = 120;
  /// <summary>Höhen bei 96 dpi: Nachricht samt Überschrift anfangs und mindestens, Baum mit Status- und Tastenzeile
  /// mindestens, Teiler.</summary>
  cSideHeight = 140;
  cMinSideHeight = 80;
  cMinBodyHeight = 160;
  cSplitterHeight = 4;
  /// <summary>Lage der Zeilen: alTop und alBottom ordnen nach Top.</summary>
  cNoteTop = 100;
  cStatusTop = 2000;
  cKeysTop = 3000;
  /// <summary>Richtung von „Nach oben“ und „Nach unten“.</summary>
  cUp = -1;
  cDown = 1;
  /// <summary>Zeichen für ein Aufklappmenü am Knopftext.</summary>
  cDropDown = ' ▾';

type
  TSplitFrame = TAtlasCommitSplitFrame;

/// <summary>Kurzform für den Text AId.</summary>
function T(AId: TAtlasCommitSplitTextId): string;
begin
  Result := TAtlasCommitSplitTexts.Text(AId);
end;

{ Zustand }

/// <summary>Lässt sich die Aufteilung gerade ändern? Nicht beim Anlegen und nicht danach.</summary>
function CanEdit(AFrame: TSplitFrame): Boolean;
begin
  Result := (AFrame.FView.Data.Status = TAtlasCommitSplitStatus.Ready) and (AFrame.FView.Notice = '') and
    not AFrame.FView.Busy and (AFrame.FView.Commits = nil);
end;

/// <summary>Rechnet der Server an einem Vorschlag, und es gibt noch keine Aufteilung?</summary>
function IsLoading(AFrame: TSplitFrame): Boolean;
begin
  Result := AFrame.FView.Waiting and (AFrame.FView.Data.Status <> TAtlasCommitSplitStatus.Ready);
end;

/// <summary>Ist AGroup die Gruppe mit dem Index von Git? Ihre Blöcke und ihr Platz sind fest.</summary>
function IsStaged(AFrame: TSplitFrame; AGroup: Integer): Boolean;
begin
  Result := (AGroup >= 0) and (AGroup <= High(AFrame.FView.Data.Groups)) and
    (AFrame.FView.Data.Groups[AGroup].Kind = cAtlasSplitStaged);
end;

/// <summary>Gewählte Blöcke, die sich verschieben lassen.</summary>
function MovableBlocks(AFrame: TSplitFrame): TArray<Integer>;
var
  mRow: TAtlasSplitRow;
begin
  Result := nil;
  for mRow in AFrame.FParts.Rows.SelectedRows do
  begin
    if not IsStaged(AFrame, mRow.Group) then
    begin
      Result := Result + mRow.Blocks;
    end;
  end;
end;

/// <summary>Gruppe der Zeile mit dem Fokus; cAtlasSplitSkipped ohne.</summary>
function CurrentGroup(AFrame: TSplitFrame): Integer;
var
  mRow: TAtlasSplitRow;
begin
  Result := cAtlasSplitSkipped;
  if AFrame.FParts.Rows.Current(mRow) then
  begin
    Result := mRow.Group;
  end;
end;

/// <summary>Lässt sich die Gruppe AGroup um ADelta verschieben?</summary>
function CanShift(AFrame: TSplitFrame; AGroup, ADelta: Integer): Boolean;
var
  mTarget: Integer;
begin
  mTarget := AGroup + ADelta;
  Result := (AGroup >= 0) and (mTarget >= 0) and (mTarget <= High(AFrame.FView.Data.Groups)) and
    not IsStaged(AFrame, AGroup) and not IsStaged(AFrame, mTarget);
end;

{ Anzeige }

/// <summary>Knöpfe und Menü nach Auswahl und Zustand sperren.</summary>
procedure UpdateCommands(AFrame: TSplitFrame);
var
  mEdit, mMove: Boolean;
  mGroup: Integer;
  mRow: TAtlasSplitRow;
begin
  mEdit := CanEdit(AFrame);
  mMove := mEdit and (MovableBlocks(AFrame) <> nil);
  mGroup := CurrentGroup(AFrame);
  AFrame.FParts.Apply.Enabled := mEdit and not AFrame.FView.Waiting and (AFrame.FView.Data.Groups <> nil);
  AFrame.FParts.Undo.Enabled := AFrame.FView.CanUndo and not AFrame.FView.Busy;
  AFrame.FParts.Propose.Enabled := not AFrame.FView.Busy;
  if IsLoading(AFrame) then
  begin
    AFrame.FParts.Propose.Caption := T(TAtlasCommitSplitTextId.StopLoading);
  end
  else
  begin
    AFrame.FParts.Propose.Caption := T(TAtlasCommitSplitTextId.Propose);
  end;
  AFrame.FParts.Move.Enabled := mMove;
  AFrame.FParts.Group.Enabled := mMove;
  AFrame.FParts.MenuMove.Enabled := mMove;
  AFrame.FParts.MenuSkip.Enabled := mMove;
  AFrame.FParts.MenuOpen.Enabled := AFrame.FParts.Rows.Current(mRow) and (mRow.Kind = TAtlasSplitRowKind.Block);
  AFrame.FParts.MenuRename.Enabled := mEdit and (mGroup >= 0);
  AFrame.FParts.MenuUp.Enabled := mEdit and CanShift(AFrame, mGroup, cUp);
  AFrame.FParts.MenuDown.Enabled := mEdit and CanShift(AFrame, mGroup, cDown);
end;

/// <summary>Nachricht bzw. Zeilen zur Zeile mit dem Fokus.</summary>
procedure UpdateMessage(AFrame: TSplitFrame);
var
  mRow: TAtlasSplitRow;
begin
  if (AFrame.FView.Notice = '') and AFrame.FParts.Rows.Current(mRow) then
  begin
    AFrame.FParts.Message.ShowRow(AFrame.FView.Data, mRow, CanEdit(AFrame));
  end
  else
  begin
    AFrame.FParts.Message.Clear;
  end;
end;

/// <summary>Meldung über dem Baum in der Farbe ihres Gewichts.</summary>
procedure UpdateNote(AFrame: TSplitFrame);
var
  mNote: TAtlasWrapLabel;
begin
  mNote := AFrame.FParts.Note;
  case AFrame.FView.Note.Level of
    TAtlasSplitNoteLevel.Warning:
      TAtlasUiTheme.UseFontColor(mNote, TAtlasUiTheme.TextColor(TAtlasSignalKind.Warn));
    TAtlasSplitNoteLevel.Error:
      TAtlasUiTheme.UseFontColor(mNote, TAtlasUiTheme.TextColor(TAtlasSignalKind.Error));
  else
    TAtlasUiTheme.UseFontColor(mNote, clGrayText);
  end;
  mNote.Caption := AFrame.FView.Note.Text;
  mNote.Visible := AFrame.FView.Note.Text <> '';
end;

/// <summary>Höhe der Nachricht an den Platz neben dem Baum anpassen.</summary>
procedure FitSide(AFrame: TSplitFrame);
var
  mHeight: Integer;
begin
  mHeight := TAtlasSplitPane.SideSize(AFrame.FParts.Body.Height + AFrame.FParts.Side.Height, AFrame.FSideWanted,
    AFrame.ScaleValue(cMinBodyHeight), AFrame.ScaleValue(cMinSideHeight));
  if mHeight <> AFrame.FParts.Side.Height then
  begin
    AFrame.FParts.Side.Height := mHeight;
  end;
end;

/// <summary>Baum bzw. Text an seiner Stelle, Meldung, Nachricht und Befehle nach FView.</summary>
procedure ShowAll(AFrame: TSplitFrame);
var
  mText: string;
begin
  mText := AFrame.FView.Notice;
  if mText = '' then
  begin
    mText := TAtlasCommitSplitCells.EmptyText(AFrame.FView.Data);
  end;
  AFrame.FParts.Empty.Caption := mText;
  AFrame.FParts.Empty.ShowIf(mText <> '');
  AFrame.FParts.Apply.Caption := TAtlasCommitSplitCells.ApplyCaption(AFrame.FView.Data);
  AFrame.FParts.Status.Caption := TAtlasCommitSplitCells.Status(AFrame.FView.Data, AFrame.FView.Name,
    AFrame.FView.Commits);
  UpdateNote(AFrame);
  if AFrame.FParts.Tree.HandleAllocated or (GetParentForm(AFrame.FParts.Tree) <> nil) then
  begin
    AFrame.FParts.Rows.Fill(AFrame.FView.Data, AFrame.FView.Commits);
  end;
  UpdateMessage(AFrame);
  UpdateCommands(AFrame);
  FitSide(AFrame);
end;

/// <summary>Ziele von „Verschieben nach“: jede Gruppe außer der im Index, „Neue Gruppe“, „Nicht aufnehmen“.</summary>
procedure FillTargets(AFrame: TSplitFrame; AEvents: TSplitFrame.TEvents);
var
  mGroup: Integer;
  mCaption: string;
begin
  AFrame.FParts.Targets.Items.Clear;
  AFrame.FParts.TargetStamp := AFrame.FView.Data.Stamp;
  for mGroup := 0 to High(AFrame.FView.Data.Groups) do
  begin
    if not IsStaged(AFrame, mGroup) then
    begin
      mCaption := TAtlasCommitSplitCells.PartName(AFrame.FView.Data.Kind, mGroup) + ': ' +
        AFrame.FView.Data.Groups[mGroup].Title;
      TAtlasMenus.Add(AFrame.FParts.Targets, mCaption.Replace('&', '&&'), mGroup, AEvents.TargetClick);
    end;
  end;
  TAtlasMenus.Add(AFrame.FParts.Targets, '-', nil);
  TAtlasMenus.Add(AFrame.FParts.Targets, T(TAtlasCommitSplitTextId.NewGroup), AEvents.GroupClick);
  TAtlasMenus.Add(AFrame.FParts.Targets, T(TAtlasCommitSplitTextId.Skip), cAtlasSplitSkipped, AEvents.TargetClick);
end;

/// <summary>Gewählte Blöcke in die Gruppe AGroup verschieben.</summary>
procedure MoveTo(AFrame: TSplitFrame; AGroup: Integer);
var
  mBlocks: TArray<Integer>;
begin
  mBlocks := MovableBlocks(AFrame);
  if CanEdit(AFrame) and (mBlocks <> nil) and not IsStaged(AFrame, AGroup) and Assigned(AFrame.FHandlers.Move) then
  begin
    AFrame.FHandlers.Move(mBlocks, AGroup);
  end;
end;

{ Aufbau }

/// <summary>Knopf AText mit AWidth96 logischen Pixeln in der Befehlszeile.</summary>
function NewButton(AFrame: TSplitFrame; const AText: string; AWidth96: Integer; const AClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(AFrame);
  Result.AlignWithMargins := True;
  Result.Caption := AText;
  Result.Width := Result.ScaleValue(AWidth96);
  Result.OnClick := AClick;
  Result.Parent := AFrame.FParts.Commands;
end;

/// <summary>Befehlszeile, die bei schmalem Fenster umbricht, und die Meldung darunter.</summary>
procedure BuildTop(AFrame: TSplitFrame; AEvents: TSplitFrame.TEvents);
var
  mRow: TFlowPanel;
begin
  mRow := TFlowPanel.Create(AFrame);
  AFrame.FParts.Commands := mRow;
  mRow.Align := alTop;
  mRow.Parent := AFrame;
  mRow.BevelOuter := bvNone;
  mRow.ShowCaption := False;
  mRow.AutoWrap := True;
  mRow.AutoSize := True;
  AFrame.FParts.Apply := NewButton(AFrame, T(TAtlasCommitSplitTextId.ApplyNone), cApplyWidth, AEvents.ApplyClick);
  AFrame.FParts.Undo := NewButton(AFrame, T(TAtlasCommitSplitTextId.Undo), cUndoWidth, AEvents.UndoClick);
  AFrame.FParts.Move := NewButton(AFrame, T(TAtlasCommitSplitTextId.MoveTo) + cDropDown, cMoveWidth,
    AEvents.MoveClick);
  AFrame.FParts.Group := NewButton(AFrame, T(TAtlasCommitSplitTextId.NewGroup), cGroupWidth, AEvents.GroupClick);
  AFrame.FParts.Propose := NewButton(AFrame, T(TAtlasCommitSplitTextId.Propose), cProposeWidth,
    AEvents.ProposeClick);
  AFrame.FParts.Note := TAtlasWrapLabel.Create(AFrame);
  AFrame.FParts.Note.AutoSize := True;
  AFrame.FParts.Note.AlignWithMargins := True;
  AFrame.FParts.Note.ShowAccelChar := False;
  AFrame.FParts.Note.Visible := False;
  AFrame.FParts.Note.Top := cNoteTop;
  AFrame.FParts.Note.Align := alTop;
  AFrame.FParts.Note.Parent := AFrame;
end;

/// <summary>Kontextmenü; seine Kürzel gelten im Baum vor denen der IDE.</summary>
procedure BuildMenus(AFrame: TSplitFrame; AEvents: TSplitFrame.TEvents);
var
  mMenu: TPopupMenu;
begin
  AFrame.FParts.Targets := TPopupMenu.Create(AFrame);
  mMenu := TPopupMenu.Create(AFrame);
  AFrame.FParts.Menu := mMenu;
  AFrame.FParts.MenuOpen := TAtlasMenus.Add(mMenu, T(TAtlasCommitSplitTextId.MenuOpen), AEvents.OpenClick);
  AFrame.FParts.MenuOpen.Default := True;
  AFrame.FParts.MenuRename := TAtlasMenus.Add(mMenu, T(TAtlasCommitSplitTextId.MenuRename), AEvents.RenameClick);
  AFrame.FParts.MenuRename.ShortCut := ShortCut(VK_F2, []);
  TAtlasMenus.Add(mMenu, '-', nil);
  AFrame.FParts.MenuMove := TAtlasMenus.Add(mMenu, T(TAtlasCommitSplitTextId.MoveTo) + cDropDown, AEvents.MoveKey);
  AFrame.FParts.MenuMove.ShortCut := ShortCut(Ord('M'), [ssCtrl]);
  AFrame.FParts.MenuSkip := TAtlasMenus.Add(mMenu, T(TAtlasCommitSplitTextId.Skip), cAtlasSplitSkipped,
    AEvents.TargetClick);
  AFrame.FParts.MenuSkip.ShortCut := ShortCut(VK_DELETE, []);
  AFrame.FParts.MenuUp := TAtlasMenus.Add(mMenu, T(TAtlasCommitSplitTextId.MenuUp), cUp, AEvents.ShiftClick);
  AFrame.FParts.MenuUp.ShortCut := ShortCut(VK_UP, [ssCtrl]);
  AFrame.FParts.MenuDown := TAtlasMenus.Add(mMenu, T(TAtlasCommitSplitTextId.MenuDown), cDown, AEvents.ShiftClick);
  AFrame.FParts.MenuDown.ShortCut := ShortCut(VK_DOWN, [ssCtrl]);
end;

/// <summary>Fläche ohne Rand mit der Ausrichtung AAlign.</summary>
function NewPanel(AFrame: TSplitFrame; AAlign: TAlign; AHeight96: Integer): TPanel;
begin
  Result := TPanel.Create(AFrame);
  Result.BevelOuter := bvNone;
  Result.ShowCaption := False;
  Result.Height := Result.ScaleValue(AHeight96);
  Result.Align := AAlign;
  Result.Parent := AFrame;
end;

/// <summary>Nachricht unter dem Teiler.</summary>
procedure BuildSide(AFrame: TSplitFrame; AEvents: TSplitFrame.TEvents);
var
  mSplitter: TSplitter;
  mCaption: TAtlasStatusLabel;
begin
  AFrame.FParts.Side := NewPanel(AFrame, alBottom, cSideHeight);
  AFrame.FSideWanted := AFrame.FParts.Side.Height;
  mSplitter := TAtlasSplitPane.Place(AFrame, AFrame, AFrame.FParts.Side, alBottom, cMinSideHeight, cSplitterHeight);
  mSplitter.AutoSnap := False;
  mSplitter.ResizeStyle := rsUpdate;
  mSplitter.OnMoved := AEvents.SplitterMoved;
  mCaption := TAtlasStatusLabel.Create(AFrame);
  mCaption.ShowFull := True;
  mCaption.Align := alTop;
  mCaption.Parent := AFrame.FParts.Side;
  AFrame.FParts.Caption := mCaption;
  AFrame.FParts.Memo := TMemo.Create(AFrame);
  AFrame.FParts.Memo.Align := alClient;
  AFrame.FParts.Memo.ScrollBars := ssBoth;
  AFrame.FParts.Memo.WordWrap := False;
  AFrame.FParts.Memo.Parent := AFrame.FParts.Side;
  AFrame.FParts.Message := TAtlasCommitSplitMessageEdit.Create(mCaption, AFrame.FParts.Memo,
    procedure(AGroup: Integer; AText: string)
    begin
      if Assigned(AFrame.FHandlers.Word) then
      begin
        AFrame.FHandlers.Word(AGroup, AText);
      end;
    end,
    procedure
    begin
      AFrame.FocusTree;
    end);
end;

/// <summary>Was der Baum auslöst.</summary>
function TreeEvents(AFrame: TSplitFrame): TAtlasCommitSplitTreeEvents;
begin
  Result := Default(TAtlasCommitSplitTreeEvents);
  Result.Changed :=
    procedure
    begin
      UpdateMessage(AFrame);
      UpdateCommands(AFrame);
    end;
  Result.Dropped :=
    procedure(AGroup: Integer)
    begin
      MoveTo(AFrame, AGroup);
    end;
  Result.Opened :=
    procedure(ABlock: Integer)
    begin
      if Assigned(AFrame.FHandlers.Open) then
      begin
        AFrame.FHandlers.Open(ABlock);
      end;
    end;
end;

/// <summary>Baum mit dem Text, der ihn vertritt, Status- und Tastenzeile.</summary>
procedure BuildBody(AFrame: TSplitFrame);
var
  mBody: TPanel;
begin
  mBody := NewPanel(AFrame, alClient, cMinBodyHeight);
  AFrame.FParts.Body := mBody;
  AFrame.FParts.Keys := TAtlasWrapLabel.Create(AFrame);
  AFrame.FParts.Keys.AutoSize := True;
  AFrame.FParts.Keys.AlignWithMargins := True;
  AFrame.FParts.Keys.Caption := T(TAtlasCommitSplitTextId.Keys);
  AFrame.FParts.Keys.Top := cKeysTop;
  AFrame.FParts.Keys.Align := alBottom;
  AFrame.FParts.Keys.Parent := mBody;
  TAtlasUiTheme.UseFontColor(AFrame.FParts.Keys, clGrayText);
  AFrame.FParts.Status := TAtlasStatusLabel.Create(AFrame);
  AFrame.FParts.Status.ShowFull := True;
  AFrame.FParts.Status.Top := cStatusTop;
  AFrame.FParts.Status.Align := alBottom;
  AFrame.FParts.Status.Parent := mBody;
  AFrame.FParts.Tree := TTreeView.Create(AFrame);
  AFrame.FParts.Tree.Align := alClient;
  AFrame.FParts.Tree.PopupMenu := AFrame.FParts.Menu;
  AFrame.FParts.Tree.Parent := mBody;
  AFrame.FParts.Rows := TAtlasCommitSplitTree.Create(AFrame.FParts.Tree, TreeEvents(AFrame));
  AFrame.FParts.Empty := TAtlasEmptyNote.Create(AFrame);
  AFrame.FParts.Empty.Parent := mBody;
  AFrame.FParts.Empty.List := AFrame.FParts.Tree;
end;

/// <summary>Leiste anpassen (#3546): jeder Knopf und die beiden unteren Zeilen lassen sich ausblenden.</summary>
procedure CustomizeBar(AFrame: TSplitFrame);
var
  mBars: TAtlasBarCustomizer;
begin
  mBars := TAtlasBarCustomizer.Create(AFrame, 'vcs.commitSplit');
  // Die Beschriftung von „Commits anlegen“ zählt mit; hier steht der Text ohne Zahl.
  mBars.Add('apply', T(TAtlasCommitSplitTextId.ApplyNone), [AFrame.FParts.Apply]);
  mBars.AddControl('undo', AFrame.FParts.Undo);
  mBars.AddControl('moveTo', AFrame.FParts.Move);
  mBars.AddControl('newGroup', AFrame.FParts.Group);
  mBars.AddControl('propose', AFrame.FParts.Propose);
  mBars.EndGroup;
  mBars.Add('status', TAtlasBarCustomizer.Text(TAtlasBarTextId.StatusLine), [AFrame.FParts.Status]);
  mBars.Add('keys', TAtlasBarCustomizer.Text(TAtlasBarTextId.KeyLine), [AFrame.FParts.Keys]);
  mBars.AddBars([AFrame.FParts.Commands]);
  mBars.AttachMenu(AFrame.FParts.Status);
  mBars.AddToMenu(AFrame.FParts.Menu, -1);
  mBars.Load;
end;

{ TAtlasCommitSplitFrame.TEvents }

constructor TAtlasCommitSplitFrame.TEvents.Create(AFrame: TAtlasCommitSplitFrame);
begin
  inherited Create(AFrame);
  FFrame := AFrame;
end;

procedure TAtlasCommitSplitFrame.TEvents.ApplyClick(Sender: TObject);
begin
  if Assigned(FFrame.FHandlers.Apply) then
  begin
    FFrame.FHandlers.Apply();
  end;
end;

procedure TAtlasCommitSplitFrame.TEvents.UndoClick(Sender: TObject);
begin
  if Assigned(FFrame.FHandlers.Undo) then
  begin
    FFrame.FHandlers.Undo();
  end;
end;

procedure TAtlasCommitSplitFrame.TEvents.ProposeClick(Sender: TObject);
var
  mClicked: TProc;
begin
  mClicked := FFrame.FHandlers.Propose;
  if IsLoading(FFrame) then
  begin
    mClicked := FFrame.FHandlers.Stop;
  end;
  if Assigned(mClicked) then
  begin
    mClicked();
  end;
end;

procedure TAtlasCommitSplitFrame.TEvents.MoveClick(Sender: TObject);
begin
  FillTargets(FFrame, Self);
  TAtlasMenus.PopupBelow(FFrame.FParts.Targets, FFrame.FParts.Move);
end;

procedure TAtlasCommitSplitFrame.TEvents.MoveKey(Sender: TObject);
begin
  FillTargets(FFrame, Self);
  FFrame.FParts.Rows.PopupAtCurrent(FFrame.FParts.Targets);
end;

function TAtlasCommitSplitFrame.TEvents.IsCurrent(Sender: TObject): Boolean;
begin
  Result := not (Sender is TMenuItem) or (TMenuItem(Sender).GetParentMenu <> FFrame.FParts.Targets) or
    (FFrame.FParts.TargetStamp = FFrame.FView.Data.Stamp);
end;

procedure TAtlasCommitSplitFrame.TEvents.TargetClick(Sender: TObject);
begin
  if IsCurrent(Sender) then
  begin
    MoveTo(FFrame, (Sender as TMenuItem).Tag);
  end;
end;

procedure TAtlasCommitSplitFrame.TEvents.GroupClick(Sender: TObject);
var
  mBlocks: TArray<Integer>;
begin
  mBlocks := MovableBlocks(FFrame);
  if IsCurrent(Sender) and CanEdit(FFrame) and (mBlocks <> nil) and Assigned(FFrame.FHandlers.Group) then
  begin
    FFrame.FHandlers.Group(mBlocks);
  end;
end;

procedure TAtlasCommitSplitFrame.TEvents.OpenClick(Sender: TObject);
begin
  FFrame.FParts.Rows.OpenSelected;
end;

procedure TAtlasCommitSplitFrame.TEvents.RenameClick(Sender: TObject);
begin
  FFrame.EditTitle(CurrentGroup(FFrame));
end;

procedure TAtlasCommitSplitFrame.TEvents.ShiftClick(Sender: TObject);
var
  mGroup, mDelta: Integer;
begin
  mGroup := CurrentGroup(FFrame);
  mDelta := (Sender as TMenuItem).Tag;
  if CanEdit(FFrame) and CanShift(FFrame, mGroup, mDelta) and Assigned(FFrame.FHandlers.Shift) then
  begin
    FFrame.FHandlers.Shift(mGroup, mDelta);
  end;
end;

procedure TAtlasCommitSplitFrame.TEvents.SplitterMoved(Sender: TObject);
begin
  FFrame.FSideWanted := FFrame.FParts.Side.Height;
  FitSide(FFrame);
end;

{ TAtlasCommitSplitFrame }

constructor TAtlasCommitSplitFrame.Create(AOwner: TComponent);
var
  mEvents: TEvents;
begin
  inherited Create(AOwner);
  Name := '';
  mEvents := TEvents.Create(Self);
  BuildTop(Self, mEvents);
  BuildMenus(Self, mEvents);
  BuildSide(Self, mEvents);
  BuildBody(Self);
  CustomizeBar(Self);
  ShowAll(Self);
end;

procedure TAtlasCommitSplitFrame.CreateWnd;
begin
  inherited CreateWnd;
  if FParts.Rows <> nil then
  begin
    ShowAll(Self);
  end;
end;

procedure TAtlasCommitSplitFrame.Resize;
begin
  inherited Resize;
  // Resize kommt schon beim Laden der DFM, vor den Steuerelementen.
  if FParts.Body <> nil then
  begin
    FitSide(Self);
  end;
end;

procedure TAtlasCommitSplitFrame.ChangeScale(AM, AD: Integer; AIsDpiChange: Boolean);
begin
  FSideWanted := MulDiv(FSideWanted, AM, AD);
  inherited ChangeScale(AM, AD, AIsDpiChange);
end;

procedure TAtlasCommitSplitFrame.Bind(const AHandlers: TAtlasCommitSplitHandlers);
begin
  FHandlers := AHandlers;
end;

procedure TAtlasCommitSplitFrame.Unbind;
begin
  FHandlers := Default(TAtlasCommitSplitHandlers);
end;

procedure TAtlasCommitSplitFrame.ShowView(const AView: TAtlasCommitSplitView);
begin
  FView := AView;
  ShowAll(Self);
end;

procedure TAtlasCommitSplitFrame.SetWords(const AData: TAtlasCommitSplitData; AGroup: Integer);
begin
  FView.Data := AData;
  FParts.Rows.UpdateGroup(AData, FView.Commits, AGroup);
end;

procedure TAtlasCommitSplitFrame.EditTitle(AGroup: Integer);
begin
  if CanEdit(Self) and (AGroup >= 0) then
  begin
    FParts.Rows.SelectGroup(AGroup);
    FParts.Message.EditTitle;
  end;
end;

procedure TAtlasCommitSplitFrame.FocusTree;
begin
  if TAtlasControls.CanFocusNow(FParts.Tree) then
  begin
    FParts.Tree.SetFocus;
  end;
end;

end.
