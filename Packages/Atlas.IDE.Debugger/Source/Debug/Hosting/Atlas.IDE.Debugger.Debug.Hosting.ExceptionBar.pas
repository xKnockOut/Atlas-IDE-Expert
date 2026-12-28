/// <summary>Exception-Leiste beim Debuggen in der IDE: ersetzt oder ergänzt den Exception-Dialog durch eine Leiste im
/// Editor.</summary>
/// <remarks>
/// Exception-Leiste beim Debuggen (#783) in der IDE. Baut auf dem
/// Exception-Verlauf auf (#517: Klasse und Meldung aus dem Dialog der IDE,
/// Aufrufstapel, Ignorier-Liste) und meldet sich dort als Empfänger jedes
/// aufgenommenen Halts an.
///   - Ersetzen: In Delphi 12 und 13 (TAtlasDebugExceptionBarSlot.Get.KnownIdeVersion)
///     schließt Atlas den erkannten Exception-Dialog über seinen Knopf
///     „Anhalten“; der Prozess bleibt stehen, und statt des Dialogs steht die
///     Leiste oben im Editor. Einen Code-Hook in die IDE (wie GExperts) setzt
///     Atlas nicht: Der Dialog erscheint kurz (bis zu
///     TAtlasIdeExceptionDialog.cIntervalMs), dann schließt Atlas ihn.
///   - Rückfall: unbekannte IDE-Version, Dialog nicht erkannt oder ohne beide
///     Knöpfe, Befehl Atlas.DebugExceptionIdeDialog für die laufende Sitzung:
///     Der Dialog bleibt unverändert; schließt der Benutzer ihn mit
///     „Anhalten“, kommt die Leiste dazu. Bei unbekannter Version steht ein
///     gelber Hinweis im Atlas-Statusfeld.
///   - Leiste: erst wenn kein modales Fenster mehr offen ist und der Prozess
///     noch am selben Halt steht. Atlas springt zur gezeigten Zeile (erste
///     eigene, #578) und markiert sie; die Leiste kommt in das oberste
///     Editorfenster über Brotkrumen und Editorleiste.
///   - Knöpfe: Anhalten (Leiste zu, Prozess bleibt stehen), Fortsetzen,
///     Klasse ignorieren bzw. Nur an dieser Stelle ignorieren (merken, dann
///     fortsetzen), Meldung … (#2549: Regel nach Meldungstext im Dialog;
///     setzt die neue Regel diese Exception fort, geht es weiter), Meldung
///     kopieren. Solange die Leiste im aktiven Fenster
///     steht, gehören F9 (Fortsetzen), F8 und Esc (Anhalten) ihr
///     (TAtlasKeyHook); sonst berührt Atlas keine Taste.
///   - Fortsetzen von anderer Stelle, neuer Halt, Ende der Sitzung schließen
///     die Leiste.
///   - Erklärung (#865): Atlas.IDE.Debugger.Debug.Hosting.AccessViolation reicht über Explain
///     die Erklärung einer Zugriffsverletzung je Halt herein; sie erscheint
///     unter der Meldung, sobald die Leiste für diesen Halt steht. Die Knöpfe
///     der Erklärung meldet die Leiste an SetExplanationHandler.
///   - Bekannte Fehler (#2460): Atlas.IDE.Debugger.Debug.Hosting.KnownErrors reicht über Known
///     die Treffer aus dem Tracker je Halt herein, wie die Erklärung; ihre
///     Knöpfe meldet die Leiste an SetKnownHandler.
/// Ohne debug.exceptionBanner ist nichts angemeldet, der Dialog der IDE bleibt
/// unverändert. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ExceptionBar;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Atlas.Plugin.Status.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.Listener,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.ToolsApi.Keys.Hook,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.Exceptions,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionBarView,
  Atlas.IDE.Debugger.Debug.Contract.Exceptions;

