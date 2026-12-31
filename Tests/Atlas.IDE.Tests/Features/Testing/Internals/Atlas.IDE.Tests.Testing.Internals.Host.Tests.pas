/// <summary>Tests der Dienste von Base für das Feature Testing (#3093): Mit Diensten geht jeder Aufruf mit seinen
/// Werten durch, ohne (Modul abgemeldet, Modulregel 3) tut er nichts und verneint.</summary>
unit Atlas.IDE.Tests.Testing.Internals.Host.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tests.Testing.Contract.Host,
  Atlas.IDE.Tests.Testing.Internals.Host;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestsHostTests = class
  strict private
    /// <summary>Was bei den Diensten ankam, je Aufruf mit Semikolon.</summary>
    FLog: string;
    /// <summary>Hängt AText an FLog.</summary>
    procedure Note(const AText: string);
    /// <summary>Meldungen, Befehle und Rinne, die in FLog schreiben.</summary>
    procedure AddMessages(var AServices: TAtlasTestsHostServices);
    /// <summary>Auskünfte zu Projekten und Dateien mit festen Antworten.</summary>
    procedure AddAnswers(var AServices: TAtlasTestsHostServices);
    /// <summary>Server, Änderungen und vorübergehende Startparameter, die in FLog schreiben und zustimmen.</summary>
    procedure AddRuns(var AServices: TAtlasTestsHostServices);
  public
    /// <summary>Alle Dienste außer IDE, Dialogen und Fenster gesetzt.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Dienste zurücknehmen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Meldungen, Befehl und Rinne erreichen Base mit ihrem Text.</summary>
    [Test]
    procedure MessagesReachBase;
    /// <summary>Auskünfte zu Projekt und Datei kommen unverändert zurück.</summary>
    [Test]
    procedure AnswersComeFromBase;
    /// <summary>Server, Build und Prozessläufer des Hosts sind mit ihren Antworten zu sehen.</summary>
    [Test]
    procedure ServerAndBuildAnswer;
    /// <summary>Ohne Dienste: kein Scope, keine Abfrage, keine Fabrik, keine Quelle, kein Fenster, keine Marken.
    /// </summary>
    [Test]
    procedure PartsAreMissingWithoutServices;
    /// <summary>Marken und das Ergebnis eines Laufs erreichen Base.</summary>
    [Test]
    procedure LensesAndResultsReachBase;
    /// <summary>Serverbefehl und Anfrage gehen mit Befehl, Parametern und Zeitgrenze hinaus.</summary>
    [Test]
    procedure ServerCallsCarryTheirValues;
    /// <summary>Änderung übernehmen, Vorschau, Startparameter und Zeile der Rinne.</summary>
    [Test]
    procedure EditsAndRunsReachBase;
    /// <summary>Nur ein Beitrag, der die verlangte Kennung umsetzt, zählt.</summary>
    [Test]
    procedure FirstMatchingContributionWins;
    /// <summary>Nach dem Abmelden tut keine Meldung etwas, und jede Auskunft ist leer.</summary>
    [Test]
    procedure NothingAnswersWithoutServices;
    /// <summary>Nach dem Abmelden startet nichts, und eine Änderung nennt den Grund.</summary>
    [Test]
    procedure NothingRunsWithoutServices;
    /// <summary>Ohne IDE: keine Projekte, kein Editor, Rückfragen verneint; eine Option zu setzen ist ein Fehler.
    /// </summary>
    [Test]
    procedure IdeWithoutServicesKnowsNothing;
    /// <summary>Ohne IDE: kein Haltepunkt, kein Takt, keine Wahl.</summary>
    [Test]
    procedure IdeWithoutServicesDoesNothing;
    /// <summary>Ohne Dienste bricht jeder Dialog mit Ergebnis ab und leert, was er liefern sollte.</summary>
    [Test]
    procedure DialogsWithoutServicesCancel;
    /// <summary>Ohne Dienste bricht auch jeder Dialog ab, der eine Auswahl ändert, und lässt sie stehen.</summary>
    [Test]
    procedure ChoicesWithoutServicesStay;
    /// <summary>Ohne Dienste gibt es das Fenster „Atlas-Tests“ nie.</summary>
    [Test]
    procedure WindowWithoutServicesIsNeverThere;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.Plugin.Status.Contract,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tests.Testing.Contract.Benchmark,
  Atlas.IDE.Tests.Testing.Contract.Bisect,
  Atlas.IDE.Tests.Testing.Contract.BoundaryCases,
  Atlas.IDE.Tests.Testing.Contract.CaseTable,
  Atlas.IDE.Tests.Testing.Contract.Compare,
  Atlas.IDE.Tests.Testing.Contract.Dialogs,
  Atlas.IDE.Tests.Testing.Contract.Durations,
  Atlas.IDE.Tests.Testing.Contract.Explorer,
  Atlas.IDE.Tests.Testing.Contract.FromDebugStop,
  Atlas.IDE.Tests.Testing.Contract.Ide,
  Atlas.IDE.Tests.Testing.Contract.LeakSetup,
  Atlas.IDE.Tests.Testing.Contract.Lists,
  Atlas.IDE.Tests.Testing.Contract.PickTests,
  Atlas.IDE.Tests.Testing.Contract.Traces;

