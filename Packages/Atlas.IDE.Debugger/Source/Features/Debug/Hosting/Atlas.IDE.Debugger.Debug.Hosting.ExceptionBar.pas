/// <summary>Exception-Leiste beim Debuggen in der IDE: ersetzt oder ergänzt den Exception-Dialog durch eine Leiste im
/// Editor (#783).</summary>
/// <remarks>
/// Baut auf dem Exception-Verlauf auf (#517: Klasse und Meldung aus dem Dialog der IDE, Aufrufstapel, Ignorier-Liste)
/// und meldet sich dort als Empfänger jedes aufgenommenen Halts an.
///   - Ersetzen: In Delphi 12 und 13 (TAtlasDebugLogic.StopLogic.ExceptionBar.KnownIdeVersion)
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
  Atlas.IDE.Debugger.Debug.Hosting.Exceptions,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionBarView,
  Atlas.IDE.Debugger.Debug.Contract.Exceptions,
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionRules;

type
  TAtlasIdeDebugExceptionBar = class
  private
    FDebug: TAtlasDebugContext;
    FExceptions: TAtlasIdeDebugExceptions;
    FExceptionRules: TAtlasIdeExceptionRules;
  public const
    cStatusId = 'atlas.debug.exceptionBanner';
    cStatusOrder = 85;
    /// <summary>So lange wartet Atlas höchstens, bis der Dialog zu ist.</summary>
    cShowWaitMs = 120000;
    cIntervalMs = 100;
    cKeyPriority = 30;
  private type
    TListener = class(TAtlasDebugListener)
    private
      FOwner: TAtlasIdeDebugExceptionBar;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeDebugExceptionBar);
      procedure DebugStarted; override;
      procedure DebugResumed; override;
      procedure DebugEnded; override;
    end;
    TKeys = class(TAtlasKeyClient)
    private
      FOwner: TAtlasIdeDebugExceptionBar;
    protected
      function WantsKey(AKey: Word; AShift: TShiftState): Boolean; override;
      procedure HandleKey(AKey: Word; AShift: TShiftState); override;
    public
      /// <summary>Empfänger der Tasten von AOwner mit der Priorität APriority.</summary>
      constructor Create(AOwner: TAtlasIdeDebugExceptionBar; APriority: Integer);
    end;
    /// <summary>Zeitgeber und Freigabe-Meldung der Leiste (das Editorfenster kann vorher gehen).</summary>
    TWatcher = class(TComponent)
    private
      FOwner: TAtlasIdeDebugExceptionBar;
    protected
      procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    public
      /// <summary>Zeitgeber und Freigabe-Meldung für AOwner; AComponentOwner gibt ihn frei, nil ohne.</summary>
      constructor Create(AOwner: TAtlasIdeDebugExceptionBar; AComponentOwner: TComponent); reintroduce;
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
  private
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
    /// <summary>Halt, für den die Leiste noch erscheinen soll.</summary>
    FWaiting: record
      /// <summary>Der Halt.</summary>
      Stop: TAtlasDebugExceptionStop;
      /// <summary>Wartet er noch?</summary>
      Active: Boolean;
      /// <summary>Seit wann er wartet (Ticks).</summary>
      Since: UInt64;
    end;
    FQuiet: Integer;
    /// <summary>Was die Leiste gerade zeigt.</summary>
    FCurrent: record
      /// <summary>Die Exception.</summary>
      Error: TAtlasDebugException;
      /// <summary>Angaben der Leiste zu ihr.</summary>
      Info: TAtlasDebugBannerInfo;
      /// <summary>Nummer des Halts.</summary>
      Stop: Integer;
    end;
    /// <summary>Was andere Teile je Halt hereinreichen: Erklärung (#865) und bekannte Fehler (#2460).</summary>
    FExtras: TExtras;
    /// <summary>Neuer Exception-Halt AStop: schließt bei Bedarf den Dialog der IDE und merkt den Halt für die Leiste
    /// vor.</summary>
    procedure ExceptionTaken(const AStop: TAtlasDebugExceptionStop);
    /// <summary>Zeigt die vorgemerkte Leiste, sobald kein Dialog mehr offen ist; verwirft sie bei neuem Halt oder zu
    /// langem Warten.</summary>
    procedure CheckShow;
    /// <summary>Zeigt die Leiste zum vorgemerkten Halt über dem obersten Editor.</summary>
    procedure ShowBar;
    /// <summary>Leiste in AHost anlegen bzw. aus einem anderen Editorfenster herüberholen.</summary>
    procedure EnsureBar(AHost: TWinControl);
    /// <summary>Führt den Knopf AAction der Leiste aus.</summary>
    procedure RunAction(AAction: TAtlasDebugBarAction);
    /// <summary>Schließt die Leiste und lässt das Programm weiterlaufen.</summary>
    procedure ResumeProcess;
    /// <summary>Elternfenster des obersten Editors; nil ohne.</summary>
    class function HostOfTopEditor: TWinControl; static;
    /// <summary>Zeigt den Hinweis in der Statusleiste, wenn die Leiste in dieser IDE-Version nur als Rückfall
    /// wirkt.</summary>
    procedure UpdateStatus;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext; AExceptions: TAtlasIdeDebugExceptions;
      AExceptionRules: TAtlasIdeExceptionRules);
    /// <summary>Startet die Leiste mit der Meldungsausgabe AMessage und der Statusleiste ARegistry.</summary>
    procedure Start(const AMessage: TProc<string>; const ARegistry: IAtlasStatusRegistry);
    /// <summary>Verbirgt die Leiste, meldet ab und gibt alles frei.</summary>
    procedure Release;
    /// <summary>Ist die Leiste gestartet?</summary>
    function Started: Boolean;
    /// <summary>Wendet die Einstellungen an; ausgeschaltet wird die Leiste verborgen.</summary>
    procedure ApplySettings;
    /// <summary>Übernimmt die Farben des IDE-Themas.</summary>
    procedure ThemeChanged;
    /// <summary>Leiste schließen; der Prozess bleibt, wie er ist.</summary>
    procedure Hide;
    /// <summary>Befehl Atlas.DebugExceptionIdeDialog: bis zum Ende der Sitzung den Dialog der IDE zeigen bzw.
    /// wieder ersetzen.</summary>
    procedure ToggleIdeDialog;
    /// <summary>Kennt Atlas die IDE-Version, für die es übersetzt ist?</summary>
    function KnownVersion: Boolean;
    /// <summary>Ist die Leiste zu sehen?</summary>
    function Visible: Boolean;
    /// <summary>Erklärung für den Halt AStop (#865); erscheint, sobald die Leiste für ihn steht.</summary>
    procedure Explain(AStop: Integer; const AExplanation: TAtlasDebugBannerExplanation);
    /// <summary>Steht die Leiste für AStop oder kommt sie gleich (Dialog noch offen)?</summary>
    function Covers(AStop: Integer): Boolean;
    /// <summary>Empfänger der Knöpfe der Erklärung (Wo zugewiesen, Auswerten, Erklärung kopieren); nil = keiner.
    /// </summary>
    procedure SetExplanationHandler(const AHandler: TProc<TAtlasDebugBarAction>);
    /// <summary>Bekannte Fehler für den Halt AStop (#2460); erscheinen, sobald die Leiste für ihn steht.</summary>
    procedure Known(AStop: Integer; const AKnown: TAtlasDebugBannerKnown);
    /// <summary>Empfänger der Knöpfe zu bekannten Fehlern (Known*); nil = keiner.</summary>
    procedure SetKnownHandler(const AHandler: TProc<TAtlasDebugBarAction>);
  end;

  /// <summary>Basis der Teile, die der Exception-Leiste je Halt etwas hinzufügen (#865, #2460).</summary>
  TAtlasIdeDebugExceptionBarPart = class abstract
  protected
    FDebug: TAtlasDebugContext;
    FExceptionBar: TAtlasIdeDebugExceptionBar;
    FExceptions: TAtlasIdeDebugExceptions;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext; AExceptionBar: TAtlasIdeDebugExceptionBar;
      AExceptions: TAtlasIdeDebugExceptions);
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.Plugin.Status.Registry,
  Winapi.Windows,
  Vcl.Forms,
  Vcl.Clipbrd,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Editor.Windows,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Base.Foundation.DebugStop,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionsTexts;

