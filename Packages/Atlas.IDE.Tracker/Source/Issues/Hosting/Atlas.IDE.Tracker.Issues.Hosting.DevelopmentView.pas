/// <summary>Reiter „Entwicklung“ im Fenster „Atlas-Issue“, reine VCL ohne Open Tools API.</summary>
/// <remarks>
/// Reiter „Entwicklung“ im Fenster „Atlas-Issue“ (#1269), reine VCL ohne Open
/// Tools API:
///   BRANCHES (n)          Branch · Ort · Stand          [Wechseln]
///                         Ort nennt „mit dem Issue verknüpft (GitHub)“ (#2138)
///   COMMITS (n)           Commit · Betreff · Autor · Zeit
///                         Klick: Diff, Doppelklick: erste geänderte Unit öffnen
///   PULL REQUESTS (n)     Nummer · Titel · Stand · CI      (GitHub)
///   bzw. IM TRACKER VERKNÜPFTE ÄNDERUNGEN (n) und
///   PULL REQUESTS (AUS YOUTRACK, n)  Nummer · Titel · Autor · Stand;
///                         YouTrack liefert keine CI-Ampel (#2456)
///   GEÄNDERTE UNITS (n)   Baum nach Projekt; Klick öffnet die Unit
/// Doppelklick auf einen Pull Request öffnet seine Seite; Zeilen ohne Link
/// melden nichts, ein Hinweis unter der Liste nennt den Grund.
/// Was fehlt (kein Projekt, keine Arbeitskopie, Fehler), steht als Zeile im
/// jeweiligen Abschnitt. Laden, Wechseln, Diff und Öffnen liegen in der
/// IDE-Schicht; die Ansicht meldet nur Wünsche (On…). Klick und Doppelklick
/// auf einen Commit trennt ein Zeitgeber mit der Doppelklickzeit des Systems:
/// Erst wenn kein zweiter Klick kommt, folgt der Diff (TAtlasIssueCommitClicks).
/// Überschriften, Hinweise und Listen stehen untereinander
/// (TAtlasIssueDevelopmentStack).</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.DevelopmentView;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.Types,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Forms,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Development;

