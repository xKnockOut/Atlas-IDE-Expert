/// <summary>Suche nach Routinen und Methoden im Index über Parameter- und Ergebnistypen.</summary>
/// <remarks>
/// Suche nach Signatur (#2610): Routinen und Methoden im Index nach Parameter- und Ergebnistypen statt nach Namen.
///
///   fn(string, string): TArray&lt;string&gt;     Parameter und Ergebnis
///   fn(*, TAtlasFinding)                   * = beliebiger Typ
///   fn(TStream, ...): Boolean              ... = beliebig viele weitere Parameter (nur am Ende)
///   fn(Integer)                            ohne ": Typ" Prozeduren und Funktionen
///
/// Ein Typ passt genau (gleicher Name ohne Unit-Präfix, LongInt = Integer), über einen Alias des Index (TPfad =
/// TFileName = string), als ähnliches Array (array of T und TArray&lt;T&gt;), über einen Typparameter der Routine
/// (Teile&lt;T&gt;(AItem: T) nimmt alles) oder über einen Vorfahren: Ein TFileStream passt in einen Parameter TStream,
/// das Ergebnis TFileStream auf die Suche nach TStream. Untypisierte Parameter (var ABuffer) passen nur auf *.
/// Konkrete Typargumente müssen gleich sein (TArray&lt;string&gt; passt nicht auf TArray&lt;Integer&gt;).
///
/// Rangfolge: genau vor Alias vor Vorfahr, gleiche Zahl der Parameter vor Treffern mit Standardwerten, Units des
/// Projekts vor Bibliotheken, dann qualifizierter Name, Unit und Zeile. Gemeinsam für MCP find_symbol, die
/// Symbolsuche des Arbeitsbereichs und die Code-Abfrage (signature matches '…').</remarks>
unit Atlas.Common.Semantics.SignatureSearch;

interface

{$SCOPEDENUMS ON}

uses
  System.Generics.Collections,
  Atlas.Common.Index.Contract;

