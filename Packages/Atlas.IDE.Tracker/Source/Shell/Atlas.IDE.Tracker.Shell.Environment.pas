/// <summary>Umgebung des Moduls von der Anmeldung bis zum Ende des Abmeldens: Platte, Shell und Fenster.</summary>
/// <remarks>
/// Umgebung des Moduls (IAtlasTrackerEnvironment), Rolle Shell: Die Komposition setzt hier Dateizugriff und Shell des
/// Systems, Atlas.IDE.Tracker.Shell.Windows die Fenster. Die Dienste des Trackers lesen sie von überall.</remarks>
unit Atlas.IDE.Tracker.Shell.Environment;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Environment;

type
  TAtlasTrackerShellEnvironment = class
  strict private
    /// <summary>Umgebung zwischen Install und Uninstall; sonst nil.</summary>
    class var FEnvironment: IAtlasTrackerEnvironment;
  public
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
