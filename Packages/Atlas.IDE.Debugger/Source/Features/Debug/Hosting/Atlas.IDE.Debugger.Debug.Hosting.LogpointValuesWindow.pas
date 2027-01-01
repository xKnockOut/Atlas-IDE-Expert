/// <summary>Andockbares Fenster „Atlas: Logpunkt-Verlauf“ mit TAtlasDebugLogpointValuesFrame als Inhalt.</summary>
/// <remarks>
/// Andockbares Fenster „Atlas: Logpunkt-Verlauf“ (#2552) wie „Atlas: Speicher“
/// (#858): verankerbar über TAtlasFrameDock, Inhalt
/// TAtlasDebugLogpointValuesFrame, IDE-Thema (hell und dunkel), Atlas-Symbol im
/// Fenstertitel. OnFrame meldet einen neuen Frame, damit
/// TAtlasIdeLogpointValues ihn verdrahtet und füllt.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.LogpointValuesWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Debugger.Debug.Hosting.LogpointValuesFrame,
  Atlas.ToolsApi.Windows.FrameDock,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  TAtlasIdeLogpointValuesWindow = class
  private
    /// <summary>Die IDE hat den Frame des Fensters angelegt.</summary>
    procedure FrameCreated(AFrame: TCustomFrame);
  private
    FDebug: TAtlasDebugContext;
    // Verwaltet Form, Frame und Anmeldung bei der IDE (#879).
    FDock: TAtlasFrameDock;
    FOnFrame: TProc<TAtlasDebugLogpointValuesFrame>;
  public
    /// <summary>Noch ohne Fenster; ein neuer Frame bekommt ADebug.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    destructor Destroy; override;
    /// <summary>Ein neuer Frame ist entstanden; setzt TAtlasIdeLogpointValues.</summary>
    property OnFrame: TProc<TAtlasDebugLogpointValuesFrame> read FOnFrame write FOnFrame;
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    function Show: TAtlasDebugLogpointValuesFrame;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    function ExistingFrame: TAtlasDebugLogpointValuesFrame;
    /// <summary>Ist das Fenster zu sehen?</summary>
    function Visible: Boolean;
    /// <summary>Verbirgt das Fenster, falls es existiert.</summary>
    procedure Hide;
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
  Atlas.IDE.Debugger.Debug.Hosting.LogpointsTexts;

{ TAtlasIdeLogpointValuesWindow }

constructor TAtlasIdeLogpointValuesWindow.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

destructor TAtlasIdeLogpointValuesWindow.Destroy;
begin
  Release;
  inherited Destroy;
end;

procedure TAtlasIdeLogpointValuesWindow.FrameCreated(AFrame: TCustomFrame);
begin
  TAtlasDebugLogpointValuesFrame(AFrame).Debug := FDebug;
  if Assigned(OnFrame) then
  begin
    OnFrame(TAtlasDebugLogpointValuesFrame(AFrame));
  end;
end;

function Caption: string;
begin
  Result := TAtlasLogpointsStrings.Text(TAtlasLogpointsTextId.ValuesCaption);
end;

{ TAtlasIdeLogpointValuesWindow }

procedure TAtlasIdeLogpointValuesWindow.Prepare;
begin
  if FDock = nil then
  begin
    FDock := TAtlasFrameDock.Create('AtlasLogpointValues', Caption, TAtlasDebugLogpointValuesFrame, FrameCreated);
  end;
end;

function TAtlasIdeLogpointValuesWindow.Show: TAtlasDebugLogpointValuesFrame;
begin
  Prepare;
  FDock.Show;
  Result := ExistingFrame;
end;

function TAtlasIdeLogpointValuesWindow.ExistingFrame: TAtlasDebugLogpointValuesFrame;
begin
  Result := nil;
  if FDock <> nil then
  begin
    Result := TAtlasDebugLogpointValuesFrame(FDock.Frame);
  end;
end;

function TAtlasIdeLogpointValuesWindow.Visible: Boolean;
begin
  Result := TAtlasFrameDock.IsShown(FDock);
end;

procedure TAtlasIdeLogpointValuesWindow.Hide;
begin
  TAtlasFrameDock.HideIfAny(FDock);
end;

procedure TAtlasIdeLogpointValuesWindow.ApplyTheme;
begin
  TAtlasFrameDock.ThemeIfAny(FDock);
end;

procedure TAtlasIdeLogpointValuesWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(FDock);
end;

end.
