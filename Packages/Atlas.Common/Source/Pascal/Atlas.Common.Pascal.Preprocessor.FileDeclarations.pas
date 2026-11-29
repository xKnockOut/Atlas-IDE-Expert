unit Atlas.Common.Pascal.Preprocessor.FileDeclarations;

// Konstanten und Aufzählungen der Datei für $IF (#3133), Teil von Atlas.Common.Pascal.Preprocessor.
// - Der Präprozessor reicht jedes aktive Token in Reihenfolge herein; Token aus inaktiven Zweigen kommen nie an.
// - Gesammelt werden echte Konstanten (const X = Ausdruck;) und Aufzählungen (type T = (a, b);) auf Ebene der
//   Unit: nicht in Routinen, nicht in Klassen oder Records, nicht typisiert.
// - Werte werden erst ausgerechnet, wenn ein $IF danach fragt; dafür ruft die Sammlung den Auswerter des
//   Präprozessors (TConstantEvaluator).
// - SizeOf einer Aufzählung folgt aus dem Wertebereich und dem Stand von {$Z}/{$MINENUMSIZE} an ihrer
//   Deklaration; ohne Schalter in der Datei gilt die Vorgabe des Compilers {$Z1}.

interface

{$SCOPEDENUMS ON}

uses
  System.Generics.Collections,
  Atlas.Common.Pascal.Contract;

type
  /// <summary>Wert eines konstanten Ausdrucks; False, wenn er unbekannt ist.</summary>
  TConstantEvaluator = reference to function(const AExpression: string; out AValue: Double): Boolean;

  TFileDeclarations = class
  private
    type
      TValueState = (Pending, Evaluating, Known, Unknown);

      TFileConstant = record
        Expression: string;
        State: TValueState;
        Value: Double;
      end;

      TFileEnum = record
        /// <summary>Ausdruck je Wert; '' = Vorgänger + 1.</summary>
        Values: TArray<string>;
        MinSize: Integer;
        State: TValueState;
        Size: Integer;
      end;

      TSection = (None, Consts, Types);

      TState = (Idle, ConstName, ConstValue, TypeName, TypeEqual, EnumName, EnumValue, EnumEnd, Skip);

      TBodyStart = (None, Pending, AfterParens);
  private
    FEvaluate: TConstantEvaluator;
    FConstants: TDictionary<string, TFileConstant>;
    FEnums: TDictionary<string, TFileEnum>;
    FPrevious: TPascalToken;
    FSection: TSection;
    FInterface: Boolean;
    // Code-Ebene (begin, try, case, asm bis end), Tiefe in Klassen und Records, offene Routinenköpfe, Klammern.
    FLevel: Integer;
    FTypeDepth: Integer;
    FHeaders: Integer;
    FParens: Integer;
    // Folgt nach class/interface hinter "=" ein Rumpf? Erst das nächste Token entscheidet.
    FBodyStart: TBodyStart;
    FBodyParens: Integer;
    FMinEnumSize: Integer;
    FState: TState;
    FName: string;
    FValue: string;
    FDepth: Integer;
    FEnumValues: TList<string>;
    procedure Switches(const AText: string);
    function OpensBody(const AToken: TPascalToken): Boolean;
    procedure Structure(const AToken: TPascalToken);
    /// <summary>record, class … end; True, wenn AToken zu einem Typrumpf gehört.</summary>
    function TypeStructure(const AToken: TPascalToken): Boolean;
    procedure CodeStructure(const AToken: TPascalToken);
    procedure Section(const AToken: TPascalToken);
    function IsRoutineHeader(const AToken: TPascalToken): Boolean;
    procedure Declaration(const AToken: TPascalToken);
    procedure StartDeclaration(const AToken: TPascalToken);
    procedure AfterConstName(const AToken: TPascalToken);
    /// <summary>Ausdruck bis AStop auf Klammertiefe 0; True am Ende.</summary>
    function ValueEnds(const AToken: TPascalToken; const AStops: array of string): Boolean;
    procedure AfterTypeName(const AToken: TPascalToken);
    procedure AfterTypeEqual(const AToken: TPascalToken);
    procedure EnumMember(const AToken: TPascalToken);
    procedure EnumValueEnd(const AToken: TPascalToken);
    procedure AfterEnum(const AToken: TPascalToken);
    procedure SkipToSemicolon(const AToken: TPascalToken);
    procedure AppendValue(const AToken: TPascalToken);
    procedure AddConstant;
    procedure AddEnum;
    function EnumSize(const AEnum: TFileEnum; out ASize: Integer): Boolean;
  public
    constructor Create(const AEvaluate: TConstantEvaluator);
    destructor Destroy; override;
    /// <summary>Nächstes aktives Token der Datei (Kommentare werden übergangen).</summary>
    procedure Feed(const AToken: TPascalToken);
    /// <summary>Wert der Konstanten AName der Datei, sofern deklariert und bekannt.</summary>
    function TryConstant(const AName: string; out AValue: Double): Boolean;
    /// <summary>SizeOf der Aufzählung AName der Datei, sofern deklariert und bekannt.</summary>
    function TrySize(const AName: string; out ASize: Double): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math;

