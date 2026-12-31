/// <summary>Einstellungen der Stückliste: Abschnitt sbom von atlas.json mit Angaben zu Bibliotheken und Lizenzregeln.
/// </summary>
/// <remarks>
/// Abschnitt "sbom" von atlas.json (#3614): Angaben zu Bibliotheken für die Stückliste (components). Ein Eintrag
/// nennt mit "match" den Ordner der Bibliothek (Glob, auch mit Makros wie $(BDSCatalogRepository)) und gibt
/// Name, Version, Lizenz, Lieferant und Paketkennung vor; sie gehen der Erkennung vor. Die Lizenz ist ein
/// SPDX-Ausdruck, ein ungültiger ist ein Fehler der Konfiguration. sbom gilt global und im Projekt; beim
/// Zusammensetzen der Ebenen werden beide Listen verbunden, die des Projekts vorn (TConfigurationParser.MergeText).
/// licenses (#3615) nennt mit deny und review Lizenzen als SPDX-Kennungen, am Ende mit * für "beginnt mit"; auch diese
/// Listen werden verbunden. Ein unbrauchbares Muster ist ein Fehler der Konfiguration, ein Muster, das auf keine
/// Kennung der SPDX-Liste passt (vermutlich ein Tippfehler), eine Warnung.
/// vulnerabilities (#3616) schaltet den Abgleich mit OSV.dev ein, vulnerabilityCacheHours sagt, wie lange eine Antwort
/// gilt, und knownLibraries nennt zu weiteren DLLs Git-Repository und Tag; ein Eintrag ohne die drei Angaben, eine
/// Adresse ohne https:// und ein Tag ohne oder mit unbekanntem Platzhalter sind Fehler. Die Unit meldet den
/// Abschnitt bei TConfigurationSections an; die Konfiguration kennt ihn sonst nicht.</remarks>
unit Atlas.Common.Sbom.Settings;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Sbom.Contract;

type
  /// <summary>Abschnitt sbom (#3614, #3615, #3616).</summary>
  TSbomSettings = record
    /// <summary>Angaben je Bibliothek für die Stückliste (sbom.components, #3614); Einträge des Projekts stehen vor
    /// denen der globalen Einstellungen (die Listen werden beim Zusammensetzen der Ebenen verbunden).</summary>
    Components: TArray<TSbomComponentSetting>;
    /// <summary>Lizenzen, die das Projekt nicht einbinden darf (sbom.licenses.deny, #3615): SPDX-Kennungen, am Ende
    /// mit * für "beginnt mit" (GPL-*); die Listen des Projekts und der globalen Einstellungen werden verbunden.
    /// </summary>
    LicenseDeny: TArray<string>;
    /// <summary>Lizenzen, die vor dem Ausliefern zu prüfen sind (sbom.licenses.review, #3615), Muster wie bei
    /// LicenseDeny.</summary>
    LicenseReview: TArray<string>;
    /// <summary>Abgleich der Komponenten mit einer Schwachstellen-Datenbank (sbom.vulnerabilities, #3616).</summary>
    Vulnerabilities: TSbomVulnerabilitySource;
    /// <summary>So lange gilt eine Antwort der Datenbank, in Stunden (sbom.vulnerabilityCacheHours, #3616).</summary>
    VulnerabilityCacheHours: Integer;
    /// <summary>Weitere DLLs mit Git-Repository und Tag (sbom.knownLibraries, #3616); Einträge des Projekts vor denen
    /// der globalen Einstellungen, alle vor der mitgelieferten Tabelle.</summary>
    KnownLibraries: TArray<TSbomKnownLibrarySetting>;
    /// <summary>Vorgaben: keine Angaben und Lizenzregeln, kein Abgleich mit Schwachstellen, Antworten gelten
    /// cDefaultVulnerabilityCacheHours Stunden.</summary>
    class function Default: TSbomSettings; static;
    /// <summary>Gelesene Werte aus ASettings; die Vorgaben, wenn keine Ebene den Abschnitt nennt.</summary>
    class function From(const ASettings: TServerSettings): TSbomSettings; static;
    /// <summary>Legt die Werte in ASettings ab; Kopien von ASettings behalten ihre.</summary>
    procedure StoreIn(var ASettings: TServerSettings);
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.JsonTree,
  Atlas.Common.Configuration.Reader,
  Atlas.Common.Configuration.Sections,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Licenses.Policy,
  Atlas.Common.Licenses.SpdxExpression;

