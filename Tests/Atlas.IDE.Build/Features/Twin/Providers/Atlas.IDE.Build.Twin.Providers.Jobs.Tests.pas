unit Atlas.IDE.Build.Twin.Providers.Jobs.Tests;

// Hintergrundarbeit des Bau-Zwillings (#2303): Der Test hält die Aufträge fest und führt sie selbst aus. Was Kopie und
// Testlauf tun, prüfen die Tests von Internals.Snapshot und Internals.TestRun.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Build.Framework.MatrixRows.Contract,
  Atlas.IDE.Build.Twin.Contract.Run,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Build.Twin.Contract,
  Atlas.IDE.Build.Twin.Contract.Jobs;

type
  /// <summary>IDE mit einer ungespeicherten Datei und einem ungespeicherten Projekt.</summary>
  TFakeTwinBuffers = class(TInterfacedObject, IAtlasTwinBuffers)
  private
    FFileName: string;
    FReads: Integer;
  public
    /// <inheritdoc/>
    function Unsaved: TArray<TAtlasTwinBuffer>;
    /// <inheritdoc/>
    function UnsavedProjects: TArray<string>;
  end;

  /// <summary>Prozessläufer, der nichts startet und Abbruch meldet, sobald er verlangt ist.</summary>
  TFakeTwinRunner = class(TInterfacedObject, IAtlasVcsRunner)
  private
    FCancelled: TFunc<Boolean>;
  public
    /// <summary>ACancelled = Abbruchfrage des Auftrags.</summary>
    constructor Create(const ACancelled: TFunc<Boolean>);
    /// <inheritdoc/>
    function Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTwinJobsTests = class
  private
    FFolder: string;
    FJobs: IAtlasTwinJobs;
    FBuffers: TFakeTwinBuffers;
    FBuffersRef: IAtlasTwinBuffers;
    FSnapshot: Boolean;
    /// <summary>Der Hintergrund nimmt keine Arbeit an.</summary>
    FStopped: Boolean;
    FWorks: TList<TProc>;
    FDones: TList<TProc>;
    FMessages: TList<string>;
    /// <summary>Abbruchfrage der zuletzt geöffneten Arbeitskopie.</summary>
    FCancelled: TFunc<Boolean>;
    FPrepared: TAtlasTwinPrepared;
    FPreparedCount: Integer;
    FRow: TAtlasMatrixRow;
    FSavedLanguage: TAtlasLanguage;
    /// <summary>Dienste mit dem Stand der Felder.</summary>
    function Host: TAtlasTwinJobsHost;
    /// <summary>Projekt im Testordner.</summary>
    function ProjectFile: string;
    /// <summary>Bereitet einen Lauf für ProjectFile vor.</summary>
    procedure Prepare;
    /// <summary>Führt den Auftrag AIndex aus und stellt sein Ergebnis zu.</summary>
    procedure Perform(AIndex: Integer);
    /// <summary>Startet einen Testlauf.</summary>
    procedure RunTests;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WithoutSnapshotTheProjectItselfIsBuilt;
    [Test]
    procedure CopyHoldsUnsavedTextAndNamesUnsavedProjects;
    [Test]
    procedure FailedPreparationNamesNoProjects;
    [Test]
    procedure RefusedWorkStillEnds;
    [Test]
    procedure CancelReachesTheRunningWork;
    [Test]
    procedure NextWorkEndsThePreviousOne;
    [Test]
    procedure FreedJobsEndTheRunningWork;
    [Test]
    procedure CancelledTestsHaveAReason;
    [Test]
    procedure RefusedTestsStillEnd;
  end;

implementation

uses
  System.IOUtils,
  Atlas.IDE.Build.Twin.Providers.Jobs,
  Atlas.Tests.TempFolder;

{ TFakeTwinBuffers }

function TFakeTwinBuffers.Unsaved: TArray<TAtlasTwinBuffer>;
begin
  Inc(FReads);
  Result := nil;
  SetLength(Result, 1);
  Result[0].FileName := FFileName;
  Result[0].Content := TEncoding.UTF8.GetBytes('unit Neu;');
