/// <summary>Neu starten mit einem Griff (#872) in der IDE: Beenden, Bauen, Starten und Rückkehr zur Stelle, ein
/// Schritt je Takt.</summary>
/// <remarks>
/// Ablauf nach TAtlasRestartRun, ein Schritt je Takt (cIntervalMs), damit die IDE zwischen Beenden, Bauen und Starten
/// ihre eigenen Ereignisse abarbeitet:
/// - Beenden (nur bei laufender Sitzung): IOTAProcess.Terminate ohne
///   Rückfrage; fertig mit dem Ende der Sitzung (TAtlasIdeDebugSession),
///   höchstens cStopMs.
/// - Bauen (nur, wenn IOTAProjectBuilder.ShouldBuild): BuildProject(cmOTAMake);
///   ein Fehler bricht ab, die Meldungen der IDE zeigen ihn.
/// - Starten: in der laufenden Sitzung abgeschaltete Haltepunkte wieder an
///   (debug.restart.reenableBreakpoints), dann die Aktion „Start“ der IDE (F9) mit dem
///   aktiven Startprofil (#575); fertig mit dem Start der Sitzung, höchstens
///   cStartMs.
/// - Zurück zur Stelle: Datei und Cursor vor dem Neustart.
/// Eine Leiste (TAtlasStepsBar) zeigt die Schritte mit Dauer und verschwindet
/// cDoneMs nach dem Ende. Läuft kein Programm, startet der Befehl wie F9.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.Restart;

interface

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.Restart,
  Atlas.IDE.Debugger.Debug.Hosting.Listener,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.Pace,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.StepsBar;

type
  TAtlasIdeDebugRestart = class
  public const
    cIntervalMs = 100;
    cStopMs = 10000;
    cStartMs = 60000;
    cDoneMs = 3000;
  private type
    TListener = class(TAtlasDebugListener)
    public
      procedure DebugStarted; override;
      procedure DebugEnded; override;
    end;
  private class var
    FListener: IAtlasDebugListener;
    FPace: TAtlasIdeDebugPace;
    FBar: TAtlasStepsBar;
    FMessage: TProc<string>;
    FRun: IAtlasRestartRun;
    /// <summary>Der laufende Schritt ist abgeschlossen; der nächste Takt beginnt den folgenden.</summary>
    FStepDone: Boolean;
    FStepAt: UInt64;
    FDoneAt: UInt64;
    FFileName: string;
    FLine: Integer;
    FColumn: Integer;
    FEnabledAtStart: TArray<string>;
    FReenable: TArray<string>;
    /// <summary>Schreibt AText in die Meldungsansicht.</summary>
    class procedure Say(const AText: string); static;
    /// <summary>Takt: nächsten Schritt beginnen oder bei Zeitüberschreitung abbrechen; nach dem Ende die Leiste kurz
    /// stehen lassen.</summary>
    class procedure Tick; static;
    /// <summary>Beginnt den nächsten Schritt; am Ende Abschluss.</summary>
    class procedure Next; static;
    /// <summary>Führt den Schritt AStep aus.</summary>
    class procedure RunStep(AStep: TAtlasRestartStep); static;
    /// <summary>Bricht den Ablauf mit der Meldung AText ab.</summary>
    class procedure Fail(const AText: string); static;
    /// <summary>Ablauf beendet: Leiste mit dem Ergebnis zeigen.</summary>
    class procedure Finished; static;
    /// <summary>Zeigt die Leiste mit den Schritten und ihrem Stand.</summary>
    class procedure ShowBar; static;
    /// <summary>Merkt Datei und Stelle der Schreibmarke im aktiven Editor.</summary>
    class procedure RememberPlace; static;
    /// <summary>Kehrt zur gemerkten Stelle zurück.</summary>
    class procedure ReturnToPlace; static;
    /// <summary>Beendet den laufenden Prozess; ohne Prozess ist der Schritt gleich erledigt.</summary>
    class procedure Stop; static;
    /// <summary>Baut das aktive Projekt (Make); sonst Abbruch.</summary>
    class procedure Build; static;
    /// <summary>Schaltet gemerkte Haltepunkte wieder ein und startet das Programm.</summary>
    class procedure StartProgram; static;
    /// <summary>Schlüssel der Haltepunkte im Quelltext, die ein- (AEnabled) bzw. ausgeschaltet sind.</summary>
    class function BreakpointKeys(AEnabled: Boolean): TArray<string>; static;
    /// <summary>Schaltet die gemerkten Haltepunkte wieder ein; Ergebnis: Anzahl.</summary>
    class function ReenableBreakpoints: Integer; static;
  public
    /// <summary>Teil starten; AMessage schreibt eine Zeile in die Meldungsansicht.</summary>
    class procedure Start(const AMessage: TProc<string>); static;
    /// <summary>Beendet den Teil: Beobachter abmelden, Takt und Leiste freigeben.</summary>
    class procedure Release; static;
    /// <summary>Teil gestartet?</summary>
    class function Started: Boolean; static;
    /// <summary>Übernimmt die Farben des IDE-Themas in die Leiste.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Befehl Atlas.DebugRestart.</summary>
    class procedure Execute; static;
  end;

