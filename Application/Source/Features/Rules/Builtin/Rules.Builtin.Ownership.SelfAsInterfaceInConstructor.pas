unit Rules.Builtin.Ownership.SelfAsInterfaceInConstructor;

// Regel self-as-interface-in-constructor aus Rules.Builtin.Ownership (#3096); angemeldet wird sie dort.

interface

uses
  System.SysUtils,
  Rules.Contract;

type
  TSelfAsInterfaceInConstructorRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Ist ATypeName ein Interface nach der Namensregel (IName, auch Unit.IName, IList&lt;T&gt;)?</summary>
    class function IsInterfaceType(const AType: string): Boolean; static;
  end;

implementation

uses
  Rules.Registry,
  System.StrUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.DeclaredTypes,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.RoutineBody,
  Rules.Derived,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Semantics.Ancestry,
  Rules.Builtin.Ownership.TryFinally,
  Rules.Builtin.Ownership.TokenScan,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Trees,
  Rules.Builtin.Ownership.Shared;

const
  cSelfAsInterfaceInConstructorRuleId = 'self-as-interface-in-constructor';

type
  /// <summary>Konstruktor oder AfterConstruction, in dem Self nicht als Interface weitergegeben werden darf.</summary>
  TConstruction = record
    TypeName: string;
    /// <summary>"im Konstruktor" bzw. "in AfterConstruction".</summary>
    Where: string;
    Block: TSyntaxNode;
    /// <summary>Hat die Klasse eine eigene Referenzzählung (Fall 1)?</summary>
    Counting: Boolean;
  end;
  /// <summary>Prüft eine Datei auf self-as-interface-in-constructor.</summary>
  TSelfAsInterfaceScan = class(TOwnershipTokenScan)
  private
    FAncestry: TAncestry;
    FTypes: TDeclaredTypes;
    function SymbolsNamed(const AName: string): TArray<TIndexSymbol>;
    function MethodBody(const AClassName, AMethod: string): TSyntaxNode;
    function Declares(const AClassName, AMethod: string): Boolean;
    function ReleaseFrees(const AClassName: string): Boolean;
    function OwnCounting(const AClassName: string): Boolean;
    function ExpectsInterface(const AName: string; AIndex: Integer): Boolean;
    function TargetIsInterface(APosition: Integer): Boolean;
    function IsAsInterface(APosition: Integer): Boolean;
    function IsInterfaceCast(APosition: Integer): Boolean;
    function IsStatementEnd(APosition: Integer): Boolean;
    function IsArgument(APosition: Integer): Boolean;
    function CallOpening(AStart: Integer; out AOpen, AArgument: Integer): Boolean;
    function ArgumentExpectsInterface(APosition: Integer): Boolean;
    function PassesAsInterface(APosition: Integer): Boolean;
    function OwnLines(AStatement: TSyntaxNode): Boolean;
    function MoveFix(ABlock: TSyntaxNode; AInherited, AOffset: Integer): TArray<TRuleFix>;
    function ConstructionRoutine(ARoutine: TSyntaxNode; out AInfo: TConstruction): Boolean;
    procedure ReportSelf(const AInfo: TConstruction; APosition, AInheritedAt: Integer);
    procedure CheckRoutine(ARoutine: TSyntaxNode);
  public
    procedure Run;
  end;

{ TSelfAsInterfaceScan }
function TSelfAsInterfaceScan.SymbolsNamed(const AName: string): TArray<TIndexSymbol>;
begin
  Result := LocalAndIndexSymbols(FAncestry, FContext.Index, AName);
end;

/// <summary>Methode AMethod (z. B. _Release) als Rumpf in der Datei: 'TKlasse._Release'.</summary>
function TSelfAsInterfaceScan.MethodBody(const AClassName, AMethod: string): TSyntaxNode;
var
  mFound: TSyntaxNode;
