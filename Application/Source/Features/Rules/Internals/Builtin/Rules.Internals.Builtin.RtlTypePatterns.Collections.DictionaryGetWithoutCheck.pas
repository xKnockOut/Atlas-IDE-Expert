/// <summary>Regel dictionary-get-without-check: Dictionary-Zugriff ohne vorherige Prüfung des Schlüssels.</summary>
/// <remarks>
/// Dict[Key] bzw. Dict.Items[Key] gelesen, ohne dass ContainsKey oder TryGetValue denselben Schlüssel vorher in der
/// Routine geprüft hat (#933). Still bleibt die Regel, wenn die Routine das Dictionary vorher selbst füllt (Add,
/// AddOrSetValue, Dict[K] := …) oder der Schlüssel aus Keys stammt (for K in Dict.Keys, Namen := Dict.Keys.ToArray).
/// Felder, die die Unit an anderer Stelle füllt, sichert die Klasse selbst (#1109). Korrektur: TryGetValue mit
/// Vorgabewert.
/// Gehört zu Rules.Internals.Builtin.RtlTypePatterns; angemeldet wird sie dort in RegisterRtlTypePatternRules.
/// </remarks>
unit Rules.Internals.Builtin.RtlTypePatterns.Collections.DictionaryGetWithoutCheck;

interface

uses
  Rules.Contract;

type
  TDictionaryGetWithoutCheckRule = class(TInterfacedObject, IRule)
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
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Pascal.DeclaredTypes,
  Atlas.Common.Pascal.FormatStrings,
  Atlas.Common.Index.Contract,
  Atlas.Text.Lines,
  Rules.Internals.Builtin.RtlTypePatterns.Tokens,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.RtlTypePatterns.Collections.Shared,
  Atlas.Common.Severity.Contract;

const
  // Aufrufe, die den Schlüssel prüfen.
  cDictionaryKeyChecks: array[0..1] of string = ('ContainsKey', 'TryGetValue');
  // Aufrufe, mit denen die Routine das Dictionary selbst füllt.
  cDictionaryFills: array[0..2] of string = ('Add', 'AddOrSetValue', 'TryAdd');

/// <summary>Deklariert die Routine ARoutine AName lokal (Variable, Parameter)? Sonst ist es ein Feld der Klasse
/// oder global.</summary>
function DeclaredLocally(ARoutine: TSyntaxNode; const AName: string): Boolean;
begin
  Result := RoutineDeclares(ARoutine, AName, [TSyntaxKind.VarDecl, TSyntaxKind.InlineVar, TSyntaxKind.Parameter]);
end;

/// <summary>TDictionary&lt;K, V&gt; bzw. TObjectDictionary&lt;K, V&gt;? AOpen ist die Stelle von "&lt;".</summary>
function IsDictionaryType(const ATypeName: string; out AOpen: Integer): Boolean;
begin
  AOpen := Pos('<', ATypeName);
  Result := (AOpen > 0) and MatchText(Trim(Copy(ATypeName, 1, AOpen - 1)), ['TDictionary', 'TObjectDictionary',
    'System.Generics.Collections.TDictionary', 'System.Generics.Collections.TObjectDictionary']);
end;

/// <summary>Zweites Typargument von T&lt;K, V&gt; ab dem "&lt;" bei AOpen; '' ohne zweites Argument oder ohne
/// "&gt;".</summary>
function SecondTypeArgument(const ATypeName: string; AOpen: Integer): string;
var
  mIndex, mDepth, mComma: Integer;
begin
  Result := '';
  mDepth := 0;
  mComma := 0;
  mIndex := AOpen + 1;
  while (mIndex <= Length(ATypeName)) and (mDepth >= 0) do
  begin
    case ATypeName[mIndex] of
      '<':
        Inc(mDepth);
      '>':
        Dec(mDepth);
      ',':
        if mDepth = 0 then
        begin
          mComma := mIndex;
        end;
    else
      // Übrige Zeichen bewusst ohne Wirkung.
    end;
    Inc(mIndex);
  end;
  // mIndex steht hinter dem schließenden ">".
  if (mDepth < 0) and (mComma > 0) then
  begin
    Result := Trim(Copy(ATypeName, mComma + 1, mIndex - mComma - 2));
  end;