const
  /// <summary>Schlüssel des Abschnitts in atlas.json.</summary>
  cSection = 'sbom';

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TSbomSettingsText =
    (ComponentsMustBeAList, AComponentIsAnObject, UnknownEntryInAComponent, ComponentWithoutMatch, InvalidPurl,
    InvalidLicense, PatternsMustBeAList, InvalidPattern, UnknownPattern, UnknownDatabase, CacheHoursRange,
    KnownLibrariesMustBeAList, AKnownLibraryIsAnObject, KnownLibraryIncomplete, RepositoryAddress, TagWithoutVersion);

const
  cTexts: array[TSbomSettingsText] of TAtlasText = (
    (De: '"sbom.components" muss eine Liste von Bibliotheken sein';
     En: '"sbom.components" must be a list of libraries'),
    (De: 'Eine Bibliothek ist ein Objekt mit "match", "name", "version", "license", "supplier" und "purl"';
     En: 'A library is an object with "match", "name", "version", "license", "supplier" and "purl"'),
    (De: 'Unbekannte Angabe "%s" in einer Bibliothek'; En: 'Unknown entry "%s" in a library'),
    (De: 'Bibliothek ohne "match" (Ordner der Bibliothek, z. B. "C:\\Komponenten\\SynEdit\\**")';
     En: 'Library without "match" (folder of the library, e.g. "C:\\Components\\SynEdit\\**")'),
    (De: '"purl" beginnt mit "pkg:" (z. B. "pkg:github/pyscripter/synedit@2.1.6"), nicht: %s';
     En: '"purl" starts with "pkg:" (e.g. "pkg:github/pyscripter/synedit@2.1.6"), not: %s'),
    (De: '"license" ist kein SPDX-Ausdruck: %s'; En: '"license" is not an SPDX expression: %s'),
    (De: '"%s" muss eine Liste von SPDX-Kennungen sein, am Ende mit * (z. B. "GPL-*")';
     En: '"%s" must be a list of SPDX ids, with * at the end (e.g. "GPL-*")'),
    (De: '"%s" ist keine Kennung mit * am Ende (z. B. "GPL-*", "LGPL-2.1-only"): kein Leerzeichen, * nur am Ende';
     En: '"%s" is not an id with * at the end (e.g. "GPL-*", "LGPL-2.1-only"): no spaces, * only at the end'),
    (De: '"%s" passt auf keine Kennung der SPDX-Lizenzliste'; En: '"%s" matches no id of the SPDX license list'),
    (De: '"sbom.vulnerabilities" muss "off" oder "osv" sein'; En: '"sbom.vulnerabilities" must be "off" or "osv"'),
    (De: '"sbom.vulnerabilityCacheHours" muss eine ganze Zahl von 1 bis 8760 sein';
     En: '"sbom.vulnerabilityCacheHours" must be an integer from 1 to 8760'),
    (De: '"sbom.knownLibraries" muss eine Liste von DLLs sein'; En: '"sbom.knownLibraries" must be a list of DLLs'),
    (De: 'Eine DLL ist ein Objekt mit "file", "product", "repository" und "tag"';
     En: 'A DLL is an object with "file", "product", "repository" and "tag"'),
    (De: 'DLL ohne "file", "repository" oder "tag" (z. B. "zlib1.dll", "https://github.com/madler/zlib", "v{version}")';
     En: 'DLL without "file", "repository" or "tag" (e.g. "zlib1.dll", "https://github.com/madler/zlib", "v{version}")'),
    (De: '"repository" muss mit https:// beginnen'; En: '"repository" must start with https://'),
    (De: '"tag" braucht einen Platzhalter für die Version: {version}, {major}, {minor}, {patch} oder {build}';
     En: '"tag" needs a placeholder for the version: {version}, {major}, {minor}, {patch} or {build}'));

{$SCOPEDENUMS OFF}

{ TSbomSettings }

class function TSbomSettings.Default: TSbomSettings;
begin
  Result := System.Default(TSbomSettings);
  Result.Vulnerabilities := TSbomVulnerabilitySource.Off;
  Result.VulnerabilityCacheHours := cDefaultVulnerabilityCacheHours;
end;

class function TSbomSettings.From(const ASettings: TServerSettings): TSbomSettings;
begin
  Result := TConfigurationPart<TSbomSettings>.Get(ASettings, cSection, TSbomSettings.Default);
end;

procedure TSbomSettings.StoreIn(var ASettings: TServerSettings);
begin
  TConfigurationPart<TSbomSettings>.Put(ASettings, cSection, Self);
