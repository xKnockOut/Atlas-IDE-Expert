/// <summary>Abschnitt „Build-Ereignisse“: Zeilen mit Befunden aus Projektoptionen und Sicht der IDE.</summary>
/// <remarks>
/// Abschnitt „Build-Ereignisse“ der Build-Pipeline (#3950), ohne VCL und Open Tools API, an Beispielen prüfbar:
/// - Gezeigt wird, was die IDE auswertet (IOTABuildEventProvider); liefert sie keinen Befehl, die Projektoption.
/// - Geprüft wird die Projektoption wie im Release-Wächter und in der Prüfregel des Servers, damit aufgelöste Makros
///   nicht als absolute Pfade zählen; ohne Projektoption der Befehl der IDE.
/// - Verglichen wird mit Debug, in Debug selbst mit der Release-Konfiguration.
/// Die Texte liegen im Hosting (….Hosting.BuildEventsTexts), das Lesen in der Shell.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.BuildEventsPage;

interface

uses
  Atlas.IDE.BuildPipeline.Pipeline.Contract.BuildEvents;

type
  /// <summary>Zeilen und Vergleichskonfiguration des Abschnitts „Build-Ereignisse“.</summary>
  TAtlasBuildEventsPage = class
  public
    /// <summary>Konfiguration, mit der AActive verglichen wird: Debug, wenn das Projekt sie hat (AAll); in Debug
    /// selbst ARelease (die Konfiguration, die der Release-Wächter prüft, '' = keine). '' = kein Vergleich.
    /// </summary>
    class function OtherConfiguration(const AActive, ARelease: string; const AAll: TArray<string>): string; static;
    /// <summary>Eine Zeile je Ereignis von AInput in derselben Reihenfolge, auch ohne Befehl.</summary>
    class function Rows(const AInput: TAtlasBuildEventsInput): TArray<TAtlasBuildEventRow>; static;
    /// <summary>Zahl der Befunde aller Zeilen.</summary>
    class function FindingCount(const ARows: TArray<TAtlasBuildEventRow>): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Internals.ReleaseBuildEvents;

/// <summary>Was die Anzeige zeigt: Befehl und Fehlerverhalten der IDE, ohne Befehl der IDE die Projektoption.
/// </summary>
function Shown(const AOption, AIde: TAtlasReleaseBuildEvent): TAtlasReleaseBuildEvent;
begin
  Result := AOption;
  if Trim(AIde.Command) <> '' then
  begin
    Result.Command := AIde.Command;
    Result.IgnoresExitCode := AIde.IgnoresExitCode;
  end;
end;

/// <summary>Was geprüft wird: die Projektoption wie im Release-Wächter, ohne Wert der Befehl der IDE.</summary>
function Checked(const AOption, AIde: TAtlasReleaseBuildEvent): TAtlasReleaseBuildEvent;
begin
  Result := AOption;
  if Trim(AOption.Command) = '' then
  begin
    Result.Command := AIde.Command;
    Result.IgnoresExitCode := AIde.IgnoresExitCode;
  end;
  if Trim(AOption.OtherCommand) = '' then
  begin
    Result.OtherCommand := AIde.OtherCommand;
  end;
end;

{ TAtlasBuildEventsPage }

class function TAtlasBuildEventsPage.OtherConfiguration(const AActive, ARelease: string;
  const AAll: TArray<string>): string;
var
  mName: string;
begin
  Result := '';
  if SameText(AActive, TAtlasReleaseOptions.cDebugConfiguration) then
  begin
    if not SameText(ARelease, AActive) then
    begin
      Result := ARelease;
    end;
    Exit;
  end;
  for mName in AAll do
  begin
    if SameText(mName, TAtlasReleaseOptions.cDebugConfiguration) then
    begin
      Exit(mName);
    end;
  end;
end;

class function TAtlasBuildEventsPage.Rows(const AInput: TAtlasBuildEventsInput): TArray<TAtlasBuildEventRow>;
var
  mIndex: Integer;
  mChecked: TAtlasReleaseBuildEvent;
begin
  Result := nil;
  SetLength(Result, Length(AInput.Events));
  for mIndex := 0 to High(Result) do
  begin
    mChecked := AInput.Events[mIndex];
    Result[mIndex].Event := mChecked;
    if mIndex <= High(AInput.IdeEvents) then
    begin
      Result[mIndex].Event := Shown(mChecked, AInput.IdeEvents[mIndex]);
      mChecked := Checked(mChecked, AInput.IdeEvents[mIndex]);
    end;
    Result[mIndex].Findings := TAtlasReleaseBuildEvents.EventFindings(mChecked, AInput.Project, AInput.Configuration,
      AInput.OtherConfiguration);
  end;
end;

class function TAtlasBuildEventsPage.FindingCount(const ARows: TArray<TAtlasBuildEventRow>): Integer;
var
  mRow: TAtlasBuildEventRow;
begin
  Result := 0;
  for mRow in ARows do
  begin
    Inc(Result, Length(mRow.Findings));
  end;
end;

end.
