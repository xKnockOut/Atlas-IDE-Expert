/// <summary>Navigationsbaum von Tools › Optionen finden (#1903) und darin den Knoten Atlas › … wählen.</summary>
/// <remarks>
/// Der Baum des Dialogs liegt im Dialog selbst, die Seiten sind Frames; die Seite von Atlas und andere Teile des
/// Dialogs haben eigene Bäume. Locate fragt jeden Baum nach dem Knoten, sichtbare zuerst, den des Dialogs vor denen der
/// Seiten. In Delphi 13 ist der sichtbare Baum kein TCustomTreeView, sondern ein Virtual Tree wie das Meldungsfenster
/// (#3501). TAtlasOptionsVirtualTree bedient ihn über RTTI und beschreibt für das Protokoll alle sichtbaren baumartigen
/// Steuerelemente samt Vorfahren.</remarks>
unit Atlas.IDE.Base.Settings.Hosting.OptionsTree;

interface

uses
  System.Rtti,
  Vcl.Controls,
  Vcl.ComCtrls,
  Atlas.Vcl.Controls.VirtualTree;

type
  TAtlasOptionsTree = class
  public
    /// <summary>Baum des Dialogs unter AParent: zuerst ein Baum außerhalb von Seiten (Frames), sonst der erste in
    /// einer Seite; nil ohne Baum. Delphi 13 nimmt eine eigene Ableitung von TCustomTreeView.</summary>
    class function Find(AParent: TWinControl): TCustomTreeView; static;
    /// <summary>Alle Bäume unter AParent: sichtbare vor unsichtbaren, darin die außerhalb von Seiten zuerst.
    /// </summary>
    class function FindAll(AParent: TWinControl): TArray<TCustomTreeView>; static;
    /// <summary>Knoten Atlas › APath (Atlas unterhalb einer Wurzel, APath leer = Atlas selbst) im ersten Baum unter
    /// AParent, der ihn hat; klappt dafür auf, weil Delphi 13 Unterknoten erst beim Aufklappen anlegt. False, wenn
    /// kein Baum ihn hat.</summary>
    class function Locate(AParent: TWinControl; const APath: TArray<string>; out ATree: TCustomTreeView;
      out ANode: TTreeNode): Boolean; static;
    /// <summary>Für das Protokoll, wenn Locate scheitert: je Baum Klasse, sichtbar und die Kinder der Knoten
    /// „Atlas“.</summary>
    class function Describe(AParent: TWinControl): string; static;
    /// <summary>Beschriftung einer angemeldeten Seite („Atlas.Module.Base“) als Pfad unter „Atlas“ ([Module, Base]):
    /// Der erste Punkt danach trennt, weitere gehören zum Namen. Leer für „Atlas“ selbst.</summary>
    class function PathOf(const ACaption: string): TArray<string>; static;
  end;

  /// <summary>Navigationsbaum als Virtual Tree (Delphi 13, #3501), über RTTI.</summary>
  TAtlasOptionsVirtualTree = class
  private const
    /// <summary>Wie tief unter den Wurzeln „Atlas“ liegen darf (Drittanbieter › Atlas = 1).</summary>
    cAtlasDepth = 3;
    /// <summary>Wurzeln je Baum im Protokoll.</summary>
    cDescribedRoots = 12;
    /// <summary>Protokoll: Texte der Wurzeln.</summary>
    cRoots = ' Wurzeln:'; // german-ok Protokoll
  private
    /// <summary>Virtuelle Bäume unter AParent.</summary>
    class function TreesIn(const AContext: TRttiContext; AParent: TWinControl): TArray<TAtlasVirtualTree>; static;
    /// <summary>Knoten „Atlas“ in ATree.</summary>
    class function AtlasNodes(const AContext: TRttiContext; const ATree: TAtlasVirtualTree): TArray<Pointer>;
      static;
    /// <summary>Knoten zum Pfad APath unter „Atlas“ in ATree; nil ohne.</summary>
    class function NodeAt(const AContext: TRttiContext; const ATree: TAtlasVirtualTree;
      const APath: TArray<string>): Pointer; static;
  public
    /// <summary>Sichtbare Virtual Trees unter AParent, die sich über RTTI durchlaufen und wählen lassen.</summary>
    class function FindAll(AParent: TWinControl): TArray<TControl>; static;
    /// <summary>Knoten Atlas › APath im ersten sichtbaren Virtual Tree unter AParent wählen, der ihn hat; klappt
    /// dafür Atlas und die Knoten des Pfads auf. False, wenn keiner ihn hat.</summary>
    class function Select(AParent: TWinControl; const APath: TArray<string>): Boolean; static;
    /// <summary>Wurzeln der sichtbaren Virtual Trees aufklappen (nur einzeln, nie den ganzen Baum).</summary>
    class procedure ExpandRoots(AParent: TWinControl); static;
    /// <summary>Für das Protokoll: je sichtbarem Steuerelement mit „Tree“ in der Klassenkette (ohne
    /// TCustomTreeView) Klasse mit Vorfahren, Name, Fähigkeiten über RTTI, Wurzeln und Kinder von „Atlas“.
    /// </summary>
    class function Describe(AParent: TWinControl): string; static;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Forms;

