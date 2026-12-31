/// <summary>Regel-Vorschau „Folgen prüfen“: Verbindung zwischen dem Dialog der Einstellungsdateien und dem
/// Ablauf.</summary>
/// <remarks>
/// Regel-Vorschau „Folgen prüfen“ im Dialog der Einstellungsdateien (#2602), Verbindung zwischen dem Dialog
/// (Atlas.IDE.Rules.Shell.SettingsDialog) und dem Ablauf (Atlas.IDE.Rules.RulePreview.Providers.Previews): Die
/// Composition des Moduls setzt die Dienste beim Anmelden (Server, Meldungsansicht, Projekt, Dialog, Sprung in den
/// Editor) und nimmt sie beim Abmelden zurück. Ohne Dienste oder mit abgeschaltetem rules.preview zeigt der
/// Regel-Editor den Knopf nicht.</remarks>
unit Atlas.IDE.Rules.Shell.RulePreview;

interface

uses
  System.SysUtils,
  Atlas.IDE.Rules.RulePreview.Contract;

type
  TAtlasRulePreviewHost = class
  private class var
    FServices: TAtlasRulePreviewServices;
  public
    /// <summary>Dienste setzen; Default(TAtlasRulePreviewServices) nimmt sie zurück.</summary>
    class procedure Use(const AServices: TAtlasRulePreviewServices); static;
    /// <summary>Soll der Regel-Editor „Folgen prüfen …“ anbieten? rules.preview an und Dienste gesetzt.</summary>
    class function Available: Boolean; static;
    /// <summary>ARule mit dem Eintrag AEntryJson prüfen und im Dialog zeigen; AEnable schaltet sie im Regel-Editor
    /// ein, wenn der Dialog es verlangt.</summary>
    class procedure Review(const ARule, AEntryJson: string; const AEnable: TProc); static;
  end;

implementation

uses
  Atlas.IDE.Rules.RuleEditor.Hosting.Settings,
  Atlas.IDE.Rules.RulePreview.Providers.Previews;

{ TAtlasRulePreviewHost }

class procedure TAtlasRulePreviewHost.Use(const AServices: TAtlasRulePreviewServices);
begin
  FServices := AServices;
end;

class function TAtlasRulePreviewHost.Available: Boolean;
begin
  Result := Assigned(FServices.Show) and Assigned(FServices.Ask) and TAtlasRuleEditorSettings.Current.RulesPreview;
end;

class procedure TAtlasRulePreviewHost.Review(const ARule, AEntryJson: string; const AEnable: TProc);
var
  mPreviews: IAtlasRulePreviews;
begin
  if Available then
  begin
    mPreviews := TAtlasRulePreviews.Create;
    mPreviews.Review(FServices, ARule, AEntryJson, AEnable);
  end;
end;

end.
