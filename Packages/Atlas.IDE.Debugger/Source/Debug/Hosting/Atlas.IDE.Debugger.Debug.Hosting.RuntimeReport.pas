/// <summary>Befehle „Absturz- oder Leckbericht einfügen …“ und „Markierungen des Laufzeitberichts entfernen“ (#74) des
/// Moduls Debugger.</summary>
/// <remarks>
/// Befehle „Absturz- oder Leckbericht einfügen …“ und „Markierungen des Laufzeitberichts entfernen“ (#74) des
/// Moduls Debugger: Der Text der Zwischenablage (madExcept, EurekaLog, JclDebug, Meldung einer Exception, FastMM-Log
/// oder Meldung von ReportMemoryLeaksOnShutdown) geht mit dem aktiven Projekt an atlas.server.runtimeReport. Der
/// Server hängt die Diagnosen an die Stellen im Projekt; die Stapel zeigt TAtlasIdeRuntimeReportView in der
/// Meldungsansicht. Antworten kommen über TAtlasDebugHost und nur, solange der Scope des Moduls offen ist; von mehreren
/// eingefügten Berichten zählt der letzte, auch wenn der Server einen älteren später fertig hat.
/// </remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.RuntimeReport;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasIdeRuntimeReport = class
  public const
    cTimeoutMs = 30000;
  public
    /// <summary>Bericht aus der Zwischenablage auswerten lassen.</summary>
    class procedure Paste(const AScope: IAtlasModuleScope); static;
    /// <summary>Diagnosen des letzten Berichts entfernen.</summary>
    class procedure Clear(const AScope: IAtlasModuleScope); static;
    /// <summary>Leckbericht mit Aufrufstapeln vom Ende einer Debug-Sitzung an den Server geben, damit er die
    /// Erzeugungsstellen im Editor markiert. Die Stapel zeigt das Fenster „Atlas-Lecks“; hier kommen nur der Stand
    /// der Map und die Zahl der Markierungen.</summary>
    class procedure Mark(const AScope: IAtlasModuleScope; const AProject, AText: string); static;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Clipbrd,
  Atlas.IDE.Debugger.Debug.Contract.RuntimeReport,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Debugger.Debug.Hosting.RuntimeReportTexts,
  Atlas.IDE.Debugger.Debug.Hosting.RuntimeReportView,
  Atlas.IDE.Debugger.Debug.Hosting.RunLogic,
  Atlas.IDE.Debugger.Debug.Hosting.Host;

procedure Say(AId: TAtlasRuntimeReportTextId; const AArgs: array of const);
begin
  TAtlasDebugHostSlot.Get.Message(TAtlasRuntimeReportStrings.Fmt(AId, AArgs));
end;

/// <summary>Bericht zeigen; ohne erkannten Bericht nur eine Meldung.</summary>
procedure Show(const AReport: TAtlasRuntimeReport; const AProject: string);
begin
  if AReport.Kind = TAtlasRuntimeReportKind.None then
  begin
    Say(TAtlasRuntimeReportTextId.RuntimeReportNone, []);
    Exit;
  end;
  TAtlasIdeRuntimeReportView.Show(AReport, AProject);
end;

/// <summary>Hinweis zum Stand der Map in der Gruppe „Atlas“; nichts, wenn sie passt.</summary>
procedure SayMapStatus(const AReport: TAtlasRuntimeReport);
var
  mText: string;
begin
  mText := TAtlasIdeRuntimeReportView.MapStatusText(AReport);
  if mText <> '' then
  begin
    TAtlasDebugHostSlot.Get.Message(mText);
  end;
end;

/// <summary>Antwort des Servers (Hauptthread); eigene Routine, damit der Rahmen nichts weiter hält.</summary>
function ReportAnswer(const AProject: string): TProc<string>;
var
  mProject: string;
begin
  mProject := AProject;
  Result :=
    procedure(AAnswer: string)
    var
      mReport: TAtlasRuntimeReport;
    begin
      if not TAtlasDebugRuntimeReportSlot.Get.FromJson(AAnswer, mReport) then
      begin
        Say(TAtlasRuntimeReportTextId.RuntimeReportNoServer, []);
        Exit;
      end;
      Show(mReport, mProject);
    end;
end;

/// <summary>Antwort auf Mark: nur Stand der Map und Zahl der Markierungen, ohne Stapel.</summary>
function MarkAnswer: TProc<string>;
begin
  Result :=
    procedure(AAnswer: string)
    var
      mReport: TAtlasRuntimeReport;
    begin
      if not TAtlasDebugRuntimeReportSlot.Get.FromJson(AAnswer, mReport) or
        (mReport.Kind = TAtlasRuntimeReportKind.None) then
      begin
        Exit;
      end;
      SayMapStatus(mReport);
      if mReport.Diagnostics > 0 then
      begin
        Say(TAtlasRuntimeReportTextId.RuntimeReportMarked, [mReport.Diagnostics]);
      end;
    end;
end;

function ClearAnswer: TProc<string>;
begin
  Result :=
    procedure(AAnswer: string)
    begin
      Say(TAtlasRuntimeReportTextId.RuntimeReportCleared, []);
    end;
end;

{ Befehle }

{ TAtlasIdeRuntimeReport }

class procedure TAtlasIdeRuntimeReport.Paste(const AScope: IAtlasModuleScope);
var
  mProject, mText: string;
begin
  mProject := TAtlasIdeFiles.ActiveProjectFile;
  if mProject = '' then
  begin
    Say(TAtlasRuntimeReportTextId.RuntimeReportNoProject, []);
    Exit;
  end;
  mText := Clipboard.AsText;
  if Trim(mText) = '' then
  begin
    Say(TAtlasRuntimeReportTextId.RuntimeReportEmpty, []);
    Exit;
  end;
  if not TAtlasDebugHostSlot.Get.StartSession() or not TAtlasDebugHostSlot.Get.RunServerCommand(AScope,
    cAtlasRuntimeReportCommand, TAtlasDebugRuntimeReportSlot.Get.Arguments(mProject, mText), cTimeoutMs,
    TAtlasDebugRuntimeReportSlot.Get.NewestOnly(ReportAnswer(mProject))) then
  begin
    Say(TAtlasRuntimeReportTextId.RuntimeReportNoServer, []);
  end;
end;

class procedure TAtlasIdeRuntimeReport.Clear(const AScope: IAtlasModuleScope);
var
  mProject: string;
begin
  mProject := TAtlasIdeFiles.ActiveProjectFile;
  if not TAtlasDebugHostSlot.Get.SessionRunning() or not TAtlasDebugHostSlot.Get.RunServerCommand(AScope,
    cAtlasRuntimeReportClearCommand, TAtlasDebugRuntimeReportSlot.Get.ClearArguments(mProject), cTimeoutMs,
    ClearAnswer()) then
  begin
    Say(TAtlasRuntimeReportTextId.RuntimeReportNoServer, []);
  end;
end;

class procedure TAtlasIdeRuntimeReport.Mark(const AScope: IAtlasModuleScope; const AProject, AText: string);
begin
  if (AProject = '') or (Trim(AText) = '') then
  begin
    Exit;
  end;
  if not TAtlasDebugHostSlot.Get.StartSession() or not TAtlasDebugHostSlot.Get.RunServerCommand(AScope,
    cAtlasRuntimeReportCommand, TAtlasDebugRuntimeReportSlot.Get.Arguments(AProject, AText), cTimeoutMs,
    MarkAnswer()) then
  begin
    Say(TAtlasRuntimeReportTextId.RuntimeReportNoServer, []);
  end;
end;

end.
