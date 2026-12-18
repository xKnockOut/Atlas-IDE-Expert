/// <summary>Index für Hover, Vervollständigung und Parameterhilfe: der gemeinsame Symbolindex, ergänzt um die
/// Ersatz-Units der IDE (Lsp.IdeUnits) als Rückfall.</summary>
/// <remarks>
/// Index für Hover, Vervollständigung und Parameterhilfe: der gemeinsame Index, ergänzt um die Ersatz-Units der
/// IDE (Lsp.IdeUnits). Gefragt wird immer zuerst der gemeinsame Index; eine Ersatz-Unit zählt nur,
/// wenn er die Unit nicht kennt. Ändern (AddUnit, RemoveFile, Budget) geht nur an den gemeinsamen Index.</remarks>
unit Lsp.Adapters.IdeIndex;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Index.Contract;

type
  TIdeIndex = class(TInterfacedObject, ISymbolIndex)
  private
    FInner: ISymbolIndex;
    FIde: ISymbolIndex;
  public
    /// <summary>AInner ist der gemeinsame Index, AIde der Index der Ersatz-Units.</summary>
    constructor Create(const AInner, AIde: ISymbolIndex);
    /// <summary>Verwirft den Namensindex der Import-Vorschläge zu diesem Index; er hielte sonst die
    /// Ersatz-Units über das Ende hinaus fest.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure AddUnit(const AUnit: TUnitIndex);
    /// <inheritdoc/>
    function AddUnitUnless(const AUnit: TUnitIndex; const AKeep: TUnitKeep): Boolean;
    /// <inheritdoc/>
    procedure RemoveFile(const AFileName: string);
    /// <inheritdoc/>
    function FindUnit(const AUnitName: string; out AUnit: TUnitIndex): Boolean;
    /// <inheritdoc/>
    procedure AddUnitAliases(const AAliases: TArray<TPair<string, string>>);
    /// <inheritdoc/>
    function FindFile(const AFileName: string; out AUnit: TUnitIndex): Boolean;
    /// <inheritdoc/>
    function FindSymbols(const AName: string): TArray<TSymbolLocation>;
    /// <inheritdoc/>
    function HasSymbol(const AName: string; const AMatch: TSymbolMatch): Boolean;
    /// <inheritdoc/>
    function Descendants(const ATypeName: string): TArray<TSymbolLocation>;
    /// <inheritdoc/>
    function Units: TArray<TUnitIndex>;
    /// <inheritdoc/>
    function UnavailableUnits: TArray<TUnitIndex>;
    /// <inheritdoc/>
    function UnitCount: Integer;
    /// <inheritdoc/>
    function SymbolCount: Integer;
    /// <inheritdoc/>
    function MemoryBytes: Int64;
    /// <inheritdoc/>
    function MemoryParts: TIndexMemoryParts;
    /// <inheritdoc/>
    function CompactCount: Integer;
    /// <inheritdoc/>
    function OffloadedCount: Integer;
    /// <inheritdoc/>
    procedure SetBudget(ABytes: Int64);
    /// <inheritdoc/>
    function Budget: Int64;
    /// <inheritdoc/>
    function Generation: Int64;
    /// <inheritdoc/>
    function UsageCount(const AName: string): Integer;
    /// <inheritdoc/>
    function UsageFiles(const AName: string): TArray<string>;
    /// <inheritdoc/>
    function UsagesCounted(const AFileName: string): Boolean;
  end;

implementation

uses
  Atlas.Common.Index.NameIndex;

/// <summary>AFirst, dann ASecond; ohne ASecond AFirst selbst (keine Kopie).</summary>
function Joined(const AFirst, ASecond: TArray<TSymbolLocation>): TArray<TSymbolLocation>;
var
  mIndex: Integer;
begin
  // Kopie: Result darf den Schnappschuss von AFirst nicht verändern.
  Result := Copy(AFirst);
  if Length(ASecond) = 0 then
  begin
    Exit;
  end;
  SetLength(Result, Length(AFirst) + Length(ASecond));
  for mIndex := 0 to High(ASecond) do
  begin
    Result[Length(AFirst) + mIndex] := ASecond[mIndex];
  end;
end;

{ TIdeIndex }

constructor TIdeIndex.Create(const AInner, AIde: ISymbolIndex);
begin
  inherited Create;
  FInner := AInner;
  FIde := AIde;
end;

