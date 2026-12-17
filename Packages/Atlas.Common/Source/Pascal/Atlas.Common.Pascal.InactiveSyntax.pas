/// <summary>Findet Syntaxfehler in abgeschalteten Zweigen der bedingten Kompilierung, indem die Datei unter anderen
/// Symbolen gelesen wird.</summary>
/// <remarks>
/// Syntaxfehler in inaktiven Zweigen der bedingten Kompilierung (#564). Code, den die geltenden Symbole abschalten
/// ({$IFDEF RELEASE} beim Arbeiten in Debug, {$IFDEF WIN32} unter Win64), sieht der Compiler nie; Fehler darin fallen
/// erst in der anderen Konfiguration auf. Find liest die Datei dazu noch einmal unter Symbolen, die einen solchen
/// Zweig einschalten: Je Symbol, das eine Bedingung der abgeschalteten Zweige nennt, wird eines gesetzt bzw. entfernt
/// und die Datei mit dem eigenen Parser gelesen. Ein verteiltes begin/end braucht keine Sonderbehandlung: Mit dem
/// Symbol gilt der eine Zweig und der Gegenzweig ruht, der Parser sieht den vollständigen Code der Konfiguration.
///
/// - Gemeldet wird je Zweig der erste Syntaxfehler, der in ihm liegt; Fehler außerhalb des Zweigs (etwa ein end, das
///   am Ende der Datei fehlt) und Fehler, die schon die geltende Konfiguration hat, bleiben unerwähnt.
/// - Zweige, deren Bedingung ein ignoriertes Symbol nennt (Vorgabe NEVER, FPC), und Zweige, die sich nicht durch ein
///   Symbol einschalten lassen ({$IF CompilerVersion &gt;= 30}, {$IF False}), werden nicht geprüft.
/// - Höchstens cMaxVariants Symbole je Datei, in der Reihenfolge ihres Auftretens.</remarks>
unit Atlas.Common.Pascal.InactiveSyntax;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Preprocessor;

type
  /// <summary>Syntaxfehler in einem Zweig, den die geltenden Symbole abschalten.</summary>
  TInactiveSyntaxIssue = record
    /// <summary>Stelle des Fehlers.</summary>
    Range: TTextRange;
    /// <summary>Meldung des Parsers.</summary>
    Message: string;
    /// <summary>Symbol, das den Zweig einschaltet, in Großschreibung.</summary>
    Symbol: string;
    /// <summary>True: Der Zweig gilt ohne das Symbol (es ist jetzt gesetzt); False: er gilt mit dem Symbol.</summary>
    Without: Boolean;
  end;

  TInactiveBranchSyntax = record
  public
    /// <summary>Syntaxfehler in den inaktiven Zweigen von AText unter AOptions; AIgnoreSymbols nennt Symbole, deren
    /// Zweige übergangen werden.</summary>
    class function Find(const AText: string; const AOptions: TPreprocessorOptions;
      const AIgnoreSymbols: TArray<string>): TArray<TInactiveSyntaxIssue>; static;
    /// <summary>Symbole, die ACondition (Bedingung eines Zweigs, "DEBUG", "not WIN64", "Defined(A) and B") nennt, in
    /// Großschreibung; leer bei Ausdrücken mit Vergleichen oder Zahlen.</summary>
    class function SymbolsOf(const ACondition: string): TArray<string>; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache;

const
  /// <summary>So viele Symbole je Datei werden durchgespielt (je eines kostet einen Lauf über die Datei).</summary>
  cMaxVariants = 8;
  /// <summary>Größere Dateien werden nicht geprüft.</summary>
  cMaxTextLength = 1000000;
  /// <summary>Schlüsselwörter und Operatoren in Bedingungstexten, deutsch und englisch.</summary>
  cConditionWords: array[0..10] of string = ('not', 'and', 'or', 'xor', 'und', 'oder', 'nicht', 'defined',
    'declared', 'true', 'false');

/// <summary>Zeichen eines Bezeichners.</summary>
function IsIdentifierChar(AChar: Char): Boolean;
begin
  Result := CharInSet(AChar, ['A'..'Z', 'a'..'z', '0'..'9', '_']);
end;

/// <summary>Zerlegt AText in Wörter aus Bezeichnerzeichen.</summary>
function WordsOf(const AText: string): TArray<string>;
var
  mIndex, mStart: Integer;
