/// <summary>Logik von „Gezielt hineinspringen“ für das Hosting: setzt die Logik aus der Root und nimmt sie beim
/// Abmelden zurück.</summary>
/// <remarks>
/// Logik von „Gezielt hineinspringen“ (#836) für das Hosting (#3093): füllt TAtlasDebugStepIntoLogic mit
/// Atlas.IDE.Debugger.Debug.Internals.StepInto und .StepIntoJump (Root).</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.StepInto;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.StepInto;

/// <summary>Logik aus Root.</summary>
function StepIntoLogic: TAtlasDebugStepIntoLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseStepIntoLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseStepIntoLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.RunLogic,
  System.JSON,
  Atlas.IDE.Debugger.Debug.Internals.StepInto,
  Atlas.IDE.Debugger.Debug.Internals.StepIntoJump;

procedure AddStepInto(var ALogic: TAtlasDebugStepIntoLogic);
begin
  ALogic.Arguments :=
    function(const AUri: string; ALine: Integer): string
    begin
      Result := TAtlasStepInto.Arguments(AUri, ALine);
    end;
  ALogic.ReadAnswer :=
    function(AJson: TJSONValue; out AAnswer: TAtlasStepAnswer): Boolean
    begin
      Result := TAtlasStepInto.ReadAnswer(AJson, AAnswer);
    end;
  ALogic.Rows :=
    function(const AAnswer: TAtlasStepAnswer; const AEvaluate: TAtlasStepEvaluate;
      const ACanBreak: TAtlasStepCanBreak): TArray<TAtlasStepRow>
    begin
      Result := TAtlasStepInto.Rows(AAnswer, AEvaluate, ACanBreak);
    end;
  ALogic.NextAvailable :=
    function(const ARows: TArray<TAtlasStepRow>; AFrom, ADelta: Integer): Integer
    begin
      Result := TAtlasStepInto.NextAvailable(ARows, AFrom, ADelta);
    end;
  ALogic.DigitRow :=
    function(const ARows: TArray<TAtlasStepRow>; ADigit: Integer): Integer
    begin
      Result := TAtlasStepInto.DigitRow(ARows, ADigit);
    end;
  ALogic.IsLibraryFile :=
    function(const AFileName, ARoot: string): Boolean
    begin
      Result := TAtlasStepInto.IsLibraryFile(AFileName, ARoot);
    end;
end;

procedure AddStepIntoJump(var ALogic: TAtlasDebugStepIntoLogic);
begin
  ALogic.Offer :=
    function(const ARows: TArray<TAtlasStepRow>): TAtlasStepOffer
    begin
      Result := TAtlasStepIntoJump.Offer(ARows);
    end;
  ALogic.KeyOf :=
    function(AKey: Word; out ADigit: Integer): TAtlasStepKey
    begin
      Result := TAtlasStepIntoJump.KeyOf(AKey, ADigit);
    end;
  ALogic.CanAccept :=
    function(const ARows: TArray<TAtlasStepRow>; AIndex: Integer): Boolean
    begin
      Result := TAtlasStepIntoJump.CanAccept(ARows, AIndex);
    end;
  ALogic.DebugDcus :=
    function(const AValue: string): Boolean
    begin
      Result := TAtlasStepIntoJump.DebugDcus(AValue);
    end;
  ALogic.NeedsFollowBreak :=
    function(const AJump: TAtlasStepJump; const AFileName: string): Boolean
    begin
      Result := TAtlasStepIntoJump.NeedsFollowBreak(AJump, AFileName);
    end;
  ALogic.Arrival :=
    function(const AJump: TAtlasStepJump; const AFileName: string; ALine: Integer; const AStartFile: string;
      AStopped: Boolean): TAtlasStepArrival
    begin
      Result := TAtlasStepIntoJump.Arrival(AJump, AFileName, ALine, AStartFile, AStopped);
    end;
end;

function StepIntoLogic: TAtlasDebugStepIntoLogic;
begin
  Result := Default(TAtlasDebugStepIntoLogic);
  AddStepInto(Result);
  AddStepIntoJump(Result);
end;

procedure UseStepIntoLogic;
begin
  TAtlasDebugStepIntoSlot.Use(StepIntoLogic);
end;

procedure ReleaseStepIntoLogic;
begin
  TAtlasDebugStepIntoSlot.Release;
end;

end.
