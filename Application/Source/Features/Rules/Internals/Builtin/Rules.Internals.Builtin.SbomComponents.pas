/// <summary>Regel sbom-component-incomplete: Bibliothek ohne Version oder Lizenz in der Stückliste.</summary>
/// <remarks>
/// sbom-component-incomplete (#3614): Eine Bibliothek, die das Programm einbindet und die weder im Projekt noch in
/// der Installation liegt, hat in der Stückliste keine Version oder keine Lizenz: weder erkannt (Git, Lizenzdatei)
/// noch in sbom.components von atlas.json eingetragen. Der Hinweis steht am Eintrag der .dpr, über den das
/// Programm die Bibliothek zuerst erreicht, nennt die Bibliothek, ihren Ordner, die Zahl der verwendeten Units und
/// die erkannte Lizenz. Die Korrektur „In atlas.json ergänzen“ legt einen Eintrag mit den erkannten Werten an; was
/// fehlt, bleibt leer zum Ausfüllen. Die Bibliotheken rechnet der Host (TRuleContext.Libraries) aus derselben
/// Stückliste wie --sbom; ohne ihn, live oder ohne Programm schweigt die Regel.
/// </remarks>
unit Rules.Internals.Builtin.SbomComponents;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry;

const
  cSbomComponentIncompleteRuleId = 'sbom-component-incomplete';

type
  TSbomComponentIncompleteRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Trägt die Regel TSbomComponentIncompleteRule in ARegistry ein.</summary>
