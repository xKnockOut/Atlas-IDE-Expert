unit Rules.Builtin.Exceptions.ExceptHandlerOrder;

// Regel except-handler-order aus Rules.Builtin.Exceptions (#3096); angemeldet wird sie dort.

interface

uses
  Rules.Contract,
  Rules.Builtin.Concurrency.ThreadExecute;

type
  TExceptHandlerOrderRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Vorfahr einer bekannten RTL-, VCL- oder FireDAC-Exception; leer, wenn unbekannt.</summary>
    class function KnownParent(const AName: string): string; static;
  end;

implementation

uses
  Rules.Registry,
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Text.Lines,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Derived,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Semantics.Ancestry,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Trees,
  Rules.Builtin.Exceptions.Shared;

const
  // Vorfahren bekannter RTL-, VCL- und FireDAC-Exceptions (Klasse=Vorfahr), wenn der Index sie nicht kennt.
  cKnownExceptionParents: array[0..39] of string = (
    'EAbort=Exception', 'EConvertError=Exception', 'EInOutError=Exception', 'EOSError=Exception',
    'EInvalidCast=Exception', 'EInvalidPointer=EHeapException', 'EOutOfMemory=EHeapException',
    'EHeapException=Exception', 'EExternal=Exception', 'EAccessViolation=EExternal', 'EIntError=EExternal',
    'EDivByZero=EIntError', 'ERangeError=EIntError', 'EIntOverflow=EIntError', 'EMathError=EExternal',
    'EInvalidOp=EMathError', 'EZeroDivide=EMathError', 'EOverflow=EMathError', 'EUnderflow=EMathError',
    'EArgumentException=Exception', 'EArgumentOutOfRangeException=EArgumentException',
    'EArgumentNilException=EArgumentException', 'ENotImplemented=Exception', 'ENotSupportedException=Exception',
    'EListError=Exception', 'EStringListError=EListError', 'EStreamError=Exception',
    'EFileStreamError=EStreamError', 'EFOpenError=EFileStreamError', 'EFCreateError=EFileStreamError',
    'EFilerError=EStreamError', 'EReadError=EFilerError', 'EWriteError=EFilerError',
    'EVariantError=Exception', 'EDatabaseError=Exception', 'EFDException=EDatabaseError',
    'EFDDBEngineException=EFDException', 'EEncodingError=Exception', 'EJSONException=Exception',
    'EComponentError=Exception');

{ TExceptHandlerOrderRule }
function TExceptHandlerOrderRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('except-handler-order', TRuleSeverity.Warning,
    cTexts[TExceptionsText.OrderTitle].Text);
end;

