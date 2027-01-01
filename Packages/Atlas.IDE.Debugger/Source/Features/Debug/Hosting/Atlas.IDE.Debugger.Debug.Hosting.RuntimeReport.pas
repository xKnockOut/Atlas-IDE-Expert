/// <summary>Befehle „Absturz- oder Leckbericht einfügen …“ und „Markierungen des Laufzeitberichts entfernen“ (#74) des
/// Moduls Debugger.</summary>
/// <remarks>
/// Der Text der Zwischenablage (madExcept, EurekaLog, JclDebug, Meldung einer Exception, FastMM-Log oder Meldung von
/// ReportMemoryLeaksOnShutdown) geht mit dem aktiven Projekt an atlas.server.runtimeReport. Der Server hängt die
/// Diagnosen an die Stellen im Projekt; die Stapel zeigt TAtlasIdeRuntimeReportView in der Meldungsansicht. Antworten
/// kommen über TAtlasDebugHost und nur, solange der Scope des Moduls offen ist; von mehreren eingefügten Berichten
/// zählt der letzte, auch wenn der Server einen älteren später fertig hat.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.RuntimeReport;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Hosting.RuntimeReportView;

type
  TAtlasIdeRuntimeReport = class
  private
    FDebug: TAtlasDebugContext;
    FRuntimeReportView: TAtlasIdeRuntimeReportView;
  public const
    cTimeoutMs = 30000;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext; ARuntimeReportView: TAtlasIdeRuntimeReportView);
    /// <summary>Bericht aus der Zwischenablage auswerten lassen.</summary>
    procedure Paste(const AScope: IAtlasModuleScope);
    /// <summary>Diagnosen des letzten Berichts entfernen.</summary>
    procedure Clear(const AScope: IAtlasModuleScope);
    /// <summary>Leckbericht mit Aufrufstapeln vom Ende einer Debug-Sitzung an den Server geben, damit er die
    /// Erzeugungsstellen im Editor markiert. Die Stapel zeigt das Fenster „Atlas-Lecks“; hier kommen nur der Stand
    /// der Map und die Zahl der Markierungen.</summary>
    procedure Mark(const AScope: IAtlasModuleScope; const AProject, AText: string);
  end;

implementation

uses
  System.SysUtils,
  Vcl.Clipbrd,
  Atlas.IDE.Debugger.Debug.Contract.RuntimeReport,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Debugger.Debug.Hosting.RuntimeReportTexts;

procedure Say(ADebug: TAtlasDebugContext; AId: TAtlasRuntimeReportTextId; const AArgs: array of const);
begin
  ADebug.Host.Message(TAtlasRuntimeReportStrings.Fmt(AId, AArgs));
end;

/// <summary>Bericht zeigen; ohne erkannten Bericht nur eine Meldung.</summary>
procedure Show(ADebug: TAtlasDebugContext; ARuntimeReportView: TAtlasIdeRuntimeReportView;
  const AReport: TAtlasRuntimeReport; const AProject: string);
begin
  if AReport.Kind = TAtlasRuntimeReportKind.None then
  begin
    Say(ADebug, TAtlasRuntimeReportTextId.RuntimeReportNone, []);
    Exit;
  end;
  ARuntimeReportView.Show(AReport, AProject);
end;

/// <summary>Hinweis zum Stand der Map in der Gruppe „Atlas“; nichts, wenn sie passt.</summary>
procedure SayMapStatus(ADebug: TAtlasDebugContext; const AReport: TAtlasRuntimeReport);
var
  mText: string;
begin
  mText := TAtlasIdeRuntimeReportView.MapStatusText(AReport);
  if mText <> '' then
  begin
    ADebug.Host.Message(mText);
  end;
end;

/// <summary>Antwort des Servers (Hauptthread); eigene Routine, damit der Rahmen nichts weiter hält.</summary>
function ReportAnswer(ADebug: TAtlasDebugContext; ARuntimeReportView: TAtlasIdeRuntimeReportView;
  const AProject: string): TProc<string>;
var
  mProject: string;
