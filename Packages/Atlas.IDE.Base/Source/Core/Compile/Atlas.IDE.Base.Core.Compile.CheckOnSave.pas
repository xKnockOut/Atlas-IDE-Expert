/// <summary>Compilerprüfung im Hintergrund nach dem Speichern einer Unit des aktiven Projekts.</summary>
/// <remarks>
/// Compilerprüfung im Hintergrund nach dem Speichern (#548). Speichern einer
/// Unit des aktiven Projekts (erkannt über den Reloader, #536) merkt eine
/// Syntaxprüfung vor (TAtlasCheckOnSave); fällig startet sie über
/// IOTAProjectBuilder.BuildProject(cmOTACheck). Die Meldungen liest danach der
/// Reiter-Leser aus #528. Während der eigenen Prüfung gelten die
/// Compile-Ereignisse als Hintergrund (#527); Builds des Benutzers sperren die
/// Prüfung. Der Compiler läuft im Hauptthread; die Prüfung meldet sich beim
/// Einfrier-Wächter als Atlas-Aktion an (#501).
/// Der Zeitgeber läuft auch in der Nachrichtenschleife eines laufenden Builds
/// (Fortschrittsdialog). Ein Compileraufruf von dort aus träfe den laufenden
/// Compiler (interne Fehler F2084, GPF C0000029). Darum startet die Prüfung
/// nur, wenn Gruppe und Projekte gemeldet fertig sind, die Ruhezeit danach
/// vorbei ist und weder der Fortschrittsdialog noch ein anderer modaler
/// Dialog offen ist.
/// Vorab in RAD Studio 13 geprüft: Die Syntaxprüfung schreibt keine .exe und
/// keine .dcu (nur die .res des Ressourcencompilers), Mini-Projekt ~0,9 s.
/// Schlägt sie fehl, wartet der Fortschrittsdialog der IDE auf OK; nur während
/// der eigenen Prüfung drückt Atlas dort OK (nie Abbrechen, nie fremde Dialoge).
/// Strg+Alt+F9 prüft von Hand, auch wenn die Automatik abgeschaltet ist.</remarks>
unit Atlas.IDE.Base.Core.Compile.CheckOnSave;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.ExtCtrls,
  Vcl.Forms,
  ToolsAPI,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Build.CheckOnSave;

