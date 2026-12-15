unit Atlas.Common.Metrics.DuplicateShapes;

// Strukturgleiche Rümpfe (--check-duplicates=structure, #3922): eine kopierte Routine, deren lokale Namen,
// Parameter oder Literale geändert sind (Typ-2-Klon wie bei PMD CPD mit --ignore-identifiers und --ignore-literals).
//
// Normalisiert wird wie bei den wortgleichen Rümpfen (TDuplicateBodies.Normalized), zusätzlich:
// - lokale Namen und Parameter (Parameter, lokale Variablen und Konstanten, Inline-Variablen, auch die lokaler
//   Routinen und anonymer Methoden) werden zu Platzhaltern je erster Verwendung: $0, $1, ...; ein Name hinter einem
//   Punkt ist ein Mitglied und bleibt;
// - Literale werden zu ihrem Typ: Zahlen zu #n, Strings und Zeichen zu #s (aneinanderhängende als eines).
// Aufrufe fremder Routinen, Felder, Typen und Schlüsselwörter bleiben, sonst gäbe es zu viele Fehlalarme.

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
  end;

  TDuplicateShapes = record
  public const
    /// <summary>Vorgabe für die Mindestgröße eines Rumpfs in Token (Einstellung minTokens).</summary>
    cMinTokens = 50;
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
      TSyntaxKind.InlineConst] then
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
