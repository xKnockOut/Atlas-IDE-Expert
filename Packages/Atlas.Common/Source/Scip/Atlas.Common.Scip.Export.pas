/// <summary>Symbolindex als SCIP-Dokumente.</summary>
/// <remarks>
/// Framework-Feature Scip (#3959): baut je Unit des Projekts ein SCIP-Dokument aus Vorkommen (TScipDocumentRun) und
/// Symbolinformationen (TScipInformation), dazu eines je Include-Datei mit Deklarationen (TScipIncludes) und die
/// externen Symbole (TScipTargets). Document läuft auf mehreren Threads zugleich, jeder mit eigener Namensauflösung;
/// das Ergebnis ist mit jeder Zahl von Threads und in jeder Reihenfolge gleich.</remarks>
unit Atlas.Common.Scip.Export;

interface

uses
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.References,
  Atlas.Common.Scip.Contract,
  Atlas.Common.Scip.Internals.Includes,
  Atlas.Common.Scip.Internals.Targets;

type
  /// <summary>Woraus der Export liest: Index, Dateitexte und die Wurzel, zu der Pfade relativ werden.</summary>
  TScipExportSource = record
    Index: ISymbolIndex;
    ReadText: TReferenceReadText;
    Root: string;
    /// <summary>Dateien, die Dokumente werden, wenn sie unter Root liegen; Ziele in anderen Units sind externe
    /// Symbole.</summary>
    Files: TArray<string>;
    /// <summary>Wahl unter gleichnamigen Units wie in den Namensauflösungen der Dokumente; nil ohne.</summary>
    UnitChoice: TUnitChoiceFunc;
    /// <summary>Schreibweise der Pfade auf der Platte; nil = wie in Files und den Include-Anweisungen.</summary>
    Spelling: TScipSpelling;
  end;

  /// <summary>Ein Exportlauf; sammelt externe Symbole und Include-Dateien über alle Dokumente.</summary>
  TScipExport = class
  private
    FSource: TScipExportSource;
    FTargets: TScipTargets;
    FIncludes: TScipIncludes;
  public
    /// <summary>Export über die Daten aus ASource; Dokumente entstehen erst je Unit in Document. Dateien
    /// außerhalb von ASource.Files gelten als extern.</summary>
    constructor Create(const ASource: TScipExportSource);
    destructor Destroy; override;
    /// <summary>Lädt über AResolver die Units, die die Dokumente einbinden, in den Index. Danach hängt keine Abfrage
    /// über den ganzen Index mehr davon ab, welches Dokument zuerst eine Bibliothek nachlädt.</summary>
    procedure LoadUses(AResolver: TNameResolver);
    /// <summary>Dokument der Unit AUnit über AResolver (je Thread ein eigener); False, wenn ihre Datei nicht lesbar
    /// ist oder außerhalb der Wurzel liegt.</summary>
    function Document(AResolver: TNameResolver; const AUnit: TUnitIndex; out ADocument: TScipDocument): Boolean;
    /// <summary>Dokumente der Include-Dateien unter der Wurzel, in denen die bisherigen Dokumente Symbole deklarieren,
    /// nach Pfad.</summary>
    function IncludeDocuments: TArray<TScipDocument>;
    /// <summary>Externe Symbole, auf die die bisherigen Dokumente verweisen, nach Namen sortiert.</summary>
    function ExternalSymbols: TArray<TScipSymbolInformation>;
    /// <summary>Zahl der Dateien aus TScipExportSource.Files außerhalb der Wurzel; sie bekommen kein
    /// Dokument.</summary>
    function OutsideCount: Integer;
  end;

implementation

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Scip.Internals.Document,
  Atlas.Common.Scip.Internals.Information;

constructor TScipExport.Create(const ASource: TScipExportSource);
begin
  inherited Create;
  FSource := ASource;
  FTargets := TScipTargets.Create(ASource.Index, ASource.Files, ASource.Root, ASource.Spelling);
  FTargets.UnitChoice := ASource.UnitChoice;
  FIncludes := TScipIncludes.Create(FTargets);
end;

destructor TScipExport.Destroy;
begin
  FIncludes.Free;
  FTargets.Free;
  inherited;
end;

procedure TScipExport.LoadUses(AResolver: TNameResolver);
var
  mFile, mName: string;
  mUnit, mUsed: TUnitIndex;
begin
  for mFile in FSource.Files do
  begin
    if FSource.Index.FindFile(mFile, mUnit) then
    begin
      for mName in mUnit.InterfaceUses + mUnit.ImplementationUses do
      begin
        AResolver.FindUnit(mName, mUsed);
      end;
    end;
  end;
end;

function TScipExport.Document(AResolver: TNameResolver; const AUnit: TUnitIndex;
  out ADocument: TScipDocument): Boolean;
var
  mText: string;
  mTree: TSyntaxTree;
  mTable: TScipUnitTargets;
  mRun: TScipDocumentRun;
  mInformation: TScipInformation;
begin
  ADocument := Default(TScipDocument);
  Result := FTargets.DocumentPath(AUnit.FileName, ADocument.RelativePath) and
    Assigned(FSource.ReadText) and FSource.ReadText(AUnit.FileName, mText);
  if not Result then
  begin
    Exit;
  end;
  mTable := FTargets.TableOf(AUnit);
  mInformation := TScipInformation.Create(FTargets, AResolver, mTable);
  try
    mTree := TSyntaxTreeCache.Parse(mText);
    try
      mRun := TScipDocumentRun.Create(FTargets, mTable, AResolver, FSource.Index, mTree);
      try
        ADocument.Occurrences := mRun.Occurrences;
        ADocument.Symbols := TArray<TScipSymbolInformation>.Create(mRun.UnitInformation) + mInformation.Own +
          mRun.Informations;
      finally
        mRun.Free;
      end;
    finally
      mTree.Free;
    end;
    FIncludes.Add(AUnit.FileName, mInformation.Included);
  finally
    mInformation.Free;
  end;
end;

function TScipExport.IncludeDocuments: TArray<TScipDocument>;
begin
  Result := FIncludes.Documents;
end;

function TScipExport.ExternalSymbols: TArray<TScipSymbolInformation>;
begin
  Result := FTargets.ExternalSymbols;
end;

function TScipExport.OutsideCount: Integer;
begin
  Result := FTargets.OutsideCount;
end;

end.