begin
  mFound := nil;
  FContext.Tree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      if (mFound = nil) and (ANode.Kind = TSyntaxKind.RoutineDecl) and
        SameText(ANode.Name, AClassName + '.' + AMethod) and (TRoutineBody.BodyOf(ANode) <> nil) then
      begin
        mFound := ANode;
      end;
      Result := mFound = nil;
    end);
  Result := mFound;
end;

function TSelfAsInterfaceScan.Declares(const AClassName, AMethod: string): Boolean;
var
  mSymbol: TIndexSymbol;
begin
  for mSymbol in FAncestry.Local.Symbols do
  begin
    if SameText(mSymbol.Container, AClassName) and SameText(mSymbol.Name, AMethod) and
      (mSymbol.Kind in [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_]) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Gibt _Release der Klasse das Objekt selbst frei (Destroy oder Free im Rumpf)?</summary>
function TSelfAsInterfaceScan.ReleaseFrees(const AClassName: string): Boolean;
var
  mRoutine: TSyntaxNode;
  mPosition: Integer;
begin
  Result := False;
  mRoutine := MethodBody(AClassName, '_Release');
  if mRoutine = nil then
  begin
    Exit;
  end;
  mPosition := CodeAt(mRoutine.StartOffset);
  while not Result and (mPosition <= High(FCode)) and (Token(mPosition).Offset < mRoutine.EndOffset) do
  begin
    Result := IsName(mPosition, 'Destroy') or IsName(mPosition, 'Free') or IsName(mPosition, 'FreeInstance');
    Inc(mPosition);
  end;
end;

/// <summary>Eigene Referenzzählung ohne Schutz in NewInstance: Eine Klasse der Kette gibt sich in _Release frei,
/// keine überschreibt NewInstance, die Kette reicht bis TObject.</summary>
function TSelfAsInterfaceScan.OwnCounting(const AClassName: string): Boolean;
var
  mCurrent: string;
  mSteps: Integer;
begin
  Result := False;
  mCurrent := AClassName;
  for mSteps := 1 to 32 do
  begin
    if SameText(mCurrent, 'TObject') then
    begin
      Exit;
    end;
    if (mCurrent = '') or SameText(mCurrent, 'TInterfacedObject') or Declares(mCurrent, 'NewInstance') then
    begin
      Exit(False);
    end;
    if Declares(mCurrent, '_Release') and ReleaseFrees(mCurrent) then
    begin
      Result := True;
    end;
    mCurrent := FAncestry.ParentOf(mCurrent);
  end;
  Result := False;
end;

/// <summary>Parametertyp an Stelle AIndex aller Routinen namens AName: True, wenn alle bekannten ein Interface
/// erwarten (Überladungen mit TObject an der Stelle machen den Fall unsicher).</summary>
function TSelfAsInterfaceScan.ExpectsInterface(const AName: string; AIndex: Integer): Boolean;
var
  mSymbol: TIndexSymbol;
  mKnown: Boolean;
begin
  mKnown := False;
  for mSymbol in SymbolsNamed(AName) do
  begin
    if not (mSymbol.Kind in [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Routine]) or
      (Length(mSymbol.ParamTypes) <= AIndex) then
    begin
      Continue;
    end;
    if not TSelfAsInterfaceInConstructorRule.IsInterfaceType(mSymbol.ParamTypes[AIndex]) then
    begin
      Exit(False);
    end;
    mKnown := True;
  end;
  Result := mKnown;
end;

/// <summary>Typ einer Variablen oder eines Feldes vor ":= Self".</summary>
function TSelfAsInterfaceScan.TargetIsInterface(APosition: Integer): Boolean;
var
  mTarget: Integer;
  mSymbol: TIndexSymbol;
  mTypeName: string;
begin
  mTarget := APosition - 2;
  if not IsWord(mTarget) or (IsSym(mTarget - 1, '.') and not IsName(mTarget - 2, 'Self')) then
  begin
    Exit(False);
  end;
  mTypeName := FTypes.DeclaredType(Token(mTarget).Text, Token(mTarget).StartPos);
  if mTypeName = '' then
  begin
    for mSymbol in FAncestry.Local.Symbols do
    begin
      if (mSymbol.Kind in [TIndexSymbolKind.Field, TIndexSymbolKind.Variable]) and
        SameText(mSymbol.Name, Token(mTarget).Text) then
      begin
        mTypeName := mSymbol.TypeName;
      end;
    end;
  end;
  Result := TSelfAsInterfaceInConstructorRule.IsInterfaceType(mTypeName);