end;

const
  /// <summary>Höchstwert von vulnerabilityCacheHours: ein Jahr.</summary>
  cMaxCacheHours = 8760;
  cHttps = 'https://';
  cPurlScheme = 'pkg:';

/// <summary>"license": SPDX-Ausdruck in der Schreibweise der SPDX-Liste; ein ungültiger ist ein Fehler.</summary>
procedure ReadLicense(AReader: TConfigurationReader; AValue: TJsonNode; var AEntry: TSbomComponentSetting);
var
  mText, mError: string;
begin
  if not AReader.ExpectString(AValue, 'license', mText) then
  begin
    Exit;
  end;
  mText := Trim(mText);
  if mText = '' then
  begin
    Exit;
  end;
  if TSpdxExpression.Parse(mText, AEntry.License, mError) then
  begin
    Exit;
  end;
  AEntry.License := '';
  AReader.ReportNode(AValue, cTexts[TSbomSettingsText.InvalidLicense].Fmt([mError]));
end;

/// <summary>"purl": Package-URL; eine Angabe ohne pkg: ist ein Fehler und fällt weg, OSV.dev lehnte sie ab.</summary>
procedure ReadPurl(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AEntry: TSbomComponentSetting);
var
  mText: string;
begin
  if not AReader.ExpectString(AValue, AKey, mText) then
  begin
    Exit;
  end;
  AEntry.Purl := Trim(mText);
  if (AEntry.Purl <> '') and not AEntry.Purl.StartsWith(cPurlScheme, True) then
  begin
    AReader.ReportNode(AValue, cTexts[TSbomSettingsText.InvalidPurl].Fmt([AEntry.Purl]));
    AEntry.Purl := '';
  end;
end;

/// <summary>Glied AIndex einer Bibliothek.</summary>
procedure ReadComponentMember(AReader: TConfigurationReader; ANode: TJsonNode; AIndex: Integer;
  var AEntry: TSbomComponentSetting);
var
  mKey: string;
begin
  mKey := ANode.Keys[AIndex];
  if mKey = 'match' then
  begin
    AReader.ExpectString(ANode[AIndex], mKey, AEntry.Match);
  end
  else if mKey = 'name' then
  begin
    AReader.ExpectString(ANode[AIndex], mKey, AEntry.Name);
  end
  else if mKey = 'version' then
  begin
    AReader.ExpectString(ANode[AIndex], mKey, AEntry.Version);
  end
  else if mKey = 'license' then
  begin
    ReadLicense(AReader, ANode[AIndex], AEntry);
  end
  else if mKey = 'supplier' then
  begin
    AReader.ExpectString(ANode[AIndex], mKey, AEntry.Supplier);
  end
  else if mKey = 'purl' then
  begin
    ReadPurl(AReader, ANode[AIndex], mKey, AEntry);
  end
  else
  begin
    AReader.Report(ANode.KeyStarts[AIndex], ANode.KeyStarts[AIndex] + Length(mKey) + 2,
      cTexts[TSbomSettingsText.UnknownEntryInAComponent].Fmt([mKey]), False);
  end;
end;

/// <summary>Ein Eintrag von sbom.components; False, wenn er unbrauchbar ist (kein Objekt, ohne "match").</summary>
function ReadComponent(AReader: TConfigurationReader; ANode: TJsonNode; out AEntry: TSbomComponentSetting): Boolean;
var
  mIndex: Integer;
begin
  AEntry := Default(TSbomComponentSetting);
  if ANode.Kind <> TJsonKind.Object_ then
  begin
    AReader.ReportNode(ANode, cTexts[TSbomSettingsText.AComponentIsAnObject].Text);
    Exit(False);
  end;
  for mIndex := 0 to ANode.Count - 1 do
  begin
    ReadComponentMember(AReader, ANode, mIndex, AEntry);
  end;
  AEntry.Match := Trim(AEntry.Match);
  AEntry.Name := Trim(AEntry.Name);
  AEntry.Version := Trim(AEntry.Version);
  AEntry.Supplier := Trim(AEntry.Supplier);
  Result := AEntry.Match <> '';
  if not Result then
  begin
    AReader.ReportNode(ANode, cTexts[TSbomSettingsText.ComponentWithoutMatch].Text);
  end;
end;

/// <summary>Glied "components": Angaben zu Bibliotheken; unbrauchbare fallen mit einem Fehler weg.</summary>
procedure ReadComponents(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TSbomSettings);
var
  mIndex: Integer;
  mEntry: TSbomComponentSetting;
