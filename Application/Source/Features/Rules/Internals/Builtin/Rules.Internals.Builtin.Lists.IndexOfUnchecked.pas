/// <summary>Regel indexof-result-unchecked: IndexOf-Ergebnis ungeprüft als Index.</summary>
/// <remarks>
/// Regel indexof-result-unchecked (#3388, Gruppe Fehler finden, Warnung): IndexOf liefert -1, wenn nichts gefunden
/// wird.
/// Wird das Ergebnis ohne Vergleich als Index benutzt, folgt EListError "List index out of bounds (-1)", und zwar
/// genau in
/// dem seltenen Fall, in dem der Eintrag fehlt.
///   Quellen: IndexOf, IndexOfName, IndexOfObject und IndexOfItem auf TStrings, TList, TList&lt;T> und Ableitungen; die
///   Option "sources" ersetzt die Namen (Namen außerhalb der Vorgabe gelten für jedes Objekt). Gemeldet wird nur in
///   derselben Routine: das Ergebnis steht direkt als Index (X[…], X.Items[…], X.Objects[…], X.Strings[…], Delete,
///   Exchange,
///   Move), oder es wird einer lokalen Variablen zugewiesen, die danach als Erstes als Index dient (jedes andere Lesen
///   oder
///   Schreiben der Variablen gilt als Prüfung: Vergleich, Assert, Übergabe, neue Zuweisung).
///   Still, wenn die Liste und der gesuchte Wert vorher in einer Bedingung, die den Zugriff umschließt, im linken
///   Operand
///   von and oder or oder in einer früheren Anweisung derselben Folge vorkommen (Prüfung, Add desselben Werts), und
///   wenn
///   der Wert aus der Liste selbst stammt (X.IndexOf(X[I])). Beweist eine Prüfung das Gegenteil (IndexOf &lt; 0),
///   meldet
///   access-after-negative-check. Korrektur (nur eine eigene Anweisung in einem begin-end): in if … >= 0 then
///   einschließen.
/// </remarks>
unit Rules.Internals.Builtin.Lists.IndexOfUnchecked;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry;

const
  cIndexOfUncheckedRuleId = 'indexof-result-unchecked';

type
  TIndexOfUncheckedRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Meldet die Regel in ARegistry an.</summary>
procedure RegisterIndexOfUncheckedRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Atlas.Text.Lines,
  Rules.Internals.Builtin.Lists.Shared,
  Rules.Internals.Trees,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen und der Korrektur in beiden Sprachen.</summary>
  TIndexOfText = (Title, FromVariable, Direct, WrapInIf);

const
  cTexts: array[TIndexOfText] of TAtlasText = (
    (De: 'IndexOf-Ergebnis ungeprüft als Index';
     En: 'IndexOf result used as an index without a check'),
    (De: '%s stammt aus %s und kann -1 sein (nicht gefunden). Prüfen Sie %s >= 0, bevor %s darauf zugreift. Löst ' +
      'EListError aus.';
     En: '%s comes from %s and can be -1 (not found). Check %s >= 0 before %s uses it. Raises EListError.'),
    (De: '%s kann -1 sein (nicht gefunden) und dient direkt als Index von %s. Prüfen Sie das Ergebnis zuerst. Löst ' +
      'EListError aus.';
     En: '%s can be -1 (not found) and is used directly as the index of %s. Check the result first. Raises EListError.'),
    (De: 'In "if %s then" einschließen'; En: 'Wrap in "if %s then"'));

{$SCOPEDENUMS OFF}

  cDefaultSources: array[0..3] of string = ('IndexOf', 'IndexOfName', 'IndexOfObject', 'IndexOfItem');
  cIndexingMethods: array[0..2] of string = ('Delete', 'Exchange', 'Move');

type
  /// <summary>Eine Prüfung einer Datei.</summary>
  TIndexOfRun = class(TListRun)
  private
    FSources: TArray<string>;
    FLineBreak: string;
    function IsSource(ACall: TSyntaxNode): Boolean;
    function BaseList(ANode: TSyntaxNode): TSyntaxNode;
    function UseOf(AValue: TSyntaxNode; out AAccess: TSyntaxNode): Boolean;
    function Mentions(ANode: TSyntaxNode; const AList, ANeedle: string): Boolean;
    function CheckedBy(AParent, AChild: TSyntaxNode; const AList, ANeedle: string): Boolean;
    function Guarded(ASource: TSyntaxNode): Boolean;
    function VariableOf(ASource: TSyntaxNode; out AStatement: TSyntaxNode; out AName: string): Boolean;
    function UsesOf(ANode: TSyntaxNode; const AName: string): TArray<TSyntaxNode>;
    function AccessLabel(AAccess: TSyntaxNode): string;
    function FixFor(AAccess: TSyntaxNode; const ACondition: string): TArray<TRuleFix>;
    procedure CheckDirect(ASource: TSyntaxNode);
    procedure CheckVariable(ASource: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport; const ASources: TArray<string>);
    procedure Run;
  end;

