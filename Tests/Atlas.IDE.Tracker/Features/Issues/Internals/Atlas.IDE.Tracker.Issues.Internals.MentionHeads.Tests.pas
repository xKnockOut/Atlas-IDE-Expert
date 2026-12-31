/// <summary>Tests der Kopfzeilen, an denen Issue-Marken stehen (#2139).</summary>
unit Atlas.IDE.Tracker.Issues.Internals.MentionHeads.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Methodenköpfe, Typen und Unit-Zeile.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasMentionHeadsTests = class
  public
    /// <summary>Köpfe im Implementierungsteil liefern „TKlasse.Methode“.</summary>
    [Test]
    [TestCase('Prozedur', 'procedure TFoo.Bar;|TFoo.Bar', '|')]
    [TestCase('Funktion', 'function TFoo.Bar(const A: string): Integer;|TFoo.Bar', '|')]
    [TestCase('Klassenmethode', 'class function TFoo.Bar: Integer;|TFoo.Bar', '|')]
    [TestCase('Konstruktor', 'constructor TFoo.Create;|TFoo.Create', '|')]
    [TestCase('Generisch', 'procedure TFoo<T, U>.Bar<V>(A: T);|TFoo.Bar', '|')]
    [TestCase('Verschachtelt', 'procedure TOuter.TInner.Bar;|TInner.Bar', '|')]
    [TestCase('Gross', 'PROCEDURE TFoo.Bar ;|TFoo.Bar', '|')]
    [TestCase('Umbruch', 'function TFoo.Bar(|TFoo.Bar', '|')]
    procedure MethodHead(const ALine, AExpected: string);
    /// <summary>Typdeklarationen liefern den Typ.</summary>
    [Test]
    [TestCase('Klasse', '  TFoo = class(TObject)|TFoo', '|')]
    [TestCase('Record', '  TFoo = packed record|TFoo', '|')]
    [TestCase('Generisch', '  TFoo<T: class> = class|TFoo', '|')]
    [TestCase('Interface', 'IFoo = interface(IInterface)|IFoo', '|')]
    [TestCase('Sealed', 'TFoo = class sealed(TObject)|TFoo', '|')]
    [TestCase('Aufzaehlung', '  TFoo = (Rot, Gruen);|TFoo', '|')]
    [TestCase('Alias', '  TFoo = type string;|TFoo', '|')]
    [TestCase('Menge', '  TFoo = set of TBar;|TFoo', '|')]
    [TestCase('Methodentyp', '  TFoo = reference to procedure;|TFoo', '|')]
    [TestCase('Zeilenende', '  TFoo =|TFoo', '|')]
    procedure TypeHead(const ALine, AExpected: string);
    /// <summary>Alles andere liefert nichts: Deklaration in der Klasse, Vorwärtsdeklaration, Aufruf, Kommentar.
    /// </summary>
    [Test]
    [TestCase('Deklaration', '    procedure Bar;')]
    [TestCase('Routine', 'procedure Bar(A: TFoo.TBar);')]
    [TestCase('Vorwaerts', '  TFoo = class;')]
    [TestCase('Klassentyp', '  TFooClass = class of TFoo;')]
    [TestCase('Kommentar', '// procedure TFoo.Bar')]
    [TestCase('Aufruf', '  TFoo.Bar;')]
    [TestCase('Konstante', '  cFoo = 1;')]
    [TestCase('Text', '  cFoo = ''TFoo'';')]
    [TestCase('Negativ', '  cFoo = -1;')]
    [TestCase('Hex', '  cFoo = $1F;')]
    [TestCase('Zuweisung', '  mFoo := TFoo.Create;')]
    [TestCase('Leerzeichen', '  ')]
    procedure OtherLinesAreSilent(const ALine: string);
    /// <summary>Eine leere Zeile nennt nichts.</summary>
    [Test]
    procedure EmptyLineIsSilent;
    /// <summary>Die Unit-Zeile gilt für ihren Namen, nicht für andere Units.</summary>
    [Test]
    procedure UnitHead;
    /// <summary>Zeile einer Methode bzw. Klasse im Text; ohne Symbol der Anfang.</summary>
    [Test]
    procedure LineOfSymbol;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.MentionHeads;

{ TAtlasMentionHeadsTests }

procedure TAtlasMentionHeadsTests.MethodHead(const ALine, AExpected: string);
begin
  Assert.AreEqual(AExpected, TAtlasMentionHeads.SymbolOf(ALine));
end;

procedure TAtlasMentionHeadsTests.TypeHead(const ALine, AExpected: string);
begin
  Assert.AreEqual(AExpected, TAtlasMentionHeads.SymbolOf(ALine));
end;

procedure TAtlasMentionHeadsTests.OtherLinesAreSilent(const ALine: string);
begin
  Assert.AreEqual('', TAtlasMentionHeads.SymbolOf(ALine));
end;

procedure TAtlasMentionHeadsTests.EmptyLineIsSilent;
begin
  Assert.AreEqual('', TAtlasMentionHeads.SymbolOf(''));
end;

procedure TAtlasMentionHeadsTests.UnitHead;
begin
  Assert.IsTrue(TAtlasMentionHeads.IsUnitHead('unit Shop.Kasse;', 'shop.kasse'));
  Assert.IsTrue(TAtlasMentionHeads.IsUnitHead('UNIT Shop.Kasse deprecated;', 'Shop.Kasse'));
  Assert.IsFalse(TAtlasMentionHeads.IsUnitHead('unit Shop.Kasse.Daten;', 'Shop.Kasse'));
  Assert.IsFalse(TAtlasMentionHeads.IsUnitHead('  Shop.Kasse,', 'Shop.Kasse'));
  Assert.IsFalse(TAtlasMentionHeads.IsUnitHead('// unit Shop.Kasse;', 'Shop.Kasse'));
end;

procedure TAtlasMentionHeadsTests.LineOfSymbol;
const
  cText = 'unit A;'#13#10'type'#13#10'  TFoo = class'#13#10'    procedure Bar;'#13#10'  end;'#13#10 +
    'procedure TFoo.Bar;'#13#10'begin'#13#10'end;';
begin
  Assert.AreEqual(3, TAtlasMentionHeads.LineOf(cText, 'tfoo'));
  Assert.AreEqual(6, TAtlasMentionHeads.LineOf(cText, 'TFoo.Bar'));
  Assert.AreEqual(1, TAtlasMentionHeads.LineOf(cText, ''));
  Assert.AreEqual(0, TAtlasMentionHeads.LineOf(cText, 'TFoo.Fehlt'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMentionHeadsTests);

end.
