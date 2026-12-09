unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.ReleaseGuard;

// Release-Build-Wächter in der IDE (#533); Entscheidung und Prüfungen in
// Atlas.IDE.BuildPipeline.Pipeline.ReleaseGuard.
// - Optionen: aus der laufenden IDE (#396) für die Konfiguration und Plattform
//   des Builds, mit geerbten Werten und ungespeicherten Änderungen, nicht aus
//   der .dproj auf der Platte (Zugriff reicht die Shell herein). Der
//   Projektquelltext (.dpr) kommt aus dem Editorpuffer, sonst von der Platte.
// - Meldungen: Atlas-Gruppe des Meldungsfensters, eine Kopfzeile, je Verstoß
//   eine Zeile „[Regel-ID] Text mit Hinweis, wo die Option zu ändern ist“;
//   ReportMemoryLeaksOnShutdown als Zeile mit Datei und Zeile (Doppelklick
//   springt hin). Bei block bricht TAtlasIdeCompileEvents den Build ab und
//   schreibt den Grund dazu.
// Teilnehmer, Projekt-Zusammenfassung (#592) und Befehl Atlas.CheckRelease
// setzt die Shell zusammen (Atlas.IDE.BuildPipeline.Shell.Checks).
// Nur im Hauptthread; alles ohne Zustand, damit der Teilnehmer (gehört den
// Compile-Ereignissen) kein Objekt dieser Unit überleben muss.

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Build.GateBranches,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard;

type
  /// <summary>Rohwert der Projektoption AName (mit Erbe und ungespeicherten Änderungen) für AConfiguration und
  /// APlatform.</summary>
  TAtlasProjectOptionFunc = reference to function(const AProject: IOTAProject; const AConfiguration, APlatform,
    AName: string): string;
  /// <summary>Hat AProject die Konfiguration AName?</summary>
  TAtlasProjectConfigurationFunc = reference to function(const AProject: IOTAProject; const AName: string): Boolean;

  /// <summary>Zugriff auf die Optionen eines Projekts in der laufenden IDE; die Shell reicht ihn herein.</summary>
  TAtlasReleaseProjectAccess = record
    Value: TAtlasProjectOptionFunc;
    HasConfiguration: TAtlasProjectConfigurationFunc;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Meldung des Befehls „Release-Build prüfen“ ohne Verstöße.</summary>
  TAtlasReleaseNotice = (NoProject, NoConfiguration, Unreadable, Clean);
{$SCOPEDENUMS OFF}

  TAtlasIdeReleaseGuard = class
  public const
    cMessageGroup = 'Atlas';
    /// <summary>Option „Mit Laufzeit-Packages linken“ in IOTAProjectOptions bzw. der .dproj (#2301). Der Name steht
    /// in einer Konstanten, weil er nur in der laufenden IDE zu belegen ist (Handtest).</summary>
    cRuntimePackagesOption = 'UsePackages';
  public
    /// <summary>Optionen von AProject für AConfiguration/APlatform aus der IDE, ohne LastVersion; False, wenn nicht
    /// lesbar.</summary>
    class function ReadOptions(const AProject: IOTAProject; const AConfiguration, APlatform: string;
      const AAccess: TAtlasReleaseProjectAccess; out AOptions: TAtlasReleaseOptions): Boolean; static;
    /// <summary>Text eines Verstoßes mit Regel-ID und Hinweis, wo die Option zu ändern ist.</summary>
    class function FindingText(const AOptions: TAtlasReleaseOptions;
      const AFinding: TAtlasReleaseFinding): string; static;
    /// <summary>Verstöße im Meldungsfenster; liefert bei Blocked den Grund für den Abbruch mit ARules (Regel-IDs
    /// ohne Doppelte). ALevel nennt Stufe und Branch, wenn sie aus build.gateByBranch kommt (#2634). AAsking: Atlas
    /// fragt nach dem Abbruch (#2639); die Meldung nennt dann nicht das Übergehen binnen 10 s.</summary>
    class function Report(const AOptions: TAtlasReleaseOptions; const AFindings: TAtlasReleaseFindings;
      AOutcome: TAtlasReleaseOutcome; const ARules: TArray<string>; const ALevel: TAtlasGateLevel;
      AAsking: Boolean): string; static;
    /// <summary>Meldung im Meldungsfenster; AProject ist die .dproj, AConfiguration und APlatform nur für Clean.
    /// </summary>
    class procedure Notify(ANotice: TAtlasReleaseNotice; const AProject, AConfiguration, APlatform: string); static;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Projects.Contract,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.GateOverride,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.GateOverride,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Texts;

