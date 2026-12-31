/// <summary>Regeln für harte Typumwandlungen T(X), wenn beide Typen sicher bekannt sind.</summary>
/// <remarks>
/// Regeln für harte Typumwandlungen T(X) (Gruppe „Fehler finden“).
/// Den Typ von X liefert TNameResolver.NodeType über TTypedScope; gemeldet wird
/// nur, wenn beide Typen sicher bekannt sind und ihre Deklarationen immer mit
/// der Stelle übersetzt werden:
///   unrelated-class-cast
///                     TButton(mEdit) mit einer Klasse als Ziel und einer Klasse
///                     als statischem Typ von mEdit, die weder Vorfahr noch
///                     Nachfahr voneinander sind (#1129). Die Umwandlung prüft
///                     nichts; der Zugriff zeigt auf ein Objekt mit anderem
///                     Aufbau. Gemeldet wird nur, wenn beide Vererbungsketten bis
///                     TObject bekannt sind. Still bleiben Interfaces, Zeiger,
///                     Klassenreferenzen (class of), TObject als Quelle sowie der
///                     Zugriffsklassen-Trick: Das Ziel und seine Vorfahren bis zu
///                     einem gemeinsamen Vorfahren deklarieren weder Felder noch
///                     neue virtuelle Methoden (THackControl = class(TControl)),
///                     der Aufbau ist also derselbe. Option allowTypes erlaubt
///                     weitere Typen bzw. Paare "Quelle=Ziel". Korrektur:
///                     (mEdit as TButton).
///   redundant-cast    TStringList(FZeilen) bzw. FZeilen as TStringList, wenn
///                     FZeilen schon als TStringList deklariert ist (#1139),
///                     sowie TObject(FStrom).Free (Option checkFree): Free ruft
///                     den virtuellen Destruktor und braucht keine Umwandlung.
///                     Gleich heißt: derselbe aufgelöste Typ und derselbe Name in
///                     der Deklaration der Quelle; Aliase (TFarbe = Integer)
///                     bleiben stumm, ebenso Konstanten, Routinen ohne Aufruf,
///                     überladene Routinen als Quelle, Argumente von Aufrufen,
///                     deren Ziel nicht genau eine bekannte Routine ist (die
///                     Umwandlung kann die Überladung wählen), Interfaces bei
///                     as (QueryInterface) und Free, das eine Klasse der Kette
///                     neu deklariert. Korrektur: die Umwandlung entfernen.
/// </remarks>
unit Rules.Internals.Builtin.Casts;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry;

const
  cUnrelatedClassCastRuleId = 'unrelated-class-cast';
  cRedundantCastRuleId = 'redundant-cast';

type
  TUnrelatedClassCastRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Erlaubt die Option allowTypes die Umwandlung von ASource nach ATarget? Einträge sind Typnamen
    /// (Quelle oder Ziel) oder Paare "Quelle=Ziel", ohne Groß-/Kleinschreibung, mit oder ohne Unit-Präfix.
    /// </summary>
    class function Allowed(const AAllowTypes: TArray<string>; const ASource, ATarget: string): Boolean; static;
  end;

  TRedundantCastRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Trägt die Regeln TUnrelatedClassCastRule und TRedundantCastRule in ARegistry ein.</summary>
procedure RegisterCastRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Configuration.RuleOptions,
  Rules.Internals.TypedScope,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Names,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TCastsText = (UnrelatedTitle, Unrelated, CastTo, RedundantTitle, RemoveCast, AlreadyType, FreeVirtual);

const
  cTexts: array[TCastsText] of TAtlasText = (
    (De: 'Harte Umwandlung zwischen nicht verwandten Klassen'; En: 'Hard cast between unrelated classes'),
    (De: '%s und %s sind nicht verwandt: Die Umwandlung zeigt auf ein Objekt mit anderem Aufbau.';
     En: '%s and %s are not related: the cast points to an object with a different layout.'),
    (De: 'In %s umwandeln'; En: 'Cast to %s'),
    (De: 'Überflüssige Typumwandlung'; En: 'Redundant type cast'),
    (De: 'Umwandlung entfernen'; En: 'Remove cast'),
    (De: '%s ist schon %s: Die Umwandlung ist überflüssig.'; En: '%s already is %s: the cast is redundant.'),
    (De: 'Free ruft den virtuellen Destruktor: Die Umwandlung von %s nach %s ist überflüssig.';
     En: 'Free calls the virtual destructor: the cast from %s to %s is redundant.'));

