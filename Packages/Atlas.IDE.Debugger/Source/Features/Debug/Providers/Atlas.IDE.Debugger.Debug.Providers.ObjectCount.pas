/// <summary>Logik der Objektzählung für das Hosting, umgesetzt mit den Internals des Features (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.ObjectCount;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.ObjectCount,
  Atlas.IDE.Debugger.Debug.Contract;

type
  /// <summary>Setzt IAtlasDebugObjectCountLogic um.</summary>
  TAtlasDebugObjectCountLogic = class(TInterfacedObject, IAtlasDebugObjectCountLogic)
  public
    /// <inheritdoc/>
    function Count(const AMemory: IAtlasProcessMemory): TAtlasObjectCount;
    /// <inheritdoc/>
    function Rows(const ABase, ACurrent: TAtlasObjectCount; AHasBase: Boolean;
      const AFilter: string): TArray<TAtlasObjectCountRow>;
  end;

implementation

uses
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

{ TAtlasDebugObjectCountLogic }

function TAtlasDebugObjectCountLogic.Count(const AMemory: IAtlasProcessMemory): TAtlasObjectCount;
begin
  Result := CountOnce(AMemory);
end;

function TAtlasDebugObjectCountLogic.Rows(const ABase, ACurrent: TAtlasObjectCount; AHasBase: Boolean;
  const AFilter: string): TArray<TAtlasObjectCountRow>;
begin
  Result := TAtlasObjectCountCompare.Rows(ABase, ACurrent, AHasBase, AFilter);
end;

end.
