/// <summary>Liest die Namen auf oberster Ebene im interface-Teil einer Unit für den leichten Namensindex der
/// Bibliothek (#4020), ohne Parser und ohne Syntaxbaum.</summary>
/// <remarks>
/// Schnelles Lesen für den Namensindex der Bibliothek (#4020): Der Text wird nur bis zur Zeile mit implementation
/// zerlegt (Lexer; eine solche Zeile in einem Kommentar zählt nicht), dann liest ein flacher Durchlauf die Abschnitte
/// type, const, resourcestring, var, threadvar und die Routinen. Rümpfe von Klassen, Records, Interfaces und Objekten
/// werden übersprungen; Mitglieder kommen nicht hinein. Enum-Werte zählen, auch die einer Aufzählung ohne Typnamen
/// (set of (…)), außer unter {$SCOPEDENUMS ON}. Nur Class und Record Helper bringen ihre öffentlichen Mitglieder mit:
/// Die Vervollständigung bietet sie zu ihrem Zieltyp an.
/// Bedingte Übersetzung: Von {$IF…}/{$ELSE}/{$ENDIF} gilt der Zweig, den der Compiler mit den Symbolen der Quelle
/// nähme (TPascalPreprocessor), und nie mehr als einer: Zwei Varianten derselben Klasse ergäben zwei Anfänge und ein
/// end. Ist eine Bedingung nicht auswertbar, gewinnt der erste mögliche Zweig. Ohne Symbole oder ohne eine
/// eingebundene Include-Datei, die welche setzen könnte, gilt überall der erste; in RTL und VCL steht dort fast immer
/// MSWINDOWS.
/// Gleichnamige Einträge derselben Art (Vorwärtsdeklaration, Überladungen) erscheinen einmal, mit dem ersten
/// Vorkommen.</remarks>
unit Atlas.Common.Index.Internals.LibraryNameScan;

interface

uses
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract;

type
  /// <summary>Liest Namen und Helfer aus dem Text einer Unit.</summary>
  TLibraryNameScan = record
  public
    /// <summary>Namen auf oberster Ebene und Helfer im interface-Teil des Unit-Textes AText in Reihenfolge (nur Names
    /// und Helpers gesetzt). Bedingte Zweige nach den Symbolen und Include-Dateien von ASource; ohne Symbole gilt der
    /// erste.</summary>
    class function Scan(const AText: string; const ASource: TPascalSource): TLibraryNameUnit; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.Preprocessor;

{$SCOPEDENUMS ON}

