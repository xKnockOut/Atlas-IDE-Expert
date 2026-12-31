/// <summary>Tests zum Sammeln der Prüfung beim Beenden (#2053): Quellen, Reihenfolge, Zeitlimit, Fehler und
/// Anhalten.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.FinishRun.Tests;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Tests.AiTextFake,
  Atlas.Tests.TestCatalogFake,
  Atlas.IDE.Base.Foundation.AiText,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Tracker.Issues.Internals.FinishCheck,
  Atlas.IDE.Tracker.Issues.Internals.FinishGuessRun,
  Atlas.IDE.Tracker.Issues.Internals.FinishRun,
  Atlas.IDE.Tracker.Issues.Internals.FinishTests,
  Atlas.IDE.Tracker.Issues.Contract.FinishCheck,
  Atlas.Plugin.Localization.Language;

type
  /// <summary>Eine gestellte Anfrage mit ihrem Rückruf.</summary>
  TFinishAsked = record
    /// <summary>Methode der Anfrage.</summary>
    Method: string;
    /// <summary>Parameter als JSON.</summary>
    Params: string;
    /// <summary>Ist die Anfrage abgebrochen?</summary>
    Cancelled: TFunc<Boolean>;
    /// <summary>Antwort geben.</summary>
    Done: TProc<string>;
  end;

  /// <summary>Sammeln mit gestellten Quellen: Der Test antwortet selbst und dreht die Uhr.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasFinishRunTests = class
  private
    FLanguage: TAtlasLanguage;
    FAsked: TList<TFinishAsked>;
    /// <summary>Takt des Zeitlimits mit seinem Abstand, Takt zum Wiederholen und Takt zum Zählen der Tests.</summary>
    FTick: TProc;
    FInterval: Integer;
    FRetry: TProc;
    FCount: TProc;
    FDescribe: TProc<Boolean, string>;
    /// <summary>Testliste und die Referenz, die sie hält.</summary>
    FCatalog: TTestCatalogFake;
    FKeep: IAtlasTestCatalog;
    /// <summary>Letzte Änderung aller Quellen (UTC).</summary>
    FSavedUtc: TDateTime;
    FWithCatalog: Boolean;
    FServer: Boolean;
    /// <summary>Was geprüft wird und welche Dateien ungespeichert sind.</summary>
    FSubject: TAtlasFinishSubject;
    FUnsaved: TArray<string>;
    FChanges: Integer;
    /// <summary>KI-Anbieter und die Referenz, die ihn in die Quellen reicht; ohne sie keine Einschätzung.</summary>
    FAi: TAtlasFakeAiText;
    FKeepAi: IAtlasAiText;
    /// <summary>Zeitlimits in der Reihenfolge, in der sie begannen.</summary>
    FLimits: TArray<TProc>;
    FRun: IAtlasFinishRun;
    /// <summary>Statt eines Zeitgebers: merkt sich ATick je Abstand, der Test löst ihn aus.</summary>
    function KeepTick(AIntervalMs: Integer; ATick: TProc): IInterface;
    /// <summary>Quellen, die in FAsked, FTick und FDescribe landen.</summary>
    function Hooks: TAtlasFinishRunHooks;
    /// <summary>KI-Anbieter und Dateien; der Hintergrund arbeitet sofort.</summary>
    function GuessSources: TAtlasFinishGuessSources;
    /// <summary>Ab jetzt gibt es einen bereiten KI-Anbieter.</summary>
    procedure ProvideAi;
    /// <summary>Prüfung mit AOptions beginnen.</summary>
    procedure Start(const AOptions: TAtlasFinishOptions);
    /// <summary>Die AIndex-te Anfrage mit AJson beantworten.</summary>
    procedure Answer(AIndex: Integer; const AJson: string);
    /// <summary>Mit den Vorgaben beginnen und die geänderten Zeilen mit ALines beantworten.</summary>
    procedure StartWith(const ALines: string);
    /// <summary>Geänderte Dateien A1.pas bis A[ACount].pas, je ganz neu, gegen den Abzweig von main.</summary>
    class function ChangedJson(ACount: Integer): string; static;
    /// <summary>Antwort mit einem Befund ACode in Zeile 3.</summary>
    class function FindingJson(const ACode: string): string; static;
  public
    /// <summary>Deutsch, Server und Modul Tests vorhanden, nichts gefragt.</summary>
    [Setup]
    procedure SetUp;
    /// <summary>Prüfung anhalten, Rückrufe lösen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Zu Beginn fragt die Prüfung Beschreibung und geänderte Zeilen, danach Tests und Befunde zugleich.
    /// </summary>
    [Test]
    procedure AsksLinesBeforeTestsAndFindings;
    /// <summary>issues.branchBase geht vor dem Hauptzweig des Projekts, der vor main und master; je Zweig zuerst der
    /// Stand auf dem Server, wenn Branches von dort abzweigen.</summary>
    [Test]
    procedure BasesFollowTheSettings;
    /// <summary>issues.branchBase gilt für Tests und Befunde.</summary>
    [Test]
    procedure BranchBaseCountsForTestsAndFindings;
    /// <summary>Weitere Arbeitskopien des Issues nennt das Ergebnis als nicht geprüft.</summary>
    [Test]
    procedure OtherCopiesReachTheResult;
    /// <summary>Ohne main gilt master; gibt es auch den nicht, sind Tests und Befunde nicht geprüft.</summary>
    [Test]
    procedure TriesMasterWithoutMain;
    /// <summary>SVN kennt keinen Abzweig: Der Vergleich gilt nur nicht Übertragenem, die Tests fragen ohne Zweig.
    /// </summary>
    [Test]
    procedure SvnComparesUncommittedOnly;
    /// <summary>Ohne eigene Commits (Hauptzweig ausgecheckt, Zweig gemergt) ist nur nicht Übertragenes verglichen; ist
    /// alles übertragen, ist nichts geprüft.</summary>
    [Test]
    procedure BranchWithoutOwnCommits;
    /// <summary>Wurde nach dem letzten Lauf gespeichert, ist das Ergebnis nicht grün, bis die Tests wieder liefen.
    /// </summary>
    [Test]
    procedure ResultsOlderThanTheCode;
    /// <summary>Geänderte Quellen außerhalb der Projekte: Ohne betroffene Tests ist nicht alles gut.</summary>
    [Test]
    procedure SourcesOutsideTheProjects;
    /// <summary>„Jetzt laufen lassen“ führt die gezählten Tests aus; vor dem Vergleich und nach Stop nichts.</summary>
    [Test]
    procedure RunsTheAffectedTests;
    /// <summary>Alle Antworten da und grün: Das Urteil ist „alles grün“.</summary>
    [Test]
    procedure AllAnswersGreenPass;
    /// <summary>Rote und nicht gelaufene Tests zählen, die Units stehen dabei.</summary>
    [Test]
    procedure CountsAffectedTests;
    /// <summary>Nennt der Server nur die Fixture, zählt jede ihrer Methoden.</summary>
    [Test]
    procedure FixtureCountsItsMethods;
    /// <summary>Sind alle Tests nötig, zählen alle Tests der Testprojekte; kennt die Testliste keine, ist nichts
    /// geprüft.</summary>
    [Test]
    procedure AllTestsUseWholeCatalog;
    /// <summary>Alle Tests nötig und die Testliste liest ihre Units noch: Der Abschnitt läuft, bis sie gelesen sind;
    /// der Hauptthread wartet nie darauf.</summary>
    [Test]
    procedure AllTestsAreReadInTheBackground;
    /// <summary>Dauert das Lesen über das Zeitlimit, sind die Tests nicht geprüft, und später zählt nichts mehr nach;
    /// nach einem Testlauf gelten die neuen Ergebnisse trotzdem.</summary>
    [Test]
    procedure ReadingEndsWithTheTimeLimit;
    /// <summary>Angehalten: Der Takt fragt die Testliste nicht mehr, auch wenn sie noch liest.</summary>
    [Test]
    procedure StopEndsReading;
    /// <summary>Ohne Modul Tests sind betroffene Tests nicht geprüft; ohne betroffene Tests ist alles gut.</summary>
    [Test]
    procedure WithoutTestsModule;
    /// <summary>Ein Projekt außerhalb der Arbeitskopie gehört nicht zum Issue: Tests und Befunde bleiben ungeprüft.
    /// </summary>
    [Test]
    procedure ProjectOutsideTheWorkingCopyIsIgnored;
    /// <summary>Befunde aller geänderten Dateien, höchstens vier Anfragen gleichzeitig, in Reihenfolge der
    /// Dateien.</summary>
    [Test]
    procedure FindingsOfEveryChangedFile;
    /// <summary>Zeitlimit: Offenes ist „nicht geprüft“, Gefundenes bleibt, späte Antworten zählen nicht.</summary>
    [Test]
    procedure TimeLimitKeepsWhatIsKnown;
    /// <summary>Ein Zwischenstand des Servers und eine fehlende Antwort werden wiederholt, bis die ganze da ist.
    /// </summary>
    [Test]
    procedure IncompleteAnswerIsAskedAgain;
    /// <summary>Kommt die ganze Antwort bis zum Zeitlimit nicht, ist der Abschnitt nicht vollständig geprüft.</summary>
    [Test]
    procedure FailedFileMakesFindingsIncomplete;
    /// <summary>Ungespeicherte Quelltexte der Arbeitskopie, auch Include-Dateien und Formulare: Tests und Befunde
    /// gelten nicht als geprüft. Unit und Formular zählen zusammen.</summary>
    [Test]
    procedure UnsavedSourcesAreNamed;
    /// <summary>Ohne Server sind Tests und Befunde nicht geprüft.</summary>
    [Test]
    procedure WithoutServer;
    /// <summary>Abgeschaltete Abschnitte fragen nichts.</summary>
    [Test]
    procedure SwitchedOffSectionsAskNothing;
    /// <summary>Beschreibung und geänderte Zeilen gehen auch an die Einschätzung; ihr Ergebnis steht im Stand und
    /// lässt das Urteil, wie es ist.</summary>
    [Test]
    procedure GuessJoinsTheResult;
    /// <summary>Sind Tests und Befunde abgeschaltet, fragt die Prüfung die geänderten Zeilen für die Einschätzung.
    /// </summary>
    [Test]
    procedure GuessNeedsTheLinesAlone;
    /// <summary>Kommen die geänderten Zeilen nicht, entfällt die Einschätzung; ihr eigenes Zeitlimit überlebt das der
    /// Prüfung.</summary>
    [Test]
    procedure GuessHasItsOwnTimeLimit;
    /// <summary>Anhalten bricht auch die Anfrage beim Anbieter ab.</summary>
    [Test]
    procedure StopCancelsTheGuess;
    /// <summary>Nach einem Testlauf gelten die neuen Ergebnisse.</summary>
    [Test]
    procedure TestRunRefreshesCounts;
    /// <summary>Angehalten: Anfragen sind abgebrochen, Antworten melden nichts mehr.</summary>
    [Test]
    procedure StoppedRunStaysSilent;
  end;

