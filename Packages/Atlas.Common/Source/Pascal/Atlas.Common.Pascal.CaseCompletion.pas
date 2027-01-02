/// <summary>Erzeugt die fehlenden Zweige einer case-Anweisung über einem Aufzählungstyp für Vervollständigung,
/// Code-Aktion und /case.</summary>
/// <remarks>
/// Fehlende Zweige einer case-Anweisung über einem Aufzählungstyp (#449), ohne Namensauflösung. Gemeinsamer
/// Erzeuger für die Vervollständigung (#449), die Code-Aktion „case vervollständigen“ (#50) und den
/// Schnellbefehl /case (#296):
///   - BranchSlot: Cursor am Anfang eines Zweigs (direkt nach "of" oder nach dem ";" eines Zweigs).
///     Liefert die vorhandenen Marken, die Einrückung und ob das abschließende "end" fehlt.
///   - Missing: Werte, die noch keine Marke haben; Bereiche ("skCircle..skRect") und Listen
///     ("skLine, skTriangle:") zählen als vorhanden.
///   - BranchesText: je fehlendem Wert eine Zeile "&lt;Wert&gt;: ;" in Deklarationsreihenfolge, eingerückt wie die
///     vorhandenen Zweige, ohne solche eine Ebene tiefer als case; "$0" markiert die Cursorposition vor dem ";" des
///     ersten neuen Zweigs.
/// Ob "end" fehlt, entscheidet die Einrückung: Ein "end" links von der case-Zeile gehört zum umgebenden Block.
/// Für die Code-Aktion (#50) findet CaseAt die case-Anweisung am Cursor, und Complete ergänzt genau die
/// fehlenden Werte als leere Zweige vor dem else bzw. dem end (fehlt vor ihnen das ";", kommt es dazu).</remarks>
unit Atlas.Common.Pascal.CaseCompletion;

interface

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree;

type
  TCaseBranchSlot = record
    /// <summary>Position des Schlüsselworts case.</summary>
    CasePos: TTextPosition;
    /// <summary>Vorhandene Marken ohne das Wort am Cursor: "skCircle", "TShapeKind.skLine", "skA..skC".</summary>
    Labels: TArray<string>;
    /// <summary>Einrückung der case-Zeile bzw. der Zweige.</summary>
    CaseIndent: string;
    BranchIndent: string;
    /// <summary>Was die neuen Zweige ersetzen: vom Ende des Tokens vor dem Cursor bis hinter das getippte
    /// Wort.</summary>
    EditRange: TTextRange;
    /// <summary>Das abschließende "end" ist vorhanden.</summary>
    HasEnd: Boolean;
    /// <summary>Hinter dem Cursor folgen noch Zweige; ein fehlendes "end" kommt dann an EndInsert.</summary>
    Following: Boolean;
    EndInsert: TTextPosition;
  end;

  /// <summary>Ergebnis von TCaseCompletion.Complete.</summary>
  TCaseCompletionEdits = record
    Edits: TArray<TTextEdit>;
    /// <summary>Anzahl der neuen Zweige.</summary>
    Count: Integer;
    /// <summary>Die case-Anweisung hat einen else-Teil; die Zweige stehen davor.</summary>
    HasElse: Boolean;
  end;

  TCaseCompletion = class
  public
    /// <summary>Cursor am Anfang eines Zweigs einer case-Anweisung; False sonst, auch im else-Teil.</summary>
    class function BranchSlot(const AText: string; const ATokens: TArray<TPascalToken>;
      const APosition: TTextPosition; out ASlot: TCaseBranchSlot): Boolean; static;
    /// <summary>Werte aus AValues ohne Marke in ALabels, in Deklarationsreihenfolge; False, wenn eine Marke kein
    /// Wert aus AValues ist.</summary>
    class function Missing(const AValues, ALabels: TArray<string>; out AMissing: TArray<string>): Boolean; static;
    /// <summary>Je Wert aus AValues, ob ALabels ihn nennt, auch über Bereiche ("skCircle..skRect") und
    /// qualifiziert ("TShapeKind.skLine"); False, wenn eine Marke kein Wert aus AValues ist.</summary>
    class function Covered(const AValues, ALabels: TArray<string>; out ACovered: TArray<Boolean>): Boolean; static;
    /// <summary>Präfix neuer Marken: das der ersten qualifizierten aus ALabels („TFoo.TItem.“), ohne solche
    /// ADefault.</summary>
    class function LabelPrefix(const ALabels: TArray<string>; const ADefault: string): string; static;
    /// <summary>Neue Zweige für EditRange; LabelPrefix mit APrefix vor jedem Wert ("TShapeKind." bei {$SCOPEDENUMS
    /// ON}). Fehlt "end" und folgt nichts, hängt es "end;" an.</summary>
    class function BranchesText(const ASlot: TCaseBranchSlot; const AMissing: TArray<string>;
      const APrefix, ALineBreak: string): string; static;
    /// <summary>Text für EndInsert, wenn "end" fehlt und Zweige folgen; '' sonst.</summary>
    class function EndText(const ASlot: TCaseBranchSlot; const ALineBreak: string): string; static;
    /// <summary>Innerste case-Anweisung, in der APosition liegt; nil ohne.</summary>
    class function CaseAt(ATree: TSyntaxTree; const APosition: TTextPosition): TSyntaxNode; static;
    /// <summary>Stelle hinter dem "of" der case-Anweisung ACase; False ohne.</summary>
    class function OfPosition(ATree: TSyntaxTree; ACase: TSyntaxNode; out APosition: TTextPosition): Boolean;
      static;
    /// <summary>Zweige "&lt;Wert&gt;: ;" für die Werte aus AValues ohne Marke, in Deklarationsreihenfolge vor dem else
    /// (AHasElse) bzw. vor dem end, mit LabelPrefix und APrefix. False, wenn nichts fehlt, eine Marke kein Wert ist
    /// oder end fehlt.</summary>
    class function Complete(const AText: string; ATree: TSyntaxTree; ACase: TSyntaxNode;
      const AValues: TArray<string>; const APrefix: string; out AResult: TCaseCompletionEdits): Boolean; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Text.Lines,
  Atlas.Text.Names;

