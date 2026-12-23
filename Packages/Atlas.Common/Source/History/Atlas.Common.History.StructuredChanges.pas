/// <summary>Flache Liste der Änderungen für „Atlas (Struktur)“ (#3954), abgeleitet aus den Einträgen von
/// TStructuredTree.</summary>
/// <remarks>
/// Der Vergleich selbst steckt in TStructuredTree; hier wird nur zusammengefasst und gezählt, damit die Liste nie etwas
/// anderes sagt als der Baum im „Atlas-Vergleich“:
///
/// - Unveränderte Einträge erscheinen nicht, sondern nur als Zahl (Unchanged).
/// - Geändert, neu, entfernt und umbenannt mit hinzugekommenen und entfallenen Zeilen; Relocated sagt, ob ein
///   geänderter oder umbenannter Eintrag zugleich verschoben ist, Place und OldPlace, ob er an einem anderen Ort steht.
/// - Nur umbenannt: Alle Einträge, an denen nur derselbe Bezeichner anders heißt (Feld FTimeout → FTimeoutMs), stehen
///   in einer Zeile; Places zählt die Stellen über alle.
/// - Verschoben: innerhalb der Datei umsortiert (Moved) oder in eine andere Unit desselben Commits (MovedToUnit).
/// - Der Name nennt Typ und Parametertypen (TKasse.Buchen(Integer)). Der Eintrag für das, was zu keinem Teil gehört
///   (Direktiven, Kopfkommentar, Name der Unit), hat Part Rest und keinen Namen.
/// - Lässt sich ein Stand nicht parsen, ist Parsed False und Changes leer: Zeilenvergleich wie bisher.</remarks>
unit Atlas.Common.History.StructuredChanges;

interface

uses
  Atlas.Common.History.StructuredParts,
  Atlas.Common.History.StructuredTargets,
  Atlas.Common.History.StructuredTree;

type
{$SCOPEDENUMS ON}
  /// <summary>Art einer Zeile.</summary>
  TStructuredChangeKind = (Changed, Added, Removed, Moved, MovedToUnit, Renamed, IdentifierRenamed);
{$SCOPEDENUMS OFF}

  /// <summary>Eine Zeile der Liste.</summary>
  TStructuredChange = record
    Kind: TStructuredChangeKind;
    /// <summary>Art des Eintrags; bei IdentifierRenamed die des ersten.</summary>
    Part: TStructuredPartKind;
    /// <summary>Name mit Typ und Parametertypen; bei IdentifierRenamed der alte Bezeichner.</summary>
    Name: string;
    /// <summary>Bei Renamed und bei anderen Parametern der alte Name, bei IdentifierRenamed der alte Bezeichner; sonst
    /// leer.</summary>
    OldName: string;
    /// <summary>Bei IdentifierRenamed der neue Bezeichner.</summary>
    NewName: string;
    AddedLines: Integer;
    RemovedLines: Integer;
    /// <summary>Bei Changed und Renamed: zugleich in der Datei verschoben.</summary>
    Relocated: Boolean;
    /// <summary>Neuer und alter Ort (Sichtbarkeit, interface, implementation), wenn er sich geändert hat; sonst leer.
    /// </summary>
    Place: string;
    OldPlace: string;
    /// <summary>Bei MovedToUnit das Ziel, sonst leer.</summary>
    Target: TStructuredTarget;
    /// <summary>Bei IdentifierRenamed die Zahl der Stellen.</summary>
    Places: Integer;
    /// <summary>Zeilenblöcke in beiden Ständen; leer, wo es den Eintrag nicht gibt, und bei
    /// IdentifierRenamed.</summary>
    OldLines: TArray<TStructuredLines>;
    NewLines: TArray<TStructuredLines>;
    /// <summary>Block, an dem man den Eintrag liest: bei einer Routine der Rumpf, beim Rest der erste geänderte, sonst
    /// der erste; -1 ohne.</summary>
    OldMain: Integer;
    NewMain: Integer;
  end;

  /// <summary>Die Liste.</summary>
  TStructuredChanges = record
    /// <summary>Beide Stände ließen sich parsen; sonst ist Changes leer.</summary>
    Parsed: Boolean;
    /// <summary>Geänderte Einträge in der Reihenfolge des Baums.</summary>
    Changes: TArray<TStructuredChange>;
    /// <summary>Zahl der unveränderten Einträge (ausgeblendet).</summary>
    Unchanged: Integer;
  end;

  /// <summary>Baut die Liste.</summary>
  TStructuredChangeList = class
  public
    /// <summary>Liste für den Vergleich von AOldText mit ANewText; ACommitUnits: andere Units desselben
    /// Commits (leer, wenn der Vergleich keinen Stand der Versionsverwaltung betrifft).</summary>
    class function Build(const AOldText, ANewText: string;
      const ACommitUnits: TArray<TStructuredUnitText>): TStructuredChanges; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.History.PartMatching,
  Atlas.Common.History.StructuredRenames,
  Atlas.Text.Diff,
  Atlas.Text.Lines;