type
  /// <summary>Ein Parameter des Musters: * (Any) oder ein Typ, wie er geschrieben ist.</summary>
  TSignatureParam = record
    Any: Boolean;
    TypeName: string;
  end;

  /// <summary>Syntaxfehler im Muster: Meldung und Spalte ab 1.</summary>
  TSignatureError = record
    Message: string;
    Column: Integer;
  end;

  TSignaturePattern = record
    Params: TArray<TSignatureParam>;
    /// <summary>... am Ende: beliebig viele weitere Parameter.</summary>
    HasRest: Boolean;
    /// <summary>": Typ" angegeben; nur Funktionen (und Konstruktoren) passen.</summary>
    HasResult: Boolean;
    /// <summary>": *": eine Funktion mit beliebigem Ergebnis.</summary>
    ResultAny: Boolean;
    ResultType: string;
    /// <summary>Reihenfolge der Parameter egal.</summary>
    AnyOrder: Boolean;
    /// <summary>Beginnt AText mit "fn(" (ohne Groß-/Kleinschreibung, Leerraum davor und vor der Klammer erlaubt)?
    /// </summary>
    class function IsPattern(const AText: string): Boolean; static;
    /// <summary>Liest ein Muster der Form fn(Typ, *, ...): Ergebnis; False mit Meldung und Spalte in AError bei einem
    /// Syntaxfehler.</summary>
    class function TryParse(const AText: string; out APattern: TSignaturePattern; out AError: TSignatureError): Boolean;
      static;
  end;

  /// <summary>Wie nah ein Treffer am Muster liegt; die schlechteste Stelle zählt.</summary>
  TSignatureCloseness = (Exact, Alias, Ancestor);

  TSignatureHit = record
    Location: TSymbolLocation;
    Closeness: TSignatureCloseness;
    /// <summary>Summe der Nähe aller Stellen (0 = alles genau).</summary>
    Cost: Integer;
    /// <summary>Passt nur, weil weitere Parameter Standardwerte haben.</summary>
    UsesDefaults: Boolean;
    Library_: Boolean;
  end;

  /// <summary>Gleicht Routinen mit einem Muster ab; merkt sich Aliase und Vorfahren über die Abfragen hinweg.
  /// </summary>
  TSignatureMatcher = class
  private
    FIndex: ISymbolIndex;
    FPattern: TSignaturePattern;
    FWanted: TArray<string>;
    FWantedResult: string;
    FResolved: TDictionary<string, string>;
    FAncestors: TDictionary<string, TArray<string>>;
    FTypeParams: TDictionary<string, string>;
    /// <summary>Typ AType mit aufgelösten Aliassen, auch in Array-Elementen und Typargumenten; gemerkt.</summary>
    function Resolve(const AType: string): string;
    /// <summary>Folgt der Alias-Kette des Namens AName im Index (TPfad zu TFileName zu string), bis kein Alias mehr
    /// folgt, ein Kreis auftritt oder ein generischer Typ erreicht ist.</summary>
    function ResolveName(const AName: string): string;
    /// <summary>Alle Vorfahren und Interfaces von AType aus dem Index, aufgelöst und je einmal; gemerkt.</summary>
    function AncestorsOf(const AType: string): TArray<string>;
    /// <summary>Passt ein Wert vom Typ AFrom in ATo? Nähe als Exact, Alias (auch Typparameter der Routine) oder
    /// Ancestor; cNoFit sonst.</summary>
    function Fits(const AFrom, ATo: string; const AParams: TArray<string>; AToIsDeclared: Boolean): Integer;
    /// <summary>Nähe des Musterparameters APattern zum deklarierten Typ ADeclared; * passt immer, untypisierte
    /// Parameter nur auf *.</summary>
    function ParamCost(APattern: Integer; const ADeclared: string; const AParams: TArray<string>): Integer;
    /// <summary>Summe der Nähe in fester Reihenfolge; AWorst ist die schlechteste Stelle. cNoFit, wenn ein Parameter
    /// nicht passt.</summary>
    function OrderedCost(const ASymbol: TIndexSymbol; const AParams: TArray<string>; out AWorst: Integer): Integer;
    /// <summary>Beste Zuordnung der Musterparameter auf die Parameter in beliebiger Reihenfolge; Pflichtparameter
    /// müssen belegt sein (außer mit ...). Bei vielen Parametern wie OrderedCost.</summary>
    function FreeOrderCost(const ASymbol: TIndexSymbol; const AParams: TArray<string>; out AWorst: Integer): Integer;
    /// <summary>Nähe des Ergebnisses zum gesuchten Typ; ohne Ergebnis im Muster Exact, bei Prozeduren cNoFit.</summary>
    function ResultCost(const ASymbol: TIndexSymbol; const AParams: TArray<string>): Integer;
    /// <summary>Typparameter der Methode und ihres Typs (klein geschrieben); die des Typs je Unit und Container
    /// gemerkt.</summary>
    function TypeParamsOf(const AUnit: TUnitIndex; const ASymbol: TIndexSymbol): TArray<string>;
  public
    /// <summary>Abgleich gegen APattern über den Index AIndex (gehört dem Aufrufer).</summary>
    constructor Create(const AIndex: ISymbolIndex; const APattern: TSignaturePattern);
    destructor Destroy; override;
    /// <summary>Passt die Routine ASymbol der Unit AUnit? AHit trägt Nähe und Kosten, nicht die Fundstelle.
    /// </summary>
    function Matches(const AUnit: TUnitIndex; const ASymbol: TIndexSymbol; out AHit: TSignatureHit): Boolean;
  end;

  TSignatureSearch = class
  public
    /// <summary>Alle passenden Routinen, Methoden und Konstruktoren des Index in Rangfolge.</summary>
    class function Search(const AIndex: ISymbolIndex; const APattern: TSignaturePattern): TArray<TSignatureHit>;
      static;
    /// <summary>exact, alias oder ancestor (für MCP und JSON).</summary>
    class function ClosenessName(ACloseness: TSignatureCloseness): string; static;
    /// <summary>Typname ohne Unit-Präfix, Leerraum und Groß-/Kleinschreibung, eingebaute Aliase aufgelöst
    /// (System.LongInt → integer, TList&lt; T &gt; → tlist&lt;t&gt;).</summary>
    class function Canonical(const AType: string): string; static;
    /// <summary>Hat ASymbol eine Signatur, die die Suche abgleicht (Routine, Methode, Konstruktor)?</summary>
    class function IsRoutine(const ASymbol: TIndexSymbol): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Defaults,
  System.Math,
  Atlas.Text.Names,
  Atlas.Text.PathKeys,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.MethodText,
  Atlas.Common.Semantics.NameResolver.Symbols;

type
  TSignatureText = (ExpectedFn, ExpectedOpenParen, ExpectedCommaOrClose, TypeMissing, RestNotLast, Unbalanced,
    Unexpected, ResultMissing);

