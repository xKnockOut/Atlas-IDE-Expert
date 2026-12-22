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
  /// <summary>Baut die Prüfung je Stand.</summary>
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
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.StringLiterals,
  Atlas.Common.Semantics.UnresolvedNames,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Chars,
  Atlas.Text.Lines,
  Atlas.Text.Names;

type
{$SCOPEDENUMS ON}
  /// <summary>Meldungen der Namensprüfung.</summary>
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
  /// <summary>So viele Namen je Befund nennt die Prüfung höchstens für die Suche nach dem Commit (je Name ein bis
  /// zwei Aufrufe von git log).</summary>
  cMaxRelated = 6;

/// <summary>cCompilerRules als dynamisches Array für IMcpTextChecks.CheckOver.</summary>
function CompilerRules: TArray<string>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(cCompilerRules));
  for mIndex := 0 to High(cCompilerRules) do
  begin
    Result[mIndex] := cCompilerRules[mIndex];
  end;
end;

/// <summary>Bezeichner, der in ALine hinter AOffset Zeichen beginnt; '' ohne.</summary>
function NameAt(const ALine: string; AOffset: Integer): string;
begin
  Result := Copy(ALine, AOffset + 1, TTextChars.IdentEnd(ALine, AOffset + 1) - AOffset - 1);
end;

/// <summary>Alle Bezeichner in AText in ihrer Reihenfolge.</summary>
function NamesIn(const AText: string): TArray<string>;
var
  mIndex: Integer;
  mName: string;
begin
  Result := nil;
  mIndex := 1;
  while mIndex <= Length(AText) do
  begin
    mName := NameAt(AText, mIndex - 1);
    if (mName <> '') and TTextChars.IsIdentStart(mName[1]) then
    begin
      Result := Result + [mName];
    end;
    Inc(mIndex, Length(mName) + 1);
  end;
end;

/// <summary>Deklariert eine der Units AUnits im Index AState ein Symbol AName?</summary>
function DeclaredIn(const AState: ISymbolIndex; const AUnits: TArray<TMcpMergeRiskUnit>;
  const AName: string): Boolean;
var
  mLocation: TSymbolLocation;
  mUnit: TMcpMergeRiskUnit;
begin
  for mLocation in AState.FindSymbols(AName) do
  begin
    for mUnit in AUnits do
    begin
      if SameText(mUnit.FileName, mLocation.FileName) then
      begin
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

/// <summary>Namen, deren Änderung den Treffer AFinding in AUnit ausgelöst haben kann: aus seiner Stelle, seiner Meldung
/// (Typen) und seinen Zeilen, soweit eine der Units AUnits sie deklariert; höchstens cMaxRelated.</summary>
function RelatedNames(const AState: ISymbolIndex; const AUnits: TArray<TMcpMergeRiskUnit>;
  const AUnit: TMcpMergeRiskUnit; const AFinding: TRuleFinding): TArray<string>;
var
  mLines: TTextRange;
  mName: string;
begin
  Result := nil;
  mLines := TTextRange.Create(AFinding.Range.StartPos.Line, 0, AFinding.Range.EndPos.Line, MaxInt);
  for mName in NamesIn(TStringLiterals.TextOf(AUnit.Text, AFinding.Range)) + NamesIn(AFinding.Message) +
    NamesIn(TStringLiterals.TextOf(AUnit.Text, mLines)) do
  begin
    if (Length(Result) < cMaxRelated) and not MatchText(mName, Result) and DeclaredIn(AState, AUnits, mName) then
    begin
      Result := Result + [mName];
    end;
  end;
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

/// <summary>Befund zu einem nicht auflösbaren Namen in AUnit.</summary>
function FindingOf(const AUnit: TMcpMergeRiskUnit; const AName: TUnresolvedName): TMcpMergeRiskFinding;
begin
  Result := Default(TMcpMergeRiskFinding);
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

/// <summary>Befund zu einem Treffer der Compiler-Regeln in AUnit; Name ist der Bezeichner an seiner Stelle.</summary>
function RuleFindingOf(const AUnit: TMcpMergeRiskUnit; const AFinding: TRuleFinding): TMcpMergeRiskFinding;
begin
  Result := Default(TMcpMergeRiskFinding);
  Result.Path := AUnit.Path;
  Result.Line := AFinding.Range.StartPos.Line + 1;
  Result.Rule := AFinding.RuleId;
  Result.Name := NameAt(TTextLines.LineAt(TTextLines.SplitLines(AUnit.Text), AFinding.Range.StartPos.Line),
    AFinding.Range.StartPos.Character);
  Result.Message := AFinding.Message;
end;

/// <summary>Treffer der Compiler-Regeln in AUnit, einer der Units AUnits, über den Index des Stands AState; leer ohne
/// AScope.Checks.</summary>
function RuleFindings(const AScope: TMcpRuleScope; const AState: ISymbolIndex;
  const AUnits: TArray<TMcpMergeRiskUnit>; const AUnit: TMcpMergeRiskUnit): TArray<TMcpMergeRiskFinding>;
var
  mFinding: TRuleFinding;
  mResult: TMcpMergeRiskFinding;
begin
  Result := nil;
  if AScope.Checks = nil then
  begin
    Exit;
  end;
  for mFinding in AScope.Checks.CheckOver(AState, CompilerRules, AUnit.FileName,
    TTextNames.RelativeTo(AScope.Root, AUnit.FileName), AUnit.Text, AScope.Settings) do
  begin
    // Syntaxfehler und Sprachmerkmale meldet CheckOver auch bei einer Auswahl der Regeln.
    if MatchText(mFinding.RuleId, cCompilerRules) then
    begin
      mResult := RuleFindingOf(AUnit, mFinding);
      mResult.Related := RelatedNames(AState, AUnits, AUnit, mFinding);
      Result := Result + [mResult];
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
      Result := Result + RuleFindings(AScope, mState, AUnits, mUnit);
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