{$SCOPEDENUMS OFF}

const
  // Längste Vererbungskette, die die Regel verfolgt.
  cMaxChain = 64;

/// <summary>Ist ASymbol eine Klassenreferenz (class of)? Der Index führt sie als ClassType ohne Vorfahren.
/// </summary>
function IsClassReference(const ASymbol: TResolvedSymbol): Boolean;
var
  mText: string;
  mEqual: Integer;
begin
  mText := LowerCase(ASymbol.Signature);
  mEqual := Pos('=', mText);
  Result := (mEqual > 0) and StartsStr('class of', Trim(Copy(mText, mEqual + 1, MaxInt)));
end;

/// <summary>Echte Klasse (kein Interface, keine Klassenreferenz, kein generischer Parameter).</summary>
function IsPlainClass(const ASymbol: TResolvedSymbol): Boolean;
begin
  Result := not ASymbol.Builtin and (ASymbol.SymbolKind = TIndexSymbolKind.ClassType) and
    not IsClassReference(ASymbol) and (ASymbol.TypeParams = '');
end;

function SameType(const A, B: TResolvedSymbol): Boolean;
begin
  Result := SameText(A.QualifiedName, B.QualifiedName) and SameText(A.UnitName, B.UnitName);
end;

function IsTObject(const ASymbol: TResolvedSymbol): Boolean;
begin
  Result := SameText(ASymbol.Name, 'TObject') and ((ASymbol.UnitName = '') or SameText(ASymbol.UnitName, 'System'));
end;

/// <summary>Kette von AType bis TObject (AType zuerst); False, wenn ein Vorfahr unbekannt ist.</summary>
function ClassChain(AResolver: TNameResolver; const AType: TResolvedSymbol;
  out AChain: TArray<TResolvedSymbol>): Boolean;
var
  mCurrent, mNext: TResolvedSymbol;
  mDepth: Integer;
begin
  AChain := nil;
  mCurrent := AType;
  for mDepth := 0 to cMaxChain do
  begin
    AChain := AChain + [mCurrent];
    // Ohne Vorfahr erbt eine Klasse von TObject; TObject selbst steht ohne Index nicht im Baum.
    if IsTObject(mCurrent) or (Length(mCurrent.Ancestors) = 0) then
    begin
      Exit(True);
    end;
    if not AResolver.AncestorOf(mCurrent, mNext) or not IsPlainClass(mNext) then
    begin
      Exit(False);
    end;
    mCurrent := mNext;
  end;
  Result := False;
end;

{ TUnrelatedClassCastRule }

function TUnrelatedClassCastRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cUnrelatedClassCastRuleId, TRuleSeverity.Warning,
    cTexts[TCastsText.UnrelatedTitle].Text);
end;

type
  /// <summary>Ein Lauf von TUnrelatedClassCastRule über eine Unit: Kontext, Bericht und der gemeinsame Zustand der
  /// Prüfschritte.</summary>
  TUnrelatedClassCastScan = class
  private
    /// <summary>Geprüfte Datei mit Baum, Text und Optionen.</summary>
    FContext: TRuleContext;
    /// <summary>Nimmt die Befunde entgegen.</summary>
    FReport: IRuleReport;
    /// <summary>Auflösung der Typen in der geprüften Datei.</summary>
    FScope: TTypedScope;
    /// <summary>Erlaubte Typen und Paare aus der Option allowTypes.</summary>
    FAllowTypes: TArray<string>;
    /// <summary>Steht AType in der Vererbungskette AChain?</summary>
    function Contains(const AChain: TArray<TResolvedSymbol>; const AType: TResolvedSymbol): Boolean;
    /// <summary>Deklariert AType Felder oder neue virtuelle Methoden (ändert also den Aufbau des Objekts)? True auch,
    /// wenn die Mitglieder nicht lesbar sind.</summary>
    function ChangesLayout(const AType: TResolvedSymbol): Boolean;
    /// <summary>Zugriffsklassen-Trick: Das Ziel und seine Vorfahren bis zu einem Vorfahren der Quelle ändern den Aufbau
    /// nicht.</summary>
    function SameLayout(const ATargetChain, ASourceChain: TArray<TResolvedSymbol>): Boolean;
    /// <summary>Braucht der Ersatz "(X as T)" Klammern? Nur, wenn danach ein Zugriff folgt.</summary>
    function NeedsParens(ANode: TSyntaxNode): Boolean;
    /// <summary>T(X) mit den Klassen T (ATargetType) und X (ASourceType, nicht TObject, nicht T): Bezeichner bzw.
    /// qualifizierter Name ohne Typargumente und genau ein Argument.</summary>
    function ClassCast(ANode: TSyntaxNode; out AArgument: TSyntaxNode; out ATargetType,
      ASourceType: TResolvedSymbol): Boolean;
    /// <summary>Sind Ziel und Quelle nicht verwandt und haben einen anderen Aufbau?</summary>
    function Unrelated(const ATargetType, ASourceType: TResolvedSymbol): Boolean;
    /// <summary>Meldet die Umwandlung ANode zwischen nicht verwandten Klassen, wenn allowTypes sie nicht
    /// erlaubt.</summary>
    procedure CheckCast(ANode: TSyntaxNode);
  public
    /// <summary>Übernimmt die Eingaben und legt die Hilfsobjekte an.</summary>
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Gibt die eigenen Hilfsobjekte frei.</summary>
    destructor Destroy; override;
    /// <summary>Prüft die ganze Datei und meldet die Treffer.</summary>
    procedure Run;
  end;

