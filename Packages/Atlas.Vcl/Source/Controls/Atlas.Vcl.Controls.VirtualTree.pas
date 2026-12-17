/// <summary>Bedient die Virtual Trees der IDE (Meldungsfenster, Navigationsbaum der Optionen) über RTTI, ohne deren
/// Units einzubinden (#528, #3501).</summary>
/// <remarks>
/// Virtual Trees der IDE über RTTI bedienen (#528, #3501). Die IDE zeichnet das Meldungsfenster und seit Delphi 13
/// den Navigationsbaum von Tools › Optionen mit Virtual Trees. Atlas kann deren Units nicht einbinden; die Bäume
/// sind auch keine TCustomTreeView. Öffentliche Methoden und Eigenschaften haben aber RTTI: GetFirst, GetNext,
/// GetFirstChild, GetNextSibling, GetNodeData, FullExpand, ClearSelection, AddToSelection, ScrollIntoView,
/// FocusedNode und die indizierten Text[Node, Column] und Expanded[Node]. Knoten sind Zeiger (PVirtualNode). Jede
/// Fähigkeit ist für sich optional; Capabilities nennt, welche der Baum hat (für das Protokoll).</remarks>
unit Atlas.Vcl.Controls.VirtualTree;

interface

uses
  System.Classes,
  System.Rtti;

type
  /// <summary>Ein Virtual Tree, über RTTI erschlossen. Gültig, solange der TRttiContext von Open lebt.</summary>
  TAtlasVirtualTree = record
  private
    FTree: TComponent;
    FGetFirst: TRttiMethod;
    FGetNext: TRttiMethod;
    FGetFirstChild: TRttiMethod;
    FGetNextSibling: TRttiMethod;
    FGetNodeData: TRttiMethod;
    FFullExpand: TRttiMethod;
    FClearSelection: TRttiMethod;
    FAddToSelection: TRttiMethod;
    FScrollIntoView: TRttiMethod;
    FFocusedNode: TRttiProperty;
    FText: TRttiIndexedProperty;
    FExpanded: TRttiIndexedProperty;
    /// <summary>Verpackt den Knotenzeiger ANode als Argument vom Typ des Parameters AParameter (PVirtualNode der
    /// jeweiligen IDE-Version) für einen RTTI-Aufruf.</summary>
    class function NodeArg(AParameter: TRttiParameter; ANode: Pointer): TValue; static;
    /// <summary>Liest den Text des Knotens über die Eigenschaft Text[Node, -1] des Baums; False, wenn der Baum sie
    /// nicht lesbar hat.</summary>
    function TextByProperty(ANode: Pointer; out AText: string): Boolean;
    /// <summary>Liest den Text aus dem Objekt in den Knotendaten (Caption, Text, DisplayName oder Name, erster nicht
    /// leerer); False ohne lesbare Daten, ohne Objekt oder ohne Text.</summary>
    function TextByData(const AContext: TRttiContext; ANode: Pointer; out AText: string): Boolean;
  public
    /// <summary>Methoden und Eigenschaften von ATree suchen; fehlende bleiben nil.</summary>
    class function Open(const AContext: TRttiContext; ATree: TComponent): TAtlasVirtualTree; static;
    /// <summary>Durchlauf aller Knoten: GetFirst und GetNext.</summary>
    function CanWalk: Boolean;
    /// <summary>Kinder einzeln: GetFirstChild und GetNextSibling.</summary>
    function CanBrowse: Boolean;
    /// <summary>Knoten wählen: FocusedNode schreibbar.</summary>
    function CanSelect: Boolean;
    /// <summary>Knotendaten lesbar: GetNodeData.</summary>
    function HasNodeData: Boolean;
    /// <summary>Einen Knoten allein aufklappen: Expanded[Node] schreibbar (FullExpand klappt alles darunter auf).
    /// </summary>
    function CanExpandOne: Boolean;
    /// <summary>Erster Knoten des ganzen Baums über GetFirst; nil, wenn der Baum leer ist oder GetFirst
    /// fehlt.</summary>
    function First: Pointer;
    /// <summary>Nächster Knoten nach ANode im Durchlauf über alle Ebenen (GetNext); nil am Ende, bei ANode = nil oder
    /// ohne GetNext.</summary>
    function Next(ANode: Pointer): Pointer;
    /// <summary>Erstes Kind von ANode; ANode nil = erste Wurzel.</summary>
    function FirstChild(ANode: Pointer): Pointer;
    /// <summary>Nächster Knoten auf derselben Ebene nach ANode; nil am Ende, bei ANode = nil oder ohne
    /// GetNextSibling.</summary>
    function NextSibling(ANode: Pointer): Pointer;
    /// <summary>Zeiger auf die Daten des Knotens; nil ohne GetNodeData.</summary>
    function DataOf(ANode: Pointer): Pointer;
    /// <summary>Text des Knotens: Text[Node, -1], sonst Caption, Text, DisplayName oder Name des Objekts in den
    /// Knotendaten; leer, wenn nichts davon geht.</summary>
    function TextOf(const AContext: TRttiContext; ANode: Pointer): string;
    /// <summary>Knoten aufklappen (Expanded[Node], sonst FullExpand); die IDE legt Kinder oft erst dabei an.
    /// </summary>
    procedure Expand(ANode: Pointer);
    /// <summary>Knoten wählen, fokussieren und sichtbar machen.</summary>
    procedure Select(ANode: Pointer);
    /// <summary>Für das Protokoll: je Fähigkeit + oder -.</summary>
    function Capabilities: string;
    /// <summary>Das Objekt an APointer, wenn dort eines liegt (Klassenzeiger zeigt auf sich selbst), ohne
    /// Zugriffsfehler; sonst nil.</summary>
    class function ObjectAt(APointer: Pointer): TObject; static;
    /// <summary>Virtual Tree der IDE, auf den die gefundenen Methoden zielen; gehört der IDE.</summary>
    property Tree: TComponent read FTree;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.TypInfo;

