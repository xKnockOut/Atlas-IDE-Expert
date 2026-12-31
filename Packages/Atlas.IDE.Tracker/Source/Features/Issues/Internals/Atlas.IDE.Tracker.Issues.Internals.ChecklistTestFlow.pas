/// <summary>Ablauf der Tests zu den Punkten einer Checkliste (#2644): zeigen, verknüpfen, ausführen, abhaken; ohne
/// VCL.</summary>
/// <remarks>
/// Ablauf der verknüpften Tests im Fenster „Atlas-Issue“ (#2644, issues.checklistTests), ohne VCL und Open Tools API.
/// Alles von außen kommt über TAtlasChecklistTestHooks:
/// - Zustände, Auswahl, Sprung und Lauf liefert das Modul Tests über IAtlasTestCatalog
///   (Atlas.IDE.Base.Foundation.Tests); jedes Mal neu gefragt. Ohne Modul gibt es weder Marken noch Menü.
/// - Ändert sich der Wortlaut eines wiedererkannten Punkts, wird die Verknüpfung nachgeführt; verwaiste bleiben, bis
///   der Benutzer sie löst.
/// - Abgehakt wird nur auf Wunsch, mit issues.checklistTests.autoCheck am Ende eines Testlaufs, in dem ein Test des
///   Punkts dabei war, und immer über den sicheren Weg der Checkliste (Hook Check). Ein roter Test nimmt kein
///   Häkchen weg. Schreibt die Checkliste am Ende des Laufs gerade selbst, folgt das Abhaken, sobald sie fertig ist;
///   was der Benutzer dabei selbst geöffnet hat, bleibt offen.
/// Aufrufe nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Internals.ChecklistTestFlow;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.Plugin.Markdown.Contract,
  Atlas.IDE.Tracker.Issues.Contract.ChecklistTestLinks;

