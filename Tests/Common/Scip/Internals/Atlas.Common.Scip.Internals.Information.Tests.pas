unit Atlas.Common.Scip.Internals.Information.Tests;

// Tests der Symbolinformationen im SCIP-Export (#3959): Überschreibende und umsetzende Methoden verweisen auf die
// überschriebene Methode (Umsetzung und Verwendung), Typen nur als Umsetzung auf Vorfahr und Interfaces.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.Scip;

type
  [TestFixture]
  TScipInformationTests = class
  private
    FProject: TScipTestProject;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>override: jede überschriebene Methode als Umsetzung und Verwendung.</summary>
    [Test]
    procedure OverrideRefersToOverridden;
    /// <summary>Methode eines Interfaces: Beziehung zur Methode des Interfaces.</summary>
    [Test]
    procedure MethodRefersToInterfaceMethod;
    /// <summary>Typ: Vorfahr und Interfaces nur als Umsetzung; generischer Vorfahr ohne Typargumente.</summary>
    [Test]
    procedure TypeRefersToAncestors;
    /// <summary>Vorfahr mit gleichem Namen in zwei Units: der aus den uses-Listen.</summary>
    [Test]
    procedure AncestorFollowsUses;
    /// <summary>Überschriebene Methode einer Bibliothek: externes Symbol, auch ohne eigenes Vorkommen.</summary>
    [Test]
    procedure OverriddenLibraryMethodIsExternal;
    /// <summary>Methoden ohne überschriebene haben keine Beziehung.</summary>
    [Test]
    procedure OtherMethodsHaveNoRelations;
    /// <summary>IRepo und IRepo&lt;T&gt; teilen ein Symbol: eine Beziehung, keine zu sich selbst.</summary>
    [Test]
    procedure SharedSymbolIsOneRelation;
  end;

implementation

const
  cBasis =
    'unit Basis;'#10'interface'#10'type'#10 +
    '  TWurzel = class'#10 +
    '    procedure Zeige; virtual;'#10 +
    '  end;'#10 +
    'implementation'#10'end.';
  cAnders =
    'unit Anders;'#10'interface'#10'type'#10 +
    '  TGrund = class'#10 +
    '  end;'#10 +
    'implementation'#10'end.';
  cFormen =
    'unit Formen;'#10'interface'#10'uses Basis;'#10'type'#10 +
    '  IFlaeche = interface'#10 +
    '    function Inhalt: Integer;'#10 +
    '  end;'#10 +
    '  TGrund = class(TWurzel)'#10 +
    '    procedure Lauf; virtual;'#10 +
    '    procedure Frei;'#10 +
    '  end;'#10 +
    '  TListe<T> = class(TGrund)'#10 +
    '  end;'#10 +
    'implementation'#10'end.';
  cKreise =
    'unit Kreise;'#10'interface'#10'uses Formen;'#10'type'#10 +
    '  TKreis = class(TGrund, IFlaeche)'#10 +
    '    procedure Lauf; override;'#10 +
    '    procedure Zeige; override;'#10 +
    '    function Inhalt: Integer;'#10 +
    '  end;'#10 +
    '  TKugel = class(TKreis)'#10 +
    '    procedure Lauf; override;'#10 +
    '  end;'#10 +
    '  TKugeln = class(TListe<TKugel>)'#10 +
    '  end;'#10 +
    'implementation'#10'end.';

procedure TScipInformationTests.Setup;
begin
  FProject := TScipTestProject.Create;
  FProject.AddUnit('Anders', cAnders);
  FProject.AddLibrary('Basis', cBasis);
  FProject.AddUnit('Formen', cFormen);
  FProject.AddUnit('Kreise', cKreise);
end;

procedure TScipInformationTests.TearDown;
begin
  FProject.Free;
  FProject := nil;
end;

procedure TScipInformationTests.OverrideRefersToOverridden;
begin
  Assert.AreEqual('RI Formen/TGrund#Lauf().', FProject.Relations('Kreise', 'Kreise/TKreis#Lauf().'));
  Assert.AreEqual('RI Kreise/TKreis#Lauf().|RI Formen/TGrund#Lauf().',
    FProject.Relations('Kreise', 'Kreise/TKugel#Lauf().'));
end;

procedure TScipInformationTests.MethodRefersToInterfaceMethod;
begin
  Assert.AreEqual('RI Formen/IFlaeche#Inhalt().', FProject.Relations('Kreise', 'Kreise/TKreis#Inhalt().'));
end;

procedure TScipInformationTests.TypeRefersToAncestors;
begin
  Assert.AreEqual('I Formen/TGrund#|I Formen/IFlaeche#', FProject.Relations('Kreise', 'Kreise/TKreis#'));
  Assert.AreEqual('I Formen/TListe#', FProject.Relations('Kreise', 'Kreise/TKugeln#'));
end;

procedure TScipInformationTests.AncestorFollowsUses;
begin
  Assert.AreEqual('I Formen/TGrund#', FProject.Relations('Formen', 'Formen/TListe#'));
  Assert.AreEqual('I Basis/TWurzel#', FProject.Relations('Formen', 'Formen/TGrund#'));
end;

procedure TScipInformationTests.OverriddenLibraryMethodIsExternal;
begin
  Assert.AreEqual('RI Basis/TWurzel#Zeige().', FProject.Relations('Kreise', 'Kreise/TKreis#Zeige().'));
  Assert.AreEqual('Basis/|Basis/TWurzel#|Basis/TWurzel#Zeige().|', FProject.Externals);
end;

procedure TScipInformationTests.OtherMethodsHaveNoRelations;
begin
  Assert.AreEqual('', FProject.Relations('Formen', 'Formen/TGrund#Lauf().'));
  Assert.AreEqual('', FProject.Relations('Formen', 'Formen/TGrund#Frei().'));
end;

procedure TScipInformationTests.SharedSymbolIsOneRelation;
begin
  FProject.AddUnit('Lager', 'unit Lager;'#10'interface'#10'type'#10 +
    '  IRepo = interface'#10'  end;'#10 +
    '  IRepo<T> = interface'#10'  end;'#10 +
    '  TRepo = class(TObject, IRepo, IRepo<Integer>)'#10'  end;'#10 +
    '  TStapel = class'#10'  end;'#10 +
    '  TStapel<T> = class(TStapel, IRepo)'#10'  end;'#10 +
    'implementation'#10'end.');
  Assert.AreEqual('I Lager/IRepo#', FProject.Relations('Lager', 'Lager/TRepo#'));
  Assert.AreEqual('', FProject.Relations('Lager', 'Lager/TStapel#'));
end;

initialization
  TDUnitX.RegisterTestFixture(TScipInformationTests);

end.
