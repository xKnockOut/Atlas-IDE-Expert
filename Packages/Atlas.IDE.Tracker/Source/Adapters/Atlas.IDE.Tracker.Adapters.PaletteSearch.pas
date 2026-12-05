unit Atlas.IDE.Tracker.Adapters.PaletteSearch;

// Issues in der Befehlspalette (#1270), Rolle Adapters:
// TAtlasIssuePaletteSourceAdapter erfüllt IAtlasPaletteSource aus
// Atlas.Plugin.Commands.Contract und reicht an IAtlasIssuePaletteSearch
// (Atlas.IDE.Tracker.Issues.Contract.PaletteSearch) weiter. Anlegen nur in der Komposition
// des Moduls. Hauptthread.

interface

uses
  System.SysUtils,
  Atlas.Plugin.Commands.Contract,
  Atlas.IDE.Tracker.Issues.Contract.PaletteSearch;

type
  /// <summary>Zusatzquelle der Palette über ASearch.</summary>
  TAtlasIssuePaletteSourceAdapter = class(TInterfacedObject, IAtlasPaletteSource)
  private
    FSearch: IAtlasIssuePaletteSearch;
  public
    constructor Create(const ASearch: IAtlasIssuePaletteSearch);
    procedure Opened(const AShow: TProc<TAtlasPaletteGroup>);
    procedure Changed(const APattern: string);
    procedure Execute(const AItem: TAtlasCommand; AAction: TAtlasPaletteAction);
    procedure Closed;
  end;

implementation

{ TAtlasIssuePaletteSourceAdapter }

constructor TAtlasIssuePaletteSourceAdapter.Create(const ASearch: IAtlasIssuePaletteSearch);
begin
  inherited Create;
  FSearch := ASearch;
end;

procedure TAtlasIssuePaletteSourceAdapter.Opened(const AShow: TProc<TAtlasPaletteGroup>);
begin
  FSearch.Opened(AShow);
end;

procedure TAtlasIssuePaletteSourceAdapter.Changed(const APattern: string);
begin
  FSearch.Changed(APattern);
end;

procedure TAtlasIssuePaletteSourceAdapter.Execute(const AItem: TAtlasCommand; AAction: TAtlasPaletteAction);
begin
  FSearch.Execute(AItem, AAction);
end;

procedure TAtlasIssuePaletteSourceAdapter.Closed;
begin
  FSearch.Closed;
end;

end.
