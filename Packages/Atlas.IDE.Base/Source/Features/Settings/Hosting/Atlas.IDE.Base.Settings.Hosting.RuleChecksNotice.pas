/// <summary>Hinweis „Prüfregeln sind aus“: geöffnete Projekte prüfen und das Modul Prüfregeln anbieten.</summary>
/// <remarks>
/// Hinweis „Prüfregeln sind aus“ (#1454) in der IDE: Ein IDE-Notifier meldet
/// geöffnete Projekte und Projektgruppen; legt die nächste atlas.json darüber
/// Prüfregeln fest, ist das Modul Prüfregeln (ruleChecks.enabled) aber aus,
/// kommt einmal je atlas.json und Sitzung ein Hinweis mit „Prüfregeln
/// einschalten“ (Quelle ruleChecks der Benachrichtigungszentrale). Der Knopf
/// schaltet wie der Schnellschalter um (Methodenreferenz der Shell). Gehört zum
/// Kern, nicht zum Modul Prüfregeln: Er meldet sich gerade, wenn das Modul aus
/// ist. Beim Start gilt ein schon geladenes Projekt als eben geöffnet.</remarks>
unit Atlas.IDE.Base.Settings.Hosting.RuleChecksNotice;

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.IDE.Base.Settings.Hosting.RuleChecksHint,
  Atlas.Vcl.Notifications.Notice;

type
  TAtlasIdeRuleChecksNotice = class
  private type
    TIdeNotifier = class(TNotifierObject, IOTAIDENotifier)
    private
      FOwner: TAtlasIdeRuleChecksNotice;
    public
      /// <summary>IOTAIDENotifier: Bei einem geöffneten Projekt nachsehen, ob es Prüfregeln festlegt.</summary>
      procedure FileNotification(NotifyCode: TOTAFileNotification; const FileName: string; var Cancel: Boolean);
      /// <summary>IOTAIDENotifier: vor dem Compilieren; hier nichts zu tun.</summary>
      procedure BeforeCompile(const Project: IOTAProject; var Cancel: Boolean); overload;
      /// <summary>IOTAIDENotifier: nach dem Compilieren; hier nichts zu tun.</summary>
      procedure AfterCompile(Succeeded: Boolean); overload;
    end;
  private
    FCore: TAtlasRuleChecksNotice;
    FNotifier: TIdeNotifier;
    FNotifierRef: IOTAIDENotifier;
    FNotifierIndex: Integer;
    FToast: TAtlasNoticeWindow;
    /// <summary>Schaltet den Schnellschalter mit dem Schlüssel um.</summary>
    FSwitch: TProc<string>;
    /// <summary>Projekt AFileName geöffnet: zeigt den Hinweis, wenn es Prüfregeln festlegt und das Modul aus
    /// ist.</summary>
    procedure Opened(const AFileName: string);
    /// <summary>Zeigt den Hinweis zum Projekt AProjectFile.</summary>
    procedure Show(const AProjectFile: string);
    /// <summary>True für Projekt- und Gruppendateien.</summary>
    class function IsProjectFile(const AFileName: string): Boolean; static;
    /// <summary>True, wenn die Datei AFileName existiert.</summary>
    class function ConfigExists(const AFileName: string): Boolean; static;
    /// <summary>Aktion „Prüfregeln einschalten“ über ASwitch, falls das Modul noch aus ist. Hängt nicht am Objekt: Der
    /// Eintrag der Benachrichtigungszentrale überlebt es.</summary>
    class function TurnOn(const ASwitch: TProc<string>): TProc; static;
  public
    /// <summary>Meldet den Notifier bei der IDE an; ASwitch schaltet einen Schnellschalter um (Schlüssel).</summary>
    constructor Create(const ASwitch: TProc<string>);
    destructor Destroy; override;
  end;

implementation

uses
  System.Types,
  System.IOUtils,
  Vcl.Forms,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Sources,
  Atlas.IDE.Base.Settings.Hosting.Services,
  Atlas.ToolsApi.Theme.Style,
  Atlas.Vcl.Popup.Window,
  Atlas.IDE.Base.Settings.Hosting.Texts;

const
  cModule = 'ruleChecks';
  cSwitchKey = 'ruleChecks.enabled';

{ TAtlasIdeRuleChecksNotice.TIdeNotifier }

procedure TAtlasIdeRuleChecksNotice.TIdeNotifier.FileNotification(NotifyCode: TOTAFileNotification;
  const FileName: string; var Cancel: Boolean);
var
  mOwner: TAtlasIdeRuleChecksNotice;
  mName: string;
begin
  mOwner := FOwner;
  if (mOwner = nil) or (NotifyCode <> ofnFileOpened) or not IsProjectFile(FileName) then
  begin
    Exit;
  end;
  mName := FileName;
  // Keine Exception an die IDE (#493).
  TAtlasGuard.Run(TAtlasFeature.Settings,
    procedure
    begin
      mOwner.Opened(mName);
    end);
end;

procedure TAtlasIdeRuleChecksNotice.TIdeNotifier.BeforeCompile(const Project: IOTAProject; var Cancel: Boolean);
begin
end;

