/// <summary>Gemeinsame Nutzungszählung und Tippquelle von Atlas in der IDE, eine Instanz je Sitzung (#600,
/// #757).</summary>
/// <remarks>Eine Instanz je IDE-Sitzung (Instance), angelegt von der Komposition vor den Tastenkürzel-Tipps und der
/// Willkommensseite:
/// - Usage (TAtlasCommandUsage): Zählung je Befehl in
///   %LOCALAPPDATA%\Atlas\usage.json (nur Kennung, Zähler, Datum) und der
///   Zustand der Tipps samt Abschnitt "discover" in
///   %LOCALAPPDATA%\Atlas\shortcut-tips.json. Die Tastenkürzel-Tipps (#600)
///   zählen hinein, die Karte „Atlas entdecken“ (#757) liest daraus und
///   schreibt ihren Abschnitt; beide teilen sich so eine Datei, ohne sich
///   gegenseitig zu überschreiben. Gespeichert wird cSaveDelayMs nach der letzten
///   Änderung (Changed), sofort mit SaveNow und beim Entladen.
/// - tips.usageTracking (TipsUsageTracking): aus = Count zählt nichts.
/// - Tips: tips.json aus dem Installationsordner (neben den BPLs oder eine
///   Ebene darüber, wie whatsnew.json, #756), einmal je Sitzung gelesen.
/// Nur lokal, nichts wird versendet; Protokoll ohne Pfade und Befehlsnamen.</remarks>
unit Atlas.IDE.Base.Commands.Hosting.Usage;

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls,
  Atlas.Plugin.Commands.Usage,
  Atlas.Plugin.Commands.Tips;

type
  TAtlasIdeCommandUsage = class
  public const
    /// <summary>Speichern so lange nach der letzten Änderung.</summary>
    cSaveDelayMs = 5000;
  private class var
    FInstance: TAtlasIdeCommandUsage;
  private
    FUsage: TAtlasCommandUsage;
    FSaveTimer: TTimer;
    FTips: TAtlasTips;
    FFolder: string;
    FInstallFolder: string;
    FTipsLoaded: Boolean;
    FOnReset: TProc;
    /// <summary>Zeitgeber abgelaufen: speichert die gesammelte Zählung.</summary>
    procedure SaveTick(Sender: TObject);
    /// <summary>Lädt die Tipps aus tips.json neben dem Package; ohne Datei keine.</summary>
    procedure LoadTips;
  public
    /// <summary>Zählung, geladen aus den Dateien unter AppData; AInstallFolder ist der Ordner der Packages, neben
    /// denen tips.json liegt.</summary>
    constructor Create(const AInstallFolder: string);
    destructor Destroy; override;
    /// <summary>Die Zählung der Sitzung oder nil (vor dem Laden, im Minimalmodus).</summary>
    class function Instance: TAtlasIdeCommandUsage; static;
    /// <summary>%LOCALAPPDATA%\Atlas\shortcut-tips.json (Zustand der Tipps, Abschnitt "discover").</summary>
    class function TipsFile: string; static;
    /// <summary>%LOCALAPPDATA%\Atlas\usage.json (Zählung).</summary>
    class function UsageFile: string; static;
    /// <summary>Ordner mit tips.json: neben dem Plugin oder eine Ebene darüber; '' ohne Datei.</summary>
    class function FindFolder(const APluginDir: string): string; static;
    /// <summary>„Zählung zurücksetzen“ (Einstellungen): alle Zähler auf null und sofort speichern; ohne Instanz
    /// direkt in der Datei.</summary>
    class procedure ResetCounts; static;
    /// <summary>Nutzung je Befehl für die Tastenkürzel-Übersicht (#520, #600); False ohne Zählung der Sitzung.
    /// </summary>
    class function UsageOf(const AId: string; out AEntry: TAtlasCommandUsageEntry): Boolean; static;
    /// <summary>tips.usageTracking übernehmen (beim Laden und nach jeder Änderung der Einstellungen).</summary>
    procedure ApplySettings;
    /// <summary>Etwas geändert: gesammelt nach cSaveDelayMs speichern.</summary>
    procedure Changed;
    /// <summary>Sofort speichern, was sich geändert hat („Nicht mehr zeigen“ soll einen Absturz überstehen).
    /// </summary>
    procedure SaveNow;
    /// <summary>Tipps aus tips.json; leer ohne Datei.</summary>
    function Tips: TAtlasTips;
    /// <summary>Installationsordner mit tips.json; '' ohne.</summary>
    function Folder: string;
    /// <summary>Nutzungszählung je Befehl.</summary>
    property Usage: TAtlasCommandUsage read FUsage;
    /// <summary>Nach „Zählung zurücksetzen“, z. B. für die Karte „Atlas entdecken“.</summary>
    property OnReset: TProc read FOnReset write FOnReset;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.DataFile,
  Atlas.Plugin.Settings.Access,
  Atlas.Text.AppData;

function LocalAppData: string;
begin
  Result := TAppData.Local;
  if Result = '' then
  begin
    Result := TPath.GetTempPath;
  end;
end;

{ TAtlasIdeCommandUsage }

