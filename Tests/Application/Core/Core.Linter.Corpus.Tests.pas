unit Core.Linter.Corpus.Tests;

// Tests von --run-corpus (#3857) mit einem Host ohne Prozesse: Ordner und Kopie von github.com, Prüfung je Projekt,
// Obergrenze der Parallelität, Ablage, Bewertungsdatei, Vergleich mit dem Vorlauf und Exit-Codes.

interface

uses
  DUnitX.TestFramework,
  Core.Linter.Corpus.Ratings,
  Core.Linter.Corpus;

type
  [TestFixture]
  TLinterCorpusTests = class
  private
    FFolder: string;
    FList: string;
    FOutput: string;
    FGitCalls: TArray<string>;
    FChecked: TArray<string>;
    FRule: string;
    /// <summary>Pfad der Datei mit dem Treffer, wie ihn --check nennt.</summary>
    FPath: string;
    FRunning: Integer;
    FMaxRunning: Integer;
    /// <summary>Sperre der Attrappen, je Test eine: Der Monitor-Datensatz am Testobjekt überlebte den Test.</summary>
    FLock: TObject;
    function Host: TCorpusHost;
    /// <summary>Host, dessen Prüfung bei Zielen mit der Endung AEnding eine Ausnahme auslöst.</summary>
    function HostFailingAt(const AEnding: string): TCorpusHost;
    /// <summary>Host, der im Projekt "eigen" die Regel cOwnRule statt FRule meldet.</summary>
    function HostWithOwnRule: TCorpusHost;
    /// <summary>Host, dessen Prüfungen ohne Symbolindex laufen.</summary>
    function HostWithoutIndex: TCorpusHost;
    /// <summary>--run-corpus mit FList, --output FOutput und AArgs über Host; liefert den Exit-Code.</summary>
    function Run(const AArgs: TArray<string>): Integer;
    /// <summary>Wie Run, aber über AHost.</summary>
    function RunWith(const AHost: TCorpusHost; const AArgs: TArray<string>): Integer;
    /// <summary>Ablage des letzten Laufs neben der Liste.</summary>
    function RunFile: string;
    /// <summary>Bewertungsdatei neben der Liste.</summary>
    function RatingsFile: string;
    /// <summary>Bewertungen aus der Bewertungsdatei; jede Zeile muss sich deuten lassen.</summary>
    function SavedRatings: TArray<TCorpusRating>;
    function OutputText: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ordner relativ zur Liste; Repository unter .atlas-corpus/&lt;Name&gt;.</summary>
    [Test]
    procedure RootOfFolderAndRepo;
    /// <summary>Ein Repository wird einmal von github.com geklont, danach wiederverwendet.</summary>
    [Test]
    procedure RepoIsClonedOnce;
    /// <summary>Bricht der Lauf während git clone ab, holt der nächste die halbe Kopie neu; danach bleibt sie.
    /// </summary>
    [Test]
    procedure UnfinishedCloneIsRepeated;
    /// <summary>Prüfung des Ordners bzw. der Projektdatei; Befunde, Units und Zeit im Ergebnis.</summary>
    [Test]
    procedure RunProjectChecksTarget;
    /// <summary>--check nennt Pfade relativ zum Ordner der Projektdatei; die Fundstelle ist relativ zum Projekt, wie bei
    /// einer Prüfung des ganzen Ordners. Dateien außerhalb behalten "../".</summary>
    [Test]
    procedure PathsAreRelativeToTheProject;
    /// <summary>Scheitert Kopie oder Prüfung, steht der Grund am Projekt.</summary>
    [Test]
    procedure RunProjectKeepsError;
    /// <summary>Scheitert die Prüfung ohne jeden Text, gilt das Projekt nicht als gelungen: Der Grund nennt das
    /// Prüfziel und dass der Lauf nichts dazu sagte.</summary>
    [Test]
    procedure SilentFailureIsAnError;
    /// <summary>Dasselbe über Prozesse: Programm fehlt, Zeitlimit und ein von außen beendeter Prüflauf.</summary>
    [Test]
    procedure SilentProcessFailureIsAnError;
    /// <summary>Fehlt der Ordner der Projektdatei, nennt der Fehler ihn, statt einen Prozess dort zu starten.
    /// </summary>
    [Test]
    procedure MissingProjectFolderIsNamed;
    /// <summary>Prüflauf mit --check, --format json, --fail-on never, der Sprache dieses Prozesses und --index-cache.
    /// </summary>
    [Test]
    procedure ProcessHostStartsCheck;
    /// <summary>Höchstens "parallel" Prüfungen gleichzeitig; Ergebnisse in der Reihenfolge der Liste.</summary>
    [Test]
    procedure RunAllRespectsParallel;
    /// <summary>Erster Lauf ohne Vorlauf, zweiter vergleicht mit dem ersten; Ablage und Bewertungsdatei liegen neben
    /// der Liste.</summary>
    [Test]
    procedure RunComparesWithLastRun;
    /// <summary>Eine Ausnahme bei einem Projekt steht dort als Fehler; die übrigen Projekte laufen weiter, Bericht und
    /// Ablage entstehen, Exit-Code 1.</summary>
    [Test]
    procedure ExceptionKeepsOtherProjects;
    /// <summary>Lässt sich die Bewertungsdatei nicht schreiben (in Excel offen), entstehen Bericht und Ablage trotzdem;
    /// der Bericht sagt, dass die Stichprobe fehlt, und zählt sie nicht als offen.</summary>
    [Test]
    procedure ReportSurvivesLockedRatings;
    /// <summary>Lässt sich die Bewertungsdatei nicht lesen, überschreibt der Lauf sie nicht.</summary>
    [Test]
    procedure UnreadableRatingsStay;
    /// <summary>Mit Semikolon gespeicherte Bewertungen (deutsches Excel) zählen und bleiben Zeichen für Zeichen stehen;
    /// die neue Stichprobe kommt mit Semikolon dahinter.</summary>
    [Test]
    procedure SemicolonRatingsSurvive;
    /// <summary>Zusätzliche Spalten hinter Bewertung und Datum bleiben stehen.</summary>
    [Test]
    procedure ExtraColumnsSurvive;
    /// <summary>Eine ANSI-Datei bleibt eine: Auch die neuen Zeilen stehen in ihrer Kodierung.</summary>
    [Test]
    procedure SampleKeepsEncodingOfRatings;
    /// <summary>Enthält die Bewertungsdatei nicht deutbare Zeilen, bleibt sie unverändert, und der Bericht nennt deren
    /// Nummern.</summary>
    [Test]
    procedure UnclearRatingLinesStopWriting;
    /// <summary>Eine unbekannte Bewertung (Tippfehler) nennt der Bericht mit ihrer Zeile; die neue Stichprobe entsteht
    /// trotzdem.</summary>
    [Test]
    procedure UnknownVerdictIsReported;
    /// <summary>Läuft in dem Ordner schon ein Korpuslauf, startet der zweite nicht: Exit-Code 3, nichts geprüft, kein
    /// Bericht. Danach geht es wieder.</summary>
    [Test]
    procedure SecondRunIsRefused;
    /// <summary>Lässt sich die Sperrdatei nicht anlegen, läuft der Korpuslauf ohne sie.</summary>
    [Test]
    procedure RunsWithoutLockFile;
    /// <summary>Ein gescheitertes Projekt lässt keine Regeln wegfallen, und wenn es wieder klappt, sind sie nicht neu.
    /// </summary>
    [Test]
    procedure FailedProjectIsNotCompared;
    /// <summary>Lief eine Prüfung ohne Symbolindex, steht das beim Projekt.</summary>
    [Test]
    procedure ReportNamesMissingIndex;
    /// <summary>Scheitert der Bericht, bleibt die Ablage des letzten Laufs: Der Vergleich lässt sich nachholen.
    /// </summary>
    [Test]
    procedure FailedReportKeepsLastRun;
    /// <summary>Lässt sich die Ablage nicht schreiben, steht der Bericht schon da; Exit-Code 3.</summary>
    [Test]
    procedure ReportSurvivesLockedRunFile;
    /// <summary>Ungültige Liste oder unlesbarer Vorlauf aus --compare: Exit-Code 3.</summary>
    [Test]
    procedure BadInputGivesFailure;
    /// <summary>Befehl run-corpus ohne Warnung auf der Befehlszeile.</summary>
    [Test]
    procedure CommandLineKnowsRunCorpus;
  end;

