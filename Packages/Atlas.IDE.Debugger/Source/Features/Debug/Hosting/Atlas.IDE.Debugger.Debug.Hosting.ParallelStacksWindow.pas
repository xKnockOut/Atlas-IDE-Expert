/// <summary>Andockbares Seitenfenster „Parallele Aufrufstapel“ (#837) mit TAtlasDebugParallelStacksFrame als
/// Inhalt.</summary>
/// <remarks>
/// Andockbares Seitenfenster „Parallele Aufrufstapel“ (#837): verankerbar wie die
/// Lesezeichen (#622) über INTAServices.CreateDockableForm, Inhalt
/// TAtlasDebugParallelStacksFrame, IDE-Thema, Atlas-Symbol (#751) im Fenstertitel.
/// OnFrame meldet einen neuen Frame, damit TAtlasIdeDebugParallelStacks ihn
/// verdrahtet und füllt.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ParallelStacksWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Debugger.Debug.Hosting.ParallelStacksFrame,
  Atlas.Plugin.ActivityBar.Contract,
  Atlas.ToolsApi.Windows.FrameDock,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  TAtlasIdeDebugParallelStacksWindow = class
  private
    /// <summary>Die IDE hat den Frame des Fensters angelegt.</summary>
    procedure FrameCreated(AFrame: TCustomFrame);
  private
    FDebug: TAtlasDebugContext;
    // Verwaltet Form, Frame und Anmeldung bei der IDE (#879).
    FDock: TAtlasFrameDock;
    FOnFrame: TProc<TAtlasDebugParallelStacksFrame>;
  public
    /// <summary>Noch ohne Fenster; ein neuer Frame bekommt ADebug.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    destructor Destroy; override;
    /// <summary>Ein neuer Frame ist entstanden; setzt TAtlasIdeDebugParallelStacks.</summary>
    property OnFrame: TProc<TAtlasDebugParallelStacksFrame> read FOnFrame write FOnFrame;
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    function Show: TAtlasDebugParallelStacksFrame;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    function ExistingFrame: TAtlasDebugParallelStacksFrame;
    /// <summary>Fenster sichtbar?</summary>
    function Visible: Boolean;
    /// <summary>Verbirgt das Fenster, falls vorhanden.</summary>
    procedure Hide;
    /// <summary>Fenster auf der Seite ASide einer Aktivitätsleiste andocken (#3055); nichts ohne Fenster.</summary>
    procedure DockTo(ASide: TAtlasActivitySide);
    /// <summary>Übernimmt das IDE-Thema in Inhalt und Symbol.</summary>
    procedure ApplyTheme;
    /// <summary>Früh (Register): bei der IDE anmelden, damit der Desktop das Fenster speichert und wiederherstellt
    /// (#879).</summary>
    procedure Prepare;
    /// <summary>Gibt das Fenster frei.</summary>
    procedure Release;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.ThreadsTexts;

{ TAtlasIdeDebugParallelStacksWindow }

constructor TAtlasIdeDebugParallelStacksWindow.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

destructor TAtlasIdeDebugParallelStacksWindow.Destroy;
begin
  Release;
  inherited Destroy;
end;

procedure TAtlasIdeDebugParallelStacksWindow.FrameCreated(AFrame: TCustomFrame);
begin
  TAtlasDebugParallelStacksFrame(AFrame).Debug := FDebug;
  if Assigned(OnFrame) then
  begin
    OnFrame(TAtlasDebugParallelStacksFrame(AFrame));
  end;
end;

function Caption: string;
begin
  Result := TAtlasThreadsStrings.Text(TAtlasThreadsTextId.ParallelStacksCaption);
end;

{ TAtlasIdeDebugParallelStacksWindow }

procedure TAtlasIdeDebugParallelStacksWindow.Prepare;
begin
  if FDock = nil then
  begin
    FDock := TAtlasFrameDock.Create('AtlasDebugParallelStacks', Caption, TAtlasDebugParallelStacksFrame, FrameCreated);
  end;
end;

function TAtlasIdeDebugParallelStacksWindow.Show: TAtlasDebugParallelStacksFrame;
begin
  Prepare;
  FDock.Show;
  Result := ExistingFrame;
end;

function TAtlasIdeDebugParallelStacksWindow.ExistingFrame: TAtlasDebugParallelStacksFrame;
begin
  Result := nil;
  if FDock <> nil then
  begin
    Result := TAtlasDebugParallelStacksFrame(FDock.Frame);
  end;
end;

function TAtlasIdeDebugParallelStacksWindow.Visible: Boolean;
begin
  Result := TAtlasFrameDock.IsShown(FDock);
end;

procedure TAtlasIdeDebugParallelStacksWindow.Hide;
begin
  TAtlasFrameDock.HideIfAny(FDock);
end;

procedure TAtlasIdeDebugParallelStacksWindow.DockTo(ASide: TAtlasActivitySide);
begin
  TAtlasFrameDock.DockIfAny(FDock, ASide);
end;

procedure TAtlasIdeDebugParallelStacksWindow.ApplyTheme;
begin
  TAtlasFrameDock.ThemeIfAny(FDock);
end;

procedure TAtlasIdeDebugParallelStacksWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(FDock);
end;

end.