{ TUnrelatedClassCastScan }

constructor TUnrelatedClassCastScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
  FAllowTypes := TRuleOptions.Strings(AContext.Options, 'allowTypes', nil);
  FScope := TTypedScope.Create(AContext);
end;

destructor TUnrelatedClassCastScan.Destroy;
begin
  FScope.Free;
  inherited;
end;

function TUnrelatedClassCastScan.Contains(const AChain: TArray<TResolvedSymbol>; const AType: TResolvedSymbol): Boolean;
var
  mItem: TResolvedSymbol;
begin
  for mItem in AChain do
  begin
    if SameType(mItem, AType) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TUnrelatedClassCastScan.ChangesLayout(const AType: TResolvedSymbol): Boolean;
var
  mUnit: TUnitIndex;
  mSymbol: TIndexSymbol;
begin
  if not FScope.Resolver.DeclaringUnit(AType, mUnit) then
  begin
    Exit(True);
  end;
  for mSymbol in mUnit.Symbols do
  begin
    if SameText(mSymbol.Container, AType.QualifiedName) and ((mSymbol.Kind = TIndexSymbolKind.Field) or
      ((mSymbol.Kind in [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_]) and
      (mSymbol.HasDirective('virtual') or mSymbol.HasDirective('dynamic')))) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TUnrelatedClassCastScan.SameLayout(const ATargetChain, ASourceChain: TArray<TResolvedSymbol>): Boolean;
var
  mItem: TResolvedSymbol;
begin
  for mItem in ATargetChain do
  begin
    if Contains(ASourceChain, mItem) then
    begin
      Exit(True);
    end;
    if ChangesLayout(mItem) then
    begin
      Exit(False);
    end;
  end;
  Result := False;
end;

function TUnrelatedClassCastScan.NeedsParens(ANode: TSyntaxNode): Boolean;
var
  mParent: TSyntaxNode;
begin
  mParent := ANode.Parent;
  Result := (mParent <> nil) and (mParent.ChildCount > 0) and (mParent[0] = ANode) and
    (mParent.Kind in [TSyntaxKind.MemberAccess, TSyntaxKind.IndexAccess, TSyntaxKind.Call,
    TSyntaxKind.Dereference]);
end;

function TUnrelatedClassCastScan.ClassCast(ANode: TSyntaxNode; out AArgument: TSyntaxNode; out ATargetType,
  ASourceType: TResolvedSymbol): Boolean;
var
  mTargetSymbol, mSourceSymbol: TResolvedSymbol;
begin
  AArgument := nil;
  ATargetType := Default(TResolvedSymbol);
  ASourceType := Default(TResolvedSymbol);
  Result := (ANode.ChildCount = 2) and (ANode[0].Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) and
    (ANode[0].FindChild(TSyntaxKind.GenericArgs) = nil);
  Result := Result and FScope.SureType(ANode, mTargetSymbol, ATargetType) and mTargetSymbol.IsType and
    IsPlainClass(ATargetType);
  if Result then
  begin
    AArgument := TSyntaxNodes.Unparen(ANode[1]);
    Result := FScope.SureType(AArgument, mSourceSymbol, ASourceType) and not mSourceSymbol.IsType and
      IsPlainClass(ASourceType);
    Result := Result and not IsTObject(ASourceType) and not SameType(ASourceType, ATargetType);
  end;
