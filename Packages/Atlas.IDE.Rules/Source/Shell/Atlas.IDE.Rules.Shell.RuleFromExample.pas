/// <summary>„Regel daraus …“: Verbindung zwischen den Befehlen des Moduls und dem Ablauf.</summary>
/// <remarks>
/// „Regel daraus …“ (#2609) im Kontextmenü des Editors und in der Befehlspalette, Verbindung zwischen den Befehlen des
/// Moduls (Atlas.IDE.Rules.Shell.Commands) und dem Ablauf (Atlas.IDE.Rules.RuleFromExample.Providers.Command): Die
/// Composition des Moduls setzt die Dienste beim Anmelden (Server, Editor, Projektdatei, Dialog) und nimmt sie beim
/// Abmelden zurück. Ohne Dienste oder mit abgeschaltetem rules.fromExample zeigt das Modul den Befehl nicht.</remarks>
unit Atlas.IDE.Rules.Shell.RuleFromExample;

interface

uses
  Atlas.IDE.Rules.RuleFromExample.Contract;

type
  TAtlasRuleFromExampleHost = class
  private class var
    FServices: TAtlasRuleFromExampleServices;
  public
    /// <summary>Dienste setzen; Default(TAtlasRuleFromExampleServices) nimmt sie zurück.</summary>
    class procedure Use(const AServices: TAtlasRuleFromExampleServices); static;
    /// <summary>Soll das Modul „Regel daraus …“ anbieten? rules.fromExample an und Dienste gesetzt.</summary>
    class function Available: Boolean; static;
    /// <summary>Befehl ausführen: Stelle des Cursors an den Server, Dialog, Eintragen.</summary>
    class procedure Run; static;
  end;

implementation

uses
  Atlas.IDE.Rules.RuleFromExample.Providers.Command,
  Atlas.IDE.Rules.Shell.Settings;

{ TAtlasRuleFromExampleHost }

class procedure TAtlasRuleFromExampleHost.Use(const AServices: TAtlasRuleFromExampleServices);
begin
  FServices := AServices;
end;

class function TAtlasRuleFromExampleHost.Available: Boolean;
begin
  Result := Assigned(FServices.Show) and Assigned(FServices.Ask) and TAtlasRulesShellSettings.Current.RulesFromExample;
end;

class procedure TAtlasRuleFromExampleHost.Run;
var
  mCommand: IAtlasRuleFromExampleCommand;
begin
  if Available then
  begin
    mCommand := TAtlasRuleFromExampleCommand.Create;
    mCommand.Run(FServices);
  end;
end;

end.
