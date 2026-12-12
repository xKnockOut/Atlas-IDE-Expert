unit Atlas.Common.Architecture.UnitSplit.Clients;

// Unit aufteilen (#2154, Stufe 2): uses der Units, die die Ausgangsunit einbinden. Verwendet eine solche Unit einen
// Namen, der aus dem interface der Ausgangsunit in eine neue Unit gewandert ist, kommt die neue Unit in dieselbe
// uses-Liste wie die Ausgangsunit (Atlas.Common.Pascal.UsesEdits.AddUnit). Gezählt werden Bezeichner ohne Punkt
// davor. Qualifizierte Verweise (Ausgangsunit.Name) auf einen gewanderten Namen bekommen den Namen der neuen Unit
// als Qualifizierer (#3851); die neue Unit kommt dann auch in die uses-Liste. Verweise auf Namen, die bleiben, und
// Qualifizierer anderer Units bleiben unverändert.

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Architecture.UnitSplit.Writer;

type
  TUnitSplitClients = class
  public
    /// <summary>Edits für die Unit mit den Token ATokens, die AUnitName einbindet: die neuen Units aus AFiles,
    /// deren Namen (Declared) sie verwendet und noch nicht einbindet. False ohne Änderung.</summary>
    class function Edits(const ATokens: TArray<TPascalToken>; const AUnitName: string;
      const AFiles: TArray<TUnitSplitFile>; const ALineBreak: string; out AEdits: TArray<TTextEdit>): Boolean;
      static;
    /// <summary>Wie Edits, aber mit allen neuen Units, die die Unit noch nicht einbindet, auch ohne dass sie einen
    /// ihrer Namen verwendet (Testunits der Ausgangsunit: die Regel unit-without-test prüft die uses).</summary>
    class function EditsAll(const ATokens: TArray<TPascalToken>; const AUnitName: string;
      const AFiles: TArray<TUnitSplitFile>; const ALineBreak: string; out AEdits: TArray<TTextEdit>): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Pascal.UsesEdits;

function Includes(const AClauses: TArray<TUsesClauseInfo>; const AUnitName: string; out AClause: Integer): Boolean;
var
  mIndex: Integer;
  mName: string;
begin
  for mIndex := 0 to High(AClauses) do
  begin
    for mName in AClauses[mIndex].Names do
    begin
      if SameText(mName, AUnitName) then
      begin
        AClause := mIndex;
        Exit(True);
      end;
    end;
  end;
  AClause := -1;
  Result := False;
end;

function UsesAny(ANames: TDictionary<string, Boolean>; const ADeclared: TArray<string>): Boolean;
var
  mName: string;
begin
  for mName in ADeclared do
  begin
    if ANames.ContainsKey(LowerCase(mName)) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Index des nächsten Tokens ab AIndex, das kein Kommentar und keine Anweisung ist; Length(ATokens) ohne.
/// </summary>
function NextCode(const ATokens: TArray<TPascalToken>; AIndex: Integer): Integer;
begin
  Result := AIndex;
  while (Result <= High(ATokens)) and IsTrivia(ATokens[Result]) do
  begin
    Inc(Result);
  end;
end;

/// <summary>Steht der Qualifizierer ASegments ab Token AFirst (Bezeichner durch Punkte getrennt)? ALast: Token des
/// letzten Segments.</summary>
function QualifierAt(const ATokens: TArray<TPascalToken>; AFirst: Integer; const ASegments: TArray<string>;
  out ALast: Integer): Boolean;
var
  mIndex, mSegment: Integer;
begin
  mIndex := AFirst;
  for mSegment := 0 to High(ASegments) do
  begin
    mIndex := NextCode(ATokens, mIndex);
    if (mIndex > High(ATokens)) or (ATokens[mIndex].Kind <> TPascalTokenKind.Identifier) or
      not SameText(ATokens[mIndex].Text, ASegments[mSegment]) then
    begin
      Exit(False);
    end;
    ALast := mIndex;
    mIndex := NextCode(ATokens, mIndex + 1);
    if mSegment < High(ASegments) then
    begin
      if (mIndex > High(ATokens)) or not ATokens[mIndex].IsSymbol('.') then
      begin
        Exit(False);
      end;
      Inc(mIndex);
    end;
  end;
  Result := True;
end;

/// <summary>Die neue Unit, die den Namen AName deklariert; nil ohne (die Ausgangsunit behält ihn).</summary>
function MovedTo(const AFiles: TArray<TUnitSplitFile>; const AName: string; out AUnitName: string): Boolean;
var
  mFile: TUnitSplitFile;
  mDeclared: string;
begin
  for mFile in AFiles do
  begin
    if mFile.Keeps then
    begin
      Continue;
    end;
    for mDeclared in mFile.Declared do
    begin
      if SameText(mDeclared, AName) then
      begin
        AUnitName := mFile.UnitName;
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

