/// <summary>Regel release-build-events: Build-Ereignis nicht portabel oder ungeprüft.</summary>
/// <remarks>
/// release-build-events (#3950): Pre-Build-, Pre-Link- und Post-Build-Ereignisse der .dproj (PreBuildEvent,
/// PreLinkEvent, PostBuildEvent), ausgewertet je Konfiguration und Plattform mit Vererbung, gemeldet am Projektnamen
/// der .dpr bzw. .dpk. Fälle (Option cases):
///   absolute-path         Laufwerks- oder UNC-Pfad außerhalb des Projektordners; Makros, die die .dproj nicht setzt
///                         ($(OUTPUTPATH), $(BDS)), bleiben stehen und zählen nicht.
///   single-configuration  Das Ereignis steht je Plattform nur in einigen der Konfigurationen aus Option
///                         configurations (Vorgabe Debug und Release); unterschiedliche Befehle zählen nicht.
///   unchecked-command     copy, xcopy, del, erase, move oder robocopy ohne Auswertung: Die nächste Zeile prüft
///                         errorlevel nicht, die Zeile hat kein "||", und es ist nicht der letzte Befehl (dessen
///                         Rückgabewert bricht den Bau ab, außer mit &lt;Ereignis>IgnoreExitCode true bzw.
///                         &lt;Ereignis>CancelOnError false). Heuristik: im Zweifel still.
/// Eine Meldung je Ebene, auf der das Ereignis steht. Option ignore: Muster für bewusst lokale Ereignisse
/// (Konfiguration|Plattform|Ereignis oder der Name des Ereignisses). Ohne .dproj oder bei ungültigem XML still.
/// </remarks>
unit Rules.Builtin.ProjectBuildEvents;

interface

uses
  Rules.Contract,
  Rules.Registry;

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
  Atlas.Text.Wildcards,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.PackageReader,
  Atlas.Common.Projects.Paths,
  Rules.Builtin.ProjectFiles,
  Rules.Builtin.ProjectBuildConfig;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TBuildEventText = (Title, AbsolutePath, SingleConfiguration, Unchecked);

const
  cTexts: array[TBuildEventText] of TAtlasText = (
    (De: 'Build-Ereignis nicht portabel oder ungeprüft'; En: 'Build event not portable or unchecked'),
    (De: '%s (%s): absoluter Pfad ''%s'' außerhalb des Projekts.'; En: '%s (%s): absolute path ''%s'' outside the ' +
     'project.'),
    (De: '%s steht nur in %s, nicht in %s (%s).'; En: '%s is set only in %s, not in %s (%s).'),
    (De: '%s (%s): Fehler von %s in Zeile %d wird nicht geprüft.';
     En: '%s (%s): the error of %s in line %d is not checked.'));

{$SCOPEDENUMS OFF}