end;

/// <summary>Legt die Kinder von ANode, die vor AOffset beginnen, rückwärts auf APending.</summary>
procedure PushChildrenBefore(APending: TStack<TSyntaxNode>; ANode: TSyntaxNode; AOffset: Integer);
var
  mIndex: Integer;
begin
  for mIndex := ANode.ChildCount - 1 downto 0 do
  begin
    if ANode[mIndex].StartOffset < AOffset then
    begin
      APending.Push(ANode[mIndex]);
    end;
  end;
end;

{ TDictionaryGetWithoutCheckRule }
function TDictionaryGetWithoutCheckRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('dictionary-get-without-check', TRuleSeverity.Hint,
    cTexts[TRtlTypePatternsCollectionsText.DictionaryTitle].Text);
end;

type
  /// <summary>Ein Lauf von TDictionaryGetWithoutCheckRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TDictionaryGetWithoutCheckScan = record
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FTypes: TDeclaredTypes;
    FAliases: TDictionary<string, string>;
    FLineBreak: string;
    function Text(ANode: TSyntaxNode): string;
    function Key(ANode: TSyntaxNode): string;
    procedure CollectAliases;
    function AliasOf(const AName: string): string;
    function ValueType(ADict: TSyntaxNode): string;
    function Routine(ANode: TSyntaxNode): TSyntaxNode;
    function MentionsKeys(ANode: TSyntaxNode): Boolean;
    function MentionsAny(ANode: TSyntaxNode; const ANames: TArray<string>): Boolean;
    function KeyNames(AScope: TSyntaxNode): TArray<string>;
    function IsFillCall(ANode: TSyntaxNode; const ADict: string): Boolean;
    function IsIndexWrite(ANode, AAccess: TSyntaxNode; const ADict: string): Boolean;
    function PassesAsArgument(ANode: TSyntaxNode; const ADict: string): Boolean;
    function Fills(ANode, AAccess: TSyntaxNode; const ADict: string): Boolean;
    function FillsAfter(ALoop, AAccess: TSyntaxNode; const ADict: string): Boolean;
    function FilledInLoop(AScope, AAccess: TSyntaxNode; const ADict: string): Boolean;
    function FieldFilledInUnit(AScope, AAccess, ADictNode: TSyntaxNode; const ADict: string): Boolean;
    function ChecksKey(ANode: TSyntaxNode; const ADict, AKey: string): Boolean;
    function Checked(AScope, AAccess: TSyntaxNode; const ADict, AKey: string): Boolean;
    function DefaultValue(const AType: string): string;
    function Fixes(AAccess, ADictNode: TSyntaxNode; const AValueType: string): TArray<TRuleFix>;
    procedure CheckAccess(AAccess: TSyntaxNode);
    procedure Visit(ANode: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TDictionaryGetWithoutCheckScan }
constructor TDictionaryGetWithoutCheckScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  FContext := AContext;
  FReport := AReport;
end;

function TDictionaryGetWithoutCheckScan.Text(ANode: TSyntaxNode): string;
begin
  Result := Trim(Copy(FContext.Text, ANode.StartOffset + 1, ANode.EndOffset - ANode.StartOffset));
end;

// Vergleichsschlüssel: Quelltext ohne Leerraum, klein.
function TDictionaryGetWithoutCheckScan.Key(ANode: TSyntaxNode): string;
var
  mIndex: Integer;
  mSource: string;
