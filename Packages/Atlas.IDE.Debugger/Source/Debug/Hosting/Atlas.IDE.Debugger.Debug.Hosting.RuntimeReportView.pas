/// <summary>Register „Atlas-Laufzeitbericht“ der Meldungsansicht: Stapel eines Absturz- oder Leckberichts und
/// „Issue anlegen …“.</summary>
/// <remarks>
/// Register „Atlas-Laufzeitbericht“ der Meldungsansicht (#74, eigenes Register seit #2643): Titel, Stand der Map und
/// des Programms, die Stapel mit anklickbaren Zeilen und unter jedem Stapel mit eigenem Code die Zeile „Issue
/// anlegen …“ (Doppelklick). Diese Zeile gibt es nur, solange der Tracker IAtlasIssueDrafts anbietet: Kommt oder geht
/// das Modul Tracker oder ändert sich issues.create.fromCrash, schreibt Refresh das Register neu, denn die
/// Meldungsansicht kann einzelne Zeilen nicht entfernen. Release nimmt das Register vor dem Entladen des Moduls weg,
/// weil die Meldungsansicht Objekte dieses Moduls hält; beim Beenden der IDE nicht, da hat sie die Meldungsansicht
/// schon abgebaut. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.RuntimeReportView;

interface

uses
  ToolsAPI,
  Atlas.Plugin.Build.SourceInfoProject,
  Atlas.IDE.Debugger.Debug.Contract.RuntimeReport;

type
  TAtlasIdeRuntimeReportView = class
  public const
    /// <summary>Höchstens so viele Leckgruppen bzw. Threads in der Meldungsansicht.</summary>
    cMaxStacks = 50;
  private class var
    FReport: TAtlasRuntimeReport;
    FProject: string;
    FBuild: TAtlasSourceInfoInclude;
    // Name des geschriebenen Registers; '' = keins.
    FGroupName: string;
    // Stapel, unter denen gerade „Issue anlegen …“ steht.
    FIssueStacks: TArray<Integer>;
  private
    /// <summary>Stapel mit „Issue anlegen …“ nach dem jetzigen Stand der Registry und der Einstellung.</summary>
    class function CurrentIssueStacks: TArray<Integer>; static;
    /// <summary>Zeile „Issue anlegen …“ zum Stapel AStack anhängen, wenn er eine bekommt.</summary>
    class procedure AddIssueLine(const AMessages: IOTAMessageServices; const AGroup: IOTAMessageGroup;
      AStack: Integer); static;
    /// <summary>Stapel mit ihren Zeilen anhängen.</summary>
    class procedure AddStacks(const AMessages: IOTAMessageServices; const AGroup: IOTAMessageGroup); static;
    /// <summary>Register leeren und den letzten Bericht hineinschreiben.</summary>
    class procedure FillGroup(const AMessages: IOTAMessageServices; const AGroup: IOTAMessageGroup); static;
    /// <summary>Entwurf zum Stapel AStack des letzten Berichts beim Tracker öffnen.</summary>
    class procedure OpenIssue(AStack: Integer); static;
  public
    /// <summary>Hinweis zum Stand der Map; '' wenn sie passt oder fehlen darf.</summary>
    class function MapStatusText(const AReport: TAtlasRuntimeReport): string; static;
    /// <summary>Bericht AReport zum Projekt AProject in das Register schreiben und es zeigen.</summary>
    class procedure Show(const AReport: TAtlasRuntimeReport; const AProject: string); static;
    /// <summary>„Issue anlegen …“ nachführen: Anbieter kam oder ging, Einstellung geändert. Nichts ohne Bericht oder
    /// wenn der Benutzer das Register geschlossen hat.</summary>
    class procedure Refresh; static;
    /// <summary>Register entfernen und den Bericht vergessen (Abmelden des Moduls).</summary>
    class procedure Release; static;
  end;

implementation

uses
  System.Classes,
  System.SysUtils,
  Vcl.Forms,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Debugger.Debug.Hosting.ActionMessage,
  Atlas.IDE.Debugger.Debug.Hosting.Host,
  Atlas.IDE.Debugger.Debug.Hosting.RunLogic,
  Atlas.IDE.Debugger.Debug.Hosting.RuntimeReportTexts;

const
  cFrameIndent = '    ';

/// <summary>Die IDE wird beendet: Sie hat das Meldungsfenster schon abgebaut, bevor sie Atlas entlädt.</summary>
function IdeClosing: Boolean;
begin
  Result := Application.Terminated or (Application.MainForm = nil) or
    (csDestroying in Application.MainForm.ComponentState);
end;

{ Texte }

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

function ReportTitle(const AReport: TAtlasRuntimeReport): string;
var
  mId: TAtlasRuntimeReportTextId;
begin
  mId := TAtlasRuntimeReportTextId.RuntimeReportLeakTitle;
  if AReport.Kind = TAtlasRuntimeReportKind.Crash then
  begin
    mId := TAtlasRuntimeReportTextId.RuntimeReportCrashTitle;
  end;
  Result := TAtlasRuntimeReportStrings.Fmt(mId, [AReport.Source, AReport.Title]);
