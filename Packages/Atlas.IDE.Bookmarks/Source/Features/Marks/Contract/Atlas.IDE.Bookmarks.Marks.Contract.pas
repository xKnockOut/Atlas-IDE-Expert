/// <summary>Vertrag des Features Marks zwischen Logik, Oberfläche und Shell: Datentypen, Dienste von Base und
/// Schnittstellen.</summary>
/// <remarks>
/// Vertrag des Features Marks (Notizen #545, benannte #622 und schnelle Lesezeichen #1104) zwischen der Logik
/// (Internals), der Oberfläche (Hosting) und der Shell:
/// - gemeinsame Datentypen: Kennungen der Texte, Art eines Lesezeichens, Wahl im Notizdialog, IDE-Lesezeichen,
///   Ansichten eines Lesezeichens bzw. einer Notiz für Fenster, Rinne und Spalte, Einträge der Palette;
/// - TAtlasMarksBase: Dienste von Base, die die Shell zusammenstellt;
/// - IAtlasMarksIde: was die Logik von der IDE braucht (Hosting erfüllt es), auch Leiste und Eingaben der
///   Code-Rundgänge (#2551);
/// - IAtlasMarksAccess: was die Oberfläche von der Logik braucht (Internals.Access erfüllt es).
/// Nur Typen, kein Ablauf.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Contract;

interface

uses
  System.SysUtils,
  System.Types,
  Atlas.IDE.Base.Foundation.IssueHandoff,
  Atlas.Plugin.ActivityBar.Contract,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Status.Contract;

const
  /// <summary>Höchste Nummer eines schnellen Lesezeichens (1–9).</summary>
  cMaxBookmarkNumber = 9;