type
  /// <summary>Abschnitt, in dem der Durchlauf gerade steht.</summary>
  TNameSection = (None, Types, Consts, Vars, Routines);

  /// <summary>Welcher Zweig der bedingten Übersetzung gilt gerade?</summary>
  TNameBranches = record
    // Tiefe der bedingten Übersetzung und Tiefe, ab der übersprungen wird (0 = keine).
    Level: Integer;
    SkipFrom: Integer;
    /// <summary>Je Tiefe ab 1: Hat schon ein Zweig gegolten?</summary>
    Taken: TArray<Boolean>;
    /// <summary>Inaktive Bereiche nach den Symbolen der Quelle in Reihenfolge; nil = jeder Zweig kommt infrage.
    /// </summary>
    Inactive: TArray<TTextRange>;
    // Erster Bereich in Inactive, der hinter der letzten Abfrage enden kann.
    NextInactive: Integer;
    /// <summary>Füllt Inactive für AText nach den Symbolen von ASource.</summary>
    procedure Prepare(const AText: string; const ASource: TPascalSource);
    /// <summary>Kann der Zweig gelten, der an AStart (hinter seiner Direktive) beginnt?</summary>
    function Possible(const AStart: TTextPosition): Boolean;
    /// <summary>{$IF…}, dessen Zweig an AStart beginnt.</summary>
    procedure Open(const AStart: TTextPosition);
    /// <summary>{$ELSE} bzw. {$ELSEIF}, dessen Zweig an AStart beginnt.</summary>
    procedure Switch(const AStart: TTextPosition);
    /// <summary>{$ENDIF} bzw. {$IFEND}.</summary>
    procedure Close;
  end;

  /// <summary>Code-Token des interface-Teils ohne Kommentare und ohne die übersprungenen Zweige.</summary>
  TNameTokens = record
    Items: TArray<TPascalToken>;
    /// <summary>Galt an der Stelle von Items[i] {$SCOPEDENUMS ON}?</summary>
    Scoped: TArray<Boolean>;
    Branches: TNameBranches;
    IsScoped: Boolean;
    /// <summary>Wertet die Direktive AToken aus (Zweige, {$SCOPEDENUMS}).</summary>
    procedure TakeDirective(const AToken: TPascalToken);
    /// <summary>Filtert die Token ATokens von AText; Zweige nach ASource.</summary>
    procedure Load(const AText: string; const ATokens: TArray<TPascalToken>; const ASource: TPascalSource);
  end;

  /// <summary>Flacher Durchlauf über die Token.</summary>
  TNameScanner = record
    Text: string;
    Tokens: TNameTokens;
    Pos: Integer;
    Section: TNameSection;
    Names: TList<TLibraryName>;
    Seen: TDictionary<string, Boolean>;
    /// <summary>Gelesene Namen nicht aufnehmen (nicht öffentliche Mitglieder, innere Typen).</summary>
    Muted: Boolean;
    Helpers: TList<TLibraryHelper>;
    /// <summary>Token an APos; ein leeres Symbol hinter dem Ende.</summary>
    function At(APos: Integer): TPascalToken;
    /// <summary>Ist das Token an APos das Wort AWord (Schlüsselwort oder Bezeichner)?</summary>
    function IsWord(APos: Integer; const AWord: string): Boolean;
    /// <summary>Ist das Token an APos das Symbol ASymbol?</summary>
    function IsSymbol(APos: Integer; const ASymbol: string): Boolean;
    /// <summary>Ist das Token an APos ein Bezeichner?</summary>
    function IsName(APos: Integer): Boolean;
    /// <summary>Nimmt den Namen am Token APos mit Art AKind auf (einmal je Name und Art).</summary>
    procedure Add(APos: Integer; AKind: TIndexSymbolKind; const ASignature: string = '');
    /// <summary>Stelle hinter der zu AOpen passenden Klammer ab APos (AOpen an APos). Bei &lt;…&gt; schließt auch
    /// "&gt;=", das der Lexer für "TFoo&lt;T&gt;=class" als ein Zeichen liefert.</summary>
    function AfterBrackets(APos: Integer; const AOpen, AClose: string): Integer;
    /// <summary>Öffnet das Token an APos (class, record, object, interface, dispinterface) einen Rumpf mit end?
    /// </summary>
    function OpensBody(APos: Integer): Boolean;
    /// <summary>Beginnt an APos ein Record? Die Einschränkung &lt;T: record&gt; ist keiner.</summary>
    function StartsRecord(APos: Integer): Boolean;
    /// <summary>Beginnt an APos (class bzw. record) ein Helfer? Ein Mitglied namens Helper macht keinen.</summary>
    function StartsHelper(APos: Integer): Boolean;
    /// <summary>Stelle hinter dem end des Rumpfs, dessen Anfang vor APos liegt, spätestens vor implementation.</summary>
    function AfterBody(APos: Integer): Integer;
    /// <summary>Stelle hinter dem nächsten ; außerhalb von Klammern und Rümpfen.</summary>
    function AfterStatement(APos: Integer): Integer;
    /// <summary>Art eines Typs, dessen Definition an APos beginnt (hinter = und type).</summary>
    function TypeKindAt(APos: Integer): TIndexSymbolKind;
    /// <summary>Stelle hinter set of, array […] of und packed ab APos: Dort beginnt der Elementtyp.</summary>
    function AfterElementPrefix(APos: Integer): Integer;
    /// <summary>Werte der Aufzählung, mit der die Typangabe an APos beginnt oder deren Elemente sie beschreibt; ohne
    /// Aufzählung nichts.</summary>
    procedure AddEnumValues(APos: Integer);
    /// <summary>Liest eine Typdeklaration ab dem Namen.</summary>
    procedure ReadType;
    /// <summary>Liest eine Konstante ab dem Namen.</summary>
    procedure ReadConst;
    /// <summary>Liest Variablen ab dem ersten Namen.</summary>
    procedure ReadVars;
    /// <summary>Text von AStart bis vor AStop in einer Zeile.</summary>
    function TextOf(AStart, AStop: Integer): string;
    /// <summary>Liest eine Routine der Art AKind (bzw. Eigenschaft) ab ihrem Schlüsselwort.</summary>
    procedure ReadRoutine(AKind: TIndexSymbolKind);
    /// <summary>Liest den Helfer mit Namen an ANamePos, dessen Definition (class bzw. record) an Pos beginnt.</summary>
    procedure ReadHelper(ANamePos: Integer);
    /// <summary>Zieltyp ab for; '' ohne for.</summary>
    function TakeTarget: string;
    /// <summary>Wechselt bei private, public … nach AVisible; False ohne Sichtbarkeit.</summary>
    function TakeVisibility(var AVisible: Boolean): Boolean;
    /// <summary>Liest die Mitglieder eines Helfers bis vor AStop.</summary>
    procedure ReadMembers(AStop: Integer);
    /// <summary>Liest ein Mitglied, einen Abschnitt oder eine Direktive.</summary>
    procedure ReadMember;
    /// <summary>Wechselt den Abschnitt bei einem Abschnitts-Schlüsselwort; False ohne.</summary>
    function TakeSection: Boolean;
    /// <summary>Liest eine Anweisung im aktuellen Abschnitt.</summary>
    procedure ReadStatement;
    /// <summary>Durchläuft alle Token hinter interface.</summary>
    procedure Run;
  end;

