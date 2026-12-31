/// <summary>Verbindet die Anzeige des Bau-Zwillings mit Fenster und Statusfeld der IDE.</summary>
/// <remarks>
/// Anzeige des Bau-Zwillings (#2303): Den Stand führt Atlas.IDE.Build.Twin.Hosting.Display. Diese Unit reicht ihr das
/// Statusfeld der Atlas-Leiste (ein Klick öffnet das Fenster) und das Fenster „Atlas-Bau-Zwilling“ und verdrahtet
/// dessen Befehle: bauen und abbrechen über den Ablauf (Atlas.IDE.Build.Shell.Twin), Optionen und Sprünge über die
/// IDE. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.TwinWindow;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Twin.Contract;

type
  /// <summary>Was die Anzeige vom Ablauf braucht.</summary>
  TAtlasBuildShellTwinActions = record
    /// <summary>Startet einen Lauf.</summary>
    Build: TProc;
    /// <summary>Bricht den Lauf ab.</summary>
    Cancel: TProc;
    /// <summary>Gruppe oder Projekt, das ein Lauf jetzt bauen würde; '' ohne.</summary>
    Project: TFunc<string>;
  end;

  /// <summary>Fenster und Statusfeld des Bau-Zwillings.</summary>
  TAtlasBuildShellTwinWindow = class
  public
    /// <summary>Meldet das Fenster bei der IDE an; AActions führt seine Befehle aus.</summary>
    class procedure Start(const AActions: TAtlasBuildShellTwinActions); static;
    /// <summary>Fenster und Statusfeld weg, Stand und Befehle vergessen.</summary>
    class procedure Stop; static;
    /// <summary>Öffnet das Fenster mit dem letzten Stand.</summary>
    class procedure Show; static;
    /// <summary>Neuer Stand AState des Laufs.</summary>
    class procedure Update(const AState: TAtlasTwinRunState); static;
    /// <summary>Zeit ist vergangen: Alter, laufende Dauern und vor dem ersten Lauf das geöffnete Projekt.</summary>
    class procedure Refresh; static;
    /// <summary>Farben nach einem Themenwechsel neu setzen.</summary>
    class procedure ThemeChanged; static;
  end;

implementation

uses
  System.Math,
  System.Types,
  Atlas.Plugin.Build.Contract,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Build.Twin.Contract.Display,
  Atlas.IDE.Build.Twin.Hosting.Display,
  Atlas.IDE.Build.Twin.Hosting.Frame,
  Atlas.IDE.Build.Twin.Hosting.Window;

const
  /// <summary>Kennung des Statusfelds.</summary>
  cStatusId = 'atlas.buildTwin';

var
  /// <summary>Befehle des Ablaufs.</summary>
  GActions: TAtlasBuildShellTwinActions;
  /// <summary>Stand für Statusfeld und Fenster; nil, solange der Bau-Zwilling aus ist.</summary>
  GDisplay: TAtlasTwinDisplay;

/// <summary>Setzt das Statusfeld; AText '' nimmt es weg.</summary>
procedure ShowField(const AText, AHint: string);
begin
  if AText = '' then
  begin
    TAtlasIdeHost.SetStatusExtra(cStatusId, '');
    Exit;
  end;
  TAtlasIdeHost.SetStatusField(cStatusId, AText, AHint,
    procedure(APoint: TPoint)
    begin
      TAtlasBuildShellTwinWindow.Show;
    end);
end;

/// <summary>Zeigt den Stand im Fenster, sofern es eines gibt.</summary>
procedure ShowState(const AState: TAtlasTwinRunState; ANow: TDateTime);
var
  mFrame: TAtlasTwinFrame;
begin
  mFrame := TAtlasIdeTwinWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    mFrame.ShowState(AState, ANow);
  end;
end;

/// <summary>Was die Anzeige von der IDE braucht.</summary>
function DisplayServices: TAtlasTwinDisplayServices;
begin
  Result := Default(TAtlasTwinDisplayServices);
  Result.Project := GActions.Project;
  Result.ShowField := ShowField;
  Result.ShowState := ShowState;
end;

/// <summary>Springt in der eigenen IDE zur Stelle der Meldung AMessage.</summary>
procedure OpenPlace(const AMessage: TAtlasCompilerMessage);
begin
  TAtlasIdeNavigation.GoToLocation(AMessage.FileName, Max(0, AMessage.Line - 1), Max(0, AMessage.Column - 1));
end;

/// <summary>Verbindet einen neuen Frame mit den Befehlen und füllt ihn.</summary>
procedure FrameMade(AFrame: TAtlasTwinFrame);
begin
  AFrame.OnBuild := GActions.Build;
  AFrame.OnCancel := GActions.Cancel;
  AFrame.OnOptions := TAtlasIdeHost.OpenOptions;
  AFrame.OnOpen := OpenPlace;
  // Nicht über Present: Das Fenster kennt seinen neuen Frame noch nicht.
  if GDisplay <> nil then
  begin
    AFrame.ShowState(GDisplay.State, Now);
  end;
end;

{ TAtlasBuildShellTwinWindow }

class procedure TAtlasBuildShellTwinWindow.Start(const AActions: TAtlasBuildShellTwinActions);
begin
  GActions := AActions;
  GDisplay := TAtlasTwinDisplay.Create(DisplayServices);
  TAtlasIdeTwinWindow.OnFrame := FrameMade;
  TAtlasIdeTwinWindow.Prepare;
end;

class procedure TAtlasBuildShellTwinWindow.Stop;
begin
  TAtlasIdeTwinWindow.Release;
  FreeAndNil(GDisplay);
  GActions := Default(TAtlasBuildShellTwinActions);
  TAtlasIdeHost.SetStatusExtra(cStatusId, '');
end;

class procedure TAtlasBuildShellTwinWindow.Show;
begin
  TAtlasIdeTwinWindow.Show;
  if GDisplay <> nil then
  begin
    GDisplay.Present;
  end;
end;

class procedure TAtlasBuildShellTwinWindow.Update(const AState: TAtlasTwinRunState);
begin
  if GDisplay <> nil then
  begin
    GDisplay.Update(AState);
  end;
end;

class procedure TAtlasBuildShellTwinWindow.Refresh;
begin
  if GDisplay <> nil then
  begin
    GDisplay.Refresh;
  end;
end;

class procedure TAtlasBuildShellTwinWindow.ThemeChanged;
begin
  TAtlasIdeTwinWindow.ApplyTheme;
end;

end.
