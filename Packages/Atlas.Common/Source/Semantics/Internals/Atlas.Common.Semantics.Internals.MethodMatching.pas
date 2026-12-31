/// <summary>Ordnet Methodendeklarationen und Rümpfe einer Datei einander zu.</summary>
/// <remarks>
/// Zuordnung von Methodendeklarationen und Rümpfen einer Datei (#42, #660) für
/// TClassCompletion: je Typ die deklarierten Methoden, die Rümpfe und welcher
/// Rumpf zu welcher Deklaration gehört.
///
/// Gebaut wird einmal je Datei und ohne Suchläufe je Methode (#1477): Methoden
/// je Typ, Typen je Name, Rümpfe je Schlüssel und die Zeilen innerhalb von
/// Typen stehen in Tabellen. Vorher wuchs die Zeit mit Typen mal Symbolen bzw.
/// Methoden mal Rümpfen; eine Unit wie System.Classes brauchte Minuten.
///
/// Die Textbausteine für Methodenköpfe (TMethodText) liegen in
/// Atlas.Common.Pascal.MethodText.</remarks>
unit Atlas.Common.Semantics.Internals.MethodMatching;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Index.Contract;

type
  /// <summary>Zuordnung von Deklarationen und Rümpfen eines Typs.</summary>
  TTypeMethodMatch = record
    TypeName: string;
    Declarations: TArray<TIndexSymbol>;
    DeclarationHeaders: TArray<string>;
    /// <summary>Rumpf je Deklaration als Index in Bodies; -1 ohne Rumpf, -2 übergangen (abstract, external,
    /// forward).</summary>
    BodyOf: TArray<Integer>;
    Bodies: TArray<TIndexSymbol>;
    BodyHeaders: TArray<string>;
    BodyUsed: TArray<Boolean>;
  end;

  /// <summary>Ordnet die Methoden der Typen einer Datei ihren Rümpfen zu; generische Typen fehlen.</summary>
  TMethodMatching = class
  public const
    cTypeKinds = [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType, TIndexSymbolKind.RecordType,
      TIndexSymbolKind.HelperType];
    cMethodKinds = [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_];
  private
    FLines: TArray<string>;
    FUnit: TUnitIndex;
    /// <summary>Indizes der Typen in FUnit.Symbols, in ihrer Reihenfolge.</summary>
    FTypes: TList<Integer>;
    /// <summary>Typname (klein, mit umgebendem Typ) → Indizes der Typen.</summary>
    FTypesByName: TObjectDictionary<string, TList<Integer>>;
    /// <summary>Container (klein) → Indizes der Methoden mit diesem Container.</summary>
    FMethods: TObjectDictionary<string, TList<Integer>>;
    /// <summary>Je Zeile: steht sie in irgendeinem Typ der Datei?</summary>
    FInType: TArray<Boolean>;
    FMatches: TArray<TTypeMethodMatch>;
    FMatched: Boolean;
    /// <summary>Schlüssel → Rümpfe des gerade zugeordneten Typs (Index in Bodies).</summary>
    FBodySlots: TObjectDictionary<string, TList<Integer>>;
    FBodyConventions: TArray<string>;
    /// <summary>Hängt AIndex an die Liste unter AKey in ATable an; legt sie bei Bedarf an (sie gehört der
    /// Tabelle).</summary>
    procedure AddTo(ATable: TObjectDictionary<string, TList<Integer>>; const AKey: string; AIndex: Integer);
    /// <summary>Ordnet die Symbole einmal: Typen in Reihenfolge und nach Namen, Methoden nach Container, dazu je Zeile,
    /// ob sie in einem Typ steht.</summary>
    procedure IndexSymbols;
    /// <summary>Steht die Zeile ALine (ab 0) in irgendeinem Typ der Datei? False außerhalb des Texts.</summary>
    function InAnyType(ALine: Integer): Boolean;
    /// <summary>Ist AType generisch (Typparameter im Index oder &lt; hinter dem Namen)?</summary>
    function IsGeneric(const AType: TIndexSymbol): Boolean;
    /// <summary>Ist der umgebende Typ AName von AType generisch?</summary>
    function IsGenericOuter(const AType: TIndexSymbol; const AName: string): Boolean;
    /// <summary>Maske der Namensteile von AType: je Teil 1 für generisch, 0 sonst (der Typ selbst immer 0); vergleicht
    /// Qualifizierer der Rümpfe.</summary>
    function TypeMask(const AType: TIndexSymbol): string;
    /// <summary>Erster noch nicht zugeordneter Rumpf mit dem Schlüssel AKey; -1 ohne.</summary>
    function FreeBody(const AMatch: TTypeMethodMatch; const AKey: string): Integer;
    /// <summary>Trägt den Rumpf ASymbol mit Kopf AHeader an Stelle ABody ein und merkt ihn unter Name, Parametern und
    /// Ergebnis; ARest liefert die Aufrufkonvention.</summary>
    procedure AddBody(var AMatch: TTypeMethodMatch; ABody: Integer; const ASymbol: TIndexSymbol;
      const AHeader, ARest: string);
    /// <summary>Teilt die Methoden mit Container AType in Deklarationen (im Typ) und Rümpfe (außerhalb aller Typen,
    /// passender Qualifizierer).</summary>
    procedure CollectMembers(const AType: TIndexSymbol; var AMatch: TTypeMethodMatch);
    /// <summary>Rumpf zur Deklaration ADeclaration: gleiche Signatur, sonst ein Rumpf ohne Parameterliste gleichen
    /// Namens; -1 ohne oder bei anderer Aufrufkonvention, -2 bei abstract, external und forward. Markiert ihn als
    /// vergeben.</summary>
    function BodyFor(var AMatch: TTypeMethodMatch; ADeclaration: Integer): Integer;
    /// <summary>Zuordnung von Deklarationen und Rümpfen des Typs AType.</summary>
    function MatchType(const AType: TIndexSymbol): TTypeMethodMatch;
    /// <summary>Ordnet alle nicht generischen Typen der Datei zu.</summary>
    procedure MatchAll;
    /// <summary>Zuordnungen aller Typen, beim ersten Aufruf gebildet.</summary>
    function GetMatches: TArray<TTypeMethodMatch>;
  public
    /// <summary>Zuordnung über die Zeilen ALines und den Index AUnit derselben Datei.</summary>
    constructor Create(const ALines: TArray<string>; const AUnit: TUnitIndex);
    destructor Destroy; override;
    /// <summary>Erster Typ namens ATypeName ("TAussen.TInnen") in Symbolreihenfolge; False ohne.</summary>
    function FindType(const ATypeName: string; out AType: TIndexSymbol): Boolean;
    /// <summary>Indizes der Methoden mit Container ATypeName in Symbolreihenfolge (Deklarationen und Rümpfe).
    /// </summary>
    function MethodsOf(const ATypeName: string): TArray<Integer>;
    /// <summary>Indizes aller Typen in Symbolreihenfolge.</summary>
    function TypeIndexes: TArray<Integer>;
    /// <summary>Zeilen der Datei.</summary>
    property Lines: TArray<string> read FLines;
    /// <summary>Index der Datei.</summary>
    property UnitIndex: TUnitIndex read FUnit;
    /// <summary>Je Typ der Datei (in ihrer Reihenfolge, ohne generische) Deklarationen und Rümpfe; beim ersten
    /// Zugriff zugeordnet.</summary>
    property Matches: TArray<TTypeMethodMatch> read GetMatches;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  Atlas.Common.Pascal.RoutineSignatures,
  Atlas.Common.Pascal.MethodText;

