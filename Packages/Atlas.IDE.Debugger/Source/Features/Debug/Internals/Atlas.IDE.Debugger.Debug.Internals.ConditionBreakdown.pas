/// <summary>„Bedingung beim Halt zerlegen“ ohne VCL und Open Tools API: Antwort lesen, Teile auswerten, Zeilen
/// bilden.</summary>
/// <remarks>
/// Bedingung am Halt zerlegen (#3927), ohne VCL und Open Tools API:
///   - Antwort des Servers (atlas.server.conditionBreakdown) lesen: eine Bedingung mit dem Baum ihrer Teile und je
///     Teil der Angabe, ob er ohne Nebenwirkung auswertbar ist. Fehlt die Angabe, gilt der Teil als unsicher.
///   - Reihenfolge der Auswertung: zuerst die Ergebnisse aller gezeigten Zeilen von oben nach unten, danach die
///     Werte für die Zusätze („mItem.Count = 0“). and, or, xor und not rechnet TAtlasConditionLogic aus.
///   - Kurzschluss: Ein Teil, den der Compiler überspringt, wird nicht ausgewertet und bekommt „nicht nötig“; seine
///     Kinder bekommen keine Zeile. Bei vollständiger Auswertung ({$B+}) ist jeder Teil nötig.
///   - Unsichere Teile bleiben „Aufruf, nicht ausgewertet“, bis der Benutzer genau diese Zeile freigibt (Allow).
///     Danach wird nur der Teil selbst mit Nebenwirkungen ausgewertet, eine unsichere Seite des Vergleichs nie noch
///     einmal.
///   - Die ganze Bedingung steht in der Kopfzeile. Besteht sie aus einem Teil (Vergleich, case, not mit einem Wert),
///     gibt es keine weiteren Zeilen; ein einfacher Wert zeigt nichts, das leisten die Werte im Editor.
///   - Höchstens cMaxRows Zeilen, der Rest erst nach ShowAll; verborgene Teile werden nicht ausgewertet.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.ConditionBreakdown;

interface

uses
  System.JSON,
  Atlas.IDE.Debugger.Debug.Contract.ConditionBreakdown,
  Atlas.IDE.Debugger.Debug.Internals.ConditionLogic;