implementation

uses
  Atlas.Tests.FakeGit,
  Core.GitCall,
  Atlas.Tests.Files,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Text.Files,
  Core.Linter.Corpus.List,
  Core.Linter.Corpus.Run,
  Atlas.Common.Findings.Output,
  Atlas.Common.Localization.Texts,
  Atlas.VersionControl.Repository.Contract,
  Core.CommandLine;

type
  /// <summary>Läufer ohne Prozesse, der nichts auf stdout und stderr schreibt.</summary>
  TSilentRunner = class(TInterfacedObject, IAtlasVcsRunner)
  public
    /// <summary>Ausgang jedes Aufrufs.</summary>
    Outcome: TAtlasVcsOutcome;
    /// <summary>Exit-Code jedes Aufrufs.</summary>
    ExitCode: Integer;
    /// <summary>Bisherige Aufrufe, je Programm und Argumente.</summary>
    Calls: TArray<string>;
    /// <summary>Merkt den Aufruf und antwortet mit Outcome und ExitCode.</summary>
    function Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult;
  end;

const
  cList = '{"parallel": 2, "samplePerRule": 2, "projects": [' +
    '{"name": "eigen", "folder": "Eigen"},' +
    '{"name": "Indy", "repo": "IndySockets/Indy", "dproj": "Lib/Indy.dproj"}]}';
  cOwnRule = 'own-rule';

