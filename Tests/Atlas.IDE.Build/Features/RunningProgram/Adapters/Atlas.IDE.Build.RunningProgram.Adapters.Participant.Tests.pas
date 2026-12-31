unit Atlas.IDE.Build.RunningProgram.Adapters.Participant.Tests;

// Teilnehmer „Laufendes Programm vor dem Build beenden“ (#551) mit gefälschten Prozessen und Antworten, ohne IDE:
// Rückfrage, Beenden, Abbruch mit Grund, Hinweis bei Packages und der Schritt der Übersicht (#2302).

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.RunningProgram.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasRunningProgramParticipantTests = class
  private
    FAnswer: TAtlasRunningPromptChoice;
    FAsked: string;
    FMessages: string;
    /// <summary>Host mit der Antwort FAnswer; Fragen und Meldungen landen in FAsked und FMessages.</summary>
    function Host: TAtlasRunningProgramHost;
  public
    /// <summary>Leert die Aufzeichnung.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt die Texte frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Nein: Der Build läuft, der Schritt nennt das weiterlaufende Programm.</summary>
    [Test]
    procedure KeepBuildsAndNotesFinding;
    /// <summary>Ja: beendet mit der Wartezeit, der Build läuft; den Schritt gibt es nur einmal.</summary>
    [Test]
    procedure StopEndsTheProcess;
    /// <summary>Lässt sich der Prozess nicht beenden, bricht der Compile mit Grund ab.</summary>
    [Test]
    procedure FailedStopCancelsWithReason;
    /// <summary>Ein Prozess im Debugger der IDE zählt nicht: keine Frage, kein Schritt.</summary>
    [Test]
    procedure DebuggedProcessIsIgnored;
    /// <summary>Geladenes Package: nur ein Hinweis, nichts wird beendet.</summary>
    [Test]
    procedure LoadedPackageOnlyNotes;
    /// <summary>Ohne Ausgabedatei gibt es auch keinen Schritt „nicht gelaufen“.</summary>
    [Test]
    procedure WithoutOutputNothingIsReported;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Contract.Participants,
  Atlas.Plugin.Build.Contract.Steps,
  Atlas.IDE.Build.RunningProgram.Adapters.Participant,
  Atlas.IDE.Build.RunningProgram.Internals.Plan;

const
  cExe = 'C:\P\Kasse.exe';
  cBpl = 'C:\P\Kasse.bpl';

type
  IFakeProcesses = interface(IAtlasRunningProcesses)
    ['{3C5F0E77-9B1A-4D26-8E40-71D2B6A9F358}']
    /// <summary>Aufrufe von Stop als „Kennung/Wartezeit;“.</summary>
    function Stopped: string;
  end;

  /// <summary>Ein Prozess mit Kennung 7, der cExe ist und cBpl geladen hat.</summary>
  TFakeProcesses = class(TInterfacedObject, IAtlasRunningProcesses, IFakeProcesses)
  private
    FStops: Boolean;
    FStopped: string;
  public
    /// <summary>AStops: Lässt sich der Prozess beenden?</summary>
    constructor Create(AStops: Boolean);
    /// <inheritdoc/>
    function Programs: TArray<TAtlasRunningProcess>;
    /// <inheritdoc/>
    function LoadingModule(const AFileName: string): TArray<TAtlasRunningProcess>;
    /// <inheritdoc/>
    function Stop(APid: Cardinal; AGraceMs: Integer): Boolean;
    /// <inheritdoc/>
    function OwnPid: Cardinal;
    /// <inheritdoc/>
    function Stopped: string;
  end;

{ TFakeProcesses }

constructor TFakeProcesses.Create(AStops: Boolean);
begin
  inherited Create;
  FStops := AStops;
end;

function TFakeProcesses.Programs: TArray<TAtlasRunningProcess>;
begin
  Result := [TAtlasRunningProcess.Create(7, cExe, 'Kasse.exe')];
end;

function TFakeProcesses.LoadingModule(const AFileName: string): TArray<TAtlasRunningProcess>;
begin
  Result := [TAtlasRunningProcess.Create(7, AFileName, 'Kasse.exe')];
end;

function TFakeProcesses.Stop(APid: Cardinal; AGraceMs: Integer): Boolean;
begin
  FStopped := FStopped + Format('%d/%d;', [APid, AGraceMs]);
  Result := FStops;
end;

function TFakeProcesses.OwnPid: Cardinal;
begin
  Result := 1;
end;

function TFakeProcesses.Stopped: string;
begin
  Result := FStopped;
end;

function ProjectOf(const AOutput: string): TAtlasCompileProject;
begin
  Result := Default(TAtlasCompileProject);
  Result.Kind := TAtlasCompileKind.Make;
  Result.OutputFile := AOutput;
end;

{ TAtlasRunningProgramParticipantTests }

function TAtlasRunningProgramParticipantTests.Host: TAtlasRunningProgramHost;
begin
  Result := Default(TAtlasRunningProgramHost);
  Result.Debugged :=
    function: TArray<Cardinal>
    begin
      Result := nil;
    end;
  Result.Ask :=
    function(const AProgram, AProcesses: string): TAtlasRunningPromptChoice
    begin
      FAsked := FAsked + AProgram + '|' + AProcesses;
      Result := FAnswer;
    end;
  Result.Message :=
    procedure(AText: string)
    begin
      FMessages := FMessages + AText;
    end;
end;

