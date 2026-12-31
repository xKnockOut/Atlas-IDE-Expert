unit Rules.Internals.Builtin.Flow.FieldOverwrittenWithoutFree.Tests;

// Tests der Regel field-overwritten-without-free (#3838): Feld neu erzeugt, ohne das alte Objekt freizugeben.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TFieldOverwrittenWithoutFreeTests = class
  public
    [Test]
    procedure RecreationWithoutFreeIsReported;
    [Test]
    procedure FixInsertsFreeAndNilBefore;
    [Test]
    procedure NoFixInsideIfWithoutBlock;
    [Test]
    procedure NilCheckIsSilent;
    [Test]
    procedure NilCheckOfOtherFieldIsSilent;
    [Test]
    procedure FreeBeforeIsSilent;
    [Test]
    procedure FreeAndNilBeforeIsSilent;
    [Test]
    procedure PreviousObjectHandedOnIsSilent;
    [Test]
    procedure EarlierAssignmentIsSilent;
    [Test]
    procedure ConstructorAndDestructorAreSilent;
    [Test]
    procedure OnceMethodsAreSilent;
    [Test]
    procedure MethodOnlyCalledFromConstructorIsSilent;
    [Test]
    procedure MethodAlsoCalledElsewhereIsReported;
    [Test]
    procedure OwnedComponentIsSilent;
    [Test]
    procedure InterfaceAndRecordFieldsAreSilent;
    [Test]
    procedure LocalVariableOfSameNameIsSilent;
    [Test]
    procedure OtherObjectIsNotCreation;
    [Test]
    procedure TwoBranchesReportOnlyTheFirst;
    [Test]
    procedure SetupAttributeAndCreateHandlerAreSilent;
    [Test]
    procedure MethodsOfTestClassesAreSilent;
    [Test]
    procedure MessageNamesFieldAndMethod;
    [Test]
    procedure RecordFieldNotReported;
    [Test]
    procedure FreedInFinallyOfSameMethodNotReported;
    [Test]
    procedure NilGuardAtEveryCallerNotReported;
    [Test]
    procedure ComponentWithOwnerNotReported;
    [Test]
    procedure FreedBeforeInSameMethodNotReported;
    [Test]
    procedure BuildRowsCalledOnceByBaseNotReported;
    [Test]
    procedure RepeatedCallStillReported;
    [Test]
    procedure NilCheckOfUnsetFieldAtCallerReported;
    [Test]
    procedure UnguardedCallerInSubclassReported;
    [Test]
    procedure LazyInitOfOtherFieldAtCallerReported;
    [Test]
    procedure LazyGuardOfCallStaysQuiet;
    [Test]
    procedure ExitGuardBeforeCallStaysQuiet;
    [Test]
    procedure ObjectPerRunFreedAtEndOfRunNotReported;
    [Test]
    procedure StartStopPairNotReported;
    [Test]
    procedure GuardInAncestorOfOtherUnitReported;
    [Test]
    procedure ReloadWithoutFreeStillReported;
    [Test]
    [Category('Benchmark')]
    procedure LargeUnitStaysFast;
    /// <summary>Mehrere Felder vor einem gemeinsamen try, Rückgabe mit nil im finally und finally im
    /// Aufrufer.</summary>
    [Test]
    procedure FreedInLaterFinallyNotReported;
    /// <summary>Ein Schalter, den die Methode selbst setzt, verhindert den zweiten Durchlauf.</summary>
    [Test]
    procedure OnceFlagNotReported;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  Rules.Internals.Builtin.Flow.FieldOverwrittenWithoutFree,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Severity.Contract;

/// <summary>Unit mit der Klasse TBericht (Feld FZeilen: TStringList, FRest: TObject, FSchnitt: IFoo; Methoden
/// Neuladen, Schnitt und Rest) und dem Implementierungsteil AImplementation.</summary>
function ReportUnit(const AImplementation: string): string;
begin
  Result := 'unit U;'#10'interface'#10'type'#10'  TBericht = class'#10'  private'#10 +
    '    FZeilen: TStringList;'#10'    FRest: TObject;'#10'    FSchnitt: IFoo;'#10'    procedure Neuladen;'#10 +
    '    procedure Init;'#10'    procedure Rest;'#10'  public'#10'    constructor Create;'#10 +
    '    destructor Destroy; override;'#10'  end;'#10'implementation'#10 + AImplementation + 'end.';
end;

