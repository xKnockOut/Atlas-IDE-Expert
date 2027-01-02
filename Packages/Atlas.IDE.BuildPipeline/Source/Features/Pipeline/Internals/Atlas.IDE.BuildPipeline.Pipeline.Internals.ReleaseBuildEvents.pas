/// <summary>Prüfung buildEvents des Release-Wächters: Build-Ereignisse nicht portabel, ungeprüft oder nur in einer
/// Konfiguration.</summary>
/// <remarks>
/// Prüfung buildEvents des Release-Build-Wächters (#3950), ohne VCL und Open Tools API; Regel-ID wie die Prüfregel
/// release-build-events des Servers, dieselbe Heuristik (Atlas.Text.BuildEvents). Geprüft werden Pre-Build-, Pre-Link-
/// und Post-Build-Ereignis der Konfiguration und Plattform des Builds, wie die IDE sie mit Erbe liefert:
/// - BuildEventPath: absoluter Laufwerks- oder UNC-Pfad außerhalb des Projektordners (Ordner der .dproj); Makros wie
///   $(OUTPUTPATH) bleiben stehen und zählen nicht.
/// - BuildEventUnchecked: copy, xcopy, del, erase, move oder robocopy ohne Fehlerprüfung, mit Zeile im Ereignis.
/// - BuildEventConfiguration: Das Ereignis steht nur in der geprüften Konfiguration oder nur in Debug (dieselbe
///   Plattform); unterschiedliche Befehle zählen nicht. Ohne Konfiguration Debug oder beim Build von Debug selbst
///   kein Vergleich.
/// Die Optionen ignore, cases und configurations der Prüfregel aus atlas.json gelten auch hier (#4320): ein
/// ausgenommenes Ereignis zählt auch beim Vergleich nicht, und mit gesetztem configurations vergleicht Atlas nur
/// Konfigurationen aus der Liste. Ohne die Option bleibt es beim Vergleich der gebauten Konfiguration mit Debug, auch
/// wenn sie nicht Release heißt (build.releaseConfigs).
/// Der Abschnitt „Build-Ereignisse“ (….Pipeline.Providers.BuildEventsPage) prüft mit EventFindings einzelne Ereignisse
/// und vergleicht in Debug mit der Release-Konfiguration.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Internals.ReleaseBuildEvents;

interface

uses
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard;

const
  /// <summary>Regel-ID der Prüfung, gleich der Prüfregel des Servers.</summary>
  cReleaseBuildEventsRule = 'release-build-events';

type
  /// <summary>Wofür Atlas ein Build-Ereignis prüft.</summary>
  TAtlasBuildEventScope = record
    /// <summary>Projektdatei (.dproj) mit Ordner.</summary>
    Project: string;
    /// <summary>Geprüfte Konfiguration.</summary>
    Configuration: string;
    /// <summary>Vergleichskonfiguration; '' = ohne Vergleich.</summary>
    Other: string;
    /// <summary>Plattform beider Konfigurationen.</summary>
    Platform: string;
    /// <summary>Optionen der Prüfregel.</summary>
    Rule: TAtlasBuildEventRule;
  private
    /// <summary>Ist der Fall ACase (Name wie in cases) an?</summary>
    function Checks(const ACase: string): Boolean;
    /// <summary>Nimmt ignore das Ereignis AEvent in der Konfiguration AConfiguration aus?</summary>
    function Ignores(const AConfiguration, AEvent: string): Boolean;
    /// <summary>Vergleicht Atlas die beiden Konfigurationen?</summary>
    function Compares: Boolean;
  end;

  TAtlasReleaseBuildEvents = class
  public
    /// <summary>Befunde zu den Build-Ereignissen von AOptions in der Reihenfolge der Ereignisse: je Ereignis Pfade,
    /// ungeprüfte Befehle, dann der Vergleich mit Debug.</summary>
    class function Findings(const AOptions: TAtlasReleaseOptions): TAtlasReleaseFindings; static;
    /// <summary>Befunde zu einem Ereignis im Umfang AScope: Pfade, ungeprüfte Befehle, dann der Vergleich der
    /// Konfigurationen.</summary>
    class function EventFindings(const AEvent: TAtlasReleaseBuildEvent;
      const AScope: TAtlasBuildEventScope): TAtlasReleaseFindings; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.BuildEvents,
  Atlas.Text.Wildcards;

const
  /// <summary>Fälle der Option cases, Namen wie in der Prüfregel des Servers.</summary>
  cCaseAbsolutePath = 'absolute-path';
  cCaseSingleConfiguration = 'single-configuration';
  cCaseUncheckedCommand = 'unchecked-command';

{ TAtlasBuildEventScope }

function TAtlasBuildEventScope.Checks(const ACase: string): Boolean;
begin
  Result := not Rule.HasCases or MatchText(ACase, Rule.Cases);
end;

function TAtlasBuildEventScope.Ignores(const AConfiguration, AEvent: string): Boolean;
var
  mMask: string;
begin
  Result := False;
  for mMask in Rule.Ignore do
  begin
    Result := Result or TTextWildcards.Match(mMask, AConfiguration + '|' + Platform + '|' + AEvent, True) or
      TTextWildcards.Match(mMask, AEvent, True);
  end;
end;

