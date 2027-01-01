/// <summary>IAtlasBlockFolds über die Rechnung in Atlas.IDE.Editor.Folds.Internals.Blocks.</summary>
/// <remarks>
/// IAtlasBlockFolds über die Rechnung in Atlas.IDE.Editor.Folds.Internals.Blocks; die Composition des Features reicht
/// die Instanz dem Hosting.</remarks>
unit Atlas.IDE.Editor.Folds.Providers.Blocks;

interface

uses
  System.JSON,
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Editor.Folds.Contract.Blocks;

type
  TAtlasBlockFoldsProvider = class(TInterfacedObject, IAtlasBlockFolds)
  public
    /// <inheritdoc/>
    function Params(const AUri: string): string;
    /// <inheritdoc/>
    function FromJson(const AValue: TJSONValue): TArray<TAtlasBlockFold>;
    /// <inheritdoc/>
    function Innermost(const ABlocks: TArray<TAtlasBlockFold>; ALine, AMinLines: Integer): Integer;
    /// <inheritdoc/>
    function Large(const ABlocks: TArray<TAtlasBlockFold>; AMinLines: Integer): TArray<TAtlasBlockFold>;
    /// <inheritdoc/>
    function Markers(const AText: string): TArray<TAtlasBlockMarker>;
    /// <inheritdoc/>
    function Folded(const AMarkers: TArray<TAtlasBlockMarker>): TArray<TAtlasFoldedBlock>;
    /// <inheritdoc/>
    function FoldEdits(const AText: string; const ABlocks: TArray<TAtlasBlockFold>): TAtlasTextEdits;
    /// <inheritdoc/>
    function RemoveEdits(const AMarkers: TArray<TAtlasBlockMarker>): TAtlasTextEdits;
  end;

implementation

uses
  Atlas.IDE.Editor.Folds.Internals.Blocks;

{ TAtlasBlockFoldsProvider }

function TAtlasBlockFoldsProvider.Params(const AUri: string): string;
begin
  Result := TAtlasBlockFolds.Params(AUri);
end;

function TAtlasBlockFoldsProvider.FromJson(const AValue: TJSONValue): TArray<TAtlasBlockFold>;
begin
  Result := TAtlasBlockFolds.FromJson(AValue);
end;

function TAtlasBlockFoldsProvider.Innermost(const ABlocks: TArray<TAtlasBlockFold>; ALine,
  AMinLines: Integer): Integer;
begin
  Result := TAtlasBlockFolds.Innermost(ABlocks, ALine, AMinLines);
end;

function TAtlasBlockFoldsProvider.Large(const ABlocks: TArray<TAtlasBlockFold>;
  AMinLines: Integer): TArray<TAtlasBlockFold>;
begin
  Result := TAtlasBlockFolds.Large(ABlocks, AMinLines);
end;

function TAtlasBlockFoldsProvider.Markers(const AText: string): TArray<TAtlasBlockMarker>;
begin
  Result := TAtlasBlockFolds.Markers(AText);
end;

function TAtlasBlockFoldsProvider.Folded(const AMarkers: TArray<TAtlasBlockMarker>): TArray<TAtlasFoldedBlock>;
begin
  Result := TAtlasBlockFolds.Folded(AMarkers);
end;

function TAtlasBlockFoldsProvider.FoldEdits(const AText: string;
  const ABlocks: TArray<TAtlasBlockFold>): TAtlasTextEdits;
begin
  Result := TAtlasBlockFolds.FoldEdits(AText, ABlocks);
end;

function TAtlasBlockFoldsProvider.RemoveEdits(const AMarkers: TArray<TAtlasBlockMarker>): TAtlasTextEdits;
begin
  Result := TAtlasBlockFolds.RemoveEdits(AMarkers);
end;

end.