function TSilentRunner.Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
  ATimeoutMs: Cardinal): TAtlasVcsRunResult;
begin
  Calls := Calls + [AExecutable + ' ' + string.Join(' ', AArguments)];
  Result := TAtlasVcsRunResult.Make(Outcome, ExitCode, nil);
end;

procedure TLinterCorpusTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasCorpus' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(TPath.Combine(FFolder, 'Eigen'));
  FList := TPath.Combine(FFolder, 'korpus.json');
  FOutput := TPath.Combine(FFolder, 'bericht.txt');
  TFile.WriteAllText(FList, cList);
  FGitCalls := nil;
  FChecked := nil;
  FRule := 'unused-variable';
  FPath := 'A.pas';
  FRunning := 0;
  FMaxRunning := 0;
  FLock := TObject.Create;
end;

procedure TLinterCorpusTests.TearDown;
begin
  TTestData.DeleteFolder(FFolder);
  FFolder := '';
  FList := '';
  FOutput := '';
  FRule := '';
  FPath := '';
  FGitCalls := nil;
  FChecked := nil;
  FreeAndNil(FLock);
end;

function TLinterCorpusTests.Host: TCorpusHost;
begin
  Result.Git := TFakeGit.Call(
    function(const AWorkingDir: string; const AArgs: TArray<string>; out AOutput: string): Boolean
    begin
      FGitCalls := FGitCalls + [string.Join(' ', AArgs)];
      TDirectory.CreateDirectory(TPath.Combine(AWorkingDir, AArgs[High(AArgs)]));
      AOutput := '';
      Result := True;
    end);
  Result.Check :=
    function(const ATarget: string; out AJson, AError: string): Boolean
    begin
      TMonitor.Enter(FLock);
      try
        Inc(FRunning);
        if FRunning > FMaxRunning then
        begin
          FMaxRunning := FRunning;
        end;
        FChecked := FChecked + [ATarget];
      finally
        TMonitor.Exit(FLock);
      end;
      Sleep(50);
      AJson := '{"files": [{"path": "' + FPath + '", "findings": [{"rule": "' + FRule +
        '", "range": {"start": {"line": 4}}}]}, {"path": "B.pas", "findings": []}]}';
      AError := '';
      TMonitor.Enter(FLock);
      try
        Dec(FRunning);
      finally
        TMonitor.Exit(FLock);
      end;
      Result := True;
    end;
end;

function TLinterCorpusTests.HostFailingAt(const AEnding: string): TCorpusHost;
var
  mCheck: TCorpusCheck;
  mEnding: string;
begin
  Result := Host;
  mCheck := Result.Check;
  mEnding := AEnding;
  Result.Check :=
    function(const ATarget: string; out AJson, AError: string): Boolean
    begin
      if ATarget.EndsWith(mEnding) then
      begin
        raise EInOutError.Create('gesperrt');
      end;
      Result := mCheck(ATarget, AJson, AError);
    end;
end;

function TLinterCorpusTests.HostWithOwnRule: TCorpusHost;
var
  mCheck: TCorpusCheck;
begin
  Result := Host;
  mCheck := Result.Check;
  Result.Check :=
    function(const ATarget: string; out AJson, AError: string): Boolean
    begin
      Result := mCheck(ATarget, AJson, AError);
      if ATarget.EndsWith('Eigen') then
      begin
        AJson := AJson.Replace(FRule, cOwnRule);
      end;
    end;
end;

function TLinterCorpusTests.HostWithoutIndex: TCorpusHost;
var
  mCheck: TCorpusCheck;
begin
  Result := Host;
  mCheck := Result.Check;
  Result.Check :=
    function(const ATarget: string; out AJson, AError: string): Boolean
    begin
      Result := mCheck(ATarget, AJson, AError);
      AJson := AJson.Replace('{"files"', '{"indexUnits": 0, "files"');
    end;
end;

function TLinterCorpusTests.RunFile: string;
begin
  Result := ChangeFileExt(FList, TLinterCorpus.cRunExtension);
end;

function TLinterCorpusTests.RatingsFile: string;
begin
  Result := TPath.Combine(FFolder, TLinterCorpus.cRatingsFile);
end;

function TLinterCorpusTests.SavedRatings: TArray<TCorpusRating>;
var
  mBadLines: TArray<Integer>;
begin
  Result := TCorpusRatings.Parse(TTestData.TextOrEmpty(RatingsFile), mBadLines);
  Assert.AreEqual(0, Integer(Length(mBadLines)), 'nicht deutbare Zeilen');
end;

function TLinterCorpusTests.Run(const AArgs: TArray<string>): Integer;
begin
  Result := RunWith(Host, AArgs);
end;