type
  {$SCOPEDENUMS ON}
  /// <summary>Benanntes Lesezeichen (#622) oder schnelles (#1104, nummeriert oder nicht).</summary>
  TAtlasBookmarkKind = (Named, Quick);
  /// <summary>Ergebnis des Notizdialogs.</summary>
  TAtlasNoteChoice = (Cancel, Save, Delete);
  /// <summary>Erinnerung einer Notiz (#2553): keine, an einem Tag, wenn ein Issue geschlossen ist, wenn ein Branch
  /// gemergt ist.</summary>
  TAtlasNoteRemindKind = (None, Date, Issue, Merged);
  /// <summary>Stand einer Bedingung: Missing = das zuständige Modul läuft nicht, Unknown = noch nicht bekannt
  /// (Abfrage läuft, kein Netz, Branch nicht gefunden), Waiting = noch nicht eingetreten, Met = eingetreten.
  /// </summary>
  TAtlasNoteCheck = (Missing, Unknown, Waiting, Met);
  /// <summary>Knöpfe der Leiste eines Code-Rundgangs (#2551).</summary>
  TAtlasTourButton = (Previous, Next, Earlier, Edit, Remove, Close);
  {$SCOPEDENUMS OFF}

  /// <summary>Erinnerung einer Notiz (#2553), so wie sie in der Notizdatei steht.</summary>
  TAtlasNoteRemind = record
    Kind: TAtlasNoteRemindKind;
    /// <summary>Date: Tag als "2026-12-24"; Issue: Kennung wie im Tracker ("#1234", "ATL-12"); Merged: Name des
    /// Branches.</summary>
    Value: string;
    /// <summary>„Später erinnern“: vorher keine Meldung (UTC); 0 ohne.</summary>
    NotBefore: TDateTime;
  end;

  /// <summary>Ein- und Ausgabe des Notizdialogs.</summary>
  TAtlasNoteAsk = record
    /// <summary>Text der Notiz; nach „Speichern“ der neue.</summary>
    Text: string;
    /// <summary>Erinnerung (#2553); nach „Speichern“ die eingegebene.</summary>
    Remind: TAtlasNoteRemind;
    /// <summary>Zeile „Erinnern“ zeigen (notes.reminders).</summary>
    WithRemind: Boolean;
    /// <summary>Stand der Erinnerung („Fällig: …“, „Wartet: … Tracker läuft nicht“); '' ohne.</summary>
    State: string;
    /// <summary>Die Notiz gibt es schon: „Löschen“ anbieten.</summary>
    Existing: Boolean;
  end;

  /// <summary>Stand einer Bedingung mit Grund für den Dialog ("" ohne).</summary>
  TAtlasNoteCheckResult = record
    Check: TAtlasNoteCheck;
    Reason: string;
    /// <summary>Ergebnis mit Stand ACheck und Grund AReason.</summary>
    class function Make(ACheck: TAtlasNoteCheck; const AReason: string): TAtlasNoteCheckResult; static;
  end;

  /// <summary>Zustand des Issues AKey im Tracker von AProject; Missing ohne Tracker-Modul.</summary>
  TAtlasNoteIssueCheck = reference to function(const AProject, AKey: string): TAtlasNoteCheckResult;
  /// <summary>Ist ABranch im Hauptbranch der Arbeitskopie von AProject enthalten? Fragt im Hintergrund und ruft
  /// ADone im Hauptthread; False (ohne ADone), wenn das Modul Versionsverwaltung nicht läuft.</summary>
  TAtlasNoteBranchCheck = reference to function(const AProject, ABranch: string;
    const ADone: TProc<TAtlasNoteCheckResult>): Boolean;

  /// <summary>Gesetztes IDE-Lesezeichen: Nummer 1–9 und Zeile (0-basiert).</summary>
  TAtlasIdeBookmarkPos = record
    Number: Integer;
    Line: Integer;
    /// <summary>Position mit Nummer ANumber (1–9) und Zeile ALine (0-basiert).</summary>
    class function Create(ANumber, ALine: Integer): TAtlasIdeBookmarkPos; static;
  end;

  /// <summary>Lesezeichen, wie Fenster, Rinne, Spalte und Übersichtsleiste es zeigen.</summary>
  TAtlasBookmarkView = record
    Id: string;
    /// <summary>Eigener Name; '' bei schnellen Lesezeichen ohne Namen.</summary>
    Name: string;
    /// <summary>Name, ohne Namen die Methode (ohne Klasse), sonst der Dateiname.</summary>
    DisplayName: string;
    Kind: TAtlasBookmarkKind;
    /// <summary>1–9; 0 = ohne Nummer.</summary>
    Number: Integer;
    FileName: string;
    Method: string;
    /// <summary>Zeile (0-basiert).</summary>
    Line: Integer;
    /// <summary>Zeilentext des Ankers (normalisiert).</summary>
    Preview: string;
    /// <summary>Ort mit gekürztem Pfad (#3337): „$(BDS)\…\vcl\Vcl.Controls.pas:12 › TWinControl.CreateWnd“.</summary>
    Location: string;
    /// <summary>Spalte „Datei“: Dateiname, bei gleichnamigen Dateien der Liste mit dem unterscheidenden Ordner davor.
    /// </summary>
    FileLabel: string;
    Lost: Boolean;
    /// <summary>Grund für „nicht gefunden“ („Variable $(X) unbekannt“); '' ohne bekannten Grund.</summary>
    LostReason: string;
    /// <summary>Kennung der Gruppe (#2557); '' ohne Gruppe.</summary>
    Group: string;
    /// <summary>Name der Gruppe; '' ohne Gruppe.</summary>
    GroupName: string;
    /// <summary>In der Gruppe abgehakt.</summary>
    Done: Boolean;
    /// <summary>Lesezeichen der Gruppe insgesamt bzw. davon abgehakt (Kopf im Fenster); 0 ohne Gruppe.</summary>
    GroupTotal: Integer;
    GroupDone: Integer;
  end;

  /// <summary>Notiz, wie Rinne und Tooltip sie zeigen.</summary>
  TAtlasNoteView = record
    Id: string;
    FileName: string;
    Text: string;
    /// <summary>Zeilentext des Ankers (normalisiert).</summary>
    AnchorText: string;
    /// <summary>Zeile (0-basiert).</summary>
    Line: Integer;
    Created: TDateTime;
    Changed: TDateTime;
    /// <summary>Die Erinnerung ist fällig (#2553).</summary>
    Due: Boolean;
    /// <summary>Beschreibung der Erinnerung („on 2026-12-24“); '' ohne.</summary>
    RemindText: string;
    /// <summary>„Zeile geändert“ (#3334): Die Zeile fehlt, die Notiz steht in ihrer Methode an Kopfzeile plus
    /// Abstand.</summary>
    LineChanged: Boolean;
    /// <summary>Ort mit gekürztem Pfad und Methode (#3337) wie bei Lesezeichen.</summary>
    Location: string;
  end;

  /// <summary>Eintrag der Palette „Gehe zu Lesezeichen…“.</summary>
  TAtlasBookmarkPick = record
    Id: string;
    Caption: string;
    Path: string;
    /// <summary>Nicht wiedergefunden; die Palette zeigt rechts im Eintrag „nicht gefunden“.</summary>
    Lost: Boolean;
    Description: string;
  end;

  /// <summary>Stand der Leiste eines Code-Rundgangs (#2551).</summary>
  TAtlasTourBarView = record
    /// <summary>„Rundgang „Name“ · Schritt 3 von 7“.</summary>
    Title: string;
    /// <summary>Erklärtext des Schritts; nicht gefunden mit Hinweis davor.</summary>
    Text: string;
    Lost: Boolean;
    CanPrevious: Boolean;
    CanNext: Boolean;
  end;

  /// <summary>Zeile, die zuletzt per Rechtsklick in der Rinne von AFileName gewählt wurde (0-basiert).</summary>
  TAtlasMarksTakeLine = reference to function(const AFileName: string; out ALine: Integer): Boolean;
  /// <summary>Zur Zeile ALine (0-basiert) von AFileName springen (mit Navigationsverlauf).</summary>
  TAtlasMarksOpen = reference to procedure(const AFileName: string; ALine: Integer);
  /// <summary>Zu Zeile ALine und Spalte AColumn (0-basiert) von AFileName springen (mit Navigationsverlauf).
  /// </summary>
  TAtlasMarksOpenAt = reference to procedure(const AFileName: string; ALine, AColumn: Integer);
  /// <summary>Projektdatei, zu der AFileName gehört, sonst die des aktiven Projekts ('' = keins; AFileName '' =
  /// aktives Projekt).</summary>
  TAtlasMarksProjectOf = reference to function(const AFileName: string): string;
  /// <summary>Hat der Nutzer die Marker der schnellen Lesezeichen an dieser Zeile ausgeblendet?</summary>
  TAtlasMarksElementHidden = reference to function(const AFileName, ALineText: string): Boolean;
  /// <summary>Marker der schnellen Lesezeichen an ALine (0-basiert) in ARect gezeichnet.</summary>
  TAtlasMarksElementPainted = reference to procedure(const AFileName: string; ALine: Integer;
    const ALineText: string; const ARect: TRect; ATopRow, ALineHeight: Integer);

  /// <summary>Sucht über den Symbolindex des Servers die Dateien, die die Klasse der Methode AMethod („TKunde.Runde“)
  /// bzw. die freie Routine AMethod deklarieren (#3334); ADone im Hauptthread. False ohne laufenden Server (dann ohne
  /// ADone).</summary>
  TAtlasMarksFindMethod = reference to function(const AMethod: string; const ADone: TProc<TArray<string>>): Boolean;
  /// <summary>Fügt ALines als ganze Zeilen vor Zeile ALine (0-basiert) von AFileName ein (#3336), im Editor als ein
  /// Schritt zum Rückgängigmachen, der im Änderungsprotokoll ATitle heißt. '' bei Erfolg, sonst der Grund.</summary>
  TAtlasMarksInsertLines = reference to function(const AFileName: string; ALine: Integer;
    const ALines: TArray<string>; const ATitle: string): string;

  /// <summary>Dienste von Base für das Feature; die Shell setzt sie beim Start und nimmt sie beim Stopp zurück.
  /// </summary>
  TAtlasMarksBase = record
    /// <summary>Zeile in der Meldungsansicht.</summary>
    Message: TProc<string>;
    /// <summary>Hinweis im Atlas-Statusfeld ('' entfernt ihn); nil ohne Statusfeld.</summary>
    Status: TProc<string>;
    /// <summary>Aktueller Text einer Datei: offener Puffer, sonst Platte; '' ohne Datei.</summary>
    CurrentText: TFunc<string, string>;
    TakeLine: TAtlasMarksTakeLine;
    /// <summary>Rinne der Notizen und Lesezeichen neu zeichnen.</summary>
    InvalidateGutter: TProc;
    Open: TAtlasMarksOpen;
    /// <summary>Bildschirmbereich für Popups (Palette).</summary>
    PopupArea: TFunc<TRect>;
    ElementHidden: TAtlasMarksElementHidden;
    ElementPainted: TAtlasMarksElementPainted;
    /// <summary>Sprung an Zeile und Spalte (Ortsstapel, #2563).</summary>
    OpenAt: TAtlasMarksOpenAt;
    /// <summary>Zusatzfeld im Atlas-Statusfeld setzen bzw. mit leerem Text entfernen (Ortsstapel, #2563); nil
    /// ohne Statusfeld.</summary>
    StatusItem: TProc<TAtlasStatusExtra>;
    /// <summary>Zustand eines Issues für Erinnerungen an Notizen (#2553).</summary>
    IssueCheck: TAtlasNoteIssueCheck;
    /// <summary>Branch gemergt? für Erinnerungen an Notizen (#2553).</summary>
    BranchCheck: TAtlasNoteBranchCheck;
    /// <summary>Projekt einer Datei für die Ablage der Code-Rundgänge (#2551).</summary>
    ProjectOf: TAtlasMarksProjectOf;
    /// <summary>Dateien zur Methode einer verwaisten Notiz (#3334); nil ohne Server.</summary>
    FindMethod: TAtlasMarksFindMethod;
    /// <summary>TODO-Kommentar einfügen (#3336).</summary>
    InsertLines: TAtlasMarksInsertLines;
    /// <summary>Tracker, an den Notizen gehen können (#3336); nil, solange keiner läuft.</summary>
    Handoff: TFunc<IAtlasIssueHandoff>;
    /// <summary>Kennung des aktiven Issues eines Projekts (#3336); '' ohne.</summary>
    ActiveIssue: TFunc<string, string>;
    /// <summary>CurrentText der Datei AFileName; '' ohne diesen Dienst.</summary>
    function TextOf(const AFileName: string): string;
  end;

  /// <summary>Was die Logik von der IDE braucht; Atlas.IDE.Bookmarks.Marks.Hosting.Ide erfüllt es. Nur im
  /// Hauptthread.</summary>
  IAtlasMarksIde = interface
    ['{96ADBF95-22B8-4E82-9A4E-90E908B7D37E}']
    /// <summary>Datei der aktiven Editoransicht und Zeile der Schreibmarke (0-basiert); False ohne Datei.</summary>
    function ActiveFile(out AFileName: string; out ALine: Integer): Boolean;
    /// <summary>Spalte der Schreibmarke in der aktiven Editoransicht (0-basiert); 0 ohne.</summary>
    function ActiveColumn: Integer;
    /// <summary>Namen für ein Lesezeichen an ALine (0-basiert) von AFileName erfragen; False bei Abbruch.</summary>
    function AskName(const AFileName: string; ALine: Integer; var AName: string): Boolean;
    /// <summary>Notizdialog für ALine (0-basiert) von AFileName mit Text und Erinnerung aus AAsk; nach „Speichern“
    /// steht die Eingabe in AAsk.</summary>
    function AskNote(const AFileName: string; ALine: Integer; var AAsk: TAtlasNoteAsk): TAtlasNoteChoice;
    /// <summary>Ja/Nein-Rückfrage; True bei Ja.</summary>
    function Confirm(const AQuestion: string): Boolean;
    /// <summary>Palette über APicks; die Auswahl ruft AOpen mit der Kennung.</summary>
    procedure ShowPalette(const APicks: TArray<TAtlasBookmarkPick>; const AOpen: TProc<string>);
    /// <summary>Gesetzte IDE-Lesezeichen 1–9 der aktiven Ansicht.</summary>
    function IdeMarks: TArray<TAtlasIdeBookmarkPos>;
    /// <summary>IDE-Lesezeichen ANumbers der aktiven Ansicht entfernen, ohne dass die Ansicht springt.</summary>
    procedure RemoveIdeMarks(const ANumbers: TArray<Integer>);
    /// <summary>Seitenfenster „Lesezeichen“ früh anmelden (die IDE legt es beim Laden des Desktops an).</summary>
    procedure PrepareWindow;
    /// <summary>Seitenfenster „Lesezeichen“ freigeben (beim Abmelden des Moduls).</summary>
    procedure ReleaseWindow;
    /// <summary>Ist das Seitenfenster sichtbar?</summary>
    function WindowVisible: Boolean;
    /// <summary>Gibt es den Inhalt des Seitenfensters?</summary>
    function WindowOpen: Boolean;
    /// <summary>Seitenfenster zeigen; False ohne Inhalt.</summary>
    function ShowWindow: Boolean;
    /// <summary>Seitenfenster verstecken, falls es angelegt ist.</summary>
    procedure HideWindow;
    /// <summary>Seitenfenster auf der Seite ASide einer Aktivitätsleiste andocken (#3055); nichts ohne Fenster.
    /// </summary>
    procedure DockWindow(ASide: TAtlasActivitySide);
    /// <summary>IDE-Thema auf das Seitenfenster anwenden.</summary>
    procedure ThemeWindow;
    /// <summary>Inhalt des Seitenfensters: Datei im oberen Editor („nur diese Datei“), Lesezeichen, Fußzeile;
    /// ASelectId wählt ein Lesezeichen, sonst bleibt die Auswahl.</summary>
    procedure FillWindow(const ACurrentFile: string; const AMarks: TArray<TAtlasBookmarkView>;
      const APlace, ASelectId: string);
    /// <summary>Fokus in den Filter des Seitenfensters.</summary>
    procedure FocusWindow;
    // Code-Rundgänge (#2551)
    /// <summary>Text (Name oder Erklärtext) erfragen, vorbelegt mit AText; False bei Abbruch.</summary>
    function AskText(const ATitle: string; var AText: string): Boolean;
    /// <summary>Leiste des Rundgangs im Editor zeigen bzw. auffrischen; AOnButton nimmt Klicks und Esc.</summary>
    procedure ShowTourBar(const AView: TAtlasTourBarView; const AOnButton: TProc<TAtlasTourButton>);
    /// <summary>Leiste des Rundgangs im Editor verstecken.</summary>
    procedure HideTourBar;
  end;

  /// <summary>Was die Oberfläche (Seitenfenster, Spalte, Rinne) von der Logik braucht; erfüllt von
  /// Atlas.IDE.Bookmarks.Marks.Internals.Access. Nur im Hauptthread.</summary>
  IAtlasMarksAccess = interface
    ['{25872A74-9C4B-4CEA-A015-7D601A8B26DF}']
    // Seitenfenster
    /// <summary>Inhalt des Seitenfensters ist neu: mit dem aktuellen Stand füllen.</summary>
    procedure WindowReady;
    /// <summary>Zum Lesezeichen AId im Projekt des Seitenfensters springen.</summary>
    procedure OpenBookmark(const AId: string);
    /// <summary>Lesezeichen AId in AName umbenennen.</summary>
    procedure RenameBookmark(const AId, AName: string);
    /// <summary>Lesezeichen AId löschen.</summary>
    procedure DeleteBookmark(const AId: string);
    /// <summary>Lesezeichen AId vor ABeforeId verschieben ('' = ans Ende).</summary>
    procedure MoveBookmark(const AId, ABeforeId: string);
    /// <summary>Lesezeichen AId die Nummer ANumber geben; hat es sie schon, fällt sie weg.</summary>
    procedure NumberBookmark(const AId: string; ANumber: Integer);
    /// <summary>Indizes der Lesezeichen in AMarks, die zu APattern passen (alle Wörter kommen vor).</summary>
    function Filter(const AMarks: TArray<TAtlasBookmarkView>; const APattern: string): TArray<Integer>;
    /// <summary>Seitenfenster „Lesezeichen“ zeigen.</summary>
    procedure ShowWindow;
    // Gruppen (#2557)
    /// <summary>Lesezeichen AId einer Gruppe abhaken bzw. den Haken entfernen.</summary>
    procedure MarkDone(const AId: string; ADone: Boolean);
    /// <summary>Zum nächsten offenen Lesezeichen der Gruppe AGroupId springen.</summary>
    procedure NextOpen(const AGroupId: string);
    /// <summary>Abgehakte Lesezeichen der Gruppe entfernen.</summary>
    procedure RemoveDone(const AGroupId: string);
    /// <summary>Gruppe samt ihren Lesezeichen löschen (mit Rückfrage).</summary>
    procedure DeleteGroup(const AGroupId: string);
    // Codevorschau (#2560)
    /// <summary>Ausschnitt um das Lesezeichen AId des Seitenfensters; nicht gefunden die gemerkten Zeilen mit
    /// Hinweis; leer ohne Lesezeichen.</summary>
    function PreviewOf(const AId: string): TAtlasCodeSnippet;
    // Spalte der schnellen Lesezeichen
    /// <summary>Oberer Editor zeigt AFileName mit AText; True, wenn sich Lesezeichen bewegt haben.</summary>
    function Track(const AFileName, AText: string): Boolean;
    /// <summary>Spalte der schnellen Lesezeichen gezeichnet bzw. entfernt; erst dann übernimmt die Spalte die
    /// Nummern.</summary>
    procedure ColumnPainted(APainted: Boolean);
    /// <summary>Hinweis im Statusfeld nach einigen Sekunden entfernen; vom Zeitgeber der Spalte.</summary>
    procedure ExpireStatus;
    /// <summary>IDE-Lesezeichen 1–9 von AFileName einmal je Sitzung übernehmen (bookmarks.quick.importIde).</summary>
    procedure ImportIde(const AFileName: string);
    /// <summary>Nummer, die ein Klick in die Spalte jetzt vergäbe (1–9, 0 = alle belegt).</summary>
    function NextNumber(const AFileName: string): Integer;
    /// <summary>Marker der Spalte an ALine (0-basiert) zum Zeichnen.</summary>
    function ColumnMarksAt(const AFileName: string; ALine: Integer): TArray<TAtlasBookmarkView>;
    /// <summary>True, wenn AFileName Marker für die Spalte hat.</summary>
    function HasColumnMarks(const AFileName: string): Boolean;
    /// <summary>Index 1–9: Ort der Nummer („Datei.pas:12 Name“), '' = frei.</summary>
    function NumberTargets(const AFileName: string): TArray<string>;
    /// <summary>Linksklick in die Spalte an ALine (0-basiert).</summary>
    procedure ColumnClick(const AFileName: string; ALine: Integer);
    /// <summary>„Nummer vergeben › N“ an ALine: am ersten Marker der Zeile bzw. neu an der Zeile.</summary>
    procedure ColumnAssign(const AFileName: string; ALine, ANumber: Integer);
    /// <summary>„Namen geben …“: macht den ersten Marker der Zeile zu einem benannten Lesezeichen.</summary>
    procedure ColumnName(const AFileName: string; ALine: Integer);
    /// <summary>Marker der Zeile entfernen: schnelle ganz, benannte verlieren ihre Nummer.</summary>
    procedure ColumnRemove(const AFileName: string; ALine: Integer);
    /// <summary>Alle Marker der Datei entfernen; benannte Lesezeichen bleiben.</summary>
    procedure ColumnRemoveFile(const AFileName: string);
    /// <summary>Strg+Umschalt+K: unnummeriertes Lesezeichen an der Cursorzeile setzen bzw. entfernen.</summary>
    procedure QuickToggle;
  end;

implementation

{ TAtlasNoteCheckResult }

class function TAtlasNoteCheckResult.Make(ACheck: TAtlasNoteCheck; const AReason: string): TAtlasNoteCheckResult;
begin
  Result.Check := ACheck;
  Result.Reason := AReason;
end;

{ TAtlasMarksBase }

function TAtlasMarksBase.TextOf(const AFileName: string): string;
begin
  Result := '';
  if Assigned(CurrentText) then
  begin
    Result := CurrentText(AFileName);
  end;
end;

{ TAtlasIdeBookmarkPos }

class function TAtlasIdeBookmarkPos.Create(ANumber, ALine: Integer): TAtlasIdeBookmarkPos;
begin
  Result.Number := ANumber;
  Result.Line := ALine;
end;

end.