type

  /// <summary>Steuerelemente des gezeigten Inhalts; nil, solange der Abschnitt fehlt. Status ist die Zeile über dem
  /// Inhalt bzw. die einzige Zeile.</summary>
  TAtlasIssueDevelopmentParts = record
    Status: TLabel;
    Branches: TListView;
    Switch: TButton;
    Commits: TListView;
    Pulls: TListView;
    Changes: TListView;
    Units: TTreeView;
  end;

  /// <summary>Inhalt der Ansicht untereinander in der Reihenfolge des Anlegens: Überschriften, Hinweise, Listen.
  /// Die Steuerelemente gehören der Ansicht; Clear gibt sie frei.</summary>
  TAtlasIssueDevelopmentStack = class
  private
    FView: TScrollingWinControl;
    FItems: TList<TControl>;
    FNextTop: Integer;
    FColors: TAtlasColors;
  public
    /// <summary>Stapel im Fenster AView.</summary>
    constructor Create(AView: TScrollingWinControl);
    destructor Destroy; override;
    /// <summary>AControl unter das zuletzt angelegte Steuerelement.</summary>
    procedure Place(AControl: TControl);
    /// <summary>Zeile; AHeading: Überschrift in Großbuchstaben.</summary>
    function AddLabel(const ACaption: string; AHeading: Boolean): TLabel;
    /// <summary>Hinweis in gedämpfter Farbe.</summary>
    function AddNote(const ACaption: string): TLabel;
    /// <summary>Liste mit den Spalten AColumns, so hoch wie ARows Zeilen (höchstens zwölf).</summary>
    function AddList(const AColumns: TArray<string>; ARows: Integer): TListView;
    /// <summary>Alle Steuerelemente freigeben.</summary>
    procedure Clear;
    /// <summary>Farben.</summary>
    property Colors: TAtlasColors read FColors write FColors;
  end;

  TAtlasIssueDevelopmentView = class;

  /// <summary>Klick und Doppelklick auf einen Commit: Klick zeigt nach der Doppelklickzeit des Systems den Diff,
  /// Doppelklick bzw. Eingabe öffnet die erste geänderte Unit, Leertaste zeigt den Diff sofort.</summary>
  TAtlasIssueCommitClicks = class
  private
    FView: TAtlasIssueDevelopmentView;
    FTimer: TTimer;
    FPending: Integer;
    /// <summary>Liste der Commits; gehört der Ansicht, Reset löst sie vor dem Freigeben.</summary>
    FList: TListView;
    /// <summary>Klick in die Commits: Diff verzögert zeigen.</summary>
    procedure ListClick(Sender: TObject);
    /// <summary>Doppelklick in die Commits: Commit öffnen.</summary>
    procedure ListDblClick(Sender: TObject);
    /// <summary>Taste in den Commits: Eingabe öffnet, Leertaste zeigt den Diff.</summary>
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Verzögerung abgelaufen: ausführen.</summary>
    procedure TimerFired(Sender: TObject);
    /// <summary>Gewählter Commit AEntry; False ohne.</summary>
    function Selected(out AEntry: TAtlasVcsLogEntry): Boolean;
  public
    /// <summary>Klicks in die Commits des Reiters AView.</summary>
    constructor Create(AView: TAtlasIssueDevelopmentView);
    destructor Destroy; override;
    /// <summary>Klicks auf die Liste der Commits auswerten.</summary>
    procedure Attach(AList: TListView);
    /// <summary>Wartenden Klick verwerfen und die Liste vergessen (neuer Inhalt; die Ansicht gibt sie frei).</summary>
    procedure Reset;
    /// <summary>Wartenden Klick sofort auswerten (statt nach der Doppelklickzeit); auch für Tests.</summary>
    procedure Fire;
    /// <summary>Wartet ein Klick auf die Doppelklickzeit?</summary>
    function Waiting: Boolean;
  end;

  TAtlasIssueDevelopmentView = class(TScrollBox, IAtlasIssueDevelopmentView)
  private
    FStack: TAtlasIssueDevelopmentStack;
    FCommitClicks: TAtlasIssueCommitClicks;
    FDevelopment: TAtlasIssueDevelopment;
    FHasDevelopment: Boolean;
    FTrackerNote: string;
    FVcsNote: string;
    FParts: TAtlasIssueDevelopmentParts;
    FUnitList: TArray<TAtlasIssueUnit>;
    FEvents: TAtlasIssueDevelopmentEvents;
    /// <summary>Reiter leeren.</summary>
    procedure Clear;
    /// <summary>Abschnitt Branches anlegen.</summary>
    procedure AddBranches;
    /// <summary>Abschnitt Commits anlegen.</summary>
    procedure AddCommits;
    /// <summary>Hinweis ATrackerNote anlegen, wenn der Tracker nicht antwortete.</summary>
    procedure AddTracker(const ATrackerNote: string);
    /// <summary>Abschnitt Pull Requests anlegen. Neben verknüpften Änderungen entfällt er, wenn sicher keiner da ist.
    /// </summary>
    procedure AddPullSection;
    /// <summary>Abschnitt Units anlegen.</summary>
    procedure AddUnits;
    /// <summary>Branch gewählt: Wechseln freigeben.</summary>
    procedure BranchesSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
    /// <summary>Auf den gewählten Branch wechseln.</summary>
    procedure SwitchClick(Sender: TObject);
    /// <summary>Doppelklick auf einen Pull Request: im Browser öffnen, wenn er einen Link hat.</summary>
    procedure PullsDblClick(Sender: TObject);
    /// <summary>Gewählte Unit öffnen.</summary>
    procedure UnitsClick(Sender: TObject);
    /// <summary>Eingabe öffnet die gewählte Unit.</summary>
    procedure UnitsKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Mausrad scrollt den Reiter.</summary>
    procedure ScrollWheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint;
      var Handled: Boolean);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Suche läuft; der bisherige Inhalt weicht der Zeile.</summary>
    procedure ShowLoading;
    /// <summary>Nur eine Zeile (z. B. kein Projekt geöffnet).</summary>
    procedure ShowNote(const AText: string);
    /// <summary>Ergebnis zeigen. ATrackerNote: Fehler des Trackers ('' ohne).</summary>
    procedure ShowDevelopment(const ADevelopment: TAtlasIssueDevelopment; const ATrackerNote: string); overload;
    /// <summary>Wie oben; AVcsNote ersetzt Branches, Commits und Units (z. B. kein Projekt geöffnet).</summary>
    procedure ShowDevelopment(const ADevelopment: TAtlasIssueDevelopment; const ATrackerNote, AVcsNote: string);
      overload;
    /// <inheritdoc/>
    procedure ShowDiff(const ATitle: string; const ALines: TArray<string>);
    /// <summary>Farben AColors übernehmen.</summary>
    procedure ApplyColors(const AColors: TAtlasColors);
    /// <inheritdoc/>
    function GetDevelopment: TAtlasIssueDevelopment;
    /// <inheritdoc/>
    function GetHasDevelopment: Boolean;
    /// <inheritdoc/>
    function GetEvents: TAtlasIssueDevelopmentEvents;
    /// <inheritdoc/>
    procedure SetEvents(const AEvents: TAtlasIssueDevelopmentEvents);
    /// <inheritdoc/>
    property Development: TAtlasIssueDevelopment read FDevelopment;
    /// <inheritdoc/>
    property HasDevelopment: Boolean read FHasDevelopment;
    /// <summary>Steuerelemente.</summary>
    property Parts: TAtlasIssueDevelopmentParts read FParts;
    /// <inheritdoc/>
    property Events: TAtlasIssueDevelopmentEvents read FEvents write FEvents;
    /// <summary>Klicks in die Commits.</summary>
    property CommitClicks: TAtlasIssueCommitClicks read FCommitClicks;
  end;

  /// <summary>Für Tests: Inhalt der Ansicht als Text.</summary>
  TAtlasIssueDevelopmentProbe = class
  public
    /// <summary>Zeile über dem Inhalt bzw. die einzige Zeile; '' ohne.</summary>
    class function StatusText(AView: TAtlasIssueDevelopmentView): string; static;
    /// <summary>Beschriftungen der Units im Baum (Gruppe, dann Units eingerückt mit zwei Leerzeichen).</summary>
    class function UnitLines(AView: TAtlasIssueDevelopmentView): TArray<string>; static;
  end;

implementation