function TLinterCorpusTests.RunWith(const AHost: TCorpusHost; const AArgs: TArray<string>): Integer;
begin
  if TFile.Exists(FOutput) then
  begin
    TFile.Delete(FOutput);
  end;
  Result := TLinterCorpus.Run(TCommandLineOptions.Parse(['--run-corpus', FList, '--output', FOutput] + AArgs),
    AHost);
end;

function TLinterCorpusTests.OutputText: string;
begin
  Result := TTestData.TextOrEmpty(FOutput);
end;

function ListProjects(const AJson: string): TArray<TCorpusProject>;
var
  mErrors: TArray<string>;
begin
  Result := TCorpus.ParseList(AJson, mErrors).Projects;
end;

procedure TLinterCorpusTests.RootOfFolderAndRepo;
var
  mProjects: TArray<TCorpusProject>;
begin
  mProjects := ListProjects(cList);
  Assert.AreEqual(TPath.Combine(FFolder, 'Eigen'), TLinterCorpus.RootOf(mProjects[0], FFolder));
  Assert.AreEqual(TPath.Combine(TPath.Combine(FFolder, TLinterCorpus.cCacheFolder), 'Indy'),
    TLinterCorpus.RootOf(mProjects[1], FFolder));
end;

procedure TLinterCorpusTests.RepoIsClonedOnce;
var
  mProject: TCorpusProject;
begin
  mProject := ListProjects(cList)[1];
  TLinterCorpus.RunProject(mProject, FFolder, Host);
  TLinterCorpus.RunProject(mProject, FFolder, Host);
  Assert.AreEqual(NativeInt(1), NativeInt(Length(FGitCalls)));
  Assert.IsTrue(FGitCalls[0].StartsWith('clone --depth 1'), FGitCalls[0]);
  Assert.IsTrue(FGitCalls[0].Contains('https://github.com/IndySockets/Indy.git'), FGitCalls[0]);
end;

/// <summary>git, das AFileName und ein schreibgeschütztes Objekt anlegt und dann mitten im Kopieren endet. Eigene
/// Routine: Sonst hielte sich der gemeinsame Rahmen der anonymen Methoden selbst fest.</summary>
function BrokenGit(const AFileName: string): TGitCall;
var
  mFile: string;
begin
  mFile := AFileName;
  Result := TFakeGit.Call(
    function(const AWorkingDir: string; const AArgs: TArray<string>; out AOutput: string): Boolean
    var
      mObject: string;
    begin
      mObject := TPath.Combine(ExtractFileDir(mFile), TPath.Combine('.git', TPath.Combine('objects', 'halb.pack')));
      TDirectory.CreateDirectory(ExtractFileDir(mObject));
      TFile.WriteAllText(mFile, '');
      TFile.WriteAllText(mObject, '');
      {$IFDEF MSWINDOWS}
      {$WARN SYMBOL_PLATFORM OFF}
      TFile.SetAttributes(mObject, [TFileAttribute.faReadOnly]);
      {$WARN SYMBOL_PLATFORM DEFAULT}
      {$ENDIF}
      raise EAbort.Create('Prozess beendet');
    end);
end;

procedure TLinterCorpusTests.UnfinishedCloneIsRepeated;
var
  mProject: TCorpusProject;
  mHost: TCorpusHost;
  mHalf: string;
begin
  mProject := ListProjects(cList)[1];
  mHalf := TPath.Combine(TLinterCorpus.RootOf(mProject, FFolder), 'halb.pas');
  mHost := Host;
  mHost.Git := BrokenGit(mHalf);
  Assert.IsTrue(TLinterCorpus.RunProject(mProject, FFolder, mHost).Error.Contains('Prozess beendet'), 'Abbruch');
  Assert.IsTrue(TFile.Exists(mHalf), 'halbe Kopie');
  Assert.AreEqual('', TLinterCorpus.RunProject(mProject, FFolder, Host).Error);
  Assert.AreEqual(1, Integer(Length(FGitCalls)), 'neu geholt');
  Assert.IsFalse(TFile.Exists(mHalf), 'halbe Kopie gelöscht');
  TLinterCorpus.RunProject(mProject, FFolder, Host);
  Assert.AreEqual(1, Integer(Length(FGitCalls)), 'fertige Kopie bleibt');
end;

procedure TLinterCorpusTests.RunProjectChecksTarget;
var
  mRun: TCorpusProjectRun;
begin
  mRun := TLinterCorpus.RunProject(ListProjects(cList)[1], FFolder, Host);
  Assert.AreEqual('', mRun.Error);
  Assert.AreEqual('Indy', mRun.Name);
  Assert.AreEqual(2, mRun.Units);
  Assert.IsTrue(mRun.Milliseconds >= 0);
  Assert.AreEqual(NativeInt(1), NativeInt(Length(mRun.Findings)));
  Assert.AreEqual(5, mRun.Findings[0].Line);
  Assert.IsTrue(FChecked[0].EndsWith('Indy.dproj'), FChecked[0]);
end;

