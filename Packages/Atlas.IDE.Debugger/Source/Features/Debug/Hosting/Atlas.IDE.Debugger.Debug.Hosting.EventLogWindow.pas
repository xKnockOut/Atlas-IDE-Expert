/// <summary>Andockbares Seitenfenster „Ereignisprotokoll“ mit TAtlasDebugEventLogFrame als Inhalt.</summary>
/// <remarks>
/// Andockbares Seitenfenster „Ereignisprotokoll“ (#580): verankerbar wie der
/// Exception-Verlauf über TAtlasIdeDockWindow, Inhalt
/// TAtlasDebugEventLogFrame, IDE-Thema, Atlas-Symbol im Fenstertitel. OnFrame
/// meldet einen neuen Frame, damit TAtlasIdeDebugEventLog ihn verdrahtet und
/// füllt.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.EventLogWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Debugger.Debug.Hosting.EventLogFrame,
  Atlas.Plugin.ActivityBar.Contract;

type
  TAtlasIdeDebugEventLogWindow = class
  public class var
    /// <summary>Ein neuer Frame ist entstanden; setzt TAtlasIdeDebugEventLog.</summary>
    OnFrame: TProc<TAtlasDebugEventLogFrame>;
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Show: TAtlasDebugEventLogFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasDebugEventLogFrame; static;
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
  Atlas.IDE.Debugger.Debug.Hosting.EventLogTexts,
  Atlas.ToolsApi.Windows.FrameDock;

var
  // Verwaltet Form, Frame und Anmeldung bei der IDE (#879).
  Dock: TAtlasFrameDock;

procedure FrameCreated(AFrame: TCustomFrame);
begin
  if Assigned(TAtlasIdeDebugEventLogWindow.OnFrame) then
  begin
    TAtlasIdeDebugEventLogWindow.OnFrame(TAtlasDebugEventLogFrame(AFrame));
  end;
end;

function Caption: string;
begin
  Result := TAtlasEventLogStrings.Text(TAtlasEventLogTextId.DebugEventLogCaption);
end;

{ TAtlasIdeDebugEventLogWindow }

class procedure TAtlasIdeDebugEventLogWindow.Prepare;
begin
  if Dock = nil then
  begin
    Dock := TAtlasFrameDock.Create('AtlasDebugEventLog', Caption, TAtlasDebugEventLogFrame, FrameCreated);
  end;
end;

class function TAtlasIdeDebugEventLogWindow.Show: TAtlasDebugEventLogFrame;
begin
  Prepare;
  Dock.Show;
  Result := ExistingFrame;
end;

class function TAtlasIdeDebugEventLogWindow.ExistingFrame: TAtlasDebugEventLogFrame;
begin
  Result := nil;
  if Dock <> nil then
  begin
    Result := TAtlasDebugEventLogFrame(Dock.Frame);
  end;
end;

class function TAtlasIdeDebugEventLogWindow.Visible: Boolean;
begin
  Result := (Dock <> nil) and Dock.Visible;
end;

class procedure TAtlasIdeDebugEventLogWindow.Hide;
begin
  if Dock <> nil then
  begin
    Dock.Hide;
  end;
end;

class procedure TAtlasIdeDebugEventLogWindow.DockTo(ASide: TAtlasActivitySide);
begin
  if Dock <> nil then
  begin
    Dock.DockTo(ASide);
  end;
end;

class procedure TAtlasIdeDebugEventLogWindow.ApplyTheme;
begin
  if Dock <> nil then
  begin
    Dock.ApplyTheme;
  end;
end;

class procedure TAtlasIdeDebugEventLogWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Dock);
end;

end.
