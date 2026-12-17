/// <summary>Haltepunkte, die nicht greifen werden, als Datentypen und Logik für das Hosting.</summary>
/// <remarks>
/// Haltepunkte, die nicht greifen werden (#577), als Datentypen für Logik und Hosting (#3093). Die Prüfung rechnet
/// Atlas.IDE.Debugger.Debug.BreakpointCheck; das Hosting erreicht sie über TAtlasBreakpointCheckLogic
/// (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.BreakpointCheck;

interface

uses
  System.SysUtils,
  System.JSON;

const
  /// <summary>Serverbefehl der Prüfung.</summary>
  cAtlasBreakpointCheckCommand = 'atlas.server.breakpointCheck';

type
  {$SCOPEDENUMS ON}
  TAtlasBreakpointReason = (NoCode, Inactive, NoDebugInfo, NotInProject, Unreadable);
  {$SCOPEDENUMS OFF}

  /// <summary>Ein aktiver Quelltext-Haltepunkt: Datei, URI für den Server und Zeile ab 0.</summary>
  TAtlasBreakpointSpot = record
    FileName: string;
    Uri: string;
    Line: Integer;
    /// <summary>Stelle eines Haltepunkts: Datei, Adresse der Datei für den Server und Zeile.</summary>
    class function Create(const AFileName, AUri: string; ALine: Integer): TAtlasBreakpointSpot; static;
  end;

  TAtlasBreakpointSpots = TArray<TAtlasBreakpointSpot>;

  TAtlasBreakpointProblem = record
    FileName: string;
    /// <summary>Zeile ab 0.</summary>
    Line: Integer;
    Reason: TAtlasBreakpointReason;
    /// <summary>Bedingung des Zweigs, Herkunft von $D- bzw. ''.</summary>
    Detail: string;
    /// <summary>Nächste Zeile mit Code (ab 0) bei NoCode; -1 ohne.</summary>
    NextLine: Integer;
    /// <summary>Lässt sich der Haltepunkt auf die nächste Codezeile verschieben?</summary>
    function CanMove: Boolean;
  end;

  TAtlasBreakpointProblems = TArray<TAtlasBreakpointProblem>;

  /// <summary>Antwort des Servers lesen; False bei fremdem Format.</summary>
  TAtlasBreakpointReadAnswer = reference to function(AJson: TJSONValue; const ASpots: TAtlasBreakpointSpots;
    out AProblems: TAtlasBreakpointProblems): Boolean;
  /// <summary>Gehört AFileName sicher nicht zum gestarteten Projekt?</summary>
  TAtlasBreakpointNotInProject = reference to function(const AFileName, ALaunchFolder: string; AInLaunched,
    AInOther: Boolean): Boolean;

  /// <summary>Logik der Prüfung für das Hosting (Composition füllt sie mit
  /// Atlas.IDE.Debugger.Debug.BreakpointCheck).</summary>
  TAtlasBreakpointCheckLogic = record
    /// <summary>JSON-Argumente für cAtlasBreakpointCheckCommand.</summary>
    Arguments: TFunc<TAtlasBreakpointSpots, string>;
    /// <summary>Antwort lesen.</summary>
    ReadAnswer: TAtlasBreakpointReadAnswer;
    /// <summary>Nicht im gestarteten Projekt?</summary>
    NotInProject: TAtlasBreakpointNotInProject;
    /// <summary>Problem für einen Haltepunkt außerhalb des Projekts.</summary>
    NotInProjectProblem: TFunc<TAtlasBreakpointSpot, TAtlasBreakpointProblem>;
    /// <summary>Nach Datei und Zeile sortiert, je Stelle das erste Problem.</summary>
    Sorted: TFunc<TAtlasBreakpointProblems, TAtlasBreakpointProblems>;
    /// <summary>Anzahl verschiebbarer Probleme.</summary>
    Movable: TFunc<TAtlasBreakpointProblems, Integer>;
  end;

implementation

{ TAtlasBreakpointSpot }

class function TAtlasBreakpointSpot.Create(const AFileName, AUri: string; ALine: Integer): TAtlasBreakpointSpot;
begin
  Result.FileName := AFileName;
  Result.Uri := AUri;
  Result.Line := ALine;
end;

{ TAtlasBreakpointProblem }

function TAtlasBreakpointProblem.CanMove: Boolean;
begin
  Result := (Reason = TAtlasBreakpointReason.NoCode) and (NextLine > Line);
end;

end.
