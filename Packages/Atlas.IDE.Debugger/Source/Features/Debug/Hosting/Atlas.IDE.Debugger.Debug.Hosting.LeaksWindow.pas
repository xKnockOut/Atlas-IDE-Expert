/// <summary>Andockbares Seitenfenster „Atlas-Lecks“ mit TAtlasDebugLeaksFrame als Inhalt.</summary>
/// <remarks>
/// Andockbares Seitenfenster „Atlas-Lecks“ (#1875): verankerbar wie die
/// Lesezeichen (#622) über TAtlasFrameDock, Inhalt TAtlasDebugLeaksFrame,
/// IDE-Thema, Atlas-Symbol (#751) im Fenstertitel. OnFrame meldet einen neuen
/// Frame, damit TAtlasIdeDebugLeaks ihn verdrahtet und füllt.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.LeaksWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Debugger.Debug.Hosting.LeaksFrame,
  Atlas.Plugin.ActivityBar.Contract,
  Atlas.ToolsApi.Windows.FrameDock,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  TAtlasIdeDebugLeaksWindow = class
  private
    /// <summary>Die IDE hat den Frame des Fensters angelegt.</summary>
    procedure FrameCreated(AFrame: TCustomFrame);
  private
    FDebug: TAtlasDebugContext;
    // Verwaltet Form, Frame und Anmeldung bei der IDE (#879).
    FDock: TAtlasFrameDock;
    FOnFrame: TProc<TAtlasDebugLeaksFrame>;
  public
    /// <summary>Noch ohne Fenster; ein neuer Frame bekommt ADebug.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    destructor Destroy; override;
    /// <summary>Ein neuer Frame ist entstanden; setzt TAtlasIdeDebugLeaks.</summary>
    property OnFrame: TProc<TAtlasDebugLeaksFrame> read FOnFrame write FOnFrame;
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    function Show: TAtlasDebugLeaksFrame;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    function ExistingFrame: TAtlasDebugLeaksFrame;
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
  Atlas.IDE.Debugger.Debug.Hosting.LeaksTexts;

{ TAtlasIdeDebugLeaksWindow }

constructor TAtlasIdeDebugLeaksWindow.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

destructor TAtlasIdeDebugLeaksWindow.Destroy;
begin
  Release;
  inherited Destroy;
end;

procedure TAtlasIdeDebugLeaksWindow.FrameCreated(AFrame: TCustomFrame);
begin
  TAtlasDebugLeaksFrame(AFrame).Debug := FDebug;
  if Assigned(OnFrame) then
  begin
    OnFrame(TAtlasDebugLeaksFrame(AFrame));
  end;
end;

function Caption: string;
begin
  Result := TAtlasLeaksStrings.Text(TAtlasLeaksTextId.LeaksCaption);
end;

{ TAtlasIdeDebugLeaksWindow }

procedure TAtlasIdeDebugLeaksWindow.Prepare;
begin
  if FDock = nil then
  begin
    FDock := TAtlasFrameDock.Create('AtlasDebugLeaks', Caption, TAtlasDebugLeaksFrame, FrameCreated);
  end;
end;

function TAtlasIdeDebugLeaksWindow.Show: TAtlasDebugLeaksFrame;
begin
  Prepare;
  FDock.Show;
  Result := ExistingFrame;
end;

function TAtlasIdeDebugLeaksWindow.ExistingFrame: TAtlasDebugLeaksFrame;
begin
  Result := nil;
  if FDock <> nil then
  begin
    Result := TAtlasDebugLeaksFrame(FDock.Frame);
  end;
end;

function TAtlasIdeDebugLeaksWindow.Visible: Boolean;
begin
  Result := TAtlasFrameDock.IsShown(FDock);
end;

procedure TAtlasIdeDebugLeaksWindow.Hide;
begin
  TAtlasFrameDock.HideIfAny(FDock);
end;

procedure TAtlasIdeDebugLeaksWindow.DockTo(ASide: TAtlasActivitySide);
begin
  TAtlasFrameDock.DockIfAny(FDock, ASide);
end;

procedure TAtlasIdeDebugLeaksWindow.ApplyTheme;
begin
  TAtlasFrameDock.ThemeIfAny(FDock);
end;

procedure TAtlasIdeDebugLeaksWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(FDock);
end;

end.
