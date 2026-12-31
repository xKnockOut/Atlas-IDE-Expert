/// <summary>Projektaufgaben einrichten, Teil ohne VCL und Open Tools API: Kandidat, Dateizugriff und Stand des
/// Dialogs.</summary>
/// <remarks>
/// Projektaufgaben einrichten (#2298), Teil ohne VCL und Open Tools API: der Vorschlag (Kandidat) und der
/// Dateizugriff, den der Kern braucht. Atlas.IDE.Build.Tasks.Setup.Candidates sucht die Kandidaten,
/// Atlas.IDE.Build.Tasks.Internals.Setup.Json fügt sie in die atlas.json ein, Atlas.IDE.Build.Tasks.Setup.Flow
/// verbindet beides. In den Tests ist der Dateizugriff eine Fälschung (TAtlasTaskSetupFiles).</remarks>
unit Atlas.IDE.Build.Tasks.Setup.Contract;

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

  /// <summary>Was der Kern vom Dateisystem braucht (die Shell setzt es, die Tests fälschen es).</summary>
  TAtlasTaskSetupFiles = record
    ListFiles: TAtlasTaskSetupListFiles;
    ReadText: TAtlasTaskSetupReadText;
    WriteText: TAtlasTaskSetupWriteText;
    FileExists: TAtlasTaskSetupFileExists;
  end;

  /// <summary>Der Stand des Dialogs „Projektaufgaben einrichten“ (Atlas.IDE.Build.Tasks.Setup.Model): Der Dialog
  /// (Hosting) zeigt ihn an und gibt die Eingaben hierher zurück; welche Kandidaten angehakt sind, ergibt sich hier.
  /// Gezählt wird ab 0.</summary>
  IAtlasTaskSetupModel = interface
    /// <summary>Zahl der Kandidaten.</summary>
    ['{4B7AA242-341E-4824-B332-371B70CBE8A4}']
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
    /// <summary>Index des Ziels (Atlas.IDE.Build.Tasks.Setup.Flow: TAtlasTaskSetupPlan.Targets); 0 = Vorgabe.</summary>
    property Target: Integer read GetTarget write SetTarget;
    /// <summary>„vor dem Build: warn“ für die gewählten Prüfungen.</summary>
    property BeforeBuildWarn: Boolean read GetBeforeBuildWarn write SetBeforeBuildWarn;
  end;

  /// <summary>Text zu einer Zahl (Aufschrift des Knopfs zum Anlegen).</summary>
  TAtlasTaskSetupCountText = reference to function(ACount: Integer): string;
  /// <summary>Name einer Gruppe in der atlas.json.</summary>
  TAtlasTaskSetupGroupText = reference to function(AGroup: TAtlasTaskGroup): string;
  /// <summary>Name eines Musters in der atlas.json.</summary>
  TAtlasTaskSetupMatcherText = reference to function(AKind: TAtlasTaskMatcherKind): string;
  /// <summary>Hinweis zu einem Vorschlag; AIsNew = der Name ist noch frei.</summary>
  TAtlasTaskSetupNoteText = reference to function(const ACandidate: TAtlasTaskCandidate; AIsNew: Boolean): string;

  /// <summary>Texte des Dialogs, in der Sprache der IDE (die Shell füllt sie aus Atlas.IDE.Build.Tasks.Setup.Texts).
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

end.
