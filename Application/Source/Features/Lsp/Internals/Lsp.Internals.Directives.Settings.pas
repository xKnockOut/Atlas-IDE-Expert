/// <summary>Einstellungen der Hilfen in Compiler-Direktiven: Abschnitt directives von atlas.json (#102).</summary>
/// <remarks>
/// Rolle Internals: Leser, Schichtung und Ablage, Typ und Vorgaben. Die Unit meldet den Abschnitt bei
/// TConfigurationSections an; die Konfiguration kennt ihn sonst nicht.</remarks>
unit Lsp.Internals.Directives.Settings;

interface

uses
  Atlas.Common.Configuration.Contract;

type
  /// <summary>Hilfen in Compiler-Direktiven (#102).</summary>
  TDirectiveSettings = record
    /// <summary>Vervollständigung: Direktivennamen, {$WARN}-Bezeichner und bedingte Symbole mit Herkunft.</summary>
    Completion: Boolean;
    /// <summary>Hover über Schaltern ({$R+}) und Symbolen ({$IFDEF DEBUG}: Zustand und Herkunft).</summary>
    Hover: Boolean;
    /// <summary>Vorgaben: Vervollständigung und Hover für Compiler-Direktiven an.</summary>
    class function Default: TDirectiveSettings; static;
    /// <summary>Gelesene Werte aus ASettings; die Vorgaben, wenn keine Ebene den Abschnitt nennt.</summary>
    class function From(const ASettings: TServerSettings): TDirectiveSettings; static;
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
  cSection = 'directives';

{ TDirectiveSettings }

class function TDirectiveSettings.Default: TDirectiveSettings;
begin
  Result.Completion := True;
  Result.Hover := True;
end;

class function TDirectiveSettings.From(const ASettings: TServerSettings): TDirectiveSettings;
begin
  Result := TConfigurationPart<TDirectiveSettings>.Get(ASettings, cSection, TDirectiveSettings.Default);
end;

procedure TDirectiveSettings.StoreIn(var ASettings: TServerSettings);
begin
  TConfigurationPart<TDirectiveSettings>.Put(ASettings, cSection, Self);
end;

/// <summary>Leser des Abschnitts.</summary>
procedure ReadDirectives(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
var
  mValues: TDirectiveSettings;
begin
  mValues := TDirectiveSettings.From(ASettings);
  TConfigurationPart<TDirectiveSettings>.Read(AReader, ANode, cSection,
    [TFlagOption.Create('completion', mValues.Completion), TFlagOption.Create('hover', mValues.Hover)], [], [],
    mValues);
  mValues.StoreIn(ASettings);
end;

/// <summary>Übernahme des Abschnitts bei der Schichtung: Die Datei ersetzt ihn ganz.</summary>
procedure TakeDirectives(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  TDirectiveSettings.From(ASource).StoreIn(ATarget);
end;

const
  cRegistration: TConfigurationSection = (Section: 'directives'; Read: ReadDirectives; Take: TakeDirectives);

initialization
  TConfigurationSections.Add(cRegistration);

end.