{ TMethodMatching }

constructor TMethodMatching.Create(const ALines: TArray<string>; const AUnit: TUnitIndex);
begin
  inherited Create;
  FLines := ALines;
  FUnit := AUnit;
  FTypes := TList<Integer>.Create;
  FTypesByName := TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
  FMethods := TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
  FBodySlots := TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
  IndexSymbols;
end;

destructor TMethodMatching.Destroy;
begin
  FBodySlots.Free;
  FMethods.Free;
  FTypesByName.Free;
  FTypes.Free;
  inherited Destroy;
end;

procedure TMethodMatching.AddTo(ATable: TObjectDictionary<string, TList<Integer>>; const AKey: string;
  AIndex: Integer);
var
  mList: TList<Integer>;
begin
  if not ATable.TryGetValue(AKey, mList) then
  begin
    mList := TList<Integer>.Create;
    ATable.Add(AKey, mList);
  end;
  mList.Add(AIndex);
end;

/// <summary>Typen, Methoden je Container und die Zeilen in Typen, einmal über alle Symbole.</summary>
procedure TMethodMatching.IndexSymbols;
var
  mIndex, mLine, mLast: Integer;
begin
  mLast := High(FLines);
  for mIndex := 0 to High(FUnit.Symbols) do
  begin
    if FUnit.Symbols[mIndex].Kind in cTypeKinds then
    begin
      mLast := Max(mLast, FUnit.Symbols[mIndex].Range.EndPos.Line);
    end;
  end;
  SetLength(FInType, mLast + 1);
  for mIndex := 0 to High(FUnit.Symbols) do
  begin
    if FUnit.Symbols[mIndex].Kind in cTypeKinds then
    begin
      FTypes.Add(mIndex);
      AddTo(FTypesByName, LowerCase(FUnit.Symbols[mIndex].QualifiedName), mIndex);
      for mLine := Max(0, FUnit.Symbols[mIndex].Range.StartPos.Line) to FUnit.Symbols[mIndex].Range.EndPos.Line do
      begin
        FInType[mLine] := True;
      end;
    end
    else if FUnit.Symbols[mIndex].Kind in cMethodKinds then
    begin
      AddTo(FMethods, LowerCase(FUnit.Symbols[mIndex].Container), mIndex);
    end;
  end;
