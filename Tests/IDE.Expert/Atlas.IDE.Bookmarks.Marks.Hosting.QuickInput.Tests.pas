unit Atlas.IDE.Bookmarks.Marks.Hosting.QuickInput.Tests;

// Tests der Eingaben der schnellen Lesezeichen (#1104): Entscheidung nach Strg+Umschalt+K (Faltungsbuchstabe,
// Zeitüberschreitung, andere Taste, Wartezeit 0); Tasten 1–9 aus einer Grundtaste; Breite der Spalte; Zeile unter
// der Maus; Eingabe einer Zeile (#3331).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasQuickInputTests = class
  public
    [Test]
    procedure ChordDecision;
    [Test]
    procedure KeysForNumbers;
    [Test]
    procedure ColumnWidthFollowsLineHeight;
    [Test]
    procedure RowGuessAboveAndBelow;
    /// <summary>„Gehe zu Zeile …“ (#3331): Eingabe ab 1, Ergebnis 0-basiert, nur Ziffern im Bereich.</summary>
    [Test]
    procedure LineInputInRange;
  end;

implementation

uses
  Atlas.IDE.Bookmarks.Marks.Hosting.QuickInput;

{ TAtlasQuickInputTests }

procedure TAtlasQuickInputTests.ChordDecision;
begin
  // Faltungsbuchstabe innerhalb der Wartezeit: an die IDE.
  Assert.AreEqual(Ord(TAtlasChordAction.PassOn), Ord(TAtlasQuickInput.Chord(800, 300, Ord('U'))));
  Assert.AreEqual(Ord(TAtlasChordAction.PassOn), Ord(TAtlasQuickInput.Chord(800, 300, Ord('A'))));
  // Noch keine Taste bzw. nur Umschalttasten: weiter warten.
  Assert.AreEqual(Ord(TAtlasChordAction.Wait), Ord(TAtlasQuickInput.Chord(800, 300, 0)));
  Assert.AreEqual(Ord(TAtlasChordAction.Wait), Ord(TAtlasQuickInput.Chord(800, 300, $11)));
  // Zeitüberschreitung: Lesezeichen, auch wenn danach ein Faltungsbuchstabe kommt.
  Assert.AreEqual(Ord(TAtlasChordAction.Toggle), Ord(TAtlasQuickInput.Chord(800, 800, 0)));
  Assert.AreEqual(Ord(TAtlasChordAction.Toggle), Ord(TAtlasQuickInput.Chord(800, 900, Ord('U'))));
  // Andere Taste: Lesezeichen.
  Assert.AreEqual(Ord(TAtlasChordAction.Toggle), Ord(TAtlasQuickInput.Chord(800, 100, Ord('X'))));
  Assert.AreEqual(Ord(TAtlasChordAction.Toggle), Ord(TAtlasQuickInput.Chord(800, 100, $28)));
  // Wartezeit 0: sofort.
  Assert.AreEqual(Ord(TAtlasChordAction.Toggle), Ord(TAtlasQuickInput.Chord(0, 0, Ord('U'))));
end;

procedure TAtlasQuickInputTests.KeysForNumbers;
const
  cCtrlShift1 = $6000 or Ord('1');
  cCtrl1 = $4000 or Ord('1');
begin
  Assert.AreEqual(Integer($6000 or Ord('7')), Integer(TAtlasQuickInput.KeyFor(cCtrlShift1, 7)));
  Assert.AreEqual(Integer($4000 or Ord('9')), Integer(TAtlasQuickInput.KeyFor(cCtrl1, 9)));
  Assert.AreEqual(0, Integer(TAtlasQuickInput.KeyFor(0, 3)), 'ohne Grundtaste keine Tasten');
  Assert.AreEqual(0, Integer(TAtlasQuickInput.KeyFor(cCtrl1, 0)));
  Assert.AreEqual(4, TAtlasQuickInput.NumberOfKey($6000 or Ord('4'), cCtrlShift1));
  Assert.AreEqual(0, TAtlasQuickInput.NumberOfKey($4000 or Ord('4'), cCtrlShift1), 'andere Umschalttasten');
  Assert.AreEqual(0, TAtlasQuickInput.NumberOfKey($6000 or Ord('0'), cCtrlShift1), '0 bleibt bei der IDE');
end;

procedure TAtlasQuickInputTests.ColumnWidthFollowsLineHeight;
begin
  Assert.AreEqual(16, TAtlasQuickInput.ColumnWidth(20));
  Assert.AreEqual(TAtlasQuickInput.cMinColumnWidth, TAtlasQuickInput.ColumnWidth(0), 'Mindestbreite');
  Assert.AreEqual(TAtlasQuickInput.cMinColumnWidth, TAtlasQuickInput.ColumnWidth(8));
end;

procedure TAtlasQuickInputTests.RowGuessAboveAndBelow;
begin
  // Bekannt: Editorzeile 10 mit Oberkante 180, Höhe 18.
  Assert.AreEqual(10, TAtlasQuickInput.RowGuess(10, 180, 18, 180), 'Oberkante');
  Assert.AreEqual(10, TAtlasQuickInput.RowGuess(10, 180, 18, 197), 'Unterkante');
  Assert.AreEqual(11, TAtlasQuickInput.RowGuess(10, 180, 18, 198), 'nächste Zeile');
  Assert.AreEqual(9, TAtlasQuickInput.RowGuess(10, 180, 18, 179), 'knapp darüber');
  Assert.AreEqual(9, TAtlasQuickInput.RowGuess(10, 180, 18, 162), 'Oberkante darüber');
  Assert.AreEqual(8, TAtlasQuickInput.RowGuess(10, 180, 18, 161), 'zwei darüber');
  Assert.AreEqual(1, TAtlasQuickInput.RowGuess(10, 180, 18, 18), 'oben im Editor');
  Assert.AreEqual(10, TAtlasQuickInput.RowGuess(10, 180, 0, 500), 'ohne Höhe');
end;

procedure TAtlasQuickInputTests.LineInputInRange;
var
  mLine: Integer;
begin
  Assert.IsTrue(TAtlasQuickInput.TryLineInput(' 12 ', 40, mLine), 'Leerraum am Rand');
  Assert.AreEqual(11, mLine);
  Assert.IsTrue(TAtlasQuickInput.TryLineInput('1', 40, mLine), 'erste Zeile');
  Assert.AreEqual(0, mLine);
  Assert.IsTrue(TAtlasQuickInput.TryLineInput('40', 40, mLine), 'letzte Zeile');
  Assert.AreEqual(39, mLine);
  Assert.IsTrue(TAtlasQuickInput.TryLineInput('5000', 0, mLine), 'ohne Obergrenze');
  Assert.AreEqual(4999, mLine);
  Assert.IsFalse(TAtlasQuickInput.TryLineInput('41', 40, mLine), 'hinter dem Ende');
  Assert.AreEqual(-1, mLine);
  Assert.IsFalse(TAtlasQuickInput.TryLineInput('0', 40, mLine), 'Zeile 0');
  Assert.IsFalse(TAtlasQuickInput.TryLineInput('', 40, mLine), 'leer');
  Assert.IsFalse(TAtlasQuickInput.TryLineInput('-3', 40, mLine), 'Vorzeichen');
  Assert.IsFalse(TAtlasQuickInput.TryLineInput('$A', 40, mLine), 'Hexzahl');
  Assert.IsFalse(TAtlasQuickInput.TryLineInput('1 2', 40, mLine), 'Leerraum innen');
  Assert.IsFalse(TAtlasQuickInput.TryLineInput('9999999999', 0, mLine), 'zu lang');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasQuickInputTests);

end.
