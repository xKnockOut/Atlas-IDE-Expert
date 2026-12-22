/// <summary>Prüfung je Stand für get_merge_risks über eine Kopie des Index.</summary>
/// <remarks>
/// Prüfung je Stand für get_merge_risks (#3637): Die Units eines Stands (Branch, Ziel oder zusammengeführt) liegen als
/// Überlagerung in einer Kopie des Index (der Index selbst bleibt unverändert, wie bei check_changes), und jede Unit
/// wird gegen diese Kopie auf nicht auflösbare Namen geprüft (Regel unresolved-identifier wie bei check_code) und mit
/// den Compiler-Regeln für Typen, Aufrufe und Signaturen über IMcpTextChecks.CheckOver gegen dieselbe Kopie. Ohne
/// die Unit System im Index ist die Prüfung nicht aussagekräftig.</remarks>
unit Mcp.MergeRiskCheck;

interface

uses
  Atlas.Common.Index.Contract,
  Mcp.Contract,
  Mcp.Contract.MergeRisks,
  Mcp.CodeTools;

type
  TMcpMergeRiskChecks = class
  public
    /// <summary>Prüfung über ACode und den gespeicherten Stand AIndex, die Compiler-Regeln über AScope.Checks (nil =
    /// nur die Namensprüfung) mit den Einstellungen aus AScope; ACode gehört dem Aufrufer und muss so lange leben
    /// wie die Prüfung.</summary>
    class function CheckOf(ACode: TMcpCodeTools; const AIndex: ISymbolIndex; const AScope: TMcpRuleScope):
      TMcpMergeRiskCheck; static;
  end;

implementation

uses
  System.SysUtils,
  System.Character,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Semantics.UnresolvedNames,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Lines.Contract,
  Atlas.Text.Names,
  Mcp.Contract.TextChecks;

type
{$SCOPEDENUMS ON}
  TMergeRiskCheckText = (Undeclared);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TMergeRiskCheckText] of TAtlasText = (
    (De: 'Nicht deklarierter Bezeichner: "%s"'; En: 'Undeclared identifier: "%s"'));
  cRule = 'unresolved-identifier';
  /// <summary>Regeln wie Fehler des Compilers, die ein anderer Stand einer benutzten Unit auslösen kann (#3637);
  /// unresolved-identifier kommt aus der Namensprüfung.</summary>
  cCompilerRules: array[0..6] of string = ('unresolved-type', 'argument-count-mismatch', 'overload-resolution',
    'type-mismatch', 'signature-mismatch', 'declared-not-implemented', 'implemented-not-declared');

function IsCompilerRule(const ARuleId: string): Boolean;
var
  mRule: string;
begin
  for mRule in cCompilerRules do
  begin
    if mRule = ARuleId then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Bezeichner, der in AText an APosition beginnt; '' ohne.</summary>
function NameAt(const AText: string; const APosition: TTextPosition): string;
var
  mLines: TArray<string>;
  mLine: string;
  mEnd: Integer;