type
  /// <summary>Einstellungen issues.checklistTests und issues.checklistTests.autoCheck.</summary>
  TAtlasChecklistTestOptions = record
    /// <summary>Punkte lassen sich mit Tests verknüpfen.</summary>
    Enabled: Boolean;
    /// <summary>Belegte Punkte nach einem Lauf ihrer Tests ohne Rückfrage abhaken.</summary>
    AutoCheck: Boolean;
  end;

  /// <summary>Issue, zu dessen Checkliste die Tests gehören.</summary>
  TAtlasChecklistTestIssue = record
    /// <summary>Tracker des Issues.</summary>
    Target: TAtlasTrackerTarget;
    /// <summary>Kennung des Issues.</summary>
    Key: string;
    /// <summary>Beschreibung (Markdown) mit der Checkliste.</summary>
    Description: string;
  end;

  /// <summary>Gezeigtes Issue; False ohne geladene Einzelheiten.</summary>
  TAtlasChecklistTestIssueHook = reference to function(out AIssue: TAtlasChecklistTestIssue): Boolean;

  /// <summary>Was der Ablauf von außen braucht; nil = nicht vorhanden.</summary>
  TAtlasChecklistTestHooks = record
    /// <summary>Einstellungen, jedes Mal neu gelesen.</summary>
    Options: TFunc<TAtlasChecklistTestOptions>;
    /// <summary>Tests der Projektgruppe; nil ohne Modul Tests bzw. ohne Projekt.</summary>
    Catalog: TFunc<IAtlasTestCatalog>;
    /// <summary>Gezeigtes Issue.</summary>
    Issue: TAtlasChecklistTestIssueHook;
    /// <summary>Gemerkte Verknüpfungen des Issues (Tracker, Kennung).</summary>
    Links: TFunc<TAtlasTrackerTarget, string, TArray<TAtlasChecklistTestLink>>;
    /// <summary>Verknüpfungen des Issues merken.</summary>
    Save: TProc<TAtlasTrackerTarget, string, TArray<TAtlasChecklistTestLink>>;
    /// <summary>Marken im Fenster zeigen.</summary>
    Show: TProc<TAtlasChecklistTestsShown>;
    /// <summary>Punkte des gezeigten Issues abhaken; False, wenn die Checkliste gerade nicht schreiben kann.</summary>
    Check: TFunc<TArray<TAtlasChecklistItem>, Boolean>;
    /// <summary>Hinweis im Fenster.</summary>
    Notice: TProc<string>;
  end;

  /// <summary>Zeigt und ändert die Tests zur Checkliste des gezeigten Issues.</summary>
  TAtlasChecklistTestFlow = class
  private
    FHooks: TAtlasChecklistTestHooks;
    /// <summary>Punkte, die am Ende eines Laufs abzuhaken waren, als die Checkliste gerade schrieb; gelten bis zum Ende
    /// dieses Schreibens, zum nächsten Lauf oder bis ein Issue gezeigt wird.</summary>
    FRefused: TArray<TAtlasChecklistItem>;
    /// <summary>Tests des Moduls; nil, wenn die Einstellung aus ist oder das Modul fehlt.</summary>
    function Catalog: IAtlasTestCatalog;
    /// <summary>Verknüpfungen von AIssue, nachgeführt auf den Wortlaut der Punkte AItems.</summary>
    function LinksFor(const AIssue: TAtlasChecklistTestIssue; const AItems: TArray<TAtlasChecklistItem>):
      TArray<TAtlasChecklistTestLink>;
    /// <summary>Auswertung von AIssue mit den Zuständen aus ACatalog.</summary>
    function ReportOf(const AIssue: TAtlasChecklistTestIssue; const ACatalog: IAtlasTestCatalog; AAutoCheck: Boolean):
      TAtlasChecklistTestsReport;
    /// <summary>Zeigt die Marken; AFinished: am Ende eines Testlaufs, dann ggf. abhaken, mit AOnly nur diese Punkte.
    /// </summary>
    procedure Update(AFinished: Boolean; const AOnly: TArray<TAtlasChecklistItem>);
    /// <summary>Hakt die Punkte AItems ab, ohne Punkte nichts; False, wenn die Checkliste ablehnt.</summary>
    function CheckItems(const AItems: TArray<TAtlasChecklistItem>): Boolean;
    /// <summary>Führt den Test ATest aus; scheitert das, steht der Grund im Fenster.</summary>
    procedure RunTest(const ACatalog: IAtlasTestCatalog; const ATest: string);
    /// <summary>Ändert die Verknüpfungen von AIssue nach ARequest (Pick, AtCursor, Unlink).</summary>
    procedure ChangeLinks(const AIssue: TAtlasChecklistTestIssue; const ACatalog: IAtlasTestCatalog;
      const ARequest: TAtlasChecklistTestRequest);
    /// <summary>Neue Verknüpfungen zu ARequest; False, wenn sich nichts ändert.</summary>
    function Changed(const ACatalog: IAtlasTestCatalog; const ARequest: TAtlasChecklistTestRequest;
      var ALinks: TArray<TAtlasChecklistTestLink>): Boolean;
  public
    /// <summary>Ablauf mit den Verbindungen AHooks.</summary>
    constructor Create(const AHooks: TAtlasChecklistTestHooks);
    /// <summary>Das Fenster zeigt ein anderes oder dasselbe Issue frisch: Marken dazu.</summary>
    procedure Shown;
    /// <summary>Ein Schreiben der Checkliste ist zu Ende. Mit ARetry Marken neu zeigen und ein dabei abgelehntes
    /// Abhaken einmal nachholen; ohne ist am gezeigten Issue nichts geschrieben, das Abhaken verfällt.</summary>
    procedure WriteEnded(ARetry: Boolean);
    /// <summary>Marken des gezeigten Issues neu zeigen (nach dem Verknüpfen, geänderte Einstellung).</summary>
    procedure Refresh;
    /// <summary>Ein Testlauf ist zu Ende: Marken neu zeigen, mit autoCheck belegte Punkte abhaken.</summary>
    procedure TestsFinished;
    /// <summary>Wunsch ARequest aus dem Fenster ausführen.</summary>
    procedure Handle(const ARequest: TAtlasChecklistTestRequest);
    /// <summary>Hinweiszeilen beim Beenden von AIssue: Punkte mit rotem Test und Punkte ohne Test; leer, wenn kein
    /// Punkt des Issues mit einem Test verknüpft ist.</summary>
    function EndNotes(const AIssue: TAtlasChecklistTestIssue): TArray<string>;
    /// <summary>Verbindungen lösen; danach wirkungslos.</summary>
    procedure Stop;
  end;

implementation

