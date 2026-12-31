/// <summary>Andockbares Fenster „Atlas: Speicher“ mit TAtlasDebugMemoryFrame als Inhalt.</summary>
/// <remarks>
/// Andockbares Fenster „Atlas: Speicher“ (#858) wie „Schrittfilter“ (#850):
/// verankerbar über TAtlasFrameDock, Inhalt TAtlasDebugMemoryFrame,
/// IDE-Thema (hell und dunkel), Atlas-Symbol im Fenstertitel. OnFrame meldet
/// einen neuen Frame, damit TAtlasIdeDebugMemoryTimeline ihn verdrahtet und
/// füllt.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.MemoryWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Debugger.Debug.Hosting.MemoryFrame,
  Atlas.Plugin.ActivityBar.Contract;

type
  TAtlasIdeDebugMemoryWindow = class
  public class var
    /// <summary>Ein neuer Frame ist entstanden; setzt TAtlasIdeDebugMemoryTimeline.</summary>
    OnFrame: TProc<TAtlasDebugMemoryFrame>;
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Show: TAtlasDebugMemoryFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasDebugMemoryFrame; static;
    /// <summary>Ist das Fenster zu sehen?</summary>
    class function Visible: Boolean; static;
    /// <summary>Verbirgt das Fenster, falls es existiert.</summary>
    class procedure Hide; static;
    /// <summary>Fenster auf der Seite ASide einer Aktivitätsleiste andocken (#3055); nichts ohne Fenster.</summary>
    class procedure DockTo(ASide: TAtlasActivitySide); static;
    /// <summary>Wendet das IDE-Thema auf Frame und Symbol an.</summary>
    class procedure ApplyTheme; static;
    /// <summary>Früh (Register): bei der IDE anmelden, damit der Desktop das Fenster speichert und wiederherstellt
    /// (#879).</summary>
    class procedure Prepare; static;
    /// <summary>Vergisst OnFrame und gibt das Fenster frei.</summary>
    class procedure Release; static;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.MemoryTexts,
  Atlas.ToolsApi.Windows.FrameDock;

var
  // Verwaltet Form, Frame und Anmeldung bei der IDE (#879).
  Dock: TAtlasFrameDock;

procedure FrameCreated(AFrame: TCustomFrame);
begin
  if Assigned(TAtlasIdeDebugMemoryWindow.OnFrame) then
  begin
    TAtlasIdeDebugMemoryWindow.OnFrame(TAtlasDebugMemoryFrame(AFrame));
  end;
end;

function Caption: string;
begin
  Result := TAtlasMemoryStrings.Text(TAtlasMemoryTextId.MemoryCaption);
end;

{ TAtlasIdeDebugMemoryWindow }

class procedure TAtlasIdeDebugMemoryWindow.Prepare;
begin
  if Dock = nil then
  begin
    Dock := TAtlasFrameDock.Create('AtlasMemoryTimeline', Caption, TAtlasDebugMemoryFrame, FrameCreated);
  end;
end;

class function TAtlasIdeDebugMemoryWindow.Show: TAtlasDebugMemoryFrame;
begin
  Prepare;
  Dock.Show;
  Result := ExistingFrame;
end;

class function TAtlasIdeDebugMemoryWindow.ExistingFrame: TAtlasDebugMemoryFrame;
begin
  Result := nil;
  if Dock <> nil then
  begin
    Result := TAtlasDebugMemoryFrame(Dock.Frame);
  end;
end;

class function TAtlasIdeDebugMemoryWindow.Visible: Boolean;
begin
  Result := (Dock <> nil) and Dock.Visible;
end;

class procedure TAtlasIdeDebugMemoryWindow.Hide;
begin
  if Dock <> nil then
  begin
    Dock.Hide;
  end;
end;

class procedure TAtlasIdeDebugMemoryWindow.DockTo(ASide: TAtlasActivitySide);
begin
  if Dock <> nil then
  begin
    Dock.DockTo(ASide);
  end;
end;

class procedure TAtlasIdeDebugMemoryWindow.ApplyTheme;
begin
  if Dock <> nil then
  begin
    Dock.ApplyTheme;
  end;
end;

class procedure TAtlasIdeDebugMemoryWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Dock);
end;

end.
