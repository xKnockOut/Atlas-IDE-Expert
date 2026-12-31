/// <summary>Logik des Speicherverlaufs für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik des Speicherverlaufs (#858) für das Hosting (#3093): füllt TAtlasDebugMemoryLogic mit
/// Atlas.IDE.Debugger.Debug.Internals.MemoryTimeline (Root).</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.Memory;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Memory;

/// <summary>Logik aus Root.</summary>
function MemoryLogic: TAtlasDebugMemoryLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseMemoryLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseMemoryLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.RunLogic,
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Internals.MemoryTimeline;

function MemoryLogic: TAtlasDebugMemoryLogic;
begin
  Result.NewTimeline :=
    function: IAtlasMemoryTimeline
    begin
      Result := TAtlasMemoryTimeline.Create;
    end;
  Result.Bytes :=
    function(AValue: Int64; const AFormat: TFormatSettings): string
    begin
      Result := TAtlasMemoryFormat.Bytes(AValue, AFormat);
    end;
  Result.Value :=
    function(ASeries: TAtlasMemorySeries; AValue: Int64; const AFormat: TFormatSettings): string
    begin
      Result := TAtlasMemoryFormat.Value(ASeries, AValue, AFormat);
    end;
  Result.Signed :=
    function(ASeries: TAtlasMemorySeries; AValue: Int64; const AFormat: TFormatSettings): string
    begin
      Result := TAtlasMemoryFormat.Signed(ASeries, AValue, AFormat);
    end;
end;

procedure UseMemoryLogic;
begin
  TAtlasDebugMemorySlot.Use(MemoryLogic);
end;

procedure ReleaseMemoryLogic;
begin
  TAtlasDebugMemorySlot.Release;
end;

end.
