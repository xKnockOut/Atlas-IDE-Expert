unit Atlas.IDE.Rules.BaselineView.Runner.Tests;

// Tests zur Ansicht „Baseline“ (#2606) ohne VCL: nur mit eingeschalteter Funktion; der Server wird je Auswertung
// einmal gefragt; ohne Projekt, ohne Baseline und bei Fehlern zeigt das Fenster einen Hinweis; „Alle automatischen
// beheben“ gibt der Sammelkorrektur genau die behebbaren Regeln und Dateien, speichert danach, bereinigt die Baseline
// und wertet neu aus; „Einträge ohne Treffer entfernen“ und „Baseline anlegen“ lösen nur auf Klick etwas aus.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Rules.BaselineView.Contract,
  Atlas.IDE.Rules.BaselineView.Runner;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasBaselineRunnerTests = class
  private
    FLanguage: TAtlasLanguage;
    FEnabled: Boolean;
    FProject: string;
    FHasBaseline: Boolean;
    FAnswer: string;
    FAnswerAfter: string;
    FError: string;
    FFetched: string;
    FFetches: Integer;
    FPruned: Integer;
    FMade: Integer;
    FFixStarted: Boolean;
    FFixRules: string;
    FFixFiles: string;
    FFixApplied: TArray<string>;
    FSaved: string;
    FMessages: string;
    FOpened: string;
    FCopied: string;
    FShown: Integer;
    FSession: TAtlasBaselineSession;
    function Services: TAtlasBaselineViewServices;
    procedure UseProjects(var AServices: TAtlasBaselineViewServices);
    procedure UseServer(var AServices: TAtlasBaselineViewServices);
    procedure UseIde(var AServices: TAtlasBaselineViewServices);
    procedure DoFix(const ADone: TProc<TArray<string>>);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure CanRunNeedsSwitchFetchAndWindow;
    [Test]
    procedure DisabledDoesNothing;
    [Test]
    procedure ShowsTheEvaluationOfTheActiveProject;
    [Test]
    procedure WithoutProjectTheWindowSaysSo;
    [Test]
    procedure WithoutBaselineTheWindowOffersToCreateOne;
    [Test]
    procedure ServerErrorIsShownInTheWindow;
    [Test]
    procedure UnreadableAnswerIsShownInTheWindow;
    [Test]
    procedure ChoosingAProjectEvaluatesThatProject;
    [Test]
    procedure FixAllGivesTheSweepOnlyWhatIsFixable;
    [Test]
    procedure FixAllSavesPrunesAndEvaluatesAgain;
    [Test]
    procedure FixAllWithoutChangesLeavesTheBaselineAlone;
    [Test]
    procedure FixAllWithNothingFixableSaysSo;
    [Test]
    procedure FixAllWithoutAServiceSaysSo;
    [Test]
    procedure PruneRemovesOnlyEntriesWithoutFinding;
    [Test]
    procedure PruneWithoutAbsentEntriesChangesNothing;
    [Test]
    procedure CreateBaselineCreatesAndEvaluates;
    [Test]
    procedure OpenAndCopyUseTheFullPath;
    [Test]
    procedure WorksWithoutOptionalServices;
  end;

implementation

