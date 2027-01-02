/// <summary>Prüfung vor dem Kompilieren: prüft die seit dem letzten erfolgreichen Compile geänderten Units, ohne VCL
/// und Open Tools API.</summary>
/// <remarks>
/// Prüfung vor dem Kompilieren (#529), ohne VCL und Open Tools API: Vor jedem make bzw. build, den der Benutzer
/// startet, prüft Atlas die Units, die sich seit dem letzten erfolgreichen Compile des Projekts geändert haben, auf
/// Syntaxfehler und Regeltreffer mit Schweregrad Fehler. Die IDE-Schicht liefert die Units mit ihrem Stand, prüft eine
/// Unit über den Server (mit den Puffern der IDE, auch ungespeichert) und meldet im Meldungsfenster; hier liegen die
/// Entscheidungen, testbar ohne IDE.
///
/// - Nicht geprüft: build.gate = off, Code Insight (fragt die Ereignisse gar nicht), Hintergrundprüfung (#548),
///   Aufträge (KI-Assistenten #261, „Öffnen und bauen“ #764), Syntaxprüfung, Clean und Link.
/// - Geändert ist eine Unit, deren Stand sich seit dem letzten erfolgreichen Compile geändert hat. Ohne gemerkten Stand
///   (erster Compile der Sitzung) zählt die Änderungszeit: neuer als die Ausgabedatei des Projekts; ohne Ausgabedatei
///   ist jede Unit geändert. Den Stand jedes Compiles merkt der Teilnehmer vor und übernimmt ihn erst, wenn der Compile
///   gelingt.
/// - Nur Fehler zählen: Schweregrad Fehler, nicht aus dem letzten Compilerlauf (source "dcc", der ist vom vorigen Build
///   und gleich überholt). Ein Regeltreffer mit Schweregrad Warnung blockiert nie.
/// - warn meldet und lässt den Compile laufen, block bricht ab. Ein zweiter Compile mit denselben Treffern und
///   unveränderten Units binnen cOverrideMs läuft trotzdem (bewusst übergehen, wie beim Release-Wächter #533).
/// - Zeitlimit build.gateTimeoutMs für die ganze Prüfung: Jede Unit bekommt nur die verbleibende Zeit; reicht sie
///   nicht, läuft der Compile ungehindert, und Atlas meldet das einmal je Sitzung. Nur ein Fehler aus den
///   Begleitänderungen (unten) blockiert auch dann.
/// - Stufe je Branch (#2634): Die Shell ermittelt die Stufe für den Branch der Arbeitskopie (build.gateByBranch,
///   Atlas.Plugin.Build.GateBranches) und reicht sie in den Einstellungen mit (Level); Prüfung und Release-Wächter
///   nutzen dieselbe. Der Bericht nennt den Branch.
/// - Einmal übersteuern (#2639, Atlas.IDE.BuildPipeline.Pipeline.Internals.GateOverride): Mit build.gateOverride gibt
///   es das stille Übergehen nicht mehr. Blockiert die Prüfung einen Build des Benutzers, merkt der Teilnehmer die
///   Frage vor und stellt sie über OnBlocked, nachdem die IDE den Abbruch gemeldet hat. Eine Erlaubnis (Grants) lässt
///   den nächsten Build des Projekts mit dem Ausgang Overridden laufen; sie endet mit diesem Build.
/// - Fehlende Begleitänderungen (#3921, build.gateCoChange, Atlas.IDE.BuildPipeline.Pipeline.Internals.CoChange): nach
///   den Units, auch wenn keine Unit geändert ist (Begleitänderungen betreffen auch Doku und Projektdateien), mit
///   eigenem Zeitlimit cCoChangeTimeoutMs für den ganzen Lauf, auch einer Projektgruppe; ist es verbraucht, mit der
///   Restzeit (#4320). Schweregrad Fehler zählt wie jeder andere Fehler, alles andere ist nur eine Meldung.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Internals.Gate;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.Plugin.Build.GateBranches,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Gate,
  Atlas.IDE.BuildPipeline.Pipeline.Internals.ReleaseGuard;

