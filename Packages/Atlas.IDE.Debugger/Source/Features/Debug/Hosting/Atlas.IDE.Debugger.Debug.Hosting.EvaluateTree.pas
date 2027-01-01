/// <summary>Abgleich des Baums im Fenster „Auswerten“ mit der Liste der Ausdrücke, ohne Neuaufbau.</summary>
/// <remarks>
/// Baum des Fensters „Auswerten“ (#784): gleicht einen TTreeView mit einer
/// TAtlasEvalList ab, statt ihn neu aufzubauen. Vorher baute der Frame den
/// ganzen Baum neu auf, sobald sich die Aufklappbarkeit einer Zeile änderte,
/// also nach fast jeder Zeitscheibe der Auswertung (alle 10 bis 40 ms), und
/// suchte beim Zeichnen jeder Zeile ihren Knoten über alle Knoten der Liste.
/// Das Fenster wurde dabei träge, die Bildlaufposition sprang zurück.
///
/// Jetzt:
///   - Sync geht die Ebenen der Liste und des Baums gemeinsam durch: gleiche
///     Schlüssel bleiben stehen (nur Text und Darstellung ändern sich),
///     fehlende Zeilen kommen an ihrer Stelle dazu, übrige fallen weg.
///     BeginUpdate nur, wenn sich Zeilen ändern; nur geänderte Farben lassen
///     den Baum neu zeichnen.
///   - Je Baumknoten stehen Schlüssel und Darstellung (Farbe, fett) in einer
///     Tabelle, Data ist der Index + 1. Data übersteht das Neuanlegen des
///     Fensters (TTreeView sichert die Knoten mit Data); zeichnen braucht keine
///     Suche in der Liste mehr. Platzhalter haben Data = nil.
///   - Platzhalter für das Aufklappzeichen: auch während ein Wert neu
///     ausgewertet wird, solange der alte aufklappbar war (kein Flackern des
///     Zeichens bei jedem Schritt).
///   - Visible blendet Knoten aus (Suche im Fenster „Variablen“, #853),
///     Emphasis bestimmt, was fett steht (dort: Treffer), Suffix hängt Text
///     an (dort: Bindung an Klasse oder Unit, #2550). Zugeklappte Knoten
///     der Liste klappt Sync auch im Baum zu.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.EvaluateTree;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Vcl.ComCtrls,
  Atlas.IDE.Debugger.Debug.Contract.Evaluate,
  Atlas.IDE.Debugger.Debug.Hosting.Logic;

