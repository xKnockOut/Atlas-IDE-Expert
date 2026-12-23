/// <summary>Findet strukturgleiche Rümpfe mit geänderten Namen oder Literalen (Typ-2-Klone,
/// --check-duplicates=structure, #3922).</summary>
/// <remarks>
/// Strukturgleiche Rümpfe (--check-duplicates=structure, #3922): eine kopierte Routine, deren lokale Namen,
/// Parameter oder Literale geändert sind (Typ-2-Klon wie bei PMD CPD mit --ignore-identifiers und --ignore-literals).
///
/// Normalisiert wird wie bei den wortgleichen Rümpfen (TDuplicateBodies.Normalized), zusätzlich:
/// - lokale Namen und Parameter (Parameter, lokale Variablen und Konstanten, Inline-Variablen, die Variable aus
///   "on E: Exception do", auch die lokaler Routinen und anonymer Methoden) werden zu Platzhaltern je erster
///   Verwendung: $0, $1, ...; ein Name hinter einem Punkt ist ein Mitglied und bleibt;
/// - Literale werden zu ihrem Typ: Zahlen zu #n, Strings und Zeichen zu #s (aneinanderhängende als eines).
/// Aufrufe fremder Routinen, Felder, Typen und Schlüsselwörter bleiben, sonst gäbe es zu viele Fehlalarme.
///
/// Nur eine Literal-Liste (#3989) ist keine Kopie: gleich lange Listen von Schaltern oder Beispielzeilen haben dieselbe
/// Form, aber nichts gemeinsam. Gemeint ist ein Rumpf aus genau einer Anweisung "Result := Wert" ohne Deklarationen,
/// deren Wert nur aus Literalen, Kommas, + und - besteht, entweder in [ ] oder in einem Array-Konstruktor
/// (TArray&lt;string&gt;.Create( )) oder ohne Klammern als Verkettung. Ein Aufruf, ein Name oder eine weitere Anweisung
/// macht daraus wieder einen gewöhnlichen Rumpf.</remarks>
unit Atlas.Common.Metrics.DuplicateShapes;

interface

uses
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree;

type
  /// <summary>Strukturgleiche Form eines Rumpfs.</summary>
  TBodyShape = record
    /// <summary>Normalisierte Token-Folge, getrennt durch #1.</summary>
    Text: string;
    /// <summary>Zahl der Token ohne Kommentare.</summary>
    Tokens: Integer;
    /// <summary>Lokale Namen und Parameter in der Reihenfolge ihrer ersten Verwendung (Platzhalter $0, $1, ...), in
    /// der Schreibweise dieser Verwendung.</summary>
    Names: TArray<string>;
    /// <summary>Der Rumpf ist nur eine Literal-Liste (Result := [..]) und gilt nicht als Kopie.</summary>
    LiteralList: Boolean;
  end;

  TDuplicateShapes = record
  public const
    /// <summary>Vorgabe für die Mindestgröße eines Rumpfs in Token (Einstellung minTokens).</summary>
    cMinTokens = 60;
  public
    /// <summary>Form von ATokens[AFirst..ALast], dem Rumpf der Routine ARoutine.</summary>
    class function Measure(ARoutine: TSyntaxNode; const ATokens: TArray<TPascalToken>; AFirst, ALast: Integer):
      TBodyShape; static;
    /// <summary>Zuordnung der Namen zweier Fassungen, nur geänderte: "AFileName -> APath, mStream -> mFile".
    /// </summary>
    class function Renamings(const AFrom, ATo: TArray<string>): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.Generics.Collections;

const
  cNumber = '#n';
  cString = '#s';

/// <summary>Namen aus Deklarationen unter ARoutine (Name ist bei mehreren "A,B").</summary>
procedure CollectLocals(ARoutine: TSyntaxNode; ALocals: TDictionary<string, Integer>);
var
  mNode: TSyntaxNode;
  mName: string;