const
  cEndOfText: TPascalToken = (Kind: TPascalTokenKind.Symbol; Text: ''; Offset: 0);

/// <summary>Ist ADirective der Anfang, ein weiterer Zweig oder das Ende einer bedingten Übersetzung?</summary>
function ConditionalStep(const ADirective: string): Integer;
begin
  if (ADirective = 'IF') or (ADirective = 'IFDEF') or (ADirective = 'IFNDEF') or (ADirective = 'IFOPT') then
  begin
    Result := 1;
  end
  else if (ADirective = 'ELSE') or (ADirective = 'ELSEIF') then
  begin
    Result := 0;
  end
  else if (ADirective = 'ENDIF') or (ADirective = 'IFEND') then
  begin
    Result := -1;
  end
  else
  begin
    Result := 2;
  end;
end;

/// <summary>Neuer Stand von {$SCOPEDENUMS} nach der Direktive AText; AScoped ohne Änderung.</summary>
function ScopedAfter(const AText: string; AScoped: Boolean): Boolean;
begin
  Result := AScoped;
  if TPascalLexer.DirectiveName(AText) = 'SCOPEDENUMS' then
  begin
    Result := Pos('ON', UpperCase(AText)) > 0;
  end;
end;

{ TNameBranches }

procedure TNameBranches.Prepare(const AText: string; const ASource: TPascalSource);
var
  mResult: TPreprocessorResult;
  mIssue: TPreprocessorIssue;
begin
  if (Length(ASource.Defines) = 0) or not TPascalPreprocessor.HasConditionals(AText) then
  begin
    Exit;
  end;
  mResult := TPascalPreprocessor.Process(AText, TPascalPreprocessor.SourceOptions(ASource));
  for mIssue in mResult.Issues do
  begin
    // Die fehlende Datei könnte die Symbole setzen, nach denen die Zweige fragen.
    if mIssue.Kind = TPreprocessorIssueKind.IncludeMissing then
    begin
      Exit;
    end;
  end;
  Inactive := TPascalPreprocessor.MainInactive(mResult);
end;

function TNameBranches.Possible(const AStart: TTextPosition): Boolean;
begin
  // Ein Bereich, der an AStart endet, gehört noch dazu: Dort beginnt sein letzter, leerer Zweig.
  while (NextInactive < Length(Inactive)) and
    (TTextPosition.Compare(Inactive[NextInactive].EndPos, AStart) < 0) do
  begin
    Inc(NextInactive);
  end;
  Result := (NextInactive >= Length(Inactive)) or
    (TTextPosition.Compare(AStart, Inactive[NextInactive].StartPos) < 0);
end;