uses
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Controls.ListView.Rows,
  Winapi.Windows,
  System.Math,
  System.DateUtils,
  Vcl.Graphics,
  Atlas.Plugin.Style.Color,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.Vcl.Theme.Scaling,
  Atlas.Vcl.Forms.DiffView,
  Atlas.IDE.Tracker.Issues.Hosting.IssueBoxes,
  Atlas.IDE.Tracker.Issues.Hosting.IssueTip;

const
  /// <summary>Abstand der Oberkanten beim Stapeln: alTop ordnet nach Top, die Lücke lässt Platz für jede Höhe.
  /// </summary>
  cPlaceStep = 1000;
  // Maße bei 96 dpi.
  cPadding = 8;
  cPaddingTop = 4;
  cListMaxRows = 12;
  /// <summary>Zeilen der Liste dazu: Kopf und Rand.</summary>
  cListExtraRows = 2;
  cListRowHeight = 20;
  cUnitsMaxRows = 20;
  cUnitRowHeight = 19;
  cToolsHeight = 30;
  cSwitchWidth = 100;

function ToColor(AColor: TAtlasColor): TColor;
begin
  Result := TColor(AColor);
end;

{ TAtlasIssueDevelopmentStack }

constructor TAtlasIssueDevelopmentStack.Create(AView: TScrollingWinControl);
begin
  inherited Create;
  FView := AView;
  FItems := TList<TControl>.Create;
  FColors := TAtlasColors.Light;
end;

destructor TAtlasIssueDevelopmentStack.Destroy;
begin
  // Die Steuerelemente gehören der Ansicht und gehen mit ihr.
  FItems.Free;
  inherited;
end;

procedure TAtlasIssueDevelopmentStack.Place(AControl: TControl);
begin
  Inc(FNextTop, cPlaceStep);
  AControl.Parent := FView;
  AControl.Align := alTop;
  AControl.AlignWithMargins := True;
  AControl.Top := FNextTop;
  FItems.Add(AControl);
end;

function TAtlasIssueDevelopmentStack.AddLabel(const ACaption: string; AHeading: Boolean): TLabel;
begin
  Result := TAtlasWrapLabel.Create(FView);
  Place(Result);
  Result.ShowAccelChar := False;
  Result.Font.Color := ToColor(FColors.Text);
  if AHeading then
  begin
    Result.Caption := AnsiUpperCase(ACaption);
    Result.Font.Style := [fsBold];
    Result.Font.Color := ToColor(FColors.Muted);
  end
  else
  begin
    Result.Caption := ACaption;
  end;
end;

function TAtlasIssueDevelopmentStack.AddNote(const ACaption: string): TLabel;
begin
  Result := AddLabel(ACaption, False);
  Result.Font.Color := ToColor(FColors.Muted);
end;

function TAtlasIssueDevelopmentStack.AddList(const AColumns: TArray<string>; ARows: Integer): TListView;
var
  mCaption: string;
  mColumn: TListColumn;
begin
  Result := TAtlasListView.Create(FView);
  Place(Result);
  Result.ViewStyle := vsReport;
  Result.ReadOnly := True;
  Result.RowSelect := True;
  Result.HideSelection := False;
  Result.ShowColumnHeaders := True;
  // Klick auf den Spaltenkopf sortiert (#3878); Zuordnung über TAtlasListRows.RowIndexOf.
  TAtlasListView.MakeSortable(Result);
  for mCaption in AColumns do
  begin
    mColumn := Result.Columns.Add;
    mColumn.Caption := mCaption;
    mColumn.AutoSize := True;
  end;
  Result.Height := (Min(ARows, cListMaxRows) + cListExtraRows) * MulDiv(cListRowHeight, FView.CurrentPPI, 96);
end;

procedure TAtlasIssueDevelopmentStack.Clear;
var
  mIndex: Integer;
begin
  for mIndex := FItems.Count - 1 downto 0 do
  begin
    FItems[mIndex].Free;
  end;
  FItems.Clear;
  FNextTop := 0;
end;

{ TAtlasIssueCommitClicks }

constructor TAtlasIssueCommitClicks.Create(AView: TAtlasIssueDevelopmentView);
begin
  inherited Create;
  FView := AView;
  FPending := -1;
  // Der Zeitgeber gehört der Ansicht.
  FTimer := TTimer.Create(AView);
  FTimer.Enabled := False;
  FTimer.Interval := GetDoubleClickTime;
  FTimer.OnTimer := TimerFired;
end;

destructor TAtlasIssueCommitClicks.Destroy;
begin
  if Assigned(FList) then
  begin
    FList.OnClick := nil;
    FList.OnDblClick := nil;
    FList.OnKeyDown := nil;
  end;
  FTimer.Enabled := False;
  FTimer.OnTimer := nil;
  inherited;
end;

procedure TAtlasIssueCommitClicks.Attach(AList: TListView);
begin
  FList := AList;
  FList.OnClick := ListClick;
  FList.OnDblClick := ListDblClick;
  FList.OnKeyDown := ListKeyDown;
end;

procedure TAtlasIssueCommitClicks.Reset;
begin
  FList := nil;
  FTimer.Enabled := False;
  FPending := -1;
end;

function TAtlasIssueCommitClicks.Waiting: Boolean;
begin
  Result := FTimer.Enabled;
end;

function TAtlasIssueCommitClicks.Selected(out AEntry: TAtlasVcsLogEntry): Boolean;
var
  mList: TListView;
  mCommits: TArray<TAtlasVcsLogEntry>;
