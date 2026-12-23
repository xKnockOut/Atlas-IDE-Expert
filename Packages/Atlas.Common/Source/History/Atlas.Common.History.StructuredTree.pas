/// <summary>Vergleicht zwei Stände einer Unit nach Klassen und Methoden, mit den Mitgliedern als Einträgen (#2055,
/// „Atlas-Vergleich“).</summary>
/// <remarks>
/// Anders als TStructuredDiff (Teile oberster Ebene, #3954) ist jedes Mitglied ein Eintrag, und Deklaration und Rumpf
/// einer Methode zählen zusammen (TStructuredParts). Zuordnung in zwei Durchgängen (TPartMatching): erst die Typen,
/// dann alles andere unter dem neuen Namen seines Typs; so bleiben die Methoden einer umbenannten Klasse gleich.
///
/// - Geändert: anderer Text oder anderer Ort (Sichtbarkeit, interface statt implementation).
/// - Verschoben: gleicher Text, aber außerhalb der längsten Folge in gleicher Reihenfolge. Verglichen wird unter
///   Seinesgleichen: Deklarationen im Typ, Units in ihrer uses-Klausel, alles auf oberster Ebene untereinander.
/// - Neue und entfernte Typen mit Mitgliedern sind ein Eintrag samt allen Rümpfen.
/// - Geparst wird aus allen Zweigen von $IFDEF; geht das nicht, aus denen, die der Compiler liest.</remarks>
unit Atlas.Common.History.StructuredTree;

interface

uses
  Atlas.Common.History.PartMatching,
  Atlas.Common.History.StructuredDiff,
  Atlas.Common.History.StructuredParts;

type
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
    /// <summary>Ort im neuen Stand, bei entfernten Einträgen im alten.</summary>
    Place: string;
    /// <summary>Alter Ort, wenn er ein anderer war; sonst leer.</summary>
    OldPlace: string;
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
    /// <summary>Zahl der Einträge im Zustand AState.</summary>
    function Count(AState: TStructuredState): Integer;
  end;

  TStructuredTree = class
  public
    /// <summary>Vergleicht AOldText mit ANewText; ein leerer Text ist ein Stand ohne Einträge (neue Unit).</summary>
    class function Compare(const AOldText, ANewText: string): TStructuredTreeResult; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache;

