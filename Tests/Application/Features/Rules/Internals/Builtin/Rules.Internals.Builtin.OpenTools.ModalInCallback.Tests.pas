unit Rules.Internals.Builtin.OpenTools.ModalInCallback.Tests;

// Tests von modal-in-ide-callback (#4012): modaler Dialog oder ProcessMessages mitten in einem IDE-Ereignis, auch über
// Aufrufketten in andere Units. Direkter Aufruf, Kette über zwei Units, Tiefe, Aufschub über Queue, Aufrufe über
// virtuelle Methoden und Interfaces, der nachgebaute Fall aus #3896, die Optionen und die Laufzeit.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TModalInIdeCallbackTests = class
  public
    [Test]
    procedure DirectCallIsReported;
    [Test]
    procedure ChainOverTwoUnitsIsReported;
    [Test]
    procedure ChainBeyondMaxDepthIsSilent;
    /// <summary>Mehrere Stellen, die über dieselbe Routine zum Dialog führen, bekommen je einen Befund mit ihrer
    /// eigenen Kette; Stellen ohne Dialog und zu tiefe Ketten nicht.</summary>
    [Test]
    procedure EveryCallSiteIsReported;
    [Test]
    procedure QueuedDialogIsSilent;
    [Test]
    procedure QueuedMethodReferenceIsSilent;
    /// <summary>#4335: Eine anonyme Methode in einer lokalen Variablen, die nur an deferrers geht, läuft später.
    /// </summary>
    [Test]
    procedure QueuedVariableIsSilent;
    [Test]
    procedure GuardedBodyIsFollowed;
    [Test]
    procedure VirtualCallWithSeveralTargetsIsSilent;
    [Test]
    procedure InterfaceCallWithOneImplementationIsReported;
    [Test]
    procedure Issue3896IsFound;
    [Test]
    procedure OtherMethodsAreSilent;
    [Test]
    procedure ProcessMessagesAndMessageBoxAreReported;
    [Test]
    procedure CallbacksOptionNamesEntryPoints;
    [Test]
    procedure ModalCallsAndDeferrersOptions;
    /// <summary>Namen, die nur mit ShowMessage oder MessageDlg beginnen, öffnen keine Nachrichtenschleife.</summary>
    [Test]
    procedure SimilarNamesAreSilent;
    /// <summary>Ein Feld, eine Variable oder Eigenschaft mit dem Namen einer Dialogroutine ist kein Aufruf.</summary>
    [Test]
    procedure FieldsAndVariablesAreSilent;
    [Test]
    [Category('Benchmark')]
    procedure ChainSearchStaysCheap;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Configuration.TestSupport,
  Atlas.Common.Architecture.Adapters.GroupFiles,
  Atlas.Common.Projects.Contract.Group,
  Atlas.Common.Findings.Contract,
  Atlas.Tests.Benchmark,
  Atlas.Tests.Files,
  Atlas.Tests.RuleAssert,
  Atlas.Tests.SourceText,
  Rules.Contract,
  Rules.Internals.Engine,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.OpenTools.ModalInCallback,
  Atlas.Common.Severity.Contract;

const
  cRunnerFile = 'Runner.pas';
  cHelperFile = 'Helfer.pas';
  cAdvice = ' Die IDE steht mitten im Ereignis (Build, Speichern, Laden, Debugger); die Frage nach dem Ereignis ' +
    'stellen (in den Hauptthread einreihen, beim Entladen entfernen) oder vorher.';
  cEntry = 'TRunner.BeforeCompile';
  cDepthOne = '{"rules": {"modal-in-ide-callback": {"maxDepth": 1}}}';

type
  /// <summary>Units eines Testlaufs, alle in einem Projekt.</summary>
  TModalScenario = record
    Files: TArray<TTestFile>;
    procedure Put(const AName, AText: string);
  end;

procedure TModalScenario.Put(const AName, AText: string);
begin
  TTestFiles.Put(Files, AName, AText);
end;

/// <summary>Runner.pas: Notifier TRunner mit BeforeCompile (Rumpf ABody) und der Hilfsmethode Hilfe, die einen Dialog
/// zeigt; AUses nennt Units, AFields Felder (je Zeile eingerückt).</summary>
function RunnerUnit(const AUses, AFields: string; const ABody: array of string): string;
var
  mUses: string;
