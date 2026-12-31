/// <summary>Fenster „Variablen“ ohne Fenster und ohne IDE: Antwort des Servers und Suche nach Name oder Wert.</summary>
/// <remarks>
/// Fenster „Variablen“ (#853) ohne Fenster und ohne IDE:
///   - TAtlasVariables: Antwort von atlas.server.debugVariables lesen (Autos,
///     lokale Variablen und Ort des Halts, #2550) und die Argumente bauen.
///   - TAtlasVariableSearch: Suche nach Name oder Wert in einer TAtlasEvalList
///     (eine Zeile je Ausdruck, Kinder sind Felder bzw. Teile). Ohne Tiefe
///     sucht sie nur in dem, was schon da ist. Mit Unterelementen öffnet sie
///     selbst Knoten bis zur Tiefe Depth (NextToOpen, Wurzeln haben Tiefe 0),
///     breit zuerst; jedes Feld, das dafür ausgewertet werden muss, zählt
///     gegen Limit. Ist die Grenze erreicht, hört sie auf (Truncated).
///     Apply bestimmt Treffer und sichtbare Knoten: Treffer, ihre Vorfahren
///     (aufgeklappt) und ihre Nachfahren; was die Suche ohne Treffer geöffnet
///     hat, klappt sie wieder zu. Werte zählen nur, wenn sie nicht
///     strukturiert sind: Der Treffer liegt beim Feld, nicht beim Objekt, das
///     es im Text seines Werts mitbringt.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.Variables;

interface

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.IDE.Debugger.Debug.Contract.Evaluate,
  Atlas.IDE.Debugger.Debug.Contract.Variables;

type
  TAtlasVariables = class
  public const
    cCommand = cAtlasVariablesCommand;
  public
    /// <summary>Antwort lesen; False bei falscher Form.</summary>
    class function ReadAnswer(const AJson: TJSONValue; out AAnswer: TAtlasVariablesAnswer): Boolean; static;
    /// <summary>Wie ReadAnswer aus JSON-Text; False bei leerem oder kaputtem Text.</summary>
    class function ReadAnswerText(const AText: string; out AAnswer: TAtlasVariablesAnswer): Boolean; static;
    /// <summary>Argumente als JSON-Text: [uri, line, previousLine] (Zeilen ab 0, -1 ohne vorige).</summary>
    class function Arguments(const AUri: string; ALine, APreviousLine: Integer): string; static;
  end;

  /// <summary>Suche im Fenster „Variablen“ (IAtlasVariableSearch).</summary>
  TAtlasVariableSearch = class(TInterfacedObject, IAtlasVariableSearch)
  public const
    cDefaultDepth = 3;
    cDefaultLimit = 500;
  private
    FText: string;
    FMode: TAtlasVariableSearchMode;
    FDeep: Boolean;
    FDepth: Integer;
    FLimit: Integer;
    FEvaluations: Integer;
    FTruncated: Boolean;
    /// <summary>Von der Suche geöffnete Knoten.</summary>
    FTried: TDictionary<string, Boolean>;
    /// <summary>Darunter waren die Felder schon gezählt.</summary>
    FCounted: TDictionary<string, Boolean>;
    /// <summary>Waren vorher zu: ohne Treffer wieder zuklappen.</summary>
    FOpened: TDictionary<string, Boolean>;
    FHits: TDictionary<string, Boolean>;
    FShown: TDictionary<string, Boolean>;
    /// <summary>Bestimmt Treffer und sichtbare Knoten unter ANode; AUnderHit: Ein Vorfahre ist Treffer. True, wenn
    /// ANode sichtbar bleibt.</summary>
    function Visit(const ANode: IAtlasEvalNode; AUnderHit: Boolean): Boolean;
    /// <summary>Soll die Suche ANode in Tiefe ADepth öffnen (aufklappbar, noch nicht versucht, unter der
    /// Tiefengrenze)?</summary>
    function IsCandidate(const ANode: IAtlasEvalNode; ADepth: Integer): Boolean;
  public
    /// <summary>Suche ohne Text.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Start(const AText: string; AMode: TAtlasVariableSearchMode; ADeep: Boolean; ADepth, ALimit: Integer);
    /// <inheritdoc/>
    procedure Clear;
    /// <inheritdoc/>
    function Active: Boolean;
    /// <summary>Passt ANode zur Suche (Name bzw. einfacher Wert enthält den Text, ohne Groß/klein)?</summary>
    function Matches(const ANode: IAtlasEvalNode): Boolean;
    /// <summary>Nächster Knoten, den die Suche öffnen muss; nil, wenn sie fertig ist oder die Grenze erreicht hat.
    /// Erst fragen, wenn nichts mehr ausgewertet wird.</summary>
    function NextToOpen(const AList: IAtlasEvalList): IAtlasEvalNode;
    /// <summary>Die Suche öffnet ANode (aufgeklappt); sind seine Kinder schon da, zählen sie gleich.</summary>
    procedure Opened(const ANode: IAtlasEvalNode);
    /// <summary>Die Kinder eines geöffneten Knotens sind da: Felder mit Ausdruck zählen als Auswertungen.</summary>
    procedure Loaded(const ANode: IAtlasEvalNode);
    /// <inheritdoc/>
    function Tried(const AKey: string): Boolean;
    /// <inheritdoc/>
    function Apply(const AList: IAtlasEvalList): Integer;
    /// <inheritdoc/>
    function IsHit(const ANode: IAtlasEvalNode): Boolean;
    /// <inheritdoc/>
    function IsShown(const ANode: IAtlasEvalNode): Boolean;
    /// <inheritdoc/>
    function HitCount: Integer;
    /// <inheritdoc/>
    function GetText: string;
    /// <inheritdoc/>
    function GetMode: TAtlasVariableSearchMode;
    /// <inheritdoc/>
    function GetDeep: Boolean;
    /// <inheritdoc/>
    function GetEvaluations: Integer;
    /// <inheritdoc/>
    function GetTruncated: Boolean;
  end;

