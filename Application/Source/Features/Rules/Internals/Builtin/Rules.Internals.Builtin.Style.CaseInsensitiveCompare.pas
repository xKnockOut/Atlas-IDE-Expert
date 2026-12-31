/// <summary>Regel case-insensitive-compare: Vergleich über UpperCase oder LowerCase.</summary>
/// <remarks>
/// Regel case-insensitive-compare aus Rules.Internals.Builtin.Style (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Style.CaseInsensitiveCompare;

interface

uses
  Rules.Contract,
  Rules.Internals.Builtin.Style.LineLength,
  Rules.Internals.Builtin.Style.Declarations,
  Rules.Internals.Builtin.Style.BeginEnd,
  Rules.Internals.Builtin.Style.MethodOrder;

type
  TCaseInsensitiveCompareRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  Rules.Internals.Registry,
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Style.Shared,
  Atlas.Common.Severity.Contract;

type
  /// <summary>Eine Seite des Vergleichs: UpperCase(X), X.ToLower …</summary>
  TCaseSide = record
    Argument: TSyntaxNode;
    Name: string;
    Upper: Boolean;
    Locale: Boolean;
  end;

/// <summary>Wandelt ANode die Schreibweise eines Strings um? Dann beschreibt ASide die Umwandlung.</summary>
function CaseSide(ANode: TSyntaxNode; out ASide: TCaseSide): Boolean;
var
  mNode, mMember: TSyntaxNode;
begin
  ASide := Default(TCaseSide);
  mNode := TSyntaxNodes.Unparen(ANode);
  // UpperCase(X), AnsiLowerCase(X), SysUtils.UpperCase(X)
  if (mNode.Kind = TSyntaxKind.Call) and (mNode.ChildCount = 2) and MatchText(mNode.Name, ['UpperCase', 'LowerCase',
    'AnsiUpperCase', 'AnsiLowerCase']) then
  begin
    ASide.Argument := mNode[1];
    ASide.Name := mNode[0].Name;
    ASide.Upper := ContainsText(mNode.Name, 'Upper');
    ASide.Locale := StartsText('Ansi', mNode.Name);
    Exit(True);
  end;
  // X.ToUpper, X.ToLower() – die Helfer arbeiten mit Unicode wie AnsiSameText.
  mMember := mNode;
  if (mMember.Kind = TSyntaxKind.Call) and (mMember.ChildCount = 1) then
  begin
    mMember := mMember[0];
  end;
  if (mMember.Kind = TSyntaxKind.MemberAccess) and (mMember.ChildCount = 1) and
    MatchText(mMember.Name, ['ToUpper', 'ToLower']) then
  begin
    ASide.Argument := mMember[0];
    ASide.Name := mMember.Name;
    ASide.Upper := SameText(mMember.Name, 'ToUpper');
    ASide.Locale := True;
    Exit(True);
  end;
  Result := False;
end;

type
  /// <summary>Eine Prüfung einer Datei auf Vergleiche über UpperCase oder LowerCase.</summary>
  TCaseCompareScan = class
  private
    /// <summary>Datei, die geprüft wird, mit Baum und Optionen.</summary>
    FContext: TRuleContext;
    /// <summary>Nimmt die Meldungen auf.</summary>
    FReport: IRuleReport;
    /// <summary>Quelltext des Knotens ANode ohne Leerraum am Rand.</summary>
    function Text(ANode: TSyntaxNode): string;
    /// <summary>String-Literal, das die Umwandlung nicht ändert: 'ABC' bei UpperCase.</summary>
    function MatchingLiteral(ANode: TSyntaxNode; AUpper: Boolean): Boolean;
    /// <summary>Meldet den Vergleich ANode, wenn eine Seite nur zum Vergleichen umgewandelt wird.</summary>
    procedure CheckComparison(ANode: TSyntaxNode);
    /// <summary>Prüft jeden Vergleich mit = oder &lt;> unter ANode. Iterativ, denn tiefe Bäume sprengen sonst den
    /// Stapel.</summary>
    procedure Visit(ANode: TSyntaxNode);
  public
    /// <summary>Merkt sich die Datei und den Empfänger der Meldungen.</summary>
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Prüft die Datei, wenn sie einen Baum hat.</summary>
    procedure Run;
  end;

