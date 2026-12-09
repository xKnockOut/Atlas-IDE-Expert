unit Atlas.Common.Configuration.Internals.SbomOptions;

// Abschnitt "sbom" von atlas.json (#3614): Angaben zu Bibliotheken für die Stückliste (components). Ein Eintrag
// nennt mit "match" den Ordner der Bibliothek (Glob, auch mit Makros wie $(BDSCatalogRepository)) und gibt
// Name, Version, Lizenz, Lieferant und Paketkennung vor; sie gehen der Erkennung vor. Die Lizenz ist ein
// SPDX-Ausdruck, ein ungültiger ist ein Fehler der Konfiguration. sbom gilt global und im Projekt; beim
// Zusammensetzen der Ebenen werden beide Listen verbunden, die des Projekts vorn (TConfigurationParser.MergeText).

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
  Atlas.Common.Licenses.SpdxExpression,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TSbomOptionsText = (ComponentsMustBeAList, AComponentIsAnObject, UnknownEntryInAComponent,
    ComponentWithoutMatch, InvalidLicense);

const
  cTexts: array[TSbomOptionsText] of TAtlasText = (
    (De: '"sbom.components" muss eine Liste von Bibliotheken sein';
     En: '"sbom.components" must be a list of libraries'),
    (De: 'Eine Bibliothek ist ein Objekt mit "match", "name", "version", "license", "supplier" und "purl"';
     En: 'A library is an object with "match", "name", "version", "license", "supplier" and "purl"'),
    (De: 'Unbekannte Angabe "%s" in einer Bibliothek'; En: 'Unknown entry "%s" in a library'),
    (De: 'Bibliothek ohne "match" (Ordner der Bibliothek, z. B. "C:\\Komponenten\\SynEdit\\**")';
     En: 'Library without "match" (folder of the library, e.g. "C:\\Components\\SynEdit\\**")'),
    (De: '"license" ist kein SPDX-Ausdruck: %s'; En: '"license" is not an SPDX expression: %s'));

{$SCOPEDENUMS OFF}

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
    AReader.ExpectString(ANode[AIndex], mKey, AEntry.Purl);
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
  AEntry.Purl := Trim(AEntry.Purl);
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

const
  cSbomMembers: array[0..0] of TMemberOption = ((Key: 'components'; Read: ReadComponents));

procedure ReadSbom(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
begin
  AReader.ReadObject(ANode, 'sbom', [], cSbomMembers, ASettings);
end;

procedure TakeSbom(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  ATarget.SbomComponents := ASource.SbomComponents;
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
