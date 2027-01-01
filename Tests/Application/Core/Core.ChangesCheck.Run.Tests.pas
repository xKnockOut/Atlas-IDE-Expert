unit Core.ChangesCheck.Run.Tests;

// Ein Lauf der Prüfung der Änderungen (#2585) gegen ein echtes git-Repository: dieselben Befunde wie
// --check --diff HEAD --include-uncommitted, mit und ohne --changed-lines, für dieselbe gespeicherte Arbeitskopie; dazu
// was nur der Befehl kann: ungespeicherte Texte, Scheiben, keine Prüfung aller Units nach einer Projektdatei. Fehlt
// git, enden die Tests ohne Prüfung. Den Lauf gegen SVN prüft Core.ChangesCheck.Tests.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Checks.Contract.Changes,
  Atlas.Tests.ChangesCheckBench,
  Core.ChangesCheck.Run;

type
  [TestFixture]
  TChangesCheckRunTests = class
  private
    FBench: TChangesCheckBench;
    /// <summary>Führt ARequest in einer Scheibe aus.</summary>
    function Check(const ARequest: TChangesCheckRequest): TChangesCheckAnswer;
    /// <summary>Ganzer Lauf; AChangedLines nur Befunde in geänderten Zeilen.</summary>
    function CheckAll(AChangedLines: Boolean = False): TChangesCheckAnswer;
    /// <summary>Führt ARun in Scheiben zu einem Schritt fort, bis die Dateien feststehen; die Stelle der ersten.
    /// </summary>
    function LoadedUpTo(ARun: TChangesCheckRun): Integer;
    /// <summary>Legt eine Arbeitskopie mit allen Arten von Änderungen an; False ohne git.</summary>
    function ChangeEverything: Boolean;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    /// <summary>Geändert, neu, unversioniert, umbenannt, gelöscht, Formular, Include-Datei, Konfliktmarken,
    /// Ausschluss, Baseline und Begleitänderung: dieselben Befunde wie die Kommandozeile.</summary>
    [Test]
    procedure FindsWhatTheCommandLineFinds;
    [Test]
    procedure FindsWhatTheCommandLineFindsInChangedLines;
    [Test]
    procedure ListsEveryChangeWithItsKind;
    /// <summary>Unter der Wurzel zählen Regeln und Baseline der atlas.json über dem angegebenen Ordner, geprüft wird
    /// trotzdem die ganze Arbeitskopie.</summary>
    [Test]
    procedure FileInSubfolderChecksTheWholeWorkingCopy;
    /// <summary>--check prüft nach einer geänderten Projektdatei alle Units; der Lauf nennt sie nur und prüft die .dpk
    /// selbst.</summary>
    [Test]
    procedure ProjectFilesAreNamedNotFollowed;
    /// <summary>Ein ungespeicherter Text gibt dieselben Befunde wie die gespeicherte Datei.</summary>
    [Test]
    procedure UnsavedTextCountsLikeTheSavedFile;
    /// <summary>Zeilennummern und Filter passen zum ungespeicherten Text.</summary>
    [Test]
    procedure ChangedLinesFollowTheUnsavedText;
    /// <summary>Include-Datei und Formular kommen ebenfalls aus dem Editor.</summary>
    [Test]
    procedure UnsavedIncludeAndFormAreRead;
    [Test]
    procedure SlicesGiveTheSameAsOneRun;
    /// <summary>Sind die Dateien ermittelt, stehen Liste und Texte fest.</summary>
    [Test]
    procedure LaterChangesDoNotTouchTheRun;
    /// <summary>Beim Ermitteln und beim Prüfen; was der Lauf geschafft hat, bleibt.</summary>
    [Test]
    procedure CancelStopsAndTheRunGoesOn;
    [Test]
    procedure WithoutChangesTheRunIsEmpty;
    /// <summary>Vor dem ersten Commit ist jede Datei neu, statt dass git an HEAD scheitert.</summary>
    [Test]
    procedure WithoutCommitEveryFileIsNew;
    /// <summary>Braucht git lange, endet die Scheibe trotzdem bald, auch vor ihrer Zeitgrenze, und wer den Lauf
    /// freigibt, beendet git.</summary>
    [Test]
    procedure SlowVersionControlDoesNotHoldTheSlice;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Atlas.Common.Hotspots.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Tests.CancelAfter,
  Atlas.VersionControl.Repository.Contract,
  Core.VersionControlChanges,
  Shell.Composition.Platform;

