/// <summary>Logik der Prüfung der Haltepunkte für das Hosting, umgesetzt mit den Internals des Features
/// (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.BreakpointCheck;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.BreakpointCheck,
  System.JSON;

type
  /// <summary>Setzt IAtlasBreakpointCheckLogic um.</summary>
  TAtlasBreakpointCheckLogic = class(TInterfacedObject, IAtlasBreakpointCheckLogic)
  public
    /// <inheritdoc/>
    function Arguments(AValue: TAtlasBreakpointSpots): string;
    /// <inheritdoc/>
    function ReadAnswer(AJson: TJSONValue; const ASpots: TAtlasBreakpointSpots;
      out AProblems: TAtlasBreakpointProblems): Boolean;
    /// <inheritdoc/>
    function NotInProject(const AFileName, ALaunchFolder: string; AInLaunched, AInOther: Boolean): Boolean;
    /// <inheritdoc/>
    function NotInProjectProblem(AValue: TAtlasBreakpointSpot): TAtlasBreakpointProblem;
    /// <inheritdoc/>
    function Sorted(AValue: TAtlasBreakpointProblems): TAtlasBreakpointProblems;
    /// <inheritdoc/>
    function Movable(AValue: TAtlasBreakpointProblems): Integer;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointCheck;

{ TAtlasBreakpointCheckLogic }

function TAtlasBreakpointCheckLogic.Arguments(AValue: TAtlasBreakpointSpots): string;
begin
  Result := TAtlasBreakpointCheck.Arguments(AValue);
end;

function TAtlasBreakpointCheckLogic.ReadAnswer(AJson: TJSONValue; const ASpots: TAtlasBreakpointSpots;
  out AProblems: TAtlasBreakpointProblems): Boolean;
begin
  Result := TAtlasBreakpointCheck.ReadAnswer(AJson, ASpots, AProblems);
end;

function TAtlasBreakpointCheckLogic.NotInProject(const AFileName, ALaunchFolder: string;
  AInLaunched, AInOther: Boolean): Boolean;
begin
  Result := TAtlasBreakpointCheck.NotInProject(AFileName, ALaunchFolder, AInLaunched, AInOther);
end;

function TAtlasBreakpointCheckLogic.NotInProjectProblem(AValue: TAtlasBreakpointSpot): TAtlasBreakpointProblem;
begin
  Result := TAtlasBreakpointCheck.NotInProjectProblem(AValue);
end;

function TAtlasBreakpointCheckLogic.Sorted(AValue: TAtlasBreakpointProblems): TAtlasBreakpointProblems;
begin
  Result := TAtlasBreakpointCheck.Sorted(AValue);
end;

function TAtlasBreakpointCheckLogic.Movable(AValue: TAtlasBreakpointProblems): Integer;
begin
  Result := TAtlasBreakpointCheck.Movable(AValue);
end;

end.