type
  {$SCOPEDENUMS ON}
  /// <summary>Farbe einer Zeile: normal, seit dem letzten Halt geändert, grau (Fehler, offen, Platzhalter).</summary>
  TAtlasEvalLook = (Normal, Changed, Gray);
  {$SCOPEDENUMS OFF}

  /// <summary>Was zu einem Baumknoten gehört; Key leer bei Platzhaltern.</summary>
  TAtlasEvalItemInfo = record
    Key: string;
    Look: TAtlasEvalLook;
    Bold: Boolean;
  end;

  /// <summary>Prüft einen Knoten der Liste.</summary>
  TAtlasEvalNodeTest = reference to function(ANode: IAtlasEvalNode): Boolean;

  /// <summary>Text zu einem Knoten der Liste.</summary>
  TAtlasEvalNodeText = reference to function(ANode: IAtlasEvalNode): string;

  TAtlasEvalTreeSync = class
  private
    FDebug: TAtlasDebugLogic;
  public const
    /// <summary>Höchstens so viele Zeichen eines Werts im Baum; der ganze steht unten.</summary>
    cMaxTreeValue = 200;
  private
    FTree: TTreeView;
    FInfos: TArray<TAtlasEvalItemInfo>;
    FInfoCount: Integer;
    FUpdating: Boolean;
    FRepaint: Boolean;
    FVisible: TAtlasEvalNodeTest;
    FEmphasis: TAtlasEvalNodeTest;
    FSuffix: TAtlasEvalNodeText;
    /// <summary>Knoten aus ANodes, die der Filter zeigt; ohne Filter alle.</summary>
    function Filtered(const ANodes: TAtlasEvalNodes): TAtlasEvalNodes;
    /// <summary>Index der Angaben zum Eintrag AItem; -1 ohne.</summary>
    function InfoIndex(AItem: TTreeNode): Integer;
    /// <summary>Neue Angaben zum Schlüssel AKey als Daten eines Eintrags.</summary>
    function NewInfo(const AKey: string): Pointer;
    /// <summary>Beginnt einmal BeginUpdate, bevor sich der Aufbau ändert.</summary>
    procedure Structure;
    /// <summary>Fügt unter AParent vor ABefore einen Eintrag zum Schlüssel AKey ein; leerer Schlüssel für
    /// Platzhalter.</summary>
    function Insert(AParent, ABefore: TTreeNode; const AKey: string): TTreeNode;
    /// <summary>Löscht AItem; Ergebnis ist der nächste Geschwister-Eintrag.</summary>
    function DeleteItem(AItem: TTreeNode): TTreeNode;
    /// <summary>Löscht AItem und alle folgenden Geschwister.</summary>
    procedure DeleteFrom(AItem: TTreeNode);
    /// <summary>Zeigt unter AItem nur den Platzhalter AText.</summary>
    procedure SyncPlaceholder(AItem: TTreeNode; const AText: string);
    /// <summary>Gleicht die Einträge unter AParent mit ANodes ab: einfügen, verschieben, löschen.</summary>
    procedure SyncLevel(AParent: TTreeNode; const ANodes: TAtlasEvalNodes);
    /// <summary>Gleicht Text und Kinder von AItem mit ANode ab.</summary>
    procedure SyncItem(AItem: TTreeNode; ANode: IAtlasEvalNode);
    /// <summary>Gleicht die Kinder von AItem ab: Felder, Platzhalter oder Aufklappzeichen.</summary>
    procedure SyncChildren(AItem: TTreeNode; ANode: IAtlasEvalNode);
    /// <summary>Nummeriert die Angaben neu, wenn zu viele verwaist sind.</summary>
    procedure Compact;
  public
    /// <summary>Legt den Abgleich für ATree an.</summary>
    constructor Create(ATree: TTreeView);
    /// <summary>Baum an AList angleichen (nil: leer). Der Baum braucht ein Fenster.</summary>
    procedure Sync(AList: IAtlasEvalList);
    /// <summary>Schlüssel des Knotens; '' bei nil und Platzhaltern.</summary>
    function KeyOf(AItem: TTreeNode): string;
    /// <summary>Darstellung des Knotens; Platzhalter grau.</summary>
    function InfoOf(AItem: TTreeNode): TAtlasEvalItemInfo;
    /// <summary>Baumknoten zum Schlüssel; nil, wenn es keinen gibt.</summary>
    function ItemOf(const AKey: string): TTreeNode;
    /// <summary>Text im Baum: „Name = Wert“, Wert gekürzt und einzeilig.</summary>
    class function NodeText(ANode: IAtlasEvalNode): string; static;
    /// <summary>Aussehen von ANode: geändert, grau oder normal.</summary>
    class function LookOf(ANode: IAtlasEvalNode): TAtlasEvalLook; static;
    /// <summary>Zeigt das Aufklappzeichen ohne geholte Kinder: aufklappbarer Wert oder, solange neu ausgewertet
    /// wird, aufklappbarer Wert des letzten Halts.</summary>
    class function ShowsExpander(ADebug: TAtlasDebugLogic; ANode: IAtlasEvalNode): Boolean; static;
    /// <summary>Zeigt der Baum den Knoten? nil: alle.</summary>
    property Visible: TAtlasEvalNodeTest read FVisible write FVisible;
    /// <summary>Steht der Knoten fett? nil: festgeheftete Zeilen.</summary>
    property Emphasis: TAtlasEvalNodeTest read FEmphasis write FEmphasis;
    /// <summary>Text hinter „Name = Wert“ (Bindung im Fenster „Variablen“, #2550); nil: keiner.</summary>
    property Suffix: TAtlasEvalNodeText read FSuffix write FSuffix;
    /// <summary>Dienste des Debuggers; der Frame setzt sie, sobald er sie hat.</summary>
    property Debug: TAtlasDebugLogic read FDebug write FDebug;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.EvaluateTexts;

const
  // Zusätzliche Plätze beim Vergrößern der Eintragsliste und Spielraum, bevor sie neu nummeriert wird.
  cInfoGrowth = 16;
  cRenumberSlack = 64;