type
  /// <summary>Einstellungen der Prüfung, aus den Plugin-Einstellungen zusammengesetzt.</summary>
  TAtlasGateSettings = record
    Gate: TAtlasBuildGate;
    /// <summary>build.gateTimeoutMs: Zeitlimit der ganzen Prüfung.</summary>
    TimeoutMs: Integer;
    /// <summary>Woher die Stufe kommt: build.gate oder die Zuordnung nach Branch (#2634).</summary>
    Level: TAtlasGateLevel;
    /// <summary>build.gateOverride (#2639): Ein blockierter Build wird nach dem Abbruch zur Frage, das stille
    /// Übergehen entfällt.</summary>
    OverrideOffered: Boolean;
    /// <summary>build.gateCoChange (#3921): auch fehlende Begleitänderungen prüfen.</summary>
    CoChange: Boolean;
    /// <summary>Einstellungen aus build.gate (Text) und dem Zeitlimit ATimeoutMs (auf den erlaubten Bereich begrenzt);
    /// Stufe ohne Branch-Zuordnung.</summary>
    class function Create(const AGate: string; ATimeoutMs: Integer): TAtlasGateSettings; static;
    /// <summary>Einstellungen aus AConfig (von der Shell); das Zeitlimit auf den erlaubten Bereich begrenzt.</summary>
    class function From(const AConfig: TAtlasGateConfig): TAtlasGateSettings; static;
    /// <summary>Dieselben Einstellungen mit der Stufe ALevel (Branch-Zuordnung); Zeitlimit bleibt.</summary>
    function WithLevel(const ALevel: TAtlasGateLevel): TAtlasGateSettings;
    /// <summary>Dieselben Einstellungen mit build.gateOverride = AOffered.</summary>
    function WithOverride(AOffered: Boolean): TAtlasGateSettings;
    /// <summary>Dieselben Einstellungen mit build.gateCoChange = AChecked.</summary>
    function WithCoChange(AChecked: Boolean): TAtlasGateSettings;
  end;

  TAtlasBuildGateCheck = class
  public const
    /// <summary>Zweiter Compile mit denselben Treffern in dieser Zeit läuft trotz block.</summary>
    cOverrideMs = TAtlasReleaseGuard.cOverrideMs;
    cMinTimeoutMs = TAtlasBuildPipelineSettings.cGateMinTimeoutMs;
    cMaxTimeoutMs = TAtlasBuildPipelineSettings.cGateMaxTimeoutMs;
    /// <summary>Eigenes Zeitlimit der Begleitänderungen je Lauf in ms (#4320): git bzw. svn brauchen in großen
    /// Arbeitskopien länger als die Vorgabe von build.gateTimeoutMs.</summary>
    cCoChangeTimeoutMs = 3000;
  public
    /// <summary>Prüft Atlas diesen Lauf? Gate nicht off, make oder build, vom Benutzer, keine Hintergrundprüfung.
    /// </summary>
    class function Applies(const ASettings: TAtlasGateSettings; const AProject: TAtlasCompileProject): Boolean;
      static;
    /// <summary>Geänderte Units: Stand anders als in ARemembered; ohne gemerkten Stand neuer als AOutputTime (0 =
    /// keine Ausgabedatei: alle).</summary>
    class function Changed(const AUnits: TAtlasGateUnits; const ARemembered: TDictionary<string, string>;
      AOutputTime: TDateTime): TArray<string>; static;
    /// <summary>Zählt AProblem? Schweregrad Fehler und nicht aus dem letzten Compilerlauf.</summary>
    class function Counts(const AProblem: TAtlasProblem): Boolean; static;
    /// <summary>Schlüssel für „bewusst übergehen“: Projekt, Stände der geprüften Units und Treffer.</summary>
    class function Key(const AProject: string; const AStamps: TArray<string>;
      const AFindings: TAtlasGateFindings): string; static;
  end;

