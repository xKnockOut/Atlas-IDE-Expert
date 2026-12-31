/// <summary>Logik von „Gezielt hineinspringen“ für das Hosting, umgesetzt mit den Internals des Features (#836,
/// #3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.StepInto;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.StepInto,
  System.JSON;

type
  /// <summary>Setzt IAtlasDebugStepIntoLogic um.</summary>
  TAtlasDebugStepIntoLogic = class(TInterfacedObject, IAtlasDebugStepIntoLogic)
  public
    /// <inheritdoc/>
    function Arguments(const AUri: string; ALine: Integer): string;
    /// <inheritdoc/>
    function ReadAnswer(AJson: TJSONValue; out AAnswer: TAtlasStepAnswer): Boolean;
    /// <inheritdoc/>
    function Rows(const AAnswer: TAtlasStepAnswer; const AEvaluate: TAtlasStepEvaluate;
      const ACanBreak: TAtlasStepCanBreak): TArray<TAtlasStepRow>;
    /// <inheritdoc/>
    function NextAvailable(const ARows: TArray<TAtlasStepRow>; AFrom, ADelta: Integer): Integer;
    /// <inheritdoc/>
    function DigitRow(const ARows: TArray<TAtlasStepRow>; ADigit: Integer): Integer;
    /// <inheritdoc/>
    function IsLibraryFile(const AFileName, ARoot: string): Boolean;
    /// <inheritdoc/>
    function Offer(const ARows: TArray<TAtlasStepRow>): TAtlasStepOffer;
    /// <inheritdoc/>
    function KeyOf(AKey: Word; out ADigit: Integer): TAtlasStepKey;
    /// <inheritdoc/>
    function CanAccept(const ARows: TArray<TAtlasStepRow>; AIndex: Integer): Boolean;
    /// <inheritdoc/>
    function DebugDcus(const AValue: string): Boolean;
    /// <inheritdoc/>
    function NeedsFollowBreak(const AJump: TAtlasStepJump; const AFileName: string): Boolean;
    /// <inheritdoc/>
    function Arrival(const AJump: TAtlasStepJump; const AFileName: string; ALine: Integer; const AStartFile: string;
      AStopped: Boolean): TAtlasStepArrival;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.StepInto,
  Atlas.IDE.Debugger.Debug.Internals.StepIntoJump;

{ TAtlasDebugStepIntoLogic }

function TAtlasDebugStepIntoLogic.Arguments(const AUri: string; ALine: Integer): string;
begin
  Result := TAtlasStepInto.Arguments(AUri, ALine);
end;

function TAtlasDebugStepIntoLogic.ReadAnswer(AJson: TJSONValue; out AAnswer: TAtlasStepAnswer): Boolean;
begin
  Result := TAtlasStepInto.ReadAnswer(AJson, AAnswer);
end;

function TAtlasDebugStepIntoLogic.Rows(const AAnswer: TAtlasStepAnswer; const AEvaluate: TAtlasStepEvaluate;
  const ACanBreak: TAtlasStepCanBreak): TArray<TAtlasStepRow>;
begin
  Result := TAtlasStepInto.Rows(AAnswer, AEvaluate, ACanBreak);
end;

function TAtlasDebugStepIntoLogic.NextAvailable(const ARows: TArray<TAtlasStepRow>; AFrom, ADelta: Integer): Integer;
begin
  Result := TAtlasStepInto.NextAvailable(ARows, AFrom, ADelta);
end;

function TAtlasDebugStepIntoLogic.DigitRow(const ARows: TArray<TAtlasStepRow>; ADigit: Integer): Integer;
begin
  Result := TAtlasStepInto.DigitRow(ARows, ADigit);
end;

function TAtlasDebugStepIntoLogic.IsLibraryFile(const AFileName, ARoot: string): Boolean;
begin
  Result := TAtlasStepInto.IsLibraryFile(AFileName, ARoot);
end;

function TAtlasDebugStepIntoLogic.Offer(const ARows: TArray<TAtlasStepRow>): TAtlasStepOffer;
begin
  Result := TAtlasStepIntoJump.Offer(ARows);
end;

function TAtlasDebugStepIntoLogic.KeyOf(AKey: Word; out ADigit: Integer): TAtlasStepKey;
begin
  Result := TAtlasStepIntoJump.KeyOf(AKey, ADigit);
end;

function TAtlasDebugStepIntoLogic.CanAccept(const ARows: TArray<TAtlasStepRow>; AIndex: Integer): Boolean;
begin
  Result := TAtlasStepIntoJump.CanAccept(ARows, AIndex);
end;

function TAtlasDebugStepIntoLogic.DebugDcus(const AValue: string): Boolean;
begin
  Result := TAtlasStepIntoJump.DebugDcus(AValue);
end;

function TAtlasDebugStepIntoLogic.NeedsFollowBreak(const AJump: TAtlasStepJump; const AFileName: string): Boolean;
begin
  Result := TAtlasStepIntoJump.NeedsFollowBreak(AJump, AFileName);
end;

function TAtlasDebugStepIntoLogic.Arrival(const AJump: TAtlasStepJump; const AFileName: string; ALine: Integer;
  const AStartFile: string; AStopped: Boolean): TAtlasStepArrival;
begin
  Result := TAtlasStepIntoJump.Arrival(AJump, AFileName, ALine, AStartFile, AStopped);
end;

end.