end;

/// <summary>Steht ALine in irgendeinem Typ der Datei? Dann ist es eine Deklaration, kein Rumpf, auch wenn der Typ
/// ein gleichnamiger generischer ist (THashTable neben THashTable&lt;T&gt;, #1325).</summary>
function TMethodMatching.InAnyType(ALine: Integer): Boolean;
begin
  Result := (ALine >= 0) and (ALine <= High(FInType)) and FInType[ALine];
end;

/// <summary>Generisch ist ein Typ mit Typparametern; die kennt der Index nicht immer, dann steht "&lt;" hinter dem
/// Namen.</summary>
function TMethodMatching.IsGeneric(const AType: TIndexSymbol): Boolean;
var
  mRest: string;
begin
  mRest := '';
  if (AType.SelectionRange.EndPos.Line >= 0) and (AType.SelectionRange.EndPos.Line <= High(FLines)) then
  begin
    mRest := Copy(FLines[AType.SelectionRange.EndPos.Line], AType.SelectionRange.EndPos.Character + 1, MaxInt);
  end;
  Result := (AType.TypeParams <> '') or TrimLeft(mRest).StartsWith('<');
end;

/// <summary>Ist der Typ AName, der AType umschließt, generisch?</summary>
function TMethodMatching.IsGenericOuter(const AType: TIndexSymbol; const AName: string): Boolean;
var
  mList: TList<Integer>;
  mIndex: Integer;
begin
  if FTypesByName.TryGetValue(LowerCase(AName), mList) then
  begin
    for mIndex in mList do
    begin
      if TMethodText.ContainsLine(FUnit.Symbols[mIndex].Range, AType.Range.StartPos.Line) then
      begin
        Exit(IsGeneric(FUnit.Symbols[mIndex]));
      end;
    end;
  end;
  Result := False;
end;

/// <summary>Maske wie TRoutineSignatures.QualifierMask für den Typ AType: je umschließendem Typ '1' oder '0',
/// zuletzt AType selbst ('0', generische Typen werden übergangen).</summary>
function TMethodMatching.TypeMask(const AType: TIndexSymbol): string;
var
  mParts: TArray<string>;
  mPrefix: string;
  mPart: Integer;