procedure TNameBranches.Open(const AStart: TTextPosition);
begin
  Inc(Level);
  if SkipFrom > 0 then
  begin
    Exit;
  end;
  if Level >= Length(Taken) then
  begin
    SetLength(Taken, Level * 2 + 2);
  end;
  Taken[Level] := Possible(AStart);
  if not Taken[Level] then
  begin
    SkipFrom := Level;
  end;
end;

procedure TNameBranches.Switch(const AStart: TTextPosition);
begin
  if (Level = 0) or ((SkipFrom > 0) and (SkipFrom < Level)) then
  begin
    Exit;
  end;
  SkipFrom := Level;
  if not Taken[Level] and Possible(AStart) then
  begin
    Taken[Level] := True;
    SkipFrom := 0;
  end;
end;

procedure TNameBranches.Close;
begin
  if Level = 0 then
  begin
    Exit;
  end;
  if SkipFrom = Level then
  begin
    SkipFrom := 0;
  end;
  Dec(Level);
end;

{ TNameTokens }

procedure TNameTokens.TakeDirective(const AToken: TPascalToken);
begin
  case ConditionalStep(TPascalLexer.DirectiveName(AToken.Text)) of
    1:
      Branches.Open(AToken.EndPos);
    0:
      Branches.Switch(AToken.EndPos);
    -1:
      Branches.Close;
  else
    if Branches.SkipFrom = 0 then
    begin
      IsScoped := ScopedAfter(AToken.Text, IsScoped);
    end;
  end;
end;

procedure TNameTokens.Load(const AText: string; const ATokens: TArray<TPascalToken>; const ASource: TPascalSource);
var
  mToken: TPascalToken;
  mList: TList<TPascalToken>;
  mScoped: TList<Boolean>;
begin
  Branches := Default(TNameBranches);
  Branches.Prepare(AText, ASource);
  IsScoped := False;
  mList := TList<TPascalToken>.Create;
  mScoped := TList<Boolean>.Create;
  try
    for mToken in ATokens do
    begin
      if mToken.Kind = TPascalTokenKind.Directive then
      begin
        TakeDirective(mToken);
      end
      else if (mToken.Kind <> TPascalTokenKind.Comment) and (Branches.SkipFrom = 0) then
      begin
        mList.Add(mToken);
        mScoped.Add(IsScoped);
      end;
    end;
    Items := mList.ToArray;
    Scoped := mScoped.ToArray;
  finally
    mScoped.Free;
    mList.Free;
  end;
end;

{ TNameScanner }

function TNameScanner.At(APos: Integer): TPascalToken;
begin
  if (APos >= 0) and (APos < Length(Tokens.Items)) then
  begin
    Result := Tokens.Items[APos];
  end
  else
  begin
    Result := cEndOfText;
  end;
end;

function TNameScanner.IsWord(APos: Integer; const AWord: string): Boolean;
var
  mToken: TPascalToken;
begin
  mToken := At(APos);
  Result := (mToken.Kind in [TPascalTokenKind.Keyword, TPascalTokenKind.Identifier]) and
    SameText(mToken.Text, AWord);
end;

function TNameScanner.IsSymbol(APos: Integer; const ASymbol: string): Boolean;
begin
  Result := At(APos).IsSymbol(ASymbol);
end;

function TNameScanner.IsName(APos: Integer): Boolean;
begin
  Result := At(APos).Kind = TPascalTokenKind.Identifier;
end;

procedure TNameScanner.Add(APos: Integer; AKind: TIndexSymbolKind; const ASignature: string);
var
  mName: TLibraryName;
  mKey: string;
begin
  mName.Name := TPascalLexer.PlainName(At(APos).Text);
  mKey := UpperCase(mName.Name) + '|' + IntToStr(Ord(AKind));
  if Muted or Seen.ContainsKey(mKey) then
  begin
    Exit;
  end;
  Seen.Add(mKey, True);
  mName.Kind := AKind;
  mName.Line := At(APos).StartPos.Line;
  mName.Signature := ASignature;
  Names.Add(mName);
end;

function TNameScanner.AfterBrackets(APos: Integer; const AOpen, AClose: string): Integer;
var
  mDepth: Integer;
