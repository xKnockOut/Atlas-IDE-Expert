unit Atlas.Common.Scip.Internals.Document.Tests;

// Tests von TScipDocumentRun (#3959): Vorkommen in Quelltextreihenfolge und je Stelle höchstens eines, Rollen für
// Definition, Lesen und Schreiben, lokale Symbole nummeriert mit Symbolinformation, Programm mit eigenem Kopf.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.Scip;

type
  [TestFixture]
  TScipDocumentTests = class
  private
    FProject: TScipTestProject;
    /// <summary>Rollen des Vorkommens in Haupt, das an AMarker beginnt.</summary>
    function RolesAt(const AMarker: string): Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Vorkommen aufsteigend nach Stelle, keine zwei an derselben.</summary>
    [Test]
    procedure OccurrencesAreOrderedAndUnique;
    /// <summary>Definition, schreibender und lesender Zugriff.</summary>
    [Test]
    procedure RolesFollowAccess;
    /// <summary>Lokale Symbole: Nummern ab 0 in der Reihenfolge ihres ersten Vorkommens, je eine Information.
    /// </summary>
    [Test]
    procedure LocalsAreNumberedInOrder;
    /// <summary>Qualifizierter Zugriff über die eigene Unit.</summary>
    [Test]
    procedure OwnUnitAsQualifier;
    /// <summary>Programm: Der Kopf definiert die Unit mit program im Hover-Text, contains und in-Pfade stören
    /// nicht.</summary>
    [Test]
    procedure ProgramDefinesItsName;
    /// <summary>Self ist wie bei find_references keine Verwendung der Klasse, auch nicht als Argument und im Helfer;
    /// das Mitglied dahinter und ein selbst deklarierter Name Self zählen weiter.</summary>
    [Test]
    procedure SelfIsNoReferenceToItsClass;
    /// <summary>Result: definiert am Kopf der Funktion (Schlüsselwort function bzw. operator), auch bei
    /// Klassenmethoden und anonymen Methoden; je Funktion ein eigenes Symbol.</summary>
    [Test]
    procedure ResultIsDefinedAtTheHeader;
    /// <summary>Typen, Mitglieder und Routinen in einem inaktiven Zweig heißen global und haben Symbolinformation;
    /// Parameter bleiben lokal.</summary>
    [Test]
    procedure InactiveBranchHasGlobalNames;
    /// <summary>Dieselbe Deklaration im aktiven und im inaktiven Zweig ist ein Symbol, definiert am aktiven; eine
    /// andere Variante bekommt ihre Parametertypen.</summary>
    [Test]
    procedure InactiveBranchSharesTheActiveName;
    /// <summary>Klassenoperatoren ohne overload: je Parametertypen und Ergebnis ein Symbol, der Rumpf heißt wie seine
    /// Deklaration; ein einziger Operator bleibt ohne Unterscheidung.</summary>
    [Test]
    procedure OperatorsAreDistinguished;
    /// <summary>Rumpf, der einen Parametertyp anders qualifiziert als die Deklaration: dasselbe Symbol.</summary>
    [Test]
    procedure BodyMayQualifyParameterTypes;
  end;

implementation

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Scip.Contract,
  Atlas.Tests.SourceText;

const
  cHaupt =
    'unit Haupt;'#10'interface'#10'implementation'#10 +
    'var'#10 +
    '  gStand: Integer;'#10 +
    'procedure Lauf(AWert: Integer);'#10 +
    'var'#10 +
    '  mSumme: Integer;'#10 +
    'begin'#10 +
    '  mSumme := AWert;'#10 +
    '  Haupt.gStand := mSumme;'#10 +
    'end;'#10 +
    'end.';

procedure TScipDocumentTests.Setup;
begin
  FProject := TScipTestProject.Create;
  FProject.AddUnit('Haupt', cHaupt);
end;

procedure TScipDocumentTests.TearDown;
begin
  FProject.Free;
  FProject := nil;
end;

function TScipDocumentTests.RolesAt(const AMarker: string): Integer;
var
  mOccurrence: TScipOccurrence;
begin
  for mOccurrence in FProject.Document('Haupt').Occurrences do
  begin
    if mOccurrence.Range.StartPos = TTestSource.PositionOf(cHaupt, AMarker) then
    begin
      Exit(mOccurrence.Roles);
    end;
  end;
  Result := -1;
end;

procedure TScipDocumentTests.OccurrencesAreOrderedAndUnique;
var
  mOccurrences: TArray<TScipOccurrence>;
  mIndex: Integer;
