/// <summary>Zeilen des Strukturvergleichs im Reiter „Verlauf“ (#3954) aus den Einträgen von TStructuredDiff.</summary>
/// <remarks>
/// Zeilen des Strukturvergleichs im Reiter „Verlauf“ (#3954) auf Grundlage von TStructuredDiff (#2055).
/// Aus den Einträgen des Vergleichs zweier Stände einer Unit wird die Liste, die der Betrachter oben zeigt:
///
/// - Unveränderte Teile erscheinen nicht, sondern nur als Zahl (Unchanged).
/// - Geändert, neu, entfernt und umbenannt (fast gleicher Rumpf) mit hinzugekommenen und entfallenen Zeilen.
/// - Nur umbenannt: Unterscheiden sich geänderte oder umbenannte Teile nur darin, dass ein Bezeichner durchweg
///   durch einen anderen ersetzt ist (Feld FTimeout → FTimeoutMs), fasst eine Zeile sie zusammen; Places zählt
///   die Stellen über alle Teile.
/// - Verschoben: innerhalb der Datei umsortiert (TargetUnit leer) oder in eine andere Unit desselben Commits.
///   Ein entfernter Teil gilt als verschoben, wenn eine der übergebenen Units ihn im selben Commit neu bekommen
///   hat (gleicher Name ohne Klasse oder fast gleicher Rumpf); ohne diese Units bleibt er „entfernt“.
/// - Lässt sich ein Stand nicht parsen, ist Parsed False und Changes leer: Zeilenvergleich wie bisher.</remarks>
unit Atlas.Common.History.StructuredChanges;

interface

uses
  Atlas.Common.History.StructuredDiff;

type
{$SCOPEDENUMS ON}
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

  TStructuredChanges = record
    /// <summary>Beide Stände ließen sich parsen; sonst sind Changes und Diff.Entries leer.</summary>
    Parsed: Boolean;
    Diff: TStructuredDiffResult;
    /// <summary>Geänderte Teile in der Reihenfolge der Einträge von Diff.</summary>
    Changes: TArray<TStructuredChange>;
    /// <summary>Zahl der unveränderten Teile (ausgeblendet).</summary>
    Unchanged: Integer;
  end;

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
  Atlas.Common.History.Similarity,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Text.Diff;

type
  /// <summary>Teil einer anderen Unit, der im selben Commit neu hinzukam.</summary>
  TArrivedPart = record
    FileName: string;
    Entry: TStructuredEntry;
    Used: Boolean;
  end;

  /// <summary>Baut die Zeilen aus den Einträgen des Vergleichs.</summary>
  TChangeBuilder = class
  private
    FResult: TStructuredChanges;
    FArrived: TArray<TArrivedPart>;
    /// <summary>Je Paar „alt&gt;neu“ (Kleinschreibung) der Index der Zeile IdentifierRenamed.</summary>
    FRenameRows: TDictionary<string, Integer>;
    class function Lines(const AText: string): TArray<string>; static;
    class function CodeTokens(const AText: string): TArray<TPascalToken>; static;
    class function ShortName(const AName: string): string; static;
    class function AfterName(const AText, AName: string): string; static;
    class function IdentifierRename(const AOldText, ANewText: string; out AOld, ANew: string;
      out APlaces: Integer): Boolean; static;
    procedure CollectArrived(const ACommitUnits: TArray<TStructuredUnitText>);
    function FindArrived(const AEntry: TStructuredEntry): Integer;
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
  /// <summary>Alter Stand einer im Commit neuen Unit: Jeder Teil der Unit ist dann neu.</summary>
  cEmptyUnit = 'unit Empty;'#10'interface'#10'implementation'#10'end.'#10;

{ TChangeBuilder }

constructor TChangeBuilder.Create;
begin
  inherited Create;
  FRenameRows := TDictionary<string, Integer>.Create;
end;

destructor TChangeBuilder.Destroy;
begin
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

class function TChangeBuilder.CodeTokens(const AText: string): TArray<TPascalToken>;
var
  mToken: TPascalToken;
  mCount: Integer;
begin
  Result := nil;
  mCount := 0;
  for mToken in TPascalLexer.Tokenize(AText) do
  begin
    if mToken.Kind = TPascalTokenKind.Comment then
    begin
      Continue;
    end;
    if mCount = Length(Result) then
    begin
      SetLength(Result, mCount * 2 + 16);
    end;
    Result[mCount] := mToken;
    Inc(mCount);
  end;
  SetLength(Result, mCount);
end;

class function TChangeBuilder.ShortName(const AName: string): string;
begin
  Result := AName.Substring(AName.LastIndexOf('.') + 1).ToLower;
end;

class function TChangeBuilder.AfterName(const AText, AName: string): string;
var
  mShort: string;
  mPos: Integer;