function RootsOf(AList: IAtlasEvalList): TAtlasEvalNodes;
var
  mIndex: Integer;
begin
  Result := nil;
  if AList = nil then
  begin
    Exit;
  end;
  SetLength(Result, AList.Count);
  for mIndex := 0 to AList.Count - 1 do
  begin
    Result[mIndex] := AList.Roots[mIndex];
  end;
end;

function ChildrenOf(ANode: IAtlasEvalNode): TAtlasEvalNodes;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, ANode.ChildCount);
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    Result[mIndex] := ANode.Children[mIndex];
  end;
end;

function FirstChildOf(ATree: TTreeView; AParent: TTreeNode): TTreeNode;
begin
  if AParent = nil then
  begin
    Result := ATree.Items.GetFirstNode;
  end
  else
  begin
    Result := AParent.getFirstChild;
  end;
end;

{ TAtlasEvalTreeSync }

constructor TAtlasEvalTreeSync.Create(ATree: TTreeView);
begin
  inherited Create;
  FTree := ATree;
end;

function TAtlasEvalTreeSync.Filtered(const ANodes: TAtlasEvalNodes): TAtlasEvalNodes;
var
  mNode: IAtlasEvalNode;
  mCount: Integer;
begin
  if not Assigned(FVisible) then
  begin
    Result := ANodes;
    Exit;
  end;
  SetLength(Result, Length(ANodes));
  mCount := 0;
  for mNode in ANodes do
  begin
    if FVisible(mNode) then
    begin
      Result[mCount] := mNode;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

function TAtlasEvalTreeSync.InfoIndex(AItem: TTreeNode): Integer;
begin
  Result := -1;
  if (AItem <> nil) and (AItem.Data <> nil) and (NativeInt(AItem.Data) <= FInfoCount) then
  begin
    Result := Integer(NativeInt(AItem.Data) - 1);
  end;
end;

function TAtlasEvalTreeSync.NewInfo(const AKey: string): Pointer;
begin
  if FInfoCount = Length(FInfos) then
  begin
    SetLength(FInfos, 2 * FInfoCount + cInfoGrowth);
  end;
  FInfos[FInfoCount] := Default(TAtlasEvalItemInfo);
  FInfos[FInfoCount].Key := AKey;
  Inc(FInfoCount);
  Result := Pointer(NativeInt(FInfoCount));
end;

procedure TAtlasEvalTreeSync.Structure;
begin
  // Erst bei der ersten Änderung an den Zeilen: Texte allein zeichnen nur ihre Zeile neu.
  if not FUpdating then
  begin
    FUpdating := True;
    FTree.Items.BeginUpdate;
  end;
end;

function TAtlasEvalTreeSync.Insert(AParent, ABefore: TTreeNode; const AKey: string): TTreeNode;
var
  mData: Pointer;
begin
  Structure;
  mData := nil;
  if AKey <> '' then
  begin
    mData := NewInfo(AKey);
  end;
  if ABefore = nil then
  begin
    Result := FTree.Items.AddChildObject(AParent, '', mData);
  end
  else
  begin
    Result := FTree.Items.InsertObject(ABefore, '', mData);
  end;
end;

function TAtlasEvalTreeSync.DeleteItem(AItem: TTreeNode): TTreeNode;
begin
  Structure;
  Result := AItem.getNextSibling;
  AItem.Delete;
end;

procedure TAtlasEvalTreeSync.DeleteFrom(AItem: TTreeNode);
var
  mItem: TTreeNode;
begin
  mItem := AItem;
  while mItem <> nil do
  begin
    mItem := DeleteItem(mItem);
  end;
end;

procedure TAtlasEvalTreeSync.SyncPlaceholder(AItem: TTreeNode; const AText: string);
var
  mFirst: TTreeNode;
begin
  mFirst := AItem.getFirstChild;
  if (mFirst <> nil) and (mFirst.Data = nil) then
  begin
    DeleteFrom(mFirst.getNextSibling);
  end
  else
  begin
    DeleteFrom(mFirst);
    mFirst := Insert(AItem, nil, '');
  end;
  if mFirst.Text <> AText then
  begin
    mFirst.Text := AText;
  end;
end;

