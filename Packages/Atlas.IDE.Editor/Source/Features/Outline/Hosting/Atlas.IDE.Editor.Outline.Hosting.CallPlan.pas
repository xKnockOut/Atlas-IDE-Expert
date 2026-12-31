/// <summary>Ordnung „Aufrufe“ der Gliederung: Einstiege oben, gerufene Methoden darunter.</summary>
/// <remarks>
/// Ordnung „Aufrufe“ der Gliederung (#2580), ohne VCL und Open Tools API:
/// - FromJson liest die Antwort von atlas.server.unitCalls (je implementierter Methode die gerufenen Methoden
///   derselben Klasse in der Reihenfolge des ersten Aufrufs).
/// - Rows ordnet die Zeilen der Quelltextreihenfolge je Typ um: oben die Einstiege (öffentliche und veröffentlichte
///   Methoden, override und Methoden, die in der Klasse niemand ruft) in Quelltextreihenfolge, darunter eingerückt
///   die gerufenen Methoden in Aufrufreihenfolge, rekursiv. Wer schon steht, erscheint an weiteren Stellen nur als
///   Verweis (Kind Reference); so endet auch Rekursion. Danach verschachtelte Typen und übrige Einträge, ganz
///   unten unter der Kopfzeile „Daten“ (Kind Data) Felder, Properties, Konstanten und Variablen.
/// - Was die Zeilen aus der Quelltextreihenfolge nicht enthalten (Filter), erscheint auch nicht als Verweis.</remarks>
unit Atlas.IDE.Editor.Outline.Hosting.CallPlan;

interface

uses
  System.JSON,
  Atlas.Plugin.Outline.Contract,
  Atlas.Plugin.Outline.Model;

type
  /// <summary>Implementierte Methode Owner.Name und die Methoden derselben Klasse, die sie ruft.</summary>
  TAtlasOutlineMethodCalls = record
    Owner: string;
    Name: string;
    Callees: TArray<string>;
  end;

  TAtlasOutlineCalls = TArray<TAtlasOutlineMethodCalls>;

  TAtlasOutlineCallPlan = class
  public
    /// <summary>Antwort von atlas.server.unitCalls; leer bei nil oder unbekanntem Format.</summary>
    class function FromJson(AValue: TJSONValue): TAtlasOutlineCalls; static;
    /// <summary>Zeilen ASourceRows (Quelltextreihenfolge, gefiltert) in der Ordnung „Aufrufe“.</summary>
    class function Rows(const ANodes: TAtlasOutlineNodes; const ASourceRows: TArray<TAtlasOutlineRow>;
      const ACalls: TAtlasOutlineCalls): TArray<TAtlasOutlineRow>; static;
    /// <summary>Name des Typs ANode ohne Typparameter, z. B. "TList" für "TList&lt;T&gt;".</summary>
    class function TypeName(const ANodes: TAtlasOutlineNodes; ANode: Integer): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.Names;

type
  /// <summary>Direktes Mitglied eines Typs: Zeile und Ende seines Teilbaums (exklusiv) in den Quellzeilen.</summary>
  TMember = record
    Row: Integer;
    Stop: Integer;
  end;

  TCallOrderBuilder = class
  private
    FNodes: TAtlasOutlineNodes;
    FSource: TArray<TAtlasOutlineRow>;
    FCalls: TAtlasOutlineCalls;
    FOutput: TList<TAtlasOutlineRow>;
    /// <summary>Ende des Teilbaums der Quellzeile AIndex (exklusiv).</summary>
    function StopOf(AIndex: Integer): Integer;
    /// <summary>Zeilen AFrom bis vor ATo übernehmen, Tiefe um AShift verschoben; Typen darin umordnen. AOwner:
    /// qualifizierter Name des umgebenden Typs, '' außerhalb.</summary>
    procedure Copy(AFrom, ATo, AShift: Integer; const AOwner: string);
    /// <summary>Mitglieder des Typs in Zeile ATypeRow (bis vor AStop) in der Ordnung „Aufrufe“.</summary>
    procedure EmitType(ATypeRow, AStop, AShift: Integer; const AOwner: string);
    procedure Add(const ARow: TAtlasOutlineRow; AShift: Integer);
  public
    constructor Create(const ANodes: TAtlasOutlineNodes; const ASource: TArray<TAtlasOutlineRow>;
      const ACalls: TAtlasOutlineCalls);
    destructor Destroy; override;
    function Build: TArray<TAtlasOutlineRow>;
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