/// <summary>Breite von AIndent, Tabulator als zwei Zeichen.</summary>
function Width(const AIndent: string): Integer;
var
  mCharacter: Char;
begin
  Result := 0;
  for mCharacter in AIndent do
  begin
    if mCharacter = #9 then
    begin
      Inc(Result, 2);
    end
    else
    begin
      Inc(Result);
    end;
  end;
end;

function IsOpenBracket(const AToken: TPascalToken): Boolean;
begin
  Result := AToken.IsSymbol('(') or AToken.IsSymbol('[');
end;

function IsCloseBracket(const AToken: TPascalToken): Boolean;
begin
  Result := AToken.IsSymbol(')') or AToken.IsSymbol(']');
end;

/// <summary>Beendet AToken den Ausdruck zwischen case und of: ein Schlüsselwort außer Operatoren und nil bzw.
/// inherited oder ein ";".</summary>
function EndsCaseExpression(const AToken: TPascalToken): Boolean;
begin
  Result := (AToken.Kind = TPascalTokenKind.Keyword) and not IsKeywordIn(AToken, ['not', 'and', 'or', 'xor', 'div',
    'mod', 'shl', 'shr', 'nil', 'inherited']) or AToken.IsSymbol(';');
end;

/// <summary>"case &lt;Ausdruck&gt; of" mit dem "of" an AIndex: rückwärts bis zum case, Klammern im Ausdruck
/// übergehen; -1 ohne.</summary>
function CaseBeforeOf(const ATokens: TArray<TPascalToken>; AIndex: Integer): Integer;
var
  mParens: Integer;
begin
  Result := -1;
  mParens := 0;
  AIndex := PreviousCode(ATokens, AIndex);
  while AIndex >= 0 do
  begin
    if IsCloseBracket(ATokens[AIndex]) then
    begin
      Inc(mParens);
    end
    else if IsOpenBracket(ATokens[AIndex]) then
    begin
      Dec(mParens);
    end
    else if mParens = 0 then
    begin
      if ATokens[AIndex].IsKeyword('case') then
      begin
        Exit(AIndex);
      end;
      if EndsCaseExpression(ATokens[AIndex]) then
      begin
        Exit;
      end;
    end;
    AIndex := PreviousCode(ATokens, AIndex);
  end;
