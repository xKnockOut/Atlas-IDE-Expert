/// <summary>Verträge der Projektaufgaben: Aufgabe, Prozess, Starter, Lauf und Ausgabe.</summary>
/// <remarks>
/// Verträge der Projektaufgaben (#900), die andere Teile erfüllen: die
/// Aufgabe selbst (TAtlasTaskDefinition, gelesen von TAtlasTasks in
/// Atlas.IDE.Build.Tasks.Internals.Definitions), der Prozess einer Aufgabe (IAtlasTaskProcess,
/// Atlas.IDE.Build.Tasks.Providers.Process) und der Starter der Läufe für den Ablauf
/// (IAtlasTaskLauncher, Atlas.IDE.Build.Tasks.Providers.Launcher, in den Tests eine Fälschung) und die Ausgabe
/// (IAtlasTaskOutput, Atlas.IDE.Build.Tasks.Hosting.Output).</remarks>
unit Atlas.IDE.Build.Tasks.Contract;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Commands.Contract;

const
  /// <summary>Höchstens so viele Zeilen je Lauf zeigt die Ausgabe und merkt der Lauf.</summary>
  cAtlasTaskMaxLines = 5000;

type
{$SCOPEDENUMS ON}
  TAtlasTaskGroup = (Check, Build, Test, Other);
  /// <summary>tasks.beforeBuild bzw. beforeBuild einer Aufgabe.</summary>
  TAtlasTaskBeforeBuild = (Off, Warn, Block);
  /// <summary>Eingebaute Muster für Fundstellen; None = keine Auswertung, Custom = eigener regulärer Ausdruck.
  /// </summary>
  TAtlasTaskMatcherKind = (None, Dcc, Pwsh, MsBuild, Generic, Custom);
  TAtlasTaskSeverity = (Error, Warning, Info);
  TAtlasTaskOutcome = (Finished, ProgramMissing, StartFailed, TimedOut, Cancelled);
  /// <summary>Aus welcher Datei eine Aufgabe stammt (#2297): atlas.json neben der .dproj, neben der .groupproj der
  /// geöffneten Gruppe oder die globale settings.json; bei gleichem Namen gilt die nähere Quelle.</summary>
  TAtlasTaskOrigin = (Project, Group, Global);
  /// <summary>Wann eine Aufgabe von selbst startet (#2299): Manual nur von Hand, über „Alle Prüfungen“ und vor dem
  /// Build; Save zusätzlich nach dem Speichern einer Datei, die auf ihre Masken (files) passt.</summary>
  TAtlasTaskRunOn = (Manual, Save);
  /// <summary>Wodurch eine Aufgabe startet (F-13, Atlas.IDE.Build.Tasks.Providers.Trust): Manual von Hand (ohne
  /// Zustimmung), die übrigen von selbst; Teil des Fingerabdrucks der Zustimmung.</summary>
  TAtlasTaskTrustKind = (Manual, Save, BeforeBuild, StartProfile);
  /// <summary>Antwort auf die Frage nach der Zustimmung (F-13).</summary>
  TAtlasTaskTrustAnswer = (Allow, NotNow, Never);
{$SCOPEDENUMS OFF}

  /// <summary>Muster einer Aufgabe; bei Custom mit regulärem Ausdruck und Zuordnung eigener Wörter.</summary>
  TAtlasTaskMatcher = record
    Kind: TAtlasTaskMatcherKind;
    /// <summary>Custom: Ausdruck mit den benannten Gruppen file, line, column, severity, code, message.</summary>
    Regex: string;
    /// <summary>Custom: Wörter aus severityMap (klein) und ihre Schwere, gleich lang.</summary>
    SeverityWords: TArray<string>;
    SeverityValues: TArray<TAtlasTaskSeverity>;
    /// <summary>Schwere ohne erkennbares Wort (severity, Vorgabe error).</summary>
    DefaultSeverity: TAtlasTaskSeverity;
    /// <summary>Muster der Art AKind mit Fehler als Vorgabe-Schwere.</summary>
    class function Create(AKind: TAtlasTaskMatcherKind): TAtlasTaskMatcher; static;
  end;

  TAtlasTaskDefinition = record
    Name: string;
    Command: string;
    Args: TArray<string>;
    /// <summary>Args, wie sie in der atlas.json stehen, sobald in Args Variablen eingesetzt sind (TAtlasTasks.Expand);
    /// sonst leer. So ist erkennbar, welche Zeichen aus Datei- und Ordnernamen kommen (#4364).</summary>
    WrittenArgs: TArray<string>;
    /// <summary>Arbeitsordner; '' = Projektordner.</summary>
    Cwd: string;
    EnvNames: TArray<string>;
    EnvValues: TArray<string>;
    Group: TAtlasTaskGroup;
    Matcher: TAtlasTaskMatcher;
    /// <summary>Taste wie geschrieben und als TShortCut (0 = keine oder unlesbar).</summary>
    KeyText: string;
    Key: Word;
    /// <summary>Sekunden bis zum Abbruch; 0 = ohne Zeitlimit.</summary>
    TimeoutSec: Integer;
    /// <summary>beforeBuild der Aufgabe; nur mit HasBeforeBuild.</summary>
    HasBeforeBuild: Boolean;
    BeforeBuild: TAtlasTaskBeforeBuild;
    /// <summary>Datei, aus der die Aufgabe stammt (Vorgabe Projekt).</summary>
    Origin: TAtlasTaskOrigin;
    /// <summary>runOn (#2299): Vorgabe Manual.</summary>
    RunOn: TAtlasTaskRunOn;
    /// <summary>files (#2299): Masken wie geschrieben, relativ zum Ordner der Datei, aus der die Aufgabe stammt;
    /// ein vorangestelltes ! schließt aus; leer = die Vorgabe (Atlas.IDE.Build.Tasks.Internals.Masks).</summary>
    Files: TArray<string>;
    /// <summary>Verhalten vor dem Build: eigenes beforeBuild, sonst AGlobal für Gruppe check, sonst Off.</summary>
    function BeforeBuildFor(AGlobal: TAtlasTaskBeforeBuild): TAtlasTaskBeforeBuild;
    /// <summary>Befehlszeile zum Anzeigen: Programm und Argumente mit Leerzeichen.</summary>
    function CommandLine: string;
  end;

  TAtlasTaskDefinitions = TArray<TAtlasTaskDefinition>;

  TAtlasTaskLineProc = reference to procedure(const ALine: string);

  /// <summary>Ergebnis des Prozesses einer Aufgabe (IAtlasTaskProcess).</summary>
  TAtlasTaskProcessResult = record
    Outcome: TAtlasTaskOutcome;
    ExitCode: Integer;
    /// <summary>StartFailed: Grund oder fehlender Arbeitsordner; ProgramMissing: der Befehl.</summary>
    Error: string;
  end;

  /// <summary>Prozess einer Aufgabe.</summary>
  IAtlasTaskProcess = interface
    ['{8951B667-C12B-4F1E-B939-AD3C86D5FD52}']
    /// <summary>Führt die (mit Variablen eingesetzte) Aufgabe aus, nicht im Hauptthread. ACancelled wird im Takt
    /// gefragt; ACodePage für Ausgaben, die kein UTF-8 sind (0 = OEM-Codepage); jede Zeile geht an AOnLine.
    /// </summary>
    function Run(const ATask: TAtlasTaskDefinition; ACodePage: Integer; const ACancelled: TFunc<Boolean>;
      const AOnLine: TAtlasTaskLineProc): TAtlasTaskProcessResult;
  end;

  /// <summary>Startet und beendet die Prozesse der Läufe.</summary>
  IAtlasTaskLauncher = interface
    ['{86D5C598-12BC-476D-AA52-9D4C01ED9763}']
    /// <summary>Kann ATask hier gar nicht laufen? AReason nennt den Grund.</summary>
    function Refuses(const ATask: TAtlasTaskDefinition; out AReason: string): Boolean;
    /// <summary>ATask für AProject als Lauf AId starten; AShow: Ausgabe zeigen. Das Ende kommt später über
    /// TAtlasTaskFlow.Finished, auch wenn der Prozess nicht startet.</summary>
    procedure Launch(AId: Integer; const AProject: string; const ATask: TAtlasTaskDefinition; AShow: Boolean);
    /// <summary>Lauf AId abbrechen; sein Ende kommt wie sonst.</summary>
    procedure Cancel(AId: Integer);
    /// <summary>Lauf AId ist fertig gemeldet: aufräumen.</summary>
    procedure Release(AId: Integer);
  end;

  TAtlasTaskFinding = record
    /// <summary>Datei wie in der Ausgabe; nach Resolve der gefundene Pfad. '' = ohne Datei (zählt nur).</summary>
    FileName: string;
    /// <summary>Zeile und Spalte ab 1; 0 = unbekannt (Befund an der Datei).</summary>
    Line: Integer;
    Column: Integer;
    Severity: TAtlasTaskSeverity;
    Code: string;
    Message: string;
    /// <summary>Index der Zeile in der Ausgabe des Laufs.</summary>
    OutputLine: Integer;
  end;

  TAtlasTaskFindings = TArray<TAtlasTaskFinding>;

  TAtlasTaskCounts = record
    Errors: Integer;
    Warnings: Integer;
    Infos: Integer;
    /// <summary>Zahl aller Fundstellen.</summary>
    function Total: Integer;
  end;

  TAtlasTaskRun = record
    Name: string;
    CommandLine: string;
    Cwd: string;
    Outcome: TAtlasTaskOutcome;
    ExitCode: Integer;
    DurationMs: Int64;
    /// <summary>Ende des Laufs in Ortszeit.</summary>
    FinishedAt: TDateTime;
    Lines: TArray<string>;
    Findings: TAtlasTaskFindings;
    /// <summary>Grund, wenn der Prozess nicht lief (fehlendes Programm mit Pfad, Fehler von CreateProcess).</summary>
    Error: string;
    /// <summary>Was den Lauf ausgelöst hat („nach Speichern von X.pas“, #2299); '' = von Hand oder vor dem Build.
    /// Setzt der Ablauf beim Ende des Laufs.</summary>
    Trigger: string;
    /// <summary>Zahl der Fundstellen je Schwere.</summary>
    function Counts: TAtlasTaskCounts;
    /// <summary>Lief und endete mit 0.</summary>
    function ExitedCleanly: Boolean;
    /// <summary>Endete sauber (ExitedCleanly) und ohne Fundstelle der Schwere error.</summary>
    function Passed: Boolean;
  end;

  /// <summary>Lauf AId ist fertig (Starter an den Ablauf).</summary>
  TAtlasTaskRunEnded = reference to procedure(AId: Integer; const ARun: TAtlasTaskRun);
  /// <summary>Aufgabe AName starten; False mit Grund.</summary>
  TAtlasTaskRunByName = reference to function(const AName: string; out AReason: string): Boolean;

  /// <summary>Register „Atlas-Aufgaben“ im Fenster Meldungen: Kopfzeile, Ausgabe und Fundstellen je Lauf.</summary>
  IAtlasTaskOutput = interface
    ['{09A0B81E-768F-4AE0-9AD5-E9D622B81662}']
    /// <summary>Ein Lauf AId der Aufgabe AName mit Befehlszeile und Zeitlimit beginnt; AShow bringt das Register nach
    /// vorn.</summary>
    procedure Started(AId: Integer; const AName, ACommandLine: string; ATimeoutSec: Integer; AShow: Boolean);
    /// <summary>Neue Zeilen ALines des Laufs AId mit ihren Fundstellen AFindings.</summary>
    procedure Lines(AId: Integer; const ALines: TArray<string>; const AFindings: TAtlasTaskFindings);
    /// <summary>Der Lauf AId ist mit dem Ergebnis ARun beendet.</summary>
    procedure Finished(AId: Integer; const ARun: TAtlasTaskRun);
    /// <summary>Leert das Register.</summary>
    procedure Clear;
    /// <summary>Liest OnlyFindings.</summary>
    function GetOnlyFindings: Boolean;
    /// <summary>Setzt OnlyFindings.</summary>
    procedure SetOnlyFindings(AValue: Boolean);
    /// <summary>„nur Befunde“ (tasks.onlyFindings): je Lauf nur Kopfzeile und Fundstellen.</summary>
    property OnlyFindings: Boolean read GetOnlyFindings write SetOnlyFindings;
  end;

  /// <summary>Texte des Registers; setzt die Shell aus den Texten des Features.</summary>
  TAtlasTaskOutputTexts = record
    /// <summary>Name des Registers.</summary>
    Group: TFunc<string>;
    /// <summary>Kopfzeile eines laufenden Laufs aus Name und Befehlszeile.</summary>
    Running: TFunc<string, string, string>;
    /// <summary>Kopfzeile eines fertigen Laufs mit Zeitlimit in Sekunden.</summary>
    Header: TFunc<TAtlasTaskRun, Integer, string>;
    /// <summary>„… n weitere Zeilen“.</summary>
    MoreLines: TFunc<Integer, string>;
  end;

  /// <summary>Legt den Starter der Läufe an; AOutput bekommt Zeilen und Fundstellen, AOnEnded das Ende, AAlive
  /// sagt, ob der Läufer noch lebt.</summary>
  TAtlasTaskLauncherFactory = reference to function(const AOutput: IAtlasTaskOutput;
    const AOnEnded: TAtlasTaskRunEnded; const AAlive: TFunc<Boolean>): IAtlasTaskLauncher;

  /// <summary>Taste einer Aufgabe in der IDE belegen (Konflikte meldet die IDE-Seite); das Ergebnis gibt der
  /// Aufrufer frei und löst damit die Taste.</summary>
  TAtlasTaskBindKey = reference to function(const AId, AWhat: string; AKey: Word; const AAction: TProc): TObject;

  /// <summary>Palettenfenster mit ACommands und APrompt; APick bekommt die Kennung des gewählten Eintrags.</summary>
  TAtlasTaskShowPalette = reference to procedure(const ACommands: TArray<TAtlasCommand>; const APrompt: string;
    const APick: TProc<string>);