implementation

uses
  Atlas.Plugin.Problems.NewCode,
  Atlas.IDE.Tracker.Issues.Internals.FinishRequests;

const
  /// <summary>Stand des Codes im letzten Testlauf (UTC).</summary>
  cRun = 46000.5;
  /// <summary>Zwei betroffene Tests einer Unit.</summary>
  cAffected = '{"tests":[{"name":"Laden.Tests.TLaden.Ohne"},{"name":"Laden.Tests.TLaden.Mit"}]}';
  /// <summary>Alle Tests nötig.</summary>
  cAllTests = '{"all":true,"tests":[]}';
  /// <summary>Keine betroffenen Tests.</summary>
  cNoTests = '{"tests":[]}';
  /// <summary>Keine Befunde.</summary>
  cClean = '{"kind":"full","resultId":"7","items":[]}';
  /// <summary>Zwischenstand ohne Befunde.</summary>
  cPartial = '{"kind":"full","resultId":"7:partial","items":[]}';

{ TAtlasFinishRunTests }

procedure TAtlasFinishRunTests.SetUp;
begin
  FLanguage := TAtlasTextLanguage.Current;
  TAtlasTextLanguage.Current := TAtlasLanguage.German;
  FAsked := TList<TFinishAsked>.Create;
  FCatalog := TTestCatalogFake.Create(cRun);
  FKeep := FCatalog;
  FSavedUtc := cRun - 1;
  FWithCatalog := True;
  FServer := True;
  FSubject := TAtlasFinishSubject.Create('1926', '/src/App.dproj', TArray<string>.Create('main', 'master'));
  FUnsaved := nil;
  FChanges := 0;
  FInterval := 0;
  FAi := nil;
  FKeepAi := nil;
  FLimits := nil;