type
  /// <summary>Zugriff auf Items, das TCustomTreeView geschützt hält.</summary>
  TTreeAccess = class(TCustomTreeView);

/// <summary>Bäume unter AParent in AList; mit AInPages nur die in Frames, sonst nur die außerhalb.</summary>
procedure CollectTrees(AParent: TWinControl; AInPages, AInFrame: Boolean; var AList: TArray<TCustomTreeView>);
var
  mIndex: Integer;
  mControl: TControl;
begin
  for mIndex := 0 to AParent.ControlCount - 1 do
  begin
    mControl := AParent.Controls[mIndex];
    if mControl is TCustomTreeView then
    begin
      if AInPages = AInFrame then
      begin
        AList := AList + [TCustomTreeView(mControl)];
      end;
    end
    else if mControl is TWinControl then
    begin
      CollectTrees(TWinControl(mControl), AInPages, AInFrame or (mControl is TCustomFrame), AList);
    end;
  end;
end;

/// <summary>Kind von ANode mit dem Text AText; klappt ANode dafür auf. nil, wenn ANode nil ist oder kein Kind
/// passt.</summary>
function ChildNamed(ANode: TTreeNode; const AText: string): TTreeNode;
begin
  Result := nil;
  if ANode = nil then
  begin
    Exit;
  end;
  if not ANode.Expanded then
  begin
    ANode.Expand(False);
  end;
  Result := ANode.getFirstChild;
  while (Result <> nil) and not SameText(Result.Text, AText) do
  begin
    Result := Result.getNextSibling;
  end;
end;

/// <summary>Knoten „Atlas“ unterhalb einer Wurzel von ATree (Drittanbieter › Atlas).</summary>
function AtlasNodes(ATree: TCustomTreeView): TArray<TTreeNode>;
var
  mNode: TTreeNode;
begin
  Result := nil;
  for mNode in TTreeAccess(ATree).Items do
  begin
    if SameText(mNode.Text, 'Atlas') and (mNode.Parent <> nil) then
    begin
      Result := Result + [mNode];
    end;
  end;
end;

{ TAtlasOptionsTree }

class function TAtlasOptionsTree.PathOf(const ACaption: string): TArray<string>;
var
  mRest: string;
  mDot: Integer;
begin
  Result := nil;
  mDot := ACaption.IndexOf('.');
  if mDot < 0 then
  begin
    Exit;
  end;
  mRest := ACaption.Substring(mDot + 1);
  mDot := mRest.IndexOf('.');
  if mDot < 0 then
  begin
    Result := TArray<string>.Create(mRest);
    Exit;
  end;
  Result := TArray<string>.Create(mRest.Substring(0, mDot), mRest.Substring(mDot + 1));
