/// <summary>Ordnung „Aufrufe“ der Gliederung: Einstiege oben, gerufene Methoden darunter.</summary>
/// <remarks>
/// Ordnung „Aufrufe“ der Gliederung (#2580), ohne VCL und Open Tools API:
/// - FromJson liest die Antwort von atlas.server.unitCalls (je implementierter Methode die gerufenen Methoden
///   derselben Klasse in der Reihenfolge des ersten Aufrufs).
/// - Order ordnet die Einträge der Quelltextreihenfolge je Typ um: oben die Einstiege (öffentliche und veröffentlichte
///   Methoden, override und Methoden, die in der Klasse niemand ruft) in Quelltextreihenfolge, darunter eingerückt
///   die gerufenen Methoden in Aufrufreihenfolge, rekursiv. Wer schon steht, erscheint an weiteren Stellen nur als
///   Verweis (Kind Reference); so endet auch Rekursion. Danach verschachtelte Typen und übrige Einträge, ganz
///   unten unter der Kopfzeile „Daten“ (Kind Data) Felder, Properties, Konstanten und Variablen.
/// - Was die Einträge der Quelltextreihenfolge nicht enthalten (Filter), erscheint auch nicht als Verweis.</remarks>
unit Atlas.IDE.Editor.Outline.Internals.CallPlan;

interface

uses
  Atlas.Plugin.Outline.Contract,
  Atlas.IDE.Editor.Outline.Contract.Calls;

type
  /// <summary>Rechnung der Ordnung „Aufrufe“; ohne Zustand.</summary>
  TAtlasOutlineCallPlan = class(TInterfacedObject, IAtlasOutlineCallPlan)
  public
    /// <inheritdoc/>
    function FromJson(const AText: string): TAtlasOutlineCalls;
    /// <inheritdoc/>
    function Order(const ANodes: TAtlasOutlineNodes; const ASource: TArray<TAtlasOutlineCallSource>;
      const ACalls: TAtlasOutlineCalls): TArray<TAtlasOutlineCallEntry>;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Text.Names;

const
  /// <summary>Source der Kopfzeile „Daten“: kein Eintrag.</summary>
  cNoSource = -1;

type
  /// <summary>Direktes Mitglied eines Typs: Zeile und Ende seines Teilbaums (exklusiv) in den Quellzeilen.</summary>
  TMember = record
    Row: Integer;
    Stop: Integer;
  end;

  TCallOrderBuilder = class
  private
    FNodes: TAtlasOutlineNodes;
    FSource: TArray<TAtlasOutlineCallSource>;
    FCalls: TAtlasOutlineCalls;
    FOutput: TList<TAtlasOutlineCallEntry>;
    /// <summary>Ende des Teilbaums der Quellzeile AIndex (exklusiv).</summary>
    function StopOf(AIndex: Integer): Integer;
    /// <summary>Zeilen AFrom bis vor ATo übernehmen, Tiefe um AShift verschoben; Typen darin umordnen. AOwner:
    /// qualifizierter Name des umgebenden Typs, '' außerhalb.</summary>
    procedure Copy(AFrom, ATo, AShift: Integer; const AOwner: string);
    /// <summary>Mitglieder des Typs in Zeile ATypeRow (bis vor AStop) in der Ordnung „Aufrufe“.</summary>
    procedure EmitType(ATypeRow, AStop, AShift: Integer; const AOwner: string);
    /// <summary>Eintrag AIndex aus FSource übernehmen, Tiefe um AShift verschoben.</summary>
    procedure Add(AIndex, AShift: Integer);
  public
    constructor Create(const ANodes: TAtlasOutlineNodes; const ASource: TArray<TAtlasOutlineCallSource>;
      const ACalls: TAtlasOutlineCalls);
    destructor Destroy; override;
    function Build: TArray<TAtlasOutlineCallEntry>;
  end;

  /// <summary>Mitglieder eines Typs: Methoden nach Namen, Einstiege und was schon steht.</summary>
  TTypeOrder = class
  private
    FBuilder: TCallOrderBuilder;
    FOwner: string;
    FDepth: Integer;
    FMembers: TArray<TMember>;
    /// <summary>Methoden nach großgeschriebenem Namen: Indizes in FMembers (Überladungen).</summary>
    FMethods: TObjectDictionary<string, TList<Integer>>;
    FCallees: TDictionary<string, TArray<string>>;
    FCalled: TDictionary<string, Boolean>;
    FDone: TDictionary<string, Boolean>;
    function NodeOf(AMember: Integer): TAtlasOutlineNode;
    function IsEntry(AMember: Integer): Boolean;
    procedure EmitMethod(const AKey: string; ADepth: Integer);
    procedure EmitReference(const AKey: string; ADepth: Integer);
    procedure EmitMember(AMember, ADepth: Integer);
    procedure CollectCalls(const AOwner: string);
    procedure EmitData(ATypeNode: Integer);
  public
    constructor Create(ABuilder: TCallOrderBuilder; const AMembers: TArray<TMember>; ADepth: Integer;
      const AOwner: string);
    destructor Destroy; override;
    procedure Emit(ATypeNode: Integer);
  end;

