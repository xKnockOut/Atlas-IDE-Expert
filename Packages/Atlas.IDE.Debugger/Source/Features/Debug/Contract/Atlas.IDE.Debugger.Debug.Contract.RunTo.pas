/// <summary>„Bis hier ausführen“ als Datentypen, Verträge und Logik für das Hosting (#851, #3093).</summary>
/// <remarks>Codezeilen erkennen, Haltepunkte ab- und wieder einschalten und den Zustand ablegen rechnet
/// Atlas.IDE.Debugger.Debug.Internals.RunTo; das Hosting erreicht das über IAtlasRunToLogic
/// (Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.RunTo;

interface

uses
  System.SysUtils;

const
  /// <summary>Gruppe der einmaligen Haltepunkte (in der Haltepunktliste der IDE sichtbar).</summary>
  cAtlasRunToOnceGroup = 'Atlas.Einmalig';

type
  /// <summary>Haltepunkt an Datei und Zeile (ab 0) mit seinem Aktiv-Zustand.</summary>
  TAtlasBreakpointState = record
    FileName: string;
    Line: Integer;
    Enabled: Boolean;
    /// <summary>Stand eines Haltepunkts in AFileName an ALine, ein- oder ausgeschaltet.</summary>
    class function Create(const AFileName: string; ALine: Integer; AEnabled: Boolean): TAtlasBreakpointState; static;
  end;

  TAtlasBreakpointStates = TArray<TAtlasBreakpointState>;

  /// <summary>Was Atlas für einen Lauf „bis hier“ geändert hat.</summary>
  TAtlasRunToState = record
    /// <summary>Ziel: Datei und Zeile (ab 0); '' ohne Lauf.</summary>
    FileName: string;
    Line: Integer;
    /// <summary>Hat Atlas den Haltepunkt am Ziel angelegt (sonst stand dort schon einer)?</summary>
    Created: Boolean;
    /// <summary>Geänderte Haltepunkte mit ihrem Zustand vorher.</summary>
    Changed: TAtlasBreakpointStates;
    /// <summary>Läuft ein „Bis hier ausführen“ mit abgeschalteten Haltepunkten?</summary>
    function Active: Boolean;
  end;

  /// <summary>Codezeilen eines Textes, einmal gelesen.</summary>
  IAtlasRunToCode = interface
    ['{6D18A3F5-0C47-4B92-9E3B-58F1A2C7D640}']
    /// <summary>Ausführbarer Code an ALine (ab 0)?</summary>
    function IsCode(ALine: Integer): Boolean;
  end;

  /// <summary>Logik von „Bis hier ausführen“ für das Hosting.</summary>
  IAtlasRunToLogic = interface
    ['{4A5110E1-B279-46CC-B8A6-8DF93A65B36A}']
    /// <summary>Ausführbarer Code an ALine (ab 0) im Text AText?</summary>
    function CodeLine(const AText: string; ALine: Integer): Boolean;
    /// <summary>Codezeilen des Textes für wiederholte Fragen.</summary>
    function CodeOf(AValue: string): IAtlasRunToCode;
    /// <summary>Aktive Haltepunkte aus AStates außer an AFileName/ALine.</summary>
    function ToDisable(const AStates: TAtlasBreakpointStates; const AFileName: string;
      ALine: Integer): TAtlasBreakpointStates;
    /// <summary>Was von AState nach dem Zurücksetzen bleibt; ADone sind die gefundenen Haltepunkte. Nach einem Lauf
    /// dieser IDE nichts: Was fehlt, hat der Benutzer gelöscht. AFromFile (Rest nach einem Absturz): was noch fehlt,
    /// wartet, bis die IDE ihre Haltepunkte geladen hat.</summary>
    function AfterRestore(const AState: TAtlasRunToState; const ADone: TAtlasBreakpointStates;
      AFromFile: Boolean): TAtlasRunToState;
    /// <summary>Zustand als JSON-Text zum Ablegen.</summary>
    function ToJson(AValue: TAtlasRunToState): string;
    /// <summary>Zustand lesen; False bei fremdem Format oder ohne Ziel.</summary>
    function Parse(const AJson: string; out AState: TAtlasRunToState): Boolean;
  end;

implementation

{ TAtlasBreakpointState }

class function TAtlasBreakpointState.Create(const AFileName: string; ALine: Integer;
  AEnabled: Boolean): TAtlasBreakpointState;
begin
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.Enabled := AEnabled;
end;

{ TAtlasRunToState }

function TAtlasRunToState.Active: Boolean;
begin
  Result := FileName <> '';
end;

end.