const
  /// <summary>Nach der Zeile "unit": unconditional-recursion (Fehler) in Zeile 4, empty-except in Zeile 8,
  /// with-statement in Zeile 13.</summary>
  cTwoFindings = 'interface'#10'implementation'#10'procedure P;'#10'begin'#10'  try'#10'    P;'#10'  except'#10 +
    '  end;'#10'end;'#10'procedure Q;'#10'begin'#10'  with TObject.Create do Free;'#10'end;'#10'end.'#10;
  cWithLine = '  with TObject.Create do Free;';
  cInclude = 'interface'#10'implementation'#10'{$I Teil.inc}'#10'procedure Q;'#10'begin'#10 + cWithLine + #10'end;'#10 +
    'end.'#10;

type
  /// <summary>git, das erst mit dem Abbruch endet; nach cGiveUpMs von selbst, damit ein Fehler den Test nicht
  /// anhält.</summary>
  TSlowRunner = class(TInterfacedObject, IAtlasVcsRunner)
  public const
    cGiveUpMs = 10000;
  public
    /// <summary>Soll der Lauf enden?</summary>
    Cancelled: TFunc<Boolean>;
    /// <summary>Hat der Abbruch den Lauf beendet?</summary>
    Stopped: Boolean;
    /// <inheritdoc/>
    function Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult;
  end;

{ TSlowRunner }

function TSlowRunner.Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
  ATimeoutMs: Cardinal): TAtlasVcsRunResult;
var
  mStart: UInt64;
begin
  mStart := TThread.GetTickCount64;
  while not Stopped and (TThread.GetTickCount64 - mStart < cGiveUpMs) do
  begin
    TThread.Sleep(1);
    Stopped := Cancelled();
  end;
  Result := TAtlasVcsRunResult.Make(TAtlasVcsOutcome.Cancelled, -1, nil);
end;

/// <summary>Unit AName mit den Befunden aus cTwoFindings, die with-Zeile mit ASuffix.</summary>
function UnitText(const AName: string; const ASuffix: string = ''): string;
begin
  Result := 'unit ' + AName + ';'#10 + StringReplace(cTwoFindings, cWithLine, cWithLine + ASuffix, []);
end;

{ TChangesCheckRunTests }

procedure TChangesCheckRunTests.SetUp;
begin
  FBench := TChangesCheckBench.Create;
end;

procedure TChangesCheckRunTests.TearDown;
begin
  FreeAndNil(FBench);
end;

function TChangesCheckRunTests.Check(const ARequest: TChangesCheckRequest): TChangesCheckAnswer;
var
  mRun: TChangesCheckRun;
  mFiles: TArray<TChangesCheckFile>;
  mFrom: Integer;
begin
  mRun := TChangesCheckRun.Create(FBench.Services, ARequest);
  try
    mFrom := 0;
    repeat
      Result := mRun.Slice(mFrom, ARequest.BudgetMs, nil);
      mFiles := mFiles + Result.Files;
      mFrom := Result.Next;
    until Result.Done;
    Result.Files := mFiles;
  finally
    mRun.Free;
  end;
end;

function TChangesCheckRunTests.CheckAll(AChangedLines: Boolean): TChangesCheckAnswer;
begin
  Result := Check(FBench.Request(AChangedLines));
end;

