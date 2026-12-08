unit Atlas.IDE.Help.DocBrowser.Hosting.Outline;

// Baum des Fensters „Atlas-Doku“ (#2430) ohne VCL: Units aus atlas/docTree, darunter Typen und Routinen der
// Unit-Seite, darunter die Mitglieder der Typ-Seite. Hat die Gruppe mehrere Projekte, stehen die Projekte oben und
// ihre Units darunter (Groups); eine Unit mehrerer Projekte steht unter jedem. Seiten lädt das Fenster beim
// Aufklappen nach (AddPage). Filter „Nur undokumentiert“ und Sichtbarkeit (help.docBrowser.visibility) wirken hier;
// dazu Kennzahlen der Statuszeile, der Weg von der Unit zu einer Seite (Auswahl im Baum) und die Auflösung von
// Verweisen der Doku.

interface

uses
  System.Generics.Collections,
  Atlas.IDE.Help.DocBrowser.Contract;

type
  /// <summary>Knoten des Baums.</summary>
  TAtlasDocNode = record
    Address: TAtlasDocAddress;
    Name: string;
    /// <summary>unit, class, record, function, property …</summary>
    Kind: string;
    /// <summary>Unit: Anteil dokumentierter Deklarationen (0..100); sonst -1.</summary>
    Percent: Double;
    Documented: Boolean;
    /// <summary>Hat (vermutlich) Kinder; ob es welche gibt, zeigt erst die Seite.</summary>
    Expandable: Boolean;
    /// <summary>Fundort, 1-basiert; FileName '' ohne.</summary>
    FileName: string;
    Line: Integer;
  end;

  /// <summary>Projekt mit seinen Units (gefiltert) für den gruppierten Baum.</summary>
  TAtlasDocGroup = record
    Node: TAtlasDocNode;
    Units: TArray<TAtlasDocNode>;
  end;

  /// <summary>Kennzahlen der Statuszeile.</summary>
  TAtlasDocOutlineStatus = record
    Units: Integer;
    Declarations: Integer;
    Percent: Double;
  end;

  TAtlasDocOutline = class
  public const
    cVisibilityPublished = 'published';
    cVisibilityPublic = 'public';
    cVisibilityProtected = 'protected';
    cVisibilityAll = 'all';
  private
    FTree: TAtlasDocTreeInfo;
    /// <summary>Stelle jeder Unit in FTree.Units, Name groß geschrieben.</summary>
    FUnitPos: TDictionary<string, Integer>;
    FPages: TDictionary<string, TAtlasDocPage>;
    FOnlyUndocumented: Boolean;
    FVisibility: string;
    function Visible(const AItem: TAtlasDocItem): Boolean;
    function Wanted(const AItem: TAtlasDocItem; AIsType: Boolean; const AAddress: TAtlasDocAddress): Boolean;
    function HasUndocumentedMembers(const AAddress: TAtlasDocAddress): Boolean;
    procedure AddWanted(AList: TList<TAtlasDocNode>; const AItems: TArray<TAtlasDocItem>;
      const AUnitName, APrefix: string; AIsType: Boolean; const AFileName: string);
    function LoadedItem(const AName: string): TAtlasDocAddress;
    function FileOfUnit(const AUnitName: string): string;
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>Neue Antwort von atlas/docTree; verwirft geladene Seiten.</summary>
    procedure SetTree(const ATree: TAtlasDocTreeInfo);
    procedure AddPage(const APage: TAtlasDocPage);
    function TryPage(const AAddress: TAtlasDocAddress; out APage: TAtlasDocPage): Boolean;
    function HasPage(const AAddress: TAtlasDocAddress): Boolean;
    /// <summary>Adressen der geladenen Seiten.</summary>
    function PageAddresses: TArray<TAtlasDocAddress>;
    /// <summary>Geladene Seiten verwerfen (nach dem Speichern bzw. Ändern der Sichtbarkeit).</summary>
    procedure ClearPages;
    /// <summary>Units in der Reihenfolge des Servers, gefiltert.</summary>
    function Units: TArray<TAtlasDocNode>;
    /// <summary>Mehr als ein Projekt im Baum: Projekte oben, Units darunter (Groups statt Units).</summary>
    function Grouped: Boolean;
    /// <summary>Projekte mit ihren Units, gefiltert; ein Projekt ohne gezeigte Unit entfällt mit dem Filter.</summary>
    function Groups: TArray<TAtlasDocGroup>;
    /// <summary>Adresse des Projektknotens: ohne Unit (IsEmpty, keine Seite), Pfad ist die .dproj.</summary>
    class function ProjectAddress(const AProject: TAtlasDocProjectEntry): TAtlasDocAddress; static;
    /// <summary>Kinder von AAddress (Unit: Typen, Routinen; Typ: Mitglieder), gefiltert; nil, solange die Seite fehlt.
    /// </summary>
    function Children(const AAddress: TAtlasDocAddress): TArray<TAtlasDocNode>;
    /// <summary>Knoten zu AAddress aus dem Baum bzw. der Seite darüber; False, wenn er (noch) nicht bekannt ist.
    /// </summary>
    function TryNode(const AAddress: TAtlasDocAddress; out ANode: TAtlasDocNode): Boolean;
    /// <summary>Weg von der Unit bis AAddress (Unit, Typ, Mitglied).</summary>
    class function PathTo(const AAddress: TAtlasDocAddress): TArray<TAtlasDocAddress>; static;
    /// <summary>Seite zu einem Verweis der Doku: AName "TTyp", "TTyp.Mitglied" oder ein Unit-Name, AUnitName die Unit
    /// des Ziels ('' = unbekannt: Unit gleichen Namens bzw. Typ einer geladenen Unit-Seite).</summary>
    function ResolveLink(const AName, AUnitName: string): TAtlasDocAddress;
    function Status: TAtlasDocOutlineStatus;
    /// <summary>Die Unit kennt der Baum.</summary>
    function KnowsUnit(const AUnitName: string): Boolean;
    property OnlyUndocumented: Boolean read FOnlyUndocumented write FOnlyUndocumented;
    /// <summary>published, public, protected oder all; Unbekanntes gilt wie public.</summary>
    property Visibility: string read FVisibility write FVisibility;
    property Tree: TAtlasDocTreeInfo read FTree;
  end;

  /// <summary>Rang einer Sichtbarkeit: published 0, public 1, protected 2, private 3; '' gilt als public.</summary>
  TAtlasDocVisibility = class
  public const
    cRankPublished = 0;
    cRankPublic = 1;
    cRankProtected = 2;
    cRankPrivate = 3;
  public
    class function Rank(const AVisibility: string): Integer; static;
    /// <summary>Höchster Rang, den die Einstellung AVisibility zeigt.</summary>
    class function Limit(const AVisibility: string): Integer; static;
  end;