procedure TLinterCorpusTests.PathsAreRelativeToTheProject;

  function FindingPath(const AProjectFile, ACheckPath: string): string;
  begin
    FPath := ACheckPath;
    Result := TLinterCorpus.RunProject(ListProjects('{"projects": [{"name": "eigen", "folder": "Eigen", "dproj": "' +
      AProjectFile + '"}]}')[0], FFolder, Host).Findings[0].FileName;
  end;

begin
  TDirectory.CreateDirectory(TPath.Combine(TPath.Combine(FFolder, 'Eigen'), 'Demos'));
  Assert.AreEqual('Lib/B.pas', FindingPath('Lib/P.dproj', 'B.pas'));
  Assert.AreEqual('Src/A.pas', FindingPath('Lib/P.dproj', '../Src/A.pas'));
  Assert.AreEqual('../Gemeinsam/C.pas', FindingPath('Lib/P.dproj', '../../Gemeinsam/C.pas'));
  Assert.AreEqual('Demos/D.pas', FindingPath('Demos', 'D.pas'), 'Unterordner statt Projektdatei');
  Assert.AreEqual('Src/A.pas', FindingPath('generate', 'Src/A.pas'), 'ganzer Ordner');
end;

procedure TLinterCorpusTests.RunProjectKeepsError;
var
  mHost: TCorpusHost;
  mRun: TCorpusProjectRun;
begin
  mHost := Host;
  mHost.Git := TFakeGit.Call(
    function(const AWorkingDir: string; const AArgs: TArray<string>; out AOutput: string): Boolean
    begin
      AOutput := 'Repository not found';
      Result := False;
    end);
  mRun := TLinterCorpus.RunProject(ListProjects(cList)[1], FFolder, mHost);
  Assert.IsTrue(mRun.Error.Contains('Repository not found'), mRun.Error);
  Assert.AreEqual(NativeInt(0), NativeInt(Length(FChecked)));
  mRun := TLinterCorpus.RunProject(ListProjects('{"projects": [{"name": "x", "folder": "fehlt"}]}')[0], FFolder,
    Host);
  Assert.IsTrue(mRun.Error <> '', 'Ordner fehlt');
end;

procedure TLinterCorpusTests.SilentFailureIsAnError;
var
  mHost: TCorpusHost;
  mRun: TCorpusProjectRun;
begin
  mHost := Host;
  mHost.Check :=
    function(const ATarget: string; out AJson, AError: string): Boolean
    begin
      AJson := '';
      AError := '';
      Result := False;
    end;
  mRun := TLinterCorpus.RunProject(ListProjects(cList)[1], FFolder, mHost);
  Assert.IsTrue(mRun.Error.Contains('Indy.dproj'), mRun.Error);
  Assert.IsTrue(mRun.Error.Contains('ohne Angabe'), mRun.Error);
end;

procedure TLinterCorpusTests.SilentProcessFailureIsAnError;

  function ErrorOf(AOutcome: TAtlasVcsOutcome; AExitCode: Integer): string;
  var
    mRunner: TSilentRunner;
    mKeep: IAtlasVcsRunner;
  begin
    mRunner := TSilentRunner.Create;
    mKeep := mRunner;
    mRunner.Outcome := AOutcome;
    mRunner.ExitCode := AExitCode;
    Result := TLinterCorpus.RunProject(ListProjects(cList)[0], FFolder,
      TLinterCorpus.ProcessHost(nil, mKeep, 'AtlasServer', '')).Error;
  end;

begin
  Assert.IsTrue(ErrorOf(TAtlasVcsOutcome.ToolMissing, -1) <> '', 'Programm fehlt');
  Assert.IsTrue(ErrorOf(TAtlasVcsOutcome.TimedOut, -1) <> '', 'Zeitlimit');
  Assert.IsTrue(ErrorOf(TAtlasVcsOutcome.Ok, 137) <> '', 'von außen beendet');
end;

procedure TLinterCorpusTests.MissingProjectFolderIsNamed;
var
  mRunner: TSilentRunner;
  mKeep: IAtlasVcsRunner;
  mRun: TCorpusProjectRun;
begin
  mRunner := TSilentRunner.Create;
  mKeep := mRunner;
  mRunner.Outcome := TAtlasVcsOutcome.ToolMissing;
  mRun := TLinterCorpus.RunProject(ListProjects('{"projects": [{"name": "eigen", "folder": "Eigen", ' +
    '"dproj": "Libs/P.dproj"}]}')[0], FFolder, TLinterCorpus.ProcessHost(nil, mKeep, 'AtlasServer', ''));
  Assert.AreEqual('Ordner ' + TPath.Combine(TPath.Combine(FFolder, 'Eigen'), 'Libs') + ' fehlt', mRun.Error);
  Assert.AreEqual(0, Integer(Length(mRunner.Calls)));
end;

