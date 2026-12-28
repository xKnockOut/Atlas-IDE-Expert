/// <summary>Einstellungen der Verwendungen: Abschnitt references von atlas.json (#1119).</summary>
/// <remarks>
/// Rolle Root: Leser, Schichtung und Ablage, Typ und Vorgaben. Die Unit meldet den Abschnitt bei
/// TConfigurationSections an; die Konfiguration kennt ihn sonst nicht.</remarks>
unit Atlas.Common.Semantics.References.Settings;

interface

uses
  Atlas.Common.Configuration.Contract;

type
  /// <summary>Treffersicherheit der Verwendungen ("references", #1119).</summary>
  TReferenceSettings = record
    /// <summary>Erschlossene Treffer zeigen (über ein Interface, eine überschriebene Methode, nicht eindeutige
    /// Überladung, unbekannter Typ, inaktiver Zweig); aus = nur sichere, wie vor #1119.</summary>
    Inferred: Boolean;
    /// <summary>Auch Namen in String-Literalen als erschlossen melden (RTTI, MethodAddress).</summary>
    TextMatches: Boolean;
    /// <summary>Vorgaben: erschlossene Verwendungen zählen mit, reine Textfunde nicht.</summary>
    class function Default: TReferenceSettings; static;
    /// <summary>Nur sichere Treffer wie vor #1119, für Umbauten, die nur eindeutige Stellen ändern.</summary>
    class function SureOnly: TReferenceSettings; static;
    /// <summary>Gelesene Werte aus ASettings; die Vorgaben, wenn keine Ebene den Abschnitt nennt.</summary>
    class function From(const ASettings: TServerSettings): TReferenceSettings; static;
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
  cSection = 'references';

{ TReferenceSettings }

class function TReferenceSettings.Default: TReferenceSettings;
begin
  Result.Inferred := True;
  Result.TextMatches := False;
end;

class function TReferenceSettings.SureOnly: TReferenceSettings;
begin
  Result.Inferred := False;
  Result.TextMatches := False;
end;

class function TReferenceSettings.From(const ASettings: TServerSettings): TReferenceSettings;
begin
  Result := TConfigurationPart<TReferenceSettings>.Get(ASettings, cSection, TReferenceSettings.Default);
end;

procedure TReferenceSettings.StoreIn(var ASettings: TServerSettings);
begin
  TConfigurationPart<TReferenceSettings>.Put(ASettings, cSection, Self);
end;

/// <summary>Leser des Abschnitts.</summary>
procedure ReadReferences(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
var
  mValues: TReferenceSettings;
begin
  mValues := TReferenceSettings.From(ASettings);
  TConfigurationPart<TReferenceSettings>.Read(AReader, ANode, cSection,
    [TFlagOption.Create('inferred', mValues.Inferred), TFlagOption.Create('textMatches', mValues.TextMatches)], [],
    [], mValues);
  mValues.StoreIn(ASettings);
end;

/// <summary>Übernahme des Abschnitts bei der Schichtung: Die Datei ersetzt ihn ganz.</summary>
procedure TakeReferences(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  TReferenceSettings.From(ASource).StoreIn(ATarget);
end;

const
  cRegistration: TConfigurationSection = (Section: 'references'; Read: ReadReferences; Take: TakeReferences);

initialization
  TConfigurationSections.Add(cRegistration);

end.
