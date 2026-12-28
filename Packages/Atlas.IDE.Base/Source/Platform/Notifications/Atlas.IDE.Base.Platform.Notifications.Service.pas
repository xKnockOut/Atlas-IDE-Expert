/// <summary>Benachrichtigungszentrale in der IDE: Einstellungen, Liste über dem Statusfeld und Meldungen zu
/// Builds.</summary>
/// <remarks>
/// Benachrichtigungszentrale in der IDE (#601):
/// - Schaltet die Zentrale des Plugins (TAtlasNotificationCenter.Default) nach
///   den Einstellungen ein oder aus und setzt Höchstzahl und Verhalten je
///   Quelle (notifications.*). Ausgeschaltet verhält sich alles wie vor #601.
/// - Liste TAtlasNotificationsWindow über dem Atlas-Statusfeld: Klick auf die
///   Plakette im Feld, Befehl Atlas.Notifications in der Befehlspalette oder
///   Tastenkürzel (Vorgabe Strg+Umschalt+Alt+N, Editorbefehl wie #399).
/// - Jede Änderung der Zentrale (aus jedem Thread) führt gesammelt im
///   Hauptthread Plakette (OnBadge) und offene Liste nach.
/// - Verhalten einer Quelle aus dem Kontextmenü der Liste wird in
///   notifications.sources gespeichert.
/// - Einträge der Quellen „Build fertig“ und „Hintergrundprüfung“ nach jedem
///   Lauf (BuildFinished) mit „Zum Fehler“; Builds des Benutzers mit lesbaren
///   Meldungen nach der Bewertung von #530 (BuildEvaluated: Basislinie,
///   build.zeroHints, build.warningsAsErrors). Nach einem langen Build bei
///   Hintergrund der IDE kommt dazu die Meldung außerhalb der IDE (Taskleiste,
///   Windows-Benachrichtigung, #535, Atlas.IDE.Base.Platform.Notifications.Alert);
///   dort wirken Show und Collect gleich.
/// Die übrigen Quellen melden selbst über IAtlasNotificationCenter.</remarks>
unit Atlas.IDE.Base.Platform.Notifications.Service;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Generics.Collections,
  Atlas.Plugin.Build.Messages,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Build.Verdict,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Build.Notices,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Base.Platform.Notifications.Window;

type
  /// <summary>Plakette im Statusfeld: Zahl der ungelesenen (0 = keine) und schwerster ungelesener Eintrag.
  /// </summary>
  TAtlasNotificationBadgeEvent = reference to procedure(AUnread: Integer; AWorst: TAtlasNotificationSeverity);

  TAtlasIdeNotifications = class(TAtlasPopupFormHolder<TAtlasNotificationsWindow>)
  private class var
    FInstance: TAtlasIdeNotifications;
  private
    FListener: Integer;
    FPending: Integer;
    FOnAnchor: TFunc<TPoint>;
    FOnBadge: TAtlasNotificationBadgeEvent;
    // Fehler der letzten Hintergrundprüfung je Projekt (für „wieder fehlerfrei“).
    FCheckErrors: TDictionary<string, Integer>;
    /// <summary>Die Zentrale hat sich geändert: Anzeige auffrischen.</summary>
    procedure Changed;
    /// <summary>Frischt Zahl der ungelesenen Meldungen und schwerste Schwere am Statusfeld auf.</summary>
    procedure Refresh;
    /// <summary>Meldet das Ergebnis eines Builds von AProject; mit Fundstelle als Aktion zum Springen.</summary>
    class procedure Post(const ANotice: TAtlasBuildNotice; const AProject: TAtlasCompileProject); static;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Die angelegte Zentrale oder nil.</summary>
    class function Instance: TAtlasIdeNotifications; static;
    /// <summary>Zentrale ist an (Einstellung und Sicherung).</summary>
    class function Active: Boolean; static;
    /// <summary>Liste über dem Statusfeld öffnen bzw. schließen (Taste, Befehl); ohne Dienst nichts.</summary>
    class procedure ShowList; static;
    /// <summary>Verhalten von ASource dauerhaft speichern (notifications.sources).</summary>
    class procedure SaveMode(const ASource: string; AMode: TAtlasNotificationMode); static;
    /// <summary>Einstellungen übernehmen: an/aus, Höchstzahl, Verhalten je Quelle.</summary>
    procedure ApplySettings;
    /// <summary>Liste mit der linken unteren Ecke an AAnchor öffnen; offen: schließen.</summary>
    procedure Show(const AAnchor: TPoint); overload;
    /// <summary>Über dem Statusfeld (OnAnchor), sonst unten links im aktiven Fenster.</summary>
    procedure Show; overload;
    /// <summary>Eintrag nach einem Build bzw. einer Hintergrundprüfung (Hauptthread).</summary>
    procedure BuildFinished(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      ASucceeded, AReadable: Boolean);
    /// <summary>Eintrag nach einem Build des Benutzers mit lesbaren Meldungen, bewertet nach #530 (Hauptthread).
    /// </summary>
    procedure BuildEvaluated(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      const AVerdict: TAtlasBuildVerdict);
    /// <summary>Linke Oberkante des Statusfelds im obersten Editorfenster; (MaxInt, MaxInt) ohne Feld.</summary>
    property OnAnchor: TFunc<TPoint> read FOnAnchor write FOnAnchor;
    /// <summary>Plakette nachführen; läuft im Hauptthread.</summary>
    property OnBadge: TAtlasNotificationBadgeEvent read FOnBadge write FOnBadge;
  end;