procedure TAtlasEvalTreeSync.SyncLevel(AParent: TTreeNode; const ANodes: TAtlasEvalNodes);
var
  mPositions: TDictionary<string, Integer>;
  mItem, mCurrent: TTreeNode;
  mIndex, mAt: Integer;
begin
  mPositions := TDictionary<string, Integer>.Create;
  try
    // Erste Stelle je Schlüssel auf dieser Ebene.
    for mIndex := High(ANodes) downto 0 do
    begin
      mPositions.AddOrSetValue(ANodes[mIndex].Key, mIndex);
    end;
    mItem := FirstChildOf(FTree, AParent);
    for mIndex := 0 to High(ANodes) do
    begin
      // Zeilen, die es nicht mehr gibt oder die weiter vorn hingehören, fallen weg (auch Platzhalter).
      while (mItem <> nil) and not (mPositions.TryGetValue(KeyOf(mItem), mAt) and (mAt >= mIndex)) do
      begin
        mItem := DeleteItem(mItem);
      end;
      if (mItem <> nil) and (KeyOf(mItem) = ANodes[mIndex].Key) then
      begin
        mCurrent := mItem;
      end
      else
      begin
        mCurrent := Insert(AParent, mItem, ANodes[mIndex].Key);
      end;
      SyncItem(mCurrent, ANodes[mIndex]);
      mItem := mCurrent.getNextSibling;
    end;
    DeleteFrom(mItem);
  finally
    mPositions.Free;
  end;
end;

procedure TAtlasEvalTreeSync.SyncItem(AItem: TTreeNode; ANode: IAtlasEvalNode);
var
  mText: string;
  mIndex: Integer;
  mLook: TAtlasEvalLook;
  mBold: Boolean;
begin
  mText := NodeText(ANode);
  if Assigned(FSuffix) then
  begin
    mText := mText + FSuffix(ANode);
  end;
  if AItem.Text <> mText then
  begin
    AItem.Text := mText;
  end;
  mIndex := InfoIndex(AItem);
  mLook := LookOf(ANode);
  if Assigned(FEmphasis) then
  begin
    mBold := FEmphasis(ANode);
  end
  else
  begin
    mBold := (ANode.Parent = nil) and ANode.Pinned;
  end;
  if (FInfos[mIndex].Look <> mLook) or (FInfos[mIndex].Bold <> mBold) then
  begin
    // Farben hängen nicht am Text: neu zeichnen.
    FInfos[mIndex].Look := mLook;
    FInfos[mIndex].Bold := mBold;
    FRepaint := True;
  end;
  SyncChildren(AItem, ANode);
  if ANode.Expanded and ANode.ChildrenLoaded and not AItem.Expanded then
  begin
    AItem.Expand(False);
  end
  else if not ANode.Expanded and AItem.Expanded then
  begin
    AItem.Collapse(False);
  end;
end;

procedure TAtlasEvalTreeSync.SyncChildren(AItem: TTreeNode; ANode: IAtlasEvalNode);
begin
  if ANode.ChildrenLoaded and (ANode.ChildCount = 0) then
  begin
    SyncPlaceholder(AItem, TAtlasEvaluateStrings.Text(TAtlasEvaluateTextId.DebugEvaluateNoFields));
  end
  else if ANode.ChildrenLoaded then
  begin
    SyncLevel(AItem, Filtered(ChildrenOf(ANode)));
  end
  else if ShowsExpander(FDebug, ANode) then
  begin
    // Platzhalter für das Aufklappzeichen; die Felder holt OnExpand.
    SyncPlaceholder(AItem, TAtlasEvaluateStrings.Text(TAtlasEvaluateTextId.DebugEvaluatePending));
  end
  else
  begin
    DeleteFrom(AItem.getFirstChild);
  end;
end;

procedure TAtlasEvalTreeSync.Compact;
var
  mInfos: TArray<TAtlasEvalItemInfo>;
  mCount, mIndex: Integer;
  mItem: TTreeNode;
