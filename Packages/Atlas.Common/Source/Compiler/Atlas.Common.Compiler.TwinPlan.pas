/// <summary>Ablaufplan des Bau-Zwillings (#2303) ohne IDE, Prozesse und Dateisystem: Wahl des Wegs und Ablauf des
/// Hintergrundbaus.</summary>
/// <remarks>
/// Ablaufplan des Bau-Zwillings (#2303), Kern ohne IDE, Prozesse und Dateisystem: Atlas baut die Projektgruppe im
/// Hintergrund und zeigt das Ergebnis, ohne die eigene IDE zu blockieren. Hier liegt, was sich ohne Delphi
/// prüfen lässt:
/// - Way wählt den Weg nach dem Compiler der Installation: Kommandozeilen-Compiler (dcc/MSBuild in eigenem
///   Prozess) oder, wo es ihn nicht gibt (Starter, Community), die zweite IDE im eigenen Registry-Profil wie
///   Tools/Build-Ide.ps1, wenn die Einstellung sie erlaubt; sonst keiner, mit dem Grund des Compilers.
///   ChooseWished nimmt den Wunsch aus build.twin.way (auto, compiler, ide) dazu und nennt im Grund den Ausweg.
/// - ParseTargets/ParseTrigger lesen build.twin.targets (z. B. "Win64/Debug") und build.twin.trigger
///   (manual, commit, idle).
/// - TTwinPlan ordnet die Schritte: je Ziel die Projekte in der Reihenfolge der .groupproj, danach das
///   Testprojekt (mit dem ersten Ziel). Fehlschlag eines Projekts: Projekte, die davon abhängen, werden
///   übersprungen (ohne Abhängigkeitsauskunft: alle späteren Projekte desselben Ziels; das Testprojekt hängt von
///   allen ab). Ergebnis je Schritt nach der 0/0/0-Regel (Fehler, Warnungen, Hinweise) und Tests bestanden/gesamt.
/// - TTwinCoordinator entscheidet bei einem Auslöser: gleicher Stand wie der laufende oder letzte Lauf → nichts
///   tun; anderer Stand während eines Laufs → abbrechen und neu starten; sonst starten. Der Stand
///   (TTwinSnapshot.Key) besteht aus dem Commit und den Prüfsummen der geänderten Dateien.
/// Abhängigkeiten zwischen Projekten kennt der Aufrufer (Requires der Packages); er reicht sie als Funktion.</remarks>
unit Atlas.Common.Compiler.TwinPlan;

interface

uses
  System.SysUtils,
  Atlas.Common.Compiler.Backend,
  Atlas.Common.Compiler.Edition;

{$SCOPEDENUMS ON}

