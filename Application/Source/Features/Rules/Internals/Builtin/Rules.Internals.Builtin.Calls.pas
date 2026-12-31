/// <summary>Regeln für Aufrufe: falsche Anzahl der Argumente und nicht auflösbare Überladungen.</summary>
/// <remarks>
/// Regeln für Aufrufe (#909, Gruppe Compiler vorab):
///   argument-count-mismatch  Ein Aufruf hat mehr Argumente als die Routine
///                            Parameter (#1007, wie E2034) oder weniger als
///                            Parameter ohne Standardwert (wie E2035), auch
///                            als Anweisung ohne Klammern (Versenden;).
///
/// Die Kandidaten hinter dem Namen liefert TNameResolver.CallCandidates ohne
/// Auswahl nach den Argumenten. Gemeldet wird nur bei genau einer Routine:
/// Überladungen (overload, weitere Köpfe gleichen Namens auch in Vorfahren
/// oder Helfern), varargs, Typumwandlungen, Variablen und Properties von
/// prozeduralem Typ, Bezeichner von System ohne Quelltext und Deklarationen
/// in bedingten Zweigen überlässt die Regel dem Compiler: aus dem Index mit
/// Bedingung, aus dieser Datei, wenn die Deklaration nicht immer mit dem
/// Aufruf übersetzt wird (Pascal.ConditionalBranches; der Baum enthält beide
/// Zweige von {$IFDEF} … {$ELSE}). Ebenso Namen, die ein Mitglied eines
/// Vorfahren außerhalb des Index verdecken kann (#1326: Read im with eines
/// TMemoryStream-Nachfahren, Error in einem TStrings-Nachfahren). Ein Rumpf ohne
/// Parameterliste neben seiner Deklaration zählt nicht als zweiter Kopf. Hat
/// eine Funktion zu viele Argumente, muss ihr Ergebnistyp sicher bekannt und
/// nicht prozedural sein (F(1) könnte sonst das Ergebnis aufrufen).
///
///   overload-resolution      Keine Überladung passt zu den Argumenten (#1371,
///                            wie E2250) oder mehrere passen gleich gut (wie
///                            E2251). Ohne Index: string.Join mit einem
///                            Array-Literal, das ein Char-Literal enthält
///                            (['{', 'X']), passt unter Delphi 12 zu array of
///                            const und array of string (wie E2251); FPC und
///                            Delphi 13 nehmen es an. Korrektur:
///                            TArray&lt;string>.Create(…).
///
/// Korrektur „Signaturhilfe öffnen“: springt in die Klammern des Aufrufs und
/// öffnet dort den Parameter-Hint (Client-Befehl atlas.showSignatureHelp);
/// ohne Klammern setzt sie zuerst () hinter den Namen.
///
/// overload-resolution meldet nie mehr als dcc (#1328) und prüft deshalb nur,
/// wenn die Kandidatenliste vollständig ist: Der Index kennt System und alle
/// Units in uses (Überladungen gleichen Namens aus anderen Units zählt dcc mit;
/// für freie Routinen schweigt die Regel, sobald eine Unit aus uses oder System
/// eine gleichnamige deklariert), Methoden haben eine bekannte Vorfahrenkette, keine
/// Deklaration steht in einem bedingten Zweig, nichts ist generisch, varargs
/// oder verschachtelt, und der Aufruf steht in keinem with. Ein Argument passt
/// sicher nicht nur zwischen eingebauten Typfamilien ohne implizite Umwandlung
/// (Gleitkomma an Ganzzahl, string an Char, Boolean an Zahl …); Aliase auf
/// eingebaute Typen zählen wie ihr Grundtyp, alles andere (Records mit
/// Implicit-Operatoren, Klassen, Zeiger, offene Arrays, untypisierte Parameter,
/// Variant als Argument) gilt als möglich. Ein Aufruf ist mehrdeutig, wenn alle
/// in Frage kommenden Überladungen derselben Klasse bzw. Unit für die
/// übergebenen Argumente genau dieselben Parametertypen haben und sich nur in
/// Parametern mit Standardwert unterscheiden; jedes Argument muss dazu sicher
/// zum Typ passen (gleicher eingebauter Typ oder gleicher Typname).
/// </remarks>
unit Rules.Internals.Builtin.Calls;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry,
  Atlas.Common.Semantics.ExpressionTypes.Contract;

const
  cArgumentCountMismatchRuleId = 'argument-count-mismatch';
  cOverloadResolutionRuleId = 'overload-resolution';

type
  TArgumentCountMismatchRule = class(TInterfacedObject, IRule)
  public
    /// <summary>Teilt einen Routinenkopf: Text zwischen den Klammern der Parameterliste ('' ohne) und Text
    /// dahinter (Ergebnistyp und Direktiven). False, wenn der Kopf keine Routine beschreibt.</summary>
    class function SplitHeader(const AHeader: string; out AParameters, ATail: string): Boolean; static;
    /// <summary>Text wie „Text fehlt“ bzw. „Betreff und Text fehlen“ für die Namen ANames.</summary>
    class function MissingText(const ANames: TArray<string>): string; static;
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

{$SCOPEDENUMS ON}
  /// <summary>Wie sicher ein Argument zu einem Parameter passt (#1371).</summary>
  TArgumentFit = (Unknown, Fits, Fails);
{$SCOPEDENUMS OFF}

  TOverloadResolutionRule = class(TInterfacedObject, IRule, IRuleIndexDependency)
  public
    /// <summary>Passt ein Argument der Typfamilie AArgument an einen Wert- oder const-Parameter der Familie
    /// AParameter? Fails nur bei eingebauten Familien ohne implizite Umwandlung, Unknown bei allem, was der
    /// Compiler über Operatoren, Zeiger oder Variant noch annehmen kann.</summary>
    class function Fit(AParameter, AArgument: TExpressionCategory): TArgumentFit; static;
    /// <summary>Gleicher Typ für die Mehrdeutigkeit: gleicher Name, Integer/LongInt/Int32, string/UnicodeString
    /// und Char/WideChar gelten als gleich.</summary>
    class function SameTypeName(const A, B: string): Boolean; static;
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <inheritdoc/>
    function IndexDependency: TRuleIndexDependency;
  end;

/// <summary>Trägt die Regeln TArgumentCountMismatchRule und TOverloadResolutionRule in ARegistry ein.</summary>
procedure RegisterCallRules(const ARegistry: TRuleRegistry);

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Common.Semantics.ExpressionTypes,
  Rules.Internals.Derived,
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.ConditionalBranches,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.UnresolvedNames,
  Atlas.Common.Pascal.Signatures,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TCallsText = (Title, IsMissing, AndWord, OneArgument, Arguments, NonePassed, OnePassed, Passed, OpenSignatureHelp,
    ExpectsNone, Expects, ExpectsAtMost, ExpectsMissing, ExpectsAtLeast, OverloadTitle, NoOverloadNoArgs,
    NoOverloadFits, Ambiguous, AreMissing, JoinCharLiteral, JoinFix);