const
  cRoutineWords: array[0..4] of string = ('procedure', 'function', 'constructor', 'destructor', 'operator');
  cOtherSections: array[0..6] of string = ('var', 'threadvar', 'resourcestring', 'label', 'exports', 'uses',
    'implementation');

/// <summary>+1 für ( und [, -1 für ) und ], sonst 0.</summary>
function DepthChange(const AToken: TPascalToken): Integer;
begin
  Result := 0;
  if AToken.IsSymbol('(') or AToken.IsSymbol('[') then
  begin
    Result := 1;
  end
  else if AToken.IsSymbol(')') or AToken.IsSymbol(']') then
  begin
    Result := -1;
  end;
end;

function IsWordIn(const AToken: TPascalToken; const AWords: array of string): Boolean;
begin
  Result := (AToken.Kind in [TPascalTokenKind.Keyword, TPascalTokenKind.Identifier]) and
    MatchText(AToken.Text, AWords);
end;

constructor TFileDeclarations.Create(const AEvaluate: TConstantEvaluator);
begin
  inherited Create;
  FEvaluate := AEvaluate;
  FConstants := TDictionary<string, TFileConstant>.Create;
  FEnums := TDictionary<string, TFileEnum>.Create;
  FEnumValues := TList<string>.Create;
  FMinEnumSize := 1;
  FPrevious := Default(TPascalToken);
end;

destructor TFileDeclarations.Destroy;
begin
  FEnumValues.Free;
  FEnums.Free;
  FConstants.Free;
  inherited Destroy;
end;

procedure TFileDeclarations.Switches(const AText: string);
var
  mBody, mPart, mArgument: string;
begin
  // {$Z4}, {$Z+}, {$MINENUMSIZE 2}, auch in einer Liste {$R-,Z4}.
  if StartsStr('(*', AText) then
  begin
    mBody := Copy(AText, 4, Length(AText) - 5);
  end
  else
  begin
    mBody := Copy(AText, 3, Length(AText) - 3);
  end;
  for mPart in UpperCase(mBody).Split([',']) do
  begin
    mArgument := Trim(mPart);
    if StartsStr('MINENUMSIZE', mArgument) then
    begin
      mArgument := Trim(Copy(mArgument, Length('MINENUMSIZE') + 1, MaxInt));
    end
    else if (Length(mArgument) = 2) and (mArgument[1] = 'Z') then
    begin
      mArgument := mArgument[2];
    end
    else
    begin
      Continue;
    end;
    if MatchStr(mArgument, ['1', '-', 'OFF']) then
    begin
      FMinEnumSize := 1;
    end
    else if mArgument = '2' then
    begin
      FMinEnumSize := 2;
    end
    else if MatchStr(mArgument, ['4', '+', 'ON']) then
    begin
      FMinEnumSize := 4;
    end;
  end;
end;

function TFileDeclarations.OpensBody(const AToken: TPascalToken): Boolean;
begin
  // class(TBase); und interface; sind Vorwärtsdeklarationen, class of ein Klassenverweis.
  Result := False;
  case FBodyStart of
    TBodyStart.Pending:
      if AToken.IsSymbol('(') then
      begin
        FBodyStart := TBodyStart.AfterParens;
        FBodyParens := 1;
      end
      else
      begin
        FBodyStart := TBodyStart.None;
        Result := not AToken.IsSymbol(';') and not AToken.IsKeyword('of');
      end;
    TBodyStart.AfterParens:
      if FBodyParens > 0 then
      begin
        if AToken.IsSymbol('(') then
        begin
          Inc(FBodyParens);
        end
        else if AToken.IsSymbol(')') then
        begin
          Dec(FBodyParens);
        end;
      end
      else
      begin
        FBodyStart := TBodyStart.None;
        Result := not AToken.IsSymbol(';');
      end;
  else
    ;
  end;
