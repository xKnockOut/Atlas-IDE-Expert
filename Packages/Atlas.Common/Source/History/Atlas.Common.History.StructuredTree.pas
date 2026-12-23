/// <summary>Vergleicht zwei Stände einer Unit nach Klassen und Methoden, mit den Mitgliedern als Einträgen: der einzige
/// Kern für „Atlas-Vergleich“ (#2055) und „Atlas (Struktur)“ (#3954).</summary>
/// <remarks>
/// Jedes Mitglied ist ein Eintrag, und Deklaration und Rumpf einer Methode zählen zusammen (TStructuredParts). Die
/// Teile ordnet TStructuredMatching zu, was nur anders heißt, TStructuredRenames. Die flache Liste für „Atlas
/// (Struktur)“ leitet TStructuredChangeList aus den Einträgen ab.
///
/// - Geändert: anderer Text oder anderer Ort (Sichtbarkeit, interface statt implementation).
/// - Verschoben: gleicher Text, aber außerhalb der längsten Folge in gleicher Reihenfolge. Verglichen wird unter
///   Seinesgleichen: Deklarationen im Typ, Units in ihrer uses-Klausel, alles auf oberster Ebene untereinander.
/// - Neue und entfernte Typen mit Mitgliedern sind ein Eintrag samt allen Rümpfen.
/// - Nur umbenannt (Renames): An einem geänderten oder umbenannten Eintrag heißen nur Bezeichner anders, und ihre
///   Deklarationen auch.
/// - In eine andere Unit verschoben (Target): Ein entfernter Eintrag ist in einer der übergebenen Units desselben
///   Commits neu. Ein Typ nimmt mit, was mit ihm umgezogen ist; was in eine andere Klasse ging, steht für sich. Ohne
///   diese Units bleibt er „entfernt“.
/// - Geparst wird aus allen Zweigen von $IFDEF; geht das nicht, aus denen, die der Compiler liest. Programme und
///   Packages sind lesbar wie Units.</remarks>
unit Atlas.Common.History.StructuredTree;

interface

uses
  Atlas.Common.History.PartMatching,
  Atlas.Common.History.StructuredParts,
  Atlas.Common.History.StructuredRenames,
  Atlas.Common.History.StructuredTargets;

type
{$SCOPEDENUMS ON}
  /// <summary>Was aus einem Teil geworden ist.</summary>
  TStructuredState = (Same, Moved, Changed, Added, Removed, Renamed);
{$SCOPEDENUMS OFF}

  /// <summary>Block von Zeilen ab 0, beide eingeschlossen.</summary>
  TStructuredLines = record
    First: Integer;
    Last: Integer;
  end;

  /// <summary>Eintrag des Vergleichs.</summary>
  TStructuredNode = record
    State: TStructuredState;
    /// <summary>Lage gegenüber dem alten Stand, auch bei geänderten Einträgen.</summary>
    Move: TPartMove;
    Kind: TStructuredPartKind;
    /// <summary>Typ, zu dem der Eintrag gehört, mit seinem neuen Namen; bei einem Typ er selbst, sonst leer.</summary>
    Owner: string;
    /// <summary>Name ohne Owner; bei Typen und beim Rest leer.</summary>
    Name: string;
    /// <summary>Alter Name, wenn er anders war (mit Typ davor, wenn auch der ein anderer war); sonst leer.</summary>
    OldName: string;
    /// <summary>Name mit Typ davor, bei entfernten Einträgen der alte; beim Rest leer.</summary>
    FullName: string;
    /// <summary>Alter Name mit dem alten Typ davor; leer bei neuen Einträgen.</summary>
    OldFullName: string;
    /// <summary>Ort im neuen Stand, bei entfernten Einträgen im alten.</summary>
    Place: string;
    /// <summary>Alter Ort, wenn er ein anderer war; sonst leer.</summary>
    OldPlace: string;
    /// <summary>Ersetzte Bezeichner, wenn der Eintrag sonst gleich geblieben ist (auch Ort und Lage); sonst nil.
    /// </summary>
    Renames: TArray<TIdentifierRename>;
    /// <summary>Umbenannter Typ vor dem Namen des Rumpfs (TAlt.Run → TNeu.Run); Places 0 ohne.</summary>
    OwnerRename: TIdentifierRename;
    /// <summary>Bei entfernten Einträgen, wohin sie umgezogen sind.</summary>
    Target: TStructuredTarget;
    OldLines: TArray<TStructuredLines>;
    NewLines: TArray<TStructuredLines>;
  end;

  /// <summary>Ergebnis des Vergleichs.</summary>
  TStructuredTreeResult = record
    /// <summary>Beide Stände ließen sich zerlegen; sonst ist Nodes leer.</summary>
    Parsed: Boolean;
    /// <summary>Ohne Parsed: Liegt es am alten Stand?</summary>
    OldFailed: Boolean;
    /// <summary>Ohne Parsed: Zeile des ersten Syntaxfehlers ab 0.</summary>
    FailedLine: Integer;
    /// <summary>Einträge in der Reihenfolge des neuen Stands, danach die entfernten.</summary>
    Nodes: TArray<TStructuredNode>;
  end;

  TStructuredTree = class
  public
    /// <summary>Vergleicht AOldText mit ANewText; ein leerer Text ist ein Stand ohne Einträge (neue Unit). AUnits:
    /// andere Units desselben Commits, damit „entfernt“ von „in eine andere Unit verschoben“ zu unterscheiden
    /// ist.</summary>
    class function Compare(const AOldText, ANewText: string;
      const AUnits: TArray<TStructuredUnitText> = nil): TStructuredTreeResult; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Common.History.ComparedStands;