const
  /// <summary>Durchgang über Typen jeder Schachtelungstiefe.</summary>
  cAnyDepth = -1;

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

  /// <summary>Durchgang der Zuordnung.</summary>
  TMatchPass = record
    /// <summary>Typen; sonst alles andere.</summary>
    Types: Boolean;
    /// <summary>Auch nach ähnlichem Rumpf bzw. Inhalt.</summary>
    Bodies: Boolean;
    /// <summary>Nur Typen dieser Schachtelungstiefe, 0 außen; cAnyDepth = alle.</summary>
    Depth: Integer;
    /// <summary>Nimmt APart teil?</summary>
    function Takes(const APart: TStructuredPart): Boolean;
    /// <summary>Durchgang für die Typen der Tiefe ADepth.</summary>
    class function ForTypes(ABodies: Boolean; ADepth: Integer): TMatchPass; static;
    /// <summary>Durchgang für alles außer Typen.</summary>
    class function ForOthers: TMatchPass; static;
  end;

  /// <summary>Ordnet die Teile zweier Stände zu und baut die Einträge.</summary>
  TTreeBuilder = class
  private
    FOld: TArray<TStructuredPart>;
    FNew: TArray<TStructuredPart>;
    /// <summary>Je neuem Teil sein Gegenstück.</summary>
    FMatches: TArray<TPartMatch>;
    /// <summary>Je altem Teil, ob er vergeben ist.</summary>
    FTaken: TArray<Boolean>;
    FMoves: TArray<TPartMove>;
    /// <summary>Alter Typ (OwnerKey) → neuer Typ (OwnerKey), nur bei anderem Namen.</summary>
    FRenamed: TDictionary<string, string>;
    /// <summary>Typ des neuen Stands (OwnerKey) → Anzeigename.</summary>
    FNewOwners: TDictionary<string, string>;
    /// <summary>OwnerKey des alten Stands unter dem neuen Namen seines Typs.</summary>
    function Translated(const AOwnerKey: string): string;
    function MatchPartOf(const APart: TStructuredPart; const AOwnerKey: string): TMatchPart;
    /// <summary>Ordnet zu, was APass nennt.</summary>
    procedure MatchKind(const APass: TMatchPass);
    /// <summary>Ordnet Typen nach Schlüssel und Name zu, bis keine Umbenennung mehr dazukommt.</summary>
    procedure MatchNamedTypes;
    /// <summary>Ordnet die Typen der Tiefe ADepth nach ihrem Inhalt zu und merkt die umbenannten.</summary>
    procedure MatchSimilarTypes(ADepth: Integer);
    procedure MatchTypes;
    /// <summary>Merkt zugeordnete Typen mit anderem Namen in FRenamed.</summary>
    procedure NoteRenamed;
    /// <summary>Teile von AParts, die an APass teilnehmen und noch frei sind; AIndexes: ihre Stellen.</summary>
    function FreeParts(const AParts: TArray<TStructuredPart>; const APass: TMatchPass; AOld: Boolean;
      out AIndexes: TArray<Integer>): TArray<TMatchPart>;
    /// <summary>Typen von AParts ohne Gegenstück (AMatched), die Mitglieder haben, samt allen darin: je Teil der
    /// äußerste solche Typ oder -1. Eine Vorwärtsdeklaration sammelt nichts.</summary>
    class function Folded(const AParts: TArray<TStructuredPart>; const AMatched: TArray<Boolean>): TArray<Integer>;
      static;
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
    function NodeOfNew(AIndex: Integer): TStructuredNode;
    function NodeOfOld(AIndex: Integer): TStructuredNode;
    /// <summary>Setzt Zustand, alten Namen und alten Ort aus dem Gegenstück AOld.</summary>
    procedure Compared(const AOld, ANew: TStructuredPart; const AMatch: TPartMatch; var ANode: TStructuredNode);
  public
    /// <summary>Vergleich der Teile AOld mit ANew.</summary>
    constructor Create(const AOld, ANew: TArray<TStructuredPart>);
    destructor Destroy; override;
    /// <summary>Einträge des Vergleichs.</summary>
    function Run: TArray<TStructuredNode>;
  end;

{ TStructuredTreeResult }

function TStructuredTreeResult.Count(AState: TStructuredState): Integer;
var
  mNode: TStructuredNode;
begin
  Result := 0;
  for mNode in Nodes do
  begin
    if mNode.State = AState then
    begin
      Inc(Result);
    end;
  end;
end;

/// <summary>Hat der Teil nichts zu zeigen (ein Rest ohne lose Zeilen)?</summary>
function IsEmpty(const APart: TStructuredPart): Boolean;
begin
  Result := Length(APart.Pieces) = 0;
end;

/// <summary>Nimmt der Teil am Durchgang für Typen (ATypes) bzw. für alles andere teil?</summary>
function Matchable(const APart: TStructuredPart; ATypes: Boolean): Boolean;
begin
  Result := ((APart.Kind = TStructuredPartKind.TypeDecl) = ATypes) and not IsEmpty(APart);
end;

/// <summary>Schachtelungstiefe des Typs APart, 0 außen.</summary>
function DepthOf(const APart: TStructuredPart): Integer;
begin
  Result := APart.OwnerKey.CountChar('.');
end;

{ TMatchPass }

function TMatchPass.Takes(const APart: TStructuredPart): Boolean;
begin
  Result := Matchable(APart, Types) and ((Depth = cAnyDepth) or (DepthOf(APart) = Depth));
end;

class function TMatchPass.ForTypes(ABodies: Boolean; ADepth: Integer): TMatchPass;
begin
  Result.Types := True;
  Result.Bodies := ABodies;
  Result.Depth := ADepth;
end;

class function TMatchPass.ForOthers: TMatchPass;
begin
  Result.Types := False;
  Result.Bodies := True;
  Result.Depth := cAnyDepth;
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

constructor TTreeBuilder.Create(const AOld, ANew: TArray<TStructuredPart>);
var
  mIndex: Integer;