type
  /// <summary>Ob die Taste der Prüfung gilt (Konflikt mit anderen Belegungen, Vorrang); False = nicht belegen.
  /// </summary>
  TAtlasCheckKeyDecide = reference to function(AShortCut: Word; APriority: Boolean; const AWhat: string): Boolean;
  TAtlasCheckKeyBind = reference to procedure(const ABinding: IOTAKeyboardBinding; var AIndex: Integer);
  TAtlasCheckKeyUnbind = reference to procedure(var AIndex: Integer);

  /// <summary>Tastenbelegung der IDE, von der Shell hereingereicht (AIndex -1 = nicht angemeldet).</summary>
  TAtlasCheckOnSaveKeys = record
    Decide: TAtlasCheckKeyDecide;
    Bind: TAtlasCheckKeyBind;
    Unbind: TAtlasCheckKeyUnbind;
  end;

  TAtlasIdeCheckOnSave = class
  private type
    TWatcher = class(TAtlasCompileParticipant)
    private
      FOwner: TAtlasIdeCheckOnSave;
    public
      procedure GroupStarted(AKind: TAtlasCompileKind); override;
      procedure GroupFinished(ASucceeded: Boolean; ADurationMs: Int64); override;
      procedure ProjectStarted(const AProject: TAtlasCompileProject); override;
      procedure ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean; ADurationMs: Int64);
        override;
    end;

    TBinding = class(TNotifierObject, IOTAKeyboardBinding)
    private
      FOwner: TAtlasIdeCheckOnSave;
      /// <summary>Taste „Jetzt prüfen“: merkt die Prüfung vor; der Zeitgeber startet sie.</summary>
      procedure Check(const AContext: IOTAKeyContext; AKeyCode: TShortCut; var AResult: TKeyBindingResult);
    public
      /// <summary>Art der Bindung für die IDE: teilweise, sie ergänzt die bestehende Belegung.</summary>
      function GetBindingType: TBindingType;
      /// <summary>Anzeigename der Bindung in der IDE.</summary>
      function GetDisplayName: string;
      /// <summary>Eindeutiger Name der Bindung in der IDE.</summary>
      function GetName: string;
      /// <summary>Meldet die Taste „Jetzt prüfen“ bei der IDE an; ohne Taste nichts.</summary>
      procedure BindKeyboard(const BindingServices: IOTAKeyBindingServices);
    end;
  private
    FCore: TAtlasCheckOnSave;
    FEvents: TAtlasCompileEvents;
    FWatcher: TWatcher;
    FTimer: TTimer;
    FChecking: Boolean;
    FManual: Boolean;
    FReport: TProc<string>;
    FBinding: TBinding;
    // Hält das Binding am Leben: Abmelden gibt die Referenz der IDE frei, Rebind meldet es neu an.
    FBindingRef: IOTAKeyboardBinding;
    FBindingIndex: Integer;
    FKey: Word;
    FKeys: TAtlasCheckOnSaveKeys;
    /// <summary>Takt des Zeitgebers: startet eine fällige Prüfung; läuft auch in der modalen Schleife des
    /// Compilers.</summary>
    procedure Tick(Sender: TObject);
    /// <summary>Prüft das Projekt AProject über die IDE; AManual bei Aufruf per Taste.</summary>
    procedure Run(const AProject: string; AManual: Boolean);
    /// <summary>True, solange ein Prozess debuggt wird.</summary>
    class function Debugging: Boolean; static;
  public
    /// <summary>AEvents gehört dem Aufrufer und muss länger leben; der Wächter wird dort angemeldet.</summary>
    constructor Create(AEvents: TAtlasCompileEvents; const AReport: TProc<string>;
      const AKeys: TAtlasCheckOnSaveKeys);
    destructor Destroy; override;
    /// <summary>Tastenkürzel nach den Einstellungen (neu) belegen; bei Konflikt ohne Vorrang keins (#494).</summary>
    procedure Rebind;
    /// <summary>Eine Datei wurde gespeichert.</summary>
    procedure Saved(const AFileName: string);
    /// <summary>Aktives Projekt jetzt prüfen.</summary>
    procedure CheckNow;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Winapi.Windows,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.Menus,
  System.StrUtils,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Diagnostics.Hangs,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Sources,
  Atlas.Plugin.Localization.Language,
  Atlas.ToolsApi.Windows.Messages,
  Atlas.IDE.Base.Platform.Compile.Progress;

{$SCOPEDENUMS ON}

type
  /// <summary>Benutzertexte dieser Unit (#1458).</summary>
  TCheckOnSaveText = (AtlasCompilerCheck);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TAtlasLanguage, TCheckOnSaveText] of string = (
    ('Atlas-Compilerprüfung'),
    ('Atlas compiler check'));

/// <summary>Text AId in der Sprache der Oberfläche.</summary>
function UiText(AId: TCheckOnSaveText): string;
begin
  Result := cTexts[TAtlasTextLanguage.Current, AId];
end;

const
  // Tätigkeit und Protokollzeile der Prüfung.
  cActivity = 'Compilerprüfung nach dem Speichern';
  cReport = 'Compilerprüfung %s: %s, %d ms';
  cManual = 'von Hand';
  cAfterSave = 'nach dem Speichern';

function NowMs: Int64;
begin
  Result := GetTickCount64;
end;

{ TAtlasIdeCheckOnSave.TWatcher }

procedure TAtlasIdeCheckOnSave.TWatcher.GroupStarted(AKind: TAtlasCompileKind);
begin
  if (FOwner <> nil) and not FOwner.FChecking then
  begin
    FOwner.FCore.GroupStarted(NowMs);
  end;
end;

procedure TAtlasIdeCheckOnSave.TWatcher.GroupFinished(ASucceeded: Boolean; ADurationMs: Int64);
begin
  if (FOwner <> nil) and not FOwner.FChecking then
  begin
    FOwner.FCore.GroupFinished(NowMs);
  end;
end;

procedure TAtlasIdeCheckOnSave.TWatcher.ProjectStarted(const AProject: TAtlasCompileProject);
begin
  if (FOwner <> nil) and not AProject.Background then
  begin
    FOwner.FCore.ProjectStarted(NowMs);
  end;
