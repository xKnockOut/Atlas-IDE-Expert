/// <summary>Regel magic-number: Zahl ohne Namen im Code.</summary>
/// <remarks>
/// Zahlenliteral in Anweisungen außerhalb von const, Typen und Array-Grenzen, nicht in der Option "allowed" (#937;
/// Standard aus, niedrige Konfidenz). Korrektur: „Konstante einführen“ (#50). Still bei Zahlen, die für sich sprechen:
/// DPI-Basis 96 in MulDiv, volle Bitmasken ($FF, $FFFF, $FFFFFFFF), Zeiteinheiten 24, 60, 1000, 3600 in *, /, div, mod
/// und Argumente von Aufrufen in einem Array-Literal, deren Argumente alle Zahlen sind (Punktlisten wie
/// [P(3.5, 1.5), P(9.5, 1.5)]).
/// Gehört zu Rules.Internals.Builtin.Style; angemeldet wird sie dort in RegisterStyleRules.
/// </remarks>
unit Rules.Internals.Builtin.Style.MagicNumber;

interface

uses
  Rules.Contract;

type
  TMagicNumberRule = class(TInterfacedObject, IRule)
  public const
    cDefaultAllowed: array[0..5] of Double = (0, 1, -1, 2, 10, 100);
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.Checks.Contract.Refactorings,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Style.Shared,
  Atlas.Common.Severity.Contract;

{ TMagicNumberRule }
function TMagicNumberRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('magic-number', TRuleSeverity.Hint, cTexts[TStyleText.MagicTitle].Text);
end;

type
  /// <summary>Ein Lauf von TMagicNumberRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TMagicNumberScan = record
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FAllowed: TArray<Double>;
    FSettings: TFormatSettings;
    /// <summary>„Konstante extrahieren“ des Laufs, beim ersten Literal angelegt; nil ohne Refactorings.</summary>
    FExtractor: ICheckConstantExtraction;
    function Text(ANode: TSyntaxNode): string;
    function NumberValue(const ALiteral: string; out AValue: Double): Boolean;
    function IsAllowed(AValue: Double): Boolean;
    function IsNumberNode(ANode: TSyntaxNode): Boolean;
    function AllNumberArguments(ACall: TSyntaxNode): Boolean;
    function SpeaksForItself(ANode: TSyntaxNode; AValue: Double): Boolean;
    procedure CheckLiteral(ALiteral: TSyntaxNode);
    procedure Visit(ANode: TSyntaxNode; AInBody: Boolean);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TMagicNumberScan }
constructor TMagicNumberScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  FContext := AContext;
  FReport := AReport;
end;

function TMagicNumberScan.Text(ANode: TSyntaxNode): string;
begin
  Result := Trim(Copy(FContext.Text, ANode.StartOffset + 1, ANode.EndOffset - ANode.StartOffset));
end;

// Wert eines Zahlenliterals (dezimal, $hex, Gleitkomma); False bei Strings und Zeichen (#13).
function TMagicNumberScan.NumberValue(const ALiteral: string; out AValue: Double): Boolean;
var
  mHex: Int64;
begin
  Result := False;
  if ALiteral = '' then
  begin
    Exit;
  end;
  if ALiteral[1] = '$' then
  begin
    Result := TryStrToInt64(ALiteral, mHex);
    AValue := mHex;
  end
  else if CharInSet(ALiteral[1], ['0'..'9']) then
  begin
    Result := TryStrToFloat(ALiteral, AValue, FSettings);
  end;
end;

function TMagicNumberScan.IsAllowed(AValue: Double): Boolean;
var
  mValue: Double;
begin
  for mValue in FAllowed do
  begin
    if SameValue(mValue, AValue) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

// Zahl als Literal (auch negativ)?
function TMagicNumberScan.IsNumberNode(ANode: TSyntaxNode): Boolean;
var
  mValue: Double;
begin
  if (ANode.Kind = TSyntaxKind.UnaryExpr) and (ANode.Name = '-') and (ANode.ChildCount = 1) then
  begin
    ANode := ANode[0];
  end;
  Result := (ANode.Kind = TSyntaxKind.Literal) and NumberValue(Text(ANode), mValue);
end;

// Element einer Punktliste: Aufruf in einem Array-Literal mit mindestens zwei Argumenten, die alle Zahlen sind
// ([P(3.5, 1.5), P(9.5, 1.5)]). SetBounds(12, 9, 360, 23) allein zählt nicht: Pixelwerte brauchen Namen.
function TMagicNumberScan.AllNumberArguments(ACall: TSyntaxNode): Boolean;
var
  mIndex: Integer;
begin
  Result := (ACall.ChildCount >= 3) and (ACall.Parent <> nil) and (ACall.Parent.Kind = TSyntaxKind.SetConstructor);
  for mIndex := 1 to ACall.ChildCount - 1 do
  begin
    Result := Result and IsNumberNode(ACall[mIndex]);
  end;
end;

// Zahlen, die für sich sprechen (siehe Kopf der Unit). SameValue nur mit Double-Werten: Mit einem
// Ganzzahl-Argument wählt FPC die Single-Überladung, dann gälte 65536 als $FFFF.
function TMagicNumberScan.SpeaksForItself(ANode: TSyntaxNode; AValue: Double): Boolean;
const
  cFullMasks: array[0..2] of Double = (255, 65535, 4294967295);
  cTimeUnits: array[0..3] of Double = (24, 60, 1000, 3600);
  cDpiBase: Double = 96;
