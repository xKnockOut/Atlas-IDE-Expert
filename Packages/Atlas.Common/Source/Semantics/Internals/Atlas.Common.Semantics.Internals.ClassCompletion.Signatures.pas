/// <summary>Zerlegt Methodenköpfe für die Klassenvervollständigung und gleicht Überladungen und Standardwerte
/// ab.</summary>
/// <remarks>
/// Köpfe von Methoden für die Klassenvervollständigung (Semantics.ClassCompletion): Bereich und Text hinter dem
/// Methodennamen, ohne Kommentare und bedingte Übersetzung (#1324) zerlegt in Parameter, Ergebnistyp und
/// Direktiven (TSignatureShape), Nähe zweier Köpfe bei Überladungen (#996) und das Angleichen der Standardwerte
/// zwischen Deklaration und Rumpf (#100).</remarks>
unit Atlas.Common.Semantics.Internals.ClassCompletion.Signatures;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.Contract;

type
  TCompletionSignatures = class abstract
  public
    /// <summary>Bereich und Text hinter dem Methodennamen bis vor das erste ";" außerhalb von Klammern,
    /// z. B. "(const A: Integer): Boolean".</summary>
    class function Tail(ATree: TSyntaxTree; const AText: string; const ASymbol: TIndexSymbol;
      out ARange: TTextRange; out ATail: string): Boolean; static;
    /// <summary>Kopf der Deklaration für den Rumpf: Standardwerte entfallen.</summary>
    class function WithoutDefaults(const ATail: string): string; static;
    /// <summary>Kopf des Rumpfs für die Deklaration; Standardwerte der alten Deklaration bleiben
    /// bei gleichnamigen Parametern erhalten.</summary>
    class function WithDefaultsOf(const ABodyTail, ADeclTail: string): string; static;
    /// <summary>Nähe zweier Köpfe für die Zuordnung bei Überladungen; höher = ähnlicher.</summary>
    class function Closeness(const ADeclaration, ABody: TSignatureShape): Integer; static;
    /// <summary>Zerlegt den Kopf der Methode ASymbol; ALines sind die Zeilen von AText.</summary>
    class function ShapeOf(ATree: TSyntaxTree; const AText: string; const ALines: TArray<string>;
      const ASymbol: TIndexSymbol; out AShape: TSignatureShape): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.RoutineSignatures,
  Atlas.Common.Pascal.MethodText;

const
  // Bedingte Übersetzung im Kopf einer Methode (#1324).
  cConditionalDirectives: array[0..7] of string = ('IF', 'IFDEF', 'IFNDEF', 'IFOPT', 'ELSE', 'ELSEIF', 'ENDIF',
    'IFEND');

type
  /// <summary>Kopf hinter dem Methodennamen bis vor das erste ";" außerhalb von Klammern.</summary>
  TSignatureTail = record
    Range: TTextRange;
    /// <summary>"(const A: Integer): Boolean".</summary>
    Text: string;
    NameToken: Integer;
    LastToken: Integer;
  end;

/// <summary>Spitze Klammern auf Klammerebene 0: Constraints der Typparameter enthalten ";" (&lt;TI: IInterface;
/// TC: class&gt;, #1325). True beim ";", das den Kopf beendet.</summary>
function AngleStep(const AToken: TPascalToken; var AAngles: Integer): Boolean;
begin
  Result := False;
  if AToken.IsSymbol('<') then
  begin
    Inc(AAngles);
  end
  else if (AAngles > 0) and AToken.IsSymbol('>') then
  begin
    Dec(AAngles);
  end
  else
  begin
    Result := (AAngles = 0) and AToken.IsSymbol(';');
  end;
end;

