/// <summary>„Ausblenden …“ an einer Einstellung als IAtlasElementHiding für den Host.</summary>
/// <remarks>
/// „Ausblenden …“ an einer Einstellung (#628) als IAtlasElementHiding für TAtlasIdeHost.HideSetting (#2935), über
/// die Befehle des Features Ausblenden (TAtlasHideActions). Shell.Composition.EditorHiding meldet sie an, solange das
/// Ausblenden läuft. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Adapters.ElementHiding;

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
    /// <summary>Adapter über die Befehle AActions des Features Ausblenden.</summary>
    constructor Create(const AActions: TAtlasHideActions);
    /// <inheritdoc/>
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