end;

function TFakeTwinBuffers.UnsavedProjects: TArray<string>;
begin
  Result := TArray<string>.Create('Andere.dproj');
end;

{ TFakeTwinRunner }

constructor TFakeTwinRunner.Create(const ACancelled: TFunc<Boolean>);
begin
  inherited Create;
  FCancelled := ACancelled;
end;

function TFakeTwinRunner.Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
  ATimeoutMs: Cardinal): TAtlasVcsRunResult;
var
  mOutcome: TAtlasVcsOutcome;
begin
  mOutcome := TAtlasVcsOutcome.ToolMissing;
  if FCancelled() then
  begin
    mOutcome := TAtlasVcsOutcome.Cancelled;
  end;
  Result := TAtlasVcsRunResult.Make(mOutcome, -1, nil);
end;

{ TAtlasTwinJobsTests }

procedure TAtlasTwinJobsTests.SetUp;
begin
  FSavedLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-twinjobs-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  ForceDirectories(ExtractFileDir(ProjectFile));
  TFile.WriteAllText(ProjectFile, '<DCCReference Include="Neu.pas"/>');
  FWorks := TList<TProc>.Create;
  FDones := TList<TProc>.Create;
  FMessages := TList<string>.Create;
  FBuffers := TFakeTwinBuffers.Create;
  FBuffersRef := FBuffers;
  FBuffers.FFileName := TPath.Combine(ExtractFileDir(ProjectFile), 'Neu.pas');
  FSnapshot := True;
  FStopped := False;
  FPreparedCount := 0;
  FPrepared := Default(TAtlasTwinPrepared);
  FRow := Default(TAtlasMatrixRow);
  FJobs := TAtlasTwinJobs.Create(Host);
end;

procedure TAtlasTwinJobsTests.TearDown;
begin
  FJobs := nil;
  FBuffersRef := nil;
  FCancelled := nil;
  FPrepared := Default(TAtlasTwinPrepared);
  FRow := Default(TAtlasMatrixRow);
  FreeAndNil(FWorks);
  FreeAndNil(FDones);
  FreeAndNil(FMessages);
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
  TAtlasStrings.Language := FSavedLanguage;
end;

function TAtlasTwinJobsTests.ProjectFile: string;
begin
  Result := TPath.Combine(TPath.Combine(FFolder, 'App'), 'App.dproj');
end;

function TAtlasTwinJobsTests.Host: TAtlasTwinJobsHost;
begin
  Result := Default(TAtlasTwinJobsHost);
  Result.Snapshot := function: Boolean begin Result := FSnapshot; end;
  Result.CopiesFolder := TPath.Combine(FFolder, 'Kopien');
  Result.Buffers := FBuffersRef;
  Result.Background :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := not FStopped;
      if Result then
      begin
        FWorks.Add(AWork);
        FDones.Add(ADone);
      end;
    end;
  Result.OpenCopy :=
    function(const AFolder: string; const ACancelled: TFunc<Boolean>): IAtlasVersionControl
    begin
      FCancelled := ACancelled;
      Result := nil;
    end;
  Result.NewRunner :=
    function(const ACancelled: TFunc<Boolean>): IAtlasVcsRunner
    begin
      FCancelled := ACancelled;
      Result := TFakeTwinRunner.Create(ACancelled);
    end;
  Result.Message := procedure(AText: string) begin FMessages.Add(AText); end;
end;

procedure TAtlasTwinJobsTests.Prepare;
begin
  FJobs.Prepare(ProjectFile,
    procedure(const APrepared: TAtlasTwinPrepared)
    begin
      Inc(FPreparedCount);
      FPrepared := APrepared;
    end);
end;

procedure TAtlasTwinJobsTests.Perform(AIndex: Integer);
begin
  FWorks[AIndex]();
  FDones[AIndex]();
end;

procedure TAtlasTwinJobsTests.RunTests;
var
  mBuilt: TAtlasMatrixRow;