begin
  mOccurrences := FProject.Document('Haupt').Occurrences;
  Assert.IsTrue(Length(mOccurrences) > 8);
  for mIndex := 1 to High(mOccurrences) do
  begin
    Assert.IsTrue(TTextPosition.Compare(mOccurrences[mIndex - 1].Range.EndPos,
      mOccurrences[mIndex].Range.StartPos) <= 0, mOccurrences[mIndex].Symbol);
  end;
end;

procedure TScipDocumentTests.RolesFollowAccess;
begin
  Assert.AreEqual(cScipRoleDefinition, RolesAt('gStand: '));
  Assert.AreEqual(cScipRoleWriteAccess, RolesAt('gStand := '));
  Assert.AreEqual(cScipRoleWriteAccess, RolesAt('mSumme := '));
  Assert.AreEqual(cScipRoleReadAccess, RolesAt('mSumme;'));
  Assert.AreEqual(cScipRoleReadAccess, RolesAt('AWert;'));
end;

procedure TScipDocumentTests.LocalsAreNumberedInOrder;
var
  mInfo: TScipSymbolInformation;
  mLocals: string;
begin
  mLocals := '';
  for mInfo in FProject.Document('Haupt').Symbols do
  begin
    if Pos('local ', mInfo.Symbol) = 1 then
    begin
      mLocals := mLocals + mInfo.Symbol + ' ' + mInfo.DisplayName + '|';
    end;
  end;
  Assert.AreEqual('local 0 AWert|local 1 mSumme|', mLocals);
  Assert.AreEqual('local 0', FProject.SymbolAt('Haupt', 'AWert;'));
end;

procedure TScipDocumentTests.OwnUnitAsQualifier;
begin
  Assert.AreEqual('Haupt/', FProject.SymbolAt('Haupt', 'Haupt.gStand'));
  Assert.AreEqual('Haupt/gStand.', FProject.SymbolAt('Haupt', 'gStand := '));
end;

