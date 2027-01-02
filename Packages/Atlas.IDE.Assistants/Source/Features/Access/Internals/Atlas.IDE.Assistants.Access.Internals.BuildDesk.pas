/// <summary>Bearbeitet einen Build-Auftrag eines KI-Assistenten vom Übernehmen bis zur Antwort, ohne Open Tools API und
/// Windows.</summary>
/// <remarks>
/// Ablauf hinter dem Eingang Atlas.IDE.Assistants.Access.Internals.BuildIntake (#261, #3932), der nur die wartenden
/// Dateien findet: ablehnen (Pause, Modul fehlt, IDE beschäftigt), Projekt öffnen, Build starten, ein nur dafür
/// geöffnetes Projekt schließen, antworten und protokollieren. Ein Auftrag endet genau einmal: mit seinem Build oder
/// mit Forget, wenn der Eingang vorher angehalten wird. Dann schließt Forget das Projekt und nennt dem Server den Grund
/// (#4309). Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Assistants.Access.Internals.BuildDesk;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Build.Messages,
  Atlas.Plugin.Build.Contract.Requests,
  Atlas.Text.AssistantOrigin.Contract,
  Atlas.IDE.Base.Foundation.BuildRequests,
  Atlas.IDE.Assistants.Access.Contract.Services,
  Atlas.IDE.Assistants.Access.Internals.Activity,
  Atlas.IDE.Assistants.Access.Internals.Log;

type
  /// <summary>Ein übernommener Auftrag, bis er beantwortet ist.</summary>
  IAtlasBuildJob = interface
    ['{7D2C9F41-5A08-4E63-B1F7-C36E0A94D825}']
    /// <summary>Beendet den Auftrag ohne Antwort: schließt das nur für ihn geöffnete Projekt. False, wenn er schon zu
    /// Ende ist.</summary>
    function Leave: Boolean;
    /// <summary>Beendet den Auftrag und beantwortet ihn mit AReport, bei AError &lt;&gt; '' mit diesem Grund; ohne
    /// Wirkung, wenn er schon zu Ende ist.</summary>
    procedure Finish(const AReport: TAtlasBuildReport; const AError: string);
  end;

  /// <summary>Nimmt Aufträge aus einem Ordner an, einen zugleich.</summary>
  TAtlasBuildDesk = class
  private
    /// <summary>Eingangsordner; hierhin gehen die Antworten.</summary>
    FFolder: string;
    /// <summary>Builds des Moduls Build-Pipeline; nil ohne Modul.</summary>
    FRequests: TFunc<IAtlasBuildRequests>;
    /// <summary>Zugang zur IDE.</summary>
    FServices: TAtlasAccessServices;
    /// <summary>Pause und Anzeige „KI-Assistent aktiv“.</summary>
    FActivity: TAtlasAssistantsActivity;
    /// <summary>KI-Protokoll; nil ohne.</summary>
    FLog: TAtlasAssistantsLog;
    /// <summary>Zuletzt gestarteter Auftrag; er weiß selbst, ob er noch läuft.</summary>
    FJob: IAtlasBuildJob;
    /// <summary>Auftrag mit Grund ablehnen: Antwort an den MCP-Server, Eintrag im Protokoll und Meldung.</summary>
    procedure Refuse(const ARequest: TAtlasBuildRequest; const AOrigin: TAtlasAssistantOrigin;
      const AReason: string);
    /// <summary>Beantwortet den Auftrag ARequest mit „beschäftigt“, wenn er nur vorübergehend ein Projekt öffnen will
    /// und die IDE gerade nicht bauen kann; True dann.</summary>
    function Deferred(const ARequest: TAtlasBuildRequest; const ARequests: IAtlasBuildRequests): Boolean;
    /// <summary>Öffnet das Projekt von ARequest und startet seinen Build über ARequests (nil ohne Modul).</summary>
    procedure Build(const ARequest: TAtlasBuildRequest; const AOrigin: TAtlasAssistantOrigin;
      const ARequests: IAtlasBuildRequests);
  public
    /// <summary>Arbeitet mit dem Ordner AFolder. AActivity und ALog (darf nil sein) leben länger als jeder
    /// Build-Rückruf; übrige Parameter wie TAtlasIdeBuildInbox.Create.</summary>
    constructor Create(const AFolder: string; const ARequests: TFunc<IAtlasBuildRequests>;
      AActivity: TAtlasAssistantsActivity; ALog: TAtlasAssistantsLog; const AServices: TAtlasAccessServices);
    /// <summary>Auftrag aus ARequestFile übernehmen und bauen; bei Pause für KI oder ungültigem Auftrag
    /// ablehnen.</summary>
    procedure Process(const ARequestFile: string);
    /// <summary>Der Eingang hält an: Ein laufender Build ruft danach nicht mehr in dieses Modul zurück (Regel 3,
    /// #1906). Der offene Auftrag schließt sein Projekt und bekommt den Grund als Antwort.</summary>
    procedure Forget;
    /// <summary>Ergebnis eines Builds für das Protokoll: Art, Fehler und Warnungen.</summary>
    class function ResultText(AKind: TAtlasCompileKind; const AMessages: TArray<TAtlasCompilerMessage>): string;
      static;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Assistants.Access.Contract.Log,
  Atlas.IDE.Assistants.Access.Internals.BuildInbox,
  Atlas.IDE.Assistants.Access.Internals.Inbox,
  Atlas.IDE.Assistants.Access.Internals.Texts;

