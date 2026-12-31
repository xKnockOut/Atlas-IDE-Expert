/// <summary>Gemeinsame Hilfen der Typregeln: Kopf einer Routine, Bereiche und Text von Knoten.</summary>
/// <remarks>
/// Gemeinsame Hilfen der Regeln aus TypeRestrictions (Operators, Generics, TypeRestrictionViolated, Attributes,
/// TypeInfo): Kopf einer Routine (TRoutineHead), Bereiche und Text von Knoten und Token. Die Typdeklarationen der Datei
/// stehen in TypeRestrictions.FileTypes.
/// </remarks>
unit Rules.Internals.Builtin.TypeRestrictions.Heads;

interface

uses
  System.SysUtils,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Documents.Contract;

type
  /// <summary>Kopf einer Routine aus Syntaxbaum und Token: Schlüsselwort, class, Parameter, Ergebnis.</summary>
  TRoutineHead = record
    Header: TSyntaxNode;
    /// <summary>procedure, function, constructor, destructor oder operator in Kleinbuchstaben.</summary>
    Keyword: string;
    /// <summary>Steht class davor (class procedure, class operator, class constructor)?</summary>
    IsClass: Boolean;
    /// <summary>Parameter-Knoten in Reihenfolge (ein Knoten kann mehrere Namen tragen).</summary>
    Parameters: TArray<TSyntaxNode>;
    /// <summary>Ergebnistyp oder nil.</summary>
    ResultType: TSyntaxNode;
    /// <summary>Typparameter der Routine oder nil.</summary>
    GenericParams: TSyntaxNode;
    /// <summary>Kopf aus dem Knoten AHeader (RoutineHeader) mit den Token der Datei.</summary>
    class function Read(const ATokens: TArray<TPascalToken>; AHeader: TSyntaxNode): TRoutineHead; static;
    /// <summary>Zahl der Parameternamen ("A, B: T" zählt zwei).</summary>
    function ParameterCount: Integer;
    /// <summary>Trägt der Kopf die Direktive (virtual, static, inline …)?</summary>
    function HasDirective(const AName: string): Boolean;
    /// <summary>Knoten der Direktive oder nil.</summary>
    function Directive(const AName: string): TSyntaxNode;
  end;

/// <summary>Name des Typs, zu dem der Mitglieds-Kopf AHeader gehört ('' ohne).</summary>
function ContainerName(AHeader: TSyntaxNode): string;
/// <summary>Token des Namens im Kopf (bei TFoo.Bar das von Bar); -1 ohne.</summary>
function NameToken(const ATokens: TArray<TPascalToken>; AHeader: TSyntaxNode): Integer;
/// <summary>Bereich des Tokens AToken.</summary>
function TokenRange(const AToken: TPascalToken): TTextRange;
/// <summary>Bereich des Knotens ANode.</summary>
function NodeRange(ANode: TSyntaxNode): TTextRange;
/// <summary>Bereich des Namens im Kopf AHeader (NameToken), ohne Namen der ganze Knoten.</summary>
function HeaderNameRange(const ATokens: TArray<TPascalToken>; AHeader: TSyntaxNode): TTextRange;
/// <summary>Text eines Knotens in einer Zeile, ohne doppelte Leerzeichen, für Meldungen.</summary>
function OneLine(const AText: string; ANode: TSyntaxNode): string;
/// <summary>Text eines Knotens ohne Zeilenumbrüche und doppelte Leerzeichen, für Vergleiche.</summary>
function Squeezed(const AText: string; ANode: TSyntaxNode): string;
/// <summary>Rümpfe AQualified (TFoo.Bar, auch TAussen.TFoo.Bar) mit gleicher Parameterliste und gleichem
/// Ergebnis wie AHead.</summary>
function ImplementationHeads(const AText: string; const ATokens: TArray<TPascalToken>; ARoot: TSyntaxNode;
  const AQualified: string; const AHead: TRoutineHead): TArray<TRoutineHead>;