implementation

uses
  System.Classes,
  System.Types,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Vcl.Popup.Window,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.UnavailableFixes,
  Atlas.IDE.Debugger.Debug.Hosting.SessionTexts,
  Atlas.Plugin.Calls.Optional,
  Atlas.ToolsApi.Debugger.Services,
  Atlas.IDE.Debugger.Debug.Hosting.RunLogic;

const
  /// <summary>Zeichen hinter fertigen bzw. gescheiterten Schritten.</summary>
  cDoneMark = '✓';
  cFailedMark = '✗';

{ TAtlasIdeDebugRestart.TListener }

procedure TAtlasIdeDebugRestart.TListener.DebugStarted;
begin
  // Stand der Haltepunkte beim Start: für debug.restart.reenableBreakpoints.
  FEnabledAtStart := TAtlasIdeDebugRestart.BreakpointKeys(True);
  if (FRun <> nil) and FRun.Running and (FRun.Current = TAtlasRestartStep.Start) then
  begin
    FStepDone := True;
  end;
end;

procedure TAtlasIdeDebugRestart.TListener.DebugEnded;
begin
  if (FRun <> nil) and FRun.Running and (FRun.Current = TAtlasRestartStep.Stop) then
  begin
    FStepDone := True;
  end;
end;

{ TAtlasIdeDebugRestart }

class procedure TAtlasIdeDebugRestart.Say(const AText: string);
begin
  TAtlasCalls.Send(FMessage, AText);
end;

class procedure TAtlasIdeDebugRestart.Tick;
begin
  if FRun = nil then
  begin
    FPace.Timer.Enabled := False;
    Exit;
  end;
  if not FRun.Running then
  begin
    // Leiste nach dem Ende noch kurz stehen lassen.
    if (FDoneAt > 0) and (TThread.GetTickCount64 - FDoneAt >= cDoneMs) then
    begin
      FPace.Timer.Enabled := False;
      if FBar <> nil then
      begin
        FBar.Dismiss;
      end;
    end;
    Exit;
  end;
  if FStepDone then
  begin
    Next;
  end
  else if (FRun.Current = TAtlasRestartStep.Stop) and (TThread.GetTickCount64 - FStepAt > cStopMs) then
  begin
    Fail(TAtlasSessionStrings.Text(TAtlasSessionTextId.RestartFailedStop));
  end
  else if (FRun.Current = TAtlasRestartStep.Start) and (TThread.GetTickCount64 - FStepAt > cStartMs) then
  begin
    Fail(TAtlasSessionStrings.Text(TAtlasSessionTextId.RestartFailedStart));
  end;
end;

class procedure TAtlasIdeDebugRestart.Next;
var
  mStep: TAtlasRestartStep;
begin
  FStepDone := False;
  if not FRun.Advance(TThread.GetTickCount64, mStep) then
  begin
    Finished;
    Exit;
  end;
  FStepAt := TThread.GetTickCount64;
  ShowBar;
  RunStep(mStep);
end;

