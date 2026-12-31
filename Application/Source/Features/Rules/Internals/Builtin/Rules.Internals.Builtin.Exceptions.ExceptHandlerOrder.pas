/// <summary>Regel except-handler-order: allgemeiner Exception-Handler vor einem speziellen.</summary>
/// <remarks>
/// Regel except-handler-order aus Rules.Internals.Builtin.Exceptions (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Exceptions.ExceptHandlerOrder;

interface

uses
  Rules.Contract,
  Rules.Internals.Builtin.Concurrency.ThreadExecute;

type
  TExceptHandlerOrderRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Vorfahr einer bekannten RTL-, VCL- oder FireDAC-Exception; leer, wenn unbekannt.</summary>
    class function KnownParent(const AName: string): string; static;
  end;

implementation

uses
  Rules.Internals.Registry,
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Lines,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Internals.Derived,
  Atlas.Common.Semantics.Ancestry,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Fixes.Shared,
  Rules.Internals.Builtin.Exceptions.Shared,
  Atlas.Common.Severity.Contract;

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

type
  /// <summary>Ein Lauf von except-handler-order über eine Unit.</summary>
  THandlerOrderScan = class
  private
    /// <summary>Datei, Baum und Optionen der geprüften Unit.</summary>
    FContext: TRuleContext;
    /// <summary>Nimmt die Befunde auf.</summary>
    FReport: IRuleReport;
    /// <summary>Vorfahren der Klassen aus Unit und Index.</summary>
    FAncestry: TAncestry;
    /// <summary>Zeilen der Unit für die Korrektur.</summary>
    FLines: TArray<string>;
    /// <summary>Zeilenumbruch der Unit.</summary>
    FLineBreak: string;
    /// <summary>Typname des Handlers AHandler ohne Unit davor; '' ohne Typ.</summary>
    function TypeOf(AHandler: TSyntaxNode): string;
    /// <summary>Fängt ein Handler für AGeneral auch ASpecial? Über die Datei, den Index und die Tabelle bekannter
    /// Klassen.</summary>
    function Covers(const AGeneral, ASpecial: string): Boolean;
    /// <summary>Korrektur: den speziellen Handler vor den allgemeinen verschieben.</summary>
    function MoveFix(AGeneral, ASpecial: TSyntaxNode): TArray<TRuleFix>;
    /// <summary>Meldet den Handler AHandlers[AIndex], wenn ein früherer seinen Typ schon fängt.</summary>
    procedure CheckHandler(const AHandlers: TArray<TSyntaxNode>; AIndex: Integer);
    /// <summary>Prüft die Handler des except-Blocks ABlock ab dem zweiten.</summary>
    procedure CheckBlock(ABlock: TSyntaxNode);
    /// <summary>Prüft jeden except-Block unter ARoot.</summary>
    procedure Visit(ARoot: TSyntaxNode);
  public
    /// <summary>Übernimmt, was die Prüfschritte gemeinsam brauchen.</summary>
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Gibt die Hilfsobjekte des Laufs frei.</summary>
    destructor Destroy; override;
    /// <summary>Prüft die Unit und meldet die Befunde.</summary>
    procedure Run;
  end;

{ THandlerOrderScan }

constructor THandlerOrderScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
  FLines := TTextLines.SplitLines(AContext.Text, FLineBreak);
  FAncestry := TAncestry.Create(AContext.Index, TRuleDerived.UnitIndex(TRuleDerived.Open(AContext), AContext));
end;

destructor THandlerOrderScan.Destroy;
begin
  FAncestry.Free;
  inherited;
end;

function THandlerOrderScan.TypeOf(AHandler: TSyntaxNode): string;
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

function THandlerOrderScan.Covers(const AGeneral, ASpecial: string): Boolean;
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
    mParent := FAncestry.ParentOf(mCurrent);
    if (mParent = '') or SameText(mParent, 'TObject') then
    begin
      mParent := TExceptHandlerOrderRule.KnownParent(mCurrent);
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

function THandlerOrderScan.MoveFix(AGeneral, ASpecial: TSyntaxNode): TArray<TRuleFix>;
var
  mLine: Integer;
  mText: string;
begin
  Result := nil;
  if not StatementOnOwnLines(FLines, AGeneral) or not StatementOnOwnLines(FLines, ASpecial) or
    (AGeneral.EndPos.Line >= ASpecial.StartPos.Line) then
  begin
    Exit;
  end;
  mText := '';
  for mLine := ASpecial.StartPos.Line to ASpecial.EndPos.Line do
  begin
    mText := mText + FLines[mLine] + FLineBreak;
  end;
  // Der letzte Handler darf ohne Semikolon stehen; vor einem anderen braucht er eines.
  if Trim(Copy(FLines[ASpecial.EndPos.Line], ASpecial.EndPos.Character + 1, MaxInt)) = '' then
  begin
    mText := Copy(mText, 1, Length(mText) - Length(FLineBreak)) + ';' + FLineBreak;
  end;
  Result := [TRuleFix.Create(cTexts[TExceptionsText.MoveBefore].Fmt([TypeOf(ASpecial), TypeOf(AGeneral)]), [
    TTextEdit.Create(TTextRange.Create(TTextPosition.Create(AGeneral.StartPos.Line, 0),
      TTextPosition.Create(AGeneral.StartPos.Line, 0)), mText),
    TTextEdit.Create(TTextRange.Create(TTextPosition.Create(ASpecial.StartPos.Line, 0),
      TTextPosition.Create(ASpecial.EndPos.Line + 1, 0)), '')])];
end;

procedure THandlerOrderScan.CheckHandler(const AHandlers: TArray<TSyntaxNode>; AIndex: Integer);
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
      FReport.Add(mRange, cTexts[TExceptionsText.AlreadyHandled].Fmt(
        [mSpecial, AHandlers[mEarlier].StartPos.Line + 1]));
      Exit;
    end;
    if Covers(mGeneral, mSpecial) then
    begin
      FReport.Add(mRange, cTexts[TExceptionsText.AncestorHandled].Fmt([mSpecial, mGeneral,
        AHandlers[mEarlier].StartPos.Line + 1]),
        MoveFix(AHandlers[mEarlier], AHandlers[AIndex]));
      Exit;
    end;
  end;
end;

procedure THandlerOrderScan.CheckBlock(ABlock: TSyntaxNode);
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

procedure THandlerOrderScan.Visit(ARoot: TSyntaxNode);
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

procedure THandlerOrderScan.Run;
begin
  Visit(FContext.Tree.Root);
end;

{ TExceptHandlerOrderRule }
function TExceptHandlerOrderRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('except-handler-order', TRuleSeverity.Warning,
    cTexts[TExceptionsText.OrderTitle].Text);
end;

procedure TExceptHandlerOrderRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: THandlerOrderScan;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) or not ContainsText(AContext.Text, 'except') then
  begin
    Exit;
  end;
  mScan := THandlerOrderScan.Create(AContext, AReport);
  try
    mScan.Run;
  finally
    mScan.Free;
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