type
  TAtlasConditionBreakdown = class(TInterfacedObject, IAtlasConditionBreakdown)
  public const
    /// <summary>Längere Werte werden gekürzt.</summary>
    cMaxValueLength = 40;
    /// <summary>So viele Teile zeigt das Fenster von selbst.</summary>
    cMaxRows = 12;
  private type
    /// <summary>Stand der Auswertung eines Teils.</summary>
    TResult = record
      /// <summary>Wert oder Fehler liegt vor.</summary>
      Done: Boolean;
      /// <summary>Auswertung gelungen; nur mit Done.</summary>
      Ok: Boolean;
      /// <summary>Vom Benutzer freigegeben, obwohl unsicher.</summary>
      Allowed: Boolean;
      /// <summary>Text des Debuggers; nur mit Ok.</summary>
      Value: string;
    end;
    /// <summary>Platz einer Zeile im Fenster.</summary>
    TSlot = record
      /// <summary>Index des Teils; -1 bei „weitere Teile zeigen“.</summary>
      Part: Integer;
      /// <summary>Astzeichen vor dem Text.</summary>
      Branch: string;
      /// <summary>Anzahl der verborgenen Zeilen; nur ohne Teil.</summary>
      More: Integer;
    end;
    TSlots = TArray<TSlot>;
  private
    FFileName: string;
    FCondition: TAtlasCondition;
    /// <summary>Baum für TAtlasConditionLogic, mit den ausgewerteten Teilen.</summary>
    FNodes: TAtlasConditionNodes;
    /// <summary>Je Teil der Stand seiner Auswertung.</summary>
    FResults: TArray<TResult>;
    /// <summary>Eigene Texte des Benutzers für „kein Zugriff“.</summary>
    FUnavailable: TArray<string>;
    FAll: Boolean;
    /// <summary>Teil der Antwort lesen.</summary>
    class function ReadPart(AItem: TJSONObject): TAtlasConditionPart; static;
    /// <summary>Genau eine Wurzel vorn, alle anderen Teile hinter ihrem Elternteil?</summary>
    class function IsTree(const AParts: TArray<TAtlasConditionPart>): Boolean; static;
    /// <summary>Läuft der Teil nach dem Stand der Auswertung überhaupt?</summary>
    function Needed(APart: Integer): Boolean;
    /// <summary>Teil, dessen Auswertung das Ergebnis der Zeile APart liefert: er selbst, bei „not Wert“ der Wert;
    /// -1 bei Verknüpfungen, die Atlas ausrechnet.</summary>
    function TargetOf(APart: Integer): Integer;
    /// <summary>Teile mit eigener Zeile direkt unter APart; leer bei Vergleichen, Werten und nicht nötigen Teilen.
    /// </summary>
    function RowsBelow(APart: Integer): TArray<Integer>;
    /// <summary>Teile, deren Wert als Zusatz hinter der Zeile APart steht, ohne Konstanten.</summary>
    function SidesOf(APart: Integer): TArray<Integer>;
    /// <summary>Hängt die Zeilen unter AParent an ASlots; APrefix sind die Astzeichen der Eltern.</summary>
    procedure AddSlots(var ASlots: TSlots; AParent: Integer; const APrefix: string);
    /// <summary>Gezeigte Zeilen unter der Kopfzeile, bei mehr als cMaxRows mit „weitere Teile zeigen“.</summary>
    function Slots: TSlots;
    /// <summary>Kürzt ASlots auf AShown Zeilen und hängt „weitere Teile zeigen“ an.</summary>
    class procedure Limit(var ASlots: TSlots; AShown: Integer); static;
    /// <summary>Teil APart zum Auswerten, falls er aussteht und erlaubt ist.</summary>
    function RefOf(APart: Integer; out ARef: TAtlasConditionRef): Boolean;
    /// <summary>Teile der gezeigten Zeilen in ihrer Reihenfolge, die ganze Bedingung zuerst.</summary>
    function ShownParts: TArray<Integer>;
    /// <summary>Nächster ausstehender Zusatzwert der Zeile APart; False, solange ihr Ergebnis fehlt.</summary>
    function SideOf(APart: Integer; out ARef: TAtlasConditionRef): Boolean;
    /// <summary>Stand der Zeile des Teils APart.</summary>
    function StateOf(APart: Integer): TAtlasConditionRowState;
    /// <summary>Ergebnis des Teils APart: True, False oder der gekürzte Wert; leer, solange es offen ist.</summary>
    function OutcomeOf(APart: Integer): string;
    /// <summary>Zusatz hinter der Zeile: „mItem.Count = 0“.</summary>
    function ValuesOf(APart: Integer): string;
    /// <summary>Zeile des Teils APart im Stand AState.</summary>
    function RowOf(const ASlot: TSlot; const ATexts: TAtlasConditionTexts): TAtlasConditionRow;
    /// <summary>Kopfzeile mit dem Ergebnis der ganzen Bedingung.</summary>
    function HeadRow(const ATexts: TAtlasConditionTexts): TAtlasConditionRow;
  public
    /// <summary>Argumente des Befehls als JSON: [uri, line].</summary>
    class function Arguments(const AUri: string; ALine: Integer): string; static;
    /// <summary>Antwort des Servers lesen; False ohne Bedingung, ohne format 1 und bei kaputtem Text.</summary>
    class function ReadAnswer(const AText: string; out ACondition: TAtlasCondition): Boolean; static;
    /// <inheritdoc/>
    procedure Start(const AFileName: string; const ACondition: TAtlasCondition; const AUnavailable: TArray<string>);
    /// <inheritdoc/>
    procedure Clear;
    /// <inheritdoc/>
    function Active: Boolean;
    /// <inheritdoc/>
    function Covers(const AFileName: string; ALine: Integer): Boolean;
    /// <inheritdoc/>
    function NextPending(out ARef: TAtlasConditionRef): Boolean;
    /// <inheritdoc/>
    procedure Put(const ARef: TAtlasConditionRef; const AValue: string; AOk: Boolean);
    /// <inheritdoc/>
    procedure Allow(APart: Integer);
    /// <inheritdoc/>
    procedure ShowAll;
    /// <inheritdoc/>
    function Tree(const ATexts: TAtlasConditionTexts): TAtlasConditionTree;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Text.Json,
  Atlas.Text.PathKeys,
  Atlas.IDE.Debugger.Debug.Contract.WhyHere,
  Atlas.IDE.Debugger.Debug.Internals.Unavailable;

