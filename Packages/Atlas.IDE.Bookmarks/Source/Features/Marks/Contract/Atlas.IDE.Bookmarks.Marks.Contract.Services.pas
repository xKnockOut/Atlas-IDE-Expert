/// <summary>Dienste des Features Marks, die die Shell startet, stoppt und als Befehle anbietet.</summary>
/// <remarks>
/// Dienste des Features Marks für die Shell (Atlas.IDE.Bookmarks.Shell.Composition und .Commands), erfüllt von
/// Atlas.IDE.Bookmarks.Marks.Providers.Services: Notizen (#545) samt Neu-Anheften (#3334) und Weitergeben (#3336),
/// benannte (#622) und schnelle Lesezeichen (#1104), Lesezeichengruppen (#2557), Ortsstapel (#2563) und Code-Rundgänge
/// (#2551).
/// Jeder Dienst mit Start und Release ist ein Teil der Feature-Tabelle: Vor Start und nach Release bleiben seine
/// Befehle ohne Wirkung. Die Shell hält IAtlasMarksServices je Anmeldung des Moduls. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Contract.Services;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Base.Foundation.BookmarkGroups,
  Atlas.IDE.Base.Foundation.IssueWork,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Bookmarks.Marks.Contract;

type
  /// <summary>Persönliche Notizen (#545): Rinne, Dialog und Liste.</summary>
  IAtlasNotes = interface
    ['{501A6CD9-AD50-433A-87CD-BBAED712689A}']
    /// <summary>ABase: Dienste von Base (Meldungen, Text, Rinne); AIde: Dialoge; AResults: Ergebnisfenster.</summary>
    procedure Start(const ABase: TAtlasMarksBase; const AIde: IAtlasMarksIde; const AResults: IAtlasResultsItems);
    /// <summary>Gibt Liste, Erinnerungen, Dienste und Speicher frei.</summary>
    procedure Release;
    /// <summary>Oberer Editor zeigt AFileName mit AText: Projekt merken und dessen Notizen der Datei neu
    /// verankern (gespeichert, wenn sich etwas ändert). True, wenn sich Notizen bewegt haben.</summary>
    function Track(const AFileName, AText: string): Boolean;
    /// <summary>Hat AFileName Notizen (aus dem Speicher, ohne IDE-Aufrufe; erst nach Track bekannt)?</summary>
    function HasNotes(const AFileName: string): Boolean;
    /// <summary>Nicht verwaiste Notizen an ALine (0-basiert); ohne IDE-Aufrufe, zum Zeichnen.</summary>
    function NotesAt(const AFileName: string; ALine: Integer): TArray<TAtlasNoteView>;
    /// <summary>Zeichnet die Rinne eine Notiz an ALine? Nur, wenn die Zeile im Editor (ALineText, falls
    /// AHasText) noch zum Anker passt; „Zeile geändert“ (#3334) steht immer an ihrer Zeile.</summary>
    function MarkAt(const AFileName: string; ALine: Integer; const ALineText: string; AHasText: Boolean): Boolean;
    /// <summary>Befehl: Notiz an der Zeile anlegen oder bearbeiten (Dialog).</summary>
    procedure AddOrEdit;
    /// <summary>Befehl: Notiz an der Zeile löschen (mit Rückfrage).</summary>
    procedure DeleteAtLine;
    /// <summary>Befehl: Liste aller Notizen des Projekts im Ergebnisfenster.</summary>
    procedure ShowList;
  end;

  /// <summary>Befehle zum Bestätigen, Anheften und Umziehen von Notizen (#3334); laufen mit den Notizen.</summary>
  IAtlasNoteActions = interface
    ['{B23B4788-99B5-410C-A333-D9D68EF49D16}']
    /// <summary>Befehl: „Zeile geändert“ der Notiz an der Cursorzeile bestätigen.</summary>
    procedure ConfirmAtCursor;
    /// <summary>Befehl: eine verwaiste Notiz wählen und an die jetzige Cursorzeile heften.</summary>
    procedure PinOrphan;
    /// <summary>Befehl: verwaiste Notizen suchen, deren Methode umgezogen ist, und eine umziehen.</summary>
    procedure MoveOrphan;
  end;

  /// <summary>Befehle zum Weitergeben einer Notiz (#3336); laufen mit den Notizen.</summary>
  IAtlasNoteHandoff = interface
    ['{2EEA3D80-22E7-4F2B-A2AC-68C527225042}']
    /// <summary>Läuft ein Tracker, der für das Projekt im Editor Issues anlegt?</summary>
    function CanCreateIssue: Boolean;
    /// <summary>Läuft ein Tracker, der im Projekt im Editor Issues kommentiert?</summary>
    function CanComment: Boolean;
    /// <summary>Befehl: die Notiz an der Cursorzeile als TODO-Kommentar einfügen.</summary>
    procedure TodoAtCursor;
    /// <summary>Befehl: aus der Notiz an der Cursorzeile ein Issue anlegen.</summary>
    procedure IssueAtCursor;
    /// <summary>Befehl: die Notiz an der Cursorzeile als Kommentarentwurf an ein Issue.</summary>
    procedure CommentAtCursor;
  end;

  /// <summary>Benannte Lesezeichen (#622): Rinne, Befehle und Seitenfenster.</summary>
  IAtlasBookmarks = interface
    ['{9E0E0D37-16D5-4FC1-8905-7A5C36FC60EB}']
    /// <summary>ABase: Dienste von Base (Meldungen, Statusfeld …); AIde: Dialoge, Palette, Seitenfenster.</summary>
    procedure Start(const ABase: TAtlasMarksBase; const AIde: IAtlasMarksIde);
    /// <summary>Gibt Seitenfenster, Hinweis im Statusfeld, Listen und Dienste frei.</summary>
    procedure Release;
    /// <summary>Einstellungen geändert: Ablage gewechselt (neu lesen), ausgeschaltet (Fenster schließen).</summary>
    procedure ApplySettings;
    /// <summary>Wendet das IDE-Thema auf das Seitenfenster an.</summary>
    procedure ThemeChanged;
    /// <summary>Oberer Editor zeigt AFileName mit AText: Projekt merken, dessen Lesezeichen der Datei
    /// wiederfinden (gespeichert, wenn sich etwas ändert). True, wenn sich Lesezeichen geändert haben.</summary>
    function Track(const AFileName, AText: string): Boolean;
    /// <summary>Hat AFileName Lesezeichen (aus dem Speicher, ohne IDE-Aufrufe; erst nach Track bekannt)?</summary>
    function HasBookmarks(const AFileName: string): Boolean;
    /// <summary>Gefundene Lesezeichen an ALine (0-basiert); ohne IDE-Aufrufe, zum Zeichnen.</summary>
    function BookmarksAt(const AFileName: string; ALine: Integer): TArray<TAtlasBookmarkView>;
    /// <summary>Zeichnet die Rinne ein Lesezeichen an ALine? Nur, wenn die Zeile im Editor (ALineText, falls
    /// AHasText) noch zum Anker passt; nach dem Tippen folgt das Wiederfinden.</summary>
    function MarkAt(const AFileName: string; ALine: Integer; const ALineText: string; AHasText: Boolean): Boolean;
    /// <summary>Befehl „Lesezeichen setzen…“.</summary>
    procedure AddBookmark;
    /// <summary>Befehl „Gehe zu Lesezeichen…“.</summary>
    procedure GoToBookmark;
    /// <summary>Befehl: Seitenfenster „Lesezeichen“ zeigen.</summary>
    procedure ShowWindow;
    /// <summary>Zum Lesezeichen AId von AProject springen (nicht gefunden: letzte bekannte Stelle).</summary>
    procedure OpenBookmark(const AProject, AId: string);
  end;

  /// <summary>Schnelle Lesezeichen (#1104): Tasten und Übersichtsleiste; laufen mit den benannten.</summary>
  IAtlasQuickBookmarks = interface
    ['{B8130C85-2C48-453A-953D-EAD2518EA59C}']
    /// <summary>Gefundene Lesezeichen von AFileName für die Übersichtsleiste (#519); False, wenn die schnellen
    /// Lesezeichen aus sind (dann zeigt sie die IDE-Lesezeichen).</summary>
    function OverviewMarks(const AFileName: string; out AMarks: TArray<TAtlasBookmarkView>): Boolean;
    /// <summary>Befehl: unnummeriertes Lesezeichen an der Cursorzeile setzen bzw. entfernen.</summary>
    procedure QuickToggle;
    /// <summary>Befehl: Lesezeichen ANumber an die Cursorzeile setzen.</summary>
    procedure QuickSetNumber(ANumber: Integer);
    /// <summary>Befehl: Sprung zum Lesezeichen ANumber nach bookmarks.quick.scope.</summary>
    procedure QuickJump(ANumber: Integer);
    /// <summary>Befehl: nächstes Lesezeichen der Datei, reihum.</summary>
    procedure NextBookmark;
    /// <summary>Befehl: voriges Lesezeichen der Datei, reihum.</summary>
    procedure PreviousBookmark;
  end;

  /// <summary>Lesezeichengruppen (#2557); laufen mit den benannten Lesezeichen.</summary>
  IAtlasMarkGroups = interface
    ['{DE2455B7-FFFE-478A-A423-72824503EF19}']
    /// <summary>Können Gruppen angelegt werden (Lesezeichen laufen, bookmarks.named an)?</summary>
    function Available: Boolean;
    /// <summary>Gruppe aus APlaces anlegen (Name erfragt, Vorschlag AName); Zahl der Lesezeichen, 0 bei Abbruch.
    /// </summary>
    function AddGroup(const AName, ASearch: string; const APlaces: TArray<TAtlasBookmarkGroupPlace>): Integer;
    /// <summary>Befehl „Nächstes offenes Lesezeichen“: aktive Gruppe des aktuellen Projekts.</summary>
    procedure NextOpen;
    /// <summary>Abmelden: aktive Gruppe vergessen.</summary>
    procedure Release;
  end;

  /// <summary>Ortsstapel (#2563).</summary>
  IAtlasPlaceStack = interface
    ['{526EC050-8A44-455D-984B-322FEBC586DF}']
    /// <summary>Startet den Stapel mit den Diensten ABase und AIde; AKeyText liefert den Text der Taste für
    /// Hinweise.</summary>
    procedure Start(const ABase: TAtlasMarksBase; const AIde: IAtlasMarksIde; const AKeyText: TFunc<string>);
    /// <summary>Abmelden: Stapel leeren, Feld entfernen, Dienste vergessen (Regel 3).</summary>
    procedure Release;
    /// <summary>True zwischen Start und Release.</summary>
    function Running: Boolean;
    /// <summary>Befehl: Stelle der Schreibmarke merken.</summary>
    procedure Push;
    /// <summary>Befehl: zur obersten gemerkten Stelle springen und sie vom Stapel nehmen.</summary>
    procedure Pop;
    /// <summary>Befehl: Liste der gemerkten Stellen zeigen.</summary>
    procedure ShowList;
  end;

  /// <summary>Code-Rundgänge (#2551).</summary>
  IAtlasTours = interface
    ['{3534AF5D-522A-4EB5-9C36-F162185A012C}']
    /// <summary>Startet die Rundgänge mit den Diensten ABase und AIde.</summary>
    procedure Start(const ABase: TAtlasMarksBase; const AIde: IAtlasMarksIde);
    /// <summary>Abmelden: Leiste schließen, Zustand und Dienste vergessen (Regel 3).</summary>
    procedure Release;
    /// <summary>True zwischen Start und Release.</summary>
    function Running: Boolean;
    /// <summary>Befehl „Rundgang aufnehmen…“: fragt den Namen und beginnt die Aufnahme bzw. setzt einen
    /// gleichnamigen fort.</summary>
    procedure RecordTour;
    /// <summary>Befehl „Stelle zum Rundgang hinzufügen…“: hängt die Zeile der Schreibmarke mit Erklärtext an und
    /// speichert.</summary>
    procedure AddStep;
    /// <summary>Befehl „Rundgang abspielen…“: wählt einen Rundgang des Projekts und springt zum ersten Schritt.
    /// </summary>
    procedure PlayTour;
    /// <summary>Befehl „Rundgang löschen…“: wählt einen Rundgang des Projekts und löscht ihn nach Rückfrage.
    /// </summary>
    procedure DeleteTour;
  end;

  /// <summary>Bedingungen der Erinnerungen an Notizen (#2553) aus dem, was Tracker und Versionsverwaltung melden; ohne
  /// Zustand, in jedem Thread.</summary>
  IAtlasNoteConditions = interface
    ['{5E226F48-6B68-4D12-BA64-5C7EC21BB500}']
    /// <summary>Kein Modul mit einem Tracker: Missing mit Grund.</summary>
    function NoTracker: TAtlasNoteCheckResult;
    /// <summary>Zustand AStatus eines Issues aus dem Tracker als Bedingung.</summary>
    function Issue(AStatus: TAtlasIssueWorkStatus): TAtlasNoteCheckResult;
    /// <summary>Die Versionsverwaltung konnte nicht antworten: Unknown mit Grund.</summary>
    function Failed: TAtlasNoteCheckResult;
    /// <summary>ABranch gemergt? AGit: Git (sonst SVN); AFound: Branch vorhanden; AAhead: Commits vor dem
    /// Hauptbranch, -1 unbekannt.</summary>
    function Merged(const ABranch: string; AGit, AFound: Boolean; AAhead: Integer): TAtlasNoteCheckResult;
  end;

  /// <summary>Alle Dienste des Features; je Anmeldung des Moduls einmal.</summary>
  IAtlasMarksServices = interface
    ['{CAF3834D-6492-4EE8-ABF6-E2F2BF66D468}']
    /// <summary>Persönliche Notizen.</summary>
    function Notes: IAtlasNotes;
    /// <summary>Notizen bestätigen, anheften, umziehen.</summary>
    function NoteActions: IAtlasNoteActions;
    /// <summary>Notizen weitergeben.</summary>
    function NoteHandoff: IAtlasNoteHandoff;
    /// <summary>Benannte Lesezeichen.</summary>
    function Bookmarks: IAtlasBookmarks;
    /// <summary>Schnelle Lesezeichen.</summary>
    function Quick: IAtlasQuickBookmarks;
    /// <summary>Lesezeichengruppen.</summary>
    function Groups: IAtlasMarkGroups;
    /// <summary>Ortsstapel.</summary>
    function Places: IAtlasPlaceStack;
    /// <summary>Code-Rundgänge.</summary>
    function Tours: IAtlasTours;
    /// <summary>Zugang der Oberfläche zu den Lesezeichen.</summary>
    function Access: IAtlasMarksAccess;
    /// <summary>Wurzeln der IDE und des Bibliothekspfads für $(Name) in gespeicherten Pfaden (#3337); vor dem ersten
    /// Lesen.</summary>
    procedure UsePathRoots(const ARoots: TArray<TPair<string, string>>);
    /// <summary>Meldet die Prüfung der Einstellungen des Features bei AScope an.</summary>
    procedure OwnSettings(const AScope: IAtlasModuleScope);
  end;

implementation

end.