function MessageServices(out AMessages: IOTAMessageServices; out AGroup: IOTAMessageGroup): Boolean;
begin
  AGroup := nil;
  Result := Supports(BorlandIDEServices, IOTAMessageServices, AMessages);
  if not Result then
  begin
    Exit;
  end;
  // Gruppe nicht dauerhaft halten (Hinweis in ToolsAPI); bei Bedarf neu anlegen.
  AGroup := AMessages.GetGroup(TAtlasIdeReleaseGuard.cMessageGroup);
  if AGroup = nil then
  begin
    AGroup := AMessages.AddMessageGroup(TAtlasIdeReleaseGuard.cMessageGroup);
  end;
end;

procedure Say(const AText: string);
var
  mMessages: IOTAMessageServices;
  mGroup: IOTAMessageGroup;
begin
  if not MessageServices(mMessages, mGroup) then
  begin
    Exit;
  end;
  mMessages.AddTitleMessage(AText, mGroup);
  mMessages.ShowMessageView(mGroup);
end;

/// <summary>.dpr bzw. .dpk des Projekts: aus den Moduldateien, sonst neben der .dproj.</summary>
function ProjectSourceOf(const AProject: IOTAProject): string;
var
  mIndex: Integer;
  mName: string;
begin
  Result := '';
  try
    for mIndex := 0 to AProject.ModuleFileCount - 1 do
    begin
      mName := AProject.ModuleFileEditors[mIndex].FileName;
      if TAtlasIdeFiles.IsProjectSource(mName) then
      begin
        Exit(mName);
      end;
    end;
  except
    // Rückfall unten.
    on E: Exception do
      TAtlasGuard.Log('Release-Prüfung: Moduldateien nicht lesbar: ' + TAtlasGuard.ErrorText(E)); // german-ok Protokoll
  end;
  if FileExists(ChangeFileExt(AProject.FileName, '.dpk')) then
  begin
    Result := ChangeFileExt(AProject.FileName, '.dpk');
  end
  else if FileExists(ChangeFileExt(AProject.FileName, '.dpr')) then
  begin
    Result := ChangeFileExt(AProject.FileName, '.dpr');
  end;
end;

function SourceText(const AFileName: string): string;
var
  mBuffer: IOTAEditBuffer;
begin
  Result := '';
  if AFileName = '' then
  begin
    Exit;
  end;
  mBuffer := TAtlasIdeFiles.BufferOf(AFileName);
  if mBuffer <> nil then
  begin
    Exit(TAtlasEditorBuffer.Text(mBuffer));
  end;
  try
    if FileExists(AFileName) then
    begin
      Result := TAtlasTextFile.Load(AFileName).Text;
    end;
  except
    on E: Exception do
    begin
      if not TAtlasTextFile.IsReadError(E) then
      begin
        raise;
      end;
      Result := '';
    end;
  end;
end;

{ TAtlasIdeReleaseGuard }

class function TAtlasIdeReleaseGuard.ReadOptions(const AProject: IOTAProject; const AConfiguration,
  APlatform: string; const AAccess: TAtlasReleaseProjectAccess; out AOptions: TAtlasReleaseOptions): Boolean;

  function Value(const AName: string): string;
  begin
    Result := Trim(AAccess.Value(AProject, AConfiguration, APlatform, AName));
  end;