const
  cPending = '…';
  cBranchMore = '├ ';
  cBranchLast = '└ ';
  cBranchPass = '│ ';
  cBranchNone = '  ';

{ TAtlasConditionBreakdown }

class function TAtlasConditionBreakdown.ReadPart(AItem: TJSONObject): TAtlasConditionPart;
begin
  Result := Default(TAtlasConditionPart);
  Result.Kind := TJsonRead.Text(AItem, 'kind');
  Result.Operator_ := LowerCase(TJsonRead.Text(AItem, 'operator'));
  Result.Text := TJsonRead.Text(AItem, 'text');
  Result.Expression := TJsonRead.Text(AItem, 'expression');
  Result.Parent := TJsonRead.IntOr(AItem, 'parent', -1);
  // Ohne vollständigen Ausdruck gibt es nichts, was sich sicher auswerten lässt.
  Result.Safe := TJsonRead.Flag(AItem, 'safe') and (Result.Expression <> '');
  Result.Constant := TJsonRead.Flag(AItem, 'constant');
end;

class function TAtlasConditionBreakdown.IsTree(const AParts: TArray<TAtlasConditionPart>): Boolean;
var
  mIndex: Integer;
begin
  Result := (Length(AParts) > 0) and (AParts[0].Parent = -1);
  for mIndex := 1 to High(AParts) do
  begin
    Result := Result and (AParts[mIndex].Parent >= 0) and (AParts[mIndex].Parent < mIndex);
  end;
end;

class function TAtlasConditionBreakdown.Arguments(const AUri: string; ALine: Integer): string;
var
  mItems: TJSONArray;
begin
  mItems := TJSONArray.Create;
  try
    mItems.Add(AUri);
    mItems.Add(ALine);
    Result := mItems.ToJSON;
  finally
    mItems.Free;
  end;
end;

class function TAtlasConditionBreakdown.ReadAnswer(const AText: string; out ACondition: TAtlasCondition): Boolean;
var
  mAnswer, mItem: TJSONObject;
  mParts: TArray<TJSONObject>;
  mIndex: Integer;
begin
  ACondition := Default(TAtlasCondition);
  mAnswer := TJsonRead.ParseObject(AText);
  try
    mItem := nil;
    if (mAnswer <> nil) and (TJsonRead.IntOr(mAnswer, 'format', 0) = 1) then
    begin
      mItem := TJsonRead.Obj(mAnswer, 'condition');
    end;
    Result := mItem <> nil;
    if not Result then
    begin
      Exit;
    end;
    ACondition.Kind := TJsonRead.Text(mItem, 'kind');
    ACondition.Line := TJsonRead.IntOr(mItem, 'line', -1);
    ACondition.EndLine := TJsonRead.IntOr(mItem, 'endLine', ACondition.Line);
    ACondition.Character := TJsonRead.IntOr(mItem, 'character', 0);
    ACondition.FullEval := TJsonRead.Flag(mItem, 'fullEval');
    mParts := TJsonRead.Objects(mItem, 'parts');
    SetLength(ACondition.Parts, Length(mParts));
    for mIndex := 0 to High(mParts) do
    begin
      ACondition.Parts[mIndex] := ReadPart(mParts[mIndex]);
    end;
    Result := (ACondition.Line >= 0) and (ACondition.EndLine >= ACondition.Line) and IsTree(ACondition.Parts);
  finally
    mAnswer.Free;
  end;