begin
  Result := '';
  mParts := AType.QualifiedName.Split(['.']);
  mPrefix := '';
  for mPart := 0 to High(mParts) - 1 do
  begin
    if mPrefix <> '' then
    begin
      mPrefix := mPrefix + '.';
    end;
    mPrefix := mPrefix + mParts[mPart];
    if IsGenericOuter(AType, mPrefix) then
    begin
      Result := Result + '1';
    end
    else
    begin
      Result := Result + '0';
    end;
  end;
  Result := Result + '0';
end;

/// <summary>Erster noch freier Rumpf mit dem Schlüssel AKey; -1 ohne.</summary>
function TMethodMatching.FreeBody(const AMatch: TTypeMethodMatch; const AKey: string): Integer;
var
  mList: TList<Integer>;
  mCandidate: Integer;
begin
  if FBodySlots.TryGetValue(AKey, mList) then
  begin
    for mCandidate in mList do
    begin
      if not AMatch.BodyUsed[mCandidate] then
      begin
        Exit(mCandidate);
      end;
    end;
  end;
  Result := -1;
end;

procedure TMethodMatching.AddBody(var AMatch: TTypeMethodMatch; ABody: Integer; const ASymbol: TIndexSymbol;
  const AHeader, ARest: string);
begin
  AMatch.Bodies[ABody] := ASymbol;
  AMatch.BodyHeaders[ABody] := AHeader;
  AMatch.BodyUsed[ABody] := False;
  AddTo(FBodySlots, LowerCase(ASymbol.Name) + TRoutineSignatures.ParameterKey(AHeader) +
    TRoutineSignatures.ResultKey(AHeader), ABody);
  FBodyConventions[ABody] := TMethodText.ConventionOfRest(ARest);
end;

/// <summary>Deklarationen in AType und Rümpfe des Typs AMatch.TypeName.</summary>
procedure TMethodMatching.CollectMembers(const AType: TIndexSymbol; var AMatch: TTypeMethodMatch);
var
  mMembers: TArray<Integer>;
  mMask, mHeader, mRest: string;
  mIndex, mDeclarations, mBodies: Integer;
begin
  mMask := TypeMask(AType);
  mMembers := MethodsOf(AMatch.TypeName);
  SetLength(AMatch.Declarations, Length(mMembers));
  SetLength(AMatch.DeclarationHeaders, Length(mMembers));
  SetLength(AMatch.Bodies, Length(mMembers));
  SetLength(AMatch.BodyHeaders, Length(mMembers));
  SetLength(AMatch.BodyUsed, Length(mMembers));
  SetLength(FBodyConventions, Length(mMembers));
  mDeclarations := 0;
  mBodies := 0;
  for mIndex in mMembers do
  begin
    mHeader := TRoutineSignatures.Head(FUnit.Symbols[mIndex].Range.OneLineIn(FLines), mRest);
    if TMethodText.ContainsLine(AType.Range, FUnit.Symbols[mIndex].Range.StartPos.Line) then
    begin
      AMatch.Declarations[mDeclarations] := FUnit.Symbols[mIndex];
      AMatch.DeclarationHeaders[mDeclarations] := mHeader;
      Inc(mDeclarations);
    end
    // Deklarationen und Rümpfe eines gleichnamigen generischen Typs (TProperty<T>.Create) gehören nicht dazu;
    // mit bedingten Direktiven im Qualifizierer ('?') zählt der Rumpf wie bisher.
    else if not InAnyType(FUnit.Symbols[mIndex].Range.StartPos.Line) and
      MatchStr(TRoutineSignatures.QualifierMask(mHeader, FUnit.Symbols[mIndex].Name), [mMask, '?']) then
    begin
      AddBody(AMatch, mBodies, FUnit.Symbols[mIndex], mHeader, mRest);
      Inc(mBodies);
    end;
  end;
  SetLength(AMatch.Declarations, mDeclarations);
  SetLength(AMatch.DeclarationHeaders, mDeclarations);
  SetLength(AMatch.Bodies, mBodies);
  SetLength(AMatch.BodyHeaders, mBodies);
  SetLength(AMatch.BodyUsed, mBodies);
