/// <summary>Eingang für Builds von KI-Assistenten: übernimmt wartende Aufträge von build_project und baut über die
/// IDE.</summary>
/// <remarks>
/// Eingang für Builds von KI-Assistenten (#261, Protokoll in Atlas.IDE.Assistants.Access.Internals.BuildInbox):
/// Sobald der Ordner sich ändert (Signal bei jedem Takt der Shell alle 250 ms abgefragt, aufgelistet nur nach einem
/// Signal, bei liegen gebliebenen Aufträgen oder alle zwei Sekunden, #1984), übernimmt das Plugin einen wartenden
/// Auftrag des MCP-Werkzeugs build_project, baut über den Vertrag IAtlasBuildRequests des Moduls Build-Pipeline
/// (#1888) und antwortet mit Ergebnis und Compilermeldungen. Fehlt das Modul, lehnt der Eingang mit Grund ab. Ist das
/// Projekt nicht offen, öffnet der Eingang es zuvor (mit „group“ die ganze Projektgruppe, sonst zur aktuellen Gruppe
/// hinzu, #1904): So baut auch eine frisch gestartete Bau-IDE (Tools/Build-Ide.ps1). Das gebaute Projekt wird das
/// aktive der Gruppe (#2895): Ein folgendes debug_start ohne "project" und „Start“ des Benutzers treffen dasselbe
/// Projekt. Ein Auftrag mit "temporary" (#3932, Arbeitskopie eines früheren Standes) öffnet sein Projekt nur für den
/// Build, lässt das aktive Projekt und schließt es vor der Antwort wieder; baut oder debuggt der Benutzer gerade,
/// antwortet der Eingang gleich mit „beschäftigt“, ohne etwas zu öffnen, und der Server fragt später erneut. Ob ein
/// nicht offenes Projekt geöffnet werden darf, hat der MCP-Server vorher nach mcp.openProjects entschieden. Immer nur
/// ein Auftrag zugleich; die übrigen warten, bis der Läufer frei ist (der MCP-Server zieht sie nach seiner Frist
/// zurück). Was mit einem übernommenen Auftrag geschieht, steht in Atlas.IDE.Assistants.Access.Internals.BuildDesk.
/// Abschaltbar über die Einstellung „Builds für KI-Assistenten“ (McpBuild); dann läuft der Eingang nicht, und
/// der MCP-Server meldet „nicht angenommen“. Jeder Auftrag landet im KI-Protokoll (#2049): Ergebnis mit Fehlern
/// und Warnungen oder der Grund der Ablehnung, mit dem Assistenten des Auftrags (Client und Sitzung, #2616);
/// auch die Meldungen nennen ihn.</remarks>
unit Atlas.IDE.Assistants.Access.Internals.BuildIntake;

interface

uses
  System.SysUtils,
  Atlas.IDE.Assistants.Access.Contract.Parts,
  Atlas.IDE.Assistants.Access.Internals.Activity,
  Atlas.IDE.Assistants.Access.Internals.BuildDesk,
  Atlas.IDE.Assistants.Access.Internals.InboxPace,
  Atlas.IDE.Assistants.Access.Internals.Log,
  Atlas.IDE.Base.Foundation.BuildRequests,
  Atlas.IDE.Assistants.Access.Contract.Services,
  Atlas.IDE.Assistants.Access.Internals.FolderSignal;