end;

type
  {$SCOPEDENUMS ON}
  /// <summary>Schritt der Rückwärtssuche nach dem case eines Zweigs.</summary>
  TCaseSearchStep = (Continue_, Stop, Found);
  {$SCOPEDENUMS OFF}

/// <summary>Öffnender Block (begin, try, asm, case, repeat) bei der Rückwärtssuche: schließt einen übergangenen
/// Block oder ist auf Ebene 0 das gesuchte case bzw. das Ende der Suche.</summary>
function OpenerStep(const AToken: TPascalToken; var ADepth: Integer): TCaseSearchStep;
begin
  Result := TCaseSearchStep.Stop;
  if ADepth > 0 then
  begin
    Dec(ADepth);
    Result := TCaseSearchStep.Continue_;
  end
  else if AToken.IsKeyword('case') then
  begin
    Result := TCaseSearchStep.Found;
  end;
end;

/// <summary>Ein Token der Rückwärtssuche nach dem case eines Zweigs; zählt Blöcke und Klammern mit.</summary>
function BranchSearchStep(const AToken: TPascalToken; var ADepth, AParens: Integer): TCaseSearchStep;
begin
  Result := TCaseSearchStep.Continue_;
  if IsCloseBracket(AToken) then
  begin
    Inc(AParens);
  end
  else if IsOpenBracket(AToken) then
  begin
    Result := OpenerStep(AToken, AParens);
  end
  else if IsKeywordIn(AToken, ['end', 'until']) then
  begin
    Inc(ADepth);
  end
  else if IsKeywordIn(AToken, ['begin', 'try', 'asm', 'case', 'repeat']) then
  begin
    Result := OpenerStep(AToken, ADepth);
  end
  else if (ADepth = 0) and IsKeywordIn(AToken, ['var', 'const', 'type', 'procedure', 'function', 'constructor',
    'destructor', 'implementation', 'uses', 'record', 'class', 'object', 'interface']) then
  begin
    Result := TCaseSearchStep.Stop;
  end;
end;

/// <summary>case-Anweisung, deren Zweig an AIndex (";" bzw. "of") endet; -1 sonst.</summary>
function EnclosingCase(const ATokens: TArray<TPascalToken>; AIndex: Integer): Integer;
var
  mDepth, mParens: Integer;
begin
  if ATokens[AIndex].IsKeyword('of') then
  begin
    Exit(CaseBeforeOf(ATokens, AIndex));
  end;
  Result := -1;
  mDepth := 0;
  mParens := 0;
  AIndex := PreviousCode(ATokens, AIndex);
  while (AIndex >= 0) and (Result < 0) do
  begin
    case BranchSearchStep(ATokens[AIndex], mDepth, mParens) of
      TCaseSearchStep.Found:
        Result := AIndex;
      TCaseSearchStep.Stop:
        Break;
    else
      AIndex := PreviousCode(ATokens, AIndex);
    end;
  end;
end;

/// <summary>Token vor dem Cursor (mit Kommentaren) und das getippte Wort (APrefix, -1 ohne); False, wenn vor dem
/// Cursor nichts steht.</summary>
function CursorTokens(const ATokens: TArray<TPascalToken>; const APosition: TTextPosition;
  out ABefore, APrefix: Integer): Boolean;
var
  mIndex: Integer;
begin
  ABefore := -1;
  APrefix := -1;
  for mIndex := 0 to High(ATokens) do
  begin
    if TTextPosition.Compare(ATokens[mIndex].StartPos, APosition) >= 0 then
    begin
      Break;
    end;
    ABefore := mIndex;
  end;
  if (ABefore >= 0) and (ATokens[ABefore].Kind = TPascalTokenKind.Identifier) and
    (TTextPosition.Compare(APosition, ATokens[ABefore].EndPos) <= 0) then
  begin
    APrefix := ABefore;
    Dec(ABefore);
  end;
  Result := ABefore >= 0;
end;

