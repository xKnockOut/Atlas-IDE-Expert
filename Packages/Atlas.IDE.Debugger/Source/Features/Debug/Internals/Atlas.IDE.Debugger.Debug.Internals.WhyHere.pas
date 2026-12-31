/// <summary>„Warum bin ich hier?“ ohne VCL und Open Tools API: Antwort lesen, Teile auswerten und Texte
/// bilden.</summary>
/// <remarks>
/// „Warum bin ich hier?“ (#1878), ohne VCL und Open Tools API:
///   - Antwort des Servers (atlas.server.enclosingConditions) lesen: die
///     umgebenden Steueranweisungen mit dem Baum ihrer Bedingung.
///   - Reihenfolge der Auswertung: Block für Block, im Baum von links nach
///     rechts. Ausgewertet werden Werte (value) und Vergleiche (compare), die
///     keinen Aufruf enthalten; Vergleiche als Ganzes (Wahrheitswert) und ihre
///     beiden Seiten (für die Anzeige). and, or, xor und not rechnet Atlas
///     selbst aus.
///   - Kurzschluss: Bei A and B mit A = False (bzw. A or B mit A = True) ist B
///     „nicht nötig“ und wird nicht ausgewertet.
///   - Aufrufe (auch Getter) bleiben „nicht ausgewertet“, bis der Benutzer sie
///     freigibt (Allow); dann wertet das Plugin sie mit Nebenwirkungen aus.
///   - Text je Kopfzeile: „True and (1200 &gt; 1000) → True“, „I = 3 von 7“,
///     „Art = paRabatt → paRabatt“. Die Wörter liefert die Oberfläche
///     (TAtlasWhyHereTexts), damit dieser Teil ohne Texttabellen auskommt.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.WhyHere;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Debugger.Debug.Contract.WhyHere,
  Atlas.IDE.Debugger.Debug.Internals.ConditionLogic;