type
  /// <summary>Baut die Zeilen aus den Einträgen des Baums.</summary>
  TChangeBuilder = class
  private
    /// <summary>Zeilen beider Stände ohne Leerzeichen am Ende.</summary>
    FOldText: TArray<string>;
    FNewText: TArray<string>;
    FNodes: TArray<TStructuredNode>;
    FChanges: TList<TStructuredChange>;
    FUnchanged: Integer;
    /// <summary>Je Umbenennung (TIdentifierRename.Key) die Stelle ihrer Zeile.</summary>
    FRenameRows: TDictionary<string, Integer>;
    /// <summary>Zeilen von AText ohne Leerzeichen am Ende.</summary>
    class function Lines(const AText: string): TArray<string>; static;
    /// <summary>Die Zeilen ABlocks aus ALines hintereinander.</summary>
    class function Slice(const ALines: TArray<string>; const ABlocks: TArray<TStructuredLines>): TArray<string>;
      static;
    /// <summary>Block in ABlocks, in dem die Zeile ALine von Slice liegt; der letzte, wenn sie dahinter
    /// liegt.</summary>
    class function BlockAt(const ABlocks: TArray<TStructuredLines>; ALine: Integer): Integer; static;
    /// <summary>Block, an dem man einen Eintrag der Art APart liest, ohne Blick auf die Änderung; -1 ohne.</summary>
    class function MainOf(APart: TStructuredPartKind; const ABlocks: TArray<TStructuredLines>): Integer; static;
    /// <summary>Zeile der Art AKind zu ANode.</summary>
    procedure Add(AKind: TStructuredChangeKind; const ANode: TStructuredNode);
    /// <summary>Zählt die Zeilen von AChange und setzt den Block, an dem man ihn liest.</summary>
    procedure CountLines(var AChange: TStructuredChange);
    /// <summary>Zählt die Umbenennungen von ANode zu ihren Zeilen und legt fehlende an.</summary>
    procedure AddRenames(const ANode: TStructuredNode);
    /// <summary>Zählt die Stelle vor dem Namen eines Rumpfs mit, wenn sein Typ nur umbenannt ist.</summary>
    procedure AddOwnerPlace(const ANode: TStructuredNode);
    /// <summary>Zeile zu ANode oder, wenn er unverändert ist, seine Zählung.</summary>
    procedure AddNode(const ANode: TStructuredNode);
  public
    /// <summary>Zeilen zu den Einträgen ANodes des Vergleichs von AOldText mit ANewText.</summary>
    constructor Create(const AOldText, ANewText: string; const ANodes: TArray<TStructuredNode>);
    destructor Destroy; override;
    /// <summary>Die Liste.</summary>
    function Run: TStructuredChanges;
  end;

const
  /// <summary>Zeile je Zustand; Same hat keine.</summary>
  cKinds: array[TStructuredState] of TStructuredChangeKind = (TStructuredChangeKind.Changed,
    TStructuredChangeKind.Moved, TStructuredChangeKind.Changed, TStructuredChangeKind.Added,
    TStructuredChangeKind.Removed, TStructuredChangeKind.Renamed);

{ TChangeBuilder }

constructor TChangeBuilder.Create(const AOldText, ANewText: string; const ANodes: TArray<TStructuredNode>);
begin
  inherited Create;
  FOldText := Lines(AOldText);
  FNewText := Lines(ANewText);
  FNodes := ANodes;
  FChanges := TList<TStructuredChange>.Create;
  FRenameRows := TDictionary<string, Integer>.Create;
end;

destructor TChangeBuilder.Destroy;
begin
  FRenameRows.Free;
  FChanges.Free;
  inherited Destroy;
end;

class function TChangeBuilder.Lines(const AText: string): TArray<string>;
var
  mIndex: Integer;
begin
  Result := TTextLines.SplitLines(AText);
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := Result[mIndex].TrimRight;
  end;
end;

class function TChangeBuilder.Slice(const ALines: TArray<string>;
  const ABlocks: TArray<TStructuredLines>): TArray<string>;
var
  mFound: TList<string>;
  mBlock: TStructuredLines;
  mLine: Integer;
begin
  mFound := TList<string>.Create;
  try
    for mBlock in ABlocks do
    begin
      for mLine := mBlock.First to mBlock.Last do
      begin
        mFound.Add(TTextLines.LineAt(ALines, mLine));
      end;
    end;
    Result := mFound.ToArray;
  finally
    mFound.Free;
  end;
end;

class function TChangeBuilder.BlockAt(const ABlocks: TArray<TStructuredLines>; ALine: Integer): Integer;
var
  mLine: Integer;
begin
  Result := 0;
  mLine := ALine;
  while (Result < High(ABlocks)) and (mLine > ABlocks[Result].Last - ABlocks[Result].First) do
  begin
    Dec(mLine, ABlocks[Result].Last - ABlocks[Result].First + 1);
    Inc(Result);
  end;
  if ABlocks = nil then
  begin
    Result := -1;
  end;
end;

class function TChangeBuilder.MainOf(APart: TStructuredPartKind; const ABlocks: TArray<TStructuredLines>): Integer;
begin
  Result := High(ABlocks);
  if (APart <> TStructuredPartKind.Routine) and (Result > 0) then
  begin
    Result := 0;
  end;
