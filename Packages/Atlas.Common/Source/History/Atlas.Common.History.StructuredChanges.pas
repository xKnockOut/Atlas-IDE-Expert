/// <summary>Zeilen des Strukturvergleichs im Reiter „Verlauf“ (#3954) aus den Einträgen von TStructuredDiff.</summary>
/// <remarks>
/// Zeilen des Strukturvergleichs im Reiter „Verlauf“ (#3954) auf Grundlage von TStructuredDiff (#2055).
/// Aus den Einträgen des Vergleichs zweier Stände einer Unit wird die Liste, die der Betrachter oben zeigt:
///
/// - Unveränderte Teile erscheinen nicht, sondern nur als Zahl (Unchanged).
/// - Geändert, neu, entfernt und umbenannt (fast gleicher Rumpf) mit hinzugekommenen und entfallenen Zeilen.
/// - Nur umbenannt: Unterscheiden sich geänderte oder umbenannte Teile nur darin, dass ein Bezeichner durchweg
///   durch einen anderen ersetzt ist (Feld FTimeout → FTimeoutMs), fasst eine Zeile sie zusammen; Places zählt
///   die Stellen über alle Teile. Das gilt nur, wenn seine Deklaration mit umbenannt ist: Wer an einer Stelle
///   ALeft durch ARight oder True durch False ersetzt, hat den Teil geändert.
/// - Verschoben: innerhalb der Datei umsortiert (TargetUnit leer) oder in eine andere Unit desselben Commits.
///   Ein entfernter Teil gilt als verschoben, wenn eine der übergebenen Units ihn im selben Commit neu bekommen
///   hat: gleicher Name samt Klasse, sonst gleicher Name ohne Klasse oder fast gleicher Rumpf, das ähnlichste Paar
///   zuerst (TPartMatching). Derselbe Name ohne Klasse reicht bei anderem Rumpf nicht: Create gibt es überall. Ohne
///   diese Units bleibt er „entfernt“.
/// - Lässt sich ein Stand nicht parsen, ist Parsed False und Changes leer: Zeilenvergleich wie bisher.</remarks>
unit Atlas.Common.History.StructuredChanges;

interface

uses
  Atlas.Common.History.StructuredDiff;

type
{$SCOPEDENUMS ON}
  /// <summary>Art einer Zeile.</summary>
  TStructuredChangeKind = (Changed, Added, Removed, Moved, MovedToUnit, Renamed, IdentifierRenamed);
{$SCOPEDENUMS OFF}

  /// <summary>Eine andere Unit, die im selben Commit geändert wurde.</summary>
  TStructuredUnitText = record
    FileName: string;
    /// <summary>Stand vor dem Commit; leer, wenn die Unit neu ist.</summary>
    OldText: string;
    NewText: string;
  end;

  /// <summary>Eine Zeile der Liste im Reiter „Verlauf“.</summary>
  TStructuredChange = record
    Kind: TStructuredChangeKind;
    /// <summary>Name des Teils; bei IdentifierRenamed der alte Bezeichner.</summary>
    Name: string;
    /// <summary>Eintrag in TStructuredChanges.Diff.Entries (für den Zeilenunterschied darunter); -1 bei
    /// IdentifierRenamed.</summary>
    EntryIndex: Integer;
    AddedLines: Integer;
    RemovedLines: Integer;
    /// <summary>Bei MovedToUnit die Ziel-Unit (FileName), sonst leer.</summary>
    TargetUnit: string;
    /// <summary>Bei MovedToUnit der Name in der Ziel-Unit.</summary>
    TargetName: string;
    /// <summary>Bei MovedToUnit die erste Zeile dort, ab 0.</summary>
    TargetLine: Integer;
    /// <summary>Bei MovedToUnit: Der Rumpf hat sich beim Verschieben geändert.</summary>
    BodyChanged: Boolean;
    /// <summary>Bei IdentifierRenamed alter und neuer Bezeichner und die Zahl der Stellen.</summary>
    OldIdentifier: string;
    NewIdentifier: string;
    Places: Integer;
  end;

  /// <summary>Die Liste und ihre Grundlage.</summary>
  TStructuredChanges = record
    /// <summary>Beide Stände ließen sich parsen; sonst sind Changes und Diff.Entries leer.</summary>
    Parsed: Boolean;
    Diff: TStructuredDiffResult;
    /// <summary>Geänderte Teile in der Reihenfolge der Einträge von Diff.</summary>
    Changes: TArray<TStructuredChange>;
    /// <summary>Zahl der unveränderten Teile (ausgeblendet).</summary>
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
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.History.ComparedParts,
  Atlas.Common.History.PartMatching,
  Atlas.Common.History.StructuredParts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.DeclarationParts,
  Atlas.Common.Pascal.Lexer,
  Atlas.Text.Diff,
  Atlas.Text.Names;

