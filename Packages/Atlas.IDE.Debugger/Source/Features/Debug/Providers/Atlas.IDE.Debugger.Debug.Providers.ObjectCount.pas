/// <summary>Logik der Objektzählung für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik der Objektzählung für das Hosting (#3093): füllt TAtlasDebugObjectCountLogic mit TAtlasObjectCounter und
/// TAtlasObjectCountCompare (Root) und legt sie in TAtlasDebugObjectCountSlot ab.</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.ObjectCount;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.ObjectCount;

/// <summary>Logik der Objektzählung aus Root.</summary>
function ObjectCountLogic: TAtlasDebugObjectCountLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseObjectCountLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseObjectCountLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic,
  Atlas.IDE.Debugger.Debug.Internals.ObjectCount;

/// <summary>Einmal zählen; der Zähler lebt nur für diese Zählung.</summary>
function CountOnce(const AMemory: IAtlasProcessMemory): TAtlasObjectCount;
var
  mCounter: TAtlasObjectCounter;
begin
  mCounter := TAtlasObjectCounter.Create(AMemory);
  try
    Result := mCounter.Run;
  finally
    mCounter.Free;
  end;
end;

function ObjectCountLogic: TAtlasDebugObjectCountLogic;
begin
  Result := Default(TAtlasDebugObjectCountLogic);
  Result.Count :=
    function(const AMemory: IAtlasProcessMemory): TAtlasObjectCount
    begin
      Result := CountOnce(AMemory);
    end;
  Result.Rows :=
    function(const ABase, ACurrent: TAtlasObjectCount; AHasBase: Boolean;
      const AFilter: string): TArray<TAtlasObjectCountRow>
    begin
      Result := TAtlasObjectCountCompare.Rows(ABase, ACurrent, AHasBase, AFilter);
    end;
end;

procedure UseObjectCountLogic;
begin
  TAtlasDebugObjectCountSlot.Use(ObjectCountLogic);
end;

procedure ReleaseObjectCountLogic;
begin
  TAtlasDebugObjectCountSlot.Release;
end;

end.
