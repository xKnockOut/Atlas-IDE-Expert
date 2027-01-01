/// <summary>Tests von Mcp.Internals.TestStates: einen Stand bauen und seine Tests laufen lassen (#3932).</summary>
/// <remarks>
/// Kleines Testprojekt in einem Repository und seiner Arbeitskopie; Compiler, IDE und Testprogramm sind Attrappen, der
/// Bau legt die Test-EXE als leere Datei an.</remarks>
unit Mcp.Internals.TestStates.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Compiler.Contract.IdeBuild,
  Mcp.Contract.TestStates,
  Mcp.Internals.TestStates,
  Mcp.Internals.TestTools;

type
  /// <summary>Tests der Klasse TMcpTestStates.</summary>
  [TestFixture]
  TMcpTestStatesTests = class
  private
    /// <summary>Ordner mit Repository und Arbeitskopie.</summary>
    FRoot: string;
    /// <summary>Bericht des Testprogramms.</summary>
    FReport: string;
    /// <summary>Bisherige Bauten.</summary>
    FBuilds: TArray<string>;
    /// <summary>Ergebnis des Kommandozeilen-Compilers.</summary>
    FCommandLine: TMcpCommandLineBuild;
    /// <summary>Baut die IDE ohne Fehler?</summary>
    FIdeSuccess: Boolean;
    /// <summary>Grund, aus dem die IDE nicht baut; '' = sie baut.</summary>
    FIdeError: string;
    /// <summary>Abbruchwunsch.</summary>
    FCancelled: Boolean;
    /// <summary>Stand der Uhr in Millisekunden.</summary>
    FClock: UInt64;
    /// <summary>So lange dauern Bau und Testlauf eines Stands auf dieser Uhr.</summary>
    FProbeMs: Cardinal;
    /// <summary>So lange hat die Probe bisher gewartet, in Millisekunden.</summary>
    FWaited: Integer;
    /// <summary>Nach so viel Warten kommt der Abbruchwunsch; 0 = nie.</summary>
    FCancelAfter: Integer;
    /// <summary>Pfad AName im Repository.</summary>
    function Origin(const AName: string): string;
    /// <summary>Pfad AName in der Arbeitskopie.</summary>
    function Copied(const AName: string): string;
    /// <summary>Baut ATarget über die Attrappe der IDE.</summary>
    function BuildInIde(const ATarget: TMcpTestTarget; AFull, APatient: Boolean): TIdeBuild;
    /// <summary>Optionen der Suche.</summary>
    function Options: TMcpTestStateOptions;
    /// <summary>Attrappen von Compiler, IDE und Testprogramm.</summary>
    function Services: TMcpTestStateServices;
    /// <summary>Der Stand in der Arbeitskopie.</summary>
    function State: TMcpTestState;
    /// <summary>Schreibt das Testprojekt der Arbeitskopie mit den bedingten Symbolen ADefines.</summary>
    procedure WriteDefines(const ADefines: string);
    /// <summary>Baut und testet den Stand mit einer neuen Probe.</summary>
    function Probe(out ADetail: string): TMcpTestOutcome;
  public
    /// <summary>Repository und Arbeitskopie mit dem Testprojekt, alles baut, der Test ist grün.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Räumt den Ordner weg.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Alle gewählten Tests grün: Stand grün, gebaut in der Arbeitskopie.</summary>
    [Test]
    procedure PassedTestsAreGreen;
    /// <summary>Ein roter Test genügt; die Meldung nennt ihn.</summary>
    [Test]
    procedure FailedTestIsRed;
    /// <summary>Der Stand baut nicht: unbekannt mit dem ersten Fehler, kein Testlauf.</summary>
    [Test]
    procedure BuildErrorIsUnknown;
    /// <summary>Ohne nutzbaren Kommandozeilen-Compiler baut die IDE; ab dem zweiten Bau wartet sie länger auf die
    /// Übernahme.</summary>
    [Test]
    procedure IdeBuildsWithoutCommandLine;
    /// <summary>Kein Testprojekt in diesem Stand, die Tests fehlen dort oder sind übergangen: unbekannt.</summary>
    [Test]
    procedure MissingProjectOrTestsAreUnknown;
    /// <summary>Test läuft nicht von selbst zu Ende: unbekannt; ebenso ohne Bericht.</summary>
    [Test]
    procedure HangingOrSilentRunIsUnknown;
    /// <summary>Ausgabeordner außerhalb der Arbeitskopie: nichts bauen, sonst überschriebe der Bau fremde Dateien.
    /// </summary>
    [Test]
    procedure OutputOutsideCopyIsUnknown;
    /// <summary>In der IDE auch nicht mit DCUs außerhalb oder mit Suchpfaden ins Repository.</summary>
    [Test]
    procedure IdeBuildsOnlyInsideCopy;
    /// <summary>Die DCU einer Unit, die es im nächsten Stand nicht mehr gibt, verschwindet vor dem Bau.</summary>
    [Test]
    procedure UnitsOfThePreviousStateAreDropped;
    /// <summary>Die Ressource neben der Projektdatei fehlt oft in Git: aus dem Repository übernommen.</summary>
    [Test]
    procedure MissingResourceIsCopied;
    /// <summary>Andere Projektoptionen als beim vorigen Bau: alles neu bauen, bis das einmal gelingt.</summary>
    [Test]
    procedure ChangedOptionsBuildEverything;
    /// <summary>Ging ein Stand so schnell, dass die Dateien des nächsten denselben Zeitstempel bekämen, wartet die
    /// Probe den Rest ab.</summary>
    [Test]
    procedure QuickStateWaitsForNextStamp;
    /// <summary>Ein Abbrechen beendet auch das Warten.</summary>
    [Test]
    procedure CancelEndsWaiting;
    /// <summary>Fällt die IDE nach einem Bau aus, sind die übrigen Stände unbekannt und sie wird nicht mehr gefragt;
    /// vor dem ersten Bau endet die Suche.</summary>
    [Test]
    procedure IdeGoneKeepsEarlierResults;
    /// <summary>Bibliothekspfad mit Quelltexten des Repositorys: Die IDE baut nicht.</summary>
    [Test]
    procedure LibraryPathIntoRepositoryStopsIde;
    /// <summary>Compiler oder Testprogramm starten nicht: dieser Stand ist unbekannt mit dem Grund.</summary>
    [Test]
    procedure FailedStartIsUnknown;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Process.Contract,
  Atlas.Tests.FakeTestProgram,
  Atlas.Tests.FakeTestProject,
  Atlas.Tests.TempFolder,
  Mcp.Contract.Errors;

