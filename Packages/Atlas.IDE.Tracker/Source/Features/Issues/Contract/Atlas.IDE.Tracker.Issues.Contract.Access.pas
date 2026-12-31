/// <summary>Zugang zum Issue-Tracker und zum Build-Server: Vertrag und was beide Zugänge brauchen.</summary>
/// <remarks>
/// - IAtlasCiAccess: Anbieter und Transport des Build-Servers, umgesetzt in
///   Atlas.IDE.Tracker.Issues.Providers.CiAccess.
/// - TAtlasAccessParts und die Fabriken der Anbieter: was die Shell beiden
///   Zugängen mitgibt.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Access;

interface

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Prompts,
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Alle Anbieter des Issue-Trackers, je Aufruf neu (der Hintergrund bekommt eigene).</summary>
  TAtlasTrackerProvidersFactory = reference to function: TArray<IAtlasTrackerProvider>;

  /// <summary>CI-Anbieter zum Namen ("jenkins"), je Aufruf neu; nil, wenn es ihn nicht gibt.</summary>
  TAtlasCiProviderFactory = reference to function(const AName: string): IAtlasCiProvider;

  /// <summary>Was beide Zugänge brauchen: Anmeldespeicher, Transporte, Rückfragen und die Meldungsansicht.
  /// </summary>
  TAtlasAccessParts = record
    Credentials: IAtlasCiCredentialStore;
    Transports: IAtlasCiTransports;
    /// <summary>Rückfrage nach Benutzer und Token; bei jedem Gebrauch neu gefragt, die Fenster kommen erst nach den
    /// Zugängen.</summary>
    Prompts: TFunc<IAtlasTrackerPrompts>;
    /// <summary>Zeile in die Meldungsansicht, sichtbar gemacht (folgt immer auf eine Aktion des Benutzers).</summary>
    Notice: TProc<string>;
    /// <summary>Ein Token des Issue-Trackers wurde gespeichert, im Hauptthread; nil = niemand fragt danach.</summary>
    TokenSaved: TProc;
    /// <summary>AText an Notice, sofern gesetzt.</summary>
    procedure Say(const AText: string);
  end;

  /// <summary>Zugang zum Build-Server; die Kachel „Testergebnisse“ hält ihn, auch im Hintergrund-Thread.</summary>
  IAtlasCiAccess = interface
    ['{7C1F4E9B-2A6D-4B83-9E50-D84A3C7B1F62}']
    /// <summary>CI-Anbieter mit dem Namen AName; nil, wenn es ihn nicht gibt.</summary>
    function Provider(const AName: string): IAtlasCiProvider;
    /// <summary>Transport für AJob mit dem Zugang aus dem Anmeldespeicher (ohne Dialog); im Hintergrund.</summary>
    function Transport(const AJob: TAtlasCiJob): IAtlasCiTransport;
    /// <summary>Zugang für AJob abfragen (Felder je Anbieter) und speichern; leere Felder entfernen ihn. True, wenn
    /// sich etwas geändert hat. Hauptthread.</summary>
    function EnterCredentials(const AJob: TAtlasCiJob): Boolean;
  end;

  /// <summary>Tracker-Anbieter zum Namen ("github", "youtrack"); nil, wenn es ihn nicht gibt.</summary>
  TAtlasTrackerProviderHook = reference to function(const AName: string): IAtlasTrackerProvider;

  /// <summary>Transport für ATarget mit dem Token aus dem Anmeldespeicher; nil ohne Token. Läuft im
  /// Hintergrund-Thread.</summary>
  TAtlasTrackerTransportHook = reference to function(const AProvider: IAtlasTrackerProvider;
    const ATarget: TAtlasTrackerTarget): IAtlasCiTransport;

  /// <summary>Zugang für ATarget abfragen und speichern (Dialog); True, wenn sich etwas geändert hat.</summary>
  TAtlasTrackerCredentialsHook = reference to function(const AProvider: IAtlasTrackerProvider;
    const ATarget: TAtlasTrackerTarget): Boolean;

implementation

{ TAtlasAccessParts }

procedure TAtlasAccessParts.Say(const AText: string);
begin
  if Assigned(Notice) then
  begin
    Notice(AText);
  end;
end;

end.