end;

/// <summary>Stand des Programms laut Include-Datei des letzten Builds (build.sourceInfo, #2628); '' ohne Datei.
/// </summary>
function BuildText(const AInfo: TAtlasSourceInfoInclude): string;
var
  mDirty: string;
begin
  Result := '';
  if not AInfo.Found then
  begin
    Exit;
  end;
  mDirty := '';
  if AInfo.Dirty then
  begin
    mDirty := TAtlasRuntimeReportStrings.Text(TAtlasRuntimeReportTextId.RuntimeReportBuildDirty);
  end;
  Result := TAtlasRuntimeReportStrings.Fmt(TAtlasRuntimeReportTextId.RuntimeReportBuildInfo, [AInfo.Commit,
    AInfo.Branch, mDirty, AInfo.Date, AInfo.Configuration, AInfo.Platform]);
end;

/// <summary>AText als Zeile in AGroup; nichts bei leerem Text.</summary>
procedure AddLine(const AMessages: IOTAMessageServices; const AGroup: IOTAMessageGroup; const AText: string);
begin
  if AText <> '' then
  begin
    AMessages.AddTitleMessage(AText, AGroup);
  end;
end;

procedure AddFrame(const AMessages: IOTAMessageServices; const AGroup: IOTAMessageGroup;
  const AReport: TAtlasRuntimeReport; const AFrame: TAtlasRuntimeFrame; AIsSite: Boolean);
var
  mLineRef: Pointer;
begin
  if (AFrame.FileName <> '') and (AFrame.Line > 0) then
  begin
    AMessages.AddToolMessage(AFrame.FileName, FrameText(AFrame, AIsSite, AReport.Kind), AReport.Source, AFrame.Line,
      1, nil, mLineRef, AGroup);
  end
  else
  begin
    AddLine(AMessages, AGroup, cFrameIndent + Trim(AFrame.Address + ' ' + AFrame.Module) + '  ' +
      FrameText(AFrame, AIsSite, AReport.Kind));
  end;
end;

