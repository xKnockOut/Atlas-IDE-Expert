/// <summary>IAtlasRegionFolds über die Rechnung in Atlas.IDE.Editor.Folds.Internals.Regions.</summary>
/// <remarks>
/// IAtlasRegionFolds über die Rechnung in Atlas.IDE.Editor.Folds.Internals.Regions; die Composition des Features reicht
/// die Instanz dem Hosting.</remarks>
unit Atlas.IDE.Editor.Folds.Providers.Regions;

interface

uses
  Atlas.IDE.Editor.Folds.Contract;

type
  TAtlasRegionFoldsProvider = class(TInterfacedObject, IAtlasRegionFolds)
  public
    /// <inheritdoc/>
    function ModeOf(const AValue: string): TAtlasRegionFoldMode;
    /// <inheritdoc/>
    function IsPascal(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function Find(const AText: string): TArray<TAtlasRegion>;
    /// <inheritdoc/>
    function Order(const ARegions: TArray<TAtlasRegion>; AMode: TAtlasRegionFoldMode;
      AKeepLine: Integer): TArray<Integer>;
    /// <inheritdoc/>
    function VisibleLine(const ARegions: TArray<TAtlasRegion>; ALine: Integer): Integer;
  end;

implementation

uses
  Atlas.IDE.Editor.Folds.Internals.Regions;

{ TAtlasRegionFoldsProvider }

function TAtlasRegionFoldsProvider.ModeOf(const AValue: string): TAtlasRegionFoldMode;
begin
  Result := TAtlasRegionFolds.ModeOf(AValue);
end;

function TAtlasRegionFoldsProvider.IsPascal(const AFileName: string): Boolean;
begin
  Result := TAtlasRegionFolds.IsPascal(AFileName);
end;

function TAtlasRegionFoldsProvider.Find(const AText: string): TArray<TAtlasRegion>;
begin
  Result := TAtlasRegionFolds.Find(AText);
end;

function TAtlasRegionFoldsProvider.Order(const ARegions: TArray<TAtlasRegion>; AMode: TAtlasRegionFoldMode;
  AKeepLine: Integer): TArray<Integer>;
begin
  Result := TAtlasRegionFolds.Order(ARegions, AMode, AKeepLine);
end;

function TAtlasRegionFoldsProvider.VisibleLine(const ARegions: TArray<TAtlasRegion>; ALine: Integer): Integer;
begin
  Result := TAtlasRegionFolds.VisibleLine(ARegions, ALine);
end;

end.
