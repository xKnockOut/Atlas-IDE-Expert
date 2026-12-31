/// <summary>„Klasse herauslösen“: Kandidaten, Vorauswahl und Namensvorschläge für die Vorbereitung.</summary>
/// <remarks>
/// „Klasse herauslösen“ (#2151): Kandidaten, Vorauswahl und Namensvorschläge für Prepare (#3096: aus
/// Editing.Internals.ExtractClass gelöst).</remarks>
unit Editing.Internals.ExtractClass.Candidates;

interface

uses
  Atlas.Common.Pascal.ClassLayout,
  Atlas.Common.Pascal.MemberTransfer,
  Editing.Internals.ExtractInterface,
  Editing.Internals.ExtractClass.Types;

/// <summary>Mitglieder von ALayout, die wandern können; gesperrte mit Grund.</summary>
function CandidatesOf(ALayout: TClassLayout): TArray<TExtractClassCandidate>;

/// <summary>True, wenn mindestens ein Kandidat wählbar ist.</summary>
function HasEnabled(const ACandidates: TArray<TExtractClassCandidate>): Boolean;

/// <summary>True, wenn der Kandidat mit der Kennung AId wählbar ist; False auch, wenn es ihn nicht gibt.</summary>
function IsEnabled(const ACandidates: TArray<TExtractClassCandidate>; AId: Integer): Boolean;

/// <summary>Vorschläge: TKunde mit Feld FStrasse an der Stelle → TKundeStrasse und FStrasse… bzw. TKundePart
/// und FPart.</summary>
procedure SuggestNames(ALayout: TClassLayout; ASeed: Integer; const ANameInUse: TNameInUse;
  var AInfo: TExtractClassInfo);

/// <summary>Vorauswahl ab dem Mitglied ASeed samt Abhängigkeiten; nicht gewählte Kandidaten bekommen einen Hinweis.
/// Nichts, wenn ASeed nichts auswählt.</summary>
procedure FillChecks(ALayout: TClassLayout; ASeed: Integer; var AInfo: TExtractClassInfo);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Names,
  Atlas.Common.Pascal.SyntaxTree,
  Editing.Internals.ExtractClass.Shared;

/// <summary>Benutzt der Rumpf inherited oder Self allein (nicht Self.X)?</summary>
function UsesSelfOrInherited(ABody: TSyntaxNode): Boolean;
var
  mNode: TSyntaxNode;
begin
  for mNode in TSyntaxNode.PreOrder(ABody) do
  begin
    if mNode.Kind = TSyntaxKind.InheritedExpr then
    begin
      Exit(True);
    end;
    if mNode.IsIdentifierUse('Self') and not ((mNode.Parent <> nil) and
      (mNode.Parent.Kind = TSyntaxKind.MemberAccess) and (mNode.Parent[0] = mNode)) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function MethodBlocker(const AMember: TClassMember): string;
begin
  Result := '';
  if AMember.IsVirtual or AMember.HasDirective('dynamic') or AMember.HasDirective('message') or
    AMember.HasDirective('reintroduce') then
  begin
    Result := cTexts[TEditingExtractClassText.VirtualMethod].Text;
  end
  else if AMember.IsGeneric then
  begin
    Result := cTexts[TEditingExtractClassText.GenericMethod].Text;
  end
  else if AMember.Body = nil then
  begin
    Result := cTexts[TEditingExtractClassText.NoBody].Text;
  end
  else if UsesSelfOrInherited(AMember.Body) then
  begin
    Result := cTexts[TEditingExtractClassText.UsesSelf].Text;
  end;
end;

/// <summary>Warum AMember nicht in eine eigene Klasse wandern kann; '' wenn doch.</summary>
function CandidateBlocker(const AMember: TClassMember): string;
begin
  Result := '';
  if AMember.Visibility = TClassVisibility.Published_ then
  begin
    Result := cTexts[TEditingExtractClassText.Published_].Text;
  end
  else if AMember.IsClassMember or (AMember.Kind = TClassMemberKind.ClassVar) then
  begin
    Result := cTexts[TEditingExtractClassText.ClassMember].Text;
  end
  else if AMember.Kind = TClassMemberKind.Field then
  begin
    if not (AMember.Visibility in [TClassVisibility.StrictPrivate, TClassVisibility.Private_]) then
    begin
      Result := cTexts[TEditingExtractClassText.NotPrivateField].Text;
    end;
  end
  else if AMember.Kind = TClassMemberKind.Method then
  begin
    Result := MethodBlocker(AMember);
  end
  else if AMember.IsDefaultArray or (AMember.Parameters <> '') or (AMember.IndexSpecifier <> '') then
  begin
    Result := cTexts[TEditingExtractClassText.IndexedProperty].Text;
  end;