begin
  Result := '';
  mLines := AText.Replace(#13, '').Split([#10]);
  if (APosition.Line < 0) or (APosition.Line > High(mLines)) or (APosition.Character < 0) then
  begin
    Exit;
  end;
  mLine := mLines[APosition.Line];
  mEnd := APosition.Character + 1;
  while (mEnd <= Length(mLine)) and (mLine[mEnd].IsLetterOrDigit or (mLine[mEnd] = '_')) do
  begin
    Inc(mEnd);
  end;
  Result := Copy(mLine, APosition.Character + 1, mEnd - APosition.Character - 1);
end;

/// <summary>Steht die Unit AUnit auch im Stand (gleiche Datei oder gleicher Unit-Name)?</summary>
function Replaced(const AUnit: TUnitIndex; const AState: TArray<TUnitIndex>): Boolean;
var
  mState: TUnitIndex;
begin
  for mState in AState do
  begin
    if SameText(mState.FileName, AUnit.FileName) or SameText(mState.UnitName, AUnit.UnitName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Kopie von AIndex mit den Units des Stands statt der gespeicherten; AIndex bleibt unverändert.</summary>
function StateIndex(ACode: TMcpCodeTools; const AIndex: ISymbolIndex; const AUnits: TArray<TMcpMergeRiskUnit>):
  ISymbolIndex;
var
  mState: TArray<TUnitIndex>;
  mUnit: TUnitIndex;
  mIndex: Integer;
begin
  SetLength(mState, Length(AUnits));
  for mIndex := 0 to High(AUnits) do
  begin
    mState[mIndex] := TIndexExtractor.ExtractText(AUnits[mIndex].Text, AUnits[mIndex].FileName,
      TPascalSources.ForFile(ACode.CheckSource, AUnits[mIndex].FileName).Defines);
  end;
  Result := TSymbolIndex.Create;
  for mUnit in AIndex.Units do
  begin
    if not Replaced(mUnit, mState) then
    begin
      Result.AddUnit(mUnit);
    end;
  end;
  for mUnit in mState do
  begin
    Result.AddUnit(mUnit);
  end;
end;

function FindingOf(const AUnit: TMcpMergeRiskUnit; const AName: TUnresolvedName): TMcpMergeRiskFinding;
begin
  Result.Path := AUnit.Path;
  Result.Line := AName.Range.StartPos.Line + 1;
  Result.Rule := cRule;
  Result.Name := AName.Name;
  Result.Message := TUnresolvedNames.Describe(AName);
  if Result.Message = '' then
  begin
    Result.Message := cTexts[TMergeRiskCheckText.Undeclared].Fmt([AName.Name]);
  end;
end;

function RuleFindingOf(const AUnit: TMcpMergeRiskUnit; const AFinding: TRuleFinding): TMcpMergeRiskFinding;
begin
  Result.Path := AUnit.Path;
  Result.Line := AFinding.Range.StartPos.Line + 1;
  Result.Rule := AFinding.RuleId;
  Result.Name := NameAt(AUnit.Text, AFinding.Range.StartPos);
  Result.Message := AFinding.Message;
end;

/// <summary>Treffer der Compiler-Regeln in AUnit über den Index des Stands AState; leer ohne AScope.Checks.
/// </summary>
function RuleFindings(const AScope: TMcpRuleScope; const AState: ISymbolIndex; const AUnit: TMcpMergeRiskUnit):
  TArray<TMcpMergeRiskFinding>;
var
  mFinding: TRuleFinding;
begin
  Result := nil;
  if AScope.Checks = nil then
  begin
    Exit;
  end;
  for mFinding in AScope.Checks.CheckOver(AState, AUnit.FileName, TTextNames.RelativeTo(AScope.Root,
    AUnit.FileName), AUnit.Text, AScope.Settings) do
  begin
    if IsCompilerRule(mFinding.RuleId) then
    begin
      Result := Result + [RuleFindingOf(AUnit, mFinding)];
    end;
  end;
end;

/// <summary>Befunde aller Units des Stands AUnits über eine Kopie von AIndex.</summary>
function StateFindings(ACode: TMcpCodeTools; const AIndex: ISymbolIndex; const AScope: TMcpRuleScope;
  const AUnits: TArray<TMcpMergeRiskUnit>): TArray<TMcpMergeRiskFinding>;
var
  mState: ISymbolIndex;
  mTools: TMcpCodeTools;
  mUnit: TMcpMergeRiskUnit;
  mName: TUnresolvedName;
begin
  Result := nil;
  mState := StateIndex(ACode, AIndex, AUnits);
  mTools := ACode.OverIndex(mState);
  try
    for mUnit in AUnits do
    begin
      for mName in mTools.UnresolvedNames(mUnit.FileName, mUnit.Text) do
      begin
        Result := Result + [FindingOf(mUnit, mName)];
      end;
      Result := Result + RuleFindings(AScope, mState, mUnit);
    end;
  finally
    mTools.Free;
  end;
end;

class function TMcpMergeRiskChecks.CheckOf(ACode: TMcpCodeTools; const AIndex: ISymbolIndex;
  const AScope: TMcpRuleScope): TMcpMergeRiskCheck;
begin
  Result :=
    function(const AUnits: TArray<TMcpMergeRiskUnit>; out AFindings: TArray<TMcpMergeRiskFinding>): Boolean
    begin
      AFindings := nil;
      Result := TUnresolvedNames.Available(AIndex);
      if Result then
      begin
        AFindings := StateFindings(ACode, AIndex, AScope, AUnits);
      end;
    end;
end;

initialization
  TAtlasTextTables.Add('Mcp.MergeRiskCheck', cTexts);

end.
