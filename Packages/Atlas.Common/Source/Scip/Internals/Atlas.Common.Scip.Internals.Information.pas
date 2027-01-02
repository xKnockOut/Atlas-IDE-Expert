/// <summary>Symbolinformationen einer Unit für den SCIP-Export: Hover-Text, Art und Beziehungen.</summary>
/// <remarks>
/// Framework-Feature Scip (#3959): je Symbol der Unit Signatur und Doku-Kommentar. Typen verweisen auf Vorfahr und
/// Interfaces (is_implementation), Methoden auf jede Methode, die sie überschreiben oder umsetzen (is_implementation
/// und is_reference: Die Suche nach Verwendungen der einen nennt auch die der anderen); beides löst die Namensauflösung
/// im Bereich der Unit auf. Symbole aus Include-Dateien stehen getrennt, mit ihrer Stelle.</remarks>
unit Atlas.Common.Scip.Internals.Information;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Scip.Contract,
  Atlas.Common.Scip.Internals.Targets;

type
  /// <summary>Symbol einer Unit, das in einer Include-Datei steht.</summary>
  TScipIncludedSymbol = record
    FileName: string;
    /// <summary>Stelle des Namens; die Deklaration mit der Rolle Definition, ein Rumpf ohne.</summary>
    Occurrence: TScipOccurrence;
    /// <summary>Symbolinformation; Symbol leer, wenn sie schon an der Deklaration steht.</summary>
    Information: TScipSymbolInformation;
  end;

  /// <summary>Liest die Symbolinformationen einer Unit.</summary>
  TScipInformation = class
  private
    FTargets: TScipTargets;
    FResolver: TNameResolver;
    FTable: TScipUnitTargets;
    FOwn: TList<TScipSymbolInformation>;
    FIncluded: TList<TScipIncludedSymbol>;
    /// <summary>Hängt an AInformation die Beziehung zu AResolved, wenn es ein Symbol des Index ist; AIsReference: wie
    /// bei Methoden auch Verwendung. Jedes Symbol einmal und nie das eigene: IRepo und IRepo&lt;T&gt; teilen
    /// eines.</summary>
    procedure AddRelationship(const AResolved: TResolvedSymbol; AIsReference: Boolean;
      var AInformation: TScipSymbolInformation);
    /// <summary>Hängt an AInformation die Beziehungen des Typs ASymbol zu Vorfahr und Interfaces; bei allem anderen
    /// nichts.</summary>
    procedure AddAncestors(const ASymbol: TIndexSymbol; var AInformation: TScipSymbolInformation);
    /// <summary>Symbolinformation des Symbols AIndex, das die Methoden AOverridden überschreibt.</summary>
    function InformationOf(AIndex: Integer; const AOverridden: TArray<TResolvedSymbol>): TScipSymbolInformation;
    /// <summary>Geht die Symbole der Unit durch; Informationen je Name nur an der Deklaration, nicht am
    /// Rumpf.</summary>
    procedure Collect;
  public
    /// <summary>Liest die Informationen zur Unit von ATable; ATargets, AResolver und ATable gehören dem Aufrufer.
    /// </summary>
    constructor Create(ATargets: TScipTargets; AResolver: TNameResolver; ATable: TScipUnitTargets);
    destructor Destroy; override;
    /// <summary>Symbolinformation von ASymbol mit dem Symbolnamen AName: Art, Name, Signatur und Kurzdoku, ohne
    /// Beziehungen.</summary>
    class function Describe(const ASymbol: TIndexSymbol; const AName: string): TScipSymbolInformation; static;
    /// <summary>Informationen der Symbole in der Datei der Unit.</summary>
    function Own: TArray<TScipSymbolInformation>;
    /// <summary>Symbole der Unit in Include-Dateien.</summary>
    function Included: TArray<TScipIncludedSymbol>;
  end;

implementation

uses
  Atlas.Common.Scip.Internals.Symbols;

constructor TScipInformation.Create(ATargets: TScipTargets; AResolver: TNameResolver; ATable: TScipUnitTargets);
begin
  inherited Create;
  FTargets := ATargets;
  FResolver := AResolver;
  FTable := ATable;
  FOwn := TList<TScipSymbolInformation>.Create;
  FIncluded := TList<TScipIncludedSymbol>.Create;
  Collect;
