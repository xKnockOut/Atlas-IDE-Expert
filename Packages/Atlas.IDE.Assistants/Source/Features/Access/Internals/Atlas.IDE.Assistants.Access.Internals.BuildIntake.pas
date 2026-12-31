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
/// zurück). Abschaltbar über die
/// Einstellung „Builds für KI-Assistenten“ (McpBuild); dann läuft der Eingang nicht, und der MCP-Server meldet „nicht
/// angenommen“. Jeder Auftrag landet im KI-Protokoll (#2049): Ergebnis mit Fehlern und Warnungen oder der Grund der
/// Ablehnung, mit dem Assistenten des Auftrags (Client und Sitzung, #2616); auch die Meldungen nennen ihn.</remarks>
unit Atlas.IDE.Assistants.Access.Internals.BuildIntake;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Build.Contract.Requests,
  Atlas.Plugin.Build.Messages,
  Atlas.Text.AssistantOrigin.Contract,
  Atlas.IDE.Assistants.Access.Contract.Parts,
  Atlas.IDE.Assistants.Access.Internals.Activity,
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
    /// <summary>Zugang zur IDE.</summary>
    FServices: TAtlasAccessServices;
    FActivity: TAtlasAssistantsActivity;
    FLog: TAtlasAssistantsLog;
    /// <summary>Auftrag mit Grund ablehnen: Antwort an den MCP-Server, Eintrag im Protokoll und Meldung.</summary>
    procedure Refuse(const ARequest: TAtlasBuildRequest; const AOrigin: TAtlasAssistantOrigin;
      const AReason: string);
    /// <summary>Auftrag aus ARequestFile übernehmen und bauen; bei Pause für KI oder ungültigem Auftrag
    /// ablehnen.</summary>
    procedure Process(const ARequestFile: string);
    /// <summary>Beantwortet den Auftrag ARequest mit „beschäftigt“, wenn er nur vorübergehend ein Projekt öffnen will
    /// und die IDE gerade nicht bauen kann; True dann.</summary>
    function Deferred(const ARequest: TAtlasBuildRequest; const ARequests: IAtlasBuildRequests): Boolean;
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
    /// <summary>Ergebnis eines Builds für das Protokoll: Art, Fehler und Warnungen.</summary>
    class function ResultText(AKind: TAtlasCompileKind; const AMessages: TArray<TAtlasCompilerMessage>): string;
      static;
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
  Atlas.IDE.Assistants.Access.Internals.Texts,
  Atlas.IDE.Assistants.Access.Contract.Log,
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
  FActivity := AActivity;
  FLog := ALog;
  FServices := AServices;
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
end;

destructor TAtlasIdeBuildInbox.Destroy;
begin
  // Ordner nicht leeren: Ein laufender Build antwortet noch hinein, ein wartender Auftrag gilt beim nächsten Start.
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
      Process(mPending[0]);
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
var
  mRequests: IAtlasBuildRequests;
begin
  // Ein laufender Build ruft danach nicht mehr in dieses Modul zurück (Regel 3, #1906).
  mRequests := FRequests();
  if mRequests <> nil then
  begin
    mRequests.Forget(TAtlasBuildInbox.cRequestedBy);
  end;
  // Der verworfene Rückruf meldet das Ende nicht mehr; sonst bliebe „baut …“ stehen.
  FActivity.BuildEnded;
end;

procedure TAtlasIdeBuildInbox.Clean;
begin
  // Reste eines früheren Prozesses mit derselben Nummer.
  // Gesperrt: bleibt liegen, der Eingang arbeitet trotzdem.
  TTextFiles.DeleteFolder(FFolder);
end;

/// <summary>Gründe für unlesbare Aufträge in der Sprache der Oberfläche (#1458).</summary>
function InboxTexts: TAtlasBuildInboxTexts;
begin
  Result := Default(TAtlasBuildInboxTexts);
  Result.Unreadable := TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.RequestUnreadable);
  Result.NoProject := TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.RequestNoProject);
  Result.UnknownMode := TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.RequestUnknownMode);