const
  /// <summary>Spalte für Text[Node, Column]: NoColumn, der Baum nimmt dann seine Hauptspalte.</summary>
  cNoColumn = -1;
  /// <summary>Eigenschaften des Objekts in den Knotendaten, die als Text des Knotens taugen, in dieser Reihenfolge.
  /// </summary>
  cTextProps: array [0 .. 3] of string = ('Caption', 'Text', 'DisplayName', 'Name');
  /// <summary>ScrollIntoView(Node, Center, Horizontally) neuerer Versionen; ältere ohne Horizontally.</summary>
  cScrollParams = 3;
  /// <summary>Protokoll: je Fähigkeit + oder -.</summary>
  cCapabilities = 'GetFirst%s GetNext%s GetFirstChild%s GetNextSibling%s GetNodeData%s Text%s Expanded%s ' +
    'FullExpand%s FocusedNode%s AddToSelection%s ScrollIntoView%s';

/// <summary>Methode AName mit AParamCount Parametern, deren erster (falls AFirstIsNode) ein Zeiger ist.</summary>
function MethodWith(AType: TRttiType; const AName: string; AParamCount: Integer; AFirstIsNode: Boolean): TRttiMethod;
var
  mMethod: TRttiMethod;
  mParams: TArray<TRttiParameter>;
begin
  for mMethod in AType.GetMethods(AName) do
  begin
    mParams := mMethod.GetParameters;
    if Length(mParams) <> AParamCount then
    begin
      Continue;
    end;
    if AFirstIsNode and ((mParams[0].ParamType = nil) or (mParams[0].ParamType.TypeKind <> tkPointer)) then
    begin
      Continue;
    end;
    Exit(mMethod);
  end;
  Result := nil;
end;

/// <summary>Erste passende Fassung: AFirst Parameter, sonst ASecond (verschiedene Versionen des Virtual Tree).
/// </summary>
function MethodOf(AType: TRttiType; const AName: string; AFirst, ASecond: Integer; AFirstIsNode: Boolean)
  : TRttiMethod;
