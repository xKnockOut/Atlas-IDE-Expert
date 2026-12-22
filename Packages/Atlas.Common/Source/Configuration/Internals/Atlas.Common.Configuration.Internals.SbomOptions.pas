/// <summary>Leser des Abschnitts sbom von atlas.json (#3614): Angaben zu Bibliotheken der Stückliste und
/// Lizenzregeln.</summary>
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
/// Adresse ohne https:// und ein Tag ohne oder mit unbekanntem Platzhalter sind Fehler.</remarks>
unit Atlas.Common.Configuration.Internals.SbomOptions;

interface

uses
  Atlas.Common.Configuration.Internals.Reader;

/// <summary>Abschnitte dieser Unit.</summary>
function SbomSections: TArray<TConfigurationSection>;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Internals.JsonTree,
  Atlas.Common.Licenses.Policy,
  Atlas.Common.Licenses.SpdxExpression,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TSbomOptionsText = (ComponentsMustBeAList, AComponentIsAnObject, UnknownEntryInAComponent,
    ComponentWithoutMatch, InvalidPurl, InvalidLicense, PatternsMustBeAList, InvalidPattern, UnknownPattern, UnknownDatabase,
    CacheHoursRange, KnownLibrariesMustBeAList, AKnownLibraryIsAnObject, KnownLibraryIncomplete, RepositoryAddress,
    TagWithoutVersion);

const
  cTexts: array[TSbomOptionsText] of TAtlasText = (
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
  AReader.ReportNode(AValue, cTexts[TSbomOptionsText.InvalidLicense].Fmt([mError]));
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
    AReader.ReportNode(AValue, cTexts[TSbomOptionsText.InvalidPurl].Fmt([AEntry.Purl]));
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
      cTexts[TSbomOptionsText.UnknownEntryInAComponent].Fmt([mKey]), False);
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
    AReader.ReportNode(ANode, cTexts[TSbomOptionsText.AComponentIsAnObject].Text);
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
    AReader.ReportNode(ANode, cTexts[TSbomOptionsText.ComponentWithoutMatch].Text);
  end;
end;

procedure ReadComponents(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ASettings: TServerSettings);
var
  mIndex: Integer;
  mEntry: TSbomComponentSetting;
begin
  if AValue.Kind <> TJsonKind.Array_ then
  begin
    AReader.ReportNode(AValue, cTexts[TSbomOptionsText.ComponentsMustBeAList].Text);
    Exit;
  end;
  ASettings.SbomComponents := nil;
  for mIndex := 0 to AValue.Count - 1 do
  begin
    if ReadComponent(AReader, AValue[mIndex], mEntry) then
    begin
      ASettings.SbomComponents := ASettings.SbomComponents + [mEntry];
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
    AReader.ReportNode(AValue, cTexts[TSbomOptionsText.PatternsMustBeAList].Fmt([AKey]));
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
      AReader.ReportNode(AValue[mIndex], cTexts[TSbomOptionsText.InvalidPattern].Fmt([mText]));
      Continue;
    end;
    if not TLicensePolicy.IsKnown(mText) then
    begin
      AReader.Report(AValue[mIndex].Start, AValue[mIndex].Stop, cTexts[TSbomOptionsText.UnknownPattern].Fmt([mText]),
        False);
    end;
    APatterns := APatterns + [mText];
  end;
end;

procedure ReadDeny(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ASettings: TServerSettings);
begin
  ReadPatterns(AReader, AValue, 'sbom.licenses.' + AKey, ASettings.SbomLicenseDeny);
end;

procedure ReadReview(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ASettings: TServerSettings);
begin
  ReadPatterns(AReader, AValue, 'sbom.licenses.' + AKey, ASettings.SbomLicenseReview);
end;

const
  cLicenseMembers: array[0..1] of TMemberOption = ((Key: 'deny'; Read: ReadDeny), (Key: 'review'; Read: ReadReview));

procedure ReadLicenses(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ASettings: TServerSettings);
begin
  ASettings.SbomLicenseDeny := nil;
  ASettings.SbomLicenseReview := nil;
  AReader.ReadObject(AValue, 'sbom.' + AKey, [], cLicenseMembers, ASettings);
