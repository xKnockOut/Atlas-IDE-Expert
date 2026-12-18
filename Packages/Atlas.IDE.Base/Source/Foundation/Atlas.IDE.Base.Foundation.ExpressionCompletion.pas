/// <summary>Vertrag für die Vervollständigung in Eingabefeldern außerhalb des Editors, etwa in den
/// Debugger-Dialogen.</summary>
/// <remarks>
/// Vertrag für die Vervollständigung in Eingabefeldern außerhalb des Editors, etwa den Debugger-Dialogen (#538,
/// Modulregel 6): Das Feld (Debugger) liefert Text, Schreibmarke, Datei und Zeile und setzt den übernommenen Text
/// selbst ein; Liste, Popup und Anfrage an den Server gehören dem Anbieter (Editor-Funktionen). Ohne Anbieter bleibt
/// das Feld ohne Liste. Nur Interfaces, Records und Enums, keine Open Tools API.</remarks>
unit Atlas.IDE.Base.Foundation.ExpressionCompletion;

interface

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Completion.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Taste, die die offene Liste bedient.</summary>
  TAtlasExpressionKey = (Up, Down, PageUp, PageDown, Accept, Cancel);

  /// <summary>Anfrage eines Felds.</summary>
  TAtlasExpressionRequest = record
    /// <summary>Linke Kante des Worts am Bildschirm; das Popup erscheint darunter.</summary>
    Anchor: TRect;
    /// <summary>Verlauf für AContext.Trigger = TAtlasTriggers.cHistory, neueste zuerst.</summary>
    History: TArray<string>;
    /// <summary>Beschriftung der Verlaufseinträge.</summary>
    HistoryCaption: string;
    /// <summary>Eintrag übernommen: einzusetzender Text. Im Hauptthread; nach Close nie mehr.</summary>
    OnCommit: TProc<string>;
  end;

  /// <summary>Vervollständigung für ein Eingabefeld; es gibt höchstens eine offene Liste. Alle Aufrufe im
  /// Hauptthread der IDE.</summary>
  IAtlasExpressionCompletion = interface
    ['{C92143F3-761B-4D73-9115-D8A1AF512F28}']
    /// <summary>Läuft eine Liste (offen oder wartet auf Einträge)?</summary>
    function Active: Boolean;
    /// <summary>Ist die Liste zu sehen?</summary>
    function Visible: Boolean;
    /// <summary>Braucht APrefix eine neue Anfrage, statt die Liste nur zu filtern?</summary>
    function NeedsQuery(const APrefix: string): Boolean;
    /// <summary>Neue Liste für AContext öffnen; ersetzt eine laufende.</summary>
    procedure Start(const AContext: TAtlasContext; const ARequest: TAtlasExpressionRequest);
    /// <summary>Laufende Liste mit AContext neu anfragen.</summary>
    procedure Requery(const AContext: TAtlasContext; const ARequest: TAtlasExpressionRequest);
    /// <summary>Laufende Liste nach APrefix filtern.</summary>
    procedure UpdatePrefix(const APrefix: string);
    /// <summary>Taste AKey in der offenen Liste: blättern, übernehmen oder abbrechen.</summary>
    procedure HandleKey(AKey: TAtlasExpressionKey);
    /// <summary>Liste schließen; danach ruft sie OnCommit nicht mehr.</summary>
    procedure Close;
  end;

implementation

end.