implementation

uses
  System.SysUtils;

/// <summary>Typen mit Mitgliedern lassen sich aufklappen.</summary>
function HasMembers(const AKind: string): Boolean;
var
  mKind: string;
begin
  mKind := LowerCase(AKind);
  Result := (Pos('class', mKind) > 0) or (Pos('record', mKind) > 0) or (Pos('interface', mKind) > 0) or
    (Pos('object', mKind) > 0);
end;

{ TAtlasDocVisibility }

class function TAtlasDocVisibility.Rank(const AVisibility: string): Integer;
var
  mText: string;
begin
  mText := LowerCase(AVisibility);
  if mText = 'published' then
  begin
    Result := cRankPublished;
  end
  else if Pos('private', mText) > 0 then
  begin
    Result := cRankPrivate;
  end
  else if Pos('protected', mText) > 0 then
  begin
    Result := cRankProtected;
  end
  else
  begin
    Result := cRankPublic;
  end;
end;

class function TAtlasDocVisibility.Limit(const AVisibility: string): Integer;
begin
  if SameText(AVisibility, TAtlasDocOutline.cVisibilityAll) then
  begin
    Result := cRankPrivate;
  end
  else if SameText(AVisibility, TAtlasDocOutline.cVisibilityProtected) then
  begin
    Result := cRankProtected;
  end
  else if SameText(AVisibility, TAtlasDocOutline.cVisibilityPublished) then
  begin
    Result := cRankPublished;
  end
  else
  begin
    Result := cRankPublic;
  end;
end;

/// <summary>Knoten zu AItem unter AAddress.</summary>
function ItemNode(const AItem: TAtlasDocItem; const AAddress: TAtlasDocAddress;
  AIsType: Boolean; const AFileName: string): TAtlasDocNode;