end;

/// <summary>Rumpf zur Deklaration ADeclaration als Index in Bodies und belegt ihn; -1 ohne, -2 übergangen
/// (abstract, external, forward).</summary>
function TMethodMatching.BodyFor(var AMatch: TTypeMethodMatch; ADeclaration: Integer): Integer;
var
  mSymbol: TIndexSymbol;
  mRest, mHeader: string;
begin
  mSymbol := AMatch.Declarations[ADeclaration];
  TRoutineSignatures.Head(mSymbol.Range.OneLineIn(FLines), mRest);
  if TMethodText.HasWord(mRest, 'abstract') or TMethodText.HasWord(mRest, 'external') or
    TMethodText.HasWord(mRest, 'forward') then
  begin
    Exit(-2);
  end;
  mHeader := AMatch.DeclarationHeaders[ADeclaration];
  Result := FreeBody(AMatch, LowerCase(mSymbol.Name) + TRoutineSignatures.ParameterKey(mHeader) +
    TRoutineSignatures.ResultKey(mHeader));
  // Ohne Parameterliste im Rumpf passt er zur ersten Deklaration gleichen Namens.
  if Result < 0 then
  begin
    Result := FreeBody(AMatch, LowerCase(mSymbol.Name));
  end;
  // Eine andere ausdrückliche Aufrufkonvention im Rumpf passt nicht (E2037).
  if (Result >= 0) and
    TMethodText.ConventionDiffers(FBodyConventions[Result], TMethodText.ConventionOfRest(mRest)) then
  begin
    Result := -1;
  end;
  if Result >= 0 then
  begin
    AMatch.BodyUsed[Result] := True;
  end;
end;

function TMethodMatching.MatchType(const AType: TIndexSymbol): TTypeMethodMatch;
var
  mDeclaration: Integer;
begin
  Result := Default(TTypeMethodMatch);
  Result.TypeName := AType.QualifiedName;
  FBodySlots.Clear;
  FBodyConventions := nil;
  CollectMembers(AType, Result);
  SetLength(Result.BodyOf, Length(Result.Declarations));
  for mDeclaration := 0 to High(Result.Declarations) do
  begin
    Result.BodyOf[mDeclaration] := BodyFor(Result, mDeclaration);
  end;
end;

procedure TMethodMatching.MatchAll;
var
  mIndex, mCount: Integer;
begin
  SetLength(FMatches, FTypes.Count);
  mCount := 0;
  for mIndex in FTypes do
  begin
    // Generische Typen brauchen die Typparameter im Kopf; die kennt der Index nicht immer.
    if not IsGeneric(FUnit.Symbols[mIndex]) then
    begin
      FMatches[mCount] := MatchType(FUnit.Symbols[mIndex]);
      Inc(mCount);
    end;
  end;
  SetLength(FMatches, mCount);
  FBodySlots.Clear;
  FBodyConventions := nil;
end;

function TMethodMatching.GetMatches: TArray<TTypeMethodMatch>;
begin
  if not FMatched then
  begin
    MatchAll;
    FMatched := True;
  end;
  Result := FMatches;
end;

function TMethodMatching.FindType(const ATypeName: string; out AType: TIndexSymbol): Boolean;
var
  mList: TList<Integer>;
begin
  Result := FTypesByName.TryGetValue(LowerCase(ATypeName), mList);
  if Result then
  begin
    AType := FUnit.Symbols[mList[0]];
  end
  else
  begin
    AType := Default(TIndexSymbol);
  end;
end;

function TMethodMatching.MethodsOf(const ATypeName: string): TArray<Integer>;
var
  mList: TList<Integer>;
begin
  Result := nil;
  if FMethods.TryGetValue(LowerCase(ATypeName), mList) then
  begin
    Result := mList.ToArray;
  end;
end;

function TMethodMatching.TypeIndexes: TArray<Integer>;
begin
  Result := FTypes.ToArray;
end;

end.