begin
  inherited Create;
  FOld := AOld;
  FNew := ANew;
  SetLength(FTaken, Length(AOld));
  SetLength(FMoves, Length(ANew));
  SetLength(FMatches, Length(ANew));
  for mIndex := 0 to High(FMatches) do
  begin
    FMatches[mIndex].Old := -1;
  end;
  FRenamed := TDictionary<string, string>.Create;
  FNewOwners := TDictionary<string, string>.Create;
  for mIndex := 0 to High(ANew) do
  begin
    FNewOwners.AddOrSetValue(ANew[mIndex].OwnerKey, ANew[mIndex].Owner);
  end;
end;

destructor TTreeBuilder.Destroy;
begin
  FNewOwners.Free;
  FRenamed.Free;
  inherited;
end;

function TTreeBuilder.Translated(const AOwnerKey: string): string;
var
  mPrefix, mNew: string;
  mDot: Integer;
begin
  // Der längste umbenannte Anfang zählt: TOut.TIn steht unter TNeu.TIn, wenn nur TOut umbenannt ist.
  mPrefix := AOwnerKey;
  while mPrefix <> '' do
  begin
    if FRenamed.TryGetValue(mPrefix, mNew) then
    begin
      Exit(mNew + AOwnerKey.Substring(Length(mPrefix)));
    end;
    mDot := mPrefix.LastIndexOf('.');
    if mDot < 0 then
    begin
      Break;
    end;
    mPrefix := mPrefix.Substring(0, mDot);
  end;
  Result := AOwnerKey;
end;

function TTreeBuilder.MatchPartOf(const APart: TStructuredPart; const AOwnerKey: string): TMatchPart;
var
  mScope: string;
begin
  Result := Default(TMatchPart);
  Result.Key := APart.KeyIn(AOwnerKey);
  Result.Group := Ord(APart.Kind);
  Result.Body := APart.Content;
  Result.ShortName := APart.ShortName;
  if APart.ShortName <> '' then
  begin
    mScope := AOwnerKey;
    if APart.Kind = TStructuredPartKind.TypeDecl then
    begin
      // Der eigene Name steht bei Typen schon im Schlüssel; hier zählt der Typ darum.
      mScope := AOwnerKey.Substring(0, AOwnerKey.LastIndexOf('.') + 1);
    end;
    Result.Name := Format('%d|%s|%s', [Ord(APart.Kind), mScope, APart.ShortName]);
  end;
end;

function TTreeBuilder.FreeParts(const AParts: TArray<TStructuredPart>; const APass: TMatchPass; AOld: Boolean;
  out AIndexes: TArray<Integer>): TArray<TMatchPart>;
var
  mIndex, mCount: Integer;
  mOwnerKey: string;
  mTaken: Boolean;
begin
  Result := nil;
  AIndexes := nil;
  SetLength(Result, Length(AParts));
  SetLength(AIndexes, Length(AParts));
  mCount := 0;
  for mIndex := 0 to High(AParts) do
  begin
    mOwnerKey := AParts[mIndex].OwnerKey;
    if AOld then
    begin
      mOwnerKey := Translated(mOwnerKey);
      mTaken := FTaken[mIndex];
    end
    else
    begin
      mTaken := FMatches[mIndex].Old >= 0;
    end;
    if not mTaken and APass.Takes(AParts[mIndex]) then
    begin
      Result[mCount] := MatchPartOf(AParts[mIndex], mOwnerKey);
      AIndexes[mCount] := mIndex;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
  SetLength(AIndexes, mCount);
end;

procedure TTreeBuilder.MatchKind(const APass: TMatchPass);
var
  mOldParts, mNewParts: TArray<TMatchPart>;
  mOldIndexes, mNewIndexes: TArray<Integer>;
  mFound: TArray<TPartMatch>;
  mIndex: Integer;
begin
  mOldParts := FreeParts(FOld, APass, True, mOldIndexes);
  mNewParts := FreeParts(FNew, APass, False, mNewIndexes);
  mFound := TPartMatching.Match(mOldParts, mNewParts, APass.Bodies);
  for mIndex := 0 to High(mFound) do
  begin
    if mFound[mIndex].Old >= 0 then
    begin
      FMatches[mNewIndexes[mIndex]].Old := mOldIndexes[mFound[mIndex].Old];
      FMatches[mNewIndexes[mIndex]].Similarity := mFound[mIndex].Similarity;
      FTaken[mOldIndexes[mFound[mIndex].Old]] := True;
    end;
  end;