/// <summary>Bietet ein Modul „Test daraus anlegen …“ an (#1873)?</summary>
function CreateTestOffered(ADebug: TAtlasDebugContext): Boolean;
begin
  Result := ADebug.Host.CommandOffered(cAtlasTestFromDebugStopCommand);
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

constructor TAtlasIdeDebugExceptionBar.TListener.Create(AOwner: TAtlasIdeDebugExceptionBar);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugExceptionBar.TListener.DebugStarted;
begin
  // Neue Sitzung: wieder ersetzen (der Befehl gilt nur für eine Sitzung).
  FOwner.FIdeDialog := False;
  FOwner.FWaiting.Active := False;
  FOwner.Hide;
end;

procedure TAtlasIdeDebugExceptionBar.TListener.DebugResumed;
begin
  FOwner.FWaiting.Active := False;
  FOwner.Hide;
end;

procedure TAtlasIdeDebugExceptionBar.TListener.DebugEnded;
begin
  FOwner.FWaiting.Active := False;
  FOwner.Hide;
end;

{ TAtlasIdeDebugExceptionBar.TKeys }

constructor TAtlasIdeDebugExceptionBar.TKeys.Create(AOwner: TAtlasIdeDebugExceptionBar; APriority: Integer);
begin
  inherited Create(APriority);
  FOwner := AOwner;