const
  cApp = 'C:/P/App.dproj';
  cOther = 'C:/P/Other.dproj';

  cAnswer =
    '{"entries":4,"fixable":2,"absent":1,"compiler":0,"files":2,"rules":[' +
    '{"rule":"unused-uses","entries":4,"fixable":2,"withFix":2,"absent":1,"files":2,"groups":[' +
    '{"path":"Source/A.pas","routine":"X","line":3,"count":2,"fixable":2,"withFix":2,"absent":false},' +
    '{"path":"Source/B.pas","routine":"Y","line":9,"count":1,"fixable":0,"withFix":0,"absent":false},' +
    '{"path":"Source/B.pas","routine":"Gone","line":0,"count":1,"fixable":0,"withFix":0,"absent":true}]}]}';

  cAfter =
    '{"entries":1,"fixable":0,"absent":0,"compiler":0,"files":1,"rules":[' +
    '{"rule":"unused-uses","entries":1,"fixable":0,"withFix":0,"absent":0,"files":1,"groups":[' +
    '{"path":"Source/B.pas","routine":"Y","line":9,"count":1,"fixable":0,"withFix":0,"absent":false}]}]}';

  cNothingFixable =
    '{"entries":2,"fixable":0,"absent":0,"compiler":0,"files":1,"rules":[' +
    '{"rule":"naming","entries":2,"fixable":0,"withFix":0,"absent":0,"files":1,"groups":[' +
    '{"path":"Source/A.pas","routine":"X","line":3,"count":2,"fixable":0,"withFix":0,"absent":false}]}]}';

  cNoAbsent =
    '{"entries":2,"fixable":2,"absent":0,"compiler":0,"files":1,"rules":[' +
    '{"rule":"unused-uses","entries":2,"fixable":2,"withFix":2,"absent":0,"files":1,"groups":[' +
    '{"path":"Source/A.pas","routine":"X","line":3,"count":2,"fixable":2,"withFix":2,"absent":false}]}]}';

{ TAtlasBaselineRunnerTests }

procedure TAtlasBaselineRunnerTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FEnabled := True;
  FProject := cApp;
  FHasBaseline := True;
  FAnswer := cAnswer;
  FAnswerAfter := cAfter;
  FError := '';
  FFetched := '';
  FFetches := 0;
  FPruned := 0;
  FMade := 0;
  FFixStarted := True;
  FFixRules := '';
  FFixFiles := '';
  FFixApplied := ['C:\P\Source\A.pas'];
  FSaved := '';
  FMessages := '';
  FOpened := '';
  FCopied := '';
  FShown := 0;
  FSession := Default(TAtlasBaselineSession);
end;

procedure TAtlasBaselineRunnerTests.TearDown;
begin
  FSession := Default(TAtlasBaselineSession);
  FFixApplied := nil;
  FProject := '';
  FAnswer := '';
  FAnswerAfter := '';
  FError := '';
  FFetched := '';
  FFixRules := '';
  FFixFiles := '';
  FSaved := '';
  FMessages := '';
  FOpened := '';
  FCopied := '';
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasBaselineRunnerTests.DoFix(const ADone: TProc<TArray<string>>);
begin
  ADone(FFixApplied);
end;

function TAtlasBaselineRunnerTests.Services: TAtlasBaselineViewServices;
begin
  Result := Default(TAtlasBaselineViewServices);
  UseProjects(Result);
  UseServer(Result);
  UseIde(Result);
end;

procedure TAtlasBaselineRunnerTests.UseProjects(var AServices: TAtlasBaselineViewServices);
begin
  AServices.Enabled :=
    function: Boolean
    begin
      Result := FEnabled;
    end;
  AServices.ActiveProject :=
    function: string
    begin
      Result := FProject;
    end;
  AServices.Projects :=
    function: TArray<string>
    begin
      Result := [cApp, cOther];
    end;
  AServices.HasBaseline :=
    function(AProject: string): Boolean
    begin
      Result := FHasBaseline;
    end;
end;

procedure TAtlasBaselineRunnerTests.UseServer(var AServices: TAtlasBaselineViewServices);
begin
  AServices.Fetch :=
    function(const AProject: string; out AAnswer: string): string
    begin
      Inc(FFetches);
      FFetched := FFetched + AProject + ';';
      AAnswer := FAnswer;
      // Nach dem Bereinigen liefert der Server den kleineren Stand.
      if FPruned > 0 then
      begin
        AAnswer := FAnswerAfter;
      end;
      Result := FError;
    end;
  AServices.Prune :=
    function(const AProject: string): string
    begin
      Inc(FPruned);
      Result := '';
    end;
  AServices.Make :=
    function(const AProject: string): string
    begin
      Inc(FMade);
      Result := '';
    end;
  AServices.Fix :=
    function(const ARules, AFiles: TArray<string>; const ADone: TProc<TArray<string>>): Boolean
    begin
      Result := FFixStarted;
      FFixRules := string.Join(',', ARules);
      FFixFiles := string.Join(',', AFiles);
      if Result then
      begin
        DoFix(ADone);
      end;
    end;
  AServices.Save :=
    procedure(AFiles: TArray<string>)
    begin
      FSaved := string.Join(',', AFiles);
    end;