end;

procedure TAtlasFinishRunTests.TearDown;
begin
  if FRun <> nil then
  begin
    FRun.Stop;
  end;
  FRun := nil;
  FTick := nil;
  FRetry := nil;
  FCount := nil;
  FDescribe := nil;
  FLimits := nil;
  FAi := nil;
  FKeepAi := nil;
  FCatalog := nil;
  FKeep := nil;
  FSubject := Default(TAtlasFinishSubject);
  FUnsaved := nil;
  FreeAndNil(FAsked);
  TAtlasTextLanguage.Current := FLanguage;
end;

function TAtlasFinishRunTests.KeepTick(AIntervalMs: Integer; ATick: TProc): IInterface;
begin
  if AIntervalMs = TAtlasFinishRun.cRetryMs then
  begin
    FRetry := ATick;
  end
  else if AIntervalMs = TAtlasFinishAffected.cReadMs then
  begin
    FCount := ATick;
  end
  else
  begin
    FInterval := AIntervalMs;
    FTick := ATick;
    SetLength(FLimits, Length(FLimits) + 1);
    FLimits[High(FLimits)] := ATick;
  end;
  Result := TInterfacedObject.Create;
end;

procedure TAtlasFinishRunTests.ProvideAi;
begin
  FAi := TAtlasFakeAiText.Create(True, 'Probe-KI');
  FKeepAi := FAi;
end;

function TAtlasFinishRunTests.GuessSources: TAtlasFinishGuessSources;
begin
  Result := Default(TAtlasFinishGuessSources);
  if FKeepAi = nil then
  begin
    Exit;
  end;
  Result.Ai :=
    function: IAtlasAiText
    begin
      Result := FKeepAi;
    end;
  Result.Background :=
    function(const AWork, ADone: TProc): Boolean
    begin
      AWork();
      ADone();
      Result := True;
    end;
  Result.Load :=
    function(AFileName: string): string
    begin
      Result := 'Kasse(1);';
    end;
end;

function TAtlasFinishRunTests.Hooks: TAtlasFinishRunHooks;
begin
  Result.Guess := GuessSources;
  Result.Request :=
    function(const AMethod, AParamsJson: string; ATimeoutMs: Cardinal; const ACancelled: TFunc<Boolean>;
      const ADone: TProc<string>): Boolean
    var
      mAsked: TFinishAsked;
    begin
      Result := FServer;
      if FServer then
      begin
        mAsked.Method := AMethod;
        mAsked.Params := AParamsJson;
        mAsked.Cancelled := ACancelled;
        mAsked.Done := ADone;
        FAsked.Add(mAsked);
      end;
    end;
  Result.Tests.Catalog :=
    function: IAtlasTestCatalog
    begin
      Result := nil;
      if FWithCatalog then
      begin
        Result := FKeep;
      end;
    end;
  Result.Tests.SavedUtc :=
    function(AFileName: string): TDateTime
    begin
      Result := FSavedUtc;
    end;
  Result.Describe :=
    procedure(ADone: TProc<Boolean, string>)
    begin
      FDescribe := ADone;
    end;
  Result.StartTicker := KeepTick;
  Result.Unsaved :=
    function: TArray<string>
    begin
      Result := FUnsaved;
    end;
  Result.Changed :=
    procedure
    begin
      Inc(FChanges);
    end;
end;