type
  TAtlasIdeDebugExceptionBar = class
  public const
    cStatusId = 'atlas.debug.exceptionBanner';
    cStatusOrder = 85;
    /// <summary>So lange wartet Atlas höchstens, bis der Dialog zu ist.</summary>
    cShowWaitMs = 120000;
    cIntervalMs = 100;
    cKeyPriority = 30;
  private type
    TListener = class(TAtlasDebugListener)
    public
      procedure DebugStarted; override;
      procedure DebugResumed; override;
      procedure DebugEnded; override;
    end;
    TKeys = class(TAtlasKeyClient)
    protected
      function WantsKey(AKey: Word; AShift: TShiftState): Boolean; override;
      procedure HandleKey(AKey: Word; AShift: TShiftState); override;
    end;
    /// <summary>Zeitgeber und Freigabe-Meldung der Leiste (das Editorfenster kann vorher gehen).</summary>
    TWatcher = class(TComponent)
    protected
      procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    public
      /// <summary>Zeitgeber: prüft, ob die Leiste jetzt erscheinen kann.</summary>
      procedure Tick(Sender: TObject);
    end;
    /// <summary>Inhalte anderer Teile für einen Halt und die Empfänger ihrer Knöpfe.</summary>
    TExtras = record
      Explanation: TAtlasDebugBannerExplanation;
      ExplanationStop: Integer;
      ExplanationHandler: TProc<TAtlasDebugBarAction>;
      Known: TAtlasDebugBannerKnown;
      KnownStop: Integer;
      KnownHandler: TProc<TAtlasDebugBarAction>;
    end;
  private class var
    FListener: IAtlasDebugListener;
    FHandler: Integer;
    FKeys: TKeys;
    FWatcher: TWatcher;
    FTimer: TTimer;
    FBar: TAtlasDebugExceptionBar;
    FMessage: TProc<string>;
    FRegistry: IAtlasStatusRegistry;
    FStatusRef: IAtlasStatusItem;
    /// <summary>Befehl Atlas.DebugExceptionIdeDialog: in dieser Sitzung den Dialog der IDE lassen.</summary>
    FIdeDialog: Boolean;
    FPending: TAtlasDebugExceptionStop;
    FHasPending: Boolean;
    FPendingSince: UInt64;
    FQuiet: Integer;
    FShown: TAtlasDebugException;
    FShownInfo: TAtlasDebugBannerInfo;
    FShownStop: Integer;
    /// <summary>Was andere Teile je Halt hereinreichen: Erklärung (#865) und bekannte Fehler (#2460).</summary>
    FExtras: TExtras;
    /// <summary>Neuer Exception-Halt AStop: schließt bei Bedarf den Dialog der IDE und merkt den Halt für die Leiste
    /// vor.</summary>
    class procedure ExceptionTaken(const AStop: TAtlasDebugExceptionStop); static;
    /// <summary>Zeigt die vorgemerkte Leiste, sobald kein Dialog mehr offen ist; verwirft sie bei neuem Halt oder zu
    /// langem Warten.</summary>
    class procedure CheckShow; static;
    /// <summary>Zeigt die Leiste zum vorgemerkten Halt über dem obersten Editor.</summary>
    class procedure ShowBar; static;
    /// <summary>Leiste in AHost anlegen bzw. aus einem anderen Editorfenster herüberholen.</summary>
    class procedure EnsureBar(AHost: TWinControl); static;
    /// <summary>Führt den Knopf AAction der Leiste aus.</summary>
    class procedure RunAction(AAction: TAtlasDebugBarAction); static;
    /// <summary>Schließt die Leiste und lässt das Programm weiterlaufen.</summary>
    class procedure ResumeProcess; static;
    /// <summary>Elternfenster des obersten Editors; nil ohne.</summary>
    class function HostOfTopEditor: TWinControl; static;
    /// <summary>Zeigt den Hinweis in der Statusleiste, wenn die Leiste in dieser IDE-Version nur als Rückfall
    /// wirkt.</summary>
    class procedure UpdateStatus; static;
  public
    /// <summary>Startet die Leiste mit der Meldungsausgabe AMessage und der Statusleiste ARegistry.</summary>
    class procedure Start(const AMessage: TProc<string>; const ARegistry: IAtlasStatusRegistry); static;
    /// <summary>Verbirgt die Leiste, meldet ab und gibt alles frei.</summary>
    class procedure Release; static;
    /// <summary>Ist die Leiste gestartet?</summary>
    class function Started: Boolean; static;
    /// <summary>Wendet die Einstellungen an; ausgeschaltet wird die Leiste verborgen.</summary>
    class procedure ApplySettings; static;
    /// <summary>Übernimmt die Farben des IDE-Themas.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Leiste schließen; der Prozess bleibt, wie er ist.</summary>
    class procedure Hide; static;
    /// <summary>Befehl Atlas.DebugExceptionIdeDialog: bis zum Ende der Sitzung den Dialog der IDE zeigen bzw.
    /// wieder ersetzen.</summary>
    class procedure ToggleIdeDialog; static;
    /// <summary>Kennt Atlas die IDE-Version, für die es übersetzt ist?</summary>
    class function KnownVersion: Boolean; static;
    /// <summary>Ist die Leiste zu sehen?</summary>
    class function Visible: Boolean; static;
    /// <summary>Erklärung für den Halt AStop (#865); erscheint, sobald die Leiste für ihn steht.</summary>
    class procedure Explain(AStop: Integer; const AExplanation: TAtlasDebugBannerExplanation); static;
    /// <summary>Steht die Leiste für AStop oder kommt sie gleich (Dialog noch offen)?</summary>
    class function Covers(AStop: Integer): Boolean; static;
    /// <summary>Empfänger der Knöpfe der Erklärung (Wo zugewiesen, Auswerten, Erklärung kopieren); nil = keiner.
    /// </summary>
    class procedure SetExplanationHandler(const AHandler: TProc<TAtlasDebugBarAction>); static;
    /// <summary>Bekannte Fehler für den Halt AStop (#2460); erscheinen, sobald die Leiste für ihn steht.</summary>
    class procedure Known(AStop: Integer; const AKnown: TAtlasDebugBannerKnown); static;
    /// <summary>Empfänger der Knöpfe zu bekannten Fehlern (Known*); nil = keiner.</summary>
    class procedure SetKnownHandler(const AHandler: TProc<TAtlasDebugBarAction>); static;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
  Atlas.Plugin.Status.Registry,
  Winapi.Windows,
  Vcl.Forms,
  Vcl.Clipbrd,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Editor.Windows,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Base.Foundation.DebugStop,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionRules,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionsTexts,
  Atlas.IDE.Debugger.Debug.Hosting.Host;

