/// <summary>Server und IDE für den Ablauf der Probleme (#398) für die Kompositionswurzel.</summary>
/// <remarks>
/// Server und IDE für den Ablauf der Probleme (#398) für die Kompositionswurzel: Sitzung und Holthreads
/// (TAtlasIdeProblemsServer) sowie Editor, Module, Debugger und Fehler der IDE (TAtlasIdeProblemsEditors). Nur diese
/// Unit erzeugt die Adapter; der Controller bekommt sie über die Fabriken TAtlasProblemsController.ServerFactory und
/// EditorsFactory, der Zeichner das Ausblenden am Element (TAtlasIdeElements, #628). Dazu F1 im Fenster
/// „Atlas-Prüfung“: Hilfe zur Regel des markierten Befunds.</remarks>
unit Atlas.IDE.Base.Shell.Composition.ProblemsAdapters;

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
  Atlas.IDE.Base.ElementHelp.Hosting.Keys,
  Atlas.IDE.Base.Platform.Problems.Controller,
  Atlas.IDE.Base.Platform.Problems.Window,
  Atlas.IDE.Base.Platform.Problems.LinePaint,
  System.Types,
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Base.Platform.Elements,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Adapters.ProblemsEditors,
  Atlas.IDE.Base.Adapters.ProblemsServer;

procedure InstallProblemsAdapters;
begin
  TAtlasProblemLinePaint.Elements.Hidden :=
    function(AElement: TAtlasDrawnElement; const AFileName, AAnchor: string): Boolean
    begin
      Result := TAtlasIdeElements.Hidden(AElement, AFileName, AAnchor);
    end;
  TAtlasProblemLinePaint.Elements.Painted :=
    procedure(const ATarget: TAtlasHideTarget; const ARect: TRect; ATopRow, ALineHeight: Integer)
    begin
      TAtlasIdeElements.Painted(ATarget, ARect, ATopRow, ALineHeight);
    end;
  TAtlasProblemsController.ServerFactory :=
    function(const ASession: TAtlasProblemsSessionFunc; const ADocument: TAtlasProblemsDocumentProc;
      const AWorkspace: TAtlasProblemsWorkspaceProc; const ALog: TAtlasProblemsLogProc): IAtlasProblemsServer
    begin
      Result := TAtlasIdeProblemsServer.Create(ASession, ADocument, AWorkspace, ALog);
    end;
  TAtlasProblemsController.EditorsFactory :=
    function: IAtlasProblemsEditors
    begin
      Result := TAtlasIdeProblemsEditors.Create(
        procedure(AText: string)
        begin
          TAtlasIdeHost.Message(AText);
        end);
    end;
end;

procedure InstallProblemsHelp;
begin
  TAtlasIdeHelp.SetWindowTopic('AtlasProblems',
    function(out ATopic: TAtlasHelpTopic): Boolean
    var
      mRule: string;
    begin
      Result := TAtlasIdeProblemsWindow.SelectedRule(mRule);
      if Result then
      begin
        ATopic.Kind := TAtlasHelpKind.Rule;
        ATopic.Id := mRule;
      end;
    end);
end;

end.
