unit Atlas.Common.Scip.Internals.Symbols.Tests;

// Tests von TScipSymbols (#3959): Symbolnamen nach der Grammatik von SCIP aus Unit, umgebendem Typ und Name;
// Unit-Namen mit Punkt in Backticks, Überladungen mit Parametertypen, Art je Symbolart.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TScipSymbolsTests = class
  public
    /// <summary>Typ, Methode, Feld und Routine auf Unit-Ebene; Unit mit Punkt in Backticks.</summary>
    [Test]
    procedure NamesFromUnitContainerAndName;
    /// <summary>Verschachtelte Typen: jeder Teil des Containers ist ein Typ.</summary>
    [Test]
    procedure NestedTypes;
    /// <summary>Überladungen unterscheiden sich über die Parametertypen, nur aus erlaubten Zeichen; Klassenoperatoren
    /// auch über das Ergebnis.</summary>
    [Test]
    procedure OverloadsGetParameterTypes;
    /// <summary>Unit allein und Typparameter hinter Typ und Methode.</summary>
    [Test]
    procedure UnitsAndTypeParameters;
    /// <summary>Lokale Symbole: local und Nummer.</summary>
    [Test]
    procedure LocalSymbols;
    /// <summary>Art je Symbolart (SymbolInformation.Kind).</summary>
    [Test]
    procedure KindsOfSymbols;
  end;

implementation

uses
  Atlas.Common.Index.Contract,
  Atlas.Common.Scip.Internals.Symbols;

/// <summary>Symbol AName der Art AKind in AContainer.</summary>
function SymbolOf(const AContainer, AName: string; AKind: TIndexSymbolKind): TIndexSymbol;
begin
  Result := Default(TIndexSymbol);
  Result.Container := AContainer;
  Result.Name := AName;
  Result.Kind := AKind;
end;

procedure TScipSymbolsTests.NamesFromUnitContainerAndName;
begin
  Assert.AreEqual('atlas delphi . . `Demo.Shapes`/TShape#',
    TScipSymbols.Global('', 'Demo.Shapes', SymbolOf('', 'TShape', TIndexSymbolKind.ClassType), ''));
  Assert.AreEqual('atlas delphi . . `Demo.Shapes`/TShape#Area().',
    TScipSymbols.Global('', 'Demo.Shapes', SymbolOf('TShape', 'Area', TIndexSymbolKind.Method), ''));
  Assert.AreEqual('atlas delphi . . `Demo.Shapes`/TShape#FArea.',
    TScipSymbols.Global('', 'Demo.Shapes', SymbolOf('TShape', 'FArea', TIndexSymbolKind.Field), ''));
  Assert.AreEqual('atlas delphi . . Werkzeug/Run().',
    TScipSymbols.Global('', 'Werkzeug', SymbolOf('', 'Run', TIndexSymbolKind.Routine), ''));
  Assert.AreEqual('atlas delphi . . Werkzeug/`&Type`.',
    TScipSymbols.Global('', 'Werkzeug', SymbolOf('', '&Type', TIndexSymbolKind.Variable), ''));
end;

procedure TScipSymbolsTests.NestedTypes;
begin
  Assert.AreEqual('atlas delphi . . Werkzeug/TOuter#TInner#FX.',
    TScipSymbols.Global('', 'Werkzeug', SymbolOf('TOuter.TInner', 'FX', TIndexSymbolKind.Field), ''));
end;

procedure TScipSymbolsTests.OverloadsGetParameterTypes;
var
  mOne, mTwo, mGeneric: TIndexSymbol;
begin
  mOne := SymbolOf('TShape', 'Move', TIndexSymbolKind.Method);
  mOne.ParamTypes := ['Integer'];
  mTwo := mOne;
  mTwo.ParamTypes := ['Integer', 'Integer'];
  mGeneric := mOne;
  mGeneric.ParamTypes := ['TList<string>', 'array of Byte', ''];
  Assert.AreEqual('Integer', TScipSymbols.Signature(mOne));
  Assert.AreEqual('Integer-Integer', TScipSymbols.Signature(mTwo));
  Assert.AreEqual('TList$string$-array$of$Byte-$', TScipSymbols.Signature(mGeneric));
  Assert.AreEqual('atlas delphi . . W/TShape#Move(Integer-Integer).', TScipSymbols.Global('', 'W', mTwo,
    'Integer-Integer'));
  // Klassenoperatoren unterscheiden sich auch im Ergebnis, Methoden nicht.
  mOne.TypeName := 'TList<string>';
  Assert.AreEqual('Integer', TScipSymbols.Signature(mOne));
  mOne.Signature := 'class operator Implicit(A: Integer): TList<string>;';
  Assert.AreEqual('Integer+TList$string$', TScipSymbols.Signature(mOne));
end;

procedure TScipSymbolsTests.UnitsAndTypeParameters;
begin
  Assert.AreEqual('atlas delphi . . `Demo.Shapes`/', TScipSymbols.UnitSymbol('', 'Demo.Shapes'));
  Assert.AreEqual('atlas delphi . . Werkzeug/', TScipSymbols.UnitSymbol('', 'Werkzeug'));
  // Gleichnamige Units: Paketname, Leerzeichen darin doppelt.
  Assert.AreEqual('atlas delphi Mein  Werk/W.pas . W/', TScipSymbols.UnitSymbol('Mein Werk/W.pas', 'W'));
  Assert.AreEqual('atlas delphi App/W.pas . W/Run().',
    TScipSymbols.Global('App/W.pas', 'W', SymbolOf('', 'Run', TIndexSymbolKind.Routine), ''));
  Assert.AreEqual('atlas delphi . . W/TListe#[T]', TScipSymbols.TypeParameter('atlas delphi . . W/TListe#', 'T'));
  Assert.AreEqual('atlas delphi . . W/TListe#Suche().[TKey]',
    TScipSymbols.TypeParameter('atlas delphi . . W/TListe#Suche().', 'TKey'));
  Assert.AreEqual('```pascal'#10'unit W;'#10'```', TScipSymbols.CodeBlock('unit W;'));
end;

procedure TScipSymbolsTests.LocalSymbols;
begin
  Assert.AreEqual('local 0', TScipSymbols.Local(0));
  Assert.AreEqual('local 12', TScipSymbols.Local(12));
end;

procedure TScipSymbolsTests.KindsOfSymbols;
begin
  Assert.AreEqual(7, TScipSymbols.KindOf(TIndexSymbolKind.ClassType));
  Assert.AreEqual(21, TScipSymbols.KindOf(TIndexSymbolKind.InterfaceType));
  Assert.AreEqual(49, TScipSymbols.KindOf(TIndexSymbolKind.RecordType));
  Assert.AreEqual(26, TScipSymbols.KindOf(TIndexSymbolKind.Method));
  Assert.AreEqual(9, TScipSymbols.KindOf(TIndexSymbolKind.Constructor_));
  Assert.AreEqual(17, TScipSymbols.KindOf(TIndexSymbolKind.Routine));
  Assert.AreEqual(41, TScipSymbols.KindOf(TIndexSymbolKind.Property_));
  Assert.AreEqual(15, TScipSymbols.KindOf(TIndexSymbolKind.Field));
end;

initialization
  TDUnitX.RegisterTestFixture(TScipSymbolsTests);

end.
