/// <summary>Befehl atlas.server.conditionBreakdown (#3927): „Bedingung zerlegen“ beim Debug-Halt; die Bedingung der
/// Anweisung am Halt mit allen Teilen, ihrem Text zum Auswerten und dem Urteil, ob das ohne Rückfrage geht.</summary>
/// <remarks>
/// Argumente: [uri, line] (Zeile ab 0).
/// Antwort: {"format": 1, "condition": {"kind": "if", "line": 22, "endLine": 23, "character": 7, "fullEval": false,
///   "parts": [{"kind": "or", "operator": "or", "text": "…", "expression": "…", "parent": -1, "line": 22,
///   "character": 7, "safe": true, "reason": "", "constant": false}, …]}}
/// condition fehlt, wenn an der Zeile keine Bedingung beginnt oder sie sich nicht vollständig nennen lässt.
/// kind ist if, while, until, case oder assert:
///   - if, while und case zählen vom Schlüsselwort bis zum Ende der Bedingung, auch else if und ein if als Zweig ohne
///     begin; until ab der Zeile des Worts until; Assert als freistehende Anweisung über ihre ganze Länge (Bedingung
///     ist das erste Argument), aber nicht unter {$C-} und nicht, wenn eine eigene Routine so heißt.
///   - Mehrere in einer Zeile: die erste. Liegt die Zeile in einer anonymen Methode, die weiter oben beginnt, zählen
///     nur deren Anweisungen.
///   - Steht zwischen dem Schlüsselwort und dem Ende der Bedingung ein {$I Datei} oder beginnt dort ein Zweig, dessen
///     Geltung der Server nicht kennt, gibt es keine Antwort: Der Text im Editor ist dann nicht die Bedingung.
///   - Mehr als cMaxParts Teile: keine Antwort. Eine gekürzte Liste ergäbe falsche Ergebnisse, weil and, or und xor
///     aus ihren Gliedern berechnet werden.
/// parts: Baum in Vorordnung wie bei „Warum bin ich hier?“ (Lsp.Internals.EnclosingConditions), immer vollständig; bei
/// case ist
/// der Selektor ein einziger Teil der Art value.
///   - expression: der ganze Ausdruck in einer Zeile, ohne Kommentare, Direktiven und inaktive Zweige; text ist
///     dasselbe, gekürzt auf TLspEnclosingConditions.cMaxText Zeichen.
///   - safe, reason: Lsp.Internals.ConditionSafety, für den Teil samt allen Unterteilen.
///   - constant: ein Teil der Art value, dessen Wert schon im Quelltext steht (Literal, Konstante, Aufzählungswert,
///     Menge daraus, Typname).
/// fullEval: Am Halt gilt {$B+}, alle Teile laufen.</remarks>
unit Lsp.Internals.ConditionBreakdown;

interface

uses
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.CompilerSwitches,
  Atlas.Common.Pascal.Preprocessor,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Semantics.NameResolver,
  Lsp.Internals.ConditionSafety,
  Lsp.Internals.EnclosingConditions;