/// <summary>Endet vor dem Cursor ein Zweig ("of" oder ";", Kommentar dazwischen erlaubt)? AIndex: dieses
/// Token.</summary>
function BranchStart(const ATokens: TArray<TPascalToken>; ABefore: Integer; out AIndex: Integer): Boolean;
begin
  AIndex := ABefore;
  if IsTrivia(ATokens[AIndex]) then
  begin
    AIndex := PreviousCode(ATokens, AIndex);
  end;
  Result := (AIndex >= 0) and (ATokens[AIndex].IsKeyword('of') or ATokens[AIndex].IsSymbol(';'));
end;

/// <summary>"of" der case-Anweisung an ACaseIndex, höchstens bis ALimit; False ohne.</summary>
function FindOf(const ATokens: TArray<TPascalToken>; ACaseIndex, ALimit: Integer; out AOfIndex: Integer): Boolean;
var
  mParens: Integer;
begin
  AOfIndex := NextCodeAfter(ATokens, ACaseIndex);
  mParens := 0;
  while AOfIndex <= ALimit do
  begin
    if IsOpenBracket(ATokens[AOfIndex]) then
    begin
      Inc(mParens);
    end
    else if IsCloseBracket(ATokens[AOfIndex]) then
    begin
      Dec(mParens);
    end
    else if (mParens = 0) and ATokens[AOfIndex].IsKeyword('of') then
    begin
      Break;
    end;
    AOfIndex := NextCodeAfter(ATokens, AOfIndex);
  end;
  Result := (AOfIndex <= ALimit) and ATokens[AOfIndex].IsKeyword('of');
end;

/// <summary>Steht vor dem Token AIndex ein ":="?</summary>
function AfterAssignment(const ATokens: TArray<TPascalToken>; AIndex: Integer): Boolean;
var
  mPrev: Integer;
begin
  mPrev := PreviousCode(ATokens, AIndex);
  Result := (mPrev >= 0) and ATokens[mPrev].IsSymbol(':=');
end;

/// <summary>Beendet das Token AIndex die Zweige einer case-Anweisung ohne "end"? Anonyme Methoden (Post(procedure
/// begin … end), X := function …) beenden den case nicht (#1109): In Klammern oder nach := steht keine
/// Deklaration; Klammern prüft der Aufrufer.</summary>
function EndsBranches(const ATokens: TArray<TPascalToken>; AIndex: Integer): Boolean;
begin
  Result := IsKeywordIn(ATokens[AIndex], ['until', 'except', 'finally', 'procedure', 'function', 'constructor',
    'destructor', 'implementation', 'initialization', 'finalization', 'var', 'const', 'type']) and
    not (IsKeywordIn(ATokens[AIndex], ['procedure', 'function']) and AfterAssignment(ATokens, AIndex));
end;

/// <summary>Ist das Token AIndex das else einer case-Anweisung (nach ";" oder direkt nach ihrem "of")?</summary>
function IsCaseElse(const ATokens: TArray<TPascalToken>; AIndex, AOfIndex: Integer): Boolean;
var
  mPrev: Integer;
begin
  mPrev := PreviousCode(ATokens, AIndex);
  Result := ATokens[AIndex].IsKeyword('else') and (mPrev >= 0) and
    (ATokens[mPrev].IsSymbol(';') or (mPrev = AOfIndex));
end;

/// <summary>Steht das Token AIndex am Zeilenanfang (das Token davor endet in einer früheren Zeile)?</summary>
function StartsLine(const ATokens: TArray<TPascalToken>; AIndex: Integer): Boolean;
var
  mPrev: Integer;
begin
  mPrev := PreviousCode(ATokens, AIndex);
  Result := (mPrev >= 0) and (ATokens[mPrev].EndPos.Line < ATokens[AIndex].StartPos.Line);
end;