end;

function TUnrelatedClassCastScan.Unrelated(const ATargetType, ASourceType: TResolvedSymbol): Boolean;
var
  mTargetChain, mSourceChain: TArray<TResolvedSymbol>;
begin
  Result := ClassChain(FScope.Resolver, ATargetType, mTargetChain) and
    ClassChain(FScope.Resolver, ASourceType, mSourceChain);
  Result := Result and not Contains(mTargetChain, ASourceType) and not Contains(mSourceChain, ATargetType) and
    not SameLayout(mTargetChain, mSourceChain);
end;

procedure TUnrelatedClassCastScan.CheckCast(ANode: TSyntaxNode);
var
  mArgument: TSyntaxNode;
  mTargetType, mSourceType: TResolvedSymbol;
  mReplacement: string;
begin
  if not ClassCast(ANode, mArgument, mTargetType, mSourceType) or not Unrelated(mTargetType, mSourceType) or
    TUnrelatedClassCastRule.Allowed(FAllowTypes, mSourceType.QualifiedName, mTargetType.QualifiedName) then
  begin
    Exit;
  end;
  mReplacement := Format('%s as %s', [FScope.Text(mArgument), FScope.Text(ANode[0])]);
  if NeedsParens(ANode) then
  begin
    mReplacement := '(' + mReplacement + ')';
  end;
  FReport.Add(TTextRange.Create(ANode.StartPos, ANode.EndPos),
    cTexts[TCastsText.Unrelated].Fmt([mSourceType.Name, mTargetType.Name]), TRuleConfidence.High,
    [TRuleFix.Create(cTexts[TCastsText.CastTo].Fmt([mReplacement]),
    [TTextEdit.Create(TTextRange.Create(ANode.StartPos, ANode.EndPos), mReplacement)])]);
end;

procedure TUnrelatedClassCastScan.Run;
var
  mCall: TSyntaxNode;
begin
  for mCall in TSyntaxNodes.OfKind(FContext.Tree.Root, TSyntaxKind.Call) do
  begin
    CheckCast(mCall);
  end;
end;

{ TUnrelatedClassCastRule }

procedure TUnrelatedClassCastRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TUnrelatedClassCastScan;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  mScan := TUnrelatedClassCastScan.Create(AContext, AReport);
  try
    mScan.Run;
  finally
    mScan.Free;
  end;
end;

class function TUnrelatedClassCastRule.Allowed(const AAllowTypes: TArray<string>; const ASource,
  ATarget: string): Boolean;

  function SameName(const AEntry, AName: string): Boolean;
  begin
    // "Vcl.StdCtrls.TButton" passt zu "TButton" und umgekehrt.
    Result := SameText(AEntry, AName) or EndsText('.' + AEntry, AName) or EndsText('.' + AName, AEntry);
  end;

var
  mEntry, mSource, mTarget: string;
  mEqual: Integer;
begin
  for mEntry in AAllowTypes do
  begin
    mEqual := Pos('=', mEntry);
    if mEqual = 0 then
    begin
      if SameName(Trim(mEntry), ASource) or SameName(Trim(mEntry), ATarget) then
      begin
        Exit(True);
      end;
      Continue;
    end;
    mSource := Trim(Copy(mEntry, 1, mEqual - 1));
    mTarget := Trim(Copy(mEntry, mEqual + 1, MaxInt));
    if SameName(mSource, ASource) and SameName(mTarget, ATarget) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

{ TRedundantCastRule }

function TRedundantCastRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cRedundantCastRuleId, TRuleSeverity.Hint, cTexts[TCastsText.RedundantTitle].Text);
end;

