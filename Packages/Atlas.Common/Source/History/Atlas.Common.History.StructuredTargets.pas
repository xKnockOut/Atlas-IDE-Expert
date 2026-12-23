/// <summary>Findet beim Vergleich zweier Stände einer Unit, wohin das Entfernte im selben Commit umgezogen
/// ist.</summary>
/// <remarks>
/// Verglichen wird, was in der Unit entfernt ist, mit allem, was in den anderen Units des Commits neu ist: Stand ein
/// Teil dort schon vorher, ist nichts dorthin umgezogen. Die Zuordnung macht TStructuredMatching mit den Regeln
/// zwischen Units. Ein Typ zieht mit seinen Mitgliedern um; was von ihnen in einer anderen Klasse angekommen ist, steht
/// für sich. Die anderen Units werden nur gelesen, wenn etwas entfernt ist.</remarks>
unit Atlas.Common.History.StructuredTargets;

interface

uses
  System.Generics.Collections,
  Atlas.Common.History.ComparedStands,
  Atlas.Common.History.StructuredParts;

type
  /// <summary>Eine andere Unit, die im selben Commit geändert wurde.</summary>
  TStructuredUnitText = record
    FileName: string;
    /// <summary>Stand vor dem Commit; leer, wenn die Unit neu ist.</summary>
    OldText: string;
    NewText: string;
  end;

  /// <summary>Wohin ein entfernter Eintrag umgezogen ist.</summary>
  TStructuredTarget = record
    /// <summary>Andere Unit (TStructuredUnitText.FileName); leer, wenn er nirgends angekommen ist.</summary>
    FileName: string;
    /// <summary>Name dort, mit Typ davor.</summary>
    Name: string;
    /// <summary>Erste Zeile dort ab 0, bei einer Routine die des Rumpfs.</summary>
    Line: Integer;
    /// <summary>Beim Umzug hat sich der Rumpf geändert, bei einem Typ er selbst oder einer seiner Rümpfe.</summary>
    BodyChanged: Boolean;
  end;

  /// <summary>Sucht, wohin die entfernten Teile einer Unit im selben Commit umgezogen sind.</summary>
  TStructuredTargets = class
  private
    FPair: TComparedStands;
    /// <summary>Entfernte Teile und ihre Stellen im alten Stand.</summary>
    FRemoved: TArray<TStructuredPart>;
    FRemovedAt: TArray<Integer>;
    /// <summary>Teile, die in anderen Units neu sind, und deren Dateien.</summary>
    FArrived: TArray<TStructuredPart>;
    FArrivedIn: TArray<string>;
    /// <summary>Je entferntem Teil seine Stelle in FArrived; -1 ohne.</summary>
    FFound: TArray<Integer>;
    /// <summary>Entfernter Typ → Stelle in FRemoved.</summary>
    FTypes: TDictionary<string, Integer>;
    /// <summary>Bestimmt FRemoved und FTypes.</summary>
    procedure CollectRemoved;
    /// <summary>Bestimmt FArrived aus AUnits.</summary>
    procedure CollectArrived(const AUnits: TArray<TStructuredUnitText>);
    /// <summary>Bestimmt FFound.</summary>
    procedure Match;
    /// <summary>Entfernter Typ, zu dem der Teil AIndex aus FRemoved gehört, bei einem Typ der darum; -1 ohne.</summary>
    function OuterOf(AIndex: Integer): Integer;
    /// <summary>Ist der Teil AIndex mit dem Typ AOuter umgezogen?</summary>
    function WentWith(AIndex, AOuter: Integer): Boolean;
    /// <summary>Hat sich der Teil AIndex beim Umzug geändert?</summary>
    function BodyChanged(AIndex: Integer): Boolean;
    /// <summary>Ziel des Teils AIndex aus FRemoved.</summary>
    function TargetOf(AIndex: Integer): TStructuredTarget;
  public
    /// <summary>Sucht in AUnits nach den Teilen, die in APair entfernt sind.</summary>
    constructor Create(APair: TComparedStands; const AUnits: TArray<TStructuredUnitText>);
    destructor Destroy; override;
    /// <summary>Je Teil des alten Stands sein Ziel; AAlone: Er ist nicht mit seinem Typ umgezogen und steht für sich.
    /// </summary>
    procedure Read(out ATargets: TArray<TStructuredTarget>; out AAlone: TArray<Boolean>);
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.History.StructuredMatching;

{ TStructuredTargets }

constructor TStructuredTargets.Create(APair: TComparedStands; const AUnits: TArray<TStructuredUnitText>);
begin
  inherited Create;
  FPair := APair;
  FTypes := TDictionary<string, Integer>.Create;
  if AUnits <> nil then
  begin
    CollectRemoved;
  end;
  if FRemoved <> nil then
  begin
    CollectArrived(AUnits);
    Match;
  end;
end;

destructor TStructuredTargets.Destroy;
begin
  FTypes.Free;
  inherited Destroy;
end;

/// <summary>Kann APart in eine andere Unit umziehen? Units, Abschnitte, Vorwärtsdeklarationen und Übriges nicht.
/// </summary>
function CanMoveOut(const APart: TStructuredPart): Boolean;
begin
  Result := (APart.Kind in [TStructuredPartKind.TypeDecl, TStructuredPartKind.Field, TStructuredPartKind.Routine,
    TStructuredPartKind.PropertyDecl, TStructuredPartKind.Value]) and
    ((APart.Kind <> TStructuredPartKind.TypeDecl) or (APart.Name = ''));
end;

procedure TStructuredTargets.CollectRemoved;
var
  mParts: TList<TStructuredPart>;
  mPart: TStructuredPart;
  mIndex: Integer;
