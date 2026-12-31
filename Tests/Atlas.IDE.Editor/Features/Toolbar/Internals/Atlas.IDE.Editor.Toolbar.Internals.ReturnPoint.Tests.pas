unit Atlas.IDE.Editor.Toolbar.Internals.ReturnPoint.Tests;

// Atlas-Editorleiste (#1101): Rücksprung „Zurück zu Zeile …“. Erster
// Ausgangspunkt bleibt, Zeilen oberhalb verschieben ihn, Rückkehr auf die
// Zeile erledigt ihn, je Datei getrennt, geschlossene Dateien vergessen;
// Methode der Ausgangszeile für den Tooltip.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Editor.Toolbar.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasReturnPointsTests = class
  private
    FPoints: IAtlasReturnPoints;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FirstOriginStays;
    [Test]
    procedure LinesAboveMoveThePoint;
    [Test]
    procedure ReturningToTheLineFinishes;
    [Test]
    procedure PerFileAndClosedFiles;
    [Test]
    procedure ContextIsTheEnclosingMethod;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Lsp.Adapters.DocumentSymbols,
  Atlas.Plugin.Outline.Model,
  Atlas.IDE.Editor.Toolbar.Internals.ReturnPoint;

const
  cFileA = 'C:\Projekt\uKundeForm.pas';
  cFileB = 'C:\Projekt\uKundeDaten.pas';

{ TAtlasReturnPointsTests }

procedure TAtlasReturnPointsTests.Setup;
begin
  FPoints := TAtlasReturnPoints.Create;
end;

procedure TAtlasReturnPointsTests.TearDown;
begin
  FPoints := nil;
end;

procedure TAtlasReturnPointsTests.FirstOriginStays;
var
  mPoint: TAtlasReturnPoint;
begin
  Assert.IsFalse(FPoints.Find(cFileA, mPoint));
  // Abschnittssprung von Zeile 213 (Editor 214) zum interface, dann zum implementation-Teil.
  FPoints.Jumped(cFileA, 213, 2, 'TfrmKunde.btnSpeichernClick');
  FPoints.Jumped(cFileA, 2, 40, '');
  Assert.IsTrue(FPoints.Find(cFileA, mPoint));
  Assert.AreEqual(213, mPoint.Line, 'erster Ausgangspunkt');
  Assert.AreEqual('TfrmKunde.btnSpeichernClick', mPoint.Context);
  Assert.AreEqual(cFileA, mPoint.FileName);
  // Sprung auf dieselbe Zeile: nichts zu merken.
  FPoints.Jumped(cFileB, 5, 5, '');
  Assert.IsFalse(FPoints.Find(cFileB, mPoint));
  FPoints.Jumped('', 1, 2, '');
  Assert.AreEqual(1, FPoints.Count);
end;

procedure TAtlasReturnPointsTests.LinesAboveMoveThePoint;
var
  mPoint: TAtlasReturnPoint;
begin
  FPoints.Jumped(cFileA, 213, 2, '');
  // Zwei Zeilen im interface eingefügt: Die Zeilennummer wandert mit.
  FPoints.LinesChanged(cFileA, 4, 2);
  FPoints.Find(cFileA, mPoint);
  Assert.AreEqual(215, mPoint.Line);
  // Darunter eingefügt: bleibt.
  FPoints.LinesChanged(cFileA, 300, 5);
  FPoints.Find(cFileA, mPoint);
  Assert.AreEqual(215, mPoint.Line);
  // Andere Datei: bleibt.
  FPoints.LinesChanged(cFileB, 0, 10);
  FPoints.Find(cFileA, mPoint);
  Assert.AreEqual(215, mPoint.Line);
  // Darüber gelöscht.
  FPoints.LinesChanged(cFileA, 10, -5);
  FPoints.Find(cFileA, mPoint);
  Assert.AreEqual(210, mPoint.Line);
  // Die Zeile selbst gelöscht: an die Stelle der Löschung.
  FPoints.LinesChanged(cFileA, 205, -10);
  FPoints.Find(cFileA, mPoint);
  Assert.AreEqual(205, mPoint.Line);