begin
  Result := Default(TAtlasDocNode);
  Result.Address := AAddress;
  Result.Name := AItem.Name;
  Result.Kind := AItem.Kind;
  Result.Percent := -1;
  Result.Documented := AItem.Documented;
  Result.Expandable := AIsType and HasMembers(AItem.Kind);
  Result.FileName := AFileName;
  Result.Line := AItem.Line;
end;

/// <summary>Eintrag gleichen Namens in AItems; AFound ist sein Name, wie der Server ihn schreibt.</summary>
function FindItem(const AItems: TArray<TAtlasDocItem>; const AName: string; out AFound: string): Boolean;
var
  mItem: TAtlasDocItem;
begin
  AFound := '';
  for mItem in AItems do
  begin
    if SameText(mItem.Name, AName) then
    begin
      AFound := mItem.Name;
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Verweis mit bekannter Unit: die Unit selbst oder ein Typ bzw. Mitglied darin.</summary>
function LinkInUnit(const AName, AUnitName: string): TAtlasDocAddress;
begin
  if SameText(AName, AUnitName) then
  begin
    Result := TAtlasDocAddress.Create(AUnitName, '');
  end
  else
  begin
    Result := TAtlasDocAddress.Create(AUnitName, AName);
  end;
end;

{ TAtlasDocOutline }

constructor TAtlasDocOutline.Create;
begin
  inherited Create;
  FPages := TDictionary<string, TAtlasDocPage>.Create;
  FUnitPos := TDictionary<string, Integer>.Create;
  FVisibility := cVisibilityPublic;
end;

destructor TAtlasDocOutline.Destroy;
begin
  FPages.Free;
  FUnitPos.Free;
  inherited Destroy;
end;

procedure TAtlasDocOutline.SetTree(const ATree: TAtlasDocTreeInfo);
var
  mIndex: Integer;
begin
  FTree := ATree;
  FTree.Units := Copy(ATree.Units);
  FTree.Projects := Copy(ATree.Projects);
  FPages.Clear;
  FUnitPos.Clear;
  for mIndex := 0 to High(FTree.Units) do
  begin
    FUnitPos.AddOrSetValue(UpperCase(FTree.Units[mIndex].Name), mIndex);
  end;
end;

procedure TAtlasDocOutline.AddPage(const APage: TAtlasDocPage);
begin
  FPages.AddOrSetValue(APage.Address.Key, APage);
end;

function TAtlasDocOutline.TryPage(const AAddress: TAtlasDocAddress; out APage: TAtlasDocPage): Boolean;
var
  mPage: TAtlasDocPage;
begin
  // TryGetValue setzt den out-Wert auch ohne Schlüssel; eigene Variable.
  Result := FPages.TryGetValue(AAddress.Key, mPage);
  APage := Default(TAtlasDocPage);
  if Result then
  begin
    APage := mPage;
  end;
end;

function TAtlasDocOutline.HasPage(const AAddress: TAtlasDocAddress): Boolean;
begin
  Result := FPages.ContainsKey(AAddress.Key);
end;

function TAtlasDocOutline.PageAddresses: TArray<TAtlasDocAddress>;
var
  mPage: TAtlasDocPage;
  mCount: Integer;
begin
  Result := nil;
  SetLength(Result, FPages.Count);
  mCount := 0;
  for mPage in FPages.Values do
  begin
    Result[mCount] := mPage.Address;
    Inc(mCount);
  end;
end;

procedure TAtlasDocOutline.ClearPages;
begin
  FPages.Clear;
end;

function TAtlasDocOutline.Visible(const AItem: TAtlasDocItem): Boolean;
begin
  Result := TAtlasDocVisibility.Rank(AItem.Visibility) <= TAtlasDocVisibility.Limit(FVisibility);
end;

function TAtlasDocOutline.HasUndocumentedMembers(const AAddress: TAtlasDocAddress): Boolean;
var
  mPage: TAtlasDocPage;
  mItem: TAtlasDocItem;
begin
  // Ohne geladene Seite lässt sich das nicht sagen: zeigen.
  if not TryPage(AAddress, mPage) then
  begin
    Exit(True);
  end;
  for mItem in mPage.Members do
  begin
    if Visible(mItem) and not mItem.Documented then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TAtlasDocOutline.Wanted(const AItem: TAtlasDocItem; AIsType: Boolean;
  const AAddress: TAtlasDocAddress): Boolean;
