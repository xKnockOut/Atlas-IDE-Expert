/// <summary>„Bis hier ausführen“ als Datentypen, Verträge und Logik für das Hosting.</summary>
/// <remarks>
/// „Bis hier ausführen“ (#851) als Datentypen und Verträge für Logik und Hosting (#3093). Codezeilen erkennen,
/// Haltepunkte ab- und wieder einschalten und den Zustand ablegen rechnet Atlas.IDE.Debugger.Debug.RunTo; das Hosting
/// erreicht das über TAtlasRunToLogic (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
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

  /// <summary>Ausführbarer Code an ALine (ab 0) im Text AText?</summary>
  TAtlasRunToCodeLine = reference to function(const AText: string; ALine: Integer): Boolean;
  /// <summary>Aktive Haltepunkte aus AStates außer an AFileName/ALine.</summary>
  TAtlasRunToDisable = reference to function(const AStates: TAtlasBreakpointStates; const AFileName: string;
    ALine: Integer): TAtlasBreakpointStates;
  /// <summary>AStates ohne die Einträge an den Stellen in ADone.</summary>
  TAtlasRunToWithout = reference to function(const AStates, ADone: TAtlasBreakpointStates): TAtlasBreakpointStates;
  /// <summary>Zustand lesen; False bei fremdem Format oder ohne Ziel.</summary>
  TAtlasRunToParse = reference to function(const AJson: string; out AState: TAtlasRunToState): Boolean;

  /// <summary>Logik von „Bis hier ausführen“ für das Hosting.</summary>
  TAtlasRunToLogic = record
    CodeLine: TAtlasRunToCodeLine;
    /// <summary>Codezeilen des Textes für wiederholte Fragen.</summary>
    CodeOf: TFunc<string, IAtlasRunToCode>;
    ToDisable: TAtlasRunToDisable;
    Without: TAtlasRunToWithout;
    ToJson: TFunc<TAtlasRunToState, string>;
    Parse: TAtlasRunToParse;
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