procedure TAtlasFinishRunTests.Start(const AOptions: TAtlasFinishOptions);
begin
  FAsked.Clear;
  FRun := TAtlasFinishRun.Create(FSubject, AOptions, Hooks);
  FRun.Start;
end;

procedure TAtlasFinishRunTests.StartWith(const ALines: string);
begin
  Start(TAtlasFinishOptions.Defaults);
  Answer(0, ALines);
end;

procedure TAtlasFinishRunTests.Answer(AIndex: Integer; const AJson: string);
var
  mDone: TProc<string>;
begin
  mDone := FAsked[AIndex].Done;
  mDone(AJson);
end;

class function TAtlasFinishRunTests.ChangedJson(ACount: Integer): string;
var
  mFiles: TArray<string>;
  mIndex: Integer;
begin
  mFiles := nil;
  SetLength(mFiles, ACount);
  for mIndex := 0 to ACount - 1 do
  begin
    mFiles[mIndex] := Format('{"uri":"file:///C:/Src/A%d.pas","whole":true}', [mIndex + 1]);
  end;
  Result := '{"vcs":"Git","base":"branch","ref":"main","files":[' + string.Join(',', mFiles) + ']}';
end;

class function TAtlasFinishRunTests.FindingJson(const ACode: string): string;
begin
  Result := '{"kind":"full","resultId":"7","items":[{"range":{"start":{"line":2,"character":0},' +
    '"end":{"line":2,"character":4}},"severity":2,"code":"' + ACode + '","source":"atlas","message":""}]}';
end;

procedure TAtlasFinishRunTests.AsksLinesBeforeTestsAndFindings;
begin
  Start(TAtlasFinishOptions.Defaults);
  Assert.AreEqual(Integer(1), Integer(FAsked.Count));
  Assert.AreEqual(TAtlasChangedLines.cMethod, FAsked[0].Method);
  Assert.IsTrue(FAsked[0].Params.Contains('"base":"branch"'), FAsked[0].Params);
  Assert.IsTrue(Assigned(FDescribe), 'Beschreibung verlangt');
  Assert.AreEqual(Integer(20000), FInterval, 'Zeitlimit aus den Einstellungen');
  Assert.AreEqual(Integer(Ord(TAtlasFinishVerdict.Running)), Integer(Ord(FRun.Outcome.Verdict)));
  Assert.IsFalse(FAsked[0].Cancelled(), 'noch nicht abgebrochen');
  Answer(0, ChangedJson(1));
  Assert.AreEqual(Integer(3), Integer(FAsked.Count));
  Assert.AreEqual(TAtlasFinishRequests.cAffectedTests, FAsked[1].Method);
  Assert.AreEqual(TAtlasFinishRequests.cDiagnostics, FAsked[2].Method);
  Assert.AreEqual(Integer(Ord(TAtlasFinishVerdict.Running)), Integer(Ord(FRun.Outcome.Verdict)));
end;

procedure TAtlasFinishRunTests.BasesFollowTheSettings;
begin
  Assert.AreEqual('origin/main main origin/master master',
    string.Join(' ', TAtlasFinishSubject.BasesOf('', '', True)));
  Assert.AreEqual('main origin/main master origin/master',
    string.Join(' ', TAtlasFinishSubject.BasesOf('', '', False)), 'lokal zuerst');
  Assert.AreEqual('origin/develop develop', string.Join(' ', TAtlasFinishSubject.BasesOf('', 'develop', True)));
  Assert.AreEqual('origin/release/2.6 release/2.6',
    string.Join(' ', TAtlasFinishSubject.BasesOf('release/2.6', 'develop', True)), 'Schrägstrich im Namen');
  Assert.AreEqual('origin/main', string.Join(' ', TAtlasFinishSubject.BasesOf('origin/main', '', True)));
end;

procedure TAtlasFinishRunTests.BranchBaseCountsForTestsAndFindings;
begin
  FSubject.Bases := TArray<string>.Create('develop');
  StartWith(ChangedJson(0));
  Assert.IsTrue(FAsked[0].Params.Contains('"ref":"develop"'), FAsked[0].Params);
  Assert.IsTrue(FAsked[1].Params.Contains('"base":"develop"'), FAsked[1].Params);
end;

procedure TAtlasFinishRunTests.OtherCopiesReachTheResult;
begin
  FSubject.OtherCopies := TArray<string>.Create('Basis');
  StartWith(ChangedJson(0));
  Answer(1, cNoTests);
  Assert.AreEqual('weitere Arbeitskopien nicht geprüft: Basis · keine betroffenen Tests', FRun.Outcome.Tests.Detail);
end;

procedure TAtlasFinishRunTests.TriesMasterWithoutMain;
begin
  StartWith('');
  Assert.IsTrue(FAsked[0].Params.Contains('"ref":"main"'), FAsked[0].Params);
  Assert.AreEqual(Integer(2), Integer(FAsked.Count));
  Assert.IsTrue(FAsked[1].Params.Contains('"ref":"master"'), FAsked[1].Params);
  Answer(1, ChangedJson(0));
  Assert.IsTrue(FAsked[2].Params.Contains('"base":"master"'), FAsked[2].Params);
  FRun.Stop;
  StartWith('');
  Answer(1, '');
  Assert.AreEqual(Integer(2), Integer(FAsked.Count), 'nichts mehr zu vergleichen');
  Assert.AreEqual('nicht geprüft', FRun.Outcome.Tests.Detail);
  Assert.AreEqual('nicht geprüft', FRun.Outcome.Findings.Detail);
