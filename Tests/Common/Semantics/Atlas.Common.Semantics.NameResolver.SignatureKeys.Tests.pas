unit Atlas.Common.Semantics.NameResolver.SignatureKeys.Tests;

// Tests von TResolverSignatureKeys (#3959): gleiche Methoden haben gleiche Schlüssel, auch über Unit-Präfixe,
// schlichte Aliasse und eingesetzte Typargumente hinweg; verschiedene Parameter ergeben verschiedene Schlüssel.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver.Core,
  Atlas.Common.Semantics.NameResolver.SignatureKeys;

type
  [TestFixture]
  TResolverSignatureKeysTests = class
  private
    FIndex: ISymbolIndex;
    FCore: TResolverCore;
    FKeys: TResolverSignatureKeys;
    FUnit: TUnitIndex;
    /// <summary>Schlüssel der Methode AMethod (Typ.Name) der Testunit mit den Bindungen ABindings.</summary>
    function KeyOf(const AMethod: string; const ABindings: TArray<string>): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Unit-Präfix und Alias eines Parametertyps ändern den Schlüssel nicht.</summary>
    [Test]
    procedure PrefixesAndAliasesAreEqual;
    /// <summary>Andere Parametertypen ergeben einen anderen Schlüssel.</summary>
    [Test]
    procedure DifferentParametersDiffer;
    /// <summary>Typparameter mit Bindung zählt als der gebundene Typ.</summary>
    [Test]
    procedure BindingsReplaceTypeParameters;
    /// <summary>Bindungen verlieren Unit-Präfixe, auch die der eigenen Unit.</summary>
    [Test]
    procedure BindingsLosePrefixes;
    /// <summary>Ein geschachtelter Typ als Typargument steht in Bindungen mit seinem umgebenden Typ, im Kopf der
    /// Methode ohne: auch innerhalb von TArray&lt;…&gt; derselbe Schlüssel (#3927).</summary>
    [Test]
    procedure NestedTypesLoseTheirContainer;
    /// <summary>Umlaute gehören zum Namen, wie im Lexer: Stückliste.TTeil ist TTeil (#3927).</summary>
    [Test]
    procedure PrefixesWithUmlautAreEqual;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Semantics.NameResolver.Expressions;

const
  cUnit =
    'unit Eigen;'#10'interface'#10'type'#10 +
    '  TZahl = Integer;'#10 +
    '  TWert = class'#10 +
    '  end;'#10 +
    '  TA = class'#10 +
    '    procedure Setze(A: Integer; B: TWert);'#10 +
    '  end;'#10 +
    '  TB = class'#10 +
    '    procedure Setze(A: TZahl; B: Eigen.TWert);'#10 +
    '  end;'#10 +
    '  TC = class'#10 +
    '    procedure Setze(A: string; B: TWert);'#10 +
    '  end;'#10 +
    '  TD<T> = class'#10 +
    '    procedure Setze(A: T; B: TWert);'#10 +
    '  end;'#10 +
    '  TE<T> = class'#10 +
    '    procedure Setze(A: TArray<T>; B: T);'#10 +
    '  end;'#10 +
    '  TF = class'#10 +
    '    type TItem = record'#10 +
    '    end;'#10 +
    '    procedure Setze(A: TArray<TItem>; B: TItem);'#10 +
    '  end;'#10 +
    'implementation'#10'end.';

procedure TResolverSignatureKeysTests.Setup;
var
  mParts: TResolverParts;
begin
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnit, 'C:\P\Eigen.pas', nil));
  Assert.IsTrue(FIndex.FindUnit('Eigen', FUnit));
  FCore := TResolverCore.Create(FIndex, nil, nil);
  mParts := Default(TResolverParts);
  mParts.Place := FCore.Place;
  mParts.Units := FCore.Units;
  mParts.Lookup := FCore.Lookup;
  mParts.Typing := FCore.Typing;
  mParts.Members := FCore.Members;
  mParts.Locals := FCore.Locals;
  FKeys := TResolverSignatureKeys.Create(mParts);
end;

procedure TResolverSignatureKeysTests.TearDown;
begin
  FUnit := Default(TUnitIndex);
  FreeAndNil(FKeys);
  FreeAndNil(FCore);
  FIndex := nil;
end;

function TResolverSignatureKeysTests.KeyOf(const AMethod: string; const ABindings: TArray<string>): string;
var
  mPosition: Integer;
begin
  for mPosition in FUnit.SymbolsNamed('Setze') do
  begin
    if SameText(FUnit.Symbols[mPosition].QualifiedName, AMethod) then
    begin
      Exit(FKeys.KeyOf(FUnit.Symbols[mPosition], ABindings, FUnit));
    end;
  end;
  Assert.Fail(AMethod);
  Result := '';
end;

procedure TResolverSignatureKeysTests.PrefixesAndAliasesAreEqual;
begin
  Assert.AreEqual(KeyOf('TA.Setze', nil), KeyOf('TB.Setze', nil));
end;

procedure TResolverSignatureKeysTests.DifferentParametersDiffer;
begin
  Assert.AreNotEqual(KeyOf('TA.Setze', nil), KeyOf('TC.Setze', nil));
end;

procedure TResolverSignatureKeysTests.BindingsReplaceTypeParameters;
begin
  Assert.AreEqual(KeyOf('TA.Setze', nil), KeyOf('TD.Setze', ['T=Integer']));
  Assert.AreNotEqual(KeyOf('TA.Setze', nil), KeyOf('TD.Setze', ['T=string']));
end;

procedure TResolverSignatureKeysTests.BindingsLosePrefixes;
var
  mBindings: TArray<string>;
begin
  mBindings := FKeys.Unqualified(['T=Eigen.TWert'], 'Eigen');
  Assert.AreEqual<Integer>(1, Length(mBindings));
  Assert.AreEqual('T=TWert', mBindings[0]);
end;

procedure TResolverSignatureKeysTests.NestedTypesLoseTheirContainer;
begin
  Assert.AreEqual(KeyOf('TF.Setze', nil), KeyOf('TE.Setze', ['T=Eigen.TF.TItem']));
  Assert.AreNotEqual(KeyOf('TF.Setze', nil), KeyOf('TE.Setze', ['T=Eigen.TWert']));
end;

procedure TResolverSignatureKeysTests.PrefixesWithUmlautAreEqual;
begin
  FIndex.AddUnit(TIndexExtractor.ExtractText('unit Stückliste;'#10'interface'#10'type'#10 +
    '  TTeil = class'#10'  end;'#10'  TA = class'#10 +
    '    procedure Setze(A: Stückliste.TTeil; B: TArray<Stückliste.TTeil>);'#10'  end;'#10 +
    '  TB = class'#10'    procedure Setze(A: TTeil; B: TArray<TTeil>);'#10'  end;'#10'implementation'#10'end.',
    'C:\P\Stückliste.pas', nil));
  Assert.IsTrue(FIndex.FindUnit('Stückliste', FUnit));
  Assert.AreEqual(KeyOf('TB.Setze', nil), KeyOf('TA.Setze', nil));
  Assert.AreEqual('TArray<TTeil>', TResolverUnqualify.TypeText(FIndex, 'TArray<Stückliste.TTeil>', ''));
end;

initialization
  TDUnitX.RegisterTestFixture(TResolverSignatureKeysTests);

end.
