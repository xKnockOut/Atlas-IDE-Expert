/// <summary>Eingang für Rückfragen von KI-Assistenten (MCP-Werkzeug ask_user): Frage übernehmen, zeigen und die Antwort
/// zurückgeben.</summary>
/// <remarks>
/// Eingang für Rückfragen von KI-Assistenten (#2620, MCP-Werkzeug ask_user; Protokoll und Warteschlange in
/// Atlas.IDE.Assistants.Access.Internals.Questions): Sobald der Ordner sich ändert (Signal bei jedem Takt der Shell
/// alle 100 ms abgefragt, aufgelistet nur nach einem Signal oder alle zwei Sekunden, wie die anderen Eingänge),
/// übernimmt das Plugin
/// eine Frage, meldet sie in der Benachrichtigungszentrale (nur Text) und zeigt sie im nicht modalen Fenster
/// „KI-Assistent fragt“. Weitere Fragen warten in der Reihenfolge ihres Eingangs; „Später“ stellt eine zurück. Das
/// Statusfeld zeigt „KI: n Fragen offen“, ein Klick holt alle zurückgestellten wieder nach vorn. Läuft die Frist ab,
/// antwortet der Eingang „timeout“; bei „Pause für KI“ (#1906) lehnt er neue Fragen gleich ab. Beim Stoppen beantwortet
/// er alle offenen mit „declined“; Fenster und Statusfeld gehen mit ihm (Modulregel 3 in docs/Architektur.md). Jede
/// Frage landet im KI-Protokoll (#2049).</remarks>
unit Atlas.IDE.Assistants.Access.Internals.QuestionIntake;

interface

uses
  System.SysUtils,
  System.Types,
  Atlas.IDE.Assistants.Access.Contract.Parts,
  Atlas.IDE.Assistants.Access.Internals.Activity,
  Atlas.IDE.Assistants.Access.Internals.InboxPace,
  Atlas.IDE.Assistants.Access.Contract.Questions,
  Atlas.IDE.Assistants.Access.Internals.Questions,
  Atlas.IDE.Assistants.Access.Internals.Log,
  Atlas.IDE.Assistants.Access.Internals.FolderSignal,
  Atlas.IDE.Assistants.Access.Contract.Services;

type
  TAtlasIdeQuestionInbox = class(TInterfacedObject, IAtlasAccessPart)
  public const
    cFieldId = 'atlas.assistants.questions';
    cTickMs = 100;
  private
    FFolder: string;
    FSignal: TAtlasFolderSignal;
    FPace: TAtlasInboxPace;
    FQueue: TAtlasQuestionQueue;
    FView: IAtlasQuestionView;
    FNewView: TAtlasQuestionViewFactory;
    FStatusItem: TAtlasAccessStatusItem;
    FActivity: TAtlasAssistantsActivity;
    FLog: TAtlasAssistantsLog;
    /// <summary>Frage aus ARequestFile übernehmen und einreihen; eine ungültige Frage gilt als abgelehnt.</summary>
    procedure Process(const ARequestFile: string);
    /// <summary>Abgelaufene Fragen als „Zeit abgelaufen“ beantworten und die Anzeige nachführen.</summary>
    procedure Expire;
    /// <summary>Antwort mit Status AStatus zur Frage AQuestion schreiben und im Protokoll eintragen.</summary>
    procedure Reply(const AQuestion: TAtlasQuestion; AStatus: TAtlasQuestionStatus; const AAnswer: string);
    /// <summary>Benutzer hat die Frage AId mit AAnswer beantwortet.</summary>
    procedure Answered(const AId, AAnswer: string);
    /// <summary>Benutzer stellt die Frage AId zurück.</summary>
    procedure Later(const AId: string);
    /// <summary>Benutzer lehnt die Frage AId ab.</summary>
    procedure Cancelled(const AId: string);
    /// <summary>Klick auf das Statusfeld: zurückgestellte Fragen wieder zeigen.</summary>
    procedure StatusClicked(APoint: TPoint);
    /// <summary>Anzeige der Fragen anlegen, falls es sie noch nicht gibt.</summary>
    procedure EnsureView;
  public
    /// <summary>AActivity: Pause für KI-Assistenten; ALog: KI-Protokoll, darf nil sein; beide gehören
    /// TAtlasAccessParts und leben länger als der Eingang. ANewView legt das Fenster an, AStatusItem setzt das
    /// Statusfeld.</summary>
    constructor Create(AActivity: TAtlasAssistantsActivity; ALog: TAtlasAssistantsLog;
      const ANewView: TAtlasQuestionViewFactory; const AStatusItem: TAtlasAccessStatusItem);
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Tick;
    /// <inheritdoc/>
    function TickMs: Cardinal;
    /// <summary>Fenster und Statusfeld nach der Warteschlange richten.</summary>
    procedure Present;
    /// <summary>Text für das Statusfeld; '' ohne offene Frage.</summary>
    class function StatusText(ACount: Integer): string; static;
    /// <summary>Texte für unlesbare Aufträge in der Sprache der Oberfläche.</summary>
    class function Texts: TAtlasQuestionTexts; static;
    /// <summary>Titel für eine Frage von AClient ('' unbekannt).</summary>
    class function CaptionFor(const AClient: string): string; static;
    /// <summary>Eingangsordner dieses Prozesses.</summary>
    property Folder: string read FFolder;
    /// <summary>Warteschlange der offenen Fragen.</summary>
    property Queue: TAtlasQuestionQueue read FQueue;
    /// <summary>Anzeige der Fragen; nil, solange keine angelegt ist.</summary>
    property View: IAtlasQuestionView read FView;
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  Atlas.Text.Files,
  Atlas.Text.AssistantOrigin.Contract,
  Atlas.Plugin.Status.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Contract,
  Atlas.IDE.Assistants.Access.Internals.Inbox,
  Atlas.IDE.Assistants.Access.Internals.HeldOffers,
  Atlas.IDE.Assistants.Access.Internals.Texts,
  Atlas.IDE.Assistants.Access.Contract.Log,
  Atlas.Text.AppData;