end;

procedure TFileDeclarations.Structure(const AToken: TPascalToken);
begin
  if (FBodyStart <> TBodyStart.None) and OpensBody(AToken) then
  begin
    Inc(FTypeDepth);
  end;
  FParens := Max(0, FParens + DepthChange(AToken));
  if AToken.Kind <> TPascalTokenKind.Keyword then
  begin
    // forward und external: Der Kopf hat keinen Rumpf.
    if (FHeaders > 0) and (FLevel = 0) and (FTypeDepth = 0) and IsWordIn(AToken, ['forward', 'external']) then
    begin
      Dec(FHeaders);
    end;
  end
  else if not TypeStructure(AToken) then
  begin
    CodeStructure(AToken);
  end;
end;

function TFileDeclarations.TypeStructure(const AToken: TPascalToken): Boolean;
begin
  Result := True;
  if AToken.IsKeyword('record') or (AToken.IsKeyword('object') and not FPrevious.IsKeyword('of')) then
  begin
    Inc(FTypeDepth);
  end
  else if IsWordIn(AToken, ['class', 'interface', 'dispinterface']) and FPrevious.IsSymbol('=') then
  begin
    FBodyStart := TBodyStart.Pending;
  end
  else if AToken.IsKeyword('end') and (FTypeDepth > 0) then
  begin
    Dec(FTypeDepth);
  end
  else
  begin
    // Im Rumpf eines Typs gibt es keinen Code; case ist dort der Variantenteil ohne eigenes end.
    Result := FTypeDepth > 0;
  end;
end;

procedure TFileDeclarations.CodeStructure(const AToken: TPascalToken);
begin
  if IsWordIn(AToken, ['begin', 'asm', 'try', 'case']) then
  begin
    Inc(FLevel);
  end
  else if AToken.IsKeyword('end') and (FLevel > 0) then
  begin
    Dec(FLevel);
    if (FLevel = 0) and (FHeaders > 0) then
    begin
      Dec(FHeaders);
    end;
  end
  else if IsWordIn(AToken, ['initialization', 'finalization']) and (FLevel = 0) then
  begin
    FLevel := 1;
  end
  else if IsRoutineHeader(AToken) then
  begin
    Inc(FHeaders);
  end;
end;

function TFileDeclarations.IsRoutineHeader(const AToken: TPascalToken): Boolean;
begin
  // Ein Kopf mit Rumpf: im implementation-Teil oder Programm, nicht als Typ (= procedure, of procedure,
  // reference to procedure) und nicht als Parameter.
  Result := not FInterface and (FLevel = 0) and (FParens = 0) and IsWordIn(AToken, cRoutineWords) and
    not FPrevious.IsSymbol('=') and not FPrevious.IsSymbol(':') and not FPrevious.IsKeyword('of') and
    not FPrevious.IsKeyword('to');
end;

procedure TFileDeclarations.Section(const AToken: TPascalToken);
var
  mSection: TSection;
begin
  if (AToken.Kind <> TPascalTokenKind.Keyword) or (FParens > 0) or (FLevel > 0) or (FTypeDepth > 0) then
  begin
    Exit;
  end;
  if AToken.IsKeyword('interface') and not FPrevious.IsSymbol('=') then
  begin
    FInterface := True;
    mSection := TSection.None;
  end
  else if AToken.IsKeyword('implementation') then
  begin
    FInterface := False;
    mSection := TSection.None;
  end
  else if AToken.IsKeyword('const') then
  begin
    mSection := TSection.Consts;
  end
  else if AToken.IsKeyword('type') and not FPrevious.IsSymbol('=') then
  begin
    mSection := TSection.Types;
  end
  else if IsWordIn(AToken, cOtherSections) or IsWordIn(AToken, cRoutineWords) or AToken.IsKeyword('begin') then
  begin
    mSection := TSection.None;
  end
  else
  begin
    Exit;
  end;
  FSection := mSection;
  FState := TState.Idle;
end;

procedure TFileDeclarations.AppendValue(const AToken: TPascalToken);
begin
  if FValue <> '' then
  begin
    FValue := FValue + ' ';
  end;
  FValue := FValue + AToken.Text;
