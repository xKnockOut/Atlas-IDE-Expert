/// <summary>Einstellungen der Architekturanalyse: Abschnitt architecture von atlas.json.</summary>
/// <remarks>
/// Rolle Root: Leser, Schichtung und Ablage, Typ und Vorgaben. Die Unit meldet den Abschnitt bei
/// TConfigurationSections an; die Konfiguration kennt ihn sonst nicht.</remarks>
unit Atlas.Common.Architecture.Settings;

interface

uses
  Atlas.Common.Configuration.Contract;

type
  /// <summary>Abschnitt architecture.</summary>
  TArchitectureSettings = record
    /// <summary>Architekturübersicht (#1118): Hauptschalter (aus = kein Fenster, kein Bericht, kein
    /// get_architecture), Umfang ("project" oder "projectGroup"), Bibliotheks-Units mitzählen, Länge der Liste
    /// zentraler Units (5..100) und Glob-Muster für Units, die nicht eingehen (Unit-Name oder Pfad relativ zum
    /// Projekt).</summary>
    Enabled: Boolean;
    Scope: string;
    IncludeLibraryUnits: Boolean;
    CentralUnits: Integer;
    Exclude: TArray<string>;
    /// <summary>Architekturvergleich (#1121): gespeicherter Stand (Pfad relativ zum Projekt, '' = keiner), mit dem
    /// Fenster und Bericht automatisch vergleichen, und die Abweichungen, die --compare als Fehler meldet
    /// (newCycle, newCrossLink, subsystemChange, centralGrowth; Vorgabe newCycle).</summary>
    Baseline: string;
    FailOn: TArray<string>;
    /// <summary>Zuordnung jeder Unit erklären (#1368): Kanten je Teilsystem in Hinweis, Steckbrief, Bericht und
    /// get_architecture, Spalte „knapp“ (architecture.explainAssignment, Vorgabe an).</summary>
    ExplainAssignment: Boolean;
    /// <summary>Gruppierung der Teilsysteme (architecture.grouping): Auflösung γ des Louvain-Verfahrens (0,2–5,0,
    /// Vorgabe 1, #1366) und ob das Fenster den Regler „Feinheit“ zeigt.</summary>
    GroupingResolution: Double;
    GroupingShowResolutionSlider: Boolean;
    /// <summary>Nachteilung (#1364): ab diesem Anteil aller Units (0–0,9, Vorgabe 0,25; 0 = nie nach Größe) bzw.
    /// unter diesem Zusammenhalt ab 30 Units (0–1, Vorgabe 0,3; 0 = nie) wird ein Teilsystem geteilt.</summary>
    GroupingMaxShare: Double;
    GroupingMinCohesion: Double;
    /// <summary>Übergreifende Fundament-Units (#1365): "group" (mitgruppieren), "attach" (anhängen) oder
    /// "separate" (eigenes Teilsystem „Fundament“, Vorgabe).</summary>
    GroupingFoundations: string;
    /// <summary>Farben und Namen der Teilsysteme an den vorigen Stand angleichen (#1367): architecture.baseline,
    /// sonst den zuletzt berechneten (architecture.grouping.keepPrevious, Vorgabe an).</summary>
    GroupingKeepPrevious: Boolean;
    /// <summary>Vorgaben des Abschnitts.</summary>
    class function Default: TArchitectureSettings; static;
    /// <summary>Gelesene Werte aus ASettings; die Vorgaben, wenn keine Ebene den Abschnitt nennt.</summary>
    class function From(const ASettings: TServerSettings): TArchitectureSettings; static;
    /// <summary>Legt die Werte in ASettings ab; Kopien von ASettings behalten ihre.</summary>
    procedure StoreIn(var ASettings: TServerSettings);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Configuration.JsonTree,
  Atlas.Common.Configuration.Reader,
  Atlas.Common.Configuration.Sections,
  Atlas.Common.Localization.Texts;

const
  /// <summary>Schlüssel des Abschnitts in atlas.json.</summary>
  cSection = 'architecture';

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TArchitectureSettingsText =
    (RangeResolution, RangeMaxShare, RangeMinCohesion, ArchitectureGroupingMustBeA,
    ArchitectureGroupingFoundationsMustBe, ArchitectureScopeMustBeProject, ArchitectureCentralUnitsMustBeA,
    ArchitectureExcludeMustBeA, ArchitectureFailOnMustBeA, ArchitectureFailOnUnknownDeviationAllowed);