const
  cTexts: array[TCallsText] of TAtlasText = (
    (De: 'Falsche Anzahl Argumente beim Aufruf'; En: 'Wrong number of arguments in call'),
    (De: ' fehlt'; En: ' is missing'),
    (De: ' und '; En: ' and '),
    (De: '1 Argument'; En: '1 argument'),
    (De: ' Argumente'; En: ' arguments'),
    (De: 'übergeben ist keins'; En: 'none passed'),
    (De: 'übergeben ist 1'; En: '1 passed'),
    (De: 'übergeben sind '; En: 'passed: '),
    (De: 'Signaturhilfe öffnen'; En: 'Open signature help'),
    (De: '%s erwartet keine Argumente, %s (wie E2034).'; En: '%s expects no arguments, %s (like E2034).'),
    (De: '%s erwartet %s, %s (wie E2034).'; En: '%s expects %s, %s (like E2034).'),
    (De: '%s erwartet höchstens %s, %s (wie E2034).'; En: '%s expects at most %s, %s (like E2034).'),
    (De: '%s erwartet %s, %s; %s (wie E2035).'; En: '%s expects %s, %s; %s (like E2035).'),
    (De: '%s erwartet mindestens %s, %s; %s (wie E2035).'; En: '%s expects at least %s, %s; %s (like E2035).'),
    (De: 'Überladung nicht auflösbar oder mehrdeutig'; En: 'Overload cannot be resolved or is ambiguous'),
    (De: 'Keine der %d Überladungen von %s lässt sich ohne Argumente aufrufen (wie E2250).';
     En: 'None of the %d overloads of %s can be called without arguments (like E2250).'),
    (De: 'Keine der %d Überladungen von %s passt zu den Argumenten (%s) (wie E2250).';
     En: 'None of the %d overloads of %s matches the arguments (%s) (like E2250).'),
    (De: 'Aufruf von %s ist mehrdeutig: %s passen gleich gut (wie E2251).';
     En: 'Call to %s is ambiguous: %s match equally well (like E2251).'),
    (De: ' fehlen'; En: ' are missing'),
    (De: 'Aufruf von string.Join ist unter Delphi 12 mehrdeutig: Das Array-Literal enthält das Char-Literal %s und ' +
      'passt damit zu array of const und array of string (wie E2251).';
     En: 'Call to string.Join is ambiguous under Delphi 12: the array literal contains the char literal %s and so ' +
      'fits array of const and array of string (like E2251).'),
    (De: 'TArray<string>.Create(…) übergeben'; En: 'Pass TArray<string>.Create(…)'));

{$SCOPEDENUMS OFF}

const
  cRoutineKinds = [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Routine];

{ TArgumentCountMismatchRule }

class function TArgumentCountMismatchRule.MissingText(const ANames: TArray<string>): string;
var
  mIndex: Integer;
begin
  Result := '';
  if Length(ANames) = 0 then
  begin
    Exit;
  end;
  if Length(ANames) = 1 then
  begin
    Exit(ANames[0] + cTexts[TCallsText.IsMissing].Text);
  end;
  for mIndex := 0 to High(ANames) - 1 do
  begin
    if mIndex > 0 then
    begin
      Result := Result + ', ';
    end;
    Result := Result + ANames[mIndex];
  end;
  Result := Result + cTexts[TCallsText.AndWord].Text + ANames[High(ANames)] + cTexts[TCallsText.AreMissing].Text;
end;

/// <summary>Erste Klammer auf oberster Ebene (außerhalb von Strings und Typargumenten); 0 ohne. Steht ":"
/// oder ";" davor, gibt es keine Parameterliste: dann 0 und AStop dessen Stelle, sonst AStop = 0.</summary>
function HeaderOpenParen(const AHeader: string; out AStop: Integer): Integer;
var
  mIndex, mGeneric: Integer;
  mInString: Boolean;
  mChar: Char;
begin
  Result := 0;
  AStop := 0;
  mGeneric := 0;
  mInString := False;
  mIndex := 1;
  while (Result = 0) and (AStop = 0) and (mIndex <= Length(AHeader)) do
  begin
    mChar := AHeader[mIndex];
    if mChar = '''' then
    begin
      mInString := not mInString;
    end;
    if mInString then
    begin
      // Inhalt eines Strings zählt nicht.
    end
    else if mChar = '<' then
    begin
      Inc(mGeneric);
    end
    else if mChar = '>' then
    begin
      Dec(mGeneric);
    end
    else if (mGeneric = 0) and (mChar = '(') then
    begin
      Result := mIndex;
    end
    else if (mGeneric = 0) and CharInSet(mChar, [':', ';']) then
    begin
      AStop := mIndex;
    end;
    Inc(mIndex);
  end;
end;

/// <summary>Schließende Klammer zur Klammer an AOpen (außerhalb von Strings); 0 ohne.</summary>
function HeaderCloseParen(const AHeader: string; AOpen: Integer): Integer;
var
  mIndex, mDepth: Integer;
  mInString: Boolean;
  mChar: Char;
begin
  Result := 0;
  mDepth := 0;
  mInString := False;
  mIndex := AOpen;
  while (Result = 0) and (mIndex <= Length(AHeader)) do
  begin
    mChar := AHeader[mIndex];
    if mChar = '''' then
    begin
      mInString := not mInString;
    end;
    if not mInString and CharInSet(mChar, ['(', '[']) then
    begin
      Inc(mDepth);
    end
    else if not mInString and CharInSet(mChar, [')', ']']) then
    begin
      Dec(mDepth);
      if mDepth = 0 then
      begin
        Result := mIndex;
      end;
    end;
    Inc(mIndex);
  end;
end;

class function TArgumentCountMismatchRule.SplitHeader(const AHeader: string; out AParameters,
  ATail: string): Boolean;
var
  mOpen, mClose, mStop: Integer;
begin
  AParameters := '';
  ATail := '';
  // Bis zur ersten Klammer auf oberster Ebene; ":" oder ";" davor heißt: keine Parameterliste.
  mOpen := HeaderOpenParen(AHeader, mStop);
  if mOpen = 0 then
  begin
    if mStop > 0 then
    begin
      ATail := Copy(AHeader, mStop, MaxInt);
    end;
    Exit(True);
  end;
  mClose := HeaderCloseParen(AHeader, mOpen);
  Result := mClose > 0;
  if Result then
  begin
    AParameters := Copy(AHeader, mOpen + 1, mClose - mOpen - 1);
    ATail := Copy(AHeader, mClose + 1, MaxInt);
  end;
end;

function TArgumentCountMismatchRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cArgumentCountMismatchRuleId, TRuleSeverity.Error,
    cTexts[TCallsText.Title].Text);
end;

function ArgumentsText(ACount: Integer): string;
begin
  if ACount = 1 then
  begin
    Result := cTexts[TCallsText.OneArgument].Text;
  end
  else
  begin
    Result := IntToStr(ACount) + cTexts[TCallsText.Arguments].Text;
  end;
end;

function PassedText(ACount: Integer): string;
begin
  if ACount = 0 then
  begin
    Result := cTexts[TCallsText.NonePassed].Text;
  end
  else if ACount = 1 then
  begin
    Result := cTexts[TCallsText.OnePassed].Text;
  end
  else
  begin
    Result := cTexts[TCallsText.Passed].Text + IntToStr(ACount);
  end;
end;

function HasWord(const AText, AWord: string): Boolean;
var
  mWord: string;
