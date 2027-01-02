unit Core.ChangesCheck.Tests;

// Läufe der Prüfung der Änderungen (#2585) unter ihrer Kennung: weiterführen, begrenzen, ablaufen lassen, Fehler als
// Antwort; dazu eine SVN-Arbeitskopie mit nachgestelltem svn. git ist nur dort echt, wo CommitAll steht; fehlt es,
// enden diese Tests ohne Prüfung.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Checks.Contract.Changes,
  Atlas.Common.Process.Contract,
  Atlas.Tests.ChangesCheckBench,
  Atlas.VersionControl.Repository.Contract,
  Core.ChangesCheck,
  Core.ChangesCheck.Run;

type
  [TestFixture]
  TCoreChangesCheckTests = class
  private
    FBench: TChangesCheckBench;
    /// <summary>Zeit der Läufe in Millisekunden.</summary>
    FTicks: UInt64;
    /// <summary>Echter Fund von svn vor dem Test.</summary>
    FSvn: TAtlasVcsToolLocation;
    /// <summary>Prüfung mit den Diensten AServices und der Zeit des Tests.</summary>
    function NewCheck(const AServices: TChangesCheckServices): TCoreChangesCheck;
    /// <summary>Dienste, deren git bzw. svn AProcess ist, mit den Antworten AStatus von "svn status" und ABase von
    /// "svn cat".</summary>
    function ServicesWith(const AProcess: IProcessRunner; const AStatus: string = ''; const ABase: string = ''):
      TChangesCheckServices;
    /// <summary>Anfrage nach der Scheibe ab AFrom des Laufs ARun, ein Schritt je Scheibe.</summary>
    function Next(const ARun: string; AFrom: Integer): TChangesCheckRequest;
    /// <summary>Beginnt mit ACheck einen Lauf und führt ihn fort, bis die Dateien feststehen; ASlices: Scheiben
    /// dafür.</summary>
    function Loaded(ACheck: TCoreChangesCheck; out ASlices: Integer): TChangesCheckAnswer;
    /// <summary>Arbeitskopie mit zwei geänderten Units; False ohne git.</summary>
    function TwoChanges: Boolean;
    /// <summary>Fehler der Antwort auf eine neue Prüfung mit AServices.</summary>
    function ErrorOf(const AServices: TChangesCheckServices): TChangesCheckError;
    /// <summary>Fragt ARequest wie das Plugin bis zum Ende oder zu einem Fehler; die letzte Antwort mit allen
    /// Dateien.</summary>
    function Finished(ACheck: TCoreChangesCheck; const ARequest: TChangesCheckRequest): TChangesCheckAnswer;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SlicesContinueUnderTheRunId;
    /// <summary>Auch das Ermitteln der Dateien hält die Zeitgrenze ein: In einer großen Arbeitskopie überschritte die
    /// erste Antwort sonst das Zeitlimit der Anfrage, und der Lauf käme nie zustande.</summary>
    [Test]
    procedure FilesAreFoundInSlices;
    /// <summary>Nach der letzten Scheibe ist der Lauf weg.</summary>
    [Test]
    procedure FinishedRunIsReleased;
    [Test]
    procedure UnknownRunIsExpired;
    [Test]
    procedure IdleRunExpires;
    [Test]
    procedure OldestRunMakesRoom;
    /// <summary>Ein abgebrochener Lauf wird auf Wunsch freigegeben; die Kennung danach ist unbekannt (#4346).
    /// </summary>
    [Test]
    procedure ReleasedRunIsGone;
    [Test]
    procedure NewRunReplacesTheOneItNames;
    /// <summary>Während der Index lädt, schweigen Regeln: keine Antwort, der Lauf bleibt.</summary>
    [Test]
    procedure LoadingIndexKeepsTheRun;
    [Test]
    procedure CancelledSliceKeepsTheRun;
    /// <summary>Die Kennung eines Laufs, der gleich zu Beginn scheitert oder abgebrochen wird, kennt niemand: Er nimmt
    /// keinem anderen den Platz.</summary>
    [Test]
    procedure FailedStartLeavesNoRun;
    [Test]
    procedure FailuresAreAnswers;
    [Test]
    procedure UnreadableBaselineFails;
    /// <summary>SVN vergleicht mit BASE; auch der Text im Editor.</summary>
    [Test]
    procedure SvnComparesWithBase;
    /// <summary>svn status nennt einen neuen Ordner nur als Ganzes.</summary>
    [Test]
    procedure SvnChecksTheFilesOfNewFolders;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Findings.Baseline,
  Atlas.Common.Hotspots.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.VersionControl.Repository.TestSupport,
  Atlas.Tests.CancelAfter,
  Atlas.VersionControl.Repository.Tools,
  Core.VersionControlChanges,
  Core.ChangesCheck.Load,
  Shell.Composition.Platform;