begin
  for mNode in TSyntaxNode.PreOrder(ARoutine) do
  begin
    if mNode.Kind in [TSyntaxKind.Parameter, TSyntaxKind.VarDecl, TSyntaxKind.ConstDecl, TSyntaxKind.InlineVar,
      TSyntaxKind.InlineConst, TSyntaxKind.ExceptionHandler] then
    begin
      for mName in mNode.Name.Split([',']) do
      begin
        ALocals.AddOrSetValue(UpperCase(Trim(mName)), -1);
      end;
    end;
  end;
end;

type
  /// <summary>Zustand beim Normalisieren eines Rumpfs.</summary>
  TShapeWriter = record
    Locals: TDictionary<string, Integer>;
    Builder: TStringBuilder;
    Shape: TBodyShape;
    /// <summary>Text des vorigen Tokens ohne Kommentare.</summary>
    Previous: string;
    procedure Emit(const AText: string);
    /// <summary>Platzhalter eines lokalen Namens; '' für andere Bezeichner.</summary>
    function Placeholder(const AName: string): string;
    procedure Add(const AToken: TPascalToken);
  end;

{ TShapeWriter }

procedure TShapeWriter.Emit(const AText: string);
begin
  Builder.Append(AText).Append(#1);
  Inc(Shape.Tokens);
  Previous := AText;
end;

function TShapeWriter.Placeholder(const AName: string): string;
var
  mKey: string;
  mIndex: Integer;
begin
  mKey := UpperCase(AName);
  if (Previous = '.') or not Locals.TryGetValue(mKey, mIndex) then
  begin
    Exit('');
  end;
  if mIndex < 0 then
  begin
    mIndex := Length(Shape.Names);
    Shape.Names := Shape.Names + [AName];
    Locals[mKey] := mIndex;
  end;
  Result := '$' + IntToStr(mIndex);
end;

procedure TShapeWriter.Add(const AToken: TPascalToken);
var
  mText: string;
begin
  case AToken.Kind of
    TPascalTokenKind.Comment:
      Exit;
    TPascalTokenKind.Identifier:
      begin
        mText := Placeholder(AToken.Text);
        if mText = '' then
        begin
          mText := LowerCase(AToken.Text);
        end;
      end;
    TPascalTokenKind.Keyword, TPascalTokenKind.Directive:
      mText := LowerCase(AToken.Text);
    TPascalTokenKind.Number:
      mText := cNumber;
    TPascalTokenKind.StringLiteral, TPascalTokenKind.CharLiteral:
      begin
        // 'a'#13'b' ist ein Literal.
        if Previous = cString then
        begin
          Exit;
        end;
        mText := cString;
      end;
  else
    mText := AToken.Text;
  end;
  Emit(mText);
end;

/// <summary>AText ist ein Literal oder ein Zeichen zwischen Literalen der Liste.</summary>
function IsListItem(const AText: string): Boolean;
begin
  Result := (AText = cNumber) or (AText = cString) or (AText = ',') or (AText = '+') or (AText = '-');
end;

/// <summary>AParts[AFirst..ALast] sind nur Literale und Trenner, mindestens ein Literal.</summary>
function OnlyLiterals(const AParts: TArray<string>; AFirst, ALast: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  for mIndex := AFirst to ALast do
  begin
    if not IsListItem(AParts[mIndex]) then
    begin
      Exit(False);
    end;
    Result := Result or (AParts[mIndex] = cNumber) or (AParts[mIndex] = cString);
  end;
end;

/// <summary>AText ist ein Teil eines Typnamens wie TArray<string>.</summary>
function IsTypePart(const AText: string): Boolean;
begin
  Result := (AText <> '') and (CharInSet(AText[1], ['a'..'z', '_']) or (AText = '<') or (AText = '>') or
    (AText = '.') or (AText = ','));
end;

/// <summary>AParts[AFirst..AOpen - 1] ist "Typ.Create" vor der Klammer eines Array-Konstruktors.</summary>
function IsConstructorHead(const AParts: TArray<string>; AFirst, AOpen: Integer): Boolean;
var
  mIndex: Integer;
begin
  if (AOpen - AFirst < 3) or (AParts[AOpen - 1] <> 'create') or (AParts[AOpen - 2] <> '.') then
  begin
    Exit(False);
  end;
  for mIndex := AFirst to AOpen - 1 do
  begin
    if not IsTypePart(AParts[mIndex]) then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

/// <summary>Der Wert AParts[AFirst..ALast] ist eine Literal-Liste: [..], Typ.Create(..) oder eine Verkettung.
/// </summary>
function IsLiteralValue(const AParts: TArray<string>; AFirst, ALast: Integer): Boolean;
var
  mOpen: Integer;
begin
  if ALast < AFirst then
  begin
    Exit(False);
  end;
  if AParts[AFirst] = '[' then
  begin
    Exit((AParts[ALast] = ']') and OnlyLiterals(AParts, AFirst + 1, ALast - 1));
  end;
  if AParts[ALast] <> ')' then
  begin
    Exit(OnlyLiterals(AParts, AFirst, ALast));
  end;
  mOpen := AFirst;
  while (mOpen < ALast) and (AParts[mOpen] <> '(') do
  begin
    Inc(mOpen);
  end;
  Result := IsConstructorHead(AParts, AFirst, mOpen) and OnlyLiterals(AParts, mOpen + 1, ALast - 1);
end;

const
  cListStart = 'begin'#1'result'#1':='#1;

/// <summary>Die normalisierte Form AText ist "begin Result := Literal-Liste; end;".</summary>
function IsLiteralList(const AText: string): Boolean;
var
  mParts: TArray<string>;
  mLast: Integer;
begin
  // Vorab billig prüfen, damit gewöhnliche Rümpfe nicht zerlegt werden.
  if not AText.StartsWith(cListStart) then
  begin
    Exit(False);
  end;
  mParts := AText.Split([#1]);
  mLast := High(mParts);
  // Hinter dem letzten Trenner steht ein leerer Teil.
  if (mLast >= 0) and (mParts[mLast] = '') then
  begin
    Dec(mLast);
  end;
  if (mLast >= 0) and (mParts[mLast] = ';') then
  begin
    Dec(mLast);
  end;
  if (mLast < 0) or (mParts[mLast] <> 'end') then
  begin
    Exit(False);
  end;
  Dec(mLast);
  if mParts[mLast] = ';' then
  begin
    Dec(mLast);
  end;
  Result := IsLiteralValue(mParts, 3, mLast);
end;

{ TDuplicateShapes }

class function TDuplicateShapes.Measure(ARoutine: TSyntaxNode; const ATokens: TArray<TPascalToken>; AFirst,
  ALast: Integer): TBodyShape;
var
  mWriter: TShapeWriter;
  mIndex: Integer;
begin
  mWriter := Default(TShapeWriter);
  mWriter.Locals := TDictionary<string, Integer>.Create;
  try
    mWriter.Builder := TStringBuilder.Create;
    try
      CollectLocals(ARoutine, mWriter.Locals);
      for mIndex := AFirst to ALast do
      begin
        mWriter.Add(ATokens[mIndex]);
      end;
      Result := mWriter.Shape;
      Result.Text := mWriter.Builder.ToString;
      Result.LiteralList := IsLiteralList(Result.Text);
    finally
      mWriter.Builder.Free;
    end;
  finally
    mWriter.Locals.Free;
  end;
end;

class function TDuplicateShapes.Renamings(const AFrom, ATo: TArray<string>): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to Min(High(AFrom), High(ATo)) do
  begin
    if SameText(AFrom[mIndex], ATo[mIndex]) then
    begin
      Continue;
    end;
    if Result <> '' then
    begin
      Result := Result + ', ';
    end;
    Result := Result + AFrom[mIndex] + ' -> ' + ATo[mIndex];
  end;
end;

end.