/// <summary>Stelle der Ordnung aus ihren Teilen.</summary>
function EntryOf(AKind: TAtlasOutlineCallKind; ASource, ANode, ADepth: Integer): TAtlasOutlineCallEntry;
begin
  Result.Kind := AKind;
  Result.Source := ASource;
  Result.Node := ANode;
  Result.Depth := ADepth;
end;

function IsData(ACategory: TAtlasOutlineCategory): Boolean;
begin
  Result := ACategory in [TAtlasOutlineCategory.Field, TAtlasOutlineCategory.PropertyDecl,
    TAtlasOutlineCategory.Constant, TAtlasOutlineCategory.Variable];
end;

function CallsOf(AItem: TJSONObject): TAtlasOutlineMethodCalls;
var
  mCallees: TJSONArray;
  mIndex: Integer;
begin
  Result := Default(TAtlasOutlineMethodCalls);
  Result.Owner := AItem.GetValue<string>('owner', '');
  Result.Name := AItem.GetValue<string>('name', '');
  mCallees := AItem.GetValue<TJSONArray>('calls', nil);
  if mCallees = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mCallees.Count - 1 do
  begin
    if mCallees.Items[mIndex] is TJSONString then
    begin
      Result.Callees := Result.Callees + [mCallees.Items[mIndex].Value];
    end;
  end;
end;

/// <summary>Aufrufe aus der gelesenen Antwort AValue; leer bei nil oder unbekanntem Format.</summary>
function AllCallsOf(AValue: TJSONValue): TAtlasOutlineCalls;
var
  mMethods: TJSONArray;
  mIndex: Integer;
begin
  Result := nil;
  if not (AValue is TJSONObject) then
  begin
    Exit;
  end;
  mMethods := TJSONObject(AValue).GetValue<TJSONArray>('methods', nil);
  if mMethods = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mMethods.Count - 1 do
  begin
    if mMethods.Items[mIndex] is TJSONObject then
    begin
      Result := Result + [CallsOf(TJSONObject(mMethods.Items[mIndex]))];
    end;
  end;
end;

{ TAtlasOutlineCallPlan }

function TAtlasOutlineCallPlan.FromJson(const AText: string): TAtlasOutlineCalls;
var
  mValue: TJSONValue;
begin
  mValue := TJSONObject.ParseJSONValue(AText);
  try
    Result := AllCallsOf(mValue);
  finally
    mValue.Free;
  end;
end;

function TAtlasOutlineCallPlan.Order(const ANodes: TAtlasOutlineNodes;
  const ASource: TArray<TAtlasOutlineCallSource>; const ACalls: TAtlasOutlineCalls): TArray<TAtlasOutlineCallEntry>;
var
  mBuilder: TCallOrderBuilder;
begin
  mBuilder := TCallOrderBuilder.Create(ANodes, ASource, ACalls);
  try
    Result := mBuilder.Build;
  finally
    mBuilder.Free;
  end;
end;

{ TCallOrderBuilder }

constructor TCallOrderBuilder.Create(const ANodes: TAtlasOutlineNodes;
  const ASource: TArray<TAtlasOutlineCallSource>; const ACalls: TAtlasOutlineCalls);
begin
  inherited Create;
  FNodes := ANodes;
  FSource := ASource;
  FCalls := ACalls;
  FOutput := TList<TAtlasOutlineCallEntry>.Create;
end;

destructor TCallOrderBuilder.Destroy;
begin
  FOutput.Free;
  inherited Destroy;
end;

function TCallOrderBuilder.Build: TArray<TAtlasOutlineCallEntry>;
begin
  FOutput.Clear;
  Copy(0, Length(FSource), 0, '');
  Result := FOutput.ToArray;
end;

