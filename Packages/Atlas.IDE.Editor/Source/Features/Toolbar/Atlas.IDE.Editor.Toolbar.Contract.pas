/// <summary>Vertrag des Features Editorleiste: Entscheidungen, Rücksprungpunkte, Dienste und Befehle.</summary>
/// <remarks>
/// Vertrag des Features Editorleiste (#1101): Typen der Entscheidungen, die Rechnung (IAtlasToolbarPlan) und die
/// Rücksprungpunkte (IAtlasReturnPoints) als Interfaces für das Hosting, die Dienste des Moduls für die Leiste
/// (TAtlasToolbarHooks) und die Befehle als Methodenreferenzen für Menü, Tasten und Befehlspalette
/// (TAtlasToolbarActions). Die Rechnung steht in Atlas.IDE.Editor.Toolbar.Internals.Plan und .ReturnPoint; die
/// Composition des Features reicht sie dem Hosting.</remarks>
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
  TAtlasToolbarHook = (None, Findings, Back, Forward);
  /// <summary>Tooltip eines gesperrten Abschnittsbefehls: Datei ohne interface/implementation bzw. ohne
  /// Abschnitt.</summary>
  TAtlasToolbarSectionHint = (NoParts, NoSection);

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
    /// <summary>Der Cursor war seit dem Sprung woanders; erst dann zählt die Rückkehr auf die Zeile.</summary>
    Away: Boolean;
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
    /// <summary>ACaption ohne das Präfix „Atlas: “.</summary>
    function PlainCaption(const ACaption: string): string;
    /// <summary>Sprungziel eines Abschnittsbefehls; False für andere Kennungen.</summary>
    function SectionTargetOf(const AId: string; out ATarget: TAtlasSectionTarget): Boolean;
    /// <summary>Knopf des Abschnitts ATarget gedrückt zeigen, weil der Cursor in ASection steht?</summary>
    function SectionPressed(ATarget: TAtlasSectionTarget; ASection: TAtlasCodeSection): Boolean;
    /// <summary>Tooltip des gesperrten Abschnittsknopfs ATarget: ohne interface/implementation bzw. ohne
    /// Abschnitt.</summary>
    function SectionHint(ATarget: TAtlasSectionTarget): TAtlasToolbarSectionHint;
    /// <summary>Eigener Knopf zur Befehlskennung AId (Befunde, Zurück, Vor); None für andere.</summary>
    function HookOf(const AId: string): TAtlasToolbarHook;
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

end.