end;

procedure TTreeBuilder.NoteRenamed;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FNew) do
  begin
    if (FMatches[mIndex].Old >= 0) and (FOld[FMatches[mIndex].Old].OwnerKey <> FNew[mIndex].OwnerKey) then
    begin
      FRenamed.AddOrSetValue(FOld[FMatches[mIndex].Old].OwnerKey, FNew[mIndex].OwnerKey);
    end;
  end;
end;

procedure TTreeBuilder.MatchNamedTypes;
var
  mBefore: Integer;
begin
  // Jeder umbenannte Typ gibt den Typen darin neue Namen: wiederholen, bis keiner mehr dazukommt.
  repeat
    mBefore := FRenamed.Count;
    MatchKind(TMatchPass.ForTypes(False, cAnyDepth));
    NoteRenamed;
  until FRenamed.Count = mBefore;
end;

procedure TTreeBuilder.MatchSimilarTypes(ADepth: Integer);
begin
  MatchKind(TMatchPass.ForTypes(True, ADepth));
  NoteRenamed;
  MatchNamedTypes;
end;

procedure TTreeBuilder.MatchTypes;
var
  mPart: TStructuredPart;
  mDepth, mDeepest: Integer;
begin
  mDeepest := 0;
  for mPart in FNew do
  begin
    if mPart.Kind = TStructuredPartKind.TypeDecl then
    begin
      mDeepest := Max(mDeepest, DepthOf(mPart));
    end;
  end;
  MatchNamedTypes;
  // Von außen nach innen: Erst der neue Name des äußeren Typs sagt, wie die inneren heißen. Verglichen nach Inhalt
  // tauschten gleich gebaute ihre Gegenstücke.
  for mDepth := 0 to mDeepest do
  begin
    MatchSimilarTypes(mDepth);
  end;
  MatchSimilarTypes(cAnyDepth);
end;

class function TTreeBuilder.Folded(const AParts: TArray<TStructuredPart>;
  const AMatched: TArray<Boolean>): TArray<Integer>;
var
  mTypes: TDictionary<string, Integer>;
  mIndex, mType: Integer;
  mOwner: string;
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
      while mOwner <> '' do
      begin
        if mTypes.TryGetValue(mOwner, mType) and (mType >= 0) and not AMatched[mIndex] then
        begin
          Result[mIndex] := mType;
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
  if FMatches[APart].Old >= 0 then
  begin
    mOld := FOld[FMatches[APart].Old];
    if (RowOf(mOld, Translated(mOld.OwnerKey), ABody) = mRow) and mOld.FindPiece(ABody, mPiece) then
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
  if Translated(AOld.OwnerKey) <> ANew.OwnerKey then
  begin
    // Der Typ davor ist ein anderer, nicht nur umbenannt; eine freie Routine hat keinen.
    ANode.OldName := AOld.Name;
    if AOld.Owner <> '' then
    begin
      ANode.OldName := AOld.Owner + '.' + AOld.Name;
    end;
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

function TTreeBuilder.NodeOfNew(AIndex: Integer): TStructuredNode;
var
  mOld: Integer;
begin
  Result := Default(TStructuredNode);
  Result.Kind := FNew[AIndex].Kind;
  Result.Owner := FNew[AIndex].Owner;
  Result.Name := FNew[AIndex].Name;
  Result.Place := FNew[AIndex].Place;
  Result.Move := FMoves[AIndex];
  Result.NewLines := LinesOf(FNew[AIndex]);
  mOld := FMatches[AIndex].Old;
  if mOld < 0 then
  begin
    Result.State := TStructuredState.Added;
    Exit;
  end;
  Result.OldLines := LinesOf(FOld[mOld]);
  Compared(FOld[mOld], FNew[AIndex], FMatches[AIndex], Result);
end;

