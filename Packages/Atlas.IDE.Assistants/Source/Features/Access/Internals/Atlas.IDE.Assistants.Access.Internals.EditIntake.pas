/// <summary>Eingang für schreibende MCP-Werkzeuge: ändert offene Dateien als einen Rückgängig-Schritt oder hält
/// Änderungen zurück.</summary>
/// <remarks>
/// Eingang für schreibende MCP-Werkzeuge (#397, Protokoll in
/// Atlas.IDE.Assistants.Access.Internals.EditInbox): Das Plugin übernimmt wartende Aufträge,
/// sobald der Ordner sich ändert (Signal bei jedem Takt der Shell alle 100 ms abgefragt, aufgelistet nur
/// nach einem Signal oder alle zwei Sekunden, #1984), ändert den Puffer der
/// offenen Datei als einen Rückgängig-Schritt (nur der geänderte Bereich) und
/// speichert sie, wenn sie vorher gespeichert war. So erscheint die Änderung
/// sofort im Editor, und die Platte stimmt für den MCP-Server wieder. Ob
/// angewendet, abgelehnt oder vom MCP-Server selbst geschrieben wird, und den
/// ganzen Ablauf eines Auftrags führt Atlas.IDE.Assistants.Access.Internals.EditPlan.Run aus
/// (getestet); diese Unit stellt nur den Takt, das Anwenden über die Dienste der Shell und die Antwort.
/// Ist die Datei ungespeichert geändert, bittet der MCP-Server um Zurückhalten und ist
/// assistants.editHoldModified an (#2605), wartet die Änderung in TAtlasIdeHeldEdits
/// auf den Menschen; die Antwort lautet „held“. Jeder Auftrag landet im KI-Protokoll
/// (#2049): angewendet, zurückgehalten oder abgelehnt, mit dem Assistenten (Client und Sitzung, #2616); die Meldung
/// nennt ihn („KI (Assistent A · 3f2a): Run.pas geändert“), OnEdited meldet die Änderung für die Randmarken.</remarks>
unit Atlas.IDE.Assistants.Access.Internals.EditIntake;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Files.Contract,
  Atlas.IDE.Assistants.Access.Contract.Parts,
  Atlas.IDE.Assistants.Access.Internals.Activity,
  Atlas.IDE.Assistants.Access.Internals.InboxPace,
  Atlas.IDE.Assistants.Access.Internals.Log,
  Atlas.IDE.Assistants.Access.Contract.EditMarks,
  Atlas.IDE.Assistants.Access.Internals.FolderSignal,
  Atlas.IDE.Assistants.Access.Contract.Services,
  Atlas.IDE.Assistants.Access.Internals.HeldOffers;

type
  // Alias statt eigenem Typ: Delphi hält gleich aufgebaute Methodenreferenzen für verschieden (E2010 mit
  // TAtlasIdeHost.Warnings).
  TAtlasEditInboxProc = TProc<string>;

  TAtlasIdeEditInbox = class(TInterfacedObject, IAtlasAccessPart)
  public const
    /// <summary>Takt, in dem der Eingang auf neue Aufträge prüft.</summary>
    cTickMs = 100;
  private
    FFolder: string;
    FSignal: TAtlasFolderSignal;
    FPace: TAtlasInboxPace;
    FOnMessage: TAtlasEditInboxProc;
    FApplyEdit: TAtlasAccessApplyEdit;
    FFiles: IAtlasEditorFiles;
    FActivity: TAtlasAssistantsActivity;
    FLog: TAtlasAssistantsLog;
    FHeld: TAtlasIdeHeldEdits;
    FOnEdited: TAtlasEditedProc;
    /// <summary>Rückmeldung nach einer angewendeten Änderung setzen, auch für die zurückgehaltenen
    /// Änderungen.</summary>
    procedure SetOnEdited(const AValue: TAtlasEditedProc);
    /// <summary>Auftrag aus ARequestFile übernehmen und anwenden; bei Pause für KI ablehnen.</summary>
    procedure Process(const ARequestFile: string);
    /// <summary>Eingangsordner samt Resten eines früheren Prozesses löschen; gesperrte Dateien bleiben
    /// liegen.</summary>
    procedure Clean;
  public
    /// <summary>AServices: Dienste der IDE (offene Dateien, Anwenden, Meldungsansicht, Statusfeld); AActivity: Pause
    /// und Anzeige „KI-Assistent aktiv“ (#1906), gehört der Composition; ALog: KI-Protokoll (#2049), gehört der
    /// Composition, darf nil sein.</summary>
    constructor Create(const AServices: TAtlasAccessServices; AActivity: TAtlasAssistantsActivity;
      ALog: TAtlasAssistantsLog);
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Tick;
    /// <inheritdoc/>
    function TickMs: Cardinal;
    /// <summary>Eingangsordner dieses Prozesses.</summary>
    property Folder: string read FFolder;
    /// <summary>Zurückgehaltene Änderungen (#2605); leben mit dem Eingang.</summary>
    property Held: TAtlasIdeHeldEdits read FHeld;
    /// <summary>Angewendete Änderung (auch eine zurückgehaltene nach „Speichern und übernehmen“) für die Randmarken
    /// (#2616); nil = ohne.</summary>
    property OnEdited: TAtlasEditedProc read FOnEdited write SetOnEdited;
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  Atlas.Text.Files,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.IDE.Assistants.Access.Internals.Settings,
  Atlas.IDE.Assistants.Access.Internals.Texts,
  Atlas.IDE.Assistants.Access.Internals.EditInbox,
  Atlas.IDE.Assistants.Access.Internals.Inbox,
  Atlas.IDE.Assistants.Access.Internals.EditPlan,
  Atlas.IDE.Assistants.Access.Internals.LogEntries,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.IDE.Assistants.Access.Contract.Log,
  Atlas.Text.AppData;