type
  /// <summary>Setzt IAtlasBuildJob um. Hält nur Werte sowie Anzeige und Protokoll von TAtlasAccessParts, nicht den
  /// Eingang.</summary>
  TAtlasBuildJob = class(TInterfacedObject, IAtlasBuildJob)
  private
    FFolder: string;
    FRequest: TAtlasBuildRequest;
    FOrigin: TAtlasAssistantOrigin;
    FActivity: TAtlasAssistantsActivity;
    FLog: TAtlasAssistantsLog;
    FOnMessage: TProc<string>;
    /// <summary>Schließt das nur für den Build geöffnete Projekt; nil ohne.</summary>
    FClose: TProc;
    FEnded: Boolean;
    /// <summary>Trägt AText mit der Art AKind in das Protokoll ein.</summary>
    procedure Note(AKind: TAtlasAssistantsLogKind; const AText: string);
    /// <summary>Schreibt die Antwort zu AReport bzw. AError, Protokoll und Meldung.</summary>
    procedure Answer(const AReport: TAtlasBuildReport; const AError: string);
  public
    /// <inheritdoc/>
    function Leave: Boolean;
    /// <inheritdoc/>
    procedure Finish(const AReport: TAtlasBuildReport; const AError: string);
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

/// <summary>Rückruf des Builds, der AJob beendet; eigene Routine, damit er nur den Auftrag festhält.</summary>
function DoneOf(const AJob: IAtlasBuildJob): TAtlasBuildDoneProc;
begin
  Result :=
    procedure(const AReport: TAtlasBuildReport; const AError: string)
    begin
      AJob.Finish(AReport, AError);
    end;
end;

{ TAtlasBuildJob }

function TAtlasBuildJob.Leave: Boolean;
var
  mClose: TProc;
begin
  Result := not FEnded;
  if not Result then
  begin
    Exit;
  end;
  // Vor dem Schließen: Es kann Nachrichten verarbeiten und so noch einmal hierher führen.
  FEnded := True;
  FActivity.BuildEnded;
  mClose := FClose;
  FClose := nil;
  if not Assigned(mClose) then
  begin
    Exit;
  end;
  try
    mClose();
  except
    // Ein Fehler beim Schließen hält die Antwort auf den Auftrag nicht auf.
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Build, E);
  end;
end;

procedure TAtlasBuildJob.Note(AKind: TAtlasAssistantsLogKind; const AText: string);
begin
  if FLog <> nil then
  begin
    FLog.Add(TAtlasAssistantsLog.PlainEntry(AKind, FRequest.Project, FOrigin, AText));
  end;
end;

procedure TAtlasBuildJob.Answer(const AReport: TAtlasBuildReport; const AError: string);
begin
  if AError <> '' then
  begin
    TAtlasFileInbox.Answer(FFolder, FRequest.Id, TAtlasBuildInbox.RefusalText(AError));
    Note(TAtlasAssistantsLogKind.Refused, AError);
    Exit;
  end;
  TAtlasFileInbox.Answer(FFolder, FRequest.Id, TAtlasBuildInbox.SuccessText(AReport));
  Note(TAtlasAssistantsLogKind.Build, TAtlasBuildDesk.ResultText(FRequest.Kind, AReport.Messages));
  if Assigned(FOnMessage) then
  begin
    FOnMessage(TAtlasAssistantsStrings.Fmt(TAtlasAssistantsTextId.BuildFinished,
      [TAtlasAssistantsStrings.Assistant(FOrigin), ExtractFileName(FRequest.Project),
      ErrorCount(AReport.Messages)]));
  end;