type
  TTwinWay = (None, Dcc, SecondIde);
  /// <summary>Wunsch aus build.twin.way: nach dem Compiler der Installation, nur der Kommandozeilen-Compiler, nur die
  /// zweite IDE.</summary>
  TTwinWish = (Auto, Compiler, SecondIde);
  TTwinTrigger = (Manual, Commit, Idle);
  TTwinStepState = (Pending, Running, Done, Skipped, Cancelled);
  /// <summary>Passed = 0/0/0; Findings = Warnungen oder Hinweise; Failed = Fehler oder Tests rot.</summary>
  TTwinVerdict = (Unknown, Passed, Findings, Failed);

  TTwinWayChoice = record
    Way: TTwinWay;
    /// <summary>Warum kein Weg: Grund des Compilers; '' sonst.</summary>
    Reason: string;
  end;

  TTwinTarget = record
    Platform: string;
    Configuration: string;
    /// <summary>Ziel als "Plattform/Konfiguration", etwa "Win64/Debug".</summary>
    function Text: string;
  end;

  TTwinStep = record
    Project: string;
    Target: TTwinTarget;
    IsTests: Boolean;
    State: TTwinStepState;
    Verdict: TTwinVerdict;
    Errors: Integer;
    Warnings: Integer;
    Hints: Integer;
    DurationMs: Int64;
    TestsPassed: Integer;
    TestsTotal: Integer;
    /// <summary>Bei Skipped: das Projekt, dessen Fehler den Schritt überspringen ließ.</summary>
    SkippedBecause: string;
  end;

  TTwinSummary = record
    Total: Integer;
    Finished: Integer;
    Failed: Integer;
    Skipped: Integer;
    Errors: Integer;
    /// <summary>Alle Schritte erledigt (fertig, übersprungen oder abgebrochen).</summary>
    Complete: Boolean;
    /// <summary>Komplett und kein Schritt Failed oder Skipped.</summary>
    Succeeded: Boolean;
  end;

  /// <summary>Gibt die Projekte, von denen AProject abhängt (Dateinamen wie in der Projektliste).</summary>
  TTwinDependsFunc = reference to function(const AProject: string): TArray<string>;

  TTwinPlan = class
  private
    FSteps: TArray<TTwinStep>;
    FDepends: TTwinDependsFunc;
    /// <summary>True, wenn AProject direkt oder über andere Projekte von AOther abhängt; ohne Auskunft über
    /// Abhängigkeiten False.</summary>
    function DependsOn(const AProject, AOther: string): Boolean;
    /// <summary>Überspringt nach dem Fehlschlag des Schritts AFailed alle noch wartenden späteren Schritte, die davon
    /// abhängen: das Testprojekt immer, sonst Schritte desselben Ziels, die von dem Projekt abhängen (ohne Auskunft
    /// alle).</summary>
    procedure SkipDependents(AFailed: Integer);
  public
    /// <summary>AProjects in Gruppenreihenfolge, ATargets mindestens eines; ATests = '' ohne Testprojekt.</summary>
    constructor Create(const AProjects: TArray<string>; const ATargets: TArray<TTwinTarget>; const ATests: string;
      const ADepends: TTwinDependsFunc);
    /// <summary>Zahl der Schritte im Plan.</summary>
    function Count: Integer;
    /// <summary>Schritt AIndex (ab 0) als Kopie.</summary>
    function Step(AIndex: Integer): TTwinStep;
    /// <summary>Index des nächsten Schritts, der noch läuft oder ansteht; False, wenn alles erledigt ist.</summary>
    function Next(out AIndex: Integer): Boolean;
    /// <summary>Setzt Schritt AIndex auf Running.</summary>
    procedure Start(AIndex: Integer);
    /// <summary>Ergebnis eines Übersetzens; Fehler lassen abhängige Projekte entfallen.</summary>
    procedure Report(AIndex, AErrors, AWarnings, AHints: Integer; ADurationMs: Int64);
    /// <summary>Ergebnis des Testlaufs; rote Tests zählen als Failed.</summary>
    procedure ReportTests(AIndex, APassed, ATotal: Integer; ADurationMs: Int64);
    /// <summary>Offene Schritte als abgebrochen markieren (neuer Auslöser, Ende der IDE).</summary>
    procedure Cancel;
    /// <summary>Zusammenfassung über alle Schritte: Zahl je Ausgang und ob der Plan vollständig durchgelaufen ist
    /// (keiner wartend, laufend oder abgebrochen).</summary>
    function Summary: TTwinSummary;
  end;

  TTwinAction = (Ignore, Start, Restart);

  TTwinCoordinator = class
  private
    FRunning: Boolean;
    FKey: string;
  public
    /// <summary>Was ein Auslöser mit dem Stand AKey bewirkt; merkt sich den Stand, wenn ein Lauf beginnt.</summary>
    function Trigger(const AKey: string): TTwinAction;
    /// <summary>Der Lauf zum zuletzt gemerkten Stand ist beendet (erfolgreich oder nicht).</summary>
    procedure Finished;
    /// <summary>Wie Finished, aber der Lauf wurde abgebrochen: derselbe Stand darf wieder gestartet werden.</summary>
    procedure Aborted;
    /// <summary>True, solange ein Lauf zum gemerkten Stand läuft (zwischen Start durch Trigger und Finished bzw.
    /// Aborted).</summary>
    property Running: Boolean read FRunning;
  end;

  TTwinSnapshot = record
    /// <summary>Stand der Arbeitskopie: AHead (Commit oder Revision) und je geänderter Datei "Pfad|Prüfsumme";
    /// die Reihenfolge der Dateien spielt keine Rolle.</summary>
    class function Key(const AHead: string; const AChanged: TArray<string>): string; static;
  end;

  TTwinWays = class
  public
    /// <summary>Weg zum Bauen: dcc, wo ABackend ihn erlaubt; sonst die zweite IDE, wenn die Installation keinen
    /// Kommandozeilen-Compiler hat (NoCommandLine, Missing) und ASecondIdeAllowed; sonst keiner mit dem Grund
    /// des Compilers (auch bei compiler.backend "off": der Benutzer wollte keinen Compiler).</summary>
    class function Choose(const ABackend: TCompilerBackendChoice; AEdition: TCompilerEdition;
      ASecondIdeAllowed: Boolean): TTwinWayChoice; static;
    /// <summary>Weg zum Bauen nach dem Wunsch AWish (build.twin.way): Auto wie Choose; Compiler nie mit der zweiten
    /// IDE; SecondIde ohne Rücksicht auf Compiler und compiler.backend. ASecondIdeAllowed: Das Skript der zweiten IDE
    /// ist da. Ohne Weg nennt Reason in einem Satz den Grund und den Ausweg.</summary>
    class function ChooseWished(AWish: TTwinWish; const ABackend: TCompilerBackendChoice; AEdition: TCompilerEdition;
      ASecondIdeAllowed: Boolean): TTwinWayChoice; static;
    /// <summary>"auto" (auch leer), "compiler" oder "ide" ohne Groß-/Kleinschreibung; False bei anderem
    /// Text.</summary>
    class function TryParseWish(const AText: string; out AWish: TTwinWish): Boolean; static;
    /// <summary>Einträge wie "Win64/Debug" (Plattform/Konfiguration); ungültige und doppelte entfallen.</summary>
    class function ParseTargets(const AEntries: TArray<string>): TArray<TTwinTarget>; static;
    /// <summary>manual, commit oder idle (ohne Groß-/Kleinschreibung); sonst manual.</summary>
    class function ParseTrigger(const AText: string): TTwinTrigger; static;
    /// <summary>Schlüssel des Auslösers für Protokoll und Einstellungen: "manual", "commit" oder "idle".</summary>
    class function TriggerText(ATrigger: TTwinTrigger): string; static;
    /// <summary>Urteil nach der 0/0/0-Regel.</summary>
    class function VerdictOf(AErrors, AWarnings, AHints: Integer): TTwinVerdict; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Common.Localization.Texts;

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TTwinPlanText = (NoScript, CompilerOnly, NoCompilerNoScript, BackendOff);

