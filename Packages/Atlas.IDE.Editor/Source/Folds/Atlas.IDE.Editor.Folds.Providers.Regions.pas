unit Atlas.IDE.Editor.Folds.Providers.Regions;

// IAtlasRegionFolds über die Rechnung in Atlas.IDE.Editor.Folds.Regions; die Composition des Features reicht die
// Instanz dem Hosting.

interface

uses
  Atlas.IDE.Editor.Folds.Contract;

type
  TAtlasRegionFoldsProvider = class(TInterfacedObject, IAtlasRegionFolds)
  public
    function ModeOf(const AValue: string): TAtlasRegionFoldMode;
    function IsPascal(const AFileName: string): Boolean;
    function Find(const AText: string): TArray<TAtlasRegion>;
    function Order(const ARegions: TArray<TAtlasRegion>; AMode: TAtlasRegionFoldMode;
      AKeepLine: Integer): TArray<Integer>;
    function VisibleLine(const ARegions: TArray<TAtlasRegion>; ALine: Integer): Integer;
  end;

implementation

uses
  Atlas.IDE.Editor.Folds.Regions;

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
