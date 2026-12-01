unit Atlas.IDE.Editor.Adapters.ElementHiding;

// „Ausblenden …“ an einer Einstellung (TAtlasIdeHide, #628) als IAtlasElementHiding für TAtlasIdeHost.HideSetting
// (#2935). Composition.EditorDrawing meldet sie an, solange das Ausblenden läuft. Nur im Hauptthread.

interface

uses
  System.Types,
  Atlas.IDE.Base.Foundation.ElementHiding;

type
  TAtlasElementHidingAdapter = class(TInterfacedObject, IAtlasElementHiding)
  public
    function HideSetting(const AKey: string; const APoint: TPoint): Boolean;
  end;

implementation

uses
  Atlas.IDE.Editor.Hide.Hosting.Service;

function TAtlasElementHidingAdapter.HideSetting(const AKey: string; const APoint: TPoint): Boolean;
begin
  Result := TAtlasIdeHide.HideSetting(AKey, APoint);
end;

end.