end;

/// <summary>Self as IX mit Self bei APosition.</summary>
function TSelfAsInterfaceScan.IsAsInterface(APosition: Integer): Boolean;
begin
  Result := IsKey(APosition + 1, 'as') and IsWord(APosition + 2) and
    TSelfAsInterfaceInConstructorRule.IsInterfaceType(Token(APosition + 2).Text);
end;

/// <summary>IX(Self) mit Self bei APosition.</summary>
function TSelfAsInterfaceScan.IsInterfaceCast(APosition: Integer): Boolean;
begin
  Result := IsSym(APosition - 1, '(') and IsSym(APosition + 1, ')') and IsWord(APosition - 2) and
    TSelfAsInterfaceInConstructorRule.IsInterfaceType(Token(APosition - 2).Text);
end;

/// <summary>Endet bei APosition eine Anweisung (";", end, else)?</summary>
function TSelfAsInterfaceScan.IsStatementEnd(APosition: Integer): Boolean;
begin
  Result := IsSym(APosition, ';') or IsKey(APosition, 'end') or IsKey(APosition, 'else');
end;

/// <summary>Steht bei APosition ein ganzes Argument, zwischen "(" oder "," und ")" oder ","?</summary>
function TSelfAsInterfaceScan.IsArgument(APosition: Integer): Boolean;
begin
  Result := (IsSym(APosition - 1, '(') or IsSym(APosition - 1, ',')) and
    (IsSym(APosition + 1, ')') or IsSym(APosition + 1, ','));
end;

/// <summary>Öffnende Klammer des Aufrufs vor AStart und Stelle des Arguments; False in einer eckigen Klammer, nach
/// ";" oder ohne Klammer.</summary>
function TSelfAsInterfaceScan.CallOpening(AStart: Integer; out AOpen, AArgument: Integer): Boolean;
var
  mDepth: Integer;
  mToken: TPascalToken;
begin
  mDepth := 0;
  AArgument := 0;
  AOpen := AStart;
  while AOpen >= 0 do
  begin
    mToken := Token(AOpen);
    if mToken.IsSymbol(')') or mToken.IsSymbol(']') then
    begin
      Inc(mDepth);
    end
    else if mToken.IsSymbol('[') or mToken.IsSymbol('(') then
    begin
      if mDepth = 0 then
      begin
        Exit(mToken.IsSymbol('('));
      end;
      Dec(mDepth);
    end
    else if (mDepth = 0) and mToken.IsSymbol(',') then
    begin
      Inc(AArgument);
    end
    else if (mDepth = 0) and mToken.IsSymbol(';') then
    begin
      Exit(False);
    end;
    Dec(AOpen);
  end;
  Result := False;
end;

/// <summary>Erwartet die Routine, der Self bei APosition als Argument übergeben wird, an der Stelle ein
/// Interface?</summary>
function TSelfAsInterfaceScan.ArgumentExpectsInterface(APosition: Integer): Boolean;
var
  mOpen, mArgument: Integer;
begin
  Result := CallOpening(APosition - 1, mOpen, mArgument) and (mOpen >= 1) and IsWord(mOpen - 1);
  if Result then
  begin
    Result := ExpectsInterface(Token(mOpen - 1).Text, mArgument);
  end;
end;

/// <summary>Wird Self an APosition als Interface weitergegeben? Self as IX, IX(Self), Aufruf mit
/// Interface-Parameter oder Zuweisung an eine Interface-Variable.</summary>
function TSelfAsInterfaceScan.PassesAsInterface(APosition: Integer): Boolean;
begin
  if IsSym(APosition - 1, '.') or IsSym(APosition + 1, '.') then
  begin
    Result := False;
  end
  else if IsAsInterface(APosition) or IsInterfaceCast(APosition) then
  begin
    Result := True;
  end
  else if IsSym(APosition - 1, ':=') and IsStatementEnd(APosition + 1) then
  begin
    Result := TargetIsInterface(APosition);
  end
  else
  begin
    Result := IsArgument(APosition) and ArgumentExpectsInterface(APosition);
  end;