procedure TAtlasRunningProgramParticipantTests.Setup;
begin
  FAnswer := TAtlasRunningPromptChoice.Keep;
  FAsked := '';
  FMessages := '';
end;

procedure TAtlasRunningProgramParticipantTests.TearDown;
begin
  FAsked := '';
  FMessages := '';
end;

procedure TAtlasRunningProgramParticipantTests.KeepBuildsAndNotesFinding;
var
  mFake: IFakeProcesses;
  mParticipant: IAtlasCompileParticipant;
  mReason: string;
  mStep: TAtlasBuildStep;
begin
  mFake := TFakeProcesses.Create(True);
  mParticipant := TAtlasRunningProgramParticipant.Create(mFake, Host);
  Assert.IsFalse(mParticipant.CancelCompile(ProjectOf(cExe), mReason));
  Assert.AreEqual('Kasse.exe|Kasse.exe', FAsked);
  Assert.AreEqual('', mFake.Stopped);
  Assert.IsTrue(mParticipant.StepReport(ProjectOf(cExe), True, mStep));
  Assert.AreEqual(Ord(TAtlasBuildStepResult.Finding), Ord(mStep.Result));
end;

procedure TAtlasRunningProgramParticipantTests.StopEndsTheProcess;
var
  mFake: IFakeProcesses;
  mParticipant: IAtlasCompileParticipant;
  mReason: string;
  mStep: TAtlasBuildStep;
begin
  FAnswer := TAtlasRunningPromptChoice.Stop;
  mFake := TFakeProcesses.Create(True);
  mParticipant := TAtlasRunningProgramParticipant.Create(mFake, Host);
  Assert.IsFalse(mParticipant.CancelCompile(ProjectOf(cExe), mReason));
  Assert.AreEqual(Format('7/%d;', [TAtlasRunningProgram.cGraceMs]), mFake.Stopped);
  Assert.IsTrue(mParticipant.StepReport(ProjectOf(cExe), True, mStep));
  Assert.AreEqual(Ord(TAtlasBuildStepResult.Passed), Ord(mStep.Result));
  Assert.IsFalse(mParticipant.StepReport(ProjectOf(cExe), True, mStep), 'schon abgeholt');
end;

procedure TAtlasRunningProgramParticipantTests.FailedStopCancelsWithReason;
var
  mFake: IFakeProcesses;
  mParticipant: IAtlasCompileParticipant;
  mReason: string;
  mStep: TAtlasBuildStep;
begin
  FAnswer := TAtlasRunningPromptChoice.Stop;
  mFake := TFakeProcesses.Create(False);
  mParticipant := TAtlasRunningProgramParticipant.Create(mFake, Host);
  Assert.IsTrue(mParticipant.CancelCompile(ProjectOf(cExe), mReason));
  Assert.IsTrue(mReason.Contains('Kasse.exe'), mReason);
  Assert.IsTrue(mParticipant.StepReport(ProjectOf(cExe), True, mStep));
  Assert.AreEqual(Ord(TAtlasBuildStepResult.Cancelled), Ord(mStep.Result));
end;

procedure TAtlasRunningProgramParticipantTests.DebuggedProcessIsIgnored;
var
  mFake: IFakeProcesses;
  mHost: TAtlasRunningProgramHost;
  mParticipant: IAtlasCompileParticipant;
  mReason: string;
  mStep: TAtlasBuildStep;
begin
  mFake := TFakeProcesses.Create(True);
  mHost := Host;
  mHost.Debugged :=
    function: TArray<Cardinal>
    begin
      Result := [7];
    end;
  mParticipant := TAtlasRunningProgramParticipant.Create(mFake, mHost);
  Assert.IsFalse(mParticipant.CancelCompile(ProjectOf(cExe), mReason));
  Assert.AreEqual('', FAsked);
  Assert.IsFalse(mParticipant.StepReport(ProjectOf(cExe), True, mStep));
end;

procedure TAtlasRunningProgramParticipantTests.LoadedPackageOnlyNotes;
var
  mFake: IFakeProcesses;
  mParticipant: IAtlasCompileParticipant;
  mReason: string;
  mStep: TAtlasBuildStep;
begin
  mFake := TFakeProcesses.Create(True);
  mParticipant := TAtlasRunningProgramParticipant.Create(mFake, Host);
  Assert.IsFalse(mParticipant.CancelCompile(ProjectOf(cBpl), mReason));
  Assert.IsTrue(FMessages.Contains('Kasse.bpl'), FMessages);
  Assert.AreEqual('', mFake.Stopped);
  Assert.AreEqual('', FAsked);
  Assert.IsTrue(mParticipant.StepReport(ProjectOf(cBpl), True, mStep));
end;

procedure TAtlasRunningProgramParticipantTests.WithoutOutputNothingIsReported;
var
  mFake: IFakeProcesses;
  mParticipant: IAtlasCompileParticipant;
  mReason: string;
  mStep: TAtlasBuildStep;
begin
  mFake := TFakeProcesses.Create(True);
  mParticipant := TAtlasRunningProgramParticipant.Create(mFake, Host);
  Assert.IsFalse(mParticipant.CancelCompile(ProjectOf(''), mReason));
  Assert.IsFalse(mParticipant.StepReport(ProjectOf(''), False, mStep));
  Assert.IsTrue(mParticipant.StepReport(ProjectOf(cExe), False, mStep), 'nicht gelaufen');
  Assert.AreEqual(Ord(TAtlasBuildStepResult.Skipped), Ord(mStep.Result));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRunningProgramParticipantTests);

end.
