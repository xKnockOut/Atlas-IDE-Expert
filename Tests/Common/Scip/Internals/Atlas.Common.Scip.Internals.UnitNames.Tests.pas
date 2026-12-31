unit Atlas.Common.Scip.Internals.UnitNames.Tests;

// Tests der Unit-Namen im SCIP-Export (#3959): Definition im Kopf, uses-Einträge als Import, qualifizierte Zugriffe
// als ein Vorkommen über den ganzen Namen; Bibliotheks-Units und dem Index unbekannte Units sind extern.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.Scip;

type
  [TestFixture]
  TScipUnitsTests = class
  private
    FProject: TScipTestProject;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Kopf: Definition über den ganzen Namen mit Symbolinformation der Art Namespace.</summary>
    [Test]
    procedure HeaderDefinesUnit;
    /// <summary>uses-Einträge beider Listen: Rolle Import, auch bei Units, die der Index nicht kennt.</summary>
    [Test]
    procedure UsesEntriesAreImports;
    /// <summary>Unit.Name: Vorkommen der Unit vor dem Symbol, bei Namen mit Punkt nur eines.</summary>
    [Test]
    procedure QualifiedAccessNamesUnit;
    /// <summary>Zugriff über eine unbekannte Unit und über System: extern mit dem Namen wie geschrieben.</summary>
    [Test]
    procedure UnknownUnitsAreMatchedByName;
    /// <summary>Extern sind nur Units ohne Dokument.</summary>
    [Test]
    procedure OnlyUnitsWithoutDocumentAreExternal;
    /// <summary>Lokale Variable mit dem Namen einer unbekannten Unit bleibt lokal.</summary>
    [Test]
    procedure LocalVariableIsNoUnit;
    /// <summary>Parameter mit dem Namen einer eingebundenen Unit ist keine Verwendung der Unit.</summary>
    [Test]
    procedure ParameterIsNoUnit;
    /// <summary>Package: Der Kopf definiert den Namen mit package im Hover-Text; contains bindet ein.</summary>
    [Test]
    procedure PackageDefinesItsName;
  end;

implementation

uses
  Atlas.Common.Scip.Contract;

const
  cHaupt =
    'unit Haupt.Teil;'#10'interface'#10'uses Werkzeug, Basis, Fremd.Ding, Einzeln;'#10'implementation'#10 +
    'uses Firma.Kern;'#10 +
    'procedure Lauf;'#10 +
    'begin'#10 +
    '  Werkzeug.Rechne(1);'#10 +
    '  Firma.Kern.Starte;'#10 +
    '  Fremd.Ding.Mache;'#10 +
    '  System.Halt;'#10 +
    'end;'#10 +
    'procedure Lokal;'#10 +
    'var'#10 +
    '  Einzeln: TObject;'#10 +
    'begin'#10 +
    '  Einzeln.Free;'#10 +
    'end;'#10 +
    'end.';