end;

/// <summary>Steht die Anweisung allein auf ihren Zeilen (davor nur Einrückung, danach nur ";")?</summary>
function TSelfAsInterfaceScan.OwnLines(AStatement: TSyntaxNode): Boolean;
var
  mRest: string;
begin
  mRest := Trim(Copy(FLines[AStatement.EndPos.Line], AStatement.EndPos.Character + 1, MaxInt));
  Result := (Trim(Copy(FLines[AStatement.StartPos.Line], 1, AStatement.StartPos.Character)) = '') and
    ((mRest = '') or (mRest = ';')) and (AStatement.EndPos.Line < High(FLines));
end;

/// <summary>Korrektur: die Anweisung mit Self vor die Zeile mit inherited verschieben.</summary>
function TSelfAsInterfaceScan.MoveFix(ABlock: TSyntaxNode; AInherited, AOffset: Integer): TArray<TRuleFix>;
var
  mBefore, mMoved: TSyntaxNode;
  mLine: Integer;
  mText: string;
begin
  Result := nil;
  mBefore := TopStatement(ABlock, AInherited);
  mMoved := TopStatement(ABlock, AOffset);
  if (mBefore = nil) or (mMoved = nil) or (mBefore = mMoved) or not OwnLines(mBefore) or not OwnLines(mMoved) then
  begin
    Exit;
  end;
  mText := '';
  for mLine := mMoved.StartPos.Line to mMoved.EndPos.Line do
  begin
    mText := mText + FLines[mLine] + FLineBreak;
  end;
  Result := [TRuleFix.Create(cTexts[TOwnershipText.MoveBeforeInherited].Text, [
    TTextEdit.Create(TTextRange.Create(TTextPosition.Create(mBefore.StartPos.Line, 0),
      TTextPosition.Create(mBefore.StartPos.Line, 0)), mText),
    TTextEdit.Create(TTextRange.Create(TTextPosition.Create(mMoved.StartPos.Line, 0),
      TTextPosition.Create(mMoved.EndPos.Line + 1, 0)), '')])];
end;

/// <summary>Ist ARoutine ein Konstruktor bzw. AfterConstruction, in dem die Regel gilt? Fall 1: eigene
/// Referenzzählung; Fall 2: Nachfahren von TInterfacedObject nur in AfterConstruction nach inherited (der Schutz
/// ist dann aufgehoben).</summary>
function TSelfAsInterfaceScan.ConstructionRoutine(ARoutine: TSyntaxNode; out AInfo: TConstruction): Boolean;
var
  mFirst: Integer;
  mIsAfterConstruction: Boolean;
begin
  AInfo := Default(TConstruction);
  mFirst := CodeAt(ARoutine.StartOffset);
  if (Pos('.', ARoutine.Name) = 0) or IsKey(mFirst, 'class') then
  begin
    Exit(False);
  end;
  AInfo.TypeName := Copy(ARoutine.Name, 1, LastDelimiter('.', ARoutine.Name) - 1);
  mIsAfterConstruction := SameText(Copy(ARoutine.Name, LastDelimiter('.', ARoutine.Name) + 1, MaxInt),
    'AfterConstruction');
  Result := IsKey(mFirst, 'constructor') or mIsAfterConstruction;
  if Result then
  begin
    AInfo.Block := TRoutineBody.BodyOf(ARoutine);
    Result := AInfo.Block <> nil;
  end;
  if Result then
  begin
    AInfo.Counting := OwnCounting(AInfo.TypeName);
    Result := AInfo.Counting or
      (mIsAfterConstruction and FAncestry.DescendsFrom(AInfo.TypeName, 'TInterfacedObject'));
  end;
  AInfo.Where := cTexts[TOwnershipText.InAfterConstruction].Text;
  if IsKey(mFirst, 'constructor') then
  begin
    AInfo.Where := cTexts[TOwnershipText.InConstructor].Text;
  end;
