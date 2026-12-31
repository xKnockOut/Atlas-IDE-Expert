/// <summary>Einstellungen der Compiler-Anbindung: Abschnitt compiler von atlas.json (#40, #261).</summary>
/// <remarks>
/// Rolle Root: Leser, Schichtung und Ablage, Typ und Vorgaben. Die Unit meldet den Abschnitt bei
/// TConfigurationSections an; die Konfiguration kennt ihn sonst nicht.</remarks>
unit Atlas.Common.Compiler.Settings;

interface

uses
  Atlas.Common.Configuration.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Weg zum Compiler (#261): auto wählt nach der erkannten Ausgabe, dcc = Kommandozeilen-Compiler,
  /// off = nie kompilieren. Ein alter Wert "ide" gilt als off (#1904).</summary>
  TCompilerBackendSetting = (Auto, Dcc, Off);


  /// <summary>Compiler-Anbindung (#40, #261).</summary>
  TCompilerSettings = record
    /// <summary>Nach dem Speichern einer Quelldatei im Hintergrund kompilieren; Vorgabe aus, weil das
    /// IDE-Plugin selbst prüfen kann (eine Auswahl „Nach dem Speichern“ in den Delphi-Optionen).
    /// Gilt nur für den Kommandozeilen-Compiler (#261).</summary>
    OnSave: Boolean;
    /// <summary>compiler.backend (#261); Vorgabe Auto.</summary>
    Backend: TCompilerBackendSetting;
    /// <summary>compiler.trapCatalog (#2618): JSON-Datei mit den Fallen des Projekts (Ursachen zu Compilermeldungen),
    /// relativ zum Ordner der atlas.json oder absolut; leer = keine.</summary>
    TrapCatalog: string;
    /// <summary>Vorgaben: nicht beim Speichern übersetzen, Weg zum Compiler auto, kein Fallenkatalog des
    /// Projekts.</summary>
    class function Default: TCompilerSettings; static;
    /// <summary>Gelesene Werte aus ASettings; die Vorgaben, wenn keine Ebene den Abschnitt nennt.</summary>
    class function From(const ASettings: TServerSettings): TCompilerSettings; static;
    /// <summary>Legt die Werte in ASettings ab; Kopien von ASettings behalten ihre.</summary>
    procedure StoreIn(var ASettings: TServerSettings);
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.JsonTree,
  Atlas.Common.Configuration.Reader,
  Atlas.Common.Configuration.Sections,
  Atlas.Common.Localization.Texts;

const
  /// <summary>Schlüssel des Abschnitts in atlas.json.</summary>
  cSection = 'compiler';

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TCompilerSettingsText = (AllowedAreAutoDccOff);

const
  cTexts: array[TCompilerSettingsText] of TAtlasText = (
    (De: 'Erlaubt sind "auto", "dcc" und "off"'; En: 'Allowed are "auto", "dcc" and "off"'));

{$SCOPEDENUMS OFF}

{ TCompilerSettings }

class function TCompilerSettings.Default: TCompilerSettings;
begin
  Result.OnSave := False;
  Result.Backend := TCompilerBackendSetting.Auto;
  Result.TrapCatalog := '';
end;

class function TCompilerSettings.From(const ASettings: TServerSettings): TCompilerSettings;
begin
  Result := TConfigurationPart<TCompilerSettings>.Get(ASettings, cSection, TCompilerSettings.Default);
end;

procedure TCompilerSettings.StoreIn(var ASettings: TServerSettings);
begin
  TConfigurationPart<TCompilerSettings>.Put(ASettings, cSection, Self);
end;

/// <summary>Glied "backend".</summary>
procedure ReadCompilerBackend(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TCompilerSettings);
var
  mIndex: Integer;
begin
  // "ide" (Weg über eine Bau-IDE, entfernt mit #1904) bleibt still erlaubt und gilt als "off".
  if AReader.ExpectChoice(AValue, AKey, ['auto', 'dcc', 'off', 'ide'],
    cTexts[TCompilerSettingsText.AllowedAreAutoDccOff].Text,
    mIndex) then
  begin
    if mIndex > Ord(High(TCompilerBackendSetting)) then
    begin
      mIndex := Ord(TCompilerBackendSetting.Off);
    end;
    AValues.Backend := TCompilerBackendSetting(mIndex);
  end;
end;

/// <summary>Glied "ideCommand".</summary>
procedure IgnoreIdeCommand(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TCompilerSettings);
begin
  // compiler.ideCommand ist entfallen (#1904); ein solcher Eintrag in älteren Dateien wird ohne Meldung übergangen.
end;

/// <summary>compiler.trapCatalog (#2618): Pfad der Datei mit den Fallen des Projekts; leer schaltet sie ab.</summary>
procedure ReadTrapCatalog(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TCompilerSettings);
var
  mText: string;
begin
  if AReader.ExpectString(AValue, AKey, mText) then
  begin
    AValues.TrapCatalog := Trim(mText);
  end;
end;

/// <summary>Leser des Abschnitts.</summary>
procedure ReadCompiler(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
var
  mValues: TCompilerSettings;
begin
  mValues := TCompilerSettings.From(ASettings);
  TConfigurationPart<TCompilerSettings>.Read(AReader, ANode, cSection,
    [TFlagOption.Create('onSave', mValues.OnSave)], [],
    [TConfigurationMember<TCompilerSettings>.Create('backend', ReadCompilerBackend),
    TConfigurationMember<TCompilerSettings>.Create('ideCommand', IgnoreIdeCommand),
    TConfigurationMember<TCompilerSettings>.Create('trapCatalog', ReadTrapCatalog)], mValues);
  mValues.StoreIn(ASettings);
end;

/// <summary>Übernahme des Abschnitts bei der Schichtung: Die Datei ersetzt ihn ganz.</summary>
procedure TakeCompiler(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  TCompilerSettings.From(ASource).StoreIn(ATarget);
end;

const
  cRegistration: TConfigurationSection = (Section: 'compiler'; Read: ReadCompiler; Take: TakeCompiler);

initialization
  TAtlasTextTables.Add('Atlas.Common.Compiler.Settings', cTexts);
  TConfigurationSections.Add(cRegistration);

end.
