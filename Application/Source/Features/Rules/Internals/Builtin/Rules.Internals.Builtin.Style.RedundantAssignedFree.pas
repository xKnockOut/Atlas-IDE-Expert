/// <summary>Regel redundant-assigned-free: Assigned-Prüfung vor Free.</summary>
/// <remarks>
/// if Assigned(X) then X.Free: Free prüft selbst auf nil.
/// Gehört zu Rules.Internals.Builtin.Style; angemeldet wird sie dort in RegisterStyleRules.
/// </remarks>
unit Rules.Internals.Builtin.Style.RedundantAssignedFree;

interface

uses
  Rules.Contract;

type
  TRedundantAssignedFreeRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.TokenCursor,
  Rules.Internals.Builtin.Style.Tokens,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Style.Shared,
  Atlas.Common.Severity.Contract;

{ TRedundantAssignedFreeRule }
function TRedundantAssignedFreeRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('redundant-assigned-free', TRuleSeverity.Hint,
    cTexts[TStyleText.AssignedFreeTitle].Text);
end;

/// <summary>Passen die Tokens ab AAt zum Pfad APath (z. B. "Self.FListe")? AEnd: letztes Token.</summary>
function MatchesPath(const ATokens: TTokens; AAt: Integer; const APath: string; out AEnd: Integer): Boolean;
var
  mText: string;
begin
  mText := '';
  AEnd := AAt;
  while (AEnd <= High(ATokens)) and (Length(mText) < Length(APath)) do
  begin
    if not IsTrivia(ATokens[AEnd]) then
    begin
      mText := mText + ATokens[AEnd].Text;
    end;
    Inc(AEnd);
  end;
  Dec(AEnd);
  Result := SameText(mText, APath);
end;

type
  /// <summary>Gefundenes if Assigned(X) then …: Pfad X, letztes Token der Anweisung und die Korrektur.</summary>
  TAssignedFree = record
    Path: string;
    Last: Integer;
    Fix: string;
    Title: string;
  end;

/// <summary>Bezeichnerkette A.B.C zwischen AOpen und AClose; False bei anderem Inhalt.</summary>
function PathBetween(const ATokens: TTokens; AOpen, AClose: Integer; out APath: string): Boolean;
var
  mRun: Integer;
begin
  APath := '';
  Result := AClose > AOpen + 1;
  for mRun := AOpen + 1 to AClose - 1 do
  begin
    if IsTrivia(ATokens[mRun]) then
    begin
      Continue;
    end;
    if (ATokens[mRun].Kind = TPascalTokenKind.Identifier) or ATokens[mRun].IsSymbol('.') then
    begin
      APath := APath + ATokens[mRun].Text;
    end
    else
    begin
      Result := False;
    end;
  end;
end;

/// <summary>if Assigned(Pfad) then ab AIf; AThen: Index von then.</summary>
function AssignedCondition(const ATokens: TTokens; AIf: Integer; out APath: string; out AThen: Integer): Boolean;
var
  mAt, mOpen, mClose: Integer;
begin
  Result := False;
  APath := '';
  AThen := -1;
  mAt := NextCode(ATokens, AIf + 1);
  if (mAt > High(ATokens)) or not SameText(ATokens[mAt].Text, 'Assigned') then
  begin
    Exit;
  end;
  mOpen := NextCode(ATokens, mAt + 1);
  if (mOpen > High(ATokens)) or not ATokens[mOpen].IsSymbol('(') then
  begin
    Exit;
  end;
  mClose := MatchingParen(ATokens, mOpen);
  if (mClose < 0) or not PathBetween(ATokens, mOpen, mClose, APath) then
  begin
    Exit;
  end;
  AThen := NextCode(ATokens, mClose + 1);
  Result := (AThen <= High(ATokens)) and ATokens[AThen].IsKeyword('then');
end;

