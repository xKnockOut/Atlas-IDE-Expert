/// <summary>Assistent „Eigene Prüfregel“: neue Schicht in forbidden-uses anlegen und den Regel-Editor öffnen.</summary>
/// <remarks>
/// Assistent „Eigene Prüfregel“ (#1821) in Datei › Neu › Weitere und in der Palette: hängt an forbidden-uses der
/// Projektdatei eine neue Schicht für den Namensraum der Unit im Editor an (Atlas.IDE.Rules.CustomRule.Layer) und
/// öffnet danach den Regel-Editor bei der Regel. Projektdatei, Unit im Editor, Schreiben, Regel-Editor und Meldung
/// reicht die Shell des Moduls als TAtlasCustomRuleServices herein.</remarks>
unit Atlas.IDE.Rules.CustomRule.Command;

interface

uses
  System.SysUtils;

type
  /// <summary>Wert APath der Projektdatei auf AJson setzen; False, wenn das nicht ging.</summary>
  TAtlasCustomRuleWrite = reference to function(const APath, AJson: string): Boolean;

  TAtlasCustomRuleServices = record
    /// <summary>Projektdatei (.atlas); '' ohne Projekt.</summary>
    SettingsFile: TFunc<string>;
    /// <summary>Wert von "rules" der Projektdatei als JSON-Text; '' ohne.</summary>
    ProjectRules: TFunc<string>;
    /// <summary>Name der Unit im Editor; '' ohne.</summary>
    ActiveUnit: TFunc<string>;
    Write: TAtlasCustomRuleWrite;
    /// <summary>Regel-Editor bei der Regel öffnen.</summary>
    ShowRule: TProc<string>;
    /// <summary>Zeile in der Meldungsansicht.</summary>
    Message: TProc<string>;
  end;

  TAtlasCustomRuleCommand = class
  public
    /// <summary>Neue Schicht in forbidden-uses der Projektdatei, dann den Regel-Editor bei der Regel öffnen.
    /// </summary>
    class procedure Run(const AServices: TAtlasCustomRuleServices); static;
  end;

implementation

uses
  Atlas.IDE.Rules.CustomRule.Layer,
  Atlas.IDE.Rules.CustomRule.Internals.Texts;

class procedure TAtlasCustomRuleCommand.Run(const AServices: TAtlasCustomRuleServices);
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

end.