type
  /// <summary>Ein Lauf von TRedundantCastRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TRedundantCastScan = record
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FScope: TTypedScope;
    FCheckFree: Boolean;
    function CastParts(ANode: TSyntaxNode; out ATypeNode, ASource: TSyntaxNode; out AIsAs: Boolean): Boolean;
    function TargetOf(ATypeNode: TSyntaxNode; out AType: TResolvedSymbol): Boolean;
    function SureSource(ASource: TSyntaxNode; out ASymbol, AType: TResolvedSymbol): Boolean;
    function InOverloadedCall(ANode: TSyntaxNode): Boolean;
    procedure Report(ANode, ASource: TSyntaxNode; const AMessage: string);
    function DeclaresFree(const AChain: TArray<TResolvedSymbol>): Boolean;
    function SameDeclared(const ASourceSymbol, ASourceType, ATargetType: TResolvedSymbol;
      ATypeNode: TSyntaxNode): Boolean;
    function SameBuiltin(const ASourceSymbol, ASourceType, ATargetType: TResolvedSymbol;
      ATypeNode: TSyntaxNode): Boolean;
    procedure CheckCast(ANode: TSyntaxNode);
    function FreeWithArguments(ANode: TSyntaxNode): Boolean;
    function PlainFree(const AType: TResolvedSymbol): Boolean;
    procedure CheckFree(ANode: TSyntaxNode);
    procedure Visit(ARoot: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TRedundantCastScan }

constructor TRedundantCastScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  FContext := AContext;
  FReport := AReport;
end;

/// <summary>Zieltyp der Umwandlung ANode: T(X) als Aufruf oder X as T; ATypeNode ist der Typname im Text,
/// ASource der umgewandelte Ausdruck.</summary>
function TRedundantCastScan.CastParts(ANode: TSyntaxNode; out ATypeNode, ASource: TSyntaxNode;
  out AIsAs: Boolean): Boolean;
begin
  ATypeNode := nil;
  ASource := nil;
  AIsAs := (ANode.Kind = TSyntaxKind.BinaryExpr) and SameText(ANode.Name, 'as') and (ANode.ChildCount = 2);
  if AIsAs then
  begin
    ATypeNode := ANode[1];
    ASource := TSyntaxNodes.Unparen(ANode[0]);
  end
  else if (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount = 2) then
  begin
    ATypeNode := ANode[0];
    ASource := TSyntaxNodes.Unparen(ANode[1]);
  end;
  Result := (ATypeNode <> nil) and (ASource <> nil) and
    (ATypeNode.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) and
    (ATypeNode.FindChild(TSyntaxKind.GenericArgs) = nil);
end;

/// <summary>Zieltyp ATypeNode der Umwandlung. Eingebaute Typen (Integer, string) und TObject ohne Index findet
/// die Auflösung nicht; sie gelten nur, wenn der Name auf nichts anderes zeigt.</summary>
function TRedundantCastScan.TargetOf(ATypeNode: TSyntaxNode; out AType: TResolvedSymbol): Boolean;
var
  mSymbol: TResolvedSymbol;
  mFound: Boolean;
begin
  if FScope.SureType(ATypeNode, mSymbol, AType) then
  begin
    Exit(mSymbol.IsType);
  end;
  if (ATypeNode.Kind <> TSyntaxKind.Identifier) or FScope.Resolver.NodeType(FContext.Tree, FScope.FileName,
    ATypeNode, mSymbol, AType, mFound) then
  begin
    Exit(False);
  end;
  AType := Default(TResolvedSymbol);
  AType.Kind := TResolvedKind.Symbol;
  AType.Name := ATypeNode.Name;
  AType.UnitName := 'System';
  AType.Builtin := True;
  AType.SymbolKind := TIndexSymbolKind.RecordType;
  if SameText(ATypeNode.Name, 'TObject') then
  begin
    AType.SymbolKind := TIndexSymbolKind.ClassType;
  end;
  Result := SameText(ATypeNode.Name, 'TObject') or TResolverText.IsBuiltinTypeName(ATypeNode.Name);
end;

/// <summary>Typ der Quelle sicher bekannt und als Wert verwendbar: keine Typen, keine Konstanten (untypisierte
/// Konstanten ändern mit der Umwandlung ihren Typ), keine überladenen Routinen, Routinen nur als Aufruf.
/// </summary>
function TRedundantCastScan.SureSource(ASource: TSyntaxNode; out ASymbol, AType: TResolvedSymbol): Boolean;
begin
  Result := FScope.SureType(ASource, ASymbol, AType) and not ASymbol.IsType and
    not (ASymbol.SymbolKind in [TIndexSymbolKind.Constant, TIndexSymbolKind.EnumMember]);
  if Result and (ASymbol.SymbolKind in [TIndexSymbolKind.Method, TIndexSymbolKind.Routine,
    TIndexSymbolKind.Constructor_]) then
  begin
    Result := (ASource.Kind = TSyntaxKind.Call) and (ASymbol.Overloads = nil) and
      (Length(ASymbol.VariantParams) <= 1);
  end;