implementation

uses
  System.Math,
  Vcl.Forms,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Notifications.Center,
  Atlas.IDE.Base.Platform.Notifications.Alert,
  Atlas.Plugin.Notifications.Sources,
  Atlas.Plugin.Notifications.Strings,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.Vcl.Popup.Area;

{ TAtlasIdeNotifications }

constructor TAtlasIdeNotifications.Create(AOwner: TComponent);
var
  mService: TAtlasIdeNotifications;
begin
  inherited Create(AOwner);
  FInstance := Self;
  FCheckErrors := TDictionary<string, Integer>.Create;
  mService := Self;
  FListener := TAtlasNotificationCenter.Default.AddListener(
    procedure
    begin
      // Aus jedem Thread: gesammelt einmal im Hauptthread nachführen.
      if AtomicExchange(mService.FPending, 1) <> 0 then
      begin
        Exit;
      end;
      TAtlasMainThread.ForceQueue(TAtlasFeature.Notifications,
        procedure
        begin
          if FInstance <> mService then
          begin
            Exit;
          end;
          AtomicExchange(mService.FPending, 0);
          mService.Refresh;
        end);
    end);
  ApplySettings;
end;

destructor TAtlasIdeNotifications.Destroy;
begin
  TAtlasIdeBuildAlert.Shutdown;
  // Erst abmelden, dann freigeben (#493).
  TAtlasNotificationCenter.Default.RemoveListener(FListener);
  if FInstance = Self then
  begin
    FInstance := nil;
  end;
  FreeWindow;
  FreeAndNil(FCheckErrors);
  inherited;
end;

procedure TAtlasIdeNotifications.Changed;
begin
  TAtlasGuard.Run(TAtlasFeature.Notifications, Refresh);
end;

procedure TAtlasIdeNotifications.Refresh;
var
  mCenter: IAtlasNotificationCenter;
  mWorst: TAtlasNotificationSeverity;
  mUnread: Integer;
begin
  mCenter := TAtlasNotificationCenter.Default;
  mUnread := 0;
  mWorst := TAtlasNotificationSeverity.Info;
  if Active and mCenter.WorstUnread(mWorst) then
  begin
    mUnread := mCenter.UnreadCount;
  end;
  if Assigned(FOnBadge) then
  begin
    FOnBadge(mUnread, mWorst);
  end;
  if Window <> nil then
  begin
    Window.Reload;
  end;
end;

class function TAtlasIdeNotifications.Instance: TAtlasIdeNotifications;
begin
  Result := FInstance;
end;

class function TAtlasIdeNotifications.Active: Boolean;
begin
  Result := TAtlasSettings.Current.Notifications and not TAtlasGuard.Disabled(TAtlasFeature.Notifications);
end;