{ TAtlasIdeEditInbox }

constructor TAtlasIdeEditInbox.Create(const AServices: TAtlasAccessServices; AActivity: TAtlasAssistantsActivity;
  ALog: TAtlasAssistantsLog);
begin
  inherited Create;
  FFiles := AServices.Files;
  FActivity := AActivity;
  FLog := ALog;
  FOnMessage := AServices.Message;
  FApplyEdit := AServices.ApplyEdit;
  FHeld := TAtlasIdeHeldEdits.Create(AServices, ALog);
  FFolder := TAtlasEditInbox.Folder(TPath.Combine(TAppData.Local, 'Atlas'),
    GetCurrentProcessId);
  Clean;
  FSignal := TAtlasFolderSignal.Create(FFolder);
  FPace := Default(TAtlasInboxPace);
end;

destructor TAtlasIdeEditInbox.Destroy;
begin
  // Wartende Änderungen gehen mit dem Eingang (Regel 3); der MCP-Server hat schon „wartet“ bekommen.
  FHeld.Free;
  // Erst die Beobachtung schließen: Sie hält den Ordner offen.
  FSignal.Free;
  Clean;
  inherited Destroy;
end;

procedure TAtlasIdeEditInbox.SetOnEdited(const AValue: TAtlasEditedProc);
begin
  FOnEdited := AValue;
  FHeld.OnEdited := AValue;
end;

procedure TAtlasIdeEditInbox.Tick;
var
  mRequestFile: string;
begin
  if TAtlasGuard.Disabled(TAtlasFeature.Files) or not FPace.Due(FSignal.Changed, GetTickCount64) then
  begin
    Exit;
  end;
  FSignal.Reopen;
  FPace.Listed(GetTickCount64, False);
  try
    for mRequestFile in TAtlasFileInbox.Pending(FFolder) do
    begin
      Process(mRequestFile);
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Files, E);
  end;
end;

function TAtlasIdeEditInbox.TickMs: Cardinal;
begin
  Result := cTickMs;
end;

procedure TAtlasIdeEditInbox.Clean;
begin
  // Reste eines früheren Prozesses mit derselben Nummer oder dieses Laufs.
  // Gesperrt: bleibt liegen, der Eingang arbeitet trotzdem.
  TTextFiles.DeleteFolder(FFolder);
end;

procedure TAtlasIdeEditInbox.Process(const ARequestFile: string);
var
  mRequest: TAtlasEditRequest;
  mOutcome: TAtlasEditInboxOutcome;
  mApply: TAtlasAccessApplyEdit;
  mUndoName: string;
begin
  if not TAtlasEditInbox.Take(ARequestFile, mRequest) then
  begin
    Exit;
  end;
  // Pause für KI (#1906): ablehnen, ohne dass der MCP-Server selbst schreibt.
  if FActivity.Paused then
  begin
    TAtlasEditInbox.Answer(FFolder, mRequest, False, False,
      TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.RefusedPaused), False);
    TAtlasIdeLogEntries.AddPlain(FLog, TAtlasAssistantsLogKind.Refused, mRequest.FileName, mRequest.Origin,
      TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.RefusedPaused));
    Exit;
  end;
  mApply := FApplyEdit;
  mUndoName := TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.UndoActionMcp);
  // Zurückhalten nur, wenn der MCP-Server darum bittet und der Mensch es eingeschaltet hat (#2605).
  mOutcome := TAtlasEditInboxPlan.Run(FFiles, mRequest.FileName, mRequest.Expected, mRequest.Text,
    mRequest.Hold and TAtlasAssistantsAccessSettings.Current.AssistantsEditHoldModified,
    function(const AEdit: TLspWorkspaceEdit): string
    begin
      Result := mApply(AEdit, TAtlasUnopenedPolicy.WriteToDisk, mUndoName);
    end);
  if mOutcome.Held then
  begin
    TAtlasEditInbox.Answer(FFolder, mRequest, False, False, mOutcome.Reason, True);
    FHeld.Hold(mRequest);
    Exit;
  end;
  TAtlasEditInbox.Answer(FFolder, mRequest, mOutcome.Applied, mOutcome.ServerWrites, mOutcome.Reason, False);
  if not mOutcome.Applied then
  begin
    // Schreibt der MCP-Server selbst (Datei nicht offen), ist nichts abgelehnt.
    if not mOutcome.ServerWrites then
    begin
      TAtlasIdeLogEntries.AddPlain(FLog, TAtlasAssistantsLogKind.Refused, mRequest.FileName, mRequest.Origin,
        mOutcome.Reason);
    end;
    Exit;
  end;
  TAtlasIdeLogEntries.AddEdit(FLog, TAtlasAssistantsLogKind.Edited, mRequest.FileName, mRequest.Origin,
    mRequest.Expected, mRequest.Text);
  FActivity.EditApplied(mRequest.FileName, TAtlasAssistantsStrings.Display(mRequest.Origin), GetTickCount64);
  if Assigned(FOnEdited) then
  begin
    FOnEdited(mRequest.FileName, mRequest.Origin, mRequest.Expected, mRequest.Text, mOutcome.Saved);
  end;
  if Assigned(FOnMessage) then
  begin
    FOnMessage(TAtlasAssistantsStrings.Fmt(TAtlasAssistantsTextId.McpEditApplied,
      [TAtlasAssistantsStrings.Assistant(mRequest.Origin), ExtractFileName(mRequest.FileName)]));
  end;
end;

end.
