/// <summary>Prozesse im Debugger der IDE; die Entscheidung lässt sie aus.</summary>
/// <remarks>
/// Laufendes Programm vor dem Build beenden (#551): Prozesse im Debugger der IDE. Sie bleiben unberührt; die
/// Entscheidung (Atlas.IDE.Build.RunningProgram.Internals.Plan) lässt sie aus.</remarks>
unit Atlas.IDE.Build.RunningProgram.Hosting.Debugger;

interface

type
  TAtlasIdeDebuggedProcesses = class
  public
    /// <summary>Kennungen der Prozesse, die der Debugger der IDE gerade führt.</summary>
    class function Pids: TArray<Cardinal>; static;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI;

{ TAtlasIdeDebuggedProcesses }

class function TAtlasIdeDebuggedProcesses.Pids: TArray<Cardinal>;
var
  mServices: IOTADebuggerServices;
  mIndex: Integer;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, IOTADebuggerServices, mServices) then
  begin
    Exit;
  end;
  for mIndex := 0 to mServices.ProcessCount - 1 do
  begin
    Result := Result + [Cardinal(mServices.Processes[mIndex].ProcessId)];
  end;
end;

end.
