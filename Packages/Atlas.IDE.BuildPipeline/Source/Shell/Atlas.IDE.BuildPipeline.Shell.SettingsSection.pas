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
unit Atlas.IDE.BuildPipeline.Shell.SettingsSection;

interface

uses
  Vcl.StdCtrls,
  Atlas.Text.TestSeam,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.IDE.Base.Core.SettingsSection;

type
  TAtlasBuildPipelineCompilerSection = class(TAtlasSettingsSection)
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
    function OwnerId: string; override;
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

  TAtlasBuildPipelineReleaseSection = class(TAtlasSettingsSection)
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
    function OwnerId: string; override;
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

const
  cBuildPipelineSettingsOwner = 'atlas.buildPipeline';

implementation

uses
  Atlas.Plugin.Build.GateBranches,
  Atlas.Plugin.Build.Verdict,
  Atlas.IDE.BuildPipeline.Shell.Texts;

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
    TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsReleaseNotChecked));
  if ACheck = TAtlasReleaseCheck.MapFile then
  begin
    // Map-Datei (#2642): Sollwert Publics oder detailliert.
    Exit(Result + TArray<string>.Create(
      TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsReleaseExpectMapPublics),
      TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsReleaseExpectMapDetailed)));
  end;
  if TAtlasBuildPipelineSettings.cCanFollowDebug[ACheck] then
  begin
    Result := Result + TArray<string>.Create(
      TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsReleaseExpectAsDebug));
  end;
  Result := Result + TArray<string>.Create(
    TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsReleaseExpectOff),
    TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsReleaseExpectOn));
end;

{ TAtlasBuildPipelineCompilerSection }

procedure TAtlasBuildPipelineCompilerSection.BuildRows;
var
  mGate: TAtlasBuildGate;
  mGates: TArray<string>;
begin
  ModuleSwitch('buildPipeline.enabled');
  // Builds für KI-Assistenten (compiler.mcpBuild) stehen auf der Seite des Moduls KI-Assistenten.
  Switch('build.zeroHints', TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsBuildZeroHints));
  // Schranke für Hinweise und Warnungen (#530).
  Switch('build.summary', TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsBuildSummary));
  // Vergleich mit dem letzten Build (#2637) und seine Schwellen.
  Switch('build.summary.compare',
    TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsBuildSummaryCompare));
  Number('build.summary.sizePercent',
    TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsBuildSummarySizePercent));
  Number('build.summary.durationPercent',
    TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsBuildSummaryDurationPercent));
  FWarningsAsErrors := Line(cWarningsAsErrorsKey,
    TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsBuildWarningsAsErrors));
  // Prüfung vor dem Compile (#529); Reihenfolge wie TAtlasBuildGate: off, warn, block.
  mGates := nil;
  for mGate := Low(TAtlasBuildGate) to High(TAtlasBuildGate) do
  begin
    mGates := mGates + [TAtlasBuildPipelineSettings.cGateNames[mGate]];
  end;
  Choice('build.gate', TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsBuildGate),
    [TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsBuildGateOff),
    TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsBuildGateWarn),
    TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsBuildGateBlock)], mGates);
  Number('build.gateTimeoutMs', TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsBuildGateTimeout));
  // Stufe je Branch (#2634): ein Textfeld „Muster=Stufe“; atlas.json des Projekts überdeckt es.
  FGateByBranch := Line(cGateByBranchKey,
    TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsBuildGateByBranch));
  // Blockierten Build einmal mit Grund übersteuern (#2639).
  Switch('build.gateOverride',
    TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsBuildGateOverride));
  // Begleitänderungen vor dem Compile (#3921).
  Switch('build.gateCoChange',
    TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsBuildGateCoChange));
  DeliveryRows(mGates);
end;

/// <summary>Prüfung von SDK und Bereitstellung (#2659); AGates = Namen off, warn, block.</summary>
procedure TAtlasBuildPipelineCompilerSection.DeliveryRows(const AGates: TArray<string>);
begin
  Switch('buildPipeline.sdkCheck',
    TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsBuildSdkCheck));
  Switch('buildPipeline.delivery',
    TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsBuildDelivery));
  FDeliveryChecks := Line(cDeliveryChecksKey,
    TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsBuildDeliveryChecks));
  Switch('buildPipeline.buildEvents',
    TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsBuildEventsView));
  Choice('buildPipeline.deploymentCheck',
    TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsBuildDeploymentCheck),
    [TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsDeploymentOff),
    TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsBuildGateWarn),
    TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsBuildGateBlock)], AGates);
  SourceInfoRows;
