/// <summary>Umgebung des Moduls von der Anmeldung bis zum Ende des Abmeldens: Platte, Shell und Fenster.</summary>
/// <remarks>
/// Umgebung des Moduls (IAtlasTrackerSetup), Rolle Shell: Die Komposition setzt hier Dateizugriff und Shell des
/// Systems, Atlas.IDE.Tracker.Shell.Windows die Fenster. Die übrigen Units der Shell
/// reichen Current an die Konstruktoren der Dienste.</remarks>
unit Atlas.IDE.Tracker.Shell.Environment;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Contract.Prompts;

type
  TAtlasTrackerShellEnvironment = class
  strict private
    /// <summary>Umgebung zwischen Install und Uninstall; sonst nil.</summary>
    class var FEnvironment: IAtlasTrackerSetup;
  public
    /// <summary>Umgebung für die Teile; nil vor Install und nach Uninstall.</summary>
    class function Current: IAtlasTrackerEnvironment; static;
    /// <summary>Rückfragen von Current, bei jedem Aufruf neu gefragt; nur nach Install.</summary>
    class function Prompts: TFunc<IAtlasTrackerPrompts>; static;
    /// <summary>Fenster „Atlas-Board“ von Current; nil ohne Umgebung oder Fenster.</summary>
    class function Board: IAtlasBoardWindow; static;
    /// <summary>Dateizugriff und Shell des Systems setzen; vor allen Teilen.</summary>
    class procedure Install; static;
    /// <summary>Zuletzt beim Abmelden: Danach erreicht nichts mehr Platte oder Shell im Namen des Moduls.</summary>
    class procedure Uninstall; static;
    /// <summary>Fenster und Dialoge setzen; Default(TAtlasTrackerWindows) löst sie. Ohne Install wirkungslos.</summary>
    class procedure UseWindows(const AWindows: TAtlasTrackerWindows); static;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Providers.Environment,
  Atlas.IDE.Tracker.Issues.Providers.LocalFiles,
  Atlas.IDE.Tracker.Issues.Providers.Shell;

{ TAtlasTrackerShellEnvironment }

class function TAtlasTrackerShellEnvironment.Current: IAtlasTrackerEnvironment;
begin
  Result := FEnvironment;
end;

class function TAtlasTrackerShellEnvironment.Prompts: TFunc<IAtlasTrackerPrompts>;
var
  mViews: IAtlasTrackerViews;
begin
  mViews := FEnvironment.Views;
  Result :=
    function: IAtlasTrackerPrompts
    begin
      Result := mViews.Prompts;
    end;
end;

class function TAtlasTrackerShellEnvironment.Board: IAtlasBoardWindow;
begin
  Result := nil;
  if FEnvironment <> nil then
  begin
    Result := FEnvironment.Views.Board;
  end;
end;

class procedure TAtlasTrackerShellEnvironment.Install;
begin
  FEnvironment := TAtlasTrackerEnvironment.Create;
  FEnvironment.Install(TAtlasTrackerLocalFiles.Create, TAtlasTrackerShellExecute.Create);
end;

class procedure TAtlasTrackerShellEnvironment.Uninstall;
begin
  if FEnvironment = nil then
  begin
    Exit;
  end;
  FEnvironment.Uninstall;
  FEnvironment := nil;
end;

class procedure TAtlasTrackerShellEnvironment.UseWindows(const AWindows: TAtlasTrackerWindows);
begin
  if FEnvironment <> nil then
  begin
    FEnvironment.UseWindows(AWindows);
  end;
end;

end.