{ TIndexOfRun }

constructor TIndexOfRun.Create(const AContext: TRuleContext; const AReport: IRuleReport;
  const ASources: TArray<string>);
begin
  inherited Create(AContext, AReport);
  FSources := ASources;
  FLineBreak := TTextLines.LineBreakOf(AContext.Text);
end;

/// <summary>Ist ACall (X.IndexOf(Y) …) eine Quelle eines Index, der -1 sein kann? Die Namen der Vorgabe brauchen eine
/// Liste als Empfänger, andere Namen aus der Option gelten für jedes Objekt.</summary>
function TIndexOfRun.IsSource(ACall: TSyntaxNode): Boolean;
var
  mCallee: TSyntaxNode;
begin
  Result := ACall.ChildCount >= 2;
  if not Result then
  begin
    Exit;
  end;
  mCallee := ACall[0];
  Result := (mCallee.Kind = TSyntaxKind.MemberAccess) and (mCallee.ChildCount = 1) and
    MatchText(mCallee.Name, FSources);
  if Result and MatchText(mCallee.Name, cDefaultSources) then
  begin
    Result := KindOf(mCallee[0]) in [TListKind.Strings, TListKind.Items];
  end;
end;

/// <summary>Die Liste X zu X und X.Items, X.Strings, X.Objects …</summary>
function TIndexOfRun.BaseList(ANode: TSyntaxNode): TSyntaxNode;
begin
  Result := ANode;
  if (ANode.Kind = TSyntaxKind.MemberAccess) and (ANode.ChildCount = 1) and MatchText(ANode.Name, cElementProperties) then
  begin
    Result := ANode[0];
  end;
end;

/// <summary>Steht AValue als Index in X[AValue], X.Items[AValue] … oder in Delete, Exchange und Move einer Liste?
/// AAccess ist dann der Zugriff.</summary>
function TIndexOfRun.UseOf(AValue: TSyntaxNode; out AAccess: TSyntaxNode): Boolean;
var
  mParent, mCallee: TSyntaxNode;
begin
  AAccess := nil;
  Result := False;
  mParent := AValue.Parent;
  if mParent = nil then
  begin
    Exit;
  end;
  if (mParent.Kind = TSyntaxKind.IndexAccess) and (mParent.ChildCount = 2) and (mParent[1] = AValue) then
  begin
    Result := KindOf(BaseList(mParent[0])) in [TListKind.Strings, TListKind.Items];
  end
  else if (mParent.Kind = TSyntaxKind.Call) and (mParent.ChildCount >= 2) and (mParent[0] <> AValue) then
  begin
    mCallee := mParent[0];
    Result := (mCallee.Kind = TSyntaxKind.MemberAccess) and (mCallee.ChildCount = 1) and
      MatchText(mCallee.Name, cIndexingMethods) and
      (mParent.ChildCount = 2 + Ord(not SameText(mCallee.Name, 'Delete'))) and
      (KindOf(mCallee[0]) in [TListKind.Strings, TListKind.Items]);
  end;
  if Result then
  begin
    AAccess := mParent;
  end;
end;

/// <summary>Nennt ANode die Liste und den gesuchten Wert?</summary>
function TIndexOfRun.Mentions(ANode: TSyntaxNode; const AList, ANeedle: string): Boolean;
var
  mText: string;
begin
  mText := FScope.Text(ANode);
  Result := ContainsText(mText, AList) and ContainsText(mText, ANeedle);
end;