/// <summary>Bietet ein Modul „Test daraus anlegen …“ an (#1873)?</summary>
function CreateTestOffered: Boolean;
begin
  Result := TAtlasDebugHostSlot.Get.CommandOffered(cAtlasTestFromDebugStopCommand);
end;

/// <summary>Knopf „Meldung …“ (#2549): Einstellung an und eine Meldung da.</summary>
function MessageRuleOffered(const AInfo: TAtlasDebugBannerInfo): Boolean;
begin
  Result := TAtlasDebuggerSettings.Current.DebugExceptionMessageRules and (Trim(AInfo.Message) <> '');
end;

/// <summary>Knopf an seinen Empfänger weitergeben (Erklärung oder bekannte Fehler); ohne Empfänger nichts.</summary>
procedure PassOn(const AHandler: TProc<TAtlasDebugBarAction>; AAction: TAtlasDebugBarAction);
begin
  if Assigned(AHandler) then
  begin
    AHandler(AAction);
  end;
end;

/// <summary>Ort des Halts im Editor zeigen, wenn er bekannt ist.</summary>
procedure OpenLocation(const AInfo: TAtlasDebugBannerInfo);
begin
  if AInfo.HasLocation then
  begin
    TAtlasIdeNavigation.MarkLine(AInfo.FileName, AInfo.Line - 1);
  end;
end;

{ TAtlasIdeDebugExceptionBar.TListener }

procedure TAtlasIdeDebugExceptionBar.TListener.DebugStarted;
begin
  // Neue Sitzung: wieder ersetzen (der Befehl gilt nur für eine Sitzung).
  FIdeDialog := False;
  FHasPending := False;
  Hide;
end;

procedure TAtlasIdeDebugExceptionBar.TListener.DebugResumed;
begin
  FHasPending := False;
  Hide;
end;

procedure TAtlasIdeDebugExceptionBar.TListener.DebugEnded;
begin
  FHasPending := False;
  Hide;
end;

{ TAtlasIdeDebugExceptionBar.TKeys }

function TAtlasIdeDebugExceptionBar.TKeys.WantsKey(AKey: Word; AShift: TShiftState): Boolean;
begin
  Result := (FBar <> nil) and FBar.Visible and (AShift = []) and
    (TAtlasDebugExceptionBarSlot.Get.BarKeyOf(AKey) <> TAtlasBarKey.None) and
    (Screen.ActiveCustomForm <> nil) and (Screen.ActiveCustomForm = GetParentForm(FBar));
end;

