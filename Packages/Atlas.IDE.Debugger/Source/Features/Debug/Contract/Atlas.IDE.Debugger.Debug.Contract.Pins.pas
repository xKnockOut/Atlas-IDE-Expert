/// <summary>Angeheftete Debug-Werte als Vertrag: Eintrag, Klickfläche, IAtlasDebugPins und Logik.</summary>
/// <remarks>
/// Angeheftete Debug-Werte (#526) als Vertrag zwischen Logik und Hosting (#3093): Eintrag, Klickfläche und
/// IAtlasDebugPins. Umgesetzt in Atlas.IDE.Debugger.Debug.Internals.Pins und .PinsFlow; das Hosting erreicht diese
/// Logik über IAtlasDebugPinsLogic (Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.Pins;

interface

uses
  System.Types,
  Atlas.IDE.Debugger.Debug.Contract.InlineValues;

const
  /// <summary>Höchstens so viele Einträge je Projekt.</summary>
  cAtlasDebugPinLimit = 100;

type
  TAtlasDebugPin = record
    Project: string;
    FileName: string;
    /// <summary>Zeile im Editor, 1-basiert.</summary>
    Line: Integer;
    Expression: string;
    /// <summary>Angehefteter Wert in AFileName an ALine des Projekts AProject.</summary>
    class function Create(const AProject, AFileName: string; ALine: Integer;
      const AExpression: string): TAtlasDebugPin; static;
  end;

  TAtlasDebugPinList = TArray<TAtlasDebugPin>;

  /// <summary>Was ein Editor beim Zeichnen bzw. beim Klick zeigt: Nach Bildlauf oder Dateiwechsel ist es eine andere
  /// Stelle.</summary>
  TAtlasPinPlace = record
    /// <summary>Editor nur zum Vergleichen; das Steuerelement kann schon weg sein.</summary>
    Editor: Pointer;
    FileName: string;
    TopRow: Integer;
    LeftColumn: Integer;
  end;

  /// <summary>Kreuz eines gezeichneten Felds, für den Klick.</summary>
  TAtlasPinHit = record
    Pin: TAtlasDebugPin;
    Place: TAtlasPinPlace;
    Rect: TRect;
  end;

  TAtlasPinHits = TArray<TAtlasPinHit>;

  /// <summary>Angeheftete Ausdrücke je Projekt und ihre Werte beim Halt.</summary>
  IAtlasDebugPins = interface
    ['{2EE551A9-197F-4127-95AA-CF673C6F7591}']
    /// <summary>False, wenn es den Eintrag schon gibt, der Ausdruck leer ist oder das Projekt voll ist.</summary>
    function Add(const APin: TAtlasDebugPin): Boolean;
    /// <summary>Löst APin; False, wenn es ihn nicht gab.</summary>
    function Remove(const APin: TAtlasDebugPin): Boolean;
    /// <summary>Einträge von AProject in AFileName, nach Zeile und Reihenfolge des Anheftens.</summary>
    function InFile(const AProject, AFileName: string): TAtlasDebugPinList;
    /// <summary>Alle Einträge von AProject in der Reihenfolge des Anheftens.</summary>
    function All(const AProject: string): TAtlasDebugPinList;
    /// <summary>Anzahl der angehefteten Werte.</summary>
    function Count: Integer;
    /// <summary>Angeheftete Werte als JSON-Text zum Speichern.</summary>
    function ToText: string;
    /// <summary>Liest ToText; False bei kaputtem Text (dann bleibt die Liste leer).</summary>
    function LoadFromText(const AText: string): Boolean;
    /// <summary>Neuer Halt: die Werte des vorigen merken, die aktuellen verwerfen.</summary>
    procedure NewStop;
    /// <summary>Ende der Sitzung: alle Werte vergessen.</summary>
    procedure EndSession;
    /// <summary>Wert von APin bei diesem Halt; AOk False = nicht auswertbar.</summary>
    procedure Put(const APin: TAtlasDebugPin; const AText: string; AOk: Boolean);
    /// <summary>Anzeige von APin: Name = Ausdruck, Text = Wert bzw. '' solange ausstehend.</summary>
    function ValueOf(const APin: TAtlasDebugPin): TAtlasInlineValueItem;
    /// <summary>Hat APin bei diesem Halt schon einen Wert (oder einen Fehler)?</summary>
    function Evaluated(const APin: TAtlasDebugPin): Boolean;
  end;

  /// <summary>Logik der angehefteten Werte für das Hosting.</summary>
  IAtlasDebugPinsLogic = interface
    ['{1B066619-1A67-4D1F-A2F8-CFDF70348D7D}']
    /// <summary>Neue, leere Liste.</summary>
    function NewPins: IAtlasDebugPins;
    /// <summary>Gilt der Halt AStop noch: Felder sichtbar, kein neuer Halt (AStopCount), Thread steht?</summary>
    function StillStopped(AVisible: Boolean; AStop, AStopCount: Integer; AHasThread: Boolean): Boolean;
    /// <summary>Nicht angeheftet, weil das Projekt schon ACount Einträge hat: Grenze melden?</summary>
    function ReportLimit(AAdded: Boolean; ACount: Integer): Boolean;
    /// <summary>„Anheften“ anbieten: Teil läuft und der Wert hat einen Ausdruck.</summary>
    function CanOffer(AStarted: Boolean; const AExpression: string): Boolean;
    /// <summary>Einträge an Zeile ALine (1-basiert) aus APins, in ihrer Reihenfolge.</summary>
    function OnLine(const APins: TAtlasDebugPinList; ALine: Integer): TAtlasDebugPinList;
    /// <summary>Sind A und B derselbe angeheftete Wert (gleiches Projekt, gleiche Datei, Zeile und Ausdruck)?</summary>
    function Same(const A, B: TAtlasDebugPin): Boolean;
    /// <summary>Kann ein Mausklick ein Feld lösen: linke Taste ohne Umschalt, Strg, Alt, Felder sichtbar?</summary>
    function WantsClick(ALeft, AModifier, AVisible: Boolean): Boolean;
    /// <summary>Kreuz unter APoint, wenn der Editor noch APlace zeigt; bei Überlappung gewinnt das zuletzt
    /// gezeichnete.</summary>
    function HitAt(const AHits: TAtlasPinHits; const APlace: TAtlasPinPlace; const APoint: TPoint;
      out APin: TAtlasDebugPin): Boolean;
    /// <summary>Zeichnet AEditor mit der Zeile ALine über AHit? Dann steht das Feld nicht mehr dort.</summary>
    function Overpainted(const AHit: TAtlasPinHit; AEditor: Pointer; const ALine: TRect): Boolean;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasDebugPin }

class function TAtlasDebugPin.Create(const AProject, AFileName: string; ALine: Integer;
  const AExpression: string): TAtlasDebugPin;
begin
  Result.Project := AProject;
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.Expression := Trim(AExpression);
end;

end.