begin
  mList := FView.Parts.Commits;
  mCommits := FView.Development.Commits;
  Result := (mList <> nil) and (mList.Selected <> nil) and
    (TAtlasListRows.RowIndexOf(mList.Selected) <= High(mCommits));
  if Result then
  begin
    AEntry := mCommits[TAtlasListRows.RowIndexOf(mList.Selected)];
  end
  else
  begin
    AEntry := Default(TAtlasVcsLogEntry);
  end;
end;

procedure TAtlasIssueCommitClicks.ListClick(Sender: TObject);
var
  mList: TListView;
begin
  mList := FView.Parts.Commits;
  if (mList = nil) or (mList.Selected = nil) then
  begin
    Exit;
  end;
  // Erst nach der Doppelklickzeit: Ein Doppelklick öffnet statt des Diffs.
  FPending := TAtlasListRows.RowIndexOf(mList.Selected);
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

procedure TAtlasIssueCommitClicks.ListDblClick(Sender: TObject);
var
  mEntry: TAtlasVcsLogEntry;
  mEvents: TAtlasIssueDevelopmentEvents;
begin
  Reset;
  mEvents := FView.Events;
  if Selected(mEntry) and Assigned(mEvents.OpenCommit) then
  begin
    mEvents.OpenCommit(mEntry);
  end;
end;

procedure TAtlasIssueCommitClicks.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  mEntry: TAtlasVcsLogEntry;
  mEvents: TAtlasIssueDevelopmentEvents;
begin
  // Eingabe öffnet, Leertaste zeigt den Diff.
  if Key = VK_RETURN then
  begin
    ListDblClick(Sender);
    Key := 0;
  end
  else if (Key = VK_SPACE) and Selected(mEntry) then
  begin
    mEvents := FView.Events;
    if Assigned(mEvents.ShowDiff) then
    begin
      mEvents.ShowDiff(mEntry);
    end;
    Key := 0;
  end;
end;

procedure TAtlasIssueCommitClicks.TimerFired(Sender: TObject);
begin
  Fire;
end;

procedure TAtlasIssueCommitClicks.Fire;
var
  mIndex: Integer;
  mCommits: TArray<TAtlasVcsLogEntry>;
  mEvents: TAtlasIssueDevelopmentEvents;
begin
  FTimer.Enabled := False;
  mIndex := FPending;
  FPending := -1;
  mCommits := FView.Development.Commits;
  if (mIndex < 0) or (mIndex > High(mCommits)) then
  begin
    Exit;
  end;
  mEvents := FView.Events;
  if Assigned(mEvents.ShowDiff) then
  begin
    mEvents.ShowDiff(mCommits[mIndex]);
  end;
end;

{ TAtlasIssueDevelopmentView }

constructor TAtlasIssueDevelopmentView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FStack := TAtlasIssueDevelopmentStack.Create(Self);
  FCommitClicks := TAtlasIssueCommitClicks.Create(Self);
  FDevelopment := TAtlasIssueDevelopment.Empty;
  BorderStyle := bsNone;
  VertScrollBar.Tracking := True;
  HorzScrollBar.Visible := False;
  TAtlasControlScaling.SetPadding(Self, cPadding, cPaddingTop, cPadding, cPadding);
  OnMouseWheel := ScrollWheel;
end;

destructor TAtlasIssueDevelopmentView.Destroy;
begin
  FreeAndNil(FCommitClicks);
  FreeAndNil(FStack);
  inherited;
end;

/// <summary>Spalten Commit, Betreff, Autor, Zeit.</summary>
function CommitColumns: TArray<string>;
begin
  Result := TArray<string>.Create(TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevColumnCommit),
    TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevColumnSubject),
    TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevColumnAuthor),
    TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevColumnTime));
end;
procedure TAtlasIssueDevelopmentView.Clear;
begin
  FCommitClicks.Reset;
  DisableAlign;
  try
    FStack.Clear;
    FParts.Status := nil;
    FParts.Branches := nil;
    FParts.Switch := nil;
    FParts.Commits := nil;
    FParts.Pulls := nil;
    FParts.Changes := nil;
    FParts.Units := nil;
    FUnitList := nil;
  finally
    EnableAlign;
  end;
end;

{ TAtlasIssueDevelopmentView }
procedure TAtlasIssueDevelopmentView.BranchesSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if FParts.Switch = nil then
  begin
    Exit;
  end;
  // Wechseln nur zu einem anderen als dem aktuellen Branch.
  FParts.Switch.Enabled := (FParts.Branches.Selected <> nil) and
    (TAtlasListRows.RowIndexOf(FParts.Branches.Selected) <= High(FDevelopment.Branches)) and
    not FDevelopment.Branches[TAtlasListRows.RowIndexOf(FParts.Branches.Selected)].Current;
end;

procedure TAtlasIssueDevelopmentView.SwitchClick(Sender: TObject);
begin
  if (FParts.Branches = nil) or (FParts.Branches.Selected = nil) or
    (TAtlasListRows.RowIndexOf(FParts.Branches.Selected) > High(FDevelopment.Branches)) then
  begin
    Exit;
  end;
  if Assigned(FEvents.SwitchBranch) then
  begin
    FEvents.SwitchBranch(FDevelopment.Branches[TAtlasListRows.RowIndexOf(FParts.Branches.Selected)]);
  end;
end;