procedure TAtlasIdeRuleChecksNotice.TIdeNotifier.AfterCompile(Succeeded: Boolean);
begin
end;

{ TAtlasIdeRuleChecksNotice }

constructor TAtlasIdeRuleChecksNotice.Create(const ASwitch: TProc<string>);
var
  mServices: IOTAServices;
  mModules: IOTAModuleServices;
  mGroup: IOTAProjectGroup;
begin
  inherited Create;
  FSwitch := ASwitch;
  FCore := TAtlasRuleChecksNotice.Create;
  FNotifierIndex := -1;
  if Supports(BorlandIDEServices, IOTAServices, mServices) then
  begin
    FNotifier := TIdeNotifier.Create;
    FNotifier.FOwner := Self;
    FNotifierRef := FNotifier;
    FNotifierIndex := mServices.AddNotifier(FNotifierRef);
  end;
  // Die IDE lädt das letzte Projekt oft vor dem Plugin: ein schon geladenes gilt als eben geöffnet.
  if Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    mGroup := mModules.MainProjectGroup;
    if (mGroup <> nil) and (mGroup.ActiveProject <> nil) then
    begin
      Opened(mGroup.ActiveProject.FileName);
    end;
  end;
end;

destructor TAtlasIdeRuleChecksNotice.Destroy;
var
  mServices: IOTAServices;
begin
  // Erst abmelden, dann freigeben (#493).
  if FNotifier <> nil then
  begin
    FNotifier.FOwner := nil;
  end;
  if (FNotifierIndex >= 0) and Supports(BorlandIDEServices, IOTAServices, mServices) then
  begin
    mServices.RemoveNotifier(FNotifierIndex);
  end;
  FNotifierRef := nil;
  FToast.Free;
  FCore.Free;
  inherited;
end;

procedure TAtlasIdeRuleChecksNotice.Opened(const AFileName: string);
var
  mConfig, mText: string;
begin
  // Ist das Modul an, nicht einmal die Datei lesen.
  if TAtlasSettingsHost.ModuleOn(cModule) then
  begin
    Exit;
  end;
  mConfig := TAtlasRuleChecksNotice.ConfigFor(TPath.GetFullPath(AFileName), ConfigExists);
  if mConfig = '' then
  begin
    Exit;
  end;
  try
    mText := TAtlasTextFile.Load(mConfig).Text;
  except
    on E: Exception do
    begin
      if not TAtlasTextFile.IsReadError(E) then
      begin
        raise;
      end;
      Exit;
    end;
  end;
  if FCore.Wanted(mConfig, mText, TAtlasSettingsHost.ModuleOn(cModule)) then
  begin
    Show(AFileName);
  end;
end;

procedure TAtlasIdeRuleChecksNotice.Show(const AProjectFile: string);
var
  mTitle, mText, mCaption: string;
  mTurnOn: TProc;
  mArea: TRect;
begin
  mTitle := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.RuleChecksNoticeTitle);
  mText := TAtlasSettingsStrings.Fmt(TAtlasSettingsTextId.RuleChecksNoticeText, [ExtractFileName(AProjectFile)]);
  mCaption := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.RuleChecksTurnOn);
  mTurnOn := TurnOn(FSwitch);
  if TAtlasNotificationCenter.Default.Notify(TAtlasNotificationSources.cRuleChecks, TAtlasNotificationSeverity.Info,
    mTitle, mText, [TAtlasNotificationCenter.Action(mCaption, mTurnOn)]) <> TAtlasNotificationMode.Show then
  begin
    Exit;
  end;
  if FToast = nil then
  begin
    FToast := TAtlasNoticeWindow.Create(nil);
    FToast.OnAction :=
      procedure(AIndex: Integer)
      begin
        if AIndex = 0 then
        begin
          mTurnOn();
        end;
      end;
  end;
  mArea := Screen.WorkAreaRect;
  if Application.MainForm <> nil then
  begin
    mArea := Application.MainForm.BoundsRect;
  end;
  FToast.Colors := TAtlasIdeStyle.Colors;
  FToast.SetScaling(TAtlasAreaMonitor.PPI(mArea), 1, '', 10);
  FToast.ShowNotice(mTitle, mText, [mCaption], mArea);
end;

class function TAtlasIdeRuleChecksNotice.IsProjectFile(const AFileName: string): Boolean;
var
  mExt: string;
begin
  mExt := ExtractFileExt(AFileName);
  Result := SameText(mExt, '.dproj') or SameText(mExt, '.dpr') or SameText(mExt, '.dpk') or
    SameText(mExt, '.groupproj');
end;

class function TAtlasIdeRuleChecksNotice.ConfigExists(const AFileName: string): Boolean;
begin
  Result := TFile.Exists(AFileName);
end;

class function TAtlasIdeRuleChecksNotice.TurnOn(const ASwitch: TProc<string>): TProc;
var
  mSwitch: TProc<string>;
begin
  mSwitch := ASwitch;
  Result :=
    procedure
    begin
      // Schon eingeschaltet (z. B. über die Optionsseite): nicht wieder ausschalten.
      if not TAtlasSettingsHost.ModuleOn(cModule) then
      begin
        mSwitch(cSwitchKey);
      end;
    end;
end;

end.
