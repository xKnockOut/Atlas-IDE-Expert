/// <summary>Teil „Bilder der Personen“ des Moduls Tracker: Speicher, Netz, Hintergrund und Einstellung.</summary>
/// <remarks>
/// Teil Avatars (#2455) des Moduls Tracker, Rolle Shell: legt den Speicher
/// (Atlas.IDE.Tracker.Issues.Providers.AvatarStore) mit
/// Lader (Atlas.IDE.Tracker.Issues.Providers.AvatarLoad) und Hintergrund an und gibt ihn dem Zeichner
/// (Atlas.IDE.Tracker.Issues.Hosting.Avatars), den alle Fenster nutzen.
/// - issues.avatars wirkt sofort: ApplySettings legt den Speicher an bzw. gibt ihn frei. Aus heißt, der Zeichner hat
///   keine Quelle; dann lädt nichts, und die Fenster lassen die Fläche weg.
/// - Stop trennt zuerst den Zeichner, bricht die laufende Anfrage ab und wartet kurz auf den Hintergrund; danach
///   erreicht nichts mehr das Modul (Regel 3).
/// - Neues Token und geänderte Einstellungen beenden die Ruhezeit vergeblich versuchter Bilder.
/// - Themenwechsel: fertige Kreise freigeben. Andere Pixeldichte braucht nichts, der Zeichner merkt sie je Größe.
/// Nur im Hauptthread; laden, lesen und schreiben im Hintergrund.</remarks>
unit Atlas.IDE.Tracker.Shell.Avatars;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Startet und beendet den Teil.</summary>
  TAtlasTrackerShellAvatars = class
  public
    /// <summary>Zugang zum Tracker von Install bis Uninstall (nil löst); gilt ab dem nächsten Einschalten.</summary>
    class procedure UseAccess(const AAccess: IAtlasTrackerAccess); static;
    /// <summary>Startet den Teil; Bilder nur mit issues.avatars. ATargets: eingetragene Tracker, im Hauptthread.
    /// AFolder: Ordner, in dem „avatars“ entsteht ('' = nur im Speicher).</summary>
    class procedure Start(const ATargets: TFunc<TArray<TAtlasTrackerTarget>>; const AFolder: string); static;
    /// <summary>Beendet den Teil und wartet kurz auf laufende Arbeit.</summary>
    class procedure Stop; static;
    /// <summary>Läuft der Teil, auch bei ausgeschalteten Bildern?</summary>
    class function Started: Boolean; static;
    /// <summary>issues.avatars und die eingetragenen Tracker neu übernehmen; ohne Start nichts.</summary>
    class procedure ApplySettings; static;
    /// <summary>Ein Token wurde gespeichert: Bilder, die ohne es nicht kamen, gleich wieder versuchen.</summary>
    class procedure TokenChanged; static;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.BackgroundJobs,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Tracker.Issues.Contract.Avatars,
  Atlas.IDE.Tracker.Issues.Providers.AvatarStore,
  Atlas.IDE.Tracker.Issues.Providers.AvatarLoad,
  Atlas.IDE.Tracker.Issues.Hosting.Avatars,
  Atlas.IDE.Tracker.Shell.Settings,
  System.DateUtils,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Providers.Environment;

type
  /// <summary>Was nur bei eingeschalteten Bildern lebt; Freigeben schaltet sie aus.</summary>
  TAvatarService = class
  private
    /// <summary>Hintergrund des Speichers.</summary>
    FJobs: TAtlasBackgroundJobs;
    /// <summary>Netzseite des Speichers.</summary>
    FLoader: IAtlasAvatarLoader;
    /// <summary>Speicher; gehört FStoreRef.</summary>
    FStore: TAtlasAvatarStore;
    /// <summary>Hält FStore, auch wenn der Zeichner ihn nicht mehr hat.</summary>
    FStoreRef: IAtlasAvatars;
  public
    /// <summary>Speicher anlegen und dem Zeichner geben.</summary>
    constructor Create(const AAccess: IAtlasTrackerAccess; const ATargets: TFunc<TArray<TAtlasTrackerTarget>>;
      const AFolder: string);
    /// <summary>Zeichner trennen, Anfrage abbrechen, auf den Hintergrund warten.</summary>
    destructor Destroy; override;
    /// <summary>Gelöschte Tracker nicht weiter fragen, neue gleich.</summary>
    procedure SettingsChanged;
    /// <summary>Vergeblich Versuchtes gleich wieder laden.</summary>
    procedure TokenChanged;
  end;

