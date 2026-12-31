/// <summary>Einstellungen der Hervorhebung von Schlüsselwörtern: Abschnitt highlight von atlas.json.</summary>
/// <remarks>
/// Rolle Internals: Typ, Vorgaben, Leser und Schichtung des Abschnitts. Die Unit meldet ihn bei
/// TConfigurationSections an; die Konfiguration kennt ihn sonst nicht.</remarks>
unit Lsp.Internals.Highlight.Settings;

interface

uses
  Atlas.Common.Configuration.Contract;

type
  /// <summary>Hervorheben zusammengehöriger Schlüsselwörter (#307).</summary>
  THighlightSettings = record
    /// <summary>Blockpaare (begin/end, try/finally …) und Routinen.</summary>
    BlockPairs: Boolean;
    /// <summary>Zusammengehörige {$IF…}/{$ELSE}/{$ENDIF} und Regionen.</summary>
    Directives: Boolean;
    /// <summary>Ausstiegspunkte einer Routine und Schleifenziele von Break/Continue.</summary>
    ExitPoints: Boolean;
    /// <summary>Was als Ausstiegspunkt gilt, z. B. Exit, raise, Abort, Halt.</summary>
    ExitKeywords: TArray<string>;
    /// <summary>Vorgaben: Blockpaare, Direktiven und Austrittspunkte hervorheben; Austritt sind Exit, raise, Abort und
    /// Halt.</summary>
    class function Default: THighlightSettings; static;
    /// <summary>Gelesene Werte aus ASettings; die Vorgaben, wenn keine Ebene den Abschnitt nennt.</summary>
    class function From(const ASettings: TServerSettings): THighlightSettings; static;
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
  cSection = 'highlight';

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  THighlightSettingsText = (ExitKeywordsMustBeAList);

const
  cTexts: array[THighlightSettingsText] of TAtlasText = (
    (De: '"exitKeywords" muss eine Liste von Namen sein'; En: '"exitKeywords" must be a list of names'));

{$SCOPEDENUMS OFF}

{ THighlightSettings }

class function THighlightSettings.Default: THighlightSettings;
begin
  Result.BlockPairs := True;
  Result.Directives := True;
  Result.ExitPoints := True;
  Result.ExitKeywords := ['Exit', 'raise', 'Abort', 'Halt'];
end;

class function THighlightSettings.From(const ASettings: TServerSettings): THighlightSettings;
begin
  Result := TConfigurationPart<THighlightSettings>.Get(ASettings, cSection, THighlightSettings.Default);
end;

procedure THighlightSettings.StoreIn(var ASettings: TServerSettings);
begin
  TConfigurationPart<THighlightSettings>.Put(ASettings, cSection, Self);
end;

/// <summary>Glied "exitKeywords".</summary>
procedure ReadExitKeywords(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: THighlightSettings);
var
  mItems: TArray<string>;
begin
  if AReader.ExpectStrings(AValue, AKey, cTexts[THighlightSettingsText.ExitKeywordsMustBeAList].Text, mItems) then
  begin
    AValues.ExitKeywords := mItems;
  end;
end;

/// <summary>Leser des Abschnitts.</summary>
procedure ReadHighlight(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
var
  mValues: THighlightSettings;
begin
  mValues := THighlightSettings.From(ASettings);
  TConfigurationPart<THighlightSettings>.Read(AReader, ANode, cSection,
    [TFlagOption.Create('blockPairs', mValues.BlockPairs),
    TFlagOption.Create('directives', mValues.Directives),
    TFlagOption.Create('exitPoints', mValues.ExitPoints)],
    [], [TConfigurationMember<THighlightSettings>.Create('exitKeywords', ReadExitKeywords)], mValues);
  mValues.StoreIn(ASettings);
end;

/// <summary>Übernahme des Abschnitts bei der Schichtung: Die Datei ersetzt ihn ganz.</summary>
procedure TakeHighlight(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  THighlightSettings.From(ASource).StoreIn(ATarget);
end;

const
  cRegistration: TConfigurationSection = (Section: 'highlight'; Read: ReadHighlight; Take: TakeHighlight);

initialization
  TAtlasTextTables.Add('Lsp.Internals.Highlight.Settings', cTexts);
  TConfigurationSections.Add(cRegistration);

end.
