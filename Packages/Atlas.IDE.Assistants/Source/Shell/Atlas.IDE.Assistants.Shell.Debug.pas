/// <summary>Teil „AssistantDebug“ des Moduls KI-Assistenten: Eingang der MCP-Werkzeuge debug_* und die Leiste im
/// Editor.</summary>
/// <remarks>
/// Teil „AssistantDebug“ des Moduls KI-Assistenten (#1874), aus Atlas.IDE.Assistants.Shell.Composition gelöst: Eingang
/// der MCP-Werkzeuge debug_* und die Leiste „KI-Assistent debuggt“ im Editor (debug.mcp.banner). Ausgeführt wird
/// über IAtlasDebugControl des Moduls Debugger, das der Eingang bei jedem Auftrag neu in der Registry sucht
/// (Regel 2); Rechte aus debug.mcp.sideEffects, .modify, .attach. Die Leiste liest Stand und Klicks über
/// IAtlasDebugBarSource, die der Eingang mitliefert (IAtlasAccessParts.NewDebug); ihn treibt ein
/// TAtlasAssistantsTick.</remarks>
unit Atlas.IDE.Assistants.Shell.Debug;

interface

uses
  Atlas.IDE.Assistants.Access.Contract.Parts;

/// <summary>Eingang und Leiste anlegen; AParts: Teile des Features mit der Pause für
/// KI-Assistenten (#1906), die auch für Debug-Aufträge gilt.</summary>
procedure StartDebug(const AParts: IAtlasAccessParts);
/// <summary>Zuerst die Leiste, dann den Eingang freigeben.</summary>
procedure StopDebug;
/// <summary>Läuft der Debug-Eingang?</summary>
function DebugStarted: Boolean;
/// <summary>Leiste neu zeichnen (Auftrag geändert, debug.mcp.banner).</summary>
procedure DebugChanged;
/// <summary>Pause für KI-Assistenten (#1906) an den Eingang, solange er läuft.</summary>
procedure SetDebugPaused(APaused: Boolean);
/// <summary>Thema an die Leiste „KI-Assistent debuggt“, solange der Teil läuft.</summary>
procedure DebugThemeChanged;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Foundation.DebugControl,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Assistants.Access.Contract.DebugBar,
  Atlas.IDE.Assistants.Access.Hosting.DebugBar,
  Atlas.IDE.Assistants.Shell.Settings,
  Atlas.IDE.Assistants.Shell.Ticks;

var
  GDebugInbox: IAtlasAccessDebug;
  GDebugBar: TAtlasIdeAssistantDebugBar;
  GDebugTick: TAtlasAssistantsTick;

/// <summary>Debugger des Moduls Debugger; nil, solange es fehlt oder nicht läuft.</summary>
function DebugControl: IAtlasDebugControl;
var
  mItem: IInterface;
begin
  Result := nil;
  for mItem in TAtlasModuleContributions.Active(AtlasModuleRegistry, IAtlasDebugControl) do
  begin
    if Supports(mItem, IAtlasDebugControl, Result) then
    begin
      Exit;
    end;
  end;
end;

/// <summary>Rechte des Assistenten aus den Einstellungen, bei jedem Auftrag neu gelesen.</summary>
function DebugRights: TAtlasDebugRights;
begin
  Result := TAtlasDebugRights.Make(TAtlasAssistantsShellSettings.Current.DebugMcpSideEffects,
    TAtlasAssistantsShellSettings.Current.DebugMcpModify, TAtlasAssistantsShellSettings.Current.DebugMcpAttach);
end;

procedure DebugChanged;
begin
  if GDebugBar <> nil then
  begin
    GDebugBar.Refresh;
  end;
end;

function DebugBanner: Boolean;
begin
  Result := TAtlasAssistantsShellSettings.Current.DebugMcpBanner;
end;

procedure StartDebug(const AParts: IAtlasAccessParts);
var
  mSource: IAtlasDebugBarSource;
begin
  GDebugInbox := AParts.NewDebug(DebugControl, DebugRights, DebugChanged, TAtlasIdeHost.Warnings(), mSource);
  GDebugBar := TAtlasIdeAssistantDebugBar.Create(mSource, DebugBanner);
  GDebugTick := TAtlasAssistantsTick.Create(GDebugInbox.TickMs,
    procedure
    begin
      GDebugInbox.Tick;
    end);
  // Die Pause für KI-Assistenten (#1906) gilt auch für Debug-Aufträge.
  if AParts.Paused then
  begin
    GDebugInbox.SetPaused(True);
  end;
end;

procedure StopDebug;
begin
  FreeAndNil(GDebugTick);
  // Zuerst die Leiste: Ihre Quelle hält den Eingang, und der meldet beim Abbau noch eine Änderung.
  FreeAndNil(GDebugBar);
  GDebugInbox := nil;
end;

function DebugStarted: Boolean;
begin
  Result := GDebugInbox <> nil;
end;

procedure SetDebugPaused(APaused: Boolean);
begin
  if GDebugInbox <> nil then
  begin
    GDebugInbox.SetPaused(APaused);
  end;
end;

procedure DebugThemeChanged;
begin
  if GDebugBar <> nil then
  begin
    GDebugBar.ApplyTheme;
  end;
end;

end.