end;

/// <summary>Steht ANode als Argument in einem Aufruf, dessen Ziel nicht genau eine Routine ist? Bei
/// Überladungen kann die Umwandlung die Auswahl steuern; bei unbekanntem Ziel (Assert.AreEqual aus einer
/// Bibliothek ohne Index) ist das nicht auszuschließen.</summary>
function TRedundantCastScan.InOverloadedCall(ANode: TSyntaxNode): Boolean;
var
  mParent: TSyntaxNode;
begin
  mParent := ANode.Parent;
  while (mParent <> nil) and (mParent.Kind = TSyntaxKind.ParenExpr) do
  begin
    ANode := mParent;
    mParent := mParent.Parent;
  end;
  Result := (mParent <> nil) and (mParent.Kind = TSyntaxKind.Call) and (mParent.ChildCount > 0) and
    (mParent[0] <> ANode) and
    (Length(FScope.Resolver.CallCandidates(FContext.Tree, FScope.FileName, mParent[0])) <> 1);
end;

procedure TRedundantCastScan.Report(ANode, ASource: TSyntaxNode; const AMessage: string);
var
  mRange: TTextRange;
  mReplaced: TSyntaxNode;
begin
  mReplaced := TSyntaxNodes.OuterParens(ANode);
  mRange := TTextRange.Create(mReplaced.StartPos, mReplaced.EndPos);
  // Sicher (#1352): Der Ausdruck hat denselben Typ wie vorher, auch in der Sammelkorrektur.
  FReport.Add(TTextRange.Create(ANode.StartPos, ANode.EndPos), AMessage, TRuleConfidence.High,
    [TRuleFix.Create(cTexts[TCastsText.RemoveCast].Text, [TTextEdit.Create(mRange, FScope.Text(ASource))], True)]);
end;

/// <summary>Deklariert eine Klasse der Kette außer TObject ein eigenes Free?</summary>
function TRedundantCastScan.DeclaresFree(const AChain: TArray<TResolvedSymbol>): Boolean;
var
  mItem: TResolvedSymbol;
  mUnit: TUnitIndex;
  mSymbol: TIndexSymbol;
begin
  for mItem in AChain do
  begin
    if IsTObject(mItem) then
    begin
      Continue;
    end;
    if not FScope.Resolver.DeclaringUnit(mItem, mUnit) then
    begin
      Exit(True);
    end;
    for mSymbol in mUnit.Symbols do
    begin
      if SameText(mSymbol.Container, mItem.QualifiedName) and SameText(mSymbol.Name, 'Free') then
      begin
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

/// <summary>Gleicher Typ: derselbe aufgelöste Typ und derselbe Name wie in der Deklaration der Quelle.
/// </summary>
function TRedundantCastScan.SameDeclared(const ASourceSymbol, ASourceType, ATargetType: TResolvedSymbol;
  ATypeNode: TSyntaxNode): Boolean;
begin
  Result := SameType(ASourceType, ATargetType) and (ASourceSymbol.TypeName <> '') and
    SameText(TTextNames.LastPart(Trim(ASourceSymbol.TypeName)), TTextNames.LastPart(Trim(FScope.Text(ATypeNode))));
end;

/// <summary>Gleichheit für Typen ohne Deklaration im Index (Integer, string): nur der Name.</summary>
function TRedundantCastScan.SameBuiltin(const ASourceSymbol, ASourceType, ATargetType: TResolvedSymbol;
  ATypeNode: TSyntaxNode): Boolean;
begin
  Result := ASourceType.Builtin and ATargetType.Builtin and (ASourceSymbol.TypeName <> '') and
    SameText(TTextNames.LastPart(Trim(ASourceSymbol.TypeName)), TTextNames.LastPart(Trim(FScope.Text(ATypeNode)))) and
    SameText(ASourceType.Name, ATargetType.Name);
end;

procedure TRedundantCastScan.CheckCast(ANode: TSyntaxNode);
var
  mTypeNode, mSource: TSyntaxNode;
  mIsAs: Boolean;
  mTargetType, mSourceSymbol, mSourceType: TResolvedSymbol;