implementation

uses
  System.StrUtils,
  Atlas.IDE.Debugger.Debug.Internals.WatchScopes,
  Atlas.IDE.Debugger.Debug.Internals.Evaluate;

function StringsOf(AJson: TJSONObject; const AName: string; out AItems: TArray<string>): Boolean;
var
  mValue: TJSONValue;
  mItem: TJSONValue;
  mIndex: Integer;
begin
  AItems := nil;
  mValue := AJson.GetValue(AName);
  Result := mValue is TJSONArray;
  if not Result then
  begin
    Exit;
  end;
  for mIndex := 0 to TJSONArray(mValue).Count - 1 do
  begin
    mItem := TJSONArray(mValue).Items[mIndex];
    if (mItem is TJSONString) and (Trim(mItem.Value) <> '') then
    begin
      AItems := AItems + [Trim(mItem.Value)];
    end;
  end;
end;

{ TAtlasVariables }

class function TAtlasVariables.ReadAnswer(const AJson: TJSONValue; out AAnswer: TAtlasVariablesAnswer): Boolean;
begin
  AAnswer := Default(TAtlasVariablesAnswer);
  Result := (AJson is TJSONObject) and StringsOf(TJSONObject(AJson), 'autos', AAnswer.Autos) and
    StringsOf(TJSONObject(AJson), 'locals', AAnswer.Locals);
  if Result then
  begin
    AAnswer.Place := TAtlasWatchScopes.ReadPlace(TJSONObject(AJson));
  end
  else
  begin
    AAnswer := Default(TAtlasVariablesAnswer);
  end;
end;

class function TAtlasVariables.ReadAnswerText(const AText: string; out AAnswer: TAtlasVariablesAnswer): Boolean;
var
  mJson: TJSONValue;
begin
  AAnswer := Default(TAtlasVariablesAnswer);
  if Trim(AText) = '' then
  begin
    Exit(False);
  end;
  mJson := TJSONObject.ParseJSONValue(AText);
  try
    Result := ReadAnswer(mJson, AAnswer);
  finally
    mJson.Free;
  end;