type
  TAtlasWhyHereState = Atlas.IDE.Debugger.Debug.Contract.WhyHere.TAtlasWhyHereState;
  TAtlasWhyHereTruth = Atlas.IDE.Debugger.Debug.Contract.WhyHere.TAtlasWhyHereTruth;

  TAtlasWhyHerePart = Atlas.IDE.Debugger.Debug.Contract.WhyHere.TAtlasWhyHerePart;

  TAtlasWhyHereBlock = Atlas.IDE.Debugger.Debug.Contract.WhyHere.TAtlasWhyHereBlock;

  TAtlasWhyHereBlocks = Atlas.IDE.Debugger.Debug.Contract.WhyHere.TAtlasWhyHereBlocks;

  TAtlasWhyHereTexts = Atlas.IDE.Debugger.Debug.Contract.WhyHere.TAtlasWhyHereTexts;

  TAtlasWhyHereRef = Atlas.IDE.Debugger.Debug.Contract.WhyHere.TAtlasWhyHereRef;

  TAtlasWhyHere = class(TInterfacedObject, IAtlasWhyHere)
  public const
    cCommand = cAtlasWhyHereCommand;
    /// <summary>Längere Werte werden gekürzt.</summary>
    cMaxValueLength = 40;
  private
    FFileName: string;
    FBlocks: TAtlasWhyHereBlocks;
    /// <summary>Je Block der Baum der Bedingung für TAtlasConditionLogic, mit den ausgewerteten Teilen.</summary>
    FNodes: TArray<TAtlasConditionNodes>;
    /// <summary>Wertet Atlas den Teil APart über den Debugger aus (Werte und Vergleiche, nicht and/or/xor)?</summary>
    function Evaluable(ABlock, APart: Integer): Boolean;
    /// <summary>Teil APart mit Wert als Text; nicht gebrauchte Teile erhalten den Hinweis „nicht gebraucht“.</summary>
    function Render(ABlock, APart: Integer; const ATexts: TAtlasWhyHereTexts): string;
    /// <summary>Wert des Teils APart nach seinem Stand (Wert, Fehler, offen, Aufruf nicht erlaubt).</summary>
    function RenderValue(ABlock, APart: Integer; const ATexts: TAtlasWhyHereTexts): string;
    /// <summary>Text für den Wahrheitswert ATruth (wahr, falsch, unbekannt).</summary>
    class function TruthText(ATruth: TAtlasWhyHereTruth; const ATexts: TAtlasWhyHereTexts): string; static;
    /// <summary>with-Block als Text aus seinen Teilen.</summary>
    class function WithText(const ABlock: TAtlasWhyHereBlock): string; static;
    /// <summary>Text eines case-Blocks: Selektor mit Wert und gewählter Zweig.</summary>
    function CaseText(ABlock: Integer; const ATexts: TAtlasWhyHereTexts): string;
    /// <summary>Bedingung von if, while und repeat mit Werten und Ergebnis.</summary>
    function ConditionText(ABlock: Integer; const ATexts: TAtlasWhyHereTexts): string;
    /// <summary>Text eines Blocks am Zeilenende je nach Art.</summary>
    function BlockText(ABlock: Integer; const ATexts: TAtlasWhyHereTexts): string;
  public
    /// <summary>Teil der Antwort lesen (auch für die Vorhersage, #2169).</summary>
    class function ReadPart(AItem: TJSONObject): TAtlasWhyHerePart; static;
    /// <summary>Block der Antwort lesen: kind, line, branch und parts.</summary>
    class function ReadBlock(AItem: TJSONObject): TAtlasWhyHereBlock; static;
    /// <summary>Kinder des Teils APart im Block ABlock, in Reihenfolge.</summary>
    function ChildrenOf(ABlock, APart: Integer): TArray<Integer>;
    /// <summary>Argumente des Befehls als JSON: [uri, line, depth].</summary>
    class function Arguments(const AUri: string; ALine, ADepth: Integer): string; static;
    /// <summary>Antwort des Servers lesen; False ohne format 1.</summary>
    class function ReadAnswer(AJson: TJSONValue; out ABlocks: TAtlasWhyHereBlocks): Boolean; static;
    /// <summary>Wie ReadAnswer, aus dem JSON-Text der Antwort; False bei leerem oder kaputtem Text.</summary>
    class function ReadAnswerText(const AText: string; out ABlocks: TAtlasWhyHereBlocks): Boolean; static;
    /// <inheritdoc/>
    procedure Start(const AFileName: string; const ABlocks: TAtlasWhyHereBlocks);
    /// <inheritdoc/>
    procedure Clear;
    /// <inheritdoc/>
    function Active: Boolean;
    /// <inheritdoc/>
    function NextPending(out ARef: TAtlasWhyHereRef): Boolean;
    /// <inheritdoc/>
    procedure Put(const ARef: TAtlasWhyHereRef; const AValue: string; AOk: Boolean);
    /// <inheritdoc/>
    function CallsAt(ALine: Integer): TArray<string>;
    /// <inheritdoc/>
    procedure AllowCalls(ALine: Integer);
    /// <summary>Wird der Teil gebraucht? False, wenn ein Kurzschluss vorher entschieden hat.</summary>
    function Needed(ABlock, APart: Integer): Boolean;
    /// <summary>Wahrheitswert des Teils APart von Block ABlock (Verknüpfungen aus ihren Teilen gerechnet).</summary>
    function Truth(ABlock, APart: Integer): TAtlasWhyHereTruth;
    /// <inheritdoc/>
    function LineText(const AFileName: string; ALine: Integer; const ATexts: TAtlasWhyHereTexts): string;
    /// <summary>Datei des Halts.</summary>
    property FileName: string read FFileName;
    /// <summary>Blöcke der Antwort des Servers für den Halt.</summary>
    property Blocks: TAtlasWhyHereBlocks read FBlocks;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Text.Json,
  Atlas.Text.PathKeys;

