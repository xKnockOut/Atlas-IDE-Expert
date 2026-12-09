unit Rules.Builtin.Lists.EqualsCount;

// Regel index-equals-count (#3386, Gruppe Fehler finden, Fehler): Der Index ist genau X.Count, Length(X) oder eins davon
// plus eine Konstante K >= 0, und X ist dasselbe Objekt, das indiziert wird: Bei nullbasierten Listen und Arrays liegt
// der Zugriff immer hinter dem Ende, ganz ohne Datenfluss (EListError bzw. ERangeError).
//   Gemeldet werden X[...], X.Items[...], X.Strings[...], X.Objects[...], X.Names[...] und X.ValueFromIndex[...] sowie die
//   Methoden Delete, Exchange und Move von TStrings und TList. Der Typ von X muss sicher TStrings, TList, TList<T>
//   oder eine verwandte Liste der RTL bzw. ein dynamisches Array sein; Strings nur mit {$ZEROBASEDSTRINGS ON}. Still
//   bei unbekanntem Typ, eigenen Klassen (auch mit eigener Default-Property), anderem Objekt im Index (A[B.Count]) und
//   bei Insert(Count, ...), das erlaubt ist.
//   Korrektur (sicher, nur bei K = 0): "- 1" ergänzen, bei Arrays High(X).

interface

uses
  Rules.Contract,
  Rules.Registry;

const
  cIndexEqualsCountRuleId = 'index-equals-count';

type
  TIndexEqualsCountRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Meldet die Regel in ARegistry an.</summary>
procedure RegisterIndexEqualsCountRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Builtin.Lists.Shared,
  Rules.Builtin.Statements.Loops,
  Rules.Trees;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen.</summary>
  TEqualsCountText = (Title, OnePast, Past, ListMessage, ArrayMessage, StringMessage, FixIndex, FixHigh);

const
  cTexts: array[TEqualsCountText] of TAtlasText = (
    (De: 'Index gleich Count oder Length'; En: 'Index equal to Count or Length'),
    (De: 'ein Element hinter dem Ende'; En: 'one past the end'),
    (De: 'hinter dem Ende'; En: 'past the end'),
    (De: '%s liegt immer %s: Das letzte Element einer nullbasierten Liste hat den Index Count - 1. Gemeint ist wohl %s?';
     En: '%s is always %s: the last item of a zero-based list has index Count - 1. Did you mean %s?'),
    (De: '%s liegt immer %s: Das letzte Element eines dynamischen Arrays hat den Index High. Gemeint ist wohl %s?';
     En: '%s is always %s: the last element of a dynamic array has index High. Did you mean %s?'),
    (De: '%s liegt immer %s: Mit {$ZEROBASEDSTRINGS ON} hat das letzte Zeichen den Index Length - 1. Gemeint ist ' +
      'wohl %s?';
     En: '%s is always %s: with {$ZEROBASEDSTRINGS ON} the last character has index Length - 1. Did you mean %s?'),
    (De: '"- 1" ergänzen'; En: 'Append "- 1"'),
    (De: 'Durch High ersetzen'; En: 'Replace with High'));

  /// <summary>Eigenschaften einer Liste, die einen Index nehmen.</summary>
  cIndexedProperties: array[0..4] of string = ('Items', 'Strings', 'Objects', 'Names', 'ValueFromIndex');
  cIndexingMethods: array[0..2] of string = ('Delete', 'Exchange', 'Move');
  cStringTypes: array[0..3] of string = ('string', 'unicodestring', 'ansistring', 'widestring');

type
  /// <summary>Ein Index der Form X.Count + K oder Length(X) + K.</summary>
  TCountForm = record
    /// <summary>X, das Objekt, dessen Anzahl der Index nennt.</summary>
    List: TSyntaxNode;
    /// <summary>X.Count bzw. Length(X) im Index.</summary>
    CountNode: TSyntaxNode;
    Offset: Int64;
    ByLength: Boolean;
  end;

  /// <summary>Eine Prüfung einer Datei.</summary>
  TEqualsCountCheck = class(TListRun)
  private
    FZeroBased: Boolean;
    function SamePath(AFirst, ASecond: TSyntaxNode): Boolean;
    function IsPlainPath(ANode: TSyntaxNode): Boolean;
    function IsStringType(ANode: TSyntaxNode): Boolean;
    function CountOf(ANode: TSyntaxNode; var AForm: TCountForm): Boolean;
    function FormOf(AIndex: TSyntaxNode; out AForm: TCountForm): Boolean;
    function ListOfBase(ABase: TSyntaxNode): TSyntaxNode;
    function Fitting(const AForm: TCountForm): Boolean;
    function Replacement(const AForm: TCountForm): string;
    function Suggestion(AAccess, AIndex: TSyntaxNode; const AReplacement: string): string;
    function MessageFor(const AForm: TCountForm): TEqualsCountText;
    function FixesFor(AIndex: TSyntaxNode; const AForm: TCountForm; const AReplacement: string): TArray<TRuleFix>;
    procedure Report(AAccess, AIndex: TSyntaxNode; const AForm: TCountForm);
    procedure CheckIndexAccess(AAccess: TSyntaxNode);
  protected
    procedure CheckCall(ACall: TSyntaxNode); override;
  public
    procedure Run;
  end;