procedure TExceptHandlerOrderRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mAncestry: TAncestry;
  mLines: TArray<string>;
  mLineBreak: string;

  function TypeOf(AHandler: TSyntaxNode): string;
  var
    mReference: TSyntaxNode;
  begin
    Result := '';
    mReference := AHandler.FindChild(TSyntaxKind.TypeReference);
    if mReference <> nil then
    begin
      Result := Copy(mReference.Name, LastDelimiter('.', mReference.Name) + 1, MaxInt);
    end;
  end;

  // Fängt ein Handler für AGeneral auch ASpecial? Über die Datei, den Index und die Tabelle bekannter Klassen.
  function Covers(const AGeneral, ASpecial: string): Boolean;
  var
    mCurrent, mParent: string;
    mSteps: Integer;
  begin
    if SameText(AGeneral, 'TObject') then
    begin
      Exit(True);
    end;
    // Alles, was als Exception ausgelöst wird, erbt in der Praxis von Exception.
    if SameText(AGeneral, 'Exception') and not SameText(ASpecial, 'TObject') then
    begin
      Exit(True);
    end;
    mCurrent := ASpecial;
    for mSteps := 1 to 16 do
    begin
      mParent := mAncestry.ParentOf(mCurrent);
      if (mParent = '') or SameText(mParent, 'TObject') then
      begin
        mParent := KnownParent(mCurrent);
      end;
      if mParent = '' then
      begin
        Exit(False);
      end;
      if SameText(mParent, AGeneral) then
      begin
        Exit(True);
      end;
      mCurrent := mParent;
    end;
    Result := False;
  end;

  // Steht der Handler allein auf seinen Zeilen (davor Einrückung, danach höchstens ";")?
  function OwnLines(AHandler: TSyntaxNode): Boolean;
  var
    mRest: string;
  begin
    mRest := Trim(Copy(mLines[AHandler.EndPos.Line], AHandler.EndPos.Character + 1, MaxInt));
    Result := (Trim(Copy(mLines[AHandler.StartPos.Line], 1, AHandler.StartPos.Character)) = '') and
      ((mRest = '') or (mRest = ';')) and (AHandler.EndPos.Line < High(mLines));
  end;

  // Korrektur: den speziellen Handler vor den allgemeinen verschieben.
  function MoveFix(AGeneral, ASpecial: TSyntaxNode): TArray<TRuleFix>;
  var
    mLine: Integer;
    mText: string;
  begin
    Result := nil;
    if not OwnLines(AGeneral) or not OwnLines(ASpecial) or (AGeneral.EndPos.Line >= ASpecial.StartPos.Line) then
    begin
      Exit;
    end;
    mText := '';
    for mLine := ASpecial.StartPos.Line to ASpecial.EndPos.Line do
    begin
      mText := mText + mLines[mLine] + mLineBreak;
    end;
    // Der letzte Handler darf ohne Semikolon stehen; vor einem anderen braucht er eines.
    if Trim(Copy(mLines[ASpecial.EndPos.Line], ASpecial.EndPos.Character + 1, MaxInt)) = '' then
    begin
      mText := Copy(mText, 1, Length(mText) - Length(mLineBreak)) + ';' + mLineBreak;
    end;
    Result := [TRuleFix.Create(cTexts[TExceptionsText.MoveBefore].Fmt([TypeOf(ASpecial), TypeOf(AGeneral)]), [
      TTextEdit.Create(TTextRange.Create(TTextPosition.Create(AGeneral.StartPos.Line, 0),
        TTextPosition.Create(AGeneral.StartPos.Line, 0)), mText),
      TTextEdit.Create(TTextRange.Create(TTextPosition.Create(ASpecial.StartPos.Line, 0),
        TTextPosition.Create(ASpecial.EndPos.Line + 1, 0)), '')])];
  end;

  // Meldet den Handler AHandlers[AIndex], wenn ein früherer seinen Typ schon fängt.
  procedure CheckHandler(const AHandlers: TArray<TSyntaxNode>; AIndex: Integer);
  var
    mEarlier: Integer;
    mGeneral, mSpecial: string;
    mRange: TTextRange;
    mReference: TSyntaxNode;
  begin
    mSpecial := TypeOf(AHandlers[AIndex]);
    if mSpecial = '' then
    begin
      Exit;
    end;
    for mEarlier := 0 to AIndex - 1 do
    begin
      mGeneral := TypeOf(AHandlers[mEarlier]);
      if mGeneral = '' then
      begin
        Continue;
      end;
      mReference := AHandlers[AIndex].FindChild(TSyntaxKind.TypeReference);
      mRange := TTextRange.Create(mReference.StartPos, mReference.EndPos);
      if SameText(mGeneral, mSpecial) then
      begin
        AReport.Add(mRange, cTexts[TExceptionsText.AlreadyHandled].Fmt(
          [mSpecial, AHandlers[mEarlier].StartPos.Line + 1]));
        Exit;
      end;
      if Covers(mGeneral, mSpecial) then
      begin
        AReport.Add(mRange, cTexts[TExceptionsText.AncestorHandled].Fmt([mSpecial, mGeneral,
          AHandlers[mEarlier].StartPos.Line + 1]),
          MoveFix(AHandlers[mEarlier], AHandlers[AIndex]));
        Exit;
      end;
    end;
  end;

  procedure CheckBlock(ABlock: TSyntaxNode);
  var
    mHandlers: TArray<TSyntaxNode>;
    mIndex: Integer;
  begin
    mHandlers := nil;
    for mIndex := 0 to ABlock.ChildCount - 1 do
    begin
      if ABlock[mIndex].Kind = TSyntaxKind.ExceptionHandler then
      begin
        mHandlers := mHandlers + [ABlock[mIndex]];
      end;
    end;
    for mIndex := 1 to High(mHandlers) do
    begin
      CheckHandler(mHandlers, mIndex);
    end;
  end;

  procedure Visit(ARoot: TSyntaxNode);
  var
    mIndex: Integer;
    mNode: TSyntaxNode;
    mPending: TStack<TSyntaxNode>;
  begin
    // Iterativ (tiefe Bäume sprengen den Stapel nicht).
    mPending := TStack<TSyntaxNode>.Create;
    try
      mPending.Push(ARoot);
      while mPending.Count > 0 do
      begin
        mNode := mPending.Pop;
        if mNode.Kind = TSyntaxKind.ExceptBlock then
        begin
          CheckBlock(mNode);
        end;
        for mIndex := mNode.ChildCount - 1 downto 0 do
        begin
          mPending.Push(mNode[mIndex]);
        end;
      end;
    finally
      mPending.Free;
    end;
  end;

begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) or not ContainsText(AContext.Text, 'except') then
  begin
    Exit;
  end;
  mLines := TTextLines.SplitLines(AContext.Text, mLineBreak);
  mAncestry := TAncestry.Create(AContext.Index, TRuleDerived.UnitIndex(TRuleDerived.Open(AContext), AContext));
  try
    Visit(AContext.Tree.Root);
  finally
    mAncestry.Free;
  end;
end;

class function TExceptHandlerOrderRule.KnownParent(const AName: string): string;
var
  mEntry: string;
begin
  for mEntry in cKnownExceptionParents do
  begin
    if SameText(Copy(mEntry, 1, Pos('=', mEntry) - 1), AName) then
    begin
      Exit(Copy(mEntry, Pos('=', mEntry) + 1, MaxInt));
    end;
  end;
  Result := '';
end;

end.