const
  cArrow = ' → ';

{ TAtlasWhyHere }

function TAtlasWhyHere.Evaluable(ABlock, APart: Integer): Boolean;
var
  mKind: string;
begin
  // Nur Werte und Vergleiche; die logischen Verknüpfungen rechnet Atlas selbst.
  mKind := FBlocks[ABlock].Parts[APart].Kind;
  Result := (mKind = 'value') or (mKind = 'compare');
end;

function TAtlasWhyHere.Render(ABlock, APart: Integer; const ATexts: TAtlasWhyHereTexts): string;
var
  mItem: TAtlasWhyHerePart;
  mChildren: TArray<Integer>;
  mTexts: TArray<string>;
  mChild: Integer;
begin
  mItem := FBlocks[ABlock].Parts[APart];
  if not Needed(ABlock, APart) then
  begin
    Exit(ATexts.NotNeeded);
  end;
  mChildren := ChildrenOf(ABlock, APart);
  if mItem.Kind = 'value' then
  begin
    Exit(RenderValue(ABlock, APart, ATexts));
  end;
  if (mItem.Kind = 'compare') and (Length(mChildren) = 2) then
  begin
    Exit('(' + Render(ABlock, mChildren[0], ATexts) + ' ' + mItem.Operator_ + ' ' +
      Render(ABlock, mChildren[1], ATexts) + ')');
  end;
  if (mItem.Kind = 'not') and (Length(mChildren) = 1) then
  begin
    Exit('not ' + Render(ABlock, mChildren[0], ATexts));
  end;
  mTexts := nil;
  for mChild in mChildren do
  begin
    mTexts := mTexts + [Render(ABlock, mChild, ATexts)];
  end;
  Result := string.Join(' ' + mItem.Operator_ + ' ', mTexts);
  if Result = '' then
  begin
    Result := RenderValue(ABlock, APart, ATexts);
  end;
end;

class function TAtlasWhyHere.TruthText(ATruth: TAtlasWhyHereTruth; const ATexts: TAtlasWhyHereTexts): string;
begin
  case ATruth of
    TAtlasWhyHereTruth.IsTrue:
      Result := 'True';
    TAtlasWhyHereTruth.IsFalse:
      Result := 'False';
  else
    Result := ATexts.Failed;
  end;
end;

class function TAtlasWhyHere.WithText(const ABlock: TAtlasWhyHereBlock): string;
var
  mParts: TArray<string>;
  mIndex: Integer;
begin
  mParts := nil;
  for mIndex := 0 to High(ABlock.Parts) do
  begin
    mParts := mParts + [ABlock.Parts[mIndex].Text];
  end;
  Result := 'with ' + string.Join(', ', mParts);
end;

function TAtlasWhyHere.CaseText(ABlock: Integer; const ATexts: TAtlasWhyHereTexts): string;
begin
  Result := FBlocks[ABlock].Parts[0].Text + ' = ' + Render(ABlock, 0, ATexts) + cArrow;
  if FBlocks[ABlock].Branch = 'else' then
  begin
    Result := Result + ATexts.ElseBranch;
  end
  else
  begin
    Result := Result + FBlocks[ABlock].Branch;
  end;
end;

function TAtlasWhyHere.ConditionText(ABlock: Integer; const ATexts: TAtlasWhyHereTexts): string;
begin
  // if, while, repeat: Bedingung mit Werten und Ergebnis.
  Result := Render(ABlock, 0, ATexts) + cArrow + TruthText(Truth(ABlock, 0), ATexts);
  if (FBlocks[ABlock].Kind = 'if') and (FBlocks[ABlock].Branch = 'else') then
  begin
    Result := Result + ', ' + ATexts.ElseBranch;
  end;
end;

function TAtlasWhyHere.BlockText(ABlock: Integer; const ATexts: TAtlasWhyHereTexts): string;
var
  mBlock: TAtlasWhyHereBlock;
