/// <summary>Andockbares Fenster „Schrittfilter“ (#850) mit TAtlasDebugStepFilterFrame als Inhalt.</summary>
/// <remarks>
/// Andockbares Fenster „Schrittfilter“ (#850): verankerbar wie die Lesezeichen
/// (#622) über TAtlasFrameDock, Inhalt TAtlasDebugStepFilterFrame,
/// IDE-Thema (hell und dunkel), Atlas-Symbol (#751) im Fenstertitel. OnFrame
/// meldet einen neuen Frame, damit TAtlasIdeDebugStepFilter ihn verdrahtet und
/// füllt.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.StepFilterWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Debugger.Debug.Hosting.StepFilterFrame,
  Atlas.Plugin.ActivityBar.Contract,
  Atlas.ToolsApi.Windows.FrameDock,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  TAtlasIdeDebugStepFilterWindow = class
  private
    /// <summary>Die IDE hat den Frame des Fensters angelegt.</summary>
    procedure FrameCreated(AFrame: TCustomFrame);
  private
    FDebug: TAtlasDebugContext;
    // Verwaltet Form, Frame und Anmeldung bei der IDE (#879).
    FDock: TAtlasFrameDock;
    FOnFrame: TProc<TAtlasDebugStepFilterFrame>;
  public
    /// <summary>Noch ohne Fenster; ein neuer Frame bekommt ADebug.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    destructor Destroy; override;
    /// <summary>Ein neuer Frame ist entstanden; setzt TAtlasIdeDebugStepFilter.</summary>
    property OnFrame: TProc<TAtlasDebugStepFilterFrame> read FOnFrame write FOnFrame;
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    function Show: TAtlasDebugStepFilterFrame;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    function ExistingFrame: TAtlasDebugStepFilterFrame;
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
  Atlas.IDE.Debugger.Debug.Hosting.SteppingTexts;

{ TAtlasIdeDebugStepFilterWindow }

constructor TAtlasIdeDebugStepFilterWindow.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

destructor TAtlasIdeDebugStepFilterWindow.Destroy;
begin
  Release;
  inherited Destroy;
end;

procedure TAtlasIdeDebugStepFilterWindow.FrameCreated(AFrame: TCustomFrame);
begin
  TAtlasDebugStepFilterFrame(AFrame).Debug := FDebug;
  if Assigned(OnFrame) then
  begin
    OnFrame(TAtlasDebugStepFilterFrame(AFrame));
  end;
end;

function Caption: string;
begin
  Result := TAtlasSteppingStrings.Text(TAtlasSteppingTextId.StepFilterCaption);
end;

{ TAtlasIdeDebugStepFilterWindow }

procedure TAtlasIdeDebugStepFilterWindow.Prepare;
begin
  if FDock = nil then
  begin
    FDock := TAtlasFrameDock.Create('AtlasStepFilter', Caption, TAtlasDebugStepFilterFrame, FrameCreated);
  end;
end;

function TAtlasIdeDebugStepFilterWindow.Show: TAtlasDebugStepFilterFrame;
begin
  Prepare;
  FDock.Show;
  Result := ExistingFrame;
end;

function TAtlasIdeDebugStepFilterWindow.ExistingFrame: TAtlasDebugStepFilterFrame;
begin
  Result := nil;
  if FDock <> nil then
  begin
    Result := TAtlasDebugStepFilterFrame(FDock.Frame);
  end;
end;

function TAtlasIdeDebugStepFilterWindow.Visible: Boolean;
begin
  Result := TAtlasFrameDock.IsShown(FDock);
end;

procedure TAtlasIdeDebugStepFilterWindow.Hide;
begin
  TAtlasFrameDock.HideIfAny(FDock);
end;

procedure TAtlasIdeDebugStepFilterWindow.DockTo(ASide: TAtlasActivitySide);
begin
  TAtlasFrameDock.DockIfAny(FDock, ASide);
end;

procedure TAtlasIdeDebugStepFilterWindow.ApplyTheme;
begin
  TAtlasFrameDock.ThemeIfAny(FDock);
end;

procedure TAtlasIdeDebugStepFilterWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(FDock);
end;

end.