begin
  mBuilt := Default(TAtlasMatrixRow);
  mBuilt.Combo.Project := 'Kasse.Tests.dproj';
  mBuilt.Output := 'Kasse.Tests.exe';
  FJobs.RunTests(mBuilt,
    procedure(const ARow: TAtlasMatrixRow)
    begin
      FRow := ARow;
    end);
end;

procedure TAtlasTwinJobsTests.WithoutSnapshotTheProjectItselfIsBuilt;
begin
  FSnapshot := False;
  Prepare;
  Assert.AreEqual(1, FPreparedCount, 'ohne Umweg über den Hintergrund');
  Assert.AreEqual(ProjectFile, FPrepared.Project);
  Assert.AreEqual('', FPrepared.Root);
  Assert.AreEqual('', FPrepared.Error);
  Assert.AreEqual(0, Integer(FWorks.Count));
  Assert.AreEqual(0, FBuffers.FReads, 'die IDE wird nicht gefragt');
end;

procedure TAtlasTwinJobsTests.CopyHoldsUnsavedTextAndNamesUnsavedProjects;
begin
  Prepare;
  Assert.AreEqual(0, FPreparedCount, 'erst der Hintergrund');
  Perform(0);
  Assert.AreEqual(1, FPreparedCount);
  Assert.AreEqual('', FPrepared.Error);
  Assert.AreEqual(ExtractFileDir(ProjectFile), FPrepared.Root);
  Assert.IsTrue(FPrepared.Copy.StartsWith(TPath.Combine(FFolder, 'Kopien')), FPrepared.Copy);
  Assert.AreEqual('unit Neu;', TFile.ReadAllText(TPath.Combine(FPrepared.Copy, 'Neu.pas')));
  Assert.AreEqual(1, Integer(FMessages.Count));
  Assert.Contains(FMessages[0], 'Andere.dproj');
end;

procedure TAtlasTwinJobsTests.FailedPreparationNamesNoProjects;
begin
  TFile.Delete(ProjectFile);
  Prepare;
  Perform(0);
  Assert.AreNotEqual('', FPrepared.Error);
  Assert.AreEqual(0, Integer(FMessages.Count));
end;

procedure TAtlasTwinJobsTests.RefusedWorkStillEnds;
begin
  FStopped := True;
  Prepare;
  Assert.AreEqual(1, FPreparedCount, 'sonst wartete der Ablauf für immer');
  Assert.AreNotEqual('', FPrepared.Error);
end;

procedure TAtlasTwinJobsTests.CancelReachesTheRunningWork;
begin
  Prepare;
  FWorks[0]();
  Assert.IsFalse(FCancelled());
  FJobs.Cancel;
  Assert.IsTrue(FCancelled());
end;

procedure TAtlasTwinJobsTests.NextWorkEndsThePreviousOne;
var
  mFirst: TFunc<Boolean>;
begin
  RunTests;
  mFirst := FCancelled;
  RunTests;
  Assert.IsTrue(mFirst());
  Assert.IsFalse(FCancelled());
end;

procedure TAtlasTwinJobsTests.FreedJobsEndTheRunningWork;
begin
  RunTests;
  FJobs := nil;
  Assert.IsTrue(FCancelled(), 'der Thread kann den Anbieter überleben');
end;

procedure TAtlasTwinJobsTests.CancelledTestsHaveAReason;
begin
  RunTests;
  FJobs.Cancel;
  Perform(0);
  Assert.IsTrue(FRow.IsTestRun);
  Assert.IsTrue(FRow.State = TAtlasMatrixState.NotBuilt);
  Assert.Contains(FRow.Reason, 'abgebrochen');
end;

procedure TAtlasTwinJobsTests.RefusedTestsStillEnd;
begin
  FStopped := True;
  RunTests;
  Assert.IsTrue(FRow.IsTestRun);
  Assert.Contains(FRow.Reason, 'abgebrochen');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTwinJobsTests);

end.
