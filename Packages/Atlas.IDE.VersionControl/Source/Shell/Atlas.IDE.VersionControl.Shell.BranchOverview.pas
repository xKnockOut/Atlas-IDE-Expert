/// <summary>Fenster „Atlas-Branches“ (#2586) in der IDE starten und anhalten.</summary>
/// <remarks>
/// Teil der Komposition: hält die Branch-Übersicht, solange der Teil „Vcs“ läuft, und reicht Befehl, Einstellungen und
/// Thema an sie weiter. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shell.BranchOverview;

interface

uses
  Atlas.IDE.Base.Foundation.VersionControl;

type
  /// <summary>Startet und beendet die Branch-Übersicht.</summary>
  TAtlasVcsShellBranchOverview = class
  public
    /// <summary>Meldet das Fenster mit dem Dienst AVcs an, auch das aus dem Desktop der IDE.</summary>
    class procedure Start(const AVcs: IAtlasVcsService); static;
    /// <summary>Gibt das Fenster frei; danach erreicht es nichts mehr.</summary>
    class procedure Stop; static;
    /// <summary>Übernimmt geänderte Einstellungen.</summary>
    class procedure ApplySettings; static;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Zeigt das Fenster.</summary>
    class procedure ShowWindow; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.BranchOverview.Hosting.Flow,
  Atlas.IDE.VersionControl.Shell.FeatureServices;

var
  /// <summary>Fenster; nil, solange der Teil steht.</summary>
  GBranches: TAtlasIdeBranchOverview;

{ TAtlasVcsShellBranchOverview }

class procedure TAtlasVcsShellBranchOverview.Start(const AVcs: IAtlasVcsService);
begin
  GBranches := TAtlasIdeBranchOverview.Create(TAtlasVcsFeatureServices.BranchOverview(AVcs));
end;

class procedure TAtlasVcsShellBranchOverview.Stop;
begin
  FreeAndNil(GBranches);
end;

class procedure TAtlasVcsShellBranchOverview.ApplySettings;
begin
  if GBranches <> nil then
  begin
    GBranches.ApplySettings;
  end;
end;

class procedure TAtlasVcsShellBranchOverview.ThemeChanged;
begin
  if GBranches <> nil then
  begin
    GBranches.ThemeChanged;
  end;
end;

class procedure TAtlasVcsShellBranchOverview.ShowWindow;
begin
  if GBranches <> nil then
  begin
    GBranches.ShowWindow;
  end;
end;

end.
