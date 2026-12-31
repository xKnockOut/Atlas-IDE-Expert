/// <summary>Logik der Debug-Sitzung für das Hosting, umgesetzt mit den Internals des Features (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.Session;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Session,
  Atlas.IDE.Debugger.Debug.Contract;

type
  /// <summary>Setzt IAtlasDebugSessionLogic um.</summary>
  TAtlasDebugSessionLogic = class(TInterfacedObject, IAtlasDebugSessionLogic)
  public
    /// <inheritdoc/>
    function NewPhases(const ATarget: IAtlasDebugTarget): IAtlasDebugPhases;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.Phases;

{ TAtlasDebugSessionLogic }

function TAtlasDebugSessionLogic.NewPhases(const ATarget: IAtlasDebugTarget): IAtlasDebugPhases;
begin
  Result := TAtlasDebugPhases.Create(ATarget);
end;

end.