end;

function TAtlasIdeDebugExceptionBar.TKeys.WantsKey(AKey: Word; AShift: TShiftState): Boolean;
begin
  Result := (FOwner.FBar <> nil) and FOwner.FBar.Visible and (AShift = []) and
    (FOwner.FDebug.StopLogic.ExceptionBar.BarKeyOf(AKey) <> TAtlasBarKey.None) and
    (Screen.ActiveCustomForm <> nil) and (Screen.ActiveCustomForm = GetParentForm(FOwner.FBar));
end;

procedure TAtlasIdeDebugExceptionBar.TKeys.HandleKey(AKey: Word; AShift: TShiftState);
begin
  if FOwner.FBar = nil then
  begin
    Exit;
  end;
  if FOwner.FDebug.StopLogic.ExceptionBar.BarKeyOf(AKey) = TAtlasBarKey.Continue then
  begin
    FOwner.FBar.Trigger(TAtlasDebugBarAction.Continue);
  end
  else
  begin
    FOwner.FBar.Trigger(TAtlasDebugBarAction.BreakHere);
  end;
end;

{ TAtlasIdeDebugExceptionBar.TWatcher }

constructor TAtlasIdeDebugExceptionBar.TWatcher.Create(AOwner: TAtlasIdeDebugExceptionBar; AComponentOwner: TComponent);
begin
  inherited Create(AComponentOwner);
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugExceptionBar.TWatcher.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);
  if (Operation = opRemove) and (AComponent = FOwner.FBar) then
  begin
    FOwner.FBar := nil;
    if (FOwner.FKeys <> nil) and TAtlasKeyHook.Contains(FOwner.FKeys) then
    begin
      TAtlasKeyHook.Remove(FOwner.FKeys);
    end;
  end;
end;

procedure TAtlasIdeDebugExceptionBar.TWatcher.Tick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FOwner.CheckShow);
end;

{ TAtlasIdeDebugExceptionBar }

constructor TAtlasIdeDebugExceptionBar.Create(ADebug: TAtlasDebugContext; AExceptions: TAtlasIdeDebugExceptions;
  AExceptionRules: TAtlasIdeExceptionRules);
begin
  inherited Create;
  FDebug := ADebug;
  FExceptions := AExceptions;
  FExceptionRules := AExceptionRules;
end;

procedure TAtlasIdeDebugExceptionBar.ExceptionTaken(const AStop: TAtlasDebugExceptionStop);
var
  mMode: TAtlasDebugBannerMode;
begin
  Hide;
  FWaiting.Active := False;
  if AStop.Continued or not TAtlasDebuggerSettings.Current.DebugExceptionBanner then
  begin
    Exit;
  end;
  mMode := FDebug.StopLogic.ExceptionBar.BannerMode(True, KnownVersion, FIdeDialog, AStop.Dialog);
  if mMode = TAtlasDebugBannerMode.Off then
  begin
    Exit;
  end;
  // Ersetzen: Dialog mit „Anhalten“ schließen; geht das nicht mehr (schon zu), wie im Rückfall.
  if (mMode = TAtlasDebugBannerMode.Replace) and not FExceptions.BreakDialog then
  begin
    TAtlasGuard.Log('Exception-Leiste: Dialog der IDE ließ sich nicht schließen; Leiste danach');
  end;
  FWaiting.Stop := AStop;
  FWaiting.Active := True;
  FWaiting.Since := TThread.GetTickCount64;
  FQuiet := 0;
  FTimer.Enabled := True;