begin
  // Gelöschte Knoten lassen ihre Einträge zurück: ab der doppelten Zahl der Knoten neu nummerieren.
  if FInfoCount <= 2 * FTree.Items.Count + cRenumberSlack then
  begin
    Exit;
  end;
  SetLength(mInfos, FTree.Items.Count);
  mCount := 0;
  mItem := FTree.Items.GetFirstNode;
  while mItem <> nil do
  begin
    mIndex := InfoIndex(mItem);
    if mIndex >= 0 then
    begin
      mInfos[mCount] := FInfos[mIndex];
      Inc(mCount);
      mItem.Data := Pointer(NativeInt(mCount));
    end;
    mItem := mItem.GetNext;
  end;
  FInfos := mInfos;
  FInfoCount := mCount;
end;

procedure TAtlasEvalTreeSync.Sync(AList: IAtlasEvalList);
begin
  FUpdating := False;
  FRepaint := False;
  try
    SyncLevel(nil, Filtered(RootsOf(AList)));
  finally
    if FUpdating then
    begin
      FTree.Items.EndUpdate;
    end;
  end;
  Compact;
  // EndUpdate zeichnet ohnehin alles neu.
  if FRepaint and not FUpdating then
  begin
    FTree.Invalidate;
  end;
end;

function TAtlasEvalTreeSync.KeyOf(AItem: TTreeNode): string;
var
  mIndex: Integer;
begin
  Result := '';
  mIndex := InfoIndex(AItem);
  if mIndex >= 0 then
  begin
    Result := FInfos[mIndex].Key;
  end;
end;

function TAtlasEvalTreeSync.InfoOf(AItem: TTreeNode): TAtlasEvalItemInfo;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasEvalItemInfo);
  Result.Look := TAtlasEvalLook.Gray;
  mIndex := InfoIndex(AItem);
  if mIndex >= 0 then
  begin
    Result := FInfos[mIndex];
  end;
end;

function TAtlasEvalTreeSync.ItemOf(const AKey: string): TTreeNode;
var
  mItem: TTreeNode;
begin
  Result := nil;
  if AKey = '' then
  begin
    Exit;
  end;
  mItem := FTree.Items.GetFirstNode;
  while (mItem <> nil) and (KeyOf(mItem) <> AKey) do
  begin
    mItem := mItem.GetNext;
  end;
  Result := mItem;
end;

class function TAtlasEvalTreeSync.NodeText(ANode: IAtlasEvalNode): string;
var
  mValue: string;
begin
  case ANode.State of
    TAtlasEvalState.Pending:
      // Bis zum neuen Wert grau der des letzten Halts: kein Flackern bei jedem Schritt.
      if ANode.Value <> '' then
      begin
        mValue := ANode.Value;
      end
      else
      begin
        mValue := TAtlasEvaluateStrings.Text(TAtlasEvaluateTextId.DebugEvaluatePending);
      end;
    TAtlasEvalState.Unavailable:
      mValue := TAtlasEvaluateStrings.Text(TAtlasEvaluateTextId.DebugEvaluateNotStopped);
  else
    mValue := ANode.Value;
  end;
  // Erst kürzen, dann einzeilig machen: Bei langen Werten (Strings, Listen) sonst bei jedem Abgleich der ganze
  // Wert. Aus 2 * MaxTreeValue + 1 Zeichen bleiben nach dem Ersetzen mindestens MaxTreeValue + 1.
  mValue := Copy(mValue, 1, 2 * cMaxTreeValue + 1);
  mValue := StringReplace(StringReplace(mValue, #13#10, ' ', [rfReplaceAll]), #10, ' ', [rfReplaceAll]);
  if Length(mValue) > cMaxTreeValue then
  begin
    mValue := Copy(mValue, 1, cMaxTreeValue) + #$2026;
  end;
  Result := ANode.Name + ' = ' + mValue;
end;

class function TAtlasEvalTreeSync.LookOf(ANode: IAtlasEvalNode): TAtlasEvalLook;
begin
  Result := TAtlasEvalLook.Normal;
  if ANode.Changed then
  begin
    Result := TAtlasEvalLook.Changed;
  end
  else if ANode.State <> TAtlasEvalState.Value then
  begin
    Result := TAtlasEvalLook.Gray;
  end;
end;

class function TAtlasEvalTreeSync.ShowsExpander(ADebug: TAtlasDebugLogic; ANode: IAtlasEvalNode): Boolean;
begin
  Result := ANode.CanExpand or ((ANode.State = TAtlasEvalState.Pending) and (ANode.Value <> '') and
    not ADebug.ValueLogic.Evaluate.IsSimple(ANode.Value));
end;

end.
