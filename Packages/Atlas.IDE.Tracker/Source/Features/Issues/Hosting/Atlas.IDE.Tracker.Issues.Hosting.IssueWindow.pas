/// <summary>Andockbares Fenster „Atlas-Issue“ in der IDE.</summary>
/// <remarks>
/// Andockbares Fenster „Atlas-Issue“ (#1264): verankerbar wie „Lesezeichen“
/// (#622) über INTAServices.CreateDockableForm, Inhalt TAtlasIssueFrame,
/// IDE-Thema, Atlas-Symbol (#751) im Fenstertitel; die IDE speichert es im
/// Desktop (#879). OnFrame meldet einen neuen Frame, damit
/// TAtlasIdeIssuePreview ihn verdrahtet und füllt. Schließen (die Dockform
/// selbst ist versteckt, nicht nur ihr Reiter verdeckt) kommt als Ereignis
/// Closed des Frames (#2436).</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.IssueWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Base.Foundation.MouseHistory,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame,
  Atlas.IDE.Tracker.Issues.Contract.IssueView;

type
  TAtlasIdeIssueWindow = class
  public class var
    /// <summary>Ein neuer Frame ist entstanden; setzt TAtlasIdeIssuePreview.</summary>
    OnFrame: TProc<TAtlasIssueFrame>;
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Show: TAtlasIssueFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasIssueFrame; static;
    /// <summary>Ist das Fenster sichtbar?</summary>
    class function Visible: Boolean; static;
    /// <summary>Fenster ausblenden, sofern vorhanden.</summary>
    class procedure Hide; static;
    /// <summary>Thema der IDE auf den Inhalt anwenden.</summary>
    class procedure ApplyTheme; static;
    /// <summary>Früh (Register): bei der IDE anmelden, damit der Desktop das Fenster speichert und wiederherstellt
    /// (#879).</summary>
    class procedure Prepare; static;
    /// <summary>Fenster abmelden und freigeben, sofern die IDE es nicht schon zerstört hat.</summary>
    class procedure Release; static;
  end;

  /// <summary>Maustasten Zurück/Vor (#1889): Anmelden liefert die Nummer fürs Abmelden; die Shell reicht die
  /// Fassung von Base herein.</summary>
  TAtlasIssueMouseHooks = record
    Register: TFunc<TAtlasMouseHistoryHandler, Integer>;
    Unregister: TProc<Integer>;
  end;

  /// <summary>Das Fenster als IAtlasIssueWindow: setzt Farben und Editorschrift jedes neuen Inhalts und meldet die
  /// Maustasten Zurück/Vor über dem Fenster als Events.Back bzw. Events.Forward.</summary>
  TAtlasIssueWindowView = class(TInterfacedObject, IAtlasIssueWindow)
  private
    FMouse: TAtlasIssueMouseHooks;
    FMouseId: Integer;
    /// <summary>Zurück bzw. mit AForward vor, wenn AWindow im Fenster liegt.</summary>
    function MouseStep(AWindow: THandle; AForward: Boolean): Boolean;
  public
    /// <summary>Ansicht mit den Maus-Hooks AMouse für Zurück und Vor.</summary>
    constructor Create(const AMouse: TAtlasIssueMouseHooks);
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Prepare(const AOnView: TProc<IAtlasIssueView>);
    /// <inheritdoc/>
    procedure Release;
    /// <inheritdoc/>
    function Show: IAtlasIssueView;
    /// <inheritdoc/>
    function Existing: IAtlasIssueView;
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
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Windows.DockWindow;

type
  TIssueDock = class(TInterfacedObject, INTACustomDockableForm)
  public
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

var
  // Verwaltet Form, Frame und Anmeldung bei der IDE (#879).
  Host: TAtlasIdeDockWindow;

procedure Theme(AFrame: TCustomFrame);
begin
  TAtlasIdeDockWindow.ApplyIdeTheme(AFrame);
end;

{ TIssueDock }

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
var
  mFrame: TAtlasIssueFrame;
begin
  if not (AFrame is TAtlasIssueFrame) then
  begin
    Exit;
  end;
  if Host <> nil then
  begin
    Host.FrameCreated(AFrame);
  end;
  mFrame := TAtlasIssueFrame(AFrame);
  TAtlasIdeDockWindow.UpdateIcon(Host);
  Theme(mFrame);
  if Assigned(TAtlasIdeIssueWindow.OnFrame) then
  begin
    TAtlasIdeIssueWindow.OnFrame(mFrame);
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

