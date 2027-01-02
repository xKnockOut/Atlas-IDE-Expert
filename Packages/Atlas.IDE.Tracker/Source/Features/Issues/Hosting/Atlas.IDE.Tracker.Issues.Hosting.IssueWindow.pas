/// <summary>Andockbares Fenster „Atlas-Issue“ in der IDE.</summary>
/// <remarks>
/// Verankerbar wie „Lesezeichen“ (#622, #1264) über INTAServices.CreateDockableForm, Inhalt TAtlasIssueFrame,
/// IDE-Thema, Atlas-Symbol (#751) im Fenstertitel; die IDE speichert es im Desktop (#879). TAtlasIssueWindowView
/// (IAtlasIssueWindow) reicht einen neuen Frame an die Steuerung, die ihn verdrahtet und füllt, und meldet Maustasten.
/// Schließen (die Dockform selbst ist versteckt, nicht nur ihr Reiter verdeckt) kommt als Ereignis Closed des Frames
/// (#2436).</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.IssueWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.MouseHistory,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.ToolsApi.Windows.DockWindow;

type
  /// <summary>Maustasten Zurück/Vor (#1889) anmelden; Lösen des Ergebnisses meldet sie ab. Die Shell reicht die
  /// Fassung von Base herein.</summary>
  TAtlasIssueMouseRegister = TFunc<TAtlasMouseHistoryHandler, IAtlasRegistration>;

  /// <summary>Das Fenster als IAtlasIssueWindow: setzt Farben und Editorschrift jedes neuen Inhalts und meldet die
  /// Maustasten Zurück/Vor über dem Fenster als Events.Back bzw. Events.Forward.</summary>
  TAtlasIssueWindowView = class(TInterfacedObject, IAtlasIssueWindow)
  private
    FRegisterMouse: TAtlasIssueMouseRegister;
    FMouse: IAtlasRegistration;
    /// <summary>Verwaltet Form, Frame und Anmeldung bei der IDE (#879); nil vor Prepare und nach Release.</summary>
    FHost: TAtlasIdeDockWindow;
    /// <summary>Anmeldung bei der IDE zu FHost; Release löst sie vom Fenster.</summary>
    FDock: IInterface;
    /// <summary>Empfänger jedes neuen Inhalts.</summary>
    FOnView: TProc<IAtlasIssueView>;
    /// <summary>Legt das Dockfenster beim ersten Bedarf an.</summary>
    procedure EnsureHost;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    function ExistingFrame: TAtlasIssueFrame;
    /// <summary>Thema der IDE auf AFrame (nil erlaubt) und Symbol im Fenstertitel.</summary>
    procedure ApplyThemeTo(AFrame: TAtlasIssueFrame);
    /// <summary>Neuen Frame AFrame merken, mit Thema, Farben und Schrift versehen und melden.</summary>
    procedure FrameArrived(AFrame: TAtlasIssueFrame);
    /// <summary>Meldet dem Inhalt, dass sein Fenster geschlossen ist.</summary>
    procedure WindowHidden;
    /// <summary>Zurück bzw. mit AForward vor, wenn AWindow im Fenster liegt.</summary>
    function MouseStep(AWindow: THandle; AForward: Boolean): Boolean;
  public
    /// <summary>Ansicht, die Zurück und Vor der Maus über ARegisterMouse anmeldet.</summary>
    constructor Create(const ARegisterMouse: TAtlasIssueMouseRegister);
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Prepare(const AOnView: TProc<IAtlasIssueView>);
    /// <inheritdoc/>
    procedure Release;
    /// <inheritdoc/>
    function Show: IAtlasIssueView;
    /// <inheritdoc/>
    function Existing: IAtlasIssueView;
    /// <inheritdoc/>
    function IsOpen: Boolean;
  end;

implementation

uses
  System.IniFiles,
  Vcl.ActnList,
  Vcl.ImgList,
  Vcl.Menus,
  Vcl.ComCtrls,
  Vcl.Graphics,
  DesignIntf,
  ToolsAPI,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Winapi.Windows,
  Atlas.Vcl.Images.Symbol,
  Atlas.Plugin.Calls.Optional,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Theme.Style;