end;

procedure TFileDeclarations.AddConstant;
var
  mConstant: TFileConstant;
begin
  mConstant.Expression := FValue;
  mConstant.State := TValueState.Pending;
  mConstant.Value := 0;
  FConstants.AddOrSetValue(UpperCase(FName), mConstant);
end;

procedure TFileDeclarations.AddEnum;
var
  mEnum: TFileEnum;
begin
  mEnum.Values := FEnumValues.ToArray;
  mEnum.MinSize := FMinEnumSize;
  mEnum.State := TValueState.Pending;
  mEnum.Size := 0;
  FEnums.AddOrSetValue(UpperCase(FName), mEnum);
end;

procedure TFileDeclarations.StartDeclaration(const AToken: TPascalToken);
begin
  if AToken.Kind <> TPascalTokenKind.Identifier then
  begin
    Exit;
  end;
  FName := AToken.Text;
  if FSection = TSection.Consts then
  begin
    FState := TState.ConstName;
  end
  else if FSection = TSection.Types then
  begin
    FState := TState.TypeName;
  end;
end;

procedure TFileDeclarations.AfterConstName(const AToken: TPascalToken);
begin
  // X: Typ = Wert ist eine typisierte Konstante, kein konstanter Ausdruck.
  FState := TState.Skip;
  FDepth := 0;
  if AToken.IsSymbol('=') then
  begin
    FState := TState.ConstValue;
    FValue := '';
  end;
end;

function TFileDeclarations.ValueEnds(const AToken: TPascalToken; const AStops: array of string): Boolean;
var
  mStop: string;
begin
  if FDepth = 0 then
  begin
    for mStop in AStops do
    begin
      if AToken.IsSymbol(mStop) then
      begin
        Exit(True);
      end;
    end;
  end;
  FDepth := FDepth + DepthChange(AToken);
  AppendValue(AToken);
  Result := False;
end;

procedure TFileDeclarations.AfterTypeName(const AToken: TPascalToken);
begin
  // TName<T> = …: Generische Typen bleiben unbekannt.
  FState := TState.Skip;
  FDepth := 0;
  if AToken.IsSymbol('=') then
  begin
    FState := TState.TypeEqual;
  end
  else if AToken.IsSymbol('<') then
  begin
    FDepth := 1;
  end;
end;

procedure TFileDeclarations.AfterTypeEqual(const AToken: TPascalToken);
begin
  FState := TState.Skip;
  FDepth := 0;
  if AToken.IsSymbol('(') then
  begin
    FState := TState.EnumName;
    FEnumValues.Clear;
  end
  else if AToken.IsSymbol(';') then
  begin
    FState := TState.Idle;
  end;
end;

procedure TFileDeclarations.EnumMember(const AToken: TPascalToken);
begin
  if AToken.Kind = TPascalTokenKind.Identifier then
  begin
    FEnumValues.Add('');
  end
  else if AToken.IsSymbol('=') and (FEnumValues.Count > 0) then
  begin
    FState := TState.EnumValue;
    FValue := '';
    FDepth := 0;
  end
  else if AToken.IsSymbol(')') then
  begin
    FState := TState.EnumEnd;
  end
  else if not AToken.IsSymbol(',') then
  begin
    FState := TState.Skip;
    FDepth := 1;
  end;
end;

procedure TFileDeclarations.EnumValueEnd(const AToken: TPascalToken);
begin
  FEnumValues[FEnumValues.Count - 1] := FValue;
  FState := TState.EnumName;
  if AToken.IsSymbol(')') then
  begin
    FState := TState.EnumEnd;
  end;
end;

procedure TFileDeclarations.AfterEnum(const AToken: TPascalToken);
begin
  // (a, b) gefolgt von etwas anderem als ";" ist kein Aufzählungstyp, den Atlas sicher kennt.
  FState := TState.Skip;
  FDepth := 0;
  if AToken.IsSymbol(';') then
  begin
    AddEnum;
    FState := TState.Idle;
  end;
end;

procedure TFileDeclarations.SkipToSemicolon(const AToken: TPascalToken);
begin
  if AToken.IsSymbol('<') then
  begin
    Inc(FDepth);
  end
  else if AToken.IsSymbol('>') and (FDepth > 0) then
  begin
    Dec(FDepth);
  end
  else if AToken.IsSymbol(';') and (FDepth = 0) then
  begin
    FState := TState.Idle;
  end
  else
  begin
    FDepth := Max(0, FDepth + DepthChange(AToken));
  end;
