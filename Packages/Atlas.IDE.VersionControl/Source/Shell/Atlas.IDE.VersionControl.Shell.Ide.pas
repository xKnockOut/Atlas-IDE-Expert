/// <summary>Zugänge zur IDE, die mehrere Features des Moduls brauchen: Projektgruppe, Hauptbranch, Stelle im
/// Editor, Zeilenvergleich.</summary>
/// <remarks>
/// Kleine Dienste der Shell für Vergleichsbasis und Beiseitelegen (#898), Strukturvergleich (#3954), Sitzungen je
/// Branch (#513) und lokalen Verlauf (#4005); die Features bekommen sie als Methodenreferenzen. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shell.Ide;

interface

uses
  Atlas.IDE.Base.Foundation.VersionControl;

type
  /// <summary>Gemeinsame Zugänge der Shell zur IDE.</summary>
  TAtlasVcsShellIde = class
  public
    /// <summary>Gespeicherte Projektgruppe des aktiven Projekts, sonst das Projekt; '' ohne.</summary>
    class function GroupKey: string; static;
    /// <summary>Hauptbranch des aktiven Projekts nach dem Dienst AVcs; '' ohne Angabe.</summary>
    class function MainBranch(const AVcs: IAtlasVcsService): string; static;
    /// <summary>Zeigt die Zeile ALine (ab 1) von AFileName im Editor; False, wenn es die Datei nicht gibt oder sie
    /// sich nicht öffnen lässt.</summary>
    class function ShowPlace(const AFileName: string; ALine: Integer): Boolean; static;
    /// <summary>Zeigt AOldText und ANewText als Zeilenvergleich unter ATitle.</summary>
    class procedure CompareText(const ATitle, AOldText, ANewText: string); static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Files.TextDiff,
  Atlas.Vcl.Forms.DiffView,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Files.Service;

{ TAtlasVcsShellIde }

class function TAtlasVcsShellIde.GroupKey: string;
var
  mProject: string;
begin
  mProject := TAtlasIdeFiles.ActiveProjectFile;
  Result := TAtlasIdeFiles.GroupOfProject(mProject);
  if Result = '' then
  begin
    Result := mProject;
  end;
end;

class function TAtlasVcsShellIde.MainBranch(const AVcs: IAtlasVcsService): string;
var
  mProject: string;
begin
  mProject := TAtlasIdeFiles.ActiveProjectFile;
  Result := AVcs.MainBranchOf(mProject, TAtlasIdeFiles.GroupOfProject(mProject));
end;

class function TAtlasVcsShellIde.ShowPlace(const AFileName: string; ALine: Integer): Boolean;
begin
  // Für eine Datei, die es nicht gibt, legte die IDE sonst einen leeren Reiter an.
  Result := FileExists(AFileName) and TAtlasIdeNavigation.ShowFile(AFileName);
  if Result then
  begin
    TAtlasIdeNavigation.GoToPosition(ALine - 1, 0);
  end;
end;

class procedure TAtlasVcsShellIde.CompareText(const ATitle, AOldText, ANewText: string);
begin
  TAtlasUndoDiffView.Execute(ATitle, TAtlasTextDiff.Blocks(AOldText, ANewText));
end;

end.