end;

/// <summary>Meldungen der Schwere ASeverity.</summary>
function CountOf(const AMessages: TArray<TAtlasCompilerMessage>; ASeverity: TAtlasCompilerSeverity): Integer;
var
  mMessage: TAtlasCompilerMessage;
begin
  Result := 0;
  for mMessage in AMessages do
  begin
    if mMessage.Severity = ASeverity then
    begin
      Inc(Result);
    end;
  end;
end;

function ErrorCount(const AMessages: TArray<TAtlasCompilerMessage>): Integer;
var
  mMessage: TAtlasCompilerMessage;
begin
  Result := 0;
  for mMessage in AMessages do
  begin
    if mMessage.Severity in [TAtlasCompilerSeverity.Error, TAtlasCompilerSeverity.Fatal] then
    begin
      Inc(Result);
    end;
  end;
end;

/// <summary>Antwort nach dem Build in AFolder und Meldung über AOnMessage; hält nur Werte sowie AActivity und
/// ALog von TAtlasAccessParts, nicht den Briefkasten.</summary>
function BuildDone(const AFolder: string; const ARequest: TAtlasBuildRequest; const AOrigin: TAtlasAssistantOrigin;
  AActivity: TAtlasAssistantsActivity; ALog: TAtlasAssistantsLog; const AOnMessage: TAtlasBuildInboxProc):
  TAtlasBuildDoneProc;
begin
  Result :=
    procedure(const AReport: TAtlasBuildReport; const AError: string)
    begin
      AActivity.BuildEnded;
      try
        if AError <> '' then
        begin
          TAtlasFileInbox.Answer(AFolder, ARequest.Id, TAtlasBuildInbox.RefusalText(AError));
          if ALog <> nil then
          begin
            ALog.Add(TAtlasAssistantsLog.PlainEntry(TAtlasAssistantsLogKind.Refused, ARequest.Project, AOrigin,
              AError));
          end;
          Exit;
        end;
        TAtlasFileInbox.Answer(AFolder, ARequest.Id, TAtlasBuildInbox.SuccessText(AReport));
        if ALog <> nil then
        begin
          ALog.Add(TAtlasAssistantsLog.PlainEntry(TAtlasAssistantsLogKind.Build, ARequest.Project, AOrigin,
            TAtlasIdeBuildInbox.ResultText(ARequest.Kind, AReport.Messages)));
        end;
        if Assigned(AOnMessage) then
        begin
          AOnMessage(TAtlasAssistantsStrings.Fmt(TAtlasAssistantsTextId.BuildFinished,
            [TAtlasAssistantsStrings.Assistant(AOrigin), ExtractFileName(ARequest.Project),
            ErrorCount(AReport.Messages)]));
        end;
      except
        on E: Exception do
          TAtlasGuard.Report(TAtlasFeature.Build, E);
      end;
    end;
end;

/// <summary>Führt AClose aus (nil = nichts); ein Fehler dabei hält die Antwort auf den Auftrag nicht auf.</summary>
procedure CloseTemporary(const AClose: TProc);
begin
  if not Assigned(AClose) then
  begin
    Exit;
  end;
  try
    AClose();
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Build, E);
  end;
end;

/// <summary>ADone, nachdem AClose das nur für den Build geöffnete Projekt geschlossen hat: Der Server wechselt nach
/// der Antwort den Stand der Arbeitskopie, dann darf die IDE sie nicht mehr offen haben.</summary>
function ClosingFirst(const AClose: TProc; const ADone: TAtlasBuildDoneProc): TAtlasBuildDoneProc;
begin
  Result :=
    procedure(const AReport: TAtlasBuildReport; const AError: string)
    begin
      CloseTemporary(AClose);
      ADone(AReport, AError);
    end;
end;

class function TAtlasIdeBuildInbox.ResultText(AKind: TAtlasCompileKind;
  const AMessages: TArray<TAtlasCompilerMessage>): string;
const
  cKinds: array[TAtlasCompileKind] of string = ('make', 'build', 'check', 'make', 'clean', 'link');