uses
  System.Math,
  Atlas.Plugin.Markdown.Checklist,
  Atlas.IDE.Tracker.Issues.Internals.ChecklistTestLinks,
  Atlas.IDE.Tracker.Issues.Internals.Texts;

const
  /// <summary>Stand aus dem Vertrag des Moduls Tests in den Stand der Checkliste.</summary>
  cLinkedState: array[TAtlasNamedTestState] of TAtlasLinkedTestState = (TAtlasLinkedTestState.NotRun,
    TAtlasLinkedTestState.Passed, TAtlasLinkedTestState.Failed);
  /// <summary>So viele Punkte nennt ein Hinweis beim Beenden beim Namen.</summary>
  cMaxNames = 3;

/// <summary>Punkte aus AItems, die nach Nummer und Wortlaut auch in AOnly stehen; ohne AOnly alle.</summary>
function Restricted(const AItems, AOnly: TArray<TAtlasChecklistItem>): TArray<TAtlasChecklistItem>;
var
  mItem, mOther: TAtlasChecklistItem;
begin
  Result := AItems;
  if Length(AOnly) = 0 then
  begin
    Exit;
  end;
  Result := nil;
  for mItem in AItems do
  begin
    for mOther in AOnly do
    begin
      if (mItem.Index = mOther.Index) and (mItem.Text = mOther.Text) then
      begin
        Result := Result + [mItem];
        Break;
      end;
    end;
  end;
end;

/// <summary>Die ersten cMaxNames Punkte aus AItems in Anführungszeichen, der Rest als Zahl.</summary>
function NamesText(const AItems: TArray<string>): string;
var
  mNames: TArray<string>;
  mIndex: Integer;
begin
  mNames := nil;
  SetLength(mNames, Min(Length(AItems), cMaxNames));
  for mIndex := 0 to High(mNames) do
  begin
    mNames[mIndex] := TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.ChecklistTestItem, [AItems[mIndex]]);
  end;
  Result := string.Join(', ', mNames);
  if Length(AItems) > cMaxNames then
  begin
    Result := TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.ChecklistTestMore, [Result,
      Integer(Length(AItems)) - cMaxNames]);
  end;
end;