class procedure TAtlasIdeDebugRestart.RunStep(AStep: TAtlasRestartStep);
begin
  case AStep of
    TAtlasRestartStep.Stop:
      Stop;
    TAtlasRestartStep.Build:
      Build;
    TAtlasRestartStep.Start:
      StartProgram;
    TAtlasRestartStep.Return:
      begin
        ReturnToPlace;
        FRun.Finish(True, TThread.GetTickCount64);
        Finished;
      end;
  end;
end;

class procedure TAtlasIdeDebugRestart.Fail(const AText: string);
begin
  FRun.Finish(False, TThread.GetTickCount64);
  Say(AText);
  Finished;
end;

class procedure TAtlasIdeDebugRestart.Finished;
begin
  FDoneAt := TThread.GetTickCount64;
  ShowBar;
end;

class procedure TAtlasIdeDebugRestart.ShowBar;
var
  mCaptions: TAtlasRestartCaptions;
  mPoint: TPoint;
begin
  mCaptions[TAtlasRestartStep.Stop] := TAtlasSessionStrings.Text(TAtlasSessionTextId.RestartStop);
  mCaptions[TAtlasRestartStep.Build] := TAtlasSessionStrings.Text(TAtlasSessionTextId.RestartBuild);
  mCaptions[TAtlasRestartStep.Start] := TAtlasSessionStrings.Text(TAtlasSessionTextId.RestartStart);
  mCaptions[TAtlasRestartStep.Return] := TAtlasSessionStrings.Text(TAtlasSessionTextId.RestartReturn);
  if FBar = nil then
  begin
    FBar := TAtlasStepsBar.Create(nil);
  end;
  mPoint := TAtlasStepsBar.ActiveCorner;
  FBar.Colors := TAtlasIdeStyle.Colors;
  FBar.SetScaling(TAtlasPopupWindow.MonitorPPI(mPoint), 1, '', 10);
  FBar.ShowSteps(TAtlasSessionStrings.Text(TAtlasSessionTextId.RestartTitle), FRun.Text(mCaptions, cDoneMark,
    cFailedMark), mPoint);
end;

class procedure TAtlasIdeDebugRestart.RememberPlace;
var
  mView: IOTAEditView;
begin
  FFileName := '';
  mView := TAtlasEditorBuffer.ActiveView;
  if (mView = nil) or (mView.Buffer = nil) then
  begin
    Exit;
  end;
  FFileName := mView.Buffer.FileName;
  FLine := mView.CursorPos.Line - 1;
  FColumn := mView.CursorPos.Col - 1;
end;

class procedure TAtlasIdeDebugRestart.ReturnToPlace;
begin
  if FFileName <> '' then
  begin
    TAtlasIdeNavigation.GoToLocation(FFileName, FLine, FColumn);
  end;
end;

class procedure TAtlasIdeDebugRestart.Stop;
var
  mProcess: IOTAProcess;
begin
  mProcess := TAtlasIdeDebugSession.Process;
  if mProcess = nil then
  begin
    FStepDone := True;
    Exit;
  end;
  try
    mProcess.Terminate;
  except
    on E: Exception do
    begin
      TAtlasGuard.Log('Debugger: Beenden gescheitert: ' + TAtlasGuard.ErrorText(E)); // german-ok Protokoll
      Fail(TAtlasSessionStrings.Text(TAtlasSessionTextId.RestartFailedStop));
    end;
  end;
end;

class procedure TAtlasIdeDebugRestart.Build;
var
  mProject: IOTAProject;
  mOk: Boolean;
begin
  mProject := GetActiveProject;
  mOk := (mProject <> nil) and (mProject.ProjectBuilder <> nil) and
    mProject.ProjectBuilder.BuildProject(cmOTAMake, True, True);
  if not mOk then
  begin
    Fail(TAtlasSessionStrings.Text(TAtlasSessionTextId.RestartFailedBuild));
    Exit;
  end;
  FStepDone := True;
end;

class procedure TAtlasIdeDebugRestart.StartProgram;
var
  mCount: Integer;
begin
  mCount := ReenableBreakpoints;
  if mCount > 0 then
  begin
    Say(TAtlasSessionStrings.Fmt(TAtlasSessionTextId.RestartReenabled, [mCount]));
  end;
  TAtlasIdeDebugUnavailableFixes.Run(FMessage);