begin
  mSource := Text(ANode);
  Result := '';
  for mIndex := 1 to Length(mSource) do
  begin
    if not CharInSet(mSource[mIndex], [' ', #9, #10, #13]) then
    begin
      Result := Result + mSource[mIndex];
    end;
  end;
  Result := LowerCase(Result);
  if StartsText('self.', Result) then
  begin
    Delete(Result, 1, 5);
  end;
end;

// Tabelle Typname -> Typtext der Typdeklarationen der Datei (TPreise = TDictionary<string, Double>), einmal je
// Datei: Je Indexzugriff den ganzen Baum zu durchsuchen war quadratisch (4-MB-Header hingen). Vorordnung wie
// die frühere Suche: Es zählt der erste gleichnamige Typ mit Verweis, in Typdeklarationen wird nicht abgestiegen.
procedure TDictionaryGetWithoutCheckScan.CollectAliases;
var
  mPending: TStack<TSyntaxNode>;
  mNode, mReference: TSyntaxNode;
  mIndex: Integer;
  mName: string;
begin
  FAliases := TDictionary<string, string>.Create;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(FContext.Tree.Root);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if mNode.Kind = TSyntaxKind.TypeDecl then
      begin
        mReference := mNode.FindChild(TSyntaxKind.TypeReference);
        mName := LowerCase(mNode.Name);
        if (mReference <> nil) and not FAliases.ContainsKey(mName) and (Text(mReference) <> '') then
        begin
          FAliases.Add(mName, Text(mReference));
        end;
        Continue;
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

// Typtext einer Typdeklaration der Datei (TPreise = TDictionary<string, Double>), sonst ''.
function TDictionaryGetWithoutCheckScan.AliasOf(const AName: string): string;
begin
  if FAliases = nil then
  begin
    CollectAliases;
  end;
  if not FAliases.TryGetValue(LowerCase(AName), Result) then
  begin
    Result := '';
  end;
end;

// Wertetyp V aus TDictionary<K, V> bzw. TObjectDictionary<K, V>; '' wenn ADict kein Dictionary ist.
function TDictionaryGetWithoutCheckScan.ValueType(ADict: TSyntaxNode): string;
var
  mName, mTypeName: string;
  mOpen: Integer;
begin
  Result := '';
  mName := TSyntaxNodes.FieldName(ADict);
  if mName = '' then
  begin
    Exit;
  end;
  mTypeName := FTypes.DeclaredType(mName, ADict.StartPos);
  if (mTypeName <> '') and (Pos('<', mTypeName) = 0) then
  begin
    mTypeName := AliasOf(mTypeName);
  end;
  if IsDictionaryType(mTypeName, mOpen) then
  begin
    Result := SecondTypeArgument(mTypeName, mOpen);
  end;
end;

// Äußerste Routine: anonyme Methoden (Vergleicher, Aufgaben) sehen die Anweisungen davor.
function TDictionaryGetWithoutCheckScan.Routine(ANode: TSyntaxNode): TSyntaxNode;
var
  mParent: TSyntaxNode;
begin
  Result := FContext.Tree.Root;
  mParent := ANode.Parent;
  while mParent <> nil do
  begin
    if mParent.Kind = TSyntaxKind.RoutineDecl then
    begin
      Result := mParent;
    end;
    mParent := mParent.Parent;
  end;
end;

function TDictionaryGetWithoutCheckScan.MentionsKeys(ANode: TSyntaxNode): Boolean;
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  Result := False;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind = TSyntaxKind.MemberAccess) and SameText(mNode.Name, 'Keys') then
      begin
        Exit(True);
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

function TDictionaryGetWithoutCheckScan.MentionsAny(ANode: TSyntaxNode; const ANames: TArray<string>): Boolean;
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  Result := False;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind = TSyntaxKind.Identifier) and MatchText(mNode.Name, ANames) then
      begin
        Exit(True);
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

