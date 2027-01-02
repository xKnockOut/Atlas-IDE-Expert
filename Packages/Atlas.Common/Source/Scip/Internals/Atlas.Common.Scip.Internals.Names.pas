/// <summary>Globale Symbolnamen der Symbole einer Unit und die eine Deklaration je Name.</summary>
/// <remarks>
/// Framework-Feature Scip (#3959, #4336): Gleichnamige Routinen bekommen ihre Signatur als Unterscheidung
/// (TScipSymbols.Signature), sobald eine overload trägt oder ihre Deklarationen verschiedene Signaturen haben;
/// Klassenoperatoren sind ohne overload überladbar. Der Rumpf heißt wie seine Deklaration, auch wenn er overload nicht
/// wiederholt, anders geschrieben ist oder einen Parametertyp anders qualifiziert (TOuter.TInner statt
/// TInner).</remarks>
unit Atlas.Common.Scip.Internals.Names;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Index.Contract;

type
  /// <summary>Symbolnamen einer Unit; nach dem Aufbau unverändert.</summary>
  TScipNames = class
  private type
    /// <summary>Gleichnamige Routinen eines Typs bzw. der Unit.</summary>
    TGroup = class
    public
      /// <summary>Trägt eine von ihnen overload?</summary>
      Overloaded: Boolean;
      /// <summary>Verschiedene Signaturen der Deklarationen.</summary>
      Signatures: TArray<string>;
      /// <summary>Dieselben ohne Qualifizierung der Typen (LooseSignature).</summary>
      Loose: TArray<string>;
      /// <summary>Position von ASignature in Signatures; -1 ohne.</summary>
      function IndexOf(const ASignature: string): Integer;
      /// <summary>Nimmt die Deklaration ASymbol auf.</summary>
      procedure Add(const ASymbol: TIndexSymbol);
      /// <summary>Unterscheidung für ASymbol: die Signatur seiner Deklaration, sonst die eigene; '' ohne
      /// Überladung.</summary>
      function SignatureOf(const ASymbol: TIndexSymbol): string;
    end;
  private
    FUnit: TUnitIndex;
    FNames: TArray<string>;
    FRanks: TArray<Integer>;
    FDeclarations: TArray<Boolean>;
    /// <summary>Typen mit Methoden: qualifizierter Name groß → Positionen in den Symbolen.</summary>
    FTypes: TDictionary<string, TArray<Integer>>;
    /// <summary>Routinen: qualifizierter Name groß → Gruppe.</summary>
    FGroups: TObjectDictionary<string, TGroup>;
    /// <summary>Füllt FTypes.</summary>
    procedure ReadTypes;
    /// <summary>Rang des Symbols AIndex unter den Fundstellen derselben Routine: 0 = Deklaration (im
    /// interface-Abschnitt, im Typ, mit forward), 2 = Rumpf (hinter seinem Typ), 1 = nicht zu entscheiden. Alles
    /// außer Routinen hat Rang 0.</summary>
    function RankOf(AIndex: Integer): Integer;
    /// <summary>Füllt FGroups mit den Routinen vom Rang ARank; vom Rang 1 nur, wo noch keine Deklaration
    /// steht.</summary>
    procedure ReadGroups(ARank: Integer);
    /// <summary>Bildet FNames mit dem Paketnamen APackage.</summary>
    procedure ReadNames(const APackage: string);
    /// <summary>Bildet FDeclarations aus FNames: je Name der kleinste Rang, bei gleichem der erste. Die Reihenfolge
    /// allein genügt nicht, weil Symbole aus Include-Dateien hinter denen der Unit stehen.</summary>
    procedure ReadDeclarations;
  public
    /// <summary>Namen der Symbole von AUnit mit dem Paketnamen APackage.</summary>
    constructor Create(const AUnit: TUnitIndex; const APackage: string);
    destructor Destroy; override;
    /// <summary>Steht an AIndex die eine Deklaration des Symbols Names[AIndex], also kein Rumpf und keine
    /// Wiederholung?</summary>
    function IsDeclaration(AIndex: Integer): Boolean;
    /// <summary>Globale Namen in der Reihenfolge der Symbole.</summary>
    property Names: TArray<string> read FNames;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.PathKeys,
  Atlas.Common.Semantics.NameResolver.SignatureKeys,
  Atlas.Common.Scip.Internals.Symbols;

