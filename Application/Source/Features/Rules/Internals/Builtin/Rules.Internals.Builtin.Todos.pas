/// <summary>Regeln todo-comment und commented-out-code: offene TODO-Einträge und auskommentierter Code.</summary>
/// <remarks>
/// Offene TODO-Einträge als Hinweis-Diagnosen (#68), Regel todo-comment.
/// Die Regel ist freiwillig: Sie läuft nur, wenn sie in atlas.json
/// eingeschaltet ist (oder im Profil strict), z. B.
///   "rules": { "todo-comment": { "severity": "hint", "keywords": ["TODO", "FIXME", "HACK"] } }
/// Der Treffer liegt auf dem ganzen Kommentar; erledigte Einträge ({ DONE … })
/// meldet sie nie. Die Option "keywords" stellt die Marken offener Einträge
/// ein (Vorgabe TODO und FIXME); sie gilt auch, wenn die Regel aus ist, für
/// get_todos, atlas.server.todos und --todos (Atlas.Common.Todos.Keywords).
///
/// commented-out-code (#942): mindestens "minLines" (Vorgabe 3) aufeinander-
/// folgende Kommentarzeilen (// je Zeile oder ein mehrzeiliger { }-Kommentar),
/// die sich als Anweisungen, Deklarationen oder Klassenmitglieder parsen
/// lassen. Prosa am Anfang und Ende des Blocks bleibt außen vor; mindestens
/// die Hälfte der Zeilen muss nach Code aussehen (;, :=, begin, end, then, do).
/// XMLDoc (///), Beispiele in &lt;code> oder hinter einer Prosazeile mit
/// Doppelpunkt ("so sieht es aus:") und Kommentare vor dem ersten Token
/// (Lizenzköpfe) bleiben stumm. Korrektur: die Zeilen entfernen.
/// </remarks>
unit Rules.Internals.Builtin.Todos;

interface

uses
  Atlas.Common.Todos.Keywords,
  Rules.Contract,
  Rules.Internals.Registry;

const
  cTodoCommentRuleId = Atlas.Common.Todos.Keywords.cTodoCommentRuleId;
  cCommentedOutCodeRuleId = 'commented-out-code';