type
  /// <summary>Teil einer anderen Unit, der im selben Commit neu hinzukam.</summary>
  TArrivedPart = record
    FileName: string;
    Entry: TStructuredEntry;
  end;

  /// <summary>Code eines Teils ohne Kommentare und die Kommentare für sich.</summary>
  TCodeText = record
    /// <summary>Token ohne Kommentare.</summary>
    Tokens: TArray<TPascalToken>;
    /// <summary>Kommentare, je einer eine Zeile, ohne Leerzeichen am Zeilenende.</summary>
    Comments: string;
  end;

  /// <summary>Durchweg ersetzter Bezeichner in einem Eintrag.</summary>
  TIdentifierRename = record
    /// <summary>Bezeichner im alten Stand.</summary>
    OldName: string;
    /// <summary>Bezeichner im neuen Stand.</summary>
    NewName: string;
    /// <summary>Zahl der Stellen; 0 = der Eintrag ist mehr als eine Umbenennung.</summary>
    Places: Integer;
    /// <summary>Schlüssel „alt&gt;neu“ in Kleinschreibung.</summary>
    function Key: string;
  end;

  /// <summary>Baut die Zeilen aus den Einträgen des Vergleichs.</summary>
  TChangeBuilder = class
  private
    FResult: TStructuredChanges;
    FArrived: TArray<TArrivedPart>;
    /// <summary>Je Eintrag seine Stelle in FArrived; -1, wenn er nirgends angekommen ist.</summary>
    FArrivedOf: TArray<Integer>;
    /// <summary>Je Eintrag, durch welche Umbenennung allein er sich unterscheidet.</summary>
    FRenames: TArray<TIdentifierRename>;
    /// <summary>Umbenennungen, deren Deklaration außerhalb der Routinen liegt: Sie gelten in allen Teilen.</summary>
    FSharedRenames: TDictionary<string, Boolean>;
    /// <summary>Je Paar „alt&gt;neu“ (Kleinschreibung) der Index der Zeile IdentifierRenamed.</summary>
    FRenameRows: TDictionary<string, Integer>;
    class function Lines(const AText: string): TArray<string>; static;
    /// <summary>Code und Kommentare von AText.</summary>
    class function CodeOf(const AText: string): TCodeText; static;
    /// <summary>Umbenennung, durch die allein sich die beiden Seiten von AEntry unterscheiden.</summary>
    class function IdentifierRename(const AEntry: TStructuredEntry): TIdentifierRename; static;
    /// <summary>Ist ARename eine Umbenennung unter den deklarierten Namen AOld und ANew: Der alte Name ist weg, der
    /// neue dazugekommen?</summary>
    class function Declares(const ARename: TIdentifierRename; const AOld, ANew: TArray<string>): Boolean; static;
    /// <summary>Bestimmt FRenames und FSharedRenames.</summary>
    procedure FindRenames;
    /// <summary>Teile, die in ACommitUnits neu sind.</summary>
    class function ArrivedParts(const ACommitUnits: TArray<TStructuredUnitText>): TArray<TArrivedPart>; static;
    /// <summary>Teil für die Zuordnung zwischen Units; ASide ist seine vorhandene Seite in AEntry.</summary>
    class function MatchPartOf(const AEntry: TStructuredEntry; const ASide: TStructuredSide): TMatchPart; static;
    /// <summary>Ordnet die entfernten Teile den Teilen zu, die in ACommitUnits neu sind.</summary>
    procedure MatchArrived(const ACommitUnits: TArray<TStructuredUnitText>);
    function AddChange(AKind: TStructuredChangeKind; AEntryIndex: Integer): Integer;
    procedure AddLineCounts(var AChange: TStructuredChange; const AEntry: TStructuredEntry);
    function TryAddRename(AEntryIndex: Integer): Boolean;
    procedure AddRemoved(AEntryIndex: Integer);
    procedure AddEntry(AEntryIndex: Integer);
  public
    constructor Create;
    destructor Destroy; override;
    function Run(const AOldText, ANewText: string;
      const ACommitUnits: TArray<TStructuredUnitText>): TStructuredChanges;
  end;