const
  cTexts: array[TSignatureText] of TAtlasText = (
    (De: 'Erwartet fn( am Anfang'; En: 'Expected fn( at the start'),
    (De: 'Erwartet ( nach fn'; En: 'Expected ( after fn'),
    (De: 'Erwartet , oder ) in der Parameterliste'; En: 'Expected , or ) in the parameter list'),
    (De: 'Typ des Parameters fehlt'; En: 'Parameter type missing'),
    (De: '... nur als letzter Parameter'; En: '... only as the last parameter'),
    (De: 'Klammer passt nicht'; En: 'Unbalanced bracket'),
    (De: 'Unerwartet nach der Parameterliste: %s'; En: 'Unexpected after the parameter list: %s'),
    (De: 'Ergebnistyp fehlt nach :'; En: 'Result type missing after :'));

  cClosenessNames: array[TSignatureCloseness] of string = ('exact', 'alias', 'ancestor');
  /// <summary>Keine Passung.</summary>
  cNoFit = -1;
  /// <summary>Höchste Länge einer Aliaskette.</summary>
  cMaxChain = 32;
  /// <summary>Höchste Zahl der Vorfahren und Interfaces eines Typs, die der Abgleich verfolgt.</summary>
  cMaxAncestors = 256;
  /// <summary>Ab so vielen Parametern sucht "beliebige Reihenfolge" nicht mehr alle Zuordnungen ab.</summary>
  cMaxFreeOrder = 8;
  cArrayOf = 'array of ';

{ Muster lesen }

type
  TPatternReader = record
    Text: string;
    Position: Integer;
    Error: TSignatureError;
    procedure SkipSpace;
    function Fail(AText: TSignatureText; AColumn: Integer; const AArgument: string = ''): Boolean;
    function AtEnd: Boolean;
    function Current: Char;
    /// <summary>Liest einen Parameter bis zum , oder ) auf oberster Ebene; False bei Fehler.</summary>
    function ReadItem(out AItem: string; out AColumn: Integer): Boolean;
    function ReadParams(var APattern: TSignaturePattern): Boolean;
    function ReadResult(var APattern: TSignaturePattern): Boolean;
  end;

function Collapsed(const AText: string): string;
var
  mParts: TArray<string>;
