/// <summary>Andockbares Seitenfenster „Ereignisprotokoll“ mit TAtlasDebugEventLogFrame als Inhalt.</summary>
/// <remarks>
/// Andockbares Seitenfenster „Ereignisprotokoll“ (#580): verankerbar wie der
/// Exception-Verlauf über TAtlasFrameDock, Inhalt
/// TAtlasDebugEventLogFrame, IDE-Thema, Atlas-Symbol im Fenstertitel. OnFrame
/// meldet einen neuen Frame, damit TAtlasIdeDebugEventLog ihn verdrahtet und
/// füllt.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.EventLogWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Debugger.Debug.Hosting.EventLogFrame,
  Atlas.Plugin.ActivityBar.Contract,
  Atlas.ToolsApi.Windows.FrameDock,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  TAtlasIdeDebugEventLogWindow = class
  private
    /// <summary>Die IDE hat den Frame des Fensters angelegt.</summary>
    procedure FrameCreated(AFrame: TCustomFrame);
  private
    FDebug: TAtlasDebugContext;
    // Verwaltet Form, Frame und Anmeldung bei der IDE (#879).
    FDock: TAtlasFrameDock;
    FOnFrame: TProc<TAtlasDebugEventLogFrame>;
  public
    /// <summary>Noch ohne Fenster; ein neuer Frame bekommt ADebug.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    destructor Destroy; override;
    /// <summary>Ein neuer Frame ist entstanden; setzt TAtlasIdeDebugEventLog.</summary>
    property OnFrame: TProc<TAtlasDebugEventLogFrame> read FOnFrame write FOnFrame;
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    function Show: TAtlasDebugEventLogFrame;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    function ExistingFrame: TAtlasDebugEventLogFrame;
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
  Atlas.IDE.Debugger.Debug.Hosting.EventLogTexts;

{ TAtlasIdeDebugEventLogWindow }

constructor TAtlasIdeDebugEventLogWindow.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

destructor TAtlasIdeDebugEventLogWindow.Destroy;
begin
  Release;
  inherited Destroy;
end;

procedure TAtlasIdeDebugEventLogWindow.FrameCreated(AFrame: TCustomFrame);
begin
  TAtlasDebugEventLogFrame(AFrame).Debug := FDebug;
  if Assigned(OnFrame) then
  begin
    OnFrame(TAtlasDebugEventLogFrame(AFrame));
  end;
end;

function Caption: string;
begin
  Result := TAtlasEventLogStrings.Text(TAtlasEventLogTextId.DebugEventLogCaption);
end;

{ TAtlasIdeDebugEventLogWindow }

procedure TAtlasIdeDebugEventLogWindow.Prepare;
begin
  if FDock = nil then
  begin
    FDock := TAtlasFrameDock.Create('AtlasDebugEventLog', Caption, TAtlasDebugEventLogFrame, FrameCreated);
  end;
end;

function TAtlasIdeDebugEventLogWindow.Show: TAtlasDebugEventLogFrame;
begin
  Prepare;
  FDock.Show;
  Result := ExistingFrame;
end;

function TAtlasIdeDebugEventLogWindow.ExistingFrame: TAtlasDebugEventLogFrame;
begin
  Result := nil;
  if FDock <> nil then
  begin
    Result := TAtlasDebugEventLogFrame(FDock.Frame);
  end;
end;

function TAtlasIdeDebugEventLogWindow.Visible: Boolean;
begin
  Result := TAtlasFrameDock.IsShown(FDock);
end;

procedure TAtlasIdeDebugEventLogWindow.Hide;
begin
  TAtlasFrameDock.HideIfAny(FDock);
end;

procedure TAtlasIdeDebugEventLogWindow.DockTo(ASide: TAtlasActivitySide);
begin
  TAtlasFrameDock.DockIfAny(FDock, ASide);
end;

procedure TAtlasIdeDebugEventLogWindow.ApplyTheme;
begin
  TAtlasFrameDock.ThemeIfAny(FDock);
end;

procedure TAtlasIdeDebugEventLogWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(FDock);
end;

end.
