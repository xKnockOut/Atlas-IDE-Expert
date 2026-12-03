unit Atlas.IDE.Base.Settings.Hosting.OptionsTree;

// Navigationsbaum von Tools › Optionen finden (#1903) und darin den Knoten Atlas › … wählen. Der Baum des Dialogs
// liegt im Dialog selbst, die Seiten sind Frames; die Seite von Atlas und andere Teile des Dialogs haben eigene
// Bäume. Den ersten Baum nach der Lage zu nehmen, reichte nicht: Der Sprung suchte im falschen Baum und meldete
// „Knoten Atlas › Module nicht im Baum TTreeView“, obwohl der Knoten im Dialog sichtbar war. Locate fragt daher
// jeden Baum nach dem Knoten selbst, sichtbare Bäume zuerst, den Baum des Dialogs vor denen der Seiten.

interface

uses
  Vcl.Controls,
  Vcl.ComCtrls;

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

end.