/// <summary>Zeile, warum Branches und Commits fehlen; '' wenn die Versionsverwaltung geantwortet hat.</summary>
function VcsText(const ADevelopment: TAtlasIssueDevelopment): string;
begin
  case ADevelopment.VcsOutcome of
    TAtlasVcsOutcome.Ok, TAtlasVcsOutcome.Cancelled:
      Result := '';
    TAtlasVcsOutcome.NoWorkingCopy:
      Result := TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevNoVcs);
    TAtlasVcsOutcome.Disabled:
      Result := TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevVcsOff);
    TAtlasVcsOutcome.ToolMissing:
      Result := TAtlasIssueDevStrings.Fmt(TAtlasIssueDevTextId.IssueDevToolMissing,
        [AtlasVcsKindName(ADevelopment.VcsKind)]);
  else
    Result := TAtlasIssueDevStrings.Fmt(TAtlasIssueDevTextId.IssueDevVcsFailed,
      [AtlasVcsOutcomeName(ADevelopment.VcsOutcome)]);
  end;
end;

procedure TAtlasIssueDevelopmentView.AddCommits;
var
  mEntry: TAtlasVcsLogEntry;
  mItem: TListItem;
begin
  if FDevelopment.Truncated then
  begin
    FStack.AddLabel(TAtlasIssueDevStrings.Fmt(TAtlasIssueDevTextId.IssueDevCommitsMore,
      [Length(FDevelopment.Commits)]), True);
  end
  else
  begin
    FStack.AddLabel(TAtlasIssueDevStrings.Fmt(TAtlasIssueDevTextId.IssueDevCommits, [Length(FDevelopment.Commits)]),
      True);
  end;
  if Length(FDevelopment.Commits) = 0 then
  begin
    FStack.AddNote(TAtlasIssueDevStrings.Fmt(TAtlasIssueDevTextId.IssueDevNoCommits, [FDevelopment.Key]));
    Exit;
  end;
  FParts.Commits := FStack.AddList(CommitColumns, Length(FDevelopment.Commits));
  FParts.Commits.Items.BeginUpdate;
  try
    for mEntry in FDevelopment.Commits do
    begin
      mItem := FParts.Commits.Items.Add;
      mItem.Caption := mEntry.ShortRevision(FDevelopment.VcsKind);
      mItem.SubItems.Add(mEntry.Summary);
      mItem.SubItems.Add(mEntry.Author);
      mItem.SubItems.Add(TAtlasIssueTimeText.Absolute(mEntry.Date));
    end;
  finally
    FParts.Commits.Items.EndUpdate;
  end;
  FParts.Commits.Hint := TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevCommitHint);
  FParts.Commits.ShowHint := True;
  FCommitClicks.Attach(FParts.Commits);
  FStack.AddNote(TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevCommitHint));
end;

/// <summary>Ort eines Branches: lokal, entfernt oder beides.</summary>
function BranchWhere(const ABranch: TAtlasIssueBranch): string;
begin
  if ABranch.Local and ABranch.Remote then
  begin
    Result := TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevLocalRemote);
  end
  else if ABranch.Local then
  begin
    Result := TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevLocal);
  end
  else
  begin
    Result := TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevRemote);
  end;
end;

/// <summary>Ort mit Kennzeichen, wenn der Branch beim Tracker mit dem Issue verknüpft ist (#2138).</summary>
function BranchPlace(const ABranch: TAtlasIssueBranch): string;
begin
  Result := BranchWhere(ABranch);
  if ABranch.Linked then
  begin
    Result := Result + ' · ' + TAtlasGitHubStrings.Text(TAtlasGitHubTextId.DevelopmentLinked);
  end;
end;

/// <summary>Stand eines Branches: „aktuell“ und Vorsprung bzw. Rückstand gegen die Basis.</summary>
function BranchState(const ABranch: TAtlasIssueBranch): string;
begin
  Result := '';
  if (ABranch.Base <> '') and (ABranch.Ahead >= 0) and (ABranch.Behind >= 0) then
  begin
    Result := TAtlasIssueDevStrings.Fmt(TAtlasIssueDevTextId.IssueDevAheadBehind,
      [ABranch.Ahead, ABranch.Behind, ABranch.Base]);
  end;
  if ABranch.Current and (Result <> '') then
  begin
    Result := TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevCurrent) + ', ' + Result;
  end
  else if ABranch.Current then
  begin
    Result := TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevCurrent);
  end;
end;

/// <summary>Knopf „Wechseln“ unter der Liste der Branches.</summary>
function AddSwitch(AView: TScrollingWinControl; AStack: TAtlasIssueDevelopmentStack): TButton;
var
  mTools: TPanel;
begin
  mTools := TPanel.Create(AView);
  AStack.Place(mTools);
  mTools.BevelOuter := bvNone;
  mTools.ShowCaption := False;
  mTools.Height := MulDiv(cToolsHeight, AView.CurrentPPI, 96);
  Result := TButton.Create(AView);
  Result.Parent := mTools;
  Result.Align := alLeft;
  Result.Caption := TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevSwitch);
  Result.Width := MulDiv(cSwitchWidth, AView.CurrentPPI, 96);
  Result.Enabled := False;
end;

procedure TAtlasIssueDevelopmentView.AddBranches;
var
  mBranch: TAtlasIssueBranch;
  mItem: TListItem;
