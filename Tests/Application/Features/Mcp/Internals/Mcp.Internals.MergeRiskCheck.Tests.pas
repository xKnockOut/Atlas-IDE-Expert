unit Mcp.Internals.MergeRiskCheck.Tests;

// Tests der Prüfung je Stand für get_merge_risks (#3637): die Units eines Stands liegen als Überlagerung über dem
// Index (der Index bleibt unverändert); nicht auflösbare Namen werden zu Befunden mit Pfad und Zeile; ohne die Unit
// System im Index ist die Prüfung nicht aussagekräftig. Im Stand fehlende Units kennt die Prüfung auch dann nicht, wenn
// sie im Index stehen; ihre Nutzer sind Befunde.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpMergeRiskCheckTests = class
  public
    /// <summary>Umbenannte Routine im Stand: der Aufruf in der anderen Unit ist ein Befund.</summary>
    [Test]
    procedure ReportsNameMissingInThisState;
    /// <summary>Passende Units: kein Befund, obwohl der Index noch den alten Stand kennt.</summary>
    [Test]
    procedure UsesTheUnitsOfTheStateInsteadOfTheIndex;
    /// <summary>Entferntes Feld eines bekannten Typs: das Lesen ist ein Befund.</summary>
    [Test]
    procedure ReportsRemovedField;
    /// <summary>Im Stand gelöschte Unit, die der Index noch kennt: Der uses-Eintrag ist ein Befund mit Zeile, die
    /// fehlende Unit selbst wird nicht geprüft, die Namen aus ihr sind keine weiteren Befunde.</summary>
    [Test]
    procedure ReportsUsesOfMissingUnit;
    /// <summary>Kennt der Stand die Unit unter demselben Namen an anderer Stelle, ist der uses-Eintrag kein Befund.
    /// </summary>
    [Test]
    procedure MovedUnitIsNoFinding;
    /// <summary>Symbole aus einer {$I}-Datei gelten auch für die Units eines Stands: Was sie freigeben, ist
    /// deklariert.</summary>
    [Test]
    procedure KnowsSymbolsOfIncludeFiles;
    [Test]
    procedure LeavesIndexUnchanged;
    /// <summary>Ohne System im Index: False, keine Befunde.</summary>
    [Test]
    procedure WithoutSystemIsUnavailable;
    /// <summary>Treffer der Compiler-Regeln (Aufrufe, Typen, Signaturen) werden zu Befunden mit Zeile und Name;
    /// andere Regeln und unresolved-identifier (schon über die Namensprüfung) nicht.</summary>
    [Test]
    procedure ReportsCompilerRuleFindings;
    /// <summary>Ein Treffer einer Regel nennt für die Suche nach dem Commit zuerst die Namen der Stelle, dann die
    /// der Meldung und der Zeile, nur soweit die Units des Stands sie deklarieren (nicht B, Integer).</summary>
    [Test]
    procedure NamesRelatedDeclarationsOfTheState;
    /// <summary>Nur die Compiler-Regeln prüfen, gegen die Kopie des Index mit den Units des Stands und mit dem Pfad
    /// relativ zum Arbeitsordner.</summary>
    [Test]
    procedure ChecksRulesOverStateIndex;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.Contract,
  Atlas.Tests.Files,
  Mcp.Internals.CodeTools,
  Mcp.Internals.RuleScope,
  Mcp.Contract.TextChecks,
  Mcp.Contract.MergeRisks,
  Mcp.Internals.MergeRiskCheck;

type
  /// <summary>Prüfregeln, die für Nutzer.pas feste Treffer melden und sich Index und Pfad merken.</summary>
  TFakeRuleChecks = class(TInterfacedObject, IMcpTextChecks)
  public
    Index: ISymbolIndex;
    RelativePath: string;
    Rules: TArray<string>;
    /// <summary>Weitere Treffer in Nutzer.pas.</summary>
    More: TArray<TRuleFinding>;
    function Check(const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings):
      TArray<TRuleFinding>;
    function BeginProject: Integer;
    function CheckInProject(const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings):
      TArray<TRuleFinding>;
    procedure EndProject(ARun: Integer);
    function CheckOver(const AIndex: ISymbolIndex; const ARules: TArray<string>; const AFileName, ARelativePath,
      AText: string; const ASettings: TServerSettings): TArray<TRuleFinding>;
    function Actions(const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings;
      const ARange: TTextRange): TArray<TCodeAction>;
  end;