begin
  Result := False;
  for mWord in AText.Replace(';', ' ').Replace(',', ' ').Split([' ', #9, #10, #13],
    TStringSplitOptions.ExcludeEmpty) do
  begin
    if SameText(mWord, AWord) then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Signaturhilfe in den Klammern vor ")"; ohne Klammern erst () hinter den Namen.</summary>
function SignatureFix(ANode, ACallee: TSyntaxNode): TRuleFix;
var
  mTarget: TTextPosition;
begin
  if ANode = ACallee then
  begin
    mTarget := TTextPosition.Create(ACallee.EndPos.Line, ACallee.EndPos.Character + 1);
    Result := TRuleFix.SignatureHelp(cTexts[TCallsText.OpenSignatureHelp].Text, mTarget);
    Result.Edits := [TTextEdit.Create(TTextRange.Create(ACallee.EndPos, ACallee.EndPos), '()')];
  end
  else
  begin
    Result := TRuleFix.SignatureHelp(cTexts[TCallsText.OpenSignatureHelp].Text, TTextPosition.Create(ANode.EndPos.Line,
      ANode.EndPos.Character - 1));
  end;
end;

/// <summary>Argumente des Aufrufs ACall ohne Typargumente.</summary>
function CallArguments(ACall: TSyntaxNode): TArray<TSyntaxNode>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 1 to ACall.ChildCount - 1 do
  begin
    if ACall[mIndex].Kind <> TSyntaxKind.GenericArgs then
    begin
      Result := Result + [ACall[mIndex]];
    end;
  end;
end;

/// <summary>Stehen alle Kandidaten erst hinter dem Aufruf ACallee, als freie Routinen außerhalb des
/// interface-Teils derselben Datei? Dort sind sie noch nicht sichtbar: dcc nimmt die gleichnamige Routine aus
/// uses bzw. System (DelphiAST: Delete(var TArray&lt;string&gt;; Index) weiter unten, darüber System.Delete).</summary>
function DeclaredAfterCall(const ACandidates: TArray<TResolvedSymbol>; const AFileName: string;
  ACallee: TSyntaxNode): Boolean;
var
  mCandidate: TResolvedSymbol;
  mStart: TTextPosition;
begin
  Result := ACandidates <> nil;
  for mCandidate in ACandidates do
  begin
    mStart := mCandidate.Range.StartPos;
    if not TPathKeys.Same(mCandidate.FileName, AFileName) or (mCandidate.Container <> '') or mCandidate.InInterface or
      (mStart.Line < ACallee.StartPos.Line) or
      ((mStart.Line = ACallee.StartPos.Line) and (mStart.Character <= ACallee.StartPos.Character)) then
    begin
      Exit(False);
    end;
  end;
end;

type
  /// <summary>Ein Lauf von TArgumentCountMismatchRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TArgumentCountMismatchScan = record
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FResolver: TNameResolver;
    FFileName: string;
    FPaths: TArray<string>;
    function PathOf(const APosition: TTextPosition): string;
    function NodeText(ANode: TSyntaxNode): string;
    function RoutineHeaderText(ADecl: TSyntaxNode): string;
    function LocalHeader(ARoot: TSyntaxNode; const ARange: TTextRange): string;
    function HeaderOf(const ASymbol: TResolvedSymbol): string;
    function CandidateHeader(const ACandidate: TResolvedSymbol; const ACallPath: string): string;
    function IsOwnHeader(const AHeader: string): Boolean;
    function ChosenHeader(const AHeaders: TArray<string>): Integer;
    function SingleRoutine(ACallee: TSyntaxNode; out ARoutine: TResolvedSymbol; out AParameters: string): Boolean;
    function ResultTypeKnown(ACall: TSyntaxNode): Boolean;
    function TooManyMessage(const ARoutine: TResolvedSymbol; ACount: Integer): string;
    function TooFewMessage(const ARoutine: TResolvedSymbol; ACount: Integer;
      const AParameters: TArray<TSignatureParameter>): string;
    procedure CheckCall(ANode, ACallee: TSyntaxNode; const AArguments: TArray<TSyntaxNode>);
    procedure Visit(ARoot: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TArgumentCountMismatchScan }

constructor TArgumentCountMismatchScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  FContext := AContext;
  FReport := AReport;
end;

function TArgumentCountMismatchScan.PathOf(const APosition: TTextPosition): string;
begin
  Result := '';
  if FPaths <> nil then
  begin
    Result := TConditionalBranches.PathAt(FPaths, TokenUpToPosition(FContext.Tree.Tokens, APosition));
  end;
end;

function TArgumentCountMismatchScan.NodeText(ANode: TSyntaxNode): string;
begin
  Result := Copy(FContext.Text, ANode.StartOffset + 1, ANode.EndOffset - ANode.StartOffset);
end;

/// <summary>Text des Kopfs der Routine ADecl (ohne Kopfknoten die ganze Deklaration).</summary>
function TArgumentCountMismatchScan.RoutineHeaderText(ADecl: TSyntaxNode): string;
var
  mHeader: TSyntaxNode;
begin
  mHeader := ADecl.FindChild(TSyntaxKind.RoutineHeader);
  if mHeader = nil then
  begin
    mHeader := ADecl;
  end;
  Result := NodeText(mHeader);
end;

/// <summary>Kopf einer Routine dieser Datei, die der Resolver ohne Index-Eintrag liefert (verschachtelte
/// Routinen): der Knoten, der an ARange beginnt. Iterativ (tiefe Bäume sprengen den Stapel nicht).</summary>
function TArgumentCountMismatchScan.LocalHeader(ARoot: TSyntaxNode; const ARange: TTextRange): string;
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  Result := '';
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while (Result = '') and (mPending.Count > 0) do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind = TSyntaxKind.RoutineDecl) and (mNode.StartPos.Line = ARange.StartPos.Line) and
        (mNode.StartPos.Character = ARange.StartPos.Character) then
      begin
        Result := RoutineHeaderText(mNode);
        Continue;
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        if (mNode[mIndex].StartPos.Line <= ARange.StartPos.Line) and
          (mNode[mIndex].EndPos.Line >= ARange.StartPos.Line) then
        begin
          mPending.Push(mNode[mIndex]);
        end;
      end;
    end;
  finally
    mPending.Free;
  end;
end;

function TArgumentCountMismatchScan.HeaderOf(const ASymbol: TResolvedSymbol): string;
begin
  Result := ASymbol.Signature;
  if (Result = '') and (ASymbol.Kind = TResolvedKind.Local) then
  begin
    Result := LocalHeader(FContext.Tree.Root, ASymbol.Range);
  end;
end;

/// <summary>Kopf des Kandidaten, wenn er eine Routine mit Quelltext ohne overload und varargs ist, die mit
/// dem Aufruf am Pfad ACallPath übersetzt wird; '' sonst.</summary>
function TArgumentCountMismatchScan.CandidateHeader(const ACandidate: TResolvedSymbol; const ACallPath: string): string;
var
  mParameters, mTail: string;
begin
  Result := '';
  if ACandidate.IsType or ACandidate.Builtin or not (ACandidate.SymbolKind in cRoutineKinds) or
    (ACandidate.Condition <> '') or (Length(ACandidate.Overloads) > 0) then
  begin
    Exit;
  end;
  // Deklaration dieser Datei in einem Zweig, der ohne den Aufruf wegfallen kann.
  if ((ACandidate.Kind = TResolvedKind.Local) or TPathKeys.Same(ACandidate.FileName, FFileName)) and
    not TConditionalBranches.Implies(ACallPath, PathOf(ACandidate.SelectionRange.StartPos)) then
  begin
    Exit;
  end;
  Result := HeaderOf(ACandidate);
  if (Result <> '') and (not TArgumentCountMismatchRule.SplitHeader(Result, mParameters, mTail) or HasWord(mTail,
    'overload') or
    HasWord(mTail, 'varargs')) then
  begin
    Result := '';
  end;
end;

/// <summary>Ist AHeader ohne Parameterliste ein eigener Kopf statt eines Rumpfs? override, virtual usw. stehen
/// nur an der Deklaration (procedure Drucken; override; neben procedure Drucken(A: Integer); override;
/// überschreibt zwei Überladungen des Vorfahren ohne erneutes overload).</summary>
function TArgumentCountMismatchScan.IsOwnHeader(const AHeader: string): Boolean;
var
  mParameters, mTail: string;
begin
  Result := (Pos('(', AHeader) > 0) or (TArgumentCountMismatchRule.SplitHeader(AHeader, mParameters, mTail) and
    (HasWord(mTail, 'override') or HasWord(mTail, 'virtual') or HasWord(mTail, 'dynamic') or
    HasWord(mTail, 'abstract') or
    HasWord(mTail, 'reintroduce') or HasWord(mTail, 'message')));
end;

/// <summary>Index des maßgeblichen Kopfs: Ein Rumpf ohne Parameterliste (procedure TKunde.Senden;) gehört zur
/// Deklaration mit Liste. -1, wenn mehrere Köpfe eine Liste haben oder Direktiven einer Deklaration tragen
/// (Überladung ohne overload oder Verdeckung; das klärt der Compiler).</summary>
function TArgumentCountMismatchScan.ChosenHeader(const AHeaders: TArray<string>): Integer;
var
  mIndex, mWithList: Integer;
begin
  Result := 0;
  mWithList := 0;
  for mIndex := High(AHeaders) downto 0 do
  begin
    if IsOwnHeader(AHeaders[mIndex]) then
    begin
      Inc(mWithList);
      Result := mIndex;
    end;
  end;
  if (mWithList > 1) and (Length(AHeaders) > 1) then
  begin
    Result := -1;
  end;
end;

/// <summary>Die eine Routine hinter ACallee samt Kopf; False bei Überladungen, varargs und allem, was
/// keine Routine mit Quelltext ist.</summary>
function TArgumentCountMismatchScan.SingleRoutine(ACallee: TSyntaxNode; out ARoutine: TResolvedSymbol;
  out AParameters: string): Boolean;