begin
  FStack.AddLabel(TAtlasIssueDevStrings.Fmt(TAtlasIssueDevTextId.IssueDevBranches, [Length(FDevelopment.Branches)]),
    True);
  if Length(FDevelopment.Branches) = 0 then
  begin
    FStack.AddNote(TAtlasIssueDevStrings.Fmt(TAtlasIssueDevTextId.IssueDevNoBranch, [FDevelopment.Key]));
    Exit;
  end;
  FParts.Branches := FStack.AddList(TArray<string>.Create(
    TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevColumnBranch),
    TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevColumnWhere),
    TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevColumnState)), Length(FDevelopment.Branches));
  FParts.Branches.Items.BeginUpdate;
  try
    for mBranch in FDevelopment.Branches do
    begin
      mItem := FParts.Branches.Items.Add;
      mItem.Caption := mBranch.Name;
      mItem.SubItems.Add(BranchPlace(mBranch));
      mItem.SubItems.Add(BranchState(mBranch));
    end;
  finally
    FParts.Branches.Items.EndUpdate;
  end;
  FParts.Branches.OnSelectItem := BranchesSelect;
  FParts.Switch := AddSwitch(Self, FStack);
  FParts.Switch.OnClick := SwitchClick;
end;
/// <summary>Im Tracker verknüpfte Änderungen (YouTrack).</summary>
function AddChanges(AStack: TAtlasIssueDevelopmentStack; const AChanges: TArray<TAtlasTrackerVcsChange>):
  TListView;
var
  mChange: TAtlasTrackerVcsChange;
  mItem: TListItem;
begin
  AStack.AddLabel(TAtlasIssueDevStrings.Fmt(TAtlasIssueDevTextId.IssueDevTrackerChanges, [Length(AChanges)]), True);
  Result := AStack.AddList(CommitColumns, Length(AChanges));
  Result.Items.BeginUpdate;
  try
    for mChange in AChanges do
    begin
      mItem := Result.Items.Add;
      mItem.Caption := Copy(mChange.Version, 1, 10);
      mItem.SubItems.Add(mChange.Text);
      mItem.SubItems.Add(mChange.Author);
      mItem.SubItems.Add(TAtlasIssueTimeText.Absolute(mChange.Date));
    end;
  finally
    Result.Items.EndUpdate;
  end;
end;

function ChecksText(AChecks: TAtlasTrackerChecks): string;
begin
  case AChecks of
    TAtlasTrackerChecks.Pending:
      Result := TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevChecksPending);
    TAtlasTrackerChecks.Success:
      Result := TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevChecksSuccess);
    TAtlasTrackerChecks.Failure:
      Result := TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevChecksFailure);
  else
    Result := TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevChecksUnknown);
  end;
end;

/// <summary>Bezeichnung in der ersten Spalte: "#12", ohne Nummer die Kennung, ohne beides ein Strich.</summary>
function PullCaption(const APull: TAtlasTrackerPull): string;
begin
  if APull.Number > 0 then
  begin
    Result := '#' + IntToStr(APull.Number);
  end
  else if APull.Key <> '' then
  begin
    Result := APull.Key;
  end
  else
  begin
    Result := '–';
  end;
end;

/// <summary>Spalten der Pull Requests: Nummer, Titel, Stand, CI; AFromVcs (aus der VCS-Anbindung des Trackers): Autor
/// vor dem Stand, dafür ohne CI.</summary>
function PullColumns(AFromVcs: Boolean): TArray<string>;
begin
  Result := TArray<string>.Create(TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevColumnNumber),
    TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevColumnSubject));
  if AFromVcs then
  begin
    Result := Result + TArray<string>.Create(
      TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevColumnAuthor),
      TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevColumnState));
  end
  else
  begin
    Result := Result + TArray<string>.Create(
      TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevColumnState),
      TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevColumnChecks));
  end;
end;

/// <summary>Zeile APull in AList; AFromVcs wie bei PullColumns.</summary>
procedure AddPullRow(AList: TListView; const APull: TAtlasTrackerPull; AFromVcs: Boolean);
var
  mItem: TListItem;
begin
  mItem := AList.Items.Add;
  mItem.Caption := PullCaption(APull);
  mItem.SubItems.Add(APull.Title);
  if AFromVcs then
  begin
    mItem.SubItems.Add(APull.Author);
  end;
  mItem.SubItems.Add(TAtlasIssueTip.PullState(APull.State));
  if not AFromVcs then
  begin
    mItem.SubItems.Add(ChecksText(APull.Checks));
  end;
end;

/// <summary>Liste der Pull Requests aus ATracker.</summary>
function AddPulls(AStack: TAtlasIssueDevelopmentStack; const ATracker: TAtlasTrackerDevelopment): TListView;
var
  mPull: TAtlasTrackerPull;
  mFromVcs: Boolean;
begin
  mFromVcs := ATracker.PullSource <> '';
  Result := AStack.AddList(PullColumns(mFromVcs), Length(ATracker.Pulls));
  Result.Items.BeginUpdate;
  try
    for mPull in ATracker.Pulls do
    begin
      AddPullRow(Result, mPull, mFromVcs);
    end;
  finally
    Result.Items.EndUpdate;
  end;
end;

