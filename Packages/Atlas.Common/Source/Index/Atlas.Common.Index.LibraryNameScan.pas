/// <summary>Liest die Namen auf oberster Ebene im interface-Teil einer Unit für den leichten Namensindex der
/// Bibliothek (#4020), ohne Parser und ohne Syntaxbaum.</summary>
/// <remarks>
/// Schnelles Lesen für den Namensindex der Bibliothek (#4020): Der Text wird nur bis zur Zeile mit implementation
/// zerlegt (Lexer), dann liest ein flacher Durchlauf die Abschnitte type, const, resourcestring, var, threadvar und
/// die Routinen. Rümpfe von Klassen, Records, Interfaces und Objekten werden übersprungen; Mitglieder kommen nicht
/// hinein. Enum-Werte zählen, außer unter {$SCOPEDENUMS ON}.
/// Bedingte Übersetzung: Von {$IF…}/{$ELSE}/{$ENDIF} gilt nur der erste Zweig. Ohne die Defines der Installation
/// ist das die einfachste Wahl, die die Klammerung der Rümpfe heil lässt (zwei Varianten derselben Klasse ergäben
/// sonst zwei Anfänge und ein end); in RTL und VCL steht MSWINDOWS fast immer im ersten Zweig.
/// Gleichnamige Einträge derselben Art (Vorwärtsdeklaration, Überladungen) erscheinen einmal, mit dem ersten
/// Vorkommen.</remarks>
unit Atlas.Common.Index.LibraryNameScan;

interface

uses
  Atlas.Common.Index.Contract;