type
  TIssueDock = class(TInterfacedObject, INTACustomDockableForm)
  private
    FOwner: TAtlasIssueWindowView;
  public
    /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
    constructor Create(AOwner: TAtlasIssueWindowView);
    /// <summary>Löst den Besitzer: Hält die IDE das Dock länger, erreicht es nichts mehr.</summary>
    procedure Detach;
    function GetCaption: string;
    function GetIdentifier: string;
    function GetFrameClass: TCustomFrameClass;
    procedure FrameCreated(AFrame: TCustomFrame);
    function GetMenuActionList: TCustomActionList;
    function GetMenuImageList: TCustomImageList;
    procedure CustomizePopupMenu(PopupMenu: TPopupMenu);
    function GetToolbarActionList: TCustomActionList;
    function GetToolbarImageList: TCustomImageList;
    procedure CustomizeToolBar(ToolBar: TToolBar);
    procedure SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
    procedure LoadWindowState(Desktop: TCustomIniFile; const Section: string);
    function GetEditState: TEditState;
    function EditAction(Action: TEditAction): Boolean;
  end;

{ TIssueDock }

constructor TIssueDock.Create(AOwner: TAtlasIssueWindowView);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TIssueDock.Detach;
begin
  FOwner := nil;
end;

function TIssueDock.GetCaption: string;
begin
  Result := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewCaption);
end;

function TIssueDock.GetIdentifier: string;
begin
  Result := 'AtlasIssue';
end;

function TIssueDock.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasIssueFrame;
end;

procedure TIssueDock.FrameCreated(AFrame: TCustomFrame);
begin
  if (FOwner <> nil) and (AFrame is TAtlasIssueFrame) then
  begin
    FOwner.FrameArrived(TAtlasIssueFrame(AFrame));
  end;
end;

function TIssueDock.GetMenuActionList: TCustomActionList;
begin
  Result := nil;
end;

function TIssueDock.GetMenuImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TIssueDock.CustomizePopupMenu(PopupMenu: TPopupMenu);
begin
end;

function TIssueDock.GetToolbarActionList: TCustomActionList;
begin
  Result := nil;
end;

function TIssueDock.GetToolbarImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TIssueDock.CustomizeToolBar(ToolBar: TToolBar);
begin
end;

procedure TIssueDock.SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
begin
end;

procedure TIssueDock.LoadWindowState(Desktop: TCustomIniFile; const Section: string);
begin
end;

function TIssueDock.GetEditState: TEditState;
begin
  Result := [];
end;

function TIssueDock.EditAction(Action: TEditAction): Boolean;
begin
  Result := False;
end;

/// <summary>Editorschrift der IDE für Code im Fenster (Vorgabe Consolas 10).</summary>
procedure ApplyMonoFont(AFrame: TAtlasIssueFrame);
var
  mMono: TFont;
  mEditor: IOTAEditorServices;
begin
  mMono := TFont.Create;
  try
    mMono.Name := 'Consolas';
    mMono.Size := 10;
    if Supports(BorlandIDEServices, IOTAEditorServices, mEditor) and (mEditor.EditOptions <> nil) then
    begin
      mMono.Name := mEditor.EditOptions.FontName;
      mMono.Size := mEditor.EditOptions.FontSize;
    end;
    AFrame.SetMonoFont(mMono);
  finally
    mMono.Free;
  end;
end;

{ TAtlasIssueWindowView }

constructor TAtlasIssueWindowView.Create(const ARegisterMouse: TAtlasIssueMouseRegister);
begin
  inherited Create;
  FRegisterMouse := ARegisterMouse;
end;

destructor TAtlasIssueWindowView.Destroy;
begin
  Release;
  inherited;
end;

procedure TAtlasIssueWindowView.EnsureHost;
var
  mDock: TIssueDock;