/// <summary>Überschrift der Pull Requests mit Anzahl, bei einer VCS-Anbindung mit der Quelle.</summary>
function PullHeading(const ATracker: TAtlasTrackerDevelopment): string;
begin
  if ATracker.PullSource <> '' then
  begin
    Result := TAtlasIssueDevStrings.Fmt(TAtlasIssueDevTextId.IssueDevPullsFrom,
      [ATracker.PullSource, Length(ATracker.Pulls)]);
  end
  else
  begin
    Result := TAtlasIssueDevStrings.Fmt(TAtlasIssueDevTextId.IssueDevPulls, [Length(ATracker.Pulls)]);
  end;
end;

/// <summary>Fehlt einem Pull Request aus APulls der Link?</summary>
function LacksLink(const APulls: TArray<TAtlasTrackerPull>): Boolean;
var
  mPull: TAtlasTrackerPull;
begin
  Result := False;
  for mPull in APulls do
  begin
    Result := Result or (mPull.Page = '');
  end;
end;

procedure TAtlasIssueDevelopmentView.AddPullSection;
var
  mTracker: TAtlasTrackerDevelopment;
begin
  mTracker := FDevelopment.Tracker;
  if (Length(mTracker.Changes) > 0) and (Length(mTracker.Pulls) = 0) and not mTracker.PullsFailed then
  begin
    Exit;
  end;
  FStack.AddLabel(PullHeading(mTracker), True);
  if Length(mTracker.Pulls) > 0 then
  begin
    FParts.Pulls := AddPulls(FStack, mTracker);
    FParts.Pulls.OnDblClick := PullsDblClick;
  end
  else if not mTracker.PullsFailed then
  begin
    FStack.AddNote(TAtlasIssueDevStrings.Fmt(TAtlasIssueDevTextId.IssueDevNoPulls, [FDevelopment.Key]));
  end;
  if (mTracker.PullSource <> '') and LacksLink(mTracker.Pulls) then
  begin
    FStack.AddNote(TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevPullNoLink));
  end;
  if mTracker.PullsFailed then
  begin
    FStack.AddNote(TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevPullsFailed));
  end;
end;

procedure TAtlasIssueDevelopmentView.AddTracker(const ATrackerNote: string);
begin
  if ATrackerNote <> '' then
  begin
    FStack.AddNote(TAtlasIssueDevStrings.Fmt(TAtlasIssueDevTextId.IssueDevTrackerFailed, [ATrackerNote]));
    Exit;
  end;
  if not FDevelopment.TrackerLoaded then
  begin
    Exit;
  end;
  if Length(FDevelopment.Tracker.Changes) > 0 then
  begin
    FParts.Changes := AddChanges(FStack, FDevelopment.Tracker.Changes);
  end;
  AddPullSection;
end;
function UnitCaption(const AGroup: TAtlasIssueUnitGroup; const AUnit: TAtlasIssueUnit): string;
var
  mFolder: string;
begin
  // Unter dem Projektordner relativ, sonst vollständig.
  Result := AUnit.Path;
  if AGroup.ProjectFile <> '' then
  begin
    mFolder := IncludeTrailingPathDelimiter(ExtractFilePath(AGroup.ProjectFile));
    if SameText(Copy(AUnit.Path, 1, Length(mFolder)), mFolder) then
    begin
      Result := Copy(AUnit.Path, Length(mFolder) + 1, MaxInt);
    end;
  end;
  if AUnit.Deleted then
  begin
    Result := TAtlasIssueDevStrings.Fmt(TAtlasIssueDevTextId.IssueDevDeleted, [Result]);
  end;
end;

procedure TAtlasIssueDevelopmentView.AddUnits;
var
  mGroup: TAtlasIssueUnitGroup;
  mUnit: TAtlasIssueUnit;
  mNode: TTreeNode;
  mCaption: string;
  mRows: Integer;
begin
  FStack.AddLabel(TAtlasIssueDevStrings.Fmt(TAtlasIssueDevTextId.IssueDevUnits, [FDevelopment.UnitCount]), True);
  if FDevelopment.UnitCount = 0 then
  begin
    FStack.AddNote(TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevNoUnits));
    Exit;
  end;
  FParts.Units := TTreeView.Create(Self);
  FStack.Place(FParts.Units);
  FParts.Units.ReadOnly := True;
  FParts.Units.HideSelection := False;
  FParts.Units.ShowRoot := True;
  mRows := 0;
  FParts.Units.Items.BeginUpdate;
  try
    for mGroup in FDevelopment.Units do
    begin
      mCaption := mGroup.Project;
      if mCaption = '' then
      begin
        mCaption := TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevOtherFiles);
      end;
      mNode := FParts.Units.Items.AddChildObject(nil, Format('%s (%d)', [mCaption, Length(mGroup.Units)]),
        Pointer(-1));
      Inc(mRows);
      for mUnit in mGroup.Units do
      begin
        FUnitList := FUnitList + [mUnit];
        FParts.Units.Items.AddChildObject(mNode, UnitCaption(mGroup, mUnit), Pointer(NativeInt(High(FUnitList))));
        Inc(mRows);
      end;
      mNode.Expand(False);
    end;
  finally
    FParts.Units.Items.EndUpdate;
  end;
  FParts.Units.Height := (Min(mRows, cUnitsMaxRows) + 1) * MulDiv(cUnitRowHeight, CurrentPPI, 96);
  FParts.Units.OnClick := UnitsClick;
  FParts.Units.OnKeyDown := UnitsKeyDown;
end;

{ TAtlasIssueDevelopmentProbe }