end;

class function TAtlasVariables.Arguments(const AUri: string; ALine, APreviousLine: Integer): string;
var
  mArguments: TJSONArray;
begin
  mArguments := TJSONArray.Create;
  try
    mArguments.Add(AUri);
    mArguments.Add(ALine);
    mArguments.Add(APreviousLine);
    Result := mArguments.ToJSON;
  finally
    mArguments.Free;
  end;
end;

{ TAtlasVariableSearch }

constructor TAtlasVariableSearch.Create;
begin
  inherited Create;
  FTried := TDictionary<string, Boolean>.Create;
  FCounted := TDictionary<string, Boolean>.Create;
  FOpened := TDictionary<string, Boolean>.Create;
  FHits := TDictionary<string, Boolean>.Create;
  FShown := TDictionary<string, Boolean>.Create;
  FDepth := cDefaultDepth;
  FLimit := cDefaultLimit;
end;

destructor TAtlasVariableSearch.Destroy;
begin
  FreeAndNil(FShown);
  FreeAndNil(FHits);
  FreeAndNil(FOpened);
  FreeAndNil(FCounted);
  FreeAndNil(FTried);
  FText := '';
  inherited Destroy;
end;

function TAtlasVariableSearch.Visit(const ANode: IAtlasEvalNode; AUnderHit: Boolean): Boolean;
var
  mHit, mBelow: Boolean;
  mIndex: Integer;
begin
  mHit := Matches(ANode);
  if mHit then
  begin
    FHits.AddOrSetValue(ANode.Key, True);
  end;
  mBelow := False;
  if ANode.ChildrenLoaded then
  begin
    for mIndex := 0 to ANode.ChildCount - 1 do
    begin
      if Visit(ANode.Children[mIndex], AUnderHit or mHit) then
      begin
        mBelow := True;
      end;
    end;
  end;
  if mBelow then
  begin
    // Pfad zum Treffer aufklappen.
    ANode.Expanded := True;
  end
  else if FOpened.ContainsKey(ANode.Key) then
  begin
    ANode.Expanded := False;
  end;
  Result := mHit or mBelow;
  if Result or AUnderHit then
  begin
    FShown.AddOrSetValue(ANode.Key, True);
  end;
end;

function TAtlasVariableSearch.IsCandidate(const ANode: IAtlasEvalNode; ADepth: Integer): Boolean;
begin
  // Zu oder ohne Kinder: öffnen. Felder eines zugeklappten Knotens wertet niemand aus.
  Result := (ADepth < FDepth) and ANode.CanExpand and not FTried.ContainsKey(ANode.Key) and
    not (ANode.Expanded and ANode.ChildrenLoaded);
end;

procedure TAtlasVariableSearch.Start(const AText: string; AMode: TAtlasVariableSearchMode; ADeep: Boolean;
  ADepth, ALimit: Integer);
begin
  Clear;
  FText := Trim(AText);
  FMode := AMode;
  FDeep := ADeep;
  FDepth := ADepth;
  FLimit := ALimit;
end;

procedure TAtlasVariableSearch.Clear;
begin
  FText := '';
  FEvaluations := 0;
  FTruncated := False;
  FTried.Clear;
  FCounted.Clear;
  FOpened.Clear;
  FHits.Clear;
  FShown.Clear;
end;

function TAtlasVariableSearch.Active: Boolean;
begin
  Result := FText <> '';
end;

function TAtlasVariableSearch.Matches(const ANode: IAtlasEvalNode): Boolean;
begin
  if not Active then
  begin
    Exit(False);
  end;
  if FMode = TAtlasVariableSearchMode.Name then
  begin
    Result := ContainsText(ANode.Name, FText);
  end
  else
  begin
    Result := (ANode.State = TAtlasEvalState.Value) and not TAtlasEvalText.IsStructured(ANode.Value) and
      ContainsText(ANode.Value, FText);
  end;
end;