var
  mCandidates: TArray<TResolvedSymbol>;
  mHeaders: TArray<string>;
  mHeader, mTail, mCallPath: string;
  mIndex: Integer;
begin
  Result := False;
  ARoutine := Default(TResolvedSymbol);
  AParameters := '';
  mCallPath := PathOf(ACallee.StartPos);
  mCandidates := FResolver.CallCandidates(FContext.Tree, FFileName, ACallee);
  if (Length(mCandidates) = 0) or FResolver.MayBeHiddenMember(FContext.Tree, FFileName, ACallee, mCandidates[0]) or
    DeclaredAfterCall(mCandidates, FFileName, ACallee) then
  begin
    Exit;
  end;
  mHeaders := nil;
  for mIndex := 0 to High(mCandidates) do
  begin
    mHeader := CandidateHeader(mCandidates[mIndex], mCallPath);
    if mHeader = '' then
    begin
      Exit;
    end;
    mHeaders := mHeaders + [mHeader];
  end;
  mIndex := ChosenHeader(mHeaders);
  Result := mIndex >= 0;
  if Result then
  begin
    ARoutine := mCandidates[mIndex];
    TArgumentCountMismatchRule.SplitHeader(mHeaders[mIndex], AParameters, mTail);
  end;
end;

function TArgumentCountMismatchScan.ResultTypeKnown(ACall: TSyntaxNode): Boolean;
var
  mSymbol, mTypeInfo: TResolvedSymbol;
  mTypeFound: Boolean;
begin
  Result := FResolver.NodeType(FContext.Tree, FFileName, ACall, mSymbol, mTypeInfo, mTypeFound) and mTypeFound and
    (mTypeInfo.Builtin or (mTypeInfo.SymbolKind in [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType,
    TIndexSymbolKind.RecordType, TIndexSymbolKind.InterfaceType, TIndexSymbolKind.EnumType]));
end;

/// <summary>Meldung bei zu vielen Argumenten (E2034).</summary>
function TArgumentCountMismatchScan.TooManyMessage(const ARoutine: TResolvedSymbol; ACount: Integer): string;
begin
  if ARoutine.MaxArgs = 0 then
  begin
    Result := cTexts[TCallsText.ExpectsNone].Fmt([ARoutine.Name, PassedText(ACount)]);
  end
  else if ARoutine.MinArgs = ARoutine.MaxArgs then
  begin
    Result := cTexts[TCallsText.Expects].Fmt([ARoutine.Name, ArgumentsText(ARoutine.MaxArgs),
      PassedText(ACount)]);
  end
  else
  begin
    Result := cTexts[TCallsText.ExpectsAtMost].Fmt([ARoutine.Name,
      ArgumentsText(ARoutine.MaxArgs), PassedText(ACount)]);
  end;
end;

/// <summary>Meldung bei zu wenigen Argumenten (E2035) mit den Namen der fehlenden.</summary>
function TArgumentCountMismatchScan.TooFewMessage(const ARoutine: TResolvedSymbol; ACount: Integer;
  const AParameters: TArray<TSignatureParameter>): string;
var
  mMissing: TArray<string>;
  mIndex: Integer;
begin
  mMissing := nil;
  for mIndex := ACount to ARoutine.MinArgs - 1 do
  begin
    mMissing := mMissing + [AParameters[mIndex].Name];
  end;
  if ARoutine.MinArgs = ARoutine.MaxArgs then
  begin
    Result := cTexts[TCallsText.ExpectsMissing].Fmt([ARoutine.Name, ArgumentsText(ARoutine.MinArgs),
      PassedText(ACount), TArgumentCountMismatchRule.MissingText(mMissing)]);
  end
  else
  begin
    Result := cTexts[TCallsText.ExpectsAtLeast].Fmt([ARoutine.Name,
      ArgumentsText(ARoutine.MinArgs), PassedText(ACount), TArgumentCountMismatchRule.MissingText(mMissing)]);
  end;
end;

procedure TArgumentCountMismatchScan.CheckCall(ANode, ACallee: TSyntaxNode; const AArguments: TArray<TSyntaxNode>);
var
  mRoutine: TResolvedSymbol;
  mParameterText, mMessage: string;
  mParameters: TArray<TSignatureParameter>;
  mCount: Integer;
  mRange: TTextRange;
begin
  if not (ACallee.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) or
    not SingleRoutine(ACallee, mRoutine, mParameterText) then
  begin
    Exit;
  end;
  mCount := Length(AArguments);
  if (mCount >= mRoutine.MinArgs) and (mCount <= mRoutine.MaxArgs) then
  begin
    Exit;
  end;
  mParameters := TPascalSignatures.ParseParameters(mParameterText);
  // Der Kopf muss zu den Zahlen des Index passen, sonst stimmt die Zuordnung der Namen nicht.
  if Length(mParameters) <> mRoutine.MaxArgs then
  begin
    Exit;
  end;
  if mCount > mRoutine.MaxArgs then
  begin
    if (mRoutine.TypeName <> '') and not ResultTypeKnown(ANode) then
    begin
      Exit;
    end;
    mMessage := TooManyMessage(mRoutine, mCount);
    mRange := TTextRange.Create(AArguments[mRoutine.MaxArgs].StartPos, AArguments[High(AArguments)].EndPos);
  end
  else
  begin
    mMessage := TooFewMessage(mRoutine, mCount, mParameters);
    mRange := TTextRange.Create(ANode.StartPos, ANode.EndPos);
  end;
  FReport.Add(mRange, mMessage, TRuleConfidence.High, [SignatureFix(ANode, ACallee)]);
end;

// Iterativ (tiefe Bäume sprengen den Stapel nicht).
procedure TArgumentCountMismatchScan.Visit(ARoot: TSyntaxNode);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind = TSyntaxKind.Call) and (mNode.ChildCount > 0) and
        (NodeText(mNode).TrimRight.EndsWith(')')) then
      begin
        CheckCall(mNode, mNode[0], CallArguments(mNode));
      end
      // Versenden; als Anweisung ohne Klammern.
      else if (mNode.Kind = TSyntaxKind.CallStatement) and (mNode.ChildCount = 1) and
        (mNode[0].Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) then
      begin
        CheckCall(mNode[0], mNode[0], nil);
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

procedure TArgumentCountMismatchScan.Run;
var
  mCache: IRuleDerivedCache;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  FFileName := FContext.ResolverFileName;
  FPaths := TConditionalBranches.Paths(FContext.Tree.Tokens);
  // Resolver des Laufs (TRuleDerived.Resolver); gehört dem Cache.
  mCache := TRuleDerived.Open(FContext);
  FResolver := TRuleDerived.Resolver(mCache, FContext);
  FResolver.PinTree(FContext.Tree, FFileName);
  try
    Visit(FContext.Tree.Root);
  finally
    FResolver.UnpinTree;
  end;
end;

procedure TArgumentCountMismatchRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TArgumentCountMismatchScan;
begin
  mScan := TArgumentCountMismatchScan.Create(AContext, AReport);
  mScan.Run;
end;

{ TOverloadResolutionRule }

type
  /// <summary>Eine Überladung samt Parametern aus dem Kopf (#1371).</summary>
  TOverloadCandidate = record
    Symbol: TResolvedSymbol;
    Parameters: TArray<TSignatureParameter>;
    /// <summary>Parameterliste wie im Kopf, für die Meldung.</summary>
    ParameterText: string;
  end;

{ TOverloadResolutionRule }

class function TOverloadResolutionRule.Fit(AParameter, AArgument: TExpressionCategory): TArgumentFit;
const
  cNumbers = [TExpressionCategory.Integer_, TExpressionCategory.Float, TExpressionCategory.Currency_];
  cFloats = [TExpressionCategory.Float, TExpressionCategory.Currency_];
  cDecided = [TExpressionCategory.Integer_, TExpressionCategory.Float, TExpressionCategory.Currency_,
    TExpressionCategory.Boolean_, TExpressionCategory.Char_, TExpressionCategory.String_];
var
  mFits: Boolean;