/// <summary>begin X.Free; X := nil; end ab ABegin: Korrektur FreeAndNil(X).</summary>
function FreeAndNilBlock(const ATokens: TTokens; ABegin: Integer; var AFree: TAssignedFree): Boolean;
var
  mPathEnd, mLast: Integer;
begin
  Result := False;
  if not MatchesPath(ATokens, NextCode(ATokens, ABegin + 1), AFree.Path + '.Free;' + AFree.Path + ':=nil',
    mPathEnd) then
  begin
    Exit;
  end;
  mLast := NextCode(ATokens, mPathEnd + 1);
  if (mLast <= High(ATokens)) and ATokens[mLast].IsSymbol(';') then
  begin
    mLast := NextCode(ATokens, mLast + 1);
  end;
  if (mLast > High(ATokens)) or not ATokens[mLast].IsKeyword('end') then
  begin
    Exit;
  end;
  AFree.Last := mLast;
  AFree.Fix := 'FreeAndNil(' + AFree.Path + ')';
  AFree.Title := cTexts[TStyleText.ToFreeAndNil].Text;
  Result := True;
end;

/// <summary>X.Free ab AAt: Korrektur ohne die Prüfung.</summary>
function PlainFree(const ATokens: TTokens; AAt: Integer; var AFree: TAssignedFree): Boolean;
var
  mPathEnd: Integer;
begin
  Result := MatchesPath(ATokens, AAt, AFree.Path + '.Free', mPathEnd);
  if Result then
  begin
    AFree.Last := mPathEnd;
    AFree.Fix := AFree.Path + '.Free';
    AFree.Title := cTexts[TStyleText.RemoveCheck].Text;
  end;
end;

/// <summary>if Assigned(X) then X.Free bzw. then begin X.Free; X := nil; end ab AIf, ohne else dahinter.</summary>
function AssignedFreeAt(const ATokens: TTokens; AIf: Integer; out AFree: TAssignedFree): Boolean;
var
  mThen_, mAt, mNext: Integer;
begin
  AFree := Default(TAssignedFree);
  Result := AssignedCondition(ATokens, AIf, AFree.Path, mThen_);
  if not Result then
  begin
    Exit;
  end;
  mAt := NextCode(ATokens, mThen_ + 1);
  if mAt > High(ATokens) then
  begin
    Exit(False);
  end;
  if ATokens[mAt].IsKeyword('begin') then
  begin
    Result := FreeAndNilBlock(ATokens, mAt, AFree);
  end
  else
  begin
    Result := PlainFree(ATokens, mAt, AFree);
  end;
  // if … then X.Free else … nicht anfassen.
  mNext := NextCode(ATokens, AFree.Last + 1);
  Result := Result and not ((mNext <= High(ATokens)) and ATokens[mNext].IsKeyword('else'));
end;

procedure TRedundantAssignedFreeRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mTokens: TTokens;
  mIndex: Integer;
  mFound: TAssignedFree;
  mFixes: TArray<TRuleFix>;
begin
  if AContext.Tree = nil then
  begin
    Exit;
  end;
  mTokens := AContext.Tree.Tokens;
  for mIndex := 0 to High(mTokens) do
  begin
    if mTokens[mIndex].IsKeyword('if') and AssignedFreeAt(mTokens, mIndex, mFound) then
    begin
      // Die Korrektur ersetzt den ganzen Bereich: Kommentare und Direktiven darin gingen verloren.
      mFixes := nil;
      if not HasTokenOf(mTokens, mIndex, mFound.Last, [TPascalTokenKind.Comment, TPascalTokenKind.Directive]) then
      begin
        mFixes := [TRuleFix.Create(mFound.Title, [TTextEdit.Create(RangeOf(mTokens, mIndex, mFound.Last),
          mFound.Fix)], True)];
      end;
      AReport.Add(RangeOf(mTokens, mIndex, mFound.Last), cTexts[TStyleText.AssignedFree].Text,
        TRuleConfidence.High, mFixes);
    end;
  end;
end;

end.
