/// <summary>Logik des Fensters „Variablen“ für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik des Fensters „Variablen“ für das Hosting (#3093): füllt TAtlasDebugVariablesLogic mit TAtlasVariables,
/// TAtlasVariableSearch, TAtlasVariablesFlow, TAtlasWatchScopes, TAtlasWatchArrange und TAtlasWatchStore (Root) und
/// legt sie in TAtlasDebugVariablesSlot ab.</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.Variables;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Variables;

/// <summary>Logik des Fensters „Variablen“ aus Root.</summary>
function VariablesLogic: TAtlasDebugVariablesLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseVariablesLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseVariablesLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Contract.Evaluate,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic,
  Atlas.IDE.Debugger.Debug.Internals.Variables,
  Atlas.IDE.Debugger.Debug.Internals.VariablesFlow,
  Atlas.IDE.Debugger.Debug.Internals.WatchScopes,
  Atlas.IDE.Debugger.Debug.Internals.WatchStore;

/// <summary>Anfrage an den Server und Ort des Halts.</summary>
procedure FillServer(var ALogic: TAtlasDebugVariablesLogic);
begin
  ALogic.Arguments :=
    function(const AUri: string; ALine, APreviousLine: Integer): string
    begin
      Result := TAtlasVariables.Arguments(AUri, ALine, APreviousLine);
    end;
  ALogic.ReadAnswerText :=
    function(const AText: string; out AAnswer: TAtlasVariablesAnswer): Boolean
    begin
      Result := TAtlasVariables.ReadAnswerText(AText, AAnswer);
    end;
  ALogic.PlaceFromFrame :=
    function(const ARoutine, AFileName: string): TAtlasWatchPlace
    begin
      Result := TAtlasWatchScopes.PlaceFromFrame(ARoutine, AFileName);
    end;
  ALogic.PreviousLine :=
    function(const APreviousFile: string; APreviousLine: Integer; const AFileName: string): Integer
    begin
      Result := TAtlasVariablesFlow.PreviousLine(APreviousFile, APreviousLine, AFileName);
    end;
end;

/// <summary>Überwachungen, Suche und Stand unten im Fenster.</summary>
procedure FillWatches(var ALogic: TAtlasDebugVariablesLogic);
begin
  ALogic.Arrange :=
    function(const AWatches: TAtlasScopedWatches; const APlace: TAtlasWatchPlace;
      AEnabled, AShowHidden: Boolean): TAtlasWatchArrangement
    begin
      Result := TAtlasWatchArrange.Arrange(AWatches, APlace, AEnabled, AShowHidden);
    end;
  ALogic.Status :=
    function(const ASearch: IAtlasVariableSearch; ATab: TAtlasVariablesTab; ACount: Integer;
      ASearchDone, AHasServer: Boolean): TAtlasVariablesStatus
    begin
      Result := TAtlasVariablesFlow.Status(ASearch, ATab, ACount, ASearchDone, AHasServer);
    end;
  ALogic.CanAddWatch :=
    function(const AWatches: IAtlasEvalList; const AExpression: string): Boolean
    begin
      Result := TAtlasVariablesFlow.CanAddWatch(AWatches, AExpression);
    end;
  ALogic.NewSearch :=
    function: IAtlasVariableSearch
    begin
      Result := TAtlasVariableSearch.Create;
    end;
  ALogic.NewWatchStore :=
    function(ALimit: Integer): IAtlasWatchStore
    begin
      Result := TAtlasWatchStore.Create(ALimit);
    end;
end;

function VariablesLogic: TAtlasDebugVariablesLogic;
begin
  Result := Default(TAtlasDebugVariablesLogic);
  FillServer(Result);
  FillWatches(Result);
end;

procedure UseVariablesLogic;
begin
  TAtlasDebugVariablesSlot.Use(VariablesLogic);
end;

procedure ReleaseVariablesLogic;
begin
  TAtlasDebugVariablesSlot.Release;
end;

end.