implementation

uses
  System.StrUtils,
  Atlas.Common.Pascal.RoutineBody,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Text.Lines;

/// <summary>Kinder vom Typ Parameter unter AParameters in Reihenfolge.</summary>
function ParameterNodes(AParameters: TSyntaxNode): TArray<TSyntaxNode>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to AParameters.ChildCount - 1 do
  begin
    if AParameters[mIndex].Kind = TSyntaxKind.Parameter then
    begin
      Result := Result + [AParameters[mIndex]];
    end;
  end;
end;

{ TRoutineHead }

class function TRoutineHead.Read(const ATokens: TArray<TPascalToken>; AHeader: TSyntaxNode): TRoutineHead;
var
  mIndex: Integer;
  mChild: TSyntaxNode;
begin
  Result := Default(TRoutineHead);
  Result.Header := AHeader;
  mIndex := TRoutineBody.TokenAt(ATokens, AHeader.StartOffset);
  while (mIndex < Length(ATokens)) and (ATokens[mIndex].Kind in [TPascalTokenKind.Comment,
    TPascalTokenKind.Directive]) do
  begin
    Inc(mIndex);
  end;
  if (mIndex < Length(ATokens)) and SameText(ATokens[mIndex].Text, 'class') then
  begin
    Result.IsClass := True;
    mIndex := NextCodeAfter(ATokens, mIndex);
  end;
  if (mIndex >= 0) and (mIndex < Length(ATokens)) then
  begin
    Result.Keyword := LowerCase(ATokens[mIndex].Text);
  end;
  for mIndex := 0 to AHeader.ChildCount - 1 do
  begin
    mChild := AHeader[mIndex];
    case mChild.Kind of
      TSyntaxKind.Parameters:
        Result.Parameters := Result.Parameters + ParameterNodes(mChild);
      TSyntaxKind.TypeReference:
        Result.ResultType := mChild;
      TSyntaxKind.GenericParams:
        if Result.GenericParams = nil then
        begin
          Result.GenericParams := mChild;
        end;
    else
      // Übrige Werte bewusst ohne Wirkung.
    end;
  end;
end;

function TRoutineHead.ParameterCount: Integer;
var
  mParameter: TSyntaxNode;
begin
  Result := 0;
  for mParameter in Parameters do
  begin
    Inc(Result, Length(SplitString(mParameter.Name, ',')));
  end;
end;

function TRoutineHead.HasDirective(const AName: string): Boolean;
begin
  Result := Directive(AName) <> nil;
end;

function TRoutineHead.Directive(const AName: string): TSyntaxNode;
var
  mIndex: Integer;
begin
  for mIndex := 0 to Header.ChildCount - 1 do
  begin
    if (Header[mIndex].Kind = TSyntaxKind.Directive) and SameText(Header[mIndex].Name, AName) then
    begin
      Exit(Header[mIndex]);
    end;
  end;
  Result := nil;
end;

/// <summary>Name des Typs, zu dem der Mitglieds-Kopf AHeader gehört ('' ohne).</summary>
function ContainerName(AHeader: TSyntaxNode): string;
begin
  Result := '';
  if (AHeader.Parent <> nil) and (AHeader.Parent.Parent <> nil) and
    (AHeader.Parent.Parent.Kind = TSyntaxKind.TypeDecl) then
  begin
    Result := AHeader.Parent.Parent.Name;
  end;
end;

/// <summary>Token des Namens im Kopf (bei TFoo.Bar das von Bar); -1 ohne.</summary>
function NameToken(const ATokens: TArray<TPascalToken>; AHeader: TSyntaxNode): Integer;
var
  mIndex, mLast: Integer;
  mName: string;
