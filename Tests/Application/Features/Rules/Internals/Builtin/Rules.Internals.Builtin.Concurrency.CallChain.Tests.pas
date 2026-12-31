unit Rules.Internals.Builtin.Concurrency.CallChain.Tests;

// Tests von blocking-call-in-main-thread über Aufrufketten (#3635): Der Befund steht an der blockierenden Stelle
// (Hilfsklasse einer anderen Unit) und nennt die Kette vom Einstiegspunkt des Hauptthreads. Zwei Units im Projekt wie
// im Issue, Einstiegspunkte, Abbrüche der Kette (TTask.Run, Thread-Klassen), Zyklen, Tiefe, Umsetzungen hinter
// Interfaces und die Zeitmessung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TBlockingCallChainTests = class
  public
    [Test]
    procedure IssueProbeReportsBothChains;
    [Test]
    procedure TaskRunBreaksTheChain;
    [Test]
    procedure DepthZeroIsAsBefore;
    [Test]
    procedure DepthLimitsTheChain;
    [Test]
    procedure FreeRoutineIsReported;
    [Test]
    procedure FormMethodIsAnEntryPoint;
    [Test]
    procedure HandlerIsAnEntryPoint;
    [Test]
    procedure TimerPaintAndNotifierAreEntryPoints;
    [Test]
    procedure OnTimerAssignmentMakesAnEntryPoint;
    [Test]
    procedure ThreadClassBreaksTheChain;
    [Test]
    procedure AnonymousMethodsBreakTheChain;
    [Test]
    procedure PlainCallBesideAnonymousOneKeepsTheChain;
    /// <summary>Der Handler ruft die Routine direkt nur in einem Task, über den Mittler aber im Hauptthread (#4587).
    /// </summary>
    [Test]
    procedure SecondPathCountsAfterAnonymousCall;
    [Test]
    procedure RecursionAndCyclesEnd;
    [Test]
    procedure InterfaceWithOneImplementationIsMedium;
    [Test]
    procedure InterfaceWithTwoImplementationsIsSilent;
    [Test]
    procedure VirtualMethodWithOverrideIsSilent;
    [Test]
    procedure DetailsNameEveryLinkWithFileAndLine;
    [Test]
    procedure OtherEntryPointsAreCounted;
    [Test]
    procedure IncompleteProjectKeepsOnlyDirectFindings;
    [Test]
    procedure UnitOutsideAnyProjectIsSilent;
    [Test]
    procedure RoutineWithoutEntryPointIsSilent;
    [Test]
    procedure FileCallsCountOnlyInLoops;
    [Test]
    procedure HttpCallsCountEverywhere;
    [Test]
    procedure StringListLoadFromFileInLoop;
    [Test]
    procedure IoCallsListAndRuleCanBeSwitchedOff;
    [Test]
    procedure EntryPointOptionsAreParsed;
    [Test]
    procedure OptionsAreValidated;
    [Test]
    procedure IoCallEntriesAreParsed;
    [Test]
    procedure NamesInTooManyFilesAreNotFollowed;
    [Test]
    procedure SearchBudgetEndsTheSearch;
    [Test]
    [Category('Benchmark')]
    procedure ChainSearchInLargeProject;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.StrUtils,
  System.Diagnostics,
  System.Generics.Collections,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Configuration.TestSupport,
  Atlas.Common.Architecture.Adapters.GroupFiles,
  Atlas.Common.Projects.Contract.Group,
  Atlas.Common.Findings.Contract,
  Atlas.Tests.Files,
  Atlas.Tests.RuleAssert,
  Atlas.Tests.SourceText,
  Rules.Contract,
  Rules.Internals.Engine,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Concurrency.MainThread,
  Rules.Internals.Builtin.Concurrency.EntryPoints,
  Rules.Internals.Builtin.Concurrency.IoCalls,
  Atlas.Common.Severity.Contract;

const
  cAdvice = ' Besser die Arbeit mit TTask.Run auslagern und das Ergebnis über TThread.Queue melden.';
  cLaderFile = 'Lader.pas';
  cFormFile = 'ExportForm.pas';
  cMittlerFile = 'Mittler.pas';
  cCallerFile = 'Aufrufer.pas';
  cWaiterFile = 'Waiter.pas';
  cBasisFile = 'Basis.pas';
  cAppFile = 'App.dpr';
  cArrow = ' → ';

  cSystemText = 'unit System;'#10'interface'#10'type'#10'  TObject = class'#10'  public'#10'    procedure Free;'#10 +
    '  end;'#10'  IInterface = interface'#10'  end;'#10'  TInterfacedObject = class(TObject, IInterface)'#10'  end;'#10 +
    'implementation'#10'procedure TObject.Free;'#10'begin'#10'end;'#10'end.';

type
  /// <summary>Dateien, Projekte und Einstellungen eines Testlaufs.</summary>
  TChainScenario = record
    Files: TArray<TTestFile>;
    Config: string;
    Incomplete: Boolean;
    InProject: Boolean;
    procedure Put(const AName, AText: string);
  end;

procedure TChainScenario.Put(const AName, AText: string);
begin
  TTestFiles.Put(Files, AName, AText);
end;

/// <summary>Lader.pas wie im Issue: Wartet in einer Schleife und liest Dateien in einer Schleife.</summary>
function LaderText: string;
begin
  Result := 'unit Lader;'#10'interface'#10'type'#10'  TVorlagenLader = class'#10'  public'#10 +
    '    procedure WarteAufDienst;'#10'    function LadeAlle(const AOrdner: string): Integer;'#10'  end;'#10 +
    'implementation'#10 +
    'procedure TVorlagenLader.WarteAufDienst;'#10'begin'#10'  while not FileExists(''bereit.flag'') do'#10 +
    '  begin'#10'    Sleep(200);'#10'  end;'#10'end;'#10 +
    'function TVorlagenLader.LadeAlle(const AOrdner: string): Integer;'#10'var'#10'  mDatei: string;'#10'begin'#10 +
    '  Result := 0;'#10'  for mDatei in TDirectory.GetFiles(AOrdner, ''*.xml'') do'#10'  begin'#10 +
    '    Inc(Result, Length(TFile.ReadAllText(mDatei, TEncoding.UTF8)));'#10'  end;'#10'end;'#10'end.';
end;