end;

procedure TAtlasFinishRunTests.SvnComparesUncommittedOnly;
begin
  StartWith('{"vcs":"Subversion","base":"uncommitted","ref":"BASE","substituted":true,"files":[' +
    '{"uri":"file:///C:/Src/A1.pas","whole":true}]}');
  Assert.IsFalse(FAsked[1].Params.Contains('main'), FAsked[1].Params);
  Answer(1, cAffected);
  Answer(2, cClean);
  FDescribe(True, '');
  Assert.AreEqual('nur nicht Übertragenes · 2 von 2 grün · Laden.Tests', FRun.Outcome.Tests.Detail);
  Assert.AreEqual('nur nicht Übertragenes · keine neuen', FRun.Outcome.Findings.Detail);
  Assert.IsFalse(FRun.Outcome.Complete, 'nicht „alles grün“');
end;

procedure TAtlasFinishRunTests.BranchWithoutOwnCommits;
const
  cAtHead = '"base":"branch","atHead":true';
begin
  StartWith(ChangedJson(1).Replace('"base":"branch"', cAtHead));
  Assert.IsTrue(FAsked[1].Params.Contains('"base":"main"'), FAsked[1].Params);
  Answer(2, cClean);
  Assert.AreEqual('nur nicht Übertragenes · keine neuen', FRun.Outcome.Findings.Detail);
  FRun.Stop;
  StartWith(ChangedJson(0).Replace('"base":"branch"', cAtHead));
  Assert.AreEqual(Integer(1), Integer(FAsked.Count), 'nichts zu fragen');
  Assert.AreEqual('nicht geprüft', FRun.Outcome.Tests.Detail);
  Assert.AreEqual('nicht geprüft', FRun.Outcome.Findings.Detail);
end;

procedure TAtlasFinishRunTests.ResultsOlderThanTheCode;
begin
  FSavedUtc := cRun + 1;
  StartWith(ChangedJson(1));
  Answer(1, cAffected.Replace('{"tests"', '{"files":["file:///C:/Src/A1.pas"],"tests"'));
  Assert.AreEqual('0 von 2 grün · Ergebnis älter als der Code: 2 · Laden.Tests', FRun.Outcome.Tests.Detail);
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.Warning)), Integer(Ord(FRun.Outcome.Tests.State)));
  FCatalog.BuiltUtc := cRun + 2;
  FRun.TestsFinished;
  Assert.AreEqual('2 von 2 grün · Laden.Tests', FRun.Outcome.Tests.Detail);
end;

procedure TAtlasFinishRunTests.SourcesOutsideTheProjects;
begin
  StartWith(ChangedJson(1));
  Answer(1, '{"tests":[],"skipped":[{"uri":"file:///C:/Src/A1.pas","outside":true}]}');
  Assert.AreEqual('Dateien außerhalb der Projekte: 1 · keine betroffenen Tests', FRun.Outcome.Tests.Detail);
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.NotChecked)), Integer(Ord(FRun.Outcome.Tests.State)));
end;

procedure TAtlasFinishRunTests.RunsTheAffectedTests;
var
  mReason: string;
begin
  Start(TAtlasFinishOptions.Defaults);
  Assert.IsFalse(FRun.RunTests(mReason), 'noch nichts verglichen');
  Answer(0, ChangedJson(1));
  Answer(1, '{"run":["TLaden.Ohne"],"tests":[{"name":"Laden.Tests.TLaden.Ohne"}]}');
  Assert.IsTrue(FRun.RunTests(mReason));
  Assert.AreEqual(': TLaden.Ohne;', FCatalog.Runs);
  FRun.Stop;
  Assert.IsFalse(FRun.RunTests(mReason));
  Assert.AreEqual(': TLaden.Ohne;', FCatalog.Runs, 'angehalten');
end;

procedure TAtlasFinishRunTests.AllAnswersGreenPass;
begin
  Start(TAtlasFinishOptions.Defaults);
  FDescribe(True, '- [x] fertig');
  Answer(0, ChangedJson(0));
  Assert.AreEqual(Integer(Ord(TAtlasFinishVerdict.Running)), Integer(Ord(FRun.Outcome.Verdict)));
  FChanges := 0;
  Answer(1, cAffected);
  Assert.AreEqual(Integer(Ord(TAtlasFinishVerdict.Passed)), Integer(Ord(FRun.Outcome.Verdict)));
  Assert.IsTrue(FRun.Outcome.Complete);
  Assert.AreEqual(Integer(1), FChanges, 'neuer Stand gemeldet');
  Assert.AreEqual('2 von 2 grün · Laden.Tests', FRun.Outcome.Tests.Detail);
end;

procedure TAtlasFinishRunTests.CountsAffectedTests;
begin
  FCatalog.States := TArray<TAtlasNamedTestState>.Create(TAtlasNamedTestState.Failed, TAtlasNamedTestState.NotRun);
  StartWith(ChangedJson(0));
  Answer(1, cAffected);
  Assert.AreEqual('0 von 2 grün · Laden.Tests', FRun.Outcome.Tests.Detail);
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.Warning)), Integer(Ord(FRun.Outcome.Tests.State)));
end;

