/// <summary>Einstellungen der Navigation: Abschnitt navigation von atlas.json (#1117, #1120, #2294).</summary>
/// <remarks>
/// Rolle Root: Leser, Schichtung und Ablage, Typ und Vorgaben. Die Unit meldet den Abschnitt bei
/// TConfigurationSections an; die Konfiguration kennt ihn sonst nicht.</remarks>
unit Atlas.Common.Semantics.Navigation.Settings;

interface

uses
  Atlas.Common.Configuration.Contract;

type
  /// <summary>Navigation über den Code ("navigation"): Weg zwischen Symbolen (#1117), Auswirkungsanalyse
  /// (#1120) und eigene Synonyme der Suche nach Bedeutung (#2294).</summary>
  TNavigationSettings = record
    /// <summary>IDE-Befehl „Weg zwischen Symbolen…“ mit Menü- und Kontextmenüeintrag.</summary>
    SymbolPath: Boolean;
    /// <summary>Befehl „Auswirkungen anzeigen“ im Plugin mit seinen Menüeinträgen.</summary>
    Impact: Boolean;
    /// <summary>Vorgabe der Tiefe der Auswirkungsanalyse in IDE und MCP (1–5).</summary>
    ImpactDepth: Integer;
    /// <summary>Eigene Synonyme der Suche nach Bedeutung (#2294) als "wort=synonym, synonym"; gelten in beide
    /// Richtungen und ergänzen die eingebaute Liste.</summary>
    MeaningSynonyms: TArray<string>;
    /// <summary>Vorgaben: Symbolpfad und Auswirkungen an, Tiefe der Auswirkungen 2, keine
    /// Bedeutungs-Synonyme.</summary>
    class function Default: TNavigationSettings; static;
    /// <summary>Gelesene Werte aus ASettings; die Vorgaben, wenn keine Ebene den Abschnitt nennt.</summary>
    class function From(const ASettings: TServerSettings): TNavigationSettings; static;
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
  cSection = 'navigation';

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TNavigationSettingsText = (ImpactDepthMustBeAWhole, MeaningSynonymsMustBeAList);

const
  cTexts: array[TNavigationSettingsText] of TAtlasText = (
    (De: '"impactDepth" muss eine ganze Zahl von 1 bis 5 sein';
     En: '"impactDepth" must be a whole number from 1 to 5'),
    (De: '"meaningSynonyms" muss eine Liste von Einträgen "wort=synonym, synonym" sein';
     En: '"meaningSynonyms" must be a list of entries "word=synonym, synonym"'));

{$SCOPEDENUMS OFF}

{ TNavigationSettings }

class function TNavigationSettings.Default: TNavigationSettings;
begin
  Result.SymbolPath := True;
  Result.Impact := True;
  Result.ImpactDepth := 2;
  Result.MeaningSynonyms := nil;
end;

class function TNavigationSettings.From(const ASettings: TServerSettings): TNavigationSettings;
begin
  Result := TConfigurationPart<TNavigationSettings>.Get(ASettings, cSection, TNavigationSettings.Default);
end;

procedure TNavigationSettings.StoreIn(var ASettings: TServerSettings);
begin
  TConfigurationPart<TNavigationSettings>.Put(ASettings, cSection, Self);
end;

/// <summary>Glied "impactDepth".</summary>
procedure ReadImpactDepth(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TNavigationSettings);
begin
  AReader.ExpectInteger(AValue, 1, 5, cTexts[TNavigationSettingsText.ImpactDepthMustBeAWhole].Text,
    AValues.ImpactDepth);
end;

/// <summary>Glied "meaningSynonyms".</summary>
procedure ReadMeaningSynonyms(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TNavigationSettings);
var
  mItems: TArray<string>;
begin
  if AReader.ExpectStrings(AValue, AKey, cTexts[TNavigationSettingsText.MeaningSynonymsMustBeAList].Text, mItems) then
  begin
    AValues.MeaningSynonyms := mItems;
  end;
end;

const
  cNavigationMembers: array[0..1] of TConfigurationMember<TNavigationSettings> = (
    (Key: 'impactDepth'; Read: ReadImpactDepth),
    (Key: 'meaningSynonyms'; Read: ReadMeaningSynonyms));

/// <summary>Leser des Abschnitts.</summary>
procedure ReadNavigation(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
var
  mValues: TNavigationSettings;
begin
  mValues := TNavigationSettings.From(ASettings);
  TConfigurationPart<TNavigationSettings>.Read(AReader, ANode, cSection,
    [TFlagOption.Create('symbolPath', mValues.SymbolPath), TFlagOption.Create('impact', mValues.Impact)], [],
    cNavigationMembers, mValues);
  mValues.StoreIn(ASettings);
end;

/// <summary>Übernahme des Abschnitts bei der Schichtung, Glied für Glied.</summary>
procedure TakeNavigation(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
var
  mSource, mValues: TNavigationSettings;
  mMember: string;
begin
  mSource := TNavigationSettings.From(ASource);
  mValues := TNavigationSettings.From(ATarget);
  // Gemischtes Objekt: meaningSynonyms gehört ins Projekt, der Rest ist global. Nur die Glieder, die die Datei
  // nennt, sonst überschriebe atlas.json die globalen Schalter mit der Vorgabe.
  for mMember in ObjectMemberKeys(AFileText, 'navigation') do
  begin
    if mMember = 'symbolPath' then
    begin
      mValues.SymbolPath := mSource.SymbolPath;
    end
    else if mMember = 'impact' then
    begin
      mValues.Impact := mSource.Impact;
    end
    else if mMember = 'impactDepth' then
    begin
      mValues.ImpactDepth := mSource.ImpactDepth;
    end
    else if mMember = 'meaningSynonyms' then
    begin
      mValues.MeaningSynonyms := Copy(mSource.MeaningSynonyms);
    end;
  end;
  mValues.StoreIn(ATarget);
end;

const
  cRegistration: TConfigurationSection = (Section: 'navigation'; Read: ReadNavigation; Take: TakeNavigation);

initialization
  TAtlasTextTables.Add('Atlas.Common.Semantics.Navigation.Settings', cTexts);
  TConfigurationSections.Add(cRegistration);

end.
