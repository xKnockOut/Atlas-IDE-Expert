/// <summary>Findet beim Vergleich zweier Stände einer Unit Bezeichner, die durchweg durch einen anderen ersetzt sind.
/// </summary>
/// <remarks>
/// „Nur umbenannt“ heißt: Zwei Fassungen eines Teils unterscheiden sich nur darin, dass Bezeichner durchweg anders
/// heißen (Feld FTimeout → FTimeoutMs), und die Deklaration heißt jetzt auch so. Wer an einer Stelle ALeft durch ARight
/// oder True durch False ersetzt, hat den Teil geändert.
///
/// TStructuredRenames braucht das zweimal. Zuerst ordnet es Mitglieder und Routinen zu, die TStructuredMatching nicht
/// findet, weil ihr Text für einen Vergleich der Rümpfe zu kurz ist: Sie unterscheiden sich nur im eigenen Namen, und
/// entweder heißt es an einer anderen Stelle genauso, oder alles, was im Typ entfernt und neu ist, passt eins zu eins
/// zusammen. Danach nennt OnlyRenamed je Teil, was an ihm umbenannt ist.</remarks>
unit Atlas.Common.History.StructuredRenames;

interface

uses
  System.Generics.Collections,
  Atlas.Common.History.ComparedParts,
  Atlas.Common.History.StructuredMatching;

type
  /// <summary>Durchweg ersetzter Bezeichner.</summary>
  TIdentifierRename = record
    /// <summary>Bezeichner im alten Stand.</summary>
    OldName: string;
    /// <summary>Bezeichner im neuen Stand.</summary>
    NewName: string;
    /// <summary>Zahl der Stellen.</summary>
    Places: Integer;
    /// <summary>Schlüssel „alt&gt;neu“ in Kleinschreibung.</summary>
    function Key: string;
    /// <summary>Ist unter den deklarierten Namen AOld und ANew der alte weg und der neue dazugekommen?</summary>
    function DeclaredIn(const AOld, ANew: TArray<string>): Boolean;
    /// <summary>Ersetzte Bezeichner, durch die allein sich ANewText von AOldText unterscheidet; nil, wenn mehr
    /// geändert ist. Kommentare dürfen mitgehen, zählen aber nicht als Stelle.</summary>
    class function Between(const AOldText, ANewText: string): TArray<TIdentifierRename>; static;
  end;

  /// <summary>Umbenennungen zwischen zwei Ständen.</summary>
  TStructuredRenames = class
  private type
    /// <summary>Teil ohne Gegenstück, der umbenannt sein könnte.</summary>
    TCandidate = record
      /// <summary>Stelle im Stand.</summary>
      Part: Integer;
      /// <summary>Gefundenes Gegenstück im alten Stand.</summary>
      Old: Integer;
      /// <summary>Sein Typ unter dem neuen Namen.</summary>
      Owner: string;
      /// <summary>Typ, Art, Ort und Text ohne den eigenen Namen.</summary>
      Shape: string;
      /// <summary>Der eigene Name, klein.</summary>
      Name: string;
    end;
  private
    FOld: TComparedStand;
    FNew: TComparedStand;
    FMatching: TStructuredMatching;
    /// <summary>Je Teil des neuen Stands, was an ihm nur umbenannt ist.</summary>
    FFound: TArray<TArray<TIdentifierRename>>;
    /// <summary>Umbenennungen, deren Deklaration mit umbenannt ist: Sie gelten in allen Teilen.</summary>
    FShared: TDictionary<string, Boolean>;
    /// <summary>Freie Teile von AStand, die umbenannt sein könnten; AOld: der alte Stand.</summary>
    function Candidates(AStand: TComparedStand; AOld: Boolean): TArray<TCandidate>;
    /// <summary>Ordnet Teile zu, deren neuer Name auch an anderer Stelle den alten ersetzt.</summary>
    procedure MatchByUse;
    /// <summary>Ordnet zu, was in einem Typ eins zu eins zusammenpasst.</summary>
    procedure MatchAlone;
    /// <summary>Ordnet die Teile AOld und ANew zu und ergänzt FFound.</summary>
    procedure Pair(AOld, ANew: Integer);
    /// <summary>Bestimmt FFound für die Teile, die FMatching zugeordnet hat.</summary>
    procedure Find;
    /// <summary>Bestimmt FShared.</summary>
    procedure FindShared;
  public
    /// <summary>Sucht Umbenennungen von AOld nach ANew und ergänzt AMatching.</summary>
    constructor Create(AOld, ANew: TComparedStand; AMatching: TStructuredMatching);
    destructor Destroy; override;
    /// <summary>Umbenennungen, durch die allein sich der Teil ANewPart des neuen Stands von seinem Gegenstück
    /// unterscheidet; nil, wenn er gleich oder darüber hinaus geändert ist.</summary>
    function OnlyRenamed(ANewPart: Integer): TArray<TIdentifierRename>;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.History.StructuredParts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer;

