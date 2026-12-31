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
  Atlas.Plugin.ActivityBar.Contract;

type
  TAtlasIdeDebugProfileWindow = class
  public class var
    /// <summary>Ein neuer Frame ist entstanden; setzt TAtlasIdeDebugProfiler.</summary>
    OnFrame: TProc<TAtlasDebugProfileFrame>;
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Show: TAtlasDebugProfileFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasDebugProfileFrame; static;
    /// <summary>Fenster sichtbar?</summary>
    class function Visible: Boolean; static;
    /// <summary>Verbirgt das Fenster, falls vorhanden.</summary>
    class procedure Hide; static;
    /// <summary>Fenster auf der Seite ASide einer Aktivitätsleiste andocken (#3055); nichts ohne Fenster.</summary>
    class procedure DockTo(ASide: TAtlasActivitySide); static;
    /// <summary>Übernimmt das IDE-Thema in Inhalt und Symbol.</summary>
    class procedure ApplyTheme; static;
    /// <summary>Früh (Register): bei der IDE anmelden, damit der Desktop das Fenster speichert und wiederherstellt
    /// (#879).</summary>
    class procedure Prepare; static;
    /// <summary>Gibt das Fenster frei.</summary>
    class procedure Release; static;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.ProfileTexts,
  Atlas.ToolsApi.Windows.FrameDock;

var
  // Verwaltet Form, Frame und Anmeldung bei der IDE (#879).
  Dock: TAtlasFrameDock;

procedure FrameCreated(AFrame: TCustomFrame);
begin
  if Assigned(TAtlasIdeDebugProfileWindow.OnFrame) then
  begin
    TAtlasIdeDebugProfileWindow.OnFrame(TAtlasDebugProfileFrame(AFrame));
  end;
end;

function Caption: string;
begin
  Result := TAtlasProfileStrings.Text(TAtlasProfileTextId.ProfileCaption);
end;

{ TAtlasIdeDebugProfileWindow }

class procedure TAtlasIdeDebugProfileWindow.Prepare;
begin
  if Dock = nil then
  begin
    Dock := TAtlasFrameDock.Create('AtlasProfiler', Caption, TAtlasDebugProfileFrame, FrameCreated);
  end;
end;

class function TAtlasIdeDebugProfileWindow.Show: TAtlasDebugProfileFrame;
begin
  Prepare;
  Dock.Show;
  Result := ExistingFrame;
end;

class function TAtlasIdeDebugProfileWindow.ExistingFrame: TAtlasDebugProfileFrame;
begin
  Result := nil;
  if Dock <> nil then
  begin
    Result := TAtlasDebugProfileFrame(Dock.Frame);
  end;
end;

class function TAtlasIdeDebugProfileWindow.Visible: Boolean;
begin
  Result := (Dock <> nil) and Dock.Visible;
end;

class procedure TAtlasIdeDebugProfileWindow.Hide;
begin
  if Dock <> nil then
  begin
    Dock.Hide;
  end;
end;

class procedure TAtlasIdeDebugProfileWindow.DockTo(ASide: TAtlasActivitySide);
begin
  if Dock <> nil then
  begin
    Dock.DockTo(ASide);
  end;
end;

class procedure TAtlasIdeDebugProfileWindow.ApplyTheme;
begin
  if Dock <> nil then
  begin
    Dock.ApplyTheme;
  end;
end;

class procedure TAtlasIdeDebugProfileWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Dock);
end;

end.