type
  /// <summary>git (IAtlasVcsRunner) bzw. svn (IProcessRunner) mit einer festen Antwort je Teil der Befehlszeile;
  /// sonst ohne Ausgabe.</summary>
  TFixedProcess = class(TInterfacedObject, IProcessRunner, IAtlasVcsRunner)
  private
    FParts: TArray<string>;
    FAnswers: TArray<TArray<string>>;
    FExitCode: Integer;
    FMissing: Boolean;
    /// <summary>Antwort auf die Befehlszeile ACommand; nil ohne.</summary>
    function AnswerTo(const ACommand: string): TArray<string>;
  public
    /// <summary>Jeder Lauf endet mit AExitCode; AMissing: das Programm startet nicht.</summary>
    constructor Create(AExitCode: Integer = 0; AMissing: Boolean = False);
    /// <summary>Zeilen ALines für Befehlszeilen, die APart enthalten.</summary>
    procedure Answer(const APart: string; const ALines: TArray<string>);
    /// <inheritdoc/>
    function Run(const ARequest: TProcessRequest; const AOnLine: TProcessLineEvent): Integer; overload;
    /// <inheritdoc/>
    function Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult; overload;
    /// <inheritdoc/>
    procedure Cancel;
  end;

const
  /// <summary>Endlosrekursion (Fehler) in Zeile 4.</summary>
  cRecursion = 'interface'#10'implementation'#10'procedure P;'#10'begin'#10'  P;'#10'end;'#10'end.'#10;

{ TFixedProcess }

constructor TFixedProcess.Create(AExitCode: Integer; AMissing: Boolean);
begin
  inherited Create;
  FExitCode := AExitCode;
  FMissing := AMissing;
end;

procedure TFixedProcess.Answer(const APart: string; const ALines: TArray<string>);
begin
  FParts := FParts + [APart];
  SetLength(FAnswers, Length(FParts));
  FAnswers[High(FAnswers)] := ALines;
end;

function TFixedProcess.AnswerTo(const ACommand: string): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := High(FParts) downto 0 do
  begin
    if ACommand.Contains(FParts[mIndex]) then
    begin
      Result := FAnswers[mIndex];
    end;
  end;
end;

function TFixedProcess.Run(const ARequest: TProcessRequest; const AOnLine: TProcessLineEvent): Integer;
var
  mLine: string;
begin
  if FMissing then
  begin
    raise EProcessError.Create('nicht gefunden');
  end;
  Result := FExitCode;
  for mLine in AnswerTo(string.Join(' ', ARequest.Arguments)) do
  begin
    AOnLine(mLine);
  end;
end;

function TFixedProcess.Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
  ATimeoutMs: Cardinal): TAtlasVcsRunResult;