end;

procedure TAtlasIdeDebugExceptionBar.CheckShow;
begin
  // Weitergelaufen, neuer Halt, Sitzung zu oder zu lange gewartet: keine Leiste. Erst wenn kein Dialog mehr
  // offen ist und die IDE ihren Ort gezeigt hat (zwei ruhige Takte).
  case FDebug.StopLogic.ExceptionBar.WaitStep(FWaiting.Active and (FDebug.Session.StopCount = FWaiting.Stop.Stop) and
    (TAtlasIdeDebugSession.StoppedThread <> nil), TThread.GetTickCount64 - FWaiting.Since, cShowWaitMs,
    Application.ModalLevel > 0, FQuiet) of
    TAtlasBarWait.Drop:
      begin
        FTimer.Enabled := False;
        FWaiting.Active := False;
        Exit;
      end;
    TAtlasBarWait.Wait:
      Exit;
    TAtlasBarWait.Go: ;
  end;
  FTimer.Enabled := False;
  FWaiting.Active := False;
  ShowBar;
end;

procedure TAtlasIdeDebugExceptionBar.ShowBar;
var
  mFound: TAtlasDebugException;
  mHost: TWinControl;
begin
  FCurrent.Error := FWaiting.Stop.Exception;
  // Zähler aus dem Verlauf (gleiche Klasse an gleicher Stelle in dieser Sitzung).
  if (FExceptions.History <> nil) and
    FExceptions.History.TryFind(FDebug.StopLogic.Exceptions.ExceptionKey(FCurrent.Error), mFound) then
  begin
    FCurrent.Error.Count := mFound.Count;
  end;
  FCurrent.Info := FDebug.StopLogic.ExceptionBar.BannerInfo(FCurrent.Error,
    TAtlasDebuggerSettings.Current.DebugJustMyCode, FDebug.Session.Launch.Project,
    TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsThread),
    TAtlasDebuggerSettings.Current.DebugExceptionBannerIgnoreAtLocation);
  FCurrent.Info.CanCreateTest := CreateTestOffered(FDebug);
  FCurrent.Info.CanMessageRule := MessageRuleOffered(FCurrent.Info);
  // Zur gezeigten Zeile und markieren; öffnet die Unit im obersten Editorfenster.
  if FCurrent.Info.HasLocation then
  begin
    TAtlasIdeNavigation.MarkLine(FCurrent.Info.FileName, FCurrent.Info.Line - 1);
  end;
  mHost := HostOfTopEditor;
  if mHost = nil then
  begin
    TAtlasGuard.Log('Exception-Leiste: kein Editorfenster; nur der Verlauf zeigt die Exception');
    Exit;
  end;
  EnsureBar(mHost);
  FBar.SetColors(TAtlasIdeStyle.Colors);
  FBar.SetInfo(FCurrent.Info);
  FCurrent.Stop := FWaiting.Stop.Stop;
  // Erklärung einer Zugriffsverletzung nur für diesen Halt (#865).
  if FExtras.ExplanationStop = FCurrent.Stop then
  begin
    FBar.SetExplanation(FExtras.Explanation);
  end
  else
  begin
    FBar.SetExplanation(Default(TAtlasDebugBannerExplanation));
  end;
  if FExtras.KnownStop = FCurrent.Stop then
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

procedure TAtlasIdeDebugExceptionBar.EnsureBar(AHost: TWinControl);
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