end;

procedure TAtlasIdeCheckOnSave.TWatcher.ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean;
  ADurationMs: Int64);
begin
  if (FOwner <> nil) and not AProject.Background then
  begin
    FOwner.FCore.ProjectFinished(NowMs);
  end;
end;

{ TAtlasIdeCheckOnSave.TBinding }

procedure TAtlasIdeCheckOnSave.TBinding.Check(const AContext: IOTAKeyContext; AKeyCode: TShortCut;
  var AResult: TKeyBindingResult);
begin
  AResult := krHandled;
  // Nicht im Tastaturhandler compilieren: der Timer holt es ab.
  if FOwner <> nil then
  begin
    FOwner.FManual := True;
  end;
end;

function TAtlasIdeCheckOnSave.TBinding.GetBindingType: TBindingType;
begin
  Result := btPartial;
end;

function TAtlasIdeCheckOnSave.TBinding.GetDisplayName: string;
begin
  Result := UiText(TCheckOnSaveText.AtlasCompilerCheck);
end;

function TAtlasIdeCheckOnSave.TBinding.GetName: string;
begin
  Result := 'Atlas.CheckNow';
end;

procedure TAtlasIdeCheckOnSave.TBinding.BindKeyboard(const BindingServices: IOTAKeyBindingServices);
begin
  if (FOwner <> nil) and (FOwner.FKey <> 0) then
  begin
    BindingServices.AddKeyBinding([FOwner.FKey], Check, nil);
  end;
end;

{ TAtlasIdeCheckOnSave }

constructor TAtlasIdeCheckOnSave.Create(AEvents: TAtlasCompileEvents; const AReport: TProc<string>;
  const AKeys: TAtlasCheckOnSaveKeys);
const
  cTickMs = 250;
var
  mKeyboard: IOTAKeyboardServices;
begin
  inherited Create;
  FEvents := AEvents;
  FReport := AReport;
  FKeys := AKeys;
  FCore := TAtlasCheckOnSave.Create;
  FWatcher := TWatcher.Create;
  FWatcher.FOwner := Self;
  // Der Dienst übernimmt den Wächter; Destroy trennt ihn nur von uns.
  FEvents.Add(FWatcher);
  FBindingIndex := -1;
  if Supports(BorlandIDEServices, IOTAKeyboardServices, mKeyboard) then
  begin
    FBinding := TBinding.Create;
    FBindingRef := FBinding;
    FBinding.FOwner := Self;
    Rebind;
  end;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := True;
end;

destructor TAtlasIdeCheckOnSave.Destroy;
var
  mKeyboard: IOTAKeyboardServices;
begin
  if FTimer <> nil then
  begin
    FTimer.Enabled := False;
    FTimer.Free;
  end;
  if FBinding <> nil then
  begin
    FBinding.FOwner := nil;
  end;
  if (FBindingIndex >= 0) and Supports(BorlandIDEServices, IOTAKeyboardServices, mKeyboard) then
  begin
    mKeyboard.RemoveKeyboardBinding(FBindingIndex);
  end;
  FWatcher.FOwner := nil;
  FCore.Free;
  inherited;
end;

procedure TAtlasIdeCheckOnSave.Tick(Sender: TObject);
var
  mSettings: TAtlasPluginSettings;
begin
  try
    // Läuft auch in der modalen Schleife des Compilers weiter.
    if FChecking then
    begin
      TAtlasIdeCompilerProgress.PressOk;
      Exit;
    end;
    // Im Fortschrittsdialog oder einem anderen modalen Dialog nie compilieren; Vorgemerktes wartet.
    if TAtlasIdeCompilerProgress.Busy then
    begin
      Exit;
    end;
    if FManual then
    begin
      FManual := False;
      CheckNow;
      Exit;
    end;
    mSettings := TAtlasSettings.Current;
    FCore.DelayMs := mSettings.CheckOnSaveDelayMs;
    FCore.MaxMs := mSettings.CheckOnSaveMaxMs;
    if mSettings.CheckOnSave and FCore.Due(NowMs, Debugging) then
    begin
      Run(FCore.Take, False);
    end;
  except
    // Keine Exception an die IDE (#493).
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.CheckOnSave, E);
  end;
end;