const
  cTexts: array[TArchitectureSettingsText] of TAtlasText = (
    (De: '0,2 bis 5,0'; En: '0.2 to 5.0'),
    (De: '0 bis 0,9'; En: '0 to 0.9'),
    (De: '0 bis 1'; En: '0 to 1'),
    (De: '"architecture.grouping.%s" muss eine Zahl von %s sein';
     En: '"architecture.grouping.%s" must be a number from %s'),
    (De: '"architecture.grouping.foundations" muss "group", "attach" oder "separate" sein';
     En: '"architecture.grouping.foundations" must be "group", "attach" or "separate"'),
    (De: '"architecture.scope" muss "project" oder "projectGroup" sein';
     En: '"architecture.scope" must be "project" or "projectGroup"'),
    (De: '"architecture.centralUnits" muss eine ganze Zahl von 5 bis 100 sein';
     En: '"architecture.centralUnits" must be a whole number from 5 to 100'),
    (De: '"architecture.exclude" muss eine Liste von Mustern sein';
     En: '"architecture.exclude" must be a list of patterns'),
    (De: '"architecture.failOn" muss eine Liste aus newCycle, newCrossLink, subsystemChange und centralGrowth sein';
     En: '"architecture.failOn" must be a list of newCycle, newCrossLink, subsystemChange and centralGrowth'),
    (De: '"architecture.failOn": unbekannte Abweichung "%s" (erlaubt: newCycle, newCrossLink, subsystemChange, ' +
      'centralGrowth)';
     En: '"architecture.failOn": unknown deviation "%s" (allowed: newCycle, newCrossLink, subsystemChange, ' +
      'centralGrowth)'));

{$SCOPEDENUMS OFF}

{ TArchitectureSettings }

class function TArchitectureSettings.Default: TArchitectureSettings;
begin
  Result.Enabled := True;
  Result.Scope := 'projectGroup';
  Result.IncludeLibraryUnits := False;
  Result.CentralUnits := 15;
  Result.Exclude := nil;
  Result.Baseline := '';
  Result.FailOn := ['newCycle'];
  Result.ExplainAssignment := True;
  Result.GroupingResolution := 1;
  Result.GroupingShowResolutionSlider := True;
  Result.GroupingMaxShare := 0.25;
  Result.GroupingMinCohesion := 0.3;
  Result.GroupingFoundations := 'separate';
  Result.GroupingKeepPrevious := True;
end;

class function TArchitectureSettings.From(const ASettings: TServerSettings): TArchitectureSettings;
begin
  Result := TConfigurationPart<TArchitectureSettings>.Get(ASettings, cSection, TArchitectureSettings.Default);
end;

procedure TArchitectureSettings.StoreIn(var ASettings: TServerSettings);
begin
  TConfigurationPart<TArchitectureSettings>.Put(ASettings, cSection, Self);
end;

type
  /// <summary>Bereich einer Zahl von architecture.grouping; Meldungstext ("0,2 bis 5,0") je Sprache.</summary>
  TFractionRange = record
    Min: Double;
    Max: Double;
    Text: TArchitectureSettingsText;
  end;

const
  cResolutionRange: TFractionRange = (Min: 0.2; Max: 5; Text: TArchitectureSettingsText.RangeResolution);
  cMaxShareRange: TFractionRange = (Min: 0; Max: 0.9; Text: TArchitectureSettingsText.RangeMaxShare);
  cMinCohesionRange: TFractionRange = (Min: 0; Max: 1; Text: TArchitectureSettingsText.RangeMinCohesion);

/// <summary>Zahl im Bereich ARange; sonst Fehler.</summary>
procedure ReadFraction(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  const ARange: TFractionRange; var ANumber: Double);
var
  mNumber: Double;
begin
  if (AValue.Kind = TJsonKind.Number) and TryStrToFloat(AValue.Value, mNumber, TFormatSettings.Invariant) and
    (mNumber >= ARange.Min) and (mNumber <= ARange.Max) then
  begin
    ANumber := mNumber;
  end
  else
  begin
    AReader.ReportNode(AValue, cTexts[TArchitectureSettingsText.ArchitectureGroupingMustBeA].Fmt([AKey,
      cTexts[ARange.Text].Text]));
  end;
end;

/// <summary>Glied "resolution".</summary>
procedure ReadResolution(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TArchitectureSettings);
begin
  ReadFraction(AReader, AValue, AKey, cResolutionRange, AValues.GroupingResolution);
end;

/// <summary>Glied "maxShare".</summary>
procedure ReadMaxShare(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TArchitectureSettings);
begin
  ReadFraction(AReader, AValue, AKey, cMaxShareRange, AValues.GroupingMaxShare);
end;

/// <summary>Glied "minCohesion".</summary>
procedure ReadMinCohesion(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TArchitectureSettings);
begin
  ReadFraction(AReader, AValue, AKey, cMinCohesionRange, AValues.GroupingMinCohesion);
end;

/// <summary>Glied "foundations".</summary>
procedure ReadFoundations(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TArchitectureSettings);
var
  mIndex: Integer;
begin
  if AReader.ExpectOneOf(AValue, ['group', 'attach', 'separate'],
    cTexts[TArchitectureSettingsText.ArchitectureGroupingFoundationsMustBe].Text, mIndex) then
  begin
    AValues.GroupingFoundations := AValue.Value;
  end;
end;