begin
  mName := AHeader.Name;
  if LastDelimiter('.', mName) > 0 then
  begin
    mName := Copy(mName, LastDelimiter('.', mName) + 1, MaxInt);
  end;
  mLast := -1;
  mIndex := TRoutineBody.TokenAt(ATokens, AHeader.StartOffset);
  while (mIndex < Length(ATokens)) and (ATokens[mIndex].Offset < AHeader.EndOffset) do
  begin
    if ATokens[mIndex].IsSymbol('(') or ATokens[mIndex].IsSymbol(':') or ATokens[mIndex].IsSymbol(';') or
      ATokens[mIndex].IsSymbol('<') then
    begin
      Break;
    end;
    if SameText(ATokens[mIndex].Text, mName) then
    begin
      mLast := mIndex;
    end;
    Inc(mIndex);
  end;
  Result := mLast;
end;

function TokenRange(const AToken: TPascalToken): TTextRange;
begin
  Result := TTextRange.Create(AToken.StartPos, AToken.EndPos);
end;

function NodeRange(ANode: TSyntaxNode): TTextRange;
begin
  Result := TTextRange.Create(ANode.StartPos, ANode.EndPos);
end;

function HeaderNameRange(const ATokens: TArray<TPascalToken>; AHeader: TSyntaxNode): TTextRange;
var
  mAt: Integer;
begin
  mAt := NameToken(ATokens, AHeader);
  if mAt >= 0 then
  begin
    Result := TokenRange(ATokens[mAt]);
  end
  else
  begin
    Result := NodeRange(AHeader);
  end;
end;

/// <summary>Text eines Knotens in einer Zeile, ohne doppelte Leerzeichen, für Meldungen.</summary>
function OneLine(const AText: string; ANode: TSyntaxNode): string;
var
  mText: string;
begin
  if ANode = nil then
  begin
    Exit('');
  end;
  mText := TRoutineBody.TextOf(AText, ANode);
  mText := TTextLines.NormalizeLineBreaks(mText, ' ');
  while Pos('  ', mText) > 0 do
  begin
    mText := StringReplace(mText, '  ', ' ', [rfReplaceAll]);
  end;
  Result := Trim(mText);
end;

/// <summary>Text eines Knotens ohne Zeilenumbrüche und doppelte Leerzeichen, für Vergleiche.</summary>
function Squeezed(const AText: string; ANode: TSyntaxNode): string;
begin
  Result := LowerCase(OneLine(AText, ANode));
end;

/// <summary>Rümpfe AQualified (TFoo.Bar, auch TAussen.TFoo.Bar) mit gleicher Parameterliste und gleichem
/// Ergebnis wie AHead.</summary>
function ImplementationHeads(const AText: string; const ATokens: TArray<TPascalToken>; ARoot: TSyntaxNode;
  const AQualified: string; const AHead: TRoutineHead): TArray<TRoutineHead>;
var
  mFound: TArray<TRoutineHead>;
  mParams, mResultText: string;
begin
  mFound := nil;
  mParams := Squeezed(AText, AHead.Header.FindChild(TSyntaxKind.Parameters));
  mResultText := Squeezed(AText, AHead.ResultType);
  ARoot.Walk(
    function(ANode: TSyntaxNode): Boolean
    var
      Head: TRoutineHead;
    begin
      Result := ANode.Kind <> TSyntaxKind.RoutineHeader;
      if (ANode.Kind = TSyntaxKind.RoutineHeader) and (ANode.Parent <> nil) and
        (ANode.Parent.Kind = TSyntaxKind.RoutineDecl) and (SameText(ANode.Name, AQualified) or
        EndsText('.' + AQualified, ANode.Name)) then
      begin
        Head := TRoutineHead.Read(ATokens, ANode);
        if (Squeezed(AText, ANode.FindChild(TSyntaxKind.Parameters)) = mParams) and
          (Squeezed(AText, Head.ResultType) = mResultText) then
        begin
          mFound := mFound + [Head];
        end;
      end;
    end);
  Result := mFound;
end;

end.