begin
  Result := MethodWith(AType, AName, AFirst, AFirstIsNode);
  if Result = nil then
  begin
    Result := MethodWith(AType, AName, ASecond, AFirstIsNode);
  end;
end;

/// <summary>Indizierte Eigenschaft AName mit AParamCount Indizes, deren erster ein Zeiger ist.</summary>
function IndexedWith(AType: TRttiType; const AName: string; AParamCount: Integer): TRttiIndexedProperty;
var
  mProp: TRttiIndexedProperty;
  mMethod: TRttiMethod;
  mParams: TArray<TRttiParameter>;
begin
  for mProp in AType.GetIndexedProperties do
  begin
    if not SameText(mProp.Name, AName) then
    begin
      Continue;
    end;
    mMethod := mProp.ReadMethod;
    if mMethod = nil then
    begin
      mMethod := mProp.WriteMethod;
    end;
    if mMethod = nil then
    begin
      Continue;
    end;
    mParams := mMethod.GetParameters;
    if (Length(mParams) >= AParamCount) and (mParams[0].ParamType <> nil) and
      (mParams[0].ParamType.TypeKind = tkPointer) then
    begin
      Exit(mProp);
    end;
  end;
  Result := nil;
end;

/// <summary>APointer liegt in belegtem, lesbarem Speicher.</summary>
function Readable(APointer: Pointer): Boolean;
var
  mInfo: TMemoryBasicInformation;
begin
  Result := (APointer <> nil) and (VirtualQuery(APointer, mInfo, SizeOf(mInfo)) <> 0) and
    (mInfo.State = MEM_COMMIT) and (mInfo.Protect and (PAGE_NOACCESS or PAGE_GUARD) = 0);
end;

function Plus(AValue: Boolean): string;
begin
  Result := '-';
  if AValue then
  begin
    Result := '+';
  end;
end;

{ TAtlasVirtualTree }

class function TAtlasVirtualTree.Open(const AContext: TRttiContext; ATree: TComponent): TAtlasVirtualTree;
var
  mType: TRttiType;
  mProp: TRttiProperty;
begin
  Result := Default(TAtlasVirtualTree);
  Result.FTree := ATree;
  if ATree = nil then
  begin
    Exit;
  end;
  mType := AContext.GetType(ATree.ClassType);
  if mType = nil then
  begin
    Exit;
  end;
  // Je nach Version mit oder ohne ConsiderChildrenAbove bzw. Horizontally.
  Result.FGetFirst := MethodOf(mType, 'GetFirst', 1, 0, False);
  Result.FGetNext := MethodOf(mType, 'GetNext', 2, 1, True);
  Result.FGetFirstChild := MethodWith(mType, 'GetFirstChild', 1, True);
  Result.FGetNextSibling := MethodWith(mType, 'GetNextSibling', 1, True);
  Result.FGetNodeData := MethodWith(mType, 'GetNodeData', 1, True);
  Result.FFullExpand := MethodWith(mType, 'FullExpand', 1, True);
  Result.FClearSelection := MethodWith(mType, 'ClearSelection', 0, False);
  Result.FAddToSelection := MethodOf(mType, 'AddToSelection', 2, 1, True);
  Result.FScrollIntoView := MethodOf(mType, 'ScrollIntoView', cScrollParams, cScrollParams - 1, True);
  mProp := mType.GetProperty('FocusedNode');
  if (mProp <> nil) and mProp.IsWritable and (mProp.PropertyType <> nil) and
    (mProp.PropertyType.TypeKind = tkPointer) then
  begin
    Result.FFocusedNode := mProp;
  end;
  Result.FText := IndexedWith(mType, 'Text', 2);
  Result.FExpanded := IndexedWith(mType, 'Expanded', 1);
end;

class function TAtlasVirtualTree.NodeArg(AParameter: TRttiParameter; ANode: Pointer): TValue;
begin
  TValue.Make(@ANode, AParameter.ParamType.Handle, Result);