begin
  mProject := AProject;
  Result :=
    procedure(AAnswer: string)
    var
      mReport: TAtlasRuntimeReport;
    begin
      if not ADebug.RunLogic.RuntimeReport.FromJson(AAnswer, mReport) then
      begin
        Say(ADebug, TAtlasRuntimeReportTextId.RuntimeReportNoServer, []);
        Exit;
      end;
      Show(ADebug, ARuntimeReportView, mReport, mProject);
    end;
end;

/// <summary>Antwort auf Mark: nur Stand der Map und Zahl der Markierungen, ohne Stapel.</summary>
function MarkAnswer(ADebug: TAtlasDebugContext): TProc<string>;
begin
  Result :=
    procedure(AAnswer: string)
    var
      mReport: TAtlasRuntimeReport;
    begin
      if not ADebug.RunLogic.RuntimeReport.FromJson(AAnswer, mReport) or
        (mReport.Kind = TAtlasRuntimeReportKind.None) then
      begin
        Exit;
      end;
      SayMapStatus(ADebug, mReport);
      if mReport.Diagnostics > 0 then
      begin
        Say(ADebug, TAtlasRuntimeReportTextId.RuntimeReportMarked, [mReport.Diagnostics]);
      end;
    end;
end;

function ClearAnswer(ADebug: TAtlasDebugContext): TProc<string>;
begin
  Result :=
    procedure(AAnswer: string)
    begin
      Say(ADebug, TAtlasRuntimeReportTextId.RuntimeReportCleared, []);
    end;
end;

{ Befehle }

{ TAtlasIdeRuntimeReport }

constructor TAtlasIdeRuntimeReport.Create(ADebug: TAtlasDebugContext; ARuntimeReportView: TAtlasIdeRuntimeReportView);
begin
  inherited Create;
  FDebug := ADebug;
  FRuntimeReportView := ARuntimeReportView;
end;

procedure TAtlasIdeRuntimeReport.Paste(const AScope: IAtlasModuleScope);
var
  mProject, mText: string;
begin
  mProject := TAtlasIdeFiles.ActiveProjectFile;
  if mProject = '' then
  begin
    Say(FDebug, TAtlasRuntimeReportTextId.RuntimeReportNoProject, []);
    Exit;
  end;
  mText := Clipboard.AsText;
  if Trim(mText) = '' then
  begin
    Say(FDebug, TAtlasRuntimeReportTextId.RuntimeReportEmpty, []);
    Exit;
  end;
  if not FDebug.Host.StartSession() or not FDebug.Host.RunServerCommand(AScope,
    cAtlasRuntimeReportCommand, FDebug.RunLogic.RuntimeReport.Arguments(mProject, mText), cTimeoutMs,
    FDebug.RunLogic.RuntimeReport.NewestOnly(ReportAnswer(FDebug, FRuntimeReportView, mProject))) then
  begin
    Say(FDebug, TAtlasRuntimeReportTextId.RuntimeReportNoServer, []);
  end;
end;

procedure TAtlasIdeRuntimeReport.Clear(const AScope: IAtlasModuleScope);
var
  mProject: string;
begin
  mProject := TAtlasIdeFiles.ActiveProjectFile;
  if not FDebug.Host.SessionRunning() or not FDebug.Host.RunServerCommand(AScope,
    cAtlasRuntimeReportClearCommand, FDebug.RunLogic.RuntimeReport.ClearArguments(mProject), cTimeoutMs,
    ClearAnswer(FDebug)) then
  begin
    Say(FDebug, TAtlasRuntimeReportTextId.RuntimeReportNoServer, []);
  end;
end;

procedure TAtlasIdeRuntimeReport.Mark(const AScope: IAtlasModuleScope; const AProject, AText: string);
begin
  if (AProject = '') or (Trim(AText) = '') then
  begin
    Exit;
  end;
  if not FDebug.Host.StartSession() or not FDebug.Host.RunServerCommand(AScope,
    cAtlasRuntimeReportCommand, FDebug.RunLogic.RuntimeReport.Arguments(AProject, AText), cTimeoutMs,
    MarkAnswer(FDebug)) then
  begin
    Say(FDebug, TAtlasRuntimeReportTextId.RuntimeReportNoServer, []);
  end;
end;

end.