end;

procedure TSelfAsInterfaceScan.ReportSelf(const AInfo: TConstruction; APosition, AInheritedAt: Integer);
begin
  if AInfo.Counting then
  begin
    FReport.Add(TTextRange.Create(Token(APosition).StartPos, Token(APosition).EndPos),
      cTexts[TOwnershipText.SelfInterface].Fmt([AInfo.Where, AInfo.TypeName]));
  end
  else if AInheritedAt >= 0 then
  begin
    FReport.Add(TTextRange.Create(Token(APosition).StartPos, Token(APosition).EndPos),
      cTexts[TOwnershipText.SelfAfterConstruction].Text,
      MoveFix(AInfo.Block, Token(AInheritedAt).Offset, Token(APosition).Offset));
  end;
end;

procedure TSelfAsInterfaceScan.CheckRoutine(ARoutine: TSyntaxNode);
var
  mInfo: TConstruction;
  mPosition, mInheritedAt: Integer;
begin
  if not ConstructionRoutine(ARoutine, mInfo) then
  begin
    Exit;
  end;
  mInheritedAt := -1;
  mPosition := CodeAt(mInfo.Block.StartOffset);
  while (mPosition <= High(FCode)) and (Token(mPosition).Offset < mInfo.Block.EndOffset) do
  begin
    if (mInheritedAt < 0) and IsKey(mPosition, 'inherited') then
    begin
      mInheritedAt := mPosition;
    end;
    if IsName(mPosition, 'Self') and PassesAsInterface(mPosition) and
      (TRoutineBody.RoutineAt(FContext.Tree, Token(mPosition).Offset) = ARoutine) then
    begin
      ReportSelf(mInfo, mPosition, mInheritedAt);
    end;
    Inc(mPosition);
  end;
end;

procedure TSelfAsInterfaceScan.Run;
var
  mRoutines: TArray<TSyntaxNode>;
  mRoutine: TSyntaxNode;
begin
  mRoutines := nil;
  FContext.Tree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      if ANode.Kind = TSyntaxKind.RoutineDecl then
      begin
        mRoutines := mRoutines + [ANode];
      end;
      Result := True;
    end);
  FAncestry := TAncestry.Create(FContext.Index, TRuleDerived.UnitIndex(TRuleDerived.Open(FContext), FContext));
  FTypes := TDeclaredTypes.Create(FContext.Tree, FContext.Text);
  try
    for mRoutine in mRoutines do
    begin
      CheckRoutine(mRoutine);
    end;
  finally
    FreeAndNil(FTypes);
    FreeAndNil(FAncestry);
  end;
end;

{ TSelfAsInterfaceInConstructorRule }
function TSelfAsInterfaceInConstructorRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cSelfAsInterfaceInConstructorRuleId, TRuleSeverity.Warning,
    cTexts[TOwnershipText.SelfInterfaceTitle].Text);
end;

procedure TSelfAsInterfaceInConstructorRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TSelfAsInterfaceScan;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) or not ContainsText(AContext.Text, 'Self') then
  begin
    Exit;
  end;
  mScan := TSelfAsInterfaceScan.Create(AContext, AReport);
  try
    mScan.Run;
  finally
    mScan.Free;
  end;
end;

class function TSelfAsInterfaceInConstructorRule.IsInterfaceType(const AType: string): Boolean;
var
  mName: string;
begin
  mName := Trim(AType);
  if Pos('<', mName) > 0 then
  begin
    mName := Copy(mName, 1, Pos('<', mName) - 1);
  end;
  mName := Copy(mName, LastDelimiter('.', mName) + 1, MaxInt);
  Result := (Length(mName) >= 2) and (mName[1] = 'I') and CharInSet(mName[2], ['A'..'Z']);
end;

end.