end;

/// <summary>Anfangsauswahl ab dem Mitglied ASeed: ein Feld mit seiner ganzen Gruppe, sonst das Mitglied mit
/// den Feldern, die es benutzt.</summary>
function SeedOf(ALayout: TClassLayout; const ACandidates: TArray<TExtractClassCandidate>;
  ASeed: Integer): TArray<Integer>;
var
  mItem: TExtractClassCandidate;
  mUsed: Integer;
begin
  Result := nil;
  if ASeed < 0 then
  begin
    Exit;
  end;
  for mItem in ACandidates do
  begin
    if mItem.Item.Enabled and ((mItem.Item.Id = ASeed) or IsFieldKind(ALayout.Members[ASeed]) and
      (ALayout.Members[mItem.Item.Id].Node = ALayout.Members[ASeed].Node)) then
    begin
      Result := Result + [mItem.Item.Id];
    end;
  end;
  if (Result = nil) or IsFieldKind(ALayout.Members[ASeed]) then
  begin
    Exit;
  end;
  for mUsed in UsesOf(ALayout, ASeed) do
  begin
    if IsFieldKind(ALayout.Members[mUsed]) and not Has(Result, mUsed) then
    begin
      Result := Result + [mUsed];
    end;
  end;
end;

function IsEnabled(const ACandidates: TArray<TExtractClassCandidate>; AId: Integer): Boolean;
var
  mItem: TExtractClassCandidate;
begin
  for mItem in ACandidates do
  begin
    if mItem.Item.Id = AId then
    begin
      Exit(mItem.Item.Enabled);
    end;
  end;
  Result := False;
end;

/// <summary>Nimmt wiederholt Methoden und Properties dazu, die nur Gewähltes benutzen.</summary>
procedure Close(ALayout: TClassLayout; const ACandidates: TArray<TExtractClassCandidate>;
  var AChosen: TArray<Integer>);
var
  mChanged: Boolean;
  mItem: TExtractClassCandidate;
  mUses: TArray<Integer>;
begin
  repeat
    mChanged := False;
    for mItem in ACandidates do
    begin
      if not mItem.Item.Enabled or Has(AChosen, mItem.Item.Id) or (mItem.Item.Kind = TTransferKind.Field) then
      begin
        Continue;
      end;
      mUses := UsesOf(ALayout, mItem.Item.Id);
      if (mUses <> nil) and TMemberTransfer.HasAll(mUses, AChosen) then
      begin
        AChosen := AChosen + [mItem.Item.Id];
        mChanged := True;
      end;
    end;
  until not mChanged;
end;

/// <summary>„nutzt auch …“ für ein bleibendes Mitglied, das Gewähltes und anderes benutzt; '' sonst.</summary>
function NoteOf(ALayout: TClassLayout; AId: Integer; const AChosen: TArray<Integer>): string;
var
  mUsed: Integer;
  mOthers: TArray<string>;
  mTouches: Boolean;
begin
  mOthers := nil;
  mTouches := False;
  for mUsed in UsesOf(ALayout, AId) do
  begin
    if Has(AChosen, mUsed) then
    begin
      mTouches := True;
    end
    else if not MatchText(ALayout.Members[mUsed].Name, mOthers) then
    begin
      mOthers := mOthers + [ALayout.Members[mUsed].Name];
    end;
  end;
  Result := '';
  if mTouches and (mOthers <> nil) then
  begin
    Result := cTexts[TEditingExtractClassText.AlsoUses].Fmt([string.Join(', ', mOthers)]);
  end;
end;

function CandidatesOf(ALayout: TClassLayout): TArray<TExtractClassCandidate>;
var
  mTransfer: TTransferCandidate;
  mItem: TExtractClassCandidate;
  mReason: string;