constructor TAtlasIdeCommandUsage.Create(const AInstallFolder: string);
begin
  inherited Create;
  FInstallFolder := AInstallFolder;
  FUsage := TAtlasCommandUsage.Create;
  try
    FUsage.LoadFromFiles(TipsFile, UsageFile);
  except
    // Netz: Kaputte oder gesperrte Dateien behandelt TAtlasDataFile selbst (.defekt bzw. nicht
    // überschreiben); hier landet nur Unerwartetes, und die IDE merkt nichts.
    on E: Exception do
      TAtlasGuard.Log('Nutzungszählung: Laden: ' + E.ClassName);
  end;
  FSaveTimer := TTimer.Create(nil);
  FSaveTimer.Enabled := False;
  FSaveTimer.Interval := cSaveDelayMs;
  FSaveTimer.OnTimer := SaveTick;
  FInstance := Self;
  ApplySettings;
end;

destructor TAtlasIdeCommandUsage.Destroy;
begin
  if FInstance = Self then
  begin
    FInstance := nil;
  end;
  FreeAndNil(FSaveTimer);
  try
    FUsage.SaveToFiles(TipsFile, UsageFile);
  except
    // Beim Entladen nichts an die IDE.
    on E: Exception do
      TAtlasGuard.Log('Nutzungszählung: Speichern beim Entladen: ' + E.ClassName);
  end;
  FUsage.Free;
  inherited;
end;

procedure TAtlasIdeCommandUsage.SaveTick(Sender: TObject);
begin
  FSaveTimer.Enabled := False;
  TAtlasGuard.Run(TAtlasFeature.ShortcutTips,
    procedure
    begin
      FUsage.SaveToFiles(TipsFile, UsageFile);
    end);
end;

procedure TAtlasIdeCommandUsage.LoadTips;
var
  mJson: string;
begin
  FTipsLoaded := True;
  FTips := nil;
  FFolder := FindFolder(FInstallFolder);
  if (FFolder <> '') and TAtlasDataFile.TryRead(FFolder + TAtlasTipCatalog.cFileName, mJson) then
  begin
    FTips := TAtlasTipCatalog.Parse(mJson);
  end;
  // Anonym: nur die Zahl.
  TAtlasGuard.Log(Format('Tipps (#757): %d aus tips.json', [Length(FTips)]));
end;

class function TAtlasIdeCommandUsage.Instance: TAtlasIdeCommandUsage;
begin
  Result := FInstance;
end;

class function TAtlasIdeCommandUsage.TipsFile: string;
begin
  Result := TAtlasCommandUsage.DefaultFile(LocalAppData);
end;

class function TAtlasIdeCommandUsage.UsageFile: string;
begin
  Result := TAtlasCommandUsage.DefaultUsageFile(LocalAppData);
end;

class function TAtlasIdeCommandUsage.FindFolder(const APluginDir: string): string;
var
  mCandidate: string;
begin
  Result := '';
  if APluginDir = '' then
  begin
    Exit;
  end;
  mCandidate := IncludeTrailingPathDelimiter(APluginDir);
  if FileExists(mCandidate + TAtlasTipCatalog.cFileName) then
  begin
    Exit(mCandidate);
  end;
  mCandidate := IncludeTrailingPathDelimiter(ExpandFileName(mCandidate + '..'));
  if FileExists(mCandidate + TAtlasTipCatalog.cFileName) then
  begin
    Result := mCandidate;
  end;
end;

class procedure TAtlasIdeCommandUsage.ResetCounts;
var
  mUsage: TAtlasCommandUsage;
begin
  if FInstance <> nil then
  begin
    FInstance.FUsage.ResetCounts;
    FInstance.SaveNow;
    if Assigned(FInstance.FOnReset) then
    begin
      FInstance.FOnReset();
    end;
  end
  else
  begin
    mUsage := TAtlasCommandUsage.Create;
    try
      mUsage.LoadFromFiles(TipsFile, UsageFile);
      mUsage.ResetCounts;
      mUsage.SaveToFiles(TipsFile, UsageFile);
    finally
      mUsage.Free;
    end;
  end;
  // Anonym: nur die Aktion.
  TAtlasGuard.Log('Nutzungszählung zurückgesetzt (#757)');
end;

class function TAtlasIdeCommandUsage.UsageOf(const AId: string; out AEntry: TAtlasCommandUsageEntry): Boolean;
begin
  AEntry := TAtlasCommandUsageEntry.Create(AId);
  Result := (FInstance <> nil) and FInstance.Usage.Find(AId, AEntry);
end;

procedure TAtlasIdeCommandUsage.ApplySettings;
begin
  FUsage.Tracking := TAtlasSettings.Current.TipsUsageTracking;
end;

procedure TAtlasIdeCommandUsage.Changed;
begin
  if FSaveTimer = nil then
  begin
    Exit;
  end;
  // Gesammelt speichern: nicht bei jedem Klick auf die Platte.
  FSaveTimer.Enabled := False;
  FSaveTimer.Enabled := True;
end;

procedure TAtlasIdeCommandUsage.SaveNow;
begin
  if FSaveTimer <> nil then
  begin
    FSaveTimer.Enabled := False;
  end;
  FUsage.SaveToFiles(TipsFile, UsageFile);
end;

function TAtlasIdeCommandUsage.Tips: TAtlasTips;
begin
  if not FTipsLoaded then
  begin
    LoadTips;
  end;
  Result := FTips;
end;

function TAtlasIdeCommandUsage.Folder: string;
begin
  if not FTipsLoaded then
  begin
    LoadTips;
  end;
  Result := FFolder;
end;

end.
