/// <summary>Listen mit Kennung im Ergebnisfenster für die Module.</summary>
/// <remarks>
/// IAtlasResultsItems (#3093) über TAtlasIdeResultsWindow: Module zeigen Listen mit Kennung im Ergebnisfenster,
/// ohne dessen Units einzubinden. Erzeugt nur die Kompositionswurzel (Atlas.IDE.Base.Shell.Composition.BaseContracts).
/// </remarks>
unit Atlas.IDE.Base.Shell.Adapters.ResultsItems;

interface

uses
  Atlas.IDE.Base.Foundation.Results;

type
  TAtlasIdeResultsItems = class(TInterfacedObject, IAtlasResultsItems)
  public
    /// <inheritdoc/>
    procedure ShowItems(const AList: TAtlasResultsItemList);
    /// <inheritdoc/>
    function RefreshItems(const AList: TAtlasResultsItemList): Boolean;
    /// <inheritdoc/>
    procedure ReleaseItems(const AOwner: string);
  end;

implementation

uses
  Atlas.IDE.Base.Platform.Results.Items,
  Atlas.IDE.Base.Platform.Results.Frame,
  Atlas.IDE.Base.Platform.Results.Window;

{ TAtlasIdeResultsItems }

procedure TAtlasIdeResultsItems.ShowItems(const AList: TAtlasResultsItemList);
begin
  TAtlasIdeResultsWindow.ShowItems(AList);
end;

function TAtlasIdeResultsItems.RefreshItems(const AList: TAtlasResultsItemList): Boolean;
var
  mFrame: TAtlasResultsFrame;
begin
  mFrame := TAtlasIdeResultsWindow.ExistingFrame;
  Result := (mFrame <> nil) and mFrame.Items.ShowsItemsOf(AList.Owner);
  if Result then
  begin
    mFrame.Items.Show(AList);
  end;
end;

procedure TAtlasIdeResultsItems.ReleaseItems(const AOwner: string);
begin
  TAtlasIdeResultsWindow.ReleaseItems(AOwner);
end;

end.
