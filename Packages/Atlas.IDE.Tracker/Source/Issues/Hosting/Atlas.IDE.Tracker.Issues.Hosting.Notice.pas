/// <summary>IAtlasNoticeView in der IDE: Einblendung über dem Hauptfenster im Thema der IDE.</summary>
/// <remarks>
/// IAtlasNoticeView in der IDE (#1271): TAtlasNoticeWindow über dem Hauptfenster im Thema der IDE, minimiert über
/// IsIconic von Anwendung und Hauptfenster.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.Notice;

interface

uses
  System.SysUtils,
  Atlas.Vcl.Notifications.Notice,
  Atlas.IDE.Tracker.Issues.Contract.Notice;

type
  TAtlasNoticeView = class(TInterfacedObject, IAtlasNoticeView)
  private
    FToast: TAtlasNoticeWindow;
    FOnAction: TProc;
  public
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure ShowNotice(const ATitle, AText, AAction: string; const AOnAction: TProc);
    /// <inheritdoc/>
    procedure CloseNotice;
    /// <inheritdoc/>
    function Minimized: Boolean;
  end;

implementation

uses
  Winapi.Windows,
  System.Types,
  Vcl.Forms,
  Atlas.Vcl.Popup.Window,
  Atlas.ToolsApi.Theme.Style;

{ TAtlasNoticeView }

destructor TAtlasNoticeView.Destroy;
begin
  CloseNotice;
  inherited;
end;

procedure TAtlasNoticeView.ShowNotice(const ATitle, AText, AAction: string; const AOnAction: TProc);
var
  mArea: TRect;
  mOwner: TAtlasNoticeView;
begin
  if FToast = nil then
  begin
    // Eigene Variable: Die Einblendung gehört der Ansicht und endet mit ihr.
    mOwner := Self;
    FToast := TAtlasNoticeWindow.Create(nil);
    FToast.OnAction :=
      procedure(AIndex: Integer)
      begin
        if (AIndex = 0) and Assigned(mOwner.FOnAction) then
        begin
          mOwner.FOnAction();
        end;
      end;
  end;
  FOnAction := AOnAction;
  mArea := Screen.WorkAreaRect;
  if Application.MainForm <> nil then
  begin
    mArea := Application.MainForm.BoundsRect;
  end;
  FToast.Colors := TAtlasIdeStyle.Colors;
  FToast.SetScaling(TAtlasPopupWindow.MonitorPPI(mArea.BottomRight), 1, '', 10);
  FToast.ShowNotice(ATitle, AText, [AAction], mArea);
end;

procedure TAtlasNoticeView.CloseNotice;
begin
  FreeAndNil(FToast);
  FOnAction := nil;
end;

function TAtlasNoticeView.Minimized: Boolean;
begin
  Result := IsIconic(Application.Handle);
  if (Application.MainForm <> nil) and Application.MainForm.HandleAllocated then
  begin
    Result := Result or IsIconic(Application.MainForm.Handle);
  end;
end;

end.
