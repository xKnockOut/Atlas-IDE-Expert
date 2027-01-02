/// <summary>Neutralisiert den Minimalfall (#2604): Kommentare, Zeichenketten und eigene Bezeichner über die Token
/// entfernen bzw. ersetzen.</summary>
/// <remarks>
/// Neutralisieren (#2604, Stufen Comments, Strings und Names): Der Minimalfall soll nichts verraten, was nicht zum
/// Fehlalarm gehört. Alle drei arbeiten über die Token der Unit, ändern also nie die Struktur:
///   - Kommentare fallen weg, ebenso {$REGION} und {$ENDREGION}: Ihr Text ist frei, der Compiler übergeht sie. Die
///     übrigen Compiler-Direktiven {$…} bleiben.
///   - Zeichenketten werden zu 'x' (auf Wunsch bleiben Formatketten mit %), auch die in Direktiven ({$MESSAGE},
///     {$DESCRIPTION}); der Text hinter {$ELSE} und {$ENDIF} fällt weg. Eine GUID wird zu einer neutralen gültigen,
///     'x' wäre dort ein neuer Fehler.
///   - Bezeichner, die weder die RTL, VCL oder eine Bibliothek kennt (Rückruf) noch Sprachwörter sind, werden
///     neutral: Typen TA, TB, Interfaces IA, Felder FA, Parameter AA, lokale Namen mA, Konstanten cA, sonst A, B, ...;
///     Unit-Namen U1, U2, ... Dasselbe Wort bekommt überall denselben neuen Namen, auch eine Unit, die in mehreren
///     uses-Zweigen oder als Qualifizierer im Code steht (Firma.Helfer.Tu).
///     Bezeichner in Direktiven ({$IF Declared(TKunde)}) heißen wie im Code. Bedingungssymbole und Dateinamen
///     ({$IFDEF KUNDE}, {$I}, {$R}, {$L}) ersetzt TMinimalCaseDirectives.
/// Ob die Regel danach noch anschlägt, prüft der Aufrufer (Namensregeln und forbidden-symbol hängen an den
/// Namen).</remarks>
unit Rules.Internals.MinimalCase.Neutralizer;

interface

uses
  Atlas.Common.Pascal.Contract,
  Rules.Internals.MinimalCase.Types;

type
  TMinimalCaseNeutralizer = class
  public
    /// <summary>AText ohne Kommentare und Bereiche ({$REGION}); die übrigen Direktiven bleiben.</summary>
    class function StripComments(const AText: string): string; static;
    /// <summary>AText mit 'x' statt jeder nicht leeren Zeichenkette, auch in Direktiven; mit AKeepFormats bleiben
    /// Ketten mit % im Code. Eine GUID wird zu {00000000-0000-0000-0000-000000000001} und so weiter, dieselbe überall
    /// zu derselben.</summary>
    class function ScrubStrings(const AText: string; AKeepFormats: Boolean): string; static;
    /// <summary>AText mit neutralen Namen für alle Bezeichner und Unit-Namen, die AIsLibrary nicht als Bibliothek
    /// kennt (nil = nur die Sprachwörter und System-Namen der Unit bleiben); Bedingungssymbole und Dateinamen in
    /// Direktiven bleiben.</summary>
    class function RenameNames(const AText: string; const AIsLibrary: TMinimalCaseIsLibraryName): string; static;
    /// <summary>Ist die Direktive AText ein Bereich ({$REGION}, {$ENDREGION})? StripComments entfernt sie.</summary>
    class function IsRegion(const AText: string): Boolean; static;
    /// <summary>Die Direktive AText, wie ScrubStrings sie hinterlässt: 'x' statt freier Texte, nichts hinter {$ELSE}
    /// und {$ENDIF}. Dateinamen ({$I}, {$R}, {$L}), Schalter und Bedingungen bleiben.</summary>
    class function ScrubDirective(const AText: string): string; static;
    /// <summary>Index des letzten Tokens des Unit-Namens (Name.Name.Name), der bei AIndex beginnt; RenameNames macht
    /// daraus einen Namen.</summary>
    class function UnitNameEnd(const ATokens: TArray<TPascalToken>; AIndex: Integer): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.DirectiveNames,
  Rules.Internals.MinimalCase.Directives;