begin
  Result := nil;
  mStart := 0;
  for mIndex := 1 to Length(AText) + 1 do
  begin
    if (mIndex <= Length(AText)) and IsIdentifierChar(AText[mIndex]) then
    begin
      if mStart = 0 then
      begin
        mStart := mIndex;
      end;
    end
    else if mStart > 0 then
    begin
      Result := Result + [Copy(AText, mStart, mIndex - mStart)];
      mStart := 0;
    end;
  end;
end;

/// <summary>Ist AWord ein Schlüsselwort der Bedingungen oder eine Zahl?</summary>
function IsConditionWord(const AWord: string): Boolean;
var
  mWord: string;
begin
  Result := CharInSet(AWord[1], ['0'..'9']);
  for mWord in cConditionWords do
  begin
    Result := Result or SameText(mWord, AWord);
  end;
end;

/// <summary>Enthält ACondition einen Vergleich oder Rechenoperator?</summary>
function HasOperator(const ACondition: string): Boolean;
var
  mChar: Char;
begin
  Result := False;
  for mChar in ACondition do
  begin
    Result := Result or CharInSet(mChar, ['<', '>', '=', '+', '-', '*', '/']);
  end;
end;

/// <summary>Steht ASymbol in AList (Groß- und Kleinschreibung gleich)?</summary>
function ContainsSymbol(const AList: TArray<string>; const ASymbol: string): Boolean;
var
  mItem: string;
begin
  Result := False;
  for mItem in AList do
  begin
    Result := Result or SameText(mItem, ASymbol);
  end;
end;

/// <summary>Fügt AName zu AList hinzu, wenn er noch fehlt (Groß- und Kleinschreibung gleich).</summary>
procedure AddUnique(var AList: TArray<string>; const AName: string);
begin
  if not ContainsSymbol(AList, AName) then
  begin
    AList := AList + [AName];
  end;
end;

/// <summary>AList mit ASymbol, wenn es fehlt, sonst ohne.</summary>
function Toggled(const AList: TArray<string>; const ASymbol: string): TArray<string>;
var
  mItem: string;
begin
  Result := nil;
  for mItem in AList do
  begin
    if not SameText(mItem, ASymbol) then
    begin
      Result := Result + [mItem];
    end;
  end;
  if not ContainsSymbol(AList, ASymbol) then
  begin
    Result := Result + [ASymbol];
  end;
end;

/// <summary>Zweige der Hauptdatei, die unter AProcessed nicht gelten, sicher abgeschaltet und nicht leer sind und
/// kein ignoriertes Symbol nennen.</summary>
function Candidates(const AProcessed: TPreprocessorResult; const AIgnore: TArray<string>): TArray<TConditionalRange>;
var
  mBranch: TConditionalRange;
  mSymbol: string;
  mSymbols: TArray<string>;
  mIgnored: Boolean;
begin
  Result := nil;
  for mBranch in TPascalPreprocessor.MainConditionals(AProcessed) do
  begin
    if mBranch.Active or mBranch.Uncertain or (mBranch.Range.StartPos = mBranch.Range.EndPos) then
    begin
      Continue;
    end;
    mSymbols := TInactiveBranchSyntax.SymbolsOf(mBranch.Condition);
    mIgnored := mSymbols = nil;
    for mSymbol in mSymbols do
    begin
      mIgnored := mIgnored or ContainsSymbol(AIgnore, mSymbol);
    end;
    if not mIgnored then
    begin
      Result := Result + [mBranch];
    end;
  end;
end;

/// <summary>Symbole der Bedingungen von ABranches in der Reihenfolge ihres Auftretens, höchstens cMaxVariants.
/// </summary>
function VariantSymbols(const ABranches: TArray<TConditionalRange>): TArray<string>;
var
  mBranch: TConditionalRange;
  mSymbol: string;
begin
  Result := nil;
  for mBranch in ABranches do
  begin
    for mSymbol in TInactiveBranchSyntax.SymbolsOf(mBranch.Condition) do
    begin
      if Length(Result) < cMaxVariants then
      begin
        AddUnique(Result, mSymbol);
      end;
    end;
  end;
end;

/// <summary>Gilt der Zweig, der bei AStart beginnt, unter AProcessed sicher?</summary>
function IsActiveAt(const AProcessed: TPreprocessorResult; const AStart: TTextPosition): Boolean;
var
  mBranch: TConditionalRange;