end;

class function TAtlasOptionsTree.Find(AParent: TWinControl): TCustomTreeView;
var
  mTrees: TArray<TCustomTreeView>;
begin
  Result := nil;
  if AParent = nil then
  begin
    Exit;
  end;
  mTrees := nil;
  CollectTrees(AParent, False, False, mTrees);
  if mTrees = nil then
  begin
    CollectTrees(AParent, True, False, mTrees);
  end;
  if mTrees <> nil then
  begin
    Result := mTrees[0];
  end;
end;

class function TAtlasOptionsTree.FindAll(AParent: TWinControl): TArray<TCustomTreeView>;
var
  mAll, mHidden: TArray<TCustomTreeView>;
  mTree: TCustomTreeView;
begin
  Result := nil;
  if AParent = nil then
  begin
    Exit;
  end;
  mAll := nil;
  CollectTrees(AParent, False, False, mAll);
  CollectTrees(AParent, True, False, mAll);
  mHidden := nil;
  for mTree in mAll do
  begin
    if mTree.Showing then
    begin
      Result := Result + [mTree];
    end
    else
    begin
      mHidden := mHidden + [mTree];
    end;
  end;
  Result := Result + mHidden;
end;

class function TAtlasOptionsTree.Locate(AParent: TWinControl; const APath: TArray<string>;
  out ATree: TCustomTreeView; out ANode: TTreeNode): Boolean;
var
  mTree: TCustomTreeView;
  mAtlas: TTreeNode;
  mText: string;
begin
  ATree := nil;
  ANode := nil;
  for mTree in FindAll(AParent) do
  begin
    for mAtlas in AtlasNodes(mTree) do
    begin
      ANode := mAtlas;
      for mText in APath do
      begin
        ANode := ChildNamed(ANode, mText);
      end;
      if ANode <> nil then
      begin
        ATree := mTree;
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

class function TAtlasOptionsTree.Describe(AParent: TWinControl): string;
var
  mTree: TCustomTreeView;
  mAtlas, mChild: TTreeNode;
  mText: TStringBuilder;
begin
  mText := TStringBuilder.Create;
  try
    for mTree in FindAll(AParent) do
    begin
      mText.Append(' ').Append(mTree.ClassName);
      if not mTree.Showing then
      begin
        mText.Append(' (verdeckt)'); // german-ok Protokoll
      end;
      for mAtlas in AtlasNodes(mTree) do
      begin
        mText.Append(' [').Append(mAtlas.Parent.Text).Append(' › ').Append(mAtlas.Text).Append(':');
        mChild := mAtlas.getFirstChild;
        while mChild <> nil do
        begin
          mText.Append('|').Append(mChild.Text);
          mChild := mChild.getNextSibling;
        end;
        mText.Append(']');
      end;
      mText.Append(';');
    end;
    Result := mText.ToString;
  finally
    mText.Free;
  end;
end;

{ TAtlasOptionsVirtualTree }

/// <summary>Sichtbare Steuerelemente unter AParent, die als Virtual Tree in Frage kommen (TCustomControl, kein
/// TCustomTreeView).</summary>
procedure CollectCandidates(AParent: TWinControl; var AList: TArray<TCustomControl>);
var
  mIndex: Integer;
  mControl: TControl;
begin
  for mIndex := 0 to AParent.ControlCount - 1 do
  begin
    mControl := AParent.Controls[mIndex];
    if not mControl.Visible then
    begin
      Continue;
    end;
    if (mControl is TCustomControl) and not (mControl is TCustomTreeView) and TCustomControl(mControl).Showing then
    begin
      AList := AList + [TCustomControl(mControl)];
    end;
    if mControl is TWinControl then
    begin
      CollectCandidates(TWinControl(mControl), AList);
    end;
  end;
