/// <summary>Tests des Klicks auf „N offene Issues erwähnen diese Unit“ (#2440) mit festen Antworten statt IDE und
/// Netz.</summary>
unit Atlas.IDE.Tracker.Issues.IdeUnitIssues.Tests;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Tests.TrackerPages,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.IdeUnitIssues;

type
  /// <summary>„Meine Issues“ oder Ergebnisfenster, Titel, Klicks der Liste und laufende Suchen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeUnitIssuesTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Antworten des Trackers.</summary>
    FPages: TTrackerPages;
    /// <summary>Hält FPages.</summary>
    FTransport: IAtlasCiTransport;
    /// <summary>Geprüfter Klick.</summary>
    FIssues: TAtlasIdeUnitIssues;
    /// <summary>Zustand von „Meine Issues“.</summary>
    FPlace: TAtlasUnitIssuesPlace;
    /// <summary>Ergebnisse sammeln statt sofort zustellen.</summary>
    FDelayed: Boolean;
    /// <summary>Wartende Ergebnisse; nur mit FDelayed.</summary>
    FWaiting: TList<TProc>;
    /// <summary>Was zu sehen war: „Filter|Liste Titel: Zeilen;“.</summary>
    FShown: string;
    /// <summary>Nummer der letzten Liste.</summary>
    FList: Integer;
    /// <summary>Uhr der Tests in Millisekunden.</summary>
    FNow: UInt64;
    /// <summary>In der Vorschau gezeigte Issues.</summary>
    FOpened: string;
    /// <summary>Hooks mit festen Antworten.</summary>
    function Hooks: TAtlasUnitIssuesHooks;
    /// <summary>Hintergrundarbeit sofort, das Ergebnis sofort oder auf Abruf.</summary>
    function Run(const AWork, ADone: TProc): Boolean;
    /// <summary>Tracker beispiel/AName; „Meine Issues“ fragt mit AQuery.</summary>
    class function TargetOf(const AName, AQuery: string): TAtlasTrackerTarget; static;
    /// <summary>Adresse der Suche nach AUnit in beispiel/Shop.</summary>
    class function PageOf(const AUnit: string): string; static;
  public
    /// <summary>Zwei Issues zu Shop.Kasse, keins zu Shop.Lager; „Meine Issues“ zeigt beispiel/Shop.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt alles frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Gleicher Tracker, egal mit welcher Abfrage: Filter in „Meine Issues“.</summary>
    [Test]
    procedure FiltersMyIssues;
    /// <summary>„Meine Issues“ zeigt ein anderes Projekt: Ergebnisfenster.</summary>
    [Test]
    procedure OtherProjectShowsList;
    /// <summary>„Alle“ kennt keinen Filter: Ergebnisfenster.</summary>
    [Test]
    procedure CombinedViewShowsList;
    /// <summary>Startseite ohne „Meine Issues“: Ergebnisfenster.</summary>
    [Test]
    procedure MissingTileShowsList;
    /// <summary>Klick in der Liste zeigt das Issue; alte Listen und fremde Nummern bewirken nichts.</summary>
    [Test]
    procedure ListOpensIssues;
    /// <summary>Kein Treffer mehr: Das sagt der Titel, auch wenn „Meine Issues“ passt.</summary>
    [Test]
    procedure NoIssuesAreNamed;
    /// <summary>Gescheiterte Suche: Der Titel nennt den Grund.</summary>
    [Test]
    procedure FailureIsNamed;
    /// <summary>Mehr Issues als geholt: Filter und Titel sagen es.</summary>
    [Test]
    procedure FullPageIsNamed;
    /// <summary>Doppelt geklickt: eine Suche. Andere Unit: Nur die letzte zählt.</summary>
    [Test]
    procedure LastClickWins;
    /// <summary>Bleibt eine Antwort aus, sucht ein Klick nach der Zeitgrenze neu; die alte zählt dann nicht mehr.
    /// </summary>
    [Test]
    procedure LostAnswerDoesNotBlock;
    /// <summary>Nach dem Anhalten startet nichts, und der nächste Klick wartet nicht darauf.</summary>
    [Test]
    procedure RejectedSearchIsForgotten;
    /// <summary>Texte in beiden Sprachen.</summary>
    [Test]
    procedure TextsFollowTheLanguage;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.Plugin.Results.Model,
  Atlas.IDE.Tracker.Issues.Internals.GitHubApi,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.UnitIssueTexts;

