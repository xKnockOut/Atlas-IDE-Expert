/// <summary>Andockbares Seitenfenster „Atlas-Aufrufstapel“ mit TAtlasDebugCallStackFrame als Inhalt.</summary>
/// <remarks>
/// Andockbares Seitenfenster „Atlas-Aufrufstapel“ (#843): verankerbar wie die
/// Lesezeichen (#622) über INTAServices.CreateDockableForm, Inhalt
/// TAtlasDebugCallStackFrame, IDE-Thema, Atlas-Symbol (#751) im Fenstertitel.
/// OnFrame meldet einen neuen Frame, damit TAtlasIdeDebugCallStack ihn
/// verdrahtet und füllt.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.CallStackWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Debugger.Debug.Hosting.CallStackFrame,
  Atlas.Plugin.ActivityBar.Contract;

type
  TAtlasIdeDebugCallStackWindow = class
  public class var
    /// <summary>Ein neuer Frame ist entstanden; setzt TAtlasIdeDebugCallStack.</summary>
    OnFrame: TProc<TAtlasDebugCallStackFrame>;
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Show: TAtlasDebugCallStackFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasDebugCallStackFrame; static;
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
  Atlas.IDE.Debugger.Debug.Hosting.CallStackTexts,
  Atlas.ToolsApi.Windows.FrameDock;

var
  // Verwaltet Form, Frame und Anmeldung bei der IDE (#879).
  Dock: TAtlasFrameDock;

procedure FrameCreated(AFrame: TCustomFrame);
begin
  if Assigned(TAtlasIdeDebugCallStackWindow.OnFrame) then
  begin
    TAtlasIdeDebugCallStackWindow.OnFrame(TAtlasDebugCallStackFrame(AFrame));
  end;
end;

function Caption: string;
begin
  Result := TAtlasCallStackStrings.Text(TAtlasCallStackTextId.CallStackCaption);
end;

{ TAtlasIdeDebugCallStackWindow }

class procedure TAtlasIdeDebugCallStackWindow.Prepare;
begin
  if Dock = nil then
  begin
    Dock := TAtlasFrameDock.Create('AtlasDebugCallStack', Caption, TAtlasDebugCallStackFrame, FrameCreated);
  end;
end;

class function TAtlasIdeDebugCallStackWindow.Show: TAtlasDebugCallStackFrame;
begin
  Prepare;
  Dock.Show;
  Result := ExistingFrame;
end;

class function TAtlasIdeDebugCallStackWindow.ExistingFrame: TAtlasDebugCallStackFrame;
begin
  Result := nil;
  if Dock <> nil then
  begin
    Result := TAtlasDebugCallStackFrame(Dock.Frame);
  end;
end;

class function TAtlasIdeDebugCallStackWindow.Visible: Boolean;
begin
  Result := (Dock <> nil) and Dock.Visible;
end;

class procedure TAtlasIdeDebugCallStackWindow.Hide;
begin
  if Dock <> nil then
  begin
    Dock.Hide;
  end;
end;

class procedure TAtlasIdeDebugCallStackWindow.DockTo(ASide: TAtlasActivitySide);
begin
  if Dock <> nil then
  begin
    Dock.DockTo(ASide);
  end;
end;

class procedure TAtlasIdeDebugCallStackWindow.ApplyTheme;
begin
  if Dock <> nil then
  begin
    Dock.ApplyTheme;
  end;
end;

class procedure TAtlasIdeDebugCallStackWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Dock);
end;

end.