end;

/// <summary>Kind von ANode mit dem Text AText (ohne Aufklappen); nil, wenn keins passt.</summary>
function VirtualChildNamed(const AContext: TRttiContext; const ATree: TAtlasVirtualTree; ANode: Pointer;
  const AText: string): Pointer;
begin
  Result := ATree.FirstChild(ANode);
  while (Result <> nil) and not SameText(Trim(ATree.TextOf(AContext, Result)), AText) do
  begin
    Result := ATree.NextSibling(Result);
  end;
end;

class function TAtlasOptionsVirtualTree.TreesIn(const AContext: TRttiContext; AParent: TWinControl)
  : TArray<TAtlasVirtualTree>;
var
  mCandidates: TArray<TCustomControl>;
  mControl: TCustomControl;
  mTree: TAtlasVirtualTree;
begin
  Result := nil;
  if AParent = nil then
  begin
    Exit;
  end;
  mCandidates := nil;
  CollectCandidates(AParent, mCandidates);
  for mControl in mCandidates do
  begin
    mTree := TAtlasVirtualTree.Open(AContext, mControl);
    if mTree.CanBrowse and mTree.CanSelect then
    begin
      Result := Result + [mTree];
    end;
  end;
end;

class function TAtlasOptionsVirtualTree.AtlasNodes(const AContext: TRttiContext; const ATree: TAtlasVirtualTree)
  : TArray<Pointer>;
var
  mFound: TArray<Pointer>;

  procedure Visit(ANode: Pointer; ADepth: Integer);
  var
    mChild: Pointer;
  begin
    mChild := ATree.FirstChild(ANode);
    while mChild <> nil do
    begin
      if SameText(Trim(ATree.TextOf(AContext, mChild)), 'Atlas') then
      begin
        mFound := mFound + [mChild];
      end
      else if ADepth < cAtlasDepth then
      begin
        Visit(mChild, ADepth + 1);
      end;
      mChild := ATree.NextSibling(mChild);
    end;
  end;

var
  mRoot: Pointer;
begin
  mFound := nil;
  // Nur unterhalb einer Wurzel (Drittanbieter › Atlas), wie im TCustomTreeView.
  mRoot := ATree.FirstChild(nil);
  while mRoot <> nil do
  begin
    Visit(mRoot, 1);
    mRoot := ATree.NextSibling(mRoot);
  end;
  Result := mFound;
end;

class function TAtlasOptionsVirtualTree.NodeAt(const AContext: TRttiContext; const ATree: TAtlasVirtualTree;
  const APath: TArray<string>): Pointer;
var
  mAtlas: Pointer;
  mText: string;
begin
  for mAtlas in AtlasNodes(AContext, ATree) do
  begin
    Result := mAtlas;
    for mText in APath do
    begin
      // Delphi 13 legt Unterknoten erst beim Aufklappen an.
      ATree.Expand(Result);
      Result := VirtualChildNamed(AContext, ATree, Result, mText);
      if Result = nil then
      begin
        Break;
      end;
    end;
    if Result <> nil then
    begin
      Exit;
    end;
  end;
  Result := nil;
end;

class function TAtlasOptionsVirtualTree.FindAll(AParent: TWinControl): TArray<TControl>;
var
  mContext: TRttiContext;
  mTree: TAtlasVirtualTree;
begin
  Result := nil;
  mContext := TRttiContext.Create;
  try
    for mTree in TreesIn(mContext, AParent) do
    begin
      Result := Result + [TControl(mTree.Tree)];
    end;
  finally
    mContext.Free;
  end;
end;

class function TAtlasOptionsVirtualTree.Select(AParent: TWinControl; const APath: TArray<string>): Boolean;
var
  mContext: TRttiContext;
  mTree: TAtlasVirtualTree;
  mNode: Pointer;
