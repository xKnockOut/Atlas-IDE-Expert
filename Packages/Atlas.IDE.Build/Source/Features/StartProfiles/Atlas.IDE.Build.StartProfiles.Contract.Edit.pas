/// <summary>Stand und Texte des Dialogs „Startprofile bearbeiten“ ohne VCL und Open Tools API.</summary>
/// <remarks>
/// Startprofile bearbeiten (#2300), Teil ohne VCL und Open Tools API: der Stand des Dialogs und die Texte, die er
/// braucht. Atlas.IDE.Build.StartProfiles.Internals.Edit.Model führt den Stand,
/// Atlas.IDE.Build.StartProfiles.Internals.Edit.Texts liefert die Texte,
/// Atlas.IDE.Build.StartProfiles.Hosting.EditDialog zeigt ihn an (Hosting kennt nur Contract). Gezählt wird ab 0; die
/// Zeilen stehen in der Reihenfolge der Auswahl: erst die gemeinsamen Profile aus der .atlas (nur lesbar), dann die
/// persönlichen.</remarks>
unit Atlas.IDE.Build.StartProfiles.Contract.Edit;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Ein Feld eines Profils.</summary>
  TAtlasStartEditField = (Name, Parameters, WorkingDir, Host, Environment, Before, After, LogFiles);

  /// <summary>Was ein Profil unspeicherbar macht.</summary>
  TAtlasStartEditProblem = (
    /// <summary>Nichts.</summary>
    None,
    /// <summary>Der Name ist leer.</summary>
    EmptyName,
    /// <summary>Ein anderes Profil heißt gleich (ohne Groß-/Kleinschreibung).</summary>
    DuplicateName,
    /// <summary>Ein Eintrag der Umgebung hat nicht die Form NAME=Wert.</summary>
    BadEnvironment);

  /// <summary>Wie der Dialog endete.</summary>
  TAtlasStartEditOutcome = (
    /// <summary>Abgebrochen: nichts wird gespeichert.</summary>
    Cancelled,
    /// <summary>Gespeichert: der Aufrufer übernimmt die persönlichen Profile aus dem Stand.</summary>
    Saved,
    /// <summary>Der Aufrufer soll die Projektdatei .atlas öffnen (der Stand war unverändert).</summary>
    OpenTeamFile);
{$SCOPEDENUMS OFF}

  /// <summary>Eine Zeile des Dialogs.</summary>
  TAtlasStartEditRow = record
    Name: string;
    Parameters: string;
    WorkingDir: string;
    Host: string;
    /// <summary>„NAME=Wert;NAME=Wert“ wie in der .dproj, ohne den Verweis auf die geerbten Variablen.</summary>
    Environment: string;
    /// <summary>Name der Aufgabe vor dem Start; '' = keine.</summary>
    Before: string;
    /// <summary>Name der Aufgabe nach dem Ende; '' = keine.</summary>
    After: string;
    /// <summary>Logdateien, die das Ereignisprotokoll mitliest (#4002), mit „;“ getrennt.</summary>
    LogFiles: string;
    /// <summary>Gemeinsames Profil aus der .atlas: nur lesbar.</summary>
    Team: Boolean;
    /// <summary>Die Aufgabe Before gibt es im Projekt nicht.</summary>
    BeforeMissing: Boolean;
    /// <summary>Die Aufgabe After gibt es im Projekt nicht.</summary>
    AfterMissing: Boolean;
    Problem: TAtlasStartEditProblem;
  end;

  /// <summary>Der Stand des Dialogs „Startprofile bearbeiten“: Der Dialog zeigt ihn an und gibt die Eingaben hierher
  /// zurück; was gespeichert werden darf und wie die Zeilen heißen, ergibt sich im Modell.</summary>
  IAtlasStartEditModel = interface
    ['{7D0A5C52-3B8E-4A1F-9C64-2E6F1B83D5A7}']
    /// <summary>Zahl der Zeilen (erst die gemeinsamen, dann die persönlichen Profile).</summary>
    function Count: Integer;
    /// <summary>Zeile AIndex mit Name, Feldern, Quelle und Mangel.</summary>
    function Row(AIndex: Integer): TAtlasStartEditRow;
    /// <summary>Namen der Projektaufgaben, die als before und after wählbar sind.</summary>
    function Tasks: TArray<string>;
    /// <summary>Feld einer persönlichen Zeile setzen; bei einer gemeinsamen wirkungslos.</summary>
    procedure SetField(AIndex: Integer; AField: TAtlasStartEditField; const AValue: string);
    /// <summary>Neues persönliches Profil mit eindeutigem Namen; sein Index.</summary>
    function AddNew: Integer;
    /// <summary>Kopie der Zeile AIndex als persönliches Profil mit eindeutigem Namen; sein Index.</summary>
    function Duplicate(AIndex: Integer): Integer;
    /// <summary>Persönliche Zeile entfernen (eine gemeinsame bleibt); Index der Zeile, die danach gewählt sein
    /// soll, -1 ohne Zeilen.</summary>
    function Remove(AIndex: Integer): Integer;
    /// <summary>Ersten Mangel über alle Zeilen; None, wenn gespeichert werden darf.</summary>
    function Problem: TAtlasStartEditProblem;
    /// <summary>Zeile des ersten Mangels; -1 ohne.</summary>
    function ProblemRow: Integer;
    /// <summary>Hat der Dialog persönliche Profile angelegt, geändert oder entfernt?</summary>
    function Changed: Boolean;
  end;

  /// <summary>Texte des Dialogs (Hosting kennt nur Contract): Atlas.IDE.Build.StartProfiles.Internals.Edit.Texts füllt
  /// sie in der Sprache von Base.</summary>
  TAtlasStartEditDialogTexts = record
    Title: string;
    /// <summary>Kopfzeile; %s = Name der Projektdatei.</summary>
    Header: string;
    ColumnName: string;
    ColumnSource: string;
    ColumnBefore: string;
    ColumnAfter: string;
    SourceTeam: string;
    SourcePersonal: string;
    /// <summary>Anzeige in einer Spalte ohne Wert.</summary>
    Empty: string;
    ButtonNew: string;
    ButtonCopy: string;
    ButtonDelete: string;
    ButtonOpenTeam: string;
    /// <summary>Hinweis am Knopf, solange der Stand geändert ist.</summary>
    OpenTeamBlocked: string;
    LabelName: string;
    LabelParameters: string;
    LabelWorkingDir: string;
    LabelHost: string;
    LabelEnvironment: string;
    LabelBefore: string;
    LabelAfter: string;
    /// <summary>Beschriftung des Felds „Logdateien“.</summary>
    LabelLogFiles: string;
    /// <summary>Hinweis im leeren Feld der Logdateien.</summary>
    HintLogFiles: string;
    /// <summary>Eintrag „keine Aufgabe“ der Auswahllisten.</summary>
    NoTask: string;
    /// <summary>Eintrag einer Aufgabe, die es im Projekt nicht gibt; %s = Name.</summary>
    MissingEntry: string;
    NoteTeam: string;
    /// <summary>%s = Name der fehlenden Aufgabe.</summary>
    NoteBeforeMissing: string;
    NoteAfterMissing: string;
    ProblemEmptyName: string;
    /// <summary>%s = Name.</summary>
    ProblemDuplicateName: string;
    ProblemBadEnvironment: string;
    Keys: string;
    Save: string;
    Cancel: string;
  end;

implementation

end.