/// <summary>Prüft AParent mit dem Kind AChild die Suche: Bedingung eines if oder while, der AChild nicht ist, linker
/// Operand von and oder or, frühere Anweisung derselben Folge?</summary>
function TIndexOfRun.CheckedBy(AParent, AChild: TSyntaxNode; const AList, ANeedle: string): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  case AParent.Kind of
    TSyntaxKind.IfStatement, TSyntaxKind.WhileStatement:
      Result := (AChild <> AParent[0]) and Mentions(AParent[0], AList, ANeedle);
    TSyntaxKind.BinaryExpr:
      Result := (AParent.ChildCount = 2) and (AChild = AParent[1]) and MatchText(AParent.Name, ['and', 'or']) and
        Mentions(AParent[0], AList, ANeedle);
    TSyntaxKind.Block, TSyntaxKind.TryStatement, TSyntaxKind.FinallyBlock:
    begin
      for mIndex := 0 to TSyntaxNodes.IndexOf(AParent, AChild) - 1 do
      begin
        Result := Result or Mentions(AParent[mIndex], AList, ANeedle);
      end;
    end;
  end;
end;

/// <summary>Hat die Routine die Suche ASource schon geprüft oder den Wert eingetragen? Auch ein Wert, der aus der Liste
/// selbst stammt (X.IndexOf(X[I])), wird gefunden.</summary>
function TIndexOfRun.Guarded(ASource: TSyntaxNode): Boolean;
var
  mList, mNeedle: string;
  mChild, mParent: TSyntaxNode;
begin
  mList := FScope.Text(BaseList(ASource[0][0]));
  mNeedle := FScope.Text(ASource[1]);
  Result := ContainsText(mNeedle, mList + '[') or ContainsText(mNeedle, mList + '.');
  mChild := ASource;
  mParent := ASource.Parent;
  while not Result and (mParent <> nil) and not (mParent.Kind in [TSyntaxKind.RoutineDecl,
    TSyntaxKind.AnonymousMethod]) do
  begin
    Result := CheckedBy(mParent, mChild, mList, mNeedle);
    mChild := mParent;
    mParent := mParent.Parent;
  end;
end;

/// <summary>Wird ASource einer lokalen Variablen zugewiesen (X := …, var X := …)? AStatement ist die Anweisung.</summary>
function TIndexOfRun.VariableOf(ASource: TSyntaxNode; out AStatement: TSyntaxNode; out AName: string): Boolean;
var
  mParent: TSyntaxNode;
  mStrict: Boolean;
begin
  Result := False;
  AStatement := nil;
  AName := '';
  mParent := ASource.Parent;
  if mParent = nil then
  begin
    Exit;
  end;
  if (mParent.Kind = TSyntaxKind.AssignStatement) and (mParent.ChildCount = 2) and (mParent[1] = ASource) and
    (mParent[0].Kind = TSyntaxKind.Identifier) then
  begin
    // Felder und globale Variablen können dazwischen ein Aufruf ändern: nur lokale Variablen.
    Result := Trackable(mParent[0], AName, mStrict) and not mStrict;
    AStatement := mParent;
  end
  else if (mParent.Kind = TSyntaxKind.InlineVar) and (mParent[mParent.ChildCount - 1] = ASource) then
  begin
    AName := mParent.Name;
    AStatement := mParent;
    Result := True;
  end;
end;

/// <summary>Alle Vorkommen der Variablen AName in ANode, in der Reihenfolge des Quelltexts.</summary>
function TIndexOfRun.UsesOf(ANode: TSyntaxNode; const AName: string): TArray<TSyntaxNode>;
var
  mFound: TList<TSyntaxNode>;
begin
  mFound := TList<TSyntaxNode>.Create;
  try
    ANode.Walk(
      function(AVisited: TSyntaxNode): Boolean
      begin
        Result := True;
        if AVisited.IsIdentifierUse(AName) then
        begin
          mFound.Add(AVisited);
        end;
      end);
    Result := mFound.ToArray;
  finally
    mFound.Free;
  end;
end;

/// <summary>Der Zugriff für die Meldung: X.Delete bzw. X[].</summary>
function TIndexOfRun.AccessLabel(AAccess: TSyntaxNode): string;
begin
  Result := FScope.Text(AAccess[0]);
  if AAccess.Kind = TSyntaxKind.IndexAccess then
  begin
    Result := Result + '[]';
  end;
end;

/// <summary>Schließt die Anweisung mit dem Zugriff in "if ACondition then" ein; nur eine einzeilige Anweisung, die allein
/// in einem begin-end steht (sonst ändert die Korrektur, was bei else oder in Schleifen geschieht).</summary>
function TIndexOfRun.FixFor(AAccess: TSyntaxNode; const ACondition: string): TArray<TRuleFix>;
var
  mStatement: TSyntaxNode;
  mText: string;