begin
  mBlock := FBlocks[ABlock];
  if Length(mBlock.Parts) = 0 then
  begin
    Result := '';
  end
  else if mBlock.Kind = 'with' then
  begin
    Result := WithText(mBlock);
  end
  else if (mBlock.Kind = 'for') and (Length(mBlock.Parts) = 2) then
  begin
    Result := mBlock.Parts[0].Text + ' = ' + Render(ABlock, 0, ATexts) + ' ' + ATexts.Of_ + ' ' +
      Render(ABlock, 1, ATexts);
  end
  else if mBlock.Kind = 'forIn' then
  begin
    Result := mBlock.Parts[0].Text + ' = ' + Render(ABlock, 0, ATexts);
  end
  else if mBlock.Kind = 'case' then
  begin
    Result := CaseText(ABlock, ATexts);
  end
  else
  begin
    Result := ConditionText(ABlock, ATexts);
  end;
end;

class function TAtlasWhyHere.ReadPart(AItem: TJSONObject): TAtlasWhyHerePart;
begin
  Result := Default(TAtlasWhyHerePart);
  Result.Kind := TJsonRead.Text(AItem, 'kind');
  Result.Operator_ := TJsonRead.Text(AItem, 'operator');
  Result.Text := TJsonRead.Text(AItem, 'text');
  Result.Parent := TJsonRead.IntOr(AItem, 'parent', -1);
  Result.Call := TJsonRead.Flag(AItem, 'call');
end;

class function TAtlasWhyHere.ReadBlock(AItem: TJSONObject): TAtlasWhyHereBlock;
var
  mParts: TJSONValue;
  mIndex: Integer;
begin
  Result := Default(TAtlasWhyHereBlock);
  Result.Kind := TJsonRead.Text(AItem, 'kind');
  Result.Line := TJsonRead.IntOr(AItem, 'line', -1);
  Result.Branch := TJsonRead.Text(AItem, 'branch');
  Result.Descending := TJsonRead.Flag(AItem, 'descending');
  mParts := AItem.GetValue('parts');
  if not (mParts is TJSONArray) then
  begin
    Exit;
  end;
  SetLength(Result.Parts, TJSONArray(mParts).Count);
  for mIndex := 0 to TJSONArray(mParts).Count - 1 do
  begin
    if TJSONArray(mParts).Items[mIndex] is TJSONObject then
    begin
      Result.Parts[mIndex] := ReadPart(TJSONObject(TJSONArray(mParts).Items[mIndex]));
    end;
  end;
end;

function TAtlasWhyHere.ChildrenOf(ABlock, APart: Integer): TArray<Integer>;
begin
  Result := TAtlasConditionLogic.ChildrenOf(FNodes[ABlock], APart);
end;

class function TAtlasWhyHere.Arguments(const AUri: string; ALine, ADepth: Integer): string;
var
  mItems: TJSONArray;
begin
  mItems := TJSONArray.Create;
  try
    mItems.Add(AUri);
    mItems.Add(ALine);
    mItems.Add(ADepth);
    Result := mItems.ToJSON;
  finally
    mItems.Free;
  end;
end;

class function TAtlasWhyHere.ReadAnswer(AJson: TJSONValue; out ABlocks: TAtlasWhyHereBlocks): Boolean;
var
  mBlocks: TJSONValue;
  mItem: TJSONValue;
  mBlock: TAtlasWhyHereBlock;
begin
  ABlocks := nil;
  Result := (AJson is TJSONObject) and (TJsonRead.IntOr(TJSONObject(AJson), 'format', 0) = 1);
  if not Result then
  begin
    Exit;
  end;
  mBlocks := TJSONObject(AJson).GetValue('blocks');
  if not (mBlocks is TJSONArray) then
  begin
    Exit;
  end;
  for mItem in TJSONArray(mBlocks) do
  begin
    if mItem is TJSONObject then
    begin
      mBlock := ReadBlock(TJSONObject(mItem));
      if (mBlock.Kind <> '') and (mBlock.Line >= 0) then
      begin
        ABlocks := ABlocks + [mBlock];
      end;
    end;
  end;