procedure TAtlasIdeDebugExceptionBar.TKeys.HandleKey(AKey: Word; AShift: TShiftState);
begin
  if FBar = nil then
  begin
    Exit;
  end;
  if TAtlasDebugExceptionBarSlot.Get.BarKeyOf(AKey) = TAtlasBarKey.Continue then
  begin
    FBar.Trigger(TAtlasDebugBarAction.Continue);
  end
  else
  begin
    FBar.Trigger(TAtlasDebugBarAction.BreakHere);
  end;
end;

{ TAtlasIdeDebugExceptionBar.TWatcher }

procedure TAtlasIdeDebugExceptionBar.TWatcher.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);
  if (Operation = opRemove) and (AComponent = FBar) then
  begin
    FBar := nil;
    if (FKeys <> nil) and TAtlasKeyHook.Contains(FKeys) then
    begin
      TAtlasKeyHook.Remove(FKeys);
    end;
  end;
end;

procedure TAtlasIdeDebugExceptionBar.TWatcher.Tick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, TAtlasIdeDebugExceptionBar.CheckShow);
end;

{ TAtlasIdeDebugExceptionBar }

class procedure TAtlasIdeDebugExceptionBar.ExceptionTaken(const AStop: TAtlasDebugExceptionStop);
var
  mMode: TAtlasDebugBannerMode;
begin
  Hide;
  FHasPending := False;
  if AStop.Continued or not TAtlasDebuggerSettings.Current.DebugExceptionBanner then
  begin
    Exit;
  end;
  mMode := TAtlasDebugExceptionBarSlot.Get.BannerMode(True, KnownVersion, FIdeDialog, AStop.Dialog);
  if mMode = TAtlasDebugBannerMode.Off then
  begin
    Exit;
  end;
  // Ersetzen: Dialog mit „Anhalten“ schließen; geht das nicht mehr (schon zu), wie im Rückfall.
  if (mMode = TAtlasDebugBannerMode.Replace) and not TAtlasIdeDebugExceptions.BreakDialog then
  begin
    TAtlasGuard.Log('Exception-Leiste: Dialog der IDE ließ sich nicht schließen; Leiste danach');
  end;
  FPending := AStop;
  FHasPending := True;
  FPendingSince := TThread.GetTickCount64;
  FQuiet := 0;
  FTimer.Enabled := True;
end;

class procedure TAtlasIdeDebugExceptionBar.CheckShow;
begin
  // Weitergelaufen, neuer Halt, Sitzung zu oder zu lange gewartet: keine Leiste. Erst wenn kein Dialog mehr
  // offen ist und die IDE ihren Ort gezeigt hat (zwei ruhige Takte).
  case TAtlasDebugExceptionBarSlot.Get.WaitStep(FHasPending and (TAtlasIdeDebugSession.StopCount = FPending.Stop) and
    (TAtlasIdeDebugSession.StoppedThread <> nil), TThread.GetTickCount64 - FPendingSince, cShowWaitMs,
    Application.ModalLevel > 0, FQuiet) of
    TAtlasBarWait.Drop:
      begin
        FTimer.Enabled := False;
        FHasPending := False;
        Exit;
      end;
    TAtlasBarWait.Wait:
      Exit;
    TAtlasBarWait.Go: ;
  end;
  FTimer.Enabled := False;
  FHasPending := False;
  ShowBar;
end;

class procedure TAtlasIdeDebugExceptionBar.ShowBar;
var
  mFound: TAtlasDebugException;
  mHost: TWinControl;