function TAtlasBuildEventScope.Compares: Boolean;
begin
  Result := (Other <> '') and Checks(cCaseSingleConfiguration) and (not Rule.HasConfigurations or
    (MatchText(Configuration, Rule.Configurations) and MatchText(Other, Rule.Configurations)));
end;

/// <summary>Befund der Prüfung buildEvents zu AEvent mit dem Wert AValue.</summary>
function EventFinding(AIssue: TAtlasReleaseIssue; const AEvent: TAtlasReleaseBuildEvent;
  const AValue: string): TAtlasReleaseFinding;
begin
  Result := Default(TAtlasReleaseFinding);
  Result.Issue := AIssue;
  Result.Rule := cReleaseBuildEventsRule;
  Result.Event := AEvent.Name;
  Result.Value := AValue;
end;

/// <summary>Ordner der .dproj AProject ('' ohne Ordner).</summary>
function ProjectFolder(const AProject: string): string;
begin
  Result := Copy(AProject, 1, LastDelimiter('\/', AProject) - 1);
end;

/// <summary>Vergleichskonfiguration des Release-Wächters: Debug, wenn vorhanden und nicht selbst gebaut; sonst ''.
/// </summary>
function GuardOther(const AOptions: TAtlasReleaseOptions): string;
begin
  Result := '';
  if AOptions.HasDebugConfiguration and not SameText(AOptions.Configuration,
    TAtlasReleaseOptions.cDebugConfiguration) then
  begin
    Result := TAtlasReleaseOptions.cDebugConfiguration;
  end;
end;

/// <summary>Befund, wenn AEvent nur in einer der beiden Konfigurationen von AScope steht; leer, wenn in beiden oder
/// keiner, ohne Vergleich und wenn das Ereignis dort ausgenommen ist, wo es steht.</summary>
function ConfigurationFindings(const AEvent: TAtlasReleaseBuildEvent;
  const AScope: TAtlasBuildEventScope): TAtlasReleaseFindings;
var
  mHere: Boolean;
  mItem: TAtlasReleaseFinding;
begin
  Result := nil;
  mHere := Trim(AEvent.Command) <> '';
  if not AScope.Compares or (mHere = (Trim(AEvent.OtherCommand) <> '')) then
  begin
    Exit;
  end;
  if mHere then
  begin
    mItem := EventFinding(TAtlasReleaseIssue.BuildEventConfiguration, AEvent, AScope.Configuration);
    mItem.Detail := AScope.Other;
  end
  else
  begin
    mItem := EventFinding(TAtlasReleaseIssue.BuildEventConfiguration, AEvent, AScope.Other);
    mItem.Detail := AScope.Configuration;
  end;
  if not AScope.Ignores(mItem.Value, AEvent.Name) then
  begin
    Result := [mItem];
  end;
end;

/// <summary>Pfade im Befehl von AEvent, die nicht von AFolder ausgehen.</summary>
function PathFindings(const AEvent: TAtlasReleaseBuildEvent; const AFolder: string): TAtlasReleaseFindings;
var
  mPath: string;
begin
  Result := nil;
  for mPath in TBuildEventScan.AbsolutePaths(AEvent.Command) do
  begin
    if not TBuildEventScan.StartsAt(mPath, AFolder) then
    begin
      Result := Result + [EventFinding(TAtlasReleaseIssue.BuildEventPath, AEvent, mPath)];
    end;
  end;
end;

/// <summary>Ungeprüfte Dateibefehle im Befehl von AEvent.</summary>
function UncheckedFindings(const AEvent: TAtlasReleaseBuildEvent): TAtlasReleaseFindings;
var
  mCommand: TBuildEventCommand;
  mItem: TAtlasReleaseFinding;
begin
  Result := nil;
  for mCommand in TBuildEventScan.UncheckedCommands(AEvent.Command, AEvent.IgnoresExitCode) do
  begin
    mItem := EventFinding(TAtlasReleaseIssue.BuildEventUnchecked, AEvent, mCommand.Name);
    mItem.Line := mCommand.Line;
    Result := Result + [mItem];
  end;
end;

{ TAtlasReleaseBuildEvents }

class function TAtlasReleaseBuildEvents.Findings(const AOptions: TAtlasReleaseOptions): TAtlasReleaseFindings;
var
  mEvent: TAtlasReleaseBuildEvent;
  mScope: TAtlasBuildEventScope;
begin
  Result := nil;
  mScope.Project := AOptions.Project;
  mScope.Configuration := AOptions.Configuration;
  mScope.Other := GuardOther(AOptions);
  mScope.Platform := AOptions.Platform;
  mScope.Rule := AOptions.BuildEventRule;
  for mEvent in AOptions.BuildEvents do
  begin
    Result := Result + EventFindings(mEvent, mScope);
  end;
end;

class function TAtlasReleaseBuildEvents.EventFindings(const AEvent: TAtlasReleaseBuildEvent;
  const AScope: TAtlasBuildEventScope): TAtlasReleaseFindings;
var
  mHere: Boolean;
begin
  Result := nil;
  mHere := not AScope.Ignores(AScope.Configuration, AEvent.Name);
  if mHere and AScope.Checks(cCaseAbsolutePath) then
  begin
    Result := PathFindings(AEvent, ProjectFolder(AScope.Project));
  end;
  if mHere and AScope.Checks(cCaseUncheckedCommand) then
  begin
    Result := Result + UncheckedFindings(AEvent);
  end;
  Result := Result + ConfigurationFindings(AEvent, AScope);
end;

end.