end;

procedure TAtlasReturnPointsTests.ReturningToTheLineFinishes;
var
  mPoint: TAtlasReturnPoint;
begin
  FPoints.Jumped(cFileA, 213, 2, '');
  Assert.IsFalse(FPoints.Caret(cFileA, 2), 'am Ziel');
  Assert.IsFalse(FPoints.Caret(cFileA, 3), 'Tippen am Ziel');
  Assert.IsFalse(FPoints.Caret(cFileB, 213), 'andere Datei');
  Assert.IsTrue(FPoints.Caret(cFileA, 213), 'zurück (Klick oder Alt+←)');
  Assert.IsFalse(FPoints.Find(cFileA, mPoint), 'Knopf verschwindet');
  Assert.IsFalse(FPoints.Caret(cFileA, 213), 'nichts mehr zu erledigen');
  // Nach dem Rücksprung beginnt ein neuer Abschnittssprung wieder vorn.
  FPoints.Jumped(cFileA, 100, 2, '');
  FPoints.Find(cFileA, mPoint);
  Assert.AreEqual(100, mPoint.Line);
end;

procedure TAtlasReturnPointsTests.PerFileAndClosedFiles;
var
  mPoint: TAtlasReturnPoint;
begin
  FPoints.Jumped(cFileA, 213, 2, '');
  FPoints.Jumped(cFileB, 50, 3, '');
  Assert.AreEqual(2, FPoints.Count);
  Assert.IsTrue(FPoints.Find(UpperCase(cFileB), mPoint), 'Dateiname ohne Groß-/Kleinschreibung');
  Assert.AreEqual(50, mPoint.Line);
  FPoints.KeepOnly([cFileA]);
  Assert.IsFalse(FPoints.Find(cFileB, mPoint), 'Datei geschlossen');
  Assert.IsTrue(FPoints.Find(cFileA, mPoint));
  FPoints.Forget(cFileA);
  Assert.AreEqual(0, FPoints.Count);
  FPoints.Jumped(cFileA, 9, 2, '');
  FPoints.Clear;
  Assert.AreEqual(0, FPoints.Count);
end;

procedure TAtlasReturnPointsTests.ContextIsTheEnclosingMethod;
const
  cCode =
    'unit U;'#10 +                                            // 0
    'interface'#10 +                                          // 1
    'type'#10 +                                               // 2
    '  TfrmKunde = class'#10 +                                // 3
    '    procedure btnSpeichernClick(Sender: TObject);'#10 +  // 4
    '  end;'#10 +                                             // 5
    'implementation'#10 +                                     // 6
    'procedure TfrmKunde.btnSpeichernClick(Sender: TObject);'#10 + // 7
    '  procedure Pruefe;'#10 +                                // 8
    '  begin'#10 +                                            // 9
    '  end;'#10 +                                             // 10
    'begin'#10 +                                              // 11
    '  Pruefe;'#10 +                                          // 12
    'end;'#10 +                                               // 13
    'procedure Hilfe;'#10 +                                   // 14
    'begin'#10 +                                              // 15
    'end;'#10 +                                               // 16
    'end.';
var
  mTree: TSyntaxTree;
  mSymbols: TJSONArray;
  mNodes: TAtlasOutlineNodes;
begin
  mTree := TPascalParser.Parse(cCode);
  try
    mSymbols := TLspDocumentSymbols.BuildSymbols(mTree, cCode);
  finally
    mTree.Free;
  end;
  try
    mNodes := TAtlasOutline.FromJson(mSymbols);
  finally
    mSymbols.Free;
  end;
  Assert.AreEqual('TfrmKunde.btnSpeichernClick', FPoints.ContextAt(mNodes, 12));
  Assert.AreEqual('TfrmKunde.btnSpeichernClick', FPoints.ContextAt(mNodes, 4), 'Deklaration');
  Assert.AreEqual('Hilfe', FPoints.ContextAt(mNodes, 15));
  Assert.AreEqual('', FPoints.ContextAt(mNodes, 1));
  Assert.AreEqual('', FPoints.ContextAt(nil, 12));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasReturnPointsTests);

end.