begin
  if AParameter = TExpressionCategory.Variant_ then
  begin
    Exit(TArgumentFit.Fits);
  end;
  // Zeiger (PChar nimmt String-Literale), Mengen, Klassen, Records mit Operatoren, Variant als Argument …
  if not (AParameter in cDecided) or not (AArgument in cDecided) then
  begin
    Exit(TArgumentFit.Unknown);
  end;
  case AArgument of
    TExpressionCategory.Integer_:
      mFits := AParameter in cNumbers;
    TExpressionCategory.Float, TExpressionCategory.Currency_:
      mFits := AParameter in cFloats;
    TExpressionCategory.Char_:
      mFits := AParameter in [TExpressionCategory.Char_, TExpressionCategory.String_];
  else
    mFits := AParameter = AArgument;
  end;
  if mFits then
  begin
    Result := TArgumentFit.Fits;
  end
  else
  begin
    Result := TArgumentFit.Fails;
  end;
end;

class function TOverloadResolutionRule.SameTypeName(const A, B: string): Boolean;

  function Normal(const AName: string): string;
  begin
    Result := AName;
    if StartsText('System.', Result) then
    begin
      Result := Copy(Result, 8, MaxInt);
    end;
    if MatchText(Result, ['LongInt', 'Int32', 'FixedInt']) then
    begin
      Result := 'Integer';
    end
    else if SameText(Result, 'UnicodeString') then
    begin
      Result := 'string';
    end
    else if SameText(Result, 'WideChar') then
    begin
      Result := 'Char';
    end;
  end;

begin
  Result := (A <> '') and SameText(Normal(A), Normal(B));
end;

function TOverloadResolutionRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cOverloadResolutionRuleId, TRuleSeverity.Error,
    cTexts[TCallsText.OverloadTitle].Text);
end;

type
  /// <summary>Ein Lauf von TOverloadResolutionRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TOverloadResolutionScan = record
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FResolver: TNameResolver;
    FTypes: TExpressionTypes;
    FFileName: string;
    FPaths: TArray<string>;
    FUsedUnits: TArray<string>;
    FOtherRoutines: TDictionary<string, Boolean>;
    function NodeText(ANode: TSyntaxNode): string;
    function PathOf(const APosition: TTextPosition): string;
    function InScope(const AUnitName: string): Boolean;
    function RoutineElsewhere(const AName: string): Boolean;
    function RoutineInSeveralUnits(const AName: string): Boolean;
    function AncestorsKnown(const ACandidate: TResolvedSymbol): Boolean;
    function IsBody(const ASymbol: TResolvedSymbol; const ASymbols: TArray<TResolvedSymbol>): Boolean;
    function WithoutBodies(const AFound: TArray<TResolvedSymbol>): TArray<TResolvedSymbol>;
    function PlainRoutine(const ASymbol: TResolvedSymbol): Boolean;
    function UsableOverload(const ASymbol: TResolvedSymbol; const ACallPath: string): Boolean;
    function MakeCandidate(const ASymbol: TResolvedSymbol; out ACandidate: TOverloadCandidate): Boolean;
    function Candidates(ACallee: TSyntaxNode; out AResult: TArray<TOverloadCandidate>): Boolean;
    function UncertainNode(ANode: TSyntaxNode): Boolean;
    function HasUncertainNode(AArgument: TSyntaxNode): Boolean;
    function IsConstant(AArgument: TSyntaxNode): Boolean;
    function ArgumentType(AArgument: TSyntaxNode; out ACategory: TExpressionCategory): string;
    function BuiltinAliasTarget(const ACandidate: TOverloadCandidate; const ATypeText: string;
      out ATarget: TResolvedSymbol): Boolean;
    function ParameterCategory(const ACandidate: TOverloadCandidate; const AParameter: TSignatureParameter):
      TExpressionCategory;
    function Fails(const ACandidate: TOverloadCandidate; const ATypes: TArray<string>;
      const ACategories: TArray<TExpressionCategory>): Boolean;
    function SurelyFits(const ACandidate: TOverloadCandidate; const ATypes: TArray<string>): Boolean;
    function SamePrefix(const A, B: TOverloadCandidate; ACount: Integer): Boolean;
    function DeclaredBefore(const ACandidate: TOverloadCandidate; ACall: TSyntaxNode): Boolean;
    function TypesText(const ATypes: TArray<string>): string;
    function ListText(const ACandidates: TArray<TOverloadCandidate>): string;
    function InWith(ANode: TSyntaxNode): Boolean;
    function Indistinguishable(const AFirst, ACandidate: TOverloadCandidate; ACount: Integer): Boolean;
    function Ambiguous(const AApplicable: TArray<TOverloadCandidate>; ACall: TSyntaxNode;
      const ATypes: TArray<string>): Boolean;
    function Applicable(const ACandidates: TArray<TOverloadCandidate>; const ATypes: TArray<string>;
      const ACategories: TArray<TExpressionCategory>): TArray<TOverloadCandidate>;
    function NoneFitsMessage(ACallee: TSyntaxNode; ACount: Integer; const ATypes: TArray<string>): string;
    procedure CheckCall(ANode, ACallee: TSyntaxNode; const AArguments: TArray<TSyntaxNode>);
    procedure Visit(ARoot: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TOverloadResolutionScan }

constructor TOverloadResolutionScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  FContext := AContext;
  FReport := AReport;
end;

function TOverloadResolutionScan.NodeText(ANode: TSyntaxNode): string;
begin
  Result := Copy(FContext.Text, ANode.StartOffset + 1, ANode.EndOffset - ANode.StartOffset);
end;

function TOverloadResolutionScan.PathOf(const APosition: TTextPosition): string;
begin
  Result := '';
  if FPaths <> nil then
  begin
    Result := TConditionalBranches.PathAt(FPaths, TokenUpToPosition(FContext.Tree.Tokens, APosition));
  end;
end;

/// <summary>Steht AUnitName in uses (auch ohne Namespace-Präfix) oder ist es System?</summary>
function TOverloadResolutionScan.InScope(const AUnitName: string): Boolean;
var
  mUsed: string;
begin
  Result := SameText(AUnitName, 'System') or SameText(AUnitName, 'SysInit');
  for mUsed in FUsedUnits do
  begin
    if SameText(AUnitName, mUsed) or EndsText('.' + mUsed, AUnitName) then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Deklariert eine Unit aus uses oder System eine freie Routine AName? dcc nimmt deren Überladungen
/// mit in die Auswahl.</summary>
function TOverloadResolutionScan.RoutineElsewhere(const AName: string): Boolean;
var
  mLocation: TSymbolLocation;
  mKey: string;
begin
  mKey := UpperCase(AName);
  if FOtherRoutines.TryGetValue(mKey, Result) then
  begin
    Exit;
  end;
  Result := False;
  for mLocation in FContext.Index.FindSymbols(AName) do
  begin
    if (mLocation.Symbol.Kind in cRoutineKinds) and (mLocation.Symbol.Container = '') and
      not SameText(mLocation.UnitName, FContext.UnitName) and not TPathKeys.Same(mLocation.FileName, FFileName) and
      InScope(mLocation.UnitName) then
    begin
      Result := True;
      Break;
    end;
  end;
  FOtherRoutines.Add(mKey, Result);
end;

/// <summary>Deklarieren mehrere eingebundene Units eine freie Routine AName (GetEnvironmentVariable in
/// Winapi.Windows und System.SysUtils)? Welche gilt, entscheiden uses-Reihenfolge und Argumente.</summary>
function TOverloadResolutionScan.RoutineInSeveralUnits(const AName: string): Boolean;
var
  mLocation: TSymbolLocation;
  mFirst: string;
begin
  Result := False;
  mFirst := '';
  for mLocation in FContext.Index.FindSymbols(AName) do
  begin
    if (mLocation.Symbol.Kind in cRoutineKinds) and (mLocation.Symbol.Container = '') and
      (SameText(mLocation.UnitName, FContext.UnitName) or InScope(mLocation.UnitName)) then
    begin
      if mFirst = '' then
      begin
        mFirst := mLocation.UnitName;
      end
      else if not SameText(mFirst, mLocation.UnitName) then
      begin
        Exit(True);
      end;
    end;
  end;
end;

