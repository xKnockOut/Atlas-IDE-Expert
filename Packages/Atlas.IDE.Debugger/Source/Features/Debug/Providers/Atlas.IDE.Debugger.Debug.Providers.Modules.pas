/// <summary>Logik der Module für das Hosting, umgesetzt mit den Internals des Features (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.Modules;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Modules,
  Atlas.IDE.Debugger.Debug.Contract.CallStack;

type
  /// <summary>Setzt IAtlasDebugModulesLogic um.</summary>
  TAtlasDebugModulesLogic = class(TInterfacedObject, IAtlasDebugModulesLogic)
  public
    /// <inheritdoc/>
    function ResolveModule(const AMessage: string; const AFrames: TAtlasDebugFrames;
      const AModules: TAtlasDebugModuleList; const AEnvironment: TAtlasDebugModuleEnvironment): TAtlasDebugFaultModule;
    /// <inheritdoc/>
    function LoadedModules(AProcessId: Cardinal): TAtlasDebugModuleList;
  end;

implementation

uses
{$IFDEF MSWINDOWS}
  Atlas.IDE.Debugger.Debug.Internals.ModuleSnapshot,
{$ENDIF}
  Atlas.IDE.Debugger.Debug.Internals.Modules;

{ TAtlasDebugModulesLogic }

function TAtlasDebugModulesLogic.ResolveModule(const AMessage: string; const AFrames: TAtlasDebugFrames;
  const AModules: TAtlasDebugModuleList; const AEnvironment: TAtlasDebugModuleEnvironment): TAtlasDebugFaultModule;
begin
  Result := TAtlasDebugModuleMap.Resolve(AMessage, AFrames, AModules, AEnvironment);
end;

function TAtlasDebugModulesLogic.LoadedModules(AProcessId: Cardinal): TAtlasDebugModuleList;
begin
{$IFDEF MSWINDOWS}
  Result := TAtlasModuleSnapshot.Read(AProcessId);
{$ELSE}
  Result := nil;
{$ENDIF}
end;

end.
