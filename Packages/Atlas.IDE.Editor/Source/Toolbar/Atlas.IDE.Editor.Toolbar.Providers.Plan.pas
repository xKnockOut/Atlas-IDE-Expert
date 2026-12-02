unit Atlas.IDE.Editor.Toolbar.Providers.Plan;

// IAtlasToolbarPlan über Atlas.IDE.Editor.Toolbar.Plan und IAtlasReturnPoints über
// Atlas.IDE.Editor.Toolbar.ReturnPoint; die Composition des Features reicht die Instanzen dem Hosting.

interface

uses
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Outline.Contract,
  Atlas.IDE.Editor.Toolbar.Contract,
  Atlas.IDE.Editor.Toolbar.ReturnPoint;

type
  TAtlasToolbarPlanProvider = class(TInterfacedObject, IAtlasToolbarPlan)
  public
    function Tick(AOn: Boolean; APointCount: Integer; AEditorActive: Boolean; var AIdle: Integer): TAtlasToolbarTick;
    function PlacementOf(const APosition: string; AHasCrumbs: Boolean): TAtlasToolbarPlacement;
    function InlineWidth(APreferred, AMinWidth, ACrumbsWidth: Integer): Integer;
    function ReorderTop(APlacement: TAtlasToolbarPlacement; ABarTop, ACrumbsTop, ACrumbsHeight: Integer;
      out ATop: Integer): Boolean;
    function PlainCaption(const ACaption: string): string;
    function SectionTargetOf(const AId: string; out ATarget: TAtlasSectionTarget): Boolean;
    function SectionPressed(ATarget: TAtlasSectionTarget; ASection: TAtlasCodeSection): Boolean;
    function SectionHint(ATarget: TAtlasSectionTarget): TAtlasToolbarSectionHint;
    function HookOf(const AId: string): TAtlasToolbarHook;
    function TopRow(AMarkLine, ARows: Integer): Integer;
    function ReturnColumn(const AText: string): Integer;
    function ShiftAnchor(ALine: Integer; ASameFile: Boolean; ALastLine: Integer): Integer;
  end;

  TAtlasReturnPointsProvider = class(TInterfacedObject, IAtlasReturnPoints)
  private
    FPoints: TAtlasReturnPoints;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Jumped(const AFileName: string; AFromLine, ATargetLine: Integer; const AContext: string);
    function Find(const AFileName: string; out APoint: TAtlasReturnPoint): Boolean;
    procedure LinesChanged(const AFileName: string; AAnchor, ADelta: Integer);
    function Caret(const AFileName: string; ALine: Integer): Boolean;
    procedure Forget(const AFileName: string);
    procedure KeepOnly(const AOpenFiles: TArray<string>);
    procedure Clear;
    function Count: Integer;
    function ContextAt(const ANodes: TAtlasOutlineNodes; ALine: Integer): string;
  end;

implementation

uses
  Atlas.IDE.Editor.Toolbar.Plan;

{ TAtlasToolbarPlanProvider }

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

function TAtlasToolbarPlanProvider.PlainCaption(const ACaption: string): string;
begin
  Result := TAtlasToolbarPlan.PlainCaption(ACaption);
end;

function TAtlasToolbarPlanProvider.SectionTargetOf(const AId: string; out ATarget: TAtlasSectionTarget): Boolean;
begin
  Result := TAtlasToolbarPlan.SectionTargetOf(AId, ATarget);
end;

function TAtlasToolbarPlanProvider.SectionPressed(ATarget: TAtlasSectionTarget; ASection: TAtlasCodeSection): Boolean;
begin
  Result := TAtlasToolbarPlan.SectionPressed(ATarget, ASection);
end;

function TAtlasToolbarPlanProvider.SectionHint(ATarget: TAtlasSectionTarget): TAtlasToolbarSectionHint;
begin
  Result := TAtlasToolbarPlan.SectionHint(ATarget);
end;

function TAtlasToolbarPlanProvider.HookOf(const AId: string): TAtlasToolbarHook;
begin
  Result := TAtlasToolbarPlan.HookOf(AId);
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

{ TAtlasReturnPointsProvider }

constructor TAtlasReturnPointsProvider.Create;
begin
  inherited Create;
  FPoints := TAtlasReturnPoints.Create;
end;

destructor TAtlasReturnPointsProvider.Destroy;
begin
  FPoints.Free;
  inherited Destroy;
end;

procedure TAtlasReturnPointsProvider.Jumped(const AFileName: string; AFromLine, ATargetLine: Integer;
  const AContext: string);
begin
  FPoints.Jumped(AFileName, AFromLine, ATargetLine, AContext);
end;

function TAtlasReturnPointsProvider.Find(const AFileName: string; out APoint: TAtlasReturnPoint): Boolean;
begin
  Result := FPoints.Find(AFileName, APoint);
end;

procedure TAtlasReturnPointsProvider.LinesChanged(const AFileName: string; AAnchor, ADelta: Integer);
begin
  FPoints.LinesChanged(AFileName, AAnchor, ADelta);
end;

function TAtlasReturnPointsProvider.Caret(const AFileName: string; ALine: Integer): Boolean;
begin
  Result := FPoints.Caret(AFileName, ALine);
end;

procedure TAtlasReturnPointsProvider.Forget(const AFileName: string);
begin
  FPoints.Forget(AFileName);
end;

procedure TAtlasReturnPointsProvider.KeepOnly(const AOpenFiles: TArray<string>);
begin
  FPoints.KeepOnly(AOpenFiles);
end;

procedure TAtlasReturnPointsProvider.Clear;
begin
  FPoints.Clear;
end;

function TAtlasReturnPointsProvider.Count: Integer;
begin
  Result := FPoints.Count;
end;

function TAtlasReturnPointsProvider.ContextAt(const ANodes: TAtlasOutlineNodes; ALine: Integer): string;
begin
  Result := TAtlasReturnPoints.ContextAt(ANodes, ALine);
end;

end.