var
  /// <summary>Zugang zum Tracker von Install bis Uninstall.</summary>
  GAccess: IAtlasTrackerAccess;
  /// <summary>Eingetragene Tracker; nil, solange der Teil nicht läuft.</summary>
  GTargets: TFunc<TArray<TAtlasTrackerTarget>>;
  /// <summary>Ordner des Zwischenspeichers.</summary>
  GFolder: string;
  /// <summary>Nur bei eingeschalteten Bildern.</summary>
  GService: TAvatarService;

/// <summary>Hintergrund über AJobs; eigene Routine, damit die Methodenreferenz nur AJobs hält.</summary>
function RunOn(AJobs: TAtlasBackgroundJobs): TAtlasAvatarRun;
begin
  Result :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := AJobs.Run(AWork, ADone);
    end;
end;

/// <summary>Fertige Kreise freigeben; sie entstehen beim nächsten Zeichnen in den neuen Farben.</summary>
procedure ForgetImages;
begin
  TAtlasAvatarPainter.Forget;
end;

/// <summary>Dateizugriff des Moduls.</summary>
function Environment: IAtlasTrackerEnvironment;
begin
  Result := TAtlasTrackerEnvironment.Create;
end;

/// <summary>Jetzt in UTC.</summary>
function UtcNow: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

{ TAvatarService }

constructor TAvatarService.Create(const AAccess: IAtlasTrackerAccess;
  const ATargets: TFunc<TArray<TAtlasTrackerTarget>>; const AFolder: string);
begin
  inherited Create;
  FJobs := TAtlasBackgroundJobs.Create(HInstance, TAtlasFeature.Tracker);
  FLoader := TAtlasAvatarLoader.Create(AAccess, ATargets, RunOn(FJobs));
  FStore := TAtlasAvatarStore.Create(FLoader.Hooks(UtcNow), AFolder, Environment.Files);
  FStoreRef := FStore;
  TAtlasUiTheme.Subscribe(Self, ForgetImages);
  TAtlasAvatarPainter.Source := FStoreRef;
end;

destructor TAvatarService.Destroy;
begin
  TAtlasUiTheme.Unsubscribe(Self);
  // Zuerst der Zeichner: Kein Fenster fragt mehr nach Bildern.
  TAtlasAvatarPainter.Source := nil;
  if FLoader <> nil then
  begin
    FLoader.Stop;
  end;
  // Wartet höchstens TAtlasBackgroundJobs.cDestroyStopMs; die Anfrage ist schon abgebrochen.
  FJobs.Free;
  inherited;
end;

procedure TAvatarService.SettingsChanged;
begin
  FLoader.Forget;
  FStore.RetryAll;
end;

procedure TAvatarService.TokenChanged;
begin
  FStore.RetryAll;
end;

{ TAtlasTrackerShellAvatars }

class procedure TAtlasTrackerShellAvatars.UseAccess(const AAccess: IAtlasTrackerAccess);
begin
  GAccess := AAccess;
end;

class procedure TAtlasTrackerShellAvatars.Start(const ATargets: TFunc<TArray<TAtlasTrackerTarget>>;
  const AFolder: string);
begin
  GTargets := ATargets;
  GFolder := AFolder;
  ApplySettings;
end;

class procedure TAtlasTrackerShellAvatars.Stop;
begin
  FreeAndNil(GService);
  GTargets := nil;
  GFolder := '';
end;

class function TAtlasTrackerShellAvatars.Started: Boolean;
begin
  Result := Assigned(GTargets);
end;

class procedure TAtlasTrackerShellAvatars.ApplySettings;
begin
  if not Started or not TAtlasTrackerShellSettings.Current.IssuesAvatars then
  begin
    FreeAndNil(GService);
  end
  else if GService = nil then
  begin
    GService := TAvatarService.Create(GAccess, GTargets, GFolder);
  end
  else
  begin
    GService.SettingsChanged;
  end;
end;

class procedure TAtlasTrackerShellAvatars.TokenChanged;
begin
  if GService <> nil then
  begin
    GService.TokenChanged;
  end;
end;

end.