procedure TAtlasIdeDebugExceptionBar.RunAction(AAction: TAtlasDebugBarAction);
begin
  case AAction of
    TAtlasDebugBarAction.BreakHere:
      Hide;
    TAtlasDebugBarAction.Continue:
      ResumeProcess;
    TAtlasDebugBarAction.IgnoreClass:
      begin
        FExceptions.SetIgnored(FCurrent.Info.ExceptionClass, True);
        ResumeProcess;
      end;
    TAtlasDebugBarAction.IgnoreLocation:
      begin
        // Mit debug.exceptionRules als Regel für die erste eigene Methode (#838), sonst Datei und Zeile.
        if not FExceptionRules.IgnoreHere(FCurrent.Info.ExceptionClass, FCurrent.Error.Frames) then
        begin
          FExceptions.IgnoreLocation(FDebug.Session.Launch.Project, FCurrent.Info.ExceptionClass,
            FCurrent.Info.FileName, FCurrent.Info.Line);
        end;
        ResumeProcess;
      end;
    TAtlasDebugBarAction.Copy:
      Clipboard.AsText := FDebug.StopLogic.Exceptions.ExceptionCopyText(FCurrent.Error);
    TAtlasDebugBarAction.Open:
      OpenLocation(FCurrent.Info);
    TAtlasDebugBarAction.WhereAssigned, TAtlasDebugBarAction.Evaluate, TAtlasDebugBarAction.CopyExplanation:
      PassOn(FExtras.ExplanationHandler, AAction);
    TAtlasDebugBarAction.CreateTest:
      FDebug.Host.ExecuteCommand(cAtlasTestFromDebugStopCommand);
    TAtlasDebugBarAction.MessageRule:
      if FExceptionRules.AskMessageRule(FCurrent.Error, True) then
      begin
        ResumeProcess;
      end;
    TAtlasDebugBarAction.KnownOpen, TAtlasDebugBarAction.KnownComment, TAtlasDebugBarAction.KnownReopen,
    TAtlasDebugBarAction.KnownNew:
      PassOn(FExtras.KnownHandler, AAction);
    TAtlasDebugBarAction.None: ;
  end;
end;

procedure TAtlasIdeDebugExceptionBar.ResumeProcess;
begin
  Hide;
  if not FDebug.Session.Resume then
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

procedure TAtlasIdeDebugExceptionBar.UpdateStatus;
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

procedure TAtlasIdeDebugExceptionBar.Start(const AMessage: TProc<string>;
  const ARegistry: IAtlasStatusRegistry);
begin
  FMessage := AMessage;
  FRegistry := ARegistry;
  if FWatcher = nil then
  begin
    FWatcher := TWatcher.Create(Self, nil);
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
    FKeys := TKeys.Create(Self, cKeyPriority);
  end;
  if FHandler = 0 then
  begin
    FHandler := FExceptions.AddExceptionHandler(ExceptionTaken);
  end;
  // Ersetzt die Leiste den Dialog, darf er gar nicht erst sichtbar werden (kein Aufblitzen).
  FExceptions.SetDialogMayHide(
    function(const AScan: TAtlasDebugDialogScan): Boolean
    begin
      Result := TAtlasDebuggerSettings.Current.DebugExceptionBanner and
        (FDebug.StopLogic.ExceptionBar.BannerMode(True, KnownVersion, FIdeDialog,
          AScan) = TAtlasDebugBannerMode.Replace);
    end);
  if FListener = nil then
  begin
    FListener := TListener.Create(Self);
    FDebug.Session.AddListener(FListener);
  end;
  FDebug.Session.Start;
  if not KnownVersion then
  begin
    TAtlasGuard.Log(Format('Exception-Leiste: IDE-Version %.1f nicht geprüft; der Dialog der IDE bleibt',
      [CompilerVersion], TFormatSettings.Invariant));
  end;
  UpdateStatus;
end;

procedure TAtlasIdeDebugExceptionBar.Release;
begin
  Hide;
  FreeAndNil(FBar);
  FWaiting.Active := False;
  if FListener <> nil then
  begin
    FDebug.Session.RemoveListener(FListener);
  end;
  FListener := nil;
  if FHandler <> 0 then
  begin
    FExceptions.RemoveExceptionHandler(FHandler);
  end;
  FHandler := 0;
  FExceptions.SetDialogMayHide(nil);
  if (FRegistry <> nil) and (FStatusRef <> nil) then
  begin
    FRegistry.Remove(cStatusId);
  end;
  FStatusRef := nil;
  FRegistry := nil;
  FreeAndNil(FTimer);
  FreeAndNil(FKeys);
  FreeAndNil(FWatcher);
  FCurrent.Error := Default(TAtlasDebugException);
  FCurrent.Info := Default(TAtlasDebugBannerInfo);
  FWaiting.Stop := Default(TAtlasDebugExceptionStop);
  // Die Empfänger melden sich selbst ab (SetExplanationHandler, SetKnownHandler mit nil).
  FExtras.Explanation := Default(TAtlasDebugBannerExplanation);
  FExtras.ExplanationStop := 0;
  FExtras.Known := Default(TAtlasDebugBannerKnown);
  FExtras.KnownStop := 0;
  FCurrent.Stop := 0;
  FMessage := nil;