begin
  mParts := AText.Trim.Split([' ', #9, #10, #13], TStringSplitOptions.ExcludeEmpty);
  Result := string.Join(' ', mParts);
end;

procedure TPatternReader.SkipSpace;
begin
  while (Position <= Length(Text)) and CharInSet(Text[Position], [' ', #9, #10, #13]) do
  begin
    Inc(Position);
  end;
end;

function TPatternReader.Fail(AText: TSignatureText; AColumn: Integer; const AArgument: string): Boolean;
begin
  Error.Message := cTexts[AText].Fmt([AArgument]);
  Error.Column := AColumn;
  Result := False;
end;

function TPatternReader.AtEnd: Boolean;
begin
  Result := Position > Length(Text);
end;

function TPatternReader.Current: Char;
begin
  Result := #0;
  if not AtEnd then
  begin
    Result := Text[Position];
  end;
end;

/// <summary>Öffnende Klammer zu AClose.</summary>
function OpenOf(AClose: Char): Char;
begin
  case AClose of
    '>':
      Result := '<';
    ']':
      Result := '[';
  else
    Result := '(';
  end;
end;

function TPatternReader.ReadItem(out AItem: string; out AColumn: Integer): Boolean;
var
  mStart: Integer;
  mOpen: string;
begin
  SkipSpace;
  mStart := Position;
  AColumn := Position;
  mOpen := '';
  while not AtEnd do
  begin
    if CharInSet(Current, ['<', '[', '(']) then
    begin
      mOpen := mOpen + Current;
    end
    else if CharInSet(Current, ['>', ']', ')']) then
    begin
      if mOpen = '' then
      begin
        Break;
      end;
      if mOpen[Length(mOpen)] <> OpenOf(Current) then
      begin
        Exit(Fail(TSignatureText.Unbalanced, Position));
      end;
      SetLength(mOpen, Length(mOpen) - 1);
    end
    else if (Current = ',') and (mOpen = '') then
    begin
      Break;
    end;
    Inc(Position);
  end;
  if AtEnd then
  begin
    Exit(Fail(TSignatureText.ExpectedCommaOrClose, Position));
  end;
  if Current <> ')' then
  begin
    // Ein > oder ] ohne Gegenstück: die Liste endet nur mit ).
    if Current <> ',' then
    begin
      Exit(Fail(TSignatureText.Unbalanced, Position));
    end;
  end;
  AItem := Collapsed(Copy(Text, mStart, Position - mStart));
  if AItem = '' then
  begin
    Exit(Fail(TSignatureText.TypeMissing, Position));
  end;
  Result := True;
end;

function TPatternReader.ReadParams(var APattern: TSignaturePattern): Boolean;
var
  mItem: string;
  mColumn, mRestColumn: Integer;
  mParam: TSignatureParam;
begin
  SkipSpace;
  if Current = ')' then
  begin
    Inc(Position);
    Exit(True);
  end;
  mRestColumn := 0;
  repeat
    if not ReadItem(mItem, mColumn) then
    begin
      Exit(False);
    end;
    if mRestColumn > 0 then
    begin
      Exit(Fail(TSignatureText.RestNotLast, mRestColumn));
    end;
    if mItem = '...' then
    begin
      APattern.HasRest := True;
      mRestColumn := mColumn;
    end
    else
    begin
      mParam.Any := mItem = '*';
      mParam.TypeName := mItem;
      APattern.Params := APattern.Params + [mParam];
    end;
    Inc(Position);
  until Text[Position - 1] = ')';
  Result := True;
end;

function TPatternReader.ReadResult(var APattern: TSignaturePattern): Boolean;
begin
  SkipSpace;
  if AtEnd then
  begin
    Exit(True);
  end;
  if Current <> ':' then
  begin
    Exit(Fail(TSignatureText.Unexpected, Position, Collapsed(Copy(Text, Position, MaxInt))));
  end;
  Inc(Position);
  SkipSpace;
  if AtEnd then
  begin
    Exit(Fail(TSignatureText.ResultMissing, Position));
  end;
  APattern.HasResult := True;
  APattern.ResultType := Collapsed(Copy(Text, Position, MaxInt));
  APattern.ResultAny := APattern.ResultType = '*';
  Result := True;
end;

class function TSignaturePattern.IsPattern(const AText: string): Boolean;
var
  mText: string;
begin
  mText := AText.TrimLeft;
  Result := StartsText('fn', mText) and Copy(mText, 3, MaxInt).TrimLeft.StartsWith('(');
end;

class function TSignaturePattern.TryParse(const AText: string; out APattern: TSignaturePattern;
  out AError: TSignatureError): Boolean;
var
  mReader: TPatternReader;
begin
  APattern := Default(TSignaturePattern);
  mReader := Default(TPatternReader);
  mReader.Text := AText;
  mReader.Position := 1;
  mReader.SkipSpace;
  if not SameText(Copy(AText, mReader.Position, 2), 'fn') then
  begin
    Result := mReader.Fail(TSignatureText.ExpectedFn, mReader.Position);
  end
  else
  begin
    Inc(mReader.Position, 2);
    mReader.SkipSpace;
    if mReader.Current <> '(' then
    begin
      Result := mReader.Fail(TSignatureText.ExpectedOpenParen, mReader.Position);
    end
    else
    begin
      Inc(mReader.Position);
      Result := mReader.ReadParams(APattern) and mReader.ReadResult(APattern);
    end;
  end;
  AError := mReader.Error;
end;

{ Typen }

/// <summary>Teile von "A, B&lt;C, D&gt;" auf oberster Ebene.</summary>
function SplitTop(const AText: string): TArray<string>;
var
  mIndex, mDepth, mStart: Integer;
begin
  Result := nil;
  mDepth := 0;
  mStart := 1;
  for mIndex := 1 to Length(AText) do
  begin
    case AText[mIndex] of
      '<', '[', '(':
        Inc(mDepth);
      '>', ']', ')':
        Dec(mDepth);
      ',':
        if mDepth = 0 then
        begin
          Result := Result + [Copy(AText, mStart, mIndex - mStart)];
          mStart := mIndex + 1;
        end;
    end;
  end;
  Result := Result + [Copy(AText, mStart, MaxInt)];
end;

/// <summary>Nur Buchstaben, Ziffern, _ und Punkte (ein qualifizierter Name)?</summary>
function IsDottedName(const AText: string): Boolean;
var
  mChar: Char;
begin
  Result := AText <> '';
  for mChar in AText do
  begin
    if not ((Ord(mChar) > 127) or CharInSet(mChar, ['A'..'Z', 'a'..'z', '0'..'9', '_', '.', '&'])) then
    begin
      Exit(False);
    end;
  end;
end;

function BaseName(const AName: string): string;
begin
  Result := LowerCase(TResolverText.BuiltinAlias(TTextNames.WithoutAmpersand(TTextNames.LastPart(AName.Trim))));
end;

/// <summary>Zerlegt einen kanonischen Typ "basis&lt;a,b&gt;"; False ohne Typargumente.</summary>
function SplitGeneric(const AType: string; out ABase: string; out AArgs: TArray<string>): Boolean;
var
  mAngle: Integer;
begin
  mAngle := Pos('<', AType);
  Result := (mAngle > 1) and AType.EndsWith('>');
  if Result then
  begin
    ABase := Copy(AType, 1, mAngle - 1);
    AArgs := SplitTop(Copy(AType, mAngle + 1, Length(AType) - mAngle - 1));
  end;
end;

/// <summary>Elementtyp von "array of t" bzw. "tarray&lt;t&gt;"; False bei anderen Typen.</summary>
function ArrayElement(const AType: string; out AElement: string): Boolean;
var
  mBase: string;
  mArgs: TArray<string>;
begin
  Result := StartsStr(cArrayOf, AType);
  if Result then
  begin
    AElement := Copy(AType, Length(cArrayOf) + 1, MaxInt);
  end
  else if SplitGeneric(AType, mBase, mArgs) and (mBase = 'tarray') and (Length(mArgs) = 1) then
  begin
    AElement := mArgs[0];
    Result := True;
  end;
end;

class function TSignatureSearch.Canonical(const AType: string): string;
var
  mText, mBase: string;
  mArgs: TArray<string>;
  mIndex: Integer;
begin
  mText := Collapsed(AType);
  if StartsText(cArrayOf, mText) then
  begin
    Exit(cArrayOf + Canonical(Copy(mText, Length(cArrayOf) + 1, MaxInt)));
  end;
  if (Pos('<', mText) > 1) and mText.EndsWith('>') then
  begin
    mBase := Copy(mText, 1, Pos('<', mText) - 1);
    mArgs := SplitTop(Copy(mText, Pos('<', mText) + 1, Length(mText) - Pos('<', mText) - 1));
    for mIndex := 0 to High(mArgs) do
    begin
      mArgs[mIndex] := Canonical(mArgs[mIndex]);
    end;
    Exit(BaseName(mBase) + '<' + string.Join(',', mArgs) + '>');
  end;
  if IsDottedName(mText) then
  begin
    Result := BaseName(mText);
  end
  else
  begin
    Result := LowerCase(mText);
  end;
end;

class function TSignatureSearch.IsRoutine(const ASymbol: TIndexSymbol): Boolean;
begin
  Result := ASymbol.Kind in [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Routine];
end;

class function TSignatureSearch.ClosenessName(ACloseness: TSignatureCloseness): string;
begin
  Result := cClosenessNames[ACloseness];
end;

/// <summary>Ergebnistyp von ASymbol als Text (TArray&lt;string&gt;), Konstruktoren liefern ihre Klasse; '' bei
/// Prozeduren.</summary>
function DeclaredResult(const ASymbol: TIndexSymbol): string;
begin
  if ASymbol.Kind = TIndexSymbolKind.Constructor_ then
  begin
    Result := ASymbol.Container;
  end
  else if ASymbol.TypeArgs <> '' then
  begin
    Result := ASymbol.TypeName + '<' + ASymbol.TypeArgs + '>';
  end
  else
  begin
    Result := ASymbol.TypeName;
  end;
end;

{ TSignatureMatcher }

constructor TSignatureMatcher.Create(const AIndex: ISymbolIndex; const APattern: TSignaturePattern);
var
  mIndex: Integer;
begin
  inherited Create;
  FIndex := AIndex;
  FPattern := APattern;
  SetLength(FWanted, Length(APattern.Params));
  for mIndex := 0 to High(APattern.Params) do
  begin
    FWanted[mIndex] := TSignatureSearch.Canonical(APattern.Params[mIndex].TypeName);
  end;
  FWantedResult := TSignatureSearch.Canonical(APattern.ResultType);
  FResolved := TDictionary<string, string>.Create;
  FAncestors := TDictionary<string, TArray<string>>.Create;
  FTypeParams := TDictionary<string, string>.Create;
end;

destructor TSignatureMatcher.Destroy;
begin
  FTypeParams.Free;
  FAncestors.Free;
  FResolved.Free;
  inherited;
end;

function TSignatureMatcher.ResolveName(const AName: string): string;
var
  mLocation: TSymbolLocation;
  mSeen: TDictionary<string, Boolean>;
  mStep: Integer;
  mNext: string;
begin
  // Kette von Aliasen im Index: TPfad → TFileName → string.
  Result := AName;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mStep := 1 to cMaxChain do
    begin
      mSeen.AddOrSetValue(Result, True);
      mNext := '';
      for mLocation in FIndex.FindSymbols(Result) do
      begin
        if (mLocation.Symbol.Kind = TIndexSymbolKind.TypeAlias) and (mLocation.Symbol.Container = '') and
          (mLocation.Symbol.TypeName <> '') then
        begin
          mNext := TSignatureSearch.Canonical(DeclaredResult(mLocation.Symbol));
          Break;
        end;
      end;
      if (mNext = '') or mSeen.ContainsKey(mNext) then
      begin
        Break;
      end;
      Result := mNext;
      if Pos('<', Result) > 0 then
      begin
        Break;
      end;
    end;
  finally
    mSeen.Free;
  end;
end;

function TSignatureMatcher.Resolve(const AType: string): string;
var
  mBase, mElement: string;
  mArgs: TArray<string>;
  mIndex: Integer;
begin
  if FResolved.TryGetValue(AType, Result) then
  begin
    Exit;
  end;
  // Solange er aufgelöst wird, steht der Typ für sich: Ein Alias kann auf sich selbst verweisen (#4542).
  FResolved.Add(AType, AType);
  if StartsStr(cArrayOf, AType) then
  begin
    mElement := Copy(AType, Length(cArrayOf) + 1, MaxInt);
    Result := cArrayOf + Resolve(mElement);
  end
  else if SplitGeneric(AType, mBase, mArgs) then
  begin
    for mIndex := 0 to High(mArgs) do
    begin
      mArgs[mIndex] := Resolve(mArgs[mIndex]);
    end;
    Result := mBase + '<' + string.Join(',', mArgs) + '>';
  end
  else
  begin
    Result := ResolveName(AType);
    if Result <> AType then
    begin
      Result := Resolve(Result);
    end;
  end;
  // Enthält das Ergebnis den Typ selbst, gibt es keinen Endtyp; sonst löst jeder Vergleich eine Stufe weiter auf.
  if (Result <> AType) and TMethodText.HasWord(Result, AType) then
  begin
    Result := AType;
  end;
  FResolved.AddOrSetValue(AType, Result);
end;

function TSignatureMatcher.AncestorsOf(const AType: string): TArray<string>;
var
  mQueue: TList<string>;
  mSeen: TDictionary<string, Boolean>;
  mLocation: TSymbolLocation;
  mAncestor, mCurrent: string;
  mPosition: Integer;
begin
  if FAncestors.TryGetValue(AType, Result) then
  begin
    Exit;
  end;
  Result := nil;
  mQueue := TList<string>.Create;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    mQueue.Add(TTextNames.WithoutGenerics(AType));
    mPosition := 0;
    while (mPosition < mQueue.Count) and (mPosition < cMaxAncestors) do
    begin
      mCurrent := mQueue[mPosition];
      Inc(mPosition);
      for mLocation in FIndex.FindSymbols(mCurrent) do
      begin
        if mLocation.Symbol.Kind in [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType,
          TIndexSymbolKind.InterfaceType] then
        begin
          for mAncestor in mLocation.Symbol.Ancestors do
          begin
            mCurrent := Resolve(TSignatureSearch.Canonical(mAncestor));
            if not mSeen.ContainsKey(mCurrent) then
            begin
              mSeen.Add(mCurrent, True);
              Result := Result + [mCurrent];
              mQueue.Add(TTextNames.WithoutGenerics(mCurrent));
            end;
          end;
        end;
      end;
    end;
  finally
    mSeen.Free;
    mQueue.Free;
  end;
  FAncestors.Add(AType, Result);
end;

/// <summary>Ist AType (kanonisch) einer der Typparameter AParams?</summary>
function IsTypeParam(const AType: string; const AParams: TArray<string>): Boolean;
begin
  Result := MatchText(AType, AParams);
end;

function TSignatureMatcher.Fits(const AFrom, ATo: string; const AParams: TArray<string>;
  AToIsDeclared: Boolean): Integer;
var
  mFrom, mTo, mFromElement, mToElement: string;
begin
  // Ein Wert vom Typ AFrom soll in ATo passen; die Seite der Routine darf ein Typparameter sein.
  if AFrom = ATo then
  begin
    Exit(Ord(TSignatureCloseness.Exact));
  end;
  if (AToIsDeclared and IsTypeParam(ATo, AParams)) or (not AToIsDeclared and IsTypeParam(AFrom, AParams)) then
  begin
    Exit(Ord(TSignatureCloseness.Alias));
  end;
  mFrom := Resolve(AFrom);
  mTo := Resolve(ATo);
  if (mFrom = mTo) or (ArrayElement(mFrom, mFromElement) and ArrayElement(mTo, mToElement) and
    (Fits(mFromElement, mToElement, AParams, AToIsDeclared) = Ord(TSignatureCloseness.Exact))) then
  begin
    Exit(Ord(TSignatureCloseness.Alias));
  end;
  if MatchStr(mTo, AncestorsOf(mFrom)) then
  begin
    Exit(Ord(TSignatureCloseness.Ancestor));
  end;
  Result := cNoFit;
end;

function TSignatureMatcher.ParamCost(APattern: Integer; const ADeclared: string;
  const AParams: TArray<string>): Integer;
begin
  if FPattern.Params[APattern].Any then
  begin
    Result := Ord(TSignatureCloseness.Exact);
  end
  else if ADeclared = '' then
  begin
    // Untypisierte Parameter (var ABuffer) passen nur auf *.
    Result := cNoFit;
  end
  else
  begin
    Result := Fits(FWanted[APattern], TSignatureSearch.Canonical(ADeclared), AParams, True);
  end;
end;

function TSignatureMatcher.OrderedCost(const ASymbol: TIndexSymbol; const AParams: TArray<string>;
  out AWorst: Integer): Integer;
var
  mIndex, mCost: Integer;
begin
  Result := 0;
  AWorst := 0;
  for mIndex := 0 to High(FWanted) do
  begin
    mCost := ParamCost(mIndex, ASymbol.ParamTypes[mIndex], AParams);
    if mCost = cNoFit then
    begin
      Exit(cNoFit);
    end;
    Inc(Result, mCost);
    if mCost > AWorst then
    begin
      AWorst := mCost;
    end;
  end;
end;

type
  /// <summary>Beste Zuordnung der Musterparameter zu Parametern der Routine, wenn die Reihenfolge egal ist.
  /// </summary>
  TFreeOrder = record
    Costs: TArray<TArray<Integer>>;
    Used: TArray<Boolean>;
    Required: Integer;
    BestSum, BestWorst: Integer;
    procedure Assign(APattern, ASum, AWorst: Integer);
  end;

procedure TFreeOrder.Assign(APattern, ASum, AWorst: Integer);
var
  mPosition, mIndex: Integer;
begin
  if APattern = Length(Costs) then
  begin
    // Alle Parameter ohne Standardwert müssen belegt sein.
    for mIndex := 0 to Required - 1 do
    begin
      if not Used[mIndex] then
      begin
        Exit;
      end;
    end;
    if (BestSum = cNoFit) or (AWorst < BestWorst) or ((AWorst = BestWorst) and (ASum < BestSum)) then
    begin
      BestSum := ASum;
      BestWorst := AWorst;
    end;
    Exit;
  end;
  for mPosition := 0 to High(Used) do
  begin
    if not Used[mPosition] and (Costs[APattern][mPosition] <> cNoFit) then
    begin
      Used[mPosition] := True;
      Assign(APattern + 1, ASum + Costs[APattern][mPosition], Max(AWorst, Costs[APattern][mPosition]));
      Used[mPosition] := False;
    end;
  end;
end;

function TSignatureMatcher.FreeOrderCost(const ASymbol: TIndexSymbol; const AParams: TArray<string>;
  out AWorst: Integer): Integer;
var
  mOrder: TFreeOrder;
  mPattern, mPosition: Integer;
begin
  if (Length(FWanted) > cMaxFreeOrder) or (Length(FWanted) = 0) then
  begin
    Exit(OrderedCost(ASymbol, AParams, AWorst));
  end;
  mOrder := Default(TFreeOrder);
  SetLength(mOrder.Costs, Length(FWanted));
  SetLength(mOrder.Used, Length(ASymbol.ParamTypes));
  for mPattern := 0 to High(FWanted) do
  begin
    SetLength(mOrder.Costs[mPattern], Length(ASymbol.ParamTypes));
    for mPosition := 0 to High(ASymbol.ParamTypes) do
    begin
      mOrder.Costs[mPattern][mPosition] := ParamCost(mPattern, ASymbol.ParamTypes[mPosition], AParams);
    end;
  end;
  mOrder.Required := ASymbol.MinArgs;
  if FPattern.HasRest then
  begin
    mOrder.Required := 0;
  end;
  mOrder.BestSum := cNoFit;
  mOrder.Assign(0, 0, 0);
  Result := mOrder.BestSum;
  AWorst := mOrder.BestWorst;
end;

function TSignatureMatcher.ResultCost(const ASymbol: TIndexSymbol; const AParams: TArray<string>): Integer;
var
  mDeclared: string;
begin
  Result := Ord(TSignatureCloseness.Exact);
  if not FPattern.HasResult then
  begin
    Exit;
  end;
  mDeclared := DeclaredResult(ASymbol);
  if mDeclared = '' then
  begin
    Result := cNoFit;
  end
  else if not FPattern.ResultAny then
  begin
    // Das Ergebnis der Routine soll in den gesuchten Typ passen.
    Result := Fits(TSignatureSearch.Canonical(mDeclared), FWantedResult, AParams, False);
  end;
end;

function TSignatureMatcher.TypeParamsOf(const AUnit: TUnitIndex; const ASymbol: TIndexSymbol): TArray<string>;
var
  mKey, mParams: string;
  mSymbol: TIndexSymbol;
begin
  // Typparameter der Methode und ihres Typs (TList<T>.Add(const Value: T)).
  mParams := ASymbol.TypeParams;
  if ASymbol.Container <> '' then
  begin
    mKey := AUnit.FileName + '|' + ASymbol.Container;
    if not FTypeParams.TryGetValue(mKey, mParams) then
    begin
      mParams := '';
      for mSymbol in AUnit.Symbols do
      begin
        if (mSymbol.TypeParams <> '') and SameText(mSymbol.QualifiedName, ASymbol.Container) then
        begin
          mParams := mSymbol.TypeParams;
          Break;
        end;
      end;
      FTypeParams.Add(mKey, mParams);
    end;
    mParams := string.Join(',', TArray<string>.Create(ASymbol.TypeParams, mParams));
  end;
  Result := TTextNames.SplitList(LowerCase(mParams));
end;

function TSignatureMatcher.Matches(const AUnit: TUnitIndex; const ASymbol: TIndexSymbol;
  out AHit: TSignatureHit): Boolean;
var
  mCount, mWorst, mCost, mResult: Integer;
  mParams: TArray<string>;
begin
  AHit := Default(TSignatureHit);
  mCount := Length(FWanted);
  Result := TSignatureSearch.IsRoutine(ASymbol) and not ASymbol.Unavailable and (mCount <= ASymbol.MaxArgs) and
    (FPattern.HasRest or (ASymbol.MinArgs <= mCount)) and (Length(ASymbol.ParamTypes) = ASymbol.MaxArgs);
  if not Result then
  begin
    Exit;
  end;
  mParams := TypeParamsOf(AUnit, ASymbol);
  if FPattern.AnyOrder then
  begin
    mCost := FreeOrderCost(ASymbol, mParams, mWorst);
  end
  else
  begin
    mCost := OrderedCost(ASymbol, mParams, mWorst);
  end;
  mResult := cNoFit;
  if mCost <> cNoFit then
  begin
    mResult := ResultCost(ASymbol, mParams);
  end;
  Result := mResult <> cNoFit;
  if Result then
  begin
    AHit.Closeness := TSignatureCloseness(Max(mWorst, mResult));
    AHit.Cost := mCost + mResult;
    AHit.UsesDefaults := not FPattern.HasRest and (ASymbol.MaxArgs > mCount);
    AHit.Library_ := AUnit.Library_;
  end;
end;

{ TSignatureSearch }

function CompareHits(const ALeft, ARight: TSignatureHit): Integer;
begin
  Result := Ord(ALeft.Closeness) - Ord(ARight.Closeness);
  if Result = 0 then
  begin
    Result := ALeft.Cost - ARight.Cost;
  end;
  if Result = 0 then
  begin
    Result := Ord(ALeft.UsesDefaults) - Ord(ARight.UsesDefaults);
  end;
  if Result = 0 then
  begin
    Result := Ord(ALeft.Library_) - Ord(ARight.Library_);
  end;
  if Result = 0 then
  begin
    Result := CompareText(ALeft.Location.Symbol.QualifiedName, ARight.Location.Symbol.QualifiedName);
  end;
  if Result = 0 then
  begin
    Result := CompareText(ALeft.Location.FileName, ARight.Location.FileName);
  end;
  if Result = 0 then
  begin
    Result := ALeft.Location.Symbol.SelectionRange.StartPos.Line - ARight.Location.Symbol.SelectionRange.StartPos.Line;
  end;
end;

class function TSignatureSearch.Search(const AIndex: ISymbolIndex;
  const APattern: TSignaturePattern): TArray<TSignatureHit>;
var
  mMatcher: TSignatureMatcher;
  mUnit: TUnitIndex;
  mSymbol: TIndexSymbol;
  mHit: TSignatureHit;
  mHits: TList<TSignatureHit>;
  mSeen: TDictionary<string, Boolean>;
  mKey: string;
begin
  mHits := TList<TSignatureHit>.Create;
  mSeen := nil;
  mMatcher := nil;
  try
    mSeen := TDictionary<string, Boolean>.Create;
    mMatcher := TSignatureMatcher.Create(AIndex, APattern);
    for mUnit in AIndex.Units do
    begin
      for mSymbol in mUnit.Symbols do
      begin
        // Deklaration und Rumpf derselben Routine nur einmal (Überladungen unterscheiden die Parametertypen).
        mKey := TPathKeys.KeyOf(mUnit.FileName) + LowerCase('|' + mSymbol.QualifiedName + '|' +
          string.Join(',', mSymbol.ParamTypes));
        if not mSeen.ContainsKey(mKey) and mMatcher.Matches(mUnit, mSymbol, mHit) then
        begin
          mSeen.Add(mKey, True);
          mHit.Location.UnitName := mUnit.UnitName;
          mHit.Location.FileName := mUnit.SymbolFile(mSymbol);
          mHit.Location.Symbol := mSymbol;
          mHits.Add(mHit);
        end;
      end;
    end;
    mHits.Sort(TComparer<TSignatureHit>.Construct(CompareHits));
    Result := mHits.ToArray;
  finally
    mMatcher.Free;
    mSeen.Free;
    mHits.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Semantics.SignatureSearch', cTexts);

end.
