/// <summary>Verschiebt Issues zwischen Versionen über die Befehle des Anbieters (IAtlasTrackerBulkCommands).</summary>
/// <remarks>
/// Setzt den Vertrag TAtlasTrackerVersionMover auf TAtlasBulkRun um: Vor jedem Block prüft der Tracker den Befehl. Gilt
/// er nicht, ist jedes Issue des Blocks mit dem Grund abgelehnt. Antwortet der Tracker schon auf die Prüfung nicht,
/// trägt das erste Issue den Grund, und die übrigen sind nicht begonnen; der Aufrufer hört dann auf. Ohne Zustand,
/// läuft im Hintergrund.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.VersionMover;

interface

uses
  Atlas.IDE.Tracker.Issues.Internals.VersionsAccess;

type
  /// <summary>Verschieben über einen Anbieter.</summary>
  TAtlasTrackerVersionMoves = class
  public
    /// <summary>Verschieben über AProvider; nil, wenn er keine Befehle kennt.</summary>
    class function Through(const AProvider: IInterface): TAtlasTrackerVersionMover; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Internals.BulkRun,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.BulkCommands,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Internals.Texts;

const
  /// <summary>Ergebnis eines Laufs als Ergebnis des Verschiebens.</summary>
  cOutcomes: array[TAtlasBulkOutcome] of TAtlasTrackerVersionMoveOutcome = (TAtlasTrackerVersionMoveOutcome.Open,
    TAtlasTrackerVersionMoveOutcome.Changed, TAtlasTrackerVersionMoveOutcome.Rejected,
    TAtlasTrackerVersionMoveOutcome.Unclear, TAtlasTrackerVersionMoveOutcome.Changed);

/// <summary>AKeys, alle mit AOutcome und AReason.</summary>
function ItemsOf(const AKeys: TArray<string>; AOutcome: TAtlasTrackerVersionMoveOutcome;
  const AReason: string): TArray<TAtlasTrackerVersionMoveItem>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AKeys));
  for mIndex := 0 to High(AKeys) do
  begin
    Result[mIndex].Key := AKeys[mIndex];
    Result[mIndex].Outcome := AOutcome;
    Result[mIndex].Reason := AReason;
  end;
end;

/// <summary>Issues, deren Befehl der Tracker nicht prüfen konnte: AError steht beim ersten, geändert ist
/// keines.</summary>
function UncheckedItems(const AKeys: TArray<string>; AError: TAtlasCiFetchError): TArray<TAtlasTrackerVersionMoveItem>;
begin
  Result := ItemsOf(AKeys, TAtlasTrackerVersionMoveOutcome.Open, '');
  if Result <> nil then
  begin
    Result[0].Outcome := TAtlasTrackerVersionMoveOutcome.Rejected;
    Result[0].Reason := TAtlasVersionMessages.ReadError(AError);
  end;
end;

/// <summary>Sagt der Text von AResult allein, warum nicht verschoben ist? Bei einer Ablehnung und wenn der Tracker
/// die Änderung angenommen, aber nicht übernommen hat; „Zugang abgelehnt (200)“ wäre dort falsch.</summary>
function ExplainsItself(const AResult: TAtlasTrackerWriteResult): Boolean;
begin
  Result := (AResult.Message <> '') and ((AResult.Error = TAtlasCiFetchError.Invalid) or
    ((AResult.Status >= TAtlasHttpStatus.cOk) and (AResult.Status <= TAtlasHttpStatus.cLastSuccess)));
end;

/// <summary>AItem mit Grund: der Text des Trackers, wenn er genügt, sonst der Fehler.</summary>
function MoveItemOf(const AItem: TAtlasBulkItem): TAtlasTrackerVersionMoveItem;
begin
  Result.Key := AItem.Key;
  Result.Outcome := cOutcomes[AItem.Outcome];
  if ExplainsItself(AItem.Result) then
  begin
    Result.Reason := AItem.Result.Message;
  end
  else
  begin
    Result.Reason := TAtlasWorkflowMessages.WriteError(AItem.Key, AItem.Result);
  end;
end;

/// <summary>Fortschritt AProgress nach jedem von ATotal Issues; nil ohne AProgress.</summary>
function StepOf(const AProgress: TAtlasTrackerVersionProgress; ATotal: Integer): TProc<Integer, TAtlasBulkItem>;
begin
  Result := nil;
  if Assigned(AProgress) then
  begin
    Result :=
      procedure(AIndex: Integer; AItem: TAtlasBulkItem)
      begin
        AProgress(AIndex + 1, ATotal);
      end;
  end;
end;

/// <summary>Prüft AMove bei ACommands und wendet es an.</summary>
function MoveIssues(const ACommands: IAtlasTrackerBulkCommands; const ACall: TAtlasTrackerCall;
  const AMove: TAtlasTrackerVersionMove; const ACancelled: TFunc<Boolean>;
  const AProgress: TAtlasTrackerVersionProgress): TArray<TAtlasTrackerVersionMoveItem>;
var
  mCheck: TAtlasCommandCheck;
  mError: TAtlasCiFetchError;
  mItems: TArray<TAtlasBulkItem>;
  mIndex: Integer;
begin
  // Einfügemarke am Anfang: Der Befehl ist fertig getippt, sonst hieße ein Fehler am Ende nur „unvollständig“.
  if not ACommands.CheckCommand(ACall, AMove.Keys, AMove.Command, 0, mCheck, mError) then
  begin
    Exit(UncheckedItems(AMove.Keys, mError));
  end;
  if not mCheck.Valid then
  begin
    Exit(ItemsOf(AMove.Keys, TAtlasTrackerVersionMoveOutcome.Rejected, mCheck.Problem));
  end;
  mItems := TAtlasBulkRun.Run(ACommands, ACall, AMove.Keys, mCheck, StepOf(AProgress, Length(AMove.Keys)), ACancelled);
  Result := nil;
  SetLength(Result, Length(mItems));
  for mIndex := 0 to High(mItems) do
  begin
    Result[mIndex] := MoveItemOf(mItems[mIndex]);
  end;
end;

{ TAtlasTrackerVersionMoves }

class function TAtlasTrackerVersionMoves.Through(const AProvider: IInterface): TAtlasTrackerVersionMover;
var
  mCommands: IAtlasTrackerBulkCommands;
begin
  Result := nil;
  if Supports(AProvider, IAtlasTrackerBulkCommands, mCommands) then
  begin
    Result :=
      function(const ACall: TAtlasTrackerCall; const AMove: TAtlasTrackerVersionMove;
        const ACancelled: TFunc<Boolean>; const AProgress: TAtlasTrackerVersionProgress):
        TArray<TAtlasTrackerVersionMoveItem>
      begin
        Result := MoveIssues(mCommands, ACall, AMove, ACancelled, AProgress);
      end;
  end;
end;

end.