class procedure TAtlasIdeNotifications.ShowList;
begin
  if (FInstance <> nil) and Active then
  begin
    FInstance.Show;
  end;
end;

class procedure TAtlasIdeNotifications.SaveMode(const ASource: string; AMode: TAtlasNotificationMode);
var
  mStored: TAtlasPluginSettings;
begin
  mStored := TAtlasSettings.Stored;
  mStored.NotificationsSources := TAtlasNotificationSources.WithMode(mStored.NotificationsSources, ASource, AMode);
  TAtlasSettings.Update(mStored);
end;

procedure TAtlasIdeNotifications.ApplySettings;
var
  mSettings: TAtlasPluginSettings;
  mCenter: TAtlasNotificationCenter;
begin
  mSettings := TAtlasSettings.Current;
  mCenter := TAtlasNotificationCenter.DefaultCenter;
  mCenter.SetMaxEntries(mSettings.NotificationsMaxEntries);
  mCenter.ApplyModes(mSettings.NotificationsSources);
  mCenter.Enabled := Active;
  if not mCenter.Enabled then
  begin
    FCheckErrors.Clear;
    if Window <> nil then
    begin
      Window.Dismiss;
    end;
  end;
  Changed;
end;

procedure TAtlasIdeNotifications.Show(const AAnchor: TPoint);
begin
  // Zweiter Aufruf schließt.
  if Window <> nil then
  begin
    Window.Dismiss;
    Exit;
  end;
  if not Active then
  begin
    Exit;
  end;
  Hold(TAtlasNotificationsWindow.CreateList(Application, TAtlasIdeStyle.Colors,
    TAtlasNotificationCenter.Default));
  Window.OnModeChange :=
    procedure(const ASource: string; AMode: TAtlasNotificationMode)
    begin
      TAtlasGuard.Run(TAtlasFeature.Notifications,
        procedure
        begin
          SaveMode(ASource, AMode);
        end);
    end;
  Window.ShowAbove(AAnchor);
end;

procedure TAtlasIdeNotifications.Show;
begin
  Show(TAtlasPopupArea.Anchor(FOnAnchor));
end;

procedure TAtlasIdeNotifications.BuildFinished(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject; ASucceeded, AReadable: Boolean);
var
  mNotice: TAtlasBuildNotice;
  mPrevious: Integer;
  mKey: string;
begin
  if not Active then
  begin
    Exit;
  end;
  mKey := TPathKeys.KeyOf(AProject.FileName);
  mPrevious := -1;
  if AProject.Background and not FCheckErrors.TryGetValue(mKey, mPrevious) then
  begin
    mPrevious := -1;
  end;
  mNotice := TAtlasBuildNotices.FromRun(AMessages, ASucceeded, AReadable, AProject.Background, mPrevious);
  if AProject.Background and AReadable then
  begin
    FCheckErrors.AddOrSetValue(mKey, mNotice.Errors);
  end;
  Post(mNotice, AProject);
end;

procedure TAtlasIdeNotifications.BuildEvaluated(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject; const AVerdict: TAtlasBuildVerdict);
begin
  if Active then
  begin
    Post(TAtlasBuildNotices.FromVerdict(AMessages, AVerdict), AProject);
  end;
end;

