unit Atlas.Common.Scip.Internals.TypeParameters.Tests;

// Tests der Typparameter im SCIP-Export (#3959): eigenes Symbol [T] hinter Typ bzw. Methode, Definition an der ersten
// Deklaration, Verwendungen in Deklaration, Rumpfkopf und Rumpf; verdeckende Methoden und lokale Variablen.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.Scip;

type
  [TestFixture]
  TScipTypeParametersTests = class
  private
    FProject: TScipTestProject;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Typparameter eines Typs: Definition in der Deklaration, alle anderen Stellen Verwendung.</summary>
    [Test]
    procedure TypeParameterOfType;
    /// <summary>Typparameter einer Methode: Definition im Kopf der Klasse, der Rumpfkopf ist Verwendung.</summary>
    [Test]
    procedure TypeParameterOfMethod;
    /// <summary>Methode mit gleichem Namen wie der Typparameter ihres Typs verdeckt ihn.</summary>
    [Test]
    procedure MethodHidesTypeParameterOfType;
    /// <summary>Inline-Variable mit dem Namen des Typparameters bleibt lokal.</summary>
    [Test]
    procedure LocalVariableHidesTypeParameter;
    /// <summary>Zwei Typparameter eines Records und einer freien Routine.</summary>
    [Test]
    procedure SeveralTypeParameters;
    /// <summary>Symbolinformation: Art TypeParameter, Name, Kopf mit Einschränkung; genau eine.</summary>
    [Test]
    procedure InformationNamesConstraint;
    /// <summary>Überladene generische Methoden: jede mit eigenem Typparameter, auch im Rumpf.</summary>
    [Test]
    procedure OverloadsOwnTheirTypeParameters;
  end;

implementation

const
  cListen =
    'unit Listen;'#10'interface'#10'type'#10 +
    '  TListe<T: class, constructor> = class'#10 +
    '    FWert: T;'#10 +
    '    function Wandle<U>(const A: T): U;'#10 +
    '    procedure Eigen<T>(const B: T);'#10 +
    '    procedure Lokal;'#10 +
    '  end;'#10 +
    '  TPaar<K, V> = record'#10 +
    '    Links: K;'#10 +
    '    Rechts: V;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'function TListe<T>.Wandle<U>(const A: T): U;'#10 +
    'var'#10 +
    '  mAlt: T;'#10 +
    'begin'#10 +
    '  mAlt := A;'#10 +
    '  Result := Default(U);'#10 +
    'end;'#10 +
    'procedure TListe<T>.Eigen<T>(const B: T);'#10 +
    'var'#10 +
    '  mNeu: T;'#10 +
    'begin'#10 +
    '  mNeu := B;'#10 +
    'end;'#10 +
    'procedure TListe<T>.Lokal;'#10 +
    'begin'#10 +
    '  var T: Integer := 0;'#10 +
    '  T := 1;'#10 +
    'end;'#10 +
    'end.';

procedure TScipTypeParametersTests.Setup;
begin
  FProject := TScipTestProject.Create;
  FProject.AddUnit('Listen', cListen);
end;

procedure TScipTypeParametersTests.TearDown;
begin
  FProject.Free;
  FProject := nil;
end;

procedure TScipTypeParametersTests.TypeParameterOfType;
const
  cSymbol = 'Listen/TListe#[T]';