const
  /// <summary>Trenner in Schlüsseln; kommt im Quelltext nicht vor.</summary>
  cMark = #2;

type
  /// <summary>Code eines Teils ohne Kommentare und die Kommentare für sich.</summary>
  TCodeText = record
    /// <summary>Token ohne Kommentare.</summary>
    Tokens: TArray<TPascalToken>;
    /// <summary>Kommentare, je einer eine Zeile, ohne Leerzeichen am Zeilenende.</summary>
    Comments: string;
    /// <summary>Code und Kommentare von AText.</summary>
    class function From(const AText: string): TCodeText; static;
  end;

  /// <summary>Sammelt die ersetzten Bezeichner zweier Texte.</summary>
  TRenameReader = class
  private
    FFound: TArray<TIdentifierRename>;
    /// <summary>Alter und neuer Name (klein) → Stelle in FFound.</summary>
    FOldNames: TDictionary<string, Integer>;
    FNewNames: TDictionary<string, Integer>;
    /// <summary>Nimmt die ungleichen Token AOld und ANew auf; False, wenn das keine Umbenennung ist.</summary>
    function Take(const AOld, ANew: TPascalToken): Boolean;
    /// <summary>Steht nach der Umbenennung kein alter Name mehr da und stand vorher kein neuer?</summary>
    function Throughout(const AOld, ANew: TArray<TPascalToken>): Boolean;
    /// <summary>AComments mit den neuen Namen.</summary>
    function Renamed(const AComments: string): string;
  public
    /// <summary>Noch ohne Fund.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Ersetzte Bezeichner zwischen AOld und ANew; nil, wenn sich mehr unterscheidet.</summary>
    function Run(const AOld, ANew: TCodeText): TArray<TIdentifierRename>;
  end;

{ TCodeText }

class function TCodeText.From(const AText: string): TCodeText;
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

{ TRenameReader }

constructor TRenameReader.Create;
begin
  inherited Create;
  FOldNames := TDictionary<string, Integer>.Create;
  FNewNames := TDictionary<string, Integer>.Create;
end;

destructor TRenameReader.Destroy;
begin
  FNewNames.Free;
  FOldNames.Free;
  inherited Destroy;
end;

function TRenameReader.Take(const AOld, ANew: TPascalToken): Boolean;
var
  mOldAt, mNewAt: Integer;
  mKnownOld, mKnownNew: Boolean;
begin
  Result := (AOld.Kind = TPascalTokenKind.Identifier) and (ANew.Kind = TPascalTokenKind.Identifier) and
    not SameText(AOld.Text, ANew.Text);
  if not Result then
  begin
    Exit;
  end;
  mKnownOld := FOldNames.TryGetValue(AOld.Text.ToLower, mOldAt);
  mKnownNew := FNewNames.TryGetValue(ANew.Text.ToLower, mNewAt);
  if not mKnownOld and not mKnownNew then
  begin
    mOldAt := Length(FFound);
    mNewAt := mOldAt;
    SetLength(FFound, mOldAt + 1);
    FFound[mOldAt] := Default(TIdentifierRename);
    FFound[mOldAt].OldName := AOld.Text;
    FFound[mOldAt].NewName := ANew.Text;
    FOldNames.Add(AOld.Text.ToLower, mOldAt);
    FNewNames.Add(ANew.Text.ToLower, mOldAt);
  end;
  Result := (mKnownOld = mKnownNew) and (mOldAt = mNewAt);
  if Result then
  begin
    Inc(FFound[mOldAt].Places);
  end;