// Namen, deren Wert aus Keys eines Dictionarys stammt: for K in D.Keys, Namen := D.Keys.ToArray,
// for N in Namen, for Pair in D mit K := Pair.Key. Bis zum Fixpunkt, weil Ketten über mehrere
// Variablen gehen.
function TDictionaryGetWithoutCheckScan.KeyNames(AScope: TSyntaxNode): TArray<string>;
var
  mNames: TArray<string>;
  mChanged: Boolean;

  // Stammt ASource (bei ANode) aus Keys, aus einem schon bekannten Namen oder als for-in aus einem Dictionary?
  function DerivesFromKeys(ANode, ASource: TSyntaxNode): Boolean;
  begin
    Result := MentionsKeys(ASource) or MentionsAny(ASource, mNames) or
      ((ANode.Kind = TSyntaxKind.ForInStatement) and (ValueType(ASource) <> ''));
  end;

  procedure Collect(ANode: TSyntaxNode);
  var
    mPending: TStack<TSyntaxNode>;
    mNode: TSyntaxNode;
    mIndex: Integer;
    mSource: TSyntaxNode;
    mName: string;
  begin
    // Iterativ (tiefe Bäume sprengen den Stapel nicht), Reihenfolge wie die frühere Rekursion.
    mPending := TStack<TSyntaxNode>.Create;
    try
      mPending.Push(ANode);
      while mPending.Count > 0 do
      begin
        mNode := mPending.Pop;
        mName := '';
        mSource := nil;
        if (mNode.Kind = TSyntaxKind.ForInStatement) and (mNode.ChildCount >= 2) then
        begin
          mName := mNode.Name;
          mSource := mNode[mNode.ChildCount - 2];
        end
        else if (mNode.Kind = TSyntaxKind.AssignStatement) and (mNode.ChildCount = 2) and
          (mNode[0].Kind = TSyntaxKind.Identifier) then
        begin
          mName := mNode[0].Name;
          mSource := mNode[1];
        end;
        if (mSource <> nil) and not MatchText(mName, mNames) and DerivesFromKeys(mNode, mSource) then
        begin
          mNames := mNames + [mName];
          mChanged := True;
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
  mNames := nil;
  repeat
    mChanged := False;
    Collect(AScope);
  until not mChanged;
  Result := mNames;
end;

// Add, AddOrSetValue oder TryAdd auf ADict?
function TDictionaryGetWithoutCheckScan.IsFillCall(ANode: TSyntaxNode; const ADict: string): Boolean;
begin
  Result := (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount >= 2) and
    (ANode[0].Kind = TSyntaxKind.MemberAccess) and (ANode[0].ChildCount = 1);
  Result := Result and (Key(ANode[0][0]) = ADict) and MatchText(ANode.Name, cDictionaryFills);
end;

// ADict[K] := …, aber nicht der geprüfte Zugriff AAccess selbst?
function TDictionaryGetWithoutCheckScan.IsIndexWrite(ANode, AAccess: TSyntaxNode; const ADict: string): Boolean;
begin
  Result := (ANode.Kind = TSyntaxKind.AssignStatement) and (ANode.ChildCount = 2) and (ANode[0] <> AAccess) and
    (ANode[0].Kind = TSyntaxKind.IndexAccess);
  Result := Result and (ANode[0].ChildCount = 2) and (Key(ANode[0][0]) = ADict);
end;

// Übergibt der Aufruf ANode das Dictionary ADict als Argument?
function TDictionaryGetWithoutCheckScan.PassesAsArgument(ANode: TSyntaxNode; const ADict: string): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  mIndex := 1;
  while not Result and (ANode.Kind = TSyntaxKind.Call) and (mIndex < ANode.ChildCount) do
  begin
    Result := Key(ANode[mIndex]) = ADict;
    Inc(mIndex);
  end;
end;

// Füllt ANode das Dictionary ADict (Add, AddOrSetValue, Dict[K] := …) oder übergibt es einer Routine, die es
// füllen kann (ReadProperties(…, Infos), #1109)?
function TDictionaryGetWithoutCheckScan.Fills(ANode, AAccess: TSyntaxNode; const ADict: string): Boolean;
begin
  Result := IsFillCall(ANode, ADict) or IsIndexWrite(ANode, AAccess, ADict) or PassesAsArgument(ANode, ADict);
end;