begin
  if AValue.Kind <> TJsonKind.Array_ then
  begin
    AReader.ReportNode(AValue, cTexts[TSbomSettingsText.ComponentsMustBeAList].Text);
    Exit;
  end;
  AValues.Components := nil;
  for mIndex := 0 to AValue.Count - 1 do
  begin
    if ReadComponent(AReader, AValue[mIndex], mEntry) then
    begin
      AValues.Components := AValues.Components + [mEntry];
    end;
  end;
end;

/// <summary>Muster der Liste AValue (deny oder review): brauchbare Kennungen mit * am Ende; ein unbrauchbares Muster
/// ist ein Fehler, ein unbekanntes eine Warnung (es bleibt in der Liste).</summary>
procedure ReadPatterns(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  out APatterns: TArray<string>);
var
  mIndex: Integer;
  mText: string;
begin
  APatterns := nil;
  if AValue.Kind <> TJsonKind.Array_ then
  begin
    AReader.ReportNode(AValue, cTexts[TSbomSettingsText.PatternsMustBeAList].Fmt([AKey]));
    Exit;
  end;
  for mIndex := 0 to AValue.Count - 1 do
  begin
    if not AReader.ExpectString(AValue[mIndex], AKey, mText) then
    begin
      Continue;
    end;
    mText := Trim(mText);
    if not TLicensePolicy.IsPattern(mText) then
    begin
      AReader.ReportNode(AValue[mIndex], cTexts[TSbomSettingsText.InvalidPattern].Fmt([mText]));
      Continue;
    end;
    if not TLicensePolicy.IsKnown(mText) then
    begin
      AReader.Report(AValue[mIndex].Start, AValue[mIndex].Stop, cTexts[TSbomSettingsText.UnknownPattern].Fmt([mText]),
        False);
    end;
    APatterns := APatterns + [mText];
  end;
end;

/// <summary>Glied "deny" von licenses.</summary>
procedure ReadDeny(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TSbomSettings);
begin
  ReadPatterns(AReader, AValue, 'sbom.licenses.' + AKey, AValues.LicenseDeny);
end;

/// <summary>Glied "review" von licenses.</summary>
procedure ReadReview(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TSbomSettings);
begin
  ReadPatterns(AReader, AValue, 'sbom.licenses.' + AKey, AValues.LicenseReview);
end;

/// <summary>Glied "licenses": deny und review.</summary>
procedure ReadLicenses(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TSbomSettings);
begin
  AValues.LicenseDeny := nil;
  AValues.LicenseReview := nil;
  TConfigurationPart<TSbomSettings>.Read(AReader, AValue, 'sbom.' + AKey, [], [],
    [TConfigurationMember<TSbomSettings>.Create('deny', ReadDeny),
    TConfigurationMember<TSbomSettings>.Create('review', ReadReview)], AValues);
end;

/// <summary>"vulnerabilities": off oder osv.</summary>
procedure ReadVulnerabilities(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TSbomSettings);
const
  cSources: array[0..1] of string = ('off', 'osv');
var
  mIndex: Integer;
begin
  if AReader.ExpectOneOf(AValue, cSources, cTexts[TSbomSettingsText.UnknownDatabase].Text, mIndex) then
  begin
    AValues.Vulnerabilities := TSbomVulnerabilitySource(mIndex);
  end;
end;

/// <summary>"vulnerabilityCacheHours": ganze Stunden von 1 bis cMaxCacheHours.</summary>
procedure ReadCacheHours(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TSbomSettings);
var
  mHours: Integer;
begin
  if AReader.ExpectInteger(AValue, 1, cMaxCacheHours, cTexts[TSbomSettingsText.CacheHoursRange].Text, mHours) then
  begin
    AValues.VulnerabilityCacheHours := mHours;
  end;
end;

/// <summary>Glied AIndex einer DLL aus sbom.knownLibraries.</summary>
procedure ReadKnownLibraryMember(AReader: TConfigurationReader; ANode: TJsonNode; AIndex: Integer;
  var AEntry: TSbomKnownLibrarySetting);
var
  mKey: string;