function Contains(const AIndexes: TArray<Integer>; AIndex: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  for mIndex in AIndexes do
  begin
    Result := Result or (mIndex = AIndex);
  end;
end;

{ TAtlasIdeRuntimeReportView }

class function TAtlasIdeRuntimeReportView.CurrentIssueStacks: TArray<Integer>;
begin
  Result := TAtlasDebugRuntimeReportSlot.Get.IssueStacks(TAtlasDebugHostSlot.Get.IssueDrafts(), FReport);
end;

class function TAtlasIdeRuntimeReportView.MapStatusText(const AReport: TAtlasRuntimeReport): string;
begin
  // Passt die Map oder fehlt sie ganz (Zeilen mit Debug-Informationen), gibt es nichts zu sagen.
  Result := '';
  if AReport.MapStatus = TAtlasRuntimeMapStatus.Missing then
  begin
    Result := TAtlasRuntimeReportStrings.Fmt(TAtlasRuntimeReportTextId.RuntimeReportMapMissing, [AReport.MapName]);
  end
  else if AReport.MapStatus = TAtlasRuntimeMapStatus.Differs then
  begin
    Result := TAtlasRuntimeReportStrings.Fmt(TAtlasRuntimeReportTextId.RuntimeReportMapDiffers, [AReport.MapName]);
  end;
end;

/// <summary>Aktion der Zeile „Issue anlegen …“ zum Stapel AStack; eigene Routine, damit der Rahmen nichts weiter
/// hält.</summary>
function IssueAction(const AOpen: TProc<Integer>; AStack: Integer): TProc;
begin
  Result :=
    procedure
    begin
      // Der Dialog ist modal: erst öffnen, wenn die Meldungsansicht den Doppelklick verarbeitet hat.
      TAtlasMainThread.Queue(TAtlasFeature.Debugger,
        procedure
        begin
          TAtlasGuard.Run(TAtlasFeature.Debugger,
            procedure
            begin
              AOpen(AStack);
            end);
        end);
    end;
end;

class procedure TAtlasIdeRuntimeReportView.OpenIssue(AStack: Integer);
var
  mBuild: TAtlasRuntimeBuildState;
begin
  // Seit dem Doppelklick kann das Modul abgemeldet worden sein.
  if FGroupName = '' then
  begin
    Exit;
  end;
  mBuild := Default(TAtlasRuntimeBuildState);
  mBuild.Project := FProject;
  mBuild.Platform := FBuild.Platform;
  mBuild.Branch := FBuild.Branch;
  mBuild.Commit := FBuild.Commit;
  TAtlasDebugRuntimeReportSlot.Get.OpenIssue(TAtlasDebugHostSlot.Get.IssueDrafts(), FReport, AStack, mBuild);
end;

class procedure TAtlasIdeRuntimeReportView.AddIssueLine(const AMessages: IOTAMessageServices;
  const AGroup: IOTAMessageGroup; AStack: Integer);
var
  mOpen: TProc<Integer>;
begin
  if not Contains(FIssueStacks, AStack) then
  begin
    Exit;
  end;
  mOpen := OpenIssue;
  AMessages.AddCustomMessage(TAtlasDebugActionMessage.Create(cFrameIndent + TAtlasRuntimeReportStrings.Text(
    TAtlasRuntimeReportTextId.RuntimeReportCreateIssue), IssueAction(mOpen, AStack)) as IOTACustomMessage, AGroup);
end;

class procedure TAtlasIdeRuntimeReportView.AddStacks(const AMessages: IOTAMessageServices;
  const AGroup: IOTAMessageGroup);
var
  mStack, mFrame: Integer;
begin
  for mStack := 0 to High(FReport.Stacks) do
  begin
    if mStack >= cMaxStacks then
    begin
      AddLine(AMessages, AGroup, TAtlasRuntimeReportStrings.Fmt(TAtlasRuntimeReportTextId.RuntimeReportMore,
        [Length(FReport.Stacks) - mStack]));
      Break;
    end;
    AddLine(AMessages, AGroup, StackTitle(FReport, FReport.Stacks[mStack]));
    for mFrame := 0 to High(FReport.Stacks[mStack].Frames) do
    begin
      AddFrame(AMessages, AGroup, FReport, FReport.Stacks[mStack].Frames[mFrame],
        mFrame = FReport.Stacks[mStack].Site);
    end;
    AddIssueLine(AMessages, AGroup, mStack);
  end;
end;

class procedure TAtlasIdeRuntimeReportView.FillGroup(const AMessages: IOTAMessageServices;
  const AGroup: IOTAMessageGroup);
begin
  AMessages.ClearMessageGroup(AGroup);
  AddLine(AMessages, AGroup, ReportTitle(FReport));
  AddLine(AMessages, AGroup, MapStatusText(FReport));
  AddLine(AMessages, AGroup, BuildText(FBuild));
  AddStacks(AMessages, AGroup);
  // Bericht ohne Stapel (nur die Meldung der Exception): eine Zeile für den ganzen Bericht.
  AddIssueLine(AMessages, AGroup, -1);
  AddLine(AMessages, AGroup, TAtlasRuntimeReportStrings.Fmt(TAtlasRuntimeReportTextId.RuntimeReportMarked,
    [FReport.Diagnostics]));
end;

class procedure TAtlasIdeRuntimeReportView.Show(const AReport: TAtlasRuntimeReport; const AProject: string);
var
  mMessages: IOTAMessageServices;
  mGroup: IOTAMessageGroup;
begin
  if not Supports(BorlandIDEServices, IOTAMessageServices, mMessages) then
  begin
    Exit;
  end;
  FReport := AReport;
  FProject := AProject;
  FBuild := TAtlasSourceInfoProjects.ReadInclude(AProject, TAtlasSettings.Current.BuildSourceInfoFile);
  if FGroupName = '' then
  begin
    FGroupName := TAtlasRuntimeReportStrings.Text(TAtlasRuntimeReportTextId.RuntimeReportTab);
  end;
  FIssueStacks := CurrentIssueStacks;
  mGroup := TAtlasDebugHostSlot.Get.MessageGroup(mMessages, FGroupName);
  FillGroup(mMessages, mGroup);
  mMessages.ShowMessageView(mGroup);
end;

class procedure TAtlasIdeRuntimeReportView.Refresh;
var
  mMessages: IOTAMessageServices;
  mGroup: IOTAMessageGroup;
  mStacks: TArray<Integer>;
begin
  if (FGroupName = '') or IdeClosing or not Supports(BorlandIDEServices, IOTAMessageServices, mMessages) then
  begin
    Exit;
  end;
  mStacks := CurrentIssueStacks;
  // Alle Zeilen kommen und gehen mit dem Anbieter; an der Auswahl der Stapel ändert sich sonst nichts.
  if Length(mStacks) = Length(FIssueStacks) then
  begin
    Exit;
  end;
  mGroup := mMessages.GetGroup(FGroupName);
  if mGroup = nil then
  begin
    // Der Benutzer hat das Register geschlossen.
    FGroupName := '';
    Exit;
  end;
  FIssueStacks := mStacks;
  FillGroup(mMessages, mGroup);
end;

class procedure TAtlasIdeRuntimeReportView.Release;
var
  mMessages: IOTAMessageServices;
  mGroup: IOTAMessageGroup;
  mName: string;
begin
  mName := FGroupName;
  FGroupName := '';
  FReport := Default(TAtlasRuntimeReport);
  FIssueStacks := nil;
  if (mName = '') or IdeClosing or not Supports(BorlandIDEServices, IOTAMessageServices, mMessages) then
  begin
    Exit;
  end;
  mGroup := mMessages.GetGroup(mName);
  if mGroup <> nil then
  begin
    mMessages.RemoveMessageGroup(mGroup);
  end;
end;

end.