function IsData(ACategory: TAtlasOutlineCategory): Boolean;
begin
  Result := ACategory in [TAtlasOutlineCategory.Field, TAtlasOutlineCategory.PropertyDecl,
    TAtlasOutlineCategory.Constant, TAtlasOutlineCategory.Variable];
end;

{ TAtlasOutlineCallPlan }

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

class function TAtlasOutlineCallPlan.FromJson(AValue: TJSONValue): TAtlasOutlineCalls;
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

class function TAtlasOutlineCallPlan.TypeName(const ANodes: TAtlasOutlineNodes; ANode: Integer): string;
begin
  Result := TTextNames.WithoutGenerics(ANodes[ANode].Name);
end;

class function TAtlasOutlineCallPlan.Rows(const ANodes: TAtlasOutlineNodes;
  const ASourceRows: TArray<TAtlasOutlineRow>; const ACalls: TAtlasOutlineCalls): TArray<TAtlasOutlineRow>;
var
  mBuilder: TCallOrderBuilder;
begin
  mBuilder := TCallOrderBuilder.Create(ANodes, ASourceRows, ACalls);
  try
    Result := mBuilder.Build;
  finally
    mBuilder.Free;
  end;
end;

{ TCallOrderBuilder }

constructor TCallOrderBuilder.Create(const ANodes: TAtlasOutlineNodes; const ASource: TArray<TAtlasOutlineRow>;
  const ACalls: TAtlasOutlineCalls);
begin
  inherited Create;
  FNodes := ANodes;
  FSource := ASource;
  FCalls := ACalls;
  FOutput := TList<TAtlasOutlineRow>.Create;
end;

destructor TCallOrderBuilder.Destroy;
begin
  FOutput.Free;
  inherited Destroy;
end;

function TCallOrderBuilder.Build: TArray<TAtlasOutlineRow>;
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

procedure TCallOrderBuilder.Add(const ARow: TAtlasOutlineRow; AShift: Integer);
var
  mRow: TAtlasOutlineRow;
begin
  mRow := ARow;
  mRow.Depth := ARow.Depth + AShift;
  FOutput.Add(mRow);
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
    Add(FSource[mIndex], AShift);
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
  Add(FSource[ATypeRow], AShift);
  mOwner := TAtlasOutlineCallPlan.TypeName(FNodes, FSource[ATypeRow].Node);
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
  FBuilder.Add(FBuilder.FSource[FMembers[AMember].Row], mShift);
  // Lokale Routinen bzw. Inhalt verschachtelter Typen darunter.
  FBuilder.Copy(FMembers[AMember].Row + 1, FMembers[AMember].Stop, mShift, FOwner);
end;

procedure TTypeOrder.EmitReference(const AKey: string; ADepth: Integer);
var
  mRow: TAtlasOutlineRow;
begin
  mRow := FBuilder.FSource[FMembers[FMethods[AKey][0]].Row];
  mRow.Depth := ADepth;
  mRow.Kind := TAtlasOutlineRowKind.Reference;
  FBuilder.FOutput.Add(mRow);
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
  mHeading: TAtlasOutlineRow;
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
  mHeading := Default(TAtlasOutlineRow);
  mHeading.Node := ATypeNode;
  mHeading.Depth := FDepth;
  mHeading.Kind := TAtlasOutlineRowKind.Data;
  FBuilder.FOutput.Add(mHeading);
  for mIndex := 0 to High(FMembers) do
  begin
    if IsData(NodeOf(mIndex).Category) then
    begin
      EmitMember(mIndex, FDepth + 1);
    end;
  end;
end;

end.
