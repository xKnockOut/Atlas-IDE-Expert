/// <summary>Assistent „Eigene Prüfregel“: neue Schicht in forbidden-uses anlegen und den Regel-Editor öffnen.</summary>
/// <remarks>
/// Assistent „Eigene Prüfregel“ (#1821) in Datei › Neu › Weitere und in der Palette: hängt an forbidden-uses der
/// Projektdatei eine neue Schicht für den Namensraum der Unit im Editor an (Atlas.IDE.Rules.CustomRule.Internals.Layer)
/// und öffnet danach den Regel-Editor bei der Regel. Projektdatei, Unit im Editor, Schreiben, Regel-Editor und Meldung
/// reicht die Shell des Moduls als TAtlasCustomRuleServices herein.</remarks>
unit Atlas.IDE.Rules.CustomRule.Providers.Command;

interface

uses
  Atlas.IDE.Rules.CustomRule.Contract;

type
  TAtlasCustomRuleCommand = class(TInterfacedObject, IAtlasCustomRuleCommand)
  public
    /// <inheritdoc/>
    procedure Run(const AServices: TAtlasCustomRuleServices);
    /// <inheritdoc/>
    function NamespaceOf(const AUnitName: string): string;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Rules.CustomRule.Internals.Layer,
  Atlas.IDE.Rules.CustomRule.Internals.Texts;

procedure TAtlasCustomRuleCommand.Run(const AServices: TAtlasCustomRuleServices);
var
  mFile, mFrom, mPath, mJson: string;
begin
  mFile := AServices.SettingsFile();
  if mFile = '' then
  begin
    AServices.Message(TAtlasRulesCustomStrings.Text(TAtlasRulesCustomTextId.RulesGalleryNoProject));
    Exit;
  end;
  mFrom := TAtlasCustomLayer.LayerFrom(AServices.ActiveUnit());
  TAtlasCustomLayer.NewLayer(AServices.ProjectRules(), mFrom, mPath, mJson);
  if not AServices.Write(mPath, mJson) then
  begin
    AServices.Message(TAtlasRulesCustomStrings.Fmt(TAtlasRulesCustomTextId.RulesGalleryFailed,
      [ExtractFileName(mFile)]));
    Exit;
  end;
  AServices.Message(TAtlasRulesCustomStrings.Fmt(TAtlasRulesCustomTextId.RulesGalleryAdded,
    [mFrom, ExtractFileName(mFile)]));
  AServices.ShowRule(TAtlasCustomLayer.cRuleId);
end;

function TAtlasCustomRuleCommand.NamespaceOf(const AUnitName: string): string;
begin
  Result := TAtlasCustomLayer.LayerFrom(AUnitName);
end;

end.
