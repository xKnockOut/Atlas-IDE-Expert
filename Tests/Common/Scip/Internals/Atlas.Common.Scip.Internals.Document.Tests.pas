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

initialization
  TDUnitX.RegisterTestFixture(TScipDocumentTests);

end.