destructor TIdeIndex.Destroy;
begin
  // Die Vervollständigung fragt TImportNames.Current mit diesem Objekt; wie TSymbolIndex abmelden.
  TImportNames.Forget(Self);
  inherited;
end;

procedure TIdeIndex.AddUnit(const AUnit: TUnitIndex);
begin
  FInner.AddUnit(AUnit);
end;

function TIdeIndex.AddUnitUnless(const AUnit: TUnitIndex; const AKeep: TUnitKeep): Boolean;
begin
  Result := FInner.AddUnitUnless(AUnit, AKeep);
end;

procedure TIdeIndex.RemoveFile(const AFileName: string);
begin
  FInner.RemoveFile(AFileName);
end;

function TIdeIndex.FindUnit(const AUnitName: string; out AUnit: TUnitIndex): Boolean;
begin
  Result := FInner.FindUnit(AUnitName, AUnit) or FIde.FindUnit(AUnitName, AUnit);
end;

procedure TIdeIndex.AddUnitAliases(const AAliases: TArray<TPair<string, string>>);
begin
  FInner.AddUnitAliases(AAliases);
end;

function TIdeIndex.FindFile(const AFileName: string; out AUnit: TUnitIndex): Boolean;
begin
  Result := FInner.FindFile(AFileName, AUnit) or FIde.FindFile(AFileName, AUnit);
end;

function TIdeIndex.FindSymbols(const AName: string): TArray<TSymbolLocation>;
begin
  Result := Joined(FInner.FindSymbols(AName), FIde.FindSymbols(AName));
end;

function TIdeIndex.HasSymbol(const AName: string; const AMatch: TSymbolMatch): Boolean;
begin
  Result := FInner.HasSymbol(AName, AMatch) or FIde.HasSymbol(AName, AMatch);
end;

function TIdeIndex.Descendants(const ATypeName: string): TArray<TSymbolLocation>;
begin
  Result := Joined(FInner.Descendants(ATypeName), FIde.Descendants(ATypeName));
end;

function TIdeIndex.Units: TArray<TUnitIndex>;
var
  mIde: TArray<TUnitIndex>;
  mInner, mIndex: Integer;
begin
  Result := FInner.Units;
  // Ohne Ersatz-Units den Schnappschuss des gemeinsamen Index unverändert weitergeben (keine Kopie).
  mIde := FIde.Units;
  if Length(mIde) = 0 then
  begin
    Exit;
  end;
  mInner := Length(Result);
  Result := Copy(Result);
  SetLength(Result, mInner + Length(mIde));
  for mIndex := 0 to High(mIde) do
  begin
    Result[mInner + mIndex] := mIde[mIndex];
  end;
end;

function TIdeIndex.UnavailableUnits: TArray<TUnitIndex>;
begin
  Result := FInner.UnavailableUnits;
end;

function TIdeIndex.UnitCount: Integer;
begin
  Result := FInner.UnitCount + FIde.UnitCount;
end;

function TIdeIndex.SymbolCount: Integer;
begin
  Result := FInner.SymbolCount + FIde.SymbolCount;
end;

function TIdeIndex.MemoryBytes: Int64;
begin
  Result := FInner.MemoryBytes;
end;

function TIdeIndex.MemoryParts: TIndexMemoryParts;
begin
  Result := FInner.MemoryParts;
end;

function TIdeIndex.CompactCount: Integer;
begin
  Result := FInner.CompactCount;
end;

function TIdeIndex.OffloadedCount: Integer;
begin
  Result := FInner.OffloadedCount;
end;

procedure TIdeIndex.SetBudget(ABytes: Int64);
begin
  FInner.SetBudget(ABytes);
end;

function TIdeIndex.Budget: Int64;
begin
  Result := FInner.Budget;
end;

function TIdeIndex.Generation: Int64;
begin
  // Beide zählen nur hoch: Die Summe ändert sich bei jeder Änderung an einem der beiden.
  Result := FInner.Generation + FIde.Generation;
end;

function TIdeIndex.UsageCount(const AName: string): Integer;
begin
  // Die Ersatz-Units der IDE haben keine Verwendungen.
  Result := FInner.UsageCount(AName);
end;

function TIdeIndex.UsageFiles(const AName: string): TArray<string>;
begin
  Result := FInner.UsageFiles(AName);
end;

function TIdeIndex.UsagesCounted(const AFileName: string): Boolean;
begin
  Result := FInner.UsagesCounted(AFileName);
end;

end.