type
  /// <summary>Vorwärtslauf vom "of" bis zum "end" einer case-Anweisung: sammelt die Marken und erkennt den
  /// else-Teil.</summary>
  TLabelScan = record
    Tokens: TArray<TPascalToken>;
    Text: string;
    Position: TTextPosition;
    /// <summary>Token vor dem Cursor und getipptes Wort (-1 ohne).</summary>
    Before: Integer;
    Prefix: Integer;
    OfIndex: Integer;
    Slot: TCaseBranchSlot;
    Depth: Integer;
    Parens: Integer;
    /// <summary>Am Anfang eines Zweigs, vor dessen ":".</summary>
    AtStart: Boolean;
    InElse: Boolean;
    Element: string;
    Parts: TArray<string>;
    FirstLabel: Integer;
    /// <summary>Prüft das Token AIndex auf der Ebene der Zweige; AStop: Die Zweige enden hier. False, wenn der
    /// Cursor im else-Teil steht.</summary>
    function CheckTopLevel(AIndex: Integer; out AStop: Boolean): Boolean;
    procedure TrackNesting(AIndex: Integer);
    procedure AddLabelToken(AIndex: Integer);
    procedure CollectLabel(AIndex: Integer);
    /// <summary>Läuft die Zweige ab; False, wenn der Cursor im else-Teil steht.</summary>
    function Run: Boolean;
    /// <summary>Einrückung wie die vorhandenen Zweige, sonst eine Ebene tiefer als case.</summary>
    function BranchIndent: string;
    function EditRange: TTextRange;
  end;

{ TLabelScan }

function TLabelScan.CheckTopLevel(AIndex: Integer; out AStop: Boolean): Boolean;
begin
  Result := True;
  AStop := False;
  if Depth <> 0 then
  begin
    Exit;
  end;
  if Tokens[AIndex].IsKeyword('end') then
  begin
    // Links von der case-Zeile: "end" des umgebenden Blocks, das eigene fehlt.
    Slot.HasEnd := Width(TTextLines.IndentOf(Text, Tokens[AIndex].StartPos.Line)) >= Width(Slot.CaseIndent);
    AStop := True;
  end
  else if (Parens = 0) and EndsBranches(Tokens, AIndex) then
  begin
    AStop := True;
  end
  else if IsCaseElse(Tokens, AIndex, OfIndex) then
  begin
    InElse := True;
    // Cursor im else-Teil: dort stehen Anweisungen, keine Zweige.
    Result := TTextPosition.Compare(Tokens[AIndex].StartPos, Position) >= 0;
  end;
end;

procedure TLabelScan.TrackNesting(AIndex: Integer);
begin
  if IsKeywordIn(Tokens[AIndex], ['begin', 'try', 'asm', 'case', 'repeat']) then
  begin
    Inc(Depth);
  end
  else if IsKeywordIn(Tokens[AIndex], ['end', 'until']) then
  begin
    Dec(Depth);
  end
  else if IsOpenBracket(Tokens[AIndex]) then
  begin
    Inc(Parens);
  end
  else if IsCloseBracket(Tokens[AIndex]) then
  begin
    Dec(Parens);
  end;
end;

/// <summary>Token einer Marke vor ihrem ":": Teile einer Liste trennt ",", das getippte Wort zählt nicht.</summary>
procedure TLabelScan.AddLabelToken(AIndex: Integer);
begin
  if Tokens[AIndex].IsSymbol(':') then
  begin
    Slot.Labels := Slot.Labels + Parts + [Element];
    AtStart := False;
  end
  else if Tokens[AIndex].IsSymbol(',') then
  begin
    Parts := Parts + [Element];
    Element := '';
  end
  else if AIndex <> Prefix then
  begin
    if FirstLabel < 0 then
    begin
      FirstLabel := AIndex;
    end;
    Element := Element + TTextNames.WithoutAmpersand(Tokens[AIndex].Text);
  end;
end;

procedure TLabelScan.CollectLabel(AIndex: Integer);
begin
  if (Depth <> 0) or (Parens <> 0) or InElse then
  begin
    Exit;
  end;
  if Tokens[AIndex].IsSymbol(';') then
  begin
    AtStart := True;
    Element := '';
    Parts := nil;
  end
  else if AtStart then
  begin
    AddLabelToken(AIndex);
  end;
end;

function TLabelScan.Run: Boolean;
var
  mIndex, mLastToken: Integer;
  mStop: Boolean;
