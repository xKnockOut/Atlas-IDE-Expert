unit Atlas.IDE.Editor.Adapters.ElementHiding;

// „Ausblenden …“ an einer Einstellung (#628) als IAtlasElementHiding für TAtlasIdeHost.HideSetting (#2935), über
// die Befehle des Features Ausblenden (TAtlasHideActions). Composition.EditorDrawing meldet sie an, solange das
// Ausblenden läuft. Nur im Hauptthread.

interface

uses
  System.Types,
  Atlas.IDE.Base.Foundation.ElementHiding,
  Atlas.IDE.Editor.Hide.Contract;

type
  TAtlasElementHidingAdapter = class(TInterfacedObject, IAtlasElementHiding)
  private
    FActions: TAtlasHideActions;
  public
    constructor Create(const AActions: TAtlasHideActions);
    function HideSetting(const AKey: string; const APoint: TPoint): Boolean;
  end;

implementation

constructor TAtlasElementHidingAdapter.Create(const AActions: TAtlasHideActions);
begin
  inherited Create;
  FActions := AActions;
end;

function TAtlasElementHidingAdapter.HideSetting(const AKey: string; const APoint: TPoint): Boolean;
begin
  Result := FActions.RunHideSetting(AKey, APoint);
end;

end.
