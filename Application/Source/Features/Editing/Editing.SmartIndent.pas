/// <summary>Einrückung beim Tippen ohne Protokollbezug: nach Enter und beim Einfügen die passende Spalte
/// bestimmen.</summary>
/// <remarks>
/// Einrückung beim Tippen (#1827), ohne Protokollbezug. Die IDE hat den
/// Zeilenumbruch schon eingefügt; AfterEnter bekommt den Text danach und die
/// neue Zeile und sagt, was sich an ihr und an der Zeile darüber ändert:
/// - Neue Zeile (#1828): Spalte, die der Formatierer (TBlockIndenter, #43) dort
///   einer Anweisung gäbe, also eine Ebene tiefer hinter then, else, do, begin,
///   try, repeat, case-Marken und Abschnitten, nach der einzelnen Anweisung
///   zurück. Steht die Zeile in einer offenen Klammer, unter dem ersten
///   Argument; setzt sie eine Anweisung ohne Klammer fort, eine Ebene tiefer
///   als deren erste Zeile.
/// - Schlusswort davor (#1829): Beginnt die Zeile darüber mit end, until,
///   finally, except oder else, kommt sie auf die Spalte ihres Gegenstücks.
/// - begin hinter then, else oder do: Nach "if A then", Enter, rückt die neue
///   Zeile für eine Einzelanweisung ein. Steht dort dann begin, kommt es nach
///   dem nächsten Enter auf die Spalte von if, else bzw. for/while/with, der
///   Rumpf eine Ebene tiefer, ein end direkt darunter (Blockabschluss der IDE)
///   mit. Rückt die Datei begin sonst hinter then/else/do ein, bleibt es.
/// - Hinter then, else oder do (#3320): AfterThenDo Keep lässt die neue Zeile
///   auf der Spalte der Anweisung, Auto (#3317) nur, wenn die Datei dort
///   mehrheitlich begin auf dieser Spalte schreibt statt eingerückter
///   Anweisungen. Hat die Datei dort keine Beispiele, gilt der Stil des
///   Projekts (ProjectAfterThenDo, Editing.SmartIndent.ProjectStyle).
///   Ist die Bedingung unfertig ("if () then", "while do"), rückt
///   Atlas nie ein (#3328).
/// - begin getippt (#3322): TypedBegin rückt eine Zeile, die nur begin enthält,
///   schon beim Tippen nach derselben Regel zurück wie nach dem nächsten Enter.
/// - String getrennt (#1831): Endet die Zeile darüber in einem offenen String,
///   wird er dort mit "' +" geschlossen und die neue Zeile beginnt mit "'",
///   eine Ebene tiefer als die Anweisung (Indent) bzw. ausgerichtet wie in
///   einer offenen Klammer, sonst unter dem ersten Wert hinter := (Align).
/// Die Spalten folgen der vorhandenen Einrückung: Weicht die Datei vom Stil ab,
/// verschiebt die nächste Codezeile darüber das Ergebnis um ihren Abstand.
/// In Kommentaren und mehrzeiligen Strings tut AfterEnter nichts (dort setzt
/// das Plugin Kommentare fort, #696).</remarks>
unit Editing.SmartIndent;

interface