function RuleFinding(const ARuleId: string; ALine, AColumn: Integer): TRuleFinding;
begin
  Result := Default(TRuleFinding);
  Result.RuleId := ARuleId;
  Result.Range := TTextRange.Create(ALine, AColumn, ALine, AColumn + 5);
  Result.Message := 'Meldung ' + ARuleId;
end;

function TFakeRuleChecks.Check(const AFileName, ARelativePath, AText: string;
  const ASettings: TServerSettings): TArray<TRuleFinding>;
begin
  Result := nil;
end;

function TFakeRuleChecks.BeginProject: Integer;
begin
  Result := 0;
end;

function TFakeRuleChecks.CheckInProject(const AFileName, ARelativePath, AText: string;
  const ASettings: TServerSettings): TArray<TRuleFinding>;
begin
  Result := Check(AFileName, ARelativePath, AText, ASettings);
end;

procedure TFakeRuleChecks.EndProject(ARun: Integer);
begin
end;

function TFakeRuleChecks.CheckOver(const AIndex: ISymbolIndex; const ARules: TArray<string>; const AFileName,
  ARelativePath, AText: string; const ASettings: TServerSettings): TArray<TRuleFinding>;
begin
  Result := nil;
  if ARelativePath = 'Nutzer.pas' then
  begin
    Index := AIndex;
    RelativePath := ARelativePath;
    Rules := ARules;
    // Zeile 9 (ab 0: 8): "  Melde(1);".
    Result := [RuleFinding('argument-count-mismatch', 8, 2), RuleFinding('redundant-assigned-free', 8, 2),
      RuleFinding('unresolved-identifier', 8, 2)];
    Result := Result + More;
  end;
end;

function TFakeRuleChecks.Actions(const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings;
  const ARange: TTextRange): TArray<TCodeAction>;
begin
  Result := nil;
end;

const
  cSystem =
    'unit System;'#10 +
    'interface'#10 +
    'type'#10 +
    '  Integer = -2147483648..2147483647;'#10 +
    '  TObject = class'#10 +
    '    constructor Create;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'constructor TObject.Create;'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.';
  cBasis =
    'unit Basis;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TBox = class'#10 +
    '  public'#10 +
    '    Wert: Integer;'#10 +
    '  end;'#10 +
    'procedure Melde(A: Integer);'#10 +
    'implementation'#10 +
    'procedure Melde(A: Integer);'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.';
  cNutzer =
    'unit Nutzer;'#10 +
    'interface'#10 +
    'implementation'#10 +
    'uses Basis;'#10 +
    'procedure Start;'#10 +
    'var'#10 +
    '  B: TBox;'#10 +
    'begin'#10 +
    '  Melde(1);'#10 +
    '  B := TBox.Create;'#10 +
    '  Melde(B.Wert);'#10 +
    'end;'#10 +
    'end.';

function NewIndex: ISymbolIndex;
begin
  Result := TSymbolIndex.Create;
  Result.AddUnit(TIndexExtractor.ExtractText(cSystem, TTestData.Native('C:\lib\System.pas'), nil));
  Result.AddUnit(TIndexExtractor.ExtractText(cBasis, TTestData.Native('C:\repo\Basis.pas'), nil));
end;