const
  /// <summary>Zwei offene Issues.</summary>
  cTwo = '{"total_count":2,"items":[{"number":7,"title":"Buchen"},{"number":9,"title":"Storno"}]}';
  /// <summary>Kein Issue.</summary>
  cNone = '{"total_count":0,"items":[]}';
  /// <summary>Erste Nummer der Listen.</summary>
  cFirstList = -1000;

{ TAtlasIdeUnitIssuesTests }

procedure TAtlasIdeUnitIssuesTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FNow := 1000000;
  TAtlasTicks.SetClock(
    function: UInt64
    begin
      Result := FNow;
    end);
  FPages := TTrackerPages.Create;
  FTransport := FPages;
  FPages.Answer(PageOf('Shop.Kasse'), cTwo);
  FPages.Answer(PageOf('Shop.Lager'), cNone);
  FWaiting := TList<TProc>.Create;
  FPlace.Shown := True;
  FPlace.Combined := False;
  FPlace.Target := TargetOf('Shop', 'is:open assignee:@me');
  FDelayed := False;
  FShown := '';
  FOpened := '';
  FList := 0;
  FIssues := TAtlasIdeUnitIssues.Create(Hooks, cFirstList);
end;

procedure TAtlasIdeUnitIssuesTests.TearDown;
begin
  FreeAndNil(FIssues);
  FreeAndNil(FWaiting);
  FTransport := nil;
  FPages := nil;
  FPlace := Default(TAtlasUnitIssuesPlace);
  FShown := '';
  FOpened := '';
  TAtlasTicks.SetClock(nil);
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasIdeUnitIssuesTests.Hooks: TAtlasUnitIssuesHooks;
begin
  Result := Default(TAtlasUnitIssuesHooks);
  Result.Run := Run;
  Result.Provider :=
    function(AName: string): IAtlasTrackerProvider
    begin
      Result := TAtlasGitHubTracker.Create;
    end;
  Result.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := FTransport;
    end;
  Result.Place :=
    function: TAtlasUnitIssuesPlace
    begin
      Result := FPlace;
    end;
  Result.ShowFilter :=
    procedure(const ACaption: string; const AIssues: TArray<TAtlasTrackerIssue>)
    var
      mIssue: TAtlasTrackerIssue;
    begin
      FShown := FShown + 'Filter ' + ACaption + ':';
      for mIssue in AIssues do
      begin
        FShown := FShown + ' ' + mIssue.Key;
      end;
      FShown := FShown + ';';
    end;
  Result.ShowList :=
    procedure(const ATitle: string; AList: Integer; const AIssues: TArray<TAtlasResultIssue>)
    var
      mIssue: TAtlasResultIssue;
    begin
      FList := AList;
      FShown := FShown + 'Liste ' + ATitle + '|';
      for mIssue in AIssues do
      begin
        FShown := FShown + ' ' + IntToStr(mIssue.Id) + '=' + mIssue.Text;
      end;
      FShown := FShown + ';';
    end;
  Result.ShowIssue :=
    procedure(ATarget: TAtlasTrackerTarget; AKey: string)
    begin
      FOpened := FOpened + ATarget.Project + ' ' + AKey + ';';
    end;
end;

function TAtlasIdeUnitIssuesTests.Run(const AWork, ADone: TProc): Boolean;
begin
  AWork();
  if FDelayed then
  begin
    FWaiting.Add(ADone);
  end
  else
  begin
    ADone();
  end;
  Result := True;
end;