const
  /// <summary>So lange liegen zwei Stände auseinander: Auflösung der Zeitstempel in den DCUs mit Reserve.</summary>
  cStampMs = 2100;

type
  /// <summary>Bau, der seine Zahl der Aufrufe meldet und bei Erfolg die EXE anlegt.</summary>
  TFakeBuilds = class(TInterfacedObject, IMcpCommandLineBuilds)
  private
    /// <summary>Beantwortet einen Auftrag.</summary>
    FOnBuild: TFunc<TMcpCommandLineBuildRequest, TMcpCommandLineBuild>;
  public
    /// <summary>Bau, der AOnBuild ruft.</summary>
    constructor Create(const AOnBuild: TFunc<TMcpCommandLineBuildRequest, TMcpCommandLineBuild>);
    /// <inheritdoc/>
    function Build(const ARequest: TMcpCommandLineBuildRequest): TMcpCommandLineBuild;
  end;

constructor TFakeBuilds.Create(const AOnBuild: TFunc<TMcpCommandLineBuildRequest, TMcpCommandLineBuild>);
begin
  inherited Create;
  FOnBuild := AOnBuild;
end;

function TFakeBuilds.Build(const ARequest: TMcpCommandLineBuildRequest): TMcpCommandLineBuild;
begin
  Result := FOnBuild(ARequest);
end;

/// <summary>Legt die Test-EXE in AFolder als leere Datei an.</summary>
procedure WriteExecutable(const AFolder: string);
begin
  ForceDirectories(AFolder);
  TFile.WriteAllText(TPath.Combine(AFolder, 'Pruefung.exe'), '');
end;

{ TMcpTestStatesTests }

