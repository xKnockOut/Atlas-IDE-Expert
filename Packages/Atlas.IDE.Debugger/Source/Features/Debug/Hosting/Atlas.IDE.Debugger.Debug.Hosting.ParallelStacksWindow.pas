/// <summary>Andockbares Seitenfenster „Parallele Aufrufstapel“ (#837) mit TAtlasDebugParallelStacksFrame als
/// Inhalt.</summary>
/// <remarks>
/// Andockbares Seitenfenster „Parallele Aufrufstapel“ (#837): verankerbar wie die
/// Lesezeichen (#622) über INTAServices.CreateDockableForm, Inhalt
/// TAtlasDebugParallelStacksFrame, IDE-Thema, Atlas-Symbol (#751) im Fenstertitel.
/// OnFrame meldet einen neuen Frame, damit TAtlasIdeDebugParallelStacks ihn
/// verdrahtet und füllt.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ParallelStacksWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Debugger.Debug.Hosting.ParallelStacksFrame,
  Atlas.Plugin.ActivityBar.Contract;

type
  TAtlasIdeDebugParallelStacksWindow = class
  public class var
    /// <summary>Ein neuer Frame ist entstanden; setzt TAtlasIdeDebugParallelStacks.</summary>
    OnFrame: TProc<TAtlasDebugParallelStacksFrame>;
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Show: TAtlasDebugParallelStacksFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasDebugParallelStacksFrame; static;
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
  Atlas.IDE.Debugger.Debug.Hosting.ThreadsTexts,
  Atlas.ToolsApi.Windows.FrameDock;

var
  // Verwaltet Form, Frame und Anmeldung bei der IDE (#879).
  Dock: TAtlasFrameDock;

procedure FrameCreated(AFrame: TCustomFrame);
begin
  if Assigned(TAtlasIdeDebugParallelStacksWindow.OnFrame) then
  begin
    TAtlasIdeDebugParallelStacksWindow.OnFrame(TAtlasDebugParallelStacksFrame(AFrame));
  end;
end;

function Caption: string;
begin
  Result := TAtlasThreadsStrings.Text(TAtlasThreadsTextId.ParallelStacksCaption);
end;

{ TAtlasIdeDebugParallelStacksWindow }

class procedure TAtlasIdeDebugParallelStacksWindow.Prepare;
begin
  if Dock = nil then
  begin
    Dock := TAtlasFrameDock.Create('AtlasDebugParallelStacks', Caption, TAtlasDebugParallelStacksFrame, FrameCreated);
  end;
end;

class function TAtlasIdeDebugParallelStacksWindow.Show: TAtlasDebugParallelStacksFrame;
begin
  Prepare;
  Dock.Show;
  Result := ExistingFrame;
end;

class function TAtlasIdeDebugParallelStacksWindow.ExistingFrame: TAtlasDebugParallelStacksFrame;
begin
  Result := nil;
  if Dock <> nil then
  begin
    Result := TAtlasDebugParallelStacksFrame(Dock.Frame);
  end;
end;

class function TAtlasIdeDebugParallelStacksWindow.Visible: Boolean;
begin
  Result := (Dock <> nil) and Dock.Visible;
end;

class procedure TAtlasIdeDebugParallelStacksWindow.Hide;
begin
  if Dock <> nil then
  begin
    Dock.Hide;
  end;
end;

class procedure TAtlasIdeDebugParallelStacksWindow.DockTo(ASide: TAtlasActivitySide);
begin
  if Dock <> nil then
  begin
    Dock.DockTo(ASide);
  end;
end;

class procedure TAtlasIdeDebugParallelStacksWindow.ApplyTheme;
begin
  if Dock <> nil then
  begin
    Dock.ApplyTheme;
  end;
end;

class procedure TAtlasIdeDebugParallelStacksWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Dock);
end;

end.