begin
  mUses := '';
  if AUses <> '' then
  begin
    mUses := 'uses' + #10 + '  ' + AUses + ';' + #10;
  end;
  Result := 'unit Runner;' + #10 + 'interface' + #10 + mUses + TTestSource.Lines(['type',
    '  TRunner = class(TNotifierObject, IOTAIDENotifier, IOTAIDENotifier50)', '  private']) + AFields +
    TTestSource.Lines(['  public',
    '    procedure BeforeCompile(const Project: IOTAProject; IsCodeInsight: Boolean; var Cancel: Boolean);',
    '    procedure Hilfe;', '  end;', 'implementation',
    'procedure TRunner.BeforeCompile(const Project: IOTAProject; IsCodeInsight: Boolean; var Cancel: Boolean);',
    'begin']) + TTestSource.Lines(ABody) + TTestSource.Lines(['end;', 'procedure TRunner.Hilfe;', 'begin',
    '  ShowMessage(''Hilfe'');', 'end;', 'end.']);
end;

/// <summary>Helfer.pas: Frage zeigt einen TTaskDialog, Weiter ruft Frage auf.</summary>
function HelperUnit: string;
begin
  Result := TTestSource.Lines(['unit Helfer;', 'interface', 'procedure Frage;', 'procedure Weiter;', 'implementation',
    'procedure Frage;', 'var', '  mDialog: TTaskDialog;', 'begin', '  mDialog := TTaskDialog.Create(nil);', '  try',
    '    mDialog.Execute;', '  finally', '    mDialog.Free;', '  end;', 'end;', 'procedure Weiter;', 'begin', '  Frage;',
    'end;', 'end.']);
end;

/// <summary>Runner mit dem Rumpf ABody, der den Helfer nutzt.</summary>
function HelperScenario(const ABody: array of string): TModalScenario;
begin
  Result := Default(TModalScenario);
  Result.Put(cHelperFile, HelperUnit);
  Result.Put(cRunnerFile, RunnerUnit('Helfer', '', ABody));
end;

/// <summary>Treffer von modal-in-ide-callback in AFile; alle Units des Szenarios liegen in einem Projekt und im
/// Index.</summary>
function Run(const AScenario: TModalScenario; const AFile, AConfig: string): TArray<TRuleFinding>;
var
  mTexts: TDictionary<string, string>;
  mProject: TGroupProject;
  mFile: TTestFile;
  mContext: TRuleContext;
  mTree: TSyntaxTree;
begin
  mTexts := TDictionary<string, string>.Create;
  try
    mContext := Default(TRuleContext);
    mContext.Index := TSymbolIndex.Create;
    mProject := Default(TGroupProject);
    mProject.FileName := 'Pakete.dproj';
    mProject.Kind := TGroupProjectKind.Package;
    for mFile in AScenario.Files do
    begin
      mTexts.AddOrSetValue(UpperCase(mFile.Name), mFile.Text);
      mContext.Index.AddUnit(TIndexExtractor.ExtractText(mFile.Text, mFile.Name, nil, nil, True));
      mProject.Sources := mProject.Sources + [mFile.Name];
    end;
    mContext.FileName := AFile;
    mContext.RelativePath := AFile;
    mContext.UnitName := ChangeFileExt(AFile, '');
    mContext.Text := TTestFiles.Text(AScenario.Files, AFile);
    mTree := TSyntaxTreeCache.Parse(mContext.Text);
    try
      mContext.Tree := mTree;
      mContext.ProjectFiles := TProjectGroupFiles.Create([mProject], mContext.Index,
        function(const AFileName: string; out AText: string): Boolean
        begin
          Result := mTexts.TryGetValue(UpperCase(AFileName), AText);
        end,
        function(out AReason: string): Boolean
        begin
          AReason := '';
          Result := True;
        end);
      Result := TRuleEngine.Run([TModalInIdeCallbackRule.Create], SettingsOf(AConfig), mContext);
      mContext.ProjectFiles := nil;
    finally
      mTree.Free;
    end;
  finally
    mTexts.Free;
  end;
end;

