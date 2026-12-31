unit Atlas.Common.Scip.Internals.Includes.Tests;

// Tests der Include-Dateien im SCIP-Export (#3959): je Datei unter der Wurzel ein Dokument mit den Definitionen aller
// einbindenden Units; Verwendungen in der Unit zeigen darauf; Dateien außerhalb der Wurzel liefern externe Symbole.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Scip.Contract,
  Atlas.Tests.Scip;

type
  [TestFixture]
  TScipIncludesTests = class
  private
    FProject: TScipTestProject;
    /// <summary>Vorkommen von ADocument in Reihenfolge, je Zeile:Spalte, D bei Definition und Symbolname, getrennt
    /// durch |.</summary>
    function Occurrences(const ADocument: TScipDocument): string;
    /// <summary>Namen der Symbolinformationen von ADocument, getrennt durch |.</summary>
    function Symbols(const ADocument: TScipDocument): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Konstanten einer Include-Datei: Dokument mit Definitionen, Signatur als Hover-Text.</summary>
    [Test]
    procedure IncludeBecomesDocument;
    /// <summary>Verwendung in der Unit zeigt auf das Symbol der Include-Datei; es ist nicht extern.</summary>
    [Test]
    procedure UsesPointToInclude;
    /// <summary>Verwendung aus einer anderen Unit zeigt auf dasselbe Symbol, gleich welches Dokument zuerst kommt.
    /// </summary>
    [Test]
    procedure OtherUnitPointsToInclude;
    /// <summary>Zwei Units binden dieselbe Datei ein: ein Dokument mit den Symbolen beider.</summary>
    [Test]
    procedure SharedIncludeHoldsSymbolsOfAllUnits;
    /// <summary>Include-Datei außerhalb der Wurzel: kein Dokument, ihre Symbole sind extern.</summary>
    [Test]
    procedure IncludeOutsideRootIsExternal;
    /// <summary>Rumpf in der Include-Datei, Deklaration in der Unit: Verwendung ohne zweite Symbolinformation.
    /// </summary>
    [Test]
    procedure BodyInIncludeIsNoDefinition;
    /// <summary>Mitglieder in der Include-Datei, Rumpf in der Unit: Definition, Information und Beziehungen stehen
    /// bei der Include-Datei, der Rumpf ist Verwendung.</summary>
    [Test]
    procedure MembersInIncludeAreDefinedThere;
    /// <summary>Dieselbe Include-Datei in zwei Klassen einer Unit: jede Verwendung beim Feld ihrer Klasse.</summary>
    [Test]
    procedure SameIncludeInTwoClasses;
  end;

implementation

uses
  System.SysUtils;

const
  cZahlen = 'cEins = 1;'#10'cZwei = 2;'#10;