begin
  Result := True;
  Depth := 0;
  Parens := 0;
  AtStart := True;
  InElse := False;
  Element := '';
  Parts := nil;
  FirstLabel := -1;
  mLastToken := OfIndex;
  mIndex := NextCodeAfter(Tokens, OfIndex);
  while mIndex <= High(Tokens) do
  begin
    if not CheckTopLevel(mIndex, mStop) then
    begin
      Exit(False);
    end;
    if mStop then
    begin
      Break;
    end;
    if (mIndex <> Prefix) and (TTextPosition.Compare(Tokens[mIndex].StartPos, Position) >= 0) then
    begin
      Slot.Following := True;
    end;
    TrackNesting(mIndex);
    CollectLabel(mIndex);
    mLastToken := mIndex;
    mIndex := NextCodeAfter(Tokens, mIndex);
  end;
  Slot.EndInsert := Tokens[mLastToken].EndPos;
  Slot.BranchIndent := BranchIndent;
  Slot.EditRange := EditRange;
end;

function TLabelScan.BranchIndent: string;
begin
  if (FirstLabel >= 0) and StartsLine(Tokens, FirstLabel) then
  begin
    Result := TTextLines.IndentOf(Text, Tokens[FirstLabel].StartPos.Line);
  end
  else
  begin
    Result := Slot.CaseIndent + '  ';
  end;
end;

function TLabelScan.EditRange: TTextRange;
begin
  if Prefix >= 0 then
  begin
    Result := TTextRange.Create(Tokens[Before].EndPos, Tokens[Prefix].EndPos);
  end
  else
  begin
    Result := TTextRange.Create(Tokens[Before].EndPos, Position);
  end;
end;

{ TCaseCompletion }

class function TCaseCompletion.BranchSlot(const AText: string; const ATokens: TArray<TPascalToken>;
  const APosition: TTextPosition; out ASlot: TCaseBranchSlot): Boolean;
var
  mScan: TLabelScan;
  mIndex, mCaseIndex: Integer;
begin
  ASlot := Default(TCaseBranchSlot);
  mScan := Default(TLabelScan);
  mCaseIndex := -1;
  Result := CursorTokens(ATokens, APosition, mScan.Before, mScan.Prefix) and BranchStart(ATokens, mScan.Before,
    mIndex);
  if Result then
  begin
    mCaseIndex := EnclosingCase(ATokens, mIndex);
    Result := (mCaseIndex >= 0) and FindOf(ATokens, mCaseIndex, mIndex, mScan.OfIndex);
  end;
  if not Result then
  begin
    Exit;
  end;
  mScan.Tokens := ATokens;
  mScan.Text := AText;
  mScan.Position := APosition;
  mScan.Slot.CasePos := ATokens[mCaseIndex].StartPos;
  mScan.Slot.CaseIndent := TTextLines.IndentOf(AText, ATokens[mCaseIndex].StartPos.Line);
  Result := mScan.Run;
  if Result then
  begin
    ASlot := mScan.Slot;
  end;
end;

class function TCaseCompletion.Covered(const AValues, ALabels: TArray<string>;
  out ACovered: TArray<Boolean>): Boolean;
var
  mBounds: TArray<string>;
  mElement: string;
  mLow_, mHigh_, mIndex: Integer;
begin
  SetLength(ACovered, Length(AValues));
  for mIndex := 0 to High(ACovered) do
  begin
    ACovered[mIndex] := False;
  end;
  for mElement in ALabels do
  begin
    mBounds := mElement.Split(['..']);
    if (Length(mBounds) < 1) or (Length(mBounds) > 2) then
    begin
      Exit(False);
    end;
    mLow_ := IndexText(TTextNames.LastPart(mBounds[0]), AValues);
    mHigh_ := mLow_;
    if Length(mBounds) = 2 then
    begin
      mHigh_ := IndexText(TTextNames.LastPart(mBounds[1]), AValues);
    end;
    if (mLow_ < 0) or (mHigh_ < 0) then
    begin
      Exit(False);
    end;
    for mIndex := mLow_ to mHigh_ do
    begin
      ACovered[mIndex] := True;
    end;
  end;
  Result := True;
end;

class function TCaseCompletion.Missing(const AValues, ALabels: TArray<string>;
  out AMissing: TArray<string>): Boolean;
var
  mCovered: TArray<Boolean>;
  mIndex: Integer;
