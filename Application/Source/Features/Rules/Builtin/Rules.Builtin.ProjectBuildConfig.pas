/// <summary>Bau-Einstellungen der .dproj: geteilte Ausgabeordner und Release mit Debug-Einstellungen.</summary>
/// <remarks>
/// Bau-Einstellungen der .dproj (#3484, #3485), gemeldet am Projektnamen der .dpr bzw. .dpk:
///   project-output-shared  Zwei Plattformen (Fall platforms, Vorgabe) bzw. zwei Konfigurationen einer Plattform
///                          (Fall configurations) schreiben in denselben Ausgabeordner (Option paths, Vorgabe
///                          DCC_DcuOutput, DCC_ExeOutput, DCC_BplOutput, DCC_DcpOutput), ausgewertet je
///                          Konfiguration und Plattform mit Vererbung, $(Platform) und $(Config) eingesetzt. Ordner mit
///                          unbekannten Makros zählen nicht. Korrektur: \$(Platform)\$(Config) an den Wert der
///                          Basiskonfiguration hängen, wenn er dort steht und danach getrennt wird.
///   release-config-debug   Eine Konfiguration aus Option configurations (Vorgabe Release) setzt Debug-Werte (Option
///                          settings): Optimierung aus, Assertions an, volle Debug-Informationen (2; 1 = nur
///                          Zeilennummern zählt nicht), lokale Symbole, Debug-DCUs.
///                          Nur ausdrücklich gesetzte Werte zählen (mit Vererbung), nicht die Vorgaben des Compilers.
///                          Korrektur: Release-Werte in der PropertyGroup der Konfiguration setzen, wenn das alle
///                          Plattformen behebt.
/// Ohne .dproj, ohne ReadFile oder bei ungültigem XML schweigen die Regeln.
/// </remarks>
unit Rules.Builtin.ProjectBuildConfig;

interface

uses
  Atlas.Common.Projects.Contract,
  Rules.Contract,
  Rules.Registry;

const
  cProjectOutputSharedRuleId = 'project-output-shared';
  cReleaseConfigDebugRuleId = 'release-config-debug';

type
  TProjectOutputSharedRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

  TReleaseConfigDebugRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Die .dproj AText (Datei AFileName) für alle Konfigurationen und Plattformen ausgewertet; Makros in den
/// Werten von AProperties, die die Datei nicht setzt, bleiben stehen (auch für release-build-events).</summary>
function ReadBuildTargets(const AFileName, AText: string; const AProperties: TArray<string>): TArray<TProjectInfo>;