const
  cEvents: array[0..2] of string = ('PreBuildEvent', 'PreLinkEvent', 'PostBuildEvent');
  cCaseAbsolutePath = 'absolute-path';
  cCaseSingleConfiguration = 'single-configuration';
  cCaseUncheckedCommand = 'unchecked-command';
  /// <summary>Befehle, deren Fehler sonst unbemerkt bleibt (Datei fehlt, Bau trotzdem grün).</summary>
  cFileCommands: array[0..5] of string = ('copy', 'xcopy', 'del', 'erase', 'move', 'robocopy');
  /// <summary>Zeichen vor einem Pfad: Anfang eines Arguments.</summary>
  cPathStarts = [' ', #9, '"', '''', '=', '(', ',', ';', '<', '>'];
  /// <summary>Länge von "C:\" bzw. "\\s".</summary>
  cPathPrefixLength = 3;

/// <summary>Beginnt an AIndex von AText ein Laufwerkspfad ("C:\", "C:/") oder ein UNC-Pfad ("\\server")?</summary>
function IsAbsoluteAt(const AText: string; AIndex: Integer): Boolean;
var
  mFirst: Char;
begin
  if (AIndex + cPathPrefixLength - 1 > Length(AText)) or ((AIndex > 1) and not CharInSet(AText[AIndex - 1],
    cPathStarts)) then
  begin
    Exit(False);
  end;
  mFirst := AText[AIndex];
  if CharInSet(mFirst, ['A'..'Z', 'a'..'z']) and (AText[AIndex + 1] = ':') then
  begin
    Exit(CharInSet(AText[AIndex + 2], ['\', '/']));
  end;
  Result := (mFirst = '\') and (AText[AIndex + 1] = '\') and CharInSet(AText[AIndex + 2],
    ['A'..'Z', 'a'..'z', '0'..'9']);
end;

/// <summary>Der Pfad ab AIndex von AText: in Anführungszeichen bis zum schließenden, sonst bis zum Leerraum.
/// </summary>
function PathAt(const AText: string; AIndex: Integer): string;
var
  mEnd: Integer;
  mQuoted: Boolean;
begin
  mQuoted := (AIndex > 1) and (AText[AIndex - 1] = '"');
  mEnd := AIndex;
  while (mEnd <= Length(AText)) and (AText[mEnd] <> '"') and (mQuoted or not CharInSet(AText[mEnd],
    [' ', #9, #13, #10])) do
  begin
    Inc(mEnd);
  end;
  Result := Copy(AText, AIndex, mEnd - AIndex);
end;

/// <summary>Absolute Pfade im Befehl ACommand außerhalb des Ordners AFolder.</summary>
function ForeignPaths(const ACommand, AFolder: string): TArray<string>;
var
  mIndex: Integer;
  mPath: string;
begin
  Result := nil;
  for mIndex := 1 to Length(ACommand) do
  begin
    if not IsAbsoluteAt(ACommand, mIndex) then
    begin
      Continue;
    end;
    mPath := PathAt(ACommand, mIndex);
    if TProjectPaths.IsAbsolute(TProjectPaths.RelativeTo(AFolder, mPath)) then
    begin
      Result := Result + [mPath];
    end;
  end;
end;

/// <summary>Leerzeile, rem- oder ::-Kommentar?</summary>
function IsBlankLine(const ALine: string): Boolean;
begin
  Result := (ALine = '') or StartsStr('::', ALine) or SameText(ALine, 'rem') or StartsText('rem ', ALine);
end;

/// <summary>Befehlswort der Zeile ALine in Kleinschreibung, ohne führendes @ und ohne .exe.</summary>
function CommandWord(const ALine: string): string;
var
  mEnd: Integer;
begin
  Result := LowerCase(ALine);
  if StartsStr('@', Result) then
  begin
    Result := TrimLeft(Copy(Result, 2, MaxInt));
  end;
  mEnd := Pos(' ', Result);
  if mEnd > 0 then
  begin
    Result := Copy(Result, 1, mEnd - 1);
  end;
  if EndsStr('.exe', Result) then
  begin
    Result := Copy(Result, 1, Length(Result) - Length('.exe'));
  end;
end;

/// <summary>Index der nächsten Zeile mit Befehl nach AIndex in ALines; -1 ohne.</summary>
function NextCommand(const ALines: TArray<string>; AIndex: Integer): Integer;
begin
  Result := AIndex + 1;
  while (Result <= High(ALines)) and IsBlankLine(ALines[Result]) do
  begin
    Inc(Result);
  end;
  if Result > High(ALines) then
  begin
    Result := -1;
  end;
end;

/// <summary>Ist der Befehl in Zeile AIndex von ALines ungeprüft? ALastCounts: Der Rückgabewert des letzten Befehls
/// bricht den Bau nicht ab.</summary>
function IsUnchecked(const ALines: TArray<string>; AIndex: Integer; ALastCounts: Boolean): Boolean;
var
  mNext: Integer;
begin
  if Pos('||', ALines[AIndex]) > 0 then
  begin
    Exit(False);
  end;
  mNext := NextCommand(ALines, AIndex);
  if mNext < 0 then
  begin
    Exit(ALastCounts);
  end;
  Result := not ContainsText(ALines[mNext], 'errorlevel');
end;

/// <summary>Ungeprüfte Dateibefehle in ACommand als Befehlswort und Zeile (ab 1).</summary>
function UncheckedCommands(const ACommand: string; ALastCounts: Boolean): TArray<TPair<string, Integer>>;
var
  mLines: TArray<string>;
  mIndex: Integer;
  mWord: string;
begin
  Result := nil;
  mLines := StringReplace(ACommand, #13, '', [rfReplaceAll]).Split([#10]);
  for mIndex := 0 to High(mLines) do
  begin
    mLines[mIndex] := Trim(mLines[mIndex]);
  end;
  for mIndex := 0 to High(mLines) do
  begin
    mWord := CommandWord(mLines[mIndex]);
    if (IndexStr(mWord, cFileCommands) >= 0) and IsUnchecked(mLines, mIndex, ALastCounts) then
    begin
      Result := Result + [TPair<string, Integer>.Create(mWord, mIndex + 1)];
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
  Result := SameText(Trim(TProjectPaths.PropertyOf(AProject, AEvent + 'IgnoreExitCode')), 'true') or
    SameText(Trim(TProjectPaths.PropertyOf(AProject, AEvent + 'CancelOnError')), 'false');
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
    procedure CheckConfigurations(const AProject: TProjectInfo);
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
  mCommandLine: TPair<string, Integer>;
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
    for mCommandLine in UncheckedCommands(mCommand, IgnoresExitCode(AProject, AEvent)) do
    begin
      Add(cTexts[TBuildEventText.Unchecked].Fmt([AEvent, mOrigin, mCommandLine.Key, mCommandLine.Value]));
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

procedure TBuildEventCheck.CheckConfigurations(const AProject: TProjectInfo);
var
  mByKey: TDictionary<string, string>;
  mEvent, mPlatform, mKey: string;
  mParts, mKeys: TArray<string>;
begin
  mByKey := TDictionary<string, string>.Create;
  try
    for mEvent in cEvents do
    begin
      for mPlatform in AProject.Platforms do
      begin
        CheckPlatform(mPlatform, mEvent, mByKey);
      end;
    end;
    mKeys := mByKey.Keys.ToArray;
    TArray.Sort<string>(mKeys);
    for mKey in mKeys do
    begin
      mParts := mKey.Split([#9]);
      Add(cTexts[TBuildEventText.SingleConfiguration].Fmt([mParts[0], mParts[1], mParts[2], mByKey[mKey]]));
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
  if not ReadProjectFiles(AContext, mSource, mProjectText, mProjectFile, mProject) then
  begin
    Exit;
  end;
  mCheck := Default(TBuildEventCheck);
  mCheck.Targets := ReadBuildTargets(mProjectFile, mProjectText, TArray<string>.Create(cEvents[0], cEvents[1],
    cEvents[2]));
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
      for mEvent in cEvents do
      begin
        mCheck.CheckTarget(mTarget, mEvent);
      end;
    end;
    if mCheck.Enabled(cCaseSingleConfiguration) and (Length(mCheck.Configurations) > 1) then
    begin
      mCheck.CheckConfigurations(mProject);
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
  TAtlasTextTables.Add('Rules.Builtin.ProjectBuildEvents', cTexts);

end.