// Füllt ein Knoten in ALoop hinter AAccess das Dictionary ADict?
function TDictionaryGetWithoutCheckScan.FillsAfter(ALoop, AAccess: TSyntaxNode; const ADict: string): Boolean;
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  Result := False;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ALoop);
    while not Result and (mPending.Count > 0) do
    begin
      mNode := mPending.Pop;
      Result := (mNode.StartOffset > AAccess.EndOffset) and Fills(mNode, AAccess, ADict);
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

// Füllt eine Schleife um AAccess ADict, auch hinter dem Zugriff? Dann füllt ein früherer Durchlauf
// (die Kinder vor dem Knoten, auch über eine innere for-Schleife, #1109).
function TDictionaryGetWithoutCheckScan.FilledInLoop(AScope, AAccess: TSyntaxNode; const ADict: string): Boolean;
var
  mLoop: TSyntaxNode;
begin
  Result := False;
  mLoop := AAccess.Parent;
  while not Result and (mLoop <> nil) and (mLoop <> AScope) do
  begin
    Result := (mLoop.Kind in [TSyntaxKind.WhileStatement, TSyntaxKind.RepeatStatement, TSyntaxKind.ForStatement,
      TSyntaxKind.ForInStatement]) and FillsAfter(mLoop, AAccess, ADict);
    mLoop := mLoop.Parent;
  end;
end;

// Ein Feld (oder eine globale Variable), das die Unit an anderer Stelle füllt: Welche Schlüssel drin sind,
// sichert die Klasse über ihre Methoden hinweg (FOrder und FPending im Gleichschritt, Tabelle je Control beim
// Aufbau); das sieht die Prüfung einer einzelnen Routine nicht (#1109).
function TDictionaryGetWithoutCheckScan.FieldFilledInUnit(AScope, AAccess, ADictNode: TSyntaxNode;
  const ADict: string): Boolean;
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  Result := False;
  if (ADictNode.Kind = TSyntaxKind.Identifier) and DeclaredLocally(AScope, ADictNode.Name) then
  begin
    Exit;
  end;
  if not (ADictNode.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) then
  begin
    Exit;
  end;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(FContext.Tree.Root);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if Fills(mNode, AAccess, ADict) then
      begin
        Exit(True);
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

// ContainsKey oder TryGetValue auf ADict mit dem Schlüssel AKey?
function TDictionaryGetWithoutCheckScan.ChecksKey(ANode: TSyntaxNode; const ADict, AKey: string): Boolean;
begin
  Result := (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount >= 2) and
    (ANode[0].Kind = TSyntaxKind.MemberAccess) and (ANode[0].ChildCount = 1);
  Result := Result and (Key(ANode[0][0]) = ADict) and MatchText(ANode.Name, cDictionaryKeyChecks) and
    (Key(ANode[1]) = AKey);
end;

// ContainsKey/TryGetValue mit demselben Schlüssel oder Add, AddOrSetValue, Dict[K] := … vor AAccess.
function TDictionaryGetWithoutCheckScan.Checked(AScope, AAccess: TSyntaxNode; const ADict, AKey: string): Boolean;
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
begin
  Result := FilledInLoop(AScope, AAccess, ADict);
  // Iterativ (tiefe Bäume sprengen den Stapel nicht); Kinder ab dem Ende des Zugriffs bleiben wie zuvor aus.
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(AScope);
    while not Result and (mPending.Count > 0) do
    begin
      mNode := mPending.Pop;
      Result := (mNode.StartOffset < AAccess.StartOffset) and (ChecksKey(mNode, ADict, AKey) or
        Fills(mNode, AAccess, ADict));
      PushChildrenBefore(mPending, mNode, AAccess.EndOffset);
    end;
  finally
    mPending.Free;
  end;
end;

function TDictionaryGetWithoutCheckScan.DefaultValue(const AType: string): string;
begin
  if TDeclaredTypes.IsInt32(AType) or TDeclaredTypes.IsInt64(AType) or TDeclaredTypes.IsFloat(AType) or
    SameText(AType, 'Currency') then
  begin
    Result := '0';
  end
  else if MatchText(AType, ['string', 'UnicodeString', 'AnsiString', 'WideString']) then
  begin
    Result := '''''';
  end
  else if SameText(AType, 'Boolean') then
  begin
    Result := 'False';
  end
  else
  begin
    Result := 'Default(' + AType + ')';
  end;