/// <summary>Edits für die Qualifizierer AUnitName.Name mit einem gewanderten Namen (nur Code außerhalb der
/// uses-Listen); AUsed: neue Units, die sie nennen (klein).</summary>
function QualifiedEdits(const ATokens: TArray<TPascalToken>; const AUnitName: string;
  const AFiles: TArray<TUnitSplitFile>; AUsed: TDictionary<string, Boolean>): TArray<TTextEdit>;
var
  mClauses: TArray<TUsesClauseInfo>;
  mSegments: TArray<string>;
  mIndex, mLast, mName, mClause: Integer;
  mTarget: string;
begin
  Result := nil;
  mSegments := AUnitName.Split(['.']);
  mClauses := TPascalUses.Clauses(ATokens);
  mClause := 0;
  mIndex := 0;
  while mIndex <= High(ATokens) do
  begin
    if (mClause <= High(mClauses)) and (mIndex = mClauses[mClause].UsesIndex) then
    begin
      mIndex := mClauses[mClause].Semicolon + 1;
      Inc(mClause);
      Continue;
    end;
    if (ATokens[mIndex].Kind = TPascalTokenKind.Identifier) and
      ((mIndex = 0) or not ATokens[mIndex - 1].IsSymbol('.')) and QualifierAt(ATokens, mIndex, mSegments, mLast) then
    begin
      mName := NextCode(ATokens, mLast + 1);
      if (mName <= High(ATokens)) and ATokens[mName].IsSymbol('.') and
        (NextCode(ATokens, mName + 1) <= High(ATokens)) and
        MovedTo(AFiles, ATokens[NextCode(ATokens, mName + 1)].Text, mTarget) then
      begin
        Result := Result + [TTextEdit.Create(TTextRange.Create(ATokens[mIndex].StartPos, ATokens[mLast].EndPos),
          mTarget)];
        AUsed.AddOrSetValue(LowerCase(mTarget), True);
      end;
    end;
    Inc(mIndex);
  end;
end;

{ TUnitSplitClients }

function CollectEdits(const ATokens: TArray<TPascalToken>; const AUnitName: string;
  const AFiles: TArray<TUnitSplitFile>; const ALineBreak: string; AOnlyUsed: Boolean;
  out AEdits: TArray<TTextEdit>): Boolean;
var
  mClauses: TArray<TUsesClauseInfo>;
  mClause, mOther: Integer;
  mNames, mQualified: TDictionary<string, Boolean>;
  mFile: TUnitSplitFile;
  mEdit: TTextEdit;
  mRewrites: TArray<TTextEdit>;
begin
  AEdits := nil;
  mClauses := TPascalUses.Clauses(ATokens);
  if not Includes(mClauses, AUnitName, mClause) then
  begin
    Exit(False);
  end;
  mNames := TPascalUsesEdits.NamesWithoutDot(ATokens, 0, High(ATokens));
  mQualified := TDictionary<string, Boolean>.Create;
  try
    mRewrites := nil;
    if AOnlyUsed then
    begin
      mRewrites := QualifiedEdits(ATokens, AUnitName, AFiles, mQualified);
    end;
    for mFile in AFiles do
    begin
      if mFile.Keeps or Includes(mClauses, mFile.UnitName, mOther) or
        (AOnlyUsed and not UsesAny(mNames, mFile.Declared) and not mQualified.ContainsKey(LowerCase(mFile.UnitName))) then
      begin
        Continue;
      end;
      if not TPascalUsesEdits.AddUnit(ATokens, ATokens[mClauses[mClause].UsesIndex].Offset, mFile.UnitName,
        ALineBreak, mEdit) then
      begin
        Continue;
      end;
      // Alle Einträge gehen vor dasselbe Semikolon: ein Edit mit den Texten hintereinander.
      if Length(AEdits) = 0 then
      begin
        AEdits := [mEdit];
      end
      else
      begin
        AEdits[0].NewText := AEdits[0].NewText + mEdit.NewText;
      end;
    end;
    AEdits := AEdits + mRewrites;
  finally
    mQualified.Free;
    mNames.Free;
  end;
  Result := Length(AEdits) > 0;
end;

class function TUnitSplitClients.Edits(const ATokens: TArray<TPascalToken>; const AUnitName: string;
  const AFiles: TArray<TUnitSplitFile>; const ALineBreak: string; out AEdits: TArray<TTextEdit>): Boolean;
begin
  Result := CollectEdits(ATokens, AUnitName, AFiles, ALineBreak, True, AEdits);
end;

class function TUnitSplitClients.EditsAll(const ATokens: TArray<TPascalToken>; const AUnitName: string;
  const AFiles: TArray<TUnitSplitFile>; const ALineBreak: string; out AEdits: TArray<TTextEdit>): Boolean;
begin
  Result := CollectEdits(ATokens, AUnitName, AFiles, ALineBreak, False, AEdits);
end;

end.
