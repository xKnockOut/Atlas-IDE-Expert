/// <summary>Checkliste im Fenster „Atlas-Issue“: Kästchen, Marken ihrer Tests, Zeilen darunter und Menü.</summary>
/// <remarks>
/// Checkliste der Beschreibung im Fenster „Atlas-Issue“ (#1273) mit ihren Tests (#2644). Hinter jedem Punkt stehen
/// Marken seiner Tests: Ein Klick springt zum Test, ein Doppelklick führt ihn aus; deshalb wartet der Sprung die
/// Doppelklickzeit ab. „kein Test“ öffnet die Auswahl. Rechtsklick auf einen Punkt zeigt sein Menü: je verknüpftem
/// Test ein Untermenü (Zum Test, Ausführen, Verknüpfung lösen), darunter „Mit Test verknüpfen …“ und „Test am Cursor
/// verknüpfen“. Unter der Beschreibung stehen belegte Punkte zum Abhaken und verwaiste Verknüpfungen.
/// Kästchen in Textfeldern mit Akzeptanzkriterien (#3640) bereitet PrepareField vor: ohne Marken und Menü.
/// SetLock macht die Kästchen nur lesend, weil der Tracker abgelehnt hat oder das Recht fehlt (#2437), und gibt sie
/// wieder frei, ohne neu zu bauen.
/// Alles wird nur als Wunsch gemeldet; der Ablauf liegt in
/// Atlas.IDE.Tracker.Issues.Internals.ChecklistTestFlow.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.TaskTests;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.ExtCtrls,
  Vcl.Menus,
  Vcl.StdCtrls,
  Atlas.IDE.Tracker.Issues.Contract.ChecklistTestLinks,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Hosting.DocBox,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Layout;