end;

function TAtlasVirtualTree.CanWalk: Boolean;
begin
  Result := (FGetFirst <> nil) and (FGetNext <> nil);
end;

function TAtlasVirtualTree.CanBrowse: Boolean;
begin
  Result := (FGetFirstChild <> nil) and (FGetNextSibling <> nil);
end;

function TAtlasVirtualTree.CanSelect: Boolean;
begin
  Result := FFocusedNode <> nil;
end;

function TAtlasVirtualTree.HasNodeData: Boolean;
begin
  Result := FGetNodeData <> nil;
end;

function TAtlasVirtualTree.CanExpandOne: Boolean;
begin
  Result := (FExpanded <> nil) and FExpanded.IsWritable;
end;

function TAtlasVirtualTree.First: Pointer;
begin
  Result := nil;
  if FGetFirst = nil then
  begin
    Exit;
  end;
  if Length(FGetFirst.GetParameters) = 1 then
  begin
    Result := FGetFirst.Invoke(FTree, [False]).AsType<Pointer>;
  end
  else
  begin
    Result := FGetFirst.Invoke(FTree, []).AsType<Pointer>;
  end;
end;

function TAtlasVirtualTree.Next(ANode: Pointer): Pointer;
var
  mParams: TArray<TRttiParameter>;
begin
  Result := nil;
  if (FGetNext = nil) or (ANode = nil) then
  begin
    Exit;
  end;
  mParams := FGetNext.GetParameters;
  if Length(mParams) = 2 then
  begin
    Result := FGetNext.Invoke(FTree, [NodeArg(mParams[0], ANode), False]).AsType<Pointer>;
  end
  else
  begin
    Result := FGetNext.Invoke(FTree, [NodeArg(mParams[0], ANode)]).AsType<Pointer>;
  end;
end;

function TAtlasVirtualTree.FirstChild(ANode: Pointer): Pointer;
begin
  Result := nil;
  if FGetFirstChild <> nil then
  begin
    Result := FGetFirstChild.Invoke(FTree, [NodeArg(FGetFirstChild.GetParameters[0], ANode)]).AsType<Pointer>;
  end;
end;

function TAtlasVirtualTree.NextSibling(ANode: Pointer): Pointer;
begin
  Result := nil;
  if (FGetNextSibling <> nil) and (ANode <> nil) then
  begin
    Result := FGetNextSibling.Invoke(FTree, [NodeArg(FGetNextSibling.GetParameters[0], ANode)]).AsType<Pointer>;
  end;
end;

function TAtlasVirtualTree.DataOf(ANode: Pointer): Pointer;
begin
  Result := nil;
  if (FGetNodeData <> nil) and (ANode <> nil) then
  begin
    Result := FGetNodeData.Invoke(FTree, [NodeArg(FGetNodeData.GetParameters[0], ANode)]).AsType<Pointer>;
  end;
end;

function TAtlasVirtualTree.TextByProperty(ANode: Pointer; out AText: string): Boolean;
var
  mParams: TArray<TRttiParameter>;
  mColumn: Integer;
  mColumnArg: TValue;
begin
  AText := '';
  Result := (FText <> nil) and FText.IsReadable;
  if not Result then
  begin
    Exit;
  end;
  mParams := FText.ReadMethod.GetParameters;
  mColumn := cNoColumn;
  TValue.Make(@mColumn, mParams[1].ParamType.Handle, mColumnArg);
  AText := FText.GetValue(FTree, [NodeArg(mParams[0], ANode), mColumnArg]).ToString;
end;

function TAtlasVirtualTree.TextByData(const AContext: TRttiContext; ANode: Pointer; out AText: string): Boolean;
var
  mData: Pointer;
  mObject: TObject;
  mName: string;
  mProp: TRttiProperty;