end;

procedure TFileDeclarations.Declaration(const AToken: TPascalToken);
begin
  case FState of
    TState.Idle:
      StartDeclaration(AToken);
    TState.ConstName:
      AfterConstName(AToken);
    TState.ConstValue:
      if ValueEnds(AToken, [';']) then
      begin
        AddConstant;
        FState := TState.Idle;
      end;
    TState.TypeName:
      AfterTypeName(AToken);
    TState.TypeEqual:
      AfterTypeEqual(AToken);
    TState.EnumName:
      EnumMember(AToken);
    TState.EnumValue:
      if ValueEnds(AToken, [',', ')']) then
      begin
        EnumValueEnd(AToken);
      end;
    TState.EnumEnd:
      AfterEnum(AToken);
    TState.Skip:
      SkipToSemicolon(AToken);
  end;
end;

procedure TFileDeclarations.Feed(const AToken: TPascalToken);
begin
  if AToken.Kind = TPascalTokenKind.Comment then
  begin
    Exit;
  end;
  if AToken.Kind = TPascalTokenKind.Directive then
  begin
    Switches(AToken.Text);
    Exit;
  end;
  Structure(AToken);
  Section(AToken);
  if (FLevel = 0) and (FTypeDepth = 0) and (FHeaders = 0) and (FBodyStart = TBodyStart.None) then
  begin
    Declaration(AToken);
  end
  else
  begin
    FState := TState.Idle;
  end;
  FPrevious := AToken;
end;

function TFileDeclarations.TryConstant(const AName: string; out AValue: Double): Boolean;
var
  mKey: string;
  mConstant: TFileConstant;
begin
  AValue := 0;
  mKey := UpperCase(AName);
  if not FConstants.TryGetValue(mKey, mConstant) then
  begin
    Exit(False);
  end;
  if mConstant.State = TValueState.Pending then
  begin
    // Evaluating schützt vor Kreisen wie cA = cB; cB = cA.
    mConstant.State := TValueState.Evaluating;
    FConstants[mKey] := mConstant;
    if FEvaluate(mConstant.Expression, mConstant.Value) then
    begin
      mConstant.State := TValueState.Known;
    end
    else
    begin
      mConstant.State := TValueState.Unknown;
    end;
    FConstants[mKey] := mConstant;
  end;
  AValue := mConstant.Value;
  Result := mConstant.State = TValueState.Known;
end;

function TFileDeclarations.EnumSize(const AEnum: TFileEnum; out ASize: Integer): Boolean;
var
  mExpression: string;
  mValue, mLow, mHigh: Double;
begin
  ASize := 0;
  mValue := -1;
  mLow := 0;
  mHigh := 0;
  for mExpression in AEnum.Values do
  begin
    if mExpression = '' then
    begin
      mValue := mValue + 1;
    end
    else if not FEvaluate(mExpression, mValue) then
    begin
      Exit(False);
    end;
    mLow := Min(mLow, mValue);
    mHigh := Max(mHigh, mValue);
  end;
  if ((mLow >= 0) and (mHigh <= 255)) or ((mLow >= -128) and (mHigh <= 127)) then
  begin
    ASize := 1;
  end
  else if ((mLow >= 0) and (mHigh <= 65535)) or ((mLow >= -32768) and (mHigh <= 32767)) then
  begin
    ASize := 2;
  end
  else
  begin
    ASize := 4;
  end;
  ASize := Max(ASize, AEnum.MinSize);
  Result := True;
end;

function TFileDeclarations.TrySize(const AName: string; out ASize: Double): Boolean;
var
  mKey: string;
  mEnum: TFileEnum;
begin
  ASize := 0;
  mKey := UpperCase(AName);
  if not FEnums.TryGetValue(mKey, mEnum) then
  begin
    Exit(False);
  end;
  if mEnum.State = TValueState.Pending then
  begin
    mEnum.State := TValueState.Evaluating;
    FEnums[mKey] := mEnum;
    if EnumSize(mEnum, mEnum.Size) then
    begin
      mEnum.State := TValueState.Known;
    end
    else
    begin
      mEnum.State := TValueState.Unknown;
    end;
    FEnums[mKey] := mEnum;
  end;
  ASize := mEnum.Size;
  Result := mEnum.State = TValueState.Known;
end;

end.
