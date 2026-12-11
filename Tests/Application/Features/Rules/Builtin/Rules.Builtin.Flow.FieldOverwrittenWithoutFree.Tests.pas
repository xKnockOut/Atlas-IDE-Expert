unit Rules.Builtin.Flow.FieldOverwrittenWithoutFree.Tests;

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
  end;

implementation

uses
  Rules.Builtin.Flow.FieldOverwrittenWithoutFree,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Contract;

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

initialization
  TDUnitX.RegisterTestFixture(TFieldOverwrittenWithoutFreeTests);

end.
