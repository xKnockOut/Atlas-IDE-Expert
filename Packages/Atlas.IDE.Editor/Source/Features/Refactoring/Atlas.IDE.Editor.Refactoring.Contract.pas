/// <summary>Vertrag der Refactorings im Editor: was die Abläufe von Fenstern, Projekten und Editor brauchen.</summary>
/// <remarks>
/// Vertrag der Refactorings im Editor (#3093): Was die Abläufe (Internals) von Fenstern, Projekten und Editor
/// brauchen, steht hier als Interface; die Umsetzungen mit VCL und Open Tools API liegen im Hosting des Features.
/// Gebündelt mit den Diensten von Base in TAtlasRefactoringServices; die Composition setzt sie über
/// IAtlasRefactoringServiceAccess. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Contract;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Editor.Refactoring.Contract.Signature,
  Atlas.IDE.Editor.Refactoring.Contract.Extraction;

type
  {$SCOPEDENUMS ON}
  /// <summary>Antwort auf verbleibende Verwendungen beim sicheren Löschen.</summary>
  TAtlasUsageChoice = (Cancel, Show, Force);
  {$SCOPEDENUMS OFF}

  /// <summary>Rückfrage bei verbleibenden Verwendungen: Titel, Text und die Beschriftungen der drei Knöpfe.
  /// </summary>
  TAtlasUsageQuestion = record
    Caption: string;
    Text: string;
    ShowLabel: string;
    ForceLabel: string;
    CancelLabel: string;
  end;

  /// <summary>Stelle für Ergebnisfenster und Vorschau; Zeile und Spalte 0-basiert.</summary>
  TAtlasRefactoringEntry = record
    FileName: string;
    Line: Integer;
    Character: Integer;
    Text: string;
    /// <summary>Stelle in AFileName an ALine/ACharacter mit dem Text AText.</summary>
    class function Create(const AFileName: string; ALine, ACharacter: Integer; const AText: string):
      TAtlasRefactoringEntry; static;
  end;

  /// <summary>Fenster der Refactorings; modal.</summary>
  IAtlasRefactoringDialogs = interface
    ['{15F615F5-6D48-4413-98BE-9EEE8089E404}']
    /// <summary>Fragt nach einem Text (Vorgabe AValue); False bei Abbrechen.</summary>
    function AskText(const ATitle, APrompt: string; var AValue: string): Boolean;
    /// <summary>Rückfrage mit Ja und Nein; True bei Ja.</summary>
    function Confirm(const AText: string): Boolean;
    /// <summary>Hinweis mit OK.</summary>
    procedure Inform(const AText: string);
    /// <summary>Abbrechen, Anzeigen oder Trotzdem.</summary>
    function ChooseOnUsages(const AQuestion: TAtlasUsageQuestion): TAtlasUsageChoice;
    /// <summary>Dialog „Signatur ändern“; True, wenn der Benutzer „Vorschau …“ wählt.</summary>
    function ChangeSignature(const AModel: IAtlasSignatureModel): Boolean;
    /// <summary>Dialog „Mitglieder herauslösen“ mit Titel ATitle; True, wenn der Benutzer „Vorschau …“ wählt.
    /// </summary>
    function ExtractMembers(const AModel: IAtlasClassExtractionModel; const ATitle: string): Boolean;
    /// <summary>Teile einer Code-Aktion wählen (alle vorgewählt); False bei Abbrechen.</summary>
    function ChooseActions(const ATitle, AHint: string; const ATitles: TArray<string>;
      out AChosen: TArray<Boolean>): Boolean;
  end;

  /// <summary>Projekte der offenen Gruppe in der IDE. Projekte heißen nach ihrer Projektdatei, Konfigurationen nach
  /// ihrem Namen ('' = Basis).</summary>
  IAtlasRefactoringProjects = interface
    ['{7C907A2E-C858-48E1-BA09-B15B856FC8F0}']
    /// <summary>Projektdatei des Projekts der Gruppe, zu dem AFileName gehört; '' ohne.</summary>
    function ProjectOf(const AFileName: string): string;
    /// <summary>Gehört AProject zur offenen Gruppe?</summary>
    function HasProject(const AProject: string): Boolean;
    /// <summary>Hat AProject die Konfiguration AConfiguration?</summary>
    function HasConfiguration(const AProject, AConfiguration: string): Boolean;
    /// <summary>Wert der Option AName; AInherited: mit dem Geerbten.</summary>
    function OptionValue(const AProject, AConfiguration, AName: string; AInherited: Boolean): string;
    /// <summary>Setzt die Option und markiert das Projekt als geändert; wirft, wenn die IDE ablehnt.</summary>
    procedure SetOption(const AProject, AConfiguration, AName, AValue: string);
    /// <summary>Gehört AFileName zum Projekt AProject?</summary>
    function ContainsFile(const AProject, AFileName: string): Boolean;
    /// <summary>Nimmt AFileName ins Projekt auf; wirft, wenn die IDE ablehnt.</summary>
    procedure AddFile(const AProject, AFileName: string);
  end;

  /// <summary>Aktive Ansicht des Editors, wenn sie eine Pascal-Datei zeigt, und der Sprung zu einer Stelle.</summary>
  IAtlasRefactoringEditor = interface
    ['{DE07F04C-E464-4A74-AE22-BCD75EDAFCC9}']
    /// <summary>Datei und Text der aktiven Pascal-Ansicht; False ohne.</summary>
    function ActiveText(out AFileName, AText: string): Boolean;
    /// <summary>Letzten Schritt im Puffer zurücknehmen; False, wenn nichts geschah.</summary>
    function Undo: Boolean;
    /// <summary>Zurückgenommenen Schritt im Puffer wiederholen.</summary>
    procedure Redo;
    /// <summary>Text des Puffers der aktiven Ansicht; '' ohne.</summary>
    function BufferText: string;
    /// <summary>Ersetzt im Puffer (Stand AText) ALength Zeichen ab AStart (0-basiert) durch ANewText.</summary>
    procedure Replace(const AText: string; AStart, ALength: Integer; const ANewText: string);
    /// <summary>Zeile der Schreibmarke (0-basiert); -1 ohne Ansicht.</summary>
    function CaretLine: Integer;
    /// <summary>Schreibmarke in die Zeile ALine (0-basiert), Ansicht dorthin und neu zeichnen.</summary>
    procedure MoveCaret(ALine: Integer);
    /// <summary>Aktive Ansicht neu zeichnen.</summary>
    procedure Paint;
    /// <summary>Zeigt AFileName (öffnet die Datei bei Bedarf) und setzt die Schreibmarke auf ALine/ACharacter
    /// (0-basiert).</summary>
    procedure GoToLocation(const AFileName: string; ALine, ACharacter: Integer);
  end;

  /// <summary>Zeitgeber, der nach einer Pause einmal tickt.</summary>
  IAtlasRefactoringTimer = interface
    ['{2E61EF4E-70FB-4190-B635-C06650CACEC7}']
    /// <summary>Pause neu beginnen.</summary>
    procedure Restart;
    /// <summary>Zeitgeber anhalten.</summary>
    procedure Halt;
  end;

  /// <summary>Neuer Zeitgeber mit der Pause AIntervalMs, der danach ATick ruft.</summary>
  TAtlasRefactoringTimerFactory = reference to function(AIntervalMs: Integer; const ATick: TProc):
    IAtlasRefactoringTimer;
  /// <summary>Einträge im Ergebnisfenster unter dem Titel ATitle.</summary>
  TAtlasRefactoringShowResults = reference to procedure(const ATitle: string;
    const AEntries: TArray<TAtlasRefactoringEntry>);
  /// <summary>Vorschau wie beim Umbenennen mit Einträgen statt Änderungen; True, wenn der Benutzer mit AApply
  /// übernimmt.</summary>
  TAtlasRefactoringPreview = reference to function(const ATitle, AHint, AApply: string;
    const AEntries: TArray<TAtlasRefactoringEntry>): Boolean;

  /// <summary>Alles, was die Abläufe von außen brauchen. Felder ohne Wert: Dienst fehlt.</summary>
  TAtlasRefactoringServices = record
    CodeEdits: IAtlasCodeEdits;
    Dialogs: IAtlasRefactoringDialogs;
    Projects: IAtlasRefactoringProjects;
    Editor: IAtlasRefactoringEditor;
    NewTimer: TAtlasRefactoringTimerFactory;
    ShowResults: TAtlasRefactoringShowResults;
    Preview: TAtlasRefactoringPreview;
    /// <summary>Meldungsansicht zeigen (#3433).</summary>
    ShowMessages: TProc;
  end;

  /// <summary>Weg, auf dem die Composition den Abläufen ihre Dienste gibt.</summary>
  IAtlasRefactoringServiceAccess = interface
    ['{5B0C2E3D-7A41-4F58-9C6E-1D83A7F2B946}']
    /// <summary>Dienste setzen (beim Start); Default nimmt sie beim Abmelden zurück.</summary>
    procedure Use(const AServices: TAtlasRefactoringServices);
  end;

implementation

{ TAtlasRefactoringEntry }

class function TAtlasRefactoringEntry.Create(const AFileName: string; ALine, ACharacter: Integer;
  const AText: string): TAtlasRefactoringEntry;
begin
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.Character := ACharacter;
  Result.Text := AText;
end;

end.