type
  TLibraryNameScan = record
  public
    /// <summary>Namen auf oberster Ebene im interface-Teil des Unit-Textes AText in Reihenfolge.</summary>
    class function Scan(const AText: string): TArray<TLibraryName>; static;
    /// <summary>AText bis vor die erste Zeile, die mit implementation beginnt; ganz ohne solche Zeile.</summary>
    class function InterfacePart(const AText: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer;

{$SCOPEDENUMS ON}

type
  /// <summary>Abschnitt, in dem der Durchlauf gerade steht.</summary>
  TNameSection = (None, Types, Consts, Vars, Routines);

  /// <summary>Code-Token des interface-Teils ohne Kommentare und ohne die übersprungenen Zweige.</summary>
  TNameTokens = record
    Items: TArray<TPascalToken>;
    /// <summary>Galt an der Stelle von Items[i] {$SCOPEDENUMS ON}?</summary>
    Scoped: TArray<Boolean>;
    // Tiefe der bedingten Übersetzung, Tiefe, ab der übersprungen wird (0 = keine), und {$SCOPEDENUMS}.
    Level: Integer;
    SkipFrom: Integer;
    IsScoped: Boolean;
    /// <summary>Wertet die Direktive AText aus (Zweige, {$SCOPEDENUMS}).</summary>
    procedure TakeDirective(const AText: string);
    /// <summary>Filtert die Token von AText.</summary>
    procedure Load(const AText: string);
  end;

  /// <summary>Flacher Durchlauf über die Token.</summary>
  TNameScanner = record
    Text: string;
    Tokens: TNameTokens;
    Pos: Integer;
    Section: TNameSection;
    Names: TList<TLibraryName>;
    Seen: TDictionary<string, Boolean>;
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
    /// <summary>Stelle hinter der zu AOpen passenden Klammer ab APos (AOpen an APos).</summary>
    function AfterBrackets(APos: Integer; const AOpen, AClose: string): Integer;
    /// <summary>Öffnet das Token an APos (class, record, object, interface, dispinterface) einen Rumpf mit end?
    /// </summary>
    function OpensBody(APos: Integer): Boolean;
    /// <summary>Stelle hinter dem end des Rumpfs, dessen Anfang vor APos liegt.</summary>
    function AfterBody(APos: Integer): Integer;
    /// <summary>Stelle hinter dem nächsten ; außerhalb von Klammern und Rümpfen.</summary>
    function AfterStatement(APos: Integer): Integer;
    /// <summary>Art eines Typs, dessen Definition an APos beginnt (hinter = und type).</summary>
    function TypeKindAt(APos: Integer): TIndexSymbolKind;
    /// <summary>Werte der Aufzählung ab der Klammer an APos.</summary>
    procedure AddEnumValues(APos: Integer);
    /// <summary>Liest eine Typdeklaration ab dem Namen.</summary>
    procedure ReadType;
    /// <summary>Liest eine Konstante ab dem Namen.</summary>
    procedure ReadConst;
    /// <summary>Liest Variablen ab dem ersten Namen.</summary>
    procedure ReadVars;
    /// <summary>Liest eine Routine ab procedure bzw. function.</summary>
    procedure ReadRoutine;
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

{ TNameTokens }

procedure TNameTokens.TakeDirective(const AText: string);
begin
  case ConditionalStep(TPascalLexer.DirectiveName(AText)) of
    1:
      Inc(Level);
    0:
      if SkipFrom = 0 then
      begin
        SkipFrom := Level;
      end;
    -1:
      begin
        if SkipFrom = Level then
        begin
          SkipFrom := 0;
        end;
        Dec(Level);
      end;
  else
    if SkipFrom = 0 then
    begin
      IsScoped := ScopedAfter(AText, IsScoped);
    end;
  end;
end;

procedure TNameTokens.Load(const AText: string);
var
  mToken: TPascalToken;
  mList: TList<TPascalToken>;
  mScoped: TList<Boolean>;
begin
  Level := 0;
  SkipFrom := 0;
  IsScoped := False;
  mList := TList<TPascalToken>.Create;
  mScoped := TList<Boolean>.Create;
  try
    for mToken in TPascalLexer.Tokenize(AText) do
    begin
      if mToken.Kind = TPascalTokenKind.Directive then
      begin
        TakeDirective(mToken.Text);
      end
      else if (mToken.Kind <> TPascalTokenKind.Comment) and (SkipFrom = 0) then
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
  if Seen.ContainsKey(mKey) then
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
    else if IsSymbol(Result, AClose) then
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

function TNameScanner.AfterBody(APos: Integer): Integer;
var
  mDepth: Integer;
  mToken: TPascalToken;
begin
  mDepth := 1;
  Result := APos;
  while (Result < Length(Tokens.Items)) and (mDepth > 0) do
  begin
    mToken := At(Result);
    if mToken.IsKeyword('end') then
    begin
      Dec(mDepth);
    end
    else if mToken.IsKeyword('record') or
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
    else if At(Result).IsKeyword('record') then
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
  else if IsWord(APos + 1, 'helper') then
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

procedure TNameScanner.AddEnumValues(APos: Integer);
var
  mPos, mStop: Integer;
begin
  mStop := AfterBrackets(APos, '(', ')');
  if Tokens.Scoped[APos] then
  begin
    Exit;
  end;
  mPos := APos;
  while mPos < mStop do
  begin
    if (IsSymbol(mPos, '(') or IsSymbol(mPos, ',')) and IsName(mPos + 1) then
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
  if not IsSymbol(Pos, '=') then
  begin
    Pos := AfterStatement(Pos);
    Exit;
  end;
  Inc(Pos);
  while IsWord(Pos, 'type') or IsWord(Pos, 'packed') do
  begin
    Inc(Pos);
  end;
  mKind := TypeKindAt(Pos);
  Add(mNamePos, mKind);
  if mKind = TIndexSymbolKind.EnumType then
  begin
    AddEnumValues(Pos);
  end
  else if (mKind in [TIndexSymbolKind.ClassType, TIndexSymbolKind.RecordType, TIndexSymbolKind.InterfaceType,
    TIndexSymbolKind.ObjectType, TIndexSymbolKind.HelperType]) and OpensBody(Pos) then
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
      Break;
    end;
  end;
  Pos := AfterStatement(Pos);
end;

procedure TNameScanner.ReadRoutine;
var
  mStart, mStop: Integer;
  mSignature: string;
begin
  mStart := Pos;
  mStop := AfterStatement(Pos + 1);
  if IsName(mStart + 1) then
  begin
    mSignature := Copy(Text, At(mStart).Offset + 1, At(mStop - 1).Offset + Length(At(mStop - 1).Text) -
      At(mStart).Offset);
    mSignature := String.Join(' ', mSignature.Split([' ', #9, #13, #10], TStringSplitOptions.ExcludeEmpty));
    Add(mStart + 1, TIndexSymbolKind.Routine, mSignature);
  end;
  Pos := mStop;
  Section := TNameSection.Routines;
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
    ReadRoutine;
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

class function TLibraryNameScan.InterfacePart(const AText: string): string;
var
  mPos: Integer;
  mLower: string;
begin
  mLower := LowerCase(AText);
  mPos := Pos(#10'implementation', mLower);
  while mPos > 0 do
  begin
    if (mPos + 15 > Length(mLower)) or not CharInSet(mLower[mPos + 15], ['a'..'z', '0'..'9', '_']) then
    begin
      Exit(Copy(AText, 1, mPos));
    end;
    mPos := Pos(#10'implementation', mLower, mPos + 1);
  end;
  Result := AText;
end;

class function TLibraryNameScan.Scan(const AText: string): TArray<TLibraryName>;
var
  mScanner: TNameScanner;
begin
  mScanner := Default(TNameScanner);
  mScanner.Text := InterfacePart(AText);
  mScanner.Tokens.Load(mScanner.Text);
  mScanner.Names := TList<TLibraryName>.Create;
  mScanner.Seen := TDictionary<string, Boolean>.Create;
  try
    mScanner.Run;
    Result := mScanner.Names.ToArray;
  finally
    mScanner.Seen.Free;
    mScanner.Names.Free;
  end;
end;

end.