implementation

{ TAtlasTaskMatcher }

class function TAtlasTaskMatcher.Create(AKind: TAtlasTaskMatcherKind): TAtlasTaskMatcher;
begin
  Result := Default(TAtlasTaskMatcher);
  Result.Kind := AKind;
  Result.DefaultSeverity := TAtlasTaskSeverity.Error;
end;

{ TAtlasTaskDefinition }

function TAtlasTaskDefinition.BeforeBuildFor(AGlobal: TAtlasTaskBeforeBuild): TAtlasTaskBeforeBuild;
begin
  if HasBeforeBuild then
  begin
    Result := BeforeBuild;
  end
  else if Group = TAtlasTaskGroup.Check then
  begin
    Result := AGlobal;
  end
  else
  begin
    Result := TAtlasTaskBeforeBuild.Off;
  end;
end;

function TAtlasTaskDefinition.CommandLine: string;
var
  mArg: string;
begin
  Result := Command;
  for mArg in Args do
  begin
    if Pos(' ', mArg) > 0 then
    begin
      Result := Result + ' "' + mArg + '"';
    end
    else
    begin
      Result := Result + ' ' + mArg;
    end;
  end;
end;

{ TAtlasTaskCounts }

function TAtlasTaskCounts.Total: Integer;
begin
  Result := Errors + Warnings + Infos;
end;

{ TAtlasTaskRun }

function TAtlasTaskRun.Counts: TAtlasTaskCounts;
var
  mFinding: TAtlasTaskFinding;
begin
  Result := Default(TAtlasTaskCounts);
  for mFinding in Findings do
    case mFinding.Severity of
      TAtlasTaskSeverity.Error:
        Inc(Result.Errors);
      TAtlasTaskSeverity.Warning:
        Inc(Result.Warnings);
    else
      Inc(Result.Infos);
    end;
end;

function TAtlasTaskRun.ExitedCleanly: Boolean;
begin
  Result := (Outcome = TAtlasTaskOutcome.Finished) and (ExitCode = 0);
end;

function TAtlasTaskRun.Passed: Boolean;
begin
  Result := ExitedCleanly and (Counts.Errors = 0);
end;

end.
