/// <summary>Andockbares Fenster „Haltepunkte“ mit TAtlasDebugBreakpointsFrame als Inhalt.</summary>
/// <remarks>
/// Andockbares Fenster „Haltepunkte“ (#863): verankerbar wie die Lesezeichen
/// (#622) über INTACustomDockableForm, Inhalt TAtlasDebugBreakpointsFrame,
/// IDE-Thema (hell und dunkel), Atlas-Symbol (#751) im Fenstertitel. OnFrame
/// meldet einen neuen Frame, damit TAtlasIdeDebugBreakpointList ihn verdrahtet und
/// füllt.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.BreakpointsWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsFrame,
  Atlas.Plugin.ActivityBar.Contract,
  Atlas.ToolsApi.Windows.DockWindow,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  TAtlasIdeDebugBreakpointsWindow = class
  private
    FDebug: TAtlasDebugContext;
    // Verwaltet Form, Frame und Anmeldung bei der IDE (#879).
    FHost: TAtlasIdeDockWindow;
    // Anmeldung bei der IDE zu FHost; Release löst sie vom Besitzer.
    FDock: IInterface;
    // Aus dem Desktop gelesen, bevor es einen Frame gab.
    FLayout: record
      Known: Boolean;
      Columns: string;
      Grouping: Integer;
    end;
    /// <summary>Setzt die gemerkten Spalten und die Gruppierung in AFrame.</summary>
    procedure ApplyLayout(AFrame: TAtlasDebugBreakpointsFrame);
    /// <summary>Legt das Dockfenster beim ersten Bedarf an.</summary>
    procedure EnsureHost;
  private
    FOnFrame: TProc<TAtlasDebugBreakpointsFrame>;
  public
    /// <summary>Noch ohne Fenster; ein neuer Frame bekommt ADebug.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    destructor Destroy; override;
    /// <summary>Ein neuer Frame ist entstanden; setzt TAtlasIdeDebugBreakpointList.</summary>
    property OnFrame: TProc<TAtlasDebugBreakpointsFrame> read FOnFrame write FOnFrame;
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    function Show: TAtlasDebugBreakpointsFrame;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    function ExistingFrame: TAtlasDebugBreakpointsFrame;
    /// <summary>Ist das Fenster zu sehen?</summary>
    function Visible: Boolean;
    /// <summary>Verbirgt das Fenster, falls es existiert.</summary>
    procedure Hide;
    /// <summary>Fenster auf der Seite ASide einer Aktivitätsleiste andocken (#3055); nichts ohne Fenster.</summary>
    procedure DockTo(ASide: TAtlasActivitySide);
    /// <summary>Wendet das IDE-Thema auf Frame und Symbol an.</summary>
    procedure ApplyTheme;
    /// <summary>Früh (Register): bei der IDE anmelden, damit der Desktop das Fenster speichert und wiederherstellt
    /// (#879).</summary>
    procedure Prepare;
    /// <summary>Vergisst OnFrame und gibt das Fenster frei.</summary>
    procedure Release;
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
  Atlas.IDE.Debugger.Debug.Contract.BreakpointList,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointColumns,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsTexts,
  Atlas.Vcl.Images.Symbol;

type
  TBreakpointsDock = class(TInterfacedObject, INTACustomDockableForm)
  private
    FOwner: TAtlasIdeDebugBreakpointsWindow;
  public
    /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
    constructor Create(AOwner: TAtlasIdeDebugBreakpointsWindow);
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

const
  cColumnsKey = 'AtlasColumns';
  cGroupingKey = 'AtlasGrouping';

{ TAtlasIdeDebugBreakpointsWindow }

constructor TAtlasIdeDebugBreakpointsWindow.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

destructor TAtlasIdeDebugBreakpointsWindow.Destroy;
begin
  Release;
  inherited Destroy;
end;

procedure TAtlasIdeDebugBreakpointsWindow.ApplyLayout(AFrame: TAtlasDebugBreakpointsFrame);
begin
  if FLayout.Known then
  begin
    AFrame.Columns := TAtlasBreakpointColumns.Parse(FLayout.Columns);
    if (FLayout.Grouping >= Ord(Low(TAtlasBreakpointGrouping))) and
      (FLayout.Grouping <= Ord(High(TAtlasBreakpointGrouping))) then
    begin
      AFrame.SetGrouping(TAtlasBreakpointGrouping(FLayout.Grouping));
    end;
  end;
end;

procedure Theme(AFrame: TCustomFrame);
begin
  TAtlasIdeDockWindow.ApplyIdeTheme(AFrame);
end;

{ TBreakpointsDock }

constructor TBreakpointsDock.Create(AOwner: TAtlasIdeDebugBreakpointsWindow);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TBreakpointsDock.Detach;
begin
  FOwner := nil;
end;

function TBreakpointsDock.GetCaption: string;
begin
  Result := TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointsCaption);
end;

function TBreakpointsDock.GetIdentifier: string;
begin
  Result := 'AtlasBreakpoints';
end;

function TBreakpointsDock.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasDebugBreakpointsFrame;
end;

