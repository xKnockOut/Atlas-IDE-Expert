/// <summary>uses-Listen für „Klasse in eigene Unit verschieben“: Units der neuen Unit in Schreibweise und Reihenfolge
/// der Ursprungs-Unit.</summary>
/// <remarks>
/// uses-Listen für „Klasse in eigene Unit verschieben“ (#103 Teil B): Units der neuen Unit in Schreibweise und
/// Reihenfolge der Ursprungs-Unit, qualifizierte Namen und uses der Units, die die Klasse verwenden.</remarks>
unit Editing.Internals.MoveClass.UsesLists;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Editing.Internals.MoveClass.Shared;

/// <summary>Hängt AName an AList, wenn er noch fehlt (Groß-/Kleinschreibung egal).</summary>
procedure AddUnique(var AList: TArray<string>; const AName: string);

/// <summary>Namen aller uses-Einträge eines Abschnitts.</summary>
function SectionUses(ASection: TSyntaxNode): TArray<string>;

/// <summary>Schreibweise aus den uses der Ursprungs-Unit (SysUtils statt System.SysUtils), sonst AUnit.</summary>
function Spelling(const AOriginUses: TArray<string>; const AUnit: string): string;

/// <summary>Reihenfolge wie in den uses der Ursprungs-Unit, fremde Units dahinter.</summary>
function Ordered(const AOriginUses, AUnits: TArray<string>): TArray<string>;

/// <summary>uses-Abschnitt mit AUnits, eine Unit je Zeile, mit Leerzeile danach; '' ohne Units.</summary>
function UsesText(const AUnits: TArray<string>; const ALineBreak: string): string;

/// <summary>Edit, das den Qualifizierer AOrigin vor dem Token an AIndex (Alt.TKunde) durch ANew ersetzt; False
/// ohne Qualifizierer.</summary>
function QualifierEdit(const ATokens: TArray<TPascalToken>; AIndex: Integer; const AOrigin, ANew: string;
  out AEdit: TTextEdit): Boolean;

/// <summary>True, wenn das Token AIndex der Bezeichner AClassName ist (auch mit &amp;).</summary>
function IsClassToken(const ATokens: TArray<TPascalToken>; AIndex: Integer; const AClassName: string): Boolean;

/// <summary>Letzter Teil eines Namens mit Punkten (System.Classes → Classes).</summary>
function LastPart(const AName: string): string;

/// <summary>Hängt jeden Namen aus ANames an, der in AList noch fehlt.</summary>
procedure AddAll(var AList: TArray<string>; const ANames: TArray<string>);

/// <summary>Namen aus ANames, die nicht in AExcluded stehen.</summary>
procedure AddMissing(var AList: TArray<string>; const ANames, AExcluded: TArray<string>);

/// <summary>Qualifizierer der Klasse auf die neue Unit umstellen; AFirst: erste betroffene Stelle, -1 ohne.
/// </summary>
function QualifierEditsFor(const ATokens: TArray<TPascalToken>; const ANames: TMoveClassNames;
  const AReferences: TArray<TTextRange>; out AFirst: Integer): TArray<TTextEdit>;

/// <summary>Neue Unit neben die Ursprungs-Unit ins uses; nur über die Referenzsuche sicher auch ohne sie, dann
/// im Abschnitt der ersten Stelle.</summary>
procedure AddUserUses(const AText: string; ATree: TSyntaxTree; const ANewUnit, AOriginUnit: string;
  AFallback: Integer; var AEdits: TArray<TTextEdit>);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.Lines,
  Atlas.Common.Pascal.UsesEdits,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Text.Names;

procedure AddUnique(var AList: TArray<string>; const AName: string);
var
  mItem: string;
begin
  for mItem in AList do
  begin
    if SameText(mItem, AName) then
    begin
      Exit;
    end;
  end;
  AList := AList + [AName];
end;

function SectionUses(ASection: TSyntaxNode): TArray<string>;
var
  mIndex, mItem: Integer;
begin
  Result := nil;
  if ASection = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to ASection.ChildCount - 1 do
  begin
    if ASection[mIndex].Kind = TSyntaxKind.UsesClause then
    begin
      for mItem := 0 to ASection[mIndex].ChildCount - 1 do
      begin
        AddUnique(Result, ASection[mIndex][mItem].Name);
      end;
    end;
  end;
end;

function Spelling(const AOriginUses: TArray<string>; const AUnit: string): string;
var
  mItem: string;
begin
  for mItem in AOriginUses do
  begin
    if SameText(mItem, AUnit) or EndsText('.' + mItem, AUnit) then
    begin
      Exit(mItem);
    end;
  end;
  Result := AUnit;
end;

function Ordered(const AOriginUses, AUnits: TArray<string>): TArray<string>;
var
  mItem: string;
begin
  Result := nil;
  for mItem in AOriginUses do
  begin
    if MatchText(mItem, AUnits) then
    begin
      Result := Result + [mItem];
    end;
  end;
  for mItem in AUnits do
  begin
    AddUnique(Result, mItem);
  end;
end;

function UsesText(const AUnits: TArray<string>; const ALineBreak: string): string;
begin
  Result := '';
  if AUnits = nil then
  begin
    Exit;
  end;
  Result := 'uses' + ALineBreak + '  ' + string.Join(',' + ALineBreak + '  ', AUnits) + ';' + ALineBreak +
    ALineBreak;
