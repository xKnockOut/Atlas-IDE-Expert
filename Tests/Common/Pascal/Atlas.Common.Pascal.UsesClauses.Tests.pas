unit Atlas.Common.Pascal.UsesClauses.Tests;

// Tests für das Lesen von uses-, contains- und requires-Listen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TPascalUsesTests = class
  public
    [Test]
    procedure ReadsUsedUnitsOfBothSections;
    [Test]
    procedure ReadsUsedUnitsOfText;
    [Test]
    procedure ReadsOwnName;
    [Test]
    procedure ReadsReferencesWithPositions;
    [Test]
    procedure KnowsUnitsWithoutNamespace;
    /// <summary>Die Menge antwortet wie IsUsed; aufgenommene Namen, System und SysInit gehören dazu.</summary>
    [Test]
    procedure UsedUnitSetAnswersLikeIsUsed;
    [Test]
    procedure DUnitXUses_IsTestUnit;
    [Test]
    procedure PlainUnit_IsNotTestUnit;
    [Test]
    procedure TestInsightNamespace_IsTestUnit;
    [Test]
    procedure ActiveTokens_DropsTokensOfInactiveRanges;
    [Test]
    procedure ActiveTokens_WithoutRanges_KeepsAll;
    /// <summary>Von uses bis zum Semikolon beider Listen, Enden eingeschlossen; Rumpf und Kopf nicht.</summary>
    [Test]
    procedure TouchesClauseFromUsesToSemicolon;
    /// <summary>Testprogramm: program mit DUnitX in uses; eine Unit ist keins.</summary>
    [Test]
    procedure TestProgramUsesDUnitX;
    /// <summary>contains und requires leiten nur in einer Package-Datei eine Liste ein (#4632).</summary>
    [Test]
    procedure FieldNamedContainsIsNoList;
    /// <summary>Hinweisdirektiven hinter dem Unit-Namen gehören nicht zum Namen (#4632).</summary>
    [Test]
    procedure OwnNameEndsBeforeHints;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.UsesClauses;

const
  cUnitText =
    'unit Haupt;'#10 +
    'interface'#10 +
    'uses System.SysUtils, Werkzeug in ''Werkzeug.pas'';'#10 +
    'implementation'#10 +
    'uses'#10 +
    '  Classes,'#10 +
    '  Daten.Kunden;'#10 +
    'procedure Rechne;'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.';

{ TPascalUsesTests }