{ TEqualsCountCheck }

function TEqualsCountCheck.SamePath(AFirst, ASecond: TSyntaxNode): Boolean;
begin
  Result := SameText(FScope.Text(AFirst), FScope.Text(ASecond));
end;

/// <summary>Ist ANode ein Name oder eine Kette A.B.C ohne Aufruf und Index? Nur sie liefert bei jeder Auswertung
/// dasselbe Objekt.</summary>
function TEqualsCountCheck.IsPlainPath(ANode: TSyntaxNode): Boolean;
begin
  Result := ANode.Kind = TSyntaxKind.Identifier;
  if ANode.Kind = TSyntaxKind.MemberAccess then
  begin
    Result := (ANode.ChildCount = 1) and IsPlainPath(ANode[0]);
  end;
end;

function TEqualsCountCheck.IsStringType(ANode: TSyntaxNode): Boolean;
begin
  Result := MatchText(LowerCase(TypeNameOf(ANode)), cStringTypes);
end;

/// <summary>Ist ANode X.Count oder Length(X) mit einem Namen oder einer Kette X?</summary>
function TEqualsCountCheck.CountOf(ANode: TSyntaxNode; var AForm: TCountForm): Boolean;
begin
  Result := False;
  AForm.CountNode := ANode;
  if (ANode.Kind = TSyntaxKind.MemberAccess) and (ANode.ChildCount = 1) and SameText(ANode.Name, 'Count') then
  begin
    AForm.List := ANode[0];
    AForm.ByLength := False;
    Result := IsPlainPath(AForm.List);
  end
  else if (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount = 2) and (ANode[0].Kind = TSyntaxKind.Identifier) and
    SameText(ANode[0].Name, 'Length') then
  begin
    AForm.List := ANode[1];
    AForm.ByLength := True;
    Result := IsPlainPath(AForm.List);
  end;
end;

/// <summary>Ist AIndex X.Count, Length(X) oder eins davon plus eine Konstante K &gt;= 0 (K + X.Count auch)?</summary>
function TEqualsCountCheck.FormOf(AIndex: TSyntaxNode; out AForm: TCountForm): Boolean;
var
  mNode: TSyntaxNode;
  mSide: Integer;
begin
  AForm := Default(TCountForm);
  mNode := TSyntaxNodes.Unparen(AIndex);
  if (mNode.Kind <> TSyntaxKind.BinaryExpr) or (mNode.ChildCount <> 2) or (mNode.Name <> '+') then
  begin
    Result := CountOf(mNode, AForm);
    Exit;
  end;
  Result := False;
  for mSide := 0 to 1 do
  begin
    if not Result and CountOf(TSyntaxNodes.Unparen(mNode[mSide]), AForm) and
      FScope.Values.EvaluateNode(mNode[1 - mSide], AForm.Offset) and (AForm.Offset >= 0) then
    begin
      Result := True;
    end;
  end;
end;

/// <summary>Das Objekt, das ABase vor dem [ indiziert: ABase selbst (X[i]) oder X bei X.Items[i], X.Strings[i] …; nil,
/// wenn ABase keine einfache Kette ist.</summary>
function TEqualsCountCheck.ListOfBase(ABase: TSyntaxNode): TSyntaxNode;
begin
  Result := nil;
  if not IsPlainPath(ABase) then
  begin
    Exit;
  end;
  if (KindOf(ABase) <> TListKind.None) or IsStringType(ABase) then
  begin
    Result := ABase;
  end
  else if (ABase.Kind = TSyntaxKind.MemberAccess) and MatchText(ABase.Name, cIndexedProperties) then
  begin
    Result := ABase[0];
  end;
end;

/// <summary>Passt die Art von X zur Form des Index: X.Count zu TStrings und TList, Length(X) zu dynamischen Arrays und
/// (mit {$ZEROBASEDSTRINGS ON}) zu Strings?</summary>
function TEqualsCountCheck.Fitting(const AForm: TCountForm): Boolean;
begin
  if AForm.ByLength then
  begin
    Result := (KindOf(AForm.List) = TListKind.DynArray) or (FZeroBased and IsStringType(AForm.List));
  end
  else
  begin
    Result := KindOf(AForm.List) in [TListKind.Strings, TListKind.Items];
  end;
end;

/// <summary>Der Index, der gemeint ist: X.Count - 1, bei Arrays High(X).</summary>
function TEqualsCountCheck.Replacement(const AForm: TCountForm): string;
begin
  if AForm.ByLength and (KindOf(AForm.List) = TListKind.DynArray) then
  begin
    Result := 'High(' + FScope.Text(AForm.List) + ')';
  end
  else
  begin
    Result := FScope.Text(AForm.CountNode) + ' - 1';
  end;
end;

