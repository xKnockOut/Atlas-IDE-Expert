/// <summary>Logik der Etiketten an Haltepunkten für das Hosting, umgesetzt mit den Internals des Features
/// (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.BreakpointTags;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.BreakpointTags;

type
  /// <summary>Setzt IAtlasBreakpointTagsLogic um.</summary>
  TAtlasBreakpointTagsLogic = class(TInterfacedObject, IAtlasBreakpointTagsLogic)
  public
    /// <inheritdoc/>
    function Load(AValue: string): IAtlasBreakpointTagStore;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointTags;

{ TAtlasBreakpointTagsLogic }

function TAtlasBreakpointTagsLogic.Load(AValue: string): IAtlasBreakpointTagStore;
begin
  Result := TAtlasBreakpointTagStore.Load(AValue);
end;

end.
