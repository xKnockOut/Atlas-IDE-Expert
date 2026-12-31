/// <summary>Regel release-build-events: Build-Ereignis nicht portabel oder ungeprüft.</summary>
/// <remarks>
/// release-build-events (#3950): Pre-Build-, Pre-Link- und Post-Build-Ereignisse der .dproj (PreBuildEvent,
/// PreLinkEvent, PostBuildEvent), ausgewertet je Konfiguration und Plattform mit Vererbung, gemeldet am Projektnamen
/// der .dpr bzw. .dpk. Fälle (Option cases):
///   absolute-path         Laufwerks- oder UNC-Pfad außerhalb des Projektordners; Makros, die die .dproj nicht setzt
///                         ($(OUTPUTPATH), $(BDS)), bleiben stehen und zählen nicht, Kommentarzeilen auch nicht.
///   single-configuration  Das Ereignis steht je Plattform nur in einigen der Konfigurationen aus Option
///                         configurations (Vorgabe Debug und Release); unterschiedliche Befehle zählen nicht.
///   unchecked-command     copy, xcopy, del, erase, move oder robocopy ohne Auswertung: Weder die Zeile noch die
///                         nächste prüft errorlevel, die Zeile hat kein "||", und es ist nicht der letzte Befehl
///                         (dessen Rückgabewert bricht den Bau ab, außer mit &lt;Ereignis>IgnoreExitCode true bzw.
///                         &lt;Ereignis>CancelOnError false). Heuristik: im Zweifel still.
/// Eine Meldung je Ebene, auf der das Ereignis steht. Option ignore: Muster für bewusst lokale Ereignisse
/// (Konfiguration|Plattform|Ereignis oder der Name des Ereignisses). Ohne .dproj oder bei ungültigem XML still.
/// </remarks>
unit Rules.Internals.Builtin.ProjectBuildEvents;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry;

const
  cReleaseBuildEventsRuleId = 'release-build-events';

type
  TReleaseBuildEventsRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Meldet release-build-events in ARegistry an.</summary>