begin
  Result := nil;
  for mTransfer in TMemberTransfer.Candidates(ALayout) do
  begin
    mItem := Default(TExtractClassCandidate);
    mItem.Item := mTransfer;
    mItem.Item.CanAbstract := False;
    if mItem.Item.Enabled then
    begin
      mReason := CandidateBlocker(ALayout.Members[mTransfer.Id]);
      mItem.Item.Enabled := mReason = '';
      mItem.Item.Reason := mReason;
    end;
    Result := Result + [mItem];
  end;
end;

/// <summary>Freier Name: AName, sonst mit Zahl ab 2.</summary>
function FreeTypeName(const AName: string; const ANameInUse: TNameInUse): string;
var
  mNumber: Integer;
begin
  Result := AName;
  mNumber := 2;
  while Assigned(ANameInUse) and ANameInUse(Result) and (mNumber < 100) do
  begin
    Result := AName + IntToStr(mNumber);
    Inc(mNumber);
  end;
end;

/// <summary>Letztes Wort in CamelCase (TKundenAdresse → Adresse).</summary>
function LastWord(const AName: string): string;
var
  mIndex: Integer;
begin
  for mIndex := Length(AName) downto 2 do
  begin
    if CharInSet(AName[mIndex], ['A'..'Z']) and CharInSet(AName[mIndex - 1], ['a'..'z', '0'..'9']) then
    begin
      Exit(Copy(AName, mIndex, MaxInt));
    end;
  end;
  Result := TTextNames.WithoutTypePrefix(AName);
end;

/// <summary>Vorschläge: TKunde mit Feld FStrasse an der Stelle → TKundeStrasse und FStrasse… bzw. TKundePart
/// und FPart.</summary>
procedure SuggestNames(ALayout: TClassLayout; ASeed: Integer; const ANameInUse: TNameInUse;
  var AInfo: TExtractClassInfo);
var
  mWord: string;
begin
  mWord := 'Part';
  if ASeed >= 0 then
  begin
    mWord := ALayout.Members[ASeed].Name;
    if (Length(mWord) > 1) and CharInSet(mWord[1], ['F', 'f']) and CharInSet(mWord[2], ['A'..'Z']) then
    begin
      mWord := Copy(mWord, 2, MaxInt);
    end;
    mWord := UpperCase(Copy(mWord, 1, 1)) + Copy(mWord, 2, MaxInt);
  end;
  AInfo.SuggestedName := FreeTypeName('T' + TTextNames.WithoutTypePrefix(ALayout.Name) + mWord, ANameInUse);
  AInfo.SuggestedField := 'F' + LastWord(AInfo.SuggestedName);
  if ALayout.Find(AInfo.SuggestedField) <> nil then
  begin
    AInfo.SuggestedField := 'F' + TTextNames.WithoutTypePrefix(AInfo.SuggestedName);
  end;
  while ALayout.Find(AInfo.SuggestedField) <> nil do
  begin
    AInfo.SuggestedField := AInfo.SuggestedField + '_';
  end;
end;

procedure FillChecks(ALayout: TClassLayout; ASeed: Integer; var AInfo: TExtractClassInfo);
var
  mChosen: TArray<Integer>;
  mIndex: Integer;
begin
  mChosen := SeedOf(ALayout, AInfo.Candidates, ASeed);
  if mChosen = nil then
  begin
    Exit;
  end;
  Close(ALayout, AInfo.Candidates, mChosen);
  for mIndex := 0 to High(AInfo.Candidates) do
  begin
    AInfo.Candidates[mIndex].Checked := Has(mChosen, AInfo.Candidates[mIndex].Item.Id);
    if not AInfo.Candidates[mIndex].Checked then
    begin
      AInfo.Candidates[mIndex].Note := NoteOf(ALayout, AInfo.Candidates[mIndex].Item.Id, mChosen);
    end;
  end;
end;

function HasEnabled(const ACandidates: TArray<TExtractClassCandidate>): Boolean;
var
  mItem: TExtractClassCandidate;
begin
  for mItem in ACandidates do
  begin
    if mItem.Item.Enabled then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

end.