begin
  Result := nil;
  mStatement := TSyntaxNodes.Enclosing(AAccess, [TSyntaxKind.CallStatement, TSyntaxKind.AssignStatement]);
  if (mStatement = nil) or (mStatement.Parent = nil) or (mStatement.Parent.Kind <> TSyntaxKind.Block) or
    (mStatement.StartPos.Line <> mStatement.EndPos.Line) then
  begin
    Exit;
  end;
  mText := Copy(FContext.Text, mStatement.StartOffset - mStatement.StartPos.Character + 1, mStatement.StartPos.Character);
  if Trim(mText) <> '' then
  begin
    Exit;
  end;
  Result := [TRuleFix.Create(cTexts[TIndexOfText.WrapInIf].Fmt([ACondition + ' >= 0']),
    [TTextEdit.Create(TTextRange.Create(mStatement.StartPos, mStatement.StartPos),
    'if ' + ACondition + ' >= 0 then' + FLineBreak + StringOfChar(' ', mStatement.StartPos.Character) + '  ')], False)];
end;

procedure TIndexOfRun.CheckDirect(ASource: TSyntaxNode);
var
  mAccess: TSyntaxNode;
begin
  if UseOf(ASource, mAccess) and not Guarded(ASource) then
  begin
    FReport.Add(TTextRange.Create(mAccess.StartPos, mAccess.EndPos),
      cTexts[TIndexOfText.Direct].Fmt([FScope.Text(ASource), AccessLabel(mAccess)]), TRuleConfidence.High,
      FixFor(mAccess, FScope.Text(ASource)));
  end;
end;

/// <summary>Folgt der Variablen, der ASource zugewiesen wird: Das erste Vorkommen in den folgenden Anweisungen entscheidet
/// (als Index: Befund, sonst gilt es als Prüfung).</summary>
procedure TIndexOfRun.CheckVariable(ASource: TSyntaxNode);
var
  mStatement, mFollowing, mFirst, mAccess: TSyntaxNode;
  mName: string;
  mUses: TArray<TSyntaxNode>;
begin
  if not VariableOf(ASource, mStatement, mName) or Guarded(ASource) then
  begin
    Exit;
  end;
  for mFollowing in Following(mStatement) do
  begin
    mUses := UsesOf(mFollowing, mName);
    if Length(mUses) = 0 then
    begin
      Continue;
    end;
    mFirst := mUses[0];
    // Eine anonyme Methode läuft später: dort ist nichts zu wissen.
    if (TSyntaxNodes.Enclosing(mFirst, [TSyntaxKind.AnonymousMethod, TSyntaxKind.RoutineDecl], mFollowing) = nil) and
      UseOf(mFirst, mAccess) then
    begin
      FReport.Add(TTextRange.Create(mAccess.StartPos, mAccess.EndPos),
        cTexts[TIndexOfText.FromVariable].Fmt([mName, ASource[0].Name, mName, AccessLabel(mAccess)]),
        TRuleConfidence.High, FixFor(mAccess, mName));
    end;
    Exit;
  end;
end;

procedure TIndexOfRun.Run;
var
  mCall: TSyntaxNode;
begin
  for mCall in TSyntaxNodes.OfKinds(FContext.Tree.Root, [TSyntaxKind.Call]) do
  begin
    if IsSource(mCall) then
    begin
      CheckDirect(mCall);
      CheckVariable(mCall);
    end;
  end;
end;

{ TIndexOfUncheckedRule }

function TIndexOfUncheckedRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cIndexOfUncheckedRuleId, TRuleSeverity.Warning, cTexts[TIndexOfText.Title].Text);
end;

procedure TIndexOfUncheckedRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mSources: TArray<string>;
  mSource: string;
  mRun: TIndexOfRun;
  mMentioned: Boolean;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  mSources := TRuleOptions.Strings(AContext.Options, 'sources', TArray<string>.Create('IndexOf', 'IndexOfName',
    'IndexOfObject', 'IndexOfItem'));
  mMentioned := False;
  for mSource in mSources do
  begin
    mMentioned := mMentioned or ContainsText(AContext.Text, mSource);
  end;
  if not mMentioned then
  begin
    Exit;
  end;
  mRun := TIndexOfRun.Create(AContext, AReport, mSources);
  try
    mRun.Run;
  finally
    mRun.Free;
  end;
end;

procedure RegisterIndexOfUncheckedRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TIndexOfUncheckedRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Lists.IndexOfUnchecked', cTexts);

end.
