/// <summary>Einstellungen der Code Lens: Abschnitt codeLens von atlas.json.</summary>
/// <remarks>
/// Rolle Internals: Typ, Vorgaben, Leser und Schichtung des Abschnitts. Die Unit meldet ihn bei
/// TConfigurationSections an; die Konfiguration kennt ihn sonst nicht.</remarks>
unit Lsp.Internals.CodeLens.Settings;

interface

uses
  Atlas.Common.Configuration.Contract;

type
  /// <summary>Code Lens im Editor ("codeLens").</summary>
  TCodeLensSettings = record
    /// <summary>Kennzahlen über jeder Methode (#66): Länge, Tiefe, zyklomatische und kognitive Komplexität,
    /// Parameter.</summary>
    Metrics: Boolean;
    /// <summary>Vorgabe: Metriken als CodeLens an, alle übrigen Linsen aus.</summary>
    class function Default: TCodeLensSettings; static;
    /// <summary>Gelesene Werte aus ASettings; die Vorgaben, wenn keine Ebene den Abschnitt nennt.</summary>
    class function From(const ASettings: TServerSettings): TCodeLensSettings; static;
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
  cSection = 'codeLens';

{ TCodeLensSettings }

class function TCodeLensSettings.Default: TCodeLensSettings;
begin
  Result.Metrics := True;
end;

class function TCodeLensSettings.From(const ASettings: TServerSettings): TCodeLensSettings;
begin
  Result := TConfigurationPart<TCodeLensSettings>.Get(ASettings, cSection, TCodeLensSettings.Default);
end;

procedure TCodeLensSettings.StoreIn(var ASettings: TServerSettings);
begin
  TConfigurationPart<TCodeLensSettings>.Put(ASettings, cSection, Self);
end;

/// <summary>Leser des Abschnitts.</summary>
procedure ReadCodeLens(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
var
  mValues: TCodeLensSettings;
begin
  mValues := TCodeLensSettings.From(ASettings);
  TConfigurationPart<TCodeLensSettings>.Read(AReader, ANode, cSection,
    [TFlagOption.Create('metrics', mValues.Metrics)],
    [], [], mValues);
  mValues.StoreIn(ASettings);
end;

/// <summary>Übernahme des Abschnitts bei der Schichtung: Die Datei ersetzt ihn ganz.</summary>
procedure TakeCodeLens(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  TCodeLensSettings.From(ASource).StoreIn(ATarget);
end;

const
  cRegistration: TConfigurationSection = (Section: 'codeLens'; Read: ReadCodeLens; Take: TakeCodeLens);

initialization
  TConfigurationSections.Add(cRegistration);

end.