begin
  AOptions := Default(TAtlasReleaseOptions);
  Result := False;
  if (AProject = nil) or (AProject.ProjectOptions = nil) then
  begin
    Exit;
  end;
  AOptions.Project := AProject.FileName;
  AOptions.Configuration := AConfiguration;
  AOptions.Platform := APlatform;
  AOptions.Defines := TAtlasProjectContext.List(Value('DCC_Define'));
  AOptions.DebugInformation := Value('DCC_DebugInformation');
  AOptions.DebugInfoInExe := Value('DCC_DebugInfoInExe');
  AOptions.StackFrames := Value('DCC_GenerateStackFrames');
  AOptions.Assertions := Value('DCC_AssertionsAtRuntime');
  AOptions.RangeChecks := Value('DCC_RangeChecking');
  AOptions.OverflowChecks := Value('DCC_IntegerOverflowCheck');
  AOptions.Optimization := Value('DCC_Optimize');
  AOptions.DebugDcus := Value('DCC_DebugDCUs');
  AOptions.RuntimePackages := Value(cRuntimePackagesOption);
  AOptions.IncludeVersionInfo := Value('VerInfo_IncludeVerInfo');
  AOptions.AutoIncrementVersion := Value('VerInfo_AutoGenVersion');
  if AOptions.AutoIncrementVersion = '' then
  begin
    AOptions.AutoIncrementVersion := Value('VerInfo_AutoIncVersion');
  end;
  AOptions.VersionKeys := Value('VerInfo_Keys');
  AOptions.MajorVersion := Value('VerInfo_MajorVer');
  AOptions.MinorVersion := Value('VerInfo_MinorVer');
  AOptions.ReleaseVersion := Value('VerInfo_Release');
  AOptions.BuildVersion := Value('VerInfo_Build');
  AOptions.OutputFolder := Value('DCC_ExeOutput');
  AOptions.HasDebugConfiguration := AAccess.HasConfiguration(AProject, TAtlasReleaseOptions.cDebugConfiguration);
  if AOptions.HasDebugConfiguration then
  begin
    AOptions.DebugOutputFolder := Trim(AAccess.Value(AProject, TAtlasReleaseOptions.cDebugConfiguration, APlatform,
      'DCC_ExeOutput'));
    AOptions.DebugRuntimePackages := Trim(AAccess.Value(AProject, TAtlasReleaseOptions.cDebugConfiguration,
      APlatform, cRuntimePackagesOption));
  end;
  AOptions.SourceFile := ProjectSourceOf(AProject);
  AOptions.IsPackage := SameText(ExtractFileExt(AOptions.SourceFile), '.dpk');
  AOptions.Source := SourceText(AOptions.SourceFile);
  Result := True;
end;

class function TAtlasIdeReleaseGuard.FindingText(const AOptions: TAtlasReleaseOptions;
  const AFinding: TAtlasReleaseFinding): string;
const
  cIds: array[TAtlasReleaseIssue] of TAtlasBuildPipelineTextId = (
    TAtlasBuildPipelineTextId.ReleaseIssueDebugDefine, TAtlasBuildPipelineTextId.ReleaseIssueDebugInfo,
    TAtlasBuildPipelineTextId.ReleaseIssueDebugInfoInExe, TAtlasBuildPipelineTextId.ReleaseIssueStackFrames,
    TAtlasBuildPipelineTextId.ReleaseIssueAssertions, TAtlasBuildPipelineTextId.ReleaseIssueRangeChecks,
    TAtlasBuildPipelineTextId.ReleaseIssueOverflowChecks, TAtlasBuildPipelineTextId.ReleaseIssueOptimization,
    TAtlasBuildPipelineTextId.ReleaseIssueDebugDcus, TAtlasBuildPipelineTextId.ReleaseIssueRuntimePackages,
    TAtlasBuildPipelineTextId.ReleaseIssueMemoryLeaks, TAtlasBuildPipelineTextId.ReleaseIssueDebugUnit,
    TAtlasBuildPipelineTextId.ReleaseIssueVersionMissing, TAtlasBuildPipelineTextId.ReleaseIssueVersionUnchanged,
    TAtlasBuildPipelineTextId.ReleaseIssueOutputFolder);
  cStates: array[Boolean] of TAtlasBuildPipelineTextId = (TAtlasBuildPipelineTextId.ReleaseOff,
    TAtlasBuildPipelineTextId.ReleaseOn);
var
  mId: TAtlasBuildPipelineTextId;
  mConfiguration, mPlatform, mText: string;