/// <summary>Der Zugriff AAccess, in dem der Index AIndex durch AReplacement ersetzt ist.</summary>
function TEqualsCountCheck.Suggestion(AAccess, AIndex: TSyntaxNode; const AReplacement: string): string;
begin
  Result := Copy(FContext.Text, AAccess.StartOffset + 1, AIndex.StartOffset - AAccess.StartOffset) + AReplacement +
    Copy(FContext.Text, AIndex.EndOffset + 1, AAccess.EndOffset - AIndex.EndOffset);
end;

/// <summary>Text der Meldung mit drei Platzhaltern (Zugriff, Lage, Vorschlag), je nach Art von X.</summary>
function TEqualsCountCheck.MessageFor(const AForm: TCountForm): TEqualsCountText;
begin
  Result := TEqualsCountText.ListMessage;
  if AForm.ByLength and (KindOf(AForm.List) = TListKind.DynArray) then
  begin
    Result := TEqualsCountText.ArrayMessage;
  end
  else if AForm.ByLength then
  begin
    Result := TEqualsCountText.StringMessage;
  end;
end;

/// <summary>Die sichere Korrektur, nur wenn der Index genau Count bzw. Length ist (sonst bleibt die Absicht unklar).
/// </summary>
function TEqualsCountCheck.FixesFor(AIndex: TSyntaxNode; const AForm: TCountForm;
  const AReplacement: string): TArray<TRuleFix>;
var
  mTitle: string;
begin
  Result := nil;
  if AForm.Offset <> 0 then
  begin
    Exit;
  end;
  mTitle := cTexts[TEqualsCountText.FixIndex].Text;
  if StartsStr('High(', AReplacement) then
  begin
    mTitle := cTexts[TEqualsCountText.FixHigh].Text;
  end;
  Result := [TRuleFix.Create(mTitle, [TTextEdit.Create(TTextRange.Create(AIndex.StartPos, AIndex.EndPos),
    AReplacement)], True)];
end;

procedure TEqualsCountCheck.Report(AAccess, AIndex: TSyntaxNode; const AForm: TCountForm);
var
  mReplacement, mWhere: string;
begin
  mReplacement := Replacement(AForm);
  mWhere := cTexts[TEqualsCountText.Past].Text;
  if AForm.Offset = 0 then
  begin
    mWhere := cTexts[TEqualsCountText.OnePast].Text;
  end;
  FReport.Add(TTextRange.Create(AIndex.StartPos, AIndex.EndPos), cTexts[MessageFor(AForm)].Fmt([FScope.Text(AAccess),
    mWhere, Suggestion(AAccess, AIndex, mReplacement)]), TRuleConfidence.High, FixesFor(AIndex, AForm, mReplacement));
end;

procedure TEqualsCountCheck.CheckIndexAccess(AAccess: TSyntaxNode);
var
  mForm: TCountForm;
  mList: TSyntaxNode;
begin
  if AAccess.ChildCount <> 2 then
  begin
    Exit;
  end;
  mList := ListOfBase(AAccess[0]);
  if (mList <> nil) and FormOf(AAccess[1], mForm) and SamePath(mList, mForm.List) and Fitting(mForm) then
  begin
    Report(AAccess, AAccess[1], mForm);
  end;
end;

procedure TEqualsCountCheck.CheckCall(ACall: TSyntaxNode);
var
  mForm: TCountForm;
  mCallee: TSyntaxNode;
  mIndex: Integer;
begin
  mCallee := ACall[0];
  if (mCallee.Kind <> TSyntaxKind.MemberAccess) or (mCallee.ChildCount <> 1) or
    not MatchText(mCallee.Name, cIndexingMethods) or not IsPlainPath(mCallee[0]) or
    not (KindOf(mCallee[0]) in [TListKind.Strings, TListKind.Items]) then
  begin
    Exit;
  end;
  // Delete(Index), Exchange(Index1, Index2), Move(CurIndex, NewIndex): jeder Index zählt.
  for mIndex := 1 to ACall.ChildCount - 1 do
  begin
    if FormOf(ACall[mIndex], mForm) and SamePath(mCallee[0], mForm.List) and Fitting(mForm) then
    begin
      Report(ACall, ACall[mIndex], mForm);
    end;
  end;
end;

procedure TEqualsCountCheck.Run;
var
  mAccess: TSyntaxNode;
begin
  FZeroBased := TLoopOffByOneRule.ZeroBasedStrings(FContext.Tree.Tokens);
  for mAccess in TSyntaxNodes.OfKind(FContext.Tree.Root, TSyntaxKind.IndexAccess) do
  begin
    CheckIndexAccess(mAccess);
  end;
  RunCalls;
end;

{ TIndexEqualsCountRule }

function TIndexEqualsCountRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cIndexEqualsCountRuleId, TRuleSeverity.Error, cTexts[TEqualsCountText.Title].Text);
end;

procedure TIndexEqualsCountRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TEqualsCountCheck;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) or not (ContainsText(AContext.Text, 'Count') or
    ContainsText(AContext.Text, 'Length')) then
  begin
    Exit;
  end;
  mCheck := TEqualsCountCheck.Create(AContext, AReport);
  try
    mCheck.Run;
  finally
    mCheck.Free;
  end;
end;

procedure RegisterIndexEqualsCountRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TIndexEqualsCountRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Builtin.Lists.EqualsCount', cTexts);

end.
