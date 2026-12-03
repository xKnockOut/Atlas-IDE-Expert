unit Atlas.IDE.Help.DocBrowser.Hosting.Outline;

// Baum des Fensters „Atlas-Doku“ (#2430) ohne VCL: Units aus atlas/docTree, darunter Typen und Routinen der
// Unit-Seite, darunter die Mitglieder der Typ-Seite. Seiten lädt das Fenster beim Aufklappen nach (AddPage). Filter
// „Nur undokumentiert“ und Sichtbarkeit (help.docBrowser.visibility) wirken hier; dazu Kennzahlen der Statuszeile,
// der Weg von der Unit zu einer Seite (Auswahl im Baum) und die Auflösung von Verweisen der Doku.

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
    FPages: TDictionary<string, TAtlasDocPage>;
    FOnlyUndocumented: Boolean;
    FVisibility: string;
    function Visible(const AItem: TAtlasDocItem): Boolean;
    function Wanted(const AItem: TAtlasDocItem; AIsType: Boolean; const AAddress: TAtlasDocAddress): Boolean;
    function HasUndocumentedMembers(const AAddress: TAtlasDocAddress): Boolean;
    function ItemNode(const AItem: TAtlasDocItem; const AAddress: TAtlasDocAddress; AIsType: Boolean;
      const AFileName: string): TAtlasDocNode;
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
    /// <summary>Kinder von AAddress (Unit: Typen, Routinen; Typ: Mitglieder), gefiltert; nil, solange die Seite fehlt.
    /// </summary>
    function Children(const AAddress: TAtlasDocAddress): TArray<TAtlasDocNode>;
    /// <summary>Knoten zu AAddress aus dem Baum bzw. der Seite darüber; False, wenn er (noch) nicht bekannt ist.
    /// </summary>
    function TryNode(const AAddress: TAtlasDocAddress; out ANode: TAtlasDocNode): Boolean;
    /// <summary>Weg von der Unit bis AAddress (Unit, Typ, Mitglied).</summary>
    function PathTo(const AAddress: TAtlasDocAddress): TArray<TAtlasDocAddress>;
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
    Result := 0;
  end
  else if Pos('private', mText) > 0 then
  begin
    Result := 3;
  end
  else if Pos('protected', mText) > 0 then
  begin
    Result := 2;
  end
  else
  begin
    Result := 1;
  end;
end;

class function TAtlasDocVisibility.Limit(const AVisibility: string): Integer;
begin
  if SameText(AVisibility, TAtlasDocOutline.cVisibilityAll) then
  begin
    Result := 3;
  end
  else if SameText(AVisibility, TAtlasDocOutline.cVisibilityProtected) then
  begin
    Result := 2;
  end
  else if SameText(AVisibility, TAtlasDocOutline.cVisibilityPublished) then
  begin
    Result := 0;
  end
  else
  begin
    Result := 1;
  end;
end;

{ TAtlasDocOutline }

constructor TAtlasDocOutline.Create;
begin
  inherited Create;
  FPages := TDictionary<string, TAtlasDocPage>.Create;
  FVisibility := cVisibilityPublic;
end;

destructor TAtlasDocOutline.Destroy;
begin
  FPages.Free;
  inherited Destroy;
end;

procedure TAtlasDocOutline.SetTree(const ATree: TAtlasDocTreeInfo);
begin
  FTree := ATree;
  FTree.Units := Copy(ATree.Units);
  FPages.Clear;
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

function TAtlasDocOutline.ItemNode(const AItem: TAtlasDocItem; const AAddress: TAtlasDocAddress;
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

function TAtlasDocOutline.Children(const AAddress: TAtlasDocAddress): TArray<TAtlasDocNode>;
var
  mPage: TAtlasDocPage;
  mItem: TAtlasDocItem;
  mAddress: TAtlasDocAddress;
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
      for mItem in mPage.Types do
      begin
        mAddress := TAtlasDocAddress.Create(AAddress.UnitName, mItem.Name);
        if Wanted(mItem, True, mAddress) then
        begin
          mList.Add(ItemNode(mItem, mAddress, True, mPage.FileName));
        end;
      end;
      for mItem in mPage.Routines do
      begin
        mAddress := TAtlasDocAddress.Create(AAddress.UnitName, mItem.Name);
        if Wanted(mItem, False, mAddress) then
        begin
          mList.Add(ItemNode(mItem, mAddress, False, mPage.FileName));
        end;
      end;
    end
    else
    begin
      for mItem in mPage.Members do
      begin
        mAddress := TAtlasDocAddress.Create(AAddress.UnitName, AAddress.Path + '.' + mItem.Name);
        if Wanted(mItem, False, mAddress) then
        begin
          mList.Add(ItemNode(mItem, mAddress, False, mPage.FileName));
        end;
      end;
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

function TAtlasDocOutline.PathTo(const AAddress: TAtlasDocAddress): TArray<TAtlasDocAddress>;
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

function TAtlasDocOutline.ResolveLink(const AName, AUnitName: string): TAtlasDocAddress;
var
  mPage: TAtlasDocPage;
  mItem: TAtlasDocItem;
  mUnit: TAtlasDocUnitEntry;
begin
  if AUnitName <> '' then
  begin
    if SameText(AName, AUnitName) then
    begin
      Exit(TAtlasDocAddress.Create(AUnitName, ''));
    end;
    Exit(TAtlasDocAddress.Create(AUnitName, AName));
  end;
  for mUnit in FTree.Units do
  begin
    if SameText(mUnit.Name, AName) then
    begin
      Exit(TAtlasDocAddress.Create(mUnit.Name, ''));
    end;
  end;
  // Typ bzw. Routine einer schon geladenen Unit-Seite.
  for mPage in FPages.Values do
  begin
    if not mPage.IsUnit then
    begin
      Continue;
    end;
    for mItem in mPage.Types do
    begin
      if SameText(mItem.Name, AName) then
      begin
        Exit(TAtlasDocAddress.Create(mPage.UnitName, mItem.Name));
      end;
    end;
    for mItem in mPage.Routines do
    begin
      if SameText(mItem.Name, AName) then
      begin
        Exit(TAtlasDocAddress.Create(mPage.UnitName, mItem.Name));
      end;
    end;
  end;
  Result := Default(TAtlasDocAddress);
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