begin
  if FHost = nil then
  begin
    mDock := TIssueDock.Create(Self);
    FDock := mDock;
    FHost := TAtlasIdeDockWindow.Create(mDock, True);
    FHost.OnHidden := WindowHidden;
  end;
end;

function TAtlasIssueWindowView.ExistingFrame: TAtlasIssueFrame;
begin
  Result := nil;
  if (FHost <> nil) and (FHost.Frame is TAtlasIssueFrame) then
  begin
    Result := TAtlasIssueFrame(FHost.Frame);
  end;
end;

procedure TAtlasIssueWindowView.ApplyThemeTo(AFrame: TAtlasIssueFrame);
begin
  if AFrame <> nil then
  begin
    TAtlasIdeDockWindow.ApplyIdeTheme(AFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(FHost);
end;

procedure TAtlasIssueWindowView.FrameArrived(AFrame: TAtlasIssueFrame);
begin
  if FHost <> nil then
  begin
    FHost.FrameCreated(AFrame);
  end;
  ApplyThemeTo(AFrame);
  AFrame.ApplyColors(TAtlasIdeStyle.WindowColorsIf(TAtlasSettings.Current.IssuesIdeColors));
  ApplyMonoFont(AFrame);
  if Assigned(FOnView) then
  begin
    FOnView(AFrame);
  end;
end;

procedure TAtlasIssueWindowView.WindowHidden;
var
  mFrame: TAtlasIssueFrame;
  mEvents: TAtlasIssueViewEvents;
begin
  mFrame := ExistingFrame;
  if mFrame <> nil then
  begin
    mEvents := mFrame.GetEvents;
    TAtlasCalls.Call(mEvents.Closed);
  end;
end;

function TAtlasIssueWindowView.MouseStep(AWindow: THandle; AForward: Boolean): Boolean;
var
  mFrame: TAtlasIssueFrame;
  mEvents: TAtlasIssueViewEvents;
begin
  mFrame := ExistingFrame;
  Result := (mFrame <> nil) and mFrame.HandleAllocated and
    ((AWindow = mFrame.Handle) or IsChild(mFrame.Handle, AWindow));
  if not Result then
  begin
    Exit;
  end;
  mEvents := mFrame.GetEvents;
  if AForward then
  begin
    TAtlasCalls.Call(mEvents.Forward);
  end
  else
  begin
    TAtlasCalls.Call(mEvents.Back);
  end;
end;

procedure TAtlasIssueWindowView.Prepare(const AOnView: TProc<IAtlasIssueView>);
var
  mOwner: TAtlasIssueWindowView;
begin
  mOwner := Self;
  FOnView := AOnView;
  // Früh anmelden: Die IDE speichert das Fenster im Desktop und legt es beim Laden selbst an (#879).
  EnsureHost;
  if (FMouse = nil) and Assigned(FRegisterMouse) then
  begin
    FMouse := FRegisterMouse(
      function(AWindow: THandle; AForward: Boolean): Boolean
      begin
        Result := mOwner.MouseStep(AWindow, AForward);
      end);
  end;
end;

procedure TAtlasIssueWindowView.Release;
begin
  if FMouse <> nil then
  begin
    FMouse.Revoke;
    FMouse := nil;
  end;
  FOnView := nil;
  if FDock <> nil then
  begin
    (FDock as TIssueDock).Detach;
  end;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(FHost);
  FDock := nil;
end;

function TAtlasIssueWindowView.Show: IAtlasIssueView;
var
  mFrame: TAtlasIssueFrame;
begin
  EnsureHost;
  FHost.Present;
  mFrame := ExistingFrame;
  Result := nil;
  if mFrame <> nil then
  begin
    ApplyThemeTo(mFrame);
    Result := mFrame;
  end;
end;

function TAtlasIssueWindowView.Existing: IAtlasIssueView;
begin
  Result := ExistingFrame;
end;

function TAtlasIssueWindowView.IsOpen: Boolean;
begin
  Result := (FHost <> nil) and (FHost.Form <> nil) and FHost.Form.Visible;
end;

end.
