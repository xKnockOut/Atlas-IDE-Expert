unit Atlas.IDE.Editor.Structure.Hosting.StickyHeader;

// Der mitlaufende Kopf (TAtlasIdeStickyScroll) als IAtlasStickyHeader für den CodeInsight-Manager (#2935): Tooltip
// und Gehe zu Definition der IDE fragen ihn in der Ansicht, in der Code Insight läuft. Composition.Sources meldet
// ihn nach dem Installieren an und vor dem Deinstallieren ab. Nur im Hauptthread.

interface

uses
  Atlas.IDE.Base.Foundation.CodeInsight;

type
  TAtlasStickyHeaderAdapter = class(TInterfacedObject, IAtlasStickyHeader)
  public
    function MouseSourceAt(AColumn: Integer; out ALine, AIndex: Integer): TAtlasStickyHit;
    function TakeCtrlClick(const AFileName: string): Boolean;
  end;

implementation

uses
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.IDE.Editor.Structure.Hosting.StickyScroll;

function TAtlasStickyHeaderAdapter.MouseSourceAt(AColumn: Integer; out ALine, AIndex: Integer): TAtlasStickyHit;
begin
  case TAtlasIdeStickyScroll.MouseSourceAt(TAtlasEditorBuffer.CodeInsightView, AColumn, ALine, AIndex) of
    Atlas.IDE.Editor.Structure.Hosting.StickyScroll.TAtlasStickyHit.Source:
      Result := TAtlasStickyHit.Source;
    Atlas.IDE.Editor.Structure.Hosting.StickyScroll.TAtlasStickyHit.Covered:
      Result := TAtlasStickyHit.Covered;
  else
    Result := TAtlasStickyHit.None;
  end;
end;

function TAtlasStickyHeaderAdapter.TakeCtrlClick(const AFileName: string): Boolean;
begin
  Result := TAtlasIdeStickyScroll.TakeCtrlClick(AFileName);
end;

end.
