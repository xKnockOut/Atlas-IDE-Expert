/// <summary>Server und IDE für den Ablauf der Probleme (#398) für die Kompositionswurzel.</summary>
/// <remarks>Sitzung und Holthreads (TAtlasIdeProblemsServer) sowie Editor, Module, Debugger und Fehler der IDE
/// (TAtlasIdeProblemsEditors). Nur diese Unit erzeugt die Adapter; der Controller bekommt sie samt Zählern
/// und Ausblenden am Element (TAtlasIdeElements, #628) in seinem Konstruktor. Dazu F1 im Fenster „Atlas-Prüfung“:
/// Hilfe zur Regel des markierten Befunds.</remarks>
unit Atlas.IDE.Base.Shell.Composition.ProblemsAdapters;

interface

uses
  Atlas.ToolsApi.Problems.Controller,
  Atlas.IDE.Base.ElementHelp.Hosting.Keys;

/// <summary>Adapter für Server und Editoren, Zähler im Statusfeld (#509) und Ausblenden am Element für den
/// Controller.</summary>
function ProblemsServices: TAtlasProblemsServices;

/// <summary>F1 im Fenster „Atlas-Prüfung“ auf die Regel des markierten Befunds lenken (#1886); ab der
/// Unit-Initialisierung.</summary>
procedure InstallProblemsHelp(AHelp: TAtlasIdeHelp);

implementation

uses
  Atlas.Plugin.Problems.Contract.Sync,
  Atlas.IDE.Base.Foundation.Help,
  Atlas.ToolsApi.Problems.Window,
  System.Types,
  Atlas.Plugin.Editor.Contract,
  Atlas.ToolsApi.Editor.Elements,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Adapters.ProblemsEditors,
  Atlas.IDE.Base.Adapters.ProblemsServer,
  Atlas.IDE.Base.Core.Session.Strings,
  Atlas.Plugin.Problems.InlineHints,
  Atlas.ToolsApi.Problems.Service,
  Atlas.ToolsApi.Problems.MessageList;

const
  cProblemCountsExtra = 'problemCounts';

/// <summary>Klick auf den Fehlerzähler: mit dem Fenster „Atlas-Prüfung“ (#909) dorthin, sonst in die Liste.
/// </summary>
procedure ShowProblems;
begin
  if TAtlasIdeProblems.Enabled then
  begin
    TAtlasIdeProblems.ShowWindow;
  end
  else
  begin
    TAtlasProblemsList.ShowList;
  end;
end;

/// <summary>Fehlerzähler (#509) als Zusatzfeld des Statusfelds; ohne AShow ausgeblendet.</summary>
procedure ShowProblemCounts(AShow: Boolean; const ACounts: TAtlasProblemCounts);
begin
  if not AShow then
  begin
    TAtlasIdeHost.SetStatusField(cProblemCountsExtra, '', '', nil);
    Exit;
  end;
  TAtlasIdeHost.SetStatusField(cProblemCountsExtra,
    TAtlasCodeInsightStrings.Fmt(TAtlasCodeInsightTextId.ProblemCounterText,
    [ACounts.Errors, ACounts.Warnings, ACounts.Hints]),
    TAtlasCodeInsightStrings.Fmt(TAtlasCodeInsightTextId.ProblemCounterHint,
    [ACounts.Errors, ACounts.Warnings, ACounts.Hints]),
    procedure(APoint: TPoint)
    begin
      ShowProblems;
    end);
end;

function ProblemsServices: TAtlasProblemsServices;
begin
  Result := Default(TAtlasProblemsServices);
  // Fehlerzähler (#509) als Zusatzfeld im Statusfeld; ein Klick öffnet die Liste „Atlas-Probleme“.
  Result.Counts := ShowProblemCounts;
  Result.Elements.Hidden :=
    function(AElement: TAtlasDrawnElement; const AFileName, AAnchor: string): Boolean
    begin
      Result := TAtlasIdeElements.Hidden(AElement, AFileName, AAnchor);
    end;
  Result.Elements.Painted :=
    procedure(const ATarget: TAtlasHideTarget; const ARect: TRect; ATopRow, ALineHeight: Integer)
    begin
      TAtlasIdeElements.Painted(ATarget, ARect, ATopRow, ALineHeight);
    end;
  Result.Server :=
    function(const ASession: TAtlasProblemsSessionFunc; const ADocument: TAtlasProblemsDocumentProc;
      const AWorkspace: TAtlasProblemsWorkspaceProc; const ALog: TAtlasProblemsLogProc): IAtlasProblemsServer
    begin
      Result := TAtlasIdeProblemsServer.Create(ASession, ADocument, AWorkspace, ALog);
    end;
  Result.Editors :=
    function: IAtlasProblemsEditors
    begin
      Result := TAtlasIdeProblemsEditors.Create(
        procedure(AText: string)
        begin
          TAtlasIdeHost.Message(AText);
        end);
    end;
end;

procedure InstallProblemsHelp(AHelp: TAtlasIdeHelp);
begin
  AHelp.SetWindowTopic('AtlasProblems',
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