end;

procedure TAtlasBaselineRunnerTests.UseIde(var AServices: TAtlasBaselineViewServices);
begin
  AServices.History :=
    function(AProject: string): TArray<TAtlasBaselineHistoryPoint>
    begin
      Result := nil;
    end;
  AServices.Resolve :=
    function(AProject, APath: string): string
    begin
      Result := 'C:\P\' + APath.Replace('/', '\');
    end;
  AServices.Open :=
    procedure(AFile: string; ALine: Integer)
    begin
      FOpened := AFile + ':' + IntToStr(ALine);
    end;
  AServices.CopyText :=
    procedure(AText: string)
    begin
      FCopied := AText;
    end;
  AServices.Message :=
    procedure(AText: string)
    begin
      FMessages := FMessages + AText + #10;
    end;
  AServices.Show :=
    procedure(const ASession: TAtlasBaselineSession)
    begin
      Inc(FShown);
      FSession := ASession;
    end;
end;

procedure TAtlasBaselineRunnerTests.CanRunNeedsSwitchFetchAndWindow;
var
  mServices: TAtlasBaselineViewServices;
begin
  Assert.IsTrue(TAtlasIdeBaselineView.CanRun(Services));
  FEnabled := False;
  Assert.IsFalse(TAtlasIdeBaselineView.CanRun(Services));
  FEnabled := True;
  mServices := Services;
  mServices.Fetch := nil;
  Assert.IsFalse(TAtlasIdeBaselineView.CanRun(mServices));
  mServices := Services;
  mServices.Show := nil;
  Assert.IsFalse(TAtlasIdeBaselineView.CanRun(mServices));
  mServices := Services;
  mServices.Enabled := nil;
  Assert.IsFalse(TAtlasIdeBaselineView.CanRun(mServices));
end;

procedure TAtlasBaselineRunnerTests.DisabledDoesNothing;
begin
  FEnabled := False;
  TAtlasIdeBaselineView.Open(Services);
  Assert.AreEqual(0, FFetches);
  Assert.AreEqual(0, FShown);
end;

procedure TAtlasBaselineRunnerTests.ShowsTheEvaluationOfTheActiveProject;
begin
  TAtlasIdeBaselineView.Open(Services);
  Assert.AreEqual(1, FFetches);
  Assert.AreEqual(cApp + ';', FFetched);
  Assert.AreEqual(1, FShown);
  Assert.IsTrue(FSession.View <> nil, 'die Auswertung steht im Fenster');
  Assert.AreEqual(4, FSession.View.Totals.Entries);
  Assert.AreEqual(cApp, FSession.Project);
  Assert.AreEqual(2, Integer(Length(FSession.Projects)));
  Assert.IsTrue(FMessages.Contains('Baseline wird ausgewertet'), FMessages);
end;

procedure TAtlasBaselineRunnerTests.WithoutProjectTheWindowSaysSo;
begin
  FProject := '';
  TAtlasIdeBaselineView.Open(Services);
  Assert.AreEqual(0, FFetches);
  Assert.AreEqual(1, FShown);
  Assert.IsTrue(FSession.View = nil);
  Assert.IsFalse(FSession.CanCreate);
  Assert.IsTrue(FSession.Message.Contains('Kein Projekt geöffnet'), FSession.Message);
end;

