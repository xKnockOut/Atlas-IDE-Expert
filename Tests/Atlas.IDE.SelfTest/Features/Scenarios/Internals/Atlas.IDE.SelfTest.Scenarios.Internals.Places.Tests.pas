unit Atlas.IDE.SelfTest.Scenarios.Internals.Places.Tests;

// Tests für die Stelle eines Szenarios im Text der Datei (#3638): „Zeile und Spalte“ und „hinter Text“, Zählung ab 0
// wie die Open Tools API, alle Arten von Zeilenwechseln, Stellen außerhalb des Textes.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasScenarioPlacesTests = class
  public
    /// <summary>Ohne Stelle bleibt die Schreibmarke: Resolve meldet False.</summary>
    [Test]
    procedure NoPlaceResolvesNothing;
    /// <summary>Zeile und Spalte (ab 1) werden zu Zeile und Zeichen (ab 0).</summary>
    [Test]
    procedure PositionCountsFromZero;
    /// <summary>Das Zeilenende zählt noch zur Zeile, dahinter ist keine Stelle mehr.</summary>
    [Test]
    procedure PositionStopsAtLineEnd;
    /// <summary>Eine Zeile hinter dem Ende gibt es nicht; eine leere letzte Zeile schon.</summary>
    [Test]
    procedure PositionBeyondTheTextFails;
    /// <summary>Der Cursor steht direkt hinter dem n-ten Vorkommen des Textes.</summary>
    [Test]
    procedure AfterTextFindsNthOccurrence;
    /// <summary>Text über mehrere Zeilen und ein fehlender Text.</summary>
    [Test]
    procedure AfterTextOnLaterLinesAndMissing;
    /// <summary>#13#10, #10 und #13 sind je ein Zeilenwechsel.</summary>
    [Test]
    procedure AllLineBreaksCount;
    /// <summary>Zeile des Textes für die Anzeige „Datei:Zeile“.</summary>
    [Test]
    procedure LineOfTextCountsFromOne;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.Internals.Places;

function PositionPlace(ALine, AColumn: Integer): TAtlasScenarioPlace;
begin
  Result := Default(TAtlasScenarioPlace);
  Result.Kind := TAtlasScenarioPlaceKind.Position;
  Result.Line := ALine;
  Result.Column := AColumn;
end;

function AfterTextPlace(const AText: string; AOccurrence: Integer): TAtlasScenarioPlace;
begin
  Result := Default(TAtlasScenarioPlace);
  Result.Kind := TAtlasScenarioPlaceKind.AfterText;
  Result.Text := AText;
  Result.Occurrence := AOccurrence;
end;

{ TAtlasScenarioPlacesTests }

procedure TAtlasScenarioPlacesTests.NoPlaceResolvesNothing;
var
  mLine, mCharacter: Integer;
begin
  Assert.IsFalse(TAtlasScenarioPlaces.Resolve(Default(TAtlasScenarioPlace), 'abc', mLine, mCharacter));
  Assert.AreEqual(0, mLine);
  Assert.AreEqual(0, mCharacter);
end;

procedure TAtlasScenarioPlacesTests.PositionCountsFromZero;
var
  mLine, mCharacter: Integer;