uses
  Atlas.Common.Documents.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Einrückung der Zeile hinter einem getrennten String (#1831).</summary>
  TStringContinuation = (Indent, Align);
  /// <summary>Neue Zeile hinter then, else und do (#3320): eine Ebene tiefer, auf der Spalte der Anweisung oder nach
  /// dem Stil der Datei (#3317).</summary>
  TThenDoIndent = (Indent, Keep, Auto);
{$SCOPEDENUMS OFF}

  /// <summary>Stil des Projekts hinter then, else und do (#3317): Keep oder Indent; erst gefragt, wenn die Datei
  /// selbst keine Beispiele hat.</summary>
  TThenDoStyleFunc = reference to function: TThenDoIndent;

  /// <summary>Zeilen hinter then, else und do am Zeilenende (#3317): begin auf der Spalte der Anweisung bzw.
  /// eingerückt (Einzelanweisung oder eingerücktes begin).</summary>
  TThenDoCount = record
    Aligned: Integer;
    Indented: Integer;
  end;

  TSmartIndentOptions = record
    /// <summary>Neue Zeile nach der Blockstruktur einrücken (smartIndent.afterEnter).</summary>
    AfterEnter: Boolean;
    /// <summary>Schlusswort in der Zeile darüber zurückrücken (smartIndent.outdentClosers).</summary>
    OutdentClosers: Boolean;
    /// <summary>String beim Umbruch schließen und verbinden (smartIndent.splitStrings).</summary>
    SplitStrings: Boolean;
    StringContinuation: TStringContinuation;
    /// <summary>Neue Zeile hinter then, else und do (smartIndent.afterThenDo).</summary>
    AfterThenDo: TThenDoIndent;
    /// <summary>Stil des Projekts für AfterThenDo Auto, wenn die Datei keine Beispiele hat; nil = wie Indent.
    /// </summary>
    ProjectAfterThenDo: TThenDoStyleFunc;
    /// <summary>Breite einer Ebene in Spalten.</summary>
    IndentSize: Integer;
    /// <summary>Neue Einrückung mit Tabulatoren je Ebene.</summary>
    UseTabs: Boolean;
    /// <summary>Alles an, Fortsetzung eingerückt, hinter then/else/do nach Stil der Datei, Ebene 2, Leerzeichen.
    /// </summary>
    class function Default: TSmartIndentOptions; static;
  end;

  TSmartIndentResult = record
    /// <summary>Änderungen an der neuen Zeile und an der darüber; leer, wenn alles schon stimmt.</summary>
    Edits: TArray<TTextEdit>;
    /// <summary>Schreibmarke nach den Änderungen.</summary>
    Cursor: TTextPosition;
  end;

  TSmartIndent = class
  public
    /// <summary>Nach Enter: ALine ist die neue Zeile (0-basiert), vor der Schreibmarke steht nur Leerraum.
    /// False, wenn Atlas dort nichts bestimmt (Kommentar, mehrzeiliger String, asm, alles aus).</summary>
    class function AfterEnter(const AText: string; ALine: Integer; const AOptions: TSmartIndentOptions;
      out AResult: TSmartIndentResult): Boolean; overload; static;
    /// <summary>Wie oben; AWhole rechnet über die ganze Datei statt nur über den Ausschnitt ab WindowStart.
    /// </summary>
    class function AfterEnter(const AText: string; ALine: Integer; const AOptions: TSmartIndentOptions;
      out AResult: TSmartIndentResult; AWhole: Boolean): Boolean; overload; static;
    /// <summary>Spalte, die eine Anweisung am Anfang der Zeile ALine bekäme (Einfügen, #1832); False wie oben.
    /// </summary>
    class function ColumnAt(const AText: string; ALine, AIndentSize: Integer; out AColumn: Integer): Boolean;
      overload; static;
    /// <summary>Wie ColumnAt ohne AWhole; AWhole rechnet über die ganze Datei statt nur über den Ausschnitt ab
    /// WindowStart.</summary>
    class function ColumnAt(const AText: string; ALine, AIndentSize: Integer; out AColumn: Integer;
      AWhole: Boolean): Boolean; overload; static;
    /// <summary>Erste Zeile des Ausschnitts für ALine: der letzte Kopf in Spalte 0 darüber (Routine, class,
    /// interface, implementation, initialization, finalization), der nicht in einem Kommentar oder String steht;
    /// 0 ohne. Die Blockstruktur beginnt dort von vorn, große Units rechnen so nicht mehr über die ganze Datei.
    /// </summary>
    class function WindowStart(const AText: string; ALine: Integer): Integer; static;
    /// <summary>Zeile ALine enthält nur begin (eben getippt) hinter then, else oder do: auf die Spalte des Kopfs,
    /// außer die Datei rückt solche begin sonst ein (#3322). AResult setzt die Schreibmarke hinter begin; False,
    /// wenn nichts zu tun ist oder OutdentClosers aus ist.</summary>
    class function TypedBegin(const AText: string; ALine: Integer; const AOptions: TSmartIndentOptions;
      out AResult: TSmartIndentResult): Boolean; static;
    /// <summary>Zeilen hinter then, else und do in der ganzen Datei AText (#3317), für den Stil des Projekts.
    /// </summary>
    class function ThenDoCount(const AText: string; AIndentSize: Integer): TThenDoCount; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Text.Lines,
  Atlas.Text.Chars,
  Atlas.Text.PascalScan,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Editing.Formatter.Indent;

const
  /// <summary>Steht für die Rechnung in einer leeren neuen Zeile.</summary>
  cPlaceholder = 'AtlasCursor';
  cClosers: array[0..4] of string = ('end', 'until', 'finally', 'except', 'else');

type
  /// <summary>Text, Tokens und Spalten einer Rechnung.</summary>
  TIndentScan = class
  private
    FLines: TArray<string>;
    FTokens: TArray<TPascalToken>;
    FColumns: TArray<Integer>;
    FInfo: TArray<TIndentLineInfo>;
    FStep: Integer;
    /// <summary>OutdentsBegin hat den Stil der Datei gezählt; im Ausschnitt fehlt dafür der Rest der Datei.
    /// </summary>
    FStyleCounted: Boolean;
    /// <summary>Erstes bzw. letztes Token je Zeile; -1 ohne.</summary>
    FFirst: TArray<Integer>;
    FLast: TArray<Integer>;
    procedure IndexLines;
    function OpenBracket(ALine: Integer): Integer;
  public
    /// <summary>ALine bekommt den Platzhalter, wenn sie ohne Code ist.</summary>
    constructor Create(const AText: string; ALine, AIndentSize: Integer);
    /// <summary>Ein Token beginnt über ALine und reicht hinein (Kommentar, mehrzeiliger String).</summary>
    function InsideToken(ALine: Integer): Boolean;
    /// <summary>Spalte des Zeichens ACharacter (0-basiert) der Zeile ALine, Tabulatoren bis zur nächsten Ebene.
    /// </summary>
    function VisualColumn(ALine, ACharacter: Integer): Integer;
    /// <summary>Vorhandene Einrückung minus Zielspalte der nächsten gesetzten Codezeile ab ALine aufwärts.</summary>
    function Shift(ALine: Integer): Integer;
    /// <summary>Spalte für die Zeile ALine nach der Blockstruktur; False, wenn sie bleibt.</summary>
    function TargetColumn(ALine: Integer; out AColumn: Integer): Boolean;
    /// <summary>Spalte für die Zeile ALine in einer offenen Klammer: unter dem ersten Argument, vor der
    /// schließenden Klammer wie die Zeile der öffnenden; False außerhalb einer Klammer.</summary>
    function BracketColumn(ALine: Integer; out AColumn: Integer): Boolean;
    /// <summary>Spalte einer Fortsetzungszeile ALine: in offener Klammer ausgerichtet, sonst eine Ebene tiefer als
    /// die Anweisung bzw. wie die Zeile darüber.</summary>
    function ContinuationColumn(ALine: Integer): Integer;
    /// <summary>Spalte unter dem ersten Wert der Anweisung, zu der ALine gehört (hinter := bzw. ihr erster
    /// String); False ohne.</summary>
    function ValueColumn(ALine: Integer; out AColumn: Integer): Boolean;
    /// <summary>Erstes Codewort der Zeile ist ein Schlusswort.</summary>
    function StartsWithCloser(ALine: Integer): Boolean;
    /// <summary>Das Codetoken vor der Zeile ALine (in einer früheren Zeile) ist then, else oder do; AToken ist sein
    /// Index, AHeader die Anfangszeile seiner Anweisung.</summary>
    function HeaderBefore(ALine: Integer; out AToken, AHeader: Integer): Boolean;
    /// <summary>Die Zeile beginnt mit begin, und HeaderBefore.</summary>
    function BeginAfterHeader(ALine: Integer; out AHeader: Integer): Boolean;
    /// <summary>Die Zeile ist leer (Platzhalter) oder beginnt mit begin.</summary>
    function OpensStatement(ALine: Integer): Boolean;
    /// <summary>Zwischen if, while, for bzw. with und dem then/do an AToken stehen nur Klammern (#3328).</summary>
    function EmptyCondition(AToken: Integer): Boolean;
    /// <summary>Was hinter then/else/do am Zeilenende in der Datei (ohne ALine) folgt (#3317).</summary>
    function CountAfterHeaders(ALine: Integer): TThenDoCount;
    /// <summary>begin in ALine gehört auf die Spalte seines Kopfs: BeginAfterHeader, und die übrigen begin
    /// dieser Art stehen nicht mehrheitlich eingerückt (Stil der Datei).</summary>
    function OutdentsBegin(ALine: Integer): Boolean;
    /// <summary>Erstes Codewort der Zeile ist end.</summary>
    function StartsWithEnd(ALine: Integer): Boolean;
    /// <summary>Letztes Token der Zeile ist ein offener einzeiliger String mit Inhalt.</summary>
    function EndsInOpenString(ALine: Integer): Boolean;
    property Lines: TArray<string> read FLines;
    property Tokens: TArray<TPascalToken> read FTokens;
    property Columns: TArray<Integer> read FColumns;
    property Info: TArray<TIndentLineInfo> read FInfo;
    property Step: Integer read FStep;
    property FirstToken: TArray<Integer> read FFirst;
    property LastToken: TArray<Integer> read FLast;
    property StyleCounted: Boolean read FStyleCounted;
  end;

  /// <summary>Eine Rechnung von AfterEnter.</summary>
  TEnterRun = class
  private
    FScan: TIndentScan;
    FLine: Integer;
    FOptions: TSmartIndentOptions;
    /// <summary>Die Rechnung läuft über die ganze Datei (nicht den Ausschnitt).</summary>
    FWhole: Boolean;
    FResult: TSmartIndentResult;
    function IndentText(AColumn: Integer): string;
    procedure SetIndent(ALine, AColumn: Integer; const ASuffix: string);
    function SplitString: Boolean;
    function CloserColumn(out AColumn: Integer): Boolean;
    function AlignsAfterHeaders: Boolean;
    function HeaderColumn(ACloser: Boolean; ACloserColumn: Integer; out AColumn: Integer): Boolean;
    function NewLineColumn(ACloser: Boolean; ACloserColumn: Integer; out AColumn: Integer): Boolean;
    function Reindent: Boolean;
  public
    constructor Create(const AText: string; ALine: Integer; const AOptions: TSmartIndentOptions; AWhole: Boolean);
    destructor Destroy; override;
    function Run(out AResult: TSmartIndentResult): Boolean;
    property Scan: TIndentScan read FScan;
  end;

{ TSmartIndentOptions }

class function TSmartIndentOptions.Default: TSmartIndentOptions;
begin
  Result.AfterEnter := True;
  Result.OutdentClosers := True;
  Result.SplitStrings := True;
  Result.StringContinuation := TStringContinuation.Indent;
  Result.AfterThenDo := TThenDoIndent.Auto;
  Result.ProjectAfterThenDo := nil;
  Result.IndentSize := 2;
  Result.UseTabs := False;
end;

{ TIndentScan }

constructor TIndentScan.Create(const AText: string; ALine, AIndentSize: Integer);
var
  mLength, mLine: Integer;
begin
  inherited Create;
  FStep := Max(AIndentSize, 1);
  FLines := TTextLines.SplitLines(AText);
  SetLength(FColumns, Length(FLines));
  for mLine := 0 to High(FLines) do
  begin
    FColumns[mLine] := TBlockIndenter.LeadingColumns(FLines[mLine], FStep, mLength);
  end;
  // Leere Zeile: Der Platzhalter zeigt dem Formatierer, wo die nächste Anweisung beginnt.
  if (ALine >= 0) and (ALine <= High(FLines)) and (Trim(FLines[ALine]) = '') then
  begin
    FLines[ALine] := FLines[ALine] + cPlaceholder;
  end;
  FTokens := TPascalLexer.Tokenize(TTextLines.JoinLines(FLines, #10));
  IndexLines;
  FInfo := TBlockIndenter.Lines(FTokens, FColumns, FStep);
end;

procedure TIndentScan.IndexLines;
var
  mIndex, mLine: Integer;
begin
  SetLength(FFirst, Length(FLines));
  SetLength(FLast, Length(FLines));
  for mLine := 0 to High(FLines) do
  begin
    FFirst[mLine] := -1;
    FLast[mLine] := -1;
  end;
  for mIndex := 0 to High(FTokens) do
  begin
    mLine := FTokens[mIndex].StartPos.Line;
    if mLine > High(FLines) then
    begin
      Break;
    end;
    if FFirst[mLine] < 0 then
    begin
      FFirst[mLine] := mIndex;
    end;
    FLast[FTokens[mIndex].EndPos.Line] := mIndex;
  end;
end;

/// <summary>Innerste Klammer, die die Anweisung der Zeile ALine vor deren erstem Token offen hat; -1 ohne.
/// </summary>
function TIndentScan.OpenBracket(ALine: Integer): Integer;
var
  mStack: TArray<Integer>;
  mIndex: Integer;
begin
  mStack := nil;
  mIndex := Max(FFirst[FInfo[ALine].StatementLine], 0);
  while (mIndex <= High(FTokens)) and (FTokens[mIndex].StartPos.Line < ALine) do
  begin
    if FTokens[mIndex].IsSymbol('(') or FTokens[mIndex].IsSymbol('[') then
    begin
      mStack := mStack + [mIndex];
    end
    else if (FTokens[mIndex].IsSymbol(')') or FTokens[mIndex].IsSymbol(']')) and (Length(mStack) > 0) then
    begin
      SetLength(mStack, Length(mStack) - 1);
    end;
    Inc(mIndex);
  end;
  Result := -1;
  if Length(mStack) > 0 then
  begin
    Result := mStack[High(mStack)];
  end;
end;

function TIndentScan.InsideToken(ALine: Integer): Boolean;
var
  mToken: TPascalToken;
begin
  Result := False;
  for mToken in FTokens do
  begin
    if mToken.StartPos.Line >= ALine then
    begin
      Exit;
    end;
    if mToken.EndPos.Line >= ALine then
    begin
      Exit(True);
    end;
  end;
end;

function TIndentScan.VisualColumn(ALine, ACharacter: Integer): Integer;
var
  mIndex: Integer;
  mText: string;
begin
  mText := FLines[ALine];
  Result := 0;
  for mIndex := 1 to Min(ACharacter, Length(mText)) do
  begin
    if mText[mIndex] = #9 then
    begin
      Result := (Result div FStep + 1) * FStep;
    end
    else
    begin
      Inc(Result);
    end;
  end;
end;

function TIndentScan.Shift(ALine: Integer): Integer;
var
  mLine: Integer;
begin
  mLine := ALine;
  while mLine >= 0 do
  begin
    if (FFirst[mLine] >= 0) and IsCode(FTokens[FFirst[mLine]]) and FInfo[mLine].Placed then
    begin
      Exit(FColumns[mLine] - FInfo[mLine].Column);
    end;
    Dec(mLine);
  end;
  Result := 0;
end;

function TIndentScan.TargetColumn(ALine: Integer; out AColumn: Integer): Boolean;
begin
  AColumn := FColumns[ALine];
  Result := FInfo[ALine].Placed;
  if not Result then
  begin
    Exit;
  end;
  if FInfo[ALine].Continued then
  begin
    AColumn := ContinuationColumn(ALine);
  end
  else
  begin
    AColumn := Max(FInfo[ALine].Column + Shift(ALine - 1), 0);
  end;
end;

function TIndentScan.BracketColumn(ALine: Integer; out AColumn: Integer): Boolean;
var
  mOpen, mNext: Integer;
  mFirst: TPascalToken;
begin
  Result := FFirst[ALine] >= 0;
  if not Result then
  begin
    Exit;
  end;
  mOpen := OpenBracket(ALine);
  Result := mOpen >= 0;
  if not Result then
  begin
    Exit;
  end;
  mFirst := FTokens[FFirst[ALine]];
  if mFirst.IsSymbol(')') or mFirst.IsSymbol(']') then
  begin
    AColumn := FColumns[FTokens[mOpen].StartPos.Line];
    Exit;
  end;
  mNext := mOpen + 1;
  if (mNext < FFirst[ALine]) and (FTokens[mNext].StartPos.Line = FTokens[mOpen].StartPos.Line) then
  begin
    AColumn := VisualColumn(FTokens[mNext].StartPos.Line, FTokens[mNext].StartPos.Character);
  end
  else
  begin
    AColumn := FColumns[FTokens[mOpen].StartPos.Line] + FStep;
  end;
end;

function TIndentScan.ContinuationColumn(ALine: Integer): Integer;
begin
  if BracketColumn(ALine, Result) then
  begin
    Exit;
  end;
  Result := FColumns[ALine - 1];
  if FInfo[ALine].StatementLine = ALine - 1 then
  begin
    Inc(Result, FStep);
  end;
end;

function TIndentScan.ValueColumn(ALine: Integer; out AColumn: Integer): Boolean;
var
  mIndex, mValue: Integer;
begin
  mValue := -1;
  mIndex := FFirst[FInfo[ALine].StatementLine];
  while (mIndex >= 0) and (mIndex <= FLast[ALine]) do
  begin
    if FTokens[mIndex].IsSymbol(':=') and (mIndex < FLast[ALine]) then
    begin
      mValue := mIndex + 1;
    end
    else if (mValue < 0) and (FTokens[mIndex].Kind = TPascalTokenKind.StringLiteral) then
    begin
      mValue := mIndex;
    end;
    Inc(mIndex);
  end;
  Result := mValue >= 0;
  if Result then
  begin
    AColumn := VisualColumn(FTokens[mValue].StartPos.Line, FTokens[mValue].StartPos.Character);
  end;
end;

function TIndentScan.StartsWithCloser(ALine: Integer): Boolean;
var
  mWord: string;
begin
  Result := False;
  if (ALine < 0) or (FFirst[ALine] < 0) or (FTokens[FFirst[ALine]].Kind <> TPascalTokenKind.Keyword) then
  begin
    Exit;
  end;
  for mWord in cClosers do
  begin
    if FTokens[FFirst[ALine]].IsKeyword(mWord) then
    begin
      Exit(True);
    end;
  end;
end;

function TIndentScan.HeaderBefore(ALine: Integer; out AToken, AHeader: Integer): Boolean;
var
  mIndex: Integer;
begin
  AToken := -1;
  AHeader := -1;
  Result := (ALine >= 0) and (ALine <= High(FLines)) and (FFirst[ALine] >= 0);
  if not Result then
  begin
    Exit;
  end;
  mIndex := FFirst[ALine] - 1;
  while (mIndex >= 0) and not IsCode(FTokens[mIndex]) do
  begin
    Dec(mIndex);
  end;
  Result := (mIndex >= 0) and (FTokens[mIndex].EndPos.Line < ALine) and
    (FTokens[mIndex].IsKeyword('then') or FTokens[mIndex].IsKeyword('else') or FTokens[mIndex].IsKeyword('do'));
  if Result then
  begin
    AToken := mIndex;
    AHeader := FInfo[FTokens[mIndex].StartPos.Line].StatementLine;
  end;
end;

function TIndentScan.BeginAfterHeader(ALine: Integer; out AHeader: Integer): Boolean;
var
  mToken: Integer;
begin
  AHeader := -1;
  Result := (ALine >= 0) and (ALine <= High(FLines)) and (FFirst[ALine] >= 0) and
    FTokens[FFirst[ALine]].IsKeyword('begin') and HeaderBefore(ALine, mToken, AHeader);
end;

function TIndentScan.OpensStatement(ALine: Integer): Boolean;
begin
  Result := (ALine >= 0) and (ALine <= High(FLines)) and (FFirst[ALine] >= 0) and
    ((FTokens[FFirst[ALine]].Text = cPlaceholder) or FTokens[FFirst[ALine]].IsKeyword('begin'));
end;

function TIndentScan.EmptyCondition(AToken: Integer): Boolean;
var
  mIndex: Integer;
  mToken: TPascalToken;
begin
  Result := False;
  if FTokens[AToken].IsKeyword('else') then
  begin
    Exit;
  end;
  mIndex := AToken - 1;
  while mIndex >= 0 do
  begin
    mToken := FTokens[mIndex];
    if IsCode(mToken) then
    begin
      if mToken.IsKeyword('if') or mToken.IsKeyword('while') or mToken.IsKeyword('for') or mToken.IsKeyword('with') then
      begin
        Exit(True);
      end;
      if not (mToken.IsSymbol('(') or mToken.IsSymbol(')')) then
      begin
        Exit;
      end;
    end;
    Dec(mIndex);
  end;
end;

function TIndentScan.CountAfterHeaders(ALine: Integer): TThenDoCount;
var
  mLine, mToken, mHeader: Integer;
begin
  FStyleCounted := True;
  Result := Default(TThenDoCount);
  for mLine := 0 to High(FLines) do
  begin
    if (mLine <> ALine) and HeaderBefore(mLine, mToken, mHeader) and IsCode(FTokens[FFirst[mLine]]) then
    begin
      if FTokens[FFirst[mLine]].IsKeyword('begin') and (FColumns[mLine] <= FColumns[mHeader]) then
      begin
        Inc(Result.Aligned);
      end
      else
      begin
        Inc(Result.Indented);
      end;
    end;
  end;
end;

function TIndentScan.OutdentsBegin(ALine: Integer): Boolean;
var
  mLine, mHeader, mIndented, mAligned: Integer;
begin
  Result := BeginAfterHeader(ALine, mHeader);
  if not Result then
  begin
    Exit;
  end;
  FStyleCounted := True;
  mIndented := 0;
  mAligned := 0;
  for mLine := 0 to High(FLines) do
  begin
    if (mLine <> ALine) and BeginAfterHeader(mLine, mHeader) then
    begin
      if FColumns[mLine] > FColumns[mHeader] then
      begin
        Inc(mIndented);
      end
      else
      begin
        Inc(mAligned);
      end;
    end;
  end;
  Result := mIndented <= mAligned;
end;

function TIndentScan.StartsWithEnd(ALine: Integer): Boolean;
begin
  Result := (ALine >= 0) and (ALine <= High(FLines)) and (FFirst[ALine] >= 0) and
    FTokens[FFirst[ALine]].IsKeyword('end');
end;

function TIndentScan.EndsInOpenString(ALine: Integer): Boolean;
var
  mToken: TPascalToken;
begin
  Result := (ALine >= 0) and (FLast[ALine] >= 0);
  if not Result then
  begin
    Exit;
  end;
  mToken := FTokens[FLast[ALine]];
  Result := (mToken.Kind = TPascalTokenKind.StringLiteral) and not mToken.Terminated and
    (mToken.StartPos.Line = ALine) and (Length(mToken.Text) > 1) and not mToken.Text.StartsWith('''''''');
end;

{ TEnterRun }

constructor TEnterRun.Create(const AText: string; ALine: Integer; const AOptions: TSmartIndentOptions;
  AWhole: Boolean);
begin
  inherited Create;
  FLine := ALine;
  FWhole := AWhole;
  FOptions := AOptions;
  FScan := TIndentScan.Create(AText, ALine, AOptions.IndentSize);
  FResult := Default(TSmartIndentResult);
end;

destructor TEnterRun.Destroy;
begin
  FScan.Free;
  inherited;
end;

function TEnterRun.IndentText(AColumn: Integer): string;
begin
  Result := TBlockIndenter.IndentText(AColumn, FScan.Step, FOptions.UseTabs);
end;

/// <summary>Einrückung der Zeile ALine auf AColumn, dahinter ASuffix; die Schreibmarke steht danach.</summary>
procedure TEnterRun.SetIndent(ALine, AColumn: Integer; const ASuffix: string);
var
  mLength: Integer;
  mText: string;
begin
  TBlockIndenter.LeadingColumns(FScan.Lines[ALine], FScan.Step, mLength);
  mText := IndentText(AColumn) + ASuffix;
  if (AColumn <> FScan.Columns[ALine]) or (ASuffix <> '') then
  begin
    FResult.Edits := FResult.Edits + [TTextEdit.Create(TTextRange.Create(ALine, 0, ALine, mLength), mText)];
    mLength := Length(mText);
  end;
  if ALine = FLine then
  begin
    FResult.Cursor := TTextPosition.Create(ALine, mLength);
  end;
end;

function TEnterRun.SplitString: Boolean;
var
  mColumn, mAligned: Integer;
  mEnd: TTextPosition;
begin
  Result := FOptions.SplitStrings and FScan.EndsInOpenString(FLine - 1);
  if not Result then
  begin
    Exit;
  end;
  mColumn := FScan.Columns[FScan.Info[FLine - 1].StatementLine] + FScan.Step;
  if (FOptions.StringContinuation = TStringContinuation.Align) and
    (FScan.BracketColumn(FLine, mAligned) or FScan.ValueColumn(FLine - 1, mAligned)) then
  begin
    mColumn := mAligned;
  end;
  mEnd := FScan.Tokens[FScan.LastToken[FLine - 1]].EndPos;
  FResult.Edits := [TTextEdit.Create(TTextRange.Create(mEnd, mEnd), ''' +')];
  SetIndent(FLine, mColumn, '''');
end;

function TEnterRun.CloserColumn(out AColumn: Integer): Boolean;
begin
  Result := FOptions.OutdentClosers and (FScan.StartsWithCloser(FLine - 1) or FScan.OutdentsBegin(FLine - 1)) and
    FScan.TargetColumn(FLine - 1, AColumn);
end;

/// <summary>Hinter then/else/do steht in der Datei öfter begin auf der Spalte der Anweisung als eine eingerückte
/// Zeile (#3317). Ohne Beispiele gilt der Stil des Projekts; den fragt nur die Rechnung über die ganze Datei, der
/// Ausschnitt wird ohnehin über die ganze Datei wiederholt.</summary>
function TEnterRun.AlignsAfterHeaders: Boolean;
var
  mCount: TThenDoCount;
begin
  mCount := FScan.CountAfterHeaders(FLine);
  if (mCount.Aligned = 0) and (mCount.Indented = 0) then
  begin
    Result := FWhole and Assigned(FOptions.ProjectAfterThenDo) and
      (FOptions.ProjectAfterThenDo() = TThenDoIndent.Keep);
    Exit;
  end;
  Result := mCount.Aligned > mCount.Indented;
end;

/// <summary>Neue Zeile hinter then, else oder do (leer oder mit begin) auf der Spalte der Anweisung: unfertige
/// Bedingung (#3328), AfterThenDo Keep oder Auto nach dem Stil der Datei (#3317, #3320).</summary>
function TEnterRun.HeaderColumn(ACloser: Boolean; ACloserColumn: Integer; out AColumn: Integer): Boolean;
var
  mToken, mHeader: Integer;
begin
  AColumn := 0;
  Result := FScan.OpensStatement(FLine) and FScan.HeaderBefore(FLine, mToken, mHeader) and
    (FScan.EmptyCondition(mToken) or (FOptions.AfterThenDo = TThenDoIndent.Keep) or
    ((FOptions.AfterThenDo = TThenDoIndent.Auto) and AlignsAfterHeaders));
  if not Result then
  begin
    Exit;
  end;
  AColumn := FScan.Columns[mHeader];
  if ACloser and (mHeader = FLine - 1) then
  begin
    AColumn := ACloserColumn;
  end;
end;

function TEnterRun.NewLineColumn(ACloser: Boolean; ACloserColumn: Integer; out AColumn: Integer): Boolean;
begin
  if FOptions.AfterEnter then
  begin
    if HeaderColumn(ACloser, ACloserColumn, AColumn) then
    begin
      Exit(True);
    end;
    Result := FScan.TargetColumn(FLine, AColumn);
    if Result and ACloser then
    begin
      // Die Zeile darüber rückt; die neue Zeile folgt ihr, auch als Fortsetzung (end ohne Semikolon).
      Inc(AColumn, ACloserColumn - FScan.Columns[FLine - 1]);
    end;
    Exit;
  end;
  // Nur das Schlusswort: Die neue Zeile behält ihren Abstand zu ihm.
  Result := ACloser;
  AColumn := Max(FScan.Columns[FLine] + ACloserColumn - FScan.Columns[FLine - 1], 0);
end;

function TEnterRun.Reindent: Boolean;
var
  mCloser: Boolean;
  mCloserColumn, mColumn: Integer;
begin
  mCloser := CloserColumn(mCloserColumn);
  Result := NewLineColumn(mCloser, mCloserColumn, mColumn);
  if mCloser then
  begin
    SetIndent(FLine - 1, mCloserColumn, '');
  end;
  if Result then
  begin
    SetIndent(FLine, mColumn, '');
  end;
  // Blockabschluss der IDE: Das end unter dem begin folgt ihm.
  if mCloser and FScan.Tokens[FScan.FirstToken[FLine - 1]].IsKeyword('begin') and FScan.StartsWithEnd(FLine + 1) and
    (FScan.Columns[FLine + 1] = FScan.Columns[FLine - 1]) then
  begin
    SetIndent(FLine + 1, mCloserColumn, '');
    Result := True;
  end;
end;

function TEnterRun.Run(out AResult: TSmartIndentResult): Boolean;
begin
  Result := (FLine >= 1) and (FLine <= High(FScan.Lines)) and not FScan.InsideToken(FLine);
  if Result then
  begin
    Result := SplitString or Reindent;
  end;
  AResult := FResult;
end;

{ TSmartIndent }

const
  /// <summary>Zeilen nach ALine im Ausschnitt (Reindent sieht die Zeile danach).</summary>
  cWindowTail = 2;
  cHeaderWords: array[0..9] of string = ('procedure', 'function', 'constructor', 'destructor', 'operator', 'class',
    'interface', 'implementation', 'initialization', 'finalization');

type
  /// <summary>Ausschnitt von AText: Zeichen ab Start (1-basiert), Count Zeichen, beginnend mit Zeile FirstLine.
  /// </summary>
  TIndentWindow = record
    FirstLine: Integer;
    Start: Integer;
    Count: Integer;
    /// <summary>Der Ausschnitt ist der ganze Text.</summary>
    Whole: Boolean;
  end;

/// <summary>Beginnt an AIndex (Zeilenanfang) ein Kopfwort?</summary>
function HeaderAt(const AText: string; AIndex: Integer): Boolean;
var
  mEnd: Integer;
  mWord, mHeader: string;
begin
  mEnd := AIndex;
  while (mEnd <= Length(AText)) and TTextChars.IsIdentChar(AText[mEnd]) do
  begin
    Inc(mEnd);
  end;
  mWord := LowerCase(Copy(AText, AIndex, mEnd - AIndex));
  for mHeader in cHeaderWords do
  begin
    if mWord = mHeader then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Zeilenumbrüche (#10) in AText von AFrom bis vor ATo.</summary>
function LineBreaks(const AText: string; AFrom, ATo: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := AFrom to Min(ATo, Length(AText) + 1) - 1 do
  begin
    if AText[mIndex] = #10 then
    begin
      Inc(Result);
    end;
  end;
end;

/// <summary>Ende des Ausschnitts ab AFrom: Anzahl Zeichen bis zum Ende der Zeile cWindowTail Zeilen weiter.
/// </summary>
function TailEnd(const AText: string; AFrom: Integer): Integer;
var
  mLine: Integer;
begin
  Result := AFrom;
  for mLine := 0 to cWindowTail do
  begin
    Result := Pos(#10, AText, Result);
    if Result = 0 then
    begin
      Exit(Length(AText) + 1);
    end;
    if mLine < cWindowTail then
    begin
      Inc(Result);
    end;
  end;
  if (Result > 1) and (AText[Result - 1] = #13) then
  begin
    Dec(Result);
  end;
end;

/// <summary>Ausschnitt für ALine: vom letzten Kopf in Spalte 0 außerhalb von Kommentaren und Strings bis
/// cWindowTail Zeilen nach ALine. Liest den Text davor nur einmal und ohne Tokens.</summary>
function WindowOf(const AText: string; ALine: Integer): TIndentWindow;
var
  mIndex, mNext, mLine: Integer;
  mLineStart: Boolean;
begin
  Result := Default(TIndentWindow);
  Result.Start := 1;
  mIndex := 1;
  mLine := 0;
  mLineStart := True;
  while (mIndex <= Length(AText)) and (mLine < ALine) do
  begin
    if mLineStart and HeaderAt(AText, mIndex) then
    begin
      Result.FirstLine := mLine;
      Result.Start := mIndex;
    end;
    mNext := TPascalScan.SkipNoise(AText, mIndex);
    if mNext > mIndex then
    begin
      // Kommentar oder String, auch über mehrere Zeilen.
      Inc(mLine, LineBreaks(AText, mIndex, mNext));
      mLineStart := False;
      mIndex := mNext;
      Continue;
    end;
    mLineStart := AText[mIndex] = #10;
    if mLineStart then
    begin
      Inc(mLine);
    end;
    Inc(mIndex);
  end;
  Result.Count := TailEnd(AText, Max(mIndex, Result.Start)) - Result.Start;
  Result.Whole := (Result.Start = 1) and (Result.Count >= Length(AText));
end;

/// <summary>Zeilen von AResult um AFirstLine verschoben (Ausschnitt → Datei).</summary>
procedure ShiftResult(var AResult: TSmartIndentResult; AFirstLine: Integer);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AResult.Edits) do
  begin
    AResult.Edits[mIndex].Range.StartPos.Line := AResult.Edits[mIndex].Range.StartPos.Line + AFirstLine;
    AResult.Edits[mIndex].Range.EndPos.Line := AResult.Edits[mIndex].Range.EndPos.Line + AFirstLine;
  end;
  AResult.Cursor.Line := AResult.Cursor.Line + AFirstLine;
end;

class function TSmartIndent.WindowStart(const AText: string; ALine: Integer): Integer;
begin
  Result := WindowOf(AText, ALine).FirstLine;
end;

class function TSmartIndent.AfterEnter(const AText: string; ALine: Integer; const AOptions: TSmartIndentOptions;
  out AResult: TSmartIndentResult): Boolean;
begin
  Result := AfterEnter(AText, ALine, AOptions, AResult, False);
end;

class function TSmartIndent.AfterEnter(const AText: string; ALine: Integer; const AOptions: TSmartIndentOptions;
  out AResult: TSmartIndentResult; AWhole: Boolean): Boolean;
var
  mRun: TEnterRun;
  mWindow: TIndentWindow;
begin
  mWindow := Default(TIndentWindow);
  mWindow.Whole := AWhole or (ALine < 0);
  if not mWindow.Whole then
  begin
    mWindow := WindowOf(AText, ALine);
  end;
  if mWindow.Whole then
  begin
    mRun := TEnterRun.Create(AText, ALine, AOptions, True);
  end
  else
  begin
    mRun := TEnterRun.Create(Copy(AText, mWindow.Start, mWindow.Count), ALine - mWindow.FirstLine, AOptions,
      False);
  end;
  try
    Result := mRun.Run(AResult);
    // Der Stil von begin hinter then/else/do zählt über die ganze Datei.
    if not mWindow.Whole and mRun.Scan.StyleCounted then
    begin
      Exit(AfterEnter(AText, ALine, AOptions, AResult, True));
    end;
  finally
    mRun.Free;
  end;
  if Result then
  begin
    ShiftResult(AResult, mWindow.FirstLine);
  end;
end;

class function TSmartIndent.TypedBegin(const AText: string; ALine: Integer; const AOptions: TSmartIndentOptions;
  out AResult: TSmartIndentResult): Boolean;
var
  mScan: TIndentScan;
  mColumn, mLength: Integer;
  mIndent: string;
begin
  AResult := Default(TSmartIndentResult);
  Result := AOptions.OutdentClosers and (ALine >= 1);
  if not Result then
  begin
    Exit;
  end;
  // Der Stil zählt über die ganze Datei (wie nach Enter).
  mScan := TIndentScan.Create(AText, -1, AOptions.IndentSize);
  try
    Result := (ALine <= High(mScan.Lines)) and not mScan.InsideToken(ALine) and (mScan.FirstToken[ALine] >= 0) and
      (mScan.FirstToken[ALine] = mScan.LastToken[ALine]) and mScan.OutdentsBegin(ALine) and
      mScan.TargetColumn(ALine, mColumn) and (mColumn <> mScan.Columns[ALine]);
    if not Result then
    begin
      Exit;
    end;
    TBlockIndenter.LeadingColumns(mScan.Lines[ALine], mScan.Step, mLength);
    mIndent := TBlockIndenter.IndentText(mColumn, mScan.Step, AOptions.UseTabs);
    AResult.Edits := [TTextEdit.Create(TTextRange.Create(ALine, 0, ALine, mLength), mIndent)];
    AResult.Cursor := TTextPosition.Create(ALine, Length(mIndent) + Length(Trim(mScan.Lines[ALine])));
  finally
    mScan.Free;
  end;
end;

class function TSmartIndent.ThenDoCount(const AText: string; AIndentSize: Integer): TThenDoCount;
var
  mScan: TIndentScan;
begin
  mScan := TIndentScan.Create(AText, -1, AIndentSize);
  try
    Result := mScan.CountAfterHeaders(-1);
  finally
    mScan.Free;
  end;
end;

class function TSmartIndent.ColumnAt(const AText: string; ALine, AIndentSize: Integer; out AColumn: Integer): Boolean;
begin
  Result := ColumnAt(AText, ALine, AIndentSize, AColumn, False);
end;

class function TSmartIndent.ColumnAt(const AText: string; ALine, AIndentSize: Integer; out AColumn: Integer;
  AWhole: Boolean): Boolean;
var
  mScan: TIndentScan;
  mWindow: TIndentWindow;
  mLine: Integer;
begin
  AColumn := 0;
  mWindow := Default(TIndentWindow);
  mWindow.Whole := AWhole or (ALine < 0);
  if not mWindow.Whole then
  begin
    mWindow := WindowOf(AText, ALine);
  end;
  mLine := ALine - mWindow.FirstLine;
  if mWindow.Whole then
  begin
    mScan := TIndentScan.Create(AText, mLine, AIndentSize);
  end
  else
  begin
    mScan := TIndentScan.Create(Copy(AText, mWindow.Start, mWindow.Count), mLine, AIndentSize);
  end;
  try
    Result := (mLine >= 0) and (mLine <= High(mScan.Lines)) and not mScan.InsideToken(mLine) and
      mScan.TargetColumn(mLine, AColumn);
  finally
    mScan.Free;
  end;
end;

end.
