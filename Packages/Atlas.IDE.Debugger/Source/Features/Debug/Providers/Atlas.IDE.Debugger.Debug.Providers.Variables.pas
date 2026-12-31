/// <summary>Logik des Fensters „Variablen“ für das Hosting, umgesetzt mit den Internals des Features (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.Variables;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Variables,
  Atlas.IDE.Debugger.Debug.Contract.Evaluate;

type
  /// <summary>Setzt IAtlasDebugVariablesLogic um.</summary>
  TAtlasDebugVariablesLogic = class(TInterfacedObject, IAtlasDebugVariablesLogic)
  public
    /// <inheritdoc/>
    function Arguments(const AUri: string; ALine, APreviousLine: Integer): string;
    /// <inheritdoc/>
    function ReadAnswerText(const AText: string; out AAnswer: TAtlasVariablesAnswer): Boolean;
    /// <inheritdoc/>
    function PlaceFromFrame(const ARoutine, AFileName: string): TAtlasWatchPlace;
    /// <inheritdoc/>
    function Arrange(const AWatches: TAtlasScopedWatches; const APlace: TAtlasWatchPlace;
      AEnabled, AShowHidden: Boolean): TAtlasWatchArrangement;
    /// <inheritdoc/>
    function Status(const ASearch: IAtlasVariableSearch; ATab: TAtlasVariablesTab; ACount: Integer;
      ASearchDone, AHasServer: Boolean): TAtlasVariablesStatus;
    /// <inheritdoc/>
    function PreviousLine(const APreviousFile: string; APreviousLine: Integer; const AFileName: string): Integer;
    /// <inheritdoc/>
    function CanAddWatch(const AWatches: IAtlasEvalList; const AExpression: string): Boolean;
    /// <inheritdoc/>
    function NewSearch: IAtlasVariableSearch;
    /// <inheritdoc/>
    function NewWatchStore(ALimit: Integer): IAtlasWatchStore;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.Variables,
  Atlas.IDE.Debugger.Debug.Internals.VariablesFlow,
  Atlas.IDE.Debugger.Debug.Internals.WatchScopes,
  Atlas.IDE.Debugger.Debug.Internals.WatchStore;

{ TAtlasDebugVariablesLogic }

function TAtlasDebugVariablesLogic.Arguments(const AUri: string; ALine, APreviousLine: Integer): string;
begin
  Result := TAtlasVariables.Arguments(AUri, ALine, APreviousLine);
end;

function TAtlasDebugVariablesLogic.ReadAnswerText(const AText: string; out AAnswer: TAtlasVariablesAnswer): Boolean;
begin
  Result := TAtlasVariables.ReadAnswerText(AText, AAnswer);
end;

function TAtlasDebugVariablesLogic.PlaceFromFrame(const ARoutine, AFileName: string): TAtlasWatchPlace;
begin
  Result := TAtlasWatchScopes.PlaceFromFrame(ARoutine, AFileName);
end;

function TAtlasDebugVariablesLogic.Arrange(const AWatches: TAtlasScopedWatches; const APlace: TAtlasWatchPlace;
  AEnabled, AShowHidden: Boolean): TAtlasWatchArrangement;
begin
  Result := TAtlasWatchArrange.Arrange(AWatches, APlace, AEnabled, AShowHidden);
end;

function TAtlasDebugVariablesLogic.Status(const ASearch: IAtlasVariableSearch; ATab: TAtlasVariablesTab;
  ACount: Integer; ASearchDone, AHasServer: Boolean): TAtlasVariablesStatus;
begin
  Result := TAtlasVariablesFlow.Status(ASearch, ATab, ACount, ASearchDone, AHasServer);
end;

function TAtlasDebugVariablesLogic.PreviousLine(const APreviousFile: string; APreviousLine: Integer;
  const AFileName: string): Integer;
begin
  Result := TAtlasVariablesFlow.PreviousLine(APreviousFile, APreviousLine, AFileName);
end;

function TAtlasDebugVariablesLogic.CanAddWatch(const AWatches: IAtlasEvalList; const AExpression: string): Boolean;
begin
  Result := TAtlasVariablesFlow.CanAddWatch(AWatches, AExpression);
end;

function TAtlasDebugVariablesLogic.NewSearch: IAtlasVariableSearch;
begin
  Result := TAtlasVariableSearch.Create;
end;

function TAtlasDebugVariablesLogic.NewWatchStore(ALimit: Integer): IAtlasWatchStore;
begin
  Result := TAtlasWatchStore.Create(ALimit);
end;

end.