procedure TAtlasBaselineRunnerTests.WithoutBaselineTheWindowOffersToCreateOne;
begin
  FHasBaseline := False;
  TAtlasIdeBaselineView.Open(Services);
  Assert.AreEqual(0, FFetches, 'ohne Baseline wird der Server nicht gefragt');
  Assert.IsTrue(FSession.View = nil);
  Assert.IsTrue(FSession.CanCreate);
  Assert.IsTrue(FSession.Message.Contains('keine Baseline'), FSession.Message);
end;

procedure TAtlasBaselineRunnerTests.ServerErrorIsShownInTheWindow;
begin
  FError := 'Server nicht gefunden';
  TAtlasIdeBaselineView.Open(Services);
  Assert.AreEqual(1, FShown);
  Assert.IsTrue(FSession.View = nil);
  Assert.IsTrue(FSession.Message.Contains('Baseline: Server nicht gefunden'), FSession.Message);
end;

procedure TAtlasBaselineRunnerTests.UnreadableAnswerIsShownInTheWindow;
begin
  FAnswer := 'kein JSON';
  TAtlasIdeBaselineView.Open(Services);
  Assert.IsTrue(FSession.View = nil);
  Assert.IsTrue(FSession.Message.Contains('der Server hat keine Auswertung geliefert'), FSession.Message);
end;

procedure TAtlasBaselineRunnerTests.ChoosingAProjectEvaluatesThatProject;
begin
  TAtlasIdeBaselineView.Open(Services);
  FSession.Actions.SelectProject(cOther);
  Assert.AreEqual(cApp + ';' + cOther + ';', FFetched);
  Assert.AreEqual(cOther, FSession.Project);
  FSession.Actions.SelectProject('C:\fremd\Fremd.dproj');
  Assert.AreEqual(cApp, FSession.Project, 'ein Projekt außerhalb der Gruppe fällt auf das aktive zurück');
end;

procedure TAtlasBaselineRunnerTests.FixAllGivesTheSweepOnlyWhatIsFixable;
begin
  TAtlasIdeBaselineView.Open(Services);
  FSession.Actions.FixAll(nil);
  Assert.AreEqual('unused-uses', FFixRules);
  Assert.AreEqual('C:\P\Source\A.pas', FFixFiles, 'B.pas hat nichts Behebbares');
end;

procedure TAtlasBaselineRunnerTests.FixAllSavesPrunesAndEvaluatesAgain;
begin
  TAtlasIdeBaselineView.Open(Services);
  FSession.Actions.FixAll(nil);
  Assert.AreEqual('C:\P\Source\A.pas', FSaved, 'die geänderten Dateien werden gespeichert');
  Assert.AreEqual(1, FPruned);
  // Auswerten, nach dem Bereinigen zählen, wieder auswerten.
  Assert.AreEqual(3, FFetches);
  Assert.AreEqual(2, FShown);
  Assert.AreEqual(1, FSession.View.Totals.Entries, 'die Baseline ist um die behobenen Einträge kleiner');
  Assert.IsTrue(FMessages.Contains('Baseline: behoben und entfernt: 3 (vorher 4, jetzt 1).'), FMessages);
end;

procedure TAtlasBaselineRunnerTests.FixAllWithoutChangesLeavesTheBaselineAlone;
begin
  FFixApplied := nil;
  TAtlasIdeBaselineView.Open(Services);
  FSession.Actions.FixAll(nil);
  Assert.AreEqual('', FSaved);
  Assert.AreEqual(0, FPruned, 'ohne geänderte Dateien bleibt die Baseline, wie sie ist');
  Assert.AreEqual(1, FFetches);
end;

procedure TAtlasBaselineRunnerTests.FixAllWithNothingFixableSaysSo;
begin
  FAnswer := cNothingFixable;
  TAtlasIdeBaselineView.Open(Services);
  FSession.Actions.FixAll(nil);
  Assert.AreEqual('', FFixRules);
  Assert.IsTrue(FMessages.Contains('Nichts automatisch Behebbares in der Auswahl.'), FMessages);
  FAnswer := cAnswer;
  TAtlasIdeBaselineView.Open(Services);
  FSession.Actions.FixAll(['naming']);
  Assert.AreEqual('', FFixRules, 'eine Regel ohne Behebbares startet keine Korrektur');