implementation

uses
  System.Math,
  Atlas.Text.PathKeys;

{ TAtlasGateSettings }

class function TAtlasGateSettings.Create(const AGate: string; ATimeoutMs: Integer): TAtlasGateSettings;
begin
  Result := Default(TAtlasGateSettings);
  Result.Gate := TAtlasBuildPipelineSettings.GateOf(AGate);
  Result.TimeoutMs := EnsureRange(ATimeoutMs, TAtlasBuildGateCheck.cMinTimeoutMs, TAtlasBuildGateCheck.cMaxTimeoutMs);
  Result.Level := TAtlasGateBranches.Resolve(nil, '', Result.Gate);
end;

class function TAtlasGateSettings.From(const AConfig: TAtlasGateConfig): TAtlasGateSettings;
begin
  Result := Create('', AConfig.TimeoutMs).WithLevel(AConfig.Level).WithOverride(AConfig.OverrideOffered)
    .WithCoChange(AConfig.CoChange);
end;

function TAtlasGateSettings.WithLevel(const ALevel: TAtlasGateLevel): TAtlasGateSettings;
begin
  Result := Self;
  Result.Gate := ALevel.Gate;
  Result.Level := ALevel;
end;

function TAtlasGateSettings.WithOverride(AOffered: Boolean): TAtlasGateSettings;
begin
  Result := Self;
  Result.OverrideOffered := AOffered;
end;

function TAtlasGateSettings.WithCoChange(AChecked: Boolean): TAtlasGateSettings;
begin
  Result := Self;
  Result.CoChange := AChecked;
end;

{ TAtlasBuildGateCheck }

class function TAtlasBuildGateCheck.Applies(const ASettings: TAtlasGateSettings;
  const AProject: TAtlasCompileProject): Boolean;
begin
  Result := (ASettings.Gate <> TAtlasBuildGate.Off) and (AProject.Kind in [TAtlasCompileKind.Make,
    TAtlasCompileKind.Build]) and not AProject.Background and (AProject.RequestedBy = '');
end;

class function TAtlasBuildGateCheck.Changed(const AUnits: TAtlasGateUnits;
  const ARemembered: TDictionary<string, string>; AOutputTime: TDateTime): TArray<string>;
var
  mItem: TAtlasGateUnit;
  mStamp: string;
begin
  Result := nil;
  for mItem in AUnits do
  begin
    if mItem.FileName = '' then
    begin
      Continue;
    end;
    if (ARemembered <> nil) and ARemembered.TryGetValue(TPathKeys.KeyOf(mItem.FileName), mStamp) then
    begin
      if mStamp <> mItem.Stamp then
      begin
        Result := Result + [mItem.FileName];
      end;
    end
    else if (AOutputTime = 0) or (mItem.ModifiedAt = 0) or (mItem.ModifiedAt > AOutputTime) then
    begin
      Result := Result + [mItem.FileName];
    end;
  end;
end;

class function TAtlasBuildGateCheck.Counts(const AProblem: TAtlasProblem): Boolean;
begin
  Result := (AProblem.Severity = TAtlasProblemSeverity.Error) and not AProblem.Unnecessary and
    not SameText(AProblem.Source, TAtlasProblem.cCompilerSource);
end;

class function TAtlasBuildGateCheck.Key(const AProject: string; const AStamps: TArray<string>;
  const AFindings: TAtlasGateFindings): string;
var
  mParts: TArray<string>;
  mFinding: TAtlasGateFinding;
begin
  mParts := nil;
  for mFinding in AFindings do
  begin
    mParts := mParts + [Format('%s:%d:%d:%s', [TPathKeys.KeyOf(mFinding.FileName), mFinding.Problem.StartLine,
      mFinding.Problem.StartCharacter, mFinding.Problem.Code])];
  end;
  TArray.Sort<string>(mParts);
  Result := TPathKeys.KeyOf(AProject) + '|' + string.Join(';', AStamps) + '|' + string.Join(';', mParts);
end;

end.