procedure TPascalUsesTests.TestProgramUsesDUnitX;
begin
  Assert.IsTrue(TPascalUses.IsTestProgram('program Tests;'#10'{$APPTYPE CONSOLE}'#10'uses'#10 +
    '  DUnitX.TestFramework,'#10'  DUnitX.Loggers.Console;'#10'begin'#10'end.'));
  Assert.IsFalse(TPascalUses.IsTestProgram('program App;'#10'uses'#10'  Vcl.Forms;'#10'begin'#10'end.'));
  Assert.IsFalse(TPascalUses.IsTestProgram(
    'unit X.Tests;'#10'interface'#10'uses DUnitX.TestFramework;'#10'implementation'#10'end.'), 'Unit');
end;

procedure TPascalUsesTests.TouchesClauseFromUsesToSemicolon;
var
  mTokens: TArray<TPascalToken>;

  function At(ALine, ACharacter: Integer): Boolean;
  begin
    Result := TPascalUses.TouchesClause(mTokens, TTextRange.Create(ALine, ACharacter, ALine, ACharacter));
  end;

begin
  mTokens := TPascalLexer.Tokenize(cUnitText);
  Assert.IsTrue(At(2, 0), 'uses');
  Assert.IsTrue(At(2, 49), 'direkt hinter dem Semikolon');
  Assert.IsFalse(At(2, 50), 'danach');
  Assert.IsTrue(At(5, 4), 'Classes in der implementation');
  Assert.IsTrue(At(6, 15), 'Semikolon der zweiten Liste');
  Assert.IsFalse(At(0, 3), 'Kopf');
  Assert.IsFalse(At(3, 2), 'implementation');
  Assert.IsFalse(At(8, 0), 'Rumpf');
  Assert.IsTrue(TPascalUses.TouchesClause(mTokens, TTextRange.Create(1, 0, 3, 0)), 'Auswahl über die Liste');
  Assert.IsFalse(TPascalUses.TouchesClause(TPascalLexer.Tokenize('program P;'#10'begin'#10'end.'),
    TTextRange.Create(0, 0, 2, 0)), 'ohne uses');
end;

procedure TPascalUsesTests.ReadsUsedUnitsOfBothSections;
begin
  Assert.AreEqual('System.SysUtils Werkzeug Classes Daten.Kunden',
    string.Join(' ', TPascalUses.UsedUnits(TPascalLexer.Tokenize(cUnitText))));
end;

procedure TPascalUsesTests.ReadsUsedUnitsOfText;
begin
  Assert.AreEqual('System.SysUtils Werkzeug Classes Daten.Kunden', string.Join(' ', TPascalUses.UsedUnitsOf(cUnitText)));
  Assert.AreEqual(0, Integer(Length(TPascalUses.UsedUnitsOf(''))));
end;

procedure TPascalUsesTests.ReadsOwnName;
begin
  Assert.AreEqual('Haupt', TPascalUses.OwnName(TPascalLexer.Tokenize(cUnitText)));
  Assert.AreEqual('App.Main', TPascalUses.OwnName(TPascalLexer.Tokenize('program App.Main;'#10'begin'#10'end.')));
end;

procedure TPascalUsesTests.ReadsReferencesWithPositions;
var
  mReferences: TArray<TUsesReference>;
  mName: string;
begin
  // Zeile 2: "uses A, B.C in 'b.pas';" – Position über alle Namensteile, ohne Pfad.
  mReferences := TPascalUses.References(TPascalLexer.Tokenize(
    'unit U;'#10'interface'#10'uses A, B.C in ''b.pas'';'#10'implementation'#10'end.'));
  Assert.AreEqual(2, Integer(Length(mReferences)));
  mName := mReferences[1].Name;
  Assert.AreEqual('B.C', mName);
  Assert.AreEqual(2, mReferences[1].Range.StartPos.Line);
  Assert.AreEqual(8, mReferences[1].Range.StartPos.Character);
  Assert.AreEqual(11, mReferences[1].Range.EndPos.Character);
  // Packages: requires und contains, auch wenn sie als Bezeichner gelesen werden.
  mReferences := TPascalUses.References(TPascalLexer.Tokenize(
    'package P;'#10'requires rtl;'#10'contains X in ''x.pas'', Y;'#10'end.'));
  Assert.AreEqual(3, Integer(Length(mReferences)));
  mName := mReferences[2].Name;
  Assert.AreEqual('Y', mName);
  // Art der Liste (#1109).
  Assert.AreEqual(Ord(TUsesListKind.RequiresList), Ord(mReferences[0].List));
  Assert.AreEqual(Ord(TUsesListKind.ContainsList), Ord(mReferences[1].List));
  Assert.AreEqual(Ord(TUsesListKind.ContainsList), Ord(mReferences[2].List));
  mReferences := TPascalUses.References(TPascalLexer.Tokenize(
    'unit U;'#10'interface'#10'uses A, B.C in ''b.pas'';'#10'implementation'#10'end.'));
  Assert.AreEqual(Ord(TUsesListKind.UsesList), Ord(mReferences[0].List));
  // Abschnitt je Eintrag (#268): interface bis "implementation", in Packages und Programmen nie.
  Assert.IsTrue(mReferences[0].InInterface);
  mReferences := TPascalUses.References(TPascalLexer.Tokenize(
    'unit U;'#10'interface'#10'uses A;'#10'type IX = interface end;'#10'implementation'#10'uses B;'#10'end.'));
  Assert.AreEqual(2, Integer(Length(mReferences)));
  Assert.IsTrue(mReferences[0].InInterface, 'A');
  Assert.IsFalse(mReferences[1].InInterface, 'B');
  mReferences := TPascalUses.References(TPascalLexer.Tokenize('program P;'#10'uses A;'#10'begin end.'));
  Assert.IsFalse(mReferences[0].InInterface, 'Programm');
end;

procedure TPascalUsesTests.KnowsUnitsWithoutNamespace;
begin
  Assert.IsTrue(TPascalUses.IsUsed(['SysUtils'], 'System.SysUtils', ['System', 'Vcl']));
  Assert.IsTrue(TPascalUses.IsUsed(['system.sysutils'], 'System.SysUtils', nil));
  Assert.IsFalse(TPascalUses.IsUsed(['SysUtils'], 'System.SysUtils', nil));
  Assert.IsFalse(TPascalUses.IsUsed(['Classes'], 'System.SysUtils', ['System']));
end;

procedure TPascalUsesTests.UsedUnitSetAnswersLikeIsUsed;
var
  mUsed, mNamespaces: TArray<string>;
  mName: string;
  mSet: TUsedUnitSet;
begin
  mUsed := TArray<string>.Create('sysutils', 'Vcl.Forms', 'Werkzeug');
  mNamespaces := TArray<string>.Create('System', 'Vcl');
  mSet := TUsedUnitSet.Create(mUsed, mNamespaces);
  try
    for mName in TArray<string>.Create('System.SysUtils', 'SysUtils', 'Vcl.SysUtils', 'FMX.SysUtils', 'VCL.FORMS',
      'Vcl.Vcl.Forms', 'Forms', 'System.Werkzeug', 'Haupt', '') do
    begin
      Assert.AreEqual<Boolean>(TPascalUses.IsUsed(mUsed, mName, mNamespaces), mSet.Contains(mName), mName);
    end;
    mSet.Add('Haupt');
    Assert.IsTrue(mSet.Contains('HAUPT'));
  finally
    mSet.Free;
  end;
  mSet := TUsedUnitSet.Create(nil, nil);
  try
    Assert.IsFalse(mSet.Contains('System.SysUtils'));
    Assert.IsTrue(mSet.Contains('SYSTEM') and mSet.Contains('SysInit'), 'immer eingebunden');
  finally
    mSet.Free;
  end;
end;

procedure TPascalUsesTests.DUnitXUses_IsTestUnit;
begin
  Assert.IsTrue(TPascalUses.IsTestUnit(TPascalLexer.Tokenize(
    'unit A.Tests;'#10'interface'#10'uses DUnitX.TestFramework;'#10'implementation'#10'end.')));
  Assert.IsTrue(TPascalUses.IsTestUnit(TPascalLexer.Tokenize(
    'unit A.Tests;'#10'interface'#10'implementation'#10'uses TestFramework;'#10'end.')));
end;

procedure TPascalUsesTests.PlainUnit_IsNotTestUnit;
begin
  Assert.IsFalse(TPascalUses.IsTestUnit(TPascalLexer.Tokenize(
    'unit A;'#10'interface'#10'uses System.SysUtils, MyTestFrameworkHelper;'#10'implementation'#10'end.')));
end;

procedure TPascalUsesTests.TestInsightNamespace_IsTestUnit;
begin
  Assert.IsTrue(TPascalUses.IsTestUnit(TPascalLexer.Tokenize(
    'program Tests;'#10'uses TestInsight.DUnitX;'#10'begin end.')));
end;

procedure TPascalUsesTests.ActiveTokens_DropsTokensOfInactiveRanges;
var
  mActive: TArray<TPascalToken>;
  mTokens: TArray<TPascalToken>;
  mInactive: TArray<TTextRange>;
begin
  // Zeile 1 "uses B;" ist inaktiv: Ihre Token beginnen im Bereich, das Ende ist ausgenommen.
  mTokens := TPascalLexer.Tokenize('uses A;'#10'uses B;'#10'uses C;');
  mInactive := [TTextRange.Create(1, 0, 2, 0)];
  mActive := TPascalUses.ActiveTokens(mTokens, mInactive);
  Assert.AreEqual('A C', string.Join(' ', TPascalUses.UsedUnits(mActive)));
  Assert.IsTrue(Length(mActive) < Length(mTokens), 'Token der inaktiven Zeile entfallen');
end;

procedure TPascalUsesTests.ActiveTokens_WithoutRanges_KeepsAll;
var
  mTokens: TArray<TPascalToken>;
begin
  mTokens := TPascalLexer.Tokenize('uses A;'#10'uses B;');
  Assert.AreEqual(Integer(Length(mTokens)), Integer(Length(TPascalUses.ActiveTokens(mTokens, nil))));
end;

procedure TPascalUsesTests.FieldNamedContainsIsNoList;
var
  mReference: TUsesReference;
  mNames: string;
begin
  mNames := '';
  for mReference in TPascalUses.References(TPascalLexer.Tokenize(
    'unit U;'#10'interface'#10'uses A;'#10'type'#10'  TRec = record'#10'    X: Integer;'#10 +
    '    Contains: Boolean;'#10'    Requires: TFoo;'#10'  end;'#10'implementation'#10'end.')) do
  begin
    mNames := mNames + mReference.Name + ' ';
  end;
  Assert.AreEqual('A ', mNames);
end;

procedure TPascalUsesTests.OwnNameEndsBeforeHints;
begin
  Assert.AreEqual('Foo', TPascalUses.OwnName(TPascalLexer.Tokenize('unit Foo platform;'#10'interface')));
  Assert.AreEqual('A.Foo', TPascalUses.OwnName(TPascalLexer.Tokenize('unit A.Foo deprecated ''alt'';'#10'interface')));
  Assert.AreEqual('A.Platform', TPascalUses.OwnName(TPascalLexer.Tokenize('unit A.Platform library;'#10'interface')));
end;

initialization
  TDUnitX.RegisterTestFixture(TPascalUsesTests);

end.
