/// <summary>Umgebung des Trackers für Tests: eine für das ganze Testprogramm, leer zwischen den Tests.</summary>
unit Atlas.IDE.Tracker.Issues.Environment.TestSupport;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Contract.Files,
  Atlas.IDE.Tracker.Issues.Contract.Prompts;

type
  /// <summary>Setzt und löst die Umgebung, die Tests den Diensten geben. Wer sie setzt, löst sie im TearDown.</summary>
  TTrackerTestEnvironment = class
  strict private
    /// <summary>Entsteht beim ersten Zugriff.</summary>
    class var FSetup: IAtlasTrackerSetup;
    /// <summary>Umgebung zum Setzen.</summary>
    class function Setup: IAtlasTrackerSetup; static;
  public
    /// <summary>Umgebung für Konstruktoren.</summary>
    class function Current: IAtlasTrackerEnvironment; static;
    /// <summary>Dateizugriff daraus.</summary>
    class function Files: IAtlasTrackerFiles; static;
    /// <summary>Shell daraus.</summary>
    class function Shell: IAtlasTrackerShell; static;
    /// <summary>Fenster und Dienste daraus.</summary>
    class function Views: IAtlasTrackerViews; static;
    /// <summary>Fragt bei jedem Aufruf nach den Rückfragen daraus.</summary>
    class function Prompts: TFunc<IAtlasTrackerPrompts>; static;
    /// <summary>Dateizugriff und Shell setzen.</summary>
    class procedure Install(const AFiles: IAtlasTrackerFiles; const AShell: IAtlasTrackerShell); static;
    /// <summary>Dateizugriff und Shell lösen.</summary>
    class procedure Uninstall; static;
    /// <summary>Fenster setzen; der Vorgabewert löst sie.</summary>
    class procedure Use(const AWindows: TAtlasTrackerWindows); static;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Providers.Environment;

{ TTrackerTestEnvironment }

class function TTrackerTestEnvironment.Setup: IAtlasTrackerSetup;
begin
  if FSetup = nil then
  begin
    FSetup := TAtlasTrackerEnvironment.Create;
  end;
  Result := FSetup;
end;

class function TTrackerTestEnvironment.Current: IAtlasTrackerEnvironment;
begin
  Result := Setup;
end;

class function TTrackerTestEnvironment.Files: IAtlasTrackerFiles;
begin
  Result := Setup.Files;
end;

class function TTrackerTestEnvironment.Shell: IAtlasTrackerShell;
begin
  Result := Setup.Shell;
end;

class function TTrackerTestEnvironment.Views: IAtlasTrackerViews;
begin
  Result := Setup.Views;
end;

class function TTrackerTestEnvironment.Prompts: TFunc<IAtlasTrackerPrompts>;
begin
  Result :=
    function: IAtlasTrackerPrompts
    begin
      Result := Setup.Views.Prompts;
    end;
end;

class procedure TTrackerTestEnvironment.Install(const AFiles: IAtlasTrackerFiles; const AShell: IAtlasTrackerShell);
begin
  Setup.Install(AFiles, AShell);
end;

class procedure TTrackerTestEnvironment.Uninstall;
begin
  Setup.Uninstall;
end;

class procedure TTrackerTestEnvironment.Use(const AWindows: TAtlasTrackerWindows);
begin
  Setup.UseWindows(AWindows);
end;

initialization
  // Vor allen Tests: Sonst zählt der Leckmonitor die Umgebung dem Test an, der sie zuerst braucht.
  TTrackerTestEnvironment.Current;

end.