begin
  Result := Visible(AItem);
  if not Result or not FOnlyUndocumented or not AItem.Documented then
  begin
    Exit;
  end;
  Result := AIsType and HasMembers(AItem.Kind) and HasUndocumentedMembers(AAddress);
end;

function TAtlasDocOutline.FileOfUnit(const AUnitName: string): string;
var
  mUnit: TAtlasDocUnitEntry;
begin
  for mUnit in FTree.Units do
  begin
    if SameText(mUnit.Name, AUnitName) then
    begin
      Exit(mUnit.FileName);
    end;
  end;
  Result := '';
end;

function UnitNode(const AUnit: TAtlasDocUnitEntry): TAtlasDocNode;
begin
  Result := Default(TAtlasDocNode);
  Result.Address := TAtlasDocAddress.Create(AUnit.Name, '');
  Result.Name := AUnit.Name;
  Result.Kind := 'unit';
  Result.Percent := AUnit.Percent;
  Result.Documented := AUnit.Documented >= AUnit.Total;
  Result.Expandable := AUnit.Total > 0;
  Result.FileName := AUnit.FileName;
  Result.Line := 1;
end;

function TAtlasDocOutline.Units: TArray<TAtlasDocNode>;
var
  mUnit: TAtlasDocUnitEntry;
  mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FTree.Units));
  mCount := 0;
  for mUnit in FTree.Units do
  begin
    if FOnlyUndocumented and (mUnit.Documented >= mUnit.Total) then
    begin
      Continue;
    end;
    Result[mCount] := UnitNode(mUnit);
    Inc(mCount);
  end;
  SetLength(Result, mCount);
end;

function TAtlasDocOutline.Grouped: Boolean;
begin
  Result := Length(FTree.Projects) > 1;
end;

class function TAtlasDocOutline.ProjectAddress(const AProject: TAtlasDocProjectEntry): TAtlasDocAddress;
begin
  Result := TAtlasDocAddress.Create('', AProject.FileName);
end;

function ProjectNode(const AProject: TAtlasDocProjectEntry): TAtlasDocNode;
begin
  Result := Default(TAtlasDocNode);
  Result.Address := TAtlasDocOutline.ProjectAddress(AProject);
  Result.Name := AProject.Name;
  Result.Kind := 'project';
  Result.Percent := AProject.Percent;
  Result.Documented := AProject.Documented >= AProject.Total;
  Result.Expandable := Length(AProject.Units) > 0;
  Result.FileName := AProject.FileName;
  Result.Line := 1;
end;

function TAtlasDocOutline.Groups: TArray<TAtlasDocGroup>;
var
  mProject: TAtlasDocProjectEntry;
  mGroup: TAtlasDocGroup;
  mName: string;
  mPos, mCount: Integer;
  mUnit: TAtlasDocUnitEntry;
begin
  Result := nil;
  for mProject in FTree.Projects do
  begin
    mGroup := Default(TAtlasDocGroup);
    mGroup.Node := ProjectNode(mProject);
    SetLength(mGroup.Units, Length(mProject.Units));
    mCount := 0;
    for mName in mProject.Units do
    begin
      if not FUnitPos.TryGetValue(UpperCase(mName), mPos) then
      begin
        Continue;
      end;
      mUnit := FTree.Units[mPos];
      if FOnlyUndocumented and (mUnit.Documented >= mUnit.Total) then
      begin
        Continue;
      end;
      mGroup.Units[mCount] := UnitNode(mUnit);
      Inc(mCount);
    end;
    SetLength(mGroup.Units, mCount);
    if FOnlyUndocumented and (mCount = 0) then
    begin
      Continue;
    end;
    mGroup.Node.Expandable := mCount > 0;
    Result := Result + [mGroup];
  end;
end;

procedure TAtlasDocOutline.AddWanted(AList: TList<TAtlasDocNode>; const AItems: TArray<TAtlasDocItem>;
  const AUnitName, APrefix: string; AIsType: Boolean; const AFileName: string);
var
  mItem: TAtlasDocItem;
  mAddress: TAtlasDocAddress;
begin
  for mItem in AItems do
  begin
    mAddress := TAtlasDocAddress.Create(AUnitName, APrefix + mItem.Name);
    if Wanted(mItem, AIsType, mAddress) then
    begin
      AList.Add(ItemNode(mItem, mAddress, AIsType, AFileName));
    end;
  end;