const
  /// <summary>Gründe ohne Weg, mit Ausweg als Einstellung des Plugins und als Schalter von AtlasServer --build; %s ist
  /// der Grund des Compilers.</summary>
  cTexts: array[TTwinPlanText] of TAtlasText = (
    (De: 'Das Skript der zweiten IDE (Tools\Build-Ide.ps1) fehlt; build.twin.script (auf der Kommandozeile ' +
    '--build-script) nennt seinen Ort.';
    En: 'The script of the second IDE (Tools\Build-Ide.ps1) is missing; build.twin.script (on the command line ' +
    '--build-script) names its place.'),
    (De: '%s. build.twin.way (auf der Kommandozeile --build-way) "auto" oder "ide" baut stattdessen in einer ' +
    'zweiten IDE.';
    En: '%s. build.twin.way (on the command line --build-way) "auto" or "ide" builds in a second IDE instead.'),
    (De: '%s, und das Skript der zweiten IDE (Tools\Build-Ide.ps1) fehlt; build.twin.script (auf der Kommandozeile ' +
    '--build-script) nennt seinen Ort.';
    En: '%s, and the script of the second IDE (Tools\Build-Ide.ps1) is missing; build.twin.script (on the command ' +
    'line --build-script) names its place.'),
    (De: '%s. build.twin.way (auf der Kommandozeile --build-way) "ide" baut trotzdem in einer zweiten IDE.';
    En: '%s. build.twin.way (on the command line --build-way) "ide" builds in a second IDE anyway.'));

  /// <summary>Werte von build.twin.way.</summary>
  cWishTexts: array[TTwinWish] of string = ('auto', 'compiler', 'ide');

{ TTwinTarget }

function TTwinTarget.Text: string;
begin
  Result := Platform + '/' + Configuration;
end;

{ TTwinWays }

