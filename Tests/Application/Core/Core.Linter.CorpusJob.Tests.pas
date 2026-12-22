unit Core.Linter.CorpusJob.Tests;

// Tests des Korpuslaufs im Hintergrund (#3857, run_corpus) mit einem gestellten Prozess: Aufruf des eigenen Servers,
// Stand mit den letzten Meldungen, Bericht nach dem Ende, Abbruch, Fehler des Aufrufs und des Laufs.

interface

uses
  System.SysUtils,
  System.SyncObjs,
  DUnitX.TestFramework,
  Atlas.Common.Compiler.Contract,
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
    FJob: TLinterCorpusJob;
    function Host: TCorpusJobHost;
    /// <summary>Anfrage zum Starten mit FList.</summary>
    function Start: TCorpusJobRequest;
    /// <summary>Antwort auf status true.</summary>
    function Status(out AFailed: Boolean): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Startet den eigenen Server mit --run-corpus; nach dem Ende nennt der Stand den Bericht.</summary>
    [Test]
    procedure StartsServerAndReports;
    /// <summary>Während eines Laufs startet kein zweiter; der Stand nennt die letzten Meldungen.</summary>
    [Test]
    procedure RunsOnlyOneAtATime;
    /// <summary>cancel beendet den Prozess; danach lässt sich neu starten.</summary>
    [Test]
    procedure CancelStopsTheRun;
    /// <summary>Fehlende oder ungültige Liste und fehlender Vorlauf: Meldung, kein Prozess.</summary>
    [Test]
    procedure BadRequestStartsNothing;
    /// <summary>Ordner der Projekte prüft der Aufrufer; Repositorys liegen immer neben der Liste.</summary>
    [Test]
    procedure AsksForProjectFolders;
    /// <summary>Exit-Code 3: gescheitert mit den Meldungen des Laufs.</summary>
    [Test]
    procedure FailedRunShowsMessages;
    /// <summary>Ohne Lauf in diesem Server nennt der Stand den letzten Bericht neben der Liste.</summary>
    [Test]
    procedure StatusWithoutRunShowsLastReport;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  Atlas.Tests.Files,
  Atlas.Common.Findings.Output;

const
  cReport = '2 Projekte';

type
  /// <summary>Gestellter Prozess: meldet zwei Zeilen, wartet auf ARelease, schreibt den Bericht nach --output.
  /// </summary>
  TFakeProcess = class(TInterfacedObject, ICompilerProcess)
  private
    FOnStart: TProc<string>;
    FRelease: TEvent;
    FExitCode: Integer;
    FCancelled: Boolean;
  public
    constructor Create(const AOnStart: TProc<string>; ARelease: TEvent; AExitCode: Integer);
    function Run(const ARequest: TCompilerRequest; const AOnLine: TCompilerLineEvent): Integer;
    procedure Cancel;
  end;

constructor TFakeProcess.Create(const AOnStart: TProc<string>; ARelease: TEvent; AExitCode: Integer);
begin
  inherited Create;
  FOnStart := AOnStart;
  FRelease := ARelease;
  FExitCode := AExitCode;
end;

function TFakeProcess.Run(const ARequest: TCompilerRequest; const AOnLine: TCompilerLineEvent): Integer;
begin
  AOnLine('[1/2] eigen fertig');
  AOnLine('[2/2] Indy fertig');
  FOnStart(ARequest.Executable + ' ' + string.Join(' ', ARequest.Arguments));
  FRelease.WaitFor(10000);
  if FCancelled then
  begin
    raise ECompilerCancelled.Create('abgebrochen');
  end;
  Result := FExitCode;
  if Result <> TFindingsOutput.cExitFailure then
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
  FCalls := nil;
end;

function TLinterCorpusJobTests.Host: TCorpusJobHost;
begin
  Result.Server := 'AtlasServer';
  Result.NewProcess :=
    function: ICompilerProcess
    begin
      Result := TFakeProcess.Create(
        procedure(ACall: string)
        begin
          FCalls := FCalls + [ACall];
          FStarted.SetEvent;
        end, FRelease, FExitCode);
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
  Assert.AreEqual(Format('AtlasServer --run-corpus %s --output %s --compare %s', [FList,
    TPath.Combine(FFolder, 'korpus.report.txt'), mCompare]), FCalls[0]);
  mText := Status(mFailed);
  Assert.IsFalse(mFailed, mText);
  Assert.Contains(mText, cReport);
  Assert.Contains(mText, FList);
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

procedure TLinterCorpusJobTests.AsksForProjectFolders;
var
  mFailed: Boolean;
  mRequest: TCorpusJobRequest;
  mAsked: string;
begin
  mAsked := '';
  mRequest := Start;
  mRequest.CheckFolder :=
    procedure(AFolder: string)
    begin
      mAsked := mAsked + ExtractFileName(AFolder) + ' ';
      raise EFileNotFoundException.Create('nicht erlaubt');
    end;
  Assert.WillRaise(
    procedure
    begin
      FJob.Run(mRequest, mFailed);
    end, EFileNotFoundException);
  Assert.AreEqual('Eigen ', mAsked);
  FJob.WaitIdle;
  Assert.AreEqual(0, Integer(Length(FCalls)));
end;

procedure TLinterCorpusJobTests.FailedRunShowsMessages;
var
  mFailed: Boolean;
  mText: string;
begin
  FExitCode := TFindingsOutput.cExitFailure;
  FJob.Run(Start, mFailed);
  FJob.WaitIdle;
  mText := Status(mFailed);
  Assert.IsTrue(mFailed);
  Assert.Contains(mText, '[2/2] Indy fertig');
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
