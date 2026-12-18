/// <summary>Prüfung je Stand für get_merge_risks über eine Kopie des Index.</summary>
/// <remarks>
/// Prüfung je Stand für get_merge_risks (#3637): Die Units eines Stands (Branch, Ziel oder zusammengeführt) liegen als
/// Überlagerung in einer Kopie des Index (der Index selbst bleibt unverändert, wie bei check_changes), und jede Unit
/// wird gegen diese Kopie auf nicht auflösbare Namen geprüft (Regel unresolved-identifier wie bei check_code). Ohne
/// die Unit System im Index ist die Prüfung nicht aussagekräftig.</remarks>
unit Mcp.MergeRiskCheck;

interface

uses
  Atlas.Common.Index.Contract,
  Mcp.Contract.MergeRisks,
  Mcp.CodeTools;

type
  TMcpMergeRiskChecks = class
  public
    /// <summary>Prüfung über ACode und den gespeicherten Stand AIndex; ACode gehört dem Aufrufer und muss so lange
    /// leben wie die Prüfung.</summary>
    class function CheckOf(ACode: TMcpCodeTools; const AIndex: ISymbolIndex): TMcpMergeRiskCheck; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Semantics.UnresolvedNames,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  TMergeRiskCheckText = (Undeclared);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TMergeRiskCheckText] of TAtlasText = (
    (De: 'Nicht deklarierter Bezeichner: "%s"'; En: 'Undeclared identifier: "%s"'));
  cRule = 'unresolved-identifier';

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

class function TMcpMergeRiskChecks.CheckOf(ACode: TMcpCodeTools; const AIndex: ISymbolIndex): TMcpMergeRiskCheck;
begin
  Result :=
    function(const AUnits: TArray<TMcpMergeRiskUnit>; out AFindings: TArray<TMcpMergeRiskFinding>): Boolean
    var
      mTools: TMcpCodeTools;
      mUnit: TMcpMergeRiskUnit;
      mName: TUnresolvedName;
    begin
      AFindings := nil;
      Result := TUnresolvedNames.Available(AIndex);
      if not Result then
      begin
        Exit;
      end;
      mTools := ACode.OverIndex(StateIndex(ACode, AIndex, AUnits));
      try
        for mUnit in AUnits do
        begin
          for mName in mTools.UnresolvedNames(mUnit.FileName, mUnit.Text) do
          begin
            AFindings := AFindings + [FindingOf(mUnit, mName)];
          end;
        end;
      finally
        mTools.Free;
      end;
    end;
end;

initialization
  TAtlasTextTables.Add('Mcp.MergeRiskCheck', cTexts);

end.