procedure TScipUnitsTests.Setup;
begin
  FProject := TScipTestProject.Create;
  FProject.AddLibrary('Basis', 'unit Basis;'#10'interface'#10'implementation'#10'end.');
  FProject.AddUnit('Werkzeug', 'unit Werkzeug;'#10'interface'#10'procedure Rechne(A: Integer);'#10 +
    'implementation'#10'procedure Rechne(A: Integer);'#10'begin'#10'end;'#10'end.');
  FProject.AddUnit('Firma.Kern', 'unit Firma.Kern;'#10'interface'#10'procedure Starte;'#10 +
    'implementation'#10'procedure Starte;'#10'begin'#10'end;'#10'end.');
  FProject.AddUnit('Haupt.Teil', cHaupt);
end;

procedure TScipUnitsTests.TearDown;
begin
  FProject.Free;
  FProject := nil;
end;

procedure TScipUnitsTests.HeaderDefinesUnit;
var
  mInfo: TScipSymbolInformation;
begin
  Assert.AreEqual('D `Haupt.Teil`/', FProject.SymbolAt('Haupt.Teil', 'Haupt.Teil'));
  Assert.AreEqual('Haupt.Teil', FProject.TextAt('Haupt.Teil', 'Haupt.Teil'));
  Assert.AreEqual('D Werkzeug/', FProject.SymbolAt('Werkzeug', 'Werkzeug'));
  mInfo := FProject.Information('Haupt.Teil', '`Haupt.Teil`/');
  Assert.AreEqual(30, mInfo.Kind);
  Assert.AreEqual('Haupt.Teil', mInfo.DisplayName);
  Assert.AreEqual('```pascal'#10'unit Haupt.Teil;'#10'```', mInfo.Documentation[0]);
end;

procedure TScipUnitsTests.UsesEntriesAreImports;
begin
  Assert.AreEqual('I Werkzeug/', FProject.SymbolAt('Haupt.Teil', 'Werkzeug, '));
  Assert.AreEqual('I Basis/', FProject.SymbolAt('Haupt.Teil', 'Basis, '));
  Assert.AreEqual('I `Fremd.Ding`/', FProject.SymbolAt('Haupt.Teil', 'Fremd.Ding, '));
  Assert.AreEqual('Fremd.Ding', FProject.TextAt('Haupt.Teil', 'Fremd.Ding, '));
  Assert.AreEqual('', FProject.SymbolAt('Haupt.Teil', 'Ding, '), 'ein Vorkommen je Eintrag');
  Assert.AreEqual('I `Firma.Kern`/', FProject.SymbolAt('Haupt.Teil', 'Firma.Kern;'));
end;

procedure TScipUnitsTests.QualifiedAccessNamesUnit;
begin
  Assert.AreEqual('Werkzeug/', FProject.SymbolAt('Haupt.Teil', 'Werkzeug.Rechne'));
  Assert.AreEqual('Werkzeug/Rechne().', FProject.SymbolAt('Haupt.Teil', 'Rechne(1)'));
  Assert.AreEqual('`Firma.Kern`/', FProject.SymbolAt('Haupt.Teil', 'Firma.Kern.Starte'));
  Assert.AreEqual('Firma.Kern', FProject.TextAt('Haupt.Teil', 'Firma.Kern.Starte'));
  Assert.AreEqual('', FProject.SymbolAt('Haupt.Teil', 'Kern.Starte'), 'ein Vorkommen für den ganzen Namen');
  Assert.AreEqual('`Firma.Kern`/Starte().', FProject.SymbolAt('Haupt.Teil', 'Starte;'));
end;

procedure TScipUnitsTests.UnknownUnitsAreMatchedByName;
begin
  Assert.AreEqual('`Fremd.Ding`/', FProject.SymbolAt('Haupt.Teil', 'Fremd.Ding.Mache'));
  Assert.AreEqual('Fremd.Ding', FProject.TextAt('Haupt.Teil', 'Fremd.Ding.Mache'));
  Assert.AreEqual('', FProject.SymbolAt('Haupt.Teil', 'Mache;'));
  Assert.AreEqual('System/', FProject.SymbolAt('Haupt.Teil', 'System.Halt'));
end;

procedure TScipUnitsTests.OnlyUnitsWithoutDocumentAreExternal;
begin
  Assert.AreEqual('Basis/|Einzeln/|System/|`Fremd.Ding`/|', FProject.Externals);
end;

procedure TScipUnitsTests.LocalVariableIsNoUnit;
begin
  Assert.StartsWith('local ', FProject.SymbolAt('Haupt.Teil', 'Einzeln.Free'));
end;

procedure TScipUnitsTests.ParameterIsNoUnit;
begin
  FProject.AddUnit('Leser', 'unit Leser;'#10'interface'#10'uses Werkzeug;'#10'type'#10 +
    '  TRueckruf = reference to procedure(Werkzeug: Boolean);'#10 +
    '  ILeser = interface'#10'    procedure Lies(Werkzeug: Integer);'#10'  end;'#10 +
    '  TLeser = class'#10'    procedure Nimm(Werkzeug: string);'#10'  end;'#10 +
    'implementation'#10'procedure TLeser.Nimm(Werkzeug: string);'#10'begin'#10'end;'#10'end.');
  Assert.AreEqual('', FProject.SymbolAt('Leser', 'Werkzeug: Boolean'), 'Prozedurtyp');
  Assert.StartsWith('D local ', FProject.SymbolAt('Leser', 'Werkzeug: Integer'));
  Assert.AreNotEqual('Werkzeug/', FProject.SymbolAt('Leser', 'Werkzeug: string', 1));
  Assert.StartsWith('D local ', FProject.SymbolAt('Leser', 'Werkzeug: string', 2));
  Assert.AreEqual('I Werkzeug/', FProject.SymbolAt('Leser', 'Werkzeug;'));
end;

procedure TScipUnitsTests.PackageDefinesItsName;
begin
  FProject.AddUnit('Firma.Paket', 'package Firma.Paket;'#10'{$R *.res}'#10'requires'#10'  rtl;'#10'contains'#10 +
    '  Werkzeug in ''Werkzeug.pas'';'#10'end.');
  Assert.AreEqual('D `Firma.Paket`/', FProject.SymbolAt('Firma.Paket', 'Firma.Paket'));
  Assert.AreEqual('```pascal'#10'package Firma.Paket;'#10'```',
    FProject.Information('Firma.Paket', '`Firma.Paket`/').Documentation[0]);
  Assert.AreEqual('I Werkzeug/', FProject.SymbolAt('Firma.Paket', 'Werkzeug in'));
  Assert.AreEqual('', FProject.SymbolAt('Firma.Paket', 'rtl'));
end;

initialization
  TDUnitX.RegisterTestFixture(TScipUnitsTests);

end.
