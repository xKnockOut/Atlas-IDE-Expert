/// <summary>Haltepunkte, die nicht greifen werden, als Datentypen und Logik für das Hosting (#577, #3093).</summary>
/// <remarks>Die Prüfung rechnet Atlas.IDE.Debugger.Debug.Internals.BreakpointCheck; das Hosting erreicht sie über
/// IAtlasBreakpointCheckLogic (Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic).</remarks>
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

  /// <summary>Logik der Prüfung für das Hosting (Composition füllt sie mit
  /// Atlas.IDE.Debugger.Debug.Internals.BreakpointCheck).</summary>
  IAtlasBreakpointCheckLogic = interface
    ['{AEAD5F44-74E8-4546-B114-52EB46CD52EB}']
    /// <summary>JSON-Argumente für cAtlasBreakpointCheckCommand.</summary>
    function Arguments(AValue: TAtlasBreakpointSpots): string;
    /// <summary>Antwort lesen.</summary>
    function ReadAnswer(AJson: TJSONValue; const ASpots: TAtlasBreakpointSpots;
      out AProblems: TAtlasBreakpointProblems): Boolean;
    /// <summary>Nicht im gestarteten Projekt?</summary>
    function NotInProject(const AFileName, ALaunchFolder: string; AInLaunched, AInOther: Boolean): Boolean;
    /// <summary>Problem für einen Haltepunkt außerhalb des Projekts.</summary>
    function NotInProjectProblem(AValue: TAtlasBreakpointSpot): TAtlasBreakpointProblem;
    /// <summary>Nach Datei und Zeile sortiert, je Stelle das erste Problem.</summary>
    function Sorted(AValue: TAtlasBreakpointProblems): TAtlasBreakpointProblems;
    /// <summary>Anzahl verschiebbarer Probleme.</summary>
    function Movable(AValue: TAtlasBreakpointProblems): Integer;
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
