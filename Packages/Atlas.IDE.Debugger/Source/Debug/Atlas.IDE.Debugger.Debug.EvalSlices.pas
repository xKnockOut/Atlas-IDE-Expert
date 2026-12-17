/// <summary>Auswertung der Zeilen von „Auswerten“ und „Variablen“ in Zeitscheiben, ohne Open Tools API.</summary>
/// <remarks>
/// Auswertung der Zeilen von „Auswerten“ (#784) und „Variablen“ (#853) in
/// Zeitscheiben, ohne Open Tools API. Den angehaltenen Thread vertritt der
/// schmale Vertrag IAtlasDebugEvaluator (Atlas.IDE.Debugger.Debug.Contract: Auswerten,
/// Verwerfen, Ändern); in der IDE steht IOTAThread dahinter
/// (Atlas.IDE.Debugger.Debug.Hosting.ThreadEvaluatorAdapter), in den Tests eine Fälschung.
///   - Slice wertet die offenen Knoten der Listen der Reihe nach aus,
///     höchstens SliceMs lang, Ausdrücke mit ",r" (Records mit Feldnamen).
///   - Ein verzögerter Wert (LLDB) hält die Auswertung an: Waiting, bis er
///     über den Rückruf kommt; nach TimeoutMs gilt er als überfällig (Overdue)
///     und Expire schreibt die Zeitüberschreitung an die Zeile.
///   - Der Wert kommt über den Schlüssel an seinen Knoten: Ist die Zeile
///     inzwischen weg, fällt er weg. Drop verwirft eine laufende Auswertung,
///     wenn ihre Zeile entfernt wird; ein später Rückruf kommt nicht mehr an.
///   - Wirft der Debugger bei einer Auswertung, steht der Fehlertext an der
///     Zeile, und die übrigen werden weiter ausgewertet; sonst bliebe die Zeile
///     offen und jede Zeitscheibe scheiterte an ihr von Neuem.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.EvalSlices;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Contract.Evaluate;

type
  /// <summary>Auswertung in Zeitscheiben (IAtlasEvalSlices).</summary>
  TAtlasEvalSlices = class(TInterfacedObject, IAtlasEvalSlices)
  private
    FEvaluator: IAtlasDebugEvaluator;
    FSliceMs: Cardinal;
    FTimeoutMs: Cardinal;
    FUnavailable: TAtlasEvalUnavailable;
    FTimeoutText: string;
    FEmptyErrorText: string;
    FOnArrived: TProc;
    /// <summary>Liste und Schlüssel des Knotens, dessen verzögerter Wert aussteht ('' ohne).</summary>
    FWaitList: IAtlasEvalList;
    FWaitKey: string;
    FWaitAt: UInt64;
    /// <summary>Nummer der Auswertung; ein Rückruf mit älterer Nummer kommt zu spät.</summary>
    FRequest: Integer;
    /// <summary>Setzt das Ergebnis AValue an ANode in AList; ein leerer Fehler bekommt EmptyErrorText.</summary>
    procedure Put(const AList: IAtlasEvalList; const ANode: IAtlasEvalNode; const AValue: TAtlasDebugValue);
    /// <summary>Ein verzögerter Wert ist angekommen; nur die zuletzt gestellte Anfrage ARequest zählt.</summary>
    procedure Arrived(ARequest: Integer; const AValue: TAtlasDebugValue);
    /// <summary>Stellt die Auswertung von ANode (mit Feldnamen); sofortige Werte setzt sie gleich.</summary>
    function EvaluateOne(const AList: IAtlasEvalList; const ANode: IAtlasEvalNode;
      const APlace: TAtlasEvalPlace): TAtlasEvalSliceStep;
  public
    /// <summary>Auswertung über AEvaluator; ASliceMs ist die Länge einer Zeitscheibe, ATimeoutMs die Frist für
    /// verzögerte Werte.</summary>
    constructor Create(const AEvaluator: IAtlasDebugEvaluator; ASliceMs, ATimeoutMs: Cardinal);
    destructor Destroy; override;
    /// <inheritdoc/>
    function Slice(const ALists: TAtlasEvalLists; const APlace: TAtlasEvalPlace;
      out AChanged: Boolean): TAtlasEvalSliceStep;
    /// <inheritdoc/>
    function Waiting: Boolean;
    /// <summary>Wartet er länger als TimeoutMs?</summary>
    function Overdue: Boolean;
    /// <inheritdoc/>
    procedure Expire;
    /// <inheritdoc/>
    procedure Drop(const AList: IAtlasEvalList; const ARowKey: string);
    /// <summary>Laufende Auswertung verwerfen.</summary>
    procedure Cancel;
    /// <inheritdoc/>
    function GetUnavailable: TAtlasEvalUnavailable;
    /// <inheritdoc/>
    procedure SetUnavailable(const AValue: TAtlasEvalUnavailable);
    /// <inheritdoc/>
    function GetTimeoutText: string;
    /// <inheritdoc/>
    procedure SetTimeoutText(const AValue: string);
    /// <inheritdoc/>
    function GetEmptyErrorText: string;
    /// <inheritdoc/>
    procedure SetEmptyErrorText(const AValue: string);
    /// <inheritdoc/>
    function GetOnArrived: TProc;
    /// <inheritdoc/>
    procedure SetOnArrived(const AValue: TProc);
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.IDE.Debugger.Debug.Evaluate,
  Atlas.IDE.Debugger.Debug.EvaluateRows;