end;

// X := Dict[K]; für sich, X eine Variable vom Wertetyp: if not Dict.TryGetValue(K, X) then X := 0.
function TDictionaryGetWithoutCheckScan.Fixes(AAccess, ADictNode: TSyntaxNode;
  const AValueType: string): TArray<TRuleFix>;
var
  mStatement, mTarget: TSyntaxNode;
  mIndent: string;
begin
  Result := nil;
  mStatement := AAccess.Parent;
  if not IsListedAssignment(mStatement, AAccess) then
  begin
    Exit;
  end;
  mTarget := mStatement[0];
  if (mTarget.Kind <> TSyntaxKind.Identifier) or
    not SameText(FTypes.DeclaredType(mTarget.Name, mTarget.StartPos), AValueType) then
  begin
    Exit;
  end;
  mIndent := StringOfChar(' ', mStatement.StartPos.Character);
  Result := [TRuleFix.Create(cTexts[TRtlTypePatternsCollectionsText.ToTryGetValue].Text,
    [TTextEdit.Create(TTextRange.Create(mStatement.StartPos,
    mStatement.EndPos), 'if not ' + Text(ADictNode) + '.TryGetValue(' + Text(AAccess[AAccess.ChildCount - 1]) +
    ', ' + mTarget.Name + ') then' + FLineBreak + mIndent + '  ' + mTarget.Name + ' := ' + DefaultValue(AValueType))])];
end;

procedure TDictionaryGetWithoutCheckScan.CheckAccess(AAccess: TSyntaxNode);
var
  mDictNode, mScope: TSyntaxNode;
  mValue: string;
begin
  if AAccess.ChildCount <> 2 then
  begin
    Exit;
  end;
  mDictNode := AAccess[0];
  // Dict.Items[K]
  if (mDictNode.Kind = TSyntaxKind.MemberAccess) and SameText(mDictNode.Name, 'Items') and (mDictNode.ChildCount = 1) then
  begin
    mDictNode := mDictNode[0];
  end;
  // Schreiben: Dict[K] := V legt an bzw. überschreibt.
  if (AAccess.Parent <> nil) and (AAccess.Parent.Kind = TSyntaxKind.AssignStatement) and
    (AAccess.Parent[0] = AAccess) then
  begin
    Exit;
  end;
  mValue := ValueType(mDictNode);
  if mValue = '' then
  begin
    Exit;
  end;
  mScope := Routine(AAccess);
  if Checked(mScope, AAccess, Key(mDictNode), Key(AAccess[1])) or MentionsAny(AAccess[1], KeyNames(mScope)) or
    FieldFilledInUnit(mScope, AAccess, mDictNode, Key(mDictNode)) then
  begin
    Exit;
  end;
  FReport.Add(TTextRange.Create(AAccess.StartPos, AAccess.EndPos),
    cTexts[TRtlTypePatternsCollectionsText.KeyNotChecked].Text, TRuleConfidence.Medium, Fixes(AAccess, mDictNode,
    mValue));
end;

procedure TDictionaryGetWithoutCheckScan.Visit(ANode: TSyntaxNode);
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
      if mNode.Kind = TSyntaxKind.IndexAccess then
      begin
        CheckAccess(mNode);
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

procedure TDictionaryGetWithoutCheckScan.Run;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  FLineBreak := TTextLines.LineBreakOf(FContext.Text);
  FTypes := TDeclaredTypes.Create(FContext.Tree, FContext.Text);
  FAliases := nil;
  try
    Visit(FContext.Tree.Root);
  finally
    FAliases.Free;
    FTypes.Free;
  end;
end;

procedure TDictionaryGetWithoutCheckRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TDictionaryGetWithoutCheckScan;
begin
  mScan := TDictionaryGetWithoutCheckScan.Create(AContext, AReport);
  mScan.Run;
end;

end.