type
  /// <summary>Teil der Bedingung mit seinem Ausdruck und dem Urteil über das Auswerten.</summary>
  TLspBreakdownPart = record
    /// <summary>Art, Operator, gekürzter Text, Elternteil und Stelle.</summary>
    Part: TLspConditionPart;
    /// <summary>Der ganze Ausdruck in einer Zeile.</summary>
    Expression: string;
    /// <summary>Darf er ohne Rückfrage ausgewertet werden? Constant nur bei der Art value.</summary>
    Verdict: TLspConditionVerdict;
  end;

  /// <summary>Bedingung der Anweisung am Halt.</summary>
  TLspBrokenCondition = record
    /// <summary>if, while, until, case oder assert.</summary>
    Kind: string;
    /// <summary>Anfang und Ende der Bedingung.</summary>
    Range: TTextRange;
    /// <summary>Gilt dort {$B+}?</summary>
    FullEval: Boolean;
    /// <summary>Teile, Eltern vor ihren Kindern.</summary>
    Parts: TArray<TLspBreakdownPart>;
  end;

  /// <summary>Compiler-Schalter an der Stelle APosition.</summary>
  TLspSwitchStateAt = reference to function(const APosition: TTextPosition): TCompilerSwitchState;

  /// <summary>Sucht die Bedingung am Halt und zerlegt sie; Regeln siehe Unit-Kopf.</summary>
  TLspConditionBreakdown = class
  public const
    cCommand = 'atlas.server.conditionBreakdown';
    /// <summary>Bedingungen mit mehr Teilen zerlegt der Server nicht.</summary>
    cMaxParts = 200;
  private type
    /// <summary>Anweisung mit Bedingung, die in Frage kommt.</summary>
    TCandidate = record
      /// <summary>if, while, until, case oder assert.</summary>
      Kind: string;
      /// <summary>Ausdruck der Bedingung; nil ohne Fund.</summary>
      Condition: TSyntaxNode;
      /// <summary>Anfang des Schlüsselworts (if, while, case, until) bzw. der Anweisung (Assert).</summary>
      Start: TTextPosition;
      /// <summary>Start als Offset im Text.</summary>
      StartOffset: Integer;
      /// <summary>Letzte Zeile, an der ein Halt noch diese Bedingung meint.</summary>
      EndLine: Integer;
    end;
  private
    FResolver: TNameResolver;
    FShared: ISharedSyntaxTree;
    FText: string;
    FFileName: string;
    FStateAt: TLspSwitchStateAt;
    // Inaktive Zweige: Der Baum kennt sie nicht, seine Token schon.
    FInactive: TArray<TTextRange>;
    /// <summary>Innerste anonyme Methode, die vor Zeile ALine beginnt und sie enthält; ohne die Wurzel.</summary>
    function ScopeAt(ALine: Integer): TSyntaxNode;
    /// <summary>Erste Anweisung mit Bedingung an Zeile ALine; False ohne.</summary>
    function CandidateAt(ALine: Integer; out ACandidate: TCandidate): Boolean;
    /// <summary>ANode als Anweisung mit Bedingung; False bei anderen Knoten und unvollständigem Code.</summary>
    function AsCandidate(ANode: TSyntaxNode; out ACandidate: TCandidate): Boolean;
    /// <summary>repeat … until: Anfang ist das Wort until.</summary>
    function UntilCandidate(ANode: TSyntaxNode; out ACandidate: TCandidate): Boolean;
    /// <summary>Assert(Bedingung, …) der Unit System, für das der Compiler Code erzeugt.</summary>
    function AssertCandidate(ANode: TSyntaxNode; out ACandidate: TCandidate): Boolean;
    /// <summary>Steht zwischen Schlüsselwort und Ende der Bedingung etwas, das der Text nicht zeigt: Include-Datei
    /// oder der Anfang eines Zweigs mit unbekannter Geltung? Die Bedingung selbst beginnt erst hinter einer Direktive
    /// (if {$I Teil.inc} and B then).</summary>
    function IsUncertain(const ACandidate: TCandidate): Boolean;
    /// <summary>Teile der Bedingung mit Ausdruck und Urteil; False bei mehr als cMaxParts.</summary>
    function PartsOf(const ACandidate: TCandidate; out AParts: TArray<TLspBreakdownPart>): Boolean;
    /// <summary>Antwort zu ACondition; der Aufrufer übernimmt das Objekt.</summary>
    class function ConditionToJson(const ACondition: TLspBrokenCondition): TJSONObject; static;
  public
    /// <summary>AShared ist der Baum von AText (AFileName); AStateAt wird nur gefragt, wenn an der Zeile eine
    /// Bedingung steht.</summary>
    constructor Create(AResolver: TNameResolver; const AShared: ISharedSyntaxTree; const AText, AFileName: string;
      const AStateAt: TLspSwitchStateAt);
    /// <summary>Schalterstand je Stelle der Datei AShared mit den Projektangaben AInput; AOptions sind die Optionen
    /// des Editor-Baums. Der Lauf des Präprozessors kommt vom Baum oder, wenn er keinen brauchte, mit der ersten
    /// Frage.</summary>
    class function SwitchStates(const AShared: ISharedSyntaxTree; const AOptions: TPreprocessorOptions;
      const AInput: TCompilerSwitchInput): TLspSwitchStateAt; static;
    /// <summary>Bedingung an der Zeile ALine (ab 0); False ohne.</summary>
    function Find(ALine: Integer; out ACondition: TLspBrokenCondition): Boolean;
    /// <summary>Der Befehl: Antwort als JSON (format 1).</summary>
    function Execute(ALine: Integer): TJSONObject;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.ExpressionText;

type
  TCandidate = TLspConditionBreakdown.TCandidate;

/// <summary>Steht A vor B?</summary>
function Before(const A, B: TTextPosition): Boolean;
begin
  Result := (A.Line < B.Line) or ((A.Line = B.Line) and (A.Character < B.Character));