/// <summary>Meldet project-output-shared und release-config-debug in ARegistry an.</summary>
procedure RegisterProjectBuildConfigRules(ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Text.Arrays,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Projects.DprojEditor,
  Atlas.Common.Projects.DprojReader,
  Atlas.Common.Projects.PackageReader,
  Atlas.Common.Projects.Paths,
  Rules.Builtin.ProjectFiles,
  Rules.Builtin.Unresolved,
  Rules.Builtin.Unresolved.UsesUnitNotFound;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TBuildConfigText = (OutputTitle, PlatformsShare, ConfigsShare, OutputFix, Units, Programs, Packages, Dcps, Files,
    ReleaseTitle, ReleaseDebug, ReleaseFix, Optimization, Assertions, DebugInformation, LocalSymbols, DebugDcus,
    AndWord);

  /// <summary>Was an einem geteilten Ordner gemeldet wird.</summary>
  TShareKind = (None, Platforms, Configs);

const
  cTexts: array[TBuildConfigText] of TAtlasText = (
    (De: 'Plattformen teilen sich den Ausgabeordner'; En: 'Platforms share the output folder'),
    (De: '%s schreiben %s in denselben Ordner %s; eine Plattform überschreibt die Dateien der anderen.';
     En: '%s write %s to the same folder %s; one platform overwrites the files of the other.'),
    (De: '%s schreiben %s in denselben Ordner %s; eine Konfiguration überschreibt die Dateien der anderen.';
     En: '%s write %s to the same folder %s; one configuration overwrites the files of the other.'),
    (De: '%s an %s in %s anhängen'; En: 'Append %s to %s in %s'),
    (De: 'ihre Units'; En: 'their units'),
    (De: 'ihre Programme'; En: 'their programs'),
    (De: 'ihre Packages'; En: 'their packages'),
    (De: 'ihre .dcp-Dateien'; En: 'their .dcp files'),
    (De: 'ihre Dateien (%s)'; En: 'their files (%s)'),
    (De: 'Release-Konfiguration mit Debug-Einstellungen'; En: 'Release configuration with debug settings'),
    (De: '%s baut mit %s.'; En: '%s builds with %s.'),
    (De: 'Release-Werte für %s in %s setzen'; En: 'Set release values for %s in %s'),
    (De: 'Optimierung aus'; En: 'optimization off'),
    (De: 'Assertions an'; En: 'assertions on'),
    (De: 'Debug-Informationen'; En: 'debug information'),
    (De: 'lokalen Symbolen'; En: 'local symbols'),
    (De: 'Debug-DCUs'; En: 'debug DCUs'),
    (De: ' und '; En: ' and '));

type
  /// <summary>Eine Debug-Einstellung von release-config-debug: Name in Option settings, Eigenschaft der .dproj,
  /// Text der Meldung und Wert der Korrektur.</summary>
  TDebugSetting = record
    Name: string;
    PropertyName: string;
    Text: TBuildConfigText;
    ReleaseValue: string;
  end;

const
  cSettings: array[0..4] of TDebugSetting = (
    (Name: 'optimization'; PropertyName: 'DCC_Optimize'; Text: TBuildConfigText.Optimization; ReleaseValue: 'true'),
    (Name: 'assertions'; PropertyName: 'DCC_AssertionsAtRuntime'; Text: TBuildConfigText.Assertions;
     ReleaseValue: 'false'),
    (Name: 'debug-information'; PropertyName: 'DCC_DebugInformation'; Text: TBuildConfigText.DebugInformation;
     ReleaseValue: '0'),
    (Name: 'local-symbols'; PropertyName: 'DCC_LocalDebugSymbols'; Text: TBuildConfigText.LocalSymbols;
     ReleaseValue: 'false'),
    (Name: 'debug-dcus'; PropertyName: 'DCC_DebugDCUs'; Text: TBuildConfigText.DebugDcus; ReleaseValue: 'false'));

{$SCOPEDENUMS OFF}

type
  /// <summary>Ausgewertete .dproj je Konfiguration und Plattform.</summary>
  TBuildTargets = TArray<TProjectInfo>;

  /// <summary>Ein Ausgabeordner einer Liste und die Ziele, die dorthin schreiben.</summary>
  TOutputGroup = record
    Folder: string;
    Path: string;
    Targets: TArray<Integer>;
  end;

/// <summary>AValues, ohne Einträge die Vorgabe der Datei ('').</summary>
function OrDefault(const AValues: TArray<string>): TArray<string>;
begin
  Result := AValues;
  if Result = nil then
  begin
    Result := TArray<string>.Create('');
  end;
end;

/// <summary>AItems als "A, B und C".</summary>
function JoinWithAnd(const AItems: TArray<string>): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to High(AItems) do
  begin
    if mIndex > 0 then
    begin
      if mIndex = High(AItems) then
      begin
        Result := Result + cTexts[TBuildConfigText.AndWord].Text;
      end
      else
      begin
        Result := Result + ', ';
      end;
    end;
    Result := Result + AItems[mIndex];
  end;
end;

/// <summary>AValue an AList anhängen, wenn es noch fehlt (ohne Groß-/Kleinschreibung).</summary>
procedure AddOnce(var AList: TArray<string>; const AValue: string);
begin
  if IndexText(AValue, AList) < 0 then
  begin
    AList := AList + [AValue];
  end;
end;

/// <summary>Makros $(Name) in den Werten der Eigenschaften AProperties von AText, außer Platform und Config, je
/// als Name=$(Name) vorbelegt: Was die .dproj nicht selbst setzt (Umgebung wie $(BDSCOMMONDIR)), bleibt so stehen
/// statt leer zu werden. Verweise auf AProperties selbst ($(PostBuildEvent) in PostBuildEvent) meinen den geerbten Wert
/// und fehlen; vorbelegt gälte die Eigenschaft auch dort als gesetzt, wo sie nicht steht.</summary>
function KeptMacros(const AText: string; const AProperties: TArray<string>): TArray<TPair<string, string>>;
var
  mProperty, mValue, mName: string;
  mOpen, mClose, mMacro, mEnd: Integer;
  mNames: TArray<string>;
begin
  mNames := nil;
  for mProperty in AProperties do
  begin
    mOpen := Pos('<' + mProperty + '>', AText);
    while mOpen > 0 do
    begin
      mClose := Pos('</' + mProperty + '>', AText, mOpen);
      if mClose = 0 then
      begin
        Break;
      end;
      mValue := Copy(AText, mOpen + Length(mProperty) + 2, mClose - mOpen - Length(mProperty) - 2);
      mMacro := Pos('$(', mValue);
      while mMacro > 0 do
      begin
        mEnd := Pos(')', mValue, mMacro);
        if mEnd = 0 then
        begin
          Break;
        end;
        mName := Copy(mValue, mMacro + 2, mEnd - mMacro - 2);
        if not SameText(mName, 'Platform') and not SameText(mName, 'Config') and
          (IndexText(mName, AProperties) < 0) then
        begin
          AddOnce(mNames, mName);
        end;
        mMacro := Pos('$(', mValue, mEnd);
      end;
      mOpen := Pos('<' + mProperty + '>', AText, mClose);
    end;
  end;
  Result := nil;
  for mName in mNames do
  begin
    Result := Result + [TPair<string, string>.Create(mName, '$(' + mName + ')')];
  end;
end;

function ReadBuildTargets(const AFileName, AText: string; const AProperties: TArray<string>): TArray<TProjectInfo>;
var
  mBase: TProjectInfo;
  mConfig, mPlatform: string;
  mOptions: TDprojOptions;
  mKept: TArray<TPair<string, string>>;
begin
  Result := nil;
  mKept := KeptMacros(AText, AProperties);
  mBase := TDprojReader.Read(AFileName, AText, Default(TDprojOptions));
  for mConfig in OrDefault(mBase.Configs) do
  begin
    for mPlatform in OrDefault(mBase.Platforms) do
    begin
      mOptions := Default(TDprojOptions);
      mOptions.Config := mConfig;
      mOptions.Platform := mPlatform;
      mOptions.Variables := mKept;
      Result := Result + [TDprojReader.Read(AFileName, AText, mOptions)];
    end;
  end;
end;

{ project-output-shared }

/// <summary>Ausgabeordner der Liste AList, gruppiert nach Ordner; Ziele ohne Ordner oder mit unbekanntem Makro
/// fehlen.</summary>
function OutputGroups(const ATargets: TBuildTargets; const AList: string): TArray<TOutputGroup>;
var
  mIndex, mGroup: Integer;
  mFolder, mKey: string;
  mNew: TOutputGroup;
begin
  Result := nil;
  for mIndex := 0 to High(ATargets) do
  begin
    mFolder := TProjectPaths.OutputOf(ATargets[mIndex], AList);
    if (mFolder = '') or (Pos('$(', mFolder) > 0) then
    begin
      Continue;
    end;
    mKey := UpperCase(TProjectPaths.Normalize(mFolder));
    while (mKey <> '') and CharInSet(mKey[Length(mKey)], ['\', '/']) do
    begin
      Delete(mKey, Length(mKey), 1);
    end;
    mGroup := 0;
    while (mGroup <= High(Result)) and (Result[mGroup].Folder <> mKey) do
    begin
      Inc(mGroup);
    end;
    if mGroup > High(Result) then
    begin
      mNew := Default(TOutputGroup);
      mNew.Folder := mKey;
      mNew.Path := TProjectPaths.PropertyOf(ATargets[mIndex], AList);
      Result := Result + [mNew];
    end;
    Result[mGroup].Targets := Result[mGroup].Targets + [mIndex];
  end;
end;

/// <summary>Was AGroup meldet: Plattformen vor Konfigurationen; ANames sind die beteiligten Namen.</summary>
function ShareKind(const ATargets: TBuildTargets; const AGroup: TOutputGroup; const ACases: TArray<string>;
  out ANames: TArray<string>): TShareKind;
var
  mIndex: Integer;
  mPlatforms, mConfigs: TArray<string>;
begin
  mPlatforms := nil;
  mConfigs := nil;
  for mIndex in AGroup.Targets do
  begin
    AddOnce(mPlatforms, ATargets[mIndex].Platform);
    AddOnce(mConfigs, ATargets[mIndex].Config);
  end;
  ANames := nil;
  Result := TShareKind.None;
  if (IndexText('platforms', ACases) >= 0) and (Length(mPlatforms) >= 2) then
  begin
    ANames := mPlatforms;
    Result := TShareKind.Platforms;
  end
  else if (IndexText('configurations', ACases) >= 0) and (Length(mConfigs) >= 2) then
  begin
    ANames := mConfigs;
    Result := TShareKind.Configs;
  end;
end;

/// <summary>Was AList schreibt, für die Meldung.</summary>
function ListKind(const AList: string): string;
begin
  if SameText(AList, 'DCC_DcuOutput') then
  begin
    Result := cTexts[TBuildConfigText.Units].Text;
  end
  else if SameText(AList, 'DCC_ExeOutput') then
  begin
    Result := cTexts[TBuildConfigText.Programs].Text;
  end
  else if SameText(AList, 'DCC_BplOutput') then
  begin
    Result := cTexts[TBuildConfigText.Packages].Text;
  end
  else if SameText(AList, 'DCC_DcpOutput') then
  begin
    Result := cTexts[TBuildConfigText.Dcps].Text;
  end
  else
  begin
    Result := cTexts[TBuildConfigText.Files].Fmt([AList]);
  end;
end;

type
  /// <summary>Ein Lauf von project-output-shared über die .dproj.</summary>
  TOutputSharedCheck = record
    ProjectFile: string;
    ProjectText: string;
    Cases: TArray<string>;
    Lists: TArray<string>;
    function Fix(const AList: string; const AGroup: TOutputGroup; AKind: TShareKind): TRuleFix;
    procedure Run(const AContext: TRuleContext; const AReport: IRuleReport; const ARange: TTextRange);
  end;

/// <summary>\$(Platform)\$(Config) (soweit es fehlt) an den Wert der Basiskonfiguration hängen; ohne Titel, wenn
/// er dort nicht steht oder die Ziele danach weiter einen Ordner teilen.</summary>
function TOutputSharedCheck.Fix(const AList: string; const AGroup: TOutputGroup; AKind: TShareKind): TRuleFix;
var
  mValue, mSuffix, mNewText: string;
  mNewTargets: TBuildTargets;
  mGroup: TOutputGroup;
  mNames: TArray<string>;
  mIndex: Integer;
begin
  Result := Default(TRuleFix);
  if not TDprojEditor.ValueOf(ProjectText, 'Base', AList, mValue) or (Trim(mValue) = '') then
  begin
    Exit;
  end;
  // Teilen sich Plattformen den Ordner, obwohl $(Platform) schon drinsteht, hilft Anhängen nicht.
  if (AKind = TShareKind.Platforms) and ContainsText(mValue, '$(Platform)') then
  begin
    Exit;
  end;
  mSuffix := '';
  if not ContainsText(mValue, '$(Platform)') then
  begin
    mSuffix := '\$(Platform)';
  end;
  if not ContainsText(mValue, '$(Config)') then
  begin
    mSuffix := mSuffix + '\$(Config)';
  end;
  if mSuffix = '' then
  begin
    Exit;
  end;
  mValue := Trim(mValue);
  while (mValue <> '') and CharInSet(mValue[Length(mValue)], ['\', '/']) do
  begin
    Delete(mValue, Length(mValue), 1);
  end;
  if TDprojEditor.SetValue(ProjectText, 'Base', AList, mValue + mSuffix, mNewText) <> TDprojEditResult.Added then
  begin
    Exit;
  end;
  // Nur anbieten, wenn danach keins der beteiligten Ziele mehr einen Ordner teilt (Plattform- und
  // Konfigurationsgruppen können die Basis überschreiben).
  mNewTargets := ReadBuildTargets(ProjectFile, mNewText, Lists);
  for mGroup in OutputGroups(mNewTargets, AList) do
  begin
    if ShareKind(mNewTargets, mGroup, Cases, mNames) = TShareKind.None then
    begin
      Continue;
    end;
    for mIndex in AGroup.Targets do
    begin
      if TTextArrays.ContainsInteger(mGroup.Targets, mIndex) then
      begin
        Exit;
      end;
    end;
  end;
  Result := TRuleFix.Create(cTexts[TBuildConfigText.OutputFix].Fmt([mSuffix, AList, ExtractFileName(ProjectFile)]),
    [TUsesUnitNotFoundRule.DiffEdit(ProjectText, mNewText)]);
  Result.FileName := ProjectFile;
end;

procedure TOutputSharedCheck.Run(const AContext: TRuleContext; const AReport: IRuleReport;
  const ARange: TTextRange);
var
  mTargets: TBuildTargets;
  mList, mMessage: string;
  mGroup: TOutputGroup;
  mNames: TArray<string>;
  mKind: TShareKind;
  mFix: TRuleFix;
begin
  Lists := TRuleOptions.Strings(AContext.Options, 'paths', TArray<string>.Create('DCC_DcuOutput', 'DCC_ExeOutput',
    'DCC_BplOutput', 'DCC_DcpOutput'));
  mTargets := ReadBuildTargets(ProjectFile, ProjectText, Lists);
  for mList in Lists do
  begin
    for mGroup in OutputGroups(mTargets, mList) do
    begin
      mKind := ShareKind(mTargets, mGroup, Cases, mNames);
      if mKind = TShareKind.None then
      begin
        Continue;
      end;
      if mKind = TShareKind.Platforms then
      begin
        mMessage := cTexts[TBuildConfigText.PlatformsShare].Fmt([JoinWithAnd(mNames), ListKind(mList), mGroup.Path]);
      end
      else
      begin
        mMessage := cTexts[TBuildConfigText.ConfigsShare].Fmt([JoinWithAnd(mNames), ListKind(mList), mGroup.Path]);
      end;
      mFix := Fix(mList, mGroup, mKind);
      if mFix.Title = '' then
      begin
        AReport.Add(ARange, mMessage);
      end
      else
      begin
        AReport.Add(ARange, mMessage, [mFix]);
      end;
    end;
  end;
end;

{ TProjectOutputSharedRule }

function TProjectOutputSharedRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cProjectOutputSharedRuleId, TRuleSeverity.Warning,
    cTexts[TBuildConfigText.OutputTitle].Text);
end;

procedure TProjectOutputSharedRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mSource: TPackageSource;
  mProject: TProjectInfo;
  mCheck: TOutputSharedCheck;
begin
  mCheck := Default(TOutputSharedCheck);
  if not ReadProjectFiles(AContext, mSource, mCheck.ProjectText, mCheck.ProjectFile, mProject) then
  begin
    Exit;
  end;
  mCheck.Cases := TRuleOptions.Strings(AContext.Options, 'cases', TArray<string>.Create('platforms'));
  mCheck.Run(AContext, AReport, mSource.NameRange);
end;

{ release-config-debug }

/// <summary>Zeigt AValue der Einstellung ASetting (Index in cSettings) einen Debug-Wert? Leer zählt nicht.</summary>
function IsDebugValue(ASetting: Integer; const AValue: string): Boolean;
var
  mValue: string;
begin
  mValue := Trim(AValue);
  if mValue = '' then
  begin
    Exit(False);
  end;
  if cSettings[ASetting].ReleaseValue = '0' then
  begin
    // 1 = nur Zeilennummern (für Stapelverfolgung in Release üblich), 2 bzw. true = volle Debug-Informationen.
    Result := (mValue = '2') or SameText(mValue, 'true');
  end
  else
  begin
    Result := not SameText(mValue, cSettings[ASetting].ReleaseValue);
  end;
end;

/// <summary>Indizes in cSettings (aus ASettings), die die Konfiguration AConfig auf einer der Plattformen mit
/// Debug-Wert setzt.</summary>
function DebugSettings(const ATargets: TBuildTargets; const AConfig: string; const ASettings: TArray<string>):
  TArray<Integer>;
var
  mSetting: Integer;
  mTarget: TProjectInfo;
begin
  Result := nil;
  for mSetting := Low(cSettings) to High(cSettings) do
  begin
    if IndexText(cSettings[mSetting].Name, ASettings) < 0 then
    begin
      Continue;
    end;
    for mTarget in ATargets do
    begin
      if SameText(mTarget.Config, AConfig) and IsDebugValue(mSetting,
        TProjectPaths.PropertyOf(mTarget, cSettings[mSetting].PropertyName)) then
      begin
        Result := Result + [mSetting];
        Break;
      end;
    end;
  end;
end;

/// <summary>Release-Werte der Einstellungen ASettings in der PropertyGroup von AConfig setzen; ohne Titel, wenn
/// die Gruppe fehlt oder danach noch eine Plattform Debug-Werte hat.</summary>
function ReleaseFix(const AProjectFile, AProjectText, AConfig: string; const AFound: TArray<Integer>;
  const ASettings: TArray<string>): TRuleFix;
var
  mKey, mText, mNewText: string;
  mSetting: Integer;
begin
  Result := Default(TRuleFix);
  mKey := TDprojEditor.ConfigKey(AProjectText, AConfig);
  if mKey = '' then
  begin
    Exit;
  end;
  mText := AProjectText;
  for mSetting in AFound do
  begin
    if TDprojEditor.SetValue(mText, mKey, cSettings[mSetting].PropertyName, cSettings[mSetting].ReleaseValue,
      mNewText) = TDprojEditResult.NoGroup then
    begin
      Exit;
    end;
    mText := mNewText;
  end;
  if (mText = AProjectText) or
    (DebugSettings(ReadBuildTargets(AProjectFile, mText, nil), AConfig, ASettings) <> nil) then
  begin
    Exit;
  end;
  Result := TRuleFix.Create(cTexts[TBuildConfigText.ReleaseFix].Fmt([AConfig, ExtractFileName(AProjectFile)]),
    [TUsesUnitNotFoundRule.DiffEdit(AProjectText, mText)]);
  Result.FileName := AProjectFile;
end;

{ TReleaseConfigDebugRule }

function TReleaseConfigDebugRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cReleaseConfigDebugRuleId, TRuleSeverity.Hint,
    cTexts[TBuildConfigText.ReleaseTitle].Text);
end;

/// <summary>Vorgabe der Option settings: alle Einstellungen.</summary>
function DefaultSettings: TArray<string>;
var
  mSetting: TDebugSetting;
begin
  Result := nil;
  for mSetting in cSettings do
  begin
    Result := Result + [mSetting.Name];
  end;
end;

procedure TReleaseConfigDebugRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mSource: TPackageSource;
  mProjectText, mProjectFile, mConfig, mMessage: string;
  mProject: TProjectInfo;
  mTargets: TBuildTargets;
  mConfigs, mSettings, mNames: TArray<string>;
  mFound: TArray<Integer>;
  mSetting: Integer;
  mFix: TRuleFix;
begin
  if not ReadProjectFiles(AContext, mSource, mProjectText, mProjectFile, mProject) then
  begin
    Exit;
  end;
  mConfigs := TRuleOptions.Strings(AContext.Options, 'configurations', TArray<string>.Create('Release'));
  mSettings := TRuleOptions.Strings(AContext.Options, 'settings', DefaultSettings);
  mTargets := nil;
  for mConfig in mProject.Configs do
  begin
    if IndexText(mConfig, mConfigs) < 0 then
    begin
      Continue;
    end;
    if mTargets = nil then
    begin
      mTargets := ReadBuildTargets(mProjectFile, mProjectText, nil);
    end;
    mFound := DebugSettings(mTargets, mConfig, mSettings);
    if mFound = nil then
    begin
      Continue;
    end;
    mNames := nil;
    for mSetting in mFound do
    begin
      mNames := mNames + [cTexts[cSettings[mSetting].Text].Text];
    end;
    mMessage := cTexts[TBuildConfigText.ReleaseDebug].Fmt([mConfig, JoinWithAnd(mNames)]);
    mFix := ReleaseFix(mProjectFile, mProjectText, mConfig, mFound, mSettings);
    if mFix.Title = '' then
    begin
      AReport.Add(mSource.NameRange, mMessage);
    end
    else
    begin
      AReport.Add(mSource.NameRange, mMessage, [mFix]);
    end;
  end;
end;

procedure RegisterProjectBuildConfigRules(ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TProjectOutputSharedRule.Create);
  ARegistry.Register(TReleaseConfigDebugRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Builtin.ProjectBuildConfig', cTexts);

end.
