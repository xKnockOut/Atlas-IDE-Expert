/// <summary>Abschnitte des Moduls Build-Pipeline im Optionsdialog: Seite „Compiler“ und Reiter „Release-Build“
/// (#1456).</summary>
/// <remarks>
/// - „Compiler“: Modulschalter, Schranke für Hinweise und Warnungen (#530), Prüfung vor dem Compile (#529), SDK,
///   Bereitstellung und Auslieferung (#2659, #2661) und Quelltextstand (#2628). Builds für KI-Assistenten (#261) stehen
///   auf der Seite des Moduls KI-Assistenten. Warnungen als Fehler bindet die Seite; der Abschnitt bringt sie beim
///   Speichern in die einheitliche Form. Die Grenzen des Zeitlimits setzt TAtlasPipelineShellSettings.Normalize.
/// - „Release-Build“: Release-Build-Wächter (#533) mit je Prüfung einem Haken (ohne Sollwert) bzw. einer Auswahl „nicht
///   prüfen / Soll aus / Soll an“, bei den Laufzeit-Packages mit „Soll wie Debug“ vor Soll aus (#2301); alle Prüfungen
///   stehen in build.releaseChecks, die Masken der Entwickler-Units in build.releaseDebugUnits. Dazu Versionsquelle
///   (#2642) und Stückliste (#3617).</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.SettingsSection;

interface

uses
  Vcl.StdCtrls,
  Atlas.Text.TestSeam,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.Vcl.Options.Section;

type
  TAtlasBuildPipelineCompilerSection = class(TAtlasOptionsSection)
  private
    FWarningsAsErrors: TEdit;
    FGateByBranch: TEdit;
    FSourceInfoFile: TEdit;
    FSourceInfoKey: TEdit;
    FDeliveryChecks: TEdit;
    procedure DeliveryRows(const AGates: TArray<string>);
    procedure SourceInfoRows;
  protected
    procedure BuildRows; override;
  public
    function AreaId: string; override;
    procedure Load(const AValues: IAtlasSettingsValues); override;
    procedure Save(const AValues: IAtlasSettingsValues); override;
    procedure Close; override;
    /// <summary>Eingabe der Warnungen, die als Fehler gelten (für Tests).</summary>
    [TestSeam]
    property WarningsAsErrorsEdit: TEdit read FWarningsAsErrors;
    /// <summary>Eingabe der Stufe je Branch (für Tests).</summary>
    [TestSeam]
    property GateByBranchEdit: TEdit read FGateByBranch;
  end;

  TAtlasBuildPipelineReleaseSection = class(TAtlasOptionsSection)
  private
    FConfigs: TEdit;
    FDebugUnits: TEdit;
    FVersionSource: TEdit;
    FCheckBoxes: array[TAtlasReleaseCheck] of TCheckBox;
    FCheckChoices: array[TAtlasReleaseCheck] of TAtlasChoiceBox;
    /// <summary>Prüfung ACheck aus AItem ins Kästchen bzw. in die Auswahl laden (0 = nicht prüfen).</summary>
    procedure LoadCheck(ACheck: TAtlasReleaseCheck; const AItem: TAtlasReleaseCheckSetting);
    /// <summary>Prüfung ACheck aus Kästchen bzw. Auswahl nach AItem übernehmen.</summary>
    procedure SaveCheck(ACheck: TAtlasReleaseCheck; var AItem: TAtlasReleaseCheckSetting);
  protected
    procedure BuildRows; override;
  public
    function AreaId: string; override;
    procedure Load(const AValues: IAtlasSettingsValues); override;
    procedure Save(const AValues: IAtlasSettingsValues); override;
    procedure Close; override;
    /// <summary>Haken einer Prüfung ohne Sollwert; nil für Prüfungen mit Sollwert.</summary>
    function CheckBox(ACheck: TAtlasReleaseCheck): TCheckBox;
    /// <summary>Auswahl einer Prüfung mit Sollwert (0 = nicht prüfen, 1 = Soll aus, 2 = Soll an; bei den
    /// Laufzeit-Packages 1 = Soll wie Debug, 2 = aus, 3 = an; bei der Map-Datei 1 = Publics, 2 = detailliert);
    /// sonst nil.</summary>
    function CheckChoice(ACheck: TAtlasReleaseCheck): TAtlasChoiceBox;
    /// <summary>Eingabe der Release-Konfigurationen (für Tests).</summary>
    [TestSeam]
    property ConfigsEdit: TEdit read FConfigs;
    /// <summary>Eingabe der Debug-Units (für Tests).</summary>
    [TestSeam]
    property DebugUnitsEdit: TEdit read FDebugUnits;
    /// <summary>Eingabe der Versionsquelle (für Tests).</summary>
    [TestSeam]
    property VersionSourceEdit: TEdit read FVersionSource;
  end;