type
  /// <summary>Ersetzung eines Bereichs im Text.</summary>
  TNeutralEdit = record
    StartOffset: Integer;
    EndOffset: Integer;
    Replacement: string;
  end;

const
  /// <summary>Wörter, die Delphi je nach Stelle als Bezeichner liest und die zur Sprache gehören.</summary>
  cContextual: array[0..42] of string = (
    'read', 'write', 'index', 'default', 'stored', 'nodefault', 'implements', 'strict', 'private', 'protected',
    'public', 'published', 'automated', 'helper', 'sealed', 'abstract', 'reference', 'on', 'at', 'name', 'operator',
    'out', 'contains', 'requires', 'package', 'forward', 'final', 'static', 'message', 'readonly', 'writeonly',
    'dispid', 'platform', 'deprecated', 'experimental', 'local', 'varargs', 'delayed', 'absolute', 'assembler',
    'result', 'self', 'exit');

  /// <summary>System-Namen, die jede Unit kennt, auch wenn der Aufrufer keinen Index hat.</summary>
  cSystemNames: array[0..37] of string = (
    'true', 'false', 'break', 'continue', 'integer', 'boolean', 'char', 'byte', 'word', 'cardinal', 'int64',
    'double', 'single', 'extended', 'currency', 'variant', 'pointer', 'tobject', 'create', 'destroy', 'free',
    'assigned', 'length', 'high', 'low', 'setlength', 'inc', 'dec', 'ord', 'chr', 'format', 'default', 'sizeof',
    'freeandnil', 'inherited', 'widestring', 'ansistring', 'unicodestring');

  /// <summary>Arten von {$MESSAGE}; dahinter steht der Text.</summary>
  cMessageKinds: array[0..3] of string = ('HINT', 'WARN', 'ERROR', 'FATAL');

  cEmptyString = '''''';
  cNeutralString = '''x''';
  /// <summary>Neutrale GUID als Literal; der Platzhalter ist ihre laufende Nummer.</summary>
  cNeutralGuid = '''{00000000-0000-0000-0000-%.12x}''';
  /// <summary>Aufbau eines GUID-Literals; 0 steht für eine Hexadezimalziffer.</summary>
  cGuidMask = '''{00000000-0000-0000-0000-000000000000}''';

function IsContextual(const AName: string): Boolean;
var
  mWord: string;
begin
  Result := TDirectiveNames.IsRoutineDirective(AName);
  if not Result then
  begin
    for mWord in cContextual do
    begin
      if SameText(mWord, AName) then
      begin
        Exit(True);
      end;
    end;
  end;
end;

function IsSystemName(const AName: string): Boolean;
var
  mWord: string;
begin
  Result := False;
  for mWord in cSystemNames do
  begin
    if SameText(mWord, AName) then
    begin
      Exit(True);
    end;
  end;
end;

