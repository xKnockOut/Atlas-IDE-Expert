/// <summary>Popup der Vervollständigung für Eingabefelder außerhalb des Editors.</summary>
/// <remarks>
/// Setzt IAtlasExpressionPopup um (#538): das Popup der Vervollständigung mit den Breiten aus den Einstellungen für
/// das Feld, das gerade fragt (Debugger-Dialoge, Fenster „Auswerten“). Den Ablauf führt
/// Atlas.IDE.Editor.Completion.Adapters.Expression. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Completion.Hosting.ExpressionPopup;

interface

uses
  System.SysUtils,
  System.Types,
  Atlas.IDE.Editor.Completion.Contract,
  Atlas.IDE.Editor.Completion.Hosting.Popup;

type
  /// <summary>Popup für ein Eingabefeld.</summary>
  TAtlasExpressionPopup = class(TInterfacedObject, IAtlasExpressionPopup)
  private
    FPopup: TAtlasCompletionPopup;
  public
    /// <summary>Legt das Popup an, noch ohne es zu zeigen.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    function View: IAtlasCompletionView;
    /// <inheritdoc/>
    procedure Connect(const AOnSelect, AOnAccept: TProc<Integer>);
    /// <inheritdoc/>
    procedure Place(const AAnchor: TRect);
  end;

implementation

uses
  Atlas.IDE.Editor.Completion.Hosting.Settings;

{ TAtlasExpressionPopup }

constructor TAtlasExpressionPopup.Create;
begin
  inherited Create;
  FPopup := TAtlasCompletionPopup.Create(nil);
end;

destructor TAtlasExpressionPopup.Destroy;
begin
  FPopup.Free;
  inherited;
end;

function TAtlasExpressionPopup.View: IAtlasCompletionView;
begin
  Result := TAtlasCompletionViews.ViewOf(FPopup);
end;

procedure TAtlasExpressionPopup.Connect(const AOnSelect, AOnAccept: TProc<Integer>);
var
  mSelect, mAccept: TProc<Integer>;
begin
  mSelect := AOnSelect;
  mAccept := AOnAccept;
  FPopup.OnSelect :=
    procedure(APosition: Integer)
    begin
      mSelect(APosition);
    end;
  FPopup.OnAccept :=
    procedure(APosition: Integer)
    begin
      mAccept(APosition);
    end;
end;

procedure TAtlasExpressionPopup.Place(const AAnchor: TRect);
begin
  FPopup.ManualListWidth := TAtlasCompletionListSettings.Current.ListWidth;
  FPopup.PanelWidthSetting := TAtlasCompletionListSettings.Current.PanelWidth;
  FPopup.PanelCollapsed := TAtlasCompletionListSettings.Current.PanelCollapsed;
  FPopup.Anchor := AAnchor;
end;

end.