function RunRunner(const AScenario: TModalScenario): TArray<TRuleFinding>;
begin
  Result := Run(AScenario, cRunnerFile, '');
end;

function Expect(const AChain: string): string;
begin
  Result := 'Modaler Aufruf im IDE-Ereignis: ' + AChain + '.' + cAdvice;
end;

{ TModalInIdeCallbackTests }

procedure TModalInIdeCallbackTests.DirectCallIsReported;
var
  mScenario: TModalScenario;
  mFound: TArray<TRuleFinding>;
begin
  mScenario := Default(TModalScenario);
  mScenario.Put(cRunnerFile, RunnerUnit('', '', ['  ShowMessage(''Jetzt'');']));
  mFound := RunRunner(mScenario);
  Assert.AreEqual(Integer(1), Integer(Length(mFound)), TRuleAssert.LineMessages(mFound));
  Assert.AreEqual(Expect(cEntry + ' → ShowMessage'), mFound[0].Message);
  Assert.AreEqual(TTestSource.LineOf(mScenario.Files[0].Text, 'ShowMessage(''Jetzt'')'),
    Integer(mFound[0].Range.StartPos.Line));
end;

procedure TModalInIdeCallbackTests.ChainOverTwoUnitsIsReported;
var
  mScenario: TModalScenario;
  mFound: TArray<TRuleFinding>;
begin
  mScenario := HelperScenario(['  Frage;']);
  mFound := RunRunner(mScenario);
  Assert.AreEqual(Integer(1), Integer(Length(mFound)), TRuleAssert.LineMessages(mFound));
  Assert.AreEqual(Expect(cEntry + ' → Frage (Helfer) → TTaskDialog.Execute'), mFound[0].Message);
  // Der Befund steht am Aufruf im Einstiegspunkt, nicht am Dialog in der anderen Unit.
  Assert.AreEqual(TTestSource.LineOf(TTestFiles.Text(mScenario.Files, cRunnerFile), '  Frage;'),
    Integer(mFound[0].Range.StartPos.Line));
  // Die Unit mit dem Dialog selbst hat keinen Einstiegspunkt.
  Assert.AreEqual(Integer(0), Integer(Length(Run(mScenario, cHelperFile, ''))));
end;

procedure TModalInIdeCallbackTests.ChainBeyondMaxDepthIsSilent;
var
  mScenario: TModalScenario;
  mFound: TArray<TRuleFinding>;
begin
  mScenario := HelperScenario(['  Weiter;']);
  mFound := RunRunner(mScenario);
  Assert.AreEqual(Expect(cEntry + ' → Weiter (Helfer) → Frage → TTaskDialog.Execute') + '|',
    TRuleAssert.Messages(mFound, '|'));
  // Weiter ist Ebene 1, Frage Ebene 2: Mit maxDepth 1 bleibt der Dialog ungesehen.
  Assert.AreEqual(Integer(0), Integer(Length(Run(mScenario, cRunnerFile, cDepthOne))));
  Assert.AreEqual(Integer(1), Integer(Length(Run(HelperScenario(['  Frage;']), cRunnerFile, cDepthOne))));
end;

procedure TModalInIdeCallbackTests.EveryCallSiteIsReported;
const
  cBody: array[0..7] of string = ('  if IsCodeInsight then', '    Weiter', '  else', '    Frage;', '  Weiter;',
    '  Leer;', '  Hilfe;', '  BeforeCompile(Project, IsCodeInsight, Cancel);');
  cEmpty: array[0..3] of string = ('procedure Leer;', 'begin', 'end;', 'end.');
var
  mScenario: TModalScenario;
  mFound: TArray<TRuleFinding>;