/// <summary>Kennt der Index die ganze Vorfahrenkette des Typs, zu dem die Methode ACandidate gehört?</summary>
function TOverloadResolutionScan.AncestorsKnown(const ACandidate: TResolvedSymbol): Boolean;
var
  mUnit: TUnitIndex;
  mType: TResolvedSymbol;
begin
  Result := False;
  if not FResolver.DeclaringUnit(ACandidate, mUnit) or
    not FResolver.ResolveTypeFrom(mUnit, ACandidate.Container, mType) then
  begin
    Exit;
  end;
  FResolver.Queries.AncestorNames(mType, Result);
end;

/// <summary>Rumpf einer Methode bzw. Routine, deren Deklaration mit overload schon in ASymbols steht
/// (gleicher Typ, gleiche Parametertypen); der Rumpf wiederholt Standardwerte und Direktiven nicht.</summary>
function TOverloadResolutionScan.IsBody(const ASymbol: TResolvedSymbol;
  const ASymbols: TArray<TResolvedSymbol>): Boolean;
var
  mOther: TResolvedSymbol;
  mIndex: Integer;
  mSame: Boolean;
begin
  Result := False;
  if HasWord(ASymbol.Signature, 'overload') then
  begin
    Exit;
  end;
  for mOther in ASymbols do
  begin
    if HasWord(mOther.Signature, 'overload') and SameText(mOther.Container, ASymbol.Container) and
      (Length(mOther.ParamTypes) = Length(ASymbol.ParamTypes)) then
    begin
      mSame := True;
      for mIndex := 0 to High(mOther.ParamTypes) do
      begin
        mSame := mSame and SameText(mOther.ParamTypes[mIndex], ASymbol.ParamTypes[mIndex]);
      end;
      if mSame then
      begin
        Exit(True);
      end;
    end;
  end;
end;

/// <summary>Überladungen ohne die Rümpfe, deren Deklaration schon in AFound steht.</summary>
function TOverloadResolutionScan.WithoutBodies(const AFound: TArray<TResolvedSymbol>): TArray<TResolvedSymbol>;
var
  mSymbol: TResolvedSymbol;
begin
  Result := nil;
  for mSymbol in AFound do
  begin
    if not IsBody(mSymbol, AFound) then
    begin
      Result := Result + [mSymbol];
    end;
  end;
end;

/// <summary>Ist ASymbol eine gewöhnliche Routine mit Quelltext (kein Typ, nichts Eingebautes, nicht lokal,
/// unbedingt, nicht generisch)?</summary>
function TOverloadResolutionScan.PlainRoutine(const ASymbol: TResolvedSymbol): Boolean;
begin
  Result := not ASymbol.IsType and not ASymbol.Builtin and (ASymbol.SymbolKind in cRoutineKinds) and
    (ASymbol.Kind <> TResolvedKind.Local) and (ASymbol.Condition = '');
  Result := Result and (ASymbol.TypeParams = '') and (Length(ASymbol.Bindings) = 0) and
    (Pos('<', ASymbol.Container) = 0);
end;

/// <summary>Taugt ASymbol als Überladung im Sinne von dcc, die mit dem Aufruf am Pfad ACallPath übersetzt
/// wird und deren Geschwister alle bekannt sind?</summary>
function TOverloadResolutionScan.UsableOverload(const ASymbol: TResolvedSymbol; const ACallPath: string): Boolean;
begin
  Result := PlainRoutine(ASymbol) and HasWord(ASymbol.Signature, 'overload') and
    not HasWord(ASymbol.Signature, 'varargs');
  Result := Result and (not TPathKeys.Same(ASymbol.FileName, FFileName) or
    TConditionalBranches.Implies(ACallPath, PathOf(ASymbol.SelectionRange.StartPos)));
  if Result and (ASymbol.Container = '') then
  begin
    Result := not RoutineElsewhere(ASymbol.Name);
  end
  else if Result then
  begin
    Result := AncestorsKnown(ASymbol);
  end;
end;

/// <summary>Kandidat mit Parametern aus dem Kopf; False, wenn der Kopf nicht zu den Zahlen des Index passt.
/// </summary>
function TOverloadResolutionScan.MakeCandidate(const ASymbol: TResolvedSymbol;
  out ACandidate: TOverloadCandidate): Boolean;
var
  mTail: string;
begin
  ACandidate := Default(TOverloadCandidate);
  ACandidate.Symbol := ASymbol;
  Result := TArgumentCountMismatchRule.SplitHeader(ASymbol.Signature, ACandidate.ParameterText, mTail);
  if Result then
  begin
    ACandidate.Parameters := TPascalSignatures.ParseParameters(ACandidate.ParameterText);
    Result := Length(ACandidate.Parameters) = ASymbol.MaxArgs;
  end;
end;

/// <summary>Alle Überladungen hinter ACallee mit ihren Parametern; False, wenn die Liste nicht sicher
/// vollständig ist oder es keine Überladung im Sinne von dcc ist.</summary>
function TOverloadResolutionScan.Candidates(ACallee: TSyntaxNode; out AResult: TArray<TOverloadCandidate>): Boolean;
var
  mSymbols: TArray<TResolvedSymbol>;
  mSymbol: TResolvedSymbol;
  mCandidate: TOverloadCandidate;
  mCallPath: string;
begin
  Result := False;
  AResult := nil;
  mSymbols := WithoutBodies(FResolver.CallCandidates(FContext.Tree, FFileName, ACallee));
  if (Length(mSymbols) < 2) or TUnresolvedNames.IsIntrinsic(ACallee.Name) or
    FResolver.MayBeHiddenMember(FContext.Tree, FFileName, ACallee, mSymbols[0]) then
  begin
    Exit;
  end;
  mCallPath := PathOf(ACallee.StartPos);
  for mSymbol in mSymbols do
  begin
    if not UsableOverload(mSymbol, mCallPath) or not MakeCandidate(mSymbol, mCandidate) then
    begin
      Exit;
    end;
    AResult := AResult + [mCandidate];
  end;
  // Ein unbekannter Vorfahr der umgebenden Klasse kann weitere Überladungen erben (nach CallCandidates gültig).
  Result := not FResolver.HasUnknownAncestor;
end;

/// <summary>Macht ANode im Argument dessen Typ unsicher? Anonyme Methoden, überladene Aufrufe (ihr Typ hängt
/// selbst von der Auswahl ab) und freie Routinen aus mehreren Units (welche gilt, entscheidet dcc nach
/// uses-Reihenfolge und Argumenten).</summary>
function TOverloadResolutionScan.UncertainNode(ANode: TSyntaxNode): Boolean;
begin
  Result := ANode.Kind = TSyntaxKind.AnonymousMethod;
  if not Result and (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount > 0) then
  begin
    Result := (Length(FResolver.CallCandidates(FContext.Tree, FFileName, ANode[0])) <> 1) or
      (ANode[0].Kind = TSyntaxKind.Identifier) and RoutineInSeveralUnits(ANode[0].Name);
  end;
end;

/// <summary>Enthält AArgument einen Knoten, der seinen Typ unsicher macht?</summary>
function TOverloadResolutionScan.HasUncertainNode(AArgument: TSyntaxNode): Boolean;
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  Result := False;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(AArgument);
    while not Result and (mPending.Count > 0) do
    begin
      mNode := mPending.Pop;
      Result := UncertainNode(mNode);
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

/// <summary>Ist AArgument eine Konstante? Konstanten bekommen ihren Typ erst am Aufruf (const X = 'a' ist ein
/// Char, Separator = '›' kein Integer).</summary>
function TOverloadResolutionScan.IsConstant(AArgument: TSyntaxNode): Boolean;
var
  mSymbol, mType: TResolvedSymbol;
  mTypeFound: Boolean;
begin
  Result := (AArgument.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) and
    FResolver.NodeType(FContext.Tree, FFileName, AArgument, mSymbol, mType, mTypeFound) and
    (mSymbol.SymbolKind = TIndexSymbolKind.Constant);
end;