type
  /// <summary>Ziel zum Blättern: Fläche mit dem ersten Kästchen und ein noch offener Wunsch.</summary>
  TAtlasIssueTaskTarget = record
    /// <summary>nil ohne Kästchen.</summary>
    Box: TAtlasIssueDocBox;
    /// <summary>Hierher blättern, sobald Box zu sehen ist.</summary>
    Wanted: Boolean;
    /// <summary>ADoc merken, wenn es das erste mit Kästchen ist.</summary>
    procedure Take(ADoc: TAtlasIssueDocBox);
    /// <summary>Einen offenen Wunsch in ALayout erfüllen.</summary>
    procedure Fulfil(ALayout: TAtlasIssueLayout);
  end;

  /// <summary>Ziele im Inhalt des Issues.</summary>
  TAtlasIssueTaskTargets = record
    /// <summary>Checkliste der Beschreibung.</summary>
    Description: TAtlasIssueTaskTarget;
    /// <summary>Akzeptanzkriterien (#3640).</summary>
    Acceptance: TAtlasIssueTaskTarget;
  end;

  /// <summary>Checkliste der Beschreibung; übersetzt Klicks auf Marken und das Menü eines Punkts in Wünsche. Gehört
  /// den Abschnitten des Fensters.</summary>
  TAtlasIssueTaskTests = class(TComponent, IAtlasIssueChecklistView)
  private
    FLayout: TAtlasIssueLayout;
    FShown: TAtlasChecklistTestsShown;
    FTargets: TAtlasIssueTaskTargets;
    /// <summary>Vorbereitete Doku-Flächen der Beschreibung und der Akzeptanzkriterien.</summary>
    FDocs: TArray<TAtlasIssueDocBox>;
    FOnSend: TProc<TAtlasChecklistTestRequest>;
    FOnRebuild: TProc;
    FOnDefer: TProc<TProc>;
    /// <summary>Läuft vom ersten Klick auf eine Marke bis zum Ende der Doppelklickzeit.</summary>
    FTimer: TTimer;
    /// <summary>Sprung zum Test des ersten Klicks, gültig, solange FTimer läuft.</summary>
    FPending: TAtlasChecklistTestRequest;
    FMenu: TPopupMenu;
    /// <summary>Zeilen „Verknüpfung lösen“ in der Reihenfolge der verwaisten Verknüpfungen.</summary>
    FUnlinks: TArray<TLabel>;
    /// <summary>Wünsche der Menüeinträge; Tag = Platz.</summary>
    FRequests: TArray<TAtlasChecklistTestRequest>;
    /// <summary>Wunsch ARequest melden.</summary>
    procedure Send(const ARequest: TAtlasChecklistTestRequest);
    /// <summary>Doppelklickzeit vorbei: Es war ein einfacher Klick.</summary>
    procedure TimerFired(Sender: TObject);
    /// <summary>Eintrag ACaption unter AParent, der ARequest meldet.</summary>
    function AddItem(AParent: TMenuItem; const ACaption: string; const ARequest: TAtlasChecklistTestRequest):
      TMenuItem;
    /// <summary>Untermenü des Tests ATest am Punkt AItem.</summary>
    procedure AddTest(const AItem: TAtlasChecklistItemRef; const ATest: TAtlasLinkedTest);
    /// <summary>Menüeintrag gewählt.</summary>
    procedure MenuClick(Sender: TObject);
    /// <summary>Punkt ATask des gezeigten Berichts; False ohne Tests (Einstellung, Modul), ohne den Punkt
    /// oder ohne seinen Text.</summary>
    function TryItem(ATask: Integer; out AItem: TAtlasChecklistItemTests): Boolean;
  public
    /// <summary>Teil von AOwner; Zeilen unter der Beschreibung entstehen über ALayout.</summary>
    constructor Create(AOwner: TComponent; ALayout: TAtlasIssueLayout); reintroduce;
    destructor Destroy; override;
    /// <summary>Stand der Tests AShown übernehmen und zeigen, wenn sich dadurch etwas Sichtbares ändert.</summary>
    procedure ShowTests(const AShown: TAtlasChecklistTestsShown);
    /// <summary>Stand der Tests vergessen (anderes oder kein Issue).</summary>
    procedure Reset;
    /// <inheritdoc/>
    procedure Reveal;
    /// <inheritdoc/>
    procedure RevealAcceptance;
    /// <summary>Der Inhalt steht: einen offenen Wunsch aus Reveal bzw. RevealAcceptance erfüllen.</summary>
    procedure ContentShown;
    /// <summary>Der Inhalt wird abgeräumt.</summary>
    procedure Clear;
    /// <summary>Marken und Menü in ADoc vorbereiten; ob die Kästchen anklickbar sind, sagt SetLock.</summary>
    procedure Prepare(ADoc: TAtlasIssueDocBox);
    /// <summary>Kästchen eines Textfelds mit Akzeptanzkriterien in ADoc vorbereiten (#3640).</summary>
    procedure PrepareField(ADoc: TAtlasIssueDocBox);
    /// <summary>Kästchen der vorbereiteten Flächen mit AReadOnly nur lesend; AReason: Grund im Tooltip, '' = der
    /// Tracker hat das Schreiben abgelehnt.</summary>
    procedure SetLock(AReadOnly: Boolean; const AReason: string);
    /// <summary>Zeilen unter der Beschreibung: belegte Punkte abhaken und verwaiste Verknüpfungen lösen; Ergebnis ist
    /// die Zeile zum Abhaken, nil ohne.</summary>
    function AddLines: TLabel;
    /// <summary>Punkt der verwaisten Verknüpfung zur Zeile ASender aus AddLines; ohne Wortlaut, wenn es keine ist.
    /// </summary>
    function OrphanOf(ASender: TObject): TAtlasChecklistItemRef;
    /// <summary>Klick auf die Marke AMark; der zweite auf dieselbe innerhalb der Doppelklickzeit führt den Test aus.
    /// Eine Marke, die der Punkt nicht zeigt, zählt nicht.</summary>
    procedure ClickMark(const AMark: TAtlasChecklistTestMark);
    /// <summary>Menü für den Punkt ATask füllen; False, wenn er keines hat.</summary>
    function PrepareMenu(ATask: Integer): Boolean;
    /// <summary>Menü des Punkts ATask nach dem laufenden Rechtsklick an der Bildschirmposition APoint zeigen; False,
    /// wenn er keines hat. Nicht im Klick: Ist das Menü offen, kann ein Testlauf den Inhalt samt der angeklickten
    /// Fläche ersetzen.</summary>
    function PopupLater(ATask: Integer; const APoint: TPoint): Boolean;
    /// <summary>Menü des zuletzt vorbereiteten Punkts.</summary>
    property Menu: TPopupMenu read FMenu;
    /// <summary>Gezeigter Stand der Tests.</summary>
    property Shown: TAtlasChecklistTestsShown read FShown;
    /// <summary>Checkliste und Akzeptanzkriterien als Ziele zum Blättern.</summary>
    property Targets: TAtlasIssueTaskTargets read FTargets;
    /// <summary>Bekommt die Wünsche.</summary>
    property OnSend: TProc<TAtlasChecklistTestRequest> read FOnSend write FOnSend;
    /// <summary>Den Inhalt an derselben Stelle neu aufbauen.</summary>
    property OnRebuild: TProc read FOnRebuild write FOnRebuild;
    /// <summary>Führt etwas nach dem laufenden Klick aus.</summary>
    property OnDefer: TProc<TProc> read FOnDefer write FOnDefer;
  end;