/// <summary>Zählt Klammern mit; True beim ";", das den Kopf beendet.</summary>
function EndsTail(const AToken: TPascalToken; var ADepth, AAngles: Integer): Boolean;
begin
  Result := False;
  if AToken.IsSymbol('(') or AToken.IsSymbol('[') then
  begin
    Inc(ADepth);
  end
  else if AToken.IsSymbol(')') or AToken.IsSymbol(']') then
  begin
    Dec(ADepth);
  end
  else if ADepth = 0 then
  begin
    Result := AngleStep(AToken, AAngles);
  end;
end;

/// <summary>Letztes Token des Kopfes hinter dem Namen an AName (ohne Kommentare); -1 ohne.</summary>
function TailEnd(const ATokens: TArray<TPascalToken>; AName: Integer): Integer;
var
  mIndex, mDepth, mAngles: Integer;
begin
  Result := -1;
  mDepth := 0;
  mAngles := 0;
  for mIndex := AName + 1 to High(ATokens) do
  begin
    if ATokens[mIndex].Kind = TPascalTokenKind.Comment then
    begin
      Continue;
    end;
    if EndsTail(ATokens[mIndex], mDepth, mAngles) then
    begin
      Break;
    end;
    Result := mIndex;
  end;
end;

/// <summary>Bereich und Text hinter dem Methodennamen bis vor das erste ";" außerhalb von Klammern,
/// z. B. "(const A: Integer): Boolean".</summary>
function SignatureTail(ATree: TSyntaxTree; const AText: string; const ASymbol: TIndexSymbol;
  out ATail: TSignatureTail): Boolean;
var
  mTokens: TArray<TPascalToken>;
  mStartOffset: Integer;
begin
  ATail := Default(TSignatureTail);
  ATail.LastToken := -1;
  mTokens := ATree.Tokens;
  ATail.NameToken := TMethodText.TokenEndingAt(mTokens, ASymbol.SelectionRange.EndPos);
  if ATail.NameToken >= 0 then
  begin
    ATail.LastToken := TailEnd(mTokens, ATail.NameToken);
  end;
  Result := ATail.LastToken >= 0;
  if Result then
  begin
    mStartOffset := mTokens[ATail.NameToken].Offset + Length(mTokens[ATail.NameToken].Text);
    ATail.Range := TTextRange.Create(mTokens[ATail.NameToken].EndPos, mTokens[ATail.LastToken].EndPos);
    ATail.Text := Copy(AText, mStartOffset + 1, mTokens[ATail.LastToken].Offset +
      Length(mTokens[ATail.LastToken].Text) - mStartOffset);
  end;
end;

class function TCompletionSignatures.Tail(ATree: TSyntaxTree; const AText: string; const ASymbol: TIndexSymbol;
  out ARange: TTextRange; out ATail: string): Boolean;
var
  mTail: TSignatureTail;
begin
  Result := SignatureTail(ATree, AText, ASymbol, mTail);
  ARange := mTail.Range;
  ATail := mTail.Text;
end;

/// <summary>Text der Token AFirst..ALast ohne Kommentare und Direktiven (#1324): {Do not Localize}, {%H-} oder
/// //FI W521 gehören nicht zum Kopf. Leerraum oder ein weggelassenes Token zwischen zwei Token wird ein Leerzeichen.
/// AConditional: Darunter steht {$IF…}, {$ELSE…} oder {$ENDIF}; welche Teile gelten, hängt dann von der
/// Übersetzung ab.</summary>
function CleanTail(const ATokens: TArray<TPascalToken>; AFirst, ALast: Integer; out AConditional: Boolean): string;
var
  mIndex, mEnd: Integer;
  mGap: Boolean;
