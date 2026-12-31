/// <summary>Entscheidung von „Bauen beim Öffnen“ ohne Open Tools API: vormerken, Fälligkeit, Projekte des Laufs, Ziel
/// und Zusammenfassung.</summary>
/// <remarks>
/// Einmal bauen beim Öffnen (build.onOpen), ohne Open Tools API: Wird in der
/// IDE ein Projekt oder eine Projektgruppe geöffnet, merkt Atlas das vor und
/// lässt die Projekte einmal compilieren (Make), erzeugen (Build) oder prüfen,
/// sobald die IDE ruhig ist.
/// - Opened merkt die geöffnete Datei vor; fällig ist der Lauf DelayMs nach
///   dem letzten Öffnen und erst, wenn der Benutzer mindestens DelayMs keine
///   Eingabe gemacht hat. Während eines Builds des Benutzers, im Debugger und
///   während des eigenen Laufs ist nichts fällig; was vorgemerkt ist, bleibt.
/// - Take liefert die vorgemerkten Dateien; die IDE-Schicht macht daraus die
///   Projekte (bei einer Gruppe alle oder nur das aktive). Ist eine Datei noch
///   nicht geladen, merkt Retry sie erneut vor, höchstens MaxAttempts-mal.
/// - Select lässt Projekte weg, die seit dem Öffnen schon gebaut wurden,
///   doppelte (.dpr und .dproj zählen als ein Projekt) und ausgeschlossene
///   (build.onOpenExclude, Projektname ohne Endung); die übrigen gelten danach
///   als gebaut. Erst Closed (Projekt geschlossen) gibt ein Projekt wieder
///   frei: einmal je Öffnen.
/// - RunStarted/ProjectFinished/ProjectCancelled/RunFinished zählen das
///   Ergebnis des eigenen Laufs für die Benachrichtigung.
/// - Vorgaben für Konfiguration und Plattform (#1293, build.onOpenConfig,
///   build.onOpenPlatform): TAtlasOpenBuildSettings.PickTarget wählt je Projekt die Konfiguration in
///   der Schreibweise des Projekts; fehlt sie dort, bleibt es bei der
///   Einstellung des Projekts. Die Plattform prüft die IDE-Schicht über die
///   im Projekt aktivierten Plattformen.
/// - TAtlasOpenBuildSummary entscheidet über die Zusammenfassung am Ende des
///   Laufs: ob sie nötig ist (mehr als ein Projekt, Abbruch oder unbekannte
///   Vorgaben), wie schwer sie wiegt und welche Zeilen sie hat. Die Texte
///   setzt die IDE-Schicht.</remarks>
unit Atlas.IDE.Build.OpenBuild.Providers.Plan;

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Notifications.Contract,
  Atlas.IDE.Build.Framework.OpenBuild.Options,
  Atlas.IDE.Build.OpenBuild.Contract;