{ TCaseCompareScan }

constructor TCaseCompareScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
end;

function TCaseCompareScan.Text(ANode: TSyntaxNode): string;
begin
  Result := Trim(Copy(FContext.Text, ANode.StartOffset + 1, ANode.EndOffset - ANode.StartOffset));
end;

function TCaseCompareScan.MatchingLiteral(ANode: TSyntaxNode; AUpper: Boolean): Boolean;
var
  mNode: TSyntaxNode;
  mValue: string;
begin
  mNode := TSyntaxNodes.Unparen(ANode);
  mValue := Text(mNode);
  Result := (mNode.Kind = TSyntaxKind.Literal) and StartsStr('''', mValue);
  if not Result then
  begin
    Exit;
  end;
  if AUpper then
  begin
    Result := AnsiUpperCase(mValue) = mValue;
  end
  else
  begin
    Result := AnsiLowerCase(mValue) = mValue;
  end;
end;

procedure TCaseCompareScan.CheckComparison(ANode: TSyntaxNode);
var
  mLeft, mRight: TCaseSide;
  mHasLeft, mHasRight, mLocale: Boolean;
  mFirst, mSecond, mName, mSameName, mReplacement: string;
begin
  if ANode.ChildCount <> 2 then
  begin
    Exit;
  end;
  mHasLeft := CaseSide(ANode[0], mLeft);
  mHasRight := CaseSide(ANode[1], mRight);
  if mHasLeft and mHasRight then
  begin
    // UpperCase(A) = LowerCase(B) ist ein anderer Fehler.
    if mLeft.Upper <> mRight.Upper then
    begin
      Exit;
    end;
    mFirst := Text(mLeft.Argument);
    mSecond := Text(mRight.Argument);
    mName := mLeft.Name;
    mLocale := mLeft.Locale or mRight.Locale;
  end
  else if mHasLeft and MatchingLiteral(ANode[1], mLeft.Upper) then
  begin
    mFirst := Text(mLeft.Argument);
    mSecond := Text(TSyntaxNodes.Unparen(ANode[1]));
    mName := mLeft.Name;
    mLocale := mLeft.Locale;
  end
  else if mHasRight and MatchingLiteral(ANode[0], mRight.Upper) then
  begin
    mFirst := Text(mRight.Argument);
    mSecond := Text(TSyntaxNodes.Unparen(ANode[0]));
    mName := mRight.Name;
    mLocale := mRight.Locale;
  end
  else
  begin
    Exit;
  end;
  if mLocale then
  begin
    mSameName := 'AnsiSameText';
  end
  else
  begin
    mSameName := 'SameText';
  end;
  mReplacement := mSameName + '(' + mFirst + ', ' + mSecond + ')';
  if ANode.Name = '<>' then
  begin
    mReplacement := 'not ' + mReplacement;
  end;
  FReport.Add(TTextRange.Create(ANode.StartPos, ANode.EndPos), cTexts[TStyleText.CaseCompare].Fmt([mName, mSameName]),
    TRuleConfidence.High,
    [TRuleFix.Create(cTexts[TStyleText.ReplaceWith].Fmt([mReplacement]),
      [TTextEdit.Create(TTextRange.Create(ANode.StartPos,
    ANode.EndPos), mReplacement)])]);
end;

procedure TCaseCompareScan.Visit(ANode: TSyntaxNode);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind = TSyntaxKind.BinaryExpr) and ((mNode.Name = '=') or (mNode.Name = '<>')) then
      begin
        CheckComparison(mNode);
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

procedure TCaseCompareScan.Run;
begin
  if (FContext.Tree <> nil) and (FContext.Tree.Root <> nil) then
  begin
    Visit(FContext.Tree.Root);
  end;
end;

{ TCaseInsensitiveCompareRule }
function TCaseInsensitiveCompareRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('case-insensitive-compare', TRuleSeverity.Hint,
    cTexts[TStyleText.CaseCompareTitle].Text);
end;

procedure TCaseInsensitiveCompareRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TCaseCompareScan;
begin
  mScan := TCaseCompareScan.Create(AContext, AReport);
  try
    mScan.Run;
  finally
    mScan.Free;
  end;
end;

end.