{ TAtlasEvalSlices }

constructor TAtlasEvalSlices.Create(const AEvaluator: IAtlasDebugEvaluator; ASliceMs, ATimeoutMs: Cardinal);
begin
  inherited Create;
  FEvaluator := AEvaluator;
  FSliceMs := ASliceMs;
  FTimeoutMs := ATimeoutMs;
end;

destructor TAtlasEvalSlices.Destroy;
begin
  Cancel;
  FEvaluator := nil;
  FOnArrived := nil;
  inherited Destroy;
end;

procedure TAtlasEvalSlices.Put(const AList: IAtlasEvalList; const ANode: IAtlasEvalNode;
  const AValue: TAtlasDebugValue);
var
  mValue: TAtlasDebugValue;
begin
  mValue := AValue;
  if (mValue.State = TAtlasDebugValueState.Failed) and (mValue.Text = '') then
  begin
    mValue.Text := FEmptyErrorText;
  end;
  TAtlasEvalRows.PutValue(AList, ANode, mValue, FUnavailable);
end;

/// <summary>Rückruf einer Auswertung an ASlices, eigene Routine: fängt nur, was sie braucht.</summary>
function ValueDone(ASlices: TAtlasEvalSlices; ARequest: Integer): TAtlasDebugValueDone;
begin
  Result :=
    procedure(const AValue: TAtlasDebugValue)
    begin
      ASlices.Arrived(ARequest, AValue);
    end;
end;

procedure TAtlasEvalSlices.Arrived(ARequest: Integer; const AValue: TAtlasDebugValue);
var
  mNode: IAtlasEvalNode;
  mList: IAtlasEvalList;
begin
  // Sofortige Werte kommen über das Ergebnis von Evaluate, verworfene gar nicht.
  if not Waiting or (ARequest <> FRequest) then
  begin
    Exit;
  end;
  mList := FWaitList;
  // Über den Schlüssel: Der Knoten kann seit dem Start der Auswertung weg sein.
  mNode := mList.Find(FWaitKey);
  FWaitList := nil;
  FWaitKey := '';
  if mNode <> nil then
  begin
    Put(mList, mNode, AValue);
  end;
  if Assigned(FOnArrived) then
  begin
    FOnArrived();
  end;
end;

function TAtlasEvalSlices.EvaluateOne(const AList: IAtlasEvalList; const ANode: IAtlasEvalNode;
  const APlace: TAtlasEvalPlace): TAtlasEvalSliceStep;
var
  mValue: TAtlasDebugValue;
  mExpression: string;
