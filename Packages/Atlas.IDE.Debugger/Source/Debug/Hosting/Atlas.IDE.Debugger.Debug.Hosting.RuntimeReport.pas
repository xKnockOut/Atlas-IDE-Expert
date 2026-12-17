/// <summary>Befehle „Absturz- oder Leckbericht einfügen …“ und „Markierungen des Laufzeitberichts entfernen“ (#74) des
/// Moduls Debugger.</summary>
/// <remarks>
/// Befehle „Absturz- oder Leckbericht einfügen …“ und „Markierungen des Laufzeitberichts entfernen“ (#74) des
/// Moduls Debugger: Der Text der Zwischenablage (madExcept, EurekaLog, JclDebug, Meldung einer Exception, FastMM-Log
/// oder Meldung von ReportMemoryLeaksOnShutdown) geht mit dem aktiven Projekt an atlas.server.runtimeReport. Der
/// Server hängt die Diagnosen an die Stellen im Projekt; hier erscheinen die Stapel in der Meldungsansicht, Zeilen
/// im Projekt anklickbar. Antworten kommen über TAtlasDebugHost und nur, solange der Scope des Moduls offen ist.
/// </remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.RuntimeReport;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasIdeRuntimeReport = class
  public const
    cTimeoutMs = 30000;
    /// <summary>Höchstens so viele Leckgruppen bzw. Threads in der Meldungsansicht.</summary>
    cMaxStacks = 50;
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
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Build.SourceInfoProject,
  Atlas.IDE.Debugger.Debug.Contract.RuntimeReport,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Debugger.Debug.Hosting.RuntimeReportTexts,
  Atlas.IDE.Debugger.Debug.Hosting.RunLogic,
  Atlas.IDE.Debugger.Debug.Hosting.Host;

const
  cMessageGroup = 'Atlas';
  cFrameIndent = '    ';

procedure Say(AId: TAtlasRuntimeReportTextId; const AArgs: array of const);
begin
  TAtlasDebugHostSlot.Get.Message(TAtlasRuntimeReportStrings.Fmt(AId, AArgs));
end;

function Group(const AMessages: IOTAMessageServices): IOTAMessageGroup;
begin
  Result := TAtlasDebugHostSlot.Get.MessageGroup(AMessages, cMessageGroup);
end;

{ Ausgabe }

function FrameText(const AFrame: TAtlasRuntimeFrame; AIsSite: Boolean; AKind: TAtlasRuntimeReportKind): string;
begin
  Result := AFrame.Location;
  if (AFrame.Line > 0) and (AFrame.FileName = '') then
  begin
    Result := Result + TAtlasRuntimeReportStrings.Fmt(TAtlasRuntimeReportTextId.RuntimeReportLine, [AFrame.Line]);
  end;
  if not AIsSite then
  begin
    Exit;
  end;
  if AKind = TAtlasRuntimeReportKind.Crash then
  begin
    Result := Result + TAtlasRuntimeReportStrings.Text(TAtlasRuntimeReportTextId.RuntimeReportCrashSite);
  end
  else
  begin
    Result := Result + TAtlasRuntimeReportStrings.Text(TAtlasRuntimeReportTextId.RuntimeReportLeakSite);
  end;
end;

procedure AddFrame(const AMessages: IOTAMessageServices; const AReport: TAtlasRuntimeReport;
  const AFrame: TAtlasRuntimeFrame; AIsSite: Boolean);
var
  mLineRef: Pointer;
begin
  if (AFrame.FileName <> '') and (AFrame.Line > 0) then
  begin
    AMessages.AddToolMessage(AFrame.FileName, FrameText(AFrame, AIsSite, AReport.Kind), AReport.Source, AFrame.Line,
      1, nil, mLineRef, Group(AMessages));
  end
  else
  begin
    AMessages.AddTitleMessage(cFrameIndent + Trim(AFrame.Address + ' ' + AFrame.Module) + '  ' +
      FrameText(AFrame, AIsSite, AReport.Kind), Group(AMessages));
  end;
end;