end;

/// <summary>AText, höchstens cMaxText Zeichen samt „…“.</summary>
function Shortened(const AText: string): string;
begin
  Result := AText;
  if Length(Result) > TLspEnclosingConditions.cMaxText then
  begin
    Result := Copy(Result, 1, TLspEnclosingConditions.cMaxText - 1) + '…';
  end;
end;

/// <summary>Nur die Direktiven von ATree, jede an ihrer Stelle. Für die Schalter einer Datei ohne $IFDEF genügt das
/// dem Präprozessor; der ganze Text einer großen Unit kostet ihn über 100 ms.</summary>
function DirectivesOf(ATree: TSyntaxTree): string;
var
  mText: TStringBuilder;
  mToken: TPascalToken;
  mEnd: TTextPosition;
begin
  mEnd := TTextPosition.Create(0, 0);
  mText := TStringBuilder.Create;
  try
    for mToken in ATree.Tokens do
    begin
      if mToken.Kind = TPascalTokenKind.Directive then
      begin
        if mToken.StartPos.Line > mEnd.Line then
        begin
          mText.Append(StringOfChar(Char(#10), mToken.StartPos.Line - mEnd.Line));
          mEnd.Character := 0;
        end;
        mText.Append(StringOfChar(Char(' '), mToken.StartPos.Character - mEnd.Character));
        mText.Append(mToken.Text);
        mEnd := mToken.EndPos;
      end;
    end;
    Result := mText.ToString;
  finally
    mText.Free;
  end;
end;

{ TLspConditionBreakdown }

constructor TLspConditionBreakdown.Create(AResolver: TNameResolver; const AShared: ISharedSyntaxTree;
  const AText, AFileName: string; const AStateAt: TLspSwitchStateAt);
begin
  inherited Create;
  FResolver := AResolver;
  FShared := AShared;
  FText := AText;
  FFileName := AFileName;
  FStateAt := AStateAt;
  FInactive := TPascalPreprocessor.MainInactive(AShared.Processed);
end;

class function TLspConditionBreakdown.SwitchStates(const AShared: ISharedSyntaxTree;
  const AOptions: TPreprocessorOptions; const AInput: TCompilerSwitchInput): TLspSwitchStateAt;
var
  mProcessed: TPreprocessorResult;
begin
  mProcessed := AShared.Processed;
  Result :=
    function(const APosition: TTextPosition): TCompilerSwitchState
    begin
      if Length(mProcessed.Files) = 0 then
      begin
        mProcessed := TPascalPreprocessor.Process(DirectivesOf(AShared.Tree), AOptions);
      end;
      Result := TCompilerSwitches.At(mProcessed, APosition, AInput);
    end;
end;

function TLspConditionBreakdown.ScopeAt(ALine: Integer): TSyntaxNode;
var
  mScope: TSyntaxNode;
begin
  mScope := FShared.Tree.Root;
  FShared.Tree.Root.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    begin
      Result := TSyntaxSearchStep.Descend;
      if (ANode.StartPos.Line > ALine) or (ANode.EndPos.Line < ALine) then
      begin
        Result := TSyntaxSearchStep.Skip;
      end
      else if (ANode.Kind = TSyntaxKind.AnonymousMethod) and (ANode.StartPos.Line < ALine) then
      begin
        mScope := ANode;
      end;
    end);
  Result := mScope;
end;

function TLspConditionBreakdown.CandidateAt(ALine: Integer; out ACandidate: TCandidate): Boolean;
var
  mBest: TCandidate;
begin
  mBest := Default(TCandidate);
  ScopeAt(ALine).Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    var
      mCandidate: TCandidate;
    begin
      Result := TSyntaxSearchStep.Descend;
      if (ANode.StartPos.Line > ALine) or (ANode.EndPos.Line < ALine) then
      begin
        Result := TSyntaxSearchStep.Skip;
      end
      else if AsCandidate(ANode, mCandidate) and (mCandidate.Start.Line <= ALine) and
        (mCandidate.EndLine >= ALine) and ((mBest.Condition = nil) or Before(mCandidate.Start, mBest.Start)) then
      begin
        mBest := mCandidate;
      end;
    end);
  ACandidate := mBest;
  Result := mBest.Condition <> nil;
end;

function TLspConditionBreakdown.AsCandidate(ANode: TSyntaxNode; out ACandidate: TCandidate): Boolean;
begin
  ACandidate := Default(TCandidate);
  case ANode.Kind of
    TSyntaxKind.IfStatement:
      ACandidate.Kind := 'if';
    TSyntaxKind.WhileStatement:
      ACandidate.Kind := 'while';
    TSyntaxKind.CaseStatement:
      ACandidate.Kind := 'case';
    TSyntaxKind.RepeatStatement:
      Exit(UntilCandidate(ANode, ACandidate));
    TSyntaxKind.CallStatement:
      Exit(AssertCandidate(ANode, ACandidate));
  else
    // Keine Anweisung mit Bedingung.
  end;
  Result := (ACandidate.Kind <> '') and (ANode.ChildCount > 0) and (ANode[0].Kind <> TSyntaxKind.Error);
  if Result then
  begin
    ACandidate.Condition := ANode[0];
    ACandidate.Start := ANode.StartPos;
    ACandidate.StartOffset := ANode.StartOffset;
    ACandidate.EndLine := ANode[0].EndPos.Line;
  end;
end;

function TLspConditionBreakdown.UntilCandidate(ANode: TSyntaxNode; out ACandidate: TCandidate): Boolean;
var
  mTokens: TArray<TPascalToken>;
  mCondition: TSyntaxNode;
  mToken: Integer;
begin
  ACandidate := Default(TCandidate);
  if ANode.ChildCount = 0 then
  begin
    Exit(False);
  end;
  // Kinder: die Anweisungen, zuletzt die Bedingung. Ohne until davor ist der Code unvollständig.
  mCondition := ANode[ANode.ChildCount - 1];
  mTokens := FShared.Tree.Tokens;
  mToken := FShared.Tree.FirstTokenFrom(mCondition.StartOffset) - 1;
  while (mToken >= 0) and (mTokens[mToken].Kind in [TPascalTokenKind.Comment, TPascalTokenKind.Directive]) do
  begin
    Dec(mToken);
  end;
  Result := (mToken >= 0) and mTokens[mToken].IsKeyword('until') and (mCondition.Kind <> TSyntaxKind.Error);
  if Result then
  begin
    ACandidate.Kind := 'until';
    ACandidate.Condition := mCondition;
    ACandidate.Start := mTokens[mToken].StartPos;
    ACandidate.StartOffset := mTokens[mToken].Offset;
    ACandidate.EndLine := mCondition.EndPos.Line;
  end;
end;

function TLspConditionBreakdown.AssertCandidate(ANode: TSyntaxNode; out ACandidate: TCandidate): Boolean;
var
  mCall: TSyntaxNode;
  mSymbol: TResolvedSymbol;
  mSwitch: TSwitchEntry;
begin
  ACandidate := Default(TCandidate);
  Result := (ANode.ChildCount > 0) and (ANode[0].Kind = TSyntaxKind.Call) and (ANode[0].ChildCount > 1) and
    (ANode[0][0].Kind = TSyntaxKind.Identifier) and SameText(ANode[0][0].Name, 'Assert');
  if not Result then
  begin
    Exit;
  end;
  mCall := ANode[0];
  mSymbol := FResolver.Resolve(FShared.Tree, FFileName, mCall[0].StartPos);
  Result := not mSymbol.Found or SameText(mSymbol.UnitName, 'System');
  for mSwitch in FStateAt(ANode.StartPos).Switches do
  begin
    // Unter {$C-} erzeugt der Compiler für Assert keinen Code.
    Result := Result and not ((mSwitch.Name = 'C') and (mSwitch.Value = '-'));
  end;
  if Result then
  begin
    ACandidate.Kind := 'assert';
    ACandidate.Condition := mCall[1];
    ACandidate.Start := ANode.StartPos;
    ACandidate.StartOffset := ANode.StartOffset;
    ACandidate.EndLine := ANode.EndPos.Line;
  end;
end;

function TLspConditionBreakdown.IsUncertain(const ACandidate: TCandidate): Boolean;
var
  mUnclear, mCondition: TTextRange;
begin
  // Der Text findet auch Dateien, die nicht zu lesen waren.
  Result := TPascalPreprocessor.HasIncludes(Copy(FText, ACandidate.StartOffset + 1,
    ACandidate.Condition.EndOffset - ACandidate.StartOffset));
  // Eine Anweisung aus einer Include-Datei steht an deren Direktive.
  mCondition := TTextRange.Create(ACandidate.Start, ACandidate.Condition.EndPos);
  for mUnclear in TPascalPreprocessor.MainUncertain(FShared.Processed) +
    TPascalPreprocessor.MainIncludes(FShared.Processed) do
  begin
    Result := Result or mCondition.Contains(mUnclear.StartPos);
  end;
end;

function TLspConditionBreakdown.PartsOf(const ACandidate: TCandidate;
  out AParts: TArray<TLspBreakdownPart>): Boolean;
var
  mSplitter: TLspEnclosingConditions;
  mSafety: TLspConditionSafety;
  mParts: TLspConditionParts;
  mIndex: Integer;
begin
  mParts := nil;
  // Aufrufe meldet hier Lsp.Internals.ConditionSafety, der Zerleger braucht keine Aufrufstellen.
  mSplitter := TLspEnclosingConditions.Create(FShared.Tree, FText, nil);
  try
    if ACandidate.Kind = 'case' then
    begin
      // Der Selektor ist ein Wert: and und or darin rechnen bitweise.
      mSplitter.AppendValue(mParts, ACandidate.Condition);
    end
    else
    begin
      mParts := mSplitter.ConditionParts(ACandidate.Condition);
    end;
  finally
    mSplitter.Free;
  end;
  AParts := nil;
  Result := Length(mParts) <= cMaxParts;
  if not Result then
  begin
    Exit;
  end;
  SetLength(AParts, Length(mParts));
  mSafety := TLspConditionSafety.Create(FResolver, FShared.Tree, FFileName);
  try
    for mIndex := 0 to High(mParts) do
    begin
      AParts[mIndex].Part := mParts[mIndex];
      AParts[mIndex].Expression := TExpressionText.OneLine(FShared.Tree, mParts[mIndex].Node, FInactive);
      AParts[mIndex].Part.Text := Shortened(AParts[mIndex].Expression);
      AParts[mIndex].Verdict := mSafety.Check(mParts[mIndex].Node);
      AParts[mIndex].Verdict.Constant := AParts[mIndex].Verdict.Constant and (mParts[mIndex].Kind = 'value');
    end;
  finally
    mSafety.Free;
  end;
end;

function TLspConditionBreakdown.Find(ALine: Integer; out ACondition: TLspBrokenCondition): Boolean;
var
  mCandidate: TCandidate;
begin
  ACondition := Default(TLspBrokenCondition);
  Result := CandidateAt(ALine, mCandidate) and not IsUncertain(mCandidate) and
    PartsOf(mCandidate, ACondition.Parts);
  if Result then
  begin
    ACondition.Kind := mCandidate.Kind;
    ACondition.Range := TTextRange.Create(mCandidate.Condition.StartPos, mCandidate.Condition.EndPos);
    ACondition.FullEval := FStateAt(mCandidate.Condition.StartPos).BoolEval.Value = '+';
  end;
end;

class function TLspConditionBreakdown.ConditionToJson(const ACondition: TLspBrokenCondition): TJSONObject;
var
  mParts: TJSONArray;
  mPart: TLspBreakdownPart;
  mItem: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('kind', ACondition.Kind);
  Result.AddPair('line', TJSONNumber.Create(ACondition.Range.StartPos.Line));
  Result.AddPair('endLine', TJSONNumber.Create(ACondition.Range.EndPos.Line));
  Result.AddPair('character', TJSONNumber.Create(ACondition.Range.StartPos.Character));
  Result.AddPair('fullEval', TJSONBool.Create(ACondition.FullEval));
  mParts := TJSONArray.Create;
  Result.AddPair('parts', mParts);
  for mPart in ACondition.Parts do
  begin
    mItem := TLspEnclosingConditions.PartToJson(mPart.Part);
    // Statt call sagt reason, warum ein Teil nur auf Klick läuft.
    mItem.RemovePair('call').Free;
    mItem.AddPair('expression', mPart.Expression);
    mItem.AddPair('safe', TJSONBool.Create(mPart.Verdict.Safe));
    mItem.AddPair('reason', mPart.Verdict.Reason);
    mItem.AddPair('constant', TJSONBool.Create(mPart.Verdict.Constant));
    mParts.AddElement(mItem);
  end;
end;

function TLspConditionBreakdown.Execute(ALine: Integer): TJSONObject;
var
  mCondition: TLspBrokenCondition;
begin
  Result := TJSONObject.Create;
  Result.AddPair('format', TJSONNumber.Create(1));
  if Find(ALine, mCondition) then
  begin
    Result.AddPair('condition', ConditionToJson(mCondition));
  end;
end;

end.