end;

procedure TAtlasConditionBreakdown.Start(const AFileName: string; const ACondition: TAtlasCondition;
  const AUnavailable: TArray<string>);
var
  mIndex: Integer;
begin
  Clear;
  FFileName := AFileName;
  FCondition := ACondition;
  FUnavailable := AUnavailable;
  SetLength(FNodes, Length(FCondition.Parts));
  SetLength(FResults, Length(FCondition.Parts));
  for mIndex := 0 to High(FNodes) do
  begin
    FNodes[mIndex].Kind := FCondition.Parts[mIndex].Kind;
    FNodes[mIndex].Parent := FCondition.Parts[mIndex].Parent;
    FNodes[mIndex].Known := TAtlasWhyHereTruth.Unknown;
    FResults[mIndex] := Default(TResult);
  end;
end;

procedure TAtlasConditionBreakdown.Clear;
begin
  FFileName := '';
  FCondition := Default(TAtlasCondition);
  FNodes := nil;
  FResults := nil;
  FUnavailable := nil;
  FAll := False;
end;

function TAtlasConditionBreakdown.Active: Boolean;
begin
  // Ein einfacher Wert steht schon als Wert im Editor; bei case nennt die Kopfzeile die Auswahl.
  Result := (Length(FNodes) > 0) and ((FNodes[0].Kind <> 'value') or
    ((FCondition.Kind = 'case') and not FCondition.Parts[0].Constant));
end;

function TAtlasConditionBreakdown.Covers(const AFileName: string; ALine: Integer): Boolean;
begin
  Result := Active and (ALine >= FCondition.Line) and (ALine <= FCondition.EndLine) and
    TPathKeys.Same(AFileName, FFileName);
end;

function TAtlasConditionBreakdown.Needed(APart: Integer): Boolean;
begin
  Result := FCondition.FullEval or TAtlasConditionLogic.Needed(FNodes, APart);
end;

function TAtlasConditionBreakdown.TargetOf(APart: Integer): Integer;
var
  mChildren: TArray<Integer>;
begin
  Result := APart;
  if TAtlasConditionLogic.IsJoin(FNodes[APart].Kind) then
  begin
    Result := -1;
    mChildren := TAtlasConditionLogic.ChildrenOf(FNodes, APart);
    if (FNodes[APart].Kind = 'not') and (Length(mChildren) = 1) and (FNodes[mChildren[0]].Kind = 'value') then
    begin
      Result := mChildren[0];
    end;
  end;
end;

function TAtlasConditionBreakdown.RowsBelow(APart: Integer): TArray<Integer>;
begin
  Result := nil;
  if (TargetOf(APart) < 0) and Needed(APart) then
  begin
    Result := TAtlasConditionLogic.ChildrenOf(FNodes, APart);
  end;
end;

function TAtlasConditionBreakdown.SidesOf(APart: Integer): TArray<Integer>;
var
  mPart: Integer;
  mSides: TArray<Integer>;
begin
  Result := nil;
  mSides := nil;
  if FNodes[APart].Kind = 'compare' then
  begin
    mSides := TAtlasConditionLogic.ChildrenOf(FNodes, APart);
    if FCondition.Parts[APart].Operator_.StartsWith('is') then
    begin
      // Rechts steht ein Typ, kein Wert.
      mSides := Copy(mSides, 0, 1);
    end;
  end
  else if (FNodes[APart].Kind = 'not') and (TargetOf(APart) >= 0) then
  begin
    SetLength(mSides, 1);
    mSides[0] := TargetOf(APart);
  end;
  for mPart in mSides do
  begin
    if not FCondition.Parts[mPart].Constant then
    begin
      Result := Result + [mPart];
    end;
  end;