begin
  mDepth := 0;
  Result := APos;
  while Result < Length(Tokens.Items) do
  begin
    if IsSymbol(Result, AOpen) then
    begin
      Inc(mDepth);
    end
    else if IsSymbol(Result, AClose) or ((AClose = '>') and IsSymbol(Result, '>=')) then
    begin
      Dec(mDepth);
    end;
    Inc(Result);
    if mDepth <= 0 then
    begin
      Exit;
    end;
  end;
end;

function TNameScanner.OpensBody(APos: Integer): Boolean;
var
  mPos: Integer;
begin
  if IsWord(APos, 'record') then
  begin
    Exit(True);
  end;
  mPos := APos + 1;
  if IsWord(mPos, 'of') then
  begin
    Exit(False);
  end;
  while IsWord(mPos, 'abstract') or IsWord(mPos, 'sealed') do
  begin
    Inc(mPos);
  end;
  if IsSymbol(mPos, '(') then
  begin
    mPos := AfterBrackets(mPos, '(', ')');
  end;
  Result := not IsSymbol(mPos, ';');
end;

function TNameScanner.StartsRecord(APos: Integer): Boolean;
begin
  Result := At(APos).IsKeyword('record') and not (IsSymbol(APos + 1, '>') or IsSymbol(APos + 1, ',') or
    IsSymbol(APos + 1, ';'));
end;

function TNameScanner.StartsHelper(APos: Integer): Boolean;
begin
  Result := (IsWord(APos, 'class') or IsWord(APos, 'record')) and IsWord(APos + 1, 'helper') and
    (IsWord(APos + 2, 'for') or IsSymbol(APos + 2, '('));
end;

function TNameScanner.AfterBody(APos: Integer): Integer;
var
  mDepth: Integer;
  mToken: TPascalToken;
begin
  mDepth := 1;
  Result := APos;
  while (Result < Length(Tokens.Items)) and (mDepth > 0) and not IsWord(Result, 'implementation') do
  begin
    mToken := At(Result);
    if mToken.IsKeyword('end') then
    begin
      Dec(mDepth);
    end
    else if StartsRecord(Result) or
      ((mToken.IsKeyword('class') or mToken.IsKeyword('object') or mToken.IsKeyword('interface') or
      mToken.IsKeyword('dispinterface')) and IsSymbol(Result - 1, '=') and OpensBody(Result)) then
    begin
      Inc(mDepth);
    end;
    Inc(Result);
  end;
end;

function TNameScanner.AfterStatement(APos: Integer): Integer;
begin
  Result := APos;
  while (Result < Length(Tokens.Items)) and not IsSymbol(Result, ';') do
  begin
    if IsSymbol(Result, '(') then
    begin
      Result := AfterBrackets(Result, '(', ')');
    end
    else if IsSymbol(Result, '[') then
    begin
      Result := AfterBrackets(Result, '[', ']');
    end
    else if StartsRecord(Result) then
    begin
      Result := AfterBody(Result + 1);
    end
    else if At(Result).IsKeyword('implementation') then
    begin
      Exit;
    end
    else
    begin
      Inc(Result);
    end;
  end;
  Inc(Result);
end;

function TNameScanner.TypeKindAt(APos: Integer): TIndexSymbolKind;
begin
  if IsSymbol(APos, '(') then
  begin
    Result := TIndexSymbolKind.EnumType;
  end
  else if StartsHelper(APos) then
  begin
    Result := TIndexSymbolKind.HelperType;
  end
  else if IsWord(APos, 'class') and not IsWord(APos + 1, 'of') then
  begin
    Result := TIndexSymbolKind.ClassType;
  end
  else if IsWord(APos, 'record') then
  begin
    Result := TIndexSymbolKind.RecordType;
  end
  else if IsWord(APos, 'interface') or IsWord(APos, 'dispinterface') then
  begin
    Result := TIndexSymbolKind.InterfaceType;
  end
  else if IsWord(APos, 'object') then
  begin
    Result := TIndexSymbolKind.ObjectType;
  end
  else
  begin
    Result := TIndexSymbolKind.TypeAlias;
  end;
end;

function TNameScanner.AfterElementPrefix(APos: Integer): Integer;
begin
  Result := APos;
  while IsWord(Result, 'set') or IsWord(Result, 'array') or IsWord(Result, 'packed') do
  begin
    Inc(Result);
    if IsSymbol(Result, '[') then
    begin
      Result := AfterBrackets(Result, '[', ']');
    end;
    if IsWord(Result, 'of') then
    begin
      Inc(Result);
    end;
  end;
