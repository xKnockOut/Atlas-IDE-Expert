/// <summary>Neutralisiert den Minimalfall (#2604): Kommentare, Zeichenketten und eigene Bezeichner über die Token
/// entfernen bzw. ersetzen.</summary>
/// <remarks>
/// Neutralisieren (#2604, Stufen Comments, Strings und Names): Der Minimalfall soll nichts verraten, was nicht zum
/// Fehlalarm gehört. Alle drei arbeiten über die Token der Unit, ändern also nie die Struktur:
///   - Kommentare fallen weg (Compiler-Direktiven {$…} bleiben).
///   - Zeichenketten werden zu 'x' (auf Wunsch bleiben Formatketten mit %).
///   - Bezeichner, die weder die RTL, VCL oder eine Bibliothek kennt (Rückruf) noch Sprachwörter sind, werden
///     neutral: Typen TA, TB, Interfaces IA, Felder FA, Parameter AA, lokale Namen mA, Konstanten cA, sonst A, B, ...;
///     Unit-Namen U1, U2, ... Dasselbe Wort bekommt überall denselben neuen Namen.
/// Ob die Regel danach noch anschlägt, prüft der Aufrufer (Namensregeln und forbidden-symbol hängen an den
/// Namen).</remarks>
unit Atlas.Common.Findings.MinimalCase.Neutralizer;

interface

uses
  Atlas.Common.Findings.MinimalCase.Contract;

type
  TMinimalCaseNeutralizer = class
  public
    /// <summary>AText ohne Kommentare; Direktiven bleiben.</summary>
    class function StripComments(const AText: string): string; static;
    /// <summary>AText mit 'x' statt jeder nicht leeren Zeichenkette; mit AKeepFormats bleiben Ketten mit %.
    /// </summary>
    class function ScrubStrings(const AText: string; AKeepFormats: Boolean): string; static;
    /// <summary>AText mit neutralen Namen für alle Bezeichner und Unit-Namen, die AIsLibrary nicht als Bibliothek
    /// kennt (nil = nur die Sprachwörter und System-Namen der Unit bleiben).</summary>
    class function RenameNames(const AText: string; const AIsLibrary: TMinimalCaseIsLibraryName): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.DirectiveNames;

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

{ TMinimalCaseNeutralizer }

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
      if mToken.Kind <> TPascalTokenKind.Comment then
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
  mToken: TPascalToken;
begin
  mEdits := TList<TNeutralEdit>.Create;
  try
    for mToken in TPascalLexer.Tokenize(AText) do
    begin
      if (mToken.Kind = TPascalTokenKind.StringLiteral) and (Length(mToken.Text) > 2) and
        not (AKeepFormats and (Pos('%', mToken.Text) > 0)) then
      begin
        mEdits.Add(MakeEdit(mToken.Offset, mToken.Offset + Length(mToken.Text), '''x'''));
      end;
    end;
    Result := ApplyEdits(AText, mEdits);
  finally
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
    FUnitCounter: Integer;
    FEdits: TList<TNeutralEdit>;
    function Keeps(const AName: string): Boolean;
    function Prefix(const AName: string): string;
    function Fresh(const APrefix: string): string;
    function NewName(const AName: string): string;
    function DottedEnd(AIndex: Integer): Integer;
    function DottedName(AFrom, ATo: Integer): string;
    procedure UnitNames(AIndex: Integer; out ANext: Integer);
    procedure NoteKept;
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
  FEdits := TList<TNeutralEdit>.Create;
end;

destructor TRenamer.Destroy;
begin
  FEdits.Free;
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
begin
  for mToken in FTokens do
  begin
    if (mToken.Kind = TPascalTokenKind.Identifier) and Keeps(mToken.Text) then
    begin
      FKept.AddOrSetValue(LowerCase(mToken.Text), True);
    end;
  end;
end;

/// <summary>Index des letzten Tokens des Unit-Namens (Name.Name.Name), der bei AIndex beginnt.</summary>
function TRenamer.DottedEnd(AIndex: Integer): Integer;
begin
  Result := AIndex;
  while (Result + 2 < Length(FTokens)) and FTokens[Result + 1].IsSymbol('.') and
    (FTokens[Result + 2].Kind in [TPascalTokenKind.Identifier, TPascalTokenKind.Keyword]) do
  begin
    Inc(Result, 2);
  end;
end;

function TRenamer.DottedName(AFrom, ATo: Integer): string;
begin
  Result := Copy(FText, FTokens[AFrom].Offset + 1,
    FTokens[ATo].Offset + Length(FTokens[ATo].Text) - FTokens[AFrom].Offset);
end;

/// <summary>Unit-Namen hinter "unit" oder "uses" (und den Kommas der Liste) ab AIndex; ANext ist der Index hinter
/// dem Semikolon.</summary>
procedure TRenamer.UnitNames(AIndex: Integer; out ANext: Integer);
var
  mLast: Integer;
  mName: string;
begin
  ANext := AIndex + 1;
  while (ANext < Length(FTokens)) and not FTokens[ANext].IsSymbol(';') do
  begin
    if FTokens[ANext].Kind = TPascalTokenKind.Identifier then
    begin
      mLast := DottedEnd(ANext);
      mName := DottedName(ANext, mLast);
      if not (Assigned(FIsLibrary) and FIsLibrary(mName)) then
      begin
        Inc(FUnitCounter);
        FEdits.Add(MakeEdit(FTokens[ANext].Offset, FTokens[mLast].Offset + Length(FTokens[mLast].Text),
          'U' + IntToStr(FUnitCounter)));
      end;
      ANext := mLast;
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
  mIndex := 0;
  while mIndex < Length(FTokens) do
  begin
    mToken := FTokens[mIndex];
    if mToken.IsKeyword('unit') or mToken.IsKeyword('uses') then
    begin
      UnitNames(mIndex, mNext);
      mIndex := mNext;
    end
    else
    begin
      if (mToken.Kind = TPascalTokenKind.Identifier) and not Keeps(mToken.Text) then
      begin
        FEdits.Add(MakeEdit(mToken.Offset, mToken.Offset + Length(mToken.Text), NewName(mToken.Text)));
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