end;

procedure TAtlasConditionBreakdown.AddSlots(var ASlots: TSlots; AParent: Integer; const APrefix: string);
var
  mParts: TArray<Integer>;
  mIndex: Integer;
  mSlot: TSlot;
  mPrefix: string;
begin
  mParts := RowsBelow(AParent);
  for mIndex := 0 to High(mParts) do
  begin
    mSlot := Default(TSlot);
    mSlot.Part := mParts[mIndex];
    mSlot.Branch := APrefix + cBranchMore;
    mPrefix := APrefix + cBranchPass;
    if mIndex = High(mParts) then
    begin
      mSlot.Branch := APrefix + cBranchLast;
      mPrefix := APrefix + cBranchNone;
    end;
    ASlots := ASlots + [mSlot];
    AddSlots(ASlots, mSlot.Part, mPrefix);
  end;
end;

class procedure TAtlasConditionBreakdown.Limit(var ASlots: TSlots; AShown: Integer);
var
  mIndex: Integer;
  mMore: TSlot;
begin
  // Der Ast der letzten Zeile gehört zur höchsten verborgenen Ebene, damit keine Linie ins Leere läuft.
  mMore := ASlots[AShown];
  for mIndex := AShown + 1 to High(ASlots) do
  begin
    if Length(ASlots[mIndex].Branch) < Length(mMore.Branch) then
    begin
      mMore.Branch := ASlots[mIndex].Branch;
    end;
  end;
  mMore.Part := -1;
  mMore.More := Integer(Length(ASlots)) - AShown;
  mMore.Branch := Copy(mMore.Branch, 1, Length(mMore.Branch) - Length(cBranchLast)) + cBranchLast;
  SetLength(ASlots, AShown + 1);
  ASlots[AShown] := mMore;
end;

function TAtlasConditionBreakdown.Slots: TSlots;
var
  mShown: Integer;
begin
  Result := nil;
  if not Active then
  begin
    Exit;
  end;
  AddSlots(Result, 0, '');
  if FAll or (Length(Result) <= cMaxRows) then
  begin
    Exit;
  end;
  mShown := cMaxRows;
  if Length(Result) = cMaxRows + 1 then
  begin
    // Nie nur eine Zeile verbergen: Der Hinweis braucht selbst eine.
    Dec(mShown);
  end;
  Limit(Result, mShown);
end;

function TAtlasConditionBreakdown.RefOf(APart: Integer; out ARef: TAtlasConditionRef): Boolean;
begin
  ARef := Default(TAtlasConditionRef);
  Result := (APart >= 0) and not FResults[APart].Done and Needed(APart) and
    (FCondition.Parts[APart].Safe or FResults[APart].Allowed);
  if Result then
  begin
    ARef.Part := APart;
    ARef.Expression := FCondition.Parts[APart].Expression;
    ARef.SideEffects := not FCondition.Parts[APart].Safe;
  end;
end;

function TAtlasConditionBreakdown.ShownParts: TArray<Integer>;
var
  mSlots: TSlots;
  mSlot: TSlot;
begin
  Result := [0];
  mSlots := Slots;
  for mSlot in mSlots do
  begin
    if mSlot.Part >= 0 then
    begin
      Result := Result + [mSlot.Part];
    end;
  end;
end;

function TAtlasConditionBreakdown.SideOf(APart: Integer; out ARef: TAtlasConditionRef): Boolean;
var
  mSide: Integer;
begin
  ARef := Default(TAtlasConditionRef);
  Result := False;
  if (TargetOf(APart) < 0) or not FResults[TargetOf(APart)].Done then
  begin
    Exit;
  end;
  for mSide in SidesOf(APart) do
  begin
    if RefOf(mSide, ARef) then
    begin
      Exit(True);
    end;
  end;
end;