function TAtlasVariableSearch.NextToOpen(const AList: IAtlasEvalList): IAtlasEvalNode;
var
  mQueue: TQueue<TPair<IAtlasEvalNode, Integer>>;
  mEntry: TPair<IAtlasEvalNode, Integer>;
  mIndex: Integer;
begin
  Result := nil;
  if not Active or not FDeep or (AList = nil) or FTruncated then
  begin
    Exit;
  end;
  mQueue := TQueue<TPair<IAtlasEvalNode, Integer>>.Create;
  try
    for mIndex := 0 to AList.Count - 1 do
    begin
      mQueue.Enqueue(TPair<IAtlasEvalNode, Integer>.Create(AList.Roots[mIndex], 0));
    end;
    // Breit zuerst: Bei der Grenze sind die flachen Ebenen durchsucht.
    while mQueue.Count > 0 do
    begin
      mEntry := mQueue.Dequeue;
      if IsCandidate(mEntry.Key, mEntry.Value) then
      begin
        if FEvaluations >= FLimit then
        begin
          FTruncated := True;
          Exit(nil);
        end;
        Exit(mEntry.Key);
      end;
      if mEntry.Key.Expanded and mEntry.Key.ChildrenLoaded and (mEntry.Value < FDepth) then
      begin
        for mIndex := 0 to mEntry.Key.ChildCount - 1 do
        begin
          mQueue.Enqueue(TPair<IAtlasEvalNode, Integer>.Create(mEntry.Key.Children[mIndex], mEntry.Value + 1));
        end;
      end;
    end;
  finally
    mQueue.Free;
  end;
end;

procedure TAtlasVariableSearch.Opened(const ANode: IAtlasEvalNode);
begin
  FTried.AddOrSetValue(ANode.Key, True);
  if not ANode.Expanded then
  begin
    FOpened.AddOrSetValue(ANode.Key, True);
  end;
  ANode.Expanded := True;
  if ANode.ChildrenLoaded then
  begin
    Loaded(ANode);
  end;
end;

procedure TAtlasVariableSearch.Loaded(const ANode: IAtlasEvalNode);
var
  mIndex: Integer;
begin
  if not FTried.ContainsKey(ANode.Key) or FCounted.ContainsKey(ANode.Key) then
  begin
    Exit;
  end;
  FCounted.Add(ANode.Key, True);
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    // Teile des Ergebnis-Strings kosten keine Auswertung.
    if ANode.Children[mIndex].Expression <> '' then
    begin
      Inc(FEvaluations);
    end;
  end;
end;

function TAtlasVariableSearch.Tried(const AKey: string): Boolean;
begin
  Result := FTried.ContainsKey(AKey);
end;

function TAtlasVariableSearch.Apply(const AList: IAtlasEvalList): Integer;
var
  mIndex: Integer;
begin
  FHits.Clear;
  FShown.Clear;
  if Active and (AList <> nil) then
  begin
    for mIndex := 0 to AList.Count - 1 do
    begin
      Visit(AList.Roots[mIndex], False);
    end;
  end;
  Result := FHits.Count;
end;

function TAtlasVariableSearch.IsHit(const ANode: IAtlasEvalNode): Boolean;
begin
  Result := Active and (ANode <> nil) and FHits.ContainsKey(ANode.Key);
end;

function TAtlasVariableSearch.IsShown(const ANode: IAtlasEvalNode): Boolean;
begin
  Result := not Active or ((ANode <> nil) and FShown.ContainsKey(ANode.Key));
end;

function TAtlasVariableSearch.HitCount: Integer;
begin
  Result := FHits.Count;
end;

function TAtlasVariableSearch.GetText: string;
begin
  Result := FText;
end;

function TAtlasVariableSearch.GetMode: TAtlasVariableSearchMode;
begin
  Result := FMode;
end;

function TAtlasVariableSearch.GetDeep: Boolean;
begin
  Result := FDeep;
end;

function TAtlasVariableSearch.GetEvaluations: Integer;
begin
  Result := FEvaluations;
end;

function TAtlasVariableSearch.GetTruncated: Boolean;
begin
  Result := FTruncated;
end;

end.