type
  TAtlasOpenBuildSummary = record
  public
    /// <summary>Lohnt die Zusammenfassung? Ein einzelnes gebautes Projekt meldet schon „Build fertig“ (#535).
    /// </summary>
    class function Needed(const AOutcome: TAtlasOpenBuildResult; ANoteCount: Integer): Boolean; static;
    /// <summary>Fehler bei fehlgeschlagenen Projekten, Warnung bei nicht gebauten oder unbekannten Vorgaben
    /// (AHasNotes), sonst Info.</summary>
    class function Severity(const AOutcome: TAtlasOpenBuildResult; AHasNotes: Boolean):
      TAtlasNotificationSeverity; static;
    /// <summary>Zeilen in dieser Reihenfolge; Succeeded nur, wenn keine andere zutrifft.</summary>
    class function Lines(const AOutcome: TAtlasOpenBuildResult): TArray<TAtlasOpenBuildLine>; static;
    /// <summary>Weicht die Vorgabe AWanted von der Auswahl ACurrent ab? Ohne Vorgabe nie.</summary>
    class function Differs(const AWanted, ACurrent: string): Boolean; static;
    /// <summary>Ist AFileName ein Projekt aus ACovered (.dpr und .dproj zählen gleich)?</summary>
    class function IsCovered(const ACovered: TArray<string>; const AFileName: string): Boolean; static;
  end;

  TAtlasOpenBuildTargets = record
  public
    /// <summary>Ziel aus den Vorgaben AWanted… und dem, was das Projekt kennt (AConfigurations, aktivierte
    /// APlatforms).</summary>
    class function Choose(const AWantedConfiguration, AWantedPlatform: string;
      const AConfigurations, APlatforms: TArray<string>): TAtlasOpenBuildTarget; static;
    /// <summary>Weicht ATarget von der Auswahl im Projekt ab?</summary>
    class function Switches(const ATarget: TAtlasOpenBuildTarget; const ACurrentConfiguration,
      ACurrentPlatform: string): Boolean; static;
  end;

  TAtlasOpenBuild = class
  public const
    /// <summary>Auftraggeber in den Compile-Ereignissen (#527): kein Build des Benutzers, also keine Tests nach
    /// dem Build (#69).</summary>
    cRequestedBy = cAtlasOpenBuildRequestedBy;
    cMaxAttempts = 10;
    /// <summary>Ein Lauf im Hintergrund der IDE gilt nach dieser Zeit ohne Ende als beendet.</summary>
    cMaxRunMs = 30 * 60 * 1000;
  private
    FPending: TList<string>;
    /// <summary>Versuche je vorgemerkter Datei (Schlüssel KeyOf), auch über Take hinweg.</summary>
    FAttempts: TDictionary<string, Integer>;
    FDone: TDictionary<string, Boolean>;
    FLastOpened: Int64;
    FBuildRunning: Boolean;
    FRunning: Boolean;
    FRunProjects: TList<string>;
    FRunResults: TDictionary<string, Boolean>;
    FCancelReason: string;
    FRunStartedAt: Int64;
    /// <summary>Index von AFileName in der Vormerkung; -1, wenn sie fehlt.</summary>
    function PendingIndex(const AFileName: string): Integer;
    /// <summary>Projekte der geladenen Gruppen unter AFiles (alle oder das aktive); ACovered bekommt alle
    /// Mitglieder. Nicht geladene Gruppen merkt Retry erneut vor.</summary>
    function GroupCandidates(const AFiles: TArray<string>; AScope: TAtlasOpenBuildScope;
      const AGroupOf: TAtlasOpenBuildGroupOf; ANowMs: Int64; out ACovered: TArray<string>): TArray<string>;
    /// <summary>Merkt AFileName vor (einmal) und setzt die Zeit des letzten Öffnens auf ANowMs.</summary>
    procedure AddPending(const AFileName: string; ANowMs: Int64);
  public
    /// <summary>Legt die leeren Listen der Vormerkung, Versuche und des Laufs an.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Ein Projekt (.dproj, .dpr, .dpk) oder eine Projektgruppe (.groupproj) wurde geöffnet.</summary>
    procedure Opened(const AFileName: string; ANowMs: Int64);
    /// <summary>Ein Projekt oder eine Gruppe wird geschlossen: Vormerkung weg, beim nächsten Öffnen wieder bauen.
    /// </summary>
    procedure Closed(const AFileName: string);
    /// <summary>Ein Lauf ist fällig. AIdleMs: Zeit seit der letzten Eingabe des Benutzers.</summary>
    function Due(ANowMs: Int64; ADelayMs: Integer; AIdleMs: Int64; ADebugging: Boolean): Boolean;
    /// <summary>Vorgemerkte Dateien in der Reihenfolge des Öffnens; leert die Vormerkung.</summary>
    function Take: TArray<string>;
    /// <summary>AFileName war noch nicht geladen: erneut vormerken (bis MaxAttempts).</summary>
    function Retry(const AFileName: string; ANowMs: Int64): Boolean;
    /// <summary>Zu bauende Projekte aus AProjects (Reihenfolge bleibt); markiert sie als gebaut.</summary>
    function Select(const AProjects, AExclude: TArray<string>): TArray<string>;
    /// <summary>Projekte des fälligen Laufs: Take, zuerst die Gruppen (alle oder nur das aktive, AScope; sie
    /// entscheiden auch über ihre einzeln gemeldeten Projekte), dann die übrigen Projekte, dann Select. Nicht
    /// geladene Gruppen und Projekte merkt Retry erneut vor.</summary>
    function Plan(AScope: TAtlasOpenBuildScope; const AExclude: TArray<string>; const AGroupOf: TAtlasOpenBuildGroupOf;
      const AProjectOf: TAtlasOpenBuildProjectOf; ANowMs: Int64): TArray<string>;
    /// <summary>Ein Build der IDE beginnt; solange ist kein Lauf fällig.</summary>
    procedure BuildStarted;
    /// <summary>Ein Build der IDE ist beendet.</summary>
    procedure BuildFinished;
    /// <summary>Der eigene Lauf mit den Projekten AProjects beginnt zur Zeit ANowMs.</summary>
    procedure RunStarted(const AProjects: TArray<string>; ANowMs: Int64);
    /// <summary>Merkt das Ergebnis des Projekts AFileName, wenn es zum Lauf gehört.</summary>
    procedure ProjectFinished(const AFileName: string; ASucceeded: Boolean);
    /// <summary>Das Projekt AFileName des Laufs wurde abgebrochen; der erste Grund AReason bleibt.</summary>
    procedure ProjectCancelled(const AFileName, AReason: string);
    /// <summary>Gehört AFileName zum laufenden eigenen Lauf?</summary>
    function InRun(const AFileName: string): Boolean;
    /// <summary>Alle Projekte des Laufs haben ein Ergebnis.</summary>
    function RunComplete: Boolean;
    /// <summary>Der eigene Lauf dauert länger als MaxRunMs (Ende nie gemeldet).</summary>
    function RunOverdue(ANowMs: Int64): Boolean;
    /// <summary>Ergebnis des Laufs: Zahl gebaut, gescheitert, nicht gebaut und Grund eines Abbruchs; beendet den
    /// Lauf.</summary>
    function RunFinished: TAtlasOpenBuildResult;
    /// <summary>Schlüssel eines Projekts: Pfad ohne Endung, klein.</summary>
    class function KeyOf(const AFileName: string): string; static;
    /// <summary>Ist AFileName eine Projektgruppe (.groupproj)?</summary>
    class function IsGroupFile(const AFileName: string): Boolean; static;
    /// <summary>Ist AFileName ein Projekt (.dproj, .dpr, .dpk) oder eine Projektgruppe?</summary>
    class function IsProjectFile(const AFileName: string): Boolean; static;
    /// <summary>Läuft gerade ein eigener Lauf?</summary>
    property Running: Boolean read FRunning;
    /// <summary>Zeitpunkt des letzten Öffnens in Millisekunden.</summary>
    property LastOpened: Int64 read FLastOpened;
  end;

  /// <summary>IAtlasOpenBuild über TAtlasOpenBuild, TAtlasOpenBuildSummary und TAtlasOpenBuildTargets; erzeugt die
  /// Shell für die IDE-Seite.</summary>
  TAtlasOpenBuildService = class(TInterfacedObject, IAtlasOpenBuild)
  private
    FPlan: TAtlasOpenBuild;
    /// <inheritdoc/>
    function GetRunning: Boolean;
  public
    /// <summary>Legt die Entscheidung an.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Opened(const AFileName: string; ANowMs: Int64);
    /// <inheritdoc/>
    procedure Closed(const AFileName: string);
    /// <inheritdoc/>
    function Due(ANowMs: Int64; ADelayMs: Integer; AIdleMs: Int64; ADebugging: Boolean): Boolean;
    /// <inheritdoc/>
    function Plan(const AScope, AExclude: string; const AGroupOf: TAtlasOpenBuildGroupOf;
      const AProjectOf: TAtlasOpenBuildProjectOf; ANowMs: Int64): TArray<string>;
    /// <inheritdoc/>
    procedure BuildStarted;
    /// <inheritdoc/>
    procedure BuildFinished;
    /// <inheritdoc/>
    procedure RunStarted(const AProjects: TArray<string>; ANowMs: Int64);
    /// <inheritdoc/>
    procedure ProjectFinished(const AFileName: string; ASucceeded: Boolean);
    /// <inheritdoc/>
    procedure ProjectCancelled(const AFileName, AReason: string);
    /// <inheritdoc/>
    function RunComplete: Boolean;
    /// <inheritdoc/>
    function RunOverdue(ANowMs: Int64): Boolean;
    /// <inheritdoc/>
    function RunFinished: TAtlasOpenBuildResult;
    /// <inheritdoc/>
    function IsGroupFile(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function IsProjectFile(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function ChooseTarget(const AWantedConfiguration, AWantedPlatform: string;
      const AConfigurations, APlatforms: TArray<string>): TAtlasOpenBuildTarget;
    /// <inheritdoc/>
    function Switches(const ATarget: TAtlasOpenBuildTarget; const ACurrentConfiguration,
      ACurrentPlatform: string): Boolean;
    /// <inheritdoc/>
    function Differs(const AWanted, ACurrent: string): Boolean;
    /// <inheritdoc/>
    function SummaryNeeded(const AOutcome: TAtlasOpenBuildResult; ANoteCount: Integer): Boolean;
    /// <inheritdoc/>
    function SummarySeverity(const AOutcome: TAtlasOpenBuildResult; AHasNotes: Boolean): TAtlasNotificationSeverity;
    /// <inheritdoc/>
    function SummaryLines(const AOutcome: TAtlasOpenBuildResult): TArray<TAtlasOpenBuildLine>;
  end;

implementation

uses
  Atlas.Text.PathKeys;

{ TAtlasOpenBuildSummary }

class function TAtlasOpenBuildSummary.Needed(const AOutcome: TAtlasOpenBuildResult; ANoteCount: Integer): Boolean;
begin
  Result := (AOutcome.Total > 1) or (AOutcome.NotBuilt > 0) or (ANoteCount > 0);
end;

class function TAtlasOpenBuildSummary.Severity(const AOutcome: TAtlasOpenBuildResult; AHasNotes: Boolean):
  TAtlasNotificationSeverity;
begin
  Result := TAtlasNotificationSeverity.Info;
  if (AOutcome.NotBuilt > 0) or AHasNotes then
  begin
    Result := TAtlasNotificationSeverity.Warning;
  end;
  if AOutcome.Failed > 0 then
  begin
    Result := TAtlasNotificationSeverity.Error;
  end;
end;

class function TAtlasOpenBuildSummary.Lines(const AOutcome: TAtlasOpenBuildResult): TArray<TAtlasOpenBuildLine>;
begin
  Result := nil;
  if AOutcome.Failed > 0 then
  begin
    Result := Result + [TAtlasOpenBuildLine.Failed];
  end;
  if AOutcome.NotBuilt > 0 then
  begin
    Result := Result + [TAtlasOpenBuildLine.NotBuilt];
  end;
  if AOutcome.CancelReason <> '' then
  begin
    Result := Result + [TAtlasOpenBuildLine.Reason];
  end;
  if Length(Result) = 0 then
  begin
    Result := Result + [TAtlasOpenBuildLine.Succeeded];
  end;
end;

class function TAtlasOpenBuildSummary.Differs(const AWanted, ACurrent: string): Boolean;
begin
  Result := (AWanted <> '') and not SameText(AWanted, ACurrent);
end;

class function TAtlasOpenBuildSummary.IsCovered(const ACovered: TArray<string>; const AFileName: string): Boolean;
var
  mMember: string;
begin
  for mMember in ACovered do
  begin
    if TAtlasOpenBuild.KeyOf(mMember) = TAtlasOpenBuild.KeyOf(AFileName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

{ TAtlasOpenBuildTargets }

class function TAtlasOpenBuildTargets.Choose(const AWantedConfiguration, AWantedPlatform: string;
  const AConfigurations, APlatforms: TArray<string>): TAtlasOpenBuildTarget;
begin
  Result := Default(TAtlasOpenBuildTarget);
  Result.Configuration := TAtlasOpenBuildSettings.PickTarget(AWantedConfiguration, AConfigurations);
  Result.Platform := TAtlasOpenBuildSettings.PickTarget(AWantedPlatform, APlatforms);
  Result.MissingConfiguration := (AWantedConfiguration <> '') and (Result.Configuration = '');
  Result.MissingPlatform := (AWantedPlatform <> '') and (Result.Platform = '');
end;

class function TAtlasOpenBuildTargets.Switches(const ATarget: TAtlasOpenBuildTarget; const ACurrentConfiguration,
  ACurrentPlatform: string): Boolean;
begin
  Result := TAtlasOpenBuildSummary.Differs(ATarget.Configuration, ACurrentConfiguration) or
    TAtlasOpenBuildSummary.Differs(ATarget.Platform, ACurrentPlatform);
end;

{ TAtlasOpenBuild }

constructor TAtlasOpenBuild.Create;
begin
  inherited Create;
  FPending := TList<string>.Create;
  FAttempts := TDictionary<string, Integer>.Create;
  FDone := TDictionary<string, Boolean>.Create;
  FRunProjects := TList<string>.Create;
  FRunResults := TDictionary<string, Boolean>.Create;
end;

destructor TAtlasOpenBuild.Destroy;
begin
  FRunResults.Free;
  FRunProjects.Free;
  FDone.Free;
  FAttempts.Free;
  FPending.Free;
  inherited;
end;

function TAtlasOpenBuild.PendingIndex(const AFileName: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to FPending.Count - 1 do
  begin
    if TPathKeys.Same(FPending[mIndex], AFileName) then
    begin
      Exit(mIndex);
    end;
  end;
end;

procedure TAtlasOpenBuild.AddPending(const AFileName: string; ANowMs: Int64);
begin
  FLastOpened := ANowMs;
  if PendingIndex(AFileName) < 0 then
  begin
    FPending.Add(AFileName);
  end;
end;

procedure TAtlasOpenBuild.Opened(const AFileName: string; ANowMs: Int64);
begin
  if (Trim(AFileName) = '') or not IsProjectFile(AFileName) then
  begin
    Exit;
  end;
  FAttempts.AddOrSetValue(KeyOf(AFileName), 0);
  AddPending(AFileName, ANowMs);
end;

procedure TAtlasOpenBuild.Closed(const AFileName: string);
var
  mIndex: Integer;
begin
  FDone.Remove(KeyOf(AFileName));
  FAttempts.Remove(KeyOf(AFileName));
  mIndex := PendingIndex(AFileName);
  if mIndex >= 0 then
  begin
    FPending.Delete(mIndex);
  end;
end;

function TAtlasOpenBuild.Due(ANowMs: Int64; ADelayMs: Integer; AIdleMs: Int64; ADebugging: Boolean): Boolean;
begin
  Result := (FPending.Count > 0) and (ANowMs - FLastOpened >= ADelayMs) and (AIdleMs >= ADelayMs) and
    not FBuildRunning and not FRunning and not ADebugging;
end;

function TAtlasOpenBuild.Take: TArray<string>;
begin
  Result := FPending.ToArray;
  FPending.Clear;
end;

function TAtlasOpenBuild.Retry(const AFileName: string; ANowMs: Int64): Boolean;
var
  mKey: string;
  mAttempts: Integer;
begin
  mKey := KeyOf(AFileName);
  if not FAttempts.TryGetValue(mKey, mAttempts) then
  begin
    mAttempts := 0;
  end;
  Inc(mAttempts);
  Result := mAttempts < cMaxAttempts;
  if Result then
  begin
    FAttempts.AddOrSetValue(mKey, mAttempts);
    AddPending(AFileName, ANowMs);
  end
  else
  begin
    FAttempts.Remove(mKey);
  end;
end;

function TAtlasOpenBuild.Select(const AProjects, AExclude: TArray<string>): TArray<string>;
var
  mProject, mKey, mExcluded: string;
  mSkip: Boolean;
begin
  // Was Take geliefert hat, ist damit erledigt; Retry merkt Unaufgelöstes vorher neu vor.
  Result := nil;
  for mProject in AProjects do
  begin
    mKey := KeyOf(mProject);
    if (mKey = '') or FDone.ContainsKey(mKey) then
    begin
      Continue;
    end;
    mSkip := False;
    for mExcluded in AExclude do
    begin
      if SameText(TAtlasOpenBuildSettings.NameOf(mProject), mExcluded) then
      begin
        mSkip := True;
      end;
    end;
    // Auch ausgeschlossene gelten als erledigt: bis zum Schließen nicht noch einmal prüfen.
    FDone.Add(mKey, True);
    if not mSkip then
    begin
      Result := Result + [mProject];
    end;
  end;
end;

function TAtlasOpenBuild.GroupCandidates(const AFiles: TArray<string>; AScope: TAtlasOpenBuildScope;
  const AGroupOf: TAtlasOpenBuildGroupOf; ANowMs: Int64; out ACovered: TArray<string>): TArray<string>;
var
  mFileName, mActive: string;
  mMembers: TArray<string>;
begin
  Result := nil;
  ACovered := nil;
  for mFileName in AFiles do
  begin
    if not IsGroupFile(mFileName) then
    begin
      Continue;
    end;
    if not AGroupOf(mFileName, mMembers, mActive) or (mMembers = nil) then
    begin
      Retry(mFileName, ANowMs);
      Continue;
    end;
    ACovered := ACovered + mMembers;
    if AScope = TAtlasOpenBuildScope.All then
    begin
      Result := Result + mMembers;
    end
    else if mActive <> '' then
    begin
      Result := Result + [mActive];
    end;
  end;
end;

function TAtlasOpenBuild.Plan(AScope: TAtlasOpenBuildScope; const AExclude: TArray<string>;
  const AGroupOf: TAtlasOpenBuildGroupOf; const AProjectOf: TAtlasOpenBuildProjectOf; ANowMs: Int64): TArray<string>;
var
  mFiles, mCandidates, mCovered: TArray<string>;
  mFileName, mProject: string;
begin
  mFiles := Take;
  // Zuerst die Gruppen: Sie entscheiden auch über ihre einzeln gemeldeten Projekte.
  mCandidates := GroupCandidates(mFiles, AScope, AGroupOf, ANowMs, mCovered);
  for mFileName in mFiles do
  begin
    if IsGroupFile(mFileName) or TAtlasOpenBuildSummary.IsCovered(mCovered, mFileName) then
    begin
      Continue;
    end;
    if AProjectOf(mFileName, mProject) then
    begin
      mCandidates := mCandidates + [mProject];
    end
    else
    begin
      Retry(mFileName, ANowMs);
    end;
  end;
  Result := Select(mCandidates, AExclude);
end;

procedure TAtlasOpenBuild.BuildStarted;
begin
  FBuildRunning := True;
end;

procedure TAtlasOpenBuild.BuildFinished;
begin
  FBuildRunning := False;
end;

procedure TAtlasOpenBuild.RunStarted(const AProjects: TArray<string>; ANowMs: Int64);
var
  mProject: string;
begin
  FRunProjects.Clear;
  FRunResults.Clear;
  FCancelReason := '';
  for mProject in AProjects do
  begin
    FRunProjects.Add(mProject);
  end;
  FRunStartedAt := ANowMs;
  FRunning := True;
end;

procedure TAtlasOpenBuild.ProjectFinished(const AFileName: string; ASucceeded: Boolean);
begin
  if InRun(AFileName) then
  begin
    FRunResults.AddOrSetValue(KeyOf(AFileName), ASucceeded);
  end;
end;

procedure TAtlasOpenBuild.ProjectCancelled(const AFileName, AReason: string);
begin
  if not InRun(AFileName) then
  begin
    Exit;
  end;
  if FCancelReason = '' then
  begin
    FCancelReason := AReason;
  end;
  // Abgebrochen zählt als „nicht gebaut“: kein Eintrag in FRunResults.
  FRunResults.Remove(KeyOf(AFileName));
end;

function TAtlasOpenBuild.InRun(const AFileName: string): Boolean;
var
  mProject: string;
begin
  Result := False;
  if not FRunning then
  begin
    Exit;
  end;
  for mProject in FRunProjects do
  begin
    if KeyOf(mProject) = KeyOf(AFileName) then
    begin
      Exit(True);
    end;
  end;
end;

function TAtlasOpenBuild.RunComplete: Boolean;
var
  mProject: string;
begin
  Result := FRunning;
  for mProject in FRunProjects do
  begin
    if not FRunResults.ContainsKey(KeyOf(mProject)) then
    begin
      Exit(False);
    end;
  end;
end;

function TAtlasOpenBuild.RunOverdue(ANowMs: Int64): Boolean;
begin
  Result := FRunning and (ANowMs - FRunStartedAt > cMaxRunMs);
end;

function TAtlasOpenBuild.RunFinished: TAtlasOpenBuildResult;
var
  mProject: string;
  mSucceeded: Boolean;
begin
  Result := Default(TAtlasOpenBuildResult);
  Result.CancelReason := FCancelReason;
  for mProject in FRunProjects do
  begin
    Inc(Result.Total);
    if not FRunResults.TryGetValue(KeyOf(mProject), mSucceeded) then
    begin
      Inc(Result.NotBuilt);
      Result.NotBuiltNames := Result.NotBuiltNames + [TAtlasOpenBuildSettings.NameOf(mProject)];
    end
    else if mSucceeded then
    begin
      Inc(Result.Succeeded);
    end
    else
    begin
      Inc(Result.Failed);
      Result.FailedNames := Result.FailedNames + [TAtlasOpenBuildSettings.NameOf(mProject)];
    end;
  end;
  FRunning := False;
  FRunProjects.Clear;
  FRunResults.Clear;
  FCancelReason := '';
end;

class function TAtlasOpenBuild.KeyOf(const AFileName: string): string;
begin
  Result := TAtlasOpenBuildSettings.StripProjectExt(TPathKeys.KeyOf(AFileName));
end;

class function TAtlasOpenBuild.IsGroupFile(const AFileName: string): Boolean;
begin
  Result := SameText(ExtractFileExt(AFileName), '.groupproj');
end;

class function TAtlasOpenBuild.IsProjectFile(const AFileName: string): Boolean;
var
  mExt: string;
begin
  mExt := LowerCase(ExtractFileExt(AFileName));
  Result := (mExt = '.dproj') or (mExt = '.dpr') or (mExt = '.dpk') or (mExt = '.groupproj');
end;


{ TAtlasOpenBuildService }

constructor TAtlasOpenBuildService.Create;
begin
  inherited Create;
  FPlan := TAtlasOpenBuild.Create;
end;

destructor TAtlasOpenBuildService.Destroy;
begin
  FPlan.Free;
  inherited;
end;

function TAtlasOpenBuildService.GetRunning: Boolean;
begin
  Result := FPlan.Running;
end;

procedure TAtlasOpenBuildService.Opened(const AFileName: string; ANowMs: Int64);
begin
  FPlan.Opened(AFileName, ANowMs);
end;

procedure TAtlasOpenBuildService.Closed(const AFileName: string);
begin
  FPlan.Closed(AFileName);
end;

function TAtlasOpenBuildService.Due(ANowMs: Int64; ADelayMs: Integer; AIdleMs: Int64; ADebugging: Boolean): Boolean;
begin
  Result := FPlan.Due(ANowMs, ADelayMs, AIdleMs, ADebugging);
end;

function TAtlasOpenBuildService.Plan(const AScope, AExclude: string; const AGroupOf: TAtlasOpenBuildGroupOf;
  const AProjectOf: TAtlasOpenBuildProjectOf; ANowMs: Int64): TArray<string>;
begin
  Result := FPlan.Plan(TAtlasOpenBuildSettings.ScopeOf(AScope), TAtlasOpenBuildSettings.ParseExclude(AExclude),
    AGroupOf, AProjectOf, ANowMs);
end;

procedure TAtlasOpenBuildService.BuildStarted;
begin
  FPlan.BuildStarted;
end;

procedure TAtlasOpenBuildService.BuildFinished;
begin
  FPlan.BuildFinished;
end;

procedure TAtlasOpenBuildService.RunStarted(const AProjects: TArray<string>; ANowMs: Int64);
begin
  FPlan.RunStarted(AProjects, ANowMs);
end;

procedure TAtlasOpenBuildService.ProjectFinished(const AFileName: string; ASucceeded: Boolean);
begin
  FPlan.ProjectFinished(AFileName, ASucceeded);
end;

procedure TAtlasOpenBuildService.ProjectCancelled(const AFileName, AReason: string);
begin
  FPlan.ProjectCancelled(AFileName, AReason);
end;

function TAtlasOpenBuildService.RunComplete: Boolean;
begin
  Result := FPlan.RunComplete;
end;

function TAtlasOpenBuildService.RunOverdue(ANowMs: Int64): Boolean;
begin
  Result := FPlan.RunOverdue(ANowMs);
end;

function TAtlasOpenBuildService.RunFinished: TAtlasOpenBuildResult;
begin
  Result := FPlan.RunFinished;
end;

function TAtlasOpenBuildService.IsGroupFile(const AFileName: string): Boolean;
begin
  Result := TAtlasOpenBuild.IsGroupFile(AFileName);
end;

function TAtlasOpenBuildService.IsProjectFile(const AFileName: string): Boolean;
begin
  Result := TAtlasOpenBuild.IsProjectFile(AFileName);
end;

function TAtlasOpenBuildService.ChooseTarget(const AWantedConfiguration, AWantedPlatform: string;
  const AConfigurations, APlatforms: TArray<string>): TAtlasOpenBuildTarget;
begin
  Result := TAtlasOpenBuildTargets.Choose(AWantedConfiguration, AWantedPlatform, AConfigurations, APlatforms);
end;

function TAtlasOpenBuildService.Switches(const ATarget: TAtlasOpenBuildTarget; const ACurrentConfiguration,
  ACurrentPlatform: string): Boolean;
begin
  Result := TAtlasOpenBuildTargets.Switches(ATarget, ACurrentConfiguration, ACurrentPlatform);
end;

function TAtlasOpenBuildService.Differs(const AWanted, ACurrent: string): Boolean;
begin
  Result := TAtlasOpenBuildSummary.Differs(AWanted, ACurrent);
end;

function TAtlasOpenBuildService.SummaryNeeded(const AOutcome: TAtlasOpenBuildResult; ANoteCount: Integer): Boolean;
begin
  Result := TAtlasOpenBuildSummary.Needed(AOutcome, ANoteCount);
end;

function TAtlasOpenBuildService.SummarySeverity(const AOutcome: TAtlasOpenBuildResult; AHasNotes: Boolean):
  TAtlasNotificationSeverity;
begin
  Result := TAtlasOpenBuildSummary.Severity(AOutcome, AHasNotes);
end;

function TAtlasOpenBuildService.SummaryLines(const AOutcome: TAtlasOpenBuildResult): TArray<TAtlasOpenBuildLine>;
begin
  Result := TAtlasOpenBuildSummary.Lines(AOutcome);
end;

end.