/// <summary>Erkennen A und B ihren Punkt an denselben Angaben (Wortlaut, Nummer, ähnliche Nachbarn)?</summary>
function SameItem(const A, B: TAtlasChecklistTestLink): Boolean;
begin
  Result := (A.ItemText = B.ItemText) and (A.Number = B.Number) and (A.Same = B.Same) and
    (string.Join(#10, A.Similar) = string.Join(#10, B.Similar));
end;

{ TAtlasChecklistTestFlow }

constructor TAtlasChecklistTestFlow.Create(const AHooks: TAtlasChecklistTestHooks);
begin
  inherited Create;
  FHooks := AHooks;
end;

function TAtlasChecklistTestFlow.Catalog: IAtlasTestCatalog;
begin
  Result := nil;
  if Assigned(FHooks.Options) and Assigned(FHooks.Catalog) and FHooks.Options().Enabled then
  begin
    Result := FHooks.Catalog();
  end;
end;

function TAtlasChecklistTestFlow.LinksFor(const AIssue: TAtlasChecklistTestIssue;
  const AItems: TArray<TAtlasChecklistItem>): TArray<TAtlasChecklistTestLink>;
var
  mStored: TArray<TAtlasChecklistTestLink>;
  mIndex: Integer;
  mChanged: Boolean;
begin
  mStored := FHooks.Links(AIssue.Target, AIssue.Key);
  Result := TAtlasChecklistTestLinks.Rebind(AItems, mStored);
  mChanged := False;
  for mIndex := 0 to High(Result) do
  begin
    mChanged := mChanged or not SameItem(Result[mIndex], mStored[mIndex]);
  end;
  if mChanged then
  begin
    FHooks.Save(AIssue.Target, AIssue.Key, Result);
  end;
end;

function TAtlasChecklistTestFlow.ReportOf(const AIssue: TAtlasChecklistTestIssue; const ACatalog: IAtlasTestCatalog;
  AAutoCheck: Boolean): TAtlasChecklistTestsReport;
var
  mItems: TArray<TAtlasChecklistItem>;
  mLinks: TArray<TAtlasChecklistTestLink>;
  mNames: TArray<string>;
  mStates: TArray<TAtlasNamedTestState>;
  mRan: TArray<Boolean>;
  mLinked: TArray<TAtlasLinkedTest>;
  mIndex: Integer;
begin
  mItems := TAtlasChecklist.Items(AIssue.Description);
  mLinks := LinksFor(AIssue, mItems);
  mNames := TAtlasChecklistTestLinks.NamesOf(mLinks);
  mStates := nil;
  mRan := nil;
  if Length(mNames) > 0 then
  begin
    mStates := ACatalog.StatesOf(mNames);
    // Nur Abhaken ohne Rückfrage fragt, was gerade lief.
    if AAutoCheck then
    begin
      mRan := ACatalog.RanLast(mNames);
    end;
  end;
  mLinked := nil;
  SetLength(mLinked, Min(Length(mNames), Length(mStates)));
  for mIndex := 0 to High(mLinked) do
  begin
    mLinked[mIndex].Name := mNames[mIndex];
    mLinked[mIndex].State := cLinkedState[mStates[mIndex]];
    mLinked[mIndex].Ran := (mIndex < Length(mRan)) and mRan[mIndex];
  end;
  Result := TAtlasChecklistTestLinks.Evaluate(mItems, mLinks, mLinked, AAutoCheck);
end;

procedure TAtlasChecklistTestFlow.Update(AFinished: Boolean; const AOnly: TArray<TAtlasChecklistItem>);
var
  mItems: TArray<TAtlasChecklistItem>;
  mIssue: TAtlasChecklistTestIssue;
  mCatalog: IAtlasTestCatalog;
  mShown: TAtlasChecklistTestsShown;
  mAuto: Boolean;
begin
  if not Assigned(FHooks.Issue) or not FHooks.Issue(mIssue) then
  begin
    Exit;
  end;
  mShown := Default(TAtlasChecklistTestsShown);
  mCatalog := Catalog;
  mShown.Available := mCatalog <> nil;
  mAuto := mShown.Available and AFinished and FHooks.Options().AutoCheck;
  if mShown.Available then
  begin
    mShown.Report := ReportOf(mIssue, mCatalog, mAuto);
  end;
  FHooks.Show(mShown);
  if mAuto then
  begin
    mItems := Restricted(TAtlasChecklistTestLinks.ToCheck(mShown.Report), AOnly);
    FRefused := nil;
    if not CheckItems(mItems) then
    begin
      FRefused := mItems;
    end;
  end;
end;

function TAtlasChecklistTestFlow.CheckItems(const AItems: TArray<TAtlasChecklistItem>): Boolean;
begin
  Result := (Length(AItems) = 0) or FHooks.Check(AItems);
end;

function TAtlasChecklistTestFlow.Changed(const ACatalog: IAtlasTestCatalog;
  const ARequest: TAtlasChecklistTestRequest; var ALinks: TArray<TAtlasChecklistTestLink>): Boolean;
var
  mNames: TArray<string>;
  mName: string;
begin
  Result := False;
  case ARequest.Wish of
    TAtlasChecklistTestWish.Pick:
      begin
        mNames := TAtlasChecklistTestLinks.TestsOf(ALinks, ARequest.Item);
        Result := ACatalog.Pick(ARequest.Item.Text, mNames);
        if Result then
        begin
          ALinks := TAtlasChecklistTestLinks.Assign(ALinks, ARequest.Item, mNames);
        end;
      end;
    TAtlasChecklistTestWish.AtCursor:
      begin
        Result := ACatalog.AtCursor(mName);
        if Result then
        begin
          ALinks := TAtlasChecklistTestLinks.Link(ALinks, ARequest.Item, mName);
        end
        else
        begin
          FHooks.Notice(TAtlasIssueMessages.Text(TAtlasIssueMessageId.ChecklistTestNoneAtCursor));
        end;
      end;
    TAtlasChecklistTestWish.Unlink:
      begin
        Result := True;
        ALinks := TAtlasChecklistTestLinks.Unlink(ALinks, ARequest.Item, ARequest.Test);
      end;
  else
    // Die übrigen Wünsche ändern keine Verknüpfung.
  end;
end;

procedure TAtlasChecklistTestFlow.ChangeLinks(const AIssue: TAtlasChecklistTestIssue;
  const ACatalog: IAtlasTestCatalog; const ARequest: TAtlasChecklistTestRequest);
var
  mLinks: TArray<TAtlasChecklistTestLink>;
begin
  mLinks := FHooks.Links(AIssue.Target, AIssue.Key);
  // Während des Fensters „Tests wählen“ kann die IDE das Modul stoppen.
  if Changed(ACatalog, ARequest, mLinks) and Assigned(FHooks.Save) then
  begin
    FHooks.Save(AIssue.Target, AIssue.Key, mLinks);
    Refresh;
  end;
end;

procedure TAtlasChecklistTestFlow.RunTest(const ACatalog: IAtlasTestCatalog; const ATest: string);
var
  mReason: string;
begin
  if ACatalog.RunTest(ATest, mReason) then
  begin
    Exit;
  end;
  if mReason = '' then
  begin
    mReason := TAtlasIssueMessages.Text(TAtlasIssueMessageId.ChecklistTestNotStarted);
  end;
  FHooks.Notice(mReason);
end;

procedure TAtlasChecklistTestFlow.Shown;
begin
  FRefused := nil;
  Refresh;
end;

procedure TAtlasChecklistTestFlow.WriteEnded(ARetry: Boolean);
var
  mRefused: TArray<TAtlasChecklistItem>;
begin
  mRefused := FRefused;
  FRefused := nil;
  if ARetry then
  begin
    Update(Length(mRefused) > 0, mRefused);
  end;
end;

procedure TAtlasChecklistTestFlow.Refresh;
begin
  Update(False, nil);
end;

procedure TAtlasChecklistTestFlow.TestsFinished;
begin
  Update(True, nil);
end;

procedure TAtlasChecklistTestFlow.Handle(const ARequest: TAtlasChecklistTestRequest);
var
  mIssue: TAtlasChecklistTestIssue;
  mCatalog: IAtlasTestCatalog;
begin
  mCatalog := Catalog;
  if (mCatalog = nil) or not Assigned(FHooks.Issue) or not FHooks.Issue(mIssue) then
  begin
    Exit;
  end;
  case ARequest.Wish of
    TAtlasChecklistTestWish.Pick, TAtlasChecklistTestWish.AtCursor, TAtlasChecklistTestWish.Unlink:
      ChangeLinks(mIssue, mCatalog, ARequest);
    TAtlasChecklistTestWish.GoToTest:
      if not mCatalog.GoToTest(ARequest.Test) then
      begin
        FHooks.Notice(TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.ChecklistTestGone, [ARequest.Test]));
      end;
    TAtlasChecklistTestWish.RunTest:
      RunTest(mCatalog, ARequest.Test);
    TAtlasChecklistTestWish.CheckCovered:
      CheckItems(TAtlasChecklistTestLinks.Covered(ReportOf(mIssue, mCatalog, False)));
  end;
end;

function TAtlasChecklistTestFlow.EndNotes(const AIssue: TAtlasChecklistTestIssue): TArray<string>;
var
  mCatalog: IAtlasTestCatalog;
  mReport: TAtlasChecklistTestsReport;
  mNotice: TAtlasChecklistEndNotice;
begin
  Result := nil;
  mCatalog := Catalog;
  if (mCatalog = nil) or (Length(FHooks.Links(AIssue.Target, AIssue.Key)) = 0) then
  begin
    Exit;
  end;
  mReport := ReportOf(AIssue, mCatalog, False);
  // Gespeichert sein können auch nur verwaiste Verknüpfungen; dann zeigt das Fenster keine Marken.
  if not mReport.AnyTest then
  begin
    Exit;
  end;
  mNotice := TAtlasChecklistTestLinks.EndNotice(mReport);
  if Length(mNotice.WithFailedTest) > 0 then
  begin
    Result := TArray<string>.Create(TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.ChecklistTestEndFailed,
      [NamesText(mNotice.WithFailedTest)]));
  end;
  if Length(mNotice.WithoutTest) > 0 then
  begin
    Result := Result + TArray<string>.Create(TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.ChecklistTestEndWithout,
      [NamesText(mNotice.WithoutTest)]));
  end;
end;

procedure TAtlasChecklistTestFlow.Stop;
begin
  FHooks := Default(TAtlasChecklistTestHooks);
  FRefused := nil;
end;

end.
