/// <summary>Gemeinsamer Gastgeber für andockbare Fenster des Debuggers.</summary>
/// <remarks>Verankerbar über TAtlasFrameDock, das erst Show oder Prepare anlegt: So setzt der Besitzer vorher OnFrame.
/// Inhalt ein Frame der übergebenen Klasse,
/// IDE-Thema, Atlas-Symbol (#751) im Fenstertitel. OnFrame meldet einen neuen Frame, damit die IDE-Schicht ihn
/// verdrahtet und füllt. Ein Objekt je Fenster; Freigeben meldet das Fenster bei der IDE ab. Für neue Fenster statt
/// einer weiteren Kopie der Fenster-Units.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.DockPanel;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.ToolsApi.Windows.FrameDock;

type
  TAtlasIdeDebugDockPanel = class
  private
    FDock: TAtlasFrameDock;
    FIdentifier: string;
    FFrameClass: TCustomFrameClass;
    FCaption: TFunc<string>;
    FOnFrame: TProc<TCustomFrame>;
    /// <summary>Legt das Fenster bei Bedarf an.</summary>
    procedure EnsureHost;
    /// <summary>Neuer Frame AFrame: meldet ihn an OnFrame.</summary>
    procedure FrameCreated(AFrame: TCustomFrame);
  public
    /// <summary>AIdentifier: Name des Fensters im Desktop der IDE; ACaption liefert den Titel in der Sprache der
    /// Oberfläche.</summary>
    constructor Create(const AIdentifier: string; AFrameClass: TCustomFrameClass; const ACaption: TFunc<string>);
    destructor Destroy; override;
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    function Show: TCustomFrame;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    function ExistingFrame: TCustomFrame;
    /// <summary>Angedockt in verstecktem Gastgeber zählt nicht als sichtbar.</summary>
    function Visible: Boolean;
    /// <summary>Verbirgt das Fenster, falls es existiert.</summary>
    procedure Hide;
    /// <summary>Wendet das IDE-Thema auf Frame und Symbol an.</summary>
    procedure ApplyTheme;
    /// <summary>Früh: bei der IDE anmelden, damit der Desktop das Fenster speichert und wiederherstellt (#879).
    /// </summary>
    procedure Prepare;
    /// <summary>Ein neuer Frame ist entstanden.</summary>
    property OnFrame: TProc<TCustomFrame> read FOnFrame write FOnFrame;
  end;

implementation

{ TAtlasIdeDebugDockPanel }

constructor TAtlasIdeDebugDockPanel.Create(const AIdentifier: string; AFrameClass: TCustomFrameClass;
  const ACaption: TFunc<string>);
begin
  inherited Create;
  FIdentifier := AIdentifier;
  FFrameClass := AFrameClass;
  FCaption := ACaption;
end;

destructor TAtlasIdeDebugDockPanel.Destroy;
begin
  FOnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(FDock);
  FCaption := nil;
  inherited Destroy;
end;

procedure TAtlasIdeDebugDockPanel.EnsureHost;
begin
  if FDock = nil then
  begin
    FDock := TAtlasFrameDock.Create(FIdentifier, FCaption, FFrameClass, FrameCreated);
  end;
end;

procedure TAtlasIdeDebugDockPanel.FrameCreated(AFrame: TCustomFrame);
begin
  if Assigned(FOnFrame) then
  begin
    FOnFrame(AFrame);
  end;
end;

function TAtlasIdeDebugDockPanel.Show: TCustomFrame;
begin
  // Lebt die Form noch (X versteckt nur), wird sie samt Gastgebern gezeigt; sonst neu angelegt.
  EnsureHost;
  Result := FDock.Show;
end;

function TAtlasIdeDebugDockPanel.ExistingFrame: TCustomFrame;
begin
  Result := nil;
  if FDock <> nil then
  begin
    Result := FDock.Frame;
  end;
end;

function TAtlasIdeDebugDockPanel.Visible: Boolean;
begin
  Result := (FDock <> nil) and FDock.Visible;
end;

procedure TAtlasIdeDebugDockPanel.Hide;
begin
  if FDock <> nil then
  begin
    FDock.Hide;
  end;
end;

procedure TAtlasIdeDebugDockPanel.ApplyTheme;
begin
  if FDock <> nil then
  begin
    FDock.ApplyTheme;
  end;
end;

procedure TAtlasIdeDebugDockPanel.Prepare;
begin
  EnsureHost;
end;

end.