function TCallOrderBuilder.StopOf(AIndex: Integer): Integer;
begin
  Result := AIndex + 1;
  while (Result < Length(FSource)) and (FSource[Result].Depth > FSource[AIndex].Depth) do
  begin
    Inc(Result);
  end;
end;

procedure TCallOrderBuilder.Add(AIndex, AShift: Integer);
begin
  FOutput.Add(EntryOf(TAtlasOutlineCallKind.Entry, AIndex, FSource[AIndex].Node, FSource[AIndex].Depth + AShift));
end;

procedure TCallOrderBuilder.Copy(AFrom, ATo, AShift: Integer; const AOwner: string);
var
  mIndex, mStop: Integer;
begin
  mIndex := AFrom;
  while mIndex < ATo do
  begin
    if FNodes[FSource[mIndex].Node].Category = TAtlasOutlineCategory.TypeDecl then
    begin
      mStop := StopOf(mIndex);
      EmitType(mIndex, mStop, AShift, AOwner);
      mIndex := mStop;
      Continue;
    end;
    Add(mIndex, AShift);
    Inc(mIndex);
  end;
end;

procedure TCallOrderBuilder.EmitType(ATypeRow, AStop, AShift: Integer; const AOwner: string);
var
  mOwner: string;
  mMembers: TArray<TMember>;
  mMember: TMember;
  mIndex: Integer;
  mOrder: TTypeOrder;
begin
  Add(ATypeRow, AShift);
  mOwner := TTextNames.WithoutGenerics(FNodes[FSource[ATypeRow].Node].Name);
  if AOwner <> '' then
  begin
    mOwner := AOwner + '.' + mOwner;
  end;
  mMembers := nil;
  mIndex := ATypeRow + 1;
  while mIndex < AStop do
  begin
    mMember.Row := mIndex;
    mMember.Stop := StopOf(mIndex);
    mMembers := mMembers + [mMember];
    mIndex := mMember.Stop;
  end;
  mOrder := TTypeOrder.Create(Self, mMembers, FSource[ATypeRow].Depth + 1 + AShift, mOwner);
  try
    mOrder.Emit(FSource[ATypeRow].Node);
  finally
    mOrder.Free;
  end;
end;

{ TTypeOrder }

constructor TTypeOrder.Create(ABuilder: TCallOrderBuilder; const AMembers: TArray<TMember>; ADepth: Integer;
  const AOwner: string);
var
  mIndex: Integer;
  mKey: string;
  mList: TList<Integer>;
begin
  inherited Create;
  FBuilder := ABuilder;
  FOwner := AOwner;
  FMembers := AMembers;
  FDepth := ADepth;
  FMethods := TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
  FCallees := TDictionary<string, TArray<string>>.Create;
  FCalled := TDictionary<string, Boolean>.Create;
  FDone := TDictionary<string, Boolean>.Create;
  for mIndex := 0 to High(FMembers) do
  begin
    if NodeOf(mIndex).Category <> TAtlasOutlineCategory.Method then
    begin
      Continue;
    end;
    mKey := UpperCase(NodeOf(mIndex).Name);
    if not FMethods.TryGetValue(mKey, mList) then
    begin
      mList := TList<Integer>.Create;
      FMethods.Add(mKey, mList);
    end;
    mList.Add(mIndex);
  end;
  CollectCalls(AOwner);
end;

destructor TTypeOrder.Destroy;
begin
  FDone.Free;
  FCalled.Free;
  FCallees.Free;
  FMethods.Free;
  inherited Destroy;
end;

function TTypeOrder.NodeOf(AMember: Integer): TAtlasOutlineNode;
begin
  Result := FBuilder.FNodes[FBuilder.FSource[FMembers[AMember].Row].Node];
end;

procedure TTypeOrder.CollectCalls(const AOwner: string);
var
  mCalls: TAtlasOutlineMethodCalls;
  mCallee, mKey: string;
begin
  for mCalls in FBuilder.FCalls do
  begin
    if not SameText(mCalls.Owner, AOwner) then
    begin
      Continue;
    end;
    mKey := UpperCase(mCalls.Name);
    FCallees.AddOrSetValue(mKey, mCalls.Callees);
    // Wer sich nur selbst ruft, bleibt ein Einstieg.
    for mCallee in mCalls.Callees do
    begin
      if not SameText(mCallee, mCalls.Name) then
      begin
        FCalled.AddOrSetValue(UpperCase(mCallee), True);
      end;
    end;
  end;
end;