type
  /// <summary>Stück eines neuen Teils in seiner Reihe.</summary>
  TRowItem = record
    Part: Integer;
    IsBody: Boolean;
    /// <summary>Anfang im neuen Stand.</summary>
    Offset: Integer;
    /// <summary>Anfang des Gegenstücks im alten Stand; -1 ohne.</summary>
    OldOffset: Integer;
  end;

  /// <summary>Baut die Einträge aus den zugeordneten Ständen.</summary>
  TTreeBuilder = class
  private
    FPair: TComparedStands;
    FOld: TArray<TStructuredPart>;
    FNew: TArray<TStructuredPart>;
    FMoves: TArray<TPartMove>;
    /// <summary>Je altem Teil sein Ziel in einer anderen Unit und ob er dort für sich steht.</summary>
    FTargets: TArray<TStructuredTarget>;
    FAlone: TArray<Boolean>;
    /// <summary>Typ des neuen Stands (OwnerKey) → Anzeigename.</summary>
    FNewOwners: TDictionary<string, string>;
    /// <summary>Stelle des Gegenstücks zum neuen Teil ANew; -1 ohne.</summary>
    function OldOf(ANew: Integer): Integer;
    /// <summary>Typen von AParts ohne Gegenstück (AMatched), die Mitglieder haben, samt allen darin: je Teil der
    /// äußerste solche Typ oder -1. Eine Vorwärtsdeklaration sammelt nichts; was in AAlone steht, gehört zu keinem Typ
    /// darum.</summary>
    class function Folded(const AParts: TArray<TStructuredPart>; const AMatched, AAlone: TArray<Boolean>):
      TArray<Integer>; static;
    /// <summary>Reihe, in der ein Stück von APart steht; '' ohne.</summary>
    class function RowOf(const APart: TStructuredPart; const AOwnerKey: string; ABody: Boolean): string; static;
    procedure AddToRows(APart: Integer; ABody: Boolean; ARows: TObjectDictionary<string, TList<TRowItem>>);
    procedure FindMoves;
    procedure MoveRow(ARow: TList<TRowItem>);
    class function LinesOf(const APart: TStructuredPart): TArray<TStructuredLines>; static;
    /// <summary>Zeilen von APart; ein Typ steht von der Überschrift bis end da.</summary>
    class function BlocksOf(const APart: TStructuredPart): TArray<TStructuredLines>; static;
    /// <summary>Zeilen des Typs AIndex, dahinter die der Teile, die AFolded ihm zuschlägt und die nicht in ihm stehen
    /// (Rümpfe, Vorwärtsdeklaration, Fassung in einem anderen Zweig).</summary>
    class function FoldedLines(const AParts: TArray<TStructuredPart>; const AFolded: TArray<Integer>;
      AIndex: Integer): TArray<TStructuredLines>; static;
    /// <summary>Umbenannter Typ vor dem Namen, wenn die Routine einen Rumpf hat; Places 0 ohne.</summary>
    class function OwnerRenameOf(const AOld, ANew: TStructuredPart): TIdentifierRename; static;
    function NodeOfNew(AIndex: Integer): TStructuredNode;
    function NodeOfOld(AIndex: Integer): TStructuredNode;
    /// <summary>Setzt Zustand, alten Namen und alten Ort aus dem Gegenstück AOld.</summary>
    procedure Compared(const AOld, ANew: TStructuredPart; const AMatch: TPartMatch; var ANode: TStructuredNode);
    /// <summary>Hängt die Einträge des neuen Stands an ANodes.</summary>
    procedure AddNew(ANodes: TList<TStructuredNode>);
    /// <summary>Hängt die entfernten Einträge an ANodes.</summary>
    procedure AddRemoved(ANodes: TList<TStructuredNode>);
  public
    /// <summary>Einträge zu APair; AUnits: andere Units desselben Commits.</summary>
    constructor Create(APair: TComparedStands; const AUnits: TArray<TStructuredUnitText>);
    destructor Destroy; override;
    /// <summary>Einträge des Vergleichs.</summary>
    function Run: TArray<TStructuredNode>;
  end;