procedure TScipDocumentTests.ProgramDefinesItsName;
begin
  FProject.AddUnit('Werkbank', 'program Werkbank;'#10'uses'#10'  Haupt in ''Quelle\Haupt.pas'' {Formular};'#10 +
    'begin'#10'end.');
  Assert.AreEqual('D Werkbank/', FProject.SymbolAt('Werkbank', 'Werkbank'));
  Assert.AreEqual('I Haupt/', FProject.SymbolAt('Werkbank', 'Haupt in'));
  Assert.AreEqual('Haupt', FProject.TextAt('Werkbank', 'Haupt in'));
  Assert.AreEqual('```pascal'#10'program Werkbank;'#10'```',
    FProject.Information('Werkbank', 'Werkbank/').Documentation[0]);
end;

procedure TScipDocumentTests.SelfIsNoReferenceToItsClass;
begin
  FProject.AddUnit('Selbst', 'unit Selbst;'#10'interface'#10'type'#10'  TArt = (aEins, aZwei);'#10 +
    '  TWerk = class'#10'    FStand: Integer;'#10'    procedure Lauf;'#10'  end;'#10 +
    '  TArtHelfer = record helper for TArt'#10'    function Zahl: Integer;'#10'  end;'#10'implementation'#10 +
    'procedure Nimm(Self: TObject);'#10'begin'#10'  Self.Free;'#10'end;'#10 +
    'procedure TWerk.Lauf;'#10'begin'#10'  Self.FStand := 1;'#10'  Nimm(self);'#10'end;'#10 +
    'function TArtHelfer.Zahl: Integer;'#10'begin'#10'  Result := Ord(Self);'#10'end;'#10'end.');
  Assert.AreEqual('', FProject.SymbolAt('Selbst', 'Self.FStand'));
  Assert.AreEqual('Selbst/TWerk#FStand.', FProject.SymbolAt('Selbst', 'FStand := 1'));
  Assert.AreEqual('', FProject.SymbolAt('Selbst', 'self);'), 'als Argument');
  Assert.AreEqual('', FProject.SymbolAt('Selbst', 'Self);'), 'im Helfer');
  Assert.AreEqual('D local 0', FProject.SymbolAt('Selbst', 'Self: TObject'));
  Assert.AreEqual('local 0', FProject.SymbolAt('Selbst', 'Self.Free'));
end;

procedure TScipDocumentTests.ResultIsDefinedAtTheHeader;
begin
  FProject.AddUnit('Werte', 'unit Werte;'#10'interface'#10'uses System.SysUtils;'#10'type'#10'  TWerk = class'#10 +
    '    class function Art: Integer;'#10'  end;'#10'implementation'#10 +
    'class function TWerk.Art: Integer;'#10'begin'#10'  Result := 1;'#10'end;'#10 +
    'function Zahl: Integer;'#10'var'#10'  mFunc: TFunc<string>;'#10'begin'#10 +
    '  mFunc :='#10'    function: string'#10'    begin'#10'      Result := '''';'#10'    end;'#10'  Result := 2;'#10 +
    'end;'#10'end.');
  Assert.AreEqual('D local 0', FProject.SymbolAt('Werte', 'function TWerk.Art'));
  Assert.AreEqual('local 0', FProject.SymbolAt('Werte', 'Result := 1'));
  Assert.AreEqual('D local 2', FProject.SymbolAt('Werte', 'function: string'), 'anonyme Methode');
  Assert.AreEqual('local 2', FProject.SymbolAt('Werte', 'Result := '''''));
  Assert.AreEqual('D local 3', FProject.SymbolAt('Werte', 'function Zahl'));
  Assert.AreEqual('local 3', FProject.SymbolAt('Werte', 'Result := 2'));
  Assert.AreEqual('D Werte/Zahl().', FProject.SymbolAt('Werte', 'Zahl: Integer'), 'der Name bleibt die Funktion');
  Assert.AreEqual('', FProject.SymbolAt('Werte', 'function Art'), 'ohne Rumpf kein Result');
end;

const
  cZweig = 'unit Zweig;'#10'interface'#10'type'#10'{$IFDEF EXTRA}'#10'  TExtra = class'#10'    FStand: Integer;'#10 +
    '    procedure Lauf(AWert: Integer);'#10'  end;'#10'{$ENDIF}'#10 +
    '{$IFDEF EXTRA}'#10'procedure Frei;'#10'procedure Schreib(A: string);'#10'{$ELSE}'#10'procedure Frei;'#10 +
    'procedure Schreib(A: Integer);'#10'{$ENDIF}'#10'implementation'#10'{$IFDEF EXTRA}'#10 +
    'procedure TExtra.Lauf(AWert: Integer);'#10'begin'#10'  FStand := AWert;'#10'  Self.FStand := 1;'#10'end;'#10 +
    'procedure Schreib(A: string);'#10'begin'#10'end;'#10'{$ELSE}'#10'procedure Schreib(A: Integer);'#10'begin'#10 +
    'end;'#10'{$ENDIF}'#10'procedure Frei;'#10'begin'#10'end;'#10'end.';

procedure TScipDocumentTests.InactiveBranchHasGlobalNames;
begin
  FProject.AddUnit('Zweig', cZweig);
  Assert.AreEqual('D Zweig/TExtra#', FProject.SymbolAt('Zweig', 'TExtra = class'));
  Assert.AreEqual('D Zweig/TExtra#FStand.', FProject.SymbolAt('Zweig', 'FStand: Integer'));
  Assert.AreEqual('D Zweig/TExtra#Lauf().', FProject.SymbolAt('Zweig', 'Lauf(AWert'));
  Assert.AreEqual('Zweig/TExtra#', FProject.SymbolAt('Zweig', 'TExtra.Lauf'));
  Assert.AreEqual('Zweig/TExtra#Lauf().', FProject.SymbolAt('Zweig', 'Lauf(AWert', 2), 'Rumpf');
  Assert.AreEqual('Zweig/TExtra#FStand.', FProject.SymbolAt('Zweig', 'FStand := AWert'));
  Assert.AreEqual('', FProject.SymbolAt('Zweig', 'Self.FStand'));
  Assert.Contains(FProject.SymbolAt('Zweig', 'AWert;'), 'local ');
  Assert.AreEqual('Lauf', FProject.Information('Zweig', 'Zweig/TExtra#Lauf().').DisplayName);
  Assert.Contains(FProject.Information('Zweig', 'Zweig/TExtra#Lauf().').Documentation[0], 'procedure Lauf(AWert');
end;

procedure TScipDocumentTests.InactiveBranchSharesTheActiveName;
begin
  FProject.AddUnit('Zweig', cZweig);
  Assert.AreEqual('Zweig/Frei().', FProject.SymbolAt('Zweig', 'Frei;'), 'inaktiv');
  Assert.AreEqual('D Zweig/Frei().', FProject.SymbolAt('Zweig', 'Frei;', 2), 'aktiv');
  Assert.AreEqual('Zweig/Frei().', FProject.SymbolAt('Zweig', 'Frei;', 3), 'Rumpf');
  Assert.AreEqual('D Zweig/Schreib(string).', FProject.SymbolAt('Zweig', 'Schreib(A: string'));
  Assert.AreEqual('Zweig/Schreib(string).', FProject.SymbolAt('Zweig', 'Schreib(A: string', 2), 'Rumpf');
  Assert.AreEqual('D Zweig/Schreib().', FProject.SymbolAt('Zweig', 'Schreib(A: Integer'));
  Assert.AreEqual('Zweig/Schreib().', FProject.SymbolAt('Zweig', 'Schreib(A: Integer', 2), 'Rumpf');
  FProject.Information('Zweig', 'Zweig/Frei().');
end;

procedure TScipDocumentTests.OperatorsAreDistinguished;
begin
  FProject.AddUnit('Geld', 'unit Geld;'#10'interface'#10'type'#10'  TGeld = record'#10 +
    '    class operator Implicit(A: Integer): TGeld;'#10'    class operator Implicit(A: TGeld): Integer;'#10 +
    '    class operator Implicit(A: TGeld): string;'#10'    class operator Equal(A, B: TGeld): Boolean;'#10'  end;'#10 +
    'implementation'#10'class operator TGeld.Implicit(A: Integer): TGeld;'#10'begin'#10'end;'#10 +
    'class operator TGeld.Implicit(A: TGeld): Integer;'#10'begin'#10'end;'#10 +
    'class operator TGeld.Implicit(A: TGeld): string;'#10'begin'#10'end;'#10 +
    'class operator TGeld.Equal(A, B: TGeld): Boolean;'#10'begin'#10'end;'#10'end.');
  Assert.AreEqual('D Geld/TGeld#Implicit(Integer+TGeld).', FProject.SymbolAt('Geld', 'Implicit(A: Integer): TGeld'));
  Assert.AreEqual('D Geld/TGeld#Implicit(TGeld+Integer).', FProject.SymbolAt('Geld', 'Implicit(A: TGeld): Integer'));
  Assert.AreEqual('D Geld/TGeld#Implicit(TGeld+string).', FProject.SymbolAt('Geld', 'Implicit(A: TGeld): string'));
  Assert.AreEqual('Geld/TGeld#Implicit(Integer+TGeld).', FProject.SymbolAt('Geld', 'Implicit(A: Integer): TGeld', 2));
  Assert.AreEqual('Geld/TGeld#Implicit(TGeld+Integer).', FProject.SymbolAt('Geld', 'Implicit(A: TGeld): Integer', 2));
  Assert.AreEqual('Geld/TGeld#Implicit(TGeld+string).', FProject.SymbolAt('Geld', 'Implicit(A: TGeld): string', 2));
  Assert.AreEqual('D Geld/TGeld#Equal().', FProject.SymbolAt('Geld', 'Equal(A'));
  Assert.AreEqual('Geld/TGeld#Equal().', FProject.SymbolAt('Geld', 'Equal(A', 2));
  FProject.Information('Geld', 'Geld/TGeld#Implicit(TGeld+string).');
end;

procedure TScipDocumentTests.BodyMayQualifyParameterTypes;
begin
  FProject.AddUnit('Aussen', 'unit Aussen;'#10'interface'#10'type'#10'  TOuter = class'#10'  type'#10 +
    '    TInner = class'#10'    end;'#10'    procedure Geh(A: TInner); overload;'#10 +
    '    procedure Geh(A: Integer); overload;'#10'  end;'#10'implementation'#10 +
    'procedure TOuter.Geh(A: TOuter.TInner);'#10'begin'#10'end;'#10'procedure TOuter.Geh(A: System.Integer);'#10 +
    'begin'#10'end;'#10'end.');
  Assert.AreEqual('D Aussen/TOuter#Geh(TInner).', FProject.SymbolAt('Aussen', 'Geh(A: TInner'));
  Assert.AreEqual('Aussen/TOuter#Geh(TInner).', FProject.SymbolAt('Aussen', 'Geh(A: TOuter.TInner'));
  Assert.AreEqual('D Aussen/TOuter#Geh(Integer).', FProject.SymbolAt('Aussen', 'Geh(A: Integer'));
  Assert.AreEqual('Aussen/TOuter#Geh(Integer).', FProject.SymbolAt('Aussen', 'Geh(A: System.Integer'));
end;

initialization
  TDUnitX.RegisterTestFixture(TScipDocumentTests);

end.
