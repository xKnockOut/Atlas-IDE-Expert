unit Atlas.IDE.Build.InternalErrors.Hosting.Service.Tests;

// Hilfe bei internen Compilerfehlern in der IDE (#566), ohne IDE: Eine aufgezeichnete F2084-Meldung öffnet die Wahl der
// Schritte mit der betroffenen Unit; Schritt 1 löscht genau die .dcu der Unit und ihrer abhängigen Units; der Schritt, der
// zu einem Build ohne internen Fehler geführt hat, steht beim nächsten Mal oben. Der modale Dialog ist durch eine
// Wahl ersetzt (TAtlasInternalChooser); sein Aussehen gehört in den Handtest.

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Contract.InternalError,
  Atlas.IDE.Build.InternalErrors.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasInternalErrorsServiceTests = class
  private
    FEnabled: Boolean;
    FChoice: TAtlasInternalChoice;
    FChooserCalls: Integer;
    FChooserError: TAtlasInternalError;
    FChooserSteps: TArray<TAtlasFixStep>;
    FDcuFiles: TArray<string>;
    FDeleted: TArray<string>;
    FServerKnown: Boolean;
    FServerReplies: Boolean;
    FDependents: TArray<string>;
    FRebuilds: Integer;
    FRebuildClean: Boolean;
    FRebuildOk: Boolean;
    FRestarts: Integer;
    FRestartOk: Boolean;
    FMemoryAtRestart: string;
    FMemory: string;
    FReportFolder: string;
    FReportText: string;
    FReportProject: string;
    FMessages: TArray<string>;
    function Fatal(const AFileName: string): TArray<TAtlasCompilerMessage>;
    function Project(const ARequestedBy: string): TAtlasCompileProject;
    function Said(const AText: string): Boolean;
    procedure FillActionServices(var AServices: TAtlasInternalErrorServices);
    procedure FillStateServices(var AServices: TAtlasInternalErrorServices);
    procedure InstallServices;
    procedure ChooseStep(AStep: TAtlasFixStep);
    procedure Fail(const AFileName: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RecordedF2084OpensTheChoiceWithTheUnitAndTheDefaultOrder;
    [Test]
    procedure OrdinaryErrorsOpenNothing;
    [Test]
    procedure BackgroundCheckAndAssistantBuildsOpenNothing;
    [Test]
    procedure DisabledSettingOpensNothing;
    [Test]
    procedure DeleteStepDeletesExactlyTheDcusOfTheUnitAndItsDependents;
    [Test]
    procedure DeleteStepWithoutServerDeletesOnlyTheUnitAndSaysSo;
    [Test]
    procedure DeleteStepWithoutDcuFilesDoesNotRebuild;
    [Test]
    procedure DeleteStepRebuildsWithMakeAndCleanStepWithClean;
    [Test]
    procedure RestartStepWritesTheChoiceBeforeTheIdeEnds;
    [Test]
    procedure CancelledRestartForgetsTheChoice;
    [Test]
    procedure BuildWithoutInternalErrorRemembersTheStepAndOffersItFirst;
    [Test]
    procedure RememberedStepSurvivesARestartOfTheIde;
    [Test]
    procedure InternalErrorAfterAStepIsNotRememberedAndDoesNotReopenTheChoice;
    [Test]
    procedure RebuildThatDoesNotStartIsReportedAndForgotten;
    [Test]
    procedure ReportStepCreatesTheFolderWithoutSourceCode;
    [Test]
    procedure ExecuteWithoutErrorSaysSo;
    [Test]
    procedure ExecuteReopensTheChoice;
    [Test]
    procedure UninstallIgnoresLaterRuns;
  end;

implementation

uses
  Atlas.IDE.Build.InternalErrors.Hosting.Service,
  Atlas.IDE.Build.InternalErrors.Hosting.Texts;

const
  cProject = 'C:\P\App.dproj';
  cMainFile = 'C:\P\Src\Main.pas';

type
  /// <summary>Dateien der Hilfe im Speicher: schreibt den Bericht und das Gedächtnis in die Felder der Testklasse.
  /// </summary>
  TTestInternalFiles = class(TInterfacedObject, IAtlasInternalFiles)
  private
    FOwner: TAtlasInternalErrorsServiceTests;
  public
    constructor Create(AOwner: TAtlasInternalErrorsServiceTests);
    function MakeReport(const AFolderName, AReport, AProjectFile: string): string;
    function LoadMemory: string;
    procedure SaveMemory(const AText: string);
  end;

{ TTestInternalFiles }

constructor TTestInternalFiles.Create(AOwner: TAtlasInternalErrorsServiceTests);
begin
  inherited Create;
  FOwner := AOwner;
end;

function TTestInternalFiles.MakeReport(const AFolderName, AReport, AProjectFile: string): string;
begin
  FOwner.FReportFolder := AFolderName;
  FOwner.FReportText := AReport;
  FOwner.FReportProject := AProjectFile;
  Result := 'C:\Reports\' + AFolderName;
end;

function TTestInternalFiles.LoadMemory: string;
begin
  Result := FOwner.FMemory;
end;

procedure TTestInternalFiles.SaveMemory(const AText: string);
begin
  FOwner.FMemory := AText;
end;

{ TAtlasInternalErrorsServiceTests }

procedure TAtlasInternalErrorsServiceTests.Setup;
begin
  FEnabled := True;
  FChoice := Default(TAtlasInternalChoice);
  FChooserCalls := 0;
  FChooserError := Default(TAtlasInternalError);
  FChooserSteps := nil;
  FDcuFiles := TArray<string>.Create('C:\P\Win32\Debug\Main.dcu', 'C:\P\Win32\Debug\Forms.dcu',
    'C:\P\Win32\Debug\Util.dcu', 'C:\P\Win32\Debug\MainExtra.dcu');
  FDeleted := nil;
  FServerKnown := True;
  FServerReplies := True;
  FDependents := TArray<string>.Create('Forms');
  FRebuilds := 0;
  FRebuildClean := False;
  FRebuildOk := True;
  FRestarts := 0;
  FRestartOk := True;
  FMemoryAtRestart := '';
  FMemory := '';
  FReportFolder := '';
  FReportText := '';
  FReportProject := '';
  FMessages := nil;
  InstallServices;
end;

procedure TAtlasInternalErrorsServiceTests.TearDown;
begin
  TAtlasIdeInternalErrors.Uninstall;
  FChoice := Default(TAtlasInternalChoice);
  FChooserError := Default(TAtlasInternalError);
  FMemoryAtRestart := '';
  FMemory := '';
  FReportFolder := '';
  FReportText := '';
  FReportProject := '';
  FChooserSteps := nil;
  FDcuFiles := nil;
  FDeleted := nil;
  FDependents := nil;
  FMessages := nil;
end;

function TAtlasInternalErrorsServiceTests.Fatal(const AFileName: string): TArray<TAtlasCompilerMessage>;
var
  mMessage: TAtlasCompilerMessage;
begin
  mMessage := Default(TAtlasCompilerMessage);
  mMessage.FileName := AFileName;
  mMessage.Line := 12;
  mMessage.Severity := TAtlasCompilerSeverity.Fatal;
  mMessage.Code := 'F2084';
  mMessage.Text := 'Internal Error: URW1175';
  Result := TArray<TAtlasCompilerMessage>.Create(mMessage);
end;

function TAtlasInternalErrorsServiceTests.Project(const ARequestedBy: string): TAtlasCompileProject;
begin
  Result := Default(TAtlasCompileProject);
  Result.FileName := cProject;
  Result.Kind := TAtlasCompileKind.Make;
  Result.Configuration := 'Debug';
  Result.Platform := 'Win32';
  Result.RequestedBy := ARequestedBy;
end;

function TAtlasInternalErrorsServiceTests.Said(const AText: string): Boolean;
var
  mText: string;
begin
  Result := False;
  for mText in FMessages do
  begin
    Result := Result or (mText = AText);
  end;
end;

procedure TAtlasInternalErrorsServiceTests.ChooseStep(AStep: TAtlasFixStep);
begin
  FChoice := Default(TAtlasInternalChoice);
  FChoice.HasStep := True;
  FChoice.Step := AStep;
end;

procedure TAtlasInternalErrorsServiceTests.Fail(const AFileName: string);
begin
  TAtlasIdeInternalErrors.Evaluate(Fatal(AFileName), Project(''), False);
end;

procedure TAtlasInternalErrorsServiceTests.InstallServices;
var
  mServices: TAtlasInternalErrorServices;
begin
  mServices := Default(TAtlasInternalErrorServices);
  FillActionServices(mServices);
  FillStateServices(mServices);
  TAtlasIdeInternalErrors.Install(mServices);
end;

procedure TAtlasInternalErrorsServiceTests.FillActionServices(var AServices: TAtlasInternalErrorServices);
begin
  AServices.Choose :=
    function(const AError: TAtlasInternalError; const ASteps: TArray<TAtlasFixStep>): TAtlasInternalChoice
    begin
      Inc(FChooserCalls);
      FChooserError := AError;
      FChooserSteps := ASteps;
      Result := FChoice;
    end;
  AServices.Dependents :=
    function(const AUnitFile: string; const ADone: TAtlasInternalDependentsDone): Boolean
    begin
      Result := FServerReplies;
      if Result then
      begin
        ADone(FServerKnown, FDependents);
      end;
    end;
  AServices.ListDcus :=
    function(const AProject: TAtlasCompileProject; const AUnitFile: string): TArray<string>
    begin
      Result := FDcuFiles;
    end;
  AServices.DeleteFile :=
    function(const AFile: string): Boolean
    begin
      FDeleted := FDeleted + [AFile];
      Result := True;
    end;
  AServices.Rebuild :=
    function(const AProject: TAtlasCompileProject; AClean: Boolean; out AReason: string): Boolean
    begin
      Inc(FRebuilds);
      FRebuildClean := AClean;
      AReason := '';
      Result := FRebuildOk;
      if not Result then
      begin
        AReason := 'Ein Build läuft schon';
      end;
    end;
  AServices.Restart :=
    function(const AProject: string): Boolean
    begin
      Inc(FRestarts);
      FMemoryAtRestart := FMemory;
      Result := FRestartOk;
    end;
  AServices.Files := TTestInternalFiles.Create(Self);
end;

procedure TAtlasInternalErrorsServiceTests.FillStateServices(var AServices: TAtlasInternalErrorServices);
begin
  AServices.CompilerVersion :=
    function: string
    begin
      Result := 'Delphi 12';
    end;
  AServices.Enabled :=
    function: Boolean
    begin
      Result := FEnabled;
    end;
  AServices.Message :=
    procedure(AText: string)
    begin
      FMessages := FMessages + [AText];
    end;
end;

procedure TAtlasInternalErrorsServiceTests.RecordedF2084OpensTheChoiceWithTheUnitAndTheDefaultOrder;
begin
  Fail(cMainFile);
  Assert.AreEqual(1, FChooserCalls);
  Assert.AreEqual('Main', FChooserError.UnitName);
  Assert.AreEqual('F2084', FChooserError.Code);
  Assert.AreEqual(3, Integer(Length(FChooserSteps)));
  Assert.AreEqual(Ord(TAtlasFixStep.DeleteDcus), Ord(FChooserSteps[0]));
  Assert.AreEqual(Ord(TAtlasFixStep.CleanBuild), Ord(FChooserSteps[1]));
  Assert.AreEqual(Ord(TAtlasFixStep.RestartIde), Ord(FChooserSteps[2]));
  Assert.IsTrue(TAtlasIdeInternalErrors.HasError);
end;

procedure TAtlasInternalErrorsServiceTests.OrdinaryErrorsOpenNothing;
var
  mMessage: TAtlasCompilerMessage;
begin
  mMessage := Default(TAtlasCompilerMessage);
  mMessage.Severity := TAtlasCompilerSeverity.Error;
  mMessage.Code := 'E2003';
  mMessage.Text := 'Undeclared identifier';
  TAtlasIdeInternalErrors.Evaluate(TArray<TAtlasCompilerMessage>.Create(mMessage), Project(''), False);
  Assert.AreEqual(0, FChooserCalls);
  Assert.IsFalse(TAtlasIdeInternalErrors.HasError);
end;

procedure TAtlasInternalErrorsServiceTests.BackgroundCheckAndAssistantBuildsOpenNothing;
var
  mProject: TAtlasCompileProject;
begin
  mProject := Project('');
  mProject.Background := True;
  TAtlasIdeInternalErrors.Evaluate(Fatal(cMainFile), mProject, False);
  Assert.AreEqual(0, FChooserCalls, 'die Hintergrundprüfung öffnet nichts');
  TAtlasIdeInternalErrors.Evaluate(Fatal(cMainFile), Project('mcp'), False);
  Assert.AreEqual(0, FChooserCalls, 'ein Build eines Assistenten öffnet nichts');
  mProject := Project('');
  mProject.Kind := TAtlasCompileKind.Clean;
  TAtlasIdeInternalErrors.Evaluate(Fatal(cMainFile), mProject, False);
  Assert.AreEqual(0, FChooserCalls, 'Bereinigen öffnet nichts');
end;

procedure TAtlasInternalErrorsServiceTests.DisabledSettingOpensNothing;
begin
  FEnabled := False;
  Fail(cMainFile);
  Assert.AreEqual(0, FChooserCalls);
  Assert.IsFalse(TAtlasIdeInternalErrors.HasError);
end;

procedure TAtlasInternalErrorsServiceTests.DeleteStepDeletesExactlyTheDcusOfTheUnitAndItsDependents;
begin
  ChooseStep(TAtlasFixStep.DeleteDcus);
  Fail(cMainFile);
  Assert.AreEqual(2, Integer(Length(FDeleted)));
  Assert.AreEqual('C:\P\Win32\Debug\Main.dcu', FDeleted[0]);
  Assert.AreEqual('C:\P\Win32\Debug\Forms.dcu', FDeleted[1]);
  Assert.AreEqual(1, FRebuilds);
  Assert.IsFalse(FRebuildClean, 'nach dem Löschen genügt ein Make');
end;

procedure TAtlasInternalErrorsServiceTests.DeleteStepWithoutServerDeletesOnlyTheUnitAndSaysSo;
begin
  FServerReplies := False;
  ChooseStep(TAtlasFixStep.DeleteDcus);
  Fail(cMainFile);
  Assert.AreEqual(1, Integer(Length(FDeleted)));
  Assert.AreEqual('C:\P\Win32\Debug\Main.dcu', FDeleted[0]);
  Assert.IsTrue(Said(TAtlasInternalStrings.Text(TAtlasInternalTextId.MsgNoServer)));
  Assert.AreEqual(1, FRebuilds);
end;

procedure TAtlasInternalErrorsServiceTests.DeleteStepWithoutDcuFilesDoesNotRebuild;
begin
  FDcuFiles := TArray<string>.Create('C:\P\Win32\Debug\Other.dcu');
  ChooseStep(TAtlasFixStep.DeleteDcus);
  Fail(cMainFile);
  Assert.AreEqual(0, Integer(Length(FDeleted)));
  Assert.AreEqual(0, FRebuilds);
  Assert.IsTrue(Said(TAtlasInternalStrings.Text(TAtlasInternalTextId.MsgNoDcu)));
end;

procedure TAtlasInternalErrorsServiceTests.DeleteStepRebuildsWithMakeAndCleanStepWithClean;
begin
  ChooseStep(TAtlasFixStep.CleanBuild);
  Fail(cMainFile);
  Assert.AreEqual(1, FRebuilds);
  Assert.IsTrue(FRebuildClean);
  Assert.AreEqual(0, Integer(Length(FDeleted)), 'der Schritt „Bereinigen“ löscht nichts selbst');
end;

procedure TAtlasInternalErrorsServiceTests.RestartStepWritesTheChoiceBeforeTheIdeEnds;
begin
  ChooseStep(TAtlasFixStep.RestartIde);
  Fail(cMainFile);
  Assert.AreEqual(1, FRestarts);
  Assert.AreNotEqual(0, Pos('pending', FMemoryAtRestart), 'der Schritt steht in der Datei, bevor die IDE endet');
  Assert.AreNotEqual(0, Pos('restart-ide', FMemoryAtRestart));
end;

procedure TAtlasInternalErrorsServiceTests.CancelledRestartForgetsTheChoice;
begin
  FRestartOk := False;
  ChooseStep(TAtlasFixStep.RestartIde);
  Fail(cMainFile);
  Assert.AreEqual(0, Pos('pending', FMemory));
  Assert.IsTrue(Said(TAtlasInternalStrings.Text(TAtlasInternalTextId.MsgRestartCancelled)));
end;

procedure TAtlasInternalErrorsServiceTests.BuildWithoutInternalErrorRemembersTheStepAndOffersItFirst;
begin
  ChooseStep(TAtlasFixStep.CleanBuild);
  Fail(cMainFile);
  // Der Neubau endet ohne internen Fehler und erfolgreich.
  TAtlasIdeInternalErrors.Evaluate(nil, Project('internal-fix'), True);
  Assert.AreNotEqual(0, Pos('last', FMemory));
  Assert.AreEqual(0, Pos('pending', FMemory));
  Assert.IsTrue(Said(TAtlasInternalStrings.Fmt(TAtlasInternalTextId.MsgHelped,
    [TAtlasInternalStrings.Text(TAtlasInternalTextId.NameClean)])));
  Assert.IsFalse(TAtlasIdeInternalErrors.HasError);
  // Beim nächsten internen Fehler steht der Schritt oben.
  FChoice := Default(TAtlasInternalChoice);
  Fail(cMainFile);
  Assert.AreEqual(Ord(TAtlasFixStep.CleanBuild), Ord(FChooserSteps[0]));
  Assert.AreEqual(Ord(TAtlasFixStep.DeleteDcus), Ord(FChooserSteps[1]));
  Assert.AreEqual(Ord(TAtlasFixStep.RestartIde), Ord(FChooserSteps[2]));
end;

procedure TAtlasInternalErrorsServiceTests.RememberedStepSurvivesARestartOfTheIde;
begin
  ChooseStep(TAtlasFixStep.RestartIde);
  Fail(cMainFile);
  // Die IDE startet neu: Die Dienste werden neu angemeldet, das Gedächtnis kommt aus der Datei.
  TAtlasIdeInternalErrors.Uninstall;
  InstallServices;
  TAtlasIdeInternalErrors.Evaluate(nil, Project(''), True);
  Assert.IsTrue(Said(TAtlasInternalStrings.Fmt(TAtlasInternalTextId.MsgHelped,
    [TAtlasInternalStrings.Text(TAtlasInternalTextId.NameRestart)])));
  FChoice := Default(TAtlasInternalChoice);
  Fail(cMainFile);
  Assert.AreEqual(Ord(TAtlasFixStep.RestartIde), Ord(FChooserSteps[0]));
end;

procedure TAtlasInternalErrorsServiceTests.InternalErrorAfterAStepIsNotRememberedAndDoesNotReopenTheChoice;
begin
  ChooseStep(TAtlasFixStep.CleanBuild);
  Fail(cMainFile);
  Assert.AreEqual(1, FChooserCalls);
  // Der Neubau von Atlas endet wieder mit dem internen Fehler.
  TAtlasIdeInternalErrors.Evaluate(Fatal(cMainFile), Project('internal-fix'), False);
  Assert.AreEqual(1, FChooserCalls, 'nach einem Schritt von Atlas kein neuer Dialog');
  Assert.IsTrue(Said(TAtlasInternalStrings.Text(TAtlasInternalTextId.MsgStillBroken)));
  Assert.AreEqual(0, Pos('pending', FMemory));
  Assert.AreEqual(0, Pos('last', FMemory));
  Assert.IsTrue(TAtlasIdeInternalErrors.HasError, 'der Befehl öffnet den Dialog weiterhin');
end;

procedure TAtlasInternalErrorsServiceTests.RebuildThatDoesNotStartIsReportedAndForgotten;
begin
  FRebuildOk := False;
  ChooseStep(TAtlasFixStep.CleanBuild);
  Fail(cMainFile);
  Assert.IsTrue(Said(TAtlasInternalStrings.Fmt(TAtlasInternalTextId.MsgRebuildNotStarted, ['Ein Build läuft schon'])));
  Assert.AreEqual(0, Pos('pending', FMemory));
end;

procedure TAtlasInternalErrorsServiceTests.ReportStepCreatesTheFolderWithoutSourceCode;
begin
  FChoice := Default(TAtlasInternalChoice);
  FChoice.Report := True;
  Fail(cMainFile);
  Assert.AreEqual(1, FChooserCalls);
  Assert.AreEqual(1, Pos('InternalError-Main-', FReportFolder));
  Assert.AreNotEqual(0, Pos('F2084', FReportText));
  Assert.AreNotEqual(0, Pos('Main.pas', FReportText));
  Assert.AreNotEqual(0, Pos('Delphi 12', FReportText));
  Assert.AreEqual(cProject, FReportProject);
  Assert.IsTrue(Said(TAtlasInternalStrings.Fmt(TAtlasInternalTextId.MsgReportDone, ['C:\Reports\' + FReportFolder])));
end;

procedure TAtlasInternalErrorsServiceTests.ExecuteWithoutErrorSaysSo;
begin
  TAtlasIdeInternalErrors.Execute;
  Assert.AreEqual(0, FChooserCalls);
  Assert.IsTrue(Said(TAtlasInternalStrings.Text(TAtlasInternalTextId.MsgNoError)));
end;

procedure TAtlasInternalErrorsServiceTests.ExecuteReopensTheChoice;
begin
  Fail(cMainFile);
  Assert.AreEqual(1, FChooserCalls);
  TAtlasIdeInternalErrors.Execute;
  Assert.AreEqual(2, FChooserCalls);
end;

procedure TAtlasInternalErrorsServiceTests.UninstallIgnoresLaterRuns;
begin
  TAtlasIdeInternalErrors.Uninstall;
  Fail(cMainFile);
  Assert.AreEqual(0, FChooserCalls, 'nach dem Abmelden erreicht nichts mehr das Modul');
  Assert.IsFalse(TAtlasIdeInternalErrors.Installed);
  Assert.IsFalse(TAtlasIdeInternalErrors.HasError);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasInternalErrorsServiceTests);

end.