const
  cProject = 'Demo.dproj';
  cFile = 'Kunde.pas';
  cTimeoutMs = 1500;
  /// <summary>Zeile, die die Rinne meldet.</summary>
  cGutterLine = 41;

type
  /// <summary>Beitrag eines Moduls, den nur der Test kennt.</summary>
  ITestContribution = interface
    ['{5D0B6C2F-7E41-4B0C-9A53-1C8E2F64D7A9}']
    /// <summary>Kennzeichen des Beitrags.</summary>
    function Tag: string;
  end;

  /// <summary>Beitrag mit festem Kennzeichen.</summary>
  TTestContribution = class(TInterfacedObject, ITestContribution)
  public
    /// <inheritdoc/>
    function Tag: string;
  end;

{ TTestContribution }

function TTestContribution.Tag: string;
begin
  Result := 'Beitrag';
end;

/// <summary>Zwei Beiträge: einer ohne die Kennung ITestContribution, dann einer mit.</summary>
function TwoContributions: TArray<IInterface>;
begin
  SetLength(Result, 2);
  Result[0] := TInterfacedObject.Create;
  Result[1] := TTestContribution.Create;
end;

/// <summary>Auskunft, die immer Ja sagt.</summary>
function Yes: TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    begin
      Result := True;
    end;
end;

{ TAtlasTestsHostTests }

procedure TAtlasTestsHostTests.Note(const AText: string);
begin
  FLog := FLog + AText + ';';
end;

procedure TAtlasTestsHostTests.AddMessages(var AServices: TAtlasTestsHostServices);
begin
  AServices.Message :=
    procedure(AText: string)
    begin
      Note('Meldung ' + AText);
    end;
  AServices.Warning :=
    procedure(AText: string)
    begin
      Note('Warnung ' + AText);
    end;
  AServices.ShowMessages :=
    procedure
    begin
      Note('Ansicht');
    end;
  AServices.ExecuteCommand :=
    procedure(AId: string)
    begin
      Note('Befehl ' + AId);
    end;
  AServices.SetStatusItem :=
    procedure(AExtra: TAtlasStatusExtra)
    begin
      Note('Feld ' + AExtra.Id);
    end;
  AServices.InvalidateGutter :=
    procedure
    begin
      Note('Rinne');
    end;
end;