class function TAtlasIssueDevelopmentProbe.StatusText(AView: TAtlasIssueDevelopmentView): string;
begin
  Result := '';
  if AView.Parts.Status <> nil then
  begin
    Result := AView.Parts.Status.Caption;
  end;
end;
class function TAtlasIssueDevelopmentProbe.UnitLines(AView: TAtlasIssueDevelopmentView): TArray<string>;
var
  mIndex: Integer;
  mNode: TTreeNode;
begin
  Result := nil;
  if AView.Parts.Units = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to AView.Parts.Units.Items.Count - 1 do
  begin
    mNode := AView.Parts.Units.Items[mIndex];
    if mNode.Level = 0 then
    begin
      Result := Result + [mNode.Text];
    end
    else
    begin
      Result := Result + ['  ' + mNode.Text];
    end;
  end;
end;

procedure TAtlasIssueDevelopmentView.PullsDblClick(Sender: TObject);
var
  mPull: TAtlasTrackerPull;
begin
  if (FParts.Pulls = nil) or (FParts.Pulls.Selected = nil) or
    (TAtlasListRows.RowIndexOf(FParts.Pulls.Selected) > High(FDevelopment.Tracker.Pulls)) then
  begin
    Exit;
  end;
  mPull := FDevelopment.Tracker.Pulls[TAtlasListRows.RowIndexOf(FParts.Pulls.Selected)];
  if (mPull.Page <> '') and Assigned(FEvents.OpenPull) then
  begin
    FEvents.OpenPull(mPull);
  end;
end;

procedure TAtlasIssueDevelopmentView.UnitsClick(Sender: TObject);
var
  mIndex: NativeInt;
begin
  if (FParts.Units = nil) or (FParts.Units.Selected = nil) then
  begin
    Exit;
  end;
  mIndex := NativeInt(FParts.Units.Selected.Data);
  if (mIndex < 0) or (mIndex > High(FUnitList)) or FUnitList[mIndex].Deleted then
  begin
    Exit;
  end;
  if Assigned(FEvents.OpenUnit) then
  begin
    FEvents.OpenUnit(FUnitList[mIndex]);
  end;
end;

procedure TAtlasIssueDevelopmentView.UnitsKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    UnitsClick(Sender);
    Key := 0;
  end;
end;

procedure TAtlasIssueDevelopmentView.ScrollWheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer;
  MousePos: TPoint; var Handled: Boolean);
begin
  VertScrollBar.Position := VertScrollBar.Position - WheelDelta div 2;
  Handled := True;
end;

procedure TAtlasIssueDevelopmentView.ShowLoading;
begin
  FHasDevelopment := False;
  FDevelopment := TAtlasIssueDevelopment.Empty;
  Clear;
  FParts.Status := FStack.AddNote(TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevLoading));
end;

procedure TAtlasIssueDevelopmentView.ShowNote(const AText: string);
begin
  FHasDevelopment := False;
  FDevelopment := TAtlasIssueDevelopment.Empty;
  Clear;
  FParts.Status := FStack.AddNote(AText);
end;

procedure TAtlasIssueDevelopmentView.ShowDiff(const ATitle: string; const ALines: TArray<string>);
begin
  TAtlasUndoDiffView.Execute(ATitle, ALines);
end;

procedure TAtlasIssueDevelopmentView.ShowDevelopment(const ADevelopment: TAtlasIssueDevelopment;
  const ATrackerNote: string);
begin
  ShowDevelopment(ADevelopment, ATrackerNote, '');
end;

procedure TAtlasIssueDevelopmentView.ShowDevelopment(const ADevelopment: TAtlasIssueDevelopment;
  const ATrackerNote, AVcsNote: string);
var
  mVcs: string;
begin
  FDevelopment := ADevelopment;
  FHasDevelopment := True;
  FTrackerNote := ATrackerNote;
  FVcsNote := AVcsNote;
  DisableAlign;
  try
    Clear;
    mVcs := AVcsNote;
    if mVcs = '' then
    begin
      mVcs := VcsText(ADevelopment);
    end;
    if mVcs <> '' then
    begin
      FParts.Status := FStack.AddNote(mVcs);
    end
    else
    begin
      AddBranches;
      AddCommits;
    end;
    AddTracker(ATrackerNote);
    if mVcs = '' then
    begin
      AddUnits;
    end;
  finally
    EnableAlign;
  end;
  VertScrollBar.Position := 0;
end;

procedure TAtlasIssueDevelopmentView.ApplyColors(const AColors: TAtlasColors);
begin
  FStack.Colors := AColors;
  Color := ToColor(AColors.Surface);
  ParentBackground := False;
  if FHasDevelopment then
  begin
    ShowDevelopment(FDevelopment, FTrackerNote, FVcsNote);
  end
  else if FParts.Status <> nil then
  begin
    FParts.Status.Font.Color := ToColor(AColors.Muted);
  end;
end;

function TAtlasIssueDevelopmentView.GetDevelopment: TAtlasIssueDevelopment;
begin
  Result := FDevelopment;
end;

function TAtlasIssueDevelopmentView.GetHasDevelopment: Boolean;
begin
  Result := FHasDevelopment;
end;

function TAtlasIssueDevelopmentView.GetEvents: TAtlasIssueDevelopmentEvents;
begin
  Result := FEvents;
end;

procedure TAtlasIssueDevelopmentView.SetEvents(const AEvents: TAtlasIssueDevelopmentEvents);
begin
  FEvents := AEvents;
end;

end.
