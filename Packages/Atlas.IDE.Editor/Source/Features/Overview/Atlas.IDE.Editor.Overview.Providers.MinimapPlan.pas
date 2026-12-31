/// <summary>Stellt die Rechnung der Minimap als IAtlasMinimapPlan bereit.</summary>
/// <remarks>
/// Ohne eigenen Zustand; die Composition des Features reicht die Instanz dem Hosting.</remarks>
unit Atlas.IDE.Editor.Overview.Providers.MinimapPlan;

interface

uses
  Atlas.Plugin.Outline.Contract,
  Atlas.IDE.Editor.Overview.Contract.MinimapPlan;

type
  /// <summary>Rechnung der Minimap für das Hosting.</summary>
  TAtlasMinimapPlanProvider = class(TInterfacedObject, IAtlasMinimapPlan)
  public
    /// <inheritdoc/>
    function Runs(const ALines: TArray<string>; AMaxColumn, ATabWidth: Integer): TAtlasMinimapLines;
    /// <inheritdoc/>
    function Headings(const ANodes: TAtlasOutlineNodes): TAtlasMinimapHeadings;
    /// <inheritdoc/>
    function MethodAt(const ANodes: TAtlasOutlineNodes; ALine: Integer; out AStartLine, AEndLine: Integer): Boolean;
  end;

implementation

uses
  Atlas.IDE.Editor.Overview.Internals.MinimapPlan;

{ TAtlasMinimapPlanProvider }

function TAtlasMinimapPlanProvider.Runs(const ALines: TArray<string>; AMaxColumn, ATabWidth: Integer):
  TAtlasMinimapLines;
begin
  Result := TAtlasMinimapPlan.Runs(ALines, AMaxColumn, ATabWidth);
end;

function TAtlasMinimapPlanProvider.Headings(const ANodes: TAtlasOutlineNodes): TAtlasMinimapHeadings;
begin
  Result := TAtlasMinimapPlan.Headings(ANodes);
end;

function TAtlasMinimapPlanProvider.MethodAt(const ANodes: TAtlasOutlineNodes; ALine: Integer;
  out AStartLine, AEndLine: Integer): Boolean;
begin
  Result := TAtlasMinimapPlan.MethodAt(ANodes, ALine, AStartLine, AEndLine);
end;

end.
