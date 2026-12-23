/// <summary>Befunde in Dateien mit ungelösten Merge-Konflikten: ohne Folgefehler im Block und ohne Korrekturen, die ihn
/// anfassen.</summary>
/// <remarks>
/// Befunde in Dateien mit ungelösten Merge-Konflikten (#1892). Die Regeln sehen je Block nur die eigene Fassung; was sie
/// dort melden, ist erst nach dem Auflösen von Belang. Im Block bleiben deshalb nur merge-conflict-marker und die
/// Meldungen der Engine selbst. Befunde außerhalb bleiben, verlieren aber Korrekturen, die in den Block greifen: Sie
/// kennen die andere Fassung nicht. unused-uses und uses-only-in-implementation laufen in solchen Dateien gar nicht
/// (TRuleContext mit Meldung des Parsers): Eine Unit braucht vielleicht nur die andere Fassung.</remarks>
unit Rules.Conflicts;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.ConflictGuard,
  Atlas.Common.Findings.Contract;

const
  /// <summary>Kennung der Regel, die Konfliktblöcke meldet (Rules.Builtin.MergeConflicts).</summary>
  cMergeConflictRuleId = TConflictGuard.cResolvingRuleId;

type
  /// <summary>Filtert Befunde an ungelösten Merge-Konflikten.</summary>
  TRuleConflicts = class
  public
    /// <summary>AFindings ohne Folgefehler in den Blöcken AConflicts und ohne Korrekturen, die einen Block berühren;
    /// Befunde der Regeln AKept bleiben überall, wie sie sind. Ohne AConflicts unverändert.</summary>
    class function Filter(const AFindings: TArray<TRuleFinding>; const AConflicts: TArray<TTextRange>;
      const AKept: TArray<string>): TArray<TRuleFinding>; static;
  end;

implementation

uses
  System.StrUtils,
  System.Generics.Collections;

/// <summary>Ändert AFix die geprüfte Datei in einem der Blöcke AConflicts?</summary>
function TouchesConflict(const AFix: TRuleFix; const AConflicts: TArray<TTextRange>): Boolean;
var
  mEdit: TTextEdit;
  mConflict: TTextRange;
begin
  Result := False;
  if AFix.FileName <> '' then
  begin
    Exit;
  end;
  for mEdit in AFix.Edits do
  begin
    for mConflict in AConflicts do
    begin
      if mConflict.Touches(mEdit.Range) then
      begin
        Exit(True);
      end;
    end;
  end;
end;

/// <summary>Korrekturen aus AFixes, die keinen der Blöcke AConflicts berühren.</summary>
function FixesOutside(const AFixes: TArray<TRuleFix>; const AConflicts: TArray<TTextRange>): TArray<TRuleFix>;
var
  mFix: TRuleFix;
begin
  Result := nil;
  for mFix in AFixes do
  begin
    if not TouchesConflict(mFix, AConflicts) then
    begin
      Result := Result + [mFix];
    end;
  end;
end;

{ TRuleConflicts }

class function TRuleConflicts.Filter(const AFindings: TArray<TRuleFinding>; const AConflicts: TArray<TTextRange>;
  const AKept: TArray<string>): TArray<TRuleFinding>;
var
  mFinding, mOutside: TRuleFinding;
  mKept: TList<TRuleFinding>;
begin
  if AConflicts = nil then
  begin
    Exit(AFindings);
  end;
  mKept := TList<TRuleFinding>.Create;
  try
    for mFinding in AFindings do
    begin
      if MatchStr(mFinding.RuleId, AKept) then
      begin
        mKept.Add(mFinding);
      end
      else if not TTextRange.AnyContains(AConflicts, mFinding.Range.StartPos) then
      begin
        mOutside := mFinding;
        mOutside.Fixes := FixesOutside(mFinding.Fixes, AConflicts);
        mKept.Add(mOutside);
      end;
    end;
    Result := mKept.ToArray;
  finally
    mKept.Free;
  end;
end;

end.