end;

class function TAtlasWhyHere.ReadAnswerText(const AText: string; out ABlocks: TAtlasWhyHereBlocks): Boolean;
var
  mJson: TJSONValue;
begin
  ABlocks := nil;
  Result := False;
  if AText = '' then
  begin
    Exit;
  end;
  mJson := TJSONObject.ParseJSONValue(AText);
  try
    Result := ReadAnswer(mJson, ABlocks);
  finally
    mJson.Free;
  end;
end;

procedure TAtlasWhyHere.Start(const AFileName: string; const ABlocks: TAtlasWhyHereBlocks);
var
  mBlock, mPart: Integer;
begin
  FFileName := AFileName;
  FBlocks := Copy(ABlocks);
  FNodes := nil;
  SetLength(FNodes, Length(FBlocks));
  for mBlock := 0 to High(FBlocks) do
  begin
    SetLength(FNodes[mBlock], Length(FBlocks[mBlock].Parts));
    for mPart := 0 to High(FBlocks[mBlock].Parts) do
    begin
      FNodes[mBlock][mPart].Kind := FBlocks[mBlock].Parts[mPart].Kind;
      FNodes[mBlock][mPart].Parent := FBlocks[mBlock].Parts[mPart].Parent;
      FNodes[mBlock][mPart].Known := TAtlasWhyHereTruth.Unknown;
      FBlocks[mBlock].Parts[mPart].State := TAtlasWhyHereState.Pending;
      FBlocks[mBlock].Parts[mPart].Value := '';
      // with ist nur ein Hinweis; bei for … in zählt nur die Schleifenvariable, nicht die Sammlung.
      // and, or, xor und not rechnet Atlas selbst aus.
      if (FBlocks[mBlock].Kind = 'with') or ((FBlocks[mBlock].Kind = 'forIn') and (mPart > 0)) or
        not Evaluable(mBlock, mPart) then
      begin
        FBlocks[mBlock].Parts[mPart].State := TAtlasWhyHereState.Skipped;
      end;
    end;
  end;
end;

procedure TAtlasWhyHere.Clear;
begin
  FFileName := '';
  FBlocks := nil;
  FNodes := nil;
end;

function TAtlasWhyHere.Active: Boolean;
begin
  Result := Length(FBlocks) > 0;
end;

function TAtlasWhyHere.NextPending(out ARef: TAtlasWhyHereRef): Boolean;
var
  mBlock, mPart: Integer;
  mItem: TAtlasWhyHerePart;
begin
  ARef := Default(TAtlasWhyHereRef);
  for mBlock := 0 to High(FBlocks) do
  begin
    for mPart := 0 to High(FBlocks[mBlock].Parts) do
    begin
      mItem := FBlocks[mBlock].Parts[mPart];
      if (mItem.State <> TAtlasWhyHereState.Pending) or (mItem.Call and not mItem.Allowed) then
      begin
        Continue;
      end;
      if not Needed(mBlock, mPart) then
      begin
        Continue;
      end;
      ARef.Block := mBlock;
      ARef.Part := mPart;
      ARef.Expression := mItem.Text;
      ARef.SideEffects := mItem.Call;
      Exit(True);
    end;
  end;
  Result := False;
end;

function TAtlasWhyHere.RenderValue(ABlock, APart: Integer; const ATexts: TAtlasWhyHereTexts): string;
var
  mItem: TAtlasWhyHerePart;