class function TAtlasIdeUnitIssuesTests.TargetOf(const AName, AQuery: string): TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, 'https://github.com', 'beispiel/' + AName, AQuery);
end;

class function TAtlasIdeUnitIssuesTests.PageOf(const AUnit: string): string;
begin
  Result := TAtlasGitHubApi.TextSearchUrl(TargetOf('Shop', ''), 'state:open "' + AUnit + '"',
    TAtlasIdeUnitIssues.cMaxIssues);
end;

procedure TAtlasIdeUnitIssuesTests.FiltersMyIssues;
begin
  FIssues.Show(TargetOf('Shop', ''), 'Shop.Kasse');
  Assert.AreEqual('Filter Issues zu Shop.Kasse: #7 #9;', FShown);
  Assert.AreEqual(PageOf('Shop.Kasse'), FPages.Calls, 'wörtlich und nur offene');
end;

procedure TAtlasIdeUnitIssuesTests.OtherProjectShowsList;
begin
  FPlace.Target := TargetOf('Anders', '');
  FIssues.Show(TargetOf('Shop', ''), 'Shop.Kasse');
  Assert.AreEqual('Liste Offene Issues, die Shop.Kasse erwähnen: 2| 0=#7 Buchen 1=#9 Storno;', FShown);
  Assert.AreEqual(cFirstList, FList);
end;

procedure TAtlasIdeUnitIssuesTests.CombinedViewShowsList;
begin
  FPlace.Combined := True;
  FIssues.Show(TargetOf('Shop', ''), 'Shop.Kasse');
  Assert.AreEqual('Liste Offene Issues, die Shop.Kasse erwähnen: 2| 0=#7 Buchen 1=#9 Storno;', FShown);
end;

procedure TAtlasIdeUnitIssuesTests.MissingTileShowsList;
begin
  FPlace.Shown := False;
  FIssues.Show(TargetOf('Shop', ''), 'Shop.Kasse');
  Assert.AreEqual('Liste Offene Issues, die Shop.Kasse erwähnen: 2| 0=#7 Buchen 1=#9 Storno;', FShown);
end;

procedure TAtlasIdeUnitIssuesTests.ListOpensIssues;
begin
  FPlace.Shown := False;
  FIssues.IssueOpen(cFirstList, 0);
  FIssues.Show(TargetOf('Shop', ''), 'Shop.Kasse');
  FIssues.IssueOpen(FList, 1);
  FIssues.IssueOpen(FList, 2);
  FIssues.IssueOpen(FList, -1);
  Assert.AreEqual('beispiel/Shop #9;', FOpened);
  FIssues.Show(TargetOf('Shop', ''), 'Shop.Kasse');
  Assert.AreEqual(cFirstList - 1, FList, 'jede Liste hat ihre Nummer');
  FIssues.IssueOpen(cFirstList, 0);
  Assert.AreEqual('beispiel/Shop #9;', FOpened, 'die alte Liste gilt nicht mehr');
end;

procedure TAtlasIdeUnitIssuesTests.NoIssuesAreNamed;
begin
  FIssues.Show(TargetOf('Shop', ''), 'Shop.Lager');
  Assert.AreEqual('Liste Kein offenes Issue erwähnt Shop.Lager|;', FShown);
end;

procedure TAtlasIdeUnitIssuesTests.FailureIsNamed;
begin
  FPages.Reject(PageOf('Shop.Kasse'), 401);
  FIssues.Show(TargetOf('Shop', ''), 'Shop.Kasse');
  Assert.IsTrue(FShown.StartsWith('Liste Issues zu Shop.Kasse nicht abrufbar: '), FShown);
  Assert.IsTrue(FShown.Contains('Token'), FShown);
end;