procedure TAtlasFinishRunTests.FixtureCountsItsMethods;
begin
  FCatalog.States := TArray<TAtlasNamedTestState>.Create(TAtlasNamedTestState.Passed, TAtlasNamedTestState.NotRun,
    TAtlasNamedTestState.Passed);
  StartWith(ChangedJson(0));
  Answer(1, '{"tests":[{"name":"' + TTestCatalogFake.cFixture + '"}]}');
  Assert.Contains(FRun.Outcome.Tests.Detail, '2 von 3 grün');
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.Warning)), Integer(Ord(FRun.Outcome.Tests.State)));
end;

procedure TAtlasFinishRunTests.AllTestsUseWholeCatalog;
const
  cAll = '{"all":true,"reason":"Projektdatei geändert","tests":[]}';
begin
  FCatalog.States := TArray<TAtlasNamedTestState>.Create(TAtlasNamedTestState.Passed, TAtlasNamedTestState.Passed,
    TAtlasNamedTestState.Failed);
  StartWith(ChangedJson(0));
  Answer(1, cAll);
  Assert.AreEqual('2 von 3 grün · alle Tests nötig', FRun.Outcome.Tests.Detail);
  FRun.Stop;
  FCatalog.States := nil;
  StartWith(ChangedJson(0));
  Answer(1, cAll);
  Assert.AreEqual('nicht geprüft', FRun.Outcome.Tests.Detail, 'kein Testprojekt offen');
end;

procedure TAtlasFinishRunTests.AllTestsAreReadInTheBackground;
var
  mChanges: Integer;
begin
  FCatalog.Reading := True;
  StartWith(ChangedJson(0));
  Answer(1, cAllTests);
  Assert.AreEqual(Integer(0), FCatalog.Waits, 'nicht im Hauptthread gelesen');
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.Running)), Integer(Ord(FRun.Outcome.Tests.State)));
  Assert.IsTrue(Assigned(FCount), 'fragt später noch einmal');
  mChanges := FChanges;
  FCount();
  Assert.AreEqual(mChanges, FChanges, 'liest noch: nichts Neues zu zeigen');
  FCatalog.Reading := False;
  FCount();
  Assert.AreEqual(mChanges + 1, FChanges);
  Assert.AreEqual('2 von 2 grün · alle Tests nötig', FRun.Outcome.Tests.Detail);
  FCount();
  Assert.AreEqual(mChanges + 1, FChanges, 'gezählt: der Takt läuft leer');
  // Nach einem Testlauf prüft die Testliste ihre Units wieder im Hintergrund.
  FCatalog.Reading := True;
  FRun.TestsFinished;
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.Running)), Integer(Ord(FRun.Outcome.Tests.State)));
  FCatalog.Reading := False;
  FCount();
  Assert.AreEqual('2 von 2 grün · alle Tests nötig', FRun.Outcome.Tests.Detail);
  Assert.AreEqual(Integer(0), FCatalog.Waits);
end;

procedure TAtlasFinishRunTests.ReadingEndsWithTheTimeLimit;
var
  mChanges: Integer;
begin
  FCatalog.Reading := True;
  StartWith(ChangedJson(0));
  Answer(1, cAllTests);
  FTick();
  Assert.AreEqual('nicht geprüft', FRun.Outcome.Tests.Detail);
  mChanges := FChanges;
  FCatalog.Reading := False;
  FCount();
  Assert.AreEqual(mChanges, FChanges, 'zu spät');
  Assert.AreEqual('nicht geprüft', FRun.Outcome.Tests.Detail);
  FCatalog.Reading := True;
  FRun.TestsFinished;
  FCatalog.Reading := False;
  FCount();
  Assert.AreEqual('2 von 2 grün · alle Tests nötig', FRun.Outcome.Tests.Detail);
end;

procedure TAtlasFinishRunTests.StopEndsReading;
var
  mChanges: Integer;
begin
  FCatalog.Reading := True;
  StartWith(ChangedJson(0));
  Answer(1, cAllTests);
  FRun.Stop;
  mChanges := FChanges;
  FCatalog.Reading := False;
  FCount();
  Assert.AreEqual(mChanges, FChanges);
end;

procedure TAtlasFinishRunTests.WithoutTestsModule;
begin
  FWithCatalog := False;
  StartWith(ChangedJson(0));
  Answer(1, cAffected);
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.NotChecked)), Integer(Ord(FRun.Outcome.Tests.State)));
  FRun.Stop;
  StartWith(ChangedJson(0));
  Answer(1, cNoTests);
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.Ok)), Integer(Ord(FRun.Outcome.Tests.State)));
  Assert.AreEqual('keine betroffenen Tests', FRun.Outcome.Tests.Detail);
end;

procedure TAtlasFinishRunTests.ProjectOutsideTheWorkingCopyIsIgnored;
var
  mFolder, mInside: string;
begin
  mFolder := PathDelim + 'src' + PathDelim + 'app';
  mInside := mFolder + PathDelim + 'Sub' + PathDelim + 'App.dproj';
  Assert.AreEqual(mInside, TAtlasFinishSubject.ProjectIn(mInside, mFolder));
  Assert.AreEqual(mInside, TAtlasFinishSubject.ProjectIn(mInside, mFolder.ToUpper + PathDelim), 'Großschreibung');
  Assert.AreEqual('', TAtlasFinishSubject.ProjectIn(mFolder + '2' + PathDelim + 'App.dproj', mFolder), 'Nachbar');
  Assert.AreEqual('', TAtlasFinishSubject.ProjectIn(mInside, ''), 'ohne Arbeitskopie');
  Assert.AreEqual('', TAtlasFinishSubject.ProjectIn('', mFolder), 'ohne Projekt');