begin
  AMissing := nil;
  if not Covered(AValues, ALabels, mCovered) then
  begin
    Exit(False);
  end;
  for mIndex := 0 to High(AValues) do
  begin
    if not mCovered[mIndex] then
    begin
      AMissing := AMissing + [AValues[mIndex]];
    end;
  end;
  Result := True;
end;

class function TCaseCompletion.LabelPrefix(const ALabels: TArray<string>; const ADefault: string): string;
var
  mLabel, mFirst: string;
begin
  for mLabel in ALabels do
  begin
    mFirst := Trim(mLabel);
    if Pos('..', mFirst) > 0 then
    begin
      mFirst := Trim(Copy(mFirst, 1, Pos('..', mFirst) - 1));
    end;
    if mFirst.Contains('.') then
    begin
      Exit(Copy(mFirst, 1, LastDelimiter('.', mFirst)));
    end;
  end;
  Result := ADefault;
end;

class function TCaseCompletion.BranchesText(const ASlot: TCaseBranchSlot; const AMissing: TArray<string>;
  const APrefix, ALineBreak: string): string;
var
  mIndex: Integer;
  mPrefix: string;
begin
  Result := '';
  mPrefix := LabelPrefix(ASlot.Labels, APrefix);
  for mIndex := 0 to High(AMissing) do
  begin
    Result := Result + ALineBreak + ASlot.BranchIndent + mPrefix + AMissing[mIndex] + ': ';
    if mIndex = 0 then
    begin
      Result := Result + '$0';
    end;
    Result := Result + ';';
  end;
  if not ASlot.HasEnd and not ASlot.Following then
  begin
    Result := Result + ALineBreak + ASlot.CaseIndent + 'end;';
  end;
end;

class function TCaseCompletion.EndText(const ASlot: TCaseBranchSlot; const ALineBreak: string): string;
begin
  Result := '';
  if not ASlot.HasEnd and ASlot.Following then
  begin
    Result := ALineBreak + ASlot.CaseIndent + 'end;';
  end;
end;

function Contains(ANode: TSyntaxNode; const APosition: TTextPosition): Boolean;
begin
  Result := (TTextPosition.Compare(ANode.StartPos, APosition) <= 0) and (TTextPosition.Compare(APosition, ANode.EndPos) <= 0);
end;

class function TCaseCompletion.CaseAt(ATree: TSyntaxTree; const APosition: TTextPosition): TSyntaxNode;
var
  mNode: TSyntaxNode;
  mIndex: Integer;
  mDescended: Boolean;
begin
  Result := nil;
  if (ATree = nil) or (ATree.Root = nil) then
  begin
    Exit;
  end;
  mNode := ATree.Root;
  repeat
    mDescended := False;
    for mIndex := 0 to mNode.ChildCount - 1 do
    begin
      if Contains(mNode[mIndex], APosition) then
      begin
        mNode := mNode[mIndex];
        if mNode.Kind = TSyntaxKind.CaseStatement then
        begin
          Result := mNode;
        end;
        mDescended := True;
        Break;
      end;
    end;
  until not mDescended;
end;

class function TCaseCompletion.OfPosition(ATree: TSyntaxTree; ACase: TSyntaxNode;
  out APosition: TTextPosition): Boolean;
var
  mTokens: TArray<TPascalToken>;
  mIndex, mParens: Integer;
begin
  Result := False;
  mTokens := ATree.Tokens;
  mIndex := TokenFrom(mTokens, ACase.StartOffset);
  mParens := 0;
  while (mIndex <= High(mTokens)) and (mTokens[mIndex].Offset < ACase.EndOffset) do
  begin
    if mTokens[mIndex].IsSymbol('(') or mTokens[mIndex].IsSymbol('[') then
    begin
      Inc(mParens);
    end
    else if mTokens[mIndex].IsSymbol(')') or mTokens[mIndex].IsSymbol(']') then
    begin
      Dec(mParens);
    end
    else if (mParens = 0) and mTokens[mIndex].IsKeyword('of') then
    begin
      APosition := mTokens[mIndex].EndPos;
      Exit(True);
    end;
    Inc(mIndex);
  end;
end;