type
  /// <summary>Meldet jeden offenen TODO-Eintrag.</summary>
  TTodoRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

  /// <summary>Meldet Blöcke auskommentierten Codes (#942).</summary>
  TCommentedOutCodeRule = class(TInterfacedObject, IRule)
  public const
    cDefaultMinLines = 3;
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Lassen sich ALines (Kommentarinhalt ohne //) als Pascal parsen: Anweisungen, Deklarationen
    /// oder Klassenmitglieder?</summary>
    class function ParsesAsCode(const ALines: TArray<string>): Boolean; static;
    /// <summary>Sieht die Zeile nach Code aus: endet auf ;, enthält := oder ist ein Blockwort?</summary>
    class function LooksLikeCode(const ALine: string): Boolean; static;
  end;

/// <summary>Trägt die Regeln TTodoRule und TCommentedOutCodeRule in ARegistry ein.</summary>
procedure RegisterTodoRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Text.Lines,
  Atlas.Common.Todos.Contract,
  Atlas.Common.Todos.Scanner,
  Atlas.Common.Todos.Report,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TTodosText = (TodoTitle, CommentedTitle, Commented, RemoveCommented);

const
  cTexts: array[TTodosText] of TAtlasText = (
    (De: 'Offener TODO-Kommentar'; En: 'Open TODO comment'),
    (De: 'Auskommentierter Code'; En: 'Commented-out code'),
    (De: '%d Zeilen auskommentierter Code; die Versionsverwaltung bewahrt ihn auf.';
     En: '%d lines of commented-out code; version control keeps it.'),
    (De: 'Auskommentierten Code entfernen'; En: 'Remove commented-out code'));

{$SCOPEDENUMS OFF}

{ TTodoRule }

function TTodoRule.Descriptor: TRuleDescriptor;
begin
  // Freiwillig (#68): läuft nur eingeschaltet, wie die experimentellen Regeln.
  Result := TRuleDescriptor.Create(cTodoCommentRuleId, TRuleSeverity.Hint, cTexts[TTodosText.TodoTitle].Text);
end;

procedure TTodoRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mEntries: TArray<TTodoEntry>;
  mEntry: TTodoEntry;
  mKeywords: TArray<string>;
begin
  mKeywords := TTodoKeywords.FromOptions(AContext.Options);
  if AContext.Tree <> nil then
  begin
    mEntries := TTodoScanner.FromTokens(AContext.Tree.Tokens, mKeywords);
  end
  else
  begin
    mEntries := TTodoScanner.FromTokens(TPascalLexer.Tokenize(AContext.Text), mKeywords);
  end;
  for mEntry in mEntries do
  begin
    if not mEntry.Done then
    begin
      AReport.Add(mEntry.Range, TTodoReport.Caption(mEntry));
    end;
  end;
end;

type
  // Eine Kommentarzeile: Zeilennummer, Inhalt ohne Kommentarzeichen, Bereich des Tokens.
  TCommentLine = record
    Line: Integer;
    Text: string;
    Range: TTextRange;
  end;

type
  /// <summary>Eine Prüfung einer Datei auf auskommentierten Code.</summary>
  TCommentedOutCodeScan = class
  private
    /// <summary>Datei, die geprüft wird, mit Baum und Optionen.</summary>
    FContext: TRuleContext;
    /// <summary>Nimmt die Meldungen auf.</summary>
    FReport: IRuleReport;
    /// <summary>Token der Datei.</summary>
    FTokens: TArray<TPascalToken>;
    /// <summary>So viele Codezeilen muss ein Block mindestens haben.</summary>
    FMinLines: Integer;
    /// <summary>Laufender Block aufeinanderfolgender Zeilenkommentare.</summary>
    FRun: TArray<TCommentLine>;
    /// <summary>Sind die Zeilen nach Abzug der Prosa am Anfang und Ende Code? AFirst/ALast: der Codeteil.</summary>
    function IsCommentedCode(const ALines: TArray<TCommentLine>; out AFirst, ALast: Integer): Boolean;
    /// <summary>Meldet ACount Zeilen Code im Bereich ARange; die Korrektur entfernt die Zeilen AFirstLine bis
    /// ALastLine.</summary>
    procedure Report(const ARange: TTextRange; ACount, AFirstLine, ALastLine: Integer);
    /// <summary>Aufeinanderfolgende //-Zeilen: nur der Codeteil wird gemeldet und entfernt.</summary>
    procedure Flush;
    /// <summary>Steht das Token als Erstes in seiner Zeile?</summary>
    function FirstInLine(AIndex: Integer): Boolean;
    /// <summary>Mehrzeiliger { }- bzw. (* *)-Kommentar: jede Zeile des Inhalts für sich; entfernt wird der ganze
    /// Kommentar.</summary>
    procedure JudgeBlock(AIndex: Integer);
    /// <summary>Zeilenkommentar: an den laufenden Block anhängen bzw. einen neuen beginnen.</summary>
    procedure AddLineComment(const AToken: TPascalToken);
    /// <summary>Index des ersten Tokens nach dem Dateikopf. Kommentare davor sind Lizenz und Beschreibung.</summary>
    function FirstCodeToken: Integer;
  public
    /// <summary>Merkt sich die Datei und den Empfänger der Meldungen.</summary>
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Prüft alle Kommentare hinter dem Dateikopf.</summary>
    procedure Run;
  end;

{ TCommentedOutCodeScan }

constructor TCommentedOutCodeScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
end;

function TCommentedOutCodeScan.IsCommentedCode(const ALines: TArray<TCommentLine>; out AFirst, ALast: Integer): Boolean;
var
  mIndex, mSignals, mPrevious: Integer;
  mTexts: TArray<string>;
begin
  Result := False;
  AFirst := 0;
  ALast := High(ALines);
  while (AFirst <= ALast) and not TCommentedOutCodeRule.LooksLikeCode(ALines[AFirst].Text) do
  begin
    Inc(AFirst);
  end;
  while (ALast >= AFirst) and not TCommentedOutCodeRule.LooksLikeCode(ALines[ALast].Text) do
  begin
    Dec(ALast);
  end;
  if ALast - AFirst + 1 < FMinLines then
  begin
    Exit;
  end;
  // Beispiel in der Dokumentation: <code> im Kommentar oder eingeleitet von „…:“.
  for mIndex := 0 to High(ALines) do
  begin
    if ContainsText(ALines[mIndex].Text, '<code') then
    begin
      Exit;
    end;
  end;
  mPrevious := AFirst - 1;
  while (mPrevious >= 0) and (Trim(ALines[mPrevious].Text) = '') do
  begin
    Dec(mPrevious);
  end;
  if (mPrevious >= 0) and EndsStr(':', Trim(ALines[mPrevious].Text)) then
  begin
    Exit;
  end;
  mTexts := nil;
  mSignals := 0;
  for mIndex := AFirst to ALast do
  begin
    mTexts := mTexts + [ALines[mIndex].Text];
    if TCommentedOutCodeRule.LooksLikeCode(ALines[mIndex].Text) then
    begin
      Inc(mSignals);
    end;
  end;
  Result := (mSignals * 2 >= Length(mTexts)) and TCommentedOutCodeRule.ParsesAsCode(mTexts);
end;

procedure TCommentedOutCodeScan.Report(const ARange: TTextRange; ACount, AFirstLine, ALastLine: Integer);
begin
  FReport.Add(ARange, cTexts[TTodosText.Commented].Fmt(
    [ACount]), TRuleConfidence.Medium, [TRuleFix.Create(cTexts[TTodosText.RemoveCommented].Text,
    [TTextEdit.Create(TTextRange.Create(AFirstLine, 0, ALastLine + 1, 0), '')])]);
end;

procedure TCommentedOutCodeScan.Flush;
var
  mFirst, mLast: Integer;
begin
  if (Length(FRun) >= FMinLines) and IsCommentedCode(FRun, mFirst, mLast) then
  begin
    Report(TTextRange.Create(FRun[mFirst].Range.StartPos, FRun[mLast].Range.EndPos), mLast - mFirst + 1,
      FRun[mFirst].Line, FRun[mLast].Line);
  end;
  FRun := nil;
end;

function TCommentedOutCodeScan.FirstInLine(AIndex: Integer): Boolean;
begin
  Result := (AIndex = 0) or (FTokens[AIndex - 1].EndPos.Line < FTokens[AIndex].StartPos.Line);
end;

procedure TCommentedOutCodeScan.JudgeBlock(AIndex: Integer);
var
  mToken: TPascalToken;
  mInner: string;
  mParts: TArray<string>;
  mLines: TArray<TCommentLine>;
  mIndex, mFirst, mLast: Integer;
  mItem: TCommentLine;
begin
  mToken := FTokens[AIndex];
  if StartsStr('(*', mToken.Text) then
  begin
    mInner := Copy(mToken.Text, 3, Length(mToken.Text) - 4);
  end
  else
  begin
    mInner := Copy(mToken.Text, 2, Length(mToken.Text) - 2);
  end;
  mParts := TTextLines.SplitLines(mInner);
  mLines := nil;
  for mIndex := 0 to High(mParts) do
  begin
    mItem.Line := mToken.StartPos.Line + mIndex;
    mItem.Text := mParts[mIndex];
    mItem.Range := TTextRange.Create(mToken.StartPos, mToken.EndPos);
    mLines := mLines + [mItem];
  end;
  // Nur wenn der Kommentar allein in seinen Zeilen steht, lässt er sich zeilenweise entfernen.
  if not FirstInLine(AIndex) or ((AIndex < High(FTokens)) and
    (FTokens[AIndex + 1].StartPos.Line = mToken.EndPos.Line)) then
  begin
    Exit;
  end;
  if IsCommentedCode(mLines, mFirst, mLast) then
  begin
    Report(TTextRange.Create(mToken.StartPos, mToken.EndPos), mLast - mFirst + 1, mToken.StartPos.Line,
      mToken.EndPos.Line);
  end;
end;

procedure TCommentedOutCodeScan.AddLineComment(const AToken: TPascalToken);
var
  mItem: TCommentLine;
begin
  // XMLDoc bleibt stumm.
  if StartsStr('///', AToken.Text) then
  begin
    Flush;
    Exit;
  end;
  if (FRun <> nil) and (FRun[High(FRun)].Line + 1 <> AToken.StartPos.Line) then
  begin
    Flush;
  end;
  mItem.Line := AToken.StartPos.Line;
  mItem.Text := Copy(AToken.Text, 3, MaxInt);
  mItem.Range := TTextRange.Create(AToken.StartPos, AToken.EndPos);
  FRun := FRun + [mItem];
end;

function TCommentedOutCodeScan.FirstCodeToken: Integer;
begin
  Result := 0;
  while (Result <= High(FTokens)) and (FTokens[Result].Kind in [TPascalTokenKind.Comment,
    TPascalTokenKind.Directive]) do
  begin
    Inc(Result);
  end;
end;

procedure TCommentedOutCodeScan.Run;
var
  mIndex: Integer;
  mToken: TPascalToken;
begin
  if FContext.Tree = nil then
  begin
    Exit;
  end;
  FTokens := FContext.Tree.Tokens;
  FMinLines := TRuleOptions.Int(FContext.Options, 'minLines', TCommentedOutCodeRule.cDefaultMinLines);
  if FMinLines < 1 then
  begin
    FMinLines := TCommentedOutCodeRule.cDefaultMinLines;
  end;
  FRun := nil;
  for mIndex := FirstCodeToken to High(FTokens) do
  begin
    mToken := FTokens[mIndex];
    if (mToken.Kind <> TPascalTokenKind.Comment) or not FirstInLine(mIndex) then
    begin
      Flush;
    end
    else if StartsStr('//', mToken.Text) then
    begin
      AddLineComment(mToken);
    end
    else
    begin
      Flush;
      if mToken.EndPos.Line > mToken.StartPos.Line then
      begin
        JudgeBlock(mIndex);
      end;
    end;
  end;
  Flush;
end;

{ TCommentedOutCodeRule }

function TCommentedOutCodeRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cCommentedOutCodeRuleId, TRuleSeverity.Hint, cTexts[TTodosText.CommentedTitle].Text);
end;

