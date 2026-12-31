/// <summary>Einstellungen der Inlay Hints: Abschnitt inlayHints von atlas.json.</summary>
/// <remarks>
/// Rolle Internals: Typ, Vorgaben, Leser und Schichtung des Abschnitts. Die Unit meldet ihn bei
/// TConfigurationSections an; die Konfiguration kennt ihn sonst nicht.</remarks>
unit Lsp.Internals.InlayHints.Settings;

interface

uses
  Atlas.Common.Configuration.Contract;

type
  /// <summary>Inlay Hints im Editor (#35).</summary>
  TInlayHintSettings = record
    /// <summary>Parameternamen vor Argumenten.</summary>
    ParameterNames: Boolean;
    /// <summary>Abgeleiteter Typ bei var X := ….</summary>
    InferredTypes: Boolean;
    /// <summary>Hinter dem end langer Blöcke anzeigen, was dort endet.</summary>
    EndMarkers: Boolean;
    /// <summary>Mindestlänge eines Blocks in Zeilen für eine Endmarkierung.</summary>
    EndMarkerMinLines: Integer;
    /// <summary>Hinter {$I datei.inc} die dort gesetzten Symbole, die die Unit prüft (#860).</summary>
    IncludeDefines: Boolean;
    /// <summary>Hinter Steuerzeichen wie ^C in Konstanten der Code (#3, #862).</summary>
    ControlChars: Boolean;
    /// <summary>Marke „braucht kein Self“ hinter Methoden, die Self nicht brauchen (#686). Kein Schlüssel unter
    /// inlayHints: Lsp.Adapters.InlayHints setzt sie aus refactoring.methodKind und refactoring.methodKindMarker; in
    /// Default aus.</summary>
    MethodWithoutSelf: Boolean;
    /// <summary>Vorgaben: Parameternamen, erschlossene Typen, Endmarken ab 20 Zeilen, Include-Defines und Steuerzeichen
    /// an.</summary>
    class function Default: TInlayHintSettings; static;
    /// <summary>Gelesene Werte aus ASettings; die Vorgaben, wenn keine Ebene den Abschnitt nennt.</summary>
    class function From(const ASettings: TServerSettings): TInlayHintSettings; static;
    /// <summary>Legt die Werte in ASettings ab; Kopien von ASettings behalten ihre.</summary>
    procedure StoreIn(var ASettings: TServerSettings);
  end;

implementation

uses
  Atlas.Common.Configuration.JsonTree,
  Atlas.Common.Configuration.Reader,
  Atlas.Common.Configuration.Sections,
  Atlas.Common.Localization.Texts;

const
  /// <summary>Schlüssel des Abschnitts in atlas.json.</summary>
  cSection = 'inlayHints';

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TInlayHintSettingsText = (EndMarkerMinLinesMustBeAWhole);

const
  cTexts: array[TInlayHintSettingsText] of TAtlasText = (
    (De: '"endMarkerMinLines" muss eine ganze Zahl ab 1 sein';
     En: '"endMarkerMinLines" must be a whole number from 1'));

{$SCOPEDENUMS OFF}

{ TInlayHintSettings }

class function TInlayHintSettings.Default: TInlayHintSettings;
begin
  Result := System.Default(TInlayHintSettings);
  Result.ParameterNames := True;
  Result.InferredTypes := True;
  Result.EndMarkers := True;
  Result.EndMarkerMinLines := 20;
  Result.IncludeDefines := True;
  Result.ControlChars := True;
end;

class function TInlayHintSettings.From(const ASettings: TServerSettings): TInlayHintSettings;
begin
  Result := TConfigurationPart<TInlayHintSettings>.Get(ASettings, cSection, TInlayHintSettings.Default);
end;

procedure TInlayHintSettings.StoreIn(var ASettings: TServerSettings);
begin
  TConfigurationPart<TInlayHintSettings>.Put(ASettings, cSection, Self);
end;

/// <summary>Glied "endMarkerMinLines".</summary>
procedure ReadEndMarkerMinLines(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TInlayHintSettings);
begin
  AReader.ExpectInteger(AValue, 1, MaxInt, cTexts[TInlayHintSettingsText.EndMarkerMinLinesMustBeAWhole].Text,
    AValues.EndMarkerMinLines);
end;

/// <summary>Leser des Abschnitts.</summary>
procedure ReadInlayHints(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
var
  mValues: TInlayHintSettings;
begin
  mValues := TInlayHintSettings.From(ASettings);
  TConfigurationPart<TInlayHintSettings>.Read(AReader, ANode, cSection,
    [TFlagOption.Create('parameterNames', mValues.ParameterNames),
    TFlagOption.Create('inferredTypes', mValues.InferredTypes),
    TFlagOption.Create('endMarkers', mValues.EndMarkers),
    TFlagOption.Create('includeDefines', mValues.IncludeDefines),
    TFlagOption.Create('controlChars', mValues.ControlChars)],
    [], [TConfigurationMember<TInlayHintSettings>.Create('endMarkerMinLines', ReadEndMarkerMinLines)], mValues);
  mValues.StoreIn(ASettings);
end;

/// <summary>Übernahme des Abschnitts bei der Schichtung: Die Datei ersetzt ihn ganz.</summary>
procedure TakeInlayHints(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  TInlayHintSettings.From(ASource).StoreIn(ATarget);
end;

const
  cRegistration: TConfigurationSection = (Section: 'inlayHints'; Read: ReadInlayHints; Take: TakeInlayHints);

initialization
  TAtlasTextTables.Add('Lsp.Internals.InlayHints.Settings', cTexts);
  TConfigurationSections.Add(cRegistration);

end.