class function TTwinWays.Choose(const ABackend: TCompilerBackendChoice; AEdition: TCompilerEdition;
  ASecondIdeAllowed: Boolean): TTwinWayChoice;
begin
  Result := Default(TTwinWayChoice);
  if ABackend.Usable then
  begin
    Result.Way := TTwinWay.Dcc;
  end
  else if ASecondIdeAllowed and (AEdition in [TCompilerEdition.NoCommandLine, TCompilerEdition.Missing]) then
  begin
    Result.Way := TTwinWay.SecondIde;
  end
  else
  begin
    Result.Way := TTwinWay.None;
    Result.Reason := ABackend.Reason;
  end;
end;

/// <summary>Satz, warum es für AWish keinen Weg gibt; er rät nur zu einem Weg, der bei AEdition dann auch
/// baut.</summary>
function NoWayReason(AWish: TTwinWish; const ABackend: TCompilerBackendChoice; AEdition: TCompilerEdition;
  ASecondIdeAllowed: Boolean): string;
var
  mAutoBuilds: Boolean;
begin
  mAutoBuilds := TTwinWays.Choose(ABackend, AEdition, True).Way <> TTwinWay.None;
  if AWish = TTwinWish.SecondIde then
  begin
    Result := cTexts[TTwinPlanText.NoScript].Text;
  end
  else if (AWish = TTwinWish.Compiler) and mAutoBuilds then
  begin
    Result := cTexts[TTwinPlanText.CompilerOnly].Fmt([ABackend.Reason]);
  end
  else if (AWish = TTwinWish.Compiler) or ASecondIdeAllowed then
  begin
    // Nur bei compiler.backend "off": Ohne Compiler hätte sonst die zweite IDE gebaut.
    Result := cTexts[TTwinPlanText.BackendOff].Fmt([ABackend.Reason]);
  end
  else
  begin
    Result := cTexts[TTwinPlanText.NoCompilerNoScript].Fmt([ABackend.Reason]);
  end;
end;

class function TTwinWays.ChooseWished(AWish: TTwinWish; const ABackend: TCompilerBackendChoice;
  AEdition: TCompilerEdition; ASecondIdeAllowed: Boolean): TTwinWayChoice;
begin
  if AWish = TTwinWish.SecondIde then
  begin
    Result := Default(TTwinWayChoice);
    if ASecondIdeAllowed then
    begin
      Result.Way := TTwinWay.SecondIde;
    end;
  end
  else
  begin
    Result := Choose(ABackend, AEdition, ASecondIdeAllowed and (AWish = TTwinWish.Auto));
  end;
  if Result.Way = TTwinWay.None then
  begin
    Result.Reason := NoWayReason(AWish, ABackend, AEdition, ASecondIdeAllowed);
  end;
end;

class function TTwinWays.TryParseWish(const AText: string; out AWish: TTwinWish): Boolean;
var
  mWish: TTwinWish;
begin
  AWish := TTwinWish.Auto;
  Result := Trim(AText) = '';
  for mWish := Low(TTwinWish) to High(TTwinWish) do
  begin
    if SameText(Trim(AText), cWishTexts[mWish]) then
    begin
      AWish := mWish;
      Result := True;
    end;
  end;
end;

class function TTwinWays.ParseTargets(const AEntries: TArray<string>): TArray<TTwinTarget>;
var
  mEntry, mText: string;
  mParts: TArray<string>;
  mTarget: TTwinTarget;
  mSeen: THashSet<string>;
begin
  Result := nil;
  mSeen := THashSet<string>.Create;
  try
    for mEntry in AEntries do
    begin
      mText := Trim(mEntry);
      mParts := mText.Split(['/']);
      if (Length(mParts) <> 2) or (Trim(mParts[0]) = '') or (Trim(mParts[1]) = '') then
      begin
        Continue;
      end;
      mTarget.Platform := Trim(mParts[0]);
      mTarget.Configuration := Trim(mParts[1]);
      // Add meldet False, wenn das Ziel schon dabei war.
      if mSeen.Add(LowerCase(mTarget.Text)) then
      begin
        Result := Result + [mTarget];
      end;
    end;
  finally
    mSeen.Free;
  end;
end;