end;

function TAtlasIdeDebugExceptionBar.Started: Boolean;
begin
  Result := FListener <> nil;
end;

procedure TAtlasIdeDebugExceptionBar.ApplySettings;
begin
  if not TAtlasDebuggerSettings.Current.DebugExceptionBanner then
  begin
    Hide;
  end
  else if FBar <> nil then
  begin
    // debug.exceptionBanner.ignoreAtLocation: Knopf an oder aus.
    FCurrent.Info.CanIgnoreLocation := FDebug.StopLogic.ExceptionBar.BarCanIgnoreLocation(
      TAtlasDebuggerSettings.Current.DebugExceptionBannerIgnoreAtLocation, FDebug.Session.Launch.Project,
      FCurrent.Info.HasLocation);
    FCurrent.Info.CanCreateTest := CreateTestOffered(FDebug);
    FCurrent.Info.CanMessageRule := MessageRuleOffered(FCurrent.Info);
    FBar.SetInfo(FCurrent.Info);
  end;
  UpdateStatus;
end;

procedure TAtlasIdeDebugExceptionBar.ThemeChanged;
begin
  if FBar <> nil then
  begin
    FBar.SetColors(TAtlasIdeStyle.Colors);
  end;
end;

procedure TAtlasIdeDebugExceptionBar.Hide;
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

procedure TAtlasIdeDebugExceptionBar.ToggleIdeDialog;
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

function TAtlasIdeDebugExceptionBar.KnownVersion: Boolean;
begin
  Result := FDebug.StopLogic.ExceptionBar.KnownIdeVersion(CompilerVersion);
end;

function TAtlasIdeDebugExceptionBar.Visible: Boolean;
begin
  Result := (FBar <> nil) and FBar.Visible;
end;

procedure TAtlasIdeDebugExceptionBar.Explain(AStop: Integer; const AExplanation: TAtlasDebugBannerExplanation);
begin
  FExtras.Explanation := AExplanation;
  FExtras.ExplanationStop := AStop;
  if (FBar <> nil) and FBar.Visible and (FCurrent.Stop = AStop) then
  begin
    FBar.SetExplanation(AExplanation);
  end;
end;

function TAtlasIdeDebugExceptionBar.Covers(AStop: Integer): Boolean;
begin
  Result := Started and TAtlasDebuggerSettings.Current.DebugExceptionBanner and
    FDebug.StopLogic.ExceptionBar.Covers(Visible, FCurrent.Stop, FWaiting.Active, FWaiting.Stop.Stop, AStop);
end;

procedure TAtlasIdeDebugExceptionBar.SetExplanationHandler(const AHandler: TProc<TAtlasDebugBarAction>);
begin
  FExtras.ExplanationHandler := AHandler;
end;

procedure TAtlasIdeDebugExceptionBar.Known(AStop: Integer; const AKnown: TAtlasDebugBannerKnown);
begin
  FExtras.Known := AKnown;
  FExtras.KnownStop := AStop;
  if (FBar <> nil) and FBar.Visible and (FCurrent.Stop = AStop) then
  begin
    FBar.SetKnown(AKnown);
  end;
end;

procedure TAtlasIdeDebugExceptionBar.SetKnownHandler(const AHandler: TProc<TAtlasDebugBarAction>);
begin
  FExtras.KnownHandler := AHandler;
end;

{ TAtlasIdeDebugExceptionBarPart }

constructor TAtlasIdeDebugExceptionBarPart.Create(ADebug: TAtlasDebugContext;
  AExceptionBar: TAtlasIdeDebugExceptionBar; AExceptions: TAtlasIdeDebugExceptions);
begin
  inherited Create;
  FDebug := ADebug;
  FExceptionBar := AExceptionBar;
  FExceptions := AExceptions;
end;

end.