end;

procedure TNameScanner.AddEnumValues(APos: Integer);
var
  mPos, mStop, mDepth: Integer;
begin
  mPos := AfterElementPrefix(APos);
  if not IsSymbol(mPos, '(') or Tokens.Scoped[mPos] then
  begin
    Exit;
  end;
  mStop := AfterBrackets(mPos, '(', ')');
  mDepth := 0;
  while mPos < mStop do
  begin
    if IsSymbol(mPos, '(') or IsSymbol(mPos, '[') then
    begin
      Inc(mDepth);
    end
    else if IsSymbol(mPos, ')') or IsSymbol(mPos, ']') then
    begin
      Dec(mDepth);
    end;
    // Tiefer stehen Namen aus Wertausdrücken: eB = Max(cY, cZ).
    if (mDepth = 1) and (IsSymbol(mPos, '(') or IsSymbol(mPos, ',')) and IsName(mPos + 1) then
    begin
      Add(mPos + 1, TIndexSymbolKind.EnumMember);
    end;
    Inc(mPos);
  end;
end;

procedure TNameScanner.ReadType;
var
  mNamePos: Integer;
  mKind: TIndexSymbolKind;
begin
  mNamePos := Pos;
  Inc(Pos);
  if IsSymbol(Pos, '<') then
  begin
    Pos := AfterBrackets(Pos, '<', '>');
  end;
  if IsSymbol(Pos, '=') then
  begin
    Inc(Pos);
  end
  else if not IsSymbol(Pos - 1, '>=') then
  begin
    Pos := AfterStatement(Pos);
    Exit;
  end;
  while IsWord(Pos, 'type') or IsWord(Pos, 'packed') do
  begin
    Inc(Pos);
  end;
  mKind := TypeKindAt(Pos);
  Add(mNamePos, mKind);
  if mKind = TIndexSymbolKind.HelperType then
  begin
    ReadHelper(mNamePos);
  end
  else if mKind in [TIndexSymbolKind.EnumType, TIndexSymbolKind.TypeAlias] then
  begin
    AddEnumValues(Pos);
  end
  else if (mKind in [TIndexSymbolKind.ClassType, TIndexSymbolKind.RecordType, TIndexSymbolKind.InterfaceType,
    TIndexSymbolKind.ObjectType]) and OpensBody(Pos) then
  begin
    Pos := AfterBody(Pos + 1);
  end;
  Pos := AfterStatement(Pos);
end;

procedure TNameScanner.ReadConst;
begin
  if IsSymbol(Pos + 1, ':') or IsSymbol(Pos + 1, '=') then
  begin
    Add(Pos, TIndexSymbolKind.Constant);
  end;
  Pos := AfterStatement(Pos);
end;

procedure TNameScanner.ReadVars;
begin
  while IsName(Pos) and (IsSymbol(Pos + 1, ',') or IsSymbol(Pos + 1, ':')) do
  begin
    Add(Pos, TIndexSymbolKind.Variable);
    Inc(Pos, 2);
    if IsSymbol(Pos - 1, ':') then
    begin
      AddEnumValues(Pos);
      Break;
    end;
  end;
  Pos := AfterStatement(Pos);
end;

