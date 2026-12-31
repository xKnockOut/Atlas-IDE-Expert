/// <summary>Andockbares Seitenfenster „Atlas-Lecks“ mit TAtlasDebugLeaksFrame als Inhalt.</summary>
/// <remarks>
/// Andockbares Seitenfenster „Atlas-Lecks“ (#1875): verankerbar wie die
/// Lesezeichen (#622) über TAtlasIdeDockWindow, Inhalt TAtlasDebugLeaksFrame,
/// IDE-Thema, Atlas-Symbol (#751) im Fenstertitel. OnFrame meldet einen neuen
/// Frame, damit TAtlasIdeDebugLeaks ihn verdrahtet und füllt.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.LeaksWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Debugger.Debug.Hosting.LeaksFrame,
  Atlas.Plugin.ActivityBar.Contract;

type
  TAtlasIdeDebugLeaksWindow = class
  public class var
    /// <summary>Ein neuer Frame ist entstanden; setzt TAtlasIdeDebugLeaks.</summary>
    OnFrame: TProc<TAtlasDebugLeaksFrame>;
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Show: TAtlasDebugLeaksFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasDebugLeaksFrame; static;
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
  Atlas.IDE.Debugger.Debug.Hosting.LeaksTexts,
  Atlas.ToolsApi.Windows.FrameDock;

var
  // Verwaltet Form, Frame und Anmeldung bei der IDE (#879).
  Dock: TAtlasFrameDock;

procedure FrameCreated(AFrame: TCustomFrame);
begin
  if Assigned(TAtlasIdeDebugLeaksWindow.OnFrame) then
  begin
    TAtlasIdeDebugLeaksWindow.OnFrame(TAtlasDebugLeaksFrame(AFrame));
  end;
end;

function Caption: string;
begin
  Result := TAtlasLeaksStrings.Text(TAtlasLeaksTextId.LeaksCaption);
end;

{ TAtlasIdeDebugLeaksWindow }

class procedure TAtlasIdeDebugLeaksWindow.Prepare;
begin
  if Dock = nil then
  begin
    Dock := TAtlasFrameDock.Create('AtlasDebugLeaks', Caption, TAtlasDebugLeaksFrame, FrameCreated);
  end;
end;

class function TAtlasIdeDebugLeaksWindow.Show: TAtlasDebugLeaksFrame;
begin
  Prepare;
  Dock.Show;
  Result := ExistingFrame;
end;

class function TAtlasIdeDebugLeaksWindow.ExistingFrame: TAtlasDebugLeaksFrame;
begin
  Result := nil;
  if Dock <> nil then
  begin
    Result := TAtlasDebugLeaksFrame(Dock.Frame);
  end;
end;

class function TAtlasIdeDebugLeaksWindow.Visible: Boolean;
begin
  Result := (Dock <> nil) and Dock.Visible;
end;

class procedure TAtlasIdeDebugLeaksWindow.Hide;
begin
  if Dock <> nil then
  begin
    Dock.Hide;
  end;
end;

class procedure TAtlasIdeDebugLeaksWindow.DockTo(ASide: TAtlasActivitySide);
begin
  if Dock <> nil then
  begin
    Dock.DockTo(ASide);
  end;
end;

class procedure TAtlasIdeDebugLeaksWindow.ApplyTheme;
begin
  if Dock <> nil then
  begin
    Dock.ApplyTheme;
  end;
end;

class procedure TAtlasIdeDebugLeaksWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Dock);
end;

end.