var
  /// <summary>Ordner dieses Prozesses schon einmal aufgeräumt?</summary>
  GCleaned: Boolean;

{ TAtlasIdeQuestionInbox }

constructor TAtlasIdeQuestionInbox.Create(AActivity: TAtlasAssistantsActivity; ALog: TAtlasAssistantsLog;
  const ANewView: TAtlasQuestionViewFactory; const AStatusItem: TAtlasAccessStatusItem);
begin
  inherited Create;
  FActivity := AActivity;
  FLog := ALog;
  FNewView := ANewView;
  FStatusItem := AStatusItem;
  FQueue := TAtlasQuestionQueue.Create;
  FFolder := TAtlasQuestionInbox.Folder(TPath.Combine(TAppData.Local, 'Atlas'),
    GetCurrentProcessId);
  // Nur beim ersten Start in diesem Prozess aufräumen: Antworten eines früheren Laufs des Eingangs liest der
  // MCP-Server vielleicht noch.
  if not GCleaned then
  begin
    // Gesperrt: bleibt liegen, der Eingang arbeitet trotzdem.
    TTextFiles.DeleteFolder(FFolder);
    GCleaned := True;
  end;
  FSignal := TAtlasFolderSignal.Create(FFolder);
  FPace := Default(TAtlasInboxPace);
end;

destructor TAtlasIdeQuestionInbox.Destroy;
var
  mQuestion: TAtlasQuestion;
begin
  FSignal.Free;
  // Regel 3: Offene Fragen bekommen „abgelehnt“, danach erreicht nichts mehr dieses Objekt.
  for mQuestion in FQueue.TakeAll do
  begin
    Reply(mQuestion, TAtlasQuestionStatus.Declined, '');
  end;
  FView := nil;
  FStatusItem(TAtlasStatusExtra.Make(cFieldId, '', '', nil));
  FQueue.Free;
  inherited Destroy;
end;

class function TAtlasIdeQuestionInbox.Texts: TAtlasQuestionTexts;
begin
  Result.Unreadable := TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.QuestionUnreadable);
  Result.NoQuestion := TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.QuestionNoText);
end;

class function TAtlasIdeQuestionInbox.CaptionFor(const AClient: string): string;
begin
  if AClient = '' then
  begin
    Result := TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.QuestionCaption);
  end
  else
  begin
    Result := TAtlasAssistantsStrings.Fmt(TAtlasAssistantsTextId.QuestionCaptionClient, [AClient]);
  end;
end;

class function TAtlasIdeQuestionInbox.StatusText(ACount: Integer): string;
begin
  if ACount <= 0 then
  begin
    Result := '';
  end
  else if ACount = 1 then
  begin
    Result := TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.QuestionStatusOne);
  end
  else
  begin
    Result := TAtlasAssistantsStrings.Fmt(TAtlasAssistantsTextId.QuestionStatusMany, [ACount]);
  end;
end;

procedure TAtlasIdeQuestionInbox.Tick;
var
  mRequestFile: string;
begin
  if TAtlasGuard.Disabled(TAtlasFeature.Files) then
  begin
    Exit;
  end;
  try
    Expire;
    if not FPace.Due(FSignal.Changed, GetTickCount64) then
    begin
      Exit;
    end;
    FSignal.Reopen;
    FPace.Listed(GetTickCount64, False);
    for mRequestFile in TAtlasFileInbox.Pending(FFolder) do
    begin
      Process(mRequestFile);
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Files, E);
  end;
end;

function TAtlasIdeQuestionInbox.TickMs: Cardinal;
begin
  Result := cTickMs;
end;

procedure TAtlasIdeQuestionInbox.Expire;
var
  mExpired: TArray<TAtlasQuestion>;
  mQuestion: TAtlasQuestion;
begin
  mExpired := FQueue.TakeExpired(GetTickCount64);
  for mQuestion in mExpired do
  begin
    Reply(mQuestion, TAtlasQuestionStatus.TimedOut, '');
  end;
  if mExpired <> nil then
  begin
    Present;
  end;
end;