end;

destructor TScipInformation.Destroy;
begin
  FIncluded.Free;
  FOwn.Free;
  inherited;
end;

procedure TScipInformation.AddRelationship(const AResolved: TResolvedSymbol; AIsReference: Boolean;
  var AInformation: TScipSymbolInformation);
var
  mTarget: TScipTarget;
  mRelationship: TScipRelationship;
begin
  if not FTargets.FindResolved(FTable, AResolved, mTarget) or (mTarget.Symbol = AInformation.Symbol) then
  begin
    Exit;
  end;
  for mRelationship in AInformation.Relationships do
  begin
    if mRelationship.Symbol = mTarget.Symbol then
    begin
      Exit;
    end;
  end;
  mRelationship := Default(TScipRelationship);
  mRelationship.Symbol := mTarget.Symbol;
  mRelationship.IsReference := AIsReference;
  mRelationship.IsImplementation := True;
  AInformation.Relationships := AInformation.Relationships + [mRelationship];
end;

procedure TScipInformation.AddAncestors(const ASymbol: TIndexSymbol; var AInformation: TScipSymbolInformation);
var
  mType, mAncestor: TResolvedSymbol;
  mIndex: Integer;
begin
  mType := TResolvedSymbol.FromIndex(FTable.UnitIndex, ASymbol);
  for mIndex := 0 to High(ASymbol.Ancestors) do
  begin
    if FResolver.ResolveTypeTextFrom(FTable.UnitIndex, mType.AncestorText(mIndex), mAncestor) then
    begin
      AddRelationship(mAncestor, False, AInformation);
    end;
  end;
end;

class function TScipInformation.Describe(const ASymbol: TIndexSymbol; const AName: string): TScipSymbolInformation;
begin
  Result := Default(TScipSymbolInformation);
  Result.Symbol := AName;
  Result.Kind := TScipSymbols.KindOf(ASymbol.Kind);
  Result.DisplayName := ASymbol.Name;
  if ASymbol.Signature <> '' then
  begin
    Result.Documentation := TArray<string>.Create(TScipSymbols.CodeBlock(ASymbol.Signature));
  end;
  if ASymbol.Summary <> '' then
  begin
    Result.Documentation := Result.Documentation + [ASymbol.Summary];
  end;
end;

function TScipInformation.InformationOf(AIndex: Integer;
  const AOverridden: TArray<TResolvedSymbol>): TScipSymbolInformation;
var
  mOverridden: TResolvedSymbol;
begin
  Result := Describe(FTable.UnitIndex.Symbols[AIndex], FTable.Names[AIndex]);
  AddAncestors(FTable.UnitIndex.Symbols[AIndex], Result);
  for mOverridden in AOverridden do
  begin
    AddRelationship(mOverridden, True, Result);
  end;
end;

procedure TScipInformation.Collect;
var
  mOverrides: TResolvedOverrides;
  mIncluded: TScipIncludedSymbol;
  mIndex: Integer;
begin
  mOverrides := FResolver.Queries.OverriddenMethods(FTable.UnitIndex);
  for mIndex := 0 to High(FTable.Names) do
  begin
    mIncluded := Default(TScipIncludedSymbol);
    if FTable.IsDeclaration(mIndex) then
    begin
      mIncluded.Information := InformationOf(mIndex, mOverrides[mIndex]);
    end;
    mIncluded.FileName := FTable.UnitIndex.Symbols[mIndex].FileName;
    if mIncluded.FileName <> '' then
    begin
      mIncluded.Occurrence.Range := FTable.UnitIndex.Symbols[mIndex].SelectionRange;
      mIncluded.Occurrence.Symbol := FTable.Names[mIndex];
      mIncluded.Occurrence.Roles := cScipRoleDefinition * Ord(FTable.IsDeclaration(mIndex));
      FIncluded.Add(mIncluded);
    end
    else if FTable.IsDeclaration(mIndex) then
    begin
      FOwn.Add(mIncluded.Information);
    end;
  end;
end;

function TScipInformation.Own: TArray<TScipSymbolInformation>;
begin
  Result := FOwn.ToArray;
end;

function TScipInformation.Included: TArray<TScipIncludedSymbol>;
begin
  Result := FIncluded.ToArray;
end;

end.
