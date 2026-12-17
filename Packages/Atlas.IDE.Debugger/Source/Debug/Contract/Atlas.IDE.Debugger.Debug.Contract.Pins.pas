/// <summary>Angeheftete Debug-Werte als Vertrag: Eintrag, Klickfläche, IAtlasDebugPins und Logik.</summary>
/// <remarks>
/// Angeheftete Debug-Werte (#526) als Vertrag zwischen Logik und Hosting (#3093): Eintrag, Klickfläche und
/// IAtlasDebugPins. Umgesetzt in Atlas.IDE.Debugger.Debug.Pins und .PinsFlow; das Hosting erreicht diese Logik über
/// TAtlasDebugPinsLogic (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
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
    /// <summary>Schlüssel ohne Groß-/Kleinschreibung bei Projekt und Datei.</summary>
    function Key: string;
  end;

  TAtlasDebugPinList = TArray<TAtlasDebugPin>;

  /// <summary>Kreuz eines gezeichneten Felds, für den Klick.</summary>
  TAtlasPinHit = record
    Pin: TAtlasDebugPin;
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

  /// <summary>Neue, leere Liste.</summary>
  TAtlasDebugPinsFactory = reference to function: IAtlasDebugPins;
  /// <summary>Gilt der Halt AStop noch: Felder sichtbar, kein neuer Halt (AStopCount), Thread steht?</summary>
  TAtlasPinsStillStopped = reference to function(AVisible: Boolean; AStop, AStopCount: Integer;
    AHasThread: Boolean): Boolean;
  /// <summary>Nicht angeheftet, weil das Projekt schon ACount Einträge hat: Grenze melden?</summary>
  TAtlasPinsReportLimit = reference to function(AAdded: Boolean; ACount: Integer): Boolean;
  /// <summary>„Anheften“ anbieten: Teil läuft und der Wert hat einen Ausdruck.</summary>
  TAtlasPinsCanOffer = reference to function(AStarted: Boolean; const AExpression: string): Boolean;
  /// <summary>Einträge an Zeile ALine (1-basiert) aus APins, in ihrer Reihenfolge.</summary>
  TAtlasPinsOnLine = reference to function(const APins: TAtlasDebugPinList; ALine: Integer): TAtlasDebugPinList;
  /// <summary>Kann ein Mausklick ein Feld lösen: linke Taste ohne Umschalt, Strg, Alt, Felder sichtbar?</summary>
  TAtlasPinsWantsClick = reference to function(ALeft, AModifier, AVisible: Boolean): Boolean;
  /// <summary>Kreuz unter APoint; bei Überlappung gewinnt das zuletzt gezeichnete.</summary>
  TAtlasPinsHitAt = reference to function(const AHits: TAtlasPinHits; const APoint: TPoint;
    out APin: TAtlasDebugPin): Boolean;

  /// <summary>Logik der angehefteten Werte für das Hosting.</summary>
  TAtlasDebugPinsLogic = record
    NewPins: TAtlasDebugPinsFactory;
    StillStopped: TAtlasPinsStillStopped;
    ReportLimit: TAtlasPinsReportLimit;
    CanOffer: TAtlasPinsCanOffer;
    OnLine: TAtlasPinsOnLine;
    WantsClick: TAtlasPinsWantsClick;
    HitAt: TAtlasPinsHitAt;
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

function TAtlasDebugPin.Key: string;
begin
  Result := AnsiLowerCase(Project) + #0 + AnsiLowerCase(FileName) + #0 + IntToStr(Line) + #0 + Expression;
end;

end.