/// <summary>Stehen die Zeilen ALines in einem Typ aus ATypes?</summary>
function Inside(ATypes: TList<TStructuredLines>; const ALines: TStructuredLines): Boolean;
var
  mType: TStructuredLines;
begin
  Result := False;
  for mType in ATypes do
  begin
    Result := Result or ((ALines.First >= mType.First) and (ALines.Last <= mType.Last));
  end;
end;

{ TTreeBuilder }

constructor TTreeBuilder.Create(APair: TComparedStands; const AUnits: TArray<TStructuredUnitText>);
var
  mSearch: TStructuredTargets;
  mPart: TStructuredPart;
begin
  inherited Create;
  FPair := APair;
  FOld := APair.Old.Parts;
  FNew := APair.New.Parts;
  SetLength(FMoves, Length(FNew));
  FNewOwners := TDictionary<string, string>.Create;
  for mPart in FNew do
  begin
    FNewOwners.AddOrSetValue(mPart.OwnerKey, mPart.Owner);
  end;
  mSearch := TStructuredTargets.Create(APair, AUnits);
  try
    mSearch.Read(FTargets, FAlone);
  finally
    mSearch.Free;
  end;
end;

destructor TTreeBuilder.Destroy;
begin
  FNewOwners.Free;
  inherited Destroy;
end;

function TTreeBuilder.OldOf(ANew: Integer): Integer;
begin
  Result := FPair.Matching.Matches[ANew].Old;
end;

class function TTreeBuilder.Folded(const AParts: TArray<TStructuredPart>;
  const AMatched, AAlone: TArray<Boolean>): TArray<Integer>;
var
  mTypes: TDictionary<string, Integer>;
  mIndex, mType: Integer;
  mOwner: string;
  mAlone: Boolean;
begin
  Result := nil;
  SetLength(Result, Length(AParts));
  mTypes := TDictionary<string, Integer>.Create;
  try
    for mIndex := 0 to High(AParts) do
    begin
      // Eine Vorwärtsdeklaration hat einen Namen; ihre Klasse kommt noch.
      if (AParts[mIndex].Kind = TStructuredPartKind.TypeDecl) and (AParts[mIndex].Name = '') then
      begin
        mType := mIndex;
        if AMatched[mIndex] then
        begin
          // Den Typ gibt es in beiden Ständen: Was darin neu ist, steht für sich.
          mType := -1;
        end;
        if (mType < 0) or not mTypes.ContainsKey(AParts[mIndex].OwnerKey) then
        begin
          mTypes.AddOrSetValue(AParts[mIndex].OwnerKey, mType);
        end;
      end;
    end;
    for mIndex := 0 to High(AParts) do
    begin
      Result[mIndex] := -1;
      mOwner := AParts[mIndex].OwnerKey;
      mAlone := AAlone[mIndex] and (AParts[mIndex].Kind <> TStructuredPartKind.TypeDecl);
      while mOwner <> '' do
      begin
        if mTypes.TryGetValue(mOwner, mType) and (mType >= 0) and not AMatched[mIndex] and not mAlone then
        begin
          Result[mIndex] := mType;
          mAlone := AAlone[mType];
        end;
        mOwner := mOwner.Substring(0, mOwner.LastIndexOf('.'));
      end;
    end;
  finally
    mTypes.Free;
  end;
end;