begin
  Assert.IsTrue(TAtlasScenarioPlaces.Resolve(PositionPlace(1, 1), 'abc', mLine, mCharacter));
  Assert.AreEqual(0, mLine);
  Assert.AreEqual(0, mCharacter);
  Assert.IsTrue(TAtlasScenarioPlaces.Resolve(PositionPlace(2, 3), 'abc'#13#10'defg', mLine, mCharacter));
  Assert.AreEqual(1, mLine);
  Assert.AreEqual(2, mCharacter);
end;

procedure TAtlasScenarioPlacesTests.PositionStopsAtLineEnd;
var
  mLine, mCharacter: Integer;
begin
  Assert.IsTrue(TAtlasScenarioPlaces.Resolve(PositionPlace(1, 4), 'abc'#10'de', mLine, mCharacter),
    'hinter dem letzten Zeichen');
  Assert.AreEqual(3, mCharacter);
  Assert.IsFalse(TAtlasScenarioPlaces.Resolve(PositionPlace(1, 5), 'abc'#10'de', mLine, mCharacter));
  Assert.AreEqual(0, mCharacter, 'ohne Stelle sind die Ausgaben 0');
end;

procedure TAtlasScenarioPlacesTests.PositionBeyondTheTextFails;
var
  mLine, mCharacter: Integer;
begin
  Assert.IsFalse(TAtlasScenarioPlaces.Resolve(PositionPlace(3, 1), 'a'#10'b', mLine, mCharacter));
  Assert.IsTrue(TAtlasScenarioPlaces.Resolve(PositionPlace(2, 1), 'a'#10, mLine, mCharacter), 'leere letzte Zeile');
  Assert.AreEqual(1, mLine);
  Assert.IsTrue(TAtlasScenarioPlaces.Resolve(PositionPlace(1, 1), '', mLine, mCharacter), 'leerer Text');
  Assert.IsFalse(TAtlasScenarioPlaces.Resolve(PositionPlace(0, 1), 'a', mLine, mCharacter), 'Zeile 0 gibt es nicht');
  Assert.IsFalse(TAtlasScenarioPlaces.Resolve(PositionPlace(1, 0), 'a', mLine, mCharacter), 'Spalte 0 gibt es nicht');
end;

procedure TAtlasScenarioPlacesTests.AfterTextFindsNthOccurrence;
var
  mLine, mCharacter: Integer;
begin
  Assert.IsTrue(TAtlasScenarioPlaces.Resolve(AfterTextPlace('Create', 1), 'x.Create; y.Create;', mLine, mCharacter));
  Assert.AreEqual(0, mLine);
  Assert.AreEqual(8, mCharacter);
  Assert.IsTrue(TAtlasScenarioPlaces.Resolve(AfterTextPlace('Create', 2), 'x.Create; y.Create;', mLine, mCharacter));
  Assert.AreEqual(18, mCharacter);
  Assert.IsFalse(TAtlasScenarioPlaces.Resolve(AfterTextPlace('Create', 3), 'x.Create; y.Create;', mLine,
    mCharacter));
end;

procedure TAtlasScenarioPlacesTests.AfterTextOnLaterLinesAndMissing;
var
  mLine, mCharacter: Integer;
begin
  Assert.IsTrue(TAtlasScenarioPlaces.Resolve(AfterTextPlace('b.Fr', 1), 'begin'#13#10'  b.Free;'#13#10'end.', mLine,
    mCharacter));
  Assert.AreEqual(1, mLine);
  Assert.AreEqual(6, mCharacter);
  Assert.IsFalse(TAtlasScenarioPlaces.Resolve(AfterTextPlace('nothing', 1), 'begin', mLine, mCharacter));
  Assert.IsFalse(TAtlasScenarioPlaces.Resolve(AfterTextPlace('', 1), 'begin', mLine, mCharacter), 'leerer Text');
end;

procedure TAtlasScenarioPlacesTests.AllLineBreaksCount;
var
  mLine, mCharacter: Integer;
begin
  Assert.IsTrue(TAtlasScenarioPlaces.Resolve(AfterTextPlace('d', 1), 'a'#13#10'b'#10'c'#13'd', mLine, mCharacter));
  Assert.AreEqual(3, mLine, '#13#10, #10 und #13 je ein Wechsel');
  Assert.AreEqual(1, mCharacter);
end;

procedure TAtlasScenarioPlacesTests.LineOfTextCountsFromOne;
begin
  Assert.AreEqual(1, TAtlasScenarioPlaces.LineOfText('abc'#13#10'def', 'abc', 1));
  Assert.AreEqual(2, TAtlasScenarioPlaces.LineOfText('abc'#13#10'def', 'def', 1));
  Assert.AreEqual(3, TAtlasScenarioPlaces.LineOfText('x'#10'y'#10'x', 'x', 2));
  Assert.AreEqual(0, TAtlasScenarioPlaces.LineOfText('abc', 'zzz', 1));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasScenarioPlacesTests);

end.