implementation

uses
  Winapi.Windows,
  Atlas.Plugin.Calls.Optional,
  Atlas.Vcl.Controls.Menus,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Types,
  Atlas.IDE.Tracker.Issues.Hosting.Texts;

/// <summary>Zeigen AOld und ANew dieselben Marken: gleiche Tests im selben Stand?</summary>
function SameMarks(const AOld, ANew: TArray<TAtlasLinkedTest>): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(AOld) = Length(ANew);
  mIndex := 0;
  while Result and (mIndex < Length(ANew)) do
  begin
    Result := (AOld[mIndex].Name = ANew[mIndex].Name) and (AOld[mIndex].State = ANew[mIndex].State);
    Inc(mIndex);
  end;
end;

/// <summary>Ergeben AOld und ANew dieselben Zeilen zu verwaisten Verknüpfungen?</summary>
function SameOrphans(const AOld, ANew: TArray<TAtlasChecklistTestLink>): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(AOld) = Length(ANew);
  mIndex := 0;
  while Result and (mIndex < Length(ANew)) do
  begin
    Result := (AOld[mIndex].ItemText = ANew[mIndex].ItemText) and
      (string.Join(#10, AOld[mIndex].Tests) = string.Join(#10, ANew[mIndex].Tests));
    Inc(mIndex);
  end;
end;

/// <summary>Sehen AOld und ANew im Fenster gleich aus? Kästchen und Wortlaut kommen aus der Beschreibung, nicht aus
/// dem Bericht.</summary>
function LooksSame(const AOld, ANew: TAtlasChecklistTestsReport): Boolean;
var
  mIndex: Integer;
begin
  Result := (Length(AOld.Items) = Length(ANew.Items)) and (AOld.CoveredCount = ANew.CoveredCount) and
    SameOrphans(AOld.Orphans, ANew.Orphans);
  mIndex := 0;
  while Result and (mIndex < Length(ANew.Items)) do
  begin
    Result := SameMarks(AOld.Items[mIndex].Tests, ANew.Items[mIndex].Tests);
    Inc(mIndex);
  end;
end;

/// <summary>Zeigt der Punkt AItem die Marke des Tests ATest ('' = „kein Test“)?</summary>
function HasMark(const AItem: TAtlasChecklistItemTests; const ATest: string): Boolean;
var
  mTest: TAtlasLinkedTest;
begin
  Result := (ATest = '') and (Length(AItem.Tests) = 0);
  for mTest in AItem.Tests do
  begin
    Result := Result or (mTest.Name = ATest);
  end;
end;

{ TAtlasIssueTaskTarget }

procedure TAtlasIssueTaskTarget.Take(ADoc: TAtlasIssueDocBox);
begin
  if (Box = nil) and ADoc.HasTasks then
  begin
    Box := ADoc;
  end;
end;

procedure TAtlasIssueTaskTarget.Fulfil(ALayout: TAtlasIssueLayout);
begin
  if Wanted and (Box <> nil) then
  begin
    Wanted := False;
    ALayout.ScrollToControl(Box);
  end;
end;

{ TAtlasIssueTaskTests }

constructor TAtlasIssueTaskTests.Create(AOwner: TComponent; ALayout: TAtlasIssueLayout);
begin
  inherited Create(AOwner);
  FLayout := ALayout;
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.OnTimer := TimerFired;
  FMenu := TPopupMenu.Create(Self);
end;

destructor TAtlasIssueTaskTests.Destroy;
begin
  FTimer.Enabled := False;
  FOnSend := nil;
  FOnRebuild := nil;
  FOnDefer := nil;
  inherited Destroy;
end;

procedure TAtlasIssueTaskTests.ShowTests(const AShown: TAtlasChecklistTestsShown);
var
  mVisible: Boolean;
begin
  // Ohne Verknüpfungen (nur das Menü) und bei gleichen Marken und Zeilen kein Neuaufbau: Er kostet Auswahl, Fokus und
  // aufgeklappte Knoten, und jedes Ende eines Testlaufs kommt hier an.
  mVisible := (FShown.Report.AnyLink or AShown.Report.AnyLink) and not LooksSame(FShown.Report, AShown.Report);
  FShown := AShown;
  if mVisible then
  begin
    TAtlasCalls.Call(FOnRebuild);
  end;
end;

procedure TAtlasIssueTaskTests.Reset;
begin
  FShown := Default(TAtlasChecklistTestsShown);
end;

procedure TAtlasIssueTaskTests.Reveal;
begin
  FTargets.Description.Wanted := True;
  ContentShown;
end;

procedure TAtlasIssueTaskTests.RevealAcceptance;
begin
  FTargets.Acceptance.Wanted := True;
  ContentShown;
end;

procedure TAtlasIssueTaskTests.ContentShown;
begin
  FTargets.Description.Fulfil(FLayout);
  FTargets.Acceptance.Fulfil(FLayout);
end;

procedure TAtlasIssueTaskTests.Clear;
begin
  FTargets.Description.Box := nil;
  FTargets.Acceptance.Box := nil;
  FDocs := nil;
  FUnlinks := nil;
end;

procedure TAtlasIssueTaskTests.SetLock(AReadOnly: Boolean; const AReason: string);
var
  mDoc: TAtlasIssueDocBox;
  mHints: TAtlasIssueTaskHints;
  mHint: string;
begin
  mHint := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueChecklistToggleHint);
  if AReason <> '' then
  begin
    mHint := AReason;
  end
  else if AReadOnly then
  begin
    mHint := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueChecklistReadOnly);
  end;
  for mDoc in FDocs do
  begin
    mHints := mDoc.Hints;
    mHints.Task := mHint;
    mDoc.Hints := mHints;
    mDoc.TasksLocked := AReadOnly;
  end;