function IsBlank(AChar: Char): Boolean;
begin
  Result := (AChar = ' ') or (AChar = #9);
end;

function IsLineEnd(AChar: Char): Boolean;
begin
  Result := (AChar = #13) or (AChar = #10) or (AChar = #0);
end;

/// <summary>Zeichen an Offset AOffset (ab 0); #0 außerhalb.</summary>
function CharAt(const AText: string; AOffset: Integer): Char;
begin
  Result := #0;
  if (AOffset >= 0) and (AOffset < Length(AText)) then
  begin
    Result := AText[AOffset + 1];
  end;
end;

function MakeEdit(AStartOffset, AEndOffset: Integer; const AReplacement: string): TNeutralEdit;
begin
  Result.StartOffset := AStartOffset;
  Result.EndOffset := AEndOffset;
  Result.Replacement := AReplacement;
end;

/// <summary>AText mit den Ersetzungen (aufsteigend nach Offset, ohne Überlappung).</summary>
function ApplyEdits(const AText: string; const AEdits: TList<TNeutralEdit>): string;
var
  mBuilder: TStringBuilder;
  mEdit: TNeutralEdit;
  mPosition: Integer;
begin
  mBuilder := TStringBuilder.Create;
  try
    mPosition := 0;
    for mEdit in AEdits do
    begin
      mBuilder.Append(Copy(AText, mPosition + 1, mEdit.StartOffset - mPosition));
      mBuilder.Append(mEdit.Replacement);
      mPosition := mEdit.EndOffset;
    end;
    mBuilder.Append(Copy(AText, mPosition + 1, MaxInt));
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

/// <summary>Bereich eines Kommentars samt der Leerzeichen davor, steht er am Zeilenende, und, steht er allein in der
/// Zeile, samt dem Zeilenende. Steht Code dahinter, bleibt ein Leerzeichen, wenn davor Code steht.</summary>
function CommentEdit(const AText: string; const AToken: TPascalToken): TNeutralEdit;
var
  mBoundary, mAfter, mEnd: Integer;
  mAtLineStart: Boolean;
begin
  mEnd := AToken.Offset + Length(AToken.Text);
  mBoundary := AToken.Offset;
  while (mBoundary > 0) and IsBlank(CharAt(AText, mBoundary - 1)) do
  begin
    Dec(mBoundary);
  end;
  mAtLineStart := (mBoundary = 0) or (CharAt(AText, mBoundary - 1) = #10);
  mAfter := mEnd;
  while IsBlank(CharAt(AText, mAfter)) do
  begin
    Inc(mAfter);
  end;
  if not IsLineEnd(CharAt(AText, mAfter)) then
  begin
    Result := MakeEdit(AToken.Offset, mAfter, '');
    if (not mAtLineStart) and (mBoundary = AToken.Offset) then
    begin
      Result.Replacement := ' ';
    end;
    Exit;
  end;
  Result := MakeEdit(mBoundary, mAfter, '');
  if mAtLineStart then
  begin
    if CharAt(AText, Result.EndOffset) = #13 then
    begin
      Inc(Result.EndOffset);
    end;
    if CharAt(AText, Result.EndOffset) = #10 then
    begin
      Inc(Result.EndOffset);
    end;
  end;
end;

/// <summary>Ist AText (mit Hochkommas) ein GUID-Literal in gültiger Form?</summary>
function IsGuid(const AText: string): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(AText) = Length(cGuidMask);
  if Result then
  begin
    for mIndex := 1 to Length(cGuidMask) do
    begin
      Result := Result and ((AText[mIndex] = cGuidMask[mIndex]) or
        ((cGuidMask[mIndex] = '0') and CharInSet(AText[mIndex], ['0'..'9', 'A'..'F', 'a'..'f'])));
    end;
  end;
end;

/// <summary>Ersatz für das Literal AText; AGuids merkt sich die schon ersetzten GUIDs (klein geschrieben): Zwei
/// verschiedene dürfen nicht dieselbe werden, das wäre ein neuer Fehler.</summary>
function NeutralLiteral(const AText: string; const AGuids: TDictionary<string, string>): string;
begin
  Result := cNeutralString;
  if IsGuid(AText) and not AGuids.TryGetValue(LowerCase(AText), Result) then
  begin
    Result := Format(cNeutralGuid, [AGuids.Count + 1]);
    AGuids.Add(LowerCase(AText), Result);
  end;
end;

/// <summary>Inhalt AInner von {$MESSAGE …} mit 'x' statt des Textes, auch wenn der ohne Hochkommas dasteht.</summary>
function ScrubMessage(const AInner: string): string;
var
  mTokens: TArray<TPascalToken>;
  mText: Integer;
begin
  Result := AInner;
  mTokens := TPascalLexer.Tokenize(AInner);
  mText := 1;
  if (mText < Length(mTokens)) and MatchText(mTokens[mText].Text, cMessageKinds) then
  begin
    Inc(mText);
  end;
  if (mText < Length(mTokens)) and (mTokens[mText].Text <> cEmptyString) then
  begin
    Result := Copy(AInner, 1, mTokens[mText].Offset) + cNeutralString;
  end;
end;

{ TMinimalCaseNeutralizer }

class function TMinimalCaseNeutralizer.IsRegion(const AText: string): Boolean;
begin
  Result := MatchText(TPascalLexer.DirectiveName(AText), ['REGION', 'ENDREGION']);
end;

class function TMinimalCaseNeutralizer.ScrubDirective(const AText: string): string;
var
  mName, mInner: string;
  mFirst, mLast: Integer;
begin
  Result := TMinimalCaseDirectives.WithoutRemark(AText);
  mName := TPascalLexer.DirectiveName(Result);
  if (mName = '') or TMinimalCaseDirectives.NamesFiles(Result) then
  begin
    Exit;
  end;
  mFirst := Pos('$', Result) + 1;
  mLast := Length(Result);
  while (mLast >= mFirst) and CharInSet(Result[mLast], ['}', ')', '*']) do
  begin
    Dec(mLast);
  end;
  mInner := Copy(Result, mFirst, mLast - mFirst + 1);
  if mName = 'MESSAGE' then
  begin
    mInner := ScrubMessage(mInner);
  end
  else
  begin
    mInner := ScrubStrings(mInner, False);
  end;
  Result := Copy(Result, 1, mFirst - 1) + mInner + Copy(Result, mLast + 1, MaxInt);
end;

class function TMinimalCaseNeutralizer.UnitNameEnd(const ATokens: TArray<TPascalToken>; AIndex: Integer): Integer;
begin
  Result := AIndex;
  while (Result + 2 < Length(ATokens)) and ATokens[Result + 1].IsSymbol('.') and
    (ATokens[Result + 2].Kind in [TPascalTokenKind.Identifier, TPascalTokenKind.Keyword]) do
  begin
    Inc(Result, 2);
  end;
end;

class function TMinimalCaseNeutralizer.StripComments(const AText: string): string;
var
  mEdits: TList<TNeutralEdit>;
  mToken: TPascalToken;
  mEdit: TNeutralEdit;
  mLastEnd: Integer;
begin
  mEdits := TList<TNeutralEdit>.Create;
  try
    mLastEnd := 0;
    for mToken in TPascalLexer.Tokenize(AText) do
    begin
      if (mToken.Kind <> TPascalTokenKind.Comment) and not IsRegion(mToken.Text) then
      begin
        Continue;
      end;
      mEdit := CommentEdit(AText, mToken);
      if mEdit.StartOffset < mLastEnd then
      begin
        mEdit.StartOffset := mLastEnd;
      end;
      mEdits.Add(mEdit);
      mLastEnd := mEdit.EndOffset;
    end;
    Result := ApplyEdits(AText, mEdits);
  finally
    mEdits.Free;
  end;
end;

class function TMinimalCaseNeutralizer.ScrubStrings(const AText: string; AKeepFormats: Boolean): string;
var
  mEdits: TList<TNeutralEdit>;
  mGuids: TDictionary<string, string>;
  mToken: TPascalToken;
begin
  mGuids := nil;
  mEdits := TList<TNeutralEdit>.Create;
  try
    mGuids := TDictionary<string, string>.Create;
    for mToken in TPascalLexer.Tokenize(AText) do
    begin
      if mToken.Kind = TPascalTokenKind.Directive then
      begin
        mEdits.Add(MakeEdit(mToken.Offset, mToken.Offset + Length(mToken.Text), ScrubDirective(mToken.Text)));
      end
      else if (mToken.Kind = TPascalTokenKind.StringLiteral) and (Length(mToken.Text) > Length(cEmptyString)) and
        not (AKeepFormats and (Pos('%', mToken.Text) > 0)) then
      begin
        mEdits.Add(MakeEdit(mToken.Offset, mToken.Offset + Length(mToken.Text),
          NeutralLiteral(mToken.Text, mGuids)));
      end;
    end;
    Result := ApplyEdits(AText, mEdits);
  finally
    mGuids.Free;
    mEdits.Free;
  end;
end;

type
  /// <summary>Ein Lauf des Umbenennens: Zuordnung alter zu neuen Namen und die Namen, die bleiben.</summary>
  TRenamer = class
  private
    FText: string;
    FTokens: TArray<TPascalToken>;
    FIsLibrary: TMinimalCaseIsLibraryName;
    FMap: TDictionary<string, string>;
    FKept: TDictionary<string, Boolean>;
    FCounters: TDictionary<string, Integer>;
    /// <summary>Neue Namen der Units: ganzer Name in Kleinbuchstaben -> U1, U2 …</summary>
    FUnits: TDictionary<string, string>;
    FUnitCounter: Integer;
    FEdits: TList<TNeutralEdit>;
    function Keeps(const AName: string): Boolean;
    function Prefix(const AName: string): string;
    function Fresh(const APrefix: string): string;
    function NewName(const AName: string): string;
    function DottedName(AFrom, ATo: Integer): string;
    procedure UnitNames(AIndex: Integer; out ANext: Integer);
    /// <summary>Vergibt vorab die Namen aller Units hinter unit und uses.</summary>
    procedure NoteUnits;
    /// <summary>Vergibt den neuen Namen der Unit AName, wenn sie keine Bibliothek ist und noch keinen hat.</summary>
    procedure NoteUnit(const AName: string);
    /// <summary>Ersetzt den mehrteiligen Unit-Namen, der am Token AIndex als Qualifizierer beginnt; ANext ist der
    /// Index dahinter.</summary>
    function UnitQualifier(AIndex: Integer; out ANext: Integer): Boolean;
    /// <summary>Merkt AName, wenn er bleibt.</summary>
    procedure NoteName(const AName: string);
    procedure NoteKept;
    /// <summary>Bezeichner aus dem Code in der Direktive ADirective.</summary>
    procedure DirectiveNames(const ADirective: TPascalToken);
  public
    constructor Create(const AText: string; const AIsLibrary: TMinimalCaseIsLibraryName);
    destructor Destroy; override;
    function Run: string;
  end;

{ TRenamer }

constructor TRenamer.Create(const AText: string; const AIsLibrary: TMinimalCaseIsLibraryName);
begin
  inherited Create;
  FText := AText;
  FTokens := TPascalLexer.Tokenize(AText);
  FIsLibrary := AIsLibrary;
  FMap := TDictionary<string, string>.Create;
  FKept := TDictionary<string, Boolean>.Create;
  FCounters := TDictionary<string, Integer>.Create;
  FUnits := TDictionary<string, string>.Create;
  FEdits := TList<TNeutralEdit>.Create;
end;

destructor TRenamer.Destroy;
begin
  FEdits.Free;
  FUnits.Free;
  FCounters.Free;
  FKept.Free;
  FMap.Free;
  inherited Destroy;
end;

function TRenamer.Keeps(const AName: string): Boolean;
begin
  Result := (AName = '') or (AName[1] = '&') or IsContextual(AName) or IsSystemName(AName) or
    (Assigned(FIsLibrary) and FIsLibrary(AName));
end;

/// <summary>Vorsilbe, die der Name behält: T, I, E, F, A, m oder c vor einem Großbuchstaben (TFoo, mIndex).</summary>
function TRenamer.Prefix(const AName: string): string;
begin
  Result := '';
  if (Length(AName) > 1) and CharInSet(AName[1], ['T', 'I', 'E', 'F', 'A', 'm', 'c']) and
    CharInSet(AName[2], ['A'..'Z']) then
  begin
    Result := AName[1];
  end;
end;

/// <summary>Nächster freier Name mit der Vorsilbe: A bis Z, danach A1, B1 ...</summary>
function TRenamer.Fresh(const APrefix: string): string;
var
  mCount: Integer;
begin
  repeat
    if not FCounters.TryGetValue(APrefix, mCount) then
    begin
      mCount := 0;
    end;
    Inc(mCount);
    FCounters.AddOrSetValue(APrefix, mCount);
    if mCount <= 26 then
    begin
      Result := APrefix + Chr(Ord('A') + mCount - 1);
    end
    else
    begin
      Result := APrefix + Chr(Ord('A') + (mCount - 27) mod 26) + IntToStr((mCount - 27) div 26 + 1);
    end;
  until not FKept.ContainsKey(LowerCase(Result)) and not Keeps(Result);
end;

function TRenamer.NewName(const AName: string): string;
begin
  if not FMap.TryGetValue(LowerCase(AName), Result) then
  begin
    Result := Fresh(Prefix(AName));
    FMap.Add(LowerCase(AName), Result);
  end;
end;

/// <summary>Merkt alle Namen, die bleiben, damit ein neuer Name keinen davon trifft.</summary>
procedure TRenamer.NoteKept;
var
  mToken: TPascalToken;
  mPart: TMinimalCaseDirectivePart;
begin
  for mToken in FTokens do
  begin
    if mToken.Kind = TPascalTokenKind.Identifier then
    begin
      NoteName(mToken.Text);
    end
    else if mToken.Kind = TPascalTokenKind.Directive then
    begin
      for mPart in TMinimalCaseDirectives.Parts(mToken.Text) do
      begin
        NoteName(mPart.Text);
      end;
    end;
  end;
end;

procedure TRenamer.NoteName(const AName: string);
begin
  if Keeps(AName) then
  begin
    FKept.AddOrSetValue(LowerCase(AName), True);
  end;
end;

procedure TRenamer.DirectiveNames(const ADirective: TPascalToken);
var
  mPart: TMinimalCaseDirectivePart;
begin
  for mPart in TMinimalCaseDirectives.Parts(ADirective.Text) do
  begin
    if (mPart.Kind = TMinimalCaseDirectivePartKind.Identifier) and not Keeps(mPart.Text) then
    begin
      FEdits.Add(MakeEdit(ADirective.Offset + mPart.Offset, ADirective.Offset + mPart.Offset + Length(mPart.Text),
        NewName(mPart.Text)));
    end;
  end;
end;

function TRenamer.DottedName(AFrom, ATo: Integer): string;
begin
  Result := Copy(FText, FTokens[AFrom].Offset + 1,
    FTokens[ATo].Offset + Length(FTokens[ATo].Text) - FTokens[AFrom].Offset);
end;

procedure TRenamer.NoteUnits;
var
  mIndex, mLast: Integer;
  mInList: Boolean;
begin
  mInList := False;
  mIndex := 0;
  while mIndex < Length(FTokens) do
  begin
    if FTokens[mIndex].IsKeyword('unit') or FTokens[mIndex].IsKeyword('uses') then
    begin
      mInList := True;
    end
    else if FTokens[mIndex].IsSymbol(';') then
    begin
      mInList := False;
    end
    else if mInList and (FTokens[mIndex].Kind = TPascalTokenKind.Identifier) then
    begin
      mLast := TMinimalCaseNeutralizer.UnitNameEnd(FTokens, mIndex);
      NoteUnit(DottedName(mIndex, mLast));
      mIndex := mLast;
    end;
    Inc(mIndex);
  end;
end;

procedure TRenamer.NoteUnit(const AName: string);
var
  mNew: string;
begin
  if (Assigned(FIsLibrary) and FIsLibrary(AName)) or FUnits.ContainsKey(LowerCase(AName)) then
  begin
    Exit;
  end;
  repeat
    Inc(FUnitCounter);
    mNew := 'U' + IntToStr(FUnitCounter);
  until not FKept.ContainsKey(LowerCase(mNew)) and not Keeps(mNew);
  FUnits.Add(LowerCase(AName), mNew);
  // Kein Bezeichner darf so heißen wie die Unit.
  FKept.AddOrSetValue(LowerCase(mNew), True);
  if (Pos('.', AName) = 0) and not Keeps(AName) then
  begin
    FMap.Add(LowerCase(AName), mNew);
  end;
end;

function TRenamer.UnitQualifier(AIndex: Integer; out ANext: Integer): Boolean;
var
  mLast: Integer;
  mNew: string;
begin
  ANext := AIndex;
  Result := False;
  if (AIndex > 0) and FTokens[AIndex - 1].IsSymbol('.') then
  begin
    Exit;
  end;
  // Der längste passende Name gewinnt; dahinter steht noch mindestens ein Glied.
  mLast := TMinimalCaseNeutralizer.UnitNameEnd(FTokens, AIndex) - 2;
  while not Result and (mLast > AIndex) do
  begin
    Result := FUnits.TryGetValue(LowerCase(DottedName(AIndex, mLast)), mNew);
    if Result then
    begin
      FEdits.Add(MakeEdit(FTokens[AIndex].Offset, FTokens[mLast].Offset + Length(FTokens[mLast].Text), mNew));
      ANext := mLast + 1;
    end;
    Dec(mLast, 2);
  end;
end;

/// <summary>Unit-Namen hinter "unit" oder "uses" (und den Kommas der Liste) ab AIndex; ANext ist der Index hinter
/// dem Semikolon.</summary>
procedure TRenamer.UnitNames(AIndex: Integer; out ANext: Integer);
var
  mLast: Integer;
  mNew: string;
begin
  ANext := AIndex + 1;
  while (ANext < Length(FTokens)) and not FTokens[ANext].IsSymbol(';') do
  begin
    if FTokens[ANext].Kind = TPascalTokenKind.Identifier then
    begin
      mLast := TMinimalCaseNeutralizer.UnitNameEnd(FTokens, ANext);
      if FUnits.TryGetValue(LowerCase(DottedName(ANext, mLast)), mNew) then
      begin
        FEdits.Add(MakeEdit(FTokens[ANext].Offset, FTokens[mLast].Offset + Length(FTokens[mLast].Text), mNew));
      end;
      ANext := mLast;
    end
    else if FTokens[ANext].Kind = TPascalTokenKind.Directive then
    begin
      DirectiveNames(FTokens[ANext]);
    end;
    Inc(ANext);
  end;
end;

function TRenamer.Run: string;
var
  mIndex, mNext: Integer;
  mToken: TPascalToken;
begin
  NoteKept;
  NoteUnits;
  mIndex := 0;
  while mIndex < Length(FTokens) do
  begin
    mToken := FTokens[mIndex];
    if mToken.IsKeyword('unit') or mToken.IsKeyword('uses') then
    begin
      UnitNames(mIndex, mNext);
      mIndex := mNext;
    end
    else if (mToken.Kind = TPascalTokenKind.Identifier) and UnitQualifier(mIndex, mNext) then
    begin
      mIndex := mNext;
    end
    else
    begin
      if (mToken.Kind = TPascalTokenKind.Identifier) and not Keeps(mToken.Text) then
      begin
        FEdits.Add(MakeEdit(mToken.Offset, mToken.Offset + Length(mToken.Text), NewName(mToken.Text)));
      end
      else if mToken.Kind = TPascalTokenKind.Directive then
      begin
        DirectiveNames(mToken);
      end;
      Inc(mIndex);
    end;
  end;
  Result := ApplyEdits(FText, FEdits);
end;

class function TMinimalCaseNeutralizer.RenameNames(const AText: string;
  const AIsLibrary: TMinimalCaseIsLibraryName): string;
var
  mRenamer: TRenamer;
begin
  mRenamer := TRenamer.Create(AText, AIsLibrary);
  try
    Result := mRenamer.Run;
  finally
    mRenamer.Free;
  end;
end;

end.