const
  /// <summary>Symbole mit Deklaration und Rumpf.</summary>
  cRoutineKinds = [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Routine];
  /// <summary>Typen mit Methoden.</summary>
  cOwnerKinds = [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType, TIndexSymbolKind.RecordType,
    TIndexSymbolKind.InterfaceType, TIndexSymbolKind.HelperType];
  /// <summary>Direktive überladener Routinen.</summary>
  cOverload = 'overload';
  /// <summary>Rang einer Deklaration (RankOf).</summary>
  cRankDeclaration = 0;
  /// <summary>Rang einer Routine, die Deklaration oder Rumpf sein kann.</summary>
  cRankUnknown = 1;
  /// <summary>Rang eines Rumpfs.</summary>
  cRankBody = 2;

/// <summary>Signatur von ASymbol ohne Qualifizierung der Typen.</summary>
function LooseSignature(const ASymbol: TIndexSymbol): string;
var
  mPlain: TIndexSymbol;
  mIndex: Integer;
begin
  mPlain := ASymbol;
  mPlain.TypeName := TResolverUnqualify.WithoutQualifiers(ASymbol.TypeName);
  mPlain.ParamTypes := Copy(ASymbol.ParamTypes);
  for mIndex := 0 to High(mPlain.ParamTypes) do
  begin
    mPlain.ParamTypes[mIndex] := TResolverUnqualify.WithoutQualifiers(mPlain.ParamTypes[mIndex]);
  end;
  Result := TScipSymbols.Signature(mPlain);
end;

{ TScipNames.TGroup }

