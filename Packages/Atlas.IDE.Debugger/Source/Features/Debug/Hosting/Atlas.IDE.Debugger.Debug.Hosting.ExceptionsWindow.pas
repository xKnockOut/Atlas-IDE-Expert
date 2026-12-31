/// <summary>Andockbares Seitenfenster „Exception-Verlauf“ mit TAtlasDebugExceptionsFrame als Inhalt.</summary>
/// <remarks>
/// Andockbares Seitenfenster „Exception-Verlauf“ (#517): verankerbar wie die
/// Lesezeichen (#622) über INTAServices.CreateDockableForm, Inhalt
/// TAtlasDebugExceptionsFrame, IDE-Thema, Atlas-Symbol (#751) im Fenstertitel.
/// OnFrame meldet einen neuen Frame, damit TAtlasIdeDebugExceptions ihn
/// verdrahtet und füllt.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ExceptionsWindow;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionsFrame,
  Atlas.Plugin.ActivityBar.Contract;

type
  TAtlasIdeDebugExceptionsWindow = class
  public class var
    /// <summary>Ein neuer Frame ist entstanden; setzt TAtlasIdeDebugExceptions.</summary>
    OnFrame: TProc<TAtlasDebugExceptionsFrame>;
  public
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    class function Show: TAtlasDebugExceptionsFrame; static;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    class function ExistingFrame: TAtlasDebugExceptionsFrame; static;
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
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionsTexts,
  Atlas.ToolsApi.Windows.FrameDock;

var
  // Verwaltet Form, Frame und Anmeldung bei der IDE (#879).
  Dock: TAtlasFrameDock;

procedure FrameCreated(AFrame: TCustomFrame);
begin
  if Assigned(TAtlasIdeDebugExceptionsWindow.OnFrame) then
  begin
    TAtlasIdeDebugExceptionsWindow.OnFrame(TAtlasDebugExceptionsFrame(AFrame));
  end;
end;

function Caption: string;
begin
  Result := TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsCaption);
end;

{ TAtlasIdeDebugExceptionsWindow }

class procedure TAtlasIdeDebugExceptionsWindow.Prepare;
begin
  if Dock = nil then
  begin
    Dock := TAtlasFrameDock.Create('AtlasDebugExceptions', Caption, TAtlasDebugExceptionsFrame, FrameCreated);
  end;
end;

class function TAtlasIdeDebugExceptionsWindow.Show: TAtlasDebugExceptionsFrame;
begin
  Prepare;
  Dock.Show;
  Result := ExistingFrame;
end;

class function TAtlasIdeDebugExceptionsWindow.ExistingFrame: TAtlasDebugExceptionsFrame;
begin
  Result := nil;
  if Dock <> nil then
  begin
    Result := TAtlasDebugExceptionsFrame(Dock.Frame);
  end;
end;

class function TAtlasIdeDebugExceptionsWindow.Visible: Boolean;
begin
  Result := (Dock <> nil) and Dock.Visible;
end;

class procedure TAtlasIdeDebugExceptionsWindow.Hide;
begin
  if Dock <> nil then
  begin
    Dock.Hide;
  end;
end;

class procedure TAtlasIdeDebugExceptionsWindow.DockTo(ASide: TAtlasActivitySide);
begin
  if Dock <> nil then
  begin
    Dock.DockTo(ASide);
  end;
end;

class procedure TAtlasIdeDebugExceptionsWindow.ApplyTheme;
begin
  if Dock <> nil then
  begin
    Dock.ApplyTheme;
  end;
end;

class procedure TAtlasIdeDebugExceptionsWindow.Release;
begin
  OnFrame := nil;
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(Dock);
end;

end.