begin
  mScenario := Default(TModalScenario);
  mScenario.Put(cHelperFile, HelperUnit.Replace('procedure Weiter;'#10'implementation',
    'procedure Weiter;'#10'procedure Leer;'#10'implementation').Replace('end.', TTestSource.Lines(cEmpty)));
  mScenario.Put(cRunnerFile, RunnerUnit('Helfer', '', cBody));
  mFound := RunRunner(mScenario);
  Assert.AreEqual(4, Integer(Length(mFound)), TRuleAssert.LineMessages(mFound));
  Assert.AreEqual(Expect(cEntry + ' → Weiter (Helfer) → Frage → TTaskDialog.Execute'), mFound[0].Message);
  Assert.AreEqual(Expect(cEntry + ' → Frage (Helfer) → TTaskDialog.Execute'), mFound[1].Message);
  Assert.AreEqual(mFound[0].Message, mFound[2].Message);
  Assert.AreEqual(mFound[0].Range.StartPos.Line + 3, mFound[2].Range.StartPos.Line);
  Assert.AreEqual(Expect(cEntry + ' → TRunner.Hilfe → ShowMessage'), mFound[3].Message);
  // Mit maxDepth 1 reicht die Suche von Weiter nicht bis zum Dialog, auch wenn Frage schon besucht ist.
  mFound := Run(mScenario, cRunnerFile, cDepthOne);
  Assert.AreEqual(2, Integer(Length(mFound)), TRuleAssert.LineMessages(mFound));
end;

procedure TModalInIdeCallbackTests.QueuedDialogIsSilent;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := RunRunner(HelperScenario(['  TAtlasMainThread.Queue(TAtlasFeature.Tasks,', '    procedure', '    begin',
    '      Frage;', '    end);']));
  Assert.AreEqual(Integer(0), Integer(Length(mFound)), TRuleAssert.LineMessages(mFound));
  mFound := RunRunner(HelperScenario(['  TThread.ForceQueue(nil,', '    procedure', '    begin',
    '      ShowMessage(''Später'');', '    end);']));
  Assert.AreEqual(Integer(0), Integer(Length(mFound)), TRuleAssert.LineMessages(mFound));
end;

procedure TModalInIdeCallbackTests.QueuedMethodReferenceIsSilent;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := RunRunner(HelperScenario(['  TAtlasMainThread.Queue(TAtlasFeature.Tasks, Hilfe);']));
  Assert.AreEqual(Integer(0), Integer(Length(mFound)), TRuleAssert.LineMessages(mFound));
  // Einem Ereignis zugewiesen läuft Hilfe erst später.
  mFound := RunRunner(HelperScenario(['  FTimer.OnTimer := Hilfe;', '  FTimer.Enabled := True;']));
  Assert.AreEqual(Integer(0), Integer(Length(mFound)), TRuleAssert.LineMessages(mFound));
  // Ohne Queue ruft der Rumpf Hilfe auf: gemeldet.
  mFound := RunRunner(HelperScenario(['  Hilfe;']));
  Assert.AreEqual(Expect(cEntry + ' → TRunner.Hilfe → ShowMessage') + '|', TRuleAssert.Messages(mFound, '|'));
end;

/// <summary>Runner, dessen BeforeCompile die lokale Variable mAsk mit einer anonymen Methode füllt, die einen Dialog
/// zeigt, und danach AUse ausführt.</summary>
function AskScenario(const AUse: string): TModalScenario;
begin
  Result := Default(TModalScenario);
  Result.Put(cRunnerFile, RunnerUnit('', '', ['  mAsk := procedure', '    begin', '      ShowMessage(''x'');',
    '    end;', AUse]).Replace('var Cancel: Boolean);'#10'begin'#10, 'var Cancel: Boolean);'#10'var'#10 +
    '  mAsk: TThreadProcedure;'#10'begin'#10));
end;

procedure TModalInIdeCallbackTests.QueuedVariableIsSilent;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := RunRunner(AskScenario('  TThread.ForceQueue(nil, mAsk);'));
  Assert.AreEqual(0, Integer(Length(mFound)), TRuleAssert.LineMessages(mFound));
  mFound := RunRunner(AskScenario('  TThread.ForceQueue(nil, procedure begin mAsk(); end);'));
  Assert.AreEqual(0, Integer(Length(mFound)), TRuleAssert.LineMessages(mFound));
  // Hier läuft sie auch sofort.
  mFound := RunRunner(AskScenario('  TThread.ForceQueue(nil, mAsk);'#10'  mAsk();'));
  Assert.AreEqual(Expect(cEntry + ' → ShowMessage') + '|', TRuleAssert.Messages(mFound, '|'));
  mFound := RunRunner(AskScenario('  Ausfuehren(mAsk);'));
  Assert.AreEqual(Expect(cEntry + ' → ShowMessage') + '|', TRuleAssert.Messages(mFound, '|'));
  // Ein Feld kann jeder andere ausführen.
  mFound := RunRunner(AskScenario('  TThread.ForceQueue(nil, FAsk);'#10 +
    '  FAsk := procedure begin ShowMessage(''y''); end;'));
  Assert.Contains(TRuleAssert.Messages(mFound, '|'), 'ShowMessage');
end;

procedure TModalInIdeCallbackTests.GuardedBodyIsFollowed;
var
  mFound: TArray<TRuleFinding>;
begin
  // Eine Schutzroutine führt die anonyme Methode sofort aus: Der Dialog läuft im Ereignis.
  mFound := RunRunner(HelperScenario(['  TAtlasGuard.Run(TAtlasFeature.Tasks,', '    procedure', '    begin',
    '      Frage;', '    end);']));
  Assert.AreEqual(Expect(cEntry + ' → Frage (Helfer) → TTaskDialog.Execute') + '|', TRuleAssert.Messages(mFound, '|'));
end;

/// <summary>Basis.pas: TBasis.Frage ist virtuell; TLaut überschreibt sie mit einem Dialog, mit ASecond auch TLeise
/// (still).</summary>
function BaseUnit(ASecond: Boolean): string;
begin
  Result := TTestSource.Lines(['unit Basis;', 'interface', 'type', '  TBasis = class', '  public',
    '    procedure Frage; virtual; abstract;', '  end;', '  TLaut = class(TBasis)', '  public',
    '    procedure Frage; override;', '  end;']);
  if ASecond then
  begin
    Result := Result + TTestSource.Lines(['  TLeise = class(TBasis)', '  public', '    procedure Frage; override;',
      '  end;']);
  end;
  Result := Result + TTestSource.Lines(['implementation', 'procedure TLaut.Frage;', 'begin',
    '  MessageDlg(''Weiter?'', mtConfirmation, [mbYes, mbNo], 0);', 'end;']);
  if ASecond then
  begin
    Result := Result + TTestSource.Lines(['procedure TLeise.Frage;', 'begin', 'end;']);
  end;
  Result := Result + 'end.';
end;

procedure TModalInIdeCallbackTests.VirtualCallWithSeveralTargetsIsSilent;
var
  mScenario: TModalScenario;
  mFound: TArray<TRuleFinding>;
begin
  mScenario := Default(TModalScenario);
  mScenario.Put('Basis.pas', BaseUnit(True));
  mScenario.Put(cRunnerFile, RunnerUnit('Basis', '    FBasis: TBasis;' + #10, ['  FBasis.Frage;']));
  mFound := RunRunner(mScenario);
  Assert.AreEqual(Integer(0), Integer(Length(mFound)), TRuleAssert.LineMessages(mFound));
  // Mit genau einer Umsetzung folgt die Regel dem Aufruf.
  mScenario.Put('Basis.pas', BaseUnit(False));
  mFound := RunRunner(mScenario);
  Assert.AreEqual(Expect(cEntry + ' → TLaut.Frage (Basis) → MessageDlg') + '|', TRuleAssert.Messages(mFound, '|'));
end;

procedure TModalInIdeCallbackTests.InterfaceCallWithOneImplementationIsReported;
var
  mScenario: TModalScenario;
  mFound: TArray<TRuleFinding>;
begin
  mScenario := Default(TModalScenario);
  mScenario.Put('Dienst.pas', TTestSource.Lines(['unit Dienst;', 'interface', 'type', '  IFrager = interface',
    '    procedure Frage;', '  end;', '  TFrager = class(TInterfacedObject, IFrager)', '  public',
    '    procedure Frage;', '  end;', 'implementation', 'procedure TFrager.Frage;', 'begin',
    '  if InputQuery(''Titel'', ''Name'', FName) then', '    Exit;', 'end;', 'end.']));
  mScenario.Put(cRunnerFile, RunnerUnit('Dienst', '    FFrager: IFrager;' + #10, ['  FFrager.Frage;']));
  mFound := RunRunner(mScenario);
  Assert.AreEqual(Expect(cEntry + ' → TFrager.Frage (Dienst) → InputQuery') + '|', TRuleAssert.Messages(mFound, '|'));
  Assert.AreEqual(Integer(Ord(TRuleConfidence.Medium)), Integer(Ord(mFound[0].Confidence)));
end;

/// <summary>Nachbau von #3896 vor dem Fix: BeforeCompile → TrustedBeforeBuild (Tasks.Runner) → TAtlasTaskTrust.Check
/// (Tasks.Trust) → AskTrust (Shell.Tasks) → TTaskDialog.Execute, über drei Units.</summary>
function Issue3896Scenario: TModalScenario;
begin
  Result := Default(TModalScenario);
  Result.Put('Shell.Tasks.pas', TTestSource.Lines(['unit Shell.Tasks;', 'interface',
    'function AskTrust(const ATask: string): Boolean;', 'implementation',
    'function AskTrust(const ATask: string): Boolean;', 'var', '  mDialog: TTaskDialog;', 'begin',
    '  mDialog := TTaskDialog.Create(nil);', '  try', '    mDialog.Caption := ATask;',
    '    Result := mDialog.Execute and (mDialog.ModalResult = mrYes);', '  finally', '    mDialog.Free;', '  end;',
    'end;', 'end.']));
  Result.Put('Tasks.Trust.pas', TTestSource.Lines(['unit Tasks.Trust;', 'interface', 'type',
    '  TAtlasTaskTrust = class', '  public', '    class function Check(const ATask: string; AAsk: Boolean): Boolean;',
    '  end;', 'implementation', 'uses', '  Shell.Tasks;',
    'class function TAtlasTaskTrust.Check(const ATask: string; AAsk: Boolean): Boolean;', 'begin', '  Result := False;',
    '  if AAsk then', '    Result := AskTrust(ATask);', 'end;', 'end.']));
  Result.Put('Tasks.Runner.pas', TTestSource.Lines(['unit Tasks.Runner;', 'interface', 'uses', '  Tasks.Trust;', 'type',
    '  TAtlasTaskRunner = class(TNotifierObject, IOTAIDENotifier, IOTAIDENotifier50, IOTAIDENotifier80)', '  public',
    '    procedure BeforeCompile(const AProject: IOTAProject; AIsCodeInsight: Boolean; var ACancel: Boolean);',
    '  end;', 'implementation',
    'function TrustedBeforeBuild(const AProject: IOTAProject; ADecide: Boolean): Boolean;', 'begin',
    '  Result := TAtlasTaskTrust.Check(AProject.FileName, ADecide);', 'end;',
    'procedure TAtlasTaskRunner.BeforeCompile(const AProject: IOTAProject; AIsCodeInsight: Boolean;',
    '  var ACancel: Boolean);', 'begin', '  if not TrustedBeforeBuild(AProject, True) then', '    ACancel := True;',
    'end;', 'end.']));
end;

procedure TModalInIdeCallbackTests.Issue3896IsFound;
var
  mScenario: TModalScenario;
  mFound: TArray<TRuleFinding>;
begin
  mScenario := Issue3896Scenario;
  mFound := Run(mScenario, 'Tasks.Runner.pas', '');
  Assert.AreEqual(Expect('TAtlasTaskRunner.BeforeCompile → TrustedBeforeBuild → TAtlasTaskTrust.Check (Tasks.Trust) → ' +
    'AskTrust (Shell.Tasks) → TTaskDialog.Execute') + '|', TRuleAssert.Messages(mFound, '|'));
  Assert.AreEqual(TTestSource.LineOf(TTestFiles.Text(mScenario.Files, 'Tasks.Runner.pas'), 'if not TrustedBeforeBuild'),
    Integer(mFound[0].Range.StartPos.Line));
end;

procedure TModalInIdeCallbackTests.OtherMethodsAreSilent;
var
  mScenario: TModalScenario;
  mFound: TArray<TRuleFinding>;
begin
  // Hilfe zeigt einen Dialog, ist aber kein Ereignis; BeforeCompile ruft sie nicht auf.
  mFound := RunRunner(HelperScenario(['  Cancel := False;']));
  Assert.AreEqual(Integer(0), Integer(Length(mFound)), TRuleAssert.LineMessages(mFound));
  // Eine Klasse ohne Notifier-Interface hat keine Einstiegspunkte.
  mScenario := Default(TModalScenario);
  mScenario.Put(cRunnerFile, StringReplace(RunnerUnit('', '', ['  ShowMessage(''Jetzt'');']),
    'class(TNotifierObject, IOTAIDENotifier, IOTAIDENotifier50)', 'class(TObject)', []));
  mFound := RunRunner(mScenario);
  Assert.AreEqual(Integer(0), Integer(Length(mFound)), TRuleAssert.LineMessages(mFound));
end;

procedure TModalInIdeCallbackTests.ProcessMessagesAndMessageBoxAreReported;
var
  mScenario: TModalScenario;
  mFound: TArray<TRuleFinding>;
begin
  mScenario := Default(TModalScenario);
  mScenario.Put(cRunnerFile, RunnerUnit('', '', ['  Application.ProcessMessages;',
    '  Application.MessageBox(''Text'', ''Titel'', 0);', '  FForm.ShowModal;']));
  mFound := RunRunner(mScenario);
  Assert.AreEqual(Expect(cEntry + ' → Application.ProcessMessages') + '|' +
    Expect(cEntry + ' → Application.MessageBox') + '|' + Expect(cEntry + ' → ShowModal') + '|',
    TRuleAssert.Messages(mFound, '|'));
end;

procedure TModalInIdeCallbackTests.CallbacksOptionNamesEntryPoints;
var
  mScenario: TModalScenario;
begin
  mScenario := Default(TModalScenario);
  mScenario.Put('Eigen.pas', TTestSource.Lines(['unit Eigen;', 'interface', 'type',
    '  TEigen = class(TInterfacedObject, IMeinNotifier)', '  public', '    procedure Melde;', '  end;',
    'implementation', 'procedure TEigen.Melde;', 'begin', '  ShowMessage(''Gemeldet'');', 'end;', 'end.']));
  Assert.AreEqual(Integer(0), Integer(Length(Run(mScenario, 'Eigen.pas', ''))));
  Assert.AreEqual(Expect('TEigen.Melde → ShowMessage') + '|', TRuleAssert.Messages(Run(mScenario, 'Eigen.pas',
    '{"rules": {"modal-in-ide-callback": {"callbacks": ["IMein*.Melde"]}}}'), '|'));
  // Ohne Methodenteil zählen alle Methoden des Interfaces.
  Assert.AreEqual(Integer(1), Integer(Length(Run(mScenario, 'Eigen.pas',
    '{"rules": {"modal-in-ide-callback": {"callbacks": ["IMeinNotifier"]}}}'))));
  // Die Vorgabe nennt BeforeCompile, nicht aber eigene Methoden der Klasse.
  Assert.AreEqual(Integer(0), Integer(Length(Run(HelperScenario(['  Cancel := False;']), cRunnerFile,
    '{"rules": {"modal-in-ide-callback": {"callbacks": ["IOTAIDENotifier*.AfterCompile"]}}}'))));
end;

procedure TModalInIdeCallbackTests.ModalCallsAndDeferrersOptions;
var
  mDeferred: TModalScenario;
begin
  Assert.AreEqual(Expect(cEntry + ' → Weiter (Helfer) → Frage') + '|', TRuleAssert.Messages(Run(HelperScenario(
    ['  Weiter;']), cRunnerFile, '{"rules": {"modal-in-ide-callback": {"modalCalls": ["Frage"]}}}'), '|'));
  mDeferred := HelperScenario(['  TPlan.Spaeter(', '    procedure', '    begin', '      Frage;', '    end);']);
  Assert.AreEqual(Integer(1), Integer(Length(Run(mDeferred, cRunnerFile, ''))));
  Assert.AreEqual(Integer(0), Integer(Length(Run(mDeferred, cRunnerFile,
    '{"rules": {"modal-in-ide-callback": {"deferrers": ["TPlan.Spaeter"]}}}'))));
end;

procedure TModalInIdeCallbackTests.SimilarNamesAreSilent;
var
  mScenario: TModalScenario;
  mFound: TArray<TRuleFinding>;
  mName: string;
begin
  // ShowMessageView (IOTAMessageServices) blendet nur das Meldungsfenster ein.
  mScenario := Default(TModalScenario);
  mScenario.Put(cRunnerFile, RunnerUnit('', '', [
    '  (BorlandIDEServices as IOTAMessageServices).ShowMessageView(nil);', '  ShowMessageLater(''x'');',
    '  MessageDlgCount := 0;']));
  mFound := RunRunner(mScenario);
  Assert.AreEqual(Integer(0), Integer(Length(mFound)), TRuleAssert.LineMessages(mFound));
  for mName in TArray<string>.Create('ShowMessage', 'ShowMessageFmt', 'ShowMessagePos', 'MessageDlg', 'MessageDlgPos',
    'MessageDlgPosHelp', 'TaskMessageDlg', 'TaskMessageDlgPos', 'TaskMessageDlgPosHelp') do
  begin
    mScenario := Default(TModalScenario);
    mScenario.Put(cRunnerFile, RunnerUnit('', '', ['  ' + mName + '(''x'');']));
    Assert.AreEqual(Expect(cEntry + ' → ' + mName) + '|', TRuleAssert.Messages(RunRunner(mScenario), '|'));
  end;
end;

procedure TModalInIdeCallbackTests.FieldsAndVariablesAreSilent;
var
  mScenario: TModalScenario;
  mFound: TArray<TRuleFinding>;
begin
  mScenario := Default(TModalScenario);
  mScenario.Put(cRunnerFile, RunnerUnit('', '    ShowMessage: Boolean;' + #10, ['  var InputBox: Integer := 0;',
    '  if ShowMessage then', '    Inc(InputBox);', '  Self.ShowMessage := False;']));
  mFound := RunRunner(mScenario);
  // Hilfe ruft im Text der Unit ShowMessage auf, ist hier aber nicht erreichbar.
  Assert.AreEqual(Integer(0), Integer(Length(mFound)), TRuleAssert.LineMessages(mFound));
end;

procedure TModalInIdeCallbackTests.ChainSearchStaysCheap;
const
  cUnits = 40;
  cBudgetMs = 1500;
var
  mScenario: TModalScenario;
  mIndex: Integer;
  mFound: TArray<TRuleFinding>;
  mBenchmark: TTestBenchmark;
begin
  // Eine Kette über fünf Units bis zum Dialog, daneben viele Units mit gleichnamigen Routinen ohne Dialog.
  mScenario := Default(TModalScenario);
  mScenario.Put('Stufe0.pas', TTestSource.Lines(['unit Stufe0;', 'interface', 'procedure Schritt0;',
    'implementation', 'procedure Schritt0;', 'begin', '  ShowMessage(''Ende'');', 'end;', 'end.']));
  for mIndex := 1 to 4 do
  begin
    mScenario.Put(Format('Stufe%d.pas', [mIndex]), TTestSource.Lines([Format('unit Stufe%d;', [mIndex]), 'interface',
      Format('procedure Schritt%d;', [mIndex]), 'implementation', 'uses', Format('  Stufe%d;', [mIndex - 1]),
      Format('procedure Schritt%d;', [mIndex]), 'begin', Format('  Schritt%d;', [mIndex - 1]), 'end;', 'end.']));
  end;
  for mIndex := 1 to cUnits do
  begin
    mScenario.Put(Format('Neben%d.pas', [mIndex]), TTestSource.Lines([Format('unit Neben%d;', [mIndex]), 'interface',
      'procedure Schritt4;', 'implementation', 'procedure Schritt4;', 'begin', '  Exit;', 'end;', 'end.']));
  end;
  mScenario.Put(cRunnerFile, RunnerUnit('Stufe4', '', ['  Schritt4;', '  Cancel := False;']));
  mFound := RunRunner(mScenario);
  Assert.AreEqual(Integer(1), Integer(Length(mFound)), TRuleAssert.LineMessages(mFound));
  mBenchmark := TTestBenchmark.Measure(cBudgetMs, 5,
    procedure
    begin
      RunRunner(mScenario);
    end);
  Assert.IsTrue(mBenchmark.Within(cBudgetMs), mBenchmark.Describe('modal-in-ide-callback über ' +
    IntToStr(cUnits + 6) + ' Units', cBudgetMs));
end;

initialization
  TDUnitX.RegisterTestFixture(TModalInIdeCallbackTests);

end.