begin
  // as mit Interface ruft QueryInterface und kann ein anderes Objekt liefern.
  if not CastParts(ANode, mTypeNode, mSource, mIsAs) or not TargetOf(mTypeNode, mTargetType) or
    mIsAs and not IsPlainClass(mTargetType) then
  begin
    Exit;
  end;
  if not SureSource(mSource, mSourceSymbol, mSourceType) or
    not SameDeclared(mSourceSymbol, mSourceType, mTargetType, mTypeNode) and
    not SameBuiltin(mSourceSymbol, mSourceType, mTargetType, mTypeNode) then
  begin
    Exit;
  end;
  if InOverloadedCall(TSyntaxNodes.OuterParens(ANode)) then
  begin
    Exit;
  end;
  Report(ANode, mSource, cTexts[TCastsText.AlreadyType].Fmt([FScope.Text(mSource), FScope.Text(mTypeNode)]));
end;

/// <summary>Ist ANode der Name in einem Aufruf Free(…) mit Argumenten? Der ist nicht TObject.Free.</summary>
function TRedundantCastScan.FreeWithArguments(ANode: TSyntaxNode): Boolean;
begin
  Result := (ANode.Parent <> nil) and (ANode.Parent.Kind = TSyntaxKind.Call) and (ANode.Parent[0] = ANode) and
    (ANode.Parent.ChildCount > 1);
end;

/// <summary>Ruft Free für AType den Destruktor von TObject.Free (keine Klasse der Kette deklariert Free)?
/// </summary>
function TRedundantCastScan.PlainFree(const AType: TResolvedSymbol): Boolean;
var
  mChain: TArray<TResolvedSymbol>;
begin
  Result := ClassChain(FScope.Resolver, AType, mChain) and not DeclaresFree(mChain);
end;

/// <summary>TObject(FStrom).Free: Umwandlung einer Klasse in eine Klasse nur für Free.</summary>
procedure TRedundantCastScan.CheckFree(ANode: TSyntaxNode);
var
  mCast, mTypeNode, mSource: TSyntaxNode;
  mIsAs: Boolean;
  mTargetType, mSourceSymbol, mSourceType: TResolvedSymbol;
begin
  if not SameText(ANode.Name, 'Free') or (ANode.ChildCount = 0) or FreeWithArguments(ANode) then
  begin
    Exit;
  end;
  mCast := TSyntaxNodes.Unparen(ANode[0]);
  if not CastParts(mCast, mTypeNode, mSource, mIsAs) or not TargetOf(mTypeNode, mTargetType) or
    not (IsPlainClass(mTargetType) or IsTObject(mTargetType)) then
  begin
    Exit;
  end;
  // Gleicher Typ meldet CheckCast.
  if not SureSource(mSource, mSourceSymbol, mSourceType) or not IsPlainClass(mSourceType) or
    SameDeclared(mSourceSymbol, mSourceType, mTargetType, mTypeNode) then
  begin
    Exit;
  end;
  if not PlainFree(mSourceType) or not IsTObject(mTargetType) and not PlainFree(mTargetType) then
  begin
    Exit;
  end;
  Report(mCast, mSource, cTexts[TCastsText.FreeVirtual].Fmt([FScope.Text(mSource), FScope.Text(mTypeNode)]));
end;

procedure TRedundantCastScan.Visit(ARoot: TSyntaxNode);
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
      if mNode.Kind in [TSyntaxKind.Call, TSyntaxKind.BinaryExpr] then
      begin
        CheckCast(mNode);
      end
      else if FCheckFree and (mNode.Kind = TSyntaxKind.MemberAccess) then
      begin
        CheckFree(mNode);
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

procedure TRedundantCastScan.Run;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  FCheckFree := TRuleOptions.Bool(FContext.Options, 'checkFree', True);
  FScope := TTypedScope.Create(FContext);
  try
    Visit(FContext.Tree.Root);
  finally
    FScope.Free;
  end;
end;

procedure TRedundantCastRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TRedundantCastScan;
begin
  mScan := TRedundantCastScan.Create(AContext, AReport);
  mScan.Run;
end;

procedure RegisterCastRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TUnrelatedClassCastRule.Create);
  ARegistry.Register(TRedundantCastRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Casts', cTexts);

end.