end;

procedure TAtlasBuildJob.Finish(const AReport: TAtlasBuildReport; const AError: string);
begin
  // Erst schließen: Der Server wechselt nach der Antwort den Stand der Arbeitskopie, dann darf die IDE sie nicht mehr
  // offen haben.
  if not Leave then
  begin
    Exit;
  end;
  try
    Answer(AReport, AError);
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Build, E);
  end;
end;

{ TAtlasBuildDesk }

constructor TAtlasBuildDesk.Create(const AFolder: string; const ARequests: TFunc<IAtlasBuildRequests>;
  AActivity: TAtlasAssistantsActivity; ALog: TAtlasAssistantsLog; const AServices: TAtlasAccessServices);
begin
  inherited Create;
  FFolder := AFolder;
  FRequests := ARequests;
  FActivity := AActivity;
  FLog := ALog;
  FServices := AServices;
end;

class function TAtlasBuildDesk.ResultText(AKind: TAtlasCompileKind;
  const AMessages: TArray<TAtlasCompilerMessage>): string;
const
  cKinds: array[TAtlasCompileKind] of string = ('make', 'build', 'check', 'make', 'clean', 'link');
begin
  Result := TAtlasAssistantsStrings.Fmt(TAtlasAssistantsTextId.LogBuildResult, [cKinds[AKind],
    ErrorCount(AMessages), CountOf(AMessages, TAtlasCompilerSeverity.Warning)]);
end;

procedure TAtlasBuildDesk.Refuse(const ARequest: TAtlasBuildRequest; const AOrigin: TAtlasAssistantOrigin;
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

function TAtlasBuildDesk.Deferred(const ARequest: TAtlasBuildRequest; const ARequests: IAtlasBuildRequests):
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

procedure TAtlasBuildDesk.Build(const ARequest: TAtlasBuildRequest; const AOrigin: TAtlasAssistantOrigin;
  const ARequests: IAtlasBuildRequests);
var
  mJob: TAtlasBuildJob;
  mReason: string;
  mStarted: Boolean;
begin
  mJob := TAtlasBuildJob.Create;
  FJob := mJob;
  mJob.FFolder := FFolder;
  mJob.FRequest := ARequest;
  mJob.FOrigin := AOrigin;
  mJob.FActivity := FActivity;
  mJob.FLog := FLog;
  mJob.FOnMessage := FServices.Warning;
  mJob.FClose := FServices.OpenForBuild(ARequest);
  if Assigned(FServices.Warning) then
  begin
    FServices.Warning(TAtlasAssistantsStrings.Fmt(TAtlasAssistantsTextId.BuildStarted,
      [TAtlasAssistantsStrings.Assistant(AOrigin), ExtractFileName(ARequest.Project)]));
  end;
  // Die Antwort kommt nach dem Build (Meldungen des Lesers, #528).
  mStarted := False;
  mReason := TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.NoBuildPipeline);
  if ARequests <> nil then
  begin
    // Vor dem Start melden: Ein Build, der sofort scheitert, beendet den Auftrag noch in Start.
    FActivity.BuildStarted(ARequest.Project, TAtlasAssistantsStrings.Display(AOrigin));
    mStarted := ARequests.Start(ARequest, TAtlasBuildInbox.cRequestedBy, DoneOf(FJob), mReason);
  end;
  if not mStarted and (FJob <> nil) and FJob.Leave then
  begin
    Refuse(ARequest, AOrigin, mReason);
  end;
end;

procedure TAtlasBuildDesk.Process(const ARequestFile: string);
var
  mRequest: TAtlasBuildRequest;
  mOrigin: TAtlasAssistantOrigin;
  mReason: string;
  mRequests: IAtlasBuildRequests;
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
  if not Deferred(mRequest, mRequests) then
  begin
    Build(mRequest, mOrigin, mRequests);
  end;
end;

procedure TAtlasBuildDesk.Forget;
var
  mRequests: IAtlasBuildRequests;
  mJob: IAtlasBuildJob;
begin
  mRequests := FRequests();
  if mRequests <> nil then
  begin
    mRequests.Forget(TAtlasBuildInbox.cRequestedBy);
  end;
  mJob := FJob;
  FJob := nil;
  if mJob <> nil then
  begin
    mJob.Finish(Default(TAtlasBuildReport), TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.BuildsStopped));
  end;
  // Auch ohne offenen Auftrag bleibt „baut …“ nicht stehen.
  FActivity.BuildEnded;
end;

end.