class function TTreeBuilder.RowOf(const APart: TStructuredPart; const AOwnerKey: string; ABody: Boolean): string;
const
  cTop = 'top';
  cUses = 'uses ';
  cType = 'type ';
begin
  Result := cTop;
  case APart.Kind of
    TStructuredPartKind.Rest:
      Result := '';
    TStructuredPartKind.UsedUnit:
      Result := cUses + APart.Place;
    TStructuredPartKind.TypeDecl:
      if AOwnerKey.Contains('.') then
      begin
        Result := cType + AOwnerKey.Substring(0, AOwnerKey.LastIndexOf('.'));
      end;
  else
    if not ABody and (AOwnerKey <> '') then
    begin
      Result := cType + AOwnerKey;
    end;
  end;
end;

procedure TTreeBuilder.AddToRows(APart: Integer; ABody: Boolean;
  ARows: TObjectDictionary<string, TList<TRowItem>>);
var
  mItem: TRowItem;
  mPiece: Integer;
  mRow: string;
  mList: TList<TRowItem>;
  mOld: TStructuredPart;
begin
  if not FNew[APart].FindPiece(ABody, mPiece) then
  begin
    Exit;
  end;
  mRow := RowOf(FNew[APart], FNew[APart].OwnerKey, ABody);
  if mRow = '' then
  begin
    Exit;
  end;
  mItem.Part := APart;
  mItem.IsBody := ABody;
  mItem.Offset := FNew[APart].Pieces[mPiece].Offset;
  mItem.OldOffset := -1;
  if OldOf(APart) >= 0 then
  begin
    mOld := FOld[OldOf(APart)];
    if (RowOf(mOld, FPair.Matching.Translated(mOld.OwnerKey), ABody) = mRow) and mOld.FindPiece(ABody, mPiece) then
    begin
      mItem.OldOffset := mOld.Pieces[mPiece].Offset;
    end;
  end;
  if not ARows.TryGetValue(mRow, mList) then
  begin
    mList := TList<TRowItem>.Create;
    ARows.Add(mRow, mList);
  end;
  mList.Add(mItem);
end;

procedure TTreeBuilder.MoveRow(ARow: TList<TRowItem>);
var
  mOffsets: TArray<Integer>;
  mMoves: TArray<TPartMove>;
  mIndex: Integer;
begin
  ARow.Sort(TComparer<TRowItem>.Construct(
    function(const ALeft, ARight: TRowItem): Integer
    begin
      Result := ALeft.Offset - ARight.Offset;
    end));
  mOffsets := nil;
  SetLength(mOffsets, ARow.Count);
  for mIndex := 0 to ARow.Count - 1 do
  begin
    mOffsets[mIndex] := ARow[mIndex].OldOffset;
  end;
  mMoves := TPartMatching.Moves(mOffsets);
  for mIndex := 0 to ARow.Count - 1 do
  begin
    // Sind Deklaration und Rumpf verschoben, zählt der Rumpf: Dort liest man die Methode.
    if (mMoves[mIndex] <> TPartMove.Stayed) and (ARow[mIndex].IsBody or
      (FMoves[ARow[mIndex].Part] = TPartMove.Stayed)) then
    begin
      FMoves[ARow[mIndex].Part] := mMoves[mIndex];
    end;
  end;
end;

procedure TTreeBuilder.FindMoves;
var
  mRows: TObjectDictionary<string, TList<TRowItem>>;
  mRow: TList<TRowItem>;
  mIndex: Integer;
begin
  mRows := TObjectDictionary<string, TList<TRowItem>>.Create([doOwnsValues]);
  try
    for mIndex := 0 to High(FNew) do
    begin
      AddToRows(mIndex, False, mRows);
      AddToRows(mIndex, True, mRows);
    end;
    for mRow in mRows.Values do
    begin
      MoveRow(mRow);
    end;
  finally
    mRows.Free;
  end;
end;

class function TTreeBuilder.LinesOf(const APart: TStructuredPart): TArray<TStructuredLines>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(APart.Pieces));
  for mIndex := 0 to High(APart.Pieces) do
  begin
    Result[mIndex].First := APart.Pieces[mIndex].FirstLine;
    Result[mIndex].Last := APart.Pieces[mIndex].LastLine;
  end;
end;

class function TTreeBuilder.BlocksOf(const APart: TStructuredPart): TArray<TStructuredLines>;
begin
  Result := LinesOf(APart);
  if APart.Kind = TStructuredPartKind.TypeDecl then
  begin
    SetLength(Result, 1);
    Result[0].First := APart.FirstLine;
    Result[0].Last := APart.LastLine;
  end;