procedure TBreakpointsDock.FrameCreated(AFrame: TCustomFrame);
var
  mFrame: TAtlasDebugBreakpointsFrame;
begin
  if (FOwner = nil) or not (AFrame is TAtlasDebugBreakpointsFrame) then
  begin
    Exit;
  end;
  if FOwner.FHost <> nil then
  begin
    FOwner.FHost.FrameCreated(AFrame);
  end;
  mFrame := TAtlasDebugBreakpointsFrame(AFrame);
  mFrame.Debug := FOwner.FDebug;
  TAtlasIdeDockWindow.UpdateIcon(FOwner.FHost);
  Theme(mFrame);
  FOwner.ApplyLayout(mFrame);
  if Assigned(FOwner.OnFrame) then
  begin
    FOwner.OnFrame(mFrame);
  end;
end;

function TBreakpointsDock.GetMenuActionList: TCustomActionList;
begin
  Result := nil;
end;

function TBreakpointsDock.GetMenuImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TBreakpointsDock.CustomizePopupMenu(PopupMenu: TPopupMenu);
begin
end;

function TBreakpointsDock.GetToolbarActionList: TCustomActionList;
begin
  Result := nil;
end;

function TBreakpointsDock.GetToolbarImageList: TCustomImageList;
begin
  Result := nil;
end;

procedure TBreakpointsDock.CustomizeToolBar(ToolBar: TToolBar);
begin
end;

procedure TBreakpointsDock.SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
var
  mFrame: TAtlasDebugBreakpointsFrame;
begin
  if FOwner = nil then
  begin
    Exit;
  end;
  mFrame := FOwner.ExistingFrame;
  if mFrame <> nil then
  begin
    Desktop.WriteString(Section, cColumnsKey, mFrame.Columns.ToText);
    Desktop.WriteInteger(Section, cGroupingKey, Ord(mFrame.CurrentGrouping));
  end;
end;

procedure TBreakpointsDock.LoadWindowState(Desktop: TCustomIniFile; const Section: string);
var
  mFrame: TAtlasDebugBreakpointsFrame;
begin
  if FOwner = nil then
  begin
    Exit;
  end;
  FOwner.FLayout.Columns := Desktop.ReadString(Section, cColumnsKey, '');
  FOwner.FLayout.Grouping := Desktop.ReadInteger(Section, cGroupingKey, 0);
  FOwner.FLayout.Known := True;
  mFrame := FOwner.ExistingFrame;
  if mFrame <> nil then
  begin
    FOwner.ApplyLayout(mFrame);
  end;
end;

function TBreakpointsDock.GetEditState: TEditState;
begin
  Result := [];
end;

function TBreakpointsDock.EditAction(Action: TEditAction): Boolean;
begin
  Result := False;
end;

{ TAtlasIdeDebugBreakpointsWindow }

procedure TAtlasIdeDebugBreakpointsWindow.EnsureHost;
var
  mDock: TBreakpointsDock;
begin
  if FHost = nil then
  begin
    mDock := TBreakpointsDock.Create(Self);
    FDock := mDock;
    FHost := TAtlasIdeDockWindow.Create(mDock, True);
  end;
end;

{ TAtlasIdeDebugBreakpointsWindow }

function TAtlasIdeDebugBreakpointsWindow.Show: TAtlasDebugBreakpointsFrame;
begin
  EnsureHost;
  FHost.Present;
  Result := ExistingFrame;
end;

function TAtlasIdeDebugBreakpointsWindow.ExistingFrame: TAtlasDebugBreakpointsFrame;
begin
  Result := nil;
  if (FHost <> nil) and (FHost.Frame is TAtlasDebugBreakpointsFrame) then
  begin
    Result := TAtlasDebugBreakpointsFrame(FHost.Frame);
  end;
end;

function TAtlasIdeDebugBreakpointsWindow.Visible: Boolean;
begin
  Result := TAtlasIdeDockWindow.IsShown(FHost);
end;

procedure TAtlasIdeDebugBreakpointsWindow.Hide;
begin
  TAtlasIdeDockWindow.HideIfAny(FHost);
end;

procedure TAtlasIdeDebugBreakpointsWindow.DockTo(ASide: TAtlasActivitySide);
begin
  TAtlasIdeDockWindow.DockToSide(FHost, ASide);
end;

procedure TAtlasIdeDebugBreakpointsWindow.ApplyTheme;
var
  mFrame: TAtlasDebugBreakpointsFrame;
begin
  mFrame := ExistingFrame;
  if mFrame <> nil then
  begin
    Theme(mFrame);
  end;
  TAtlasIdeDockWindow.UpdateIcon(FHost);
end;

procedure TAtlasIdeDebugBreakpointsWindow.Prepare;
begin
  EnsureHost;
end;

procedure TAtlasIdeDebugBreakpointsWindow.Release;
begin
  OnFrame := nil;
  if FDock <> nil then
  begin
    (FDock as TBreakpointsDock).Detach;
    FDock := nil;
  end;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(FHost);
end;

end.