var
  mParent: TSyntaxNode;

  function OneOf(const AValues: array of Double): Boolean;
  var
    mValue: Double;
  begin
    Result := False;
    for mValue in AValues do
    begin
      Result := Result or SameValue(AValue, mValue);
    end;
  end;

begin
  if StartsText('$', Text(ANode)) and OneOf(cFullMasks) then
  begin
    Exit(True);
  end;
  mParent := ANode.Parent;
  if mParent = nil then
  begin
    Exit(False);
  end;
  if mParent.Kind = TSyntaxKind.Call then
  begin
    Result := (SameText(mParent.Name, 'MulDiv') and SameValue(AValue, cDpiBase)) or AllNumberArguments(mParent);
  end
  else
  begin
    Result := (mParent.Kind = TSyntaxKind.BinaryExpr) and MatchText(mParent.Name, ['*', '/', 'div', 'mod']) and
      OneOf(cTimeUnits);
  end;
end;

procedure TMagicNumberScan.CheckLiteral(ALiteral: TSyntaxNode);
var
  mNode: TSyntaxNode;
  mValue: Double;
  mAction: TCodeAction;
  mFixes: TArray<TRuleFix>;
begin
  if not NumberValue(Text(ALiteral), mValue) then
  begin
    Exit;
  end;
  mNode := ALiteral;
  // -5: das Vorzeichen gehört zur Zahl.
  if (mNode.Parent <> nil) and (mNode.Parent.Kind = TSyntaxKind.UnaryExpr) and (mNode.Parent.Name = '-') and
    (mNode.Parent.ChildCount = 1) then
  begin
    mNode := mNode.Parent;
    mValue := -mValue;
  end;
  if IsAllowed(mValue) or SpeaksForItself(mNode, mValue) then
  begin
    Exit;
  end;
  mFixes := nil;
  if (FExtractor = nil) and (FContext.Refactorings.Extract <> nil) then
  begin
    // Name nach der Namensregel (cNewConstant), sonst meldet naming-prefix die Korrektur gleich wieder.
    FExtractor := FContext.Refactorings.Extract.ConstantExtraction(FContext.Text,
      TSyntaxTree.HandleOf(FContext.Tree), FContext.NewNames);
  end;
  if (FExtractor <> nil) and FExtractor.Run(TTextRange.Create(mNode.StartPos, mNode.EndPos), mAction) then
  begin
    mFixes := [TRuleFix.Create(cTexts[TStyleText.IntroduceConstant].Text, mAction.Edits)];
  end;
  FReport.Add(TTextRange.Create(mNode.StartPos, mNode.EndPos), cTexts[TStyleText.Magic].Fmt([Text(mNode)]),
    TRuleConfidence.Low, mFixes);
end;

procedure TMagicNumberScan.Visit(ANode: TSyntaxNode; AInBody: Boolean);
var
  mPending: TStack<TSyntaxNode>;
  mInBodies: TStack<Boolean>;
  mNode: TSyntaxNode;
  mInBody: Boolean;
  mIndex: Integer;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht); InBodies führt AInBody je Knoten mit.
  mPending := TStack<TSyntaxNode>.Create;
  mInBodies := TStack<Boolean>.Create;
  try
    mPending.Push(ANode);
    mInBodies.Push(AInBody);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      mInBody := mInBodies.Pop;
      case mNode.Kind of
        // Konstanten, Typen, Array-Grenzen und Teilbereiche haben ihren Namen schon.
        TSyntaxKind.ConstSection, TSyntaxKind.ConstDecl, TSyntaxKind.InlineConst, TSyntaxKind.TypeSection,
        TSyntaxKind.TypeDecl, TSyntaxKind.TypeReference, TSyntaxKind.ArrayType, TSyntaxKind.SubrangeType,
        TSyntaxKind.SetType, TSyntaxKind.EnumType, TSyntaxKind.VarSection, TSyntaxKind.Attribute,
        TSyntaxKind.AsmBlock, TSyntaxKind.RoutineHeader:
          Continue;
        TSyntaxKind.Block:
          mInBody := True;
        TSyntaxKind.Literal:
          if mInBody then
          begin
            CheckLiteral(mNode);
          end;
      else
        // Übrige Werte bewusst ohne Wirkung.
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
        mInBodies.Push(mInBody);
      end;
    end;
  finally
    mInBodies.Free;
    mPending.Free;
  end;
end;

procedure TMagicNumberScan.Run;
var
  mDefaults: TArray<Double>;
  mValue: Double;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  mDefaults := nil;
  for mValue in TMagicNumberRule.cDefaultAllowed do
  begin
    mDefaults := mDefaults + [mValue];
  end;
  FAllowed := TRuleOptions.Numbers(FContext.Options, 'allowed', mDefaults);
  FSettings := TFormatSettings.Invariant;
  FExtractor := nil;
  Visit(FContext.Tree.Root, False);
end;

procedure TMagicNumberRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TMagicNumberScan;
begin
  mScan := TMagicNumberScan.Create(AContext, AReport);
  mScan.Run;
end;

end.
