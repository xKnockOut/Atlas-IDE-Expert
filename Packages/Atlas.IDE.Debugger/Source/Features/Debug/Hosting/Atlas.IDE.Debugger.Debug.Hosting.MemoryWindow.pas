/// <summary>Andockbares Fenster „Atlas: Speicher“ mit TAtlasDebugMemoryFrame als Inhalt.</summary>
/// <remarks>
/// Andockbares Fenster „Atlas: Speicher“ (#858) wie „Schrittfilter“ (#850):
/// verankerbar über TAtlasFrameDock, Inhalt TAtlasDebugMemoryFrame,
/// IDE-Thema (hell und dunkel), Atlas-Symbol im Fenstertitel. OnFrame meldet
/// einen neuen Frame, damit TAtlasIdeDebugMemoryTimeline ihn verdrahtet und
/// füllt.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.MemoryWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Debugger.Debug.Hosting.MemoryFrame,
  Atlas.Plugin.ActivityBar.Contract,
  Atlas.ToolsApi.Windows.FrameDock,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  TAtlasIdeDebugMemoryWindow = class
  private
    /// <summary>Die IDE hat den Frame des Fensters angelegt.</summary>
    procedure FrameCreated(AFrame: TCustomFrame);
  private
    FDebug: TAtlasDebugContext;
    // Verwaltet Form, Frame und Anmeldung bei der IDE (#879).
    FDock: TAtlasFrameDock;
    FOnFrame: TProc<TAtlasDebugMemoryFrame>;
  public
    /// <summary>Noch ohne Fenster; ein neuer Frame bekommt ADebug.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    destructor Destroy; override;
    /// <summary>Ein neuer Frame ist entstanden; setzt TAtlasIdeDebugMemoryTimeline.</summary>
    property OnFrame: TProc<TAtlasDebugMemoryFrame> read FOnFrame write FOnFrame;
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    function Show: TAtlasDebugMemoryFrame;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    function ExistingFrame: TAtlasDebugMemoryFrame;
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
  Atlas.IDE.Debugger.Debug.Hosting.MemoryTexts;

{ TAtlasIdeDebugMemoryWindow }

constructor TAtlasIdeDebugMemoryWindow.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

destructor TAtlasIdeDebugMemoryWindow.Destroy;
begin
  Release;
  inherited Destroy;
end;

procedure TAtlasIdeDebugMemoryWindow.FrameCreated(AFrame: TCustomFrame);
begin
  TAtlasDebugMemoryFrame(AFrame).Debug := FDebug;
  if Assigned(OnFrame) then
  begin
    OnFrame(TAtlasDebugMemoryFrame(AFrame));
  end;
end;

function Caption: string;
begin
  Result := TAtlasMemoryStrings.Text(TAtlasMemoryTextId.MemoryCaption);
end;

{ TAtlasIdeDebugMemoryWindow }

procedure TAtlasIdeDebugMemoryWindow.Prepare;
begin
  if FDock = nil then
  begin
    FDock := TAtlasFrameDock.Create('AtlasMemoryTimeline', Caption, TAtlasDebugMemoryFrame, FrameCreated);
  end;
end;

function TAtlasIdeDebugMemoryWindow.Show: TAtlasDebugMemoryFrame;
begin
  Prepare;
  FDock.Show;
  Result := ExistingFrame;
end;

function TAtlasIdeDebugMemoryWindow.ExistingFrame: TAtlasDebugMemoryFrame;
begin
  Result := nil;
  if FDock <> nil then
  begin
    Result := TAtlasDebugMemoryFrame(FDock.Frame);
  end;
end;

function TAtlasIdeDebugMemoryWindow.Visible: Boolean;
begin
  Result := TAtlasFrameDock.IsShown(FDock);
end;

procedure TAtlasIdeDebugMemoryWindow.Hide;
begin
  TAtlasFrameDock.HideIfAny(FDock);
end;

procedure TAtlasIdeDebugMemoryWindow.DockTo(ASide: TAtlasActivitySide);
begin
  TAtlasFrameDock.DockIfAny(FDock, ASide);
end;

procedure TAtlasIdeDebugMemoryWindow.ApplyTheme;
begin
  TAtlasFrameDock.ThemeIfAny(FDock);
end;

procedure TAtlasIdeDebugMemoryWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(FDock);
end;

end.