procedure TScipIncludesTests.Setup;
begin
  FProject := TScipTestProject.Create;
  FProject.AddInclude(TScipTestProject.cRoot + 'Inc\Zahlen.inc', cZahlen);
  FProject.AddInclude(TScipTestProject.cLibrary + 'Fremd.inc', 'cFremd = 3;'#10);
  FProject.AddInclude(TScipTestProject.cRoot + 'Rumpf.inc', 'procedure TWerk.Lauf;'#10'begin'#10'end;'#10);
end;

procedure TScipIncludesTests.TearDown;
begin
  FProject.Free;
  FProject := nil;
end;

function TScipIncludesTests.Occurrences(const ADocument: TScipDocument): string;
var
  mOccurrence: TScipOccurrence;
begin
  Result := '';
  for mOccurrence in ADocument.Occurrences do
  begin
    if Result <> '' then
    begin
      Result := Result + '|';
    end;
    Result := Result + Format('%d:%d ', [mOccurrence.Range.StartPos.Line, mOccurrence.Range.StartPos.Character]);
    if mOccurrence.Roles = cScipRoleDefinition then
    begin
      Result := Result + 'D ';
    end;
    Result := Result + StringReplace(mOccurrence.Symbol, TScipTestProject.cPrefix, '', []);
  end;
end;

function TScipIncludesTests.Symbols(const ADocument: TScipDocument): string;
var
  mInfo: TScipSymbolInformation;
begin
  Result := '';
  for mInfo in ADocument.Symbols do
  begin
    Result := Result + StringReplace(mInfo.Symbol, TScipTestProject.cPrefix, '', []) + '|';
  end;
end;

/// <summary>Unit AName, die in ihrem interface die Konstanten aus AInclude einbindet und AUse benutzt.</summary>
function UnitWith(const AName, AInclude, AUse: string): string;
begin
  Result := 'unit ' + AName + ';'#10'interface'#10'const'#10'  {$I ' + AInclude + '}'#10'implementation'#10 +
    'procedure Lauf;'#10'var'#10'  X: Integer;'#10'begin'#10'  X := ' + AUse + ';'#10'end;'#10'end.';
end;

procedure TScipIncludesTests.IncludeBecomesDocument;
var
  mDocuments: TArray<TScipDocument>;
begin
  FProject.AddUnit('Mit', UnitWith('Mit', 'Inc\Zahlen.inc', 'cEins'));
  FProject.Externals;
  mDocuments := FProject.Export_.IncludeDocuments;
  Assert.AreEqual<Integer>(1, Length(mDocuments));
  Assert.AreEqual('Inc/Zahlen.inc', mDocuments[0].RelativePath);
  Assert.AreEqual('0:0 D Mit/cEins.|1:0 D Mit/cZwei.', Occurrences(mDocuments[0]));
  Assert.AreEqual('Mit/cEins.|Mit/cZwei.|', Symbols(mDocuments[0]));
  Assert.Contains(mDocuments[0].Symbols[0].Documentation[0], 'cEins = 1');
end;

procedure TScipIncludesTests.UsesPointToInclude;
begin
  FProject.AddUnit('Mit', UnitWith('Mit', 'Inc\Zahlen.inc', 'cEins'));
  Assert.AreEqual('Mit/cEins.', FProject.SymbolAt('Mit', 'cEins;'));
  Assert.AreEqual('', FProject.Externals, 'nichts extern');
end;

procedure TScipIncludesTests.OtherUnitPointsToInclude;
begin
  FProject.AddUnit('Mit', UnitWith('Mit', 'Inc\Zahlen.inc', 'cEins'));
  FProject.AddUnit('Andere', 'unit Andere;'#10'interface'#10'uses Mit;'#10'const'#10'  cWert = cZwei;'#10 +
    'implementation'#10'end.');
  Assert.AreEqual('Mit/cZwei.', FProject.SymbolAt('Andere', 'cZwei'));
end;

procedure TScipIncludesTests.SharedIncludeHoldsSymbolsOfAllUnits;
var
  mDocuments: TArray<TScipDocument>;
begin
  FProject.AddUnit('Zweite', UnitWith('Zweite', 'Inc\Zahlen.inc', 'cZwei'));
  FProject.AddUnit('Erste', UnitWith('Erste', 'Inc\Zahlen.inc', 'cEins'));
  FProject.Externals;
  mDocuments := FProject.Export_.IncludeDocuments;
  Assert.AreEqual<Integer>(1, Length(mDocuments));
  Assert.AreEqual('0:0 D Erste/cEins.|0:0 D Zweite/cEins.|1:0 D Erste/cZwei.|1:0 D Zweite/cZwei.',
    Occurrences(mDocuments[0]));
  Assert.AreEqual('Erste/cEins.|Erste/cZwei.|Zweite/cEins.|Zweite/cZwei.|', Symbols(mDocuments[0]));
end;

procedure TScipIncludesTests.IncludeOutsideRootIsExternal;
begin
  FProject.AddUnit('Mit', UnitWith('Mit', TScipTestProject.cLibrary + 'Fremd.inc', 'cFremd'));
  Assert.AreEqual('Mit/cFremd.|', FProject.Externals);
  Assert.AreEqual<Integer>(0, Length(FProject.Export_.IncludeDocuments));
end;

procedure TScipIncludesTests.BodyInIncludeIsNoDefinition;
var
  mDocuments: TArray<TScipDocument>;
begin
  FProject.AddUnit('Werk', 'unit Werk;'#10'interface'#10'type'#10'  TWerk = class'#10'    procedure Lauf;'#10 +
    '  end;'#10'implementation'#10'{$I Rumpf.inc}'#10'end.');
  FProject.Externals;
  mDocuments := FProject.Export_.IncludeDocuments;
  Assert.AreEqual<Integer>(1, Length(mDocuments));
  Assert.AreEqual('0:16 Werk/TWerk#Lauf().', Occurrences(mDocuments[0]));
  Assert.AreEqual('', Symbols(mDocuments[0]));
end;

procedure TScipIncludesTests.MembersInIncludeAreDefinedThere;
var
  mDocument: TScipDocument;
  mInfo: TScipSymbolInformation;
begin
  FProject.AddInclude(TScipTestProject.cRoot + 'Glieder.inc', 'procedure Lauf; override;'#10);
  FProject.AddUnit('Werk', 'unit Werk;'#10'interface'#10'type'#10'  TGrund = class'#10 +
    '    procedure Lauf; virtual;'#10'  end;'#10'  TWerk = class(TGrund)'#10'    {$I Glieder.inc}'#10'  end;'#10 +
    'implementation'#10'procedure TGrund.Lauf;'#10'begin'#10'end;'#10'procedure TWerk.Lauf;'#10'begin'#10'end;'#10 +
    'end.');
  Assert.AreEqual('Werk/TWerk#Lauf().', FProject.SymbolAt('Werk', 'Lauf;'#10'begin'#10'end;'#10'end.'), 'Rumpf');
  mDocument := FProject.Export_.IncludeDocuments[0];
  Assert.AreEqual('0:10 D Werk/TWerk#Lauf().', Occurrences(mDocument));
  Assert.AreEqual('Werk/TWerk#Lauf().|', Symbols(mDocument));
  Assert.AreEqual<Integer>(1, Length(mDocument.Symbols[0].Relationships));
  Assert.AreEqual(TScipTestProject.cPrefix + 'Werk/TGrund#Lauf().', mDocument.Symbols[0].Relationships[0].Symbol);
  for mInfo in FProject.Document('Werk').Symbols do
  begin
    Assert.AreNotEqual(mDocument.Symbols[0].Symbol, mInfo.Symbol, 'zweite Symbolinformation');
  end;
end;

procedure TScipIncludesTests.SameIncludeInTwoClasses;
var
  mDocuments: TArray<TScipDocument>;
begin
  FProject.AddInclude(TScipTestProject.cRoot + 'Feld.inc', 'FWert: Integer;'#10);
  FProject.AddUnit('Paar', 'unit Paar;'#10'interface'#10'type'#10'  TEins = class'#10'    {$I Feld.inc}'#10 +
    '    procedure Lauf;'#10'  end;'#10'  TZwei = class'#10'    {$I Feld.inc}'#10'    procedure Lauf;'#10'  end;'#10 +
    'implementation'#10'procedure TEins.Lauf;'#10'begin'#10'  FWert := 1;'#10'end;'#10'procedure TZwei.Lauf;'#10 +
    'begin'#10'  FWert := 2;'#10'end;'#10'end.');
  Assert.AreEqual('Paar/TEins#FWert.', FProject.SymbolAt('Paar', 'FWert := 1'));
  mDocuments := FProject.Export_.IncludeDocuments;
  Assert.AreEqual('0:0 D Paar/TEins#FWert.|0:0 D Paar/TZwei#FWert.', Occurrences(mDocuments[0]));
  Assert.AreEqual('Paar/TZwei#FWert.', FProject.SymbolAt('Paar', 'FWert := 2'));
end;

initialization
  TDUnitX.RegisterTestFixture(TScipIncludesTests);

end.