begin
  Result := '';
  AConditional := False;
  mGap := False;
  mEnd := -1;
  for mIndex := AFirst to ALast do
  begin
    if ATokens[mIndex].Kind in [TPascalTokenKind.Comment, TPascalTokenKind.Directive] then
    begin
      if (ATokens[mIndex].Kind = TPascalTokenKind.Directive) and
        MatchText(TPascalLexer.DirectiveName(ATokens[mIndex].Text), cConditionalDirectives) then
      begin
        AConditional := True;
      end;
      mGap := True;
      Continue;
    end;
    if (Result <> '') and (mGap or (ATokens[mIndex].Offset > mEnd)) then
    begin
      Result := Result + ' ';
    end;
    Result := Result + ATokens[mIndex].Text;
    mEnd := ATokens[mIndex].Offset + Length(ATokens[mIndex].Text);
    mGap := False;
  end;
end;

/// <summary>AText ohne Attribute in eckigen Klammern: "const [ref] A" → "const A" (#1324).</summary>
function WithoutAttributes(const AText: string): string;
var
  mIndex, mDepth: Integer;
begin
  Result := '';
  mDepth := 0;
  for mIndex := 1 to Length(AText) do
  begin
    if AText[mIndex] = '[' then
    begin
      Inc(mDepth);
    end
    else if AText[mIndex] = ']' then
    begin
      if mDepth > 0 then
      begin
        Dec(mDepth);
      end;
      Result := Result + ' ';
    end
    else if mDepth = 0 then
    begin
      Result := Result + AText[mIndex];
    end;
  end;
  Result := Trim(Result);
  while Pos('  ', Result) > 0 do
  begin
    Result := StringReplace(Result, '  ', ' ', [rfReplaceAll]);
  end;
end;

/// <summary>+1 für "(" und "[", -1 für ")" und "]", sonst 0.</summary>
function BracketDelta(AChar: Char): Integer;
begin
  Result := 0;
  if CharInSet(AChar, ['(', '[']) then
  begin
    Result := 1;
  end
  else if CharInSet(AChar, [')', ']']) then
  begin
    Result := -1;
  end;
end;

/// <summary>Ein Zeichen der Parameterliste außerhalb von Strings: zählt Klammern und schließt Gruppen ab. True,
/// wenn die Liste an AIndex endet.</summary>
function SplitStep(const ATail: string; AIndex: Integer; var ADepth, AStart: Integer;
  var AGroups: TArray<string>): Boolean;
var
  mGroup: string;
begin
  ADepth := ADepth + BracketDelta(ATail[AIndex]);
  mGroup := Trim(Copy(ATail, AStart, AIndex - AStart));
  Result := (ADepth = 0) and (BracketDelta(ATail[AIndex]) < 0);
  if Result and (mGroup <> '') then
  begin
    AGroups := AGroups + [mGroup];
  end
  else if (ADepth = 1) and (ATail[AIndex] = ';') then
  begin
    AGroups := AGroups + [mGroup];
    AStart := AIndex + 1;
  end;
end;

/// <summary>Zerlegt "(A: Integer = 1; const B: string): Boolean" in Parametergruppen und den Rest.</summary>
function SplitParameters(const ATail: string; out AGroups: TArray<string>; out AAfter: string): Boolean;
var
  mIndex, mDepth, mStart: Integer;
  mQuoted: Boolean;
  mTail: string;
begin
  AGroups := nil;
  mTail := Trim(ATail);
  AAfter := mTail;
  Result := (mTail <> '') and (mTail[1] = '(');
  mDepth := 0;
  mQuoted := False;
  mStart := 2;
  mIndex := 1;
  while Result and (mIndex <= Length(mTail)) do
  begin
    if mTail[mIndex] = '''' then
    begin
      mQuoted := not mQuoted;
    end
    else if not mQuoted and SplitStep(mTail, mIndex, mDepth, mStart, AGroups) then
    begin
      AAfter := Copy(mTail, mIndex + 1, MaxInt);
      Exit;
    end;
    Inc(mIndex);
  end;
  Result := False;
end;

/// <summary>Position des "=" eines Standardwerts in AGroup, 0 ohne.</summary>
function DefaultPos(const AGroup: string): Integer;
var
  mIndex, mDepth: Integer;
  mQuoted: Boolean;
begin
  mDepth := 0;
  mQuoted := False;
  for mIndex := 1 to Length(AGroup) do
  begin
    if AGroup[mIndex] = '''' then
    begin
      mQuoted := not mQuoted;
    end;
    if mQuoted then
    begin
      Continue;
    end;
    case AGroup[mIndex] of
      '(', '[', '<':
        Inc(mDepth);
      ')', ']', '>':
        Dec(mDepth);
      '=':
        if mDepth = 0 then
        begin
          Exit(mIndex);
        end;
    end;
  end;
  Result := 0;
