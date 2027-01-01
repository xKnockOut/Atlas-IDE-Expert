/// <summary>Regeltreffer einer Zeile für die Schnellbefehle /ignore, /fix und /explain (#297, #300).</summary>
/// <remarks>Teil von Adapters.Editing.SlashHost: übersetzt die Treffer von Rules in die Typen von Editing.</remarks>
unit Adapters.Editing.SlashHost.Internals.Findings;

interface

uses
  Editing.Contract,
  Rules.Contract.Api,
  Rules.Contract.CheckContext,
  Rules.Contract.Checks;

type
  /// <summary>Dienste von Rules für die Schnellbefehle.</summary>
  TSlashHostRules = record
    /// <summary>Regeln und Einstellungen zur Datei; nil = keine Prüfregeln.</summary>
    ContextFor: TRuleContextProvider;
    Checks: IRuleChecks;
    /// <summary>Für die Erklärungen zu /explain.</summary>
    Catalog: IRuleCatalogInfo;
  end;

  /// <summary>Regeltreffer einer Zeile, ohne die Regel slash-command selbst.</summary>
  TSlashRuleFindings = record
    /// <summary>Befunde in Zeile ALine der Datei AUri in AFindings; False ohne Regelkontext.</summary>
    class function At(const ARules: TSlashHostRules; const AUri, AText: string; ALine: Integer;
      out AFindings: TArray<TSlashFinding>): Boolean; static;
    /// <summary>Kennungen der Prüfregeln, die in Zeile ALine von AText treffen (/ignore, #297), jede einmal; False
    /// ohne Regelkontext.</summary>
    class function IdsAt(const ARules: TSlashHostRules; const AUri, AText: string; ALine: Integer;
      out AIds: TArray<string>): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache;

{ TSlashRuleFindings }

class function TSlashRuleFindings.At(const ARules: TSlashHostRules; const AUri, AText: string; ALine: Integer;
  out AFindings: TArray<TSlashFinding>): Boolean;
var
  mContext: TRuleCheckContext;
  mTree: TSyntaxTree;
  mFinding: TRuleFinding;
  mItem: TSlashFinding;
  mAction: TCodeAction;
begin
  AFindings := nil;
  Result := ARules.ContextFor(AUri, mContext);
  if not Result then
  begin
    Exit;
  end;
  mTree := TSyntaxTreeCache.ParseFile(TDocumentUris.ToPath(AUri), AText, mContext.Services.SourceOf);
  try
    for mFinding in ARules.Checks.Findings(mContext, AText, TSyntaxTree.HandleOf(mTree)) do
    begin
      if (mFinding.Range.StartPos.Line <> ALine) or SameText(mFinding.RuleId, 'slash-command') then
      begin
        Continue;
      end;
      mItem := Default(TSlashFinding);
      mItem.RuleId := mFinding.RuleId;
      mItem.Message := mFinding.Message;
      // In der Sprache der Texte (#1458).
      mItem.Explanation := ARules.Catalog.Explanation(mFinding.RuleId);
      // Nur als sicher markierte Korrekturen, wie beim Speichern (#182).
      if ARules.Checks.SafeFix(mFinding, mAction) then
      begin
        mItem.SafeFix := mAction.Edits;
      end;
      AFindings := AFindings + [mItem];
    end;
  finally
    mTree.Free;
  end;
end;

class function TSlashRuleFindings.IdsAt(const ARules: TSlashHostRules; const AUri, AText: string; ALine: Integer;
  out AIds: TArray<string>): Boolean;
var
  mContext: TRuleCheckContext;
  mTree: TSyntaxTree;
  mFinding: TRuleFinding;
begin
  AIds := nil;
  Result := ARules.ContextFor(AUri, mContext);
  if not Result then
  begin
    Exit;
  end;
  mTree := TSyntaxTreeCache.ParseFile(TDocumentUris.ToPath(AUri), AText, mContext.Services.SourceOf);
  try
    for mFinding in ARules.Checks.Findings(mContext, AText, TSyntaxTree.HandleOf(mTree)) do
    begin
      if (mFinding.Range.StartPos.Line = ALine) and not SameText(mFinding.RuleId, 'slash-command') and
        not MatchText(mFinding.RuleId, AIds) then
      begin
        AIds := AIds + [mFinding.RuleId];
      end;
    end;
  finally
    mTree.Free;
  end;
end;

end.
