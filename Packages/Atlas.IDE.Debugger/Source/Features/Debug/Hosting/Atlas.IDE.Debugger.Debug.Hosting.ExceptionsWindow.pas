/// <summary>Andockbares Seitenfenster „Exception-Verlauf“ mit TAtlasDebugExceptionsFrame als Inhalt.</summary>
/// <remarks>
/// Andockbares Seitenfenster „Exception-Verlauf“ (#517): verankerbar wie die
/// Lesezeichen (#622) über INTAServices.CreateDockableForm, Inhalt
/// TAtlasDebugExceptionsFrame, IDE-Thema, Atlas-Symbol (#751) im Fenstertitel.
/// OnFrame meldet einen neuen Frame, damit TAtlasIdeDebugExceptions ihn
/// verdrahtet und füllt.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ExceptionsWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionsFrame,
  Atlas.Plugin.ActivityBar.Contract,
  Atlas.ToolsApi.Windows.FrameDock,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  TAtlasIdeDebugExceptionsWindow = class
  private
    /// <summary>Die IDE hat den Frame des Fensters angelegt.</summary>
    procedure FrameCreated(AFrame: TCustomFrame);
  private
    FDebug: TAtlasDebugContext;
    // Verwaltet Form, Frame und Anmeldung bei der IDE (#879).
    FDock: TAtlasFrameDock;
    FOnFrame: TProc<TAtlasDebugExceptionsFrame>;
  public
    /// <summary>Noch ohne Fenster; ein neuer Frame bekommt ADebug.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    destructor Destroy; override;
    /// <summary>Ein neuer Frame ist entstanden; setzt TAtlasIdeDebugExceptions.</summary>
    property OnFrame: TProc<TAtlasDebugExceptionsFrame> read FOnFrame write FOnFrame;
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    function Show: TAtlasDebugExceptionsFrame;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    function ExistingFrame: TAtlasDebugExceptionsFrame;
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
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionsTexts;

{ TAtlasIdeDebugExceptionsWindow }

constructor TAtlasIdeDebugExceptionsWindow.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

destructor TAtlasIdeDebugExceptionsWindow.Destroy;
begin
  Release;
  inherited Destroy;
end;

procedure TAtlasIdeDebugExceptionsWindow.FrameCreated(AFrame: TCustomFrame);
begin
  TAtlasDebugExceptionsFrame(AFrame).Debug := FDebug;
  if Assigned(OnFrame) then
  begin
    OnFrame(TAtlasDebugExceptionsFrame(AFrame));
  end;
end;

function Caption: string;
begin
  Result := TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsCaption);
end;

{ TAtlasIdeDebugExceptionsWindow }

procedure TAtlasIdeDebugExceptionsWindow.Prepare;
begin
  if FDock = nil then
  begin
    FDock := TAtlasFrameDock.Create('AtlasDebugExceptions', Caption, TAtlasDebugExceptionsFrame, FrameCreated);
  end;
end;

function TAtlasIdeDebugExceptionsWindow.Show: TAtlasDebugExceptionsFrame;
begin
  Prepare;
  FDock.Show;
  Result := ExistingFrame;
end;

function TAtlasIdeDebugExceptionsWindow.ExistingFrame: TAtlasDebugExceptionsFrame;
begin
  Result := nil;
  if FDock <> nil then
  begin
    Result := TAtlasDebugExceptionsFrame(FDock.Frame);
  end;
end;

function TAtlasIdeDebugExceptionsWindow.Visible: Boolean;
begin
  Result := TAtlasFrameDock.IsShown(FDock);
end;

procedure TAtlasIdeDebugExceptionsWindow.Hide;
begin
  TAtlasFrameDock.HideIfAny(FDock);
end;

procedure TAtlasIdeDebugExceptionsWindow.DockTo(ASide: TAtlasActivitySide);
begin
  TAtlasFrameDock.DockIfAny(FDock, ASide);
end;

procedure TAtlasIdeDebugExceptionsWindow.ApplyTheme;
begin
  TAtlasFrameDock.ThemeIfAny(FDock);
end;

procedure TAtlasIdeDebugExceptionsWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(FDock);
end;

end.