/// <summary>Formular AUnit mit der Klasse AClass und dem Handler btnExportClick, dessen Rumpf ABody ist; AUses nennt die
/// Units, AFields die Felder (je Zeile eingerückt und mit Zeilenende), AVars den var-Abschnitt des Handlers.</summary>
function FormUnitNamed(const AUnit, AClass, AUses, AFields, AVars, ABody: string): string;
begin
  Result := 'unit ' + AUnit + ';'#10'interface'#10'uses'#10'  ' + AUses + ';'#10'type'#10'  ' + AClass +
    ' = class(TForm)'#10'  private'#10 + AFields + '  public'#10'    procedure btnExportClick(Sender: TObject);'#10 +
    '  end;'#10'implementation'#10'procedure ' + AClass + '.btnExportClick(Sender: TObject);'#10 + AVars + 'begin'#10 +
    ABody + 'end;'#10'end.';
end;

function FormUnit(const AUses, AFields, AVars, ABody: string): string;
begin
  Result := FormUnitNamed('ExportForm', 'TfrmExport', AUses, AFields, AVars, ABody);
end;

/// <summary>ExportForm.pas: Formular, dessen Handler ABody ausführt.</summary>
function FormText(const ABody: string): string;
begin
  Result := FormUnit('Lader', '    FLader: TVorlagenLader;'#10, '', ABody);
end;

/// <summary>Lader.pas nur mit WarteAufDienst (Sleep in Zeile 11).</summary>
function SmallLader: string;
begin
  Result := TTestSource.Lines(['unit Lader;', 'interface', 'type', '  TVorlagenLader = class', '  public',
    '    procedure WarteAufDienst;', '  end;', 'implementation', 'procedure TVorlagenLader.WarteAufDienst;', 'begin',
    '  Sleep(200);', 'end;', 'end.']);
end;

/// <summary>Mittler.pas: TMittler.Weiter ruft den Lader auf.</summary>
function MittlerText: string;
begin
  Result := TTestSource.Lines(['unit Mittler;', 'interface', 'uses', '  Lader;', 'type', '  TMittler = class', '  private',
    '    FLader: TVorlagenLader;', '  public', '    procedure Weiter;', '  end;', 'implementation',
    'procedure TMittler.Weiter;', 'begin', '  FLader.WarteAufDienst;', 'end;', 'end.']);
end;

/// <summary>Projekt mit dem kleinen Lader, App.dpr und den Dateien AFiles (Name, Text im Wechsel).</summary>
function SmallScenario(const AFiles: array of string): TChainScenario;
var
  mIndex: Integer;
begin
  Result := Default(TChainScenario);
  Result.InProject := True;
  Result.Put(cAppFile, 'program App;'#10'begin'#10'end.');
  Result.Put(cLaderFile, SmallLader);
  mIndex := 0;
  while mIndex < High(AFiles) do
  begin
    Result.Put(AFiles[mIndex], AFiles[mIndex + 1]);
    Inc(mIndex, 2);
  end;
end;

/// <summary>Formular, Mittler und kleiner Lader: Handler → Weiter → WarteAufDienst.</summary>
function ThreeUnitScenario: TChainScenario;
begin
  Result := SmallScenario([cMittlerFile, MittlerText, cFormFile,
    FormUnit('Mittler', '    FMittler: TMittler;'#10, '', '  FMittler.Weiter;'#10)]);
end;

/// <summary>Aufrufer.pas: Klasse AClass(AParents) mit der Methode ADeclaration, die den Lader aufruft; AMethod ist ihr
/// Kopf in der Implementierung (ohne procedure und Klassenname).</summary>
function CallerText(const AClass, AParents, ADeclaration, AMethod: string): string;
begin
  Result := TTestSource.Lines(['unit Aufrufer;', 'interface', 'uses', '  Lader;', 'type', '  ' + AClass + ' = class(' + AParents + ')',
    '  private', '    FLader: TVorlagenLader;', '  public', '    ' + ADeclaration, '  end;', 'implementation',
    'procedure ' + AClass + '.' + AMethod, 'begin', '  FLader.WarteAufDienst;', 'end;', 'end.']);
end;

function Expect(const ASubject, AChain: string): string;
begin
  Result := ASubject + ' blockiert den Hauptthread: ' + AChain + '.' + cAdvice + #10;
end;

/// <summary>Zeile (ab 1) der letzten Zeile in AText, die AFragment enthält.</summary>
function LastLineOf(const AText, AFragment: string): Integer;
var
  mLines: TArray<string>;
  mIndex: Integer;
begin
  Result := 0;
  mLines := AText.Split([#10]);
  for mIndex := 0 to High(mLines) do
  begin
    if mLines[mIndex].Contains(AFragment) then
    begin
      Result := mIndex + 1;
    end;
  end;
end;

/// <summary>Waiter.pas: IWaiter und TWaiter, dessen Warten schläft; mit ASecond eine zweite Umsetzung.</summary>
function WaiterText(ASecond: Boolean): string;
begin
  Result := TTestSource.Lines(['unit Waiter;', 'interface', 'type', '  IWaiter = interface', '    procedure Warten;', '  end;',
    '  TWaiter = class(TInterfacedObject, IWaiter)', '  public', '    procedure Warten;', '  end;']);
  if ASecond then
  begin
    Result := Result + TTestSource.Lines(['  TWaiterZwei = class(TInterfacedObject, IWaiter)', '  public', '    procedure Warten;',
      '  end;']);
  end;
  Result := Result + TTestSource.Lines(['implementation', 'procedure TWaiter.Warten;', 'begin', '  Sleep(200);', 'end;']);
  if ASecond then
  begin
    Result := Result + TTestSource.Lines(['procedure TWaiterZwei.Warten;', 'begin', 'end;']);
  end;
  Result := Result + 'end.';
end;

/// <summary>Basis.pas: TBasis.Arbeit ist virtuell, TAbgeleitet überschreibt sie und schläft; mit ASecond überschreibt
/// TZweite sie ebenfalls.</summary>
function BasisText(ASecond: Boolean): string;
begin
  Result := TTestSource.Lines(['unit Basis;', 'interface', 'type', '  TBasis = class', '  public', '    procedure Arbeit; virtual;',
    '  end;', '  TAbgeleitet = class(TBasis)', '  public', '    procedure Arbeit; override;', '  end;']);
  if ASecond then
  begin
    Result := Result + TTestSource.Lines(['  TZweite = class(TBasis)', '  public', '    procedure Arbeit; override;', '  end;']);
  end;
  Result := Result + TTestSource.Lines(['implementation', 'procedure TBasis.Arbeit;', 'begin', 'end;',
    'procedure TAbgeleitet.Arbeit;', 'begin', '  Sleep(200);', 'end;']);
  if ASecond then
  begin
    Result := Result + TTestSource.Lines(['procedure TZweite.Arbeit;', 'begin', 'end;']);
  end;
  Result := Result + 'end.';
end;

function IssueScenario: TChainScenario;
begin
  Result := Default(TChainScenario);
  Result.InProject := True;
  Result.Put(cAppFile, 'program App;'#10'uses'#10'  Lader, ExportForm;'#10'begin'#10'end.');
  Result.Put(cLaderFile, LaderText);
  Result.Put(cFormFile, FormText('  FLader.WarteAufDienst;'#10'  Tag := FLader.LadeAlle(ExtractFilePath(ParamStr(0)));'#10));
end;

/// <summary>Index über die Units des Szenarios (ohne die .dpr).</summary>
function IndexOf(const AScenario: TChainScenario; const ATexts: TDictionary<string, string>): ISymbolIndex;
var
  mEntry: TTestFile;
  mUnit: TUnitIndex;
begin
  Result := TSymbolIndex.Create;
  Result.AddUnit(TIndexExtractor.ExtractText(cSystemText, 'System.pas', nil));
  for mEntry in AScenario.Files do
  begin
    ATexts.AddOrSetValue(UpperCase(mEntry.Name), mEntry.Text);
    if SameText(ExtractFileExt(mEntry.Name), '.pas') then
    begin
      mUnit := TIndexExtractor.ExtractText(mEntry.Text, mEntry.Name, nil, nil, True);
      mUnit.Hash := mEntry.Text;
      Result.AddUnit(mUnit);
    end;
  end;
end;

function ProjectOf(const AScenario: TChainScenario): TArray<TGroupProject>;
var
  mProject: TGroupProject;
  mEntry: TTestFile;
begin
  mProject := Default(TGroupProject);
  mProject.FileName := 'App.dproj';
  mProject.Kind := TGroupProjectKind.Application;
  for mEntry in AScenario.Files do
  begin
    mProject.Sources := mProject.Sources + [mEntry.Name];
  end;
  Result := nil;
  if AScenario.InProject then
  begin
    Result := [mProject];
  end;
end;

/// <summary>Treffer von blocking-call-in-main-thread für die Datei ACheck des Szenarios.</summary>
function Run(const AScenario: TChainScenario; const ACheck: string): TArray<TRuleFinding>;
var
  mTexts: TDictionary<string, string>;
  mContext: TRuleContext;
  mTree: TSyntaxTree;
  mIncomplete: Boolean;
begin
  mIncomplete := AScenario.Incomplete;
  mTexts := TDictionary<string, string>.Create;
  try
    mContext := Default(TRuleContext);
    mContext.Index := IndexOf(AScenario, mTexts);
    mTree := TSyntaxTreeCache.Parse(TTestFiles.Text(AScenario.Files, ACheck));
    try
      mContext.FileName := ACheck;
      mContext.RelativePath := ACheck;
      mContext.UnitName := ChangeFileExt(ACheck, '');
      mContext.Text := TTestFiles.Text(AScenario.Files, ACheck);
      mContext.Tree := mTree;
      mContext.ProjectFiles := TProjectGroupFiles.Create(ProjectOf(AScenario), mContext.Index,
        function(const AFileName: string; out AText: string): Boolean
        begin
          Result := mTexts.TryGetValue(UpperCase(AFileName), AText);
        end,
        function(out AReason: string): Boolean
        begin
          Result := not mIncomplete;
          if mIncomplete then
          begin
            AReason := 'Index läuft (1 von 3 Units)';
          end;
        end);
      Result := TRuleEngine.Run([TBlockingCallInMainThreadRule.Create], SettingsOf(AScenario.Config), mContext);
      mContext.ProjectFiles := nil;
    finally
      mTree.Free;
    end;
  finally
    mTexts.Free;
  end;
end;

/// <summary>Namen der Einstiegspunkte in Reihenfolge der Aufzählung, durch Komma getrennt.</summary>
function KindNames(const AKinds: TMainThreadEntries): string;
var
  mKind: TMainThreadEntry;
begin
  Result := '';
  for mKind := Low(TMainThreadEntry) to High(TMainThreadEntry) do
  begin
    if mKind in AKinds then
    begin
      if Result <> '' then
      begin
        Result := Result + ',';
      end;
      Result := Result + TMainThreadEntryOptions.NameOf(mKind);
    end;
  end;
end;

/// <summary>Unit mit eigenen leeren Routinen R0 bis R2, die ihre Namen verwendet: Der Wortindex nennt sie für die
/// Namen, die Aufrufe gelten aber den eigenen Routinen, nicht denen der Hilfsunits.</summary>
function FillerText(AIndex: Integer): string;
begin
  Result := TTestSource.Lines([Format('unit Fueller%d;', [AIndex]), 'interface', 'procedure Lauf;', 'implementation',
    'procedure R0;', 'begin', 'end;', 'procedure R1;', 'begin', 'end;', 'procedure R2;', 'begin', 'end;',
    'procedure Lauf;', 'begin', '  R0;', '  R1;', '  R2;', 'end;', 'end.']);
end;

/// <summary>Hilfsroutinen R2 → R1 → R0 (Sleep) in eigenen Units, AFillers Units, die ihre Namen nennen, und ein
/// Formular, dessen Handler ABody ausführt (AUses nennt die Unit der Routine).</summary>
function HopScenario(AFillers: Integer; const AUses, ABody: string): TChainScenario;
var
  mIndex: Integer;
begin
  Result := SmallScenario(['Hop0.pas', TTestSource.Lines(['unit Hop0;', 'interface', 'procedure R0;', 'implementation',
    'procedure R0;', 'begin', '  Sleep(300);', 'end;', 'end.']), 'Hop1.pas', TTestSource.Lines(['unit Hop1;', 'interface',
    'procedure R1;', 'implementation', 'uses', '  Hop0;', 'procedure R1;', 'begin', '  R0;', 'end;', 'end.']), 'Hop2.pas',
    TTestSource.Lines(['unit Hop2;', 'interface', 'procedure R2;', 'implementation', 'uses', '  Hop1;', 'procedure R2;',
    'begin', '  R1;', 'end;', 'end.']), cFormFile, FormUnit(AUses, '', '', ABody)]);
  for mIndex := 1 to AFillers do
  begin
    Result.Put(Format('Fueller%d.pas', [mIndex]), FillerText(mIndex));
  end;
end;

function Messages(const AFound: TArray<TRuleFinding>): string;
begin
  Result := TRuleAssert.Messages(AFound, #10);
end;

function Config(const AOptions: string): string;
begin
  Result := '{"rules": {"blocking-call-in-main-thread": {' + AOptions + '}}}';
end;

{ TBlockingCallChainTests }

procedure TBlockingCallChainTests.IssueProbeReportsBothChains;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Run(IssueScenario, cLaderFile);
  Assert.AreEqual(2, Integer(Length(mFound)));
  Assert.AreEqual('Sleep(200) blockiert den Hauptthread: TfrmExport.btnExportClick' + cArrow +
    'TVorlagenLader.WarteAufDienst.' + cAdvice, mFound[0].Message);
  Assert.AreEqual('TFile.ReadAllText in einer Schleife blockiert den Hauptthread: TfrmExport.btnExportClick' + cArrow +
    'TVorlagenLader.LadeAlle.' + cAdvice, mFound[1].Message);
  Assert.AreEqual('blocking-call-in-main-thread', mFound[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFound[0].Severity));
  // An der blockierenden Stelle: Sleep in Zeile 13, TFile.ReadAllText in Zeile 23 (ab 0).
  Assert.AreEqual(13, mFound[0].Range.StartPos.Line);
  Assert.AreEqual(4, mFound[0].Range.StartPos.Character);
  Assert.AreEqual(23, mFound[1].Range.StartPos.Line);
  Assert.AreEqual(29, mFound[1].Range.StartPos.Character);
  // Die Datei des Handlers hat keinen Befund: Er wartet nicht selbst.
  Assert.AreEqual(0, Integer(Length(Run(IssueScenario, cFormFile))));
end;

procedure TBlockingCallChainTests.TaskRunBreaksTheChain;
var
  mScenario: TChainScenario;
begin
  mScenario := IssueScenario;
  mScenario.Put(cFormFile, FormText('  TTask.Run('#10'    procedure'#10'    begin'#10'      FLader.WarteAufDienst;'#10 +
    '      FLader.LadeAlle(''x'');'#10'    end);'#10));
  Assert.AreEqual('', Messages(Run(mScenario, cLaderFile)));
end;

procedure TBlockingCallChainTests.DepthZeroIsAsBefore;
var
  mScenario: TChainScenario;
begin
  mScenario := IssueScenario;
  mScenario.Config := Config('"maxDepth": 0');
  Assert.AreEqual('', Messages(Run(mScenario, cLaderFile)));
  // Direkte Befunde bleiben: Sleep im Handler selbst.
  mScenario.Put(cFormFile, FormText('  Sleep(500);'#10));
  Assert.AreEqual(1, Integer(Length(Run(mScenario, cFormFile))));
end;

procedure TBlockingCallChainTests.DepthLimitsTheChain;
var
  mScenario: TChainScenario;
  mChain: string;
begin
  mScenario := ThreeUnitScenario;
  mChain := 'TfrmExport.btnExportClick' + cArrow + 'TMittler.Weiter' + cArrow + 'TVorlagenLader.WarteAufDienst';
  Assert.AreEqual(Expect('Sleep(200)', mChain), Messages(Run(mScenario, cLaderFile)));
  mScenario.Config := Config('"maxDepth": 2');
  Assert.AreEqual(Expect('Sleep(200)', mChain), Messages(Run(mScenario, cLaderFile)));
  // Eine Ebene weniger: Der Einstiegspunkt liegt zwei Aufrufe über der blockierenden Routine.
  mScenario.Config := Config('"maxDepth": 1');
  Assert.AreEqual('', Messages(Run(mScenario, cLaderFile)));
  Assert.AreEqual('', Messages(Run(mScenario, cMittlerFile)));
end;

procedure TBlockingCallChainTests.FreeRoutineIsReported;
var
  mScenario: TChainScenario;
begin
  mScenario := SmallScenario(['Helfer.pas', TTestSource.Lines(['unit Helfer;', 'interface', 'procedure WarteBis;', 'implementation',
    'procedure WarteBis;', 'begin', '  Sleep(300);', 'end;', 'end.']), cFormFile,
    FormUnit('Helfer', '', '', '  WarteBis;'#10)]);
  Assert.AreEqual(Expect('Sleep(300)', 'TfrmExport.btnExportClick' + cArrow + 'WarteBis'),
    Messages(Run(mScenario, 'Helfer.pas')));
end;

procedure TBlockingCallChainTests.FormMethodIsAnEntryPoint;
var
  mScenario: TChainScenario;
  mExpected: string;
begin
  mScenario := SmallScenario([cFormFile, TTestSource.Lines(['unit ExportForm;', 'interface', 'uses', '  Lader;', 'type',
    '  TfrmExport = class(TForm)', '  private', '    FLader: TVorlagenLader;', '  public', '    procedure Aktualisieren;',
    '  end;', 'implementation', 'procedure TfrmExport.Aktualisieren;', 'begin', '  FLader.WarteAufDienst;', 'end;',
    'end.'])]);
  mExpected := Expect('Sleep(200)', 'TfrmExport.Aktualisieren' + cArrow + 'TVorlagenLader.WarteAufDienst');
  Assert.AreEqual(mExpected, Messages(Run(mScenario, cLaderFile)));
  // Eine Methode ohne Sender ist kein Handler, aber eine Methode des Formulars.
  mScenario.Config := Config('"entryPoints": ["forms"]');
  Assert.AreEqual(mExpected, Messages(Run(mScenario, cLaderFile)));
  mScenario.Config := Config('"entryPoints": ["handlers", "timers", "paint", "notifiers"]');
  Assert.AreEqual('', Messages(Run(mScenario, cLaderFile)));
  // Eine leere Liste wählt alle Arten.
  mScenario.Config := Config('"entryPoints": []');
  Assert.AreEqual(mExpected, Messages(Run(mScenario, cLaderFile)));
end;

procedure TBlockingCallChainTests.HandlerIsAnEntryPoint;
var
  mScenario: TChainScenario;
  mExpected: string;
begin
  mScenario := SmallScenario([cCallerFile, CallerText('TKontroller', 'TObject', 'procedure Klick(Sender: TObject);',
    'Klick(Sender: TObject);')]);
  mExpected := Expect('Sleep(200)', 'TKontroller.Klick' + cArrow + 'TVorlagenLader.WarteAufDienst');
  Assert.AreEqual(mExpected, Messages(Run(mScenario, cLaderFile)));
  mScenario.Config := Config('"entryPoints": ["handlers"]');
  Assert.AreEqual(mExpected, Messages(Run(mScenario, cLaderFile)));
  // Kein Formular: Mit forms allein ist die Klasse kein Einstiegspunkt.
  mScenario.Config := Config('"entryPoints": ["forms"]');
  Assert.AreEqual('', Messages(Run(mScenario, cLaderFile)));
end;

procedure TBlockingCallChainTests.TimerPaintAndNotifierAreEntryPoints;
var
  mScenario: TChainScenario;
begin
  mScenario := SmallScenario([cCallerFile, CallerText('TMeinTimer', 'TTimer', 'procedure Timer; override;',
    'Timer;')]);
  Assert.AreEqual(Expect('Sleep(200)', 'TMeinTimer.Timer' + cArrow + 'TVorlagenLader.WarteAufDienst'),
    Messages(Run(mScenario, cLaderFile)));
  mScenario.Config := Config('"entryPoints": ["paint", "notifiers", "handlers", "forms"]');
  Assert.AreEqual('', Messages(Run(mScenario, cLaderFile)));
  mScenario := SmallScenario([cCallerFile, CallerText('TMeinPanel', 'TCustomControl', 'procedure Paint; override;',
    'Paint;')]);
  Assert.AreEqual(Expect('Sleep(200)', 'TMeinPanel.Paint' + cArrow + 'TVorlagenLader.WarteAufDienst'),
    Messages(Run(mScenario, cLaderFile)));
  mScenario.Config := Config('"entryPoints": ["timers", "notifiers", "handlers", "forms"]');
  Assert.AreEqual('', Messages(Run(mScenario, cLaderFile)));
  mScenario := SmallScenario([cCallerFile, CallerText('TMeinNotifier', 'TNotifierObject, IOTAIDENotifier',
    'procedure AfterCompile(Succeeded: Boolean);', 'AfterCompile(Succeeded: Boolean);')]);
  Assert.AreEqual(Expect('Sleep(200)', 'TMeinNotifier.AfterCompile' + cArrow + 'TVorlagenLader.WarteAufDienst'),
    Messages(Run(mScenario, cLaderFile)));
  mScenario.Config := Config('"entryPoints": ["timers", "paint", "forms"]');
  Assert.AreEqual('', Messages(Run(mScenario, cLaderFile)));
end;

procedure TBlockingCallChainTests.OnTimerAssignmentMakesAnEntryPoint;
var
  mScenario: TChainScenario;
begin
  mScenario := SmallScenario([cCallerFile, TTestSource.Lines(['unit Aufrufer;', 'interface', 'uses', '  Lader;', 'type',
    '  TTicker = class', '  private', '    FLader: TVorlagenLader;', '    procedure Tick;', '  public',
    '    constructor Create(ATimer: TTimer);', '  end;', 'implementation', 'constructor TTicker.Create(ATimer: TTimer);',
    'begin', '  inherited Create;', '  ATimer.OnTimer := Tick;', 'end;', 'procedure TTicker.Tick;', 'begin',
    '  FLader.WarteAufDienst;', 'end;', 'end.'])]);
  Assert.AreEqual(Expect('Sleep(200)', 'TTicker.Tick' + cArrow + 'TVorlagenLader.WarteAufDienst'),
    Messages(Run(mScenario, cLaderFile)));
  mScenario.Config := Config('"entryPoints": ["handlers", "forms", "paint", "notifiers"]');
  Assert.AreEqual('', Messages(Run(mScenario, cLaderFile)));
end;

procedure TBlockingCallChainTests.ThreadClassBreaksTheChain;
var
  mScenario: TChainScenario;
begin
  mScenario := SmallScenario([cCallerFile, TTestSource.Lines(['unit Aufrufer;', 'interface', 'uses', '  Lader;', 'type',
    '  TArbeiter = class(TThread)', '  private', '    FLader: TVorlagenLader;', '  protected',
    '    procedure Execute; override;', '  public', '    procedure Los;', '  end;', 'implementation',
    'procedure TArbeiter.Execute;', 'begin', '  FLader.WarteAufDienst;', 'end;', 'procedure TArbeiter.Los;', 'begin',
    '  FLader.WarteAufDienst;', 'end;', 'end.'])]);
  Assert.AreEqual('', Messages(Run(mScenario, cLaderFile)));
  // Mit einem Formular daneben bleibt es bei dessen Kette: Der Thread zählt nicht als weiterer Einstiegspunkt.
  mScenario.Put(cFormFile, FormText('  FLader.WarteAufDienst;'#10));
  Assert.AreEqual(Expect('Sleep(200)', 'TfrmExport.btnExportClick' + cArrow + 'TVorlagenLader.WarteAufDienst'),
    Messages(Run(mScenario, cLaderFile)));
end;

procedure TBlockingCallChainTests.AnonymousMethodsBreakTheChain;
var
  mBody: string;
  mScenario: TChainScenario;
begin
  for mBody in [
    '  TThread.CreateAnonymousThread('#10'    procedure'#10'    begin'#10'      FLader.WarteAufDienst;'#10 +
      '    end).Start;'#10,
    '  TParallel.For(0, 3,'#10'    procedure(AIndex: Integer)'#10'    begin'#10'      FLader.WarteAufDienst;'#10 +
      '    end);'#10,
    '  TThread.Queue(nil,'#10'    procedure'#10'    begin'#10'      FLader.WarteAufDienst;'#10'    end);'#10] do
  begin
    mScenario := SmallScenario([cFormFile, FormText(mBody)]);
    Assert.AreEqual('', Messages(Run(mScenario, cLaderFile)), mBody);
  end;
end;

procedure TBlockingCallChainTests.PlainCallBesideAnonymousOneKeepsTheChain;
var
  mFormText: string;
  mFound: TArray<TRuleFinding>;
begin
  mFormText := FormText('  TTask.Run('#10'    procedure'#10'    begin'#10'      FLader.WarteAufDienst;'#10 +
    '    end);'#10'  FLader.WarteAufDienst;'#10);
  mFound := Run(SmallScenario([cFormFile, mFormText]), cLaderFile);
  Assert.AreEqual(1, Integer(Length(mFound)));
  // Die Aufrufstelle der Kette ist die ohne anonyme Methode: die letzte Zeile des Handlers.
  Assert.IsTrue(mFound[0].Details.Contains(Format('%s:%d  TfrmExport.btnExportClick ruft TVorlagenLader.WarteAufDienst auf',
    [cFormFile, LastLineOf(mFormText, 'FLader.WarteAufDienst;')])), mFound[0].Details);
end;

procedure TBlockingCallChainTests.SecondPathCountsAfterAnonymousCall;
var
  mScenario: TChainScenario;
begin
  mScenario := SmallScenario([cMittlerFile, MittlerText, cFormFile, FormUnit('Lader, Mittler',
    '    FLader: TVorlagenLader;'#10'    FMittler: TMittler;'#10, '', '  TTask.Run('#10'    procedure'#10 +
    '    begin'#10'      FLader.WarteAufDienst;'#10'    end);'#10'  FMittler.Weiter;'#10)]);
  Assert.AreEqual(Expect('Sleep(200)', 'TfrmExport.btnExportClick' + cArrow + 'TMittler.Weiter' + cArrow +
    'TVorlagenLader.WarteAufDienst'), Messages(Run(mScenario, cLaderFile)));
end;

procedure TBlockingCallChainTests.RecursionAndCyclesEnd;
var
  mScenario: TChainScenario;
  mChain: string;
begin
  mScenario := SmallScenario([cFormFile, FormText('  FLader.Eins;'#10'  FLader.Selbst;'#10)]);
  // Eins ruft Zwei, Zwei ruft Eins; Selbst ruft sich selbst; Kreis1 und Kreis2 rufen sich nur gegenseitig.
  mScenario.Put(cLaderFile, TTestSource.Lines(['unit Lader;', 'interface', 'type', '  TVorlagenLader = class', '  public',
    '    procedure Eins;', '    procedure Zwei;', '    procedure Selbst;', '    procedure Kreis1;',
    '    procedure Kreis2;', '  end;', 'implementation', 'procedure TVorlagenLader.Eins;', 'begin', '  Zwei;', 'end;',
    'procedure TVorlagenLader.Zwei;', 'begin', '  Sleep(100);', '  Eins;', 'end;', 'procedure TVorlagenLader.Selbst;',
    'begin', '  Sleep(200);', '  Selbst;', 'end;', 'procedure TVorlagenLader.Kreis1;', 'begin', '  Sleep(300);',
    '  Kreis2;', 'end;', 'procedure TVorlagenLader.Kreis2;', 'begin', '  Kreis1;', 'end;', 'end.']));
  mChain := 'TfrmExport.btnExportClick' + cArrow;
  Assert.AreEqual(Expect('Sleep(100)', mChain + 'TVorlagenLader.Eins' + cArrow + 'TVorlagenLader.Zwei') +
    Expect('Sleep(200)', mChain + 'TVorlagenLader.Selbst'), Messages(Run(mScenario, cLaderFile)));
end;

procedure TBlockingCallChainTests.InterfaceWithOneImplementationIsMedium;
var
  mScenario: TChainScenario;
  mFound: TArray<TRuleFinding>;
begin
  mScenario := SmallScenario([cWaiterFile, WaiterText(False), cFormFile,
    FormUnit('Waiter', '    FWaiter: IWaiter;'#10, '', '  FWaiter.Warten;'#10)]);
  mFound := Run(mScenario, cWaiterFile);
  Assert.AreEqual(Expect('Sleep(200)', 'TfrmExport.btnExportClick' + cArrow + 'TWaiter.Warten'), Messages(mFound));
  Assert.AreEqual(Ord(TRuleConfidence.Medium), Ord(mFound[0].Confidence));
  Assert.IsTrue(mFound[0].Details.Contains('Interface'), mFound[0].Details);
end;

procedure TBlockingCallChainTests.InterfaceWithTwoImplementationsIsSilent;
var
  mScenario: TChainScenario;
begin
  mScenario := SmallScenario([cWaiterFile, WaiterText(True), cFormFile,
    FormUnit('Waiter', '    FWaiter: IWaiter;'#10, '', '  FWaiter.Warten;'#10)]);
  Assert.AreEqual('', Messages(Run(mScenario, cWaiterFile)));
end;

procedure TBlockingCallChainTests.VirtualMethodWithOverrideIsSilent;
var
  mScenario: TChainScenario;
begin
  // Der Aufruf über TBasis kann die Methode der Basis oder die Überschreibung erreichen: Der Index kennt zwei
  // Umsetzungen, die Regel schweigt.
  mScenario := SmallScenario([cBasisFile, BasisText(False), cFormFile,
    FormUnit('Basis', '    FBasis: TBasis;'#10, '', '  FBasis.Arbeit;'#10)]);
  Assert.AreEqual('', Messages(Run(mScenario, cBasisFile)));
  mScenario.Put(cBasisFile, BasisText(True));
  Assert.AreEqual('', Messages(Run(mScenario, cBasisFile)));
end;

procedure TBlockingCallChainTests.DetailsNameEveryLinkWithFileAndLine;
var
  mScenario: TChainScenario;
  mFound: TArray<TRuleFinding>;
  mFormLine, mMittlerLine: Integer;
begin
  mScenario := ThreeUnitScenario;
  mFormLine := LastLineOf(TTestFiles.Text(mScenario.Files, cFormFile), 'FMittler.Weiter;');
  mMittlerLine := LastLineOf(MittlerText, 'FLader.WarteAufDienst;');
  mFound := Run(mScenario, cLaderFile);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('Aufrufkette vom Hauptthread:'#10 +
    Format('%s:%d  TfrmExport.btnExportClick ruft TMittler.Weiter auf'#10, [cFormFile, mFormLine]) +
    Format('%s:%d  TMittler.Weiter ruft TVorlagenLader.WarteAufDienst auf'#10, [cMittlerFile, mMittlerLine]) +
    'Lader.pas:11  TVorlagenLader.WarteAufDienst: Sleep(200)', mFound[0].Details);
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFound[0].Confidence));
end;

procedure TBlockingCallChainTests.OtherEntryPointsAreCounted;
var
  mScenario: TChainScenario;
begin
  mScenario := ThreeUnitScenario;
  // Ein zweites Formular ruft den Lader direkt (Länge 1), das erste über den Mittler (Länge 2): Die kürzeste Kette
  // gewinnt, der andere Einstiegspunkt wird gezählt.
  mScenario.Put(cFormFile, FormUnit('Lader', '    FLader: TVorlagenLader;'#10, '', '  FLader.WarteAufDienst;'#10));
  mScenario.Put('ZweitForm.pas', FormUnitNamed('ZweitForm', 'TfrmZwei', 'Mittler', '    FMittler: TMittler;'#10, '',
    '  FMittler.Weiter;'#10));
  Assert.AreEqual('Sleep(200) blockiert den Hauptthread: TfrmExport.btnExportClick' + cArrow +
    'TVorlagenLader.WarteAufDienst (weitere Einstiegspunkte: 1).' + cAdvice + #10, Messages(Run(mScenario, cLaderFile)));
end;

procedure TBlockingCallChainTests.IncompleteProjectKeepsOnlyDirectFindings;
var
  mScenario: TChainScenario;
  mFormText: string;
begin
  mFormText := FormText('  repeat'#10'    Inc(Tag, Length(TFile.ReadAllText(''a.xml'')));'#10'  until Tag > 10;'#10 +
    '  FLader.WarteAufDienst;'#10);
  mScenario := SmallScenario([cFormFile, mFormText]);
  Assert.AreEqual(Expect('Sleep(200)', 'TfrmExport.btnExportClick' + cArrow + 'TVorlagenLader.WarteAufDienst'),
    Messages(Run(mScenario, cLaderFile)));
  mScenario.Incomplete := True;
  Assert.AreEqual('', Messages(Run(mScenario, cLaderFile)));
  // Direkt im Einstiegspunkt braucht die Regel kein Projekt.
  Assert.AreEqual('TFile.ReadAllText in einer Schleife blockiert den Hauptthread: TfrmExport.btnExportClick.' +
    cAdvice + #10, Messages(Run(mScenario, cFormFile)));
end;

procedure TBlockingCallChainTests.UnitOutsideAnyProjectIsSilent;
var
  mScenario: TChainScenario;
begin
  mScenario := IssueScenario;
  mScenario.InProject := False;
  Assert.AreEqual('', Messages(Run(mScenario, cLaderFile)));
end;

procedure TBlockingCallChainTests.RoutineWithoutEntryPointIsSilent;
var
  mScenario: TChainScenario;
begin
  // Niemand ruft den Lader auf.
  mScenario := SmallScenario([]);
  Assert.AreEqual('', Messages(Run(mScenario, cLaderFile)));
  // Eine gewöhnliche Klasse ohne Handler, Formular oder Timer ist kein Einstiegspunkt.
  mScenario.Put(cCallerFile, CallerText('TAndere', 'TObject', 'procedure Los;', 'Los;'));
  Assert.AreEqual('', Messages(Run(mScenario, cLaderFile)));
end;

procedure TBlockingCallChainTests.FileCallsCountOnlyInLoops;
var
  mScenario: TChainScenario;
begin
  mScenario := SmallScenario([cFormFile, FormUnit('Lader', '', 'var'#10'  mDatei: string;'#10,
    '  Tag := Length(TFile.ReadAllText(''a.txt''));'#10'  for mDatei in TDirectory.GetFiles(''x'', ''*.xml'') do'#10 +
    '  begin'#10'    Inc(Tag, Length(TFile.ReadAllText(mDatei)));'#10'  end;'#10)]);
  // Der Aufruf vor der Schleife und die Liste der Schleife stehen nicht in ihr; nur ReadAllText im Rumpf.
  Assert.AreEqual('TFile.ReadAllText in einer Schleife blockiert den Hauptthread: TfrmExport.btnExportClick.' +
    cAdvice + #10, Messages(Run(mScenario, cFormFile)));
end;

procedure TBlockingCallChainTests.HttpCallsCountEverywhere;
var
  mScenario: TChainScenario;
begin
  mScenario := SmallScenario([cFormFile, FormUnit('Lader', '    FClient: TNetHTTPClient;'#10'    FCache: TMeinCache;'#10,
    '', '  FClient.Get(''http://x'');'#10'  FCache.Get(1);'#10)]);
  Assert.AreEqual('Synchroner Netzaufruf FClient.Get blockiert den Hauptthread: TfrmExport.btnExportClick.' + cAdvice +
    #10, Messages(Run(mScenario, cFormFile)));
end;

procedure TBlockingCallChainTests.StringListLoadFromFileInLoop;
var
  mScenario: TChainScenario;
begin
  mScenario := SmallScenario([cFormFile, FormUnit('Lader', '', 'var'#10'  mListe: TStringList;'#10,
    '  mListe.LoadFromFile(''a.txt'');'#10'  repeat'#10'    mListe.LoadFromFile(''b.txt'');'#10'  until Tag > 0;'#10)]);
  Assert.AreEqual('mListe.LoadFromFile in einer Schleife blockiert den Hauptthread: TfrmExport.btnExportClick.' +
    cAdvice + #10, Messages(Run(mScenario, cFormFile)));
end;

procedure TBlockingCallChainTests.IoCallsListAndRuleCanBeSwitchedOff;
var
  mScenario: TChainScenario;
  mSleep: string;
begin
  mScenario := IssueScenario;
  mSleep := Expect('Sleep(200)', 'TfrmExport.btnExportClick' + cArrow + 'TVorlagenLader.WarteAufDienst');
  Assert.AreEqual(2, Integer(Length(Run(mScenario, cLaderFile))));
  mScenario.Config := Config('"ioCalls": []');
  Assert.AreEqual(mSleep, Messages(Run(mScenario, cLaderFile)));
  // GetFiles allein steht in der Liste der Schleife, nicht in ihrem Rumpf.
  mScenario.Config := Config('"ioCalls": ["TDirectory.GetFiles"]');
  Assert.AreEqual(mSleep, Messages(Run(mScenario, cLaderFile)));
  mScenario.Config := Config('"ioCalls": ["TFile.ReadAllText"]');
  Assert.AreEqual(2, Integer(Length(Run(mScenario, cLaderFile))));
  mScenario.Config := '{"rules": {"blocking-call-in-main-thread": "off"}}';
  Assert.AreEqual('', Messages(Run(mScenario, cLaderFile)));
end;

procedure TBlockingCallChainTests.EntryPointOptionsAreParsed;
begin
  Assert.AreEqual(KindNames(TMainThreadEntryOptions.All), KindNames(TMainThreadEntryOptions.Parse('{}')));
  Assert.AreEqual(KindNames(TMainThreadEntryOptions.All),
    KindNames(TMainThreadEntryOptions.Parse('{"entryPoints": []}')));
  Assert.AreEqual('timers,paint',
    KindNames(TMainThreadEntryOptions.Parse('{"entryPoints": ["timers", "Paint", "nonsense"]}')));
  Assert.AreEqual('', KindNames(TMainThreadEntryOptions.Parse('{"entryPoints": ["nonsense"]}')));
  Assert.AreEqual('notifiers', TMainThreadEntryOptions.NameOf(TMainThreadEntry.Notifiers));
end;

procedure TBlockingCallChainTests.OptionsAreValidated;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  TConfigurationParser.Parse(
    '{"rules": {"blocking-call-in-main-thread": {"maxDepth": 0, "ioCalls": ["TFile.*"], "entryPoints": ["timers"]}}}',
    mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  TConfigurationParser.Parse('{"rules": {"blocking-call-in-main-thread": {"maxDepth": -1}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  TConfigurationParser.Parse('{"rules": {"blocking-call-in-main-thread": {"ioCalls": 3}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  TConfigurationParser.Parse('{"rules": {"blocking-call-in-main-thread": {"entryPoints": ["handlers", "nonsense"]}}}',
    mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
end;

procedure TBlockingCallChainTests.IoCallEntriesAreParsed;
var
  mPatterns: TArray<TIoCallPattern>;
begin
  mPatterns := TBlockingIoCalls.Parse(['TFile.*', 'THTTPClient.Get', 'KeinPunkt', 'System.Net.TIdHTTP.Post']);
  Assert.AreEqual(3, Integer(Length(mPatterns)));
  Assert.AreEqual('TFile', mPatterns[0].TypeName);
  Assert.AreEqual('*', mPatterns[0].Member);
  Assert.IsFalse(mPatterns[0].Network);
  Assert.IsTrue(mPatterns[1].Network);
  Assert.AreEqual('Post', mPatterns[2].Member);
  Assert.IsTrue(MatchText('TStringList.LoadFromFile', TBlockingIoCalls.DefaultEntries));
end;

procedure TBlockingCallChainTests.NamesInTooManyFilesAreNotFollowed;
var
  mScenario: TChainScenario;
begin
  mScenario := HopScenario(10, 'Hop0', '  R0;'#10);
  Assert.AreEqual(Expect('Sleep(300)', 'TfrmExport.btnExportClick' + cArrow + 'R0'),
    Messages(Run(mScenario, 'Hop0.pas')));
  // Steht R0 in mehr als 32 Dateien, sieht die Suche seine Aufrufer nicht an: keine Kette, auch kein Befund.
  mScenario := HopScenario(40, 'Hop0', '  R0;'#10);
  Assert.AreEqual('', Messages(Run(mScenario, 'Hop0.pas')));
end;

procedure TBlockingCallChainTests.SearchBudgetEndsTheSearch;
var
  mScenario: TChainScenario;
begin
  // Jeder der drei Namen steht in 10 oder 11 Dateien. Zwei Aufrufersuchen (R0, R1) bleiben unter der Grenze von 24
  // Dateien, die dritte (R2) darüber: Der Handler, der R2 aufruft, bleibt ungesehen.
  mScenario := HopScenario(8, 'Hop1', '  R1;'#10);
  Assert.AreEqual(Expect('Sleep(300)', 'TfrmExport.btnExportClick' + cArrow + 'R1' + cArrow + 'R0'),
    Messages(Run(mScenario, 'Hop0.pas')));
  mScenario := HopScenario(8, 'Hop2', '  R2;'#10);
  Assert.AreEqual('', Messages(Run(mScenario, 'Hop0.pas')));
end;

procedure TBlockingCallChainTests.ChainSearchInLargeProject;
const
  cUnitCount = 12;
var
  mScenario: TChainScenario;
  mIndex: Integer;
  mWatch: TStopwatch;
  mFound: TArray<TRuleFinding>;
begin
  // Das Formular steht vor den Hilfsunits; alle rufen den Lader auf (der Name steht in 14 Dateien, die Obergrenze
  // ist 16).
  mScenario := SmallScenario([cFormFile, FormText('  FLader.WarteAufDienst;'#10)]);
  for mIndex := 1 to cUnitCount do
  begin
    mScenario.Put(Format('Einheit%d.pas', [mIndex]), TTestSource.Lines([Format('unit Einheit%d;', [mIndex]), 'interface', 'uses',
      '  Lader;', 'type', Format('  TEinheit%d = class', [mIndex]), '  private', '    FLader: TVorlagenLader;',
      '  public', Format('    procedure Lauf%d;', [mIndex]), '  end;', 'implementation',
      Format('procedure TEinheit%d.Lauf%d;', [mIndex, mIndex]), 'begin', '  FLader.WarteAufDienst;', 'end;',
      'end.']));
  end;
  mWatch := TStopwatch.StartNew;
  mFound := Run(mScenario, cLaderFile);
  mWatch.Stop;
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.IsTrue(mWatch.ElapsedMilliseconds < 10000, Format('blocking-call-in-main-thread: Kettensuche bei %d Units in ' +
    '%d ms', [cUnitCount + 3, mWatch.ElapsedMilliseconds]));
end;

initialization
  TDUnitX.RegisterTestFixture(TBlockingCallChainTests);

end.