end;

class function TTreeBuilder.FoldedLines(const AParts: TArray<TStructuredPart>; const AFolded: TArray<Integer>;
  AIndex: Integer): TArray<TStructuredLines>;
var
  mFound, mTypes: TList<TStructuredLines>;
  mLines: TStructuredLines;
  mIndex: Integer;
begin
  mTypes := nil;
  mFound := TList<TStructuredLines>.Create;
  try
    mTypes := TList<TStructuredLines>.Create;
    mFound.AddRange(BlocksOf(AParts[AIndex]));
    mTypes.AddRange(mFound.ToArray);
    for mIndex := 0 to High(AParts) do
    begin
      if (AFolded[mIndex] <> AIndex) or (mIndex = AIndex) then
      begin
        Continue;
      end;
      for mLines in BlocksOf(AParts[mIndex]) do
      begin
        if Inside(mTypes, mLines) then
        begin
          Continue;
        end;
        mFound.Add(mLines);
        if AParts[mIndex].Kind = TStructuredPartKind.TypeDecl then
        begin
          mTypes.Add(mLines);
        end;
      end;
    end;
    Result := mFound.ToArray;
  finally
    mTypes.Free;
    mFound.Free;
  end;
end;

procedure TTreeBuilder.Compared(const AOld, ANew: TStructuredPart; const AMatch: TPartMatch;
  var ANode: TStructuredNode);
begin
  ANode.OldFullName := AOld.FullName;
  ANode.OwnerRename := OwnerRenameOf(AOld, ANew);
  if FPair.Matching.Translated(AOld.OwnerKey) <> ANew.OwnerKey then
  begin
    // Der Typ davor ist ein anderer, nicht nur umbenannt; eine freie Routine hat keinen.
    ANode.OldName := AOld.FullName;
  end
  else if AOld.Name <> ANew.Name then
  begin
    ANode.OldName := AOld.Name;
  end
  else if (ANew.Kind = TStructuredPartKind.TypeDecl) and (AOld.Owner <> ANew.Owner) then
  begin
    ANode.OldName := AOld.Owner;
  end;
  if AOld.Place <> ANew.Place then
  begin
    ANode.OldPlace := AOld.Place;
  end;
  if AMatch.Similarity > 0 then
  begin
    ANode.State := TStructuredState.Renamed;
  end
  else if (AOld.Text <> ANew.Text) or (AOld.Place <> ANew.Place) then
  begin
    ANode.State := TStructuredState.Changed;
  end
  else if ANode.Move <> TPartMove.Stayed then
  begin
    ANode.State := TStructuredState.Moved;
  end
  else
  begin
    ANode.State := TStructuredState.Same;
  end;
end;

class function TTreeBuilder.OwnerRenameOf(const AOld, ANew: TStructuredPart): TIdentifierRename;
var
  mOld, mNew: TArray<string>;
  mIndex, mPiece: Integer;
begin
  Result := Default(TIdentifierRename);
  mOld := AOld.Owner.Split(['.']);
  mNew := ANew.Owner.Split(['.']);
  if (Length(mOld) <> Length(mNew)) or not ANew.FindPiece(True, mPiece) then
  begin
    Exit;
  end;
  for mIndex := 0 to High(mOld) do
  begin
    if (Result.Places = 0) and not SameText(mOld[mIndex], mNew[mIndex]) then
    begin
      Result.OldName := mOld[mIndex].Split(['<'])[0];
      Result.NewName := mNew[mIndex].Split(['<'])[0];
      Result.Places := 1;
    end;
  end;
end;

function TTreeBuilder.NodeOfNew(AIndex: Integer): TStructuredNode;
begin
  Result := Default(TStructuredNode);
  Result.Kind := FNew[AIndex].Kind;
  Result.Owner := FNew[AIndex].Owner;
  Result.Name := FNew[AIndex].Name;
  Result.FullName := FNew[AIndex].FullName;
  Result.Place := FNew[AIndex].Place;
  Result.Move := FMoves[AIndex];
  Result.NewLines := LinesOf(FNew[AIndex]);
  if OldOf(AIndex) < 0 then
  begin
    Result.State := TStructuredState.Added;
    Exit;
  end;
  Result.OldLines := LinesOf(FOld[OldOf(AIndex)]);
  Compared(FOld[OldOf(AIndex)], FNew[AIndex], FPair.Matching.Matches[AIndex], Result);
  if (FOld[OldOf(AIndex)].Place = FNew[AIndex].Place) and (Result.Move = TPartMove.Stayed) then
  begin
    Result.Renames := FPair.Renames.OnlyRenamed(AIndex);
  end;