end;

/// <summary>"vulnerabilities": off oder osv.</summary>
procedure ReadVulnerabilities(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ASettings: TServerSettings);
const
  cSources: array[0..1] of string = ('off', 'osv');
var
  mIndex: Integer;
begin
  if AReader.ExpectOneOf(AValue, cSources, cTexts[TSbomOptionsText.UnknownDatabase].Text, mIndex) then
  begin
    ASettings.SbomVulnerabilities := TSbomVulnerabilitySource(mIndex);
  end;
end;

/// <summary>"vulnerabilityCacheHours": ganze Stunden von 1 bis cMaxCacheHours.</summary>
procedure ReadCacheHours(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ASettings: TServerSettings);
var
  mHours: Integer;
begin
  if AReader.ExpectInteger(AValue, 1, cMaxCacheHours, cTexts[TSbomOptionsText.CacheHoursRange].Text, mHours) then
  begin
    ASettings.SbomVulnerabilityCacheHours := mHours;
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
    AReader.ReportNode(ANode, cTexts[TSbomOptionsText.AKnownLibraryIsAnObject].Text);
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
    AReader.ReportNode(ANode, cTexts[TSbomOptionsText.KnownLibraryIncomplete].Text);
  end
  else if not AEntry.Repository.StartsWith(cHttps, True) then
  begin
    AReader.ReportNode(ANode, cTexts[TSbomOptionsText.RepositoryAddress].Text);
  end
  else if not AEntry.HasValidTag then
  begin
    AReader.ReportNode(ANode, cTexts[TSbomOptionsText.TagWithoutVersion].Text);
  end
  else
  begin
    Result := True;
  end;
end;

/// <summary>"knownLibraries": Liste der DLLs; unbrauchbare Einträge fallen mit einem Fehler weg.</summary>
procedure ReadKnownLibraries(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ASettings: TServerSettings);
var
  mIndex: Integer;
  mEntry: TSbomKnownLibrarySetting;
begin
  ASettings.SbomKnownLibraries := nil;
  if AValue.Kind <> TJsonKind.Array_ then
  begin
    AReader.ReportNode(AValue, cTexts[TSbomOptionsText.KnownLibrariesMustBeAList].Text);
    Exit;
  end;
  for mIndex := 0 to AValue.Count - 1 do
  begin
    if ReadKnownLibrary(AReader, AValue[mIndex], mEntry) then
    begin
      ASettings.SbomKnownLibraries := ASettings.SbomKnownLibraries + [mEntry];
    end;
  end;
end;

const
  cSbomMembers: array[0..4] of TMemberOption = (
    (Key: 'components'; Read: ReadComponents), (Key: 'licenses'; Read: ReadLicenses),
    (Key: 'vulnerabilities'; Read: ReadVulnerabilities), (Key: 'vulnerabilityCacheHours'; Read: ReadCacheHours),
    (Key: 'knownLibraries'; Read: ReadKnownLibraries));

procedure ReadSbom(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
begin
  AReader.ReadObject(ANode, 'sbom', [], cSbomMembers, ASettings);
end;

procedure TakeSbom(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  ATarget.SbomComponents := ASource.SbomComponents;
  ATarget.SbomLicenseDeny := ASource.SbomLicenseDeny;
  ATarget.SbomLicenseReview := ASource.SbomLicenseReview;
  ATarget.SbomVulnerabilities := ASource.SbomVulnerabilities;
  ATarget.SbomVulnerabilityCacheHours := ASource.SbomVulnerabilityCacheHours;
  ATarget.SbomKnownLibraries := ASource.SbomKnownLibraries;
end;

const
  cSections: array[0..0] of TConfigurationSection = (
    (Section: 'sbom'; Read: ReadSbom; Take: TakeSbom)
  );

function SbomSections: TArray<TConfigurationSection>;
begin
  Result := SectionList(cSections);
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Configuration.Internals.SbomOptions', cTexts);

end.