/// <summary>architecture.grouping: Gruppierung der Teilsysteme (#1366, #1364, #1365, #1367).</summary>
procedure ReadGrouping(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TArchitectureSettings);
begin
  TConfigurationPart<TArchitectureSettings>.Read(AReader, AValue, 'architecture.grouping',
    [TFlagOption.Create('showResolutionSlider', AValues.GroupingShowResolutionSlider),
    TFlagOption.Create('keepPrevious', AValues.GroupingKeepPrevious)], [],
    [TConfigurationMember<TArchitectureSettings>.Create('resolution', ReadResolution),
    TConfigurationMember<TArchitectureSettings>.Create('maxShare', ReadMaxShare),
    TConfigurationMember<TArchitectureSettings>.Create('minCohesion', ReadMinCohesion),
    TConfigurationMember<TArchitectureSettings>.Create('foundations', ReadFoundations)], AValues);
end;

/// <summary>Glied "scope".</summary>
procedure ReadScope(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TArchitectureSettings);
var
  mIndex: Integer;
begin
  if AReader.ExpectOneOf(AValue, ['project', 'projectGroup'],
    cTexts[TArchitectureSettingsText.ArchitectureScopeMustBeProject].Text, mIndex) then
  begin
    AValues.Scope := AValue.Value;
  end;
end;

/// <summary>Glied "centralUnits".</summary>
procedure ReadCentralUnits(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TArchitectureSettings);
begin
  AReader.ExpectInteger(AValue, 5, 100, cTexts[TArchitectureSettingsText.ArchitectureCentralUnitsMustBeA].Text,
    AValues.CentralUnits);
end;

/// <summary>Glied "exclude".</summary>
procedure ReadArchitectureExclude(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TArchitectureSettings);
var
  mItems: TArray<string>;
begin
  if AReader.ExpectStrings(AValue, 'architecture.exclude',
    cTexts[TArchitectureSettingsText.ArchitectureExcludeMustBeA].Text,
    mItems) then
  begin
    AValues.Exclude := mItems;
  end;
end;

/// <summary>Glied "baseline".</summary>
procedure ReadBaseline(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TArchitectureSettings);
var
  mText: string;
begin
  if AReader.ExpectString(AValue, 'architecture.baseline', mText) then
  begin
    AValues.Baseline := Trim(mText);
  end;
end;

/// <summary>Glied "failOn".</summary>
procedure ReadFailOn(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TArchitectureSettings);
const
  cDeviations: array[0..3] of string = ('newCycle', 'newCrossLink', 'subsystemChange', 'centralGrowth');
var
  mItem: Integer;
  mText: string;
begin
  if AValue.Kind <> TJsonKind.Array_ then
  begin
    AReader.ReportNode(AValue, cTexts[TArchitectureSettingsText.ArchitectureFailOnMustBeA].Text);
    Exit;
  end;
  AValues.FailOn := nil;
  for mItem := 0 to AValue.Count - 1 do
  begin
    if not AReader.ExpectString(AValue[mItem], 'architecture.failOn', mText) then
    begin
      Continue;
    end;
    if IndexStr(mText, cDeviations) >= 0 then
    begin
      AValues.FailOn := AValues.FailOn + [mText];
    end
    else
    begin
      AReader.ReportNode(AValue[mItem],
        cTexts[TArchitectureSettingsText.ArchitectureFailOnUnknownDeviationAllowed].Fmt([
        mText]));
    end;
  end;
end;

/// <summary>Leser des Abschnitts.</summary>
procedure ReadArchitecture(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
var
  mValues: TArchitectureSettings;
begin
  mValues := TArchitectureSettings.From(ASettings);
  TConfigurationPart<TArchitectureSettings>.Read(AReader, ANode, cSection,
    [TFlagOption.Create('enabled', mValues.Enabled),
    TFlagOption.Create('includeLibraryUnits', mValues.IncludeLibraryUnits),
    TFlagOption.Create('explainAssignment', mValues.ExplainAssignment)], [],
    [TConfigurationMember<TArchitectureSettings>.Create('scope', ReadScope),
    TConfigurationMember<TArchitectureSettings>.Create('centralUnits', ReadCentralUnits),
    TConfigurationMember<TArchitectureSettings>.Create('exclude', ReadArchitectureExclude),
    TConfigurationMember<TArchitectureSettings>.Create('baseline', ReadBaseline),
    TConfigurationMember<TArchitectureSettings>.Create('failOn', ReadFailOn),
    TConfigurationMember<TArchitectureSettings>.Create('grouping', ReadGrouping)], mValues);
  mValues.StoreIn(ASettings);
end;

/// <summary>Übernahme des Abschnitts bei der Schichtung: Die Datei ersetzt ihn ganz.</summary>
procedure TakeArchitecture(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  TArchitectureSettings.From(ASource).StoreIn(ATarget);
end;

const
  cRegistration: TConfigurationSection = (Section: 'architecture'; Read: ReadArchitecture; Take: TakeArchitecture);

initialization
  TAtlasTextTables.Add('Atlas.Common.Architecture.Settings', cTexts);
  TConfigurationSections.Add(cRegistration);

end.
