/// <summary>Andockbares Fenster „Auswerten“ mit TAtlasDebugEvaluateFrame als Inhalt.</summary>
/// <remarks>
/// Andockbares Fenster „Auswerten“ (#784): verankerbar wie die Lesezeichen
/// (#622) über INTAServices.CreateDockableForm, Inhalt
/// TAtlasDebugEvaluateFrame, IDE-Thema (hell und dunkel), Atlas-Symbol (#751)
/// im Fenstertitel. OnFrame meldet einen neuen Frame, damit
/// TAtlasIdeDebugEvaluate ihn verdrahtet und füllt.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.EvaluateWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Debugger.Debug.Hosting.EvaluateFrame,
  Atlas.Plugin.ActivityBar.Contract,
  Atlas.ToolsApi.Windows.FrameDock,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  TAtlasIdeDebugEvaluateWindow = class
  private
    /// <summary>Die IDE hat den Frame des Fensters angelegt.</summary>
    procedure FrameCreated(AFrame: TCustomFrame);
  private
    FDebug: TAtlasDebugContext;
    // Verwaltet Form, Frame und Anmeldung bei der IDE (#879).
    FDock: TAtlasFrameDock;
    FOnFrame: TProc<TAtlasDebugEvaluateFrame>;
  public
    /// <summary>Noch ohne Fenster; ein neuer Frame bekommt ADebug.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    destructor Destroy; override;
    /// <summary>Ein neuer Frame ist entstanden; setzt TAtlasIdeDebugEvaluate.</summary>
    property OnFrame: TProc<TAtlasDebugEvaluateFrame> read FOnFrame write FOnFrame;
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    function Show: TAtlasDebugEvaluateFrame;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    function ExistingFrame: TAtlasDebugEvaluateFrame;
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
  Atlas.IDE.Debugger.Debug.Hosting.EvaluateTexts;

{ TAtlasIdeDebugEvaluateWindow }

constructor TAtlasIdeDebugEvaluateWindow.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

destructor TAtlasIdeDebugEvaluateWindow.Destroy;
begin
  Release;
  inherited Destroy;
end;

procedure TAtlasIdeDebugEvaluateWindow.FrameCreated(AFrame: TCustomFrame);
begin
  TAtlasDebugEvaluateFrame(AFrame).Debug := FDebug;
  if Assigned(OnFrame) then
  begin
    OnFrame(TAtlasDebugEvaluateFrame(AFrame));
  end;
end;

function Caption: string;
begin
  Result := TAtlasEvaluateStrings.Text(TAtlasEvaluateTextId.DebugEvaluateCaption);
end;

{ TAtlasIdeDebugEvaluateWindow }

procedure TAtlasIdeDebugEvaluateWindow.Prepare;
begin
  if FDock = nil then
  begin
    FDock := TAtlasFrameDock.Create('AtlasEvaluate', Caption, TAtlasDebugEvaluateFrame, FrameCreated);
  end;
end;

function TAtlasIdeDebugEvaluateWindow.Show: TAtlasDebugEvaluateFrame;
begin
  Prepare;
  FDock.Show;
  Result := ExistingFrame;
end;

function TAtlasIdeDebugEvaluateWindow.ExistingFrame: TAtlasDebugEvaluateFrame;
begin
  Result := nil;
  if FDock <> nil then
  begin
    Result := TAtlasDebugEvaluateFrame(FDock.Frame);
  end;
end;

function TAtlasIdeDebugEvaluateWindow.Visible: Boolean;
begin
  Result := TAtlasFrameDock.IsShown(FDock);
end;

procedure TAtlasIdeDebugEvaluateWindow.Hide;
begin
  TAtlasFrameDock.HideIfAny(FDock);
end;

procedure TAtlasIdeDebugEvaluateWindow.DockTo(ASide: TAtlasActivitySide);
begin
  TAtlasFrameDock.DockIfAny(FDock, ASide);
end;

procedure TAtlasIdeDebugEvaluateWindow.ApplyTheme;
begin
  TAtlasFrameDock.ThemeIfAny(FDock);
end;

procedure TAtlasIdeDebugEvaluateWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(FDock);
end;

end.