begin
  // Text ab dem Namen ohne Klasse: Rümpfe in verschiedenen Klassen (TKasse.ParseBon, TBon.ParseBon) vergleichbar.
  mShort := ShortName(AName);
  mPos := AText.ToLower.IndexOf(mShort);
  if mPos < 0 then
  begin
    mPos := 0;
  end
  else
  begin
    Inc(mPos, Length(mShort));
  end;
  Result := string.Join(#10, Lines(AText.Substring(mPos)));
end;

class function TChangeBuilder.IdentifierRename(const AOldText, ANewText: string; out AOld, ANew: string;
  out APlaces: Integer): Boolean;
var
  mOld, mNew: TArray<TPascalToken>;
  mIndex: Integer;
begin
  AOld := '';
  ANew := '';
  APlaces := 0;
  mOld := CodeTokens(AOldText);
  mNew := CodeTokens(ANewText);
  if Length(mOld) <> Length(mNew) then
  begin
    Exit(False);
  end;
  for mIndex := 0 to High(mOld) do
  begin
    if mOld[mIndex].Text = mNew[mIndex].Text then
    begin
      Continue;
    end;
    if (mOld[mIndex].Kind <> TPascalTokenKind.Identifier) or (mNew[mIndex].Kind <> TPascalTokenKind.Identifier) or
      SameText(mOld[mIndex].Text, mNew[mIndex].Text) then
    begin
      Exit(False);
    end;
    if APlaces = 0 then
    begin
      AOld := mOld[mIndex].Text;
      ANew := mNew[mIndex].Text;
    end
    else if not (SameText(AOld, mOld[mIndex].Text) and SameText(ANew, mNew[mIndex].Text)) then
    begin
      Exit(False);
    end;
    Inc(APlaces);
  end;
  Result := APlaces > 0;
end;

procedure TChangeBuilder.CollectArrived(const ACommitUnits: TArray<TStructuredUnitText>);
var
  mUnit: TStructuredUnitText;
  mEntry: TStructuredEntry;
  mOldText: string;
  mPart: TArrivedPart;
  mArrived: TList<TArrivedPart>;
begin
  mArrived := TList<TArrivedPart>.Create;
  try
    for mUnit in ACommitUnits do
    begin
      mOldText := mUnit.OldText;
      if mOldText.Trim = '' then
      begin
        mOldText := cEmptyUnit;
      end;
      for mEntry in TStructuredDiff.Compare(mOldText, mUnit.NewText).Entries do
      begin
        if mEntry.State = TStructuredState.Added then
        begin
          mPart.FileName := mUnit.FileName;
          mPart.Entry := mEntry;
          mPart.Used := False;
          mArrived.Add(mPart);
        end;
      end;
    end;
    FArrived := mArrived.ToArray;
  finally
    mArrived.Free;
  end;
end;

function TChangeBuilder.FindArrived(const AEntry: TStructuredEntry): Integer;
var
  mIndex: Integer;
  mShape: TArray<string>;
begin
  mShape := TSymbolSimilarity.Shape(AEntry.OldSide.Text);
  for mIndex := 0 to High(FArrived) do
  begin
    if FArrived[mIndex].Used or (FArrived[mIndex].Entry.Kind <> AEntry.Kind) then
    begin
      Continue;
    end;
    if (ShortName(FArrived[mIndex].Entry.Name) = ShortName(AEntry.Name)) or
      (TSymbolSimilarity.Compare(mShape, TSymbolSimilarity.Shape(FArrived[mIndex].Entry.NewSide.Text)) >=
      TStructuredDiff.cRenameSimilarity) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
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
  mOld, mNew, mKey: string;
  mPlaces, mRow: Integer;
begin
  Result := IdentifierRename(FResult.Diff.Entries[AEntryIndex].OldSide.Text,
    FResult.Diff.Entries[AEntryIndex].NewSide.Text, mOld, mNew, mPlaces);
  if not Result then
  begin
    Exit;
  end;
  mKey := mOld.ToLower + '>' + mNew.ToLower;
  if not FRenameRows.TryGetValue(mKey, mRow) then
  begin
    mRow := AddChange(TStructuredChangeKind.IdentifierRenamed, -1);
    FResult.Changes[mRow].Name := mOld;
    FResult.Changes[mRow].OldIdentifier := mOld;
    FResult.Changes[mRow].NewIdentifier := mNew;
    FRenameRows.Add(mKey, mRow);
  end;
  Inc(FResult.Changes[mRow].Places, mPlaces);
end;

procedure TChangeBuilder.AddRemoved(AEntryIndex: Integer);
var
  mArrived, mRow: Integer;
  mEntry: TStructuredEntry;
begin
  mEntry := FResult.Diff.Entries[AEntryIndex];
  mArrived := FindArrived(mEntry);
  if mArrived < 0 then
  begin
    AddChange(TStructuredChangeKind.Removed, AEntryIndex);
    Exit;
  end;
  FArrived[mArrived].Used := True;
  mRow := AddChange(TStructuredChangeKind.MovedToUnit, AEntryIndex);
  FResult.Changes[mRow].TargetUnit := FArrived[mArrived].FileName;
  FResult.Changes[mRow].TargetName := FArrived[mArrived].Entry.Name;
  FResult.Changes[mRow].TargetLine := FArrived[mArrived].Entry.NewSide.StartLine;
  FResult.Changes[mRow].BodyChanged := AfterName(mEntry.OldSide.Text, mEntry.Name) <>
    AfterName(FArrived[mArrived].Entry.NewSide.Text, FArrived[mArrived].Entry.Name);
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
    CollectArrived(ACommitUnits);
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