function TAtlasConditionBreakdown.NextPending(out ARef: TAtlasConditionRef): Boolean;
var
  mParts: TArray<Integer>;
  mPart: Integer;
begin
  ARef := Default(TAtlasConditionRef);
  Result := False;
  if not Active then
  begin
    Exit;
  end;
  mParts := ShownParts;
  for mPart in mParts do
  begin
    if RefOf(TargetOf(mPart), ARef) then
    begin
      Exit(True);
    end;
  end;
  // Zusätze erst, wenn alle Ergebnisse da sind, und nur zu ausgewerteten Zeilen.
  for mPart in mParts do
  begin
    if SideOf(mPart, ARef) then
    begin
      Exit(True);
    end;
  end;
end;

procedure TAtlasConditionBreakdown.Put(const ARef: TAtlasConditionRef; const AValue: string; AOk: Boolean);
var
  mValue: string;
begin
  if (ARef.Part < 0) or (ARef.Part > High(FResults)) then
  begin
    Exit;
  end;
  mValue := Trim(AValue);
  FResults[ARef.Part].Done := True;
  // Mancher Debugger meldet „kein Zugriff“ als Wert; ein Text in Anführungszeichen ist immer ein Wert.
  FResults[ARef.Part].Ok := AOk and (mValue <> '') and (mValue.StartsWith('''') or
    not TAtlasDebugUnavailable.IsUnavailable(mValue, FUnavailable));
  FResults[ARef.Part].Value := '';
  FNodes[ARef.Part].Known := TAtlasWhyHereTruth.Unknown;
  if FResults[ARef.Part].Ok then
  begin
    FResults[ARef.Part].Value := mValue;
    FNodes[ARef.Part].Known := TAtlasConditionLogic.TruthOfText(mValue);
  end;
end;

procedure TAtlasConditionBreakdown.Allow(APart: Integer);
var
  mTarget: Integer;
begin
  if (APart < 0) or (APart > High(FNodes)) then
  begin
    Exit;
  end;
  mTarget := TargetOf(APart);
  if (mTarget >= 0) and (FCondition.Parts[mTarget].Expression <> '') then
  begin
    FResults[mTarget].Allowed := True;
  end;
end;

procedure TAtlasConditionBreakdown.ShowAll;
begin
  FAll := True;
end;

function TAtlasConditionBreakdown.StateOf(APart: Integer): TAtlasConditionRowState;
var
  mTarget: Integer;
begin
  mTarget := TargetOf(APart);
  if not Needed(APart) then
  begin
    Result := TAtlasConditionRowState.NotNeeded;
  end
  else if mTarget < 0 then
  begin
    Result := TAtlasConditionRowState.Open;
    if TAtlasConditionLogic.Truth(FNodes, APart) <> TAtlasWhyHereTruth.Unknown then
    begin
      Result := TAtlasConditionRowState.Value;
    end;
  end
  else if FResults[mTarget].Ok then
  begin
    Result := TAtlasConditionRowState.Value;
  end
  else if FResults[mTarget].Done then
  begin
    Result := TAtlasConditionRowState.Unavailable;
  end
  else if FCondition.Parts[mTarget].Safe or FResults[mTarget].Allowed then
  begin
    Result := TAtlasConditionRowState.Pending;
  end
  else
  begin
    Result := TAtlasConditionRowState.NotEvaluated;
  end;
end;

function TAtlasConditionBreakdown.OutcomeOf(APart: Integer): string;
begin
  case TAtlasConditionLogic.Truth(FNodes, APart) of
    TAtlasWhyHereTruth.IsTrue:
      Result := 'True';
    TAtlasWhyHereTruth.IsFalse:
      Result := 'False';
  else
    // Kein Wahrheitswert: bei case der Wert der Auswahl; bei not bleibt das Ergebnis offen.
    Result := '';
    if TargetOf(APart) = APart then
    begin
      Result := TAtlasConditionLogic.Shorten(FResults[APart].Value, cMaxValueLength);
    end;
  end;
end;

function TAtlasConditionBreakdown.ValuesOf(APart: Integer): string;
var
  mSide: Integer;
begin
  Result := '';
  if not Needed(APart) then
  begin
    Exit;
  end;
  for mSide in SidesOf(APart) do
  begin
    if FResults[mSide].Ok then
    begin
      if Result <> '' then
      begin
        Result := Result + ', ';
      end;
      Result := Result + TAtlasConditionLogic.Shorten(FCondition.Parts[mSide].Text, cMaxValueLength) + ' = ' +
        TAtlasConditionLogic.Shorten(FResults[mSide].Value, cMaxValueLength);
    end;
  end;
end;

function TAtlasConditionBreakdown.RowOf(const ASlot: TSlot; const ATexts: TAtlasConditionTexts): TAtlasConditionRow;
begin
  Result := Default(TAtlasConditionRow);
  Result.Part := ASlot.Part;
  Result.Branch := ASlot.Branch;
  if ASlot.Part < 0 then
  begin
    Result.State := TAtlasConditionRowState.More;
    Result.More := ASlot.More;
    Result.Link := Format(ATexts.More, [ASlot.More]);
    Exit;
  end;
  Result.Text := FCondition.Parts[ASlot.Part].Text;
  Result.Expression := FCondition.Parts[ASlot.Part].Expression;
  Result.State := StateOf(ASlot.Part);
  case Result.State of
    TAtlasConditionRowState.Value:
      begin
        Result.Outcome := OutcomeOf(ASlot.Part);
        Result.Extra := ValuesOf(ASlot.Part);
      end;
    TAtlasConditionRowState.NotNeeded:
      Result.Extra := ATexts.NotNeeded;
    TAtlasConditionRowState.NotEvaluated:
      begin
        Result.Extra := ATexts.NotEvaluated;
        Result.Link := ATexts.Evaluate;
      end;
    TAtlasConditionRowState.Unavailable:
      begin
        Result.Extra := ATexts.Unavailable;
        if ValuesOf(ASlot.Part) <> '' then
        begin
          Result.Extra := Result.Extra + ', ' + ValuesOf(ASlot.Part);
        end;
      end;
    TAtlasConditionRowState.Pending:
      Result.Outcome := cPending;
    TAtlasConditionRowState.Open, TAtlasConditionRowState.More: ;
  end;
end;

function TAtlasConditionBreakdown.HeadRow(const ATexts: TAtlasConditionTexts): TAtlasConditionRow;
var
  mSlot: TSlot;
  mRef: TAtlasConditionRef;
  mCaption: string;
begin
  mSlot := Default(TSlot);
  Result := RowOf(mSlot, ATexts);
  mCaption := ATexts.ResultCaption;
  if FCondition.Kind = 'case' then
  begin
    mCaption := ATexts.SelectorCaption;
  end;
  if Result.State = TAtlasConditionRowState.Unavailable then
  begin
    Result.Outcome := ATexts.Unavailable;
    Result.Extra := ValuesOf(0);
  end
  else if (Result.State = TAtlasConditionRowState.Open) and NextPending(mRef) then
  begin
    Result.Outcome := cPending;
  end
  else if Result.Outcome = '' then
  begin
    Result.Outcome := ATexts.Open;
  end;
  Result.Text := Format(mCaption, [Result.Outcome]);
  Result.Outcome := '';
end;

function TAtlasConditionBreakdown.Tree(const ATexts: TAtlasConditionTexts): TAtlasConditionTree;
var
  mSlots: TSlots;
  mIndex: Integer;
begin
  Result := Default(TAtlasConditionTree);
  if not Active then
  begin
    Exit;
  end;
  Result.Head := HeadRow(ATexts);
  mSlots := Slots;
  SetLength(Result.Rows, Length(mSlots));
  for mIndex := 0 to High(mSlots) do
  begin
    Result.Rows[mIndex] := RowOf(mSlots[mIndex], ATexts);
  end;
end;

end.