function StackTitle(const AReport: TAtlasRuntimeReport; const AStack: TAtlasRuntimeStack): string;
begin
  if AReport.Kind = TAtlasRuntimeReportKind.Leaks then
  begin
    Result := TAtlasRuntimeReportStrings.Fmt(TAtlasRuntimeReportTextId.RuntimeReportGroup, [AStack.Name, AStack.Count,
      AStack.Size]);
  end
  else if AStack.Crashed then
  begin
    Result := TAtlasRuntimeReportStrings.Fmt(TAtlasRuntimeReportTextId.RuntimeReportCrashedThread, [AStack.Name]);
  end
  else
  begin
    Result := TAtlasRuntimeReportStrings.Fmt(TAtlasRuntimeReportTextId.RuntimeReportThread, [AStack.Name]);
  end;
end;

procedure AddStacks(const AMessages: IOTAMessageServices; const AReport: TAtlasRuntimeReport);
var
  mStack, mFrame: Integer;
begin
  for mStack := 0 to High(AReport.Stacks) do
  begin
    if mStack >= TAtlasIdeRuntimeReport.cMaxStacks then
    begin
      AMessages.AddTitleMessage(TAtlasRuntimeReportStrings.Fmt(TAtlasRuntimeReportTextId.RuntimeReportMore,
        [Length(AReport.Stacks) - mStack]), Group(AMessages));
      Break;
    end;
    AMessages.AddTitleMessage(StackTitle(AReport, AReport.Stacks[mStack]), Group(AMessages));
    for mFrame := 0 to High(AReport.Stacks[mStack].Frames) do
    begin
      AddFrame(AMessages, AReport, AReport.Stacks[mStack].Frames[mFrame], mFrame = AReport.Stacks[mStack].Site);
    end;
  end;
end;

procedure SayMapStatus(const AReport: TAtlasRuntimeReport);
begin
  // Passt die Map oder fehlt sie ganz (Zeilen mit Debug-Informationen), gibt es nichts zu sagen.
  if AReport.MapStatus = TAtlasRuntimeMapStatus.Missing then
  begin
    Say(TAtlasRuntimeReportTextId.RuntimeReportMapMissing, [AReport.MapName]);
  end
  else if AReport.MapStatus = TAtlasRuntimeMapStatus.Differs then
  begin
    Say(TAtlasRuntimeReportTextId.RuntimeReportMapDiffers, [AReport.MapName]);
  end;
end;

/// <summary>Stand des Programms laut Include-Datei des letzten Builds (build.sourceInfo, #2628); nichts ohne Datei.
/// </summary>
procedure SayBuildInfo(const AProject: string);
var
  mInfo: TAtlasSourceInfoInclude;
  mDirty: string;
begin
  mInfo := TAtlasSourceInfoProjects.ReadInclude(AProject, TAtlasSettings.Current.BuildSourceInfoFile);
  if not mInfo.Found then
  begin
    Exit;
  end;
  mDirty := '';
  if mInfo.Dirty then
  begin
    mDirty := TAtlasRuntimeReportStrings.Text(TAtlasRuntimeReportTextId.RuntimeReportBuildDirty);
  end;
  Say(TAtlasRuntimeReportTextId.RuntimeReportBuildInfo, [mInfo.Commit, mInfo.Branch, mDirty, mInfo.Date,
    mInfo.Configuration, mInfo.Platform]);
end;

procedure Show(const AReport: TAtlasRuntimeReport; const AProject: string);
var
  mMessages: IOTAMessageServices;
begin
  if AReport.Kind = TAtlasRuntimeReportKind.None then
  begin
    Say(TAtlasRuntimeReportTextId.RuntimeReportNone, []);
    Exit;
  end;
  if AReport.Kind = TAtlasRuntimeReportKind.Crash then
  begin
    Say(TAtlasRuntimeReportTextId.RuntimeReportCrashTitle, [AReport.Source, AReport.Title]);
  end
  else
  begin
    Say(TAtlasRuntimeReportTextId.RuntimeReportLeakTitle, [AReport.Source, AReport.Title]);
  end;
  SayMapStatus(AReport);
  SayBuildInfo(AProject);
  if Supports(BorlandIDEServices, IOTAMessageServices, mMessages) then
  begin
    AddStacks(mMessages, AReport);
  end;
  Say(TAtlasRuntimeReportTextId.RuntimeReportMarked, [AReport.Diagnostics]);
  TAtlasDebugHostSlot.Get.ShowMessages();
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
    ReportAnswer(mProject)) then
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
