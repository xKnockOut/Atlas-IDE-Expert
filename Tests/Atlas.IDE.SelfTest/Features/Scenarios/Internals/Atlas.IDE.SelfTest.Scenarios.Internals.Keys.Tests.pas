unit Atlas.IDE.SelfTest.Scenarios.Internals.Keys.Tests;

// Tests für die Tastenkürzel der Szenarien (#3638): Umschalttasten, Buchstaben, Ziffern, Funktionstasten, Namen und
// abgewiesene Texte.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasScenarioKeysTests = class
  public
    /// <summary>Strg+Leertaste: eine Umschalttaste, ein Name; Groß- und Kleinschreibung ist egal.</summary>
    [Test]
    procedure ParsesModifierAndNamedKey;
    /// <summary>Mehrere Umschalttasten in beliebiger Reihenfolge mit Funktionstaste.</summary>
    [Test]
    procedure ParsesSeveralModifiersAndFunctionKey;
    /// <summary>Buchstaben und Ziffern allein und mit Alt.</summary>
    [Test]
    procedure ParsesLettersAndDigits;
    /// <summary>Alle Namen der Tabelle ergeben den Code der Windows-Taste.</summary>
    [Test]
    procedure ParsesAllNames;
    /// <summary>Leere, unvollständige und unbekannte Texte werden abgewiesen.</summary>
    [Test]
    procedure RejectsUnknownText;
  end;

implementation

uses
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.Internals.Keys;

/// <summary>Prüft, dass AText gelesen wird und Code und Umschalttasten stimmen.</summary>
procedure CheckKey(const AText: string; ACode: Word; ACtrl, AShift, AAlt: Boolean);
var
  mKey: TAtlasScenarioKey;
begin
  Assert.IsTrue(TAtlasScenarioKeys.Parse(AText, mKey), AText);
  Assert.AreEqual(Integer(ACode), Integer(mKey.Code), AText);
  Assert.AreEqual(ACtrl, mKey.Ctrl, AText + ' Ctrl');
  Assert.AreEqual(AShift, mKey.Shift, AText + ' Shift');
  Assert.AreEqual(AAlt, mKey.Alt, AText + ' Alt');
end;

{ TAtlasScenarioKeysTests }

procedure TAtlasScenarioKeysTests.ParsesModifierAndNamedKey;
begin
  CheckKey('Ctrl+Space', $20, True, False, False);
  CheckKey('  ctrl + SPACE ', $20, True, False, False);
  CheckKey('Control+Space', $20, True, False, False);
  CheckKey('Alt+Enter', $0D, False, False, True);
  CheckKey('Esc', $1B, False, False, False);
end;

procedure TAtlasScenarioKeysTests.ParsesSeveralModifiersAndFunctionKey;
begin
  CheckKey('Ctrl+Shift+F10', $79, True, True, False);
  CheckKey('Shift+Alt+Ctrl+F1', $70, True, True, True);
  CheckKey('F24', $87, False, False, False);
end;

procedure TAtlasScenarioKeysTests.ParsesLettersAndDigits;
begin
  CheckKey('A', Ord('A'), False, False, False);
  CheckKey('ctrl+j', Ord('J'), True, False, False);
  CheckKey('Alt+0', Ord('0'), False, False, True);
  CheckKey('9', Ord('9'), False, False, False);
end;

procedure TAtlasScenarioKeysTests.ParsesAllNames;
begin
  CheckKey('Tab', $09, False, False, False);
  CheckKey('Backspace', $08, False, False, False);
  CheckKey('Delete', $2E, False, False, False);
  CheckKey('Del', $2E, False, False, False);
  CheckKey('Insert', $2D, False, False, False);
  CheckKey('Home', $24, False, False, False);
  CheckKey('End', $23, False, False, False);
  CheckKey('PageUp', $21, False, False, False);
  CheckKey('PgDn', $22, False, False, False);
  CheckKey('Up', $26, False, False, False);
  CheckKey('Left', $25, False, False, False);
  CheckKey('Down', $28, False, False, False);
  CheckKey('Right', $27, False, False, False);
  CheckKey('Return', $0D, False, False, False);
  CheckKey('Escape', $1B, False, False, False);
end;

procedure TAtlasScenarioKeysTests.RejectsUnknownText;
var
  mKey: TAtlasScenarioKey;
begin
  Assert.IsFalse(TAtlasScenarioKeys.Parse('', mKey));
  Assert.IsFalse(TAtlasScenarioKeys.Parse('Ctrl+', mKey), 'ohne Taste');
  Assert.IsFalse(TAtlasScenarioKeys.Parse('Ctrl+Foo', mKey));
  Assert.IsFalse(TAtlasScenarioKeys.Parse('Win+A', mKey), 'Win ist keine bekannte Umschalttaste');
  Assert.IsFalse(TAtlasScenarioKeys.Parse('F25', mKey));
  Assert.IsFalse(TAtlasScenarioKeys.Parse('F0', mKey));
  Assert.IsFalse(TAtlasScenarioKeys.Parse('AB', mKey));
  Assert.IsFalse(TAtlasScenarioKeys.Parse('Ctrl+Space+A', mKey), 'Taste mitten im Text');
  Assert.AreEqual(0, Integer(mKey.Code), 'bei Fehler bleibt der Wert leer');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasScenarioKeysTests);

end.