function UnitOf(const APath, AText: string): TMcpMergeRiskUnit;
begin
  Result := Default(TMcpMergeRiskUnit);
  Result.Path := APath;
  Result.FileName := TTestData.Native('C:\repo\') + APath;
  Result.Text := AText;
end;

function CheckWith(const AIndex: ISymbolIndex; const AChecks: IMcpTextChecks;
  const AUnits: TArray<TMcpMergeRiskUnit>; out AFindings: TArray<TMcpMergeRiskFinding>): Boolean;
var
  mCode: TMcpCodeTools;
begin
  mCode := TMcpCodeTools.Create(AIndex, nil, nil);
  try
    Result := TMcpMergeRiskChecks.CheckOf(mCode, AIndex, TMcpRuleScope.Checking(AChecks, TServerSettings.Default,
      TTestData.Native('C:\repo')))(AUnits, AFindings);
  finally
    mCode.Free;
  end;
end;

function Check(const AIndex: ISymbolIndex; const AUnits: TArray<TMcpMergeRiskUnit>;
  out AFindings: TArray<TMcpMergeRiskFinding>): Boolean;
begin
  Result := CheckWith(AIndex, nil, AUnits, AFindings);
end;

procedure TMcpMergeRiskCheckTests.ReportsNameMissingInThisState;
var
  mFindings: TArray<TMcpMergeRiskFinding>;
begin
  Assert.IsTrue(Check(NewIndex, [UnitOf('Basis.pas', cBasis.Replace('Melde', 'Melden')),
    UnitOf('Nutzer.pas', cNutzer)], mFindings));
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.AreEqual('Nutzer.pas', mFindings[0].Path);
  Assert.AreEqual(9, mFindings[0].Line);
  Assert.AreEqual('unresolved-identifier', mFindings[0].Rule);
  Assert.AreEqual('Melde', mFindings[0].Name);
  Assert.Contains(mFindings[0].Message, 'Melde');
end;

/// <summary>Im Stand fehlende Unit APath.</summary>
function MissingUnit(const APath: string): TMcpMergeRiskUnit;
begin
  Result := UnitOf(APath, '');
  Result.Missing := True;
end;

procedure TMcpMergeRiskCheckTests.ReportsUsesOfMissingUnit;
var
  mFindings: TArray<TMcpMergeRiskFinding>;
begin
  Assert.IsTrue(Check(NewIndex, [MissingUnit('Basis.pas'), UnitOf('Nutzer.pas', cNutzer)], mFindings));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Nutzer.pas', mFindings[0].Path);
  Assert.AreEqual(4, mFindings[0].Line);
  Assert.AreEqual('uses-unit-not-found', mFindings[0].Rule);
  Assert.AreEqual('Basis', mFindings[0].Name);
  Assert.Contains(mFindings[0].Message, 'Basis');
end;

procedure TMcpMergeRiskCheckTests.MovedUnitIsNoFinding;
var
  mFindings: TArray<TMcpMergeRiskFinding>;
begin
  Assert.IsTrue(Check(NewIndex, [MissingUnit('Basis.pas'), UnitOf('Neu/Basis.pas', cBasis),
    UnitOf('Nutzer.pas', cNutzer)], mFindings));
  Assert.AreEqual(0, Integer(Length(mFindings)));
end;

procedure TMcpMergeRiskCheckTests.UsesTheUnitsOfTheStateInsteadOfTheIndex;
var
  mIndex: ISymbolIndex;
  mFindings: TArray<TMcpMergeRiskFinding>;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cSystem, TTestData.Native('C:\lib\System.pas'), nil));
  mIndex.AddUnit(TIndexExtractor.ExtractText(cBasis.Replace('Melde', 'Alt'),
    TTestData.Native('C:\repo\Basis.pas'), nil));
  Assert.IsTrue(Check(mIndex, [UnitOf('Basis.pas', cBasis), UnitOf('Nutzer.pas', cNutzer)], mFindings));
  Assert.AreEqual(0, Integer(Length(mFindings)));
end;

procedure TMcpMergeRiskCheckTests.ReportsRemovedField;
var
  mFindings: TArray<TMcpMergeRiskFinding>;
