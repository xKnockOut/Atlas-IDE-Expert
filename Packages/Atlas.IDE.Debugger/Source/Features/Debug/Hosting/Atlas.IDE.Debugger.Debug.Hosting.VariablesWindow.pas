/// <summary>Andockbares Fenster „Variablen“ (#853) mit TAtlasDebugVariablesFrame als Inhalt.</summary>
/// <remarks>
/// Andockbares Fenster „Variablen“ (#853): verankerbar wie „Auswerten“ (#784)
/// über TAtlasFrameDock, Inhalt
/// TAtlasDebugVariablesFrame, IDE-Thema, Atlas-Symbol im Fenstertitel.
/// OnFrame meldet einen neuen Frame, damit TAtlasIdeDebugVariables ihn
/// verdrahtet und füllt.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.VariablesWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Debugger.Debug.Hosting.VariablesFrame,
  Atlas.Plugin.ActivityBar.Contract,
  Atlas.ToolsApi.Windows.FrameDock,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  TAtlasIdeDebugVariablesWindow = class
  private
    /// <summary>Die IDE hat den Frame des Fensters angelegt.</summary>
    procedure FrameCreated(AFrame: TCustomFrame);
  private
    FDebug: TAtlasDebugContext;
    // Verwaltet Form, Frame und Anmeldung bei der IDE (#879).
    FDock: TAtlasFrameDock;
    FOnFrame: TProc<TAtlasDebugVariablesFrame>;
  public
    /// <summary>Noch ohne Fenster; ein neuer Frame bekommt ADebug.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    destructor Destroy; override;
    /// <summary>Ein neuer Frame ist entstanden; setzt TAtlasIdeDebugVariables.</summary>
    property OnFrame: TProc<TAtlasDebugVariablesFrame> read FOnFrame write FOnFrame;
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    function Show: TAtlasDebugVariablesFrame;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    function ExistingFrame: TAtlasDebugVariablesFrame;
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
  Atlas.IDE.Debugger.Debug.Hosting.VariablesTexts;

{ TAtlasIdeDebugVariablesWindow }

constructor TAtlasIdeDebugVariablesWindow.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

destructor TAtlasIdeDebugVariablesWindow.Destroy;
begin
  Release;
  inherited Destroy;
end;

procedure TAtlasIdeDebugVariablesWindow.FrameCreated(AFrame: TCustomFrame);
begin
  TAtlasDebugVariablesFrame(AFrame).Debug := FDebug;
  if Assigned(OnFrame) then
  begin
    OnFrame(TAtlasDebugVariablesFrame(AFrame));
  end;
end;

function Caption: string;
begin
  Result := TAtlasVariablesStrings.Text(TAtlasVariablesTextId.VariablesCaption);
end;

{ TAtlasIdeDebugVariablesWindow }

procedure TAtlasIdeDebugVariablesWindow.Prepare;
begin
  if FDock = nil then
  begin
    FDock := TAtlasFrameDock.Create('AtlasVariables', Caption, TAtlasDebugVariablesFrame, FrameCreated);
  end;
end;

function TAtlasIdeDebugVariablesWindow.Show: TAtlasDebugVariablesFrame;
begin
  Prepare;
  FDock.Show;
  Result := ExistingFrame;
end;

function TAtlasIdeDebugVariablesWindow.ExistingFrame: TAtlasDebugVariablesFrame;
begin
  Result := nil;
  if FDock <> nil then
  begin
    Result := TAtlasDebugVariablesFrame(FDock.Frame);
  end;
end;

function TAtlasIdeDebugVariablesWindow.Visible: Boolean;
begin
  Result := TAtlasFrameDock.IsShown(FDock);
end;

procedure TAtlasIdeDebugVariablesWindow.Hide;
begin
  TAtlasFrameDock.HideIfAny(FDock);
end;

procedure TAtlasIdeDebugVariablesWindow.DockTo(ASide: TAtlasActivitySide);
begin
  TAtlasFrameDock.DockIfAny(FDock, ASide);
end;

procedure TAtlasIdeDebugVariablesWindow.ApplyTheme;
begin
  TAtlasFrameDock.ThemeIfAny(FDock);
end;

procedure TAtlasIdeDebugVariablesWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(FDock);
end;

end.
