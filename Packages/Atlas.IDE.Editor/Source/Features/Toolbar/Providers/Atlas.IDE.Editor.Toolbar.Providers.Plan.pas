/// <summary>Takt, Lage und Sprungziele der Editorleiste als IAtlasToolbarPlan.</summary>
unit Atlas.IDE.Editor.Toolbar.Providers.Plan;

interface

uses
  Atlas.IDE.Editor.Toolbar.Contract;

type
  TAtlasToolbarPlanProvider = class(TInterfacedObject, IAtlasToolbarPlan)
  public
    /// <inheritdoc/>
    function Tick(AOn: Boolean; APointCount: Integer; AEditorActive: Boolean; var AIdle: Integer): TAtlasToolbarTick;
    /// <inheritdoc/>
    function PlacementOf(const APosition: string; AHasCrumbs: Boolean): TAtlasToolbarPlacement;
    /// <inheritdoc/>
    function InlineWidth(APreferred, AMinWidth, ACrumbsWidth: Integer): Integer;
    /// <inheritdoc/>
    function ReorderTop(APlacement: TAtlasToolbarPlacement; ABarTop, ACrumbsTop, ACrumbsHeight: Integer;
      out ATop: Integer): Boolean;
    /// <inheritdoc/>
    function TopRow(AMarkLine, ARows: Integer): Integer;
    /// <inheritdoc/>
    function ReturnColumn(const AText: string): Integer;
    /// <inheritdoc/>
    function ShiftAnchor(ALine: Integer; ASameFile: Boolean; ALastLine: Integer): Integer;
    /// <summary>Neue Instanz als Vertrag.</summary>
    class function New: IAtlasToolbarPlan; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Toolbar.Internals.Plan;

{ TAtlasToolbarPlanProvider }

class function TAtlasToolbarPlanProvider.New: IAtlasToolbarPlan;
begin
  Result := TAtlasToolbarPlanProvider.Create;
end;

function TAtlasToolbarPlanProvider.Tick(AOn: Boolean; APointCount: Integer; AEditorActive: Boolean;
  var AIdle: Integer): TAtlasToolbarTick;
begin
  Result := TAtlasToolbarPlan.Tick(AOn, APointCount, AEditorActive, AIdle);
end;

function TAtlasToolbarPlanProvider.PlacementOf(const APosition: string; AHasCrumbs: Boolean): TAtlasToolbarPlacement;
begin
  Result := TAtlasToolbarPlan.PlacementOf(APosition, AHasCrumbs);
end;

function TAtlasToolbarPlanProvider.InlineWidth(APreferred, AMinWidth, ACrumbsWidth: Integer): Integer;
begin
  Result := TAtlasToolbarPlan.InlineWidth(APreferred, AMinWidth, ACrumbsWidth);
end;

function TAtlasToolbarPlanProvider.ReorderTop(APlacement: TAtlasToolbarPlacement; ABarTop, ACrumbsTop,
  ACrumbsHeight: Integer; out ATop: Integer): Boolean;
begin
  Result := TAtlasToolbarPlan.ReorderTop(APlacement, ABarTop, ACrumbsTop, ACrumbsHeight, ATop);
end;

function TAtlasToolbarPlanProvider.TopRow(AMarkLine, ARows: Integer): Integer;
begin
  Result := TAtlasToolbarPlan.TopRow(AMarkLine, ARows);
end;

function TAtlasToolbarPlanProvider.ReturnColumn(const AText: string): Integer;
begin
  Result := TAtlasToolbarPlan.ReturnColumn(AText);
end;

function TAtlasToolbarPlanProvider.ShiftAnchor(ALine: Integer; ASameFile: Boolean; ALastLine: Integer): Integer;
begin
  Result := TAtlasToolbarPlan.ShiftAnchor(ALine, ASameFile, ALastLine);
end;

end.
