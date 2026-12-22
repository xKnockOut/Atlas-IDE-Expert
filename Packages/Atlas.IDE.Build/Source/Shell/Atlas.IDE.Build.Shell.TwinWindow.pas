/// <summary>Anzeige des Bau-Zwillings in der IDE: Fenster und Statusfeld aus dem Stand des Laufs.</summary>
/// <remarks>
/// Anzeige des Bau-Zwillings (#2303): merkt den letzten Stand des Laufs, zeigt ihn im Statusfeld der Atlas-Leiste (ein
/// Klick öffnet das Fenster) und im Fenster „Atlas-Bau-Zwilling“, sofern es offen ist, und verdrahtet dessen Befehle:
/// bauen und abbrechen über den Ablauf (Atlas.IDE.Build.Shell.Twin), Optionen und Sprünge über die IDE. Refresh führt
/// Alter und laufende Dauern nach. Nur im Hauptthread.</remarks>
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
  Atlas.IDE.Build.Twin.Hosting.Format,
  Atlas.IDE.Build.Twin.Hosting.Frame,
  Atlas.IDE.Build.Twin.Hosting.Window;

const
  /// <summary>Kennung des Statusfelds.</summary>
  cStatusId = 'atlas.buildTwin';

var
  /// <summary>Befehle des Ablaufs.</summary>
  GActions: TAtlasBuildShellTwinActions;
  /// <summary>Letzter Stand.</summary>
  GState: TAtlasTwinRunState;
  /// <summary>Gezeigter Text des Statusfelds; '' = kein Feld.</summary>
  GField: string;

/// <summary>Setzt das Statusfeld, wenn sich sein Text geändert hat; True, wenn das so war.</summary>
function UpdateField: Boolean;
var
  mText: string;
begin
  mText := TAtlasTwinFormat.Field(GState, Now);
  Result := mText <> GField;
  if not Result then
  begin
    Exit;
  end;
  GField := mText;
  if mText = '' then
  begin
    TAtlasIdeHost.SetStatusExtra(cStatusId, '');
    Exit;
  end;
  TAtlasIdeHost.SetStatusField(cStatusId, mText, TAtlasTwinFormat.FieldHint(GState, Now),
    procedure(APoint: TPoint)
    begin
      TAtlasBuildShellTwinWindow.Show;
    end);
end;

/// <summary>Zeigt den Stand im Fenster, sofern es eines gibt.</summary>
procedure UpdateFrame;
var
  mFrame: TAtlasTwinFrame;
begin
  mFrame := TAtlasIdeTwinWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    mFrame.ShowState(GState, Now);
  end;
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
  AFrame.ShowState(GState, Now);
end;

{ TAtlasBuildShellTwinWindow }

class procedure TAtlasBuildShellTwinWindow.Start(const AActions: TAtlasBuildShellTwinActions);
begin
  GActions := AActions;
  GState := Default(TAtlasTwinRunState);
  GState.Project := GActions.Project();
  TAtlasIdeTwinWindow.OnFrame := FrameMade;
  TAtlasIdeTwinWindow.Prepare;
end;

class procedure TAtlasBuildShellTwinWindow.Stop;
begin
  TAtlasIdeTwinWindow.Release;
  GActions := Default(TAtlasBuildShellTwinActions);
  GState := Default(TAtlasTwinRunState);
  GField := '';
  TAtlasIdeHost.SetStatusExtra(cStatusId, '');
end;

class procedure TAtlasBuildShellTwinWindow.Show;
begin
  TAtlasIdeTwinWindow.Show;
  UpdateFrame;
end;

class procedure TAtlasBuildShellTwinWindow.Update(const AState: TAtlasTwinRunState);
begin
  GState := AState;
  if GState.StartedAt = 0 then
  begin
    // Ein abgelehnter Start vor dem ersten Lauf kennt kein Projekt.
    GState.Project := GActions.Project();
  end;
  UpdateField;
  UpdateFrame;
end;

class procedure TAtlasBuildShellTwinWindow.Refresh;
var
  mProject: string;
  mChanged: Boolean;
begin
  if not Assigned(GActions.Project) then
  begin
    Exit;
  end;
  mChanged := GState.Phase <> TAtlasTwinPhase.Idle;
  if GState.StartedAt = 0 then
  begin
    mProject := GActions.Project();
    mChanged := mProject <> GState.Project;
    GState.Project := mProject;
  end;
  mChanged := UpdateField or mChanged;
  if mChanged then
  begin
    UpdateFrame;
  end;
end;

class procedure TAtlasBuildShellTwinWindow.ThemeChanged;
begin
  TAtlasIdeTwinWindow.ApplyTheme;
end;

end.