begin
  Assert.IsTrue(Check(NewIndex, [UnitOf('Basis.pas', cBasis.Replace('    Wert: Integer;'#10, '')),
    UnitOf('Nutzer.pas', cNutzer)], mFindings));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(11, mFindings[0].Line);
  Assert.AreEqual('Wert', mFindings[0].Name);
end;

/// <summary>Quelle, deren {$I}-Dateien alle BUNT definieren.</summary>
function ColourfulSource(const AFileName: string): TPascalSource;
begin
  Result := TPascalSource.Create(AFileName, nil,
    function(const AName, AFromFile: string; out AIncludeFile, AText: string): Boolean
    begin
      AIncludeFile := TTestData.Native('C:\repo\') + AName;
      AText := '{$DEFINE BUNT}'#10;
      Result := True;
    end);
end;

procedure TMcpMergeRiskCheckTests.KnowsSymbolsOfIncludeFiles;
var
  mCode: TMcpCodeTools;
  mIndex: ISymbolIndex;
  mFindings: TArray<TMcpMergeRiskFinding>;
begin
  mIndex := NewIndex;
  mCode := TMcpCodeTools.Create(mIndex, nil, nil);
  try
    mCode.CheckSource := ColourfulSource;
    TMcpMergeRiskChecks.CheckOf(mCode, mIndex, TMcpRuleScope.Checking(nil, TServerSettings.Default,
      TTestData.Native('C:\repo')))(
      [UnitOf('Basis.pas', cBasis.Replace('procedure Melde(A: Integer);'#10'implementation',
      '{$I Defs.inc}'#10'{$IFDEF BUNT}'#10'procedure Melde(A: Integer);'#10'{$ENDIF}'#10'implementation')),
      UnitOf('Nutzer.pas', cNutzer)], mFindings);
  finally
    mCode.Free;
  end;
  Assert.AreEqual(0, Integer(Length(mFindings)));
end;

procedure TMcpMergeRiskCheckTests.LeavesIndexUnchanged;
var
  mIndex: ISymbolIndex;
  mUnit: TUnitIndex;
  mFindings: TArray<TMcpMergeRiskFinding>;
begin
  mIndex := NewIndex;
  Check(mIndex, [UnitOf('Basis.pas', cBasis.Replace('Melde', 'Melden')), UnitOf('Nutzer.pas', cNutzer)], mFindings);
  Assert.IsTrue(mIndex.FindFile(TTestData.Native('C:\repo\Basis.pas'), mUnit));
  Assert.IsFalse(mIndex.FindFile(TTestData.Native('C:\repo\Nutzer.pas'), mUnit));
  Assert.AreEqual(2, Integer(Length(mIndex.Units)));
end;

procedure TMcpMergeRiskCheckTests.WithoutSystemIsUnavailable;
var
  mIndex: ISymbolIndex;
  mFindings: TArray<TMcpMergeRiskFinding>;
begin
  mIndex := TSymbolIndex.Create;
  Assert.IsFalse(Check(mIndex, [UnitOf('Nutzer.pas', cNutzer)], mFindings));
  Assert.AreEqual(0, Integer(Length(mFindings)));
end;

procedure TMcpMergeRiskCheckTests.ReportsCompilerRuleFindings;
var
  mChecks: IMcpTextChecks;
  mFindings: TArray<TMcpMergeRiskFinding>;
begin
  mChecks := TFakeRuleChecks.Create;
  Assert.IsTrue(CheckWith(NewIndex, mChecks, [UnitOf('Basis.pas', cBasis), UnitOf('Nutzer.pas', cNutzer)],
    mFindings));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Nutzer.pas', mFindings[0].Path);
  Assert.AreEqual(9, mFindings[0].Line);
  Assert.AreEqual('argument-count-mismatch', mFindings[0].Rule);
  Assert.AreEqual('Melde', mFindings[0].Name);
  Assert.AreEqual('Meldung argument-count-mismatch', mFindings[0].Message);
end;

procedure TMcpMergeRiskCheckTests.NamesRelatedDeclarationsOfTheState;
var
  mFake: TFakeRuleChecks;
  mChecks: IMcpTextChecks;
  mFinding: TRuleFinding;
  mFindings: TArray<TMcpMergeRiskFinding>;
begin
  mFake := TFakeRuleChecks.Create;
  mChecks := mFake;
  // Zeile 11 (ab 0: 10): "  Melde(B.Wert);", Bereich "B.Wert".
  mFinding := RuleFinding('type-mismatch', 10, 8);
  mFinding.Range := TTextRange.Create(10, 8, 10, 14);
  mFinding.Message := 'Inkompatible Typen: ''Integer'' und ''TBox''';
  mFake.More := [mFinding];
  CheckWith(NewIndex, mChecks, [UnitOf('Basis.pas', cBasis), UnitOf('Nutzer.pas', cNutzer)], mFindings);
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.AreEqual('Melde', string.Join(',', mFindings[0].Related));
  Assert.AreEqual('B', mFindings[1].Name);
  Assert.AreEqual('Wert,TBox,Melde', string.Join(',', mFindings[1].Related));
end;

procedure TMcpMergeRiskCheckTests.ChecksRulesOverStateIndex;
var
  mFake: TFakeRuleChecks;
  mChecks: IMcpTextChecks;
  mUnit: TUnitIndex;
  mFindings: TArray<TMcpMergeRiskFinding>;
begin
  mFake := TFakeRuleChecks.Create;
  mChecks := mFake;
  CheckWith(NewIndex, mChecks, [UnitOf('Basis.pas', cBasis), UnitOf('Nutzer.pas', cNutzer)], mFindings);
  Assert.AreEqual('Nutzer.pas', mFake.RelativePath);
  Assert.Contains(string.Join(',', mFake.Rules), 'type-mismatch');
  Assert.IsNotNull(mFake.Index);
  Assert.IsTrue(mFake.Index.FindFile(TTestData.Native('C:\repo\Nutzer.pas'), mUnit));
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpMergeRiskCheckTests);

end.