procedure TLinterCorpusTests.ProcessHostStartsCheck;
var
  mRunner: TSilentRunner;
  mKeep: IAtlasVcsRunner;
  mLanguage: TTextLanguage;
  mTarget, mJson, mError: string;
begin
  mRunner := TSilentRunner.Create;
  mKeep := mRunner;
  mTarget := TPath.Combine(FFolder, 'Eigen');
  mLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.English);
  try
    TLinterCorpus.ProcessHost(nil, mKeep, 'AtlasServer', 'cache').Check(mTarget, mJson, mError);
  finally
    TAtlasLocale.Use(mLanguage);
  end;
  Assert.AreEqual('AtlasServer --check ' + mTarget + ' --format json --fail-on never --locale en --index-cache cache',
    mRunner.Calls[0]);
end;

procedure TLinterCorpusTests.RunAllRespectsParallel;
var
  mErrors: TArray<string>;
  mList: TCorpusList;
  mRun: TCorpusRun;
  mIndex: Integer;
begin
  mList := TCorpus.ParseList(cList, mErrors);
  mList.Parallel := 2;
  for mIndex := 1 to 4 do
  begin
    mList.Projects := mList.Projects + [mList.Projects[0]];
    mList.Projects[High(mList.Projects)].Name := 'p' + IntToStr(mIndex);
  end;
  mRun := TLinterCorpus.RunAll(mList, FFolder, Host, nil);
  Assert.AreEqual(NativeInt(6), NativeInt(Length(mRun.Projects)));
  Assert.AreEqual('Indy', mRun.Projects[1].Name);
  Assert.AreEqual('p4', mRun.Projects[5].Name);
  Assert.IsTrue(FMaxRunning <= 2, IntToStr(FMaxRunning));
  Assert.AreEqual(2, mRun.Parallel);
end;

procedure TLinterCorpusTests.RunComparesWithLastRun;
var
  mRun: TCorpusRun;
  mRatings: TArray<TCorpusRating>;
begin
  Assert.AreEqual(0, Run([]));
  Assert.IsTrue(OutputText.Contains('2 Projekte') or OutputText.Contains('2 projects'), OutputText);
  Assert.IsTrue(TCorpusRuns.Parse(TTestData.TextOrEmpty(RunFile), mRun));
  Assert.AreEqual(NativeInt(2), NativeInt(Length(mRun.Projects)));
  mRatings := SavedRatings;
  Assert.AreEqual(NativeInt(2), NativeInt(Length(mRatings)), 'zwei Stellen von unused-variable');
  Assert.AreEqual(TCorpusRatings.cOpen, mRatings[0].Verdict);
  FRule := 'empty-except';
  Assert.AreEqual(0, Run([]));
  Assert.IsTrue(OutputText.Contains('empty-except'), OutputText);
  Assert.IsTrue(OutputText.Contains('+2'), OutputText);
  Assert.IsTrue(OutputText.Contains('-2'), OutputText);
  mRatings := SavedRatings;
  Assert.AreEqual(NativeInt(4), NativeInt(Length(mRatings)), 'Bewertungen bleiben, neue kommen dazu');
end;

procedure TLinterCorpusTests.ExceptionKeepsOtherProjects;
var
  mRun: TCorpusRun;
begin
  Assert.AreEqual(Integer(TFindingsOutput.cExitFindings), RunWith(HostFailingAt('Eigen'), []));
  Assert.IsTrue(OutputText.Contains('gesperrt'), OutputText);
  Assert.IsTrue(OutputText.Contains('unused-variable'), OutputText);
  Assert.IsTrue(TCorpusRuns.Parse(TTestData.TextOrEmpty(RunFile), mRun));
  Assert.AreEqual('EInOutError: gesperrt', mRun.Projects[0].Error);
  Assert.AreEqual(1, Integer(Length(mRun.Projects[1].Findings)));
end;

procedure TLinterCorpusTests.ReportSurvivesLockedRatings;
var
  mRun: TCorpusRun;
begin
  // Ein Ordner an der Stelle der Datei: Das Schreiben scheitert wie bei einer gesperrten Datei.
  TDirectory.CreateDirectory(RatingsFile);
  Assert.AreEqual(Integer(TFindingsOutput.cExitClean), Run([]));
  Assert.IsTrue(OutputText.Contains('unused-variable'), OutputText);
  Assert.IsTrue(OutputText.Contains('Bewertungen: 0 offen'), OutputText);
  Assert.IsTrue(OutputText.Contains('Die neue Stichprobe fehlt'), OutputText);
  Assert.IsTrue(TCorpusRuns.Parse(TTestData.TextOrEmpty(RunFile), mRun), 'Ablage');
end;

procedure TLinterCorpusTests.UnreadableRatingsStay;
var
  mLock: TFileStream;