end;

function TTreeBuilder.NodeOfOld(AIndex: Integer): TStructuredNode;
begin
  Result := Default(TStructuredNode);
  Result.State := TStructuredState.Removed;
  Result.Kind := FOld[AIndex].Kind;
  Result.Name := FOld[AIndex].Name;
  Result.FullName := FOld[AIndex].FullName;
  Result.OldFullName := Result.FullName;
  Result.Place := FOld[AIndex].Place;
  Result.Target := FTargets[AIndex];
  Result.OldLines := LinesOf(FOld[AIndex]);
  // Ein entferntes Mitglied steht unter dem neuen Namen seines Typs.
  if not FNewOwners.TryGetValue(FPair.Matching.Translated(FOld[AIndex].OwnerKey), Result.Owner) then
  begin
    Result.Owner := FOld[AIndex].Owner;
  end;
end;

procedure TTreeBuilder.AddNew(ANodes: TList<TStructuredNode>);
var
  mMatched, mAlone: TArray<Boolean>;
  mFolded: TArray<Integer>;
  mNode: TStructuredNode;
  mIndex: Integer;
begin
  SetLength(mMatched, Length(FNew));
  SetLength(mAlone, Length(FNew));
  for mIndex := 0 to High(FNew) do
  begin
    mMatched[mIndex] := OldOf(mIndex) >= 0;
  end;
  mFolded := Folded(FNew, mMatched, mAlone);
  for mIndex := 0 to High(FNew) do
  begin
    if FNew[mIndex].IsEmpty or (mFolded[mIndex] >= 0) and (mFolded[mIndex] <> mIndex) then
    begin
      Continue;
    end;
    mNode := NodeOfNew(mIndex);
    if mFolded[mIndex] = mIndex then
    begin
      mNode.NewLines := FoldedLines(FNew, mFolded, mIndex);
    end;
    ANodes.Add(mNode);
  end;
end;

procedure TTreeBuilder.AddRemoved(ANodes: TList<TStructuredNode>);
var
  mFolded: TArray<Integer>;
  mNode: TStructuredNode;
  mIndex: Integer;
begin
  mFolded := Folded(FOld, FPair.Matching.Taken, FAlone);
  for mIndex := 0 to High(FOld) do
  begin
    if FPair.Matching.Taken[mIndex] or FOld[mIndex].IsEmpty or
      (mFolded[mIndex] >= 0) and (mFolded[mIndex] <> mIndex) then
    begin
      Continue;
    end;
    mNode := NodeOfOld(mIndex);
    if mFolded[mIndex] = mIndex then
    begin
      mNode.OldLines := FoldedLines(FOld, mFolded, mIndex);
    end;
    ANodes.Add(mNode);
  end;
end;

function TTreeBuilder.Run: TArray<TStructuredNode>;
var
  mNodes: TList<TStructuredNode>;
begin
  FindMoves;
  mNodes := TList<TStructuredNode>.Create;
  try
    AddNew(mNodes);
    AddRemoved(mNodes);
    Result := mNodes.ToArray;
  finally
    mNodes.Free;
  end;
end;

{ TStructuredTree }

class function TStructuredTree.Compare(const AOldText, ANewText: string;
  const AUnits: TArray<TStructuredUnitText>): TStructuredTreeResult;
var
  mPair: TComparedStands;
  mBuilder: TTreeBuilder;
begin
  Result := Default(TStructuredTreeResult);
  mBuilder := nil;
  mPair := TComparedStands.Create(AOldText, ANewText);
  try
    Result.Parsed := mPair.Parsed;
    if Result.Parsed then
    begin
      mBuilder := TTreeBuilder.Create(mPair, AUnits);
      Result.Nodes := mBuilder.Run;
    end
    else if mPair.Old.Parsed then
    begin
      Result.FailedLine := mPair.New.FailedLine;
    end
    else
    begin
      Result.OldFailed := True;
      Result.FailedLine := mPair.Old.FailedLine;
    end;
  finally
    mBuilder.Free;
    mPair.Free;
  end;
end;

end.
