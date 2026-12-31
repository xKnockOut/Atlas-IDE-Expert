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
  Atlas.Plugin.Documentation.Contract,
  Atlas.IDE.Base.Foundation.SelfTest,
  Atlas.IDE.Editor.Completion.Contract,
  Atlas.IDE.Editor.Completion.Hosting.Popup;

type
  /// <summary>Popup für ein Eingabefeld.</summary>
  TAtlasExpressionPopup = class(TInterfacedObject, IAtlasExpressionPopup)
  private
    FPopup: TAtlasCompletionPopup;
    FPublish: TAtlasSelfTestPublish;
  public
    /// <summary>Legt das Popup an, noch ohne es zu zeigen; AIssueUrl nennt die Adressen der Issue-Links (#1123),
    /// APublish meldet die gezeigten Einträge an den Selbsttest (beide nil: ohne).</summary>
    constructor Create(const AIssueUrl: TAtlasDocIssueUrl; const APublish: TAtlasSelfTestPublish);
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
  Atlas.IDE.Editor.Completion.Hosting.PopupView,
  Atlas.IDE.Editor.Completion.Hosting.Settings;

{ TAtlasExpressionPopup }

constructor TAtlasExpressionPopup.Create(const AIssueUrl: TAtlasDocIssueUrl; const APublish: TAtlasSelfTestPublish);
begin
  inherited Create;
  FPublish := APublish;
  FPopup := TAtlasCompletionPopup.Create(nil);
  FPopup.DetailView.IssueUrl := AIssueUrl;
end;

destructor TAtlasExpressionPopup.Destroy;
begin
  FPopup.Free;
  inherited;
end;

function TAtlasExpressionPopup.View: IAtlasCompletionView;
begin
  Result := TAtlasCompletionPopupView.Create(FPopup, FPublish);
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
