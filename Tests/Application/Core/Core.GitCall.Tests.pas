unit Core.GitCall.Tests;

// Tests des gemeinsamen Zugangs zu git (TGitCalls, TToolResult) über einen gefälschten Prozessläufer: feste Optionen
// vor jedem Befehl, Ordner und Zeitlimit, Exit-Code und Grund als Ergebnis (der Aufrufer entscheidet, welcher Code
// Erfolg heißt), fehlendes Programm, Zeitlimit, Abbruch und zu viel Ausgabe, Quelltexte in Windows-1252, Zeilen nur an
// LF getrennt und der Aufruf für Unterschiede mit festen Vorsätzen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TGitCallTests = class
  public
    /// <summary>Vor jedem Befehl stehen dieselben Optionen; Ordner, Programm und Zeitlimit kommen an.</summary>
    [Test]
    procedure RunsWithFixedOptions;
    /// <summary>Ein anderes Programm bekommt nur seine eigenen Argumente.</summary>
    [Test]
    procedure RunToolAddsNothing;
    /// <summary>Exit-Code 1 ist kein Erfolg, außer der Aufrufer nennt ihn; die Ausgabe bleibt erhalten.</summary>
    [Test]
    procedure CallerDecidesAboutTheExitCode;
    /// <summary>Ein Fehler liefert die Meldung aus stderr, ohne sie den Grund: nicht gefunden, Zeitlimit, Abbruch, zu
    /// viel Ausgabe.</summary>
    [Test]
    procedure ReportsTheReason;
    /// <summary>Ein Prozess, der nicht von selbst endete, hat keinen Exit-Code, auch keinen von 0.</summary>
    [Test]
    procedure UnfinishedRunHasNoExitCode;
    /// <summary>Nach dem Abbruch startet kein git mehr.</summary>
    [Test]
    procedure CancelledCallStartsNothing;
    /// <summary>Quelltexte in Windows-1252 und UTF-8 behalten ihre Umlaute; ein BOM fällt weg.</summary>
    [Test]
    procedure ReadsAnsiSources;
    /// <summary>Zeilen trennt nur LF; das CR davor fällt weg, eines mitten in der Zeile bleibt.</summary>
    [Test]
    procedure SplitsLinesAtLineFeed;
    /// <summary>„git diff“ zum Lesen läuft ohne externes Programm, ohne Farben und mit den Vorsätzen a/ und
    /// b/.</summary>
    [Test]
    procedure PatchHasFixedPrefixes;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Tests.FakeGit,
  Atlas.Tests.Files,
  Core.GitCall;

const
  cFixed = '--no-optional-locks -c core.quotepath=off -c color.ui=false -c log.showSignature=false ' +
    '-c i18n.logOutputEncoding=UTF-8 ';

type
  /// <summary>Prozessläufer, der den letzten Aufruf festhält und immer Answer liefert.</summary>
  TFakeRunner = class(TInterfacedObject, IAtlasVcsRunner)
  strict private
    FCall: string;
    FCount: Integer;
    FAnswer: TAtlasVcsRunResult;
  public
    function Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult;
    /// <summary>„Ordner|Zeitlimit|Programm Argumente“ des letzten Aufrufs.</summary>
    property Call: string read FCall;
    /// <summary>Zahl der Aufrufe.</summary>
    property Count: Integer read FCount;
    /// <summary>Antwort auf jeden Aufruf.</summary>
    property Answer: TAtlasVcsRunResult read FAnswer write FAnswer;
  end;

function TFakeRunner.Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
  ATimeoutMs: Cardinal): TAtlasVcsRunResult;
begin
  Inc(FCount);
  FCall := Format('%s|%d|%s %s', [AWorkingDir, Integer(ATimeoutMs), AExecutable, string.Join(' ', AArguments)]);
  Result := FAnswer;
end;

/// <summary>Voller Name des Programms, das Finished ausgeführt hat.</summary>
function GitName: string;
begin
  Result := TTestData.Native('C:\Git\git');
end;