begin
  FShown := FPending.Exception;
  // Zähler aus dem Verlauf (gleiche Klasse an gleicher Stelle in dieser Sitzung).
  if (TAtlasIdeDebugExceptions.History <> nil) and
    TAtlasIdeDebugExceptions.History.TryFind(TAtlasDebugExceptionsSlot.Get.ExceptionKey(FShown), mFound) then
  begin
    FShown.Count := mFound.Count;
  end;
  FShownInfo := TAtlasDebugExceptionBarSlot.Get.BannerInfo(FShown, TAtlasDebuggerSettings.Current.DebugJustMyCode,
    TAtlasIdeDebugSession.LaunchProject, TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsThread),
    TAtlasDebuggerSettings.Current.DebugExceptionBannerIgnoreAtLocation);
  FShownInfo.CanCreateTest := CreateTestOffered;
  FShownInfo.CanMessageRule := MessageRuleOffered(FShownInfo);
  // Zur gezeigten Zeile und markieren; öffnet die Unit im obersten Editorfenster.
  if FShownInfo.HasLocation then
  begin
    TAtlasIdeNavigation.MarkLine(FShownInfo.FileName, FShownInfo.Line - 1);
  end;
  mHost := HostOfTopEditor;
  if mHost = nil then
  begin
    TAtlasGuard.Log('Exception-Leiste: kein Editorfenster; nur der Verlauf zeigt die Exception');
    Exit;
  end;
  EnsureBar(mHost);
  FBar.SetColors(TAtlasIdeStyle.Colors);
  FBar.SetInfo(FShownInfo);
  FShownStop := FPending.Stop;
  // Erklärung einer Zugriffsverletzung nur für diesen Halt (#865).
  if FExtras.ExplanationStop = FShownStop then
  begin
    FBar.SetExplanation(FExtras.Explanation);
  end
  else
  begin
    FBar.SetExplanation(Default(TAtlasDebugBannerExplanation));
  end;
  if FExtras.KnownStop = FShownStop then
  begin
    FBar.SetKnown(FExtras.Known);
  end
  else
  begin
    FBar.SetKnown(Default(TAtlasDebugBannerKnown));
  end;
  FBar.Top := 0;
  FBar.Visible := True;
  if not TAtlasKeyHook.Contains(FKeys) then
  begin
    TAtlasKeyHook.Add(FKeys);
  end;
end;

class procedure TAtlasIdeDebugExceptionBar.EnsureBar(AHost: TWinControl);
begin
  if (FBar <> nil) and (FBar.Parent <> AHost) then
  begin
    FreeAndNil(FBar);
  end;
  if FBar <> nil then
  begin
    Exit;
  end;
  FBar := TAtlasDebugExceptionBar.Create(nil);
  FBar.FreeNotification(FWatcher);
  FBar.OnAction :=
    procedure(AAction: TAtlasDebugBarAction)
    begin
      TAtlasGuard.Run(TAtlasFeature.Debugger,
        procedure
        begin
          RunAction(AAction);
        end);
    end;
  // Ganz oben, über Brotkrumen und Editorleiste (alTop ordnet nach Top).
  FBar.Align := alNone;
  FBar.Top := 0;
  FBar.Align := alTop;
  FBar.Parent := AHost;
end;

class procedure TAtlasIdeDebugExceptionBar.RunAction(AAction: TAtlasDebugBarAction);
begin
  case AAction of
    TAtlasDebugBarAction.BreakHere:
      Hide;
    TAtlasDebugBarAction.Continue:
      ResumeProcess;
    TAtlasDebugBarAction.IgnoreClass:
      begin
        TAtlasIdeDebugExceptions.IgnoreClass(FShownInfo.ExceptionClass);
        ResumeProcess;
      end;
    TAtlasDebugBarAction.IgnoreLocation:
      begin
        // Mit debug.exceptionRules als Regel für die erste eigene Methode (#838), sonst Datei und Zeile.
        if not TAtlasIdeExceptionRules.IgnoreHere(FShownInfo.ExceptionClass, FShown.Frames) then
        begin
          TAtlasIdeDebugExceptions.IgnoreLocation(TAtlasIdeDebugSession.LaunchProject, FShownInfo.ExceptionClass,
            FShownInfo.FileName, FShownInfo.Line);
        end;
        ResumeProcess;
      end;
    TAtlasDebugBarAction.Copy:
      Clipboard.AsText := TAtlasDebugExceptionsSlot.Get.ExceptionCopyText(FShown);
    TAtlasDebugBarAction.Open:
      OpenLocation(FShownInfo);
    TAtlasDebugBarAction.WhereAssigned, TAtlasDebugBarAction.Evaluate, TAtlasDebugBarAction.CopyExplanation:
      PassOn(FExtras.ExplanationHandler, AAction);
    TAtlasDebugBarAction.CreateTest:
      TAtlasDebugHostSlot.Get.ExecuteCommand(cAtlasTestFromDebugStopCommand);
    TAtlasDebugBarAction.MessageRule:
      if TAtlasIdeExceptionRules.AskMessageRule(FShown, True) then
      begin
        ResumeProcess;
      end;
    TAtlasDebugBarAction.KnownOpen, TAtlasDebugBarAction.KnownComment, TAtlasDebugBarAction.KnownReopen,
    TAtlasDebugBarAction.KnownNew:
      PassOn(FExtras.KnownHandler, AAction);
    TAtlasDebugBarAction.None: ;
  end;