procedure TAtlasIdeUnitIssuesTests.FullPageIsNamed;
begin
  FPages.Answer(PageOf('Shop.Kasse'), '{"total_count":80,"items":' +
    TTrackerPages.Items('{"number":%d,"title":"T"}', 1, TAtlasIdeUnitIssues.cMaxIssues) + '}');
  FIssues.Show(TargetOf('Shop', ''), 'Shop.Kasse');
  Assert.IsTrue(FShown.StartsWith('Filter Issues zu Shop.Kasse (die ersten 50): #1 #2 '), FShown);
  FShown := '';
  FPlace.Shown := False;
  FIssues.Show(TargetOf('Shop', ''), 'Shop.Kasse');
  Assert.IsTrue(FShown.StartsWith('Liste Offene Issues, die Shop.Kasse erwähnen: die ersten 50|'), FShown);
end;

procedure TAtlasIdeUnitIssuesTests.LastClickWins;
begin
  FDelayed := True;
  FIssues.Show(TargetOf('Shop', ''), 'Shop.Lager');
  FIssues.Show(TargetOf('Shop', ''), 'shop.lager');
  Assert.AreEqual(1, Integer(FWaiting.Count), 'dieselbe Suche läuft schon');
  FIssues.Show(TargetOf('Shop', ''), 'Shop.Kasse');
  Assert.AreEqual(2, Integer(FWaiting.Count));
  FWaiting[0]();
  Assert.AreEqual('', FShown);
  FWaiting[1]();
  Assert.AreEqual('Filter Issues zu Shop.Kasse: #7 #9;', FShown);
  FIssues.Show(TargetOf('Shop', ''), 'Shop.Kasse');
  Assert.AreEqual(3, Integer(FWaiting.Count), 'fertig: Der nächste Klick sucht neu');
end;

procedure TAtlasIdeUnitIssuesTests.LostAnswerDoesNotBlock;
begin
  FDelayed := True;
  FIssues.Show(TargetOf('Shop', ''), 'Shop.Kasse');
  FNow := FNow + TAtlasIdeUnitIssues.cTimeoutMs - 1;
  FIssues.Show(TargetOf('Shop', ''), 'Shop.Kasse');
  Assert.AreEqual(1, Integer(FWaiting.Count), 'läuft noch');
  FNow := FNow + 1;
  FIssues.Show(TargetOf('Shop', ''), 'Shop.Kasse');
  Assert.AreEqual(2, Integer(FWaiting.Count));
  FWaiting[0]();
  Assert.AreEqual('', FShown, 'die alte Antwort');
  FWaiting[1]();
  Assert.AreEqual('Filter Issues zu Shop.Kasse: #7 #9;', FShown);
end;

procedure TAtlasIdeUnitIssuesTests.RejectedSearchIsForgotten;
var
  mHooks: TAtlasUnitIssuesHooks;
  mRuns: Integer;
begin
  FreeAndNil(FIssues);
  mRuns := 0;
  mHooks := Hooks;
  mHooks.Run :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Inc(mRuns);
      Result := False;
    end;
  FIssues := TAtlasIdeUnitIssues.Create(mHooks, cFirstList);
  FIssues.Show(TargetOf('Shop', ''), 'Shop.Kasse');
  FIssues.Show(TargetOf('Shop', ''), 'Shop.Kasse');
  Assert.AreEqual(2, mRuns);
  Assert.AreEqual('', FShown);
end;

procedure TAtlasIdeUnitIssuesTests.TextsFollowTheLanguage;
var
  mId: TAtlasUnitIssueTextId;
  mGerman: string;
begin
  for mId := Low(TAtlasUnitIssueTextId) to High(TAtlasUnitIssueTextId) do
  begin
    TAtlasStrings.Language := TAtlasLanguage.German;
    mGerman := TAtlasUnitIssueTexts.Text(mId);
    TAtlasStrings.Language := TAtlasLanguage.English;
    AssertTextPair(mGerman, TAtlasUnitIssueTexts.Text(mId), Ord(mId));
    Assert.AreNotEqual(mGerman, TAtlasUnitIssueTexts.Text(mId));
  end;
  FIssues.Show(TargetOf('Shop', ''), 'Shop.Kasse');
  Assert.AreEqual('Filter Issues for Shop.Kasse: #7 #9;', FShown);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeUnitIssuesTests);

end.