end;

/// <summary>Include-Datei mit dem Quelltextstand (#2628, #532).</summary>
procedure TAtlasBuildPipelineCompilerSection.SourceInfoRows;
begin
  Switch('build.sourceInfo',
    TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsBuildSourceInfo));
  FSourceInfoFile := Line(cSourceInfoFileKey,
    TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsBuildSourceInfoFile));
  FSourceInfoKey := Line(cSourceInfoKeyKey,
    TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsBuildSourceInfoKey));
  Switch('build.sourceInfo.incrementBuild',
    TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsBuildSourceInfoIncrement));
end;

function TAtlasBuildPipelineCompilerSection.OwnerId: string;
begin
  Result := cBuildPipelineSettingsOwner;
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
  cCaptions: array[TAtlasReleaseCheck] of TAtlasBuildPipelineShellTextId = (
    TAtlasBuildPipelineShellTextId.SettingsReleaseCheckDebugDefine,
    TAtlasBuildPipelineShellTextId.SettingsReleaseCheckDebugInfo,
    TAtlasBuildPipelineShellTextId.SettingsReleaseCheckStackFrames,
    TAtlasBuildPipelineShellTextId.SettingsReleaseCheckAssertions,
    TAtlasBuildPipelineShellTextId.SettingsReleaseCheckRangeChecks,
    TAtlasBuildPipelineShellTextId.SettingsReleaseCheckOverflowChecks,
    TAtlasBuildPipelineShellTextId.SettingsReleaseCheckOptimization,
    TAtlasBuildPipelineShellTextId.SettingsReleaseCheckDebugDcus,
    TAtlasBuildPipelineShellTextId.SettingsReleaseCheckRuntimePackages,
    TAtlasBuildPipelineShellTextId.SettingsReleaseCheckMemoryLeaks,
    TAtlasBuildPipelineShellTextId.SettingsReleaseCheckDebugUnits,
    TAtlasBuildPipelineShellTextId.SettingsReleaseCheckVersionInfo,
    TAtlasBuildPipelineShellTextId.SettingsReleaseCheckVersionMatches,
    TAtlasBuildPipelineShellTextId.SettingsReleaseCheckOutputFolder,
    TAtlasBuildPipelineShellTextId.SettingsReleaseCheckDpiAware,
    TAtlasBuildPipelineShellTextId.SettingsReleaseCheckMapFile,
    TAtlasBuildPipelineShellTextId.SettingsReleaseCheckSbom,
    TAtlasBuildPipelineShellTextId.SettingsReleaseCheckBuildEvents);
var
  mCheck: TAtlasReleaseCheck;
  mCaption: string;
begin
  Switch('build.releaseGuard', TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsReleaseGuard));
  // build.gate steht beim Compiler (#529) und gilt auch hier.
  FConfigs := Line(cReleaseConfigsKey,
    TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsReleaseConfigs));
  Title(TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsReleaseChecksTitle));
  for mCheck := Low(TAtlasReleaseCheck) to High(TAtlasReleaseCheck) do
  begin
    mCaption := TAtlasBuildPipelineShellTexts.Text(cCaptions[mCheck]);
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
    TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsReleaseDebugUnits));
  FVersionSource := Line(cReleaseVersionSourceKey,
    TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsReleaseVersionSource));
  Choice('build.sbom', TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsReleaseSbom),
    [TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsDeploymentOff),
    TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsReleaseSbomAfter)],
    [TAtlasBuildPipelineSettings.cSbomOff, TAtlasBuildPipelineSettings.cSbomAfterRelease]);
  Choice('build.sbomFormat',
    TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SettingsReleaseSbomFormat),
    [cCycloneDxCaption, cSpdxCaption],
    [TAtlasBuildPipelineSettings.cSbomCycloneDx, TAtlasBuildPipelineSettings.cSbomSpdx]);
end;

function TAtlasBuildPipelineReleaseSection.OwnerId: string;
begin
  Result := cBuildPipelineSettingsOwner;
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