procedure TAtlasIdeCheckOnSave.Run(const AProject: string; AManual: Boolean);
var
  mServices: IOTAModuleServices;
  mProject: IOTAProject;
  mStarted, mDuration: Int64;
  mActivity: IInterface;
  mText: string;
begin
  if not Supports(BorlandIDEServices, IOTAModuleServices, mServices) or
    not Supports(mServices.FindModule(AProject), IOTAProject, mProject) or (mProject.ProjectBuilder = nil) then
  begin
    Exit;
  end;
  mActivity := TAtlasActivity.Scope(cActivity);
  FChecking := True;
  FEvents.Background := True;
  mStarted := NowMs;
  try
    mProject.ProjectBuilder.BuildProject(cmOTACheck, False, True);
  finally
    FEvents.Background := False;
    FChecking := False;
  end;
  mDuration := NowMs - mStarted;
  if Assigned(FReport) then
  begin
    FReport(Format(cReport, [IfThen(AManual, cManual, cAfterSave),
      ExtractFileName(AProject), mDuration]));
  end;
  if not AManual and FCore.CheckFinished(AProject, mDuration) then
  begin
    mText := TAtlasStrings.Fmt(TAtlasTextId.CheckOnSaveDisabled, [ExtractFileName(AProject), mDuration, FCore.MaxMs]);
    // Benachrichtigungszentrale (#601, Quelle check): Meldungsfenster nur bei „einblenden“.
    if TAtlasNotificationCenter.Default.Notify(TAtlasNotificationSources.cCheck, TAtlasNotificationSeverity.Warning,
      TAtlasStrings.Text(TAtlasTextId.NotificationsCheckDisabled), mText) = TAtlasNotificationMode.Show then
    begin
      TAtlasIdeMessages.Add(mText);
    end;
  end;
end;

class function TAtlasIdeCheckOnSave.Debugging: Boolean;
var
  mDebugger: IOTADebuggerServices;
begin
  Result := Supports(BorlandIDEServices, IOTADebuggerServices, mDebugger) and (mDebugger.ProcessCount > 0);
end;

procedure TAtlasIdeCheckOnSave.Rebind;
var
  mKey: Word;
begin
  if (FBinding = nil) or not Assigned(FKeys.Decide) or not Assigned(FKeys.Bind) or not Assigned(FKeys.Unbind) then
  begin
    Exit;
  end;
  mKey := Word(TAtlasSettings.Current.CheckKey);
  if not FKeys.Decide(mKey, TAtlasSettings.Current.CheckKeyPriority,
    TAtlasStrings.Text(TAtlasTextId.SettingsCheckKey)) then
  begin
    mKey := 0;
  end;
  if (mKey = FKey) and ((FBindingIndex >= 0) = (mKey <> 0)) then
  begin
    Exit;
  end;
  FKey := mKey;
  if FKey = 0 then
  begin
    FKeys.Unbind(FBindingIndex);
  end
  else
  begin
    FKeys.Bind(FBinding, FBindingIndex);
  end;
end;

procedure TAtlasIdeCheckOnSave.Saved(const AFileName: string);
var
  mProject: IOTAProject;
  mIndex: Integer;
  mModules: TArray<string>;
begin
  try
    if FChecking or not TAtlasSettings.Current.CheckOnSave then
    begin
      Exit;
    end;
    mProject := GetActiveProject;
    if mProject = nil then
    begin
      Exit;
    end;
    mModules := nil;
    for mIndex := 0 to mProject.GetModuleCount - 1 do
    begin
      mModules := mModules + [mProject.GetModule(mIndex).FileName];
    end;
    if TAtlasCheckOnSave.Belongs(mProject.FileName, mModules, AFileName) then
    begin
      FCore.Saved(mProject.FileName, NowMs);
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.CheckOnSave, E);
  end;
end;

procedure TAtlasIdeCheckOnSave.CheckNow;
var
  mProject: IOTAProject;
begin
  mProject := GetActiveProject;
  if (mProject <> nil) and not FChecking and FCore.BuildIdle(NowMs) and not TAtlasIdeCompilerProgress.Busy
    and not Debugging then
  begin
    Run(mProject.FileName, True);
  end;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.Base.Core.Compile.CheckOnSave', cTexts[TAtlasLanguage.German], cTexts[TAtlasLanguage.English]);

end.