/// <summary>Vertrag der Debug-Notiz: Daten des Halts, Werte, Texte und die Logik für Markdown und Dateinamen.</summary>
/// <remarks>
/// Vertrag der Debug-Notiz (#582) für das Hosting (#3093): Daten des Halts, Werte und Texte der Notiz; den
/// Markdown-Text und den Dateinamen liefert TAtlasDebugNoteLogic (umgesetzt in Atlas.IDE.Debugger.Debug.Internals.Note).
/// </remarks>
unit Atlas.IDE.Debugger.Debug.Contract.Note;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Contract.Evaluate,
  Atlas.IDE.Debugger.Debug.Contract.Exceptions;

const
  /// <summary>Höchstens so viele Rahmen des Aufrufstapels in der Notiz.</summary>
  cAtlasDebugNoteMaxFrames = 30;
  /// <summary>Höchstens so viele Zeilen des Ereignisprotokolls in der Notiz.</summary>
  cAtlasDebugNoteMaxEvents = 20;

type
  /// <summary>Überschriften und feste Texte der Notiz in der Sprache der Oberfläche.</summary>
  TAtlasDebugNoteTexts = record
    Title: string;
    Project: string;
    Configuration: string;
    TargetPlatform: string;
    Time: string;
    Thread: string;
    Location: string;
    CallStack: string;
    LastException: string;
    /// <summary>„%d x an dieser Stelle“.</summary>
    Count: string;
    /// <summary>„Kein Halt mit Quelltext.“</summary>
    NoLocation: string;
    Locals: string;
    Watches: string;
    Events: string;
    /// <summary>Wert eines Ausdrucks, der sich nicht auswerten ließ.</summary>
    Unavailable: string;
    /// <summary>Wert, der bis zum Erstellen der Notiz nicht kam.</summary>
    Pending: string;
  end;

  /// <summary>Eine Zeile unter „Lokale Variablen“ bzw. „Überwachte Ausdrücke“.</summary>
  TAtlasDebugNoteValue = record
    Name: string;
    Value: string;
    /// <summary>0 = Variable bzw. Ausdruck, 1 = Teil eines strukturierten Werts.</summary>
    Level: Integer;
    /// <summary>Name einer Variablen bzw. des umgebenden Werts sieht nach einem Geheimnis aus.</summary>
    Secret: Boolean;
  end;

  TAtlasDebugNoteValues = TArray<TAtlasDebugNoteValue>;

  TAtlasDebugNoteData = record
    Project: string;
    Configuration: string;
    TargetPlatform: string;
    /// <summary>Ortszeit des Halts.</summary>
    Time: TDateTime;
    /// <summary>„Hauptthread 1234“ bzw. „Name (1234)“; '' = unbekannt.</summary>
    Thread: string;
    /// <summary>Ort des Halts; '' ohne Quelltext.</summary>
    FileName: string;
    Line: Integer;
    Routine: string;
    /// <summary>Zeilen der Datei (oder ein Ausschnitt ab SourceFirstLine); leer = ohne Ausschnitt.</summary>
    Source: TArray<string>;
    /// <summary>Zeilennummer von Source[0], 1-basiert.</summary>
    SourceFirstLine: Integer;
    Frames: TAtlasDebugFrames;
    HasException: Boolean;
    Exception: TAtlasDebugException;
    /// <summary>Lokale Variablen bzw. überwachte Ausdrücke des Halts; leer = Abschnitt fehlt.</summary>
    Locals: TAtlasDebugNoteValues;
    Watches: TAtlasDebugNoteValues;
    /// <summary>Zeilen des Ereignisprotokolls, älteste zuerst; die Notiz nimmt die letzten cMaxEvents.</summary>
    Events: TArray<string>;
  end;

  /// <summary>Notiz als Markdown.</summary>
  TAtlasDebugNoteMarkdown = reference to function(const AData: TAtlasDebugNoteData;
    const ATexts: TAtlasDebugNoteTexts): string;

  /// <summary>Dateiname „AStem-JJJJ-MM-TT-hhmm.md“; AStem in der Sprache der Oberfläche (debug-notiz, debug-note).
  /// </summary>
  TAtlasDebugNoteFileName = reference to function(const AStem: string; ATime: TDateTime): string;

  /// <summary>Exception-Verlauf als Text zum Anhängen: höchstens AMax Einträge (in der Reihenfolge von
  /// AExceptions) wie „Kopieren“ im Fenster, durch Leerzeilen getrennt, Geheimnisse ausgeblendet.</summary>
  TAtlasDebugNoteHistoryText = reference to function(const AExceptions: TAtlasDebugExceptions; AMax: Integer): string;

  /// <summary>Leere Daten (Zeile 0, nichts gelesen).</summary>
  TAtlasDebugNoteDataEmpty = reference to function: TAtlasDebugNoteData;


  /// <summary>Zeilen der Notiz aus den Wurzeln von AList (höchstens cMaxValues): Wert, Fehlertext bzw.
  /// ATexts.Unavailable/Pending; Teile strukturierter Werte (TAtlasEvalText.Parts, höchstens cMaxParts) eine
  /// Stufe tiefer.</summary>
  TAtlasDebugNoteValuesOf = reference to function(AList: IAtlasEvalList;
    const ATexts: TAtlasDebugNoteTexts): TAtlasDebugNoteValues;

  /// <summary>Logik der Notiz zum Halt für das Hosting.</summary>
  TAtlasDebugNoteLogic = record
    /// <summary>Notiz als Markdown.</summary>
    NoteMarkdown: TAtlasDebugNoteMarkdown;
    /// <summary>Dateiname „AStem-JJJJ-MM-TT-hhmm.md“; AStem in der Sprache der Oberfläche (debug-notiz, debug-note).
    /// </summary>
    NoteFileName: TAtlasDebugNoteFileName;
    /// <summary>Exception-Verlauf als Text zum Anhängen: höchstens AMax Einträge (in der Reihenfolge von
    /// AExceptions) wie „Kopieren“ im Fenster, durch Leerzeilen getrennt, Geheimnisse ausgeblendet.</summary>
    NoteHistoryText: TAtlasDebugNoteHistoryText;
    /// <summary>Leere Daten (Zeile 0, nichts gelesen).</summary>
    EmptyNoteData: TAtlasDebugNoteDataEmpty;
    /// <summary>Zeilen der Notiz aus den Wurzeln von AList (höchstens cMaxValues): Wert, Fehlertext bzw.
    /// ATexts.Unavailable/Pending; Teile strukturierter Werte (TAtlasEvalText.Parts, höchstens cMaxParts) eine
    /// Stufe tiefer.</summary>
    NoteValuesOf: TAtlasDebugNoteValuesOf;
  end;

implementation

end.