implementation

uses
  Atlas.Plugin.Build.GateBranches,
  Atlas.Plugin.Build.Verdict,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.SettingsTexts;

const
  cWarningsAsErrorsKey = 'build.warningsAsErrors';
  cReleaseConfigsKey = 'build.releaseConfigs';
  cGateByBranchKey = 'build.gateByBranch';
  cReleaseChecksKey = 'build.releaseChecks';
  cReleaseDebugUnitsKey = 'build.releaseDebugUnits';
  cReleaseVersionSourceKey = 'build.releaseVersionSource';
  cSourceInfoFileKey = 'build.sourceInfo.file';
  cSourceInfoKeyKey = 'build.sourceInfo.versionKey';
  cDeliveryChecksKey = 'buildPipeline.delivery.checks';
  /// <summary>Namen der Formate der Stückliste (Eigennamen, nicht übersetzt).</summary>
  cCycloneDxCaption = 'CycloneDX 1.6';
  cSpdxCaption = 'SPDX 3.0.1';

/// <summary>Einträge der Auswahl einer Prüfung mit Sollwert: nicht prüfen, [wie Debug,] aus, an.</summary>
function TargetItems(ACheck: TAtlasReleaseCheck): TArray<string>;
begin
  Result := TArray<string>.Create(
    TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsReleaseNotChecked));
  if ACheck = TAtlasReleaseCheck.MapFile then
  begin
    // Map-Datei (#2642): Sollwert Publics oder detailliert.
    Exit(Result + TArray<string>.Create(
      TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsReleaseExpectMapPublics),
      TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsReleaseExpectMapDetailed)));
  end;
  if TAtlasBuildPipelineSettings.cCanFollowDebug[ACheck] then
  begin
    Result := Result + TArray<string>.Create(
      TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsReleaseExpectAsDebug));
  end;
  Result := Result + TArray<string>.Create(
    TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsReleaseExpectOff),
    TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsReleaseExpectOn));
end;

{ TAtlasBuildPipelineCompilerSection }

procedure TAtlasBuildPipelineCompilerSection.BuildRows;
var
  mGate: TAtlasBuildGate;
  mGates: TArray<string>;
begin
  ModuleSwitch('buildPipeline.enabled');
  // Builds für KI-Assistenten (compiler.mcpBuild) stehen auf der Seite des Moduls KI-Assistenten.
  Switch('build.zeroHints', TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsBuildZeroHints));
  // Schranke für Hinweise und Warnungen (#530).
  Switch('build.summary', TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsBuildSummary));
  // Vergleich mit dem letzten Build (#2637) und seine Schwellen.
  Switch('build.summary.compare',
    TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsBuildSummaryCompare));
  Number('build.summary.sizePercent',
    TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsBuildSummarySizePercent));
  Number('build.summary.durationPercent',
    TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsBuildSummaryDurationPercent));
  FWarningsAsErrors := Line(cWarningsAsErrorsKey,
    TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsBuildWarningsAsErrors));
  // Prüfung vor dem Compile (#529); Reihenfolge wie TAtlasBuildGate: off, warn, block.
  mGates := nil;
  for mGate := Low(TAtlasBuildGate) to High(TAtlasBuildGate) do
  begin
    mGates := mGates + [TAtlasBuildPipelineSettings.cGateNames[mGate]];
  end;
  Choice('build.gate', TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsBuildGate),
    [TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsBuildGateOff),
    TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsBuildGateWarn),
    TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsBuildGateBlock)], mGates);
  Number('build.gateTimeoutMs',
    TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsBuildGateTimeout));
  // Stufe je Branch (#2634): ein Textfeld „Muster=Stufe“; atlas.json des Projekts überdeckt es.
  FGateByBranch := Line(cGateByBranchKey,
    TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsBuildGateByBranch));
  // Blockierten Build einmal mit Grund übersteuern (#2639).
  Switch('build.gateOverride',
    TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsBuildGateOverride));
  // Begleitänderungen vor dem Compile (#3921).
  Switch('build.gateCoChange',
    TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsBuildGateCoChange));
  DeliveryRows(mGates);
