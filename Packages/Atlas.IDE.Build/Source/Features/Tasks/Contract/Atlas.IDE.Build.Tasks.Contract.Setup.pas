/// <summary>Projektaufgaben einrichten, Teil ohne VCL und Open Tools API: Kandidat, Dateizugriff und Stand des
/// Dialogs.</summary>
/// <remarks>
/// Projektaufgaben einrichten (#2298), Teil ohne VCL und Open Tools API: der Vorschlag (Kandidat) und der
/// Dateizugriff, den der Kern braucht. Atlas.IDE.Build.Tasks.Internals.Setup.Candidates sucht die Kandidaten,
/// Atlas.IDE.Build.Tasks.Internals.Setup.Json fügt sie in die atlas.json ein, Atlas.IDE.Build.Tasks.Providers.Setup
/// verbindet beides. In den Tests ist der Dateizugriff eine Fälschung (TAtlasTaskSetupFiles).</remarks>
unit Atlas.IDE.Build.Tasks.Contract.Setup;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Tasks.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Woher der Vorschlag kommt: ein Skript im Projekt- bzw. Gruppenordner oder ein Schritt der CI.</summary>
  TAtlasTaskCandidateSource = (Script, Workflow);
  /// <summary>Hinweis zum Vorschlag: das Skript verlangt Parameter, die der Vorschlag nicht kennt, oder Argumente
  /// aus der CI ließen sich nicht übernehmen (Variablen der CI).</summary>
  TAtlasTaskCandidateHint = (None, MandatoryParameters, ArgumentsDropped);
  /// <summary>Warum nichts eingefügt wurde (#1458: Text erst in der UI).</summary>
  TAtlasTaskJsonError = (None, Syntax, NotAnObject, TasksNotAnArray);
{$SCOPEDENUMS OFF}

  /// <summary>Ein Vorschlag für eine Projektaufgabe.</summary>
  TAtlasTaskCandidate = record
    Name: string;
    Command: string;
    Args: TArray<string>;
    /// <summary>Arbeitsordner wie in der atlas.json: '' = Projektordner, sonst z. B. ${groupDir}.</summary>
    Cwd: string;
    Group: TAtlasTaskGroup;
    Matcher: TAtlasTaskMatcherKind;
    Source: TAtlasTaskCandidateSource;
    /// <summary>Fundort zur Anzeige: Ordner des Skripts mit / am Ende („Tools/“) bzw. Datei der CI.</summary>
    Location: string;
    Hint: TAtlasTaskCandidateHint;
    /// <summary>Die Aufgabe, die in die atlas.json kommt (Herkunft Projekt).</summary>
    function ToDefinition: TAtlasTaskDefinition;
    /// <summary>Befehlszeile zum Anzeigen („pwsh Tools/Check-Delphi12.ps1“).</summary>
    function CommandLine: string;
  end;

  TAtlasTaskCandidates = TArray<TAtlasTaskCandidate>;

  /// <summary>Namen der Dateien (ohne Pfad) in AFolder, die zur Maske AMask („*.ps1“) passen; leer, wenn der Ordner
  /// fehlt.</summary>
  TAtlasTaskSetupListFiles = reference to function(const AFolder, AMask: string): TArray<string>;
  /// <summary>Text der Datei AFileName; False, wenn sie fehlt oder nicht lesbar ist.</summary>
  TAtlasTaskSetupReadText = reference to function(const AFileName: string; out AText: string): Boolean;
  /// <summary>Text als AFileName schreiben, in der Kodierung der vorhandenen Datei (neu: UTF-8); False mit
  /// Grund.</summary>
  TAtlasTaskSetupWriteText = reference to function(const AFileName, AText: string; out AError: string): Boolean;

  /// <summary>Gibt es die Datei AFileName?</summary>
  TAtlasTaskSetupFileExists = reference to function(const AFileName: string): Boolean;

  /// <summary>Was der Kern vom Dateisystem braucht (IAtlasTaskSetupDisk liefert es, die Tests fälschen es).</summary>
  TAtlasTaskSetupFiles = record
    ListFiles: TAtlasTaskSetupListFiles;
    ReadText: TAtlasTaskSetupReadText;
    WriteText: TAtlasTaskSetupWriteText;
    FileExists: TAtlasTaskSetupFileExists;
  end;

  /// <summary>Dateizugriff der Einrichtung auf der Platte, je Vorgang eine Instanz: Eine Datei, die sie gelesen hat,
  /// behält beim Schreiben ihre Kodierung.</summary>
  IAtlasTaskSetupDisk = interface
    ['{5C0E8D37-2A94-4F6B-B1D5-73E60A9C4F18}']
    /// <summary>Zugriffe dieser Instanz. Sie halten die Instanz nicht fest: Der Aufrufer behält seine Referenz, bis er
    /// die Zugriffe nicht mehr braucht.</summary>
    function Files: TAtlasTaskSetupFiles;
  end;

  TAtlasTaskSetupTarget = record
    /// <summary>atlas.json, in die geschrieben wird.</summary>
    FileName: string;
    /// <summary>Gruppe (neben der .groupproj) oder Projekt (neben der .dproj).</summary>
    Origin: TAtlasTaskOrigin;
    /// <summary>Die .groupproj bzw. .dproj, neben der die atlas.json liegt.</summary>
    Beside: string;
  end;

  TAtlasTaskSetupTargets = TArray<TAtlasTaskSetupTarget>;

  /// <summary>Was Scan findet.</summary>
  TAtlasTaskSetupPlan = record
    Project: string;
    /// <summary>Ordner, in dem gesucht wurde.</summary>
    Root: string;
    /// <summary>Mögliche Ziele; das erste ist die Vorgabe.</summary>
    Targets: TAtlasTaskSetupTargets;
    Candidates: TAtlasTaskCandidates;
    /// <summary>Namen der Aufgaben, die das Projekt schon hat (alle Quellen).</summary>
    Existing: TArray<string>;
    /// <summary>Gibt es AName noch nicht (ohne Groß-/Kleinschreibung)?</summary>
    function IsNew(const AName: string): Boolean;
    /// <summary>Zahl der Kandidaten mit neuem Namen.</summary>
    function NewCount: Integer;
  end;

  /// <summary>Ergebnis von Apply.</summary>
  TAtlasTaskSetupResult = record
    Succeeded: Boolean;
    /// <summary>Namen der angelegten Aufgaben.</summary>
    Written: TArray<string>;
    /// <summary>Namen, die es schon gab.</summary>
    Skipped: TArray<string>;
    /// <summary>Die Datei, in die geschrieben werden sollte.</summary>
    FileName: string;
    /// <summary>Die Datei gibt es, ließ sich aber nicht lesen: nichts geändert.</summary>
    Unreadable: Boolean;
    JsonError: TAtlasTaskJsonError;
    JsonPosition: Integer;
    /// <summary>Grund, wenn das Schreiben scheiterte (JsonError = None, nicht Unreadable).</summary>
    FileError: string;
  end;

  /// <summary>Fundort mit Anzahl der Kandidaten („Tools/“, 15).</summary>
  TAtlasTaskLocation = record
    Name: string;
    Count: Integer;
  end;

  TAtlasTaskLocations = TArray<TAtlasTaskLocation>;

  /// <summary>Der Stand des Dialogs „Projektaufgaben einrichten“ (Atlas.IDE.Build.Tasks.Internals.Setup.Model): Der
  /// Dialog (Hosting) zeigt ihn an und gibt die Eingaben hierher zurück; welche Kandidaten angehakt sind, ergibt sich
  /// hier. Gezählt wird ab 0.</summary>
  IAtlasTaskSetupModel = interface
    ['{4B7AA242-341E-4824-B332-371B70CBE8A4}']
    /// <summary>Zahl der Kandidaten.</summary>
    function Count: Integer;
    /// <summary>Der Kandidat mit den im Dialog geänderten Werten.</summary>
    function Candidate(AIndex: Integer): TAtlasTaskCandidate;
    /// <summary>Gibt es den Namen noch nicht (sonst ist der Kandidat nicht wählbar)?</summary>
    function IsNew(AIndex: Integer): Boolean;
    /// <summary>Ist der Kandidat AIndex angehakt?</summary>
    function Checked(AIndex: Integer): Boolean;
    /// <summary>Haken setzen; bei einem vorhandenen Namen wirkungslos.</summary>
    procedure SetChecked(AIndex: Integer; AValue: Boolean);
    /// <summary>Setzt die Gruppe des Kandidaten AIndex auf AGroup.</summary>
    procedure SetGroup(AIndex: Integer; AGroup: TAtlasTaskGroup);
    /// <summary>Setzt das Muster der Befunde des Kandidaten AIndex auf AKind.</summary>
    procedure SetMatcher(AIndex: Integer; AKind: TAtlasTaskMatcherKind);
    /// <summary>Angehakte Kandidaten mit neuem Namen.</summary>
    function Selected: TAtlasTaskCandidates;
    /// <summary>Zahl der angehakten Kandidaten mit neuem Namen.</summary>
    function SelectedCount: Integer;
    /// <summary>Gibt es eine angehakte Aufgabe der Gruppe check (nur dann wirkt „vor dem Build: warn“)?</summary>
    function HasSelectedCheck: Boolean;
    /// <summary>Anlegen ist möglich: mindestens eine Aufgabe gewählt.</summary>
    function CanApply: Boolean;
    /// <summary>JSON der gewählten Aufgaben.</summary>
    function Preview: string;
    /// <summary>Lesezugriff auf Target.</summary>
    function GetTarget: Integer;
    /// <summary>Schreibzugriff auf Target.</summary>
    procedure SetTarget(AValue: Integer);
    /// <summary>Lesezugriff auf BeforeBuildWarn.</summary>
    function GetBeforeBuildWarn: Boolean;
    /// <summary>Schreibzugriff auf BeforeBuildWarn.</summary>
    procedure SetBeforeBuildWarn(AValue: Boolean);
    /// <summary>Index des Ziels (TAtlasTaskSetupPlan.Targets); 0 = Vorgabe.</summary>
    property Target: Integer read GetTarget write SetTarget;
    /// <summary>„vor dem Build: warn“ für die gewählten Prüfungen.</summary>
    property BeforeBuildWarn: Boolean read GetBeforeBuildWarn write SetBeforeBuildWarn;
  end;

  /// <summary>Einrichtung der Projektaufgaben: Kandidaten suchen, anbieten und in die atlas.json schreiben.</summary>
  IAtlasTaskSetup = interface
    ['{7B9E2C46-3F15-4D8A-9C60-E2A71D5F8B34}']
    /// <summary>Kandidaten für AProject (.dproj) in der Gruppe AGroupFile (.groupproj; '' ohne); AExisting sind
    /// die Namen der vorhandenen Aufgaben.</summary>
    function Scan(const AProject, AGroupFile: string; const AExisting: TArray<string>;
      const AFiles: TAtlasTaskSetupFiles): TAtlasTaskSetupPlan;
    /// <summary>Gibt es Kandidaten und noch keine einzige Aufgabe?</summary>
    function Offered(const APlan: TAtlasTaskSetupPlan): Boolean;
    /// <summary>Die gewählten ASelected in das Ziel ATarget (Index in APlan.Targets) schreiben.</summary>
    function Apply(const APlan: TAtlasTaskSetupPlan; ATarget: Integer; const ASelected: TAtlasTaskCandidates;
      ABeforeBuildWarn: Boolean; const AFiles: TAtlasTaskSetupFiles): TAtlasTaskSetupResult;
    /// <summary>Fundorte von ACandidates mit Anzahl, in der Reihenfolge ihres ersten Auftretens.</summary>
    function Locations(const ACandidates: TAtlasTaskCandidates): TAtlasTaskLocations;
    /// <summary>Stand des Dialogs für APlan; vorab angehakt sind die neuen Prüfungen, Tests und Builds ohne
    /// Pflichtparameter.</summary>
    function NewModel(const APlan: TAtlasTaskSetupPlan): IAtlasTaskSetupModel;
    /// <summary>Name der Gruppe AGroup in der atlas.json („check“).</summary>
    function GroupName(AGroup: TAtlasTaskGroup): string;
    /// <summary>Name des Musters AKind in der atlas.json („pwsh“).</summary>
    function MatcherName(AKind: TAtlasTaskMatcherKind): string;
  end;

  /// <summary>Was IAtlasTaskSetupOffer von außen braucht.</summary>
  TAtlasTaskSetupOfferHost = record
    /// <summary>Sucht für ein Projekt (.dproj) nach Vorschlägen; liest dazu Ordner und Dateien.</summary>
    Compute: TFunc<string, Boolean>;
    /// <summary>Millisekunden seit dem Start des Systems.</summary>
    Clock: TFunc<UInt64>;
  end;

  /// <summary>Gemerkte Antwort je Projekt auf die Frage, ob die Einrichtung angeboten wird. Nur im Hauptthread.
  /// </summary>
  IAtlasTaskSetupOffer = interface
    ['{D8216F4A-90B3-4E7C-8A5D-1C4F72E9B036}']
    /// <summary>Antwort für AProject: die gemerkte, solange sie gilt, sonst eine neue aus Compute.</summary>
    function Offered(const AProject: string): Boolean;
    /// <summary>Verwirft alle gemerkten Antworten.</summary>
    procedure Forget;
  end;

  /// <summary>Text zu einer Zahl (Aufschrift des Knopfs zum Anlegen).</summary>
  TAtlasTaskSetupCountText = reference to function(ACount: Integer): string;
  /// <summary>Name einer Gruppe in der atlas.json.</summary>
  TAtlasTaskSetupGroupText = reference to function(AGroup: TAtlasTaskGroup): string;
  /// <summary>Name eines Musters in der atlas.json.</summary>
  TAtlasTaskSetupMatcherText = reference to function(AKind: TAtlasTaskMatcherKind): string;
  /// <summary>Hinweis zu einem Vorschlag; AIsNew = der Name ist noch frei.</summary>
  TAtlasTaskSetupNoteText = reference to function(const ACandidate: TAtlasTaskCandidate; AIsNew: Boolean): string;

  /// <summary>Texte des Dialogs, in der Sprache der IDE (Atlas.IDE.Build.Tasks.Hosting.SetupTexts).
  /// </summary>
  TAtlasTaskSetupDialogTexts = record
    ColumnCommand: string;
    ColumnGroup: string;
    ColumnMatcher: string;
    ColumnNote: string;
    GroupLabel: string;
    MatcherLabel: string;
    TargetLabel: string;
    BeforeBuildWarn: string;
    /// <summary>Hinweis am ausgegrauten Haken „vor dem Build: warn“.</summary>
    NoGroupCheck: string;
    PreviewShow: string;
    PreviewHide: string;
    Cancel: string;
    /// <summary>Beschriftungen der möglichen Ziele, in der Reihenfolge von IAtlasTaskSetupModel.Target.</summary>
    TargetCaptions: TArray<string>;
    /// <summary>Aufschrift des Knopfs zum Anlegen („4 Aufgaben anlegen“) für die Zahl der gewählten Aufgaben.</summary>
    CreateCaption: TAtlasTaskSetupCountText;
    /// <summary>Name der Gruppe in der atlas.json („check“).</summary>
    GroupName: TAtlasTaskSetupGroupText;
    /// <summary>Name des Musters in der atlas.json („pwsh“).</summary>
    MatcherName: TAtlasTaskSetupMatcherText;
    /// <summary>Hinweis zu einem Vorschlag („gibt es schon“, „braucht Parameter“); '' ohne.</summary>
    Note: TAtlasTaskSetupNoteText;
  end;

implementation

uses
  System.StrUtils;

{ TAtlasTaskCandidate }

function TAtlasTaskCandidate.ToDefinition: TAtlasTaskDefinition;
begin
  Result := Default(TAtlasTaskDefinition);
  Result.Name := Name;
  Result.Command := Command;
  Result.Args := Args;
  Result.Cwd := Cwd;
  Result.Group := Group;
  Result.Matcher := TAtlasTaskMatcher.Create(Matcher);
  Result.Origin := TAtlasTaskOrigin.Project;
end;

function TAtlasTaskCandidate.CommandLine: string;
begin
  Result := ToDefinition.CommandLine;
end;

{ TAtlasTaskSetupPlan }

function TAtlasTaskSetupPlan.IsNew(const AName: string): Boolean;
begin
  Result := not MatchText(AName, Existing);
end;

function TAtlasTaskSetupPlan.NewCount: Integer;
var
  mCandidate: TAtlasTaskCandidate;
begin
  Result := 0;
  for mCandidate in Candidates do
  begin
    if IsNew(mCandidate.Name) then
    begin
      Inc(Result);
    end;
  end;
end;

end.
