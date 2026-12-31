/// <summary>Einstellungen der Code-Abfragen: Abschnitt query von atlas.json (#1350).</summary>
/// <remarks>
/// Rolle Root: Leser, Schichtung und Ablage, Typ und Vorgaben. Die Unit meldet den Abschnitt bei
/// TConfigurationSections an; die Konfiguration kennt ihn sonst nicht.</remarks>
unit Atlas.Common.Query.Settings;

interface

uses
  Atlas.Common.Configuration.Contract;

type
  /// <summary>Abschnitt query.</summary>
  TQuerySettings = record
    /// <summary>Code-Abfragen (#1351, query.enabled): Fenster „Atlas-Abfrage“, MCP query_code, --query und die
    /// Regeln query:&lt;Name&gt; aus dem Abschnitt queries; aus = nichts davon.</summary>
    Enabled: Boolean;
    /// <summary>Vorgaben des Abschnitts.</summary>
    class function Default: TQuerySettings; static;
    /// <summary>Gelesene Werte aus ASettings; die Vorgaben, wenn keine Ebene den Abschnitt nennt.</summary>
    class function From(const ASettings: TServerSettings): TQuerySettings; static;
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
  cSection = 'query';

{ TQuerySettings }

class function TQuerySettings.Default: TQuerySettings;
begin
  Result.Enabled := True;
end;

class function TQuerySettings.From(const ASettings: TServerSettings): TQuerySettings;
begin
  Result := TConfigurationPart<TQuerySettings>.Get(ASettings, cSection, TQuerySettings.Default);
end;

procedure TQuerySettings.StoreIn(var ASettings: TServerSettings);
begin
  TConfigurationPart<TQuerySettings>.Put(ASettings, cSection, Self);
end;

/// <summary>Leser des Abschnitts.</summary>
procedure ReadQuery(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
var
  mValues: TQuerySettings;
begin
  mValues := TQuerySettings.From(ASettings);
  TConfigurationPart<TQuerySettings>.Read(AReader, ANode, cSection, [TFlagOption.Create('enabled', mValues.Enabled)],
    [], [], mValues);
  mValues.StoreIn(ASettings);
end;

/// <summary>Übernahme des Abschnitts bei der Schichtung: Die Datei ersetzt ihn ganz.</summary>
procedure TakeQuery(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  TQuerySettings.From(ASource).StoreIn(ATarget);
end;

const
  cRegistration: TConfigurationSection = (Section: 'query'; Read: ReadQuery; Take: TakeQuery);

initialization
  TConfigurationSections.Add(cRegistration);

end.