end;

function QualifierEdit(const ATokens: TArray<TPascalToken>; AIndex: Integer; const AOrigin, ANew: string;
  out AEdit: TTextEdit): Boolean;
var
  mParts: TArray<string>;
  mDot, mName, mPart, mBefore: Integer;
begin
  Result := False;
  mParts := AOrigin.Split(['.']);
  mDot := PreviousCode(ATokens, AIndex);
  if (mDot < 0) or not ATokens[mDot].IsSymbol('.') then
  begin
    Exit;
  end;
  mName := mDot;
  for mPart := High(mParts) downto 0 do
  begin
    if mPart < High(mParts) then
    begin
      mName := PreviousCode(ATokens, mName);
      if (mName < 0) or not ATokens[mName].IsSymbol('.') then
      begin
        Exit;
      end;
    end;
    mName := PreviousCode(ATokens, mName);
    if (mName < 0) or (ATokens[mName].Kind <> TPascalTokenKind.Identifier) or
      not SameText(TTextNames.WithoutAmpersand(ATokens[mName].Text), mParts[mPart]) then
    begin
      Exit;
    end;
  end;
  // Steht davor ein weiterer Punkt, ist es ein Mitglied eines anderen Namens.
  mBefore := PreviousCode(ATokens, mName);
  if (mBefore >= 0) and ATokens[mBefore].IsSymbol('.') then
  begin
    Exit;
  end;
  AEdit := TTextEdit.Create(TTextRange.Create(ATokens[mName].StartPos, ATokens[mDot].StartPos), ANew);
  Result := True;
end;

function IsClassToken(const ATokens: TArray<TPascalToken>; AIndex: Integer; const AClassName: string): Boolean;
begin
  Result := (ATokens[AIndex].Kind = TPascalTokenKind.Identifier) and
    SameText(TTextNames.WithoutAmpersand(ATokens[AIndex].Text), AClassName);
end;

function LastPart(const AName: string): string;
begin
  Result := AName.Substring(AName.LastIndexOf('.') + 1);
end;

procedure AddAll(var AList: TArray<string>; const ANames: TArray<string>);
var
  mName: string;
begin
  for mName in ANames do
  begin
    AddUnique(AList, mName);
  end;
end;

procedure AddMissing(var AList: TArray<string>; const ANames, AExcluded: TArray<string>);
var
  mName: string;
begin
  for mName in ANames do
  begin
    if not MatchText(mName, AExcluded) then
    begin
      AddUnique(AList, mName);
    end;
  end;
end;

function IsReferenced(const AReferences: TArray<TTextRange>; const APosition: TTextPosition): Boolean;
var
  mReference: TTextRange;
begin
  if AReferences = nil then
  begin
    Exit(True);
  end;
  for mReference in AReferences do
  begin
    if mReference.StartPos = APosition then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function QualifierEditsFor(const ATokens: TArray<TPascalToken>; const ANames: TMoveClassNames;
  const AReferences: TArray<TTextRange>; out AFirst: Integer): TArray<TTextEdit>;
var
  mIndex: Integer;
  mEdit: TTextEdit;
begin
  Result := nil;
  AFirst := -1;
  for mIndex := 0 to High(ATokens) do
  begin
    if not IsClassToken(ATokens, mIndex, ANames.ClassName) or
      not IsReferenced(AReferences, ATokens[mIndex].StartPos) then
    begin
      Continue;
    end;
    if AFirst < 0 then
    begin
      AFirst := mIndex;
    end;
    if QualifierEdit(ATokens, mIndex, ANames.OriginUnit, ANames.NewUnit, mEdit) then
    begin
      Result := Result + [mEdit];
    end;
  end;
end;

/// <summary>uses-Abschnitt, der die Ursprungs-Unit einbindet; mit Namespace-Präfix des Projekts steht
/// Firma.Lager als Lager darin.</summary>
function OriginUsesOffset(const ATokens: TArray<TPascalToken>; const AOriginUnit: string;
  out AOffset: Integer): Boolean;
var
  mClause: TUsesClauseInfo;
begin
  for mClause in TPascalUses.Clauses(ATokens) do
  begin
    if MatchText(AOriginUnit, mClause.Names) or MatchText(LastPart(AOriginUnit), mClause.Names) then
    begin
      AOffset := ATokens[mClause.UsesIndex].Offset;
      Exit(True);
    end;
  end;
  AOffset := -1;
  Result := False;
end;

procedure AddUserUses(const AText: string; ATree: TSyntaxTree; const ANewUnit, AOriginUnit: string;
  AFallback: Integer; var AEdits: TArray<TTextEdit>);
var
  mOffset: Integer;
  mFound: Boolean;
  mEdit: TTextEdit;
begin
  mFound := OriginUsesOffset(ATree.Tokens, AOriginUnit, mOffset);
  if not mFound and (AFallback >= 0) then
  begin
    mFound := True;
    mOffset := ATree.Tokens[AFallback].Offset;
  end;
  if mFound and TPascalUsesEdits.AddUnit(ATree.Tokens, mOffset, ANewUnit, TTextLines.LineBreakOf(AText), mEdit) then
  begin
    AEdits := AEdits + [mEdit];
  end;
end;

end.