begin
  Assert.AreEqual('D ' + cSymbol, FProject.SymbolAt('Listen', 'T: class'));
  Assert.AreEqual(cSymbol, FProject.SymbolAt('Listen', 'T;'), 'Feld');
  Assert.AreEqual(cSymbol, FProject.SymbolAt('Listen', 'T): U', 1), 'Parameter in der Klasse');
  Assert.AreEqual(cSymbol, FProject.SymbolAt('Listen', 'T>.Wandle'), 'Rumpfkopf');
  Assert.AreEqual(cSymbol, FProject.SymbolAt('Listen', 'T): U', 2), 'Parameter im Rumpf');
  Assert.AreEqual(cSymbol, FProject.SymbolAt('Listen', 'T;'#10'begin'#10'  mAlt'), 'lokale Variable');
end;

procedure TScipTypeParametersTests.TypeParameterOfMethod;
const
  cSymbol = 'Listen/TListe#Wandle().[U]';
begin
  Assert.AreEqual('D ' + cSymbol, FProject.SymbolAt('Listen', 'U>(', 1));
  Assert.AreEqual(cSymbol, FProject.SymbolAt('Listen', 'U;', 1), 'Ergebnis in der Klasse');
  Assert.AreEqual(cSymbol, FProject.SymbolAt('Listen', 'U>(', 2), 'Rumpfkopf');
  Assert.AreEqual(cSymbol, FProject.SymbolAt('Listen', 'U;', 2), 'Ergebnis im Rumpf');
  Assert.AreEqual(cSymbol, FProject.SymbolAt('Listen', 'U);'), 'Default(U)');
end;

procedure TScipTypeParametersTests.MethodHidesTypeParameterOfType;
const
  cSymbol = 'Listen/TListe#Eigen().[T]';
begin
  Assert.AreEqual('D ' + cSymbol, FProject.SymbolAt('Listen', 'T>(const B', 1));
  Assert.AreEqual(cSymbol, FProject.SymbolAt('Listen', 'T>(const B', 2));
  Assert.AreEqual(cSymbol, FProject.SymbolAt('Listen', 'T;'#10'begin'#10'  mNeu'));
  Assert.AreEqual('Listen/TListe#[T]', FProject.SymbolAt('Listen', 'T>.Eigen'), 'Typ im Rumpfkopf');
end;

procedure TScipTypeParametersTests.LocalVariableHidesTypeParameter;
var
  mSymbol: string;
begin
  mSymbol := FProject.SymbolAt('Listen', 'T := 1');
  Assert.StartsWith('local ', mSymbol);
  Assert.AreEqual('D ' + mSymbol, FProject.SymbolAt('Listen', 'T: Integer'));
end;

procedure TScipTypeParametersTests.SeveralTypeParameters;
begin
  Assert.AreEqual('D Listen/TPaar#[K]', FProject.SymbolAt('Listen', 'K, V'));
  Assert.AreEqual('D Listen/TPaar#[V]', FProject.SymbolAt('Listen', 'V> = record'));
  Assert.AreEqual('Listen/TPaar#[K]', FProject.SymbolAt('Listen', 'K;'));
  Assert.AreEqual('Listen/TPaar#[V]', FProject.SymbolAt('Listen', 'V;'));
end;

procedure TScipTypeParametersTests.InformationNamesConstraint;
begin
  Assert.AreEqual(58, FProject.Information('Listen', 'Listen/TListe#[T]').Kind);
  Assert.AreEqual('T', FProject.Information('Listen', 'Listen/TListe#[T]').DisplayName);
  Assert.AreEqual('```pascal'#10'TListe<T: class, constructor>'#10'```',
    FProject.Information('Listen', 'Listen/TListe#[T]').Documentation[0]);
  Assert.AreEqual('```pascal'#10'TPaar<K, V>'#10'```',
    FProject.Information('Listen', 'Listen/TPaar#[V]').Documentation[0]);
end;

procedure TScipTypeParametersTests.OverloadsOwnTheirTypeParameters;
const
  cZahl = 'Wandler/TWandler#Wandle(Integer).[T]';
  cText = 'Wandler/TWandler#Wandle(string).[T]';
begin
  FProject.AddUnit('Wandler', 'unit Wandler;'#10'interface'#10'type'#10 +
    '  TWandler = class'#10 +
    '    function Wandle<T>(A: Integer): T; overload;'#10 +
    '    function Wandle<T>(const A: string): T; overload;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'function TWandler.Wandle<T>(A: Integer): T;'#10'begin'#10'end;'#10 +
    'function TWandler.Wandle<T>(const A: string): T;'#10'begin'#10'end;'#10 +
    'end.');
  Assert.AreEqual('D ' + cZahl, FProject.SymbolAt('Wandler', 'T>(A', 1));
  Assert.AreEqual(cZahl, FProject.SymbolAt('Wandler', 'T>(A', 2), 'Rumpf');
  Assert.AreEqual('D ' + cText, FProject.SymbolAt('Wandler', 'T>(const', 1));
  Assert.AreEqual(cText, FProject.SymbolAt('Wandler', 'T;'#10'begin'#10'end;'#10'end.'), 'Ergebnis im Rumpf');
end;

initialization
  TDUnitX.RegisterTestFixture(TScipTypeParametersTests);

end.