end;

function TRenameReader.Throughout(const AOld, ANew: TArray<TPascalToken>): Boolean;
var
  mIndex: Integer;
begin
  Result := True;
  for mIndex := 0 to High(AOld) do
  begin
    Result := Result and not FNewNames.ContainsKey(AOld[mIndex].Text.ToLower) and
      not FOldNames.ContainsKey(ANew[mIndex].Text.ToLower);
  end;
end;

function TRenameReader.Renamed(const AComments: string): string;
var
  mRename: TIdentifierRename;
begin
  Result := AComments;
  for mRename in FFound do
  begin
    Result := Result.Replace(mRename.OldName, mRename.NewName, [rfReplaceAll, rfIgnoreCase]);
  end;
end;

function TRenameReader.Run(const AOld, ANew: TCodeText): TArray<TIdentifierRename>;
var
  mIndex: Integer;
  mSame: Boolean;
begin
  mSame := Length(AOld.Tokens) = Length(ANew.Tokens);
  mIndex := 0;
  while mSame and (mIndex <= High(AOld.Tokens)) do
  begin
    if AOld.Tokens[mIndex].Text <> ANew.Tokens[mIndex].Text then
    begin
      mSame := Take(AOld.Tokens[mIndex], ANew.Tokens[mIndex]);
    end;
    Inc(mIndex);
  end;
  Result := nil;
  if mSame and Throughout(AOld.Tokens, ANew.Tokens) and ((AOld.Comments = ANew.Comments) or
    SameText(Renamed(AOld.Comments), ANew.Comments)) then
  begin
    Result := FFound;
  end;
end;

{ TIdentifierRename }

function TIdentifierRename.Key: string;
begin
  Result := OldName.ToLower + '>' + NewName.ToLower;
end;

function TIdentifierRename.DeclaredIn(const AOld, ANew: TArray<string>): Boolean;
var
  mOldName, mNewName: string;
begin
  mOldName := OldName.ToLower;
  mNewName := NewName.ToLower;
  Result := MatchStr(mOldName, AOld) and not MatchStr(mNewName, AOld) and MatchStr(mNewName, ANew) and
    not MatchStr(mOldName, ANew);
end;

class function TIdentifierRename.Between(const AOldText, ANewText: string): TArray<TIdentifierRename>;
var
  mReader: TRenameReader;
begin
  mReader := TRenameReader.Create;
  try
    Result := mReader.Run(TCodeText.From(AOldText), TCodeText.From(ANewText));
  finally
    mReader.Free;
  end;
end;

{ TStructuredRenames }

constructor TStructuredRenames.Create(AOld, ANew: TComparedStand; AMatching: TStructuredMatching);
begin
  inherited Create;
  FOld := AOld;
  FNew := ANew;
  FMatching := AMatching;
  FShared := TDictionary<string, Boolean>.Create;
  SetLength(FFound, Length(ANew.Parts));
  if (AOld.Parts <> nil) and (ANew.Parts <> nil) then
  begin
    Find;
    MatchByUse;
    MatchAlone;
    FindShared;
  end;
end;

destructor TStructuredRenames.Destroy;
begin
  FShared.Free;
  inherited Destroy;
end;

/// <summary>Text von APart, sein eigener Name durch ein Zeichen ersetzt.</summary>
function TextWithoutName(const APart: TStructuredPart): string;
var
  mToken: TPascalToken;
  mTexts: TList<string>;
  mName: string;