begin
  Run([]);
  TFile.WriteAllText(RatingsFile, TTestData.TextOrEmpty(RatingsFile).Replace('offen', 'falsch'));
  FRule := 'empty-except';
  mLock := TFileStream.Create(RatingsFile, fmOpenRead or fmShareExclusive);
  try
    Assert.AreEqual(Integer(TFindingsOutput.cExitClean), Run([]));
  finally
    mLock.Free;
  end;
  Assert.IsTrue(OutputText.Contains('Grund: Datei nicht lesbar'), OutputText);
  Assert.IsTrue(TTestData.TextOrEmpty(RatingsFile).Contains('falsch'), 'Bewertungen');
end;

procedure TLinterCorpusTests.SemicolonRatingsSurvive;
var
  mRated: string;
begin
  Run([]);
  mRated := TTestData.TextOrEmpty(RatingsFile).Replace('offen', 'falsch').Replace(',', ';');
  TFile.WriteAllText(RatingsFile, mRated);
  FRule := 'empty-except';
  Run([]);
  Assert.IsTrue(TTestData.TextOrEmpty(RatingsFile).StartsWith(mRated + 'empty-except;eigen/A.pas;5;offen;'),
    TTestData.TextOrEmpty(RatingsFile));
  Assert.IsTrue(OutputText.Contains('2 von 2 falsch'), OutputText);
end;

procedure TLinterCorpusTests.ExtraColumnsSurvive;
const
  cRated = 'Regel-ID,Datei,Zeile,Bewertung,Datum,Grund'#13#10 +
    'unused-variable,eigen/A.pas,5,falsch,2026-12-22,"erzeugt, nicht gepflegt"';
begin
  // Ohne Umbruch am Ende: Die neue Zeile darf nicht an der letzten Bewertung hängen.
  TFile.WriteAllText(RatingsFile, cRated);
  Run([]);
  Assert.IsTrue(TTestData.TextOrEmpty(RatingsFile).StartsWith(cRated + #13#10 +
    'unused-variable,Indy/Lib/A.pas,5,offen,'), TTestData.TextOrEmpty(RatingsFile));
end;

procedure TLinterCorpusTests.SampleKeepsEncodingOfRatings;
const
  cRated = 'Regel-ID;Datei;Zeile;Bewertung;Datum;Grund'#13#10'r;x/A.pas;5;falsch;2026-12-22;schön'#13#10;
var
  mAnsi: TFileFormat;
  mText: string;
begin
  mAnsi := TFileFormat.Create(TFileEncodingKind.Ansi1252, TLineBreakStyle.CRLF);
  TFile.WriteAllBytes(RatingsFile, TFileEncoding.Encode(cRated, mAnsi));
  FPath := 'Müll.pas';
  Run([]);
  mText := TFileEncoding.Decode(TFile.ReadAllBytes(RatingsFile), mAnsi);
  Assert.IsTrue(mAnsi.Encoding = TFileEncodingKind.Ansi1252, 'Kodierung');
  Assert.IsTrue(mText.StartsWith(cRated + 'unused-variable;eigen/Müll.pas;5;offen;'), mText);
end;

procedure TLinterCorpusTests.UnclearRatingLinesStopWriting;
var
  mRated: string;
begin
  mRated := 'Regel-ID,Datei,Zeile,Bewertung,Datum'#13#10'unused-variable,eigen/B.pas,3,falsch,2026-12-22'#13#10 +
    'unused-variable,"eigen/A.pas,5,falsch,2026-12-22'#13#10#13#10'unused-variable,eigen/C.pas,fünf,richtig,'#13#10;
  TFile.WriteAllText(RatingsFile, mRated);
  Assert.AreEqual(Integer(TFindingsOutput.cExitClean), Run([]));
  Assert.AreEqual(mRated, TTestData.TextOrEmpty(RatingsFile));
  Assert.IsTrue(OutputText.Contains('3, 5'), OutputText);
  Assert.IsTrue(OutputText.Contains('Die neue Stichprobe fehlt'), OutputText);
  Assert.IsTrue(OutputText.Contains('1 von 1 falsch'), 'lesbare Bewertungen zählen: ' + OutputText);
end;

procedure TLinterCorpusTests.UnknownVerdictIsReported;
const
  cRated = 'Regel-ID,Datei,Zeile,Bewertung,Datum'#13#10'unused-variable,eigen/A.pas,5,flasch,2026-12-22'#13#10;
begin
  TFile.WriteAllText(RatingsFile, cRated);
  Assert.AreEqual(Integer(TFindingsOutput.cExitClean), Run([]));
  Assert.IsTrue(OutputText.Contains('Zeile 2 („flasch“)'), OutputText);
  Assert.IsTrue(OutputText.Contains('Bewertungen: 2 offen'), OutputText);
  Assert.IsTrue(TTestData.TextOrEmpty(RatingsFile).StartsWith(cRated + 'unused-variable,Indy/Lib/A.pas,5,offen,'),
    TTestData.TextOrEmpty(RatingsFile));
  TFile.WriteAllText(RatingsFile, cRated.Replace('flasch', 'falsch'));
  Run([]);
  Assert.IsFalse(OutputText.Contains('Zeile 2'), OutputText);