begin
  mId := cIds[AFinding.Issue];
  if AFinding.FollowsDebug then
  begin
    mId := TAtlasBuildPipelineTextId.ReleaseIssueRuntimePackagesDebug;
  end;
  mConfiguration := AOptions.Configuration;
  mPlatform := AOptions.Platform;
  case AFinding.Issue of
    TAtlasReleaseIssue.DebugInfo, TAtlasReleaseIssue.StackFrames, TAtlasReleaseIssue.Assertions,
    TAtlasReleaseIssue.RangeChecks, TAtlasReleaseIssue.OverflowChecks, TAtlasReleaseIssue.Optimization,
    TAtlasReleaseIssue.DebugDcus, TAtlasReleaseIssue.RuntimePackages:
      mText := TAtlasBuildPipelineTexts.Fmt(mId, [TAtlasBuildPipelineTexts.Text(cStates[not AFinding.Expected]),
        TAtlasBuildPipelineTexts.Text(cStates[AFinding.Expected]), mConfiguration, mPlatform]);
    TAtlasReleaseIssue.MemoryLeaks:
      mText := TAtlasBuildPipelineTexts.Text(mId);
    TAtlasReleaseIssue.DebugUnit:
      mText := TAtlasBuildPipelineTexts.Fmt(mId, [AFinding.Value]);
    TAtlasReleaseIssue.VersionUnchanged, TAtlasReleaseIssue.OutputFolder:
      mText := TAtlasBuildPipelineTexts.Fmt(mId, [AFinding.Value, mConfiguration, mPlatform]);
  else
    mText := TAtlasBuildPipelineTexts.Fmt(mId, [mConfiguration, mPlatform]);
  end;
  Result := '[' + AFinding.Rule + '] ' + mText;
end;

/// <summary>Befunde in der Meldungsansicht; ohne Befund nichts.</summary>
procedure ShowFindings(const AOptions: TAtlasReleaseOptions; const AFindings: TAtlasReleaseFindings;
  AOutcome: TAtlasReleaseOutcome; const ALevel: TAtlasGateLevel; AAsking: Boolean);
var
  mMessages: IOTAMessageServices;
  mGroup: IOTAMessageGroup;
  mLineRef: Pointer;
  mFinding: TAtlasReleaseFinding;
begin
  if (Length(AFindings) = 0) or not MessageServices(mMessages, mGroup) then
  begin
    Exit;
  end;
  mMessages.AddTitleMessage(TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.ReleaseFindings,
    [Length(AFindings), ExtractFileName(AOptions.Project), AOptions.Configuration, AOptions.Platform]) +
    TAtlasBuildPipelineTexts.Origin(ALevel), mGroup);
  for mFinding in AFindings do
  begin
    if (mFinding.FileName <> '') and (mFinding.Line > 0) then
    begin
      mMessages.AddToolMessage(mFinding.FileName, TAtlasIdeReleaseGuard.FindingText(AOptions, mFinding), 'Atlas',
        mFinding.Line, 1, nil, mLineRef, mGroup);
    end
    else
    begin
      mMessages.AddTitleMessage('  ' + TAtlasIdeReleaseGuard.FindingText(AOptions, mFinding), mGroup);
    end;
  end;
  case AOutcome of
    TAtlasReleaseOutcome.Blocked:
      mMessages.AddTitleMessage(TAtlasGateOverrideTexts.BlockedText(TAtlasGateOverrideSource.Release, ALevel,
        AAsking), mGroup);
    TAtlasReleaseOutcome.Overridden:
      mMessages.AddTitleMessage(TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.ReleaseOverridden), mGroup);
  else
    // Übrige Werte bewusst ohne Wirkung.
  end;
  mMessages.ShowMessageView(mGroup);
end;

class function TAtlasIdeReleaseGuard.Report(const AOptions: TAtlasReleaseOptions;
  const AFindings: TAtlasReleaseFindings; AOutcome: TAtlasReleaseOutcome; const ARules: TArray<string>;
  const ALevel: TAtlasGateLevel; AAsking: Boolean): string;
begin
  Result := '';
  if AOutcome = TAtlasReleaseOutcome.Blocked then
  begin
    Result := TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.ReleaseBlockReason,
      [Length(AFindings)]) + ': ' + string.Join(', ', ARules);
  end;
  ShowFindings(AOptions, AFindings, AOutcome, ALevel, AAsking);
end;

class procedure TAtlasIdeReleaseGuard.Notify(ANotice: TAtlasReleaseNotice; const AProject, AConfiguration,
  APlatform: string);
var
  mName: string;
begin
  mName := ExtractFileName(AProject);
  case ANotice of
    TAtlasReleaseNotice.NoProject:
      Say(TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.ReleaseNoProject));
    TAtlasReleaseNotice.NoConfiguration:
      Say(TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.ReleaseNoConfiguration, [mName]));
    TAtlasReleaseNotice.Unreadable:
      Say(TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.ReleaseUnreadable, [mName]));
    TAtlasReleaseNotice.Clean:
      Say(TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.ReleaseClean, [mName, AConfiguration, APlatform]));
  end;
end;

end.
