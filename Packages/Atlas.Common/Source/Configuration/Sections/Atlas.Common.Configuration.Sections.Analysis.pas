/// <summary>Leser des Abschnitts index von atlas.json: Umfang und Zwischenspeicher des Index.</summary>
/// <remarks>
/// Die Abschnitte der einzelnen Auswertungen (architecture, hotspots, query, queries) melden deren Features
/// an.</remarks>
unit Atlas.Common.Configuration.Sections.Analysis;

interface

uses
  Atlas.Common.Configuration.Reader;

/// <summary>Abschnitte dieser Unit.</summary>
function AnalysisSections: TArray<TConfigurationSection>;

implementation

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.JsonTree,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TAnalysisOptionsText = (IndexCacheMaxAgeDaysMustBeA, IndexCacheMaxMbMustBeA, IndexExcludeMustBeA);

const
  cTexts: array[TAnalysisOptionsText] of TAtlasText = (
    (De: '"index.cacheMaxAgeDays" muss eine ganze Zahl von 0 bis 3650 sein';
     En: '"index.cacheMaxAgeDays" must be a whole number from 0 to 3650'),
    (De: '"index.cacheMaxMb" muss eine ganze Zahl von 0 bis 1048576 sein';
     En: '"index.cacheMaxMb" must be a whole number from 0 to 1048576'),
    (De: '"index.exclude" muss eine Liste von Mustern sein'; En: '"index.exclude" must be a list of patterns'));

{$SCOPEDENUMS OFF}

{ index }

procedure ReadCacheMaxAge(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ASettings: TServerSettings);
begin
  AReader.ExpectInteger(AValue, 0, 3650, cTexts[TAnalysisOptionsText.IndexCacheMaxAgeDaysMustBeA].Text,
    ASettings.IndexCacheMaxAgeDays);
end;

procedure ReadCacheMaxMb(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ASettings: TServerSettings);
begin
  AReader.ExpectInteger(AValue, 0, 1048576, cTexts[TAnalysisOptionsText.IndexCacheMaxMbMustBeA].Text,
    ASettings.IndexCacheMaxMb);
end;

procedure ReadIndexExclude(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ASettings: TServerSettings);
var
  mItems: TArray<string>;
begin
  if AReader.ExpectStrings(AValue, 'index.exclude', cTexts[TAnalysisOptionsText.IndexExcludeMustBeA].Text, mItems) then
  begin
    ASettings.IndexExclude := mItems;
  end;
end;

const
  cIndexMembers: array[0..2] of TMemberOption = ((Key: 'cacheMaxAgeDays'; Read: ReadCacheMaxAge),
    (Key: 'cacheMaxMb'; Read: ReadCacheMaxMb), (Key: 'exclude'; Read: ReadIndexExclude));

procedure ReadIndex(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
begin
  AReader.ReadObject(ANode, 'index', [TFlagOption.Create('projectGroup', ASettings.IndexProjectGroup),
    TFlagOption.Create('searchPaths', ASettings.IndexSearchPaths),
    TFlagOption.Create('libraryPaths', ASettings.IndexLibraryPaths),
    TFlagOption.Create('libraryNames', ASettings.IndexLibraryNames),
    TFlagOption.Create('usages', ASettings.IndexUsages),
    TFlagOption.Create('coverage', ASettings.IndexCoverage),
    TFlagOption.Create('removeOrphans', ASettings.IndexRemoveOrphans)], cIndexMembers, ASettings);
end;

procedure TakeIndex(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  ATarget.IndexProjectGroup := ASource.IndexProjectGroup;
  ATarget.IndexSearchPaths := ASource.IndexSearchPaths;
  ATarget.IndexLibraryPaths := ASource.IndexLibraryPaths;
  ATarget.IndexLibraryNames := ASource.IndexLibraryNames;
  ATarget.IndexUsages := ASource.IndexUsages;
  ATarget.IndexCoverage := ASource.IndexCoverage;
  ATarget.IndexExclude := ASource.IndexExclude;
  ATarget.IndexRemoveOrphans := ASource.IndexRemoveOrphans;
  ATarget.IndexCacheMaxAgeDays := ASource.IndexCacheMaxAgeDays;
  ATarget.IndexCacheMaxMb := ASource.IndexCacheMaxMb;
end;

{ architecture.grouping }

const
  cSections: array[0..0] of TConfigurationSection = (
    (Section: 'index'; Read: ReadIndex; Take: TakeIndex)
  );

function AnalysisSections: TArray<TConfigurationSection>;
begin
  Result := SectionList(cSections);
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Configuration.Sections.Analysis', cTexts);

end.