function TScipNames.TGroup.IndexOf(const ASignature: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(Signatures) do
  begin
    if SameText(Signatures[mIndex], ASignature) then
    begin
      Exit(mIndex);
    end;
  end;
end;

procedure TScipNames.TGroup.Add(const ASymbol: TIndexSymbol);
var
  mSignature: string;
begin
  mSignature := TScipSymbols.Signature(ASymbol);
  if IndexOf(mSignature) < 0 then
  begin
    Signatures := Signatures + [mSignature];
    Loose := Loose + [LooseSignature(ASymbol)];
  end;
end;

function TScipNames.TGroup.SignatureOf(const ASymbol: TIndexSymbol): string;
var
  mFound, mIndex, mCount: Integer;
  mLoose: string;
begin
  if not Overloaded and (Length(Signatures) < 2) then
  begin
    Exit('');
  end;
  Result := TScipSymbols.Signature(ASymbol);
  mFound := IndexOf(Result);
  if mFound < 0 then
  begin
    mCount := 0;
    mLoose := LooseSignature(ASymbol);
    for mIndex := 0 to High(Loose) do
    begin
      if SameText(Loose[mIndex], mLoose) then
      begin
        mFound := mIndex;
        Inc(mCount);
      end;
    end;
    // Mehrere Deklarationen passen: Der Rumpf behält seine Schreibweise.
    if mCount <> 1 then
    begin
      Exit;
    end;
  end;
  Result := Signatures[mFound];
end;

{ TScipNames }

constructor TScipNames.Create(const AUnit: TUnitIndex; const APackage: string);
begin
  inherited Create;
  FUnit := AUnit;
  FTypes := TDictionary<string, TArray<Integer>>.Create;
  FGroups := TObjectDictionary<string, TGroup>.Create([doOwnsValues]);
  ReadTypes;
  ReadGroups(cRankDeclaration);
  ReadGroups(cRankUnknown);
  ReadNames(APackage);
  ReadDeclarations;
end;

destructor TScipNames.Destroy;
begin
  FGroups.Free;
  FTypes.Free;
  inherited;
end;

procedure TScipNames.ReadTypes;
var
  mIndex: Integer;
  mKey: string;
  mKnown: TArray<Integer>;
begin
  for mIndex := 0 to High(FUnit.Symbols) do
  begin
    if FUnit.Symbols[mIndex].Kind in cOwnerKinds then
    begin
      mKey := AnsiUpperCase(FUnit.Symbols[mIndex].QualifiedName);
      if not FTypes.TryGetValue(mKey, mKnown) then
      begin
        mKnown := nil;
      end;
      FTypes.AddOrSetValue(mKey, mKnown + [mIndex]);
    end;
  end;
  SetLength(FRanks, Length(FUnit.Symbols));
  for mIndex := 0 to High(FRanks) do
  begin
    FRanks[mIndex] := RankOf(mIndex);
  end;
end;

function TScipNames.RankOf(AIndex: Integer): Integer;
var
  mPosition: Integer;
  mTypes: TArray<Integer>;
begin
  if not (FUnit.Symbols[AIndex].Kind in cRoutineKinds) or FUnit.Symbols[AIndex].InInterface or
    FUnit.Symbols[AIndex].HasDirective('forward') then
  begin
    Exit(cRankDeclaration);
  end;
  Result := cRankUnknown;
  if not FTypes.TryGetValue(AnsiUpperCase(FUnit.Symbols[AIndex].Container), mTypes) then
  begin
    Exit;
  end;
  for mPosition in mTypes do
  begin
    if TPathKeys.Same(FUnit.Symbols[mPosition].FileName, FUnit.Symbols[AIndex].FileName) then
    begin
      if FUnit.Symbols[mPosition].Range.Encloses(FUnit.Symbols[AIndex].SelectionRange.StartPos) then
      begin
        Exit(cRankDeclaration);
      end;
      Result := cRankBody;
    end;
  end;
end;

procedure TScipNames.ReadGroups(ARank: Integer);
var
  mIndex: Integer;
  mKey: string;
  mGroup: TGroup;
  mDeclared: TDictionary<TGroup, Boolean>;
begin
  // Gruppen, die schon vor diesem Durchgang eine Deklaration hatten: Dort ist Rang 1 der Rumpf einer freien Routine.
  mDeclared := TDictionary<TGroup, Boolean>.Create;
  try
    for mGroup in FGroups.Values do
    begin
      mDeclared.Add(mGroup, mGroup.Signatures <> nil);
    end;
    for mIndex := 0 to High(FUnit.Symbols) do
    begin
      if FUnit.Symbols[mIndex].Kind in cRoutineKinds then
      begin
        mKey := AnsiUpperCase(FUnit.Symbols[mIndex].QualifiedName);
        if not FGroups.TryGetValue(mKey, mGroup) then
        begin
          mGroup := TGroup.Create;
          FGroups.Add(mKey, mGroup);
          mDeclared.Add(mGroup, False);
        end;
        mGroup.Overloaded := mGroup.Overloaded or FUnit.Symbols[mIndex].HasDirective(cOverload);
        if (FRanks[mIndex] = ARank) and not mDeclared[mGroup] then
        begin
          mGroup.Add(FUnit.Symbols[mIndex]);
        end;
      end;
    end;
  finally
    mDeclared.Free;
  end;
end;

procedure TScipNames.ReadNames(const APackage: string);
var
  mSpelled: TDictionary<string, string>;
  mGroup: TGroup;
  mKey, mName, mKnown: string;
  mIndex: Integer;
begin
  mSpelled := TDictionary<string, string>.Create;
  try
    SetLength(FNames, Length(FUnit.Symbols));
    for mIndex := 0 to High(FUnit.Symbols) do
    begin
      mName := '';
      if (FUnit.Symbols[mIndex].Kind in cRoutineKinds) and
        FGroups.TryGetValue(AnsiUpperCase(FUnit.Symbols[mIndex].QualifiedName), mGroup) then
      begin
        mName := mGroup.SignatureOf(FUnit.Symbols[mIndex]);
      end;
      mName := TScipSymbols.Global(APackage, FUnit.UnitName, FUnit.Symbols[mIndex], mName);
      // Der Rumpf darf anders geschrieben sein als die Deklaration; es bleibt dasselbe Symbol.
      mKey := AnsiUpperCase(mName);
      if mSpelled.TryGetValue(mKey, mKnown) then
      begin
        mName := mKnown;
      end
      else
      begin
        mSpelled.Add(mKey, mName);
      end;
      FNames[mIndex] := mName;
    end;
  finally
    mSpelled.Free;
  end;
end;

procedure TScipNames.ReadDeclarations;
var
  mFound: TDictionary<string, Integer>;
  mIndex, mKnown: Integer;
begin
  SetLength(FDeclarations, Length(FNames));
  mFound := TDictionary<string, Integer>.Create;
  try
    for mIndex := 0 to High(FNames) do
    begin
      if not mFound.TryGetValue(FNames[mIndex], mKnown) then
      begin
        mFound.Add(FNames[mIndex], mIndex);
        FDeclarations[mIndex] := True;
      end
      else if FRanks[mIndex] < FRanks[mKnown] then
      begin
        mFound[FNames[mIndex]] := mIndex;
        FDeclarations[mIndex] := True;
        FDeclarations[mKnown] := False;
      end;
    end;
  finally
    mFound.Free;
  end;
end;

function TScipNames.IsDeclaration(AIndex: Integer): Boolean;
begin
  Result := FDeclarations[AIndex];
end;

end.
