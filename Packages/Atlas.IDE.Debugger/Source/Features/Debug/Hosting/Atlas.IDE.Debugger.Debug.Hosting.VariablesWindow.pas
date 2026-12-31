/// <summary>Andockbares Fenster „Variablen“ (#853) mit TAtlasDebugVariablesFrame als Inhalt.</summary>
/// <remarks>
/// Andockbares Fenster „Variablen“ (#853): verankerbar wie „Auswerten“ (#784)
/// über TAtlasFrameDock, Inhalt
/// TAtlasDebugVariablesFrame, IDE-Thema, Atlas-Symbol im Fenstertitel.
/// OnFrame meldet einen neuen Frame, damit TAtlasIdeDebugVariables ihn
/// verdrahtet und füllt.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.VariablesWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Debugger.Debug.Hosting.VariablesFrame,
  Atlas.Plugin.ActivityBar.Contract;

type
  TAtlasIdeDebugVariablesWindow = class
  public class var
    /// <summary>Ein neuer Frame ist entstanden; setzt TAtlasIdeDebugVariables.</summary>
    OnFrame: TProc<TAtlasDebugVariablesFrame>;
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Show: TAtlasDebugVariablesFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasDebugVariablesFrame; static;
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
  Atlas.IDE.Debugger.Debug.Hosting.VariablesTexts,
  Atlas.ToolsApi.Windows.FrameDock;

var
  // Verwaltet Form, Frame und Anmeldung bei der IDE (#879).
  Dock: TAtlasFrameDock;

procedure FrameCreated(AFrame: TCustomFrame);
begin
  if Assigned(TAtlasIdeDebugVariablesWindow.OnFrame) then
  begin
    TAtlasIdeDebugVariablesWindow.OnFrame(TAtlasDebugVariablesFrame(AFrame));
  end;
end;

function Caption: string;
begin
  Result := TAtlasVariablesStrings.Text(TAtlasVariablesTextId.VariablesCaption);
end;

{ TAtlasIdeDebugVariablesWindow }

class procedure TAtlasIdeDebugVariablesWindow.Prepare;
begin
  if Dock = nil then
  begin
    Dock := TAtlasFrameDock.Create('AtlasVariables', Caption, TAtlasDebugVariablesFrame, FrameCreated);
  end;
end;

class function TAtlasIdeDebugVariablesWindow.Show: TAtlasDebugVariablesFrame;
begin
  Prepare;
  Dock.Show;
  Result := ExistingFrame;
end;

class function TAtlasIdeDebugVariablesWindow.ExistingFrame: TAtlasDebugVariablesFrame;
begin
  Result := nil;
  if Dock <> nil then
  begin
    Result := TAtlasDebugVariablesFrame(Dock.Frame);
  end;
end;

class function TAtlasIdeDebugVariablesWindow.Visible: Boolean;
begin
  Result := (Dock <> nil) and Dock.Visible;
end;

class procedure TAtlasIdeDebugVariablesWindow.Hide;
begin
  if Dock <> nil then
  begin
    Dock.Hide;
  end;
end;

class procedure TAtlasIdeDebugVariablesWindow.DockTo(ASide: TAtlasActivitySide);
begin
  if Dock <> nil then
  begin
    Dock.DockTo(ASide);
  end;
end;

class procedure TAtlasIdeDebugVariablesWindow.ApplyTheme;
begin
  if Dock <> nil then
  begin
    Dock.ApplyTheme;
  end;
end;

class procedure TAtlasIdeDebugVariablesWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Dock);
end;

end.
