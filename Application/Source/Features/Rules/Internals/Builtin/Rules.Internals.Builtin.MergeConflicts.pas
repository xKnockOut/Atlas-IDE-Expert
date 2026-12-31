/// <summary>Regel merge-conflict-marker: ungelöste Merge-Konflikte von Git und SVN.</summary>
/// <remarks>
/// Regel merge-conflict-marker (#1892): je Konfliktblock ein Fehler über den ganzen Block mit drei gleichwertigen
/// Korrekturen (eigene, andere oder beide Fassungen), je einzelner Marke ohne vollständigen Block ein Fehler ohne
/// Korrektur. Liest nur den Text und gilt deshalb auch für Dateien ohne Syntaxbaum (.dfm, .fmx, .inc, .dproj,
/// .groupproj). Folgefehler im Block entfernt Rules.Internals.Conflicts.</remarks>
unit Rules.Internals.Builtin.MergeConflicts;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry;

type
  /// <summary>Meldet ungelöste Merge-Konflikte.</summary>
  TMergeConflictMarkerRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Meldet die Regel in ARegistry an.</summary>
procedure RegisterMergeConflictRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  Atlas.Text.Lines,
  Atlas.Common.Documents.Contract,
  Atlas.Text.ConflictMarkers.Contract,
  Atlas.Text.ConflictMarkers,
  Atlas.Common.Documents.ConflictRanges,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Localization.Texts,
  Rules.Internals.Conflicts,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Regel in beiden Sprachen.</summary>
  TMergeConflictText = (Title, TakeMine, TakeTheirs, TakeBoth, LabelSuffix, Stray);

const
  cTexts: array[TMergeConflictText] of TAtlasText = (
    (De: 'Ungelöster Merge-Konflikt'; En: 'Unresolved merge conflict'),
    (De: 'Meine Fassung nehmen'; En: 'Take my version'),
    (De: 'Andere Fassung nehmen'; En: 'Take the other version'),
    (De: 'Beide Fassungen nehmen'; En: 'Take both versions'),
    (De: ' ("%s")'; En: ' ("%s")'),
    (De: 'Einzelne Konfliktmarke ohne vollständigen Block; von Hand auflösen';
      En: 'Single conflict marker without a complete block; resolve it by hand'));

/// <summary>Korrektur, die ABlock nach AChoice auflöst; der Titel nennt die Bezeichnung ALabel der Seite;
/// ALineCount ist die Zahl der Zeilen im Text. Eine von mehreren gleichwertigen und nie sicher: Welche Fassung gilt,
/// weiß nur der Benutzer.</summary>
function FixFor(const ABlock: TConflictBlock; AChoice: TConflictChoice; ATitle: TMergeConflictText;
  const ALabel: string; ALineCount: Integer): TRuleFix;
var
  mTitle: string;
begin
  mTitle := cTexts[ATitle].Text;
  if ALabel <> '' then
  begin
    mTitle := mTitle + cTexts[TMergeConflictText.LabelSuffix].Fmt([ALabel]);
  end;
  Result := TRuleFix.Create(mTitle, TConflictRanges.EditsFor(ABlock, AChoice, ALineCount));
  Result.Alternative := True;
end;

{ TMergeConflictMarkerRule }

function TMergeConflictMarkerRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cMergeConflictRuleId, TRuleSeverity.Error, cTexts[TMergeConflictText.Title].Text);
end;

procedure TMergeConflictMarkerRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mBlock: TConflictBlock;
  mLines: TArray<string>;
  mLine: Integer;
begin
  if not TConflictMarkers.HasMarkers(AContext.Text) then
  begin
    Exit;
  end;
  mLines := TTextLines.SplitLines(AContext.Text);
  for mBlock in TConflictMarkers.Find(AContext.Text) do
  begin
    AReport.Add(TConflictRanges.RangeOf(mBlock), TConflictRanges.Describe(mBlock),
      [FixFor(mBlock, TConflictChoice.Mine, TMergeConflictText.TakeMine, mBlock.MineLabel, Length(mLines)),
      FixFor(mBlock, TConflictChoice.Theirs, TMergeConflictText.TakeTheirs, mBlock.TheirsLabel, Length(mLines)),
      FixFor(mBlock, TConflictChoice.Both, TMergeConflictText.TakeBoth, '', Length(mLines))]);
  end;
  for mLine in TConflictMarkers.StrayLines(AContext.Text) do
  begin
    AReport.Add(TTextRange.Create(mLine, 0, mLine, Length(TrimRight(mLines[mLine]))),
      cTexts[TMergeConflictText.Stray].Text);
  end;
end;

procedure RegisterMergeConflictRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TMergeConflictMarkerRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.MergeConflicts', cTexts);

end.