end;

/// <summary>Prüfung von SDK und Bereitstellung (#2659); AGates = Namen off, warn, block.</summary>
procedure TAtlasBuildPipelineCompilerSection.DeliveryRows(const AGates: TArray<string>);
begin
  Switch('buildPipeline.sdkCheck',
    TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsBuildSdkCheck));
  Switch('buildPipeline.delivery',
    TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsBuildDelivery));
  FDeliveryChecks := Line(cDeliveryChecksKey,
    TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsBuildDeliveryChecks));
  Switch('buildPipeline.buildEvents',
    TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsBuildEventsView));
  Choice('buildPipeline.deploymentCheck',
    TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsBuildDeploymentCheck),
    [TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsDeploymentOff),
    TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsBuildGateWarn),
    TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsBuildGateBlock)], AGates);
  SourceInfoRows;
end;

/// <summary>Include-Datei mit dem Quelltextstand (#2628, #532).</summary>
procedure TAtlasBuildPipelineCompilerSection.SourceInfoRows;
begin
  Switch('build.sourceInfo',
    TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsBuildSourceInfo));
  FSourceInfoFile := Line(cSourceInfoFileKey,
    TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsBuildSourceInfoFile));
  FSourceInfoKey := Line(cSourceInfoKeyKey,
    TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsBuildSourceInfoKey));
  Switch('build.sourceInfo.incrementBuild',
    TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsBuildSourceInfoIncrement));
end;

function TAtlasBuildPipelineCompilerSection.AreaId: string;
begin
  Result := 'Compiler';
end;

procedure TAtlasBuildPipelineCompilerSection.Load(const AValues: IAtlasSettingsValues);
begin
  if Closed then
  begin
    Exit;
  end;
  FWarningsAsErrors.Text := TAtlasBuildVerdicts.NormalizeCodes(AValues.ReadString(cWarningsAsErrorsKey));
  FGateByBranch.Text := TAtlasGateBranches.Normalized(AValues.ReadString(cGateByBranchKey));
  FSourceInfoFile.Text := AValues.ReadString(cSourceInfoFileKey);
  FSourceInfoKey.Text := AValues.ReadString(cSourceInfoKeyKey);
  FDeliveryChecks.Text := AValues.ReadString(cDeliveryChecksKey);
end;

procedure TAtlasBuildPipelineCompilerSection.Save(const AValues: IAtlasSettingsValues);
begin
  if Closed then
  begin
    Exit;
  end;
  // Ungültige Einträge fallen weg; gespeichert wird die einheitliche Form „W1035, H2164“.
  AValues.WriteString(cWarningsAsErrorsKey,
    TAtlasBuildVerdicts.NormalizeCodes(AValues.ReadString(cWarningsAsErrorsKey)));
  AValues.WriteString(cGateByBranchKey, TAtlasGateBranches.Normalized(AValues.ReadString(cGateByBranchKey)));
end;

procedure TAtlasBuildPipelineCompilerSection.Close;
begin
  // Die Elemente gehören der Seite: nur den Verweis lösen.
  FWarningsAsErrors := nil;
  FGateByBranch := nil;
  FSourceInfoFile := nil;
  FSourceInfoKey := nil;
  FDeliveryChecks := nil;
  inherited Close;
end;

{ TAtlasBuildPipelineReleaseSection }