class function TTwinWays.ParseTrigger(const AText: string): TTwinTrigger;
begin
  Result := TTwinTrigger.Manual;
  if SameText(Trim(AText), 'commit') then
  begin
    Result := TTwinTrigger.Commit;
  end
  else if SameText(Trim(AText), 'idle') then
  begin
    Result := TTwinTrigger.Idle;
  end;
end;

class function TTwinWays.TriggerText(ATrigger: TTwinTrigger): string;
begin
  Result := 'manual';
  case ATrigger of
    TTwinTrigger.Manual:
    begin
      Result := 'manual';
    end;
    TTwinTrigger.Commit:
    begin
      Result := 'commit';
    end;
    TTwinTrigger.Idle:
    begin
      Result := 'idle';
    end;
  end;
end;

class function TTwinWays.VerdictOf(AErrors, AWarnings, AHints: Integer): TTwinVerdict;
begin
  Result := TTwinVerdict.Passed;
  if AErrors > 0 then
  begin
    Result := TTwinVerdict.Failed;
  end
  else if (AWarnings > 0) or (AHints > 0) then
  begin
    Result := TTwinVerdict.Findings;
  end;
end;

{ TTwinPlan }

constructor TTwinPlan.Create(const AProjects: TArray<string>; const ATargets: TArray<TTwinTarget>;
  const ATests: string; const ADepends: TTwinDependsFunc);
var
  mTarget: TTwinTarget;
  mProject: string;
  mStep: TTwinStep;
begin
  inherited Create;
  FDepends := ADepends;
  FSteps := nil;
  for mTarget in ATargets do
  begin
    for mProject in AProjects do
    begin
      mStep := Default(TTwinStep);
      mStep.Project := mProject;
      mStep.Target := mTarget;
      mStep.DurationMs := -1;
      FSteps := FSteps + [mStep];
    end;
  end;
  if (ATests <> '') and (Length(ATargets) > 0) then
  begin
    mStep := Default(TTwinStep);
    mStep.Project := ATests;
    mStep.Target := ATargets[0];
    mStep.IsTests := True;
    mStep.DurationMs := -1;
    FSteps := FSteps + [mStep];
  end;
end;

function TTwinPlan.Count: Integer;
begin
  Result := Length(FSteps);
end;

function TTwinPlan.Step(AIndex: Integer): TTwinStep;
begin
  Result := FSteps[AIndex];
end;

