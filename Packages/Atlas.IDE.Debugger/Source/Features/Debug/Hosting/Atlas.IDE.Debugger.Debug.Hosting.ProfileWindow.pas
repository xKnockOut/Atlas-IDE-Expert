/// <summary>Andockbares Fenster „Atlas: Profil“ (#2057) mit TAtlasDebugProfileFrame als Inhalt.</summary>
/// <remarks>
/// Andockbares Fenster „Atlas: Profil“ (#2057) wie „Schrittfilter“ (#850):
/// verankerbar über TAtlasFrameDock, Inhalt TAtlasDebugProfileFrame,
/// IDE-Thema (hell und dunkel), Atlas-Symbol im Fenstertitel. OnFrame meldet
/// einen neuen Frame, damit TAtlasIdeDebugProfiler ihn verdrahtet und
/// füllt.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ProfileWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Debugger.Debug.Hosting.ProfileFrame,
  Atlas.Plugin.ActivityBar.Contract,
  Atlas.ToolsApi.Windows.FrameDock;

type
  TAtlasIdeDebugProfileWindow = class
  private
    /// <summary>Die IDE hat den Frame des Fensters angelegt.</summary>
    procedure FrameCreated(AFrame: TCustomFrame);
  private
    // Verwaltet Form, Frame und Anmeldung bei der IDE (#879).
    FDock: TAtlasFrameDock;
    FOnFrame: TProc<TAtlasDebugProfileFrame>;
  public
    /// <summary>Ein neuer Frame ist entstanden; setzt TAtlasIdeDebugProfiler.</summary>
    property OnFrame: TProc<TAtlasDebugProfileFrame> read FOnFrame write FOnFrame;
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    function Show: TAtlasDebugProfileFrame;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    function ExistingFrame: TAtlasDebugProfileFrame;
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
  Atlas.IDE.Debugger.Debug.Hosting.ProfileTexts;

{ TAtlasIdeDebugProfileWindow }

procedure TAtlasIdeDebugProfileWindow.FrameCreated(AFrame: TCustomFrame);
begin
  if Assigned(OnFrame) then
  begin
    OnFrame(TAtlasDebugProfileFrame(AFrame));
  end;
end;

function Caption: string;
begin
  Result := TAtlasProfileStrings.Text(TAtlasProfileTextId.ProfileCaption);
end;

{ TAtlasIdeDebugProfileWindow }

procedure TAtlasIdeDebugProfileWindow.Prepare;
begin
  if FDock = nil then
  begin
    FDock := TAtlasFrameDock.Create('AtlasProfiler', Caption, TAtlasDebugProfileFrame, FrameCreated);
  end;
end;

function TAtlasIdeDebugProfileWindow.Show: TAtlasDebugProfileFrame;
begin
  Prepare;
  FDock.Show;
  Result := ExistingFrame;
end;

function TAtlasIdeDebugProfileWindow.ExistingFrame: TAtlasDebugProfileFrame;
begin
  Result := nil;
  if FDock <> nil then
  begin
    Result := TAtlasDebugProfileFrame(FDock.Frame);
  end;
end;

function TAtlasIdeDebugProfileWindow.Visible: Boolean;
begin
  Result := TAtlasFrameDock.IsShown(FDock);
end;

procedure TAtlasIdeDebugProfileWindow.Hide;
begin
  TAtlasFrameDock.HideIfAny(FDock);
end;

procedure TAtlasIdeDebugProfileWindow.DockTo(ASide: TAtlasActivitySide);
begin
  TAtlasFrameDock.DockIfAny(FDock, ASide);
end;

procedure TAtlasIdeDebugProfileWindow.ApplyTheme;
begin
  TAtlasFrameDock.ThemeIfAny(FDock);
end;

procedure TAtlasIdeDebugProfileWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(FDock);
end;

end.