procedure TAtlasBuildPipelineReleaseSection.BuildRows;
const
  cCaptions: array[TAtlasReleaseCheck] of TAtlasPipelineSettingsTextId = (
    TAtlasPipelineSettingsTextId.SettingsReleaseCheckDebugDefine,
    TAtlasPipelineSettingsTextId.SettingsReleaseCheckDebugInfo,
    TAtlasPipelineSettingsTextId.SettingsReleaseCheckStackFrames,
    TAtlasPipelineSettingsTextId.SettingsReleaseCheckAssertions,
    TAtlasPipelineSettingsTextId.SettingsReleaseCheckRangeChecks,
    TAtlasPipelineSettingsTextId.SettingsReleaseCheckOverflowChecks,
    TAtlasPipelineSettingsTextId.SettingsReleaseCheckOptimization,
    TAtlasPipelineSettingsTextId.SettingsReleaseCheckDebugDcus,
    TAtlasPipelineSettingsTextId.SettingsReleaseCheckRuntimePackages,
    TAtlasPipelineSettingsTextId.SettingsReleaseCheckMemoryLeaks,
    TAtlasPipelineSettingsTextId.SettingsReleaseCheckDebugUnits,
    TAtlasPipelineSettingsTextId.SettingsReleaseCheckVersionInfo,
    TAtlasPipelineSettingsTextId.SettingsReleaseCheckVersionMatches,
    TAtlasPipelineSettingsTextId.SettingsReleaseCheckOutputFolder,
    TAtlasPipelineSettingsTextId.SettingsReleaseCheckDpiAware,
    TAtlasPipelineSettingsTextId.SettingsReleaseCheckMapFile,
    TAtlasPipelineSettingsTextId.SettingsReleaseCheckSbom,
    TAtlasPipelineSettingsTextId.SettingsReleaseCheckBuildEvents);
var
  mCheck: TAtlasReleaseCheck;
  mCaption: string;
begin
  Switch('build.releaseGuard', TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsReleaseGuard));
  // build.gate steht beim Compiler (#529) und gilt auch hier.
  FConfigs := Line(cReleaseConfigsKey,
    TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsReleaseConfigs));
  Title(TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsReleaseChecksTitle));
  for mCheck := Low(TAtlasReleaseCheck) to High(TAtlasReleaseCheck) do
  begin
    mCaption := TAtlasPipelineSettingsTexts.Text(cCaptions[mCheck]);
    // Alle Prüfungen teilen build.releaseChecks: Punkt nur an der Einstellung, nicht an jeder Zeile.
    if TAtlasBuildPipelineSettings.cHasTarget[mCheck] then
    begin
      FCheckChoices[mCheck] := OwnChoice(mCaption, TargetItems(mCheck), nil);
      Host.ShareKeys(FCheckChoices[mCheck], [cReleaseChecksKey]);
    end
    else
    begin
      FCheckBoxes[mCheck] := OwnCheck(mCaption, nil);
      Host.ShareKeys(FCheckBoxes[mCheck], [cReleaseChecksKey]);
    end;
  end;
  FDebugUnits := Line(cReleaseDebugUnitsKey,
    TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsReleaseDebugUnits));
  FVersionSource := Line(cReleaseVersionSourceKey,
    TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsReleaseVersionSource));
  Choice('build.sbom', TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsReleaseSbom),
    [TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsDeploymentOff),
    TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsReleaseSbomAfter)],
    [TAtlasBuildPipelineSettings.cSbomOff, TAtlasBuildPipelineSettings.cSbomAfterRelease]);
  Choice('build.sbomFormat',
    TAtlasPipelineSettingsTexts.Text(TAtlasPipelineSettingsTextId.SettingsReleaseSbomFormat),
    [cCycloneDxCaption, cSpdxCaption],
    [TAtlasBuildPipelineSettings.cSbomCycloneDx, TAtlasBuildPipelineSettings.cSbomSpdx]);
end;

function TAtlasBuildPipelineReleaseSection.AreaId: string;
begin
  Result := 'Release-Build';
end;

procedure TAtlasBuildPipelineReleaseSection.Load(const AValues: IAtlasSettingsValues);
var
  mChecks: TAtlasReleaseChecks;
  mCheck: TAtlasReleaseCheck;
begin
  if Closed then
  begin
    Exit;
  end;
  FConfigs.Text := TAtlasBuildPipelineSettings.NormalizedConfigurations(AValues.ReadString(cReleaseConfigsKey));
  FDebugUnits.Text := TAtlasBuildPipelineSettings.NormalizedDebugUnits(AValues.ReadString(cReleaseDebugUnitsKey));
  FVersionSource.Text := TAtlasBuildPipelineSettings.NormalizedVersionSource(
    AValues.ReadString(cReleaseVersionSourceKey));
  mChecks := TAtlasReleaseChecks.Parse(AValues.ReadString(cReleaseChecksKey));
  for mCheck := Low(TAtlasReleaseCheck) to High(TAtlasReleaseCheck) do
  begin
    LoadCheck(mCheck, mChecks.Items[mCheck]);
  end;