/// <summary>Typ eines Arguments; '' wenn er nicht sicher ist (überladene Aufrufe darin, untypisierte
/// Konstanten, die als Char zählen könnten).</summary>
function TOverloadResolutionScan.ArgumentType(AArgument: TSyntaxNode; out ACategory: TExpressionCategory): string;
var
  mWidth: Integer;
  mSigned: Boolean;
  mInfo: TExpressionTypeInfo;
begin
  Result := '';
  ACategory := TExpressionCategory.Unknown;
  if HasUncertainNode(AArgument) then
  begin
    Exit;
  end;
  mInfo := FTypes.Describe(AArgument);
  if not mInfo.Found or IsConstant(AArgument) then
  begin
    Exit;
  end;
  Result := mInfo.TypeName;
  if mInfo.BaseName <> '' then
  begin
    Result := mInfo.BaseName;
  end;
  ACategory := TExpressionTypes.CategoryOf(Result, mWidth, mSigned);
end;

/// <summary>Eingebauter Grundtyp des Alias ATypeText (TFileName = string) aus Sicht der Unit von ACandidate.
/// </summary>
function TOverloadResolutionScan.BuiltinAliasTarget(const ACandidate: TOverloadCandidate; const ATypeText: string;
  out ATarget: TResolvedSymbol): Boolean;
var
  mUnit: TUnitIndex;
  mResolved: TResolvedSymbol;
begin
  Result := FResolver.DeclaringUnit(ACandidate.Symbol, mUnit) and
    FResolver.ResolveTypeTextFrom(mUnit, ATypeText, mResolved) and not mResolved.Builtin;
  Result := Result and (mResolved.SymbolKind = TIndexSymbolKind.TypeAlias) and
    FResolver.TypeOf(mResolved, ATarget) and ATarget.Builtin;
end;

/// <summary>Typfamilie eines Parametertyps; Aliase auf eingebaute Typen (TFileName = string) zählen wie
/// ihr Grundtyp.</summary>
function TOverloadResolutionScan.ParameterCategory(const ACandidate: TOverloadCandidate;
  const AParameter: TSignatureParameter):
  TExpressionCategory;
var
  mText: string;
  mWidth: Integer;
  mSigned: Boolean;
  mFollowed: TResolvedSymbol;
begin
  Result := TExpressionCategory.Unknown;
  mText := Trim(AParameter.TypeName);
  if (mText = '') or StartsText('array', mText) or (Pos('<', mText) > 0) then
  begin
    Exit;
  end;
  Result := TExpressionTypes.CategoryOf(mText, mWidth, mSigned);
  if Result <> TExpressionCategory.Other then
  begin
    Exit;
  end;
  Result := TExpressionCategory.Unknown;
  if BuiltinAliasTarget(ACandidate, mText, mFollowed) then
  begin
    Result := TExpressionTypes.CategoryOf(mFollowed.Name, mWidth, mSigned);
  end;
  if Result = TExpressionCategory.Other then
  begin
    Result := TExpressionCategory.Unknown;
  end;
end;

function TOverloadResolutionScan.Fails(const ACandidate: TOverloadCandidate; const ATypes: TArray<string>;
  const ACategories: TArray<TExpressionCategory>): Boolean;
var
  mIndex: Integer;
begin
  if (Length(ATypes) < ACandidate.Symbol.MinArgs) or (Length(ATypes) > ACandidate.Symbol.MaxArgs) then
  begin
    Exit(True);
  end;
  Result := False;
  for mIndex := 0 to High(ATypes) do
  begin
    if TOverloadResolutionRule.Fit(ParameterCategory(ACandidate, ACandidate.Parameters[mIndex]), ACategories[mIndex]) =
      TArgumentFit.Fails then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Passt jedes Argument sicher (gleicher Typ wie der Parameter)?</summary>
function TOverloadResolutionScan.SurelyFits(const ACandidate: TOverloadCandidate;
  const ATypes: TArray<string>): Boolean;
var
  mIndex: Integer;
begin
  Result := True;
  for mIndex := 0 to High(ATypes) do
  begin
    if not TOverloadResolutionRule.SameTypeName(ATypes[mIndex], ACandidate.Parameters[mIndex].TypeName) then
    begin
      Exit(False);
    end;
  end;
end;

/// <summary>Gleiche Parametertypen und -arten für die ersten ACount Parameter.</summary>
function TOverloadResolutionScan.SamePrefix(const A, B: TOverloadCandidate; ACount: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := True;
  for mIndex := 0 to ACount - 1 do
  begin
    if not TOverloadResolutionRule.SameTypeName(A.Parameters[mIndex].TypeName, B.Parameters[mIndex].TypeName) or
      ((Pos('var', LowerCase(A.Parameters[mIndex].Modifier)) > 0) <>
      (Pos('var', LowerCase(B.Parameters[mIndex].Modifier)) > 0)) or
      ((Pos('out', LowerCase(A.Parameters[mIndex].Modifier)) > 0) <>
      (Pos('out', LowerCase(B.Parameters[mIndex].Modifier)) > 0)) then
    begin
      Exit(False);
    end;
  end;
end;

/// <summary>Vor dem Aufruf deklariert (interface oder weiter oben in dieser Datei)?</summary>
function TOverloadResolutionScan.DeclaredBefore(const ACandidate: TOverloadCandidate; ACall: TSyntaxNode): Boolean;
var
  mStart: TTextPosition;
begin
  if not TPathKeys.Same(ACandidate.Symbol.FileName, FFileName) or ACandidate.Symbol.InInterface then
  begin
    Exit(True);
  end;
  mStart := ACandidate.Symbol.SelectionRange.StartPos;
  Result := (mStart.Line < ACall.StartPos.Line) or ((mStart.Line = ACall.StartPos.Line) and
    (mStart.Character < ACall.StartPos.Character));
end;

function TOverloadResolutionScan.TypesText(const ATypes: TArray<string>): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to High(ATypes) do
  begin
    if mIndex > 0 then
    begin
      Result := Result + ', ';
    end;
    if ATypes[mIndex] = '' then
    begin
      Result := Result + '?';
    end
    else
    begin
      Result := Result + ATypes[mIndex];
    end;
  end;
end;

function TOverloadResolutionScan.ListText(const ACandidates: TArray<TOverloadCandidate>): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to High(ACandidates) do
  begin
    if mIndex = High(ACandidates) then
    begin
      Result := Result + cTexts[TCallsText.AndWord].Text;
    end
    else if mIndex > 0 then
    begin
      Result := Result + ', ';
    end;
    Result := Result + '(' + ACandidates[mIndex].ParameterText + ')';
  end;
end;

function TOverloadResolutionScan.InWith(ANode: TSyntaxNode): Boolean;
var
  mNode: TSyntaxNode;
begin
  Result := False;
  mNode := ANode.Parent;
  while mNode <> nil do
  begin
    if mNode.Kind = TSyntaxKind.WithStatement then
    begin
      Exit(True);
    end;
    mNode := mNode.Parent;
  end;
end;

/// <summary>Unterscheidet nichts ACandidate von AFirst: gleiche Typen für die ersten ACount Argumente,
/// dieselbe Klasse bzw. Unit und Tiefe?</summary>
function TOverloadResolutionScan.Indistinguishable(const AFirst, ACandidate: TOverloadCandidate;
  ACount: Integer): Boolean;
begin
  Result := SamePrefix(AFirst, ACandidate, ACount) and
    SameText(ACandidate.Symbol.Container, AFirst.Symbol.Container) and
    TPathKeys.Same(ACandidate.Symbol.FileName, AFirst.Symbol.FileName) and
    (ACandidate.Symbol.Depth = AFirst.Symbol.Depth);
end;

/// <summary>Mehrdeutig nur, wenn nichts die Kandidaten unterscheidet: gleiche Typen für alle übergebenen
/// Argumente, dieselbe Klasse bzw. Unit, vor dem Aufruf deklariert, jedes Argument sicher passend.</summary>
function TOverloadResolutionScan.Ambiguous(const AApplicable: TArray<TOverloadCandidate>; ACall: TSyntaxNode;
  const ATypes: TArray<string>): Boolean;
var
  mCandidate: TOverloadCandidate;
begin
  Result := Length(AApplicable) >= 2;
  for mCandidate in AApplicable do
  begin
    Result := Result and Indistinguishable(AApplicable[0], mCandidate, Length(ATypes)) and
      DeclaredBefore(mCandidate, ACall) and SurelyFits(mCandidate, ATypes);
  end;
end;

/// <summary>Kandidaten, zu denen die Argumente nicht sicher unpassend sind.</summary>
function TOverloadResolutionScan.Applicable(const ACandidates: TArray<TOverloadCandidate>; const ATypes: TArray<string>;
  const ACategories: TArray<TExpressionCategory>): TArray<TOverloadCandidate>;
var
  mCandidate: TOverloadCandidate;
begin
  Result := nil;
  for mCandidate in ACandidates do
  begin
    if not Fails(mCandidate, ATypes, ACategories) then
    begin
      Result := Result + [mCandidate];
    end;
  end;
end;

/// <summary>Meldung, wenn keine Überladung passt (E2250).</summary>
function TOverloadResolutionScan.NoneFitsMessage(ACallee: TSyntaxNode; ACount: Integer;
  const ATypes: TArray<string>): string;
begin
  if Length(ATypes) = 0 then
  begin
    Result := cTexts[TCallsText.NoOverloadNoArgs].Fmt([ACount, ACallee.Name]);
  end
  else
  begin
    Result := cTexts[TCallsText.NoOverloadFits].Fmt([ACount, ACallee.Name, TypesText(ATypes)]);
  end;
end;

procedure TOverloadResolutionScan.CheckCall(ANode, ACallee: TSyntaxNode; const AArguments: TArray<TSyntaxNode>);
var
  mCandidates, mApplicable: TArray<TOverloadCandidate>;
  mTypes: TArray<string>;
  mCategories: TArray<TExpressionCategory>;
  mIndex: Integer;
  mMessage: string;
begin
  if not (ACallee.Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) or
    (ACallee.FindChild(TSyntaxKind.GenericArgs) <> nil) or InWith(ANode) or
    not Candidates(ACallee, mCandidates) then
  begin
    Exit;
  end;
  SetLength(mTypes, Length(AArguments));
  SetLength(mCategories, Length(AArguments));
  for mIndex := 0 to High(AArguments) do
  begin
    mTypes[mIndex] := ArgumentType(AArguments[mIndex], mCategories[mIndex]);
  end;
  mApplicable := Applicable(mCandidates, mTypes, mCategories);
  if Length(mApplicable) = 0 then
  begin
    mMessage := NoneFitsMessage(ACallee, Length(mCandidates), mTypes);
  end
  else if Ambiguous(mApplicable, ANode, mTypes) then
  begin
    mMessage := cTexts[TCallsText.Ambiguous].Fmt([ACallee.Name, ListText(mApplicable)]);
  end
  else
  begin
    Exit;
  end;
  FReport.Add(TTextRange.Create(ANode.StartPos, ANode.EndPos), mMessage, TRuleConfidence.High,
    [SignatureFix(ANode, ACallee)]);
end;

// Iterativ (tiefe Bäume sprengen den Stapel nicht).
procedure TOverloadResolutionScan.Visit(ARoot: TSyntaxNode);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind = TSyntaxKind.Call) and (mNode.ChildCount > 0) and
        (NodeText(mNode).TrimRight.EndsWith(')')) then
      begin
        CheckCall(mNode, mNode[0], CallArguments(mNode));
      end
      // Nimm; als Anweisung ohne Klammern.
      else if (mNode.Kind = TSyntaxKind.CallStatement) and (mNode.ChildCount = 1) and
        (mNode[0].Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) then
      begin
        CheckCall(mNode[0], mNode[0], nil);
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

