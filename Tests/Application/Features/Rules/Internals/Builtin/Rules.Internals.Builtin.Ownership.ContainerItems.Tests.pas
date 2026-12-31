unit Rules.Internals.Builtin.Ownership.ContainerItems.Tests;

// Tests der Regel container-items-not-freed (#3837): Beispiel mit Korrektur, Sammlungsarten, besitzende und
// freigegebene Sammlungen, weitergegebene Elemente und Sammlungen, Korrektur nur ohne Herauslösen, Abschalten.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TContainerItemsNotFreedTests = class
  public
    [Test]
    procedure IssueExampleWithFix;
    [Test]
    procedure QueueStackAndLocals;
    [Test]
    procedure Dictionaries;
    [Test]
    procedure ObjectListWithoutOwnership;
    [Test]
    procedure OwningCollectionsAreSilent;
    [Test]
    procedure ReleasedOrPassedOnIsSilent;
    [Test]
    procedure ForeignOwnershipIsSilent;
    [Test]
    procedure NoFixWhenItemsAreDetached;
    [Test]
    procedure OffAndExclude;
  end;

implementation

uses
  System.SysUtils,
  Rules.Internals.Builtin.Ownership.ContainerItems,
  Atlas.Tests.RuleAssert,
  Atlas.Tests.TextEdits,
  Atlas.Tests.SourceText,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Severity.Contract;

const
  cAdd = 'begin'#10'  FAuftraege.Add(TAuftrag.Create(ANummer));'#10;

/// <summary>Klasse TAuftraege mit dem Feld FAuftraege vom Typ AField; ACreate legt es im Konstruktor an, ABody ist
/// der Rumpf von Laden, AExtra steht im Destruktor vor FAuftraege.Free.</summary>
function Auftraege(const AField, ACreate, ABody, AExtra: string): string;
begin
  Result :=
    'unit Auftraege;'#10 +
    'interface'#10 +
    'uses System.Classes, System.Generics.Collections;'#10 +
    'type'#10 +
    '  TAuftrag = class'#10 +
    '    Nummer: Integer;'#10 +
    '    constructor Create(ANummer: Integer);'#10 +
    '  end;'#10 +
    '  TPunkt = record'#10 +
    '    X: Integer;'#10 +
    '    constructor Create(AX: Integer);'#10 +
    '  end;'#10 +
    '  TAuftraege = class'#10 +
    '    FAuftraege: ' + AField + ';'#10 +
    '    FPunkte: TList<TPunkt>;'#10 +
    '    constructor Create;'#10 +
    '    destructor Destroy; override;'#10 +
    '    procedure Laden(ANummer: Integer; AAuftrag: TAuftrag);'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'constructor TAuftrag.Create(ANummer: Integer);'#10 +
    'begin'#10 +
    'end;'#10 +
    'constructor TPunkt.Create(AX: Integer);'#10 +
    'begin'#10 +
    'end;'#10 +
    'constructor TAuftraege.Create;'#10 +
    'begin'#10 +
    '  ' + ACreate + #10 +
    '  FPunkte := TList<TPunkt>.Create;'#10 +
    'end;'#10 +
    'destructor TAuftraege.Destroy;'#10 +
    'begin'#10 +
    AExtra +
    '  FAuftraege.Free;'#10 +
    '  inherited;'#10 +
    'end;'#10 +
    'procedure TAuftraege.Laden(ANummer: Integer; AAuftrag: TAuftrag);'#10 +
    ABody +
    'end;'#10 +
    'end.';
end;

function Plain(const ABody: string): string;
begin
  Result := Auftraege('TList<TAuftrag>', 'FAuftraege := TList<TAuftrag>.Create;', ABody, '');
end;

{ TContainerItemsNotFreedTests }