end;

procedure TLinterCorpusTests.SecondRunIsRefused;
var
  mLock: TStream;
  mError: string;
begin
  Assert.AreEqual('', TLinterCorpus.BusyText(FList), 'vor dem ersten Lauf');
  Assert.IsTrue(TTextFiles.OpenExclusive(TPath.Combine(FFolder, TLinterCorpus.cLockFile), True, mLock, mError) =
    TTextExclusiveOpen.Opened, mError);
  try
    Assert.AreEqual(Integer(TFindingsOutput.cExitFailure), Run([]));
    Assert.IsTrue(TLinterCorpus.BusyText(FList).Contains(FFolder), TLinterCorpus.BusyText(FList));
  finally
    mLock.Free;
  end;
  Assert.AreEqual(0, Integer(Length(FChecked)), 'nichts geprüft');
  Assert.AreEqual(0, Integer(Length(FGitCalls)), 'nichts geholt');
  Assert.IsFalse(TFile.Exists(FOutput), 'kein Bericht');
  Assert.AreEqual(Integer(TFindingsOutput.cExitClean), Run([]));
  Assert.AreEqual('', TLinterCorpus.BusyText(FList), 'nach dem Lauf frei');
end;

procedure TLinterCorpusTests.RunsWithoutLockFile;
begin
  TDirectory.CreateDirectory(TPath.Combine(FFolder, TLinterCorpus.cLockFile));
  Assert.AreEqual(Integer(TFindingsOutput.cExitClean), Run([]));
  Assert.AreEqual(2, Integer(Length(FChecked)));
end;

procedure TLinterCorpusTests.FailedProjectIsNotCompared;
begin
  RunWith(HostWithOwnRule, []);
  Assert.AreEqual(Integer(TFindingsOutput.cExitFindings), RunWith(HostFailingAt('Eigen'), []));
  Assert.IsTrue(OutputText.Contains('Wegfall: 0'), OutputText);
  Assert.IsTrue(OutputText.Contains('Nicht verglichen'), OutputText);
  Assert.AreEqual(Integer(TFindingsOutput.cExitClean), RunWith(HostWithOwnRule, []));
  Assert.IsTrue(OutputText.Contains('Neu in diesem Lauf: 0 Regeln'), OutputText);
  Assert.IsFalse(OutputText.Contains('Nicht verglichen'), 'mit dem letzten guten Stand: ' + OutputText);
  Assert.IsTrue(OutputText.Contains('Mit einem älteren Lauf verglichen'), OutputText);
  RunWith(HostWithOwnRule, []);
  Assert.IsFalse(OutputText.Contains('Mit einem älteren Lauf verglichen'), OutputText);
end;

procedure TLinterCorpusTests.ReportNamesMissingIndex;
begin
  RunWith(HostWithoutIndex, []);
  Assert.IsTrue(OutputText.Contains('ohne Symbolindex'), OutputText);
  Run([]);
  Assert.IsFalse(OutputText.Contains('ohne Symbolindex'), OutputText);
end;

procedure TLinterCorpusTests.FailedReportKeepsLastRun;
var
  mBefore: string;
begin
  Run([]);
  mBefore := TTestData.TextOrEmpty(RunFile);
  FRule := 'empty-except';
  TFile.Delete(FOutput);
  TDirectory.CreateDirectory(FOutput);
  Assert.AreEqual(Integer(TFindingsOutput.cExitFailure), Run([]));
  Assert.AreEqual(mBefore, TTestData.TextOrEmpty(RunFile));
end;

procedure TLinterCorpusTests.ReportSurvivesLockedRunFile;
begin
  TDirectory.CreateDirectory(RunFile);
  Assert.AreEqual(Integer(TFindingsOutput.cExitFailure), Run([]));
  Assert.IsTrue(OutputText.Contains('unused-variable'), OutputText);
end;

procedure TLinterCorpusTests.BadInputGivesFailure;
begin
  TFile.WriteAllText(FList, '{"projects": [{"name": "x"}]}');
  Assert.AreEqual(Integer(TFindingsOutput.cExitFailure), Run([]));
  TFile.WriteAllText(FList, cList);
  Assert.AreEqual(Integer(TFindingsOutput.cExitFailure), Run(['--compare', TPath.Combine(FFolder, 'fehlt.json')]));
end;

procedure TLinterCorpusTests.CommandLineKnowsRunCorpus;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--run-corpus', 'korpus.json', '--compare', 'alt.run.json']);
  Assert.AreEqual('korpus.json', mOptions.RunCorpusFile);
  Assert.AreEqual('alt.run.json', mOptions.CompareFile);
  Assert.AreEqual('run-corpus', mOptions.RunCommand);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
end;

initialization
  TDUnitX.RegisterTestFixture(TLinterCorpusTests);

end.