end;

procedure TAtlasBaselineRunnerTests.FixAllWithoutAServiceSaysSo;
var
  mServices: TAtlasBaselineViewServices;
begin
  FFixStarted := False;
  TAtlasIdeBaselineView.Open(Services);
  FSession.Actions.FixAll(nil);
  Assert.IsTrue(FMessages.Contains('Die Korrektur steht nicht zur Verfügung'), FMessages);
  Assert.AreEqual(0, FPruned);
  mServices := Services;
  mServices.Fix := nil;
  TAtlasIdeBaselineView.Open(mServices);
  FSession.Actions.FixAll(nil);
  Assert.AreEqual(0, FPruned);
end;

procedure TAtlasBaselineRunnerTests.PruneRemovesOnlyEntriesWithoutFinding;
begin
  TAtlasIdeBaselineView.Open(Services);
  FSession.Actions.Prune();
  Assert.AreEqual(1, FPruned);
  Assert.IsTrue(FMessages.Contains('Baseline: Einträge ohne Treffer entfernt: 1.'), FMessages);
  Assert.AreEqual(2, FFetches, 'danach wird neu ausgewertet');
  Assert.AreEqual(1, FSession.View.Totals.Entries);
end;

procedure TAtlasBaselineRunnerTests.PruneWithoutAbsentEntriesChangesNothing;
begin
  FAnswer := cNoAbsent;
  TAtlasIdeBaselineView.Open(Services);
  FSession.Actions.Prune();
  Assert.AreEqual(0, FPruned);
  Assert.IsTrue(FMessages.Contains('Keine Einträge ohne Treffer.'), FMessages);
  Assert.AreEqual(1, FFetches);
end;

procedure TAtlasBaselineRunnerTests.CreateBaselineCreatesAndEvaluates;
begin
  FHasBaseline := False;
  TAtlasIdeBaselineView.Open(Services);
  FHasBaseline := True;
  FSession.Actions.CreateBaseline();
  Assert.AreEqual(1, FMade);
  Assert.IsTrue(FMessages.Contains('Baseline angelegt: ' + ExtractFileName(cApp)), FMessages);
  Assert.IsTrue(FSession.View <> nil, 'danach zeigt das Fenster die Auswertung');
end;

procedure TAtlasBaselineRunnerTests.OpenAndCopyUseTheFullPath;
begin
  TAtlasIdeBaselineView.Open(Services);
  FSession.Actions.Open('Source/A.pas', 3);
  Assert.AreEqual('C:\P\Source\A.pas:3', FOpened);
  FSession.Actions.CopyText('Aufgaben');
  Assert.AreEqual('Aufgaben', FCopied);
end;

procedure TAtlasBaselineRunnerTests.WorksWithoutOptionalServices;
var
  mServices: TAtlasBaselineViewServices;
begin
  mServices := Services;
  mServices.Message := nil;
  mServices.History := nil;
  mServices.HasBaseline := nil;
  mServices.Projects := nil;
  mServices.Resolve := nil;
  mServices.Open := nil;
  mServices.CopyText := nil;
  mServices.Save := nil;
  mServices.Prune := nil;
  mServices.Make := nil;
  TAtlasIdeBaselineView.Open(mServices);
  Assert.AreEqual(1, FShown);
  Assert.IsTrue(FSession.View <> nil);
  Assert.AreEqual(0, Integer(Length(FSession.Projects)));
  FSession.Actions.Open('Source/A.pas', 3);
  FSession.Actions.CopyText('x');
  FSession.Actions.Prune();
  FSession.Actions.CreateBaseline();
  FSession.Actions.FixAll(nil);
  Assert.AreEqual('Source/A.pas', FFixFiles, 'ohne Dienst gilt der Pfad der Baseline');
  Assert.AreEqual(0, FPruned);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBaselineRunnerTests);

end.