end;

procedure TAtlasFinishRunTests.FindingsOfEveryChangedFile;
begin
  StartWith(ChangedJson(6));
  Assert.AreEqual(Integer(6), Integer(FAsked.Count), 'vier Dateien zugleich');
  Assert.AreEqual(TAtlasFinishRequests.cDiagnostics, FAsked[2].Method);
  // Die zweite Datei antwortet zuerst; die nächste rückt nach.
  Answer(3, FindingJson('zwei'));
  Assert.AreEqual(Integer(7), Integer(FAsked.Count));
  Answer(2, FindingJson('eins'));
  Answer(4, cClean);
  Answer(5, cClean);
  Answer(6, cClean);
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.Running)), Integer(Ord(FRun.Outcome.Findings.State)));
  Answer(7, cClean);
  Assert.AreEqual(Integer(8), Integer(FAsked.Count), 'jede Datei einmal');
  Assert.AreEqual('2 neu: eins (A1.pas:3) · zwei (A2.pas:3)', FRun.Outcome.Findings.Detail);
end;

procedure TAtlasFinishRunTests.TimeLimitKeepsWhatIsKnown;
begin
  StartWith(ChangedJson(2));
  Answer(2, FindingJson('eins'));
  FTick();
  Assert.AreEqual('nicht geprüft', FRun.Outcome.Checklist.Detail);
  Assert.AreEqual('nicht geprüft', FRun.Outcome.Tests.Detail);
  Assert.AreEqual('1 neu · nicht vollständig geprüft: eins (A1.pas:3)', FRun.Outcome.Findings.Detail);
  Assert.AreEqual(Integer(Ord(TAtlasFinishVerdict.Warnings)), Integer(Ord(FRun.Outcome.Verdict)),
    'Beenden bleibt möglich');
  Assert.IsTrue(FAsked[3].Cancelled(), 'offene Anfragen abgebrochen');
  FChanges := 0;
  Answer(1, cAffected);
  Answer(3, FindingJson('zwei'));
  FDescribe(True, '');
  FTick();
  Assert.AreEqual(Integer(0), FChanges, 'späte Antworten zählen nicht');
  Assert.AreEqual('nicht geprüft', FRun.Outcome.Tests.Detail);
end;

procedure TAtlasFinishRunTests.IncompleteAnswerIsAskedAgain;
begin
  StartWith(ChangedJson(2));
  Answer(2, cPartial);
  Answer(3, '');
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.Running)), Integer(Ord(FRun.Outcome.Findings.State)));
  Assert.AreEqual(Integer(4), Integer(FAsked.Count), 'erst mit dem Takt');
  FRetry();
  Assert.AreEqual(Integer(6), Integer(FAsked.Count));
  Answer(4, FindingJson('eins'));
  Answer(5, cClean);
  Assert.AreEqual('1 neu: eins (A1.pas:3)', FRun.Outcome.Findings.Detail);
  FRetry();
  Assert.AreEqual(Integer(6), Integer(FAsked.Count), 'nichts mehr offen');
end;

procedure TAtlasFinishRunTests.FailedFileMakesFindingsIncomplete;
begin
  StartWith(ChangedJson(2));
  Answer(2, '');
  Answer(3, cClean);
  FTick();
  Assert.AreEqual('nicht geprüft', FRun.Outcome.Findings.Detail);
  FRun.Stop;
  StartWith(ChangedJson(1));
  Answer(2, FindingJson('eins').Replace('"7"', '"7:partial"'));
  FTick();
  FRetry();
  Assert.AreEqual(Integer(3), Integer(FAsked.Count), 'nach dem Zeitlimit keine Anfrage');
  Assert.AreEqual('1 neu · nicht vollständig geprüft: eins (A1.pas:3)', FRun.Outcome.Findings.Detail);
end;

procedure TAtlasFinishRunTests.UnsavedSourcesAreNamed;
var
  mFolder: string;
begin
  mFolder := PathDelim + 'src';
  FUnsaved := TArray<string>.Create(mFolder + PathDelim + 'A1.pas', mFolder + PathDelim + 'A1.dfm',
    mFolder + PathDelim + 'Texte.inc', mFolder + PathDelim + 'Notiz.txt', PathDelim + 'fremd' + PathDelim + 'B.pas');
  StartWith(ChangedJson(1).Replace('"files"', '"root":"' + mFolder.Replace('\', '\\') + '","files"'));
  Answer(1, cNoTests);
  Answer(2, cClean);
  Assert.AreEqual('Dateien nicht gespeichert: 2 · keine neuen', FRun.Outcome.Findings.Detail);
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.NotChecked)), Integer(Ord(FRun.Outcome.Findings.State)));
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.NotChecked)), Integer(Ord(FRun.Outcome.Tests.State)));
end;

procedure TAtlasFinishRunTests.WithoutServer;
begin
  FServer := False;
  Start(TAtlasFinishOptions.Defaults);
  Assert.AreEqual(Integer(1), FChanges, 'gleich gemeldet');
  FDescribe(False, '');
  Assert.AreEqual('nicht geprüft', FRun.Outcome.Checklist.Detail);
  Assert.AreEqual('nicht geprüft', FRun.Outcome.Tests.Detail);
  Assert.AreEqual('nicht geprüft', FRun.Outcome.Findings.Detail);
end;

procedure TAtlasFinishRunTests.SwitchedOffSectionsAskNothing;
var
  mOptions: TAtlasFinishOptions;
