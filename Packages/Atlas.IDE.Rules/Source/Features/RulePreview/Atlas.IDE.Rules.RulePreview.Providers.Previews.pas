/// <summary>IAtlasRulePreviews über den Lauf und den Ablauf der Regel-Vorschau „Folgen prüfen“.</summary>
/// <remarks>
/// Probeläufe einer Regel (#2602, #2609): der Lauf in Scheiben über den Server
/// (Atlas.IDE.Rules.RulePreview.Internals.Run) und der Ablauf mit Dialog und Wahl
/// (Atlas.IDE.Rules.RulePreview.Internals.Review). Server, Dialog und Sprung in den Editor reicht die Shell des Moduls
/// herein.</remarks>
unit Atlas.IDE.Rules.RulePreview.Providers.Previews;

interface

uses
  System.SysUtils,
  Atlas.IDE.Rules.RulePreview.Contract;

type
  /// <summary>Probeläufe einer Regel.</summary>
  TAtlasRulePreviews = class(TInterfacedObject, IAtlasRulePreviews)
  public
    /// <inheritdoc/>
    function NewRun(const ARule, AProjectFile, AEntryJson: string; const AAsk: TAtlasRulePreviewAsk;
      const AOpen: TAtlasRulePreviewOpen): IAtlasRulePreviewRun;
    /// <inheritdoc/>
    procedure Review(const AServices: TAtlasRulePreviewServices; const ARule, AEntryJson: string;
      const AEnable: TProc);
  end;

implementation

uses
  Atlas.IDE.Rules.RulePreview.Internals.Review,
  Atlas.IDE.Rules.RulePreview.Internals.Run;

{ TAtlasRulePreviews }

function TAtlasRulePreviews.NewRun(const ARule, AProjectFile, AEntryJson: string; const AAsk: TAtlasRulePreviewAsk;
  const AOpen: TAtlasRulePreviewOpen): IAtlasRulePreviewRun;
begin
  Result := TAtlasRulePreviewRun.Create(ARule, AProjectFile, AEntryJson, AAsk, AOpen);
end;

procedure TAtlasRulePreviews.Review(const AServices: TAtlasRulePreviewServices; const ARule, AEntryJson: string;
  const AEnable: TProc);
begin
  TAtlasRulePreviewReview.Execute(AServices, ARule, AEntryJson, AEnable);
end;

end.