procedure TOverloadResolutionScan.Run;
var
  mCache: IRuleDerivedCache;
  mOptions: TExpressionTypeOptions;
begin
  // Ohne System und alle Units in uses im Index ist die Liste der Überladungen nicht sicher vollständig.
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) or not TUnresolvedNames.Available(FContext.Index) then
  begin
    Exit;
  end;
  FUsedUnits := TPascalUses.UsedUnits(FContext.Tree.Tokens);
  if not TUnresolvedNames.UsesKnown(FContext.Index, FUsedUnits, FContext.Namespaces, FContext.EnsureUnit) then
  begin
    Exit;
  end;
  FFileName := FContext.ResolverFileName;
  FPaths := TConditionalBranches.Paths(FContext.Tree.Tokens);
  mOptions := TExpressionTypeOptions.Default;
  mOptions.Conversions := False;
  mOptions.ConstValue := False;
  FOtherRoutines := TDictionary<string, Boolean>.Create;
  // Resolver des Laufs (TRuleDerived.Resolver); gehört dem Cache.
  mCache := TRuleDerived.Open(FContext);
  FResolver := TRuleDerived.Resolver(mCache, FContext);
  try
    FResolver.PinTree(FContext.Tree, FFileName);
    FTypes := TExpressionTypes.Create(FResolver, FContext.Tree, FFileName, FContext.Text, FContext.Index, mOptions);
    try
      Visit(FContext.Tree.Root);
    finally
      FTypes.Free;
      FResolver.UnpinTree;
    end;
  finally
    FOtherRoutines.Free;
  end;
end;

/// <summary>Ist AText ein Char-Literal ('{', '''', #10, #$41)?</summary>
function IsCharLiteral(const AText: string): Boolean;
var
  mText: string;
begin
  mText := Trim(AText);
  Result := ((Length(mText) = 3) and (mText[1] = '''') and (mText[3] = '''') and (mText[2] <> '''')) or
    (mText = '''''''''') or ((Length(mText) > 1) and (mText[1] = '#') and (Pos('#', mText, 2) = 0));
end;

/// <summary>string.Join(…, [… Char-Literal …]) im Baum von AContext (E2251 unter Delphi 12); braucht keinen
/// Index.</summary>
procedure ReportJoinCharLiterals(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mPending: TStack<TSyntaxNode>;
  mNode, mArray, mElement: TSyntaxNode;
  mIndex: Integer;
  mFix: TRuleFix;

  function TextOf(ANode: TSyntaxNode): string;
  begin
    Result := Copy(AContext.Text, ANode.StartOffset + 1, ANode.EndOffset - ANode.StartOffset);
  end;

  function CharElement(AArray: TSyntaxNode): TSyntaxNode;
  var
    mChild: Integer;
  begin
    Result := nil;
    for mChild := 0 to AArray.ChildCount - 1 do
    begin
      if (Result = nil) and (AArray[mChild].Kind = TSyntaxKind.Literal) and IsCharLiteral(TextOf(AArray[mChild])) then
      begin
        Result := AArray[mChild];
      end;
    end;
  end;

begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(AContext.Tree.Root);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind = TSyntaxKind.Call) and (mNode.ChildCount = 3) and
        (mNode[0].Kind = TSyntaxKind.MemberAccess) and SameText(TextOf(mNode[0]).Replace(' ', ''), 'string.Join') and
        (mNode[2].Kind = TSyntaxKind.SetConstructor) then
      begin
        mArray := mNode[2];
        mElement := CharElement(mArray);
        if mElement <> nil then
        begin
          mFix := TRuleFix.Create(cTexts[TCallsText.JoinFix].Text, [TTextEdit.Create(TTextRange.Create(mArray.StartPos,
            mArray.EndPos), 'TArray<string>.Create(' + Copy(TextOf(mArray), 2, Length(TextOf(mArray)) - 2) + ')')]);
          AReport.Add(TTextRange.Create(mNode.StartPos, mNode.EndPos),
            cTexts[TCallsText.JoinCharLiteral].Fmt([TextOf(mElement)]), TRuleConfidence.High, [mFix]);
        end;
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

function TOverloadResolutionRule.IndexDependency: TRuleIndexDependency;
begin
  Result := TRuleIndexDependency.Partial;
end;

procedure TOverloadResolutionRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TOverloadResolutionScan;
begin
  ReportJoinCharLiterals(AContext, AReport);
  mScan := TOverloadResolutionScan.Create(AContext, AReport);
  mScan.Run;
end;

procedure RegisterCallRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TArgumentCountMismatchRule.Create);
  ARegistry.Register(TOverloadResolutionRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Calls', cTexts);

end.