begin
  mItem := FBlocks[ABlock].Parts[APart];
  case mItem.State of
    TAtlasWhyHereState.Value:
      Result := TAtlasConditionLogic.Shorten(mItem.Value, cMaxValueLength);
    TAtlasWhyHereState.Failed:
      Result := ATexts.Failed;
    TAtlasWhyHereState.Skipped:
      Result := mItem.Text;
  else
    Result := '…';
    if mItem.Call and not mItem.Allowed then
    begin
      Result := ATexts.NotEvaluated;
    end;
  end;
end;

procedure TAtlasWhyHere.Put(const ARef: TAtlasWhyHereRef; const AValue: string; AOk: Boolean);
begin
  if (ARef.Block < 0) or (ARef.Block > High(FBlocks)) or (ARef.Part < 0) or
    (ARef.Part > High(FBlocks[ARef.Block].Parts)) then
  begin
    Exit;
  end;
  if AOk then
  begin
    FBlocks[ARef.Block].Parts[ARef.Part].State := TAtlasWhyHereState.Value;
    FBlocks[ARef.Block].Parts[ARef.Part].Value := AValue;
    FNodes[ARef.Block][ARef.Part].Known := TAtlasConditionLogic.TruthOfText(AValue);
  end
  else
  begin
    FBlocks[ARef.Block].Parts[ARef.Part].State := TAtlasWhyHereState.Failed;
    FBlocks[ARef.Block].Parts[ARef.Part].Value := '';
    FNodes[ARef.Block][ARef.Part].Known := TAtlasWhyHereTruth.Unknown;
  end;
end;

function TAtlasWhyHere.CallsAt(ALine: Integer): TArray<string>;
var
  mBlock, mPart: Integer;
  mItem: TAtlasWhyHerePart;
begin
  Result := nil;
  for mBlock := 0 to High(FBlocks) do
  begin
    if FBlocks[mBlock].Line <> ALine then
    begin
      Continue;
    end;
    for mPart := 0 to High(FBlocks[mBlock].Parts) do
    begin
      mItem := FBlocks[mBlock].Parts[mPart];
      // Nur die innersten Aufrufe nennen: ein Vergleich mit Aufruf nennt seine Seite.
      if mItem.Call and not mItem.Allowed and Evaluable(mBlock, mPart) and
        (mItem.State = TAtlasWhyHereState.Pending) and (Length(ChildrenOf(mBlock, mPart)) = 0) then
      begin
        Result := Result + [mItem.Text];
      end;
    end;
  end;
end;

procedure TAtlasWhyHere.AllowCalls(ALine: Integer);
var
  mBlock, mPart: Integer;
begin
  for mBlock := 0 to High(FBlocks) do
  begin
    if FBlocks[mBlock].Line = ALine then
    begin
      for mPart := 0 to High(FBlocks[mBlock].Parts) do
      begin
        if FBlocks[mBlock].Parts[mPart].Call then
        begin
          FBlocks[mBlock].Parts[mPart].Allowed := True;
        end;
      end;
    end;
  end;
end;

function TAtlasWhyHere.Needed(ABlock, APart: Integer): Boolean;
begin
  Result := TAtlasConditionLogic.Needed(FNodes[ABlock], APart);
end;

function TAtlasWhyHere.Truth(ABlock, APart: Integer): TAtlasWhyHereTruth;
begin
  Result := TAtlasConditionLogic.Truth(FNodes[ABlock], APart);
end;

function TAtlasWhyHere.LineText(const AFileName: string; ALine: Integer; const ATexts: TAtlasWhyHereTexts): string;
var
  mBlock: Integer;
  mTexts: TArray<string>;
begin
  Result := '';
  if not TPathKeys.Same(AFileName, FFileName) then
  begin
    Exit;
  end;
  mTexts := nil;
  for mBlock := 0 to High(FBlocks) do
  begin
    if FBlocks[mBlock].Line = ALine then
    begin
      mTexts := mTexts + [BlockText(mBlock, ATexts)];
    end;
  end;
  Result := string.Join('  ·  ', mTexts);
end;

end.