end;

procedure TChangeBuilder.CountLines(var AChange: TStructuredChange);
var
  mHunk: TTextLineHunk;
  mFirst: Boolean;
begin
  AChange.OldMain := MainOf(AChange.Part, AChange.OldLines);
  AChange.NewMain := MainOf(AChange.Part, AChange.NewLines);
  mFirst := AChange.Part = TStructuredPartKind.Rest;
  for mHunk in TTextDiff.Hunks(Slice(FOldText, AChange.OldLines), Slice(FNewText, AChange.NewLines)) do
  begin
    Inc(AChange.AddedLines, mHunk.NewCount);
    Inc(AChange.RemovedLines, mHunk.OldCount);
    if mFirst then
    begin
      AChange.OldMain := BlockAt(AChange.OldLines, mHunk.OldStart);
      AChange.NewMain := BlockAt(AChange.NewLines, mHunk.NewStart);
      mFirst := False;
    end;
  end;
end;

procedure TChangeBuilder.Add(AKind: TStructuredChangeKind; const ANode: TStructuredNode);
var
  mChange: TStructuredChange;
begin
  mChange := Default(TStructuredChange);
  mChange.Kind := AKind;
  mChange.Part := ANode.Kind;
  mChange.Name := ANode.FullName;
  mChange.Target := ANode.Target;
  mChange.OldLines := ANode.OldLines;
  mChange.NewLines := ANode.NewLines;
  if AKind in [TStructuredChangeKind.Changed, TStructuredChangeKind.Renamed] then
  begin
    mChange.Relocated := ANode.Move <> TPartMove.Stayed;
    if ANode.OldFullName <> ANode.FullName then
    begin
      mChange.OldName := ANode.OldFullName;
    end;
    if ANode.OldPlace <> '' then
    begin
      mChange.Place := ANode.Place;
      mChange.OldPlace := ANode.OldPlace;
    end;
  end;
  CountLines(mChange);
  FChanges.Add(mChange);
end;

procedure TChangeBuilder.AddRenames(const ANode: TStructuredNode);
var
  mRename: TIdentifierRename;
  mChange: TStructuredChange;
  mRow: Integer;
begin
  for mRename in ANode.Renames do
  begin
    if not FRenameRows.TryGetValue(mRename.Key, mRow) then
    begin
      mChange := Default(TStructuredChange);
      mChange.Kind := TStructuredChangeKind.IdentifierRenamed;
      mChange.Part := ANode.Kind;
      mChange.Name := mRename.OldName;
      mChange.OldName := mRename.OldName;
      mChange.NewName := mRename.NewName;
      mChange.OldMain := -1;
      mChange.NewMain := -1;
      mRow := FChanges.Add(mChange);
      FRenameRows.Add(mRename.Key, mRow);
    end;
    mChange := FChanges[mRow];
    Inc(mChange.Places, mRename.Places);
    FChanges[mRow] := mChange;
  end;
end;

procedure TChangeBuilder.AddOwnerPlace(const ANode: TStructuredNode);
var
  mChange: TStructuredChange;
  mRow: Integer;
begin
  if (ANode.OwnerRename.Places > 0) and FRenameRows.TryGetValue(ANode.OwnerRename.Key, mRow) then
  begin
    mChange := FChanges[mRow];
    Inc(mChange.Places, ANode.OwnerRename.Places);
    FChanges[mRow] := mChange;
  end;
end;

procedure TChangeBuilder.AddNode(const ANode: TStructuredNode);
begin
  if ANode.State = TStructuredState.Same then
  begin
    Inc(FUnchanged);
  end
  else if ANode.Renames <> nil then
  begin
    AddRenames(ANode);
  end
  else if ANode.Target.FileName <> '' then
  begin
    Add(TStructuredChangeKind.MovedToUnit, ANode);
  end
  else
  begin
    Add(cKinds[ANode.State], ANode);
  end;
end;

function TChangeBuilder.Run: TStructuredChanges;
var
  mNode: TStructuredNode;
begin
  for mNode in FNodes do
  begin
    AddNode(mNode);
  end;
  // Erst danach: Der umbenannte Typ kann hinter den Rümpfen stehen.
  for mNode in FNodes do
  begin
    AddOwnerPlace(mNode);
  end;
  Result.Parsed := True;
  Result.Changes := FChanges.ToArray;
  Result.Unchanged := FUnchanged;
end;

{ TStructuredChangeList }

class function TStructuredChangeList.Build(const AOldText, ANewText: string;
  const ACommitUnits: TArray<TStructuredUnitText>): TStructuredChanges;
var
  mTree: TStructuredTreeResult;
  mBuilder: TChangeBuilder;
begin
  Result := Default(TStructuredChanges);
  mTree := TStructuredTree.Compare(AOldText, ANewText, ACommitUnits);
  if not mTree.Parsed then
  begin
    Exit;
  end;
  mBuilder := TChangeBuilder.Create(AOldText, ANewText, mTree.Nodes);
  try
    Result := mBuilder.Run;
  finally
    mBuilder.Free;
  end;
end;

end.
