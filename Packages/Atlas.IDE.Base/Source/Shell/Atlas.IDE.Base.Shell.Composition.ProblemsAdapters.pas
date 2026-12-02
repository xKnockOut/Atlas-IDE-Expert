unit Atlas.IDE.Base.Shell.Composition.ProblemsAdapters;

// Server und IDE für den Ablauf der Probleme (#398) für die Kompositionswurzel: Sitzung und Holthreads
// (TAtlasIdeProblemsServer) sowie Editor, Module, Debugger und Fehler der IDE (TAtlasIdeProblemsEditors). Nur diese
// Unit erzeugt die Adapter; der Controller bekommt sie über die Fabriken TAtlasProblemsController.ServerFactory und
// EditorsFactory. Dazu F1 im Fenster „Atlas-Prüfung“: Hilfe zur Regel des markierten Befunds.

interface

/// <summary>Fabriken der Adapter der Probleme einsetzen; ab der Unit-Initialisierung, vor dem ersten
/// Controller.</summary>
procedure InstallProblemsAdapters;

/// <summary>F1 im Fenster „Atlas-Prüfung“ auf die Regel des markierten Befunds lenken (#1886); ab der
/// Unit-Initialisierung.</summary>
procedure InstallProblemsHelp;

implementation

uses
  Atlas.Plugin.Problems.Contract.Sync,
  Atlas.IDE.Base.Foundation.Help,
  Atlas.IDE.ElementHelp.Keys,
  Atlas.IDE.Base.Core.Problems.Controller,
  Atlas.IDE.Base.Core.Problems.Window,
  Atlas.IDE.Base.Adapters.ProblemsEditors,
  Atlas.IDE.Base.Adapters.ProblemsServer;

procedure InstallProblemsAdapters;
begin
  TAtlasProblemsController.ServerFactory :=
    function(const ASession: TAtlasProblemsSessionFunc; const ADocument: TAtlasProblemsDocumentProc;
      const AWorkspace: TAtlasProblemsWorkspaceProc; const ALog: TAtlasProblemsLogProc): IAtlasProblemsServer
    begin
      Result := TAtlasIdeProblemsServer.Create(ASession, ADocument, AWorkspace, ALog);
    end;
  TAtlasProblemsController.EditorsFactory :=
    function: IAtlasProblemsEditors
    begin
      Result := TAtlasIdeProblemsEditors.Create;
    end;
end;

procedure InstallProblemsHelp;
begin
  TAtlasIdeHelp.SetWindowTopic('AtlasProblems',
    function(out ATopic: TAtlasHelpTopic): Boolean
    begin
      Result := TAtlasIdeProblemsWindow.SelectedRule(ATopic);
    end);
end;

end.