end;

/// <summary>Namen einer Parametergruppe in Kleinbuchstaben ohne const/var/out, z. B. "a,b".</summary>
function GroupNames(const AGroup: string): string;
const
  cModifiers: array[0..3] of string = ('constref', 'const', 'var', 'out');
var
  mColon, mIndex: Integer;
  mNames: string;
begin
  mColon := Pos(':', AGroup);
  if mColon = 0 then
  begin
    mNames := AGroup;
  end
  else
  begin
    mNames := Copy(AGroup, 1, mColon - 1);
  end;
  mNames := LowerCase(Trim(mNames));
  // Attribute wie [ref] stehen vor den Namen, auch hinter dem Modifizierer: const [ref] A (#1324).
  mNames := WithoutAttributes(mNames);
  for mIndex := 0 to High(cModifiers) do
  begin
    if Pos(cModifiers[mIndex] + ' ', mNames) = 1 then
    begin
      mNames := Trim(Copy(mNames, Length(cModifiers[mIndex]) + 1, MaxInt));
      Break;
    end;
  end;
  Result := StringReplace(StringReplace(mNames, ' ', '', [rfReplaceAll]), #9, '', [rfReplaceAll]);
end;

function JoinGroups(const AGroups: TArray<string>; const AAfter: string): string;
var
  mIndex: Integer;
begin
  Result := '(';
  for mIndex := 0 to High(AGroups) do
  begin
    if mIndex > 0 then
    begin
      Result := Result + '; ';
    end;
    Result := Result + AGroups[mIndex];
  end;
  Result := Result + ')' + AAfter;
end;

class function TCompletionSignatures.WithoutDefaults(const ATail: string): string;
var
  mGroups: TArray<string>;
  mAfter: string;
  mIndex, mEquals: Integer;
begin
  if not SplitParameters(ATail, mGroups, mAfter) then
  begin
    Exit(TrimLeft(ATail));
  end;
  for mIndex := 0 to High(mGroups) do
  begin
    mEquals := DefaultPos(mGroups[mIndex]);
    if mEquals > 0 then
    begin
      mGroups[mIndex] := TrimRight(Copy(mGroups[mIndex], 1, mEquals - 1));
    end;
  end;
  Result := JoinGroups(mGroups, mAfter);
end;

class function TCompletionSignatures.WithDefaultsOf(const ABodyTail, ADeclTail: string): string;
var
  mGroups, mOld: TArray<string>;
  mAfter, mOldAfter: string;
  mIndex, mInner, mEquals: Integer;
begin
  if not SplitParameters(ABodyTail, mGroups, mAfter) then
  begin
    Exit(TrimLeft(ABodyTail));
  end;
  if SplitParameters(ADeclTail, mOld, mOldAfter) then
  begin
    for mIndex := 0 to High(mGroups) do
    begin
      for mInner := 0 to High(mOld) do
      begin
        mEquals := DefaultPos(mOld[mInner]);
        if (mEquals > 0) and (DefaultPos(mGroups[mIndex]) = 0) and
          (GroupNames(mGroups[mIndex]) = GroupNames(Copy(mOld[mInner], 1, mEquals - 1))) then
        begin
          mGroups[mIndex] := mGroups[mIndex] + ' ' + Trim(Copy(mOld[mInner], mEquals, MaxInt));
        end;
      end;
    end;
  end;
  Result := JoinGroups(mGroups, mAfter);
end;

const
  cModifiers: array[0..3] of string = ('constref', 'const', 'var', 'out');
  cKinds: array[0..4] of string = ('constructor', 'destructor', 'operator', 'function', 'procedure');

/// <summary>Parameter einer Gruppe "const A, B: string = ''" einzeln.</summary>
function GroupParameters(const AGroup: string): TArray<TShapeParameter>;
var
  mGroup, mNames, mTypeName, mModifier, mName: string;
  mEquals, mColon, mSpace: Integer;
  mParameter: TShapeParameter;
begin
  Result := nil;
  mGroup := AGroup;
  mEquals := DefaultPos(mGroup);
  if mEquals > 0 then
  begin
    mGroup := Copy(mGroup, 1, mEquals - 1);
  end;
  mColon := Pos(':', mGroup);
  if mColon > 0 then
  begin
    mNames := Trim(Copy(mGroup, 1, mColon - 1));
    mTypeName := Trim(Copy(mGroup, mColon + 1, MaxInt));
  end
  else
  begin
    mNames := Trim(mGroup);
    mTypeName := '';
  end;
  // Attribute wie [ref] stehen vor den Namen, auch hinter dem Modifizierer: const [ref] A (#1324).
  mNames := WithoutAttributes(mNames);
  mModifier := '';
  mSpace := Pos(' ', mNames);
  if (mSpace > 0) and MatchText(Copy(mNames, 1, mSpace - 1), cModifiers) then
  begin
    mModifier := LowerCase(Copy(mNames, 1, mSpace - 1));
    mNames := Trim(Copy(mNames, mSpace + 1, MaxInt));
  end;
  while Pos('  ', mTypeName) > 0 do
  begin
    mTypeName := StringReplace(mTypeName, '  ', ' ', [rfReplaceAll]);
  end;
  for mName in TRoutineSignatures.SplitTopLevel(mNames, ',') do
  begin
    mParameter.Modifier := mModifier;
    mParameter.Name := Trim(mName);
    mParameter.TypeName := mTypeName;
    Result := Result + [mParameter];
  end;
end;

function SameTypeName(const A, B: string): Boolean;
begin
  Result := SameText(StringReplace(A, ' ', '', [rfReplaceAll]), StringReplace(B, ' ', '', [rfReplaceAll]));
end;

class function TCompletionSignatures.Closeness(const ADeclaration, ABody: TSignatureShape): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  if Length(ADeclaration.Parameters) = Length(ABody.Parameters) then
  begin
    Inc(Result, 100);
  end;
  for mIndex := 0 to Min(High(ADeclaration.Parameters), High(ABody.Parameters)) do
  begin
    if SameTypeName(ADeclaration.Parameters[mIndex].TypeName, ABody.Parameters[mIndex].TypeName) then
    begin
      Inc(Result, 10);
    end;
    if SameText(ADeclaration.Parameters[mIndex].Name, ABody.Parameters[mIndex].Name) then
    begin
      Inc(Result, 5);
    end;
    if ADeclaration.Parameters[mIndex].Modifier = ABody.Parameters[mIndex].Modifier then
    begin
      Inc(Result, 1);
    end;
  end;
  if SameTypeName(ADeclaration.ResultType, ABody.ResultType) then
  begin
    Inc(Result, 3);
  end;
  if ADeclaration.Kind = ABody.Kind then
  begin
    Inc(Result, 3);
  end;
end;

/// <summary>Überspringt Kommentare ab AIndex.</summary>
procedure SkipComments(const ATokens: TArray<TPascalToken>; var AIndex: Integer);
begin
  while (AIndex <= High(ATokens)) and (ATokens[AIndex].Kind = TPascalTokenKind.Comment) do
  begin
    Inc(AIndex);
  end;
end;

/// <summary>Überspringt die Argumente einer Direktive wie message WM_PAINT oder deprecated 'Grund' bis vor ihr
/// ";".</summary>
procedure SkipDirectiveArguments(const ATokens: TArray<TPascalToken>; var AIndex: Integer);
var
  mDepth: Integer;
begin
  mDepth := 0;
  while (AIndex < High(ATokens)) and not ((mDepth = 0) and ATokens[AIndex + 1].IsSymbol(';')) do
  begin
    if ATokens[AIndex].IsSymbol('(') then
    begin
      Inc(mDepth);
    end
    else if ATokens[AIndex].IsSymbol(')') then
    begin
      Dec(mDepth);
    end;
    Inc(AIndex);
  end;
end;

/// <summary>Direktiven hinter dem Kopf, der an AEnd endet: "; overload; stdcall;". Merkt die Aufrufkonvention.
/// </summary>
procedure ReadShapeDirectives(const ATokens: TArray<TPascalToken>; const AEnd: TTextPosition;
  var AShape: TSignatureShape);
var
  mIndex: Integer;
begin
  mIndex := TMethodText.TokenEndingAt(ATokens, AEnd);
  if mIndex < 0 then
  begin
    Exit;
  end;
  Inc(mIndex);
  SkipComments(ATokens, mIndex);
  while (mIndex <= High(ATokens)) and ATokens[mIndex].IsSymbol(';') do
  begin
    Inc(mIndex);
    SkipComments(ATokens, mIndex);
    if (mIndex > High(ATokens)) or not (TMethodText.IsConvention(ATokens[mIndex].Text) or
      TMethodText.IsDirective(ATokens[mIndex].Text)) then
    begin
      Break;
    end;
    if TMethodText.IsConvention(ATokens[mIndex].Text) then
    begin
      AShape.Convention := LowerCase(ATokens[mIndex].Text);
      AShape.ConventionRange := TTextRange.Create(ATokens[mIndex].StartPos, ATokens[mIndex].EndPos);
    end;
    SkipDirectiveArguments(ATokens, mIndex);
    Inc(mIndex);
    SkipComments(ATokens, mIndex);
  end;
end;

/// <summary>Art der Routine im Kopf AHeader (constructor, function …); '' ohne.</summary>
function KindOfHeader(const AHeader: string): string;
var
  mWord: string;
begin
  for mWord in cKinds do
  begin
    if TMethodText.HasWord(AHeader, mWord) then
    begin
      Exit(mWord);
    end;
  end;
  Result := '';
end;

class function TCompletionSignatures.ShapeOf(ATree: TSyntaxTree; const AText: string; const ALines: TArray<string>;
  const ASymbol: TIndexSymbol; out AShape: TSignatureShape): Boolean;
var
  mTail: TSignatureTail;
  mText, mAfter, mGroup, mRest: string;
  mGroups: TArray<string>;
begin
  AShape := Default(TSignatureShape);
  Result := SignatureTail(ATree, AText, ASymbol, mTail);
  if not Result then
  begin
    Exit;
  end;
  // Verglichen wird der Kopf ohne Kommentare und Direktiven (#1324).
  mText := CleanTail(ATree.Tokens, mTail.NameToken + 1, mTail.LastToken, AShape.Conditional);
  AShape.Kind := KindOfHeader(TRoutineSignatures.Head(ASymbol.Range.OneLineIn(ALines), mRest));
  if SplitParameters(mText, mGroups, mAfter) then
  begin
    for mGroup in mGroups do
    begin
      AShape.Parameters := AShape.Parameters + GroupParameters(mGroup);
    end;
  end;
  mAfter := Trim(mAfter);
  if StartsStr(':', mAfter) then
  begin
    AShape.ResultType := Trim(Copy(mAfter, 2, MaxInt));
  end;
  ReadShapeDirectives(ATree.Tokens, mTail.Range.EndPos, AShape);
end;

end.