begin
  mKey := ANode.Keys[AIndex];
  if mKey = 'file' then
  begin
    AReader.ExpectString(ANode[AIndex], mKey, AEntry.FileMask);
  end
  else if mKey = 'product' then
  begin
    AReader.ExpectString(ANode[AIndex], mKey, AEntry.Product);
  end
  else if mKey = 'repository' then
  begin
    AReader.ExpectString(ANode[AIndex], mKey, AEntry.Repository);
  end
  else if mKey = 'tag' then
  begin
    AReader.ExpectString(ANode[AIndex], mKey, AEntry.Tag);
  end
  else
  begin
    AReader.ReportUnknown(ANode, AIndex, 'sbom.knownLibraries');
  end;
end;

/// <summary>Ein Eintrag von sbom.knownLibraries; False, wenn er unbrauchbar ist. Ohne "product" gilt der Dateiname.
/// </summary>
function ReadKnownLibrary(AReader: TConfigurationReader; ANode: TJsonNode; out AEntry: TSbomKnownLibrarySetting):
  Boolean;
var
  mIndex: Integer;
begin
  AEntry := Default(TSbomKnownLibrarySetting);
  Result := ANode.Kind = TJsonKind.Object_;
  if not Result then
  begin
    AReader.ReportNode(ANode, cTexts[TSbomSettingsText.AKnownLibraryIsAnObject].Text);
    Exit;
  end;
  for mIndex := 0 to ANode.Count - 1 do
  begin
    ReadKnownLibraryMember(AReader, ANode, mIndex, AEntry);
  end;
  AEntry.FileMask := Trim(AEntry.FileMask);
  AEntry.Product := Trim(AEntry.Product);
  AEntry.Repository := Trim(AEntry.Repository);
  AEntry.Tag := Trim(AEntry.Tag);
  if AEntry.Product = '' then
  begin
    AEntry.Product := AEntry.FileMask;
  end;
  Result := False;
  if (AEntry.FileMask = '') or (AEntry.Repository = '') or (AEntry.Tag = '') then
  begin
    AReader.ReportNode(ANode, cTexts[TSbomSettingsText.KnownLibraryIncomplete].Text);
  end
  else if not AEntry.Repository.StartsWith(cHttps, True) then
  begin
    AReader.ReportNode(ANode, cTexts[TSbomSettingsText.RepositoryAddress].Text);
  end
  else if not AEntry.HasValidTag then
  begin
    AReader.ReportNode(ANode, cTexts[TSbomSettingsText.TagWithoutVersion].Text);
  end
  else
  begin
    Result := True;
  end;
end;

/// <summary>"knownLibraries": Liste der DLLs; unbrauchbare Einträge fallen mit einem Fehler weg.</summary>
procedure ReadKnownLibraries(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TSbomSettings);
var
  mIndex: Integer;
  mEntry: TSbomKnownLibrarySetting;
begin
  AValues.KnownLibraries := nil;
  if AValue.Kind <> TJsonKind.Array_ then
  begin
    AReader.ReportNode(AValue, cTexts[TSbomSettingsText.KnownLibrariesMustBeAList].Text);
    Exit;
  end;
  for mIndex := 0 to AValue.Count - 1 do
  begin
    if ReadKnownLibrary(AReader, AValue[mIndex], mEntry) then
    begin
      AValues.KnownLibraries := AValues.KnownLibraries + [mEntry];
    end;
  end;
end;

/// <summary>Leser des Abschnitts.</summary>
procedure ReadSbom(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
var
  mValues: TSbomSettings;
begin
  mValues := TSbomSettings.From(ASettings);
  TConfigurationPart<TSbomSettings>.Read(AReader, ANode, cSection, [], [],
    [TConfigurationMember<TSbomSettings>.Create('components', ReadComponents),
    TConfigurationMember<TSbomSettings>.Create('licenses', ReadLicenses),
    TConfigurationMember<TSbomSettings>.Create('vulnerabilities', ReadVulnerabilities),
    TConfigurationMember<TSbomSettings>.Create('vulnerabilityCacheHours', ReadCacheHours),
    TConfigurationMember<TSbomSettings>.Create('knownLibraries', ReadKnownLibraries)], mValues);
  mValues.StoreIn(ASettings);
end;

/// <summary>Übernahme des Abschnitts bei der Schichtung: Die Datei ersetzt ihn ganz.</summary>
procedure TakeSbom(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  TSbomSettings.From(ASource).StoreIn(ATarget);
end;

const
  cRegistration: TConfigurationSection = (Section: 'sbom'; Read: ReadSbom; Take: TakeSbom);

initialization
  TAtlasTextTables.Add('Atlas.Common.Sbom.Settings', cTexts);
  TConfigurationSections.Add(cRegistration);

end.