begin
  AText := '';
  Result := False;
  mData := DataOf(ANode);
  if not Readable(mData) then
  begin
    Exit;
  end;
  mObject := ObjectAt(PPointer(mData)^);
  if mObject = nil then
  begin
    Exit;
  end;
  for mName in cTextProps do
  begin
    mProp := AContext.GetType(mObject.ClassType).GetProperty(mName);
    if (mProp <> nil) and mProp.IsReadable and (mProp.PropertyType <> nil) and
      (mProp.PropertyType.TypeKind in [tkUString, tkString, tkLString, tkWString]) then
    begin
      AText := mProp.GetValue(mObject).ToString;
      if AText <> '' then
      begin
        Exit(True);
      end;
    end;
  end;
end;

function TAtlasVirtualTree.TextOf(const AContext: TRttiContext; ANode: Pointer): string;
begin
  if (ANode = nil) or TextByProperty(ANode, Result) or TextByData(AContext, ANode, Result) then
  begin
    Exit;
  end;
  Result := '';
end;

procedure TAtlasVirtualTree.Expand(ANode: Pointer);
var
  mParams: TArray<TRttiParameter>;
begin
  if ANode = nil then
  begin
    Exit;
  end;
  if CanExpandOne then
  begin
    mParams := FExpanded.WriteMethod.GetParameters;
    FExpanded.SetValue(FTree, [NodeArg(mParams[0], ANode)], True);
  end
  else if FFullExpand <> nil then
  begin
    FFullExpand.Invoke(FTree, [NodeArg(FFullExpand.GetParameters[0], ANode)]);
  end;
end;

procedure TAtlasVirtualTree.Select(ANode: Pointer);
var
  mNode: TValue;
  mParams: TArray<TRttiParameter>;
begin
  if (ANode = nil) or (FFocusedNode = nil) then
  begin
    Exit;
  end;
  if FClearSelection <> nil then
  begin
    FClearSelection.Invoke(FTree, []);
  end;
  TValue.Make(@ANode, FFocusedNode.PropertyType.Handle, mNode);
  FFocusedNode.SetValue(FTree, mNode);
  if FAddToSelection <> nil then
  begin
    mParams := FAddToSelection.GetParameters;
    if Length(mParams) = 2 then
    begin
      FAddToSelection.Invoke(FTree, [NodeArg(mParams[0], ANode), True]);
    end
    else
    begin
      FAddToSelection.Invoke(FTree, [NodeArg(mParams[0], ANode)]);
    end;
  end;
  if FScrollIntoView <> nil then
  begin
    mParams := FScrollIntoView.GetParameters;
    if Length(mParams) = cScrollParams then
    begin
      FScrollIntoView.Invoke(FTree, [NodeArg(mParams[0], ANode), False, False]);
    end
    else
    begin
      FScrollIntoView.Invoke(FTree, [NodeArg(mParams[0], ANode), False]);
    end;
  end;
end;

function TAtlasVirtualTree.Capabilities: string;
begin
  Result := Format(cCapabilities, [Plus(FGetFirst <> nil), Plus(FGetNext <> nil),
    Plus(FGetFirstChild <> nil), Plus(FGetNextSibling <> nil), Plus(FGetNodeData <> nil),
    Plus((FText <> nil) and FText.IsReadable), Plus((FExpanded <> nil) and FExpanded.IsWritable),
    Plus(FFullExpand <> nil), Plus(FFocusedNode <> nil), Plus(FAddToSelection <> nil),
    Plus(FScrollIntoView <> nil)]);
end;

class function TAtlasVirtualTree.ObjectAt(APointer: Pointer): TObject;
var
  mClassPtr: Pointer;
begin
  Result := nil;
  if not Readable(APointer) then
  begin
    Exit;
  end;
  mClassPtr := PPointer(APointer)^;
  if (mClassPtr = nil) or not Readable(PByte(mClassPtr) + vmtSelfPtr) then
  begin
    Exit;
  end;
  if PPointer(PByte(mClassPtr) + vmtSelfPtr)^ = mClassPtr then
  begin
    Result := TObject(APointer);
  end;
end;

end.