/// <summary>Anker der neuen Zweige: "else" der case-Anweisung ACase, sonst ihr "end"; -1 ohne.</summary>
function CaseAnchor(const ATokens: TArray<TPascalToken>; ACase: TSyntaxNode; out AHasElse: Boolean): Integer;
var
  mElse: TSyntaxNode;
begin
  mElse := ACase.FindChild(TSyntaxKind.CaseElse);
  AHasElse := mElse <> nil;
  if AHasElse then
  begin
    Result := TokenFrom(ATokens, mElse.StartOffset);
  end
  else
  begin
    Result := TokenFrom(ATokens, ACase.EndOffset) - 1;
    while (Result >= 0) and IsTrivia(ATokens[Result]) do
    begin
      Dec(Result);
    end;
  end;
  if (Result < 0) or (Result > High(ATokens)) or not IsKeywordIn(ATokens[Result], ['else', 'end']) then
  begin
    Result := -1;
  end;
end;

/// <summary>Einfügungen vor dem Anker AAnchor: vom letzten Token davor (auch einem Kommentar) bis vor den Anker
/// neue Zeilen ABranches, dann ATail (Zeilenumbruch und Einrückung von case). Das fehlende ";" gehört hinter den
/// Zweig ABefore, nicht hinter seinen Kommentar.</summary>
function AnchorEdits(const ATokens: TArray<TPascalToken>; AAnchor, ABefore: Integer;
  const ABranches, ATail: string): TArray<TTextEdit>;
var
  mSemicolon: string;
begin
  mSemicolon := '';
  if not (ATokens[ABefore].IsSymbol(';') or ATokens[ABefore].IsKeyword('of')) then
  begin
    mSemicolon := ';';
  end;
  if ABefore = AAnchor - 1 then
  begin
    Result := [TTextEdit.Create(TTextRange.Create(ATokens[ABefore].EndPos, ATokens[AAnchor].StartPos),
      mSemicolon + ABranches + ATail)];
  end
  else
  begin
    Result := [TTextEdit.Create(TTextRange.Create(ATokens[AAnchor - 1].EndPos, ATokens[AAnchor].StartPos),
      ABranches + ATail)];
    if mSemicolon <> '' then
    begin
      Result := Result + [TTextEdit.Create(TTextRange.Create(ATokens[ABefore].EndPos, ATokens[ABefore].EndPos),
        mSemicolon)];
    end;
  end;
end;

class function TCaseCompletion.Complete(const AText: string; ATree: TSyntaxTree; ACase: TSyntaxNode;
  const AValues: TArray<string>; const APrefix: string; out AResult: TCaseCompletionEdits): Boolean;
var
  mTokens: TArray<TPascalToken>;
  mOfPos: TTextPosition;
  mSlot: TCaseBranchSlot;
  mAbsent: TArray<string>;
  mAnchor, mBefore: Integer;
  mLineBreak, mBranches, mPrefix, mValue: string;
begin
  AResult := Default(TCaseCompletionEdits);
  Result := (ACase <> nil) and OfPosition(ATree, ACase, mOfPos);
  if Result then
  begin
    mTokens := ATree.Tokens;
    Result := BranchSlot(AText, mTokens, mOfPos, mSlot) and mSlot.HasEnd and
      Missing(AValues, mSlot.Labels, mAbsent) and (mAbsent <> nil);
  end;
  mAnchor := -1;
  mBefore := -1;
  if Result then
  begin
    mAnchor := CaseAnchor(mTokens, ACase, AResult.HasElse);
    if mAnchor >= 0 then
    begin
      mBefore := PreviousCode(mTokens, mAnchor);
    end;
  end;
  if mBefore < 0 then
  begin
    Exit(False);
  end;
  mLineBreak := TTextLines.LineBreakOf(AText);
  mPrefix := LabelPrefix(mSlot.Labels, APrefix);
  mBranches := '';
  for mValue in mAbsent do
  begin
    mBranches := mBranches + mLineBreak + mSlot.BranchIndent + mPrefix + mValue + ': ;';
  end;
  AResult.Edits := AnchorEdits(mTokens, mAnchor, mBefore, mBranches, mLineBreak + mSlot.CaseIndent);
  AResult.Count := Length(mAbsent);
end;

end.