begin
  if FMissing then
  begin
    Exit(TAtlasVcsRunResult.Make(TAtlasVcsOutcome.ToolMissing, -1, nil));
  end;
  Result := TAtlasVcsRunResult.Make(TAtlasVcsOutcome.Ok, FExitCode,
    TEncoding.UTF8.GetBytes(string.Join(#10, AnswerTo(string.Join(' ', AArguments)))));
end;

procedure TFixedProcess.Cancel;
begin
end;

{ TCoreChangesCheckTests }

procedure TCoreChangesCheckTests.SetUp;
begin
  FBench := TChangesCheckBench.Create;
  FTicks := 1000;
  FSvn := TAtlasVcsTools.Where(TAtlasVcsKind.Svn);
end;

procedure TCoreChangesCheckTests.TearDown;
begin
  TAtlasVcsTools.Remember(TAtlasVcsKind.Svn, FSvn);
  FSvn := TAtlasVcsToolLocation.Empty;
  FreeAndNil(FBench);
end;

function TCoreChangesCheckTests.NewCheck(const AServices: TChangesCheckServices): TCoreChangesCheck;
begin
  Result := TCoreChangesCheck.Create(AServices,
    function: UInt64
    begin
      Result := FTicks;
    end);
end;

function TCoreChangesCheckTests.ServicesWith(const AProcess: IProcessRunner;
  const AStatus, ABase: string): TChangesCheckServices;
begin
  Result := FBench.Services;
  Result.Vcs :=
    function(const ACancelled: TFunc<Boolean>): TCoreVcsAccess
    var
      mRunner: TVcsPartRunner;
    begin
      mRunner := TVcsPartRunner.Create;
      Result := TShellPlatformAdapters.VcsAccess(nil);
      Result.Process := AProcess;
      Result.Runner := mRunner;
      mRunner.Answer('status', AStatus);
      mRunner.Answer('cat', ABase);
      // Ohne Status von svn geht es um git.
      if AStatus = '' then
      begin
        Result.Runner := AProcess as IAtlasVcsRunner;
      end;
    end;
end;

function TCoreChangesCheckTests.Next(const ARun: string; AFrom: Integer): TChangesCheckRequest;
begin
  Result := FBench.Request;
  Result.Run := ARun;
  Result.From := AFrom;
  Result.BudgetMs := 0;
end;

function TCoreChangesCheckTests.Loaded(ACheck: TCoreChangesCheck; out ASlices: Integer): TChangesCheckAnswer;
begin
  ASlices := 0;
  Result := Default(TChangesCheckAnswer);
  repeat
    Result := ACheck.Check(Next(Result.Run, Result.Next), nil);
    Inc(ASlices);
    Assert.AreEqual(Ord(TChangesCheckError.None), Ord(Result.Error), Result.Message);
    Assert.AreEqual(ASlices, Result.Next, 'jede Scheibe zählt eins');
    Assert.AreEqual(0, Integer(Length(Result.Files)));
  until Result.Done or (Result.Total > 0);
end;

function TCoreChangesCheckTests.TwoChanges: Boolean;
begin
  FBench.WriteFile('A.pas', 'unit A;'#10 + cRecursion);
  FBench.WriteFile('B.pas', 'unit B;'#10 + cRecursion);
  Result := FBench.CommitAll;
  FBench.WriteFile('A.pas', '// neu'#10'unit A;'#10 + cRecursion);
  FBench.WriteFile('B.pas', '// neu'#10'unit B;'#10 + cRecursion);
end;

function TCoreChangesCheckTests.ErrorOf(const AServices: TChangesCheckServices): TChangesCheckError;
var
  mCheck: TCoreChangesCheck;
  mAnswer: TChangesCheckAnswer;
begin
  mCheck := NewCheck(AServices);
  try
    mAnswer := Finished(mCheck, FBench.Request);
    Assert.AreEqual(mAnswer.Error <> TChangesCheckError.None, mAnswer.Message <> '', mAnswer.Message);
    Result := mAnswer.Error;
  finally
    mCheck.Free;
  end;
end;

function TCoreChangesCheckTests.Finished(ACheck: TCoreChangesCheck;
  const ARequest: TChangesCheckRequest): TChangesCheckAnswer;
var
  mRequest: TChangesCheckRequest;
  mFiles: TArray<TChangesCheckFile>;
begin
  mRequest := ARequest;
  repeat
    Result := ACheck.Check(mRequest, nil);
    mFiles := mFiles + Result.Files;
    mRequest.Run := Result.Run;
    mRequest.From := Result.Next;
  until Result.Done or (Result.Error <> TChangesCheckError.None);
  Result.Files := mFiles;
end;

procedure TCoreChangesCheckTests.SlicesContinueUnderTheRunId;
var
  mCheck: TCoreChangesCheck;
  mLoaded, mFirst, mSecond: TChangesCheckAnswer;
  mSlices: Integer;
begin
  if not TwoChanges then
  begin
    Exit;
  end;
  mCheck := NewCheck(FBench.Services);
  try
    mLoaded := Loaded(mCheck, mSlices);
    Assert.AreEqual(2, mLoaded.Total);
    mFirst := mCheck.Check(Next(mLoaded.Run, mLoaded.Next), nil);
    Assert.AreEqual(Ord(TChangesCheckError.None), Ord(mFirst.Error), mFirst.Message);
    Assert.AreEqual(mLoaded.Run, mFirst.Run);
    Assert.AreEqual(2, mFirst.Total);
    Assert.AreEqual(mLoaded.Next, mFirst.From);
    Assert.AreEqual(mLoaded.Next + 1, mFirst.Next);
    Assert.IsFalse(mFirst.Done);
    mSecond := mCheck.Check(Next(mFirst.Run, mFirst.Next), nil);
    Assert.AreEqual(mFirst.Run, mSecond.Run);
    Assert.AreEqual(mFirst.Next, mSecond.From);
    Assert.AreEqual(mFirst.Next + 1, mSecond.Next);
    Assert.IsTrue(mSecond.Done);
    Assert.AreEqual(FBench.CommandLine, FBench.Findings(mFirst.Files + mSecond.Files));
  finally
    mCheck.Free;
  end;
end;

procedure TCoreChangesCheckTests.FilesAreFoundInSlices;
var
  mCheck: TCoreChangesCheck;
  mAnswer: TChangesCheckAnswer;
  mSlices: Integer;
begin
  if not TwoChanges then
  begin
    Exit;
  end;
  mCheck := NewCheck(FBench.Services);
  try
    mAnswer := mCheck.Check(Next('', 0), nil);
    Assert.AreEqual(0, mAnswer.Total, 'die Dateien stehen noch nicht fest');
    Assert.IsFalse(mAnswer.Done);
    Assert.AreNotEqual('', mAnswer.Run);
    Loaded(mCheck, mSlices);
    // Änderungen, Quelltexte, Packages, Suche und je Datei ihr Text.
    Assert.IsTrue(mSlices >= 6, IntToStr(mSlices));
  finally
    mCheck.Free;
  end;
end;

procedure TCoreChangesCheckTests.FinishedRunIsReleased;
var
  mCheck: TCoreChangesCheck;
  mAnswer: TChangesCheckAnswer;
begin
  if not TwoChanges then
  begin
    Exit;
  end;
  mCheck := NewCheck(FBench.Services);
  try
    mAnswer := Finished(mCheck, FBench.Request);
    Assert.IsTrue(mAnswer.Done);
    Assert.AreEqual(Ord(TChangesCheckError.Expired), Ord(mCheck.Check(Next(mAnswer.Run, 1), nil).Error));
  finally
    mCheck.Free;
  end;
end;

procedure TCoreChangesCheckTests.UnknownRunIsExpired;
var
  mCheck: TCoreChangesCheck;
  mAnswer: TChangesCheckAnswer;
begin
  mCheck := NewCheck(FBench.Services);
  try
    mAnswer := mCheck.Check(Next('gibt-es-nicht', 1), nil);
    Assert.AreEqual(Ord(TChangesCheckError.Expired), Ord(mAnswer.Error));
    Assert.AreNotEqual('', mAnswer.Message);
    Assert.AreEqual(Ord(TChangesCheckError.Expired), Ord(mCheck.Check(Next('', 1), nil).Error));
  finally
    mCheck.Free;
  end;
end;

procedure TCoreChangesCheckTests.IdleRunExpires;
var
  mCheck: TCoreChangesCheck;
  mRun: string;
begin
  if not TwoChanges then
  begin
    Exit;
  end;
  mCheck := NewCheck(FBench.Services);
  try
    mRun := mCheck.Check(Next('', 0), nil).Run;
    FTicks := FTicks + TCoreChangesCheck.cIdleMs;
    // Jede Scheibe zählt als Nutzung.
    Assert.AreEqual(Ord(TChangesCheckError.None), Ord(mCheck.Check(Next(mRun, 1), nil).Error));
    mRun := mCheck.Check(Next('', 0), nil).Run;
    FTicks := FTicks + TCoreChangesCheck.cIdleMs + 1;
    Assert.AreEqual(Ord(TChangesCheckError.Expired), Ord(mCheck.Check(Next(mRun, 1), nil).Error));
  finally
    mCheck.Free;
  end;
end;

procedure TCoreChangesCheckTests.ReleasedRunIsGone;
var
  mCheck: TCoreChangesCheck;
  mRequest: TChangesCheckRequest;
  mAnswer: TChangesCheckAnswer;
begin
  if not TwoChanges then
  begin
    Exit;
  end;
  mCheck := NewCheck(FBench.Services);
  try
    mRequest := Next(mCheck.Check(Next('', 0), nil).Run, 0);
    mRequest.Release := True;
    mAnswer := mCheck.Check(mRequest, nil);
    Assert.AreEqual(Ord(TChangesCheckError.None), Ord(mAnswer.Error));
    Assert.IsTrue(mAnswer.Done, 'fertig');
    Assert.AreEqual(0, Integer(Length(mAnswer.Files)), 'nichts geprüft');
    Assert.AreEqual(Ord(TChangesCheckError.Expired), Ord(mCheck.Check(Next(mRequest.Run, 1), nil).Error));
  finally
    mCheck.Free;
  end;
end;

procedure TCoreChangesCheckTests.OldestRunMakesRoom;
var
  mCheck: TCoreChangesCheck;
  mFirst, mSecond, mThird: string;
begin
  if not TwoChanges then
  begin
    Exit;
  end;
  mCheck := NewCheck(FBench.Services);
  try
    mFirst := mCheck.Check(Next('', 0), nil).Run;
    mSecond := mCheck.Check(Next('', 0), nil).Run;
    mThird := mCheck.Check(Next('', 0), nil).Run;
    Assert.AreEqual(Ord(TChangesCheckError.Expired), Ord(mCheck.Check(Next(mFirst, 1), nil).Error));
    Assert.AreEqual(Ord(TChangesCheckError.None), Ord(mCheck.Check(Next(mSecond, 1), nil).Error));
    Assert.AreEqual(Ord(TChangesCheckError.None), Ord(mCheck.Check(Next(mThird, 1), nil).Error));
  finally
    mCheck.Free;
  end;
end;

procedure TCoreChangesCheckTests.NewRunReplacesTheOneItNames;
var
  mCheck: TCoreChangesCheck;
  mFirst, mSecond: string;
begin
  if not TwoChanges then
  begin
    Exit;
  end;
  mCheck := NewCheck(FBench.Services);
  try
    mFirst := mCheck.Check(Next('', 0), nil).Run;
    mSecond := mCheck.Check(Next(mFirst, 0), nil).Run;
    Assert.AreNotEqual(mFirst, mSecond);
    Assert.AreEqual(Ord(TChangesCheckError.Expired), Ord(mCheck.Check(Next(mFirst, 1), nil).Error));
    Assert.AreEqual(Ord(TChangesCheckError.None), Ord(mCheck.Check(Next(mSecond, 1), nil).Error));
  finally
    mCheck.Free;
  end;
end;

procedure TCoreChangesCheckTests.LoadingIndexKeepsTheRun;
var
  mCheck: TCoreChangesCheck;
  mAnswer: TChangesCheckAnswer;
begin
  if not TwoChanges then
  begin
    Exit;
  end;
  mCheck := NewCheck(FBench.Services);
  try
    FBench.Pending := True;
    mAnswer := mCheck.Check(Next('', 0), nil);
    Assert.AreEqual(Ord(TChangesCheckError.IndexLoading), Ord(mAnswer.Error));
    Assert.AreNotEqual('', mAnswer.Message);
    FBench.Pending := False;
    mAnswer := mCheck.Check(Next('', 0), nil);
    FBench.Pending := True;
    Assert.AreEqual(Ord(TChangesCheckError.IndexLoading), Ord(mCheck.Check(Next(mAnswer.Run, 1), nil).Error));
    FBench.Pending := False;
    Assert.AreEqual(Ord(TChangesCheckError.None), Ord(mCheck.Check(Next(mAnswer.Run, 1), nil).Error));
  finally
    mCheck.Free;
  end;
end;

procedure TCoreChangesCheckTests.CancelledSliceKeepsTheRun;
var
  mCheck: TCoreChangesCheck;
  mRun: string;
  mToken: IJsonRpcCancellationToken;
begin
  if not TwoChanges then
  begin
    Exit;
  end;
  mToken := TCancelAfter.Create(0);
  mCheck := NewCheck(FBench.Services);
  try
    mRun := mCheck.Check(Next('', 0), nil).Run;
    Assert.WillRaise(
      procedure
      begin
        mCheck.Check(Next(mRun, 1), mToken);
      end, EJsonRpcRequestCancelled);
    Assert.AreEqual(Ord(TChangesCheckError.None), Ord(mCheck.Check(Next(mRun, 1), nil).Error));
  finally
    mCheck.Free;
  end;
end;

procedure TCoreChangesCheckTests.FailedStartLeavesNoRun;
var
  mCheck: TCoreChangesCheck;
  mServices: TChangesCheckServices;
  mVcs: TChangesCheckVcs;
  mFail: Boolean;
  mRun: string;
  mToken: IJsonRpcCancellationToken;
  mIndex: Integer;
begin
  if not TwoChanges then
  begin
    Exit;
  end;
  mServices := FBench.Services;
  mVcs := mServices.Vcs;
  mFail := False;
  mServices.Vcs :=
    function(const ACancelled: TFunc<Boolean>): TCoreVcsAccess
    begin
      if mFail then
      begin
        raise EVcsChanges.Create('git ist weg');
      end;
      Result := mVcs(ACancelled);
    end;
  mCheck := NewCheck(mServices);
  try
    mRun := mCheck.Check(Next('', 0), nil).Run;
    mFail := True;
    for mIndex := 1 to TCoreChangesCheck.cMaxRuns do
    begin
      Assert.AreEqual(Ord(TChangesCheckError.Failed), Ord(mCheck.Check(Next('', 0), nil).Error));
      mToken := TCancelAfter.Create(0);
      Assert.WillRaise(
        procedure
        begin
          mCheck.Check(Next('', 0), mToken);
        end, EJsonRpcRequestCancelled);
    end;
    Assert.AreEqual(Ord(TChangesCheckError.None), Ord(mCheck.Check(Next(mRun, 1), nil).Error));
  finally
    mCheck.Free;
  end;
end;

procedure TCoreChangesCheckTests.FailuresAreAnswers;
var
  mMissing, mFailing: IProcessRunner;
begin
  Assert.AreEqual(Ord(TChangesCheckError.NoWorkingCopy), Ord(ErrorOf(FBench.Services)), 'ohne Arbeitskopie');
  ForceDirectories(FBench.Path('.git'));
  mMissing := TFixedProcess.Create(0, True);
  Assert.AreEqual(Ord(TChangesCheckError.ToolMissing), Ord(ErrorOf(ServicesWith(mMissing))), 'git startet nicht');
  mFailing := TFixedProcess.Create(128);
  Assert.AreEqual(Ord(TChangesCheckError.Failed), Ord(ErrorOf(ServicesWith(mFailing))), 'git scheitert');
end;

procedure TCoreChangesCheckTests.UnreadableBaselineFails;
var
  mGit: TFixedProcess;
  mProcess: IProcessRunner;
begin
  ForceDirectories(FBench.Path('.git'));
  FBench.WriteFile(cBaselineFileName, '{"entries": ');
  mGit := TFixedProcess.Create;
  mProcess := mGit;
  mGit.Answer('rev-parse', [FBench.Folder]);
  Assert.AreEqual(Ord(TChangesCheckError.Failed), Ord(ErrorOf(ServicesWith(mProcess))));
end;

procedure TCoreChangesCheckTests.SvnComparesWithBase;
const
  cStatus = '<?xml version="1.0" encoding="UTF-8"?><status><target path=".">' +
    '<entry path="A.pas"><wc-status item="modified" props="none"/></entry>' +
    '<entry path="Neu.pas"><wc-status item="unversioned" props="none"/></entry>' +
    '<entry path="Weg.pas"><wc-status item="deleted" props="none"/></entry></target></status>';
var
  mSvn: TFixedProcess;
  mProcess: IProcessRunner;
  mCheck: TCoreChangesCheck;
  mRequest: TChangesCheckRequest;
  mAnswer: TChangesCheckAnswer;
begin
  TAtlasVcsTools.Preset(TAtlasVcsKind.Svn, FBench.Path('svn.exe'));
  ForceDirectories(FBench.Path('.svn'));
  FBench.WriteFile('A.pas', 'unit A;'#10 + cRecursion);
  FBench.WriteFile('Neu.pas', 'unit Neu;'#10 + cRecursion);
  mSvn := TFixedProcess.Create;
  mProcess := mSvn;
  // Gespeichert ist nur die erste Zeile geändert.
  mSvn.Answer('diff', ['Index: A.pas', '--- A.pas'#9'(revision 7)', '+++ A.pas'#9'(working copy)', '@@ -1,2 +1,2 @@',
    '-unit Alt;', '+unit A;', ' interface']);
  mCheck := NewCheck(ServicesWith(mProcess, cStatus, 'unit A;'#10 + cRecursion));
  try
    mRequest := FBench.Request(True);
    mAnswer := Finished(mCheck, mRequest);
    Assert.AreEqual(Ord(TChangesCheckError.None), Ord(mAnswer.Error), mAnswer.Message);
    Assert.AreEqual(Ord(THotspotVcsKind.Svn), Ord(mAnswer.Vcs));
    Assert.AreEqual('geändert A.pas*'#10'neu Neu.pas*'#10'gelöscht Weg.pas'#10, FBench.Listing(mAnswer.Files));
    Assert.DoesNotContain(FBench.Findings(mAnswer.Files), 'A.pas unconditional-recursion');
    Assert.Contains(FBench.Findings(mAnswer.Files), 'Neu.pas unconditional-recursion');
    // Im Editor gegen BASE: Neu ist nur die Zeile davor.
    mRequest.Texts := [FBench.TextOf('A.pas', '// neu'#10'unit A;'#10 + cRecursion)];
    Assert.DoesNotContain(FBench.Findings(Finished(mCheck, mRequest).Files), 'A.pas unconditional-recursion');
    // Die Rekursion beginnt in einer geänderten Zeile.
    mRequest.Texts := [FBench.TextOf('A.pas', 'unit A;'#10 +
      StringReplace(cRecursion, 'procedure P;', 'procedure P; // neu', []))];
    Assert.Contains(FBench.Findings(Finished(mCheck, mRequest).Files), 'A.pas unconditional-recursion');
  finally
    mCheck.Free;
  end;
end;

procedure TCoreChangesCheckTests.SvnChecksTheFilesOfNewFolders;
const
  cStatus = '<?xml version="1.0" encoding="UTF-8"?><status><target path=".">' +
    '<entry path="Frisch"><wc-status item="unversioned" props="none"/></entry></target></status>';
var
  mProcess: IProcessRunner;
  mCheck: TCoreChangesCheck;
  mAnswer: TChangesCheckAnswer;
begin
  TAtlasVcsTools.Preset(TAtlasVcsKind.Svn, FBench.Path('svn.exe'));
  ForceDirectories(FBench.Path('.svn'));
  FBench.WriteFile('Frisch/Neu.pas', 'unit Neu;'#10 + cRecursion);
  FBench.WriteFile('Frisch/Tief/Auch.pas', 'unit Auch;'#10 + cRecursion);
  mProcess := TFixedProcess.Create;
  mCheck := NewCheck(ServicesWith(mProcess, cStatus));
  try
    mAnswer := Finished(mCheck, FBench.Request(True));
    Assert.AreEqual(Ord(TChangesCheckError.None), Ord(mAnswer.Error), mAnswer.Message);
    Assert.AreEqual('neu Frisch/Neu.pas*'#10'neu Frisch/Tief/Auch.pas*'#10, FBench.Listing(mAnswer.Files));
    Assert.Contains(FBench.Findings(mAnswer.Files), 'Frisch/Neu.pas unconditional-recursion');
  finally
    mCheck.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreChangesCheckTests);

end.