end;

class procedure TAtlasIdeDebugExceptionBar.ResumeProcess;
begin
  Hide;
  if not TAtlasIdeDebugSession.Resume then
  begin
    TAtlasGuard.Log('Exception-Leiste: Fortsetzen ging nicht, der Prozess steht nicht mehr');
  end;
end;

class function TAtlasIdeDebugExceptionBar.HostOfTopEditor: TWinControl;
var
  mEditor: TWinControl;
begin
  Result := nil;
  mEditor := TAtlasIdeEditorWindows.TopEditor;
  if (mEditor <> nil) and (mEditor.Parent <> nil) then
  begin
    Result := mEditor.Parent;
  end;
end;

class procedure TAtlasIdeDebugExceptionBar.UpdateStatus;
var
  mLine: TAtlasStatusLine;
begin
  if FRegistry = nil then
  begin
    Exit;
  end;
  if KnownVersion or not TAtlasDebuggerSettings.Current.DebugExceptionBanner then
  begin
    if FStatusRef <> nil then
    begin
      FRegistry.Remove(cStatusId);
    end;
    FStatusRef := nil;
    Exit;
  end;
  if FStatusRef <> nil then
  begin
    Exit;
  end;
  mLine := TAtlasStatusLine.Create(FRegistry, cStatusId, cStatusOrder);
  FStatusRef := mLine;
  // Gelb: Die Einstellung ist an, wirkt aber nur als Rückfall.
  mLine.Update(TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugBannerUnknownVersion), TAtlasStatusState.Yellow,
    TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugBannerUnknownVersionSummary));
  FRegistry.Add(FStatusRef);
end;

class procedure TAtlasIdeDebugExceptionBar.Start(const AMessage: TProc<string>;
  const ARegistry: IAtlasStatusRegistry);
begin
  FMessage := AMessage;
  FRegistry := ARegistry;
  if FWatcher = nil then
  begin
    FWatcher := TWatcher.Create(nil);
  end;
  if FTimer = nil then
  begin
    FTimer := TTimer.Create(nil);
    FTimer.Enabled := False;
    FTimer.Interval := cIntervalMs;
    FTimer.OnTimer := FWatcher.Tick;
  end;
  if FKeys = nil then
  begin
    FKeys := TKeys.Create(cKeyPriority);
  end;
  if FHandler = 0 then
  begin
    FHandler := TAtlasIdeDebugExceptions.AddExceptionHandler(ExceptionTaken);
  end;
  // Ersetzt die Leiste den Dialog, darf er gar nicht erst sichtbar werden (kein Aufblitzen).
  TAtlasIdeDebugExceptions.SetDialogMayHide(
    function(const AScan: TAtlasDebugDialogScan): Boolean
    begin
      Result := TAtlasDebuggerSettings.Current.DebugExceptionBanner and
        (TAtlasDebugExceptionBarSlot.Get.BannerMode(True, KnownVersion, FIdeDialog,
          AScan) = TAtlasDebugBannerMode.Replace);
    end);
  if FListener = nil then
  begin
    FListener := TListener.Create;
    TAtlasIdeDebugSession.AddListener(FListener);
  end;
  TAtlasIdeDebugSession.Start;
  if not KnownVersion then
  begin
    TAtlasGuard.Log(Format('Exception-Leiste: IDE-Version %.1f nicht geprüft; der Dialog der IDE bleibt',
      [CompilerVersion], TFormatSettings.Invariant));
  end;
  UpdateStatus;
end;

class procedure TAtlasIdeDebugExceptionBar.Release;
begin
  Hide;
  FreeAndNil(FBar);
  FHasPending := False;
  if FListener <> nil then
  begin
    TAtlasIdeDebugSession.RemoveListener(FListener);
  end;
  FListener := nil;
  if FHandler <> 0 then
  begin
    TAtlasIdeDebugExceptions.RemoveExceptionHandler(FHandler);
  end;
  FHandler := 0;
  TAtlasIdeDebugExceptions.SetDialogMayHide(nil);
  if (FRegistry <> nil) and (FStatusRef <> nil) then
  begin
    FRegistry.Remove(cStatusId);
  end;
  FStatusRef := nil;
  FRegistry := nil;
  FreeAndNil(FTimer);
  FreeAndNil(FKeys);
  FreeAndNil(FWatcher);
  FShown := Default(TAtlasDebugException);
  FShownInfo := Default(TAtlasDebugBannerInfo);
  FPending := Default(TAtlasDebugExceptionStop);
  // Die Empfänger melden sich selbst ab (SetExplanationHandler, SetKnownHandler mit nil).
  FExtras.Explanation := Default(TAtlasDebugBannerExplanation);
  FExtras.ExplanationStop := 0;
  FExtras.Known := Default(TAtlasDebugBannerKnown);
  FExtras.KnownStop := 0;
  FShownStop := 0;
  FMessage := nil;