begin
  mName := APart.DeclaredName;
  mTexts := TList<string>.Create;
  try
    for mToken in TPascalLexer.Tokenize(APart.Text) do
    begin
      if mToken.Kind = TPascalTokenKind.Comment then
      begin
        mTexts.Add(TStructuredParts.Normalize(mToken.Text).Replace(mName, cMark, [rfReplaceAll, rfIgnoreCase]));
      end
      else if SameText(mToken.Text, mName) then
      begin
        mTexts.Add(cMark);
      end
      else
      begin
        mTexts.Add(mToken.Text);
      end;
    end;
    Result := string.Join(#10, mTexts.ToArray);
  finally
    mTexts.Free;
  end;
end;

function TStructuredRenames.Candidates(AStand: TComparedStand; AOld: Boolean): TArray<TCandidate>;
const
  cKinds = [TStructuredPartKind.Field, TStructuredPartKind.Routine, TStructuredPartKind.PropertyDecl,
    TStructuredPartKind.Value];
var
  mFound: TList<TCandidate>;
  mCandidate: TCandidate;
  mPart: TStructuredPart;
  mIndex: Integer;
  mFree: Boolean;
begin
  mCandidate := Default(TCandidate);
  mFound := TList<TCandidate>.Create;
  try
    for mIndex := 0 to High(AStand.Parts) do
    begin
      mPart := AStand.Parts[mIndex];
      mCandidate.Owner := mPart.OwnerKey;
      if AOld then
      begin
        mFree := not FMatching.Taken[mIndex];
        mCandidate.Owner := FMatching.Translated(mPart.OwnerKey);
      end
      else
      begin
        mFree := FMatching.Matches[mIndex].Old < 0;
      end;
      if mFree and (mPart.Kind in cKinds) then
      begin
        mCandidate.Part := mIndex;
        mCandidate.Name := mPart.DeclaredName;
        mCandidate.Shape := string.Join(cMark, TArray<string>.Create(mCandidate.Owner, IntToStr(Ord(mPart.Kind)),
          mPart.Place, TextWithoutName(mPart)));
        mFound.Add(mCandidate);
      end;
    end;
    Result := mFound.ToArray;
  finally
    mFound.Free;
  end;
end;

procedure TStructuredRenames.Pair(AOld, ANew: Integer);
begin
  FMatching.Pair(AOld, ANew);
  FFound[ANew] := TIdentifierRename.Between(FOld.Parts[AOld].Text, FNew.Parts[ANew].Text);
end;

procedure TStructuredRenames.MatchByUse;
var
  mWaiting: TDictionary<string, Integer>;
  mNames: TDictionary<string, string>;
  mRenames: TArray<TIdentifierRename>;
  mRename: TIdentifierRename;
  mCandidate: TCandidate;
  mName: string;
  mOld: Integer;
begin
  mWaiting := nil;
  mNames := TDictionary<string, string>.Create;
  try
    mWaiting := TDictionary<string, Integer>.Create;
    for mRenames in FFound do
    begin
      for mRename in mRenames do
      begin
        mNames.AddOrSetValue(mRename.OldName.ToLower, mRename.NewName.ToLower);
      end;
    end;
    for mCandidate in Candidates(FOld, True) do
    begin
      if mNames.TryGetValue(mCandidate.Name, mName) then
      begin
        mWaiting.AddOrSetValue(mCandidate.Shape + cMark + mName, mCandidate.Part);
      end;
    end;
    for mCandidate in Candidates(FNew, False) do
    begin
      mName := mCandidate.Shape + cMark + mCandidate.Name;
      if mWaiting.TryGetValue(mName, mOld) then
      begin
        Pair(mOld, mCandidate.Part);
        mWaiting.Remove(mName);
      end;
    end;
  finally
    mWaiting.Free;
    mNames.Free;
  end;
end;

procedure TStructuredRenames.MatchAlone;
var
  mOpen: TDictionary<string, TCandidate>;
  mMixed: TDictionary<string, Boolean>;
  mPairs: TList<TCandidate>;
  mPair, mOld, mNew: TCandidate;
begin
  mMixed := nil;
  mPairs := nil;
  mOpen := TDictionary<string, TCandidate>.Create;
  try
    mMixed := TDictionary<string, Boolean>.Create;
    mPairs := TList<TCandidate>.Create;
    for mOld in Candidates(FOld, True) do
    begin
      if mOpen.ContainsKey(mOld.Shape) then
      begin
        mMixed.AddOrSetValue(mOld.Owner, True);
      end;
      mOpen.AddOrSetValue(mOld.Shape, mOld);
    end;
    for mNew in Candidates(FNew, False) do
    begin
      if mOpen.TryGetValue(mNew.Shape, mOld) then
      begin
        mPair := mNew;
        mPair.Old := mOld.Part;
        mPairs.Add(mPair);
        mOpen.Remove(mNew.Shape);
      end
      else
      begin
        mMixed.AddOrSetValue(mNew.Owner, True);
      end;
    end;
    for mOld in mOpen.Values do
    begin
      mMixed.AddOrSetValue(mOld.Owner, True);
    end;
    for mPair in mPairs do
    begin
      if not mMixed.ContainsKey(mPair.Owner) then
      begin
        Pair(mPair.Old, mPair.Part);
      end;
    end;
  finally
    mPairs.Free;
    mMixed.Free;
    mOpen.Free;
  end;
end;

procedure TStructuredRenames.Find;
var
  mIndex, mOld: Integer;
  mOldText, mNewText: string;
begin
  for mIndex := 0 to High(FNew.Parts) do
  begin
    mOld := FMatching.Matches[mIndex].Old;
    if mOld >= 0 then
    begin
      mOldText := FOld.Parts[mOld].Text;
      mNewText := FNew.Parts[mIndex].Text;
      if mOldText <> mNewText then
      begin
        FFound[mIndex] := TIdentifierRename.Between(mOldText, mNewText);
      end;
    end;
  end;
end;

procedure TStructuredRenames.FindShared;
var
  mOpen: TDictionary<string, TIdentifierRename>;
  mRenames: TArray<TIdentifierRename>;
  mRename: TIdentifierRename;
  mOldNames, mNewNames: TDeclaredNames;
  mIndex, mOld: Integer;
begin
  mOpen := TDictionary<string, TIdentifierRename>.Create;
  try
    for mRenames in FFound do
    begin
      for mRename in mRenames do
      begin
        mOpen.AddOrSetValue(mRename.Key, mRename);
      end;
    end;
    for mIndex := 0 to High(FNew.Parts) do
    begin
      mOld := FMatching.Matches[mIndex].Old;
      if (mOpen.Count = 0) or (mOld < 0) or (FOld.Parts[mOld].Text = FNew.Parts[mIndex].Text) then
      begin
        Continue;
      end;
      mOldNames := FOld.DeclaredBy(FOld.Parts[mOld]);
      mNewNames := FNew.DeclaredBy(FNew.Parts[mIndex]);
      for mRename in mOpen.Values do
      begin
        if mRename.DeclaredIn(mOldNames.Shared, mNewNames.Shared) then
        begin
          FShared.AddOrSetValue(mRename.Key, True);
        end;
      end;
    end;
  finally
    mOpen.Free;
  end;
end;

function TStructuredRenames.OnlyRenamed(ANewPart: Integer): TArray<TIdentifierRename>;
var
  mRename: TIdentifierRename;
  mOldNames, mNewNames: TDeclaredNames;
  mDeclared: Boolean;
begin
  Result := nil;
  if FFound[ANewPart] = nil then
  begin
    Exit;
  end;
  mOldNames := FOld.DeclaredBy(FOld.Parts[FMatching.Matches[ANewPart].Old]);
  mNewNames := FNew.DeclaredBy(FNew.Parts[ANewPart]);
  mDeclared := True;
  for mRename in FFound[ANewPart] do
  begin
    mDeclared := mDeclared and (FShared.ContainsKey(mRename.Key) or mRename.DeclaredIn(mOldNames.Own, mNewNames.Own));
  end;
  if mDeclared then
  begin
    Result := FFound[ANewPart];
  end;
end;

end.