procedure TAtlasIdeQuestionInbox.Process(const ARequestFile: string);
var
  mId, mText, mReason: string;
  mQuestion: TAtlasQuestion;
begin
  if not TAtlasFileInbox.Claim(ARequestFile, mId, mText) then
  begin
    Exit;
  end;
  if not TAtlasQuestionInbox.Parse(mId, mText, GetTickCount64, Texts, mQuestion, mReason) then
  begin
    mQuestion.Question := mReason;
    Reply(mQuestion, TAtlasQuestionStatus.Declined, '');
    Exit;
  end;
  // Pause für KI (#1906): keine neuen Fragen.
  if FActivity.Paused then
  begin
    Reply(mQuestion, TAtlasQuestionStatus.Declined, '');
    Exit;
  end;
  FQueue.Add(mQuestion);
  TAtlasNotificationCenter.Default.Notify(TAtlasIdeHeldEdits.cSource, TAtlasNotificationSeverity.Info,
    CaptionFor(TAtlasAssistantsStrings.Display(
      TAtlasAssistantOrigin.Make(mQuestion.Client, mQuestion.Session))), mQuestion.Question);
  Present;
end;

procedure TAtlasIdeQuestionInbox.Reply(const AQuestion: TAtlasQuestion; AStatus: TAtlasQuestionStatus;
  const AAnswer: string);
var
  mDetail: string;
begin
  TAtlasFileInbox.Answer(FFolder, AQuestion.Id, TAtlasQuestionInbox.AnswerText(AStatus, AAnswer));
  if FLog = nil then
  begin
    Exit;
  end;
  case AStatus of
    TAtlasQuestionStatus.Answered:
      mDetail := TAtlasAssistantsStrings.Fmt(TAtlasAssistantsTextId.LogAnswered, [AQuestion.Question, AAnswer]);
    TAtlasQuestionStatus.TimedOut:
      mDetail := TAtlasAssistantsStrings.Fmt(TAtlasAssistantsTextId.LogTimedOut, [AQuestion.Question]);
  else
    mDetail := TAtlasAssistantsStrings.Fmt(TAtlasAssistantsTextId.LogDeclined, [AQuestion.Question]);
  end;
  FLog.Add(TAtlasAssistantsLog.PlainEntry(TAtlasAssistantsLogKind.Question, '',
    TAtlasAssistantOrigin.Make(AQuestion.Client, AQuestion.Session), mDetail));
end;

procedure TAtlasIdeQuestionInbox.EnsureView;
begin
  if FView = nil then
  begin
    FView := FNewView(Answered, Later, Cancelled);
  end;
end;

procedure TAtlasIdeQuestionInbox.Present;
var
  mQuestion: TAtlasQuestion;
  mExtra: TAtlasStatusExtra;
  mShown: Boolean;
begin
  mExtra := Default(TAtlasStatusExtra);
  mExtra.Id := cFieldId;
  mExtra.Text := StatusText(FQueue.Count);
  if mExtra.Text <> '' then
  begin
    mExtra.Hint := TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.QuestionStatusHint);
    mExtra.State := TAtlasStatusState.Yellow;
    mExtra.OnClick := StatusClicked;
  end;
  FStatusItem(mExtra);
  // Das Fenster zeigt die älteste nicht zurückgestellte Frage; sind alle zurückgestellt, bleibt nur das Statusfeld.
  mShown := FQueue.TryCurrent(mQuestion) and not mQuestion.Postponed;
  if not mShown then
  begin
    if FView <> nil then
    begin
      FView.Hide;
    end;
    Exit;
  end;
  EnsureView;
  if not FView.Visible or (FView.ShownId <> mQuestion.Id) then
  begin
    // Zwei Sitzungen desselben Clients unterscheidet die Sitzung (#2616).
    FView.ShowQuestion(mQuestion, CaptionFor(TAtlasAssistantsStrings.Display(
      TAtlasAssistantOrigin.Make(mQuestion.Client, mQuestion.Session))), FQueue.Count - 1);
  end
  else
  begin
    FView.SetWaiting(FQueue.Count - 1);
  end;
end;

procedure TAtlasIdeQuestionInbox.Answered(const AId, AAnswer: string);
var
  mQuestion: TAtlasQuestion;
begin
  if FQueue.TryGet(AId, mQuestion) and FQueue.Remove(AId) then
  begin
    Reply(mQuestion, TAtlasQuestionStatus.Answered, AAnswer);
  end;
  Present;
end;

procedure TAtlasIdeQuestionInbox.Later(const AId: string);
begin
  FQueue.Postpone(AId, True);
  Present;
end;

procedure TAtlasIdeQuestionInbox.Cancelled(const AId: string);
var
  mQuestion: TAtlasQuestion;
begin
  if FQueue.TryGet(AId, mQuestion) and FQueue.Remove(AId) then
  begin
    Reply(mQuestion, TAtlasQuestionStatus.Declined, '');
  end;
  Present;
end;

procedure TAtlasIdeQuestionInbox.StatusClicked(APoint: TPoint);
begin
  FQueue.RecallAll;
  Present;
end;

end.