end;

class function TAtlasIdeDebugExceptionBar.Started: Boolean;
begin
  Result := FListener <> nil;
end;

class procedure TAtlasIdeDebugExceptionBar.ApplySettings;
begin
  if not TAtlasDebuggerSettings.Current.DebugExceptionBanner then
  begin
    Hide;
  end
  else if FBar <> nil then
  begin
    // debug.exceptionBanner.ignoreAtLocation: Knopf an oder aus.
    FShownInfo.CanIgnoreLocation := TAtlasDebugExceptionBarSlot.Get.BarCanIgnoreLocation(
      TAtlasDebuggerSettings.Current.DebugExceptionBannerIgnoreAtLocation, TAtlasIdeDebugSession.LaunchProject,
      FShownInfo.HasLocation);
    FShownInfo.CanCreateTest := CreateTestOffered;
    FShownInfo.CanMessageRule := MessageRuleOffered(FShownInfo);
    FBar.SetInfo(FShownInfo);
  end;
  UpdateStatus;
end;

class procedure TAtlasIdeDebugExceptionBar.ThemeChanged;
begin
  if FBar <> nil then
  begin
    FBar.SetColors(TAtlasIdeStyle.Colors);
  end;
end;

class procedure TAtlasIdeDebugExceptionBar.Hide;
begin
  if (FKeys <> nil) and TAtlasKeyHook.Contains(FKeys) then
  begin
    TAtlasKeyHook.Remove(FKeys);
  end;
  if FBar <> nil then
  begin
    FBar.Visible := False;
  end;
end;

class procedure TAtlasIdeDebugExceptionBar.ToggleIdeDialog;
begin
  FIdeDialog := not FIdeDialog;
  if Assigned(FMessage) then
  begin
    if FIdeDialog then
    begin
      FMessage(TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugBannerIdeDialogOn));
    end
    else
    begin
      FMessage(TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugBannerIdeDialogOff));
    end;
  end;
end;

class function TAtlasIdeDebugExceptionBar.KnownVersion: Boolean;
begin
  Result := TAtlasDebugExceptionBarSlot.Get.KnownIdeVersion(CompilerVersion);
end;

class function TAtlasIdeDebugExceptionBar.Visible: Boolean;
begin
  Result := (FBar <> nil) and FBar.Visible;
end;

class procedure TAtlasIdeDebugExceptionBar.Explain(AStop: Integer; const AExplanation: TAtlasDebugBannerExplanation);
begin
  FExtras.Explanation := AExplanation;
  FExtras.ExplanationStop := AStop;
  if (FBar <> nil) and FBar.Visible and (FShownStop = AStop) then
  begin
    FBar.SetExplanation(AExplanation);
  end;
end;

class function TAtlasIdeDebugExceptionBar.Covers(AStop: Integer): Boolean;
begin
  Result := Started and TAtlasDebuggerSettings.Current.DebugExceptionBanner and
    TAtlasDebugExceptionBarSlot.Get.Covers(Visible, FShownStop, FHasPending, FPending.Stop, AStop);
end;

class procedure TAtlasIdeDebugExceptionBar.SetExplanationHandler(const AHandler: TProc<TAtlasDebugBarAction>);
begin
  FExtras.ExplanationHandler := AHandler;
end;

class procedure TAtlasIdeDebugExceptionBar.Known(AStop: Integer; const AKnown: TAtlasDebugBannerKnown);
begin
  FExtras.Known := AKnown;
  FExtras.KnownStop := AStop;
  if (FBar <> nil) and FBar.Visible and (FShownStop = AStop) then
  begin
    FBar.SetKnown(AKnown);
  end;
end;

class procedure TAtlasIdeDebugExceptionBar.SetKnownHandler(const AHandler: TProc<TAtlasDebugBarAction>);
begin
  FExtras.KnownHandler := AHandler;
end;

end.