/// <summary>Rumpf von TBericht.Neuladen mit der Anweisungsfolge ABody.</summary>
function ReloadUnit(const ABody: string): string;
begin
  Result := ReportUnit('procedure TBericht.Neuladen;'#10'begin'#10 + ABody + 'end;'#10);
end;

{ TFieldOverwrittenWithoutFreeTests }

procedure TFieldOverwrittenWithoutFreeTests.RecreationWithoutFreeIsReported;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TFieldOverwrittenWithoutFreeRule.Create,
    ReloadUnit('  FZeilen := TStringList.Create;'#10'  FZeilen.Add(''x'');'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(cFieldOverwrittenWithoutFreeRuleId, mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Hint), Ord(mFindings[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.Medium), Ord(mFindings[0].Confidence));
end;

procedure TFieldOverwrittenWithoutFreeTests.FixInsertsFreeAndNilBefore;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TFieldOverwrittenWithoutFreeRule.Create,
    ReloadUnit('  FZeilen := TStringList.Create;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  Assert.IsTrue(mFindings[0].Fixes[0].Safe);
  Assert.AreEqual('FreeAndNil(FZeilen);'#10'  ', mFindings[0].Fixes[0].Edits[0].NewText);
end;

procedure TFieldOverwrittenWithoutFreeTests.NoFixInsideIfWithoutBlock;
var
  mFindings: TArray<TRuleFinding>;
begin
  // Ein Einfügen vor der Zuweisung änderte die Bedeutung des if.
  mFindings := TRuleAssert.Findings(TFieldOverwrittenWithoutFreeRule.Create,
    ReloadUnit('  if Random(2) = 0 then'#10'    FZeilen := TStringList.Create;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(Integer(0), Integer(Length(mFindings[0].Fixes)));
end;

procedure TFieldOverwrittenWithoutFreeTests.NilCheckIsSilent;
begin
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create,
    ReloadUnit('  if FZeilen = nil then'#10'    FZeilen := TStringList.Create;'#10));
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create,
    ReloadUnit('  if not Assigned(FZeilen) then'#10'    FZeilen := TStringList.Create;'#10));
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create,
    ReloadUnit('  if FZeilen <> nil then'#10'    FZeilen.Clear'#10'  else'#10'    FZeilen := TStringList.Create;'#10));
end;

procedure TFieldOverwrittenWithoutFreeTests.NilCheckOfOtherFieldIsSilent;
begin
  // Lazy-Aufbau: Das Erzeugen hängt an einem anderen Feld, das nur beim ersten Aufruf nil ist.
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create,
    ReloadUnit('  if FRest = nil then'#10'  begin'#10'    FRest := TObject.Create;'#10'    FZeilen := TStringList.Create;'#10 +
    '  end;'#10));
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create,
    ReloadUnit('  if FRest <> nil then'#10'  begin'#10'    Exit;'#10'  end;'#10'  FZeilen := TStringList.Create;'#10));
  // Auch ein Interface-Feld als Merker.
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create,
    ReloadUnit('  if FSchnitt <> nil then'#10'  begin'#10'    Exit;'#10'  end;'#10'  FZeilen := TStringList.Create;'#10));
end;

procedure TFieldOverwrittenWithoutFreeTests.FreeBeforeIsSilent;
begin
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create,
    ReloadUnit('  FZeilen.Free;'#10'  FZeilen := TStringList.Create;'#10));
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create,
    ReloadUnit('  Self.FZeilen.Free;'#10'  FZeilen := TStringList.Create;'#10));
end;

procedure TFieldOverwrittenWithoutFreeTests.FreeAndNilBeforeIsSilent;
begin
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create,
    ReloadUnit('  FreeAndNil(FZeilen);'#10'  FZeilen := TStringList.Create;'#10));
end;

procedure TFieldOverwrittenWithoutFreeTests.PreviousObjectHandedOnIsSilent;
begin
  // Das alte Objekt wird gesichert oder übergeben: Die Methode gibt es anderswo frei.
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create,
    ReloadUnit('  mAlt := FZeilen;'#10'  FZeilen := TStringList.Create;'#10));
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create,
    ReloadUnit('  Sammeln(FZeilen);'#10'  FZeilen := TStringList.Create;'#10));
end;

procedure TFieldOverwrittenWithoutFreeTests.EarlierAssignmentIsSilent;
begin
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create,
    ReloadUnit('  FZeilen := nil;'#10'  FZeilen := TStringList.Create;'#10));
end;

procedure TFieldOverwrittenWithoutFreeTests.ConstructorAndDestructorAreSilent;
begin
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create, ReportUnit(
    'constructor TBericht.Create;'#10'begin'#10'  inherited Create;'#10'  FZeilen := TStringList.Create;'#10'end;'#10 +
    'destructor TBericht.Destroy;'#10'begin'#10'  FZeilen := TStringList.Create;'#10'  inherited;'#10'end;'#10));
end;

procedure TFieldOverwrittenWithoutFreeTests.OnceMethodsAreSilent;
begin
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create,
    ReportUnit('procedure TBericht.Init;'#10'begin'#10'  FZeilen := TStringList.Create;'#10'end;'#10));
end;

procedure TFieldOverwrittenWithoutFreeTests.MethodOnlyCalledFromConstructorIsSilent;
begin
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create, ReportUnit(
    'procedure TBericht.Rest;'#10'begin'#10'  FRest := TObject.Create;'#10'end;'#10 +
    'constructor TBericht.Create;'#10'begin'#10'  inherited Create;'#10'  Rest;'#10'end;'#10));
end;

procedure TFieldOverwrittenWithoutFreeTests.MethodAlsoCalledElsewhereIsReported;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TFieldOverwrittenWithoutFreeRule.Create, ReportUnit(
    'procedure TBericht.Rest;'#10'begin'#10'  FRest := TObject.Create;'#10'end;'#10 +
    'procedure TBericht.Neuladen;'#10'begin'#10'  Rest;'#10'end;'#10 +
    'constructor TBericht.Create;'#10'begin'#10'  inherited Create;'#10'  Rest;'#10'end;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
end;

procedure TFieldOverwrittenWithoutFreeTests.OwnedComponentIsSilent;
begin
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create,
    'unit U;'#10'interface'#10'type'#10'  TForm1 = class(TForm)'#10'  private'#10'    FKnopf: TButton;'#10 +
    '    procedure Neuaufbau;'#10'  end;'#10'implementation'#10 +
    'procedure TForm1.Neuaufbau;'#10'begin'#10'  FKnopf := TButton.Create(Self);'#10'end;'#10'end.');
end;

procedure TFieldOverwrittenWithoutFreeTests.InterfaceAndRecordFieldsAreSilent;
begin
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create,
    ReloadUnit('  FSchnitt := TFoo.Create;'#10));
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create,
    'unit U;'#10'interface'#10'type'#10'  TBericht = class'#10'  private'#10'    FUhr: TStopwatch;'#10 +
    '    procedure Neuladen;'#10'  end;'#10'implementation'#10 +
    'procedure TBericht.Neuladen;'#10'begin'#10'  FUhr := TStopwatch.Create;'#10'end;'#10'end.');
end;

procedure TFieldOverwrittenWithoutFreeTests.LocalVariableOfSameNameIsSilent;
begin
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create, ReportUnit(
    'procedure TBericht.Neuladen;'#10'var'#10'  FZeilen: TStringList;'#10'begin'#10 +
    '  FZeilen := TStringList.Create;'#10'  FZeilen.Free;'#10'end;'#10));
end;

procedure TFieldOverwrittenWithoutFreeTests.OtherObjectIsNotCreation;
begin
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create,
    ReloadUnit('  FZeilen := Laden;'#10'  FZeilen := nil;'#10));
end;

procedure TFieldOverwrittenWithoutFreeTests.TwoBranchesReportOnlyTheFirst;
begin
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create,
    ReloadUnit('  if Random(2) = 0 then'#10'    FRest := TObject.Create'#10'  else'#10 +
    '    FRest := TStringList.Create;'#10), 1);
end;

procedure TFieldOverwrittenWithoutFreeTests.SetupAttributeAndCreateHandlerAreSilent;
begin
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create,
    'unit U;'#10'interface'#10'type'#10'  TTests = class'#10'  private'#10'    FDaten: TObject;'#10 +
    '  public'#10'    [Setup]'#10'    procedure Vorbereiten;'#10'  end;'#10'implementation'#10 +
    'procedure TTests.Vorbereiten;'#10'begin'#10'  FDaten := TObject.Create;'#10'end;'#10'end.');
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create,
    'unit U;'#10'interface'#10'type'#10'  TForm1 = class(TForm)'#10'    procedure FormCreate(Sender: TObject);'#10 +
    '  private'#10'    FDaten: TObject;'#10'  end;'#10'implementation'#10 +
    'procedure TForm1.FormCreate(Sender: TObject);'#10'begin'#10'  FDaten := TObject.Create;'#10'end;'#10'end.');
end;

procedure TFieldOverwrittenWithoutFreeTests.MethodsOfTestClassesAreSilent;
begin
  // Das Feld legt der Test an, [TearDown] gibt es frei; Hilfsmethoden der Klasse laufen im selben Zyklus.
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create,
    'unit U;'#10'interface'#10'type'#10'  TTests = class'#10'  private'#10'    FDaten: TObject;'#10 +
    '    procedure Offnen;'#10'  public'#10'    [TearDown]'#10'    procedure Aufraeumen;'#10'    [Test]'#10 +
    '    procedure Pruefen;'#10'  end;'#10'implementation'#10 +
    'procedure TTests.Offnen;'#10'begin'#10'  FDaten := TObject.Create;'#10'end;'#10 +
    'procedure TTests.Aufraeumen;'#10'begin'#10'  FreeAndNil(FDaten);'#10'end;'#10 +
    'procedure TTests.Pruefen;'#10'begin'#10'  FDaten := TObject.Create;'#10'end;'#10'end.');
end;

procedure TFieldOverwrittenWithoutFreeTests.MessageNamesFieldAndMethod;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TFieldOverwrittenWithoutFreeRule.Create,
    ReloadUnit('  FZeilen := TStringList.Create;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.IsTrue(Pos('FZeilen', mFindings[0].Message) > 0);
  Assert.IsTrue(Pos('Neuladen', mFindings[0].Message) > 0);
end;

/// <summary>Index mit einer Unit Fremd, die den Typ AName der Art AKind (mit Vorfahr AAncestor, '' ohne) enthält.
/// </summary>
function ForeignIndex(const AName: string; AKind: TIndexSymbolKind; const AAncestor: string): ISymbolIndex;
var
  mUnit: TUnitIndex;
  mSymbol: TIndexSymbol;
begin
  mSymbol := Default(TIndexSymbol);
  mSymbol.Name := AName;
  mSymbol.Kind := AKind;
  if AAncestor <> '' then
  begin
    mSymbol.Ancestors := TArray<string>.Create(AAncestor);
  end;
  mUnit := Default(TUnitIndex);
  mUnit.UnitName := 'Fremd';
  mUnit.FileName := 'Fremd.pas';
  mUnit.Symbols := [mSymbol];
  Result := TSymbolIndex.Create;
  Result.AddUnit(mUnit);
end;

procedure TFieldOverwrittenWithoutFreeTests.RecordFieldNotReported;
const
  cForeign = 'unit U;'#10'interface'#10'type'#10'  TLeiste = class'#10'  private'#10'    FDock: TDock;'#10 +
    '  public'#10'    procedure DockTop;'#10'  end;'#10'implementation'#10 +
    'procedure TLeiste.DockTop;'#10'begin'#10'  FDock := TDock.Create(1);'#10'end;'#10'end.';
begin
  // Record mit Konstruktor in derselben Unit (Placement, Documentation.View, ScopeBox).
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create,
    'unit U;'#10'interface'#10'type'#10'  TDock = record'#10'    constructor Create(A: Integer);'#10'  end;'#10 +
    '  TLeiste = class'#10'  private'#10'    FDock: TDock;'#10'  public'#10'    procedure DockTop;'#10'  end;'#10 +
    'implementation'#10'procedure TLeiste.DockTop;'#10'begin'#10'  FDock := TDock.Create(1);'#10'end;'#10'end.');
  // Record aus einer anderen Unit: nur über den Index erkennbar.
  Assert.AreEqual(0, Integer(Length(TRuleAssert.IndexFindings(TFieldOverwrittenWithoutFreeRule.Create, cForeign,
    ForeignIndex('TDock', TIndexSymbolKind.RecordType, ''), '', 'U.pas'))));
  // Entscheidend ist der aufgelöste Typ: Derselbe Name als Klasse wird gemeldet.
  Assert.AreEqual(1, Integer(Length(TRuleAssert.IndexFindings(TFieldOverwrittenWithoutFreeRule.Create, cForeign,
    ForeignIndex('TDock', TIndexSymbolKind.ClassType, ''), '', 'U.pas'))));
end;

procedure TFieldOverwrittenWithoutFreeTests.FreedInFinallyOfSameMethodNotReported;
begin
  // Das Objekt lebt nur für die Dauer der Methode (SelectionBarValues.Fill).
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create,
    ReloadUnit('  FZeilen := TStringList.Create;'#10'  try'#10'    FZeilen.Add(''x'');'#10'  finally'#10 +
    '    FreeAndNil(FZeilen);'#10'  end;'#10));
  // Gibt das finally ein anderes Feld frei, bleibt der Befund.
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create,
    ReloadUnit('  FZeilen := TStringList.Create;'#10'  try'#10'    FZeilen.Add(''x'');'#10'  finally'#10 +
    '    FreeAndNil(FRest);'#10'  end;'#10), 1);
  // Nur auf nil setzen oder weitergeben ist keine Freigabe.
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create,
    ReloadUnit('  FZeilen := TStringList.Create;'#10'  try'#10'    FZeilen.Add(''x'');'#10'  finally'#10 +
    '    FZeilen := nil;'#10'  end;'#10), 1);
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create,
    ReloadUnit('  FZeilen := TStringList.Create;'#10'  try'#10'    FZeilen.Add(''x'');'#10'  finally'#10 +
    '    Log(FZeilen);'#10'  end;'#10), 1);
end;

procedure TFieldOverwrittenWithoutFreeTests.NilGuardAtEveryCallerNotReported;
const
  cRest = 'procedure TBericht.Rest;'#10'begin'#10'  FRest := TObject.Create;'#10'end;'#10;
begin
  // Lazy-Aufbau beim Aufrufer (Marks, Page.Host, Graph, PublicMembers.Files, Unwrap.Hosting.Command).
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create, ReportUnit(cRest +
    'procedure TBericht.Neuladen;'#10'begin'#10'  if FRest = nil then'#10'    Rest;'#10'end;'#10));
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create, ReportUnit(cRest +
    'procedure TBericht.Neuladen;'#10'begin'#10'  if not Assigned(FRest) then'#10'  begin'#10'    Rest;'#10 +
    '  end;'#10'end;'#10));
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create, ReportUnit(cRest +
    'procedure TBericht.Neuladen;'#10'begin'#10'  if FRest <> nil then'#10'  begin'#10'    Exit;'#10'  end;'#10 +
    '  Rest;'#10'end;'#10 + 'constructor TBericht.Create;'#10'begin'#10'  inherited Create;'#10'  Rest;'#10'end;'#10));
  // Ein ungeschützter Aufrufer reicht für den Befund.
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create, ReportUnit(cRest +
    'procedure TBericht.Neuladen;'#10'begin'#10'  if FRest = nil then'#10'    Rest;'#10'end;'#10 +
    'procedure TBericht.Init;'#10'begin'#10'  Rest;'#10'end;'#10'procedure TBericht.Destroy;'#10'begin'#10 +
    '  Rest;'#10'end;'#10), 1);
end;

procedure TFieldOverwrittenWithoutFreeTests.ComponentWithOwnerNotReported;
const
  cPart = 'unit U;'#10'interface'#10'type'#10'  TTeil = class'#10'  private'#10'    FPage: TObject;'#10 +
    '    FBox: TWahl;'#10'  public'#10'    procedure AddBox;'#10'  end;'#10'implementation'#10 +
    'procedure TTeil.AddBox;'#10'begin'#10'  FBox := TWahl.Create(%s);'#10'end;'#10'end.';
begin
  // Komponente aus einer anderen Unit (Vorfahr TComboBox) mit Owner-Feld: Der Owner gibt frei (Page.General u. a.).
  Assert.AreEqual(0, Integer(Length(TRuleAssert.IndexFindings(TFieldOverwrittenWithoutFreeRule.Create,
    Format(cPart, ['FPage']), ForeignIndex('TWahl', TIndexSymbolKind.ClassType, 'TComboBox'), '', 'U.pas'))));
  // Ohne Owner gibt niemand frei.
  Assert.AreEqual(1, Integer(Length(TRuleAssert.IndexFindings(TFieldOverwrittenWithoutFreeRule.Create,
    Format(cPart, ['nil']), ForeignIndex('TWahl', TIndexSymbolKind.ClassType, 'TComboBox'), '', 'U.pas'))));
  // Keine Komponente: Das Argument ist kein Owner.
  Assert.AreEqual(1, Integer(Length(TRuleAssert.IndexFindings(TFieldOverwrittenWithoutFreeRule.Create,
    Format(cPart, ['FPage']), ForeignIndex('TWahl', TIndexSymbolKind.ClassType, 'TStringList'), '', 'U.pas'))));
end;

/// <summary>Unit mit TLader (Feld FThread: TThread), Methoden StartLoad, StartFor, ReleaseThreads und dem
/// Implementierungsteil AImplementation.</summary>
function LoaderUnit(const AImplementation: string): string;
begin
  Result := 'unit U;'#10'interface'#10'type'#10'  TLader = class'#10'  private'#10'    FThread: TThread;'#10 +
    '    procedure StartLoad;'#10'    procedure ReleaseThreads;'#10'  public'#10'    procedure StartFor;'#10 +
    '    procedure Cancel;'#10'  end;'#10'implementation'#10 + AImplementation + 'end.';
end;

procedure TFieldOverwrittenWithoutFreeTests.FreedBeforeInSameMethodNotReported;
const
  cStartLoad = 'procedure TLader.StartLoad;'#10'begin'#10'  FThread := TThread.Create(True);'#10'end;'#10;
  cRelease = 'procedure TLader.ReleaseThreads;'#10'begin'#10'  FThread := nil;'#10'end;'#10;
begin
  // Dieselbe Methode ruft vorher eine Methode, die das Feld abgibt und auf nil setzt (IssueLoad.ReleaseThreads).
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create, LoaderUnit(
    'procedure TLader.Cancel;'#10'begin'#10'  Retire(FThread);'#10'  FThread := nil;'#10'end;'#10 +
    'procedure TLader.StartFor;'#10'begin'#10'  Cancel;'#10'  FThread := TThread.Create(True);'#10'end;'#10));
  // Die bloße Weitergabe als Argument gibt nicht frei: weiter gemeldet.
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create, LoaderUnit(
    'procedure TLader.Cancel;'#10'begin'#10'  Show(FThread);'#10'end;'#10 +
    'procedure TLader.StartFor;'#10'begin'#10'  Cancel;'#10'  FThread := TThread.Create(True);'#10'end;'#10), 1);
  // Eine Ebene tiefer: Cancel ruft ReleaseThreads, das das Feld auf nil setzt.
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create, LoaderUnit(cRelease +
    'procedure TLader.Cancel;'#10'begin'#10'  ReleaseThreads;'#10'end;'#10 +
    'procedure TLader.StartFor;'#10'begin'#10'  Cancel;'#10'  FThread := TThread.Create(True);'#10'end;'#10));
  // Der einzige Aufrufer gibt vorher frei (IssueLoad: StartFor ruft ReleaseThreads vor StartLoad).
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create, LoaderUnit(cStartLoad + cRelease +
    'procedure TLader.StartFor;'#10'begin'#10'  ReleaseThreads;'#10'  StartLoad;'#10'end;'#10));
  // Die vorher gerufene Methode lässt das Feld in Ruhe: weiter gemeldet.
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create, LoaderUnit(cStartLoad +
    'procedure TLader.ReleaseThreads;'#10'begin'#10'  Sleep(1);'#10'end;'#10 +
    'procedure TLader.StartFor;'#10'begin'#10'  ReleaseThreads;'#10'  StartLoad;'#10'end;'#10), 1);
end;

/// <summary>Basisklasse TBasis ruft in Build die abstrakte BuildRows hinter AGuard; TTeil legt dort FRows an.
/// </summary>
function SectionUnit(const AGuard: string): string;
begin
  Result := 'unit U;'#10'interface'#10'type'#10'  TBasis = class'#10'  private'#10'    FHost: IHost;'#10 +
    '    FClosed: Boolean;'#10'  protected'#10'    procedure BuildRows; virtual; abstract;'#10'  public'#10 +
    '    procedure Build(const AHost: IHost);'#10'  end;'#10'  TTeil = class(TBasis)'#10'  private'#10 +
    '    FRows: TStringList;'#10'  protected'#10'    procedure BuildRows; override;'#10'  end;'#10 +
    'implementation'#10'procedure TBasis.Build(const AHost: IHost);'#10'begin'#10 + AGuard +
    '  FHost := AHost;'#10'  BuildRows;'#10'end;'#10'procedure TTeil.BuildRows;'#10'begin'#10 +
    '  FRows := TStringList.Create;'#10'end;'#10'end.';
end;

procedure TFieldOverwrittenWithoutFreeTests.BuildRowsCalledOnceByBaseNotReported;
begin
  // Schablonenmethode der Basisklasse (TAtlasSettingsSection.Build -> BuildRows) mit Guard.
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create,
    SectionUnit('  if FClosed or (FHost <> nil) then'#10'  begin'#10'    Exit;'#10'  end;'#10));
  // Ohne Guard baut jeder Aufruf von Build neu auf.
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create, SectionUnit(''), 1);
end;

procedure TFieldOverwrittenWithoutFreeTests.RepeatedCallStillReported;
const
  cLoader = 'unit U;'#10'interface'#10'type'#10'  TLaden = class'#10'  private'#10'    FList: TList;'#10 +
    '  public'#10'    procedure Load;'#10'    procedure Twice;'#10'  end;'#10'implementation'#10 +
    'procedure TLaden.Load;'#10'begin'#10'  FList := TList.Create;'#10'end;'#10;
begin
  // Öffentliche Methode ohne Guard und Freigabe, ohne Aufrufer in der Unit.
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create, cLoader + 'procedure TLaden.Twice;'#10'begin'#10 +
    '  Sleep(1);'#10'end;'#10'end.', 1);
  // Mehrfach ohne Guard aufgerufen.
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create, cLoader + 'procedure TLaden.Twice;'#10'begin'#10 +
    '  Load;'#10'  Load;'#10'end;'#10'end.', 1);
end;

procedure TFieldOverwrittenWithoutFreeTests.NilCheckOfUnsetFieldAtCallerReported;
const
  cView = 'unit U;'#10'interface'#10'type'#10'  TView = class'#10'  private'#10'    FOwner: TObject;'#10 +
    '    FRows: TList<TRow>;'#10'    procedure Rebuild;'#10'  public'#10'    procedure Refresh;'#10'  end;'#10 +
    'implementation'#10'procedure TView.Refresh;'#10'begin'#10'  if FOwner = nil then'#10'    Exit;'#10 +
    '  Rebuild;'#10'end;'#10'procedure TView.Rebuild;'#10'begin'#10'  FRows := TList<TRow>.Create;'#10'end;'#10 +
    'end.';
begin
  // Die nil-Prüfung eines anderen Feldes, das niemand setzt, macht den Aufruf nicht einmalig.
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create, cView, 1);
end;

procedure TFieldOverwrittenWithoutFreeTests.UnguardedCallerInSubclassReported;
const
  cHead = 'unit U;'#10'interface'#10'type'#10'  TBase = class'#10'  private'#10'    FItems: TStringList;'#10 +
    '  protected'#10'    procedure Build;'#10'  public'#10'    constructor Create;'#10'  end;'#10 +
    '  TDerived = class(TBase)'#10'  public'#10'    procedure Refresh;'#10'  end;'#10'implementation'#10 +
    'constructor TBase.Create;'#10'begin'#10'  inherited Create;'#10'  Build;'#10'end;'#10 +
    'procedure TBase.Build;'#10'begin'#10'  FItems := TStringList.Create;'#10'end;'#10;
begin
  // Die Unterklasse ruft Build ohne Absicherung erneut.
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create, cHead +
    'procedure TDerived.Refresh;'#10'begin'#10'  Build;'#10'end;'#10'end.', 1);
  // Ohne den Aufruf der Unterklasse ruft nur der Konstruktor.
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create, cHead +
    'procedure TDerived.Refresh;'#10'begin'#10'  Sleep(1);'#10'end;'#10'end.');
end;

/// <summary>Unit mit TView (Felder FCache, FRefs, FRows, FHost; Rebuild legt FRows an) und dem Rumpf ABody von
/// TView.Update.</summary>
function ViewUnit(const ABody: string): string;
begin
  Result := 'unit U;'#10'interface'#10'type'#10'  TView = class'#10'  private'#10'    FCache: TCache;'#10 +
    '    FRefs: TObject;'#10'    FRows: TList<TRow>;'#10'    FHost: TObject;'#10'    procedure Rebuild;'#10 +
    '  public'#10'    procedure Update(AHost: TObject);'#10'  end;'#10'implementation'#10 +
    'procedure TView.Update(AHost: TObject);'#10'begin'#10 + ABody + 'end;'#10 +
    'procedure TView.Rebuild;'#10'begin'#10'  FRows := TList<TRow>.Create;'#10'end;'#10'end.';
end;

procedure TFieldOverwrittenWithoutFreeTests.LazyInitOfOtherFieldAtCallerReported;
begin
  // Der Lazy-Aufbau von FCache vor dem Aufruf macht Rebuild nicht einmalig (#3868).
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create, ViewUnit(
    '  if FCache = nil then'#10'    FCache := TCache.Create;'#10'  Rebuild;'#10), 1);
  // else-Zweig und or-Verknüpfung sind kein Lazy-Wächter.
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create, ViewUnit(
    '  if FCache = nil then'#10'    FCache := TCache.Create'#10'  else'#10'    Rebuild;'#10), 1);
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create, ViewUnit(
    '  FCache := nil;'#10'  if (FCache = nil) or (AHost <> nil) then'#10'    Rebuild;'#10), 1);
end;

procedure TFieldOverwrittenWithoutFreeTests.LazyGuardOfCallStaysQuiet;
const
  cRebuildSetsRefs = 'unit U;'#10'interface'#10'type'#10'  TView = class'#10'  private'#10'    FRefs: TObject;'#10 +
    '    FRows: TList<TRow>;'#10'    procedure BuildRefs;'#10'  public'#10'    procedure Update;'#10'  end;'#10 +
    'implementation'#10'procedure TView.Update;'#10'begin'#10'  if FRefs = nil then'#10'    BuildRefs;'#10'end;'#10 +
    'procedure TView.BuildRefs;'#10'begin'#10'  FRefs := TObject.Create;'#10'  FRows := TList<TRow>.Create;'#10 +
    'end;'#10'end.';
begin
  // BuildRefs setzt FRefs: Der Aufruf im then-Zweig von if FRefs = nil läuft nur einmal.
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create, cRebuildSetsRefs);
end;

procedure TFieldOverwrittenWithoutFreeTests.ExitGuardBeforeCallStaysQuiet;
begin
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create, ViewUnit(
    '  if FHost <> nil then'#10'    Exit;'#10'  FHost := AHost;'#10'  Rebuild;'#10));
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create, ViewUnit(
    '  if Assigned(FHost) then'#10'    Exit;'#10'  FHost := AHost;'#10'  Rebuild;'#10));
  // Das Exit hängt nicht am Feld (and-Verknüpfung): weiter gemeldet.
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create, ViewUnit(
    '  if (FHost <> nil) and (AHost = nil) then'#10'    Exit;'#10'  FHost := AHost;'#10'  Rebuild;'#10), 1);
end;

/// <summary>Unit mit TLauf (Felder FProfil: TObject, FRest: TObject; Methoden Execute, Finish, Other) und dem
/// Implementierungsteil AImplementation.</summary>
function RunUnit(const AImplementation: string): string;
begin
  Result := 'unit U;'#10'interface'#10'type'#10'  TLauf = class'#10'  private'#10'    FProfil: TObject;'#10 +
    '    FRest: TObject;'#10'    procedure Finish;'#10'    procedure Other;'#10'  public'#10 +
    '    procedure Execute;'#10'  end;'#10'implementation'#10 + AImplementation + 'end.';
end;

procedure TFieldOverwrittenWithoutFreeTests.ObjectPerRunFreedAtEndOfRunNotReported;
const
  cFinish = 'procedure TLauf.Finish;'#10'begin'#10'  FreeAndNil(FProfil);'#10'end;'#10;
  cNilOnly = 'procedure TLauf.Finish;'#10'begin'#10'  FProfil := nil;'#10'end;'#10;
begin
  // Execute legt das Objekt je Lauf an (hier bedingt) und ruft danach auf oberster Ebene Finish, das es in jedem
  // Fall freigibt (#3873).
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create, RunUnit(cFinish +
    'procedure TLauf.Execute;'#10'begin'#10'  if Assigned(Self) then'#10'    FProfil := TObject.Create;'#10 +
    '  Other;'#10'  Finish;'#10'end;'#10));
  // Freigabe im finally eines umschließenden try (direkt und über Finish).
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create, RunUnit(
    'procedure TLauf.Execute;'#10'begin'#10'  try'#10'    Other;'#10'    FProfil := TObject.Create;'#10 +
    '    Other;'#10'  finally'#10'    FreeAndNil(FProfil);'#10'  end;'#10'end;'#10));
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create, RunUnit(cFinish +
    'procedure TLauf.Execute;'#10'begin'#10'  try'#10'    Other;'#10'    FProfil := TObject.Create;'#10 +
    '  finally'#10'    Finish;'#10'  end;'#10'end;'#10));
  // Finish nur in einem Zweig: weiter gemeldet.
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create, RunUnit(cFinish +
    'procedure TLauf.Execute;'#10'begin'#10'  FProfil := TObject.Create;'#10'  if Assigned(Self) then'#10 +
    '    Finish;'#10'end;'#10), 1);
  // Finish setzt nur auf nil: weiter gemeldet.
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create, RunUnit(cNilOnly +
    'procedure TLauf.Execute;'#10'begin'#10'  FProfil := TObject.Create;'#10'  Finish;'#10'end;'#10), 1);
  // Finish gibt ein anderes Feld frei: weiter gemeldet.
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create, RunUnit(
    'procedure TLauf.Finish;'#10'begin'#10'  FreeAndNil(FRest);'#10'end;'#10 +
    'procedure TLauf.Execute;'#10'begin'#10'  FProfil := TObject.Create;'#10'  Finish;'#10'end;'#10), 1);
  // Zuweisung in einer Schleife (auch im try-Teil mit freigebendem finally) oder zweimal vor Finish: leckt im Lauf.
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create, RunUnit(cFinish +
    'procedure TLauf.Execute;'#10'begin'#10'  while Assigned(Self) do'#10'    FProfil := TObject.Create;'#10 +
    '  Finish;'#10'end;'#10), 1);
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create, RunUnit(cFinish +
    'procedure TLauf.Execute;'#10'begin'#10'  FProfil := TObject.Create;'#10'  Other;'#10 +
    '  FProfil := TObject.Create;'#10'  Finish;'#10'end;'#10), 1);
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create, RunUnit(
    'procedure TLauf.Execute;'#10'begin'#10'  try'#10'    for I := 1 to 3 do'#10 +
    '      FProfil := TObject.Create;'#10'  finally'#10'    FreeAndNil(FProfil);'#10'  end;'#10'end;'#10), 1);
  // Finish gibt nur in einem Zweig frei: weiter gemeldet.
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create, RunUnit(
    'procedure TLauf.Finish;'#10'begin'#10'  if Assigned(Self) then'#10'    FreeAndNil(FProfil);'#10'end;'#10 +
    'procedure TLauf.Execute;'#10'begin'#10'  FProfil := TObject.Create;'#10'  Finish;'#10'end;'#10), 1);
  // Die Zuweisung steht im finally, nicht im try-Teil: weiter gemeldet.
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create, RunUnit(
    'procedure TLauf.Execute;'#10'begin'#10'  try'#10'    Other;'#10'  finally'#10 +
    '    FProfil := TObject.Create;'#10'  end;'#10'end;'#10), 1);
end;

/// <summary>Unit mit TModul (Feld FWatcher: TObject; Methoden Start, Stop, Reload) und dem Implementierungsteil
/// AImplementation.</summary>
function ModuleUnit(const AImplementation: string): string;
begin
  Result := 'unit U;'#10'interface'#10'type'#10'  TModul = class'#10'  private'#10'    FWatcher: TObject;'#10 +
    '    procedure Reload;'#10'  public'#10'    procedure Start;'#10'    procedure Stop;'#10'  end;'#10 +
    'implementation'#10'procedure TModul.Start;'#10'begin'#10'  FWatcher := TObject.Create;'#10'end;'#10 +
    AImplementation + 'end.';
end;

procedure TFieldOverwrittenWithoutFreeTests.StartStopPairNotReported;
const
  cStop = 'procedure TModul.Stop;'#10'begin'#10'  FreeAndNil(FWatcher);'#10'end;'#10;
begin
  // Start erzeugt, Stop gibt frei, der Modul-Host ruft beide im Wechsel (SafeMode, KnownPackages, #3873).
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create, ModuleUnit(cStop));
  // Stop setzt nur auf nil: weiter gemeldet.
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create, ModuleUnit(
    'procedure TModul.Stop;'#10'begin'#10'  FWatcher := nil;'#10'end;'#10), 1);
  // Start ist nicht der einzige Erzeuger: beide gemeldet.
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create, ModuleUnit(cStop +
    'procedure TModul.Reload;'#10'begin'#10'  FWatcher := TObject.Create;'#10'end;'#10), 2);
  // Die Unit ruft Start selbst ungeschützt: weiter gemeldet.
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create, ModuleUnit(cStop +
    'procedure TModul.Reload;'#10'begin'#10'  Start;'#10'end;'#10), 1);
  // Start als Methodenreferenz bzw. Adresse: weiterer Aufrufer, gemeldet.
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create, ModuleUnit(cStop +
    'procedure TModul.Reload;'#10'begin'#10'  OnTimer := Start;'#10'end;'#10), 1);
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create, ModuleUnit(cStop +
    'procedure TModul.Reload;'#10'begin'#10'  Hook(@Start);'#10'end;'#10), 1);
  // Aufruf aus einer Unterklasse derselben Unit: gemeldet.
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create,
    'unit U;'#10'interface'#10'type'#10'  TModul = class'#10'  private'#10'    FWatcher: TObject;'#10 +
    '  public'#10'    procedure Start;'#10'    procedure Stop;'#10'  end;'#10'  TUnter = class(TModul)'#10 +
    '  public'#10'    procedure Run;'#10'  end;'#10'implementation'#10'procedure TModul.Start;'#10'begin'#10 +
    '  FWatcher := TObject.Create;'#10'end;'#10 + cStop + 'procedure TUnter.Run;'#10'begin'#10'  Start;'#10 +
    'end;'#10'end.', 1);
  // Start legt das Feld zweimal an: gemeldet.
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create,
    'unit U;'#10'interface'#10'type'#10'  TModul = class'#10'  private'#10'    FWatcher: TObject;'#10 +
    '  public'#10'    procedure Start;'#10'    procedure Stop;'#10'  end;'#10'implementation'#10 +
    'procedure TModul.Start;'#10'begin'#10'  FWatcher := TObject.Create;'#10'  Use(FWatcher);'#10 +
    '  FWatcher := TObject.Create;'#10'end;'#10 + cStop + 'end.', 1);
  // Nur Start/Stop: Open/Close bleibt gemeldet.
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create,
    'unit U;'#10'interface'#10'type'#10'  TModul = class'#10'  private'#10'    FWatcher: TObject;'#10 +
    '  public'#10'    procedure Open;'#10'    procedure Close;'#10'  end;'#10'implementation'#10 +
    'procedure TModul.Open;'#10'begin'#10'  FWatcher := TObject.Create;'#10'end;'#10 +
    'procedure TModul.Close;'#10'begin'#10'  FreeAndNil(FWatcher);'#10'end;'#10'end.', 1);
end;

procedure TFieldOverwrittenWithoutFreeTests.GuardInAncestorOfOtherUnitReported;
const
  cSection = 'unit U;'#10'interface'#10'type'#10'  TAbschnitt = class(TBasisAbschnitt)'#10'  private'#10 +
    '    FControls: TObject;'#10'  protected'#10'    procedure BuildRows; override;'#10'  end;'#10 +
    'implementation'#10'procedure TAbschnitt.BuildRows;'#10'begin'#10'  FControls := TObject.Create;'#10'end;'#10 +
    'end.';
begin
  // Grenze (#3873): Die Basisklasse liegt in einer anderen Unit, ihr Wächter vor BuildRows steht im Rumpf, den der
  // Index nicht kennt. Der Befund bleibt bewusst.
  Assert.AreEqual(1, Integer(Length(TRuleAssert.IndexFindings(TFieldOverwrittenWithoutFreeRule.Create, cSection,
    ForeignIndex('TBasisAbschnitt', TIndexSymbolKind.ClassType, ''), '', 'U.pas'))));
end;

procedure TFieldOverwrittenWithoutFreeTests.ReloadWithoutFreeStillReported;
begin
  // Neuladen von mehreren Stellen ohne Wächter und ohne Freigabe leckt.
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create, ReportUnit(
    'procedure TBericht.Neuladen;'#10'begin'#10'  FZeilen := TStringList.Create;'#10'end;'#10 +
    'procedure TBericht.Rest;'#10'begin'#10'  Neuladen;'#10'end;'#10 +
    'procedure TBericht.Destroy;'#10'begin'#10'  Neuladen;'#10'end;'#10), 1);
end;

procedure TFieldOverwrittenWithoutFreeTests.LargeUnitStaysFast;
const
  cCount = 400;
var
  mDecl, mImpl: TStringBuilder;
  mIndex: Integer;
  mWatch: TStopwatch;
  mSource: string;
begin
  // Jede Methode ruft die vorige und erzeugt ein Feld neu: Aufrufer- und Freigabesuche über viele Methoden.
  mDecl := TStringBuilder.Create;
  mImpl := TStringBuilder.Create;
  try
    for mIndex := 0 to cCount - 1 do
    begin
      mDecl.Append(Format('    F%d: TObject;'#10, [mIndex]));
    end;
    for mIndex := 0 to cCount - 1 do
    begin
      mDecl.Append(Format('    procedure M%d;'#10, [mIndex]));
      mImpl.Append(Format('procedure TGross.M%d;'#10'begin'#10, [mIndex]));
      if mIndex > 0 then
      begin
        mImpl.Append(Format('  M%d;'#10, [mIndex - 1]));
      end;
      mImpl.Append(Format('  F%d := TObject.Create;'#10'end;'#10, [mIndex]));
    end;
    mSource := 'unit U;'#10'interface'#10'type'#10'  TGross = class'#10'  public'#10 + mDecl.ToString + '  end;'#10 +
      'implementation'#10 + mImpl.ToString + 'end.';
  finally
    mImpl.Free;
    mDecl.Free;
  end;
  mWatch := TStopwatch.StartNew;
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create, mSource, cCount);
  mWatch.Stop;
  Assert.IsTrue(mWatch.ElapsedMilliseconds < 10000, Format('field-overwritten-without-free: %d Methoden in %d ms',
    [cCount, mWatch.ElapsedMilliseconds]));
end;

procedure TFieldOverwrittenWithoutFreeTests.FreedInLaterFinallyNotReported;
begin
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create, RunUnit(
    'procedure TLauf.Execute;'#10'begin'#10'  FProfil := TObject.Create;'#10'  FRest := TObject.Create;'#10'  try'#10 +
    '    Other;'#10'  finally'#10'    FreeAndNil(FRest);'#10'    FreeAndNil(FProfil);'#10'  end;'#10'end;'#10));
  // Das Objekt geht an den Aufrufer, das Feld wird im finally geleert.
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create, RunUnit(
    'function TLauf.Execute: TObject;'#10'begin'#10'  FProfil := TObject.Create;'#10'  try'#10 +
    '    Result := FProfil;'#10'  finally'#10'    FProfil := nil;'#10'  end;'#10'end;'#10));
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create, RunUnit(
    'procedure TLauf.Execute;'#10'begin'#10'  FProfil := TObject.Create;'#10'  try'#10'    Other;'#10'  finally'#10 +
    '    FProfil := nil;'#10'  end;'#10'end;'#10), 1);
  // Der einzige Aufrufer gibt frei.
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create, RunUnit(
    'procedure TLauf.Other;'#10'begin'#10'  FProfil := TObject.Create;'#10'end;'#10 +
    'procedure TLauf.Execute;'#10'begin'#10'  try'#10'    Other;'#10'  finally'#10'    FreeAndNil(FProfil);'#10 +
    '  end;'#10'end;'#10));
end;

procedure TFieldOverwrittenWithoutFreeTests.OnceFlagNotReported;
const
  cCreate = '  FLauft := True;'#10'  FProfil := TObject.Create;'#10'end;'#10;
  cExit = 'procedure TLauf.Execute;'#10'begin'#10'  if FLauft then'#10'    Exit;'#10 + cCreate;

  function FlagUnit(const AImplementation: string): string;
  begin
    Result := RunUnit(AImplementation).Replace('    FRest: TObject;', '    FRest: TObject;'#10 +
    '    FLauft: Boolean;'#10 +
      '    FName: string;'#10'    FStand: TStand;');
  end;

begin
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create, FlagUnit(cExit));
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create, FlagUnit(
    'procedure TLauf.Execute;'#10'begin'#10'  if not FLauft then'#10'  begin'#10'    FLauft := True;'#10 +
    '    FProfil := TObject.Create;'#10'  end;'#10'end;'#10));
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create, FlagUnit(
    'procedure TLauf.Execute;'#10'begin'#10'  if FStand <> stLeer then'#10'    raise EInvalidOp.Create(''x'');'#10 +
    '  FStand := stLauf;'#10'  FProfil := TObject.Create;'#10'end;'#10 +
    'procedure TLauf.Other;'#10'begin'#10'  FStand := stPause;'#10'end;'#10));
  // Den Schalter setzt eine eigene Funktion in der Bedingung.
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create, FlagUnit(
    'function TLauf.Beginne: Boolean;'#10'begin'#10'  Result := not FLauft;'#10'  FLauft := True;'#10'end;'#10 +
    'procedure TLauf.Execute;'#10'begin'#10'  if not Beginne then'#10'    Exit;'#10 +
    '  FProfil := TObject.Create;'#10'end;'#10));
  // Wer den Schalter zurückstellt, muss das Objekt freigeben.
  TRuleAssert.Silent(TFieldOverwrittenWithoutFreeRule.Create, FlagUnit(cExit +
    'procedure TLauf.Finish;'#10'begin'#10'  FreeAndNil(FProfil);'#10'  FLauft := False;'#10'end;'#10));
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create, FlagUnit(cExit +
    'procedure TLauf.Finish;'#10'begin'#10'  FLauft := False;'#10'end;'#10), 1);
  // Ein Vergleich mit dem alten Wert ist kein Einmal-Schalter.
  TRuleAssert.Reports(TFieldOverwrittenWithoutFreeRule.Create, FlagUnit(
    'procedure TLauf.Execute(const AName: string);'#10'begin'#10'  if FName = AName then'#10'    Exit;'#10 +
    '  FName := AName;'#10'  FProfil := TObject.Create;'#10'end;'#10), 1);
end;

initialization
  TDUnitX.RegisterTestFixture(TFieldOverwrittenWithoutFreeTests);

end.