end;

procedure TAtlasIssueTaskTests.Prepare(ADoc: TAtlasIssueDocBox);
var
  mHints: TAtlasIssueTaskHints;
begin
  FDocs := FDocs + [ADoc];
  mHints := Default(TAtlasIssueTaskHints);
  mHints.Test := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueTestsHint);
  mHints.NoTest := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueTestsNoneHint);
  ADoc.Hints := mHints;
  ADoc.OnTaskMenu :=
    function(ATask: Integer; const APoint: TPoint): Boolean
    begin
      Result := PopupLater(ATask, APoint);
    end;
  FTargets.Description.Take(ADoc);
end;

procedure TAtlasIssueTaskTests.PrepareField(ADoc: TAtlasIssueDocBox);
begin
  FDocs := FDocs + [ADoc];
  FTargets.Acceptance.Take(ADoc);
end;

function TAtlasIssueTaskTests.AddLines: TLabel;
var
  mCount: Integer;
  mText: string;
  mOrphan: TAtlasChecklistTestLink;
  mUnlink: TLabel;
begin
  Result := nil;
  mCount := FShown.Report.CoveredCount;
  if mCount > 0 then
  begin
    mText := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueTestsCoveredOne);
    if mCount > 1 then
    begin
      mText := TAtlasIssueStrings.Fmt(TAtlasIssueTextId.IssueTestsCovered, [mCount]);
    end;
    Result := FLayout.AddLinkText(mText, TAtlasIssuePart.CheckCovered);
  end;
  for mOrphan in FShown.Report.Orphans do
  begin
    FLayout.AddMuted(TAtlasIssueStrings.Fmt(TAtlasIssueTextId.IssueTestsOrphan, [mOrphan.ItemText,
      string.Join(', ', mOrphan.Tests)]), False);
    mUnlink := FLayout.AddLinkText(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueTestsUnlink),
      TAtlasIssuePart.UnlinkOrphan);
    mUnlink.Hint := mOrphan.ItemText;
    mUnlink.ShowHint := True;
    FUnlinks := FUnlinks + [mUnlink];
  end;
end;

function TAtlasIssueTaskTests.OrphanOf(ASender: TObject): TAtlasChecklistItemRef;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasChecklistItemRef);
  for mIndex := 0 to High(FUnlinks) do
  begin
    if FUnlinks[mIndex] = ASender then
    begin
      Result := FShown.Report.Orphans[mIndex].Ref;
    end;
  end;
end;

procedure TAtlasIssueTaskTests.Send(const ARequest: TAtlasChecklistTestRequest);
begin
  if Assigned(FOnSend) then
  begin
    FOnSend(ARequest);
  end;
end;

procedure TAtlasIssueTaskTests.TimerFired(Sender: TObject);
begin
  FTimer.Enabled := False;
  Send(FPending);
end;

function TAtlasIssueTaskTests.TryItem(ATask: Integer; out AItem: TAtlasChecklistItemTests): Boolean;
begin
  AItem := Default(TAtlasChecklistItemTests);
  // Ein Punkt ohne Text ist nicht wiederzuerkennen, eine Verknüpfung verfiele.
  Result := FShown.Available and (ATask >= 0) and (ATask < Length(FShown.Report.Items)) and
    (FShown.Report.Items[ATask].Item.Text <> '');
  if Result then
  begin
    AItem := FShown.Report.Items[ATask];
  end;