function TChangesCheckRunTests.LoadedUpTo(ARun: TChangesCheckRun): Integer;
var
  mAnswer: TChangesCheckAnswer;
begin
  Result := 0;
  repeat
    mAnswer := ARun.Slice(Result, 0, nil);
    Assert.AreEqual(0, Integer(Length(mAnswer.Files)));
    Result := mAnswer.Next;
  until mAnswer.Total > 0;
end;

function TChangesCheckRunTests.ChangeEverything: Boolean;
begin
  FBench.WriteFile('atlas.json', '{"exclude": ["Fremd/**"], "coChange": [{"when": "Src/Alt.pas", ' +
    '"then": ["NOTES.md"], "why": "Notizen"}]}');
  FBench.WriteFile('NOTES.md', 'Notizen'#10);
  FBench.WriteFile('Src/Alt.pas', UnitText('Alt'));
  FBench.WriteFile('Src/Gleich.pas', UnitText('Gleich'));
  FBench.WriteFile('Src/Name.pas', UnitText('Name'));
  // Anders als die neuen Dateien, sonst hielte git eine davon für die umbenannte.
  FBench.WriteFile('Src/Weg.pas', 'unit Weg;'#10'interface'#10'const'#10'  cWeg = 1;'#10'implementation'#10'end.'#10);
  FBench.WriteFile('Src/Bekannt.pas', 'unit Bekannt;'#10'interface'#10'implementation'#10'procedure Q;'#10'begin'#10 +
    cWithLine + #10'end;'#10'end.'#10);
  FBench.WriteFile('Src/Haupt.pas', UnitText('Haupt'));
  FBench.WriteFile('Src/Haupt.dfm', 'object Main: TMain'#10'end'#10);
  FBench.WriteFile('Src/Bindet.pas', 'unit Bindet;'#10 + cInclude);
  FBench.WriteFile('Src/Teil.inc', '// Teil'#10);
  FBench.WriteFile('Fremd/Lib.pas', UnitText('Lib'));
  FBench.UpdateBaseline;
  Result := FBench.CommitAll;
  if not Result then
  begin
    Exit;
  end;
  // Der bekannte Befund bleibt in der Baseline, in der geänderten Zeile daneben kommt ein neuer dazu.
  FBench.WriteFile('Src/Bekannt.pas', 'unit Bekannt;'#10'interface'#10'implementation'#10'procedure Q;'#10'begin'#10 +
    cWithLine + #10'end;'#10'procedure R;'#10'begin'#10 + cWithLine + #10'end;'#10'end.'#10);
  FBench.WriteFile('Src/Alt.pas', UnitText('Alt', ' // neu'));
  FBench.WriteFile('Src/Neu.pas', UnitText('Neu'));
  FBench.Stage('Src/Neu.pas');
  FBench.WriteFile('Src/Entwurf.pas', UnitText('Entwurf'));
  FBench.Move('Src/Name.pas', 'Src/Umbenannt.pas');
  TFile.Delete(FBench.Path('Src/Weg.pas'));
  FBench.WriteFile('Src/Haupt.dfm', 'object Main: TMain'#10'<<<<<<< HEAD'#10'======='#10'>>>>>>> x'#10'end'#10);
  FBench.WriteFile('Src/Teil.inc', '// Teil, geändert'#10);
  FBench.WriteFile('Fremd/Lib.pas', UnitText('Lib', ' // neu'));
end;

procedure TChangesCheckRunTests.FindsWhatTheCommandLineFinds;
var
  mExpected: string;
begin
  if not ChangeEverything then
  begin
    Exit;
  end;
  mExpected := FBench.CommandLine;
  // Ohne diese Zeilen wäre die Gleichheit nichts wert.
  Assert.Contains(mExpected, 'Src/Neu.pas unconditional-recursion');
  Assert.Contains(mExpected, 'Src/Entwurf.pas unconditional-recursion');
  Assert.Contains(mExpected, 'Src/Umbenannt.pas unconditional-recursion');
  Assert.Contains(mExpected, 'Src/Bekannt.pas with-statement');
  Assert.Contains(mExpected, 'Src/Haupt.dfm merge-conflict-marker');
  Assert.Contains(mExpected, 'Src/Alt.pas co-change-missing');
  Assert.DoesNotContain(mExpected, 'Src/Gleich.pas');
  Assert.DoesNotContain(mExpected, 'Fremd/Lib.pas');
  Assert.AreEqual(mExpected, FBench.Findings(CheckAll.Files));
end;

procedure TChangesCheckRunTests.FindsWhatTheCommandLineFindsInChangedLines;
var
  mExpected: string;
begin
  if not ChangeEverything then
  begin
    Exit;
  end;
  mExpected := FBench.CommandLine(['--changed-lines']);
  Assert.Contains(mExpected, 'Src/Neu.pas unconditional-recursion');
  Assert.Contains(mExpected, 'Src/Bekannt.pas with-statement');
  Assert.DoesNotContain(mExpected, 'Src/Umbenannt.pas');
  Assert.AreEqual(mExpected, FBench.Findings(CheckAll(True).Files));
end;

procedure TChangesCheckRunTests.ListsEveryChangeWithItsKind;
var
  mAnswer: TChangesCheckAnswer;
begin
  if not ChangeEverything then
  begin
    Exit;
  end;
  FBench.WriteFile('NOTES.md', 'Notizen, ergänzt'#10);
  mAnswer := CheckAll;
  Assert.AreEqual('geändert Fremd/Lib.pas'#10'geändert NOTES.md'#10'geändert Src/Alt.pas*'#10 +
    'geändert Src/Bekannt.pas*'#10'geändert Src/Bindet.pas*'#10'neu Src/Entwurf.pas*'#10'geändert Src/Haupt.dfm*'#10 +
    'geändert Src/Haupt.pas*'#10'neu Src/Neu.pas*'#10'geändert Src/Teil.inc*'#10'umbenannt Src/Umbenannt.pas*'#10 +
    'gelöscht Src/Weg.pas'#10, FBench.Listing(mAnswer.Files));
  Assert.AreEqual(12, mAnswer.Total);
  Assert.IsTrue(mAnswer.Done);
  Assert.AreEqual(Ord(THotspotVcsKind.Git), Ord(mAnswer.Vcs));
  Assert.AreEqual(FBench.Folder, mAnswer.Root);
  Assert.AreEqual(0, Integer(Length(mAnswer.Widened)));
end;

procedure TChangesCheckRunTests.FileInSubfolderChecksTheWholeWorkingCopy;
var
  mRequest: TChangesCheckRequest;
begin
  if not ChangeEverything then
  begin
    Exit;
  end;
  mRequest := FBench.Request;
  mRequest.Folder := FBench.Path('Src/Alt.pas');
  Assert.AreEqual(FBench.CommandLine, FBench.Findings(Check(mRequest).Files));
end;

procedure TChangesCheckRunTests.ProjectFilesAreNamedNotFollowed;
var
  mAnswer: TChangesCheckAnswer;
begin
  FBench.WriteFile('atlas.json', '{}');
  FBench.WriteFile('Kasse.dproj', '<Project/>');
  FBench.WriteFile('Src/Kern.dpk', 'package Kern;'#10'contains'#10'  Alt in ''Alt.pas'';'#10'end.'#10);
  FBench.WriteFile('Src/Alt.pas', UnitText('Alt'));
  if not FBench.CommitAll then
  begin
    Exit;
  end;
  FBench.WriteFile('atlas.json', '{"language": "de"}');
  FBench.WriteFile('Kasse.dproj', '<Project></Project>');
  FBench.WriteFile('Src/Kern.dpk', 'package Kern;'#10'contains'#10'  Alt in ''Alt.pas'';'#10'begin'#10'end.'#10);
  Assert.Contains(FBench.CommandLine, 'Src/Alt.pas');
  mAnswer := CheckAll;
  Assert.AreEqual('geändert atlas.json'#10'geändert Kasse.dproj*'#10'geändert Src/Kern.dpk*'#10,
    FBench.Listing(mAnswer.Files));
  Assert.AreEqual('Kasse.dproj,Src/Kern.dpk,atlas.json', string.Join(',', mAnswer.Widened));
end;

procedure TChangesCheckRunTests.UnsavedTextCountsLikeTheSavedFile;
var
  mRequest: TChangesCheckRequest;
  mAnswer: TChangesCheckAnswer;
begin
  FBench.WriteFile('Alt.pas', UnitText('Alt'));
  FBench.WriteFile('Andere.pas', UnitText('Andere'));
  if not FBench.CommitAll then
  begin
    Exit;
  end;
  // Alt kommt mit der Anfrage, Andere ist nur im Server offen.
  mRequest := FBench.Request;
  mRequest.Texts := [FBench.TextOf('Alt.pas', UnitText('Alt', ' // neu'))];
  FBench.Open := [FBench.TextOf('Alt.pas', UnitText('Alt', ' // veraltet')),
    FBench.TextOf('Andere.pas', '// oben'#10 + UnitText('Andere'))];
  mAnswer := Check(mRequest);
  Assert.AreEqual('geändert Alt.pas*'#10'geändert Andere.pas*'#10, FBench.Listing(mAnswer.Files));
  FBench.WriteFile('Alt.pas', UnitText('Alt', ' // neu'));
  FBench.WriteFile('Andere.pas', '// oben'#10 + UnitText('Andere'));
  Assert.AreEqual(FBench.CommandLine, FBench.Findings(mAnswer.Files));
end;

procedure TChangesCheckRunTests.ChangedLinesFollowTheUnsavedText;
var
  mRequest: TChangesCheckRequest;
  mFindings: string;
begin
  FBench.WriteFile('Alt.pas', UnitText('Alt'));
  if not FBench.CommitAll then
  begin
    Exit;
  end;
  // Gespeichert ist die with-Zeile geändert; im Editor stehen zusätzlich zwei Zeilen davor.
  FBench.WriteFile('Alt.pas', UnitText('Alt', ' // neu'));
  mRequest := FBench.Request(True);
  mRequest.Texts := [FBench.TextOf('Alt.pas', '// eins'#10'// zwei'#10 + UnitText('Alt', ' // neu'))];
  mFindings := FBench.Findings(Check(mRequest).Files);
  Assert.Contains(mFindings, 'Alt.pas with-statement');
  Assert.DoesNotContain(mFindings, 'empty-except');
  FBench.WriteFile('Alt.pas', '// eins'#10'// zwei'#10 + UnitText('Alt', ' // neu'));
  Assert.AreEqual(FBench.CommandLine(['--changed-lines']), mFindings);
end;

procedure TChangesCheckRunTests.UnsavedIncludeAndFormAreRead;
const
  cInc = 'procedure R;'#10'begin'#10 + cWithLine + #10'end;'#10;
var
  mRequest: TChangesCheckRequest;
  mFindings: string;
begin
  FBench.WriteFile('Bindet.pas', 'unit Bindet;'#10 + cInclude);
  FBench.WriteFile('Teil.inc', '// Teil'#10);
  FBench.WriteFile('Haupt.pas', 'unit Haupt;'#10'interface'#10'uses Vcl.Forms, Vcl.StdCtrls;'#10'type'#10 +
    '  TMain = class(TForm)'#10'    Button1: TButton;'#10'  end;'#10'implementation'#10'{$R *.dfm}'#10'end.'#10);
  FBench.WriteFile('Haupt.dfm', 'object Main: TMain'#10'  object Button1: TButton'#10'  end'#10'end'#10);
  if not FBench.CommitAll then
  begin
    Exit;
  end;
  mRequest := FBench.Request;
  mRequest.Texts := [FBench.TextOf('Teil.inc', '{$IFDEF X}'#10 + cInc),
    FBench.TextOf('Haupt.dfm', 'object Main: TMain'#10'  object Button2: TButton'#10'  end'#10'end'#10)];
  mFindings := FBench.Findings(Check(mRequest).Files);
  FBench.WriteFile('Teil.inc', '{$IFDEF X}'#10 + cInc);
  FBench.WriteFile('Haupt.dfm', 'object Main: TMain'#10'  object Button2: TButton'#10'  end'#10'end'#10);
  Assert.Contains(mFindings, 'Bindet.pas ');
  Assert.Contains(mFindings, 'Haupt.pas ');
  Assert.AreEqual(FBench.CommandLine, mFindings);
end;

procedure TChangesCheckRunTests.SlicesGiveTheSameAsOneRun;
var
  mRun: TChangesCheckRun;
  mAnswer: TChangesCheckAnswer;
  mFiles: TArray<TChangesCheckFile>;
  mFrom: Integer;
begin
  if not ChangeEverything then
  begin
    Exit;
  end;
  mRun := TChangesCheckRun.Create(FBench.Services, FBench.Request);
  try
    mFrom := 0;
    repeat
      // Ohne Zeit genau ein Schritt je Scheibe: erst die Dateien ermitteln, dann eine nach der anderen prüfen.
      mAnswer := mRun.Slice(mFrom, 0, nil);
      Assert.AreEqual(mFrom, mAnswer.From);
      Assert.AreEqual(mFrom + 1, mAnswer.Next);
      Assert.AreEqual(mRun.Id, mAnswer.Run);
      mFiles := mFiles + mAnswer.Files;
      mFrom := mAnswer.Next;
    until mAnswer.Done;
    Assert.AreEqual(mAnswer.Total, Integer(Length(mFiles)));
    Assert.IsTrue(mFrom > mAnswer.Total, 'das Ermitteln braucht eigene Scheiben');
  finally
    mRun.Free;
  end;
  mAnswer := CheckAll;
  Assert.AreEqual(FBench.Listing(mAnswer.Files), FBench.Listing(mFiles));
  Assert.AreEqual(FBench.Findings(mAnswer.Files), FBench.Findings(mFiles));
end;

procedure TChangesCheckRunTests.LaterChangesDoNotTouchTheRun;
var
  mRun: TChangesCheckRun;
  mBefore: string;
  mFrom: Integer;
begin
  FBench.WriteFile('Alt.pas', UnitText('Alt'));
  if not FBench.CommitAll then
  begin
    Exit;
  end;
  FBench.WriteFile('Alt.pas', UnitText('Alt', ' // neu'));
  mBefore := FBench.CommandLine(['--changed-lines']);
  mRun := TChangesCheckRun.Create(FBench.Services, FBench.Request(True));
  try
    mFrom := LoadedUpTo(mRun);
    FBench.WriteFile('Alt.pas', '// eins'#10'// zwei'#10 + UnitText('Alt', ' // neu'));
    Assert.AreEqual(mBefore, FBench.Findings(mRun.Slice(mFrom, MaxInt, nil).Files));
  finally
    mRun.Free;
  end;
end;

procedure TChangesCheckRunTests.CancelStopsAndTheRunGoesOn;
var
  mRun: TChangesCheckRun;
  mToken: IJsonRpcCancellationToken;
  mFrom: Integer;
  mAnswer: TChangesCheckAnswer;
begin
  FBench.WriteFile('Alt.pas', UnitText('Alt'));
  if not FBench.CommitAll then
  begin
    Exit;
  end;
  FBench.WriteFile('Alt.pas', UnitText('Alt', ' // neu'));
  FBench.WriteFile('Neu.pas', UnitText('Neu'));
  mRun := TChangesCheckRun.Create(FBench.Services, FBench.Request);
  try
    mToken := TCancelAfter.Create(1);
    Assert.WillRaise(
      procedure
      begin
        mRun.Slice(0, MaxInt, mToken);
      end, EJsonRpcRequestCancelled);
    // Was bis zum Abbruch lief, gilt weiter.
    mFrom := LoadedUpTo(mRun);
    Assert.AreEqual(FBench.Folder, mRun.Slice(0, 0, nil).Root);
    mToken := TCancelAfter.Create(1);
    Assert.WillRaise(
      procedure
      begin
        mRun.Slice(mFrom, MaxInt, mToken);
      end, EJsonRpcRequestCancelled);
    mAnswer := mRun.Slice(mFrom, MaxInt, nil);
    Assert.AreEqual(2, Integer(Length(mAnswer.Files)));
    Assert.IsTrue(mAnswer.Done);
  finally
    mRun.Free;
  end;
end;

procedure TChangesCheckRunTests.WithoutChangesTheRunIsEmpty;
var
  mAnswer: TChangesCheckAnswer;
begin
  FBench.WriteFile('Alt.pas', UnitText('Alt'));
  if not FBench.CommitAll then
  begin
    Exit;
  end;
  mAnswer := CheckAll;
  Assert.AreEqual(0, mAnswer.Total);
  Assert.AreEqual(mAnswer.From, mAnswer.Next);
  Assert.IsTrue(mAnswer.Done);
  Assert.AreEqual(0, Integer(Length(mAnswer.Files)));
end;

procedure TChangesCheckRunTests.WithoutCommitEveryFileIsNew;
var
  mAnswer: TChangesCheckAnswer;
begin
  if not FBench.StartRepository then
  begin
    Exit;
  end;
  FBench.WriteFile('Alt.pas', UnitText('Alt'));
  FBench.Stage('Alt.pas');
  FBench.WriteFile('Neu.pas', UnitText('Neu'));
  mAnswer := CheckAll(True);
  Assert.AreEqual('neu Alt.pas*'#10'neu Neu.pas*'#10, FBench.Listing(mAnswer.Files));
  Assert.Contains(FBench.Findings(mAnswer.Files), 'Alt.pas unconditional-recursion');
end;

procedure TChangesCheckRunTests.SlowVersionControlDoesNotHoldTheSlice;
var
  mServices: TChangesCheckServices;
  mSlow: TSlowRunner;
  mKeep: IAtlasVcsRunner;
  mRun: TChangesCheckRun;
  mAnswer: TChangesCheckAnswer;
begin
  if not FBench.StartRepository then
  begin
    Exit;
  end;
  mSlow := TSlowRunner.Create;
  mKeep := mSlow;
  mServices := FBench.Services;
  mServices.Vcs :=
    function(const ACancelled: TFunc<Boolean>): TCoreVcsAccess
    begin
      Result := TShellPlatformAdapters.CancellableVcsAccess(nil, ACancelled);
      mSlow.Cancelled := ACancelled;
      Result.Runner := mKeep;
    end;
  mRun := TChangesCheckRun.Create(mServices, FBench.Request);
  try
    mAnswer := mRun.Slice(0, 0, nil);
    Assert.AreEqual(0, mAnswer.Total);
    Assert.AreEqual(1, mAnswer.Next);
    Assert.IsFalse(mAnswer.Done);
    // Auch mit viel Zeit: Der Editor soll zwischendurch an die Reihe kommen.
    Assert.AreEqual(2, mRun.Slice(1, TSlowRunner.cGiveUpMs * 2, nil).Next);
    Assert.IsFalse(mSlow.Stopped, 'git läuft noch');
  finally
    mRun.Free;
  end;
  Assert.IsTrue(mSlow.Stopped, 'git wurde beendet');
  mSlow.Cancelled := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TChangesCheckRunTests);

end.
