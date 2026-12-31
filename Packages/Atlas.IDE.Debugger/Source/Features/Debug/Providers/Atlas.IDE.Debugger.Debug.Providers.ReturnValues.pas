/// <summary>Logik der Rückgabewerte für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik der Rückgabewerte für das Hosting (#3093): füllt TAtlasDebugReturnValuesLogic mit TAtlasReturnValues und
/// TAtlasReturnFlow (Root) und legt sie in TAtlasDebugReturnValuesSlot ab.</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.ReturnValues;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.ReturnValues;

/// <summary>Logik der Rückgabewerte aus Root.</summary>
function ReturnValuesLogic: TAtlasDebugReturnValuesLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseReturnValuesLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseReturnValuesLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Contract.StepInto,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic,
  Atlas.IDE.Debugger.Debug.Internals.ReturnValues,
  Atlas.IDE.Debugger.Debug.Internals.ReturnFlow;

/// <summary>Verlauf und Ablauf.</summary>
procedure FillState(var ALogic: TAtlasDebugReturnValuesLogic);
begin
  ALogic.NewValues :=
    function: IAtlasReturnValues
    begin
      Result := TAtlasReturnValues.Create;
    end;
  ALogic.NewFlow :=
    function: IAtlasReturnFlow
    begin
      Result := TAtlasReturnFlow.Create;
    end;
end;

/// <summary>Funktionen im Quelltext und Verlaufszeilen.</summary>
procedure FillSource(var ALogic: TAtlasDebugReturnValuesLogic);
begin
  ALogic.FunctionAt :=
    function(const AText, AFileName: string; ALine: Integer; out AWatch: TAtlasReturnWatch): Boolean
    begin
      Result := TAtlasReturnValues.FunctionAt(AText, AFileName, ALine, AWatch);
    end;
  ALogic.Watches :=
    function(const AAnswer: TAtlasStepAnswer; const ASource: TAtlasReturnSource;
      const AOwnFile: TAtlasReturnOwnFile): TArray<TAtlasReturnWatch>
    begin
      Result := TAtlasReturnValues.Watches(AAnswer, ASource, AOwnFile);
    end;
  ALogic.HistoryLine :=
    function(const AEntry: TAtlasReturnEntry): string
    begin
      Result := TAtlasReturnValues.HistoryLine(AEntry);
    end;
end;

function ReturnValuesLogic: TAtlasDebugReturnValuesLogic;
begin
  Result := Default(TAtlasDebugReturnValuesLogic);
  FillState(Result);
  FillSource(Result);
end;

procedure UseReturnValuesLogic;
begin
  TAtlasDebugReturnValuesSlot.Use(ReturnValuesLogic);
end;

procedure ReleaseReturnValuesLogic;
begin
  TAtlasDebugReturnValuesSlot.Release;
end;

end.