procedure TCommentedOutCodeRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TCommentedOutCodeScan;
begin
  mScan := TCommentedOutCodeScan.Create(AContext, AReport);
  try
    mScan.Run;
  finally
    mScan.Free;
  end;
end;

class function TCommentedOutCodeRule.ParsesAsCode(const ALines: TArray<string>): Boolean;
const
  cWrappers: array[0..2, 0..1] of string = (
    ('unit X;'#10'interface'#10'implementation'#10'procedure P;'#10'begin'#10, #10'end;'#10'end.'),
    ('unit X;'#10'interface'#10'implementation'#10, #10'end.'),
    ('unit X;'#10'interface'#10'type'#10'  T = class'#10, #10'  end;'#10'implementation'#10'end.'));
var
  mCode: string;
  mIndex: Integer;
  mTree: TSyntaxTree;
begin
  mCode := string.Join(#10, ALines);
  for mIndex := Low(cWrappers) to High(cWrappers) do
  begin
    mTree := TSyntaxTreeCache.Parse(cWrappers[mIndex, 0] + mCode + cWrappers[mIndex, 1]);
    try
      if Length(mTree.Diagnostics) = 0 then
      begin
        Exit(True);
      end;
    finally
      mTree.Free;
    end;
  end;
  Result := False;
end;

class function TCommentedOutCodeRule.LooksLikeCode(const ALine: string): Boolean;
const
  cBlockWords: array[0..9] of string = ('begin', 'end', 'end;', 'try', 'finally', 'except', 'else', 'repeat',
    'end.', 'end else');
  cLastWords: array[0..4] of string = ('then', 'do', 'begin', 'of', 'else');
var
  mLine, mLast: string;
  mSpace: Integer;
begin
  mLine := Trim(ALine);
  if mLine = '' then
  begin
    Exit(False);
  end;
  if EndsStr(';', mLine) or (Pos(':=', mLine) > 0) or MatchText(mLine, cBlockWords) then
  begin
    Exit(True);
  end;
  mSpace := LastDelimiter(' ', mLine);
  mLast := Copy(mLine, mSpace + 1, MaxInt);
  Result := (mSpace > 0) and MatchText(mLast, cLastWords);
end;

procedure RegisterTodoRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TTodoRule.Create);
  ARegistry.Register(TCommentedOutCodeRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Todos', cTexts);

end.