procedure TMcpTestStatesTests.Setup;
begin
  FRoot := TPath.Combine(TPath.GetTempPath, 'atlas-states-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  TFakeTestProject.Write(TPath.Combine(FRoot, 'repo'), TFakeTestProject.cExeOutput);
  TFakeTestProject.Write(TPath.Combine(FRoot, 'copy'), TFakeTestProject.cExeOutput);
  FReport := TFakeTestProgram.Report(['Gruen'], [], []);
  FBuilds := nil;
  FCommandLine := Default(TMcpCommandLineBuild);
  FCommandLine.Usable := True;
  FCommandLine.Success := True;
  FIdeSuccess := True;
  FIdeError := '';
  FCancelled := False;
  FClock := 0;
  FProbeMs := cStampMs;
  FWaited := 0;
  FCancelAfter := 0;
end;

procedure TMcpTestStatesTests.TearDown;
begin
  TTestTempFolder.Remove(FRoot);
  FReport := '';
  FIdeError := '';
  FBuilds := nil;
  FCommandLine := Default(TMcpCommandLineBuild);
end;

function TMcpTestStatesTests.Origin(const AName: string): string;
begin
  Result := TPath.Combine(TPath.Combine(FRoot, 'repo'), AName.Replace('/', PathDelim));
end;

function TMcpTestStatesTests.Copied(const AName: string): string;
begin
  Result := TPath.Combine(TPath.Combine(FRoot, 'copy'), AName.Replace('/', PathDelim));
end;

function TMcpTestStatesTests.BuildInIde(const ATarget: TMcpTestTarget; AFull, APatient: Boolean): TIdeBuild;
begin
  FBuilds := FBuilds + [Format('ide%s|%s|%s', [IfThen(AFull, '-B'), ATarget.Project, BoolToStr(APatient, True)])];
  if FIdeError <> '' then
  begin
    raise EMcpToolError.Create(FIdeError);
  end;
  Result := Default(TIdeBuild);
  Result.Success := FIdeSuccess;
  if FIdeSuccess then
  begin
    WriteExecutable(ATarget.WorkingDir);
  end;
end;

function TMcpTestStatesTests.Options: TMcpTestStateOptions;
const
  /// <summary>Zeitlimit für ein Programm, das nicht endet.</summary>
  cShortTimeoutMs = 50;
begin
  Result := Default(TMcpTestStateOptions);
  Result.Project := Origin(TFakeTestProject.cProject);
  if FReport = TFakeTestProgram.cHangs then
  begin
    Result.TimeoutMs := cShortTimeoutMs;
  end;
  Result.Cancelled :=
    function: Boolean
    begin
      Result := FCancelled;
    end;
end;

function TMcpTestStatesTests.Services: TMcpTestStateServices;
begin
  Result.NewProcess :=
    function: IProcessRunner
    begin
      Result := TFakeTestProgram.Create(FReport);
    end;
  Result.CommandLine := TFakeBuilds.Create(
    function(ARequest: TMcpCommandLineBuildRequest): TMcpCommandLineBuild
    begin
      if FCommandLine.Usable then
      begin
        FBuilds := FBuilds + ['dcc' + IfThen(ARequest.Full, '-B') + '|' + ARequest.Project];
      end;
      Inc(FClock, FProbeMs);
      if FCommandLine.Success then
      begin
        WriteExecutable(ARequest.OutputDir);
      end;
      Result := FCommandLine;
    end);
  Result.IdeBuild := BuildInIde;
  Result.Ticks :=
    function: UInt64
    begin
      Result := FClock;
    end;
  Result.Wait :=
    procedure(AMs: Cardinal)
    begin
      Inc(FClock, AMs);
      Inc(FWaited, AMs);
      FCancelled := FCancelled or (FWaited = FCancelAfter);
    end;
end;

function TMcpTestStatesTests.State: TMcpTestState;
begin
  Result.Folder := TPath.Combine(FRoot, 'copy');
  Result.Origin := TPath.Combine(FRoot, 'repo');
  Result.Tests := ['U.TFix'];
end;

procedure TMcpTestStatesTests.WriteDefines(const ADefines: string);
begin
  TFakeTestProject.WriteWith(TPath.Combine(FRoot, 'copy'), TFakeTestProject.cExeOutput,
    '<DCC_Define>' + ADefines + '</DCC_Define>');
end;

function TMcpTestStatesTests.Probe(out ADetail: string): TMcpTestOutcome;
begin
  Result := TMcpTestStates.Probe(Options, Services)(State, ADetail);
end;

procedure TMcpTestStatesTests.PassedTestsAreGreen;
var
  mDetail: string;
begin
  Assert.AreEqual(Ord(TMcpTestOutcome.Green), Ord(Probe(mDetail)), mDetail);
  Assert.AreEqual('', mDetail);
  Assert.AreEqual('dcc|' + Copied(TFakeTestProject.cProject), FBuilds[0]);
  Assert.IsTrue(FileExists(Copied('Tests/Win32/Debug/Pruefung.exe')));
  Assert.IsFalse(FileExists(Origin('Tests/Win32/Debug/Pruefung.exe')), 'Repository unberührt');
end;

procedure TMcpTestStatesTests.FailedTestIsRed;
var
  mDetail: string;
begin
  FReport := TFakeTestProgram.Report(['Gruen'], ['Rot'], []);
  Assert.AreEqual(Ord(TMcpTestOutcome.Red), Ord(Probe(mDetail)));
  Assert.Contains(mDetail, 'TFix.Rot');
  Assert.Contains(mDetail, 'Expected 3 but got 4');
end;

procedure TMcpTestStatesTests.BuildErrorIsUnknown;
var
  mDetail: string;
  mMessage: TCompilerMessage;
begin
  FReport := '';
  FCommandLine.Success := False;
  mMessage := Default(TCompilerMessage);
  mMessage.Severity := TCompilerSeverity.Hint;
  mMessage.Text := 'Nur ein Hinweis';
  FCommandLine.Messages := [mMessage];
  mMessage.FileName := Copied('Tests/Lager.pas');
  mMessage.Line := 11;
  mMessage.Severity := TCompilerSeverity.Error;
  mMessage.Code := 'E2003';
  mMessage.Text := 'Undeclared identifier';
  FCommandLine.Messages := FCommandLine.Messages + [mMessage];
  Assert.AreEqual(Ord(TMcpTestOutcome.Unknown), Ord(Probe(mDetail)));
  Assert.Contains(mDetail, 'Lager.pas:12 E2003 Undeclared identifier');
end;

procedure TMcpTestStatesTests.IdeBuildsWithoutCommandLine;
var
  mDetail: string;
  mProbe: TMcpTestStateProbe;
begin
  FCommandLine := Default(TMcpCommandLineBuild);
  mProbe := TMcpTestStates.Probe(Options, Services);
  Assert.AreEqual(Ord(TMcpTestOutcome.Green), Ord(mProbe(State, mDetail)), mDetail);
  FIdeSuccess := False;
  Assert.AreEqual(Ord(TMcpTestOutcome.Unknown), Ord(mProbe(State, mDetail)));
  Assert.AreEqual(2, Integer(Length(FBuilds)));
  Assert.AreEqual('ide|' + Copied(TFakeTestProject.cProject) + '|False', FBuilds[0]);
  Assert.AreEqual('ide|' + Copied(TFakeTestProject.cProject) + '|True', FBuilds[1]);
end;

procedure TMcpTestStatesTests.MissingProjectOrTestsAreUnknown;
var
  mMissing, mSkipped, mNoProject: string;
begin
  FReport := TFakeTestProgram.Report([], [], []);
  Assert.AreEqual(Ord(TMcpTestOutcome.Unknown), Ord(Probe(mMissing)));
  Assert.IsNotEmpty(mMissing);
  FReport := TFakeTestProgram.Report([], [], ['Spaeter']);
  Assert.AreEqual(Ord(TMcpTestOutcome.Unknown), Ord(Probe(mSkipped)));
  Assert.AreEqual(mMissing, mSkipped);
  TFile.Delete(Copied(TFakeTestProject.cProject));
  Assert.AreEqual(Ord(TMcpTestOutcome.Unknown), Ord(Probe(mNoProject)));
  Assert.Contains(mNoProject, 'Pruefung.dproj');
end;

procedure TMcpTestStatesTests.HangingOrSilentRunIsUnknown;
var
  mHangs, mSilent: string;
begin
  FReport := TFakeTestProgram.cHangs;
  Assert.AreEqual(Ord(TMcpTestOutcome.Unknown), Ord(Probe(mHangs)));
  Assert.IsNotEmpty(mHangs);
  FReport := '';
  Assert.AreEqual(Ord(TMcpTestOutcome.Unknown), Ord(Probe(mSilent)));
  Assert.IsNotEmpty(mSilent);
  Assert.AreNotEqual(mHangs, mSilent);
end;

procedure TMcpTestStatesTests.OutputOutsideCopyIsUnknown;
var
  mDetail: string;
begin
  TFakeTestProject.Write(TPath.Combine(FRoot, 'copy'), Origin('Ausgabe'));
  Assert.AreEqual(Ord(TMcpTestOutcome.Unknown), Ord(Probe(mDetail)));
  Assert.Contains(mDetail, 'Ausgabe');
  Assert.AreEqual(0, Integer(Length(FBuilds)));
end;

procedure TMcpTestStatesTests.IdeBuildsOnlyInsideCopy;
var
  mDetail: string;
begin
  FCommandLine := Default(TMcpCommandLineBuild);
  TFakeTestProject.WriteWith(TPath.Combine(FRoot, 'copy'), TFakeTestProject.cExeOutput,
    '<DCC_DcuOutput>' + Origin('dcu') + '</DCC_DcuOutput>');
  Assert.AreEqual(Ord(TMcpTestOutcome.Unknown), Ord(Probe(mDetail)));
  Assert.Contains(mDetail, Origin('dcu'));
  TFakeTestProject.WriteWith(TPath.Combine(FRoot, 'copy'), TFakeTestProject.cExeOutput,
    '<DCC_UnitSearchPath>..\Source;' + Origin('Source') + '</DCC_UnitSearchPath>');
  Assert.AreEqual(Ord(TMcpTestOutcome.Unknown), Ord(Probe(mDetail)));
  Assert.Contains(mDetail, Origin('Source'));
  Assert.AreEqual(0, Integer(Length(FBuilds)), 'nichts gebaut');
  // Der Kommandozeilen-Compiler lenkt um, statt abzulehnen.
  FCommandLine.Usable := True;
  FCommandLine.Success := True;
  Assert.AreEqual(Ord(TMcpTestOutcome.Green), Ord(Probe(mDetail)), mDetail);
end;

procedure TMcpTestStatesTests.UnitsOfThePreviousStateAreDropped;
var
  mDetail: string;
  mProbe: TMcpTestStateProbe;
begin
  TFile.WriteAllText(Copied('Tests/Neu.pas'), 'unit Neu;');
  TFile.WriteAllText(Copied('Tests/Alt.pas'), 'unit Alt;');
  mProbe := TMcpTestStates.Probe(Options, Services);
  mProbe(State, mDetail);
  TFile.WriteAllText(Copied('Tests/Win32/Debug/Neu.dcu'), '');
  TFile.WriteAllText(Copied('Tests/Win32/Debug/Alt.dcu'), '');
  TFile.WriteAllText(Copied('Tests/Win32/Debug/Fremd.dcu'), '');
  TFile.Delete(Copied('Tests/Neu.pas'));
  mProbe(State, mDetail);
  Assert.IsFalse(FileExists(Copied('Tests/Win32/Debug/Neu.dcu')), 'Unit gibt es nicht mehr');
  Assert.IsTrue(FileExists(Copied('Tests/Win32/Debug/Alt.dcu')), 'unverändert, nicht neu bauen');
  Assert.IsTrue(FileExists(Copied('Tests/Win32/Debug/Fremd.dcu')), 'hatte nie einen Quelltext');
end;

procedure TMcpTestStatesTests.MissingResourceIsCopied;
var
  mDetail: string;
begin
  TFile.WriteAllText(Origin('Tests/Pruefung.res'), 'neu');
  Probe(mDetail);
  Assert.AreEqual('neu', TFile.ReadAllText(Copied('Tests/Pruefung.res')));
  TFile.WriteAllText(Copied('Tests/Pruefung.res'), 'aus Git');
  Probe(mDetail);
  Assert.AreEqual('aus Git', TFile.ReadAllText(Copied('Tests/Pruefung.res')), 'vorhandene bleibt');
end;

procedure TMcpTestStatesTests.ChangedOptionsBuildEverything;
var
  mDetail: string;
  mProbe: TMcpTestStateProbe;
  mIndex: Integer;
begin
  mProbe := TMcpTestStates.Probe(Options, Services);
  WriteDefines('ALT');
  mProbe(State, mDetail);
  mProbe(State, mDetail);
  WriteDefines('NEU');
  FCommandLine.Success := False;
  mProbe(State, mDetail);
  WriteDefines('ALT');
  mProbe(State, mDetail);
  FCommandLine.Success := True;
  mProbe(State, mDetail);
  mProbe(State, mDetail);
  Assert.AreEqual(6, Integer(Length(FBuilds)));
  for mIndex := 0 to High(FBuilds) do
  begin
    FBuilds[mIndex] := FBuilds[mIndex].Substring(0, FBuilds[mIndex].IndexOf('|'));
  end;
  // Der gescheiterte Bau mit NEU hinterlässt DCUs mit beiden Optionen.
  Assert.AreEqual('dcc dcc dcc-B dcc-B dcc-B dcc', string.Join(' ', FBuilds));
end;

procedure TMcpTestStatesTests.QuickStateWaitsForNextStamp;
var
  mDetail: string;
  mProbe: TMcpTestStateProbe;
begin
  mProbe := TMcpTestStates.Probe(Options, Services);
  mProbe(State, mDetail);
  Assert.AreEqual(0, FWaited, 'langsam genug');
  FProbeMs := cStampMs - 1500;
  mProbe(State, mDetail);
  Assert.AreEqual(1500, FWaited);
end;

procedure TMcpTestStatesTests.CancelEndsWaiting;
var
  mDetail: string;
  mProbe: TMcpTestStateProbe;
begin
  mProbe := TMcpTestStates.Probe(Options, Services);
  FProbeMs := 0;
  FCancelAfter := 300;
  mProbe(State, mDetail);
  Assert.AreEqual(FCancelAfter, FWaited);
end;

procedure TMcpTestStatesTests.IdeGoneKeepsEarlierResults;
var
  mDetail: string;
  mProbe: TMcpTestStateProbe;
begin
  FCommandLine := Default(TMcpCommandLineBuild);
  mProbe := TMcpTestStates.Probe(Options, Services);
  Assert.AreEqual(Ord(TMcpTestOutcome.Green), Ord(mProbe(State, mDetail)), mDetail);
  FIdeError := 'keine IDE';
  Assert.AreEqual(Ord(TMcpTestOutcome.Unknown), Ord(mProbe(State, mDetail)));
  Assert.AreEqual('keine IDE', mDetail);
  Assert.AreEqual(Ord(TMcpTestOutcome.Unknown), Ord(mProbe(State, mDetail)));
  Assert.AreEqual('keine IDE', mDetail);
  Assert.AreEqual(2, Integer(Length(FBuilds)), 'nicht noch einmal fragen');
  Assert.WillRaise(
    procedure
    begin
      Probe(mDetail);
    end, EMcpToolError);
end;

procedure TMcpTestStatesTests.LibraryPathIntoRepositoryStopsIde;
var
  mDetail: string;
begin
  FCommandLine := Default(TMcpCommandLineBuild);
  FCommandLine.RepositorySources := [Origin('Source')];
  Assert.AreEqual(Ord(TMcpTestOutcome.Unknown), Ord(Probe(mDetail)));
  Assert.Contains(mDetail, Origin('Source'));
  Assert.AreEqual(0, Integer(Length(FBuilds)));
end;

procedure TMcpTestStatesTests.FailedStartIsUnknown;
var
  mDetail: string;
  mServices: TMcpTestStateServices;
begin
  mServices := Services;
  mServices.NewProcess :=
    function: IProcessRunner
    begin
      raise EProcessError.Create('gesperrt');
    end;
  Assert.AreEqual(Ord(TMcpTestOutcome.Unknown),
    Ord(TMcpTestStates.Probe(Options, mServices)(State, mDetail)));
  Assert.AreEqual('gesperrt', mDetail);
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpTestStatesTests);

end.