function TTypeOrder.IsEntry(AMember: Integer): Boolean;
var
  mNode: TAtlasOutlineNode;
begin
  mNode := NodeOf(AMember);
  Result := (mNode.Visibility in [TAtlasOutlineVisibility.Public, TAtlasOutlineVisibility.Published]) or
    mNode.IsOverride or not FCalled.ContainsKey(UpperCase(mNode.Name));
end;

procedure TTypeOrder.EmitMember(AMember, ADepth: Integer);
var
  mShift: Integer;
begin
  mShift := ADepth - FBuilder.FSource[FMembers[AMember].Row].Depth;
  if NodeOf(AMember).Category = TAtlasOutlineCategory.TypeDecl then
  begin
    // Verschachtelter Typ: eigene Ordnung unter dem umgebenden Typ.
    FBuilder.Copy(FMembers[AMember].Row, FMembers[AMember].Stop, mShift, FOwner);
    Exit;
  end;
  FBuilder.Add(FMembers[AMember].Row, mShift);
  // Lokale Routinen bzw. Inhalt verschachtelter Typen darunter.
  FBuilder.Copy(FMembers[AMember].Row + 1, FMembers[AMember].Stop, mShift, FOwner);
end;

procedure TTypeOrder.EmitReference(const AKey: string; ADepth: Integer);
var
  mRow: Integer;
begin
  mRow := FMembers[FMethods[AKey][0]].Row;
  FBuilder.FOutput.Add(EntryOf(TAtlasOutlineCallKind.Reference, mRow, FBuilder.FSource[mRow].Node, ADepth));
end;

procedure TTypeOrder.EmitMethod(const AKey: string; ADepth: Integer);
var
  mMember: Integer;
  mCallees: TArray<string>;
  mCallee, mCalleeKey: string;
begin
  FDone.AddOrSetValue(AKey, True);
  for mMember in FMethods[AKey] do
  begin
    EmitMember(mMember, ADepth);
  end;
  if not FCallees.TryGetValue(AKey, mCallees) then
  begin
    Exit;
  end;
  for mCallee in mCallees do
  begin
    mCalleeKey := UpperCase(mCallee);
    if not FMethods.ContainsKey(mCalleeKey) then
    begin
      Continue;
    end;
    if FDone.ContainsKey(mCalleeKey) then
    begin
      EmitReference(mCalleeKey, ADepth + 1);
    end
    else
    begin
      EmitMethod(mCalleeKey, ADepth + 1);
    end;
  end;
end;

procedure TTypeOrder.Emit(ATypeNode: Integer);
var
  mIndex: Integer;
  mKey: string;
begin
  // Einstiege, dann übrige Methoden (nur von Methoden ohne Einstieg gerufen) in Quelltextreihenfolge.
  for mIndex := 0 to High(FMembers) do
  begin
    mKey := UpperCase(NodeOf(mIndex).Name);
    if (NodeOf(mIndex).Category = TAtlasOutlineCategory.Method) and not FDone.ContainsKey(mKey) and
      IsEntry(mIndex) then
    begin
      EmitMethod(mKey, FDepth);
    end;
  end;
  for mIndex := 0 to High(FMembers) do
  begin
    mKey := UpperCase(NodeOf(mIndex).Name);
    if NodeOf(mIndex).Category = TAtlasOutlineCategory.Method then
    begin
      if not FDone.ContainsKey(mKey) then
      begin
        EmitMethod(mKey, FDepth);
      end;
    end
    else if not IsData(NodeOf(mIndex).Category) then
    begin
      EmitMember(mIndex, FDepth);
    end;
  end;
  EmitData(ATypeNode);
end;

procedure TTypeOrder.EmitData(ATypeNode: Integer);
var
  mIndex: Integer;
  mHasData: Boolean;
begin
  // Datenfelder und Eigenschaften gesammelt unter einer Überschrift am Ende des Typs.
  mHasData := False;
  for mIndex := 0 to High(FMembers) do
  begin
    mHasData := mHasData or IsData(NodeOf(mIndex).Category);
  end;
  if not mHasData then
  begin
    Exit;
  end;
  FBuilder.FOutput.Add(EntryOf(TAtlasOutlineCallKind.Data, cNoSource, ATypeNode, FDepth));
  for mIndex := 0 to High(FMembers) do
  begin
    if IsData(NodeOf(mIndex).Category) then
    begin
      EmitMember(mIndex, FDepth + 1);
    end;
  end;
end;

end.