function TNameScanner.TextOf(AStart, AStop: Integer): string;
begin
  Result := Copy(Text, At(AStart).Offset + 1, At(AStop - 1).Offset + Length(At(AStop - 1).Text) - At(AStart).Offset);
  Result := String.Join(' ', Result.Split([' ', #9, #13, #10], TStringSplitOptions.ExcludeEmpty));
end;

procedure TNameScanner.ReadRoutine(AKind: TIndexSymbolKind);
var
  mStart, mStop: Integer;
begin
  mStart := Pos;
  mStop := AfterStatement(Pos + 1);
  if IsName(mStart + 1) then
  begin
    if IsWord(mStart - 1, 'class') then
    begin
      Add(mStart + 1, AKind, TextOf(mStart - 1, mStop));
    end
    else
    begin
      Add(mStart + 1, AKind, TextOf(mStart, mStop));
    end;
  end;
  Pos := mStop;
  Section := TNameSection.Routines;
end;

procedure TNameScanner.ReadHelper(ANamePos: Integer);
var
  mInner: TNameScanner;
  mHelper: TLibraryHelper;
  mStop: Integer;
begin
  mStop := AfterBody(Pos + 1);
  if not Muted then
  begin
    // Eigener Durchlauf über dieselben Token: Die Mitglieder zählen nicht zu den Namen der Unit.
    mInner := Self;
    mInner.Names := TList<TLibraryName>.Create;
    mInner.Seen := TDictionary<string, Boolean>.Create;
    try
      Inc(mInner.Pos, 2);
      if mInner.IsSymbol(mInner.Pos, '(') then
      begin
        mInner.Pos := mInner.AfterBrackets(mInner.Pos, '(', ')');
      end;
      mHelper.Name := TPascalLexer.PlainName(At(ANamePos).Text);
      mHelper.Target := mInner.TakeTarget;
      mInner.ReadMembers(mStop - 1);
      mHelper.Members := mInner.Names.ToArray;
      Helpers.Add(mHelper);
    finally
      mInner.Seen.Free;
      mInner.Names.Free;
    end;
  end;
  Pos := mStop;
end;

function TNameScanner.TakeTarget: string;
begin
  Result := '';
  if not IsWord(Pos, 'for') then
  begin
    Exit;
  end;
  Result := TPascalLexer.PlainName(At(Pos + 1).Text);
  Inc(Pos, 2);
  while IsSymbol(Pos, '.') do
  begin
    Result := Result + '.' + TPascalLexer.PlainName(At(Pos + 1).Text);
    Inc(Pos, 2);
  end;
  if IsSymbol(Pos, '<') then
  begin
    Pos := AfterBrackets(Pos, '<', '>');
  end;
end;

function TNameScanner.TakeVisibility(var AVisible: Boolean): Boolean;
begin
  Result := True;
  if IsWord(Pos, 'public') or IsWord(Pos, 'published') then
  begin
    AVisible := True;
  end
  else if IsWord(Pos, 'private') or IsWord(Pos, 'protected') then
  begin
    AVisible := False;
  end
  else
  begin
    // Das Wort hinter strict bestimmt die Sichtbarkeit.
    Result := IsWord(Pos, 'strict');
  end;
  if Result then
  begin
    Inc(Pos);
    Section := TNameSection.None;
  end;
end;

procedure TNameScanner.ReadMembers(AStop: Integer);
var
  mVisible: Boolean;
begin
  mVisible := True;
  Section := TNameSection.None;
  while Pos < AStop do
  begin
    if not TakeVisibility(mVisible) and not TakeSection then
    begin
      Muted := not mVisible;
      ReadMember;
    end;
  end;
end;

procedure TNameScanner.ReadMember;
begin
  if IsWord(Pos, 'class') then
  begin
    Inc(Pos);
  end
  else if IsWord(Pos, 'procedure') or IsWord(Pos, 'function') then
  begin
    ReadRoutine(TIndexSymbolKind.Method);
  end
  else if IsWord(Pos, 'constructor') then
  begin
    ReadRoutine(TIndexSymbolKind.Constructor_);
  end
  else if IsWord(Pos, 'property') then
  begin
    ReadRoutine(TIndexSymbolKind.Property_);
  end
  else
  begin
    // Innere Typen und class var bietet die Vervollständigung zum Zieltyp nicht an.
    Muted := Muted or (Section <> TNameSection.Consts);
    ReadStatement;
  end;
end;

function TNameScanner.TakeSection: Boolean;
begin
  Result := True;
  if IsWord(Pos, 'type') then
  begin
    Section := TNameSection.Types;
  end
  else if IsWord(Pos, 'const') or IsWord(Pos, 'resourcestring') then
  begin
    Section := TNameSection.Consts;
  end
  else if IsWord(Pos, 'var') or IsWord(Pos, 'threadvar') then
  begin
    Section := TNameSection.Vars;
  end
  else
  begin
    Exit(False);
  end;
  Inc(Pos);
end;

procedure TNameScanner.ReadStatement;
begin
  if IsSymbol(Pos, '[') then
  begin
    // Attribute vor einer Deklaration.
    Pos := AfterBrackets(Pos, '[', ']');
  end
  else if IsWord(Pos, 'procedure') or IsWord(Pos, 'function') then
  begin
    ReadRoutine(TIndexSymbolKind.Routine);
  end
  else if IsName(Pos) and (Section = TNameSection.Types) then
  begin
    ReadType;
  end
  else if IsName(Pos) and (Section = TNameSection.Consts) then
  begin
    ReadConst;
  end
  else if IsName(Pos) and (Section = TNameSection.Vars) then
  begin
    ReadVars;
  end
  else
  begin
    Pos := AfterStatement(Pos);
  end;
end;

procedure TNameScanner.Run;
begin
  Pos := 0;
  while (Pos < Length(Tokens.Items)) and not At(Pos).IsKeyword('interface') do
  begin
    Inc(Pos);
  end;
  Inc(Pos);
  Section := TNameSection.None;
  while (Pos < Length(Tokens.Items)) and not At(Pos).IsKeyword('implementation') do
  begin
    if IsWord(Pos, 'uses') then
    begin
      Section := TNameSection.None;
      Pos := AfterStatement(Pos);
    end
    else if not TakeSection then
    begin
      ReadStatement;
    end;
  end;
end;

{ TLibraryNameScan }

/// <summary>Stelle des Zeilenumbruchs vor der ersten Zeile ab AFrom, die mit implementation beginnt; 0 ohne. ALower ist
/// der Text in Kleinschreibung.</summary>
function LineBeforeImplementation(const ALower: string; AFrom: Integer): Integer;
const
  cBreakAndWord = #10'implementation';
var
  mNext: Integer;
begin
  Result := Pos(cBreakAndWord, ALower, AFrom);
  while Result > 0 do
  begin
    mNext := Result + Length(cBreakAndWord);
    if (mNext > Length(ALower)) or not CharInSet(ALower[mNext], ['a'..'z', '0'..'9', '_']) then
    begin
      Exit;
    end;
    Result := Pos(cBreakAndWord, ALower, Result + 1);
  end;
end;

/// <summary>Endet ATokens mitten in einem Kommentar oder mehrzeiligen String?</summary>
function EndsInsideToken(const ATokens: TArray<TPascalToken>): Boolean;
begin
  Result := (Length(ATokens) > 0) and not ATokens[High(ATokens)].Terminated;
end;

/// <summary>Token von AText bis vor den implementation-Teil; APart ist der Text dazu. Steht implementation nicht vorn in
/// einer Zeile, ganz.</summary>
function InterfaceTokens(const AText: string; out APart: string): TArray<TPascalToken>;
var
  mLower: string;
  mStop: Integer;
begin
  mLower := LowerCase(AText);
  mStop := LineBeforeImplementation(mLower, 1);
  while mStop > 0 do
  begin
    APart := Copy(AText, 1, mStop);
    Result := TPascalLexer.Tokenize(APart);
    // Bliebe ein Kommentar offen, gehört die Zeile zu ihm: Der Kopfkommentar beginnt eine Zeile mit dem Wort.
    if not EndsInsideToken(Result) then
    begin
      Exit;
    end;
    mStop := LineBeforeImplementation(mLower, mStop + 1);
  end;
  APart := AText;
  Result := TPascalLexer.Tokenize(AText);
end;

class function TLibraryNameScan.Scan(const AText: string; const ASource: TPascalSource): TLibraryNameUnit;
var
  mScanner: TNameScanner;
  mTokens: TArray<TPascalToken>;
begin
  Result := Default(TLibraryNameUnit);
  mScanner := Default(TNameScanner);
  mTokens := InterfaceTokens(AText, mScanner.Text);
  mScanner.Tokens.Load(mScanner.Text, mTokens, ASource);
  mScanner.Names := TList<TLibraryName>.Create;
  mScanner.Helpers := TList<TLibraryHelper>.Create;
  mScanner.Seen := TDictionary<string, Boolean>.Create;
  try
    mScanner.Run;
    Result.Names := mScanner.Names.ToArray;
    Result.Helpers := mScanner.Helpers.ToArray;
  finally
    mScanner.Seen.Free;
    mScanner.Helpers.Free;
    mScanner.Names.Free;
  end;
end;

end.