end;

class function TAtlasIdeDebugRestart.BreakpointKeys(AEnabled: Boolean): TArray<string>;
var
  mServices: IOTADebuggerServices;
  mIndex: Integer;
  mBreakpoint: IOTASourceBreakpoint;
begin
  Result := nil;
  mServices := TAtlasIdeDebugger.Services;
  if mServices = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mServices.SourceBkptCount - 1 do
  begin
    mBreakpoint := mServices.SourceBkpts[mIndex];
    if (mBreakpoint <> nil) and (mBreakpoint.Enabled = AEnabled) then
    begin
      Result := Result + [TAtlasDebugRestartSlot.Get.KeyOf(mBreakpoint.FileName, mBreakpoint.LineNumber)];
    end;
  end;
end;

class function TAtlasIdeDebugRestart.ReenableBreakpoints: Integer;
var
  mServices: IOTADebuggerServices;
  mIndex: Integer;
  mBreakpoint: IOTASourceBreakpoint;
  mKey: string;
begin
  Result := 0;
  mServices := TAtlasIdeDebugger.Services;
  if (mServices = nil) or (Length(FReenable) = 0) then
  begin
    Exit;
  end;
  for mIndex := 0 to mServices.SourceBkptCount - 1 do
  begin
    mBreakpoint := mServices.SourceBkpts[mIndex];
    if (mBreakpoint = nil) or mBreakpoint.Enabled then
    begin
      Continue;
    end;
    for mKey in FReenable do
    begin
      if SameText(mKey, TAtlasDebugRestartSlot.Get.KeyOf(mBreakpoint.FileName, mBreakpoint.LineNumber)) then
      begin
        mBreakpoint.Enabled := True;
        Inc(Result);
        Break;
      end;
    end;
  end;
end;

class procedure TAtlasIdeDebugRestart.Start(const AMessage: TProc<string>);
begin
  FMessage := AMessage;
  if FPace = nil then
  begin
    FPace := TAtlasIdeDebugPace.Create(cIntervalMs, Tick);
  end;
  if FListener = nil then
  begin
    FListener := TListener.Create;
    TAtlasIdeDebugSession.AddListener(FListener);
  end;
  TAtlasIdeDebugSession.Start;
end;

class procedure TAtlasIdeDebugRestart.Release;
begin
  if FListener <> nil then
  begin
    TAtlasIdeDebugSession.RemoveListener(FListener);
  end;
  FListener := nil;
  FreeAndNil(FPace);
  FreeAndNil(FBar);
  FRun := nil;
  FMessage := nil;
  FEnabledAtStart := nil;
  FReenable := nil;
end;

class function TAtlasIdeDebugRestart.Started: Boolean;
begin
  Result := FListener <> nil;
end;

class procedure TAtlasIdeDebugRestart.ThemeChanged;
begin
  TAtlasStepsBar.Recolor(FBar, TAtlasIdeStyle.Colors);
end;

class procedure TAtlasIdeDebugRestart.Execute;
var
  mProject: IOTAProject;
  mChanged: Boolean;
begin
  if not Started or ((FRun <> nil) and FRun.Running) then
  begin
    Exit;
  end;
  mProject := GetActiveProject;
  if mProject = nil then
  begin
    Say(TAtlasSessionStrings.Text(TAtlasSessionTextId.RestartNoProject));
    Exit;
  end;
  RememberPlace;
  FReenable := nil;
  if TAtlasDebuggerSettings.Current.DebugRestartReenableBreakpoints then
  begin
    FReenable := TAtlasDebugRestartSlot.Get.ToReenable(TAtlasIdeDebugSession.Active, FEnabledAtStart,
      BreakpointKeys(False));
  end;
  mChanged := (mProject.ProjectBuilder <> nil) and mProject.ProjectBuilder.ShouldBuild;
  FRun := nil;
  FRun := TAtlasDebugRestartSlot.Get.NewRun(TAtlasIdeDebugSession.Active, mChanged);
  FDoneAt := 0;
  FStepDone := True;
  FPace.Timer.Enabled := True;
  Tick;
end;

end.
