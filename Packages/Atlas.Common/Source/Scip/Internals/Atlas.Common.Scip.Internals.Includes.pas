/// <summary>Include-Dateien als eigene Dokumente des SCIP-Exports.</summary>
/// <remarks>
/// Framework-Feature Scip (#3959): sammelt die Symbole, die Units in Include-Dateien unter der Wurzel deklarieren, und
/// macht daraus je Include-Datei ein Dokument mit Definitionen und Symbolinformationen. Binden mehrere Units dieselbe
/// Datei ein, stehen die Symbole aller Units darin, denn jede Unit bekommt eigene. Verwendungen innerhalb einer
/// Include-Datei fehlen: Index und Namensauflösung lesen aus ihr nur Deklarationen, find_references auch.</remarks>
unit Atlas.Common.Scip.Internals.Includes;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Scip.Contract,
  Atlas.Common.Scip.Internals.Information,
  Atlas.Common.Scip.Internals.Targets;

type
  /// <summary>Sammelt die Include-Dateien eines Exports; von mehreren Threads benutzbar.</summary>
  TScipIncludes = class
  private type
    /// <summary>Symbole aus Include-Dateien einer Unit.</summary>
    TUnitPart = record
      UnitFile: string;
      Symbols: TArray<TScipIncludedSymbol>;
    end;
  private
    FTargets: TScipTargets;
    /// <summary>Schützt FParts.</summary>
    FLock: TObject;
    FParts: TList<TUnitPart>;
    /// <summary>Teile nach Datei der Unit, unabhängig von der Reihenfolge der Dokumente.</summary>
    function SortedParts: TArray<TUnitPart>;
  public
    /// <summary>Leere Sammlung; ATargets (gehört dem Aufrufer) sagt, welche Dateien Dokumente werden.</summary>
    constructor Create(ATargets: TScipTargets);
    destructor Destroy; override;
    /// <summary>Nimmt die Symbole ASymbols auf, die die Unit aus AUnitFile in Include-Dateien deklariert.</summary>
    procedure Add(const AUnitFile: string; const ASymbols: TArray<TScipIncludedSymbol>);
    /// <summary>Dokumente der gesammelten Include-Dateien nach Pfad; Dateien außerhalb der Wurzel und solche, die
    /// selbst als Unit ein Dokument sind, fehlen (ihre Symbole sind extern).</summary>
    function Documents: TArray<TScipDocument>;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Defaults,
  Atlas.Common.Documents.Contract;

type
  /// <summary>Eine Include-Datei beim Sammeln; Listen, weil große Dateien viele tausend Symbole haben.</summary>
  TIncludeFile = class
  private
    FRelativePath: string;
    FOccurrences: TList<TScipOccurrence>;
    FSymbols: TList<TScipSymbolInformation>;
  public
    /// <summary>Leere Datei mit dem Pfad ARelativePath unter der Wurzel.</summary>
    constructor Create(const ARelativePath: string);
    destructor Destroy; override;
    /// <summary>Nimmt Vorkommen und Symbolinformation von ASymbol auf.</summary>
    procedure Add(const ASymbol: TScipIncludedSymbol);
    /// <summary>Dokument mit den Vorkommen in Reihenfolge ihrer Stelle.</summary>
    function Document: TScipDocument;
  end;

/// <summary>Reihenfolge zweier Vorkommen: nach Stelle, an derselben nach Symbolname.</summary>
function CompareOccurrences(const ALeft, ARight: TScipOccurrence): Integer;
begin
  Result := TTextPosition.Compare(ALeft.Range.StartPos, ARight.Range.StartPos);
  if Result = 0 then
  begin
    Result := CompareStr(ALeft.Symbol, ARight.Symbol);
  end;
end;

{ TIncludeFile }

constructor TIncludeFile.Create(const ARelativePath: string);
begin
  inherited Create;
  FRelativePath := ARelativePath;
  FOccurrences := TList<TScipOccurrence>.Create;
  FSymbols := TList<TScipSymbolInformation>.Create;
end;

destructor TIncludeFile.Destroy;
begin
  FSymbols.Free;
  FOccurrences.Free;
  inherited;
end;

procedure TIncludeFile.Add(const ASymbol: TScipIncludedSymbol);
begin
  FOccurrences.Add(ASymbol.Occurrence);
  if ASymbol.Information.Symbol <> '' then
  begin
    FSymbols.Add(ASymbol.Information);
  end;
end;

function TIncludeFile.Document: TScipDocument;
begin
  Result := Default(TScipDocument);
  Result.RelativePath := FRelativePath;
  Result.Occurrences := FOccurrences.ToArray;
  Result.Symbols := FSymbols.ToArray;
  TArray.Sort<TScipOccurrence>(Result.Occurrences, TComparer<TScipOccurrence>.Construct(CompareOccurrences));
end;

{ TScipIncludes }

constructor TScipIncludes.Create(ATargets: TScipTargets);
begin
  inherited Create;
  FTargets := ATargets;
  FLock := TObject.Create;
  FParts := TList<TUnitPart>.Create;
end;

destructor TScipIncludes.Destroy;
begin
  FParts.Free;
  FLock.Free;
  inherited;
end;

procedure TScipIncludes.Add(const AUnitFile: string; const ASymbols: TArray<TScipIncludedSymbol>);
var
  mPart: TUnitPart;
begin
  if ASymbols = nil then
  begin
    Exit;
  end;
  mPart.UnitFile := AUnitFile;
  mPart.Symbols := ASymbols;
  System.TMonitor.Enter(FLock);
  try
    FParts.Add(mPart);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TScipIncludes.SortedParts: TArray<TUnitPart>;
begin
  System.TMonitor.Enter(FLock);
  try
    Result := FParts.ToArray;
  finally
    System.TMonitor.Exit(FLock);
  end;
  TArray.Sort<TUnitPart>(Result, TComparer<TUnitPart>.Construct(
    function(const ALeft, ARight: TUnitPart): Integer
    begin
      Result := CompareStr(ALeft.UnitFile, ARight.UnitFile);
    end));
end;

function TScipIncludes.Documents: TArray<TScipDocument>;
var
  mFiles: TObjectDictionary<string, TIncludeFile>;
  mFile: TIncludeFile;
  mPart: TUnitPart;
  mSymbol: TScipIncludedSymbol;
  mPath: string;
  mIndex: Integer;
begin
  mFiles := TObjectDictionary<string, TIncludeFile>.Create([doOwnsValues]);
  try
    for mPart in SortedParts do
    begin
      for mSymbol in mPart.Symbols do
      begin
        if FTargets.IsIncludeDocument(mSymbol.FileName, mPath) then
        begin
          if not mFiles.TryGetValue(TScipPaths.KeyOf(mPath), mFile) then
          begin
            mFile := TIncludeFile.Create(mPath);
            mFiles.Add(TScipPaths.KeyOf(mPath), mFile);
          end;
          mFile.Add(mSymbol);
        end;
      end;
    end;
    SetLength(Result, mFiles.Count);
    mIndex := 0;
    for mFile in mFiles.Values do
    begin
      Result[mIndex] := mFile.Document;
      Inc(mIndex);
    end;
  finally
    mFiles.Free;
  end;
  TArray.Sort<TScipDocument>(Result, TComparer<TScipDocument>.Construct(
    function(const ALeft, ARight: TScipDocument): Integer
    begin
      Result := CompareStr(ALeft.RelativePath, ARight.RelativePath);
    end));
end;

end.