end;

procedure TAtlasBuildPipelineReleaseSection.Save(const AValues: IAtlasSettingsValues);
var
  mChecks: TAtlasReleaseChecks;
  mCheck: TAtlasReleaseCheck;
begin
  if Closed then
  begin
    Exit;
  end;
  AValues.WriteString(cReleaseConfigsKey,
    TAtlasBuildPipelineSettings.NormalizedConfigurations(AValues.ReadString(cReleaseConfigsKey)));
  AValues.WriteString(cReleaseDebugUnitsKey,
    TAtlasBuildPipelineSettings.NormalizedDebugUnits(AValues.ReadString(cReleaseDebugUnitsKey)));
  AValues.WriteString(cReleaseVersionSourceKey,
    TAtlasBuildPipelineSettings.NormalizedVersionSource(AValues.ReadString(cReleaseVersionSourceKey)));
  mChecks := TAtlasReleaseChecks.Parse(AValues.ReadString(cReleaseChecksKey));
  for mCheck := Low(TAtlasReleaseCheck) to High(TAtlasReleaseCheck) do
  begin
    SaveCheck(mCheck, mChecks.Items[mCheck]);
  end;
  AValues.WriteString(cReleaseChecksKey, mChecks.ToText);
end;

procedure TAtlasBuildPipelineReleaseSection.Close;
var
  mCheck: TAtlasReleaseCheck;
begin
  // Die Elemente gehören der Seite: nur die Verweise lösen.
  for mCheck := Low(TAtlasReleaseCheck) to High(TAtlasReleaseCheck) do
  begin
    FCheckBoxes[mCheck] := nil;
    FCheckChoices[mCheck] := nil;
  end;
  FConfigs := nil;
  FDebugUnits := nil;
  FVersionSource := nil;
  inherited Close;
end;

procedure TAtlasBuildPipelineReleaseSection.LoadCheck(ACheck: TAtlasReleaseCheck;
  const AItem: TAtlasReleaseCheckSetting);
var
  mChoice: Integer;
begin
  if FCheckBoxes[ACheck] <> nil then
  begin
    FCheckBoxes[ACheck].Checked := AItem.Enabled;
    Exit;
  end;
  // 0 = nicht prüfen; dann ab 1: [wie Debug,] aus, an.
  if not AItem.Enabled then
  begin
    mChoice := 0;
  end
  else if AItem.FollowsDebug and TAtlasBuildPipelineSettings.cCanFollowDebug[ACheck] then
  begin
    mChoice := 1;
  end
  else
  begin
    mChoice := 1 + Ord(AItem.Expected) + Ord(TAtlasBuildPipelineSettings.cCanFollowDebug[ACheck]);
  end;
  FCheckChoices[ACheck].Choice := mChoice;
end;

procedure TAtlasBuildPipelineReleaseSection.SaveCheck(ACheck: TAtlasReleaseCheck; var AItem: TAtlasReleaseCheckSetting);
var
  mChoice, mShift: Integer;
begin
  if FCheckBoxes[ACheck] <> nil then
  begin
    AItem.Enabled := FCheckBoxes[ACheck].Checked;
  end
  else if FCheckChoices[ACheck].Choice >= 0 then
  begin
    mChoice := FCheckChoices[ACheck].Choice;
    AItem.Enabled := mChoice > 0;
    // Mit „wie Debug“ (nur Laufzeit-Packages) rückt aus auf 2 und an auf 3.
    mShift := Ord(TAtlasBuildPipelineSettings.cCanFollowDebug[ACheck]);
    if AItem.Enabled then
    begin
      AItem.FollowsDebug := (mShift = 1) and (mChoice = 1);
      if not AItem.FollowsDebug then
      begin
        AItem.Expected := mChoice - mShift = 2;
      end;
    end;
  end;
end;

function TAtlasBuildPipelineReleaseSection.CheckBox(ACheck: TAtlasReleaseCheck): TCheckBox;
begin
  Result := FCheckBoxes[ACheck];
end;

function TAtlasBuildPipelineReleaseSection.CheckChoice(ACheck: TAtlasReleaseCheck): TAtlasChoiceBox;
begin
  Result := FCheckChoices[ACheck];
end;

end.