procedure TContainerItemsNotFreedTests.IssueExampleWithFix;
var
  mSource, mFixed: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := Plain(cAdd);
  mFindings := TRuleAssert.Findings(TContainerItemsNotFreedRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('container-items-not-freed', mFindings[0].RuleId);
  Assert.AreEqual('FAuftraege (TList<TAuftrag>) besitzt seine Elemente nicht, und kein Code gibt die mit ' +
    'TAuftrag.Create angelegten Objekte frei.', mFindings[0].Message);
  Assert.AreEqual(Ord(TRuleConfidence.Medium), Ord(mFindings[0].Confidence));
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  Assert.AreEqual('Auf TObjectList umstellen', mFindings[0].Fixes[0].Title);
  mFixed := TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[0]);
  Assert.AreEqual(Auftraege('TObjectList<TAuftrag>', 'FAuftraege := TObjectList<TAuftrag>.Create;', cAdd, ''),
    mFixed);
  TTestSource.AssertParses(mFixed);
  TRuleAssert.Silent(TContainerItemsNotFreedRule.Create, mFixed);
  // Die Elemente dürfen auch gefüllt und gelesen werden, ohne dass ein Befund verschwindet.
  Assert.AreEqual(1, TRuleAssert.FindingCount(TContainerItemsNotFreedRule.Create,
    Plain(cAdd + '  if FAuftraege.Count > 5 then'#10'    Exit;'#10)));
end;

procedure TContainerItemsNotFreedTests.QueueStackAndLocals;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TContainerItemsNotFreedRule.Create, Auftraege('TQueue<TAuftrag>',
    'FAuftraege := TQueue<TAuftrag>.Create;', 'begin'#10'  FAuftraege.Enqueue(TAuftrag.Create(ANummer));'#10, ''));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Auf TObjectQueue umstellen', mFindings[0].Fixes[0].Title);
  mFindings := TRuleAssert.Findings(TContainerItemsNotFreedRule.Create, Auftraege('TStack<TAuftrag>',
    'FAuftraege := TStack<TAuftrag>.Create;', 'begin'#10'  FAuftraege.Push(TAuftrag.Create(ANummer));'#10, ''));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  // Insert, und eine lokale Variable, die sonst nur gelesen wird.
  Assert.AreEqual(1, TRuleAssert.FindingCount(TContainerItemsNotFreedRule.Create,
    Plain('begin'#10'  FAuftraege.Insert(0, TAuftrag.Create(ANummer));'#10)));
  Assert.AreEqual(1, TRuleAssert.FindingCount(TContainerItemsNotFreedRule.Create,
    Plain('var'#10'  Neu: TAuftrag;'#10'begin'#10'  Neu := TAuftrag.Create(ANummer);'#10 +
    '  Neu.Nummer := 3;'#10'  FAuftraege.Add(Neu);'#10)));
  // Lokale Sammlung der Routine.
  Assert.AreEqual(1, TRuleAssert.FindingCount(TContainerItemsNotFreedRule.Create,
    Plain('var'#10'  Liste: TList<TAuftrag>;'#10'begin'#10'  Liste := TList<TAuftrag>.Create;'#10 +
    '  Liste.Add(TAuftrag.Create(ANummer));'#10'  Liste.Free;'#10)));
end;

procedure TContainerItemsNotFreedTests.Dictionaries;
var
  mFindings: TArray<TRuleFinding>;
  mSource: string;
begin
  mSource := Auftraege('TDictionary<Integer, TAuftrag>', 'FAuftraege := TDictionary<Integer, TAuftrag>.Create;',
    'begin'#10'  FAuftraege.AddOrSetValue(ANummer, TAuftrag.Create(ANummer));'#10, '');
  mFindings := TRuleAssert.Findings(TContainerItemsNotFreedRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('FAuftraege (TDictionary<Integer, TAuftrag>) besitzt seine Elemente nicht, und kein Code gibt ' +
    'die mit TAuftrag.Create angelegten Objekte frei.', mFindings[0].Message);
  Assert.AreEqual('Auf TObjectDictionary umstellen', mFindings[0].Fixes[0].Title);
  Assert.AreEqual(Auftraege('TObjectDictionary<Integer, TAuftrag>',
    'FAuftraege := TObjectDictionary<Integer, TAuftrag>.Create([doOwnsValues]);',
    'begin'#10'  FAuftraege.AddOrSetValue(ANummer, TAuftrag.Create(ANummer));'#10, ''),
    TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[0]));
  Assert.AreEqual(1, TRuleAssert.FindingCount(TContainerItemsNotFreedRule.Create,
    Auftraege('TObjectDictionary<Integer, TAuftrag>', 'FAuftraege := TObjectDictionary<Integer, TAuftrag>.Create;',
    'begin'#10'  FAuftraege.Add(ANummer, TAuftrag.Create(ANummer));'#10, '')));
  // doOwnsValues besitzt die Werte, doOwnsKeys nur die Schlüssel.
  TRuleAssert.Silent(TContainerItemsNotFreedRule.Create, Auftraege('TObjectDictionary<Integer, TAuftrag>',
    'FAuftraege := TObjectDictionary<Integer, TAuftrag>.Create([doOwnsValues]);',
    'begin'#10'  FAuftraege.Add(ANummer, TAuftrag.Create(ANummer));'#10, ''));
  Assert.AreEqual(1, TRuleAssert.FindingCount(TContainerItemsNotFreedRule.Create,
    Auftraege('TObjectDictionary<TAuftrag, TAuftrag>',
    'FAuftraege := TObjectDictionary<TAuftrag, TAuftrag>.Create([doOwnsKeys]);',
    'begin'#10'  FAuftraege.Add(AAuftrag, TAuftrag.Create(ANummer));'#10, '')));
end;

procedure TContainerItemsNotFreedTests.ObjectListWithoutOwnership;
var
  mSource, mFixed: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := Auftraege('TObjectList<TAuftrag>', 'FAuftraege := TObjectList<TAuftrag>.Create(False);', cAdd, '');
  mFindings := TRuleAssert.Findings(TContainerItemsNotFreedRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  mFixed := TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[0]);
  Assert.AreEqual(Auftraege('TObjectList<TAuftrag>', 'FAuftraege := TObjectList<TAuftrag>.Create(True);', cAdd, ''),
    mFixed);
  TRuleAssert.Silent(TContainerItemsNotFreedRule.Create, mFixed);
end;

procedure TContainerItemsNotFreedTests.OwningCollectionsAreSilent;
begin
  TRuleAssert.Silent(TContainerItemsNotFreedRule.Create, Auftraege('TObjectList<TAuftrag>',
    'FAuftraege := TObjectList<TAuftrag>.Create;', cAdd, ''));
  TRuleAssert.Silent(TContainerItemsNotFreedRule.Create, Auftraege('TObjectList<TAuftrag>',
    'FAuftraege := TObjectList<TAuftrag>.Create(True);', cAdd, ''));
  TRuleAssert.Silent(TContainerItemsNotFreedRule.Create, Auftraege('TList<TAuftrag>',
    'FAuftraege := TList<TAuftrag>.Create; FAuftraege.OwnsObjects := True;', cAdd, ''));
  // Die Besitzart steht erst zur Laufzeit fest.
  TRuleAssert.Silent(TContainerItemsNotFreedRule.Create, Auftraege('TObjectList<TAuftrag>',
    'FAuftraege := TObjectList<TAuftrag>.Create(AOwns);', cAdd, ''));
  TRuleAssert.Silent(TContainerItemsNotFreedRule.Create, Auftraege('TObjectDictionary<Integer, TAuftrag>',
    'FAuftraege := TObjectDictionary<Integer, TAuftrag>.Create(AFlags);',
    'begin'#10'  FAuftraege.Add(ANummer, TAuftrag.Create(ANummer));'#10, ''));
end;

procedure TContainerItemsNotFreedTests.ReleasedOrPassedOnIsSilent;
begin
  // Elemente werden in einer Schleife freigegeben.
  TRuleAssert.Silent(TContainerItemsNotFreedRule.Create, Auftraege('TList<TAuftrag>',
    'FAuftraege := TList<TAuftrag>.Create;', cAdd, '  for var A in FAuftraege do'#10'    A.Free;'#10));
  TRuleAssert.Silent(TContainerItemsNotFreedRule.Create, Auftraege('TList<TAuftrag>',
    'FAuftraege := TList<TAuftrag>.Create;', cAdd,
    '  for var I := 0 to FAuftraege.Count - 1 do'#10'    FAuftraege[I].Free;'#10));
  // Elemente werden an andere Stellen gereicht, auch als Feld der lokalen Variablen.
  TRuleAssert.Silent(TContainerItemsNotFreedRule.Create, Plain(cAdd + '  Uebergeben(FAuftraege.ToArray);'#10));
  TRuleAssert.Silent(TContainerItemsNotFreedRule.Create, Plain(cAdd + '  Uebergeben(FAuftraege);'#10));
  TRuleAssert.Silent(TContainerItemsNotFreedRule.Create, Plain(cAdd + '  FAndere := FAuftraege;'#10));
  TRuleAssert.Silent(TContainerItemsNotFreedRule.Create, Plain(
    'var'#10'  Neu: TAuftrag;'#10'begin'#10'  Neu := TAuftrag.Create(ANummer);'#10'  FAuftraege.Add(Neu);'#10 +
    '  FAndere.Add(Neu);'#10));
end;

procedure TContainerItemsNotFreedTests.ForeignOwnershipIsSilent;
begin
  // Vorhandenes Objekt (Parameter) gehört dem Aufrufer.
  TRuleAssert.Silent(TContainerItemsNotFreedRule.Create, Plain('begin'#10'  FAuftraege.Add(AAuftrag);'#10));
  // Sammlung nicht in der Unit erzeugt.
  TRuleAssert.Silent(TContainerItemsNotFreedRule.Create, Auftraege('TList<TAuftrag>', 'FAuftraege := Fabrik.Liste;',
    cAdd, ''));
  // Elemente, die keine Klasse sind: Record, unbekannter Typ.
  TRuleAssert.Silent(TContainerItemsNotFreedRule.Create, Plain('begin'#10'  FPunkte.Add(TPunkt.Create(ANummer));'#10));
  TRuleAssert.Silent(TContainerItemsNotFreedRule.Create, Auftraege('TList<TUnbekannt>',
    'FAuftraege := TList<TUnbekannt>.Create;', 'begin'#10'  FAuftraege.Add(TUnbekannt.Create);'#10, ''));
  // Objekt mit Owner.
  TRuleAssert.Silent(TContainerItemsNotFreedRule.Create,
    Plain('begin'#10'  FAuftraege.Add(TAuftrag.Create(Self));'#10));
end;

procedure TContainerItemsNotFreedTests.NoFixWhenItemsAreDetached;
var
  mFindings: TArray<TRuleFinding>;
begin
  // Wer Elemente mit Extract herauslöst, bekäme sie von der besitzenden Sammlung nicht mehr freigegeben: der Befund
  // bleibt, die Korrektur entfällt.
  mFindings := TRuleAssert.Findings(TContainerItemsNotFreedRule.Create, Plain(cAdd +
    '  FAuftraege.Remove(AAuftrag);'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
  // Mehrere Variablen in einer Deklaration und ein Create mit Argumenten haben ebenfalls keine Korrektur.
  mFindings := TRuleAssert.Findings(TContainerItemsNotFreedRule.Create, Auftraege('TList<TAuftrag>',
    'FAuftraege := TList<TAuftrag>.Create(ACapacity);', cAdd, ''));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
end;

procedure TContainerItemsNotFreedTests.OffAndExclude;
var
  mSource: string;
begin
  mSource := Plain(cAdd);
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TContainerItemsNotFreedRule.Create, mSource,
    '{"rules": {"container-items-not-freed": "off"}}', 'Source/Auftraege.pas'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TContainerItemsNotFreedRule.Create, mSource,
    '{"rules": {"container-items-not-freed": {"exclude": ["Source/*.pas"]}}}', 'Source/Auftraege.pas'))));
end;

end.