end;

function TAtlasDocOutline.Children(const AAddress: TAtlasDocAddress): TArray<TAtlasDocNode>;
var
  mPage: TAtlasDocPage;
  mList: TList<TAtlasDocNode>;
begin
  Result := nil;
  if not TryPage(AAddress, mPage) then
  begin
    Exit;
  end;
  mList := TList<TAtlasDocNode>.Create;
  try
    if mPage.IsUnit then
    begin
      AddWanted(mList, mPage.Types, AAddress.UnitName, '', True, mPage.FileName);
      AddWanted(mList, mPage.Routines, AAddress.UnitName, '', False, mPage.FileName);
    end
    else
    begin
      AddWanted(mList, mPage.Members, AAddress.UnitName, AAddress.Path + '.', False, mPage.FileName);
    end;
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

function TAtlasDocOutline.TryNode(const AAddress: TAtlasDocAddress; out ANode: TAtlasDocNode): Boolean;
var
  mUnit: TAtlasDocUnitEntry;
  mNode: TAtlasDocNode;
  mSaved: Boolean;
begin
  ANode := Default(TAtlasDocNode);
  if AAddress.Path = '' then
  begin
    for mUnit in FTree.Units do
    begin
      if SameText(mUnit.Name, AAddress.UnitName) then
      begin
        ANode := UnitNode(mUnit);
        Exit(True);
      end;
    end;
    Exit(False);
  end;
  // Ohne Filter suchen: Ein Verweis darf auch auf Ausgeblendetes zeigen.
  mSaved := FOnlyUndocumented;
  FOnlyUndocumented := False;
  try
    for mNode in Children(AAddress.Parent) do
    begin
      if mNode.Address.SameAs(AAddress) then
      begin
        ANode := mNode;
        Exit(True);
      end;
    end;
  finally
    FOnlyUndocumented := mSaved;
  end;
  Result := False;
end;

class function TAtlasDocOutline.PathTo(const AAddress: TAtlasDocAddress): TArray<TAtlasDocAddress>;
var
  mAddress: TAtlasDocAddress;
  mCount, mIndex: Integer;
begin
  Result := nil;
  // Von der Seite nach oben sammeln, dann umdrehen: Unit zuerst.
  mAddress := AAddress;
  mCount := 0;
  while not mAddress.IsEmpty do
  begin
    SetLength(Result, mCount + 1);
    Result[mCount] := mAddress;
    Inc(mCount);
    if mAddress.Path = '' then
    begin
      Break;
    end;
    mAddress := mAddress.Parent;
  end;
  for mIndex := 0 to mCount div 2 - 1 do
  begin
    mAddress := Result[mIndex];
    Result[mIndex] := Result[mCount - 1 - mIndex];
    Result[mCount - 1 - mIndex] := mAddress;
  end;
end;

function TAtlasDocOutline.LoadedItem(const AName: string): TAtlasDocAddress;
var
  mPage: TAtlasDocPage;
  mFound: string;
begin
  // Typ bzw. Routine einer schon geladenen Unit-Seite.
  for mPage in FPages.Values do
  begin
    if mPage.IsUnit and (FindItem(mPage.Types, AName, mFound) or FindItem(mPage.Routines, AName, mFound)) then
    begin
      Exit(TAtlasDocAddress.Create(mPage.UnitName, mFound));
    end;
  end;
  Result := Default(TAtlasDocAddress);
end;

function TAtlasDocOutline.ResolveLink(const AName, AUnitName: string): TAtlasDocAddress;
var
  mUnit: TAtlasDocUnitEntry;
begin
  if AUnitName <> '' then
  begin
    Exit(LinkInUnit(AName, AUnitName));
  end;
  for mUnit in FTree.Units do
  begin
    if SameText(mUnit.Name, AName) then
    begin
      Exit(TAtlasDocAddress.Create(mUnit.Name, ''));
    end;
  end;
  Result := LoadedItem(AName);
end;

function TAtlasDocOutline.Status: TAtlasDocOutlineStatus;
begin
  Result.Units := Length(FTree.Units);
  Result.Declarations := FTree.Total;
  Result.Percent := FTree.Percent;
end;

function TAtlasDocOutline.KnowsUnit(const AUnitName: string): Boolean;
begin
  Result := FileOfUnit(AUnitName) <> '';
end;

end.