/// <summary>Ergebnis eines Laufs von GitName mit zwei Minuten Zeitlimit und der Meldung AErrorText.</summary>
function Finished(AOutcome: TAtlasVcsOutcome; AExitCode: Integer; const AErrorText: string = ''): TToolResult;
var
  mRun: TAtlasVcsRunResult;
begin
  mRun := TAtlasVcsRunResult.Make(AOutcome, AExitCode, TEncoding.UTF8.GetBytes('Ausgabe'));
  mRun.ErrorText := AErrorText;
  Result := TToolResult.From(mRun, GitName, 120000);
end;

procedure TGitCallTests.RunsWithFixedOptions;
var
  mFake: TFakeRunner;
  mRunner: IAtlasVcsRunner;
  mText: string;
begin
  mFake := TFakeRunner.Create;
  mRunner := mFake;
  mFake.Answer := TAtlasVcsRunResult.Make(TAtlasVcsOutcome.Ok, 0, TEncoding.UTF8.GetBytes('eins'#10));
  Assert.IsTrue(TGitCalls.New(mRunner, 'git', 5000, nil)('/repo', ['diff', '--name-only']).Ok(mText));
  Assert.AreEqual('eins'#10, mText);
  Assert.AreEqual('/repo|5000|git ' + cFixed + 'diff --name-only', mFake.Call);
end;

procedure TGitCallTests.RunToolAddsNothing;
var
  mFake: TFakeRunner;
  mRunner: IAtlasVcsRunner;
begin
  mFake := TFakeRunner.Create;
  mRunner := mFake;
  mFake.Answer := TAtlasVcsRunResult.Make(TAtlasVcsOutcome.Ok, 0, nil);
  Assert.IsTrue(TGitCalls.RunTool(mRunner, 'svn', '/kopie', ['info'], 7000).Ok);
  Assert.AreEqual('/kopie|7000|svn info', mFake.Call);
end;

procedure TGitCallTests.CallerDecidesAboutTheExitCode;
var
  mResult: TToolResult;
  mText: string;
begin
  mResult := TFakeGit.Ended(1, 'tree1'#10'Src/A.pas'#10);
  Assert.IsFalse(mResult.Ok, 'ohne Angabe gilt nur 0');
  Assert.AreEqual(1, mResult.ExitCode);
  Assert.IsTrue(mResult.EndedWith([0, 1], mText), 'der Aufrufer lässt 1 zu');
  Assert.AreEqual('tree1'#10'Src/A.pas'#10, mText);
  mResult := TFakeGit.Ended(TGitCalls.cFatal, 'fatal: kaputt'#10);
  Assert.IsFalse(mResult.EndedWith([0, 1], mText), '128 bleibt ein Fehler');
  Assert.AreEqual('Exit-Code 128: fatal: kaputt', mText);
end;

procedure TGitCallTests.ReportsTheReason;
var
  mRun: TAtlasVcsRunResult;
  mText: string;
begin
  // Der Exit-Code steht auch vor stderr: Die letzte Zeile kann eine bloße Fortschrittsmeldung sein.
  Assert.IsFalse(Finished(TAtlasVcsOutcome.Ok, 137, 'Symbolindex: 2 Units'#10).Ok(mText), 'getötet');
  Assert.AreEqual('Exit-Code 137: Symbolindex: 2 Units', mText);
  Assert.IsFalse(Finished(TAtlasVcsOutcome.Ok, 137).Ok(mText), 'getötet, ohne Meldung');
  Assert.AreEqual('Exit-Code 137', mText);
  Assert.AreEqual('', Finished(TAtlasVcsOutcome.Ok, 0, 'warning: egal'#10).Reason, 'gelungen');
  Assert.IsFalse(Finished(TAtlasVcsOutcome.Failed, -1).Ok(mText), 'nicht gestartet, ohne Meldung');
  Assert.AreEqual(GitName + ' ließ sich nicht starten', mText);
  Assert.IsFalse(Finished(TAtlasVcsOutcome.ToolMissing, -1).Ok(mText), 'fehlt');
  Assert.AreEqual(GitName + ' nicht gefunden', mText);
  Assert.IsFalse(Finished(TAtlasVcsOutcome.TimedOut, -1).Ok(mText), 'Zeitlimit');
  Assert.AreEqual('git lief länger als 120 Sekunden und wurde beendet', mText);
  Assert.IsFalse(Finished(TAtlasVcsOutcome.Cancelled, -1).Ok(mText), 'abgebrochen');
  Assert.AreEqual('git wurde abgebrochen', mText);
  mRun := TAtlasVcsRunResult.Make(TAtlasVcsOutcome.Failed, -1, nil);
  mRun.OutputTooLarge := True;
  Assert.IsFalse(TToolResult.From(mRun, 'git', 0).Ok(mText), 'zu viel Ausgabe');
  Assert.AreEqual('git gab zu viel aus und wurde beendet', mText);
end;

procedure TGitCallTests.UnfinishedRunHasNoExitCode;
var
  mText: string;
begin
  Assert.AreEqual(TToolResult.cNoExitCode, Finished(TAtlasVcsOutcome.TimedOut, 0).ExitCode);
  Assert.IsFalse(Finished(TAtlasVcsOutcome.TimedOut, 0).EndedWith([0, TToolResult.cNoExitCode], mText));
  Assert.AreEqual(0, Finished(TAtlasVcsOutcome.Ok, 0).ExitCode);
end;

procedure TGitCallTests.CancelledCallStartsNothing;
var
  mFake: TFakeRunner;
  mRunner: IAtlasVcsRunner;
  mCancel: Boolean;
  mCall: TGitCall;
begin
  mFake := TFakeRunner.Create;
  mRunner := mFake;
  mFake.Answer := TAtlasVcsRunResult.Make(TAtlasVcsOutcome.Ok, 0, nil);
  mCancel := False;
  mCall := TGitCalls.New(mRunner, 'git', 5000,
    function: Boolean
    begin
      Result := mCancel;
    end);
  Assert.IsTrue(mCall('/repo', ['version']).Ok);
  mCancel := True;
  Assert.IsTrue(mCall('/repo', ['version']).Outcome = TAtlasVcsOutcome.Cancelled);
  Assert.AreEqual(1, mFake.Count);
end;

procedure TGitCallTests.ReadsAnsiSources;
var
  mRun: TAtlasVcsRunResult;
begin
  // „Größe“ in Windows-1252, danach „Maß“ in UTF-8.
  mRun := TAtlasVcsRunResult.Make(TAtlasVcsOutcome.Ok, 0, TBytes.Create($47, $72, $F6, $DF, $65, $0A, $4D, $61, $C3,
    $9F));
  Assert.AreEqual('Größe'#10'Maß', TToolResult.From(mRun, 'git', 0).Text);
  mRun.Output := TBytes.Create($EF, $BB, $BF, Ord('u'), $0A, $E4, $0A);
  Assert.AreEqual('u'#10#$00E4#10, TToolResult.From(mRun, 'git', 0).Text);
end;

procedure TGitCallTests.SplitsLinesAtLineFeed;
begin
  Assert.AreEqual('a|b'#13'c|', string.Join('|', TFakeGit.Ended(0, 'a'#13#10'b'#13'c'#10).Lines));
end;

procedure TGitCallTests.PatchHasFixedPrefixes;
var
  mCall: string;
begin
  TGitCalls.Patch(
    function(const AFolder: string; const AArgs: TArray<string>): TToolResult
    begin
      mCall := AFolder + '|' + string.Join(' ', AArgs);
      Result := TFakeGit.Ended(0, '');
    end, '/repo', ['-U0', 'HEAD']);
  Assert.AreEqual('/repo|diff --no-ext-diff --no-color --src-prefix=a/ --dst-prefix=b/ -U0 HEAD', mCall);
end;

initialization
  TDUnitX.RegisterTestFixture(TGitCallTests);

end.