procedure TAtlasTestsHostTests.AddAnswers(var AServices: TAtlasTestsHostServices);
begin
  AServices.PopupArea :=
    function: TRect
    begin
      Result := TRect.Create(1, 2, 3, 4);
    end;
  AServices.SummaryFolder :=
    function: string
    begin
      Result := 'Summaries';
    end;
  AServices.ProjectKey :=
    function(AProject: string): string
    begin
      Result := 'Key ' + AProject;
    end;
  AServices.CurrentText :=
    function(AFileName: string): string
    begin
      Result := 'Text ' + AFileName;
    end;
  AServices.SelectedProject :=
    function: string
    begin
      Result := cProject;
    end;
  AServices.SelectedUnits :=
    function: TArray<string>
    begin
      Result := TArray<string>.Create('A', 'B');
    end;
  AServices.GroupFiles :=
    function: TArray<string>
    begin
      Result := TArray<string>.Create('A.pas', 'B.pas', 'C.pas');
    end;
  AServices.DiskLines :=
    function(AFileName: string): TArray<string>
    begin
      Result := TArray<string>.Create('Zeile ' + AFileName);
    end;
  AServices.Contributions :=
    function(AIID: TGUID): TArray<IInterface>
    begin
      Result := TwoContributions;
    end;
end;