end;

procedure TAtlasIssueTaskTests.ClickMark(const AMark: TAtlasChecklistTestMark);
var
  mItem: TAtlasChecklistItemTests;
  mSecond: Boolean;
begin
  mSecond := FTimer.Enabled and (FPending.Test = AMark.Test);
  FTimer.Enabled := False;
  // Nur, was hinter dem Punkt steht: Die Marke kommt als Adresse eines Links an.
  if not TryItem(AMark.Item, mItem) or not HasMark(mItem, AMark.Test) then
  begin
    Exit;
  end;
  if AMark.Test = '' then
  begin
    Send(TAtlasChecklistTestRequest.Create(TAtlasChecklistTestWish.Pick, mItem.Ref, ''));
  end
  else if mSecond then
  begin
    Send(TAtlasChecklistTestRequest.Create(TAtlasChecklistTestWish.RunTest, mItem.Ref, AMark.Test));
  end
  else
  begin
    FPending := TAtlasChecklistTestRequest.Create(TAtlasChecklistTestWish.GoToTest, mItem.Ref, AMark.Test);
    FTimer.Interval := GetDoubleClickTime;
    FTimer.Enabled := True;
  end;
end;

function TAtlasIssueTaskTests.AddItem(AParent: TMenuItem; const ACaption: string;
  const ARequest: TAtlasChecklistTestRequest): TMenuItem;
begin
  Result := TAtlasMenus.Add(FMenu, AParent, ACaption, Length(FRequests), MenuClick);
  SetLength(FRequests, Length(FRequests) + 1);
  FRequests[High(FRequests)] := ARequest;
end;

procedure TAtlasIssueTaskTests.AddTest(const AItem: TAtlasChecklistItemRef; const ATest: TAtlasLinkedTest);
var
  mTest: TMenuItem;
begin
  mTest := TAtlasMenus.Add(FMenu, FMenu.Items, ATest.Name, 0, nil);
  AddItem(mTest, TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueTestsGoTo),
    TAtlasChecklistTestRequest.Create(TAtlasChecklistTestWish.GoToTest, AItem, ATest.Name)).Default := True;
  AddItem(mTest, TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueTestsRun),
    TAtlasChecklistTestRequest.Create(TAtlasChecklistTestWish.RunTest, AItem, ATest.Name));
  AddItem(mTest, TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueTestsUnlink),
    TAtlasChecklistTestRequest.Create(TAtlasChecklistTestWish.Unlink, AItem, ATest.Name));
end;

procedure TAtlasIssueTaskTests.MenuClick(Sender: TObject);
var
  mIndex: Integer;
begin
  mIndex := (Sender as TMenuItem).Tag;
  if mIndex < Length(FRequests) then
  begin
    Send(FRequests[mIndex]);
  end;
end;

function TAtlasIssueTaskTests.PrepareMenu(ATask: Integer): Boolean;
var
  mItem: TAtlasChecklistItemTests;
  mTest: TAtlasLinkedTest;
begin
  FMenu.Items.Clear;
  FRequests := nil;
  Result := TryItem(ATask, mItem);
  if not Result then
  begin
    Exit;
  end;
  for mTest in mItem.Tests do
  begin
    AddTest(mItem.Ref, mTest);
  end;
  if FMenu.Items.Count > 0 then
  begin
    FMenu.Items.NewBottomLine;
  end;
  AddItem(FMenu.Items, TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueTestsPick),
    TAtlasChecklistTestRequest.Create(TAtlasChecklistTestWish.Pick, mItem.Ref, ''));
  AddItem(FMenu.Items, TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueTestsAtCursor),
    TAtlasChecklistTestRequest.Create(TAtlasChecklistTestWish.AtCursor, mItem.Ref, ''));
end;

function TAtlasIssueTaskTests.PopupLater(ATask: Integer; const APoint: TPoint): Boolean;
var
  mItem: TAtlasChecklistItemTests;
  mPoint: TPoint;
begin
  Result := TryItem(ATask, mItem) and Assigned(FOnDefer);
  if Result then
  begin
    mPoint := APoint;
    FOnDefer(
      procedure
      begin
        if PrepareMenu(ATask) then
        begin
          FMenu.Popup(mPoint.X, mPoint.Y);
        end;
      end);
  end;
end;

end.
