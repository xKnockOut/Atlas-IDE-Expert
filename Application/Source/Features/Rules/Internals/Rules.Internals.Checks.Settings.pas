/// <summary>Schalter der Prüfregeln in der LSP-Sitzung: Abschnitt ruleChecks von atlas.json (#1454).</summary>
/// <remarks>
/// Rolle Internals: Leser, Schichtung und Ablage, Typ und Vorgaben. Die Unit meldet den Abschnitt bei
/// TConfigurationSections an; die Konfiguration kennt ihn sonst nicht.</remarks>
unit Rules.Internals.Checks.Settings;

interface

uses
  Atlas.Common.Configuration.Contract;

type
  /// <summary>Abschnitt ruleChecks (#1454).</summary>
  TRuleCheckSettings = record
    /// <summary>Prüfregeln in der LSP-Sitzung (#1454, ruleChecks.enabled, Modul-Schalter des Plugins); aus = die
    /// Sitzung der IDE prüft keine Regeln. --check und MCP lesen den Wert nicht.</summary>
    Enabled: Boolean;
    /// <summary>Vorgaben des Abschnitts.</summary>
    class function Default: TRuleCheckSettings; static;
    /// <summary>Gelesene Werte aus ASettings; die Vorgaben, wenn keine Ebene den Abschnitt nennt.</summary>
    class function From(const ASettings: TServerSettings): TRuleCheckSettings; static;
    /// <summary>Legt die Werte in ASettings ab; Kopien von ASettings behalten ihre.</summary>
    procedure StoreIn(var ASettings: TServerSettings);
  end;

implementation

uses
  Atlas.Common.Configuration.JsonTree,
  Atlas.Common.Configuration.Reader,
  Atlas.Common.Configuration.Sections;

const
  /// <summary>Schlüssel des Abschnitts in atlas.json.</summary>
  cSection = 'ruleChecks';

{ TRuleCheckSettings }

class function TRuleCheckSettings.Default: TRuleCheckSettings;
begin
  Result.Enabled := True;
end;

class function TRuleCheckSettings.From(const ASettings: TServerSettings): TRuleCheckSettings;
begin
  Result := TConfigurationPart<TRuleCheckSettings>.Get(ASettings, cSection, TRuleCheckSettings.Default);
end;

procedure TRuleCheckSettings.StoreIn(var ASettings: TServerSettings);
begin
  TConfigurationPart<TRuleCheckSettings>.Put(ASettings, cSection, Self);
end;

/// <summary>Leser des Abschnitts.</summary>
procedure ReadRuleChecks(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
var
  mValues: TRuleCheckSettings;
begin
  mValues := TRuleCheckSettings.From(ASettings);
  TConfigurationPart<TRuleCheckSettings>.Read(AReader, ANode, cSection,
    [TFlagOption.Create('enabled', mValues.Enabled)], [], [], mValues);
  mValues.StoreIn(ASettings);
end;

/// <summary>Übernahme des Abschnitts bei der Schichtung: Die Datei ersetzt ihn ganz.</summary>
procedure TakeRuleChecks(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  TRuleCheckSettings.From(ASource).StoreIn(ATarget);
end;

const
  cRegistration: TConfigurationSection = (Section: 'ruleChecks'; Read: ReadRuleChecks; Take: TakeRuleChecks);

initialization
  TConfigurationSections.Add(cRegistration);

end.