procedure RegisterSbomComponentRules(ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Sbom.SettingsEdits,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Projects.PackageReader,
  Atlas.Common.Projects.Paths,
  Atlas.Text.Lines,
  Rules.Internals.Builtin.ProjectUnits,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Sbom.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TSbomComponentsText = (Title, NoVersion, NoLicense, NoVersionOrLicense, LicenseFoundIn, LicenseIs, AddIt,
    AddToSettings);

const
  cTexts: array[TSbomComponentsText] of TAtlasText = (
    (De: 'Bibliothek ohne Version oder Lizenz in der Stückliste.';
     En: 'Library without version or license in the SBOM.'),
    (De: 'Bibliothek "%s" (%s, %d verwendete Units) hat keine Version.';
     En: 'Library "%s" (%s, %d units used) has no version.'),
    (De: 'Bibliothek "%s" (%s, %d verwendete Units) hat keine Lizenz.';
     En: 'Library "%s" (%s, %d units used) has no license.'),
    (De: 'Bibliothek "%s" (%s, %d verwendete Units) hat weder Version noch Lizenz.';
     En: 'Library "%s" (%s, %d units used) has neither version nor license.'),
    (De: ' Lizenz gefunden: %s (%s).'; En: ' License found: %s (%s).'),
    (De: ' Lizenz: %s.'; En: ' License: %s.'),
    (De: ' Unter sbom.components in atlas.json ergänzen.'; En: ' Add it under sbom.components in atlas.json.'),
    (De: 'In atlas.json ergänzen'; En: 'Add to atlas.json'));

{$SCOPEDENUMS OFF}

const
  cConfigName = 'atlas.json';

/// <summary>Pfad der atlas.json im Ordner der Konfiguration, in dem die geprüfte Datei liegt (aus FileName und
/// RelativePath); '' ohne.</summary>
function ConfigFileOf(const AContext: TRuleContext): string;
var
  mRelative, mFileName: string;
begin
  Result := '';
  mRelative := StringReplace(AContext.RelativePath, '/', '\', [rfReplaceAll]);
  mFileName := StringReplace(AContext.FileName, '/', '\', [rfReplaceAll]);
  if (mRelative <> '') and (Length(mFileName) > Length(mRelative)) and
    SameText(Copy(mFileName, Length(mFileName) - Length(mRelative) + 1, MaxInt), mRelative) then
  begin
    Result := TProjectPaths.Combine(Copy(AContext.FileName, 1, Length(AContext.FileName) - Length(mRelative)),
      cConfigName);
  end;
end;

function MessageOf(const ALibrary: TCheckLibrary): string;
var
  mText: TSbomComponentsText;
begin
  mText := TSbomComponentsText.NoVersionOrLicense;
  if ALibrary.Version = '' then
  begin
    if ALibrary.License <> '' then
    begin
      mText := TSbomComponentsText.NoVersion;
    end;
  end
  else
  begin
    mText := TSbomComponentsText.NoLicense;
  end;
  Result := cTexts[mText].Fmt([ALibrary.Name, ALibrary.Folder, ALibrary.UnitCount]);
  if ALibrary.License <> '' then
  begin
    if ALibrary.LicenseFile <> '' then
    begin
      Result := Result + cTexts[TSbomComponentsText.LicenseFoundIn].Fmt([ALibrary.License, ALibrary.LicenseFile]);
    end
    else
    begin
      Result := Result + cTexts[TSbomComponentsText.LicenseIs].Fmt([ALibrary.License]);
    end;
  end;
  Result := Result + cTexts[TSbomComponentsText.AddIt].Text;
end;

/// <summary>Korrektur „In atlas.json ergänzen“: ein Eintrag in sbom.components mit den erkannten Werten; False
/// ohne lesbare atlas.json oder wenn sich ihr Text so nicht ergänzen lässt.</summary>
function SettingsFix(const AContext: TRuleContext; const ALibrary: TCheckLibrary; out AFix: TRuleFix): Boolean;
var
  mFile, mText: string;
  mEntry: TSbomComponentSetting;
  mEdit: TSbomSettingsEdit;
  mLines: TLineTable;
begin
  mFile := ConfigFileOf(AContext);
  Result := (mFile <> '') and (AContext.ProjectFiles <> nil) and AContext.ProjectFiles.ReadText(mFile, mText);
  if not Result then
  begin
    Exit;
  end;
  mEntry := Default(TSbomComponentSetting);
  mEntry.Match := ALibrary.Folder;
  mEntry.Name := ALibrary.Name;
  mEntry.Version := ALibrary.Version;
  mEntry.License := ALibrary.License;
  Result := TSbomSettingsEdits.AddComponent(mText, mEntry, mEdit);
  if not Result then
  begin
    Exit;
  end;
  mLines := TLineTable.Build(mText);
  AFix := TRuleFix.Create(cTexts[TSbomComponentsText.AddToSettings].Text,
    [TTextEdit.Create(TTextRange.Create(mLines.PositionAt(mEdit.Offset),
      mLines.PositionAt(mEdit.Offset + mEdit.Removed)), mEdit.NewText)]);
  AFix.FileName := mFile;
  AFix.FileBaseText := mText;
end;

procedure ReportLibrary(const AContext: TRuleContext; const AReport: IRuleReport; const ASource: TPackageSource;
  AEntry: Integer; const ALibrary: TCheckLibrary);
var
  mRange: TTextRange;
  mFix: TRuleFix;
begin
  mRange := ASource.NameRange;
  if AEntry >= 0 then
  begin
    mRange := ASource.Uses_[AEntry].Range;
  end;
  if SettingsFix(AContext, ALibrary, mFix) then
  begin
    AReport.Add(mRange, MessageOf(ALibrary), [mFix]);
  end
  else
  begin
    AReport.Add(mRange, MessageOf(ALibrary));
  end;
end;

{ TSbomComponentIncompleteRule }

function TSbomComponentIncompleteRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cSbomComponentIncompleteRuleId, TRuleSeverity.Hint,
    cTexts[TSbomComponentsText.Title].Text);
end;

procedure TSbomComponentIncompleteRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mLibraries: TArray<TCheckLibrary>;
  mEntries: TArray<Integer>;
  mSource: TPackageSource;
  mIndex: Integer;
begin
  if AContext.Libraries = nil then
  begin
    Exit;
  end;
  if not EntriesReaching(AContext,
    function: TArray<string>
    var
      mLibrary: TCheckLibrary;
    begin
      Result := nil;
      mLibraries := AContext.Libraries.Incomplete(AContext.FileName);
      for mLibrary in mLibraries do
      begin
        Result := Result + [mLibrary.Folder];
      end;
    end, mSource, mEntries) then
  begin
    Exit;
  end;
  for mIndex := 0 to High(mLibraries) do
  begin
    ReportLibrary(AContext, AReport, mSource, mEntries[mIndex], mLibraries[mIndex]);
  end;
end;

procedure RegisterSbomComponentRules(ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TSbomComponentIncompleteRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.SbomComponents', cTexts);

end.