function TTreeBuilder.NodeOfOld(AIndex: Integer): TStructuredNode;
begin
  Result := Default(TStructuredNode);
  Result.State := TStructuredState.Removed;
  Result.Kind := FOld[AIndex].Kind;
  Result.Name := FOld[AIndex].Name;
  Result.Place := FOld[AIndex].Place;
  Result.OldLines := LinesOf(FOld[AIndex]);
  // Ein entferntes Mitglied steht unter dem neuen Namen seines Typs.
  if not FNewOwners.TryGetValue(Translated(FOld[AIndex].OwnerKey), Result.Owner) then
  begin
    Result.Owner := FOld[AIndex].Owner;
  end;
end;

function TTreeBuilder.Run: TArray<TStructuredNode>;
var
  mMatched: TArray<Boolean>;
  mFolded: TArray<Integer>;
  mNodes: TList<TStructuredNode>;
  mNode: TStructuredNode;
  mIndex: Integer;
begin
  MatchTypes;
  MatchKind(TMatchPass.ForOthers);
  FindMoves;
  SetLength(mMatched, Length(FNew));
  for mIndex := 0 to High(FNew) do
  begin
    mMatched[mIndex] := FMatches[mIndex].Old >= 0;
  end;
  mNodes := TList<TStructuredNode>.Create;
  try
    mFolded := Folded(FNew, mMatched);
    for mIndex := 0 to High(FNew) do
    begin
      if IsEmpty(FNew[mIndex]) or (mFolded[mIndex] >= 0) and (mFolded[mIndex] <> mIndex) then
      begin
        Continue;
      end;
      mNode := NodeOfNew(mIndex);
      if mFolded[mIndex] = mIndex then
      begin
        mNode.NewLines := FoldedLines(FNew, mFolded, mIndex);
      end;
      mNodes.Add(mNode);
    end;
    mFolded := Folded(FOld, FTaken);
    for mIndex := 0 to High(FOld) do
    begin
      if FTaken[mIndex] or IsEmpty(FOld[mIndex]) or (mFolded[mIndex] >= 0) and (mFolded[mIndex] <> mIndex) then
      begin
        Continue;
      end;
      mNode := NodeOfOld(mIndex);
      if mFolded[mIndex] = mIndex then
      begin
        mNode.OldLines := FoldedLines(FOld, mFolded, mIndex);
      end;
      mNodes.Add(mNode);
    end;
    Result := mNodes.ToArray;
  finally
    mNodes.Free;
  end;
end;

{ TStructuredTree }

/// <summary>Zerlegt AText, gelesen aus allen bzw. nur aus den aktiven Zweigen (AActive); False mit der Zeile des
/// Fehlers, wenn er sich so nicht lesen lässt.</summary>
function Decompose(const AText: string; AActive: Boolean; out AParts: TArray<TStructuredPart>;
  out AFailedLine: Integer): Boolean;
var
  mTree: TSyntaxTree;
begin
  AParts := nil;
  AFailedLine := 0;
  Result := Trim(AText) = '';
  if Result then
  begin
    Exit;
  end;
  if AActive then
  begin
    mTree := TSyntaxTreeCache.ParseFile('', AText);
  end
  else
  begin
    mTree := TSyntaxTreeCache.Parse(AText);
  end;
  try
    Result := Length(mTree.Diagnostics) = 0;
    if Result then
    begin
      AParts := TStructuredParts.Collect(mTree, AText);
    end
    else
    begin
      AFailedLine := mTree.Diagnostics[0].StartPos.Line;
    end;
  finally
    mTree.Free;
  end;
end;

class function TStructuredTree.Compare(const AOldText, ANewText: string): TStructuredTreeResult;
var
  mOld, mNew: TArray<TStructuredPart>;
  mBuilder: TTreeBuilder;
  mActive: Boolean;
begin
  Result := Default(TStructuredTreeResult);
  for mActive := False to True do
  begin
    // Beide Seiten aus denselben Zweigen: Sonst fehlte auf einer, was nur im inaktiven Zweig steht.
    if not Result.Parsed then
    begin
      Result.OldFailed := not Decompose(AOldText, mActive, mOld, Result.FailedLine);
      Result.Parsed := not Result.OldFailed and Decompose(ANewText, mActive, mNew, Result.FailedLine);
    end;
  end;
  if not Result.Parsed then
  begin
    Exit;
  end;
  mBuilder := TTreeBuilder.Create(mOld, mNew);
  try
    Result.Nodes := mBuilder.Run;
  finally
    mBuilder.Free;
  end;
end;

end.