procedure RegisterProjectBuildEventRules(ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Text.Arrays,
  Atlas.Text.BuildEvents,
  Atlas.Text.Wildcards,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.PackageReader,
  Atlas.Common.Projects.Paths,
  Rules.Internals.Builtin.ProjectFiles,
  Rules.Internals.Builtin.ProjectBuildConfig;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TBuildEventText = (Title, AbsolutePath, SingleConfiguration, SingleConfigurationOnly, Unchecked);

const
  cTexts: array[TBuildEventText] of TAtlasText = (
    (De: 'Build-Ereignis nicht portabel oder ungeprüft'; En: 'Build event not portable or unchecked'),
    (De: '%s (%s): absoluter Pfad ''%s'' außerhalb des Projekts.'; En: '%s (%s): absolute path ''%s'' outside the ' +
     'project.'),
    (De: '%s steht nur in %s, nicht in %s (%s).'; En: '%s is set only in %s, not in %s (%s).'),
    (De: '%s steht nur in %s, nicht in %s.'; En: '%s is set only in %s, not in %s.'),
    (De: '%s (%s): Fehler von %s in Zeile %d wird nicht geprüft.';
     En: '%s (%s): the error of %s in line %d is not checked.'));

{$SCOPEDENUMS OFF}

const
  cCaseAbsolutePath = 'absolute-path';
  cCaseSingleConfiguration = 'single-configuration';
  cCaseUncheckedCommand = 'unchecked-command';

/// <summary>Absolute Pfade im Befehl ACommand, die nicht vom Ordner AFolder ausgehen; dieselbe Grenze wie im
/// Release-Wächter
/// des Plugins.</summary>
function ForeignPaths(const ACommand, AFolder: string): TArray<string>;
var
  mPath: string;
begin
  Result := nil;
  for mPath in TBuildEventScan.AbsolutePaths(ACommand) do
  begin
    if not TBuildEventScan.StartsAt(mPath, AFolder) then
    begin
      Result := Result + [mPath];
    end;
  end;
end;

/// <summary>Ebene, auf der AProject die Eigenschaft AName zuletzt setzt (Projekt, Konfiguration, Plattform).</summary>
function OriginOf(const AProject: TProjectInfo; const AName: string): string;
var
  mPair: TPair<string, string>;
begin
  Result := '';
  for mPair in AProject.PropertyOrigins do
  begin
    if SameText(mPair.Key, AName) then
    begin
      Result := mPair.Value;
    end;
  end;
end;

/// <summary>Bricht der Rückgabewert des letzten Befehls von AEvent den Bau nicht ab (IgnoreExitCode true bzw.
/// CancelOnError false)?</summary>
function IgnoresExitCode(const AProject: TProjectInfo; const AEvent: string): Boolean;
begin
  Result := TBuildEventScan.IgnoresExitCode(TProjectPaths.PropertyOf(AProject, AEvent +
    TBuildEventScan.cIgnoreExitCode), TProjectPaths.PropertyOf(AProject, AEvent + TBuildEventScan.cCancelOnError));
end;

type
  /// <summary>Ein Lauf von release-build-events über die Ziele einer .dproj; sammelt die Meldungen ohne
  /// Wiederholung.</summary>
  TBuildEventCheck = record
    Targets: TArray<TProjectInfo>;
    Folder: string;
    Cases, Configurations, Ignore: TArray<string>;
    Messages: TList<string>;
    function Enabled(const ACase: string): Boolean;
    function Ignored(const AProject: TProjectInfo; const AEvent: string): Boolean;
    function EventOf(const AConfig, APlatform, AEvent: string; out AValue: string): Boolean;
    procedure Add(const AMessage: string);
    procedure CheckTarget(const AProject: TProjectInfo; const AEvent: string);
    procedure CheckPlatform(const APlatform, AEvent: string; AByKey: TDictionary<string, string>);
    /// <summary>Die Plattformen der ausgewerteten Ziele, je einmal; '' bei einer .dproj ohne Plattform.</summary>
    function Platforms: TArray<string>;
    /// <summary>Fall single-configuration: je Ereignis und Plattform die Konfigurationen, denen es fehlt.</summary>
    procedure CheckConfigurations;
  end;

function TBuildEventCheck.Enabled(const ACase: string): Boolean;
begin
  Result := IndexText(ACase, Cases) >= 0;
end;

function TBuildEventCheck.Ignored(const AProject: TProjectInfo; const AEvent: string): Boolean;
var
  mMask, mKey: string;
begin
  mKey := AProject.Config + '|' + AProject.Platform + '|' + AEvent;
  for mMask in Ignore do
  begin
    if TTextWildcards.Match(mMask, mKey, True) or TTextWildcards.Match(mMask, AEvent, True) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TBuildEventCheck.EventOf(const AConfig, APlatform, AEvent: string; out AValue: string): Boolean;
var
  mTarget: TProjectInfo;
begin
  AValue := '';
  for mTarget in Targets do
  begin
    if SameText(mTarget.Config, AConfig) and SameText(mTarget.Platform, APlatform) then
    begin
      AValue := Trim(TProjectPaths.PropertyOf(mTarget, AEvent));
      Exit((AValue = '') or not Ignored(mTarget, AEvent));
    end;
  end;
  Result := False;
end;

procedure TBuildEventCheck.Add(const AMessage: string);
begin
  if not Messages.Contains(AMessage) then
  begin
    Messages.Add(AMessage);
  end;
end;

procedure TBuildEventCheck.CheckTarget(const AProject: TProjectInfo; const AEvent: string);
var
  mCommand, mOrigin, mPath: string;
  mCommandLine: TBuildEventCommand;
begin
  mCommand := Trim(TProjectPaths.PropertyOf(AProject, AEvent));
  if (mCommand = '') or Ignored(AProject, AEvent) then
  begin
    Exit;
  end;
  mOrigin := OriginOf(AProject, AEvent);
  if Enabled(cCaseAbsolutePath) then
  begin
    for mPath in ForeignPaths(mCommand, Folder) do
    begin
      Add(cTexts[TBuildEventText.AbsolutePath].Fmt([AEvent, mOrigin, mPath]));
    end;
  end;
  if Enabled(cCaseUncheckedCommand) then
  begin
    for mCommandLine in TBuildEventScan.UncheckedCommands(mCommand, IgnoresExitCode(AProject, AEvent)) do
    begin
      Add(cTexts[TBuildEventText.Unchecked].Fmt([AEvent, mOrigin, mCommandLine.Name, mCommandLine.Line]));
    end;
  end;
end;

procedure TBuildEventCheck.CheckPlatform(const APlatform, AEvent: string; AByKey: TDictionary<string, string>);
var
  mConfig, mValue, mKey, mPlatforms: string;
  mPresent, mMissing: TArray<string>;
begin
  mPresent := nil;
  mMissing := nil;
  for mConfig in Configurations do
  begin
    if not EventOf(mConfig, APlatform, AEvent, mValue) then
    begin
      Continue;
    end;
    if mValue = '' then
    begin
      mMissing := mMissing + [mConfig];
    end
    else
    begin
      mPresent := mPresent + [mConfig];
    end;
  end;
  if (mPresent = nil) or (mMissing = nil) then
  begin
    Exit;
  end;
  mKey := AEvent + #9 + string.Join(', ', mPresent) + #9 + string.Join(', ', mMissing);
  if AByKey.TryGetValue(mKey, mPlatforms) then
  begin
    AByKey[mKey] := mPlatforms + ', ' + APlatform;
  end
  else
  begin
    AByKey.Add(mKey, APlatform);
  end;
end;

function TBuildEventCheck.Platforms: TArray<string>;
var
  mTarget: TProjectInfo;
begin
  Result := nil;
  for mTarget in Targets do
  begin
    TTextArrays.AddMissingTexts(Result, TArray<string>.Create(mTarget.Platform));
  end;
end;

/// <summary>Meldung zu AKey (Ereignis, vorhandene und fehlende Konfigurationen, durch Tab getrennt) mit den
/// Plattformen APlatforms.</summary>
function ConfigurationMessage(const AKey, APlatforms: string): string;
var
  mParts: TArray<string>;
begin
  mParts := AKey.Split([#9]);
  if APlatforms = '' then
  begin
    Result := cTexts[TBuildEventText.SingleConfigurationOnly].Fmt([mParts[0], mParts[1], mParts[2]]);
  end
  else
  begin
    Result := cTexts[TBuildEventText.SingleConfiguration].Fmt([mParts[0], mParts[1], mParts[2], APlatforms]);
  end;
end;

procedure TBuildEventCheck.CheckConfigurations;
var
  mByKey: TDictionary<string, string>;
  mEvent, mPlatform, mKey: string;
  mPlatforms, mKeys: TArray<string>;
begin
  // Die Plattformen der Ziele, nicht die Liste der .dproj: Ohne <Platforms> gilt die Vorgabeplattform.
  mPlatforms := Platforms;
  mByKey := TDictionary<string, string>.Create;
  try
    for mEvent in TBuildEventScan.cEvents do
    begin
      for mPlatform in mPlatforms do
      begin
        CheckPlatform(mPlatform, mEvent, mByKey);
      end;
    end;
    mKeys := mByKey.Keys.ToArray;
    TArray.Sort<string>(mKeys);
    for mKey in mKeys do
    begin
      Add(ConfigurationMessage(mKey, mByKey[mKey]));
    end;
  finally
    mByKey.Free;
  end;
end;

{ TReleaseBuildEventsRule }

function TReleaseBuildEventsRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cReleaseBuildEventsRuleId, TRuleSeverity.Warning,
    cTexts[TBuildEventText.Title].Text);
end;

/// <summary>Die Konfigurationen aus AWanted, die AProject hat.</summary>
function ExistingConfigs(const AProject: TProjectInfo; const AWanted: TArray<string>): TArray<string>;
var
  mConfig: string;
begin
  Result := nil;
  for mConfig in AWanted do
  begin
    if IndexText(mConfig, AProject.Configs) >= 0 then
    begin
      Result := Result + [mConfig];
    end;
  end;
end;

procedure TReleaseBuildEventsRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mSource: TPackageSource;
  mProjectText, mProjectFile, mEvent, mMessage: string;
  mProject, mTarget: TProjectInfo;
  mCheck: TBuildEventCheck;
begin
  // Ohne den Namen eines Ereignisses im Text gibt es nichts zu melden; die Auswertung je Konfiguration und Plattform
  // liest die .dproj jedes Mal ganz.
  if not ReadProjectFiles(AContext, mSource, mProjectText, mProjectFile, mProject) or
    not TBuildEventScan.Mentions(mProjectText) then
  begin
    Exit;
  end;
  mCheck := Default(TBuildEventCheck);
  mCheck.Targets := ReadBuildTargets(mProjectFile, mProjectText, TArray<string>.Create(TBuildEventScan.cEvents[0],
    TBuildEventScan.cEvents[1], TBuildEventScan.cEvents[2]));
  mCheck.Folder := TProjectPaths.DirectoryOf(mProjectFile);
  mCheck.Cases := TRuleOptions.Strings(AContext.Options, 'cases', TArray<string>.Create(cCaseAbsolutePath,
    cCaseSingleConfiguration, cCaseUncheckedCommand));
  mCheck.Configurations := ExistingConfigs(mProject, TRuleOptions.Strings(AContext.Options, 'configurations',
    TArray<string>.Create('Debug', 'Release')));
  mCheck.Ignore := TRuleOptions.Strings(AContext.Options, 'ignore', nil);
  mCheck.Messages := TList<string>.Create;
  try
    for mTarget in mCheck.Targets do
    begin
      for mEvent in TBuildEventScan.cEvents do
      begin
        mCheck.CheckTarget(mTarget, mEvent);
      end;
    end;
    if mCheck.Enabled(cCaseSingleConfiguration) and (Length(mCheck.Configurations) > 1) then
    begin
      mCheck.CheckConfigurations;
    end;
    for mMessage in mCheck.Messages do
    begin
      AReport.Add(mSource.NameRange, mMessage);
    end;
  finally
    mCheck.Messages.Free;
  end;
end;

procedure RegisterProjectBuildEventRules(ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TReleaseBuildEventsRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.ProjectBuildEvents', cTexts);

end.
