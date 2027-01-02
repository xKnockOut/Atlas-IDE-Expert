unit Core.Linter.CorpusJob.Tests;

// Tests des Korpuslaufs im Hintergrund (#3857, run_corpus) mit einem gestellten Prozess: Aufruf des eigenen Servers,
// Stand mit den letzten Meldungen, Bericht nach dem Ende, Abbruch, Fehler des Aufrufs und des Laufs.

interface

uses
  System.SysUtils,
  System.SyncObjs,
  DUnitX.TestFramework,
  Atlas.Common.Process.Contract,
  Core.Linter.CorpusJob;

type
  [TestFixture]
  TLinterCorpusJobTests = class
  private
    FFolder: string;
    FList: string;
    /// <summary>Aufrufe des gestellten Prozesses, Argumente mit Leerzeichen.</summary>
    FCalls: TArray<string>;
    /// <summary>Lässt den gestellten Prozess enden; anfangs gesetzt.</summary>
    FRelease: TEvent;
    /// <summary>Gesetzt, sobald der gestellte Prozess läuft.</summary>
    FStarted: TEvent;
    FExitCode: Integer;
    /// <summary>Der gestellte Prozess schreibt einen Bericht (Vorgabe True).</summary>
    FWritesReport: Boolean;
    /// <summary>Letzte Anfrage an den gestellten Prozess.</summary>
    FRequest: TProcessRequest;
    FJob: TLinterCorpusJob;
    /// <summary>Ordner, nach denen CheckFolder gefragt wurde, mit Leerzeichen.</summary>
    FAsked: string;
    function Host: TCorpusJobHost;
    /// <summary>Anfrage zum Starten mit FList.</summary>
    function Start: TCorpusJobRequest;
    /// <summary>Antwort auf status true.</summary>
    function Status(out AFailed: Boolean): string;
    /// <summary>Prüfung der Ordner, die sie in FAsked festhält und den Ordner ARefused ablehnt.</summary>
    function FolderCheck(const ARefused: string): TProc<string>;
    /// <summary>Startet mit FolderCheck(ARefused); erwartet die Ablehnung und liefert die gefragten Ordner.</summary>
    function AskedUntil(const ARefused: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Startet den eigenen Server mit --run-corpus; nach dem Ende nennt der Stand den Bericht.</summary>
    [Test]
    procedure StartsServerAndReports;
    /// <summary>Der Lauf schreibt in der Sprache dieses Servers, auch wenn sie nur von --locale kommt.</summary>
    [Test]
    [TestCase('englisch', 'en')]
    [TestCase('deutsch', 'de')]
    procedure PassesTheLanguage(const ALanguage: string);
    /// <summary>Während eines Laufs startet kein zweiter; der Stand nennt die letzten Meldungen.</summary>
    [Test]
    procedure RunsOnlyOneAtATime;
    /// <summary>Während eines Laufs mit einer anderen Liste: Die Antwort sagt, dass sie nicht gestartet ist.</summary>
    [Test]
    procedure OtherListIsNotStarted;
    /// <summary>Der Lauf endet mit allem, was er gestartet hat, und seine Meldungen sind UTF-8.</summary>
    [Test]
    procedure RunsAsWholeTreeInUtf8;
    /// <summary>cancel beendet den Prozess; danach lässt sich neu starten.</summary>
    [Test]
    procedure CancelStopsTheRun;
    /// <summary>Fehlende oder ungültige Liste und fehlender Vorlauf: Meldung, kein Prozess.</summary>
    [Test]
    procedure BadRequestStartsNothing;
    /// <summary>Ordner der Projekte prüft der Aufrufer, auch die Kopie eines Repositorys und den Ordner der Kopien.
    /// </summary>
    [Test]
    procedure AsksForProjectFolders;
    /// <summary>Läuft im Ordner der Liste schon ein Korpuslauf eines anderen Prozesses, startet keiner; der letzte
    /// Bericht bleibt.</summary>
    [Test]
    procedure RunOfOtherProcessStartsNothing;
    /// <summary>Exit-Code 3: gescheitert mit den Meldungen des Laufs.</summary>
    [Test]
    procedure FailedRunShowsMessages;
    /// <summary>Absturz oder Ende ohne Bericht: gescheitert mit dem Exit-Code, der alte Bericht erscheint nicht.
    /// </summary>
    [Test]
    [TestCase('Absturz', '137')]
    [TestCase('ohne Bericht', '1')]
    procedure EndWithoutReportIsAFailure(AExitCode: Integer);
    /// <summary>Lässt sich kein Prozess anlegen, bleibt der Zustand; danach startet ein neuer Aufruf.</summary>
    [Test]
    procedure FailedStartLeavesNoRunningState;
    /// <summary>Ohne Lauf in diesem Server nennt der Stand den letzten Bericht neben der Liste.</summary>
    [Test]
    procedure StatusWithoutRunShowsLastReport;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  Atlas.Tests.Files,
  Atlas.Text.Files,
  Atlas.Common.Findings.Output,
  Atlas.Common.Localization.Texts,
  Core.Linter.Corpus;

const
  cReport = '2 Projekte';

type
  /// <summary>Gestellter Prozess: meldet zwei Zeilen, wartet auf ARelease, schreibt den Bericht nach --output.
  /// </summary>
  TFakeProcess = class(TInterfacedObject, IProcessRunner)
  private
    FOnStart: TProc<TProcessRequest>;
    FRelease: TEvent;
    FExitCode: Integer;
    FWritesReport: Boolean;
    FCancelled: Boolean;
  public
    constructor Create(const AOnStart: TProc<TProcessRequest>; ARelease: TEvent; AExitCode: Integer;
      AWritesReport: Boolean);
    function Run(const ARequest: TProcessRequest; const AOnLine: TProcessLineEvent): Integer;
    procedure Cancel;
  end;

constructor TFakeProcess.Create(const AOnStart: TProc<TProcessRequest>; ARelease: TEvent; AExitCode: Integer;
  AWritesReport: Boolean);
begin
  inherited Create;
  FOnStart := AOnStart;
  FRelease := ARelease;
  FExitCode := AExitCode;
  FWritesReport := AWritesReport;
end;

function TFakeProcess.Run(const ARequest: TProcessRequest; const AOnLine: TProcessLineEvent): Integer;
begin
  AOnLine('[1/2] eigen fertig');
  AOnLine('[2/2] Indy fertig');
  FOnStart(ARequest);
  FRelease.WaitFor(10000);
  if FCancelled then
  begin
    raise EProcessCancelled.Create('abgebrochen');
  end;
  Result := FExitCode;
  if FWritesReport then
  begin
    TFile.WriteAllText(ARequest.Arguments[3], cReport, TEncoding.UTF8);
  end;
end;

procedure TFakeProcess.Cancel;
begin
  FCancelled := True;
  FRelease.SetEvent;
end;

{ TLinterCorpusJobTests }

procedure TLinterCorpusJobTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasCorpusJob' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(FFolder);
  FList := TPath.Combine(FFolder, 'korpus.json');
  TFile.WriteAllText(FList, '{"projects": [{"name": "eigen", "folder": "../Eigen"}, ' +
    '{"name": "Indy", "repo": "IndySockets/Indy"}]}');
  FCalls := nil;
  FExitCode := 0;
  FWritesReport := True;
  FRelease := TEvent.Create(nil, True, True, '');
  FStarted := TEvent.Create(nil, True, False, '');
  FJob := TLinterCorpusJob.Create(Host);
end;

procedure TLinterCorpusJobTests.TearDown;
begin
  FreeAndNil(FJob);
  FreeAndNil(FRelease);
  FreeAndNil(FStarted);
  TTestData.DeleteFolder(FFolder);
  FFolder := '';
  FList := '';
  FAsked := '';
  FCalls := nil;
  FRequest := Default(TProcessRequest);
end;

function TLinterCorpusJobTests.Host: TCorpusJobHost;
begin
  Result.Server := 'AtlasServer';
  Result.NewProcess :=
    function: IProcessRunner
    begin
      Result := TFakeProcess.Create(
        procedure(ARequest: TProcessRequest)
        begin
          FRequest := ARequest;
          FCalls := FCalls + [ARequest.Executable + ' ' + string.Join(' ', ARequest.Arguments)];
          FStarted.SetEvent;
        end, FRelease, FExitCode, FWritesReport);
    end;
end;

function TLinterCorpusJobTests.Start: TCorpusJobRequest;
begin
  Result := Default(TCorpusJobRequest);
  Result.ListFile := FList;
end;

function TLinterCorpusJobTests.Status(out AFailed: Boolean): string;
var
  mRequest: TCorpusJobRequest;
begin
  mRequest := Default(TCorpusJobRequest);
  mRequest.StatusOnly := True;
  Result := FJob.Run(mRequest, AFailed);
end;

procedure TLinterCorpusJobTests.StartsServerAndReports;
var
  mFailed: Boolean;
  mRequest: TCorpusJobRequest;
  mCompare, mText: string;
begin
  mCompare := TPath.Combine(FFolder, 'alt.run.json');
  TFile.WriteAllText(mCompare, '{}');
  mRequest := Start;
  mRequest.CompareFile := mCompare;
  FRelease.ResetEvent;
  mText := FJob.Run(mRequest, mFailed);
  Assert.IsFalse(mFailed, mText);
  Assert.Contains(mText, 'status true');
  FRelease.SetEvent;
  FJob.WaitIdle;
  Assert.AreEqual(Format('AtlasServer --run-corpus %s --output %s --locale %s --compare %s', [FList,
    TPath.Combine(FFolder, 'korpus.report.txt'), TAtlasLocale.Code(TAtlasLocale.Language), mCompare]), FCalls[0]);
  mText := Status(mFailed);
  Assert.IsFalse(mFailed, mText);
  Assert.Contains(mText, cReport);
  Assert.Contains(mText, FList);
end;

procedure TLinterCorpusJobTests.PassesTheLanguage(const ALanguage: string);
var
  mBefore, mLanguage: TTextLanguage;
  mFailed: Boolean;
begin
  mBefore := TAtlasLocale.Language;
  Assert.IsTrue(TAtlasLocale.TryParse(ALanguage, mLanguage), ALanguage);
  TAtlasLocale.Use(mLanguage);
  try
    FJob.Run(Start, mFailed);
    FJob.WaitIdle;
  finally
    TAtlasLocale.Use(mBefore);
  end;
  Assert.IsTrue(FCalls[0].Contains(' --locale ' + ALanguage), FCalls[0]);
end;

procedure TLinterCorpusJobTests.RunsOnlyOneAtATime;
var
  mFailed: Boolean;
  mText: string;
begin
  FRelease.ResetEvent;
  FJob.Run(Start, mFailed);
  Assert.IsTrue(FStarted.WaitFor(10000) = wrSignaled, 'Lauf nicht angelaufen');
  mText := FJob.Run(Start, mFailed);
  Assert.IsFalse(mFailed, mText);
  Assert.Contains(mText, '[2/2] Indy fertig');
  FRelease.SetEvent;
  FJob.WaitIdle;
  Assert.AreEqual(1, Integer(Length(FCalls)));
  // Nach dem Ende startet derselbe Aufruf neu.
  FJob.Run(Start, mFailed);
  FJob.WaitIdle;
  Assert.AreEqual(2, Integer(Length(FCalls)));
end;

procedure TLinterCorpusJobTests.OtherListIsNotStarted;
var
  mFailed: Boolean;
  mRequest: TCorpusJobRequest;
  mText: string;
begin
  FRelease.ResetEvent;
  FJob.Run(Start, mFailed);
  mRequest := Start;
  mRequest.ListFile := TPath.Combine(FFolder, 'andere.json');
  mText := FJob.Run(mRequest, mFailed);
  Assert.IsFalse(mFailed, mText);
  Assert.IsTrue(mText.StartsWith('Nicht gestartet: ' + mRequest.ListFile), mText);
  Assert.Contains(mText, FList);
  Assert.IsFalse(FJob.Run(Start, mFailed).Contains('Nicht gestartet'), 'dieselbe Liste');
  FRelease.SetEvent;
  FJob.WaitIdle;
  Assert.AreEqual(1, Integer(Length(FCalls)));
end;

procedure TLinterCorpusJobTests.RunsAsWholeTreeInUtf8;
var
  mFailed: Boolean;
begin
  FJob.Run(Start, mFailed);
  FJob.WaitIdle;
  Assert.IsTrue(FRequest.WholeTree, 'WholeTree');
  Assert.IsTrue(FRequest.Utf8Output, 'Utf8Output');
end;

procedure TLinterCorpusJobTests.CancelStopsTheRun;
var
  mFailed: Boolean;
  mRequest: TCorpusJobRequest;
  mText: string;
begin
  FRelease.ResetEvent;
  FJob.Run(Start, mFailed);
  Assert.IsTrue(FStarted.WaitFor(10000) = wrSignaled, 'Lauf nicht angelaufen');
  mRequest := Default(TCorpusJobRequest);
  mRequest.Cancel := True;
  mText := FJob.Run(mRequest, mFailed);
  Assert.IsFalse(mFailed, mText);
  Assert.IsFalse(mText.Contains('status true'), mText);
  Assert.IsFalse(mText.Contains(cReport), mText);
  FJob.Run(Start, mFailed);
  FJob.WaitIdle;
  Assert.Contains(Status(mFailed), cReport);
end;

procedure TLinterCorpusJobTests.BadRequestStartsNothing;
var
  mFailed: Boolean;
  mRequest: TCorpusJobRequest;
begin
  mRequest := Default(TCorpusJobRequest);
  Assert.Contains(FJob.Run(mRequest, mFailed), 'list');
  Assert.IsTrue(mFailed, 'ohne Liste');
  mRequest.ListFile := TPath.Combine(FFolder, 'fehlt.json');
  Assert.Contains(FJob.Run(mRequest, mFailed), 'fehlt.json');
  Assert.IsTrue(mFailed, 'Liste fehlt');
  mRequest := Start;
  mRequest.CompareFile := TPath.Combine(FFolder, 'alt.run.json');
  Assert.Contains(FJob.Run(mRequest, mFailed), 'alt.run.json');
  Assert.IsTrue(mFailed, 'Vorlauf fehlt');
  TFile.WriteAllText(FList, '{"projects": [{"name": "x"}]}');
  Assert.Contains(FJob.Run(Start, mFailed), '"x"');
  Assert.IsTrue(mFailed, 'ungültige Liste');
  FJob.WaitIdle;
  Assert.AreEqual(0, Integer(Length(FCalls)));
end;

function TLinterCorpusJobTests.FolderCheck(const ARefused: string): TProc<string>;
var
  mRefused: string;
begin
  mRefused := ARefused;
  Result :=
    procedure(AFolder: string)
    begin
      FAsked := FAsked + ExtractFileName(AFolder) + ' ';
      if ExtractFileName(AFolder) = mRefused then
      begin
        raise EFileNotFoundException.Create('nicht erlaubt');
      end;
    end;
end;

function TLinterCorpusJobTests.AskedUntil(const ARefused: string): string;
var
  mFailed: Boolean;
  mRequest: TCorpusJobRequest;
begin
  FAsked := '';
  mRequest := Start;
  mRequest.CheckFolder := FolderCheck(ARefused);
  Assert.WillRaise(
    procedure
    begin
      FJob.Run(mRequest, mFailed);
    end, EFileNotFoundException);
  Result := FAsked;
end;

procedure TLinterCorpusJobTests.AsksForProjectFolders;
begin
  Assert.AreEqual('.atlas-corpus ', AskedUntil(TLinterCorpus.cCacheFolder));
  Assert.AreEqual('.atlas-corpus Eigen ', AskedUntil('Eigen'));
  Assert.AreEqual('.atlas-corpus Eigen Indy ', AskedUntil('Indy'));
  FJob.WaitIdle;
  Assert.AreEqual(0, Integer(Length(FCalls)));
end;

procedure TLinterCorpusJobTests.RunOfOtherProcessStartsNothing;
var
  mLock: TStream;
  mError, mReport, mText: string;
  mFailed: Boolean;
begin
  mReport := TPath.Combine(FFolder, 'korpus.report.txt');
  TFile.WriteAllText(mReport, cReport);
  Assert.IsTrue(TTextFiles.OpenExclusive(TPath.Combine(FFolder, TLinterCorpus.cLockFile), True, mLock, mError) =
    TTextExclusiveOpen.Opened, mError);
  try
    mText := FJob.Run(Start, mFailed);
  finally
    mLock.Free;
  end;
  FJob.WaitIdle;
  Assert.IsTrue(mFailed, mText);
  Assert.Contains(mText, FFolder);
  Assert.AreEqual(0, Integer(Length(FCalls)));
  Assert.IsTrue(TFile.Exists(mReport), 'letzter Bericht');
end;

procedure TLinterCorpusJobTests.FailedRunShowsMessages;
var
  mFailed: Boolean;
  mText: string;
begin
  FExitCode := TFindingsOutput.cExitFailure;
  FWritesReport := False;
  FJob.Run(Start, mFailed);
  FJob.WaitIdle;
  mText := Status(mFailed);
  Assert.IsTrue(mFailed);
  Assert.Contains(mText, '[2/2] Indy fertig');
end;

procedure TLinterCorpusJobTests.EndWithoutReportIsAFailure(AExitCode: Integer);
var
  mFailed: Boolean;
  mText: string;
begin
  TFile.WriteAllText(ChangeFileExt(FList, TLinterCorpusJob.cReportExtension), 'alter Bericht', TEncoding.UTF8);
  FExitCode := AExitCode;
  FWritesReport := False;
  FJob.Run(Start, mFailed);
  FJob.WaitIdle;
  mText := Status(mFailed);
  Assert.IsTrue(mFailed, mText);
  Assert.Contains(mText, Format('(Exit-Code %d)', [AExitCode]));
  Assert.IsFalse(mText.Contains('alter Bericht'), mText);
end;

procedure TLinterCorpusJobTests.FailedStartLeavesNoRunningState;
var
  mHost: TCorpusJobHost;
  mWorking: TFunc<IProcessRunner>;
  mBroken, mFailed: Boolean;
begin
  mHost := Host;
  mWorking := mHost.NewProcess;
  mBroken := True;
  mHost.NewProcess :=
    function: IProcessRunner
    begin
      if mBroken then
      begin
        raise EInvalidOpException.Create('kein Prozess');
      end;
      Result := mWorking();
    end;
  FreeAndNil(FJob);
  FJob := TLinterCorpusJob.Create(mHost);
  Assert.WillRaise(
    procedure
    begin
      FJob.Run(Start, mFailed);
    end, EInvalidOpException);
  mBroken := False;
  FJob.Run(Start, mFailed);
  FJob.WaitIdle;
  Assert.AreEqual(1, Integer(Length(FCalls)));
  Assert.Contains(Status(mFailed), cReport);
end;

procedure TLinterCorpusJobTests.StatusWithoutRunShowsLastReport;
var
  mFailed: Boolean;
  mRequest: TCorpusJobRequest;
  mText: string;
begin
  Assert.IsFalse(Status(mFailed).Contains('```'), 'ohne Liste kein Bericht');
  TFile.WriteAllText(ChangeFileExt(FList, TLinterCorpusJob.cReportExtension), cReport, TEncoding.UTF8);
  mRequest := Start;
  mRequest.StatusOnly := True;
  mText := FJob.Run(mRequest, mFailed);
  Assert.IsFalse(mFailed);
  Assert.Contains(mText, cReport);
  Assert.AreEqual(0, Integer(Length(FCalls)));
end;

initialization
  TDUnitX.RegisterTestFixture(TLinterCorpusJobTests);

end.