begin
  Result := TAtlasAssistantsStrings.Fmt(TAtlasAssistantsTextId.LogBuildResult, [cKinds[AKind],
    ErrorCount(AMessages), CountOf(AMessages, TAtlasCompilerSeverity.Warning)]);
end;

procedure TAtlasIdeBuildInbox.Refuse(const ARequest: TAtlasBuildRequest; const AOrigin: TAtlasAssistantOrigin;
  const AReason: string);
begin
  TAtlasFileInbox.Answer(FFolder, ARequest.Id, TAtlasBuildInbox.RefusalText(AReason));
  if FLog <> nil then
  begin
    FLog.Add(TAtlasAssistantsLog.PlainEntry(TAtlasAssistantsLogKind.Refused, ARequest.Project, AOrigin, AReason));
  end;
  if Assigned(FServices.Warning) then
  begin
    FServices.Warning(TAtlasAssistantsStrings.Fmt(TAtlasAssistantsTextId.BuildRefused,
      [TAtlasAssistantsStrings.Assistant(AOrigin), ExtractFileName(ARequest.Project), AReason]));
  end;
end;

function TAtlasIdeBuildInbox.Deferred(const ARequest: TAtlasBuildRequest; const ARequests: IAtlasBuildRequests):
  Boolean;
var
  mReason: string;
begin
  mReason := '';
  if ARequest.Temporary and (ARequests <> nil) then
  begin
    mReason := ARequests.Obstacle;
  end;
  Result := mReason <> '';
  if Result then
  begin
    // Ohne Protokoll und Meldung: Der Server fragt alle paar Sekunden erneut.
    TAtlasFileInbox.Answer(FFolder, ARequest.Id, TAtlasBuildInbox.BusyText(mReason));
  end;
end;

procedure TAtlasIdeBuildInbox.Process(const ARequestFile: string);
var
  mRequest: TAtlasBuildRequest;
  mOrigin: TAtlasAssistantOrigin;
  mReason, mFolder: string;
  mOnMessage: TAtlasBuildInboxProc;
  mRequests: IAtlasBuildRequests;
  mClose: TProc;
  mDone: TAtlasBuildDoneProc;
  mStarted: Boolean;
begin
  if not TAtlasBuildInbox.Take(ARequestFile, InboxTexts, mRequest, mOrigin, mReason) then
  begin
    Exit;
  end;
  // Pause für KI (#1906): ablehnen, bevor ein Projekt geöffnet wird.
  if FActivity.Paused then
  begin
    Refuse(mRequest, mOrigin, TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.RefusedPaused));
    Exit;
  end;
  mRequests := FRequests();
  if Deferred(mRequest, mRequests) then
  begin
    Exit;
  end;
  mClose := FServices.OpenForBuild(mRequest);
  mFolder := FFolder;
  mOnMessage := FServices.Warning;
  if Assigned(mOnMessage) then
  begin
    mOnMessage(TAtlasAssistantsStrings.Fmt(TAtlasAssistantsTextId.BuildStarted,
      [TAtlasAssistantsStrings.Assistant(mOrigin), ExtractFileName(mRequest.Project)]));
  end;
  // Die Antwort kommt nach dem Build (Meldungen des Lesers, #528); der Rückruf hält nur Werte, nicht Self.
  mStarted := False;
  mReason := TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.NoBuildPipeline);
  if mRequests <> nil then
  begin
    // Vor dem Start melden: Ein Build, der sofort scheitert, ruft BuildDone noch in Start.
    FActivity.BuildStarted(mRequest.Project, TAtlasAssistantsStrings.Display(mOrigin));
    mDone := ClosingFirst(mClose, BuildDone(mFolder, mRequest, mOrigin, FActivity, FLog, mOnMessage));
    mStarted := mRequests.Start(mRequest, TAtlasBuildInbox.cRequestedBy, mDone, mReason);
  end;
  if not mStarted then
  begin
    FActivity.BuildEnded;
    CloseTemporary(mClose);
    Refuse(mRequest, mOrigin, mReason);
  end;
end;

end.
