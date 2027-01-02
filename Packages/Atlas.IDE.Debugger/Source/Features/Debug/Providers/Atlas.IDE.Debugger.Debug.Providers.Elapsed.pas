/// <summary>Logik der verstrichenen Zeit für das Hosting, umgesetzt mit den Internals des Features (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.Elapsed;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Elapsed;

type
  /// <summary>Setzt IAtlasDebugElapsedLogic um.</summary>
  TAtlasDebugElapsedLogic = class(TInterfacedObject, IAtlasDebugElapsedLogic)
  public
    /// <inheritdoc/>
    function NewElapsed: IAtlasElapsed;
    /// <inheritdoc/>
    function ElapsedHistoryLine(const AEntry: TAtlasElapsedEntry; const ANoSource: string): string;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.Elapsed;

{ TAtlasDebugElapsedLogic }

function TAtlasDebugElapsedLogic.NewElapsed: IAtlasElapsed;
begin
  Result := TAtlasElapsed.Create;
end;

function TAtlasDebugElapsedLogic.ElapsedHistoryLine(const AEntry: TAtlasElapsedEntry; const ANoSource: string): string;
begin
  Result := TAtlasElapsed.HistoryLine(AEntry, ANoSource);
end;

end.