function TTwinPlan.Next(out AIndex: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  AIndex := -1;
  for mIndex := 0 to High(FSteps) do
  begin
    if FSteps[mIndex].State in [TTwinStepState.Pending, TTwinStepState.Running] then
    begin
      AIndex := mIndex;
      Result := True;
      Break;
    end;
  end;
end;

procedure TTwinPlan.Start(AIndex: Integer);
begin
  FSteps[AIndex].State := TTwinStepState.Running;
end;

function TTwinPlan.DependsOn(const AProject, AOther: string): Boolean;
var
  mDependency: string;
  mFound: TArray<string>;
  mNext: Integer;
  mSeen: TDictionary<string, Boolean>;
begin
  Result := False;
  mFound := [AProject];
  mNext := 0;
  // Jedes Projekt einmal, nicht jeden Weg dorthin: Mit Kreisen gäbe es davon beliebig viele.
  mSeen := TDictionary<string, Boolean>.Create;
  try
    while not Result and (mNext < Length(mFound)) do
    begin
      for mDependency in FDepends(mFound[mNext]) do
      begin
        Result := Result or SameText(mDependency, AOther);
        if not mSeen.ContainsKey(LowerCase(mDependency)) then
        begin
          mSeen.Add(LowerCase(mDependency), True);
          mFound := mFound + [mDependency];
        end;
      end;
      Inc(mNext);
    end;
  finally
    mSeen.Free;
  end;
end;

procedure TTwinPlan.SkipDependents(AFailed: Integer);
var
  mIndex: Integer;
  mFailed: TTwinStep;
  mSkip: Boolean;
begin
  mFailed := FSteps[AFailed];
  for mIndex := AFailed + 1 to High(FSteps) do
  begin
    if FSteps[mIndex].State <> TTwinStepState.Pending then
    begin
      Continue;
    end;
    // Das Testprojekt hängt von allem ab; sonst nur dasselbe Ziel, und ohne Auskunft alles, was später kommt.
    mSkip := FSteps[mIndex].IsTests or (SameText(FSteps[mIndex].Target.Text, mFailed.Target.Text) and
      (not Assigned(FDepends) or DependsOn(FSteps[mIndex].Project, mFailed.Project)));
    if mSkip then
    begin
      FSteps[mIndex].State := TTwinStepState.Skipped;
      FSteps[mIndex].SkippedBecause := mFailed.Project;
    end;
  end;
end;

procedure TTwinPlan.Report(AIndex, AErrors, AWarnings, AHints: Integer; ADurationMs: Int64);
begin
  FSteps[AIndex].State := TTwinStepState.Done;
  FSteps[AIndex].Errors := AErrors;
  FSteps[AIndex].Warnings := AWarnings;
  FSteps[AIndex].Hints := AHints;
  FSteps[AIndex].DurationMs := ADurationMs;
  FSteps[AIndex].Verdict := TTwinWays.VerdictOf(AErrors, AWarnings, AHints);
  if AErrors > 0 then
  begin
    SkipDependents(AIndex);
  end;
end;

procedure TTwinPlan.ReportTests(AIndex, APassed, ATotal: Integer; ADurationMs: Int64);
begin
  FSteps[AIndex].State := TTwinStepState.Done;
  FSteps[AIndex].TestsPassed := APassed;
  FSteps[AIndex].TestsTotal := ATotal;
  FSteps[AIndex].DurationMs := ADurationMs;
  FSteps[AIndex].Verdict := TTwinVerdict.Passed;
  if APassed < ATotal then
  begin
    FSteps[AIndex].Verdict := TTwinVerdict.Failed;
  end;
end;

procedure TTwinPlan.Cancel;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FSteps) do
  begin
    if FSteps[mIndex].State in [TTwinStepState.Pending, TTwinStepState.Running] then
    begin
      FSteps[mIndex].State := TTwinStepState.Cancelled;
    end;
  end;
end;

function TTwinPlan.Summary: TTwinSummary;
var
  mStep: TTwinStep;
begin
  Result := Default(TTwinSummary);
  Result.Total := Length(FSteps);
  Result.Complete := True;
  for mStep in FSteps do
  begin
    case mStep.State of
      TTwinStepState.Pending, TTwinStepState.Running:
      begin
        Result.Complete := False;
      end;
      TTwinStepState.Skipped:
      begin
        Inc(Result.Skipped);
      end;
      TTwinStepState.Cancelled:
      begin
        Result.Complete := False;
      end;
      TTwinStepState.Done:
      begin
        Inc(Result.Finished);
        Inc(Result.Errors, mStep.Errors);
        if mStep.Verdict = TTwinVerdict.Failed then
        begin
          Inc(Result.Failed);
        end;
      end;
    end;
  end;
  Result.Succeeded := Result.Complete and (Result.Failed = 0) and (Result.Skipped = 0);
end;

{ TTwinCoordinator }

function TTwinCoordinator.Trigger(const AKey: string): TTwinAction;
begin
  Result := TTwinAction.Start;
  if (AKey = FKey) and (FKey <> '') then
  begin
    // Derselbe Stand wie der laufende oder zuletzt fertige Lauf: nichts Neues zu bauen.
    Exit(TTwinAction.Ignore);
  end;
  if FRunning then
  begin
    Result := TTwinAction.Restart;
  end;
  FKey := AKey;
  FRunning := True;
end;

procedure TTwinCoordinator.Finished;
begin
  FRunning := False;
end;

procedure TTwinCoordinator.Aborted;
begin
  FRunning := False;
  FKey := '';
end;

{ TTwinSnapshot }

class function TTwinSnapshot.Key(const AHead: string; const AChanged: TArray<string>): string;
var
  mSorted: TArray<string>;
begin
  mSorted := Copy(AChanged);
  TArray.Sort<string>(mSorted, TComparer<string>.Construct(
    function(const ALeft, ARight: string): Integer
    begin
      Result := CompareStr(ALeft, ARight);
    end));
  Result := AHead + '|' + string.Join(#10, mSorted);
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Compiler.TwinPlan', cTexts);

end.