const
  /// <summary>So ähnlich müssen Teile mit demselben Kurznamen in zwei Units mindestens sein.</summary>
  cSameNameSimilarity = 0.5;
  /// <summary>Namen, die fast jede Klasse hat: Hier entscheidet nur der Rumpf.</summary>
  cCommonNames: array[0..1] of string = ('create', 'destroy');

{ TIdentifierRename }

function TIdentifierRename.Key: string;
begin
  Result := OldName.ToLower + '>' + NewName.ToLower;
end;

{ TChangeBuilder }

constructor TChangeBuilder.Create;
begin
  inherited Create;
  FRenameRows := TDictionary<string, Integer>.Create;
  FSharedRenames := TDictionary<string, Boolean>.Create;
end;

destructor TChangeBuilder.Destroy;
begin
  FSharedRenames.Free;
  FRenameRows.Free;
  inherited Destroy;
end;

class function TChangeBuilder.Lines(const AText: string): TArray<string>;
var
  mIndex: Integer;
begin
  Result := AText.Replace(#13#10, #10, [rfReplaceAll]).Replace(#13, #10, [rfReplaceAll]).TrimRight.Split([#10]);
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := Result[mIndex].TrimRight;
  end;
end;

class function TChangeBuilder.CodeOf(const AText: string): TCodeText;
var
  mToken: TPascalToken;
  mTokens: TList<TPascalToken>;
  mComments: TList<string>;
begin
  mComments := nil;
  mTokens := TList<TPascalToken>.Create;
  try
    mComments := TList<string>.Create;
    for mToken in TPascalLexer.Tokenize(AText) do
    begin
      if mToken.Kind = TPascalTokenKind.Comment then
      begin
        mComments.Add(TStructuredParts.Normalize(mToken.Text));
      end
      else
      begin
        mTokens.Add(mToken);
      end;
    end;
    Result.Tokens := mTokens.ToArray;
    Result.Comments := string.Join(#10, mComments.ToArray);
  finally
    mComments.Free;
    mTokens.Free;
  end;
end;

class function TChangeBuilder.IdentifierRename(const AEntry: TStructuredEntry): TIdentifierRename;
var
  mOld, mNew: TCodeText;
  mLeft, mRight: TPascalToken;
  mIndex: Integer;
  mSame: Boolean;
begin
  Result := Default(TIdentifierRename);
  mOld := CodeOf(AEntry.OldSide.Text);
  mNew := CodeOf(AEntry.NewSide.Text);
  mSame := Length(mOld.Tokens) = Length(mNew.Tokens);
  mIndex := 0;
  while mSame and (mIndex <= High(mOld.Tokens)) do
  begin
    mLeft := mOld.Tokens[mIndex];
    mRight := mNew.Tokens[mIndex];
    Inc(mIndex);
    if mLeft.Text = mRight.Text then
    begin
      Continue;
    end;
    if Result.Places = 0 then
    begin
      Result.OldName := mLeft.Text;
      Result.NewName := mRight.Text;
    end;
    mSame := (mLeft.Kind = TPascalTokenKind.Identifier) and (mRight.Kind = TPascalTokenKind.Identifier) and
      not SameText(mLeft.Text, mRight.Text) and SameText(mLeft.Text, Result.OldName) and
      SameText(mRight.Text, Result.NewName);
    Inc(Result.Places);
  end;
  if Result.Places = 0 then
  begin
    Exit;
  end;
  // Durchweg heißt: Der alte Name steht nirgends mehr, der neue stand vorher nirgends. Kommentare dürfen mitgehen.
  for mIndex := 0 to High(mOld.Tokens) do
  begin
    mSame := mSame and not SameText(mOld.Tokens[mIndex].Text, Result.NewName) and
      not SameText(mNew.Tokens[mIndex].Text, Result.OldName);
  end;
  mSame := mSame and ((mOld.Comments = mNew.Comments) or SameText(mOld.Comments.Replace(Result.OldName,
    Result.NewName, [rfReplaceAll, rfIgnoreCase]), mNew.Comments));
  if not mSame then
  begin
    Result.Places := 0;
  end;
end;

class function TChangeBuilder.Declares(const ARename: TIdentifierRename; const AOld, ANew: TArray<string>): Boolean;
var
  mOldName, mNewName: string;
begin
  mOldName := ARename.OldName.ToLower;
  mNewName := ARename.NewName.ToLower;
  Result := MatchStr(mOldName, AOld) and not MatchStr(mNewName, AOld) and MatchStr(mNewName, ANew) and
    not MatchStr(mOldName, ANew);
end;

procedure TChangeBuilder.FindRenames;
var
  mFound: TDictionary<string, TIdentifierRename>;
  mRename: TIdentifierRename;
  mEntry: TStructuredEntry;
  mIndex: Integer;
begin
  SetLength(FRenames, Length(FResult.Diff.Entries));
  mFound := TDictionary<string, TIdentifierRename>.Create;
  try
    for mIndex := 0 to High(FResult.Diff.Entries) do
    begin
      if FResult.Diff.Entries[mIndex].State in [TStructuredState.Changed, TStructuredState.Renamed] then
      begin
        FRenames[mIndex] := IdentifierRename(FResult.Diff.Entries[mIndex]);
        if FRenames[mIndex].Places > 0 then
        begin
          mFound.AddOrSetValue(FRenames[mIndex].Key, FRenames[mIndex]);
        end;
      end;
    end;
    for mRename in mFound.Values do
    begin
      for mEntry in FResult.Diff.Entries do
      begin
        if Declares(mRename, mEntry.OldNames.Shared, mEntry.NewNames.Shared) then
        begin
          FSharedRenames.AddOrSetValue(mRename.Key, True);
          Break;
        end;
      end;
    end;
  finally
    mFound.Free;
  end;
end;

class function TChangeBuilder.ArrivedParts(const ACommitUnits: TArray<TStructuredUnitText>): TArray<TArrivedPart>;
var
  mUnit: TStructuredUnitText;
  mEntry: TStructuredEntry;
  mPart: TArrivedPart;
  mArrived: TList<TArrivedPart>;
begin
  mArrived := TList<TArrivedPart>.Create;
  try
    for mUnit in ACommitUnits do
    begin
      for mEntry in TStructuredDiff.Compare(mUnit.OldText, mUnit.NewText).Entries do
      begin
        if mEntry.State = TStructuredState.Added then
        begin
          mPart.FileName := mUnit.FileName;
          mPart.Entry := mEntry;
          mArrived.Add(mPart);
        end;
      end;
    end;
    Result := mArrived.ToArray;
  finally
    mArrived.Free;
  end;
end;

class function TChangeBuilder.MatchPartOf(const AEntry: TStructuredEntry; const ASide: TStructuredSide): TMatchPart;
var
  mParams: string;
begin
  Result := Default(TMatchPart);
  Result.Group := (Ord(High(TStructuredRole)) + 1) * Ord(AEntry.Kind) + Ord(AEntry.Role);
  mParams := '';
  if AEntry.Key.IndexOf('(') >= 0 then
  begin
    mParams := AEntry.Key.Substring(AEntry.Key.IndexOf('('));
  end;
  if AEntry.Role = TStructuredRole.ForwardType then
  begin
    Result.Key := Format('%d|%s', [Result.Group, ASide.Name.ToLower]);
    Exit;
  end;
  Result.ShortName := TTextNames.LastPart(ASide.Name).ToLower + mParams;
  Result.Tail := ASide.AfterName;
  if AEntry.Kind in [TDeclarationPartKind.TypeDecl, TDeclarationPartKind.Routine] then
  begin
    Result.Key := Format('%d|%s%s', [Result.Group, ASide.Name.ToLower, mParams]);
    Result.Name := Format('%d|%s', [Result.Group, ASide.Name.ToLower]);
    Result.Body := ASide.Text;
    if not MatchText(TTextNames.LastPart(ASide.Name), cCommonNames) then
    begin
      Result.NameSimilarity := cSameNameSimilarity;
    end;
  end;
end;

procedure TChangeBuilder.MatchArrived(const ACommitUnits: TArray<TStructuredUnitText>);
var
  mRemoved, mArrived: TArray<TMatchPart>;
  mEntryOf: TArray<Integer>;
  mMatches: TArray<TPartMatch>;
  mIndex, mCount: Integer;
begin
  SetLength(FArrivedOf, Length(FResult.Diff.Entries));
  SetLength(mRemoved, Length(FResult.Diff.Entries));
  SetLength(mEntryOf, Length(FResult.Diff.Entries));
  mCount := 0;
  for mIndex := 0 to High(FResult.Diff.Entries) do
  begin
    FArrivedOf[mIndex] := -1;
    if FResult.Diff.Entries[mIndex].State = TStructuredState.Removed then
    begin
      mRemoved[mCount] := MatchPartOf(FResult.Diff.Entries[mIndex], FResult.Diff.Entries[mIndex].OldSide);
      mEntryOf[mCount] := mIndex;
      Inc(mCount);
    end;
  end;
  SetLength(mRemoved, mCount);
  if mCount = 0 then
  begin
    Exit;
  end;
  FArrived := ArrivedParts(ACommitUnits);
  SetLength(mArrived, Length(FArrived));
  for mIndex := 0 to High(FArrived) do
  begin
    mArrived[mIndex] := MatchPartOf(FArrived[mIndex].Entry, FArrived[mIndex].Entry.NewSide);
  end;
  mMatches := TPartMatching.Match(mRemoved, mArrived);
  for mIndex := 0 to High(mMatches) do
  begin
    if mMatches[mIndex].Old >= 0 then
    begin
      FArrivedOf[mEntryOf[mMatches[mIndex].Old]] := mIndex;
    end;
  end;
end;

function TChangeBuilder.AddChange(AKind: TStructuredChangeKind; AEntryIndex: Integer): Integer;
var
  mChange: TStructuredChange;
begin
  mChange := Default(TStructuredChange);
  mChange.Kind := AKind;
  mChange.EntryIndex := AEntryIndex;
  if AEntryIndex >= 0 then
  begin
    mChange.Name := FResult.Diff.Entries[AEntryIndex].Name;
    AddLineCounts(mChange, FResult.Diff.Entries[AEntryIndex]);
  end;
  Result := Length(FResult.Changes);
  SetLength(FResult.Changes, Result + 1);
  FResult.Changes[Result] := mChange;
end;

procedure TChangeBuilder.AddLineCounts(var AChange: TStructuredChange; const AEntry: TStructuredEntry);
var
  mHunk: TTextLineHunk;
begin
  if not AEntry.HasOld then
  begin
    AChange.AddedLines := Length(Lines(AEntry.NewSide.Text));
  end
  else if not AEntry.HasNew then
  begin
    AChange.RemovedLines := Length(Lines(AEntry.OldSide.Text));
  end
  else
  begin
    for mHunk in TTextDiff.Hunks(Lines(AEntry.OldSide.Text), Lines(AEntry.NewSide.Text)) do
    begin
      Inc(AChange.AddedLines, mHunk.NewCount);
      Inc(AChange.RemovedLines, mHunk.OldCount);
    end;
  end;
end;

function TChangeBuilder.TryAddRename(AEntryIndex: Integer): Boolean;
var
  mRename: TIdentifierRename;
  mEntry: TStructuredEntry;
  mKey: string;
  mRow: Integer;
begin
  mRename := FRenames[AEntryIndex];
  mEntry := FResult.Diff.Entries[AEntryIndex];
  mKey := mRename.Key;
  Result := (mRename.Places > 0) and (FSharedRenames.ContainsKey(mKey) or
    Declares(mRename, mEntry.OldNames.Own, mEntry.NewNames.Own));
  if not Result then
  begin
    Exit;
  end;
  if not FRenameRows.TryGetValue(mKey, mRow) then
  begin
    mRow := AddChange(TStructuredChangeKind.IdentifierRenamed, -1);
    FResult.Changes[mRow].Name := mRename.OldName;
    FResult.Changes[mRow].OldIdentifier := mRename.OldName;
    FResult.Changes[mRow].NewIdentifier := mRename.NewName;
    FRenameRows.Add(mKey, mRow);
  end;
  Inc(FResult.Changes[mRow].Places, mRename.Places);
end;

procedure TChangeBuilder.AddRemoved(AEntryIndex: Integer);
var
  mArrived, mRow: Integer;
  mEntry: TStructuredEntry;
begin
  mEntry := FResult.Diff.Entries[AEntryIndex];
  mArrived := FArrivedOf[AEntryIndex];
  if mArrived < 0 then
  begin
    AddChange(TStructuredChangeKind.Removed, AEntryIndex);
    Exit;
  end;
  mRow := AddChange(TStructuredChangeKind.MovedToUnit, AEntryIndex);
  FResult.Changes[mRow].TargetUnit := FArrived[mArrived].FileName;
  FResult.Changes[mRow].TargetName := FArrived[mArrived].Entry.Name;
  FResult.Changes[mRow].TargetLine := FArrived[mArrived].Entry.NewSide.StartLine;
  FResult.Changes[mRow].BodyChanged := mEntry.OldSide.AfterName <> FArrived[mArrived].Entry.NewSide.AfterName;
end;

procedure TChangeBuilder.AddEntry(AEntryIndex: Integer);
begin
  case FResult.Diff.Entries[AEntryIndex].State of
    TStructuredState.Same:
      Inc(FResult.Unchanged);
    TStructuredState.Moved:
      AddChange(TStructuredChangeKind.Moved, AEntryIndex);
    TStructuredState.Added:
      AddChange(TStructuredChangeKind.Added, AEntryIndex);
    TStructuredState.Removed:
      AddRemoved(AEntryIndex);
    TStructuredState.Changed:
      if not TryAddRename(AEntryIndex) then
      begin
        AddChange(TStructuredChangeKind.Changed, AEntryIndex);
      end;
    TStructuredState.Renamed:
      if not TryAddRename(AEntryIndex) then
      begin
        AddChange(TStructuredChangeKind.Renamed, AEntryIndex);
      end;
  end;
end;

function TChangeBuilder.Run(const AOldText, ANewText: string;
  const ACommitUnits: TArray<TStructuredUnitText>): TStructuredChanges;
var
  mIndex: Integer;
begin
  FResult := Default(TStructuredChanges);
  FResult.Diff := TStructuredDiff.Compare(AOldText, ANewText);
  FResult.Parsed := FResult.Diff.Parsed;
  if FResult.Parsed then
  begin
    FindRenames;
    MatchArrived(ACommitUnits);
    for mIndex := 0 to High(FResult.Diff.Entries) do
    begin
      AddEntry(mIndex);
    end;
  end;
  Result := FResult;
end;

{ TStructuredChangeList }

class function TStructuredChangeList.Build(const AOldText, ANewText: string;
  const ACommitUnits: TArray<TStructuredUnitText>): TStructuredChanges;
var
  mBuilder: TChangeBuilder;
begin
  mBuilder := TChangeBuilder.Create;
  try
    Result := mBuilder.Run(AOldText, ANewText, ACommitUnits);
  finally
    mBuilder.Free;
  end;
end;

end.