begin
  mOptions := TAtlasFinishOptions.Defaults;
  mOptions.Tests := False;
  mOptions.Findings := False;
  mOptions.TimeoutSeconds := 1;
  Start(mOptions);
  Assert.AreEqual(Integer(0), Integer(FAsked.Count));
  Assert.AreEqual(Integer(5000), FInterval, 'mindestens 5 Sekunden');
  FDescribe(True, '');
  Assert.AreEqual(Integer(Ord(TAtlasFinishVerdict.Passed)), Integer(Ord(FRun.Outcome.Verdict)));
end;

procedure TAtlasFinishRunTests.GuessJoinsTheResult;
var
  mOutcome: TAtlasFinishResult;
begin
  ProvideAi;
  StartWith(ChangedJson(1));
  Assert.AreEqual(Integer(0), FAi.AskCount, 'ohne Beschreibung keine Frage');
  FDescribe(True, '- [x] Kasse');
  Assert.AreEqual(Integer(1), FAi.AskCount);
  Answer(1, cNoTests);
  Answer(2, cClean);
  mOutcome := FRun.Outcome;
  Assert.AreEqual(Integer(Ord(TAtlasFinishVerdict.Passed)), Integer(Ord(mOutcome.Verdict)), 'wartet auf niemanden');
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.Running)), Integer(Ord(mOutcome.Guess.State)));
  FChanges := 0;
  FAi.Complete(1, TAtlasAiTextStatus.Ok, '{"items":[{"n":1,"covered":true,"file":"A1.pas","line":1,"why":""}]}');
  Assert.AreEqual(Integer(1), FChanges);
  mOutcome := FRun.Outcome;
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.Guess)), Integer(Ord(mOutcome.Guess.State)));
  Assert.AreEqual(Integer(1), Integer(Length(mOutcome.Guesses)));
  Assert.IsTrue(mOutcome.Guesses[0].Covered);
  Assert.AreEqual(Integer(Ord(TAtlasFinishVerdict.Passed)), Integer(Ord(mOutcome.Verdict)));
end;

procedure TAtlasFinishRunTests.GuessNeedsTheLinesAlone;
var
  mOptions: TAtlasFinishOptions;
begin
  ProvideAi;
  mOptions := TAtlasFinishOptions.Defaults;
  mOptions.Tests := False;
  mOptions.Findings := False;
  Start(mOptions);
  Assert.AreEqual(Integer(1), Integer(FAsked.Count));
  FDescribe(True, '- [ ] Kasse');
  Answer(0, ChangedJson(1));
  Assert.AreEqual(Integer(1), Integer(FAsked.Count), 'nur die geänderten Zeilen');
  Assert.AreEqual(Integer(1), FAi.AskCount);
end;

procedure TAtlasFinishRunTests.GuessHasItsOwnTimeLimit;
begin
  ProvideAi;
  Start(TAtlasFinishOptions.Defaults);
  FDescribe(True, '- [ ] Kasse');
  FLimits[0]();
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.NotChecked)), Integer(Ord(FRun.Outcome.Guess.State)), 'Zeilen fehlen');
  FRun.Stop;
  FLimits := nil;
  StartWith(ChangedJson(1));
  FDescribe(True, '- [ ] Kasse');
  Assert.AreEqual(Integer(2), Integer(Length(FLimits)), 'zweites Zeitlimit');
  FLimits[0]();
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.Running)), Integer(Ord(FRun.Outcome.Guess.State)), 'fragt noch');
  FLimits[1]();
  Assert.AreEqual(Integer(Ord(TAtlasFinishState.NotChecked)), Integer(Ord(FRun.Outcome.Guess.State)));
  Assert.IsTrue(FAi.WasCancelled(1));
end;

procedure TAtlasFinishRunTests.StopCancelsTheGuess;
begin
  ProvideAi;
  StartWith(ChangedJson(1));
  FDescribe(True, '- [ ] Kasse');
  FRun.Stop;
  Assert.IsTrue(FAi.WasCancelled(1));
end;

procedure TAtlasFinishRunTests.TestRunRefreshesCounts;
begin
  FCatalog.States := TArray<TAtlasNamedTestState>.Create(TAtlasNamedTestState.NotRun, TAtlasNamedTestState.NotRun);
  StartWith(ChangedJson(0));
  FChanges := 0;
  FRun.TestsFinished;
  Assert.AreEqual(Integer(0), FChanges, 'betroffene Tests noch nicht bekannt');
  Answer(1, cAffected);
  FCatalog.States := TArray<TAtlasNamedTestState>.Create(TAtlasNamedTestState.Passed, TAtlasNamedTestState.Passed);
  FRun.TestsFinished;
  Assert.AreEqual(Integer(2), FChanges);
  Assert.AreEqual('2 von 2 grün · Laden.Tests', FRun.Outcome.Tests.Detail);
end;

procedure TAtlasFinishRunTests.StoppedRunStaysSilent;
begin
  StartWith(ChangedJson(0));
  FRun.Stop;
  FChanges := 0;
  Assert.IsTrue(FAsked[1].Cancelled());
  Answer(1, cAffected);
  Answer(0, ChangedJson(3));
  FDescribe(True, '');
  FTick();
  FRun.TestsFinished;
  Assert.AreEqual(Integer(0), FChanges);
  Assert.AreEqual(Integer(2), Integer(FAsked.Count), 'keine Anfragen mehr');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasFinishRunTests);

end.