begin
  Result := False;
  for mBranch in TPascalPreprocessor.MainConditionals(AProcessed) do
  begin
    if mBranch.Active and not mBranch.Uncertain and (mBranch.Range.StartPos = AStart) then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Der erste Fehler aus ADiagnostics innerhalb von ARange; False ohne.</summary>
function FirstIn(const ADiagnostics: TArray<TSyntaxDiagnostic>; const ARange: TTextRange;
  out AFound: TSyntaxDiagnostic): Boolean;
var
  mDiagnostic: TSyntaxDiagnostic;
begin
  Result := False;
  for mDiagnostic in ADiagnostics do
  begin
    if ARange.Contains(mDiagnostic.StartPos) and (not Result or
      (TTextPosition.Compare(mDiagnostic.StartPos, AFound.StartPos) < 0)) then
    begin
      AFound := mDiagnostic;
      Result := True;
    end;
  end;
end;

/// <summary>Liest AText mit ASymbol getauscht und meldet die Fehler der Zweige aus ABranches, die dadurch gelten;
/// diese Zweige fallen aus ABranches.</summary>
function ParseVariant(const AText: string; const AOptions: TPreprocessorOptions; const ASymbol: string;
  var ABranches: TArray<TConditionalRange>): TArray<TInactiveSyntaxIssue>;
var
  mOptions: TPreprocessorOptions;
  mProcessed: TPreprocessorResult;
  mTree: TSyntaxTree;
  mBranch: TConditionalRange;
  mFound: TSyntaxDiagnostic;
  mRest: TArray<TConditionalRange>;
  mIssue: TInactiveSyntaxIssue;
begin
  Result := nil;
  mRest := nil;
  mOptions := AOptions;
  mOptions.Defines := Toggled(AOptions.Defines, ASymbol);
  mTree := TSyntaxTreeCache.ParseActive(AText, mOptions, nil, mProcessed);
  try
    for mBranch in ABranches do
    begin
      if not IsActiveAt(mProcessed, mBranch.Range.StartPos) then
      begin
        mRest := mRest + [mBranch];
      end
      else if FirstIn(mTree.Diagnostics, mBranch.Range, mFound) then
      begin
        mIssue.Range := TTextRange.Create(mFound.StartPos, mFound.EndPos);
        mIssue.Message := mFound.Message;
        mIssue.Symbol := UpperCase(ASymbol);
        mIssue.Without := ContainsSymbol(AOptions.Defines, ASymbol);
        Result := Result + [mIssue];
      end;
    end;
  finally
    mTree.Free;
  end;
  ABranches := mRest;
end;

{ TInactiveBranchSyntax }

class function TInactiveBranchSyntax.SymbolsOf(const ACondition: string): TArray<string>;
var
  mWords: TArray<string>;
  mIndex: Integer;
begin
  Result := nil;
  if HasOperator(ACondition) then
  begin
    Exit;
  end;
  mWords := WordsOf(ACondition);
  for mIndex := 0 to High(mWords) do
  begin
    if SameText(mWords[mIndex], 'Defined') then
    begin
      Continue;
    end;
    if (Pos('(', ACondition) > 0) and not ((mIndex > 0) and SameText(mWords[mIndex - 1], 'Defined')) then
    begin
      Continue;
    end;
    if not IsConditionWord(mWords[mIndex]) then
    begin
      AddUnique(Result, UpperCase(mWords[mIndex]));
    end;
  end;
end;

class function TInactiveBranchSyntax.Find(const AText: string; const AOptions: TPreprocessorOptions;
  const AIgnoreSymbols: TArray<string>): TArray<TInactiveSyntaxIssue>;
var
  mBranches: TArray<TConditionalRange>;
  mSymbol: string;
begin
  Result := nil;
  if (Length(AText) > cMaxTextLength) or not TPascalPreprocessor.HasConditionals(AText) then
  begin
    Exit;
  end;
  mBranches := Candidates(TPascalPreprocessor.Process(AText, AOptions), AIgnoreSymbols);
  for mSymbol in VariantSymbols(mBranches) do
  begin
    if mBranches = nil then
    begin
      Break;
    end;
    Result := Result + ParseVariant(AText, AOptions, mSymbol, mBranches);
  end;
end;

end.