type
  // Alias statt eigenem Typ: Delphi hält gleich aufgebaute Methodenreferenzen für verschieden (E2010 mit
  // TAtlasIdeHost.Warnings).
  TAtlasBuildInboxProc = TProc<string>;

  TAtlasIdeBuildInbox = class(TInterfacedObject, IAtlasAccessBuilds)
  public const
    /// <summary>Takt, in dem der Eingang auf neue Anfragen prüft.</summary>
    cTickMs = 250;
  private
    FFolder: string;
    FSignal: TAtlasFolderSignal;
    FPace: TAtlasInboxPace;
    FRequests: TFunc<IAtlasBuildRequests>;
    /// <summary>Bearbeitet die gefundenen Aufträge.</summary>
    FDesk: TAtlasBuildDesk;
    /// <summary>Eingangsordner samt Resten eines früheren Prozesses löschen; gesperrte Dateien bleiben
    /// liegen.</summary>
    procedure Clean;
  public
    /// <summary>ARequests liefert die Builds des Moduls Build-Pipeline (nil ohne Modul). AActivity: Pause und
    /// Anzeige „KI-Assistent aktiv“ (#1906), gehört TAtlasAccessParts und lebt länger als jeder
    /// Build-Rückruf. ALog: KI-Protokoll (#2049), gehört wie AActivity TAtlasAccessParts, darf nil sein. AServices:
    /// Zeile für die Meldungsansicht (Warning) und Öffnen des Projekts eines Auftrags.</summary>
    constructor Create(const ARequests: TFunc<IAtlasBuildRequests>; AActivity: TAtlasAssistantsActivity;
      ALog: TAtlasAssistantsLog; const AServices: TAtlasAccessServices);
    /// <inheritdoc/>
    procedure Tick;
    /// <inheritdoc/>
    function TickMs: Cardinal;
    /// <inheritdoc/>
    procedure Forget;
    /// <summary>Gibt Signal und Bearbeitung frei; der Ordner bleibt.</summary>
    destructor Destroy; override;
    /// <summary>Eingangsordner dieses Prozesses.</summary>
    property Folder: string read FFolder;
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  Atlas.Text.Files,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Assistants.Access.Internals.BuildInbox,
  Atlas.IDE.Assistants.Access.Internals.Inbox,
  Atlas.Text.AppData;

var
  /// <summary>Ordner dieses Prozesses schon einmal aufgeräumt?</summary>
  GCleaned: Boolean;

{ TAtlasIdeBuildInbox }

constructor TAtlasIdeBuildInbox.Create(const ARequests: TFunc<IAtlasBuildRequests>;
  AActivity: TAtlasAssistantsActivity; ALog: TAtlasAssistantsLog; const AServices: TAtlasAccessServices);
begin
  inherited Create;
  FRequests := ARequests;
  FFolder := TAtlasBuildInbox.Folder(TPath.Combine(TAppData.Local, 'Atlas'),
    GetCurrentProcessId);
  // Nur beim ersten Start in diesem Prozess aufräumen (Reste eines früheren Prozesses mit derselben Nummer).
  // Startet der Eingang neu (Einstellungen neu angewendet, Projektgruppe geöffnet), bleiben wartende und
  // laufende Aufträge liegen; sonst stellte der Auftraggeber sie neu und dasselbe Projekt würde wieder gebaut.
  if not GCleaned then
  begin
    Clean;
    GCleaned := True;
  end;
  FSignal := TAtlasFolderSignal.Create(FFolder);
  FPace := Default(TAtlasInboxPace);
  FDesk := TAtlasBuildDesk.Create(FFolder, ARequests, AActivity, ALog, AServices);
end;

destructor TAtlasIdeBuildInbox.Destroy;
begin
  // Ordner nicht leeren: Ein laufender Build antwortet noch hinein, ein wartender Auftrag gilt beim nächsten Start.
  FDesk.Free;
  FSignal.Free;
  inherited Destroy;
end;

procedure TAtlasIdeBuildInbox.Tick;
var
  mPending: TArray<string>;
  mRequests: IAtlasBuildRequests;
begin
  mRequests := FRequests();
  if TAtlasGuard.Disabled(TAtlasFeature.Build) or ((mRequests <> nil) and mRequests.Busy) then
  begin
    Exit;
  end;
  // Erst nach der Prüfung auf „belegt“ abfragen: Ein Signal während eines Builds bleibt so stehen.
  if not FPace.Due(FSignal.Changed, GetTickCount64) then
  begin
    Exit;
  end;
  FSignal.Reopen;
  try
    mPending := TAtlasFileInbox.Pending(FFolder);
    // Nur einer je Takt: Liegen mehr, listet der nächste Takt wieder.
    FPace.Listed(GetTickCount64, Length(mPending) > 1);
    if Length(mPending) > 0 then
    begin
      FDesk.Process(mPending[0]);
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Build, E);
  end;
end;

function TAtlasIdeBuildInbox.TickMs: Cardinal;
begin
  Result := cTickMs;
end;

procedure TAtlasIdeBuildInbox.Forget;
begin
  FDesk.Forget;
end;

procedure TAtlasIdeBuildInbox.Clean;
begin
  // Reste eines früheren Prozesses mit derselben Nummer.
  // Gesperrt: bleibt liegen, der Eingang arbeitet trotzdem.
  TTextFiles.DeleteFolder(FFolder);
end;

end.
