/// <summary>Vertrag des Features Editorleiste: Entscheidungen, Rücksprungpunkte, Dienste und Befehle.</summary>
/// <remarks>
/// Was das Hosting (#1101) braucht, bekommt es als TAtlasToolbarParts von der Composition: Takt und Lage
/// (IAtlasToolbarPlan), Knöpfe (IAtlasToolbarButtons), Abschnitte der Datei (IAtlasToolbarSections) und
/// Rücksprungpunkte (IAtlasReturnPoints). TAtlasToolbarHooks sind die Dienste des Moduls, TAtlasToolbarActions die
/// Befehle für Menü, Tasten und Befehlspalette.</remarks>
unit Atlas.IDE.Editor.Toolbar.Contract;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Commands.Contract,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Outline.Contract;

type
  TAtlasToolbarTick = (Clear, Wait, Run);
  TAtlasToolbarPlacement = (InBreadcrumbs, Below, Above);

  /// <summary>Feste Größen der Leiste.</summary>
  TAtlasToolbarLimits = record
  public const
    /// <summary>Ohne aktiven Editor läuft nur jeder so vielte Takt.</summary>
    cSlowTicks = 13;
    /// <summary>Mindestbreite in der Brotkrumenzeile bei 96 dpi.</summary>
    cInlineMinWidth = 120;
    cDesignPpi = 96;
  end;

  /// <summary>Ausgangspunkt eines Abschnittssprungs in einer Datei (Zeile 0-basiert).</summary>
  TAtlasReturnPoint = record
    FileName: string;
    Line: Integer;
    /// <summary>Methode bzw. Routine der Ausgangszeile, z. B. „TfrmKunde.btnSpeichernClick“; leer ohne.</summary>
    Context: string;
  end;

  /// <summary>Entscheidungen der Leiste ohne VCL und OTA (siehe TAtlasToolbarPlan).</summary>
  IAtlasToolbarPlan = interface
    ['{7B013240-2454-469B-9C9F-784520253781}']
    /// <summary>Was ein Takt tut; AIdle zählt die Takte ohne aktiven Editor (Run setzt ihn auf 0).</summary>
    function Tick(AOn: Boolean; APointCount: Integer; AEditorActive: Boolean; var AIdle: Integer): TAtlasToolbarTick;
    /// <summary>Lage der Leiste nach editor.toolbar.position; in der Brotkrumenzeile nur, wenn es sie gibt.</summary>
    function PlacementOf(const APosition: string; AHasCrumbs: Boolean): TAtlasToolbarPlacement;
    /// <summary>Breite in der Brotkrumenzeile: so breit wie nötig, höchstens die halbe Zeile.</summary>
    function InlineWidth(APreferred, AMinWidth, ACrumbsWidth: Integer): Integer;
    /// <summary>Neue Oberkante, wenn die Leiste auf der falschen Seite der Brotkrumen steht; False, wenn sie richtig
    /// steht.</summary>
    function ReorderTop(APlacement: TAtlasToolbarPlacement; ABarTop, ACrumbsTop, ACrumbsHeight: Integer;
      out ATop: Integer): Boolean;
    /// <summary>Oberste Zeile (1-basiert) für das Sprungziel AMarkLine (0-basiert) bei ARows sichtbaren Zeilen.
    /// </summary>
    function TopRow(AMarkLine, ARows: Integer): Integer;
    /// <summary>Ziel des Rücksprungs in der Zeile AText: Spalte des ersten Zeichens, das kein Leerraum ist.</summary>
    function ReturnColumn(const AText: string): Integer;
    /// <summary>Zeile, ab der eingefügte bzw. gelöschte Zeilen die Rücksprungpunkte verschieben.</summary>
    function ShiftAnchor(ALine: Integer; ASameFile: Boolean; ALastLine: Integer): Integer;
  end;

  /// <summary>Rücksprungpunkte je Datei (siehe TAtlasReturnPoints). Zeilen 0-basiert.</summary>
  IAtlasReturnPoints = interface
    ['{B580752D-20D9-49E8-913C-218C217839FC}']
    /// <summary>Abschnittssprung in AFileName von AFromLine nach ATargetLine; der erste Ausgangspunkt bleibt.
    /// </summary>
    procedure Jumped(const AFileName: string; AFromLine, ATargetLine: Integer; const AContext: string);
    /// <summary>Rücksprungpunkt von AFileName; False ohne.</summary>
    function Find(const AFileName: string; out APoint: TAtlasReturnPoint): Boolean;
    /// <summary>ADelta Zeilen an AAnchor eingefügt (positiv) oder gelöscht (negativ).</summary>
    procedure LinesChanged(const AFileName: string; AAnchor, ADelta: Integer);
    /// <summary>Cursor in AFileName auf ALine; True, wenn der Rücksprung damit erledigt ist.</summary>
    function Caret(const AFileName: string; ALine: Integer): Boolean;
    /// <summary>Rücksprungpunkt von AFileName vergessen.</summary>
    procedure Forget(const AFileName: string);
    /// <summary>Punkte geschlossener Dateien vergessen.</summary>
    procedure KeepOnly(const AOpenFiles: TArray<string>);
    /// <summary>Alle Rücksprungpunkte vergessen.</summary>
    procedure Clear;
    /// <summary>Zahl der Rücksprungpunkte.</summary>
    function Count: Integer;
    /// <summary>Innerste Methode oder Routine, deren Bereich ALine enthält („TFoo.Bar“); leer außerhalb.</summary>
    function ContextAt(const ANodes: TAtlasOutlineNodes; ALine: Integer): string;
  end;

  /// <summary>Abschnitte der Datei im Editor. Zeilen und Zeichen 0-basiert.</summary>
  IAtlasToolbarSections = interface
    ['{481303DE-634E-444A-ABFC-E237890C341F}']
    /// <summary>Abschnitte aus AText lesen, wenn AVersion oder AFileName neu ist.</summary>
    procedure Read(const AFileName, AText: string; AVersion: Cardinal);
    /// <summary>Datei vergessen; das nächste Read liest neu.</summary>
    procedure Forget;
    /// <summary>Zuletzt gelesene Datei; '' ohne.</summary>
    function FileName: string;
    /// <summary>Abschnitt an der Stelle.</summary>
    function SectionAt(ALine, ACharacter: Integer): TAtlasCodeSection;
    /// <summary>Sprungziel von ALine/ACharacter aus; False, wenn die Datei es nicht hat.</summary>
    function Target(ATarget: TAtlasSectionTarget; ALine, ACharacter: Integer;
      out ATargetLine, ATargetCharacter: Integer): Boolean;
    /// <summary>Wechselt „Zur uses-Klausel“ an der Stelle zur anderen Klausel (#1760)? AToImplementation: Ziel liegt
    /// im implementation-Teil.</summary>
    function UsesToward(ALine, ACharacter: Integer; out AToImplementation: Boolean): Boolean;
  end;

  /// <summary>Ein Knopf der Leiste, wie ihn das Hosting zeigt.</summary>
  TAtlasToolbarEntry = record
    /// <summary>Befehlskennung; '|' = Trennstrich.</summary>
    Id: string;
    /// <summary>Name des Befehls.</summary>
    Caption: string;
    /// <summary>Tooltip: Name und Taste bzw. Grund, warum gesperrt.</summary>
    Hint: string;
    /// <summary>Geht der Befehl gerade?</summary>
    Enabled: Boolean;
    /// <summary>Hervorgehoben (aktueller Abschnitt).</summary>
    Pressed: Boolean;
    /// <summary>Punkt oben rechts (Befunde).</summary>
    Dot: Boolean;
    /// <summary>Wandert nie in den Überlauf.</summary>
    Pinned: Boolean;
  end;

  /// <summary>Ein Befehl, der in die Leiste kann (aus der Befehlspalette).</summary>
  TAtlasToolbarCommandInfo = record
    Id: string;
    Caption: string;
    /// <summary>Befehl AId mit der Beschriftung ACaption.</summary>
    class function Create(const AId, ACaption: string): TAtlasToolbarCommandInfo; static;
  end;

  /// <summary>Entscheidet, welche Knöpfe da sind, was darauf steht und ob sie gehen.</summary>
  IAtlasToolbarButtons = interface
    ['{AA0AF141-5DC3-4E3F-B457-08778572BA65}']
    /// <summary>Befehle der Palette und ihre Tasten neu lesen; Entries nutzt den gelesenen Stand.</summary>
    procedure ReadCommands;
    /// <summary>Knöpfe zur Belegung AItems (editor.toolbar.items) mit dem Cursor an ALine/ACharacter in AFileName;
    /// Befehle, die es gerade nicht gibt, fehlen.</summary>
    function Entries(const AItems, AFileName: string; ALine, ACharacter: Integer): TArray<TAtlasToolbarEntry>;
    /// <summary>Tooltip des Rücksprung-Knopfs zu APoint.</summary>
    function ReturnHint(const APoint: TAtlasReturnPoint): string;
    /// <summary>Befehle, die in die Leiste können: Atlas-Befehle der Palette und die Palette selbst.</summary>
    function CommandInfos: TArray<TAtlasToolbarCommandInfo>;
  end;

  /// <summary>Was die Composition dem Hosting reicht.</summary>
  TAtlasToolbarParts = record
    /// <summary>Takt, Lage und Sprungziele.</summary>
    Plan: IAtlasToolbarPlan;
    /// <summary>Rücksprungpunkte je Datei.</summary>
    Points: IAtlasReturnPoints;
    /// <summary>Abschnitte der Datei im Editor.</summary>
    Sections: IAtlasToolbarSections;
    /// <summary>Knöpfe; liest dieselben Sections.</summary>
    Buttons: IAtlasToolbarButtons;
  end;

  /// <summary>Belegung der Leiste wie in den Einstellungen: editor.toolbar.items, .labels, .position.</summary>
  TAtlasToolbarArrangement = record
    Items: string;
    Labels: Boolean;
    Position: string;
  end;

  /// <summary>Dialog „Leiste anpassen“ auf ALayout öffnen; True und ALayout geändert, wenn er mit OK geschlossen
  /// wurde (#1101). Nur im Hauptthread.</summary>
  TAtlasToolbarCustomizeFunc = reference to function(var ALayout: TAtlasToolbarArrangement): Boolean;

  /// <summary>Dienste des Moduls für die Leiste; die Composition des Moduls füllt sie.</summary>
  TAtlasToolbarHooks = record
    /// <summary>Sichtbare Atlas-Befehle der Palette (mit Taste).</summary>
    Commands: TFunc<TArray<TAtlasCommand>>;
    /// <summary>Atlas-Befehl ausführen wie aus der Palette (Verlauf, Tipps).</summary>
    Execute: TProc<string>;
    /// <summary>Befehlspalette öffnen.</summary>
    ShowPalette: TProc;
    /// <summary>Nachschlagen „Taste eines Befehls als Text ('' ohne)“; die Belegungen sind beim Aufruf einmal
    /// ausgewertet. Die Leiste holt es nur mit der Befehlsliste, nicht je Knopf und Takt.</summary>
    ShortCuts: TFunc<TFunc<string, string>>;
    /// <summary>Zahl der Befunde in der Datei.</summary>
    FindingsOf: TFunc<string, Integer>;
    CanGoBack: TFunc<Boolean>;
    CanGoForward: TFunc<Boolean>;
    /// <summary>Zeile in der Meldungsansicht.</summary>
    Message: TProc<string>;
  end;

  /// <summary>Befehle der Leiste für Menü, Tasten und Befehlspalette; leer (Default), solange sie nicht läuft.
  /// </summary>
  TAtlasToolbarActions = record
    GotoInterface: TProc;
    GotoImplementation: TProc;
    GotoUses: TProc;
    GotoInitialization: TProc;
    /// <summary>Zurück zum Ausgangspunkt des letzten Abschnittssprungs in der aktiven Datei.</summary>
    ReturnFromSection: TProc;
    FindMethod: TProc;
    Customize: TProc;
  end;

implementation

{ TAtlasToolbarCommandInfo }

class function TAtlasToolbarCommandInfo.Create(const AId, ACaption: string): TAtlasToolbarCommandInfo;
begin
  Result.Id := AId;
  Result.Caption := ACaption;
end;

end.
