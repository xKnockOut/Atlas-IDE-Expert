/// <summary>Logik der Etiketten an Haltepunkten für das Hosting: setzt die Logik aus der Root und nimmt sie beim
/// Abmelden zurück.</summary>
/// <remarks>
/// Logik der Etiketten an Haltepunkten für das Hosting (#3093): füllt TAtlasBreakpointTagsLogic aus
/// Atlas.IDE.Debugger.Debug.Contract.BreakpointTags mit der Root
/// (Atlas.IDE.Debugger.Debug.Internals.BreakpointTags) und legt sie in Atlas.IDE.Debugger.Debug.Hosting.Logic ab.</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.BreakpointTags;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.BreakpointTags;

/// <summary>Logik aus Root.</summary>
function BreakpointTagsLogic: TAtlasBreakpointTagsLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseBreakpointTagsLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseBreakpointTagsLogic;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointTags;

function BreakpointTagsLogic: TAtlasBreakpointTagsLogic;
begin
  Result.Load :=
    function(AValue: string): IAtlasBreakpointTagStore
    begin
      Result := TAtlasBreakpointTagStore.Load(AValue);
    end;
end;

procedure UseBreakpointTagsLogic;
begin
  TAtlasDebugBreakpointTagsSlot.Use(BreakpointTagsLogic);
end;

procedure ReleaseBreakpointTagsLogic;
begin
  TAtlasDebugBreakpointTagsSlot.Release;
end;

end.