begin
  Result := False;
  mContext := TRttiContext.Create;
  try
    for mTree in TreesIn(mContext, AParent) do
    begin
      mNode := NodeAt(mContext, mTree, APath);
      if mNode <> nil then
      begin
        mTree.Select(mNode);
        Exit(True);
      end;
    end;
  finally
    mContext.Free;
  end;
end;

class procedure TAtlasOptionsVirtualTree.ExpandRoots(AParent: TWinControl);
var
  mContext: TRttiContext;
  mTree: TAtlasVirtualTree;
  mRoot: Pointer;
begin
  mContext := TRttiContext.Create;
  try
    for mTree in TreesIn(mContext, AParent) do
    begin
      if not mTree.CanExpandOne then
      begin
        Continue;
      end;
      mRoot := mTree.FirstChild(nil);
      while mRoot <> nil do
      begin
        mTree.Expand(mRoot);
        mRoot := mTree.NextSibling(mRoot);
      end;
    end;
  finally
    mContext.Free;
  end;
end;

/// <summary>Klasse von AControl mit ihren Vorfahren bis TCustomControl, getrennt durch „&lt;“.</summary>
function ClassChain(AControl: TControl): string;
var
  mClass: TClass;
begin
  Result := AControl.ClassName;
  mClass := AControl.ClassParent;
  while (mClass <> nil) and (mClass <> TCustomControl) and (mClass <> TWinControl) do
  begin
    Result := Result + '<' + mClass.ClassName;
    mClass := mClass.ClassParent;
  end;
end;

/// <summary>Die Klassenkette von AControl nennt einen Baum.</summary>
function LooksLikeTree(AControl: TControl): Boolean;
begin
  Result := Pos('TREE', UpperCase(ClassChain(AControl))) > 0;
end;

/// <summary>Texte der Kinder von ANode, getrennt durch „|“; höchstens AMax.</summary>
function ChildTexts(const AContext: TRttiContext; const ATree: TAtlasVirtualTree; ANode: Pointer;
  AMax: Integer): string;
var
  mChild: Pointer;
  mCount: Integer;
begin
  Result := '';
  mCount := 0;
  mChild := ATree.FirstChild(ANode);
  while (mChild <> nil) and (mCount < AMax) do
  begin
    Result := Result + '|' + ATree.TextOf(AContext, mChild);
    Inc(mCount);
    mChild := ATree.NextSibling(mChild);
  end;
end;

class function TAtlasOptionsVirtualTree.Describe(AParent: TWinControl): string;
var
  mContext: TRttiContext;
  mCandidates: TArray<TCustomControl>;
  mControl: TCustomControl;
  mTree: TAtlasVirtualTree;
  mAtlas: Pointer;
  mText: TStringBuilder;
begin
  Result := '';
  if AParent = nil then
  begin
    Exit;
  end;
  mCandidates := nil;
  CollectCandidates(AParent, mCandidates);
  mText := TStringBuilder.Create;
  mContext := TRttiContext.Create;
  try
    for mControl in mCandidates do
    begin
      mTree := TAtlasVirtualTree.Open(mContext, mControl);
      if not (LooksLikeTree(mControl) or mTree.CanBrowse) then
      begin
        Continue;
      end;
      mText.Append(' ').Append(ClassChain(mControl)).Append(' "').Append(mControl.Name).Append('" (')
        .Append(mTree.Capabilities).Append(')');
      if mTree.CanBrowse then
      begin
        mText.Append(cRoots).Append(ChildTexts(mContext, mTree, nil, cDescribedRoots));
        for mAtlas in AtlasNodes(mContext, mTree) do
        begin
          mText.Append(' [Atlas:').Append(ChildTexts(mContext, mTree, mAtlas, MaxInt)).Append(']');
        end;
      end;
      mText.Append(';');
    end;
    Result := mText.ToString;
  finally
    mContext.Free;
    mText.Free;
  end;
end;

end.
