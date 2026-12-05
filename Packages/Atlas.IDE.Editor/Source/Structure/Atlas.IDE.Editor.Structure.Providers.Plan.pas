unit Atlas.IDE.Editor.Structure.Providers.Plan;

// IAtlasStickyPlan über Atlas.IDE.Editor.Structure.StickyBlocks (Köpfe, Hervorhebung, Blocklinien) und
// Atlas.IDE.Editor.Structure.StickyPlan (Arten, Mauspunkt, Bildlauf, Klick); die Composition des Features reicht die
// Instanz dem Hosting.

interface

uses
  Atlas.Plugin.Editor.Contract.Pairs,
  Atlas.IDE.Editor.Structure.Contract;

type
  TAtlasStickyPlanProvider = class(TInterfacedObject, IAtlasStickyPlan)
  public
    function Kinds: TAtlasStickyKinds;
    function Rows(const ASource: TAtlasStickySource; ATopLine, AMaxLines, ATabWidth: Integer): TAtlasStickyRows;
    function ClampLines(AMaxLines: Integer): Integer;
    function SourceIndex(const ARow: TAtlasStickyRow; const ALine: string; AOffset: Integer;
      out AIndex: Integer): Boolean;
    function Syntax(const AText: string): TArray<TAtlasStickyToken>;
    function GuideStart(const ARows: TAtlasStickyRows; AFirstLine: Integer): TAtlasStickyGuideStart;
    function FadeWeight(AOffset, AHeight: Integer): Double;
    function PairsPerLine(const ATokens: TArray<TAtlasPairToken>;
      ALineCount: Integer): TArray<TArray<TAtlasPairToken>>;
    function BranchesOf(const ABlocks: TArray<TAtlasPairBlock>; const ALines: TArray<string>;
      AKinds: TAtlasStickyKinds): TArray<TAtlasStickyBlock>;
    function LongBranches(const ABranches: TArray<TAtlasStickyBlock>; AMinLines: Integer): TArray<TAtlasStickyBlock>;
    function HasColumn(const AColumns: TArray<Integer>; AColumn: Integer): Boolean;
    function RowAt(const AGrid: TAtlasStickyGrid; AX, AY: Integer; out ARow: Integer): Boolean;
    function Scrolled(APaintedTop, ATop, APaintedRows, ARowCount: Integer): Boolean;
    function Refresh(ANoSource, AWaiting, AChanged, ATopMoved, AHasContent: Boolean): TAtlasStickyRefresh;
    function Click(ALeft, AShift, ACtrl, AAlt: Boolean): TAtlasStickyClick;
    function CtrlClickFresh(const ACtrlFile, AFileName: string; ACtrlTick, ANow: UInt64): Boolean;
    function GuideX(ACellLeft, ACellWidth, APenWidth, ACodeLeft, ACodeRight: Integer): Integer;
  end;

implementation

uses
  Atlas.Plugin.Editor.Settings,
  Atlas.IDE.Editor.Structure.StickyBlocks,
  Atlas.IDE.Editor.Structure.StickyPlan;

{ TAtlasStickyPlanProvider }

function TAtlasStickyPlanProvider.Kinds: TAtlasStickyKinds;
begin
  Result := TAtlasStickyPlan.Kinds(TAtlasEditorSettings.Current);
end;

function TAtlasStickyPlanProvider.Rows(const ASource: TAtlasStickySource; ATopLine, AMaxLines,
  ATabWidth: Integer): TAtlasStickyRows;
begin
  Result := TAtlasStickyScroll.Rows(ASource, ATopLine, AMaxLines, ATabWidth);
end;

function TAtlasStickyPlanProvider.ClampLines(AMaxLines: Integer): Integer;
begin
  Result := TAtlasStickyScroll.ClampLines(AMaxLines);
end;

function TAtlasStickyPlanProvider.SourceIndex(const ARow: TAtlasStickyRow; const ALine: string; AOffset: Integer;
  out AIndex: Integer): Boolean;
begin
  Result := TAtlasStickyScroll.SourceIndex(ARow, ALine, AOffset, AIndex);
end;

function TAtlasStickyPlanProvider.Syntax(const AText: string): TArray<TAtlasStickyToken>;
begin
  Result := TAtlasStickyScroll.Syntax(AText);
end;

function TAtlasStickyPlanProvider.GuideStart(const ARows: TAtlasStickyRows;
  AFirstLine: Integer): TAtlasStickyGuideStart;
begin
  Result := TAtlasStickyScroll.GuideStart(ARows, AFirstLine);
end;

function TAtlasStickyPlanProvider.FadeWeight(AOffset, AHeight: Integer): Double;
begin
  Result := TAtlasStickyScroll.FadeWeight(AOffset, AHeight);
end;

function TAtlasStickyPlanProvider.PairsPerLine(const ATokens: TArray<TAtlasPairToken>;
  ALineCount: Integer): TArray<TArray<TAtlasPairToken>>;
begin
  Result := TAtlasStickyPlan.PairsPerLine(ATokens, ALineCount);
end;

function TAtlasStickyPlanProvider.BranchesOf(const ABlocks: TArray<TAtlasPairBlock>; const ALines: TArray<string>;
  AKinds: TAtlasStickyKinds): TArray<TAtlasStickyBlock>;
begin
  Result := TAtlasStickyPlan.BranchesOf(ABlocks, ALines, AKinds);
end;

function TAtlasStickyPlanProvider.LongBranches(const ABranches: TArray<TAtlasStickyBlock>;
  AMinLines: Integer): TArray<TAtlasStickyBlock>;
begin
  Result := TAtlasStickyPlan.LongBranches(ABranches, AMinLines);
end;

function TAtlasStickyPlanProvider.HasColumn(const AColumns: TArray<Integer>; AColumn: Integer): Boolean;
begin
  Result := TAtlasStickyPlan.HasColumn(AColumns, AColumn);
end;

function TAtlasStickyPlanProvider.RowAt(const AGrid: TAtlasStickyGrid; AX, AY: Integer; out ARow: Integer): Boolean;
begin
  Result := TAtlasStickyPlan.RowAt(AGrid, AX, AY, ARow);
end;

function TAtlasStickyPlanProvider.Scrolled(APaintedTop, ATop, APaintedRows, ARowCount: Integer): Boolean;
begin
  Result := TAtlasStickyPlan.Scrolled(APaintedTop, ATop, APaintedRows, ARowCount);
end;

function TAtlasStickyPlanProvider.Refresh(ANoSource, AWaiting, AChanged, ATopMoved,
  AHasContent: Boolean): TAtlasStickyRefresh;
begin
  Result := TAtlasStickyPlan.Refresh(ANoSource, AWaiting, AChanged, ATopMoved, AHasContent);
end;

function TAtlasStickyPlanProvider.Click(ALeft, AShift, ACtrl, AAlt: Boolean): TAtlasStickyClick;
begin
  Result := TAtlasStickyPlan.Click(ALeft, AShift, ACtrl, AAlt);
end;

function TAtlasStickyPlanProvider.CtrlClickFresh(const ACtrlFile, AFileName: string; ACtrlTick,
  ANow: UInt64): Boolean;
begin
  Result := TAtlasStickyPlan.CtrlClickFresh(ACtrlFile, AFileName, ACtrlTick, ANow);
end;

function TAtlasStickyPlanProvider.GuideX(ACellLeft, ACellWidth, APenWidth, ACodeLeft, ACodeRight: Integer): Integer;
begin
  Result := TAtlasStickyPlan.GuideX(ACellLeft, ACellWidth, APenWidth, ACodeLeft, ACodeRight);
end;

end.