procedure TAtlasTestsHostTests.AddRuns(var AServices: TAtlasTestsHostServices);
begin
  AServices.RunServerCommand :=
    function(const AScope: IAtlasModuleScope; AFeature: TAtlasFeature; const ACommand, AArgumentsJson: string;
      ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
    begin
      Note(Format('%s %s %d', [ACommand, AArgumentsJson, ATimeoutMs]));
      Result := True;
    end;
  AServices.RunRequest :=
    function(const AScope: IAtlasModuleScope; AFeature: TAtlasFeature; const ARequest: TAtlasTestsServerRequest;
      const ADone: TProc<string>): Boolean
    begin
      Note(Format('%s %s %d', [ARequest.Method, ARequest.ParamsJson, ARequest.TimeoutMs]));
      Result := ARequest.Cancelled();
    end;
  AServices.ApplyEdit :=
    function(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
      const AAction: string): TAtlasWorkspaceEditResult
    begin
      Note('Änderung ' + AAction);
      Result := Default(TAtlasWorkspaceEditResult);
      Result.Files := 2;
    end;
  AServices.ConfirmEdit :=
    function(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean
    begin
      Note(ATitle + '/' + AHint + '/' + AApply);
      Result := True;
    end;
  AServices.RunTemporary :=
    function(const AProject: string; const AParameters: TFunc<string, string>; ADebugger: Boolean;
      out AReason: string): Boolean
    begin
      Note('Start ' + AProject + ' ' + AParameters('alt'));
      AReason := '';
      Result := ADebugger;
    end;
  AServices.EndTemporary :=
    function(const AProject: string; out AChanged: Boolean): Boolean
    begin
      Note('Ende ' + AProject);
      AChanged := True;
      Result := True;
    end;
  AServices.TakeGutterLine :=
    function(const AFileName: string; out ALine: Integer): Boolean
    begin
      ALine := cGutterLine;
      Result := AFileName = cFile;
    end;
end;

procedure TAtlasTestsHostTests.Setup;
var
  mServices: TAtlasTestsHostServices;
begin
  FLog := '';
  mServices := Default(TAtlasTestsHostServices);
  AddMessages(mServices);
  AddAnswers(mServices);
  AddRuns(mServices);
  TAtlasTestsHost.Use(mServices);
end;

procedure TAtlasTestsHostTests.TearDown;
begin
  TAtlasTestsHost.Use(Default(TAtlasTestsHostServices));
  FLog := '';
end;

procedure TAtlasTestsHostTests.MessagesReachBase;
var
  mExtra: TAtlasStatusExtra;
begin
  mExtra := Default(TAtlasStatusExtra);
  mExtra.Id := 'tests';
  TAtlasTestsHost.Message('eins');
  TAtlasTestsHost.Warning('zwei');
  TAtlasTestsHost.ShowMessages;
  TAtlasTestsHost.ExecuteCommand('Atlas.Tests');
  TAtlasTestsHost.SetStatusItem(mExtra);
  TAtlasTestsHost.InvalidateGutter;
  Assert.AreEqual('Meldung eins;Warnung zwei;Ansicht;Befehl Atlas.Tests;Feld tests;Rinne;', FLog);
end;

procedure TAtlasTestsHostTests.AnswersComeFromBase;
begin
  Assert.AreEqual(4, TAtlasTestsHost.PopupArea.Bottom);
  Assert.AreEqual('Summaries', TAtlasTestsHost.SummaryFolder);
  Assert.AreEqual('Key Demo.dproj', TAtlasTestsHost.ProjectKey(cProject));
  Assert.AreEqual('Text Kunde.pas', TAtlasTestsHost.CurrentText(cFile));
  Assert.AreEqual(cProject, TAtlasTestsHost.SelectedProject);
  Assert.AreEqual('A,B', string.Join(',', TAtlasTestsHost.SelectedUnits));
  Assert.AreEqual('A.pas,B.pas,C.pas', string.Join(',', TAtlasTestsHost.GroupFiles));
  Assert.AreEqual('Zeile Kunde.pas', string.Join(',', TAtlasTestsHost.DiskLines(cFile)));
end;

procedure TAtlasTestsHostTests.ServerCallsCarryTheirValues;
var
  mRequest: TAtlasTestsServerRequest;
begin
  mRequest := TAtlasTestsServerRequest.Create('atlas/tests', '[1]', cTimeoutMs,
    function: Boolean
    begin
      Result := True;
    end);
  Assert.IsTrue(TAtlasTestsHost.RunServerCommandAsync(nil, TAtlasFeature.Build, 'atlas.run', '{}', cTimeoutMs, nil));
  Assert.IsTrue(TAtlasTestsHost.RunRequestAsync(nil, TAtlasFeature.Build, mRequest, nil));
  Assert.AreEqual('atlas.run {} 1500;atlas/tests [1] 1500;', FLog);
end;

procedure TAtlasTestsHostTests.EditsAndRunsReachBase;
var
  mEdit: TLspWorkspaceEdit;
  mReason: string;
  mChanged: Boolean;
  mLine: Integer;
begin
  mEdit := Default(TLspWorkspaceEdit);
  Assert.AreEqual(2, TAtlasTestsHost.ApplyEdit(mEdit, TAtlasUnopenedPolicy.WriteToDisk, 'Umbenennen').Files);
  Assert.IsTrue(TAtlasTestsHost.ConfirmEdit('Titel', 'Hinweis', 'Los', mEdit));
  Assert.IsTrue(TAtlasTestsHost.RunTemporary(cProject,
    function(AOld: string): string
    begin
      Result := AOld + ' neu';
    end, True, mReason));
  Assert.IsTrue(TAtlasTestsHost.EndTemporary(cProject, mChanged));
  Assert.IsTrue(mChanged);
  Assert.IsTrue(TAtlasTestsHost.TakeGutterLine(cFile, mLine));
  Assert.AreEqual(cGutterLine, mLine);
  Assert.AreEqual('Änderung Umbenennen;Titel/Hinweis/Los;Start Demo.dproj alt neu;Ende Demo.dproj;', FLog);
end;

procedure TAtlasTestsHostTests.ServerAndBuildAnswer;
var
  mServices: TAtlasTestsHostServices;
begin
  mServices := Default(TAtlasTestsHostServices);
  mServices.ServerReady := Yes();
  mServices.Compiling := Yes();
  mServices.ServerPath :=
    function: string
    begin
      Result := 'AtlasServer.exe';
    end;
  TAtlasTestsHost.Use(mServices);
  Assert.IsTrue(TAtlasTestsHost.ServerReady);
  Assert.IsTrue(TAtlasTestsHost.Compiling);
  Assert.AreEqual('AtlasServer.exe', TAtlasTestsHost.ServerPath);
end;

procedure TAtlasTestsHostTests.PartsAreMissingWithoutServices;
var
  mFactory: TAtlasTestsRunnerFactory;
begin
  TearDown;
  mFactory := TAtlasTestsHost.RunnerFactory();
  Assert.IsFalse(Assigned(mFactory));
  Assert.IsNull(TAtlasTestsHost.Scope);
  Assert.IsNull(TAtlasTestsHost.AffectedTests);
  Assert.IsNull(TAtlasTestsHost.NewRegistryTraces);
  Assert.IsNull(TAtlasTestsHost.BreakingWindows);
  Assert.AreEqual(0, Integer(Length(TAtlasTestsHost.Contributions(ITestContribution))));
end;

procedure TAtlasTestsHostTests.LensesAndResultsReachBase;
var
  mServices: TAtlasTestsHostServices;
begin
  mServices := Default(TAtlasTestsHostServices);
  mServices.ShowLenses :=
    procedure(AModels: TAtlasTestsLensModels)
    begin
      Note('Marken');
    end;
  mServices.HideLenses :=
    procedure
    begin
      Note('keine Marken');
    end;
  mServices.RecordTests :=
    procedure(const AProject: string; const ATests: TAtlasProjectTests)
    begin
      Note(Format('%s %d', [AProject, ATests.Passed]));
    end;
  TAtlasTestsHost.Use(mServices);
  TAtlasTestsHost.ShowLenses(Default(TAtlasTestsLensModels));
  TAtlasTestsHost.RecordTests(cProject, Default(TAtlasProjectTests));
  TAtlasTestsHost.HideLenses;
  Assert.AreEqual('Marken;Demo.dproj 0;keine Marken;', FLog);
end;

procedure TAtlasTestsHostTests.FirstMatchingContributionWins;
var
  mFound: ITestContribution;
  mOther: IAtlasTestsTicker;
begin
  Assert.IsTrue(TAtlasTestsHost.FirstContribution(ITestContribution, mFound));
  Assert.AreEqual('Beitrag', mFound.Tag);
  Assert.IsFalse(TAtlasTestsHost.FirstContribution(IAtlasTestsTicker, mOther), 'niemand setzt sie um');
  Assert.IsTrue(mOther = nil);
end;

procedure TAtlasTestsHostTests.NothingAnswersWithoutServices;
var
  mFound: ITestContribution;
begin
  TearDown;
  TAtlasTestsHost.Message('eins');
  TAtlasTestsHost.Warning('zwei');
  TAtlasTestsHost.ShowMessages;
  TAtlasTestsHost.ExecuteCommand('Atlas.Tests');
  TAtlasTestsHost.SetStatusItem(Default(TAtlasStatusExtra));
  TAtlasTestsHost.InvalidateGutter;
  Assert.AreEqual('', FLog);
  Assert.IsFalse(TAtlasTestsHost.ServerReady);
  Assert.IsFalse(TAtlasTestsHost.Compiling);
  Assert.AreEqual('', TAtlasTestsHost.ServerPath);
  Assert.IsTrue(TAtlasTestsHost.VcsForFolder('Ordner') = nil);
  Assert.IsTrue(TAtlasTestsHost.PopupArea.IsEmpty);
  Assert.AreEqual('', TAtlasTestsHost.SummaryFolder);
  Assert.AreEqual('', TAtlasTestsHost.ProjectKey(cProject));
  Assert.AreEqual('', TAtlasTestsHost.CurrentText(cFile));
  Assert.AreEqual('', TAtlasTestsHost.SelectedProject);
  Assert.AreEqual(0, Integer(Length(TAtlasTestsHost.SelectedUnits)));
  Assert.AreEqual(0, Integer(Length(TAtlasTestsHost.GroupFiles)));
  Assert.AreEqual(0, Integer(Length(TAtlasTestsHost.DiskLines(cFile))));
  Assert.IsFalse(TAtlasTestsHost.FirstContribution(ITestContribution, mFound));
end;

procedure TAtlasTestsHostTests.NothingRunsWithoutServices;
var
  mEdit: TLspWorkspaceEdit;
  mReason: string;
  mChanged: Boolean;
  mLine: Integer;
begin
  TearDown;
  mEdit := Default(TLspWorkspaceEdit);
  Assert.IsFalse(TAtlasTestsHost.RunServerCommandAsync(nil, TAtlasFeature.Build, 'atlas.run', '{}', cTimeoutMs, nil));
  Assert.IsFalse(TAtlasTestsHost.RunRequestAsync(nil, TAtlasFeature.Build, Default(TAtlasTestsServerRequest), nil));
  Assert.AreNotEqual('', TAtlasTestsHost.ApplyEdit(mEdit, TAtlasUnopenedPolicy.WriteToDisk, 'Umbenennen').Error);
  Assert.IsFalse(TAtlasTestsHost.ConfirmEdit('Titel', 'Hinweis', 'Los', mEdit));
  Assert.IsFalse(TAtlasTestsHost.RunTemporary(cProject, nil, True, mReason));
  Assert.AreNotEqual('', mReason);
  mChanged := True;
  Assert.IsFalse(TAtlasTestsHost.EndTemporary(cProject, mChanged));
  Assert.IsFalse(mChanged);
  Assert.IsFalse(TAtlasTestsHost.TakeGutterLine(cFile, mLine));
  Assert.AreEqual(-1, mLine);
end;

procedure TAtlasTestsHostTests.IdeWithoutServicesKnowsNothing;
var
  mIde: IAtlasTestsIde;
  mInfo: TAtlasTestProjectInfo;
  mText: string;
  mLine: Integer;
begin
  mIde := TAtlasTestsHost.Ide;
  Assert.AreEqual(0, Integer(Length(mIde.GroupProjects)));
  Assert.AreEqual(0, Integer(Length(mIde.ModuleFiles(cProject))));
  Assert.AreEqual(0, Integer(Length(mIde.UnsavedFiles)));
  Assert.IsFalse(mIde.ProjectContains(cProject, cFile));
  Assert.IsFalse(mIde.ProjectInfo(cProject, mInfo));
  Assert.AreEqual('', mInfo.Executable);
  Assert.IsFalse(mIde.ReadOption(cProject, 'Debug', 'DCC_Define', mText));
  Assert.AreEqual('', mText);
  Assert.IsFalse(mIde.TopEditor(mText, mLine));
  Assert.AreEqual(-1, mLine);
  Assert.AreEqual('', mIde.ActiveEditorFile);
  Assert.IsFalse(mIde.Confirm('Wirklich?'));
  Assert.IsFalse(mIde.HasMessageView);
  Assert.IsFalse(mIde.Debugging);
  Assert.IsFalse(mIde.ProcessStopped);
  Assert.WillRaise(
    procedure
    begin
      mIde.WriteOption(cProject, 'Debug', 'DCC_Define', 'X');
    end, EArgumentException);
end;

procedure TAtlasTestsHostTests.IdeWithoutServicesDoesNothing;
var
  mIde: IAtlasTestsIde;
  mTicker: IAtlasTestsTicker;
begin
  mIde := TAtlasTestsHost.Ide;
  mIde.ChooseFile(TArray<string>.Create(cFile), 'Welche?', Default(TRect),
    procedure(AIndex: Integer)
    begin
      Note('gewählt');
    end);
  mIde.MessageTitle('Atlas', 'Titel');
  mIde.MessageJump('Atlas', cFile, 'Text', 'Atlas', 1, 1);
  mIde.ShowMessageView('Atlas');
  mIde.PauseProcess;
  Assert.IsTrue(mIde.AddBreakpoint(cFile, 1) = nil);
  mIde.RemoveBreakpoint(nil);
  mIde.ActivateProject(cProject);
  mIde.OpenProject(cProject);
  mIde.CloseProject(cProject);
  mTicker := mIde.NewTicker(1,
    procedure
    begin
      Note('Takt');
    end);
  mTicker.Start;
  mTicker.Stop;
  Assert.AreEqual('', FLog, 'weder Wahl noch Takt');
end;

procedure TAtlasTestsHostTests.DialogsWithoutServicesCancel;
var
  mDialogs: IAtlasTestsDialogs;
  mLeak: TAtlasLeakChoice;
  mFileReport: Boolean;
  mCulprit: Integer;
  mCases: TArray<TAtlasBoundaryCase>;
  mText: string;
begin
  mDialogs := TAtlasTestsHost.Dialogs;
  mDialogs.Compare('Test', 'ist', Default(TAtlasCompareResult));
  mDialogs.Benchmark(Default(TAtlasBenchmarkView));
  Assert.AreEqual(Ord(TAtlasTestsCompareChoice.Close),
    Ord(mDialogs.CompareApproval('Test', 'ist', Default(TAtlasCompareResult))));
  mFileReport := True;
  Assert.IsFalse(mDialogs.LeakSetup(Default(TAtlasLeakSetupInfo), mLeak, mFileReport));
  Assert.IsFalse(mFileReport);
  Assert.AreEqual(-1, mDialogs.Slowest(Default(TAtlasTestSlowList)));
  Assert.AreEqual(-1, mDialogs.Traces(Default(TAtlasTraceView), nil));
  Assert.AreEqual(Ord(TAtlasBisectChoice.Close), Ord(mDialogs.Bisect(Default(TAtlasBisectInfo), mCulprit)));
  Assert.AreEqual(Ord(TAtlasBoundaryAnswer.Cancel),
    Ord(mDialogs.BoundaryCases(Default(TAtlasBoundarySuggestion), False, mCases)));
  Assert.AreEqual(0, Integer(Length(mCases)));
  Assert.IsTrue(mDialogs.CaseTable(Default(TAtlasTestCaseTable), Default(TAtlasTestCaseTableHooks)) = nil);
  mText := 'alt';
  Assert.IsFalse(mDialogs.AskRepeatCount(10, 1, 100, mText));
  Assert.AreEqual('', mText);
  mText := 'alt';
  Assert.IsFalse(mDialogs.ChooseCoverageReport('', mText));
  Assert.AreEqual('', mText);
end;

procedure TAtlasTestsHostTests.ChoicesWithoutServicesStay;
var
  mDialogs: IAtlasTestsDialogs;
  mStop: TAtlasStopDescription;
  mChoice: TAtlasStopChoice;
  mList: TAtlasTestList;
  mPick: TAtlasTestPickList;
  mIndex: Integer;
begin
  mDialogs := TAtlasTestsHost.Dialogs;
  mStop := Default(TAtlasStopDescription);
  mChoice := Default(TAtlasStopChoice);
  Assert.IsFalse(mDialogs.FromDebugStop(mStop, mChoice, 'Kunde.pas:12'));
  mList := Default(TAtlasTestList);
  mList.Name := 'Meine';
  Assert.IsFalse(mDialogs.EditList(mList, True, nil, nil));
  Assert.AreEqual('Meine', mList.Name);
  mIndex := 1;
  Assert.IsFalse(mDialogs.ChooseTestUnit(TArray<string>.Create('A', 'B'), mIndex));
  Assert.AreEqual(1, mIndex);
  mPick := Default(TAtlasTestPickList);
  Assert.IsFalse(mDialogs.PickTests(mPick));
  mDialogs.PopupMenu(TPoint.Create(1, 1), TArray<string>.Create('Eintrag'), nil,
    procedure(AIndex: Integer)
    begin
      Note('gewählt');
    end);
  Assert.AreEqual('', FLog);
end;

procedure TAtlasTestsHostTests.WindowWithoutServicesIsNeverThere;
var
  mWindow: IAtlasTestsExplorerWindow;
begin
  mWindow := TAtlasTestsHost.ExplorerWindow;
  mWindow.SetOnView(
    procedure(AView: IAtlasTestsExplorerView)
    begin
      Note('Inhalt');
    end);
  mWindow.Prepare;
  Assert.IsTrue(mWindow.Show = nil);
  Assert.IsTrue(mWindow.View = nil);
  Assert.IsFalse(mWindow.Visible);
  mWindow.ApplyTheme;
  mWindow.Hide;
  mWindow.Release;
  Assert.AreEqual('', FLog, 'kein Inhalt entstanden');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTestsHostTests);

end.