/// <summary>Meldet dem Inhalt, dass sein Fenster geschlossen ist.</summary>
procedure WindowHidden;
var
  mFrame: TAtlasIssueFrame;
  mEvents: TAtlasIssueViewEvents;
begin
  mFrame := TAtlasIdeIssueWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    mEvents := mFrame.GetEvents;
    TAtlasCalls.Call(mEvents.Closed);
  end;
end;

procedure EnsureHost;
begin
  if Host = nil then
  begin
    Host := TAtlasIdeDockWindow.Create(TIssueDock.Create, True);
    Host.OnHidden := WindowHidden;
  end;
end;

{ TAtlasIdeIssueWindow }

class function TAtlasIdeIssueWindow.Show: TAtlasIssueFrame;
begin
  EnsureHost;
  Host.Present;
  Result := ExistingFrame;
end;

class function TAtlasIdeIssueWindow.ExistingFrame: TAtlasIssueFrame;
begin
  Result := nil;
  if (Host <> nil) and (Host.Frame is TAtlasIssueFrame) then
  begin
    Result := TAtlasIssueFrame(Host.Frame);
  end;
end;

class function TAtlasIdeIssueWindow.Visible: Boolean;
begin
  Result := TAtlasIdeDockWindow.IsShown(Host);
end;

class procedure TAtlasIdeIssueWindow.Hide;
begin
  TAtlasIdeDockWindow.HideIfAny(Host);
end;

class procedure TAtlasIdeIssueWindow.ApplyTheme;
var
  mFrame: TAtlasIssueFrame;
begin
  mFrame := ExistingFrame;
  if mFrame <> nil then
  begin
    Theme(mFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(Host);
end;

class procedure TAtlasIdeIssueWindow.Prepare;
begin
  EnsureHost;
end;

class procedure TAtlasIdeIssueWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Host);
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

/// <summary>Reicht jeden neuen Frame mit Farben und Schrift an AOnView; eigene Routine (fängt nur AOnView).
/// </summary>
function FrameHandler(const AOnView: TProc<IAtlasIssueView>): TProc<TAtlasIssueFrame>;
begin
  Result :=
    procedure(AFrame: TAtlasIssueFrame)
    begin
      AFrame.ApplyColors(TAtlasIdeStyle.WindowColorsIf(TAtlasSettings.Current.IssuesIdeColors));
      ApplyMonoFont(AFrame);
      if Assigned(AOnView) then
      begin
        AOnView(AFrame);
      end;
    end;
end;

{ TAtlasIssueWindowView }

constructor TAtlasIssueWindowView.Create(const AMouse: TAtlasIssueMouseHooks);
begin
  inherited Create;
  FMouse := AMouse;
  FMouseId := -1;
end;

destructor TAtlasIssueWindowView.Destroy;
begin
  Release;
  inherited;
end;

function TAtlasIssueWindowView.MouseStep(AWindow: THandle; AForward: Boolean): Boolean;
var
  mFrame: TAtlasIssueFrame;
  mEvents: TAtlasIssueViewEvents;
begin
  mFrame := TAtlasIdeIssueWindow.ExistingFrame;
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
  TAtlasIdeIssueWindow.OnFrame := FrameHandler(AOnView);
  // Früh anmelden: Die IDE speichert das Fenster im Desktop und legt es beim Laden selbst an (#879).
  TAtlasIdeIssueWindow.Prepare;
  if (FMouseId < 0) and Assigned(FMouse.Register) then
  begin
    FMouseId := FMouse.Register(
      function(AWindow: THandle; AForward: Boolean): Boolean
      begin
        Result := mOwner.MouseStep(AWindow, AForward);
      end);
  end;
end;

procedure TAtlasIssueWindowView.Release;
begin
  if (FMouseId >= 0) and Assigned(FMouse.Unregister) then
  begin
    FMouse.Unregister(FMouseId);
  end;
  FMouseId := -1;
  TAtlasIdeIssueWindow.Release;
end;

function TAtlasIssueWindowView.Show: IAtlasIssueView;
var
  mFrame: TAtlasIssueFrame;
begin
  mFrame := TAtlasIdeIssueWindow.Show;
  Result := nil;
  if mFrame <> nil then
  begin
    TAtlasIdeIssueWindow.ApplyTheme;
    Result := mFrame;
  end;
end;

function TAtlasIssueWindowView.Existing: IAtlasIssueView;
begin
  Result := TAtlasIdeIssueWindow.ExistingFrame;
end;

end.
