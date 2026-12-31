/// <summary>Zugang des Bau-Zwillings zur Versionsverwaltung: Arbeitskopien und Prozessläufer.</summary>
/// <remarks>
/// Bau-Zwilling (#2303): öffnet die Arbeitskopie (git oder svn, selbst erkannt) für die Kopie des Arbeitsstands und für
/// die Auslöser und erzeugt den Prozessläufer der Testprogramme. Atlas.IDE.Build.Shell.Twin reicht die Funktionen an
/// die Teile des Bau-Zwillings. Aus jedem Thread aufrufbar; ohne eigenen Zustand.</remarks>
unit Atlas.IDE.Build.Shell.TwinCopies;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract;

type
  /// <summary>Erzeugt Arbeitskopien und Prozessläufer für den Bau-Zwilling.</summary>
  TAtlasBuildShellTwinCopies = class
  public
    /// <summary>Arbeitskopie des Ordners AFolder; ihre Aufrufe von git bzw. svn enden mit ACancelled.</summary>
    class function OpenCancellable(const AFolder: string; const ACancelled: TFunc<Boolean>): IAtlasVersionControl;
      static;
    /// <summary>Arbeitskopie des Projektordners AFolder; ihre Aufrufe enden mit dem Bau-Zwilling.</summary>
    class function OpenWorkingCopy(AFolder: string): IAtlasVersionControl; static;
    /// <summary>Prozessläufer, dessen Prozesse mit ACancelled enden.</summary>
    class function NewRunner(const ACancelled: TFunc<Boolean>): IAtlasVcsRunner; static;
  end;

implementation

uses
  Atlas.VersionControl.Repository.Composition,
  Atlas.VersionControl.Repository.Providers.ProcessRunner;

{ TAtlasBuildShellTwinCopies }

class function TAtlasBuildShellTwinCopies.OpenCancellable(const AFolder: string;
  const ACancelled: TFunc<Boolean>): IAtlasVersionControl;
begin
  Result := TAtlasVersionControl.Open(AFolder, TAtlasVcsProvider.Auto, NewRunner(ACancelled));
end;

class function TAtlasBuildShellTwinCopies.OpenWorkingCopy(AFolder: string): IAtlasVersionControl;
begin
  Result := TAtlasVersionControl.Open(AFolder, TAtlasVcsProvider.Auto, TAtlasVcsProcessRunner.Create);
end;

class function TAtlasBuildShellTwinCopies.NewRunner(const ACancelled: TFunc<Boolean>): IAtlasVcsRunner;
begin
  Result := TAtlasVcsProcessRunner.Create(False, ACancelled);
end;

end.