begin
  SetLength(FRemovedAt, Length(FPair.Old.Parts));
  mParts := TList<TStructuredPart>.Create;
  try
    for mIndex := 0 to High(FPair.Old.Parts) do
    begin
      mPart := FPair.Old.Parts[mIndex];
      if not FPair.Matching.Taken[mIndex] and CanMoveOut(mPart) then
      begin
        FRemovedAt[mParts.Count] := mIndex;
        if (mPart.Kind = TStructuredPartKind.TypeDecl) and not FTypes.ContainsKey(mPart.OwnerKey) then
        begin
          FTypes.Add(mPart.OwnerKey, mParts.Count);
        end;
        mParts.Add(mPart);
      end;
    end;
    FRemoved := mParts.ToArray;
  finally
    mParts.Free;
  end;
end;

procedure TStructuredTargets.CollectArrived(const AUnits: TArray<TStructuredUnitText>);
var
  mParts: TList<TStructuredPart>;
  mFiles: TList<string>;
  mUnit: TStructuredUnitText;
  mPair: TComparedStands;
  mIndex: Integer;
begin
  mFiles := nil;
  mParts := TList<TStructuredPart>.Create;
  try
    mFiles := TList<string>.Create;
    for mUnit in AUnits do
    begin
      mPair := TComparedStands.Create(mUnit.OldText, mUnit.NewText);
      try
        if not mPair.Parsed then
        begin
          Continue;
        end;
        for mIndex := 0 to High(mPair.New.Parts) do
        begin
          if (mPair.Matching.Matches[mIndex].Old < 0) and CanMoveOut(mPair.New.Parts[mIndex]) then
          begin
            mParts.Add(mPair.New.Parts[mIndex]);
            mFiles.Add(mUnit.FileName);
          end;
        end;
      finally
        mPair.Free;
      end;
    end;
    FArrived := mParts.ToArray;
    FArrivedIn := mFiles.ToArray;
  finally
    mFiles.Free;
    mParts.Free;
  end;
end;

procedure TStructuredTargets.Match;
var
  mMatching: TStructuredMatching;
  mIndex: Integer;
begin
  SetLength(FFound, Length(FRemoved));
  for mIndex := 0 to High(FFound) do
  begin
    FFound[mIndex] := -1;
  end;
  mMatching := TStructuredMatching.Create(FRemoved, FArrived, True);
  try
    for mIndex := 0 to High(FArrived) do
    begin
      if mMatching.Matches[mIndex].Old >= 0 then
      begin
        FFound[mMatching.Matches[mIndex].Old] := mIndex;
      end;
    end;
  finally
    mMatching.Free;
  end;
end;

function TStructuredTargets.OuterOf(AIndex: Integer): Integer;
var
  mOwner: string;
begin
  mOwner := FRemoved[AIndex].OwnerKey;
  if FRemoved[AIndex].Kind = TStructuredPartKind.TypeDecl then
  begin
    mOwner := mOwner.Substring(0, mOwner.LastIndexOf('.'));
  end;
  if not FTypes.TryGetValue(mOwner, Result) then
  begin
    Result := -1;
  end;
end;

function TStructuredTargets.WentWith(AIndex, AOuter: Integer): Boolean;
var
  mPart, mOuter: Integer;
begin
  mPart := FFound[AIndex];
  mOuter := FFound[AOuter];
  Result := (mPart >= 0) and (mOuter >= 0) and (FArrivedIn[mPart] = FArrivedIn[mOuter]) and
    (FArrived[mPart].OwnerKey + '.').StartsWith(FArrived[mOuter].OwnerKey + '.');
end;

function TStructuredTargets.BodyChanged(AIndex: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := FRemoved[AIndex].AfterName <> FArrived[FFound[AIndex]].AfterName;
  if FRemoved[AIndex].Kind <> TStructuredPartKind.TypeDecl then
  begin
    Exit;
  end;
  // Die Deklarationen stehen im Text des Typs, die Rümpfe nicht.
  for mIndex := 0 to High(FRemoved) do
  begin
    if not Result and (FRemoved[mIndex].Kind = TStructuredPartKind.Routine) and
      (FRemoved[mIndex].OwnerKey + '.').StartsWith(FRemoved[AIndex].OwnerKey + '.') then
    begin
      Result := not WentWith(mIndex, AIndex) or BodyChanged(mIndex);
    end;
  end;
end;

function TStructuredTargets.TargetOf(AIndex: Integer): TStructuredTarget;
var
  mPart: TStructuredPart;
  mPiece: Integer;
begin
  Result := Default(TStructuredTarget);
  if FFound[AIndex] < 0 then
  begin
    Exit;
  end;
  mPart := FArrived[FFound[AIndex]];
  Result.FileName := FArrivedIn[FFound[AIndex]];
  Result.Name := mPart.FullName;
  Result.Line := mPart.FirstLine;
  if mPart.FindPiece(True, mPiece) then
  begin
    Result.Line := mPart.Pieces[mPiece].FirstLine;
  end;
  Result.BodyChanged := BodyChanged(AIndex);
end;

procedure TStructuredTargets.Read(out ATargets: TArray<TStructuredTarget>; out AAlone: TArray<Boolean>);
var
  mIndex, mOuter: Integer;
begin
  ATargets := nil;
  AAlone := nil;
  SetLength(ATargets, Length(FPair.Old.Parts));
  SetLength(AAlone, Length(FPair.Old.Parts));
  for mIndex := 0 to High(FRemoved) do
  begin
    ATargets[FRemovedAt[mIndex]] := TargetOf(mIndex);
    mOuter := OuterOf(mIndex);
    AAlone[FRemovedAt[mIndex]] := (FFound[mIndex] >= 0) and (mOuter >= 0) and not WentWith(mIndex, mOuter);
  end;
end;

end.