begin
  Inc(FRequest);
  // ",r": Records mit Feldnamen, sonst zeigt der Baum nur [0], [1], … (Werte ohne Namen).
  mExpression := TAtlasEvalText.WithFieldNames(ANode.Expression);
  try
    mValue := FEvaluator.Evaluate(mExpression, APlace.FileName, APlace.Line + 1, APlace.SideEffects,
      ValueDone(Self, FRequest));
  except
    on E: Exception do
    begin
      mValue := TAtlasDebugValue.Failed(mExpression, E.Message);
    end;
  end;
  case mValue.State of
    TAtlasDebugValueState.Pending:
      begin
        FWaitList := AList;
        FWaitKey := ANode.Key;
        FWaitAt := TAtlasTicks.Now;
        Result := TAtlasEvalSliceStep.Wait;
      end;
    TAtlasDebugValueState.None:
      Result := TAtlasEvalSliceStep.Stopped;
  else
    Put(AList, ANode, mValue);
    Result := TAtlasEvalSliceStep.Done;
  end;
end;

function TAtlasEvalSlices.Slice(const ALists: TAtlasEvalLists; const APlace: TAtlasEvalPlace;
  out AChanged: Boolean): TAtlasEvalSliceStep;
var
  mStartedAt: UInt64;
  mList: IAtlasEvalList;
  mNode: IAtlasEvalNode;
begin
  AChanged := False;
  if Waiting then
  begin
    Exit(TAtlasEvalSliceStep.Wait);
  end;
  mStartedAt := TAtlasTicks.Now;
  for mList in ALists do
  begin
    for mNode in mList.Pending do
    begin
      if TAtlasTicks.Since(mStartedAt) >= FSliceMs then
      begin
        Exit(TAtlasEvalSliceStep.More);
      end;
      Result := EvaluateOne(mList, mNode, APlace);
      if Result <> TAtlasEvalSliceStep.Done then
      begin
        Exit;
      end;
      AChanged := True;
    end;
  end;
  Result := TAtlasEvalSliceStep.Done;
end;

function TAtlasEvalSlices.Waiting: Boolean;
begin
  Result := FWaitKey <> '';
end;

function TAtlasEvalSlices.Overdue: Boolean;
begin
  Result := Waiting and (TAtlasTicks.Since(FWaitAt) >= FTimeoutMs);
end;

procedure TAtlasEvalSlices.Expire;
var
  mList: IAtlasEvalList;
  mNode: IAtlasEvalNode;
begin
  if not Waiting then
  begin
    Exit;
  end;
  mList := FWaitList;
  mNode := mList.Find(FWaitKey);
  Cancel;
  if mNode <> nil then
  begin
    mList.SetResult(mNode, False, FTimeoutText);
  end;
end;

procedure TAtlasEvalSlices.Drop(const AList: IAtlasEvalList; const ARowKey: string);
begin
  if Waiting and (AList = FWaitList) and TAtlasEvalRows.Covers(ARowKey, FWaitKey) then
  begin
    Cancel;
  end;
end;

procedure TAtlasEvalSlices.Cancel;
begin
  Inc(FRequest);
  FWaitList := nil;
  FWaitKey := '';
  if FEvaluator <> nil then
  begin
    FEvaluator.Cancel;
  end;
end;

function TAtlasEvalSlices.GetUnavailable: TAtlasEvalUnavailable;
begin
  Result := FUnavailable;
end;

procedure TAtlasEvalSlices.SetUnavailable(const AValue: TAtlasEvalUnavailable);
begin
  FUnavailable := AValue;
end;

function TAtlasEvalSlices.GetTimeoutText: string;
begin
  Result := FTimeoutText;
end;

procedure TAtlasEvalSlices.SetTimeoutText(const AValue: string);
begin
  FTimeoutText := AValue;
end;

function TAtlasEvalSlices.GetEmptyErrorText: string;
begin
  Result := FEmptyErrorText;
end;

procedure TAtlasEvalSlices.SetEmptyErrorText(const AValue: string);
begin
  FEmptyErrorText := AValue;
end;

function TAtlasEvalSlices.GetOnArrived: TProc;
begin
  Result := FOnArrived;
end;

procedure TAtlasEvalSlices.SetOnArrived(const AValue: TProc);
begin
  FOnArrived := AValue;
end;

end.