/// <summary>Titel der Benachrichtigung zu ANotice und Text ihrer Aktion; '' bei einer Art ohne Meldung.</summary>
function NoticeTitle(const ANotice: TAtlasBuildNotice; out AAction: string): string;
begin
  AAction := TAtlasNotificationsStrings.Text(TAtlasNotificationsTextId.NotificationsGoToError);
  case ANotice.Kind of
    TAtlasBuildNoticeKind.Errors:
      Result := TAtlasNotificationsStrings.Fmt(TAtlasNotificationsTextId.NotificationsBuildErrors,
        [ANotice.Errors]);
    TAtlasBuildNoticeKind.Warnings:
      Result := TAtlasNotificationsStrings.Fmt(TAtlasNotificationsTextId.NotificationsBuildWarnings,
        [ANotice.Warnings]);
    TAtlasBuildNoticeKind.Succeeded:
      Result := TAtlasNotificationsStrings.Text(TAtlasNotificationsTextId.NotificationsBuildSucceeded);
    TAtlasBuildNoticeKind.Failed:
      Result := TAtlasNotificationsStrings.Text(TAtlasNotificationsTextId.NotificationsBuildFailed);
    TAtlasBuildNoticeKind.CheckErrors:
      Result := TAtlasNotificationsStrings.Fmt(TAtlasNotificationsTextId.NotificationsCheckErrors,
        [ANotice.Errors]);
    TAtlasBuildNoticeKind.CheckClean:
      Result := TAtlasNotificationsStrings.Text(TAtlasNotificationsTextId.NotificationsCheckClean);
    TAtlasBuildNoticeKind.Rejected:
      begin
        if ANotice.Reason = TAtlasBuildVerdictReason.WarningsAsErrors then
        begin
          Result := TAtlasNotificationsStrings.Fmt(TAtlasNotificationsTextId.NotificationsBuildRejectedCodes,
            [ANotice.PromotedCode]);
        end
        else
        begin
          Result := TAtlasNotificationsStrings.Text(TAtlasNotificationsTextId.NotificationsBuildRejected);
        end;
        AAction := TAtlasNotificationsStrings.Text(TAtlasNotificationsTextId.NotificationsGoToMessage);
      end;
  else
    Result := '';
  end;
end;

/// <summary>Springt zu AMessage; Meldungen zählen ab 1, der Editor ab 0.</summary>
procedure GoToMessage(const AMessage: TAtlasCompilerMessage);
begin
  TAtlasIdeNavigation.GoToLocation(AMessage.FileName, Max(0, AMessage.Line - 1), Max(0, AMessage.Column - 1));
end;

/// <summary>Meldung außerhalb der IDE nach einem langen Build (#535); Schwelle und Vordergrund prüft die Meldung.
/// </summary>
procedure Alert(const ANotice: TAtlasBuildNotice; const AProject: TAtlasCompileProject; const ATitle, AText: string);
var
  mTarget: TAtlasCompilerMessage;
  mHasTarget: Boolean;
begin
  mTarget := ANotice.Target;
  mHasTarget := ANotice.HasTarget;
  TAtlasIdeBuildAlert.Offer(AProject, ANotice.Severity, ATitle, AText,
    procedure
    begin
      if mHasTarget then
      begin
        GoToMessage(mTarget);
      end;
    end);
end;

class procedure TAtlasIdeNotifications.Post(const ANotice: TAtlasBuildNotice; const AProject: TAtlasCompileProject);
const
  /// <summary>Stelle der ersten Meldung: Datei(Zeile): Text.</summary>
  cTargetFormat = '%s(%d): %s';
var
  mNotice: TAtlasBuildNotice;
  mProject, mTitle, mText, mAction: string;
  mActions: TArray<TAtlasNotificationAction>;
  mTarget: TAtlasCompilerMessage;
begin
  mNotice := ANotice;
  mProject := ChangeFileExt(ExtractFileName(AProject.FileName), '');
  mTitle := NoticeTitle(mNotice, mAction);
  if mTitle = '' then
  begin
    Exit;
  end;
  mText := TAtlasNotificationsStrings.Fmt(TAtlasNotificationsTextId.NotificationsBuildText,
    [mProject, mNotice.Errors, mNotice.Warnings, mNotice.Hints]);
  if mNotice.Baselined > 0 then
  begin
    mText := mText + ' ' + TAtlasNotificationsStrings.Fmt(TAtlasNotificationsTextId.NotificationsBuildBaselined,
      [mNotice.Baselined]);
  end;
  mActions := nil;
  if mNotice.HasTarget then
  begin
    mTarget := mNotice.Target;
    mText := mText + ' · ' + Format(cTargetFormat, [ExtractFileName(mTarget.FileName), mTarget.Line, mTarget.Text]);
    mActions := [TAtlasNotificationCenter.Action(mAction,
      procedure
      begin
        GoToMessage(mTarget);
      end)];
  end;
  TAtlasNotificationCenter.Default.Notify(TAtlasBuildNotices.SourceOf(AProject.Background), mNotice.Severity, mTitle,
    mText, mActions);
  Alert(mNotice, AProject, mTitle, mText);
end;

end.
