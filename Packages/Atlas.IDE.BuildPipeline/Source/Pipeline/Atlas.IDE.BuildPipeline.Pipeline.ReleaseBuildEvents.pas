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
///   kein Vergleich.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.ReleaseBuildEvents;

interface

uses
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard;

const
  /// <summary>Regel-ID der Prüfung, gleich der Prüfregel des Servers.</summary>
  cReleaseBuildEventsRule = 'release-build-events';

type
  TAtlasReleaseBuildEvents = class
  public
    /// <summary>Befunde zu den Build-Ereignissen von AOptions in der Reihenfolge der Ereignisse: je Ereignis Pfade,
    /// ungeprüfte Befehle, dann der Vergleich mit Debug.</summary>
    class function Findings(const AOptions: TAtlasReleaseOptions): TAtlasReleaseFindings; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.BuildEvents;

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

/// <summary>Wird der Vergleich mit Debug gebraucht (Debug vorhanden, Build nicht von Debug)?</summary>
function ComparesWithDebug(const AOptions: TAtlasReleaseOptions): Boolean;
begin
  Result := AOptions.HasDebugConfiguration and not SameText(AOptions.Configuration,
    TAtlasReleaseOptions.cDebugConfiguration);
end;

/// <summary>Befund, wenn AEvent nur in einer der beiden Konfigurationen steht; sonst False.</summary>
function ConfigurationFinding(const AOptions: TAtlasReleaseOptions; const AEvent: TAtlasReleaseBuildEvent;
  out AFinding: TAtlasReleaseFinding): Boolean;
var
  mInRelease: Boolean;
begin
  mInRelease := Trim(AEvent.Command) <> '';
  Result := ComparesWithDebug(AOptions) and (mInRelease <> (Trim(AEvent.DebugCommand) <> ''));
  if not Result then
  begin
    Exit;
  end;
  if mInRelease then
  begin
    AFinding := EventFinding(TAtlasReleaseIssue.BuildEventConfiguration, AEvent, AOptions.Configuration);
    AFinding.Detail := TAtlasReleaseOptions.cDebugConfiguration;
  end
  else
  begin
    AFinding := EventFinding(TAtlasReleaseIssue.BuildEventConfiguration, AEvent,
      TAtlasReleaseOptions.cDebugConfiguration);
    AFinding.Detail := AOptions.Configuration;
  end;
end;

/// <summary>Befunde im Befehl von AEvent: Pfade außerhalb von AFolder und ungeprüfte Dateibefehle.</summary>
function CommandFindings(const AEvent: TAtlasReleaseBuildEvent; const AFolder: string): TAtlasReleaseFindings;
var
  mPath: string;
  mCommand: TBuildEventCommand;
  mItem: TAtlasReleaseFinding;
begin
  Result := nil;
  for mPath in TBuildEventScan.AbsolutePaths(AEvent.Command) do
  begin
    if not TBuildEventScan.IsBelow(mPath, AFolder) then
    begin
      Result := Result + [EventFinding(TAtlasReleaseIssue.BuildEventPath, AEvent, mPath)];
    end;
  end;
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
  mItem: TAtlasReleaseFinding;
  mFolder: string;
begin
  Result := nil;
  mFolder := ProjectFolder(AOptions.Project);
  for mEvent in AOptions.BuildEvents do
  begin
    Result := Result + CommandFindings(mEvent, mFolder);
    if ConfigurationFinding(AOptions, mEvent, mItem) then
    begin
      Result := Result + [mItem];
    end;
  end;
end;

end.
