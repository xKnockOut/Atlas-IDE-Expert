/// <summary>Feldleiste im Fenster „Atlas-Issue“: Steuerung zwischen Ansicht und Tracker.</summary>
/// <remarks>
/// Alle Felder des Issues als Leiste, Klick ändert (#2434): Steuerung zwischen IAtlasIssueFieldsView und
/// IAtlasTrackerIssueFields. Was die Leiste zeigt, hält FieldState, die Auswahl zu einem Feld FieldPrompts.
/// - Felder aus dem Zwischenspeicher stehen sofort gesperrt da und werden mit dem Lesen frei. Gelesen wird nach dem
///   Issue (Load); es zählt die neueste Abfrage zum gezeigten Issue, jede andere Antwort verfällt.
/// - Geschrieben wird ein Feld zur Zeit je Issue, im Hintergrund. Mehrere Werte ersetzt der Tracker als ganze Liste,
///   deshalb liest der Hintergrund sie unmittelbar davor und überträgt nur die eigenen Unterschiede.
/// - Ein Dialog (Kommentar, Projekt) verarbeitet Nachrichten: Danach muss noch dasselbe Issue gezeigt werden, sonst
///   geschieht nichts. Ist das Feld inzwischen gesperrt, steht der Grund darunter, und der Kommentar steht beim
///   nächsten Versuch wieder da, mit derselben Auswahl, wer ihn sieht (#2436). Das Ergebnis eines Schreibens gehört
///   seinem Issue; wird inzwischen ein anderes gezeigt, steht es nur im Protokoll.
/// - Ohne klare Antwort (Zeitlimit, kein Netz, nur zum Teil übernommen) kann der Tracker die Änderung haben: Die
///   Felder werden still neu gelesen, die Meldung verschwindet erst, wenn der neue Wert dasteht.
/// - Eine offene Auswahl schließt nur, wenn ein anderes Issue kommt, die Felder gesperrt werden oder das Fenster
///   verschwindet; dasselbe Issue darf darunter neu laden.
/// - Fehlt ein Recht im Tracker, ist die Zeile gesperrt und nennt den Grund (LockReason, #2437). Rechte und Autor des
///   Issues sind oft erst später bekannt: Wer sie ändert, ruft UpdateLocks.
/// - issues.preview.fields aus oder ein Anbieter ohne Felder: Die Leiste fehlt, nichts wird abgefragt. Steht im Fenster
///   noch der Text eines anderen Issues (Cover), fehlt sie auch.
/// - Alles Fremde (Fenster, Zugang, Hintergrund, Uhr, Dialoge) kommt über TAtlasIssueFieldsHooks. Nur im Hauptthread;
///   in den Hintergrund gehen nur fertige Interfaces und Werte.
/// - Protokoll anonym: nur das Ergebnis.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueFields;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Files,
  Atlas.IDE.Tracker.Issues.Contract.Fields,
  Atlas.IDE.Tracker.Issues.Contract.FieldsView,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Internals.CommitPulls,
  Atlas.IDE.Tracker.Issues.Internals.FieldCache,
  Atlas.IDE.Tracker.Issues.Internals.FieldPrompts,
  Atlas.IDE.Tracker.Issues.Internals.FieldState;

{$SCOPEDENUMS ON}

type
  /// <summary>Grund, warum am Issue AKey niemand kommentieren darf, z. B. ein fehlendes Recht; '' = frei.</summary>
  TAtlasIssueFieldsCommentLock = reference to function(const ATarget: TAtlasTrackerTarget; const AKey: string): string;

  /// <summary>Fragt mit der Überschrift ACaption nach einem Kommentar; AText steht schon im Feld, danach die Eingabe.
  /// AAudience: Auswahl, wer ihn sieht; nil = keine. False = abgebrochen.</summary>
  TAtlasIssueFieldsAskComment = reference to function(const ACaption: string; const AAudience: IAtlasAudienceChoice;
    var AText: string): Boolean;

  /// <summary>Was die Steuerung von außen braucht.</summary>
  TAtlasIssueFieldsHooks = record
    /// <summary>Inhalt des Fensters; nil, solange es keins gibt.</summary>
    View: TFunc<IAtlasIssueView>;
    /// <summary>Anbieter und Zugang; je Abfrage neu, damit ein eben eingetragenes Token zählt.</summary>
    Connect: TAtlasIssueFieldsConnect;
    /// <summary>Hintergrund, danach Hauptthread.</summary>
    Run: TAtlasCommitPullRun;
    /// <summary>Jetzt in UTC.</summary>
    Now: TFunc<TDateTime>;
    /// <summary>Grund, warum sich ein Feld nicht ändern lässt, z. B. fehlende Rechte; nil = keine Sperre.</summary>
    LockReason: TAtlasIssueFieldsLock;
    /// <summary>Grund, warum eine Änderung ohne Kommentar bleiben muss (#4334); nil = keine Sperre.</summary>
    CommentLock: TAtlasIssueFieldsCommentLock;
    /// <summary>Eigener Anmeldename für „Ich“; nil = unbekannt.</summary>
    Me: TAtlasIssueFieldsMe;
    /// <summary>Eben beim Tracker erfragten Anmeldenamen merken; nil = nicht merken.</summary>
    KeepMe: TAtlasIssueFieldsKeepMe;
    /// <summary>Kommentar zu einer Änderung; nil = wie abgebrochen.</summary>
    AskComment: TAtlasIssueFieldsAskComment;
    /// <summary>Neue Auswahl, wer den Kommentar sieht (#2436); nil = keine.</summary>
    Audience: TAtlasAudienceHook;
    /// <summary>Rückfrage vor einem Projektwechsel; nil = nicht bestätigt.</summary>
    Confirm: TFunc<string, Boolean>;
    /// <summary>Issue neu laden, nach einem Projektwechsel unter der neuen Kennung; nil = nur die Felder neu
    /// lesen.</summary>
    Reload: TProc<TAtlasIssueHistoryEntry>;
    /// <summary>Grund, warum am Issue AEntry niemand kommentieren darf; '' = frei.</summary>
    function CommentReason(const AEntry: TAtlasIssueHistoryEntry): string;
  end;

  /// <summary>Steuerung der Feldleiste. Rückrufe des Fensters und des Hintergrunds halten sie am Leben: Der Besitzer
  /// merkt sich eine Interface-Referenz und ruft Stop, statt sie freizugeben.</summary>
  TAtlasIdeIssueFields = class(TInterfacedObject)
  public const
    /// <summary>Zeitgrenze je Aufruf des Trackers in Millisekunden.</summary>
    cTimeoutMs = 10000;
  private type
    /// <summary>Woran ein Schreiben gerade arbeitet: Stand lesen, Feld darin suchen, schreiben.</summary>
    TStage = (Reading, Searching, Writing);
    /// <summary>Ein Schreiben: Auftrag und Ergebnis.</summary>
    TWrite = record
      /// <summary>Issue, an dem geschrieben wird.</summary>
      Entry: TAtlasIssueHistoryEntry;
      /// <summary>Anbieter.</summary>
      Fields: IAtlasTrackerIssueFields;
      /// <summary>Tracker, Zugang, Zeitgrenze.</summary>
      Call: TAtlasTrackerCall;
      /// <summary>Änderung; nach dem Schreiben die tatsächlich gesendete.</summary>
      Change: TAtlasIssueFieldChange;
      /// <summary>Bis wohin es kam.</summary>
      Stage: TStage;
      /// <summary>Ergebnis des letzten Aufrufs.</summary>
      Outcome: TAtlasTrackerWriteResult;
      /// <summary>Kennung danach; '' unbekannt.</summary>
      NewKey: string;
      /// <summary>Im Hintergrund: Mehrere Werte erst auf den Stand beim Tracker übertragen, dann schreiben.</summary>
      procedure Execute;
      /// <summary>Warum es nicht geklappt hat, für die Zeile unter dem Feld.</summary>
      function Problem: string;
      /// <summary>Kann der Tracker die Änderung trotz des Fehlers haben? So ohne Antwort und, wenn er sie angenommen,
      /// aber anders übernommen hat.</summary>
      function InDoubt: Boolean;
      /// <summary>Gescheitert, obwohl der Tracker die Änderung angenommen hat (2xx): nur zum Teil übernommen.</summary>
      function Accepted: Boolean;
    end;
  private
    /// <summary>Fremdes; leer nach Stop.</summary>
    FHooks: TAtlasIssueFieldsHooks;
    /// <summary>Felder je Issue auf der Platte.</summary>
    FCache: TAtlasIssueFieldCache;
    /// <summary>Was die Leiste zeigt.</summary>
    FState: TAtlasIssueFieldState;
    /// <summary>Auswahl zu einem Feld.</summary>
    FPrompts: TAtlasIssueFieldPrompts;
    /// <summary>Hält FPrompts am Leben.</summary>
    FPromptsKeep: IInterface;
    /// <summary>Es gibt die Leiste: Einstellung an und Anbieter mit Feldern.</summary>
    FEnabled: Boolean;
    /// <summary>Im Fenster steht noch der Text eines anderen Issues.</summary>
    FCovered: Boolean;
    /// <summary>Zählt die Leseabfragen; Antworten mit älterer Nummer verfallen.</summary>
    FReadId: Integer;
    /// <summary>Abbrechen der laufenden Leseabfrage; nil ohne.</summary>
    FReadCancel: IAtlasCiCancel;
    /// <summary>Angehalten: Es geschieht nichts mehr.</summary>
    FStopped: Boolean;
    /// <summary>Leiste im Fenster; nil ohne.</summary>
    function Bar: IAtlasIssueFieldsView;
    /// <summary>Verbindungen der Auswahl: dieselben, gezeigt wird in der Leiste.</summary>
    function PromptHooks: TAtlasIssueFieldPromptHooks;
    /// <summary>Wünsche der Leiste; jeder hält die Steuerung am Leben.</summary>
    function BarEvents: TAtlasIssueFieldsEvents;
    /// <summary>Zugang zum gezeigten Issue; davon hängt ab, ob es die Leiste gibt. Mit issues.preview.fields aus
    /// wird nicht gefragt. Ohne Leiste schließt eine offene Auswahl.</summary>
    function Connect: TAtlasIssueFieldsSource;
    /// <summary>Stand in ABar zeigen: Zeilen, ohne Felder den Grund.</summary>
    procedure ShowIn(const ABar: IAtlasIssueFieldsView);
    /// <summary>Stand in der Leiste zeigen.</summary>
    procedure Show;
    /// <summary>Alle Felder mit AReason sperren, offene Auswahl schließen, Stand zeigen.</summary>
    procedure Lock(const AReason: string);
    /// <summary>Laufendes Lesen abbrechen und seine Antwort verwerfen.</summary>
    procedure DropRead;
    /// <summary>Felder des gezeigten Issues über ASource im Hintergrund lesen. AQuiet: Scheitert es, bleiben die
    /// Zeilen, wie sie sind.</summary>
    procedure Ask(const ASource: TAtlasIssueFieldsSource; AQuiet: Boolean);
    /// <summary>Antwort der Leseabfrage AReadId, im Hauptthread; AQuiet wie in Ask.</summary>
    procedure Arrived(AReadId: Integer; AQuiet: Boolean; const AOutcome: TAtlasTrackerWriteResult;
      const ASheet: TAtlasIssueFieldSheet);
    /// <summary>Feld AFieldId angeklickt.</summary>
    procedure OpenField(const AFieldId: string);
    /// <summary>Auswahl bzw. Eingabe beantwortet: nachfragen, wo nötig, dann schreiben.</summary>
    procedure Answered(const AAnswer: TAtlasIssueFieldAnswer);
    /// <summary>Darf AChange an das Issue AEntry? Nach Stop und an einem anderen als dem gezeigten nicht. Ist das Feld
    /// gesperrt oder mit AWithComment das Kommentieren, steht der Grund darunter; den Kommentar merkt sich der
    /// Stand.</summary>
    function Allowed(const AEntry: TAtlasIssueHistoryEntry; const AChange: TAtlasIssueFieldChange;
      AWithComment: Boolean): Boolean;
    /// <summary>AChange am gezeigten Issue im Hintergrund schreiben.</summary>
    procedure Send(const AChange: TAtlasIssueFieldChange);
    /// <summary>Ergebnis eines Schreibens, im Hauptthread.</summary>
    procedure Written(const AWrite: TWrite);
    /// <summary>AWrite am gezeigten Issue ist gescheitert: Meldung zeigen und neu lesen, was sich geändert haben kann.
    /// </summary>
    procedure NotWritten(const AWrite: TWrite);
    /// <summary>Issue AEntry nach einem Schreiben neu laden; ohne diese Verbindung nur die Felder.</summary>
    procedure Reload(const AEntry: TAtlasIssueHistoryEntry);
  public
    /// <summary>Steuerung mit den Verbindungen AHooks; ACacheFolder ist der Ordner der Vorschau ('' = nichts merken),
    /// AFiles der Zugriff auf die Platte.</summary>
    constructor Create(const AHooks: TAtlasIssueFieldsHooks; const ACacheFolder: string;
      const AFiles: IAtlasTrackerFiles);
    /// <summary>Gibt Stand und Zwischenspeicher frei.</summary>
    destructor Destroy; override;
    /// <summary>Zwischenspeicher im Hintergrund aufräumen; rufen, sobald der Hintergrund Arbeit annimmt.</summary>
    procedure Start;
    /// <summary>Anhalten: Abfragen abbrechen, Verbindungen lösen; danach wirkungslos. Ein laufendes Schreiben geht zu
    /// Ende.</summary>
    procedure Stop;
    /// <summary>Neuen Inhalt AView des Fensters anbinden (Schalter, Ereignisse) und den Stand zeigen.</summary>
    procedure Wire(AView: IAtlasIssueView);
    /// <summary>Issue AKey beim Tracker ATarget wird gezeigt: Felder aus dem Zwischenspeicher, gesperrt. Dasselbe
    /// Issue noch einmal („Aktualisieren“, nach einem Kommentar) lässt Zeilen und offene Auswahl stehen.</summary>
    procedure Select(const ATarget: TAtlasTrackerTarget; const AKey: string);
    /// <summary>ACovered: Im Fenster steht noch der Text eines anderen Issues, die Leiste fehlt so lange; False =
    /// Text und Felder gehören zusammen.</summary>
    procedure Cover(ACovered: Boolean);
    /// <summary>Offene Auswahl ohne Antwort schließen, auch eine angefangene Eingabe; ebenso, wenn das Fenster
    /// verschwindet.</summary>
    procedure ClosePrompts;
    /// <summary>Das Fenster ist wieder zu sehen: Felder lesen, wenn das Laden zuletzt abgebrochen wurde.</summary>
    procedure CatchUp;
    /// <summary>Das Issue ist frisch geladen: Felder lesen.</summary>
    procedure Load;
    /// <summary>Das Issue ließ sich nicht laden: Felder bleiben gesperrt mit AReason. '' = abgebrochen: Schon frisch
    /// gelesene Felder bleiben änderbar, CatchUp liest nach.</summary>
    procedure Failed(const AReason: string);
    /// <summary>LockReason kann jetzt anders antworten (Rechte gelesen, Autor des Issues bekannt): Zeilen nachziehen.
    /// Eine offene Auswahl schließt nur, wenn ihr Feld jetzt gesperrt ist.</summary>
    procedure UpdateLocks;
    /// <summary>issues.preview.fields an?</summary>
    class function Active: Boolean; static;
  end;

implementation

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Internals.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Internals.FieldRows,
  Atlas.IDE.Tracker.Issues.Internals.FieldText,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Internals.CiCancels,
  Atlas.Text.Lists;

/// <summary>Grund, warum die Felder von AKey nicht gelesen sind: die Meldung des Trackers, sonst ein Text zum Fehler.
/// </summary>
function ReadProblem(const AOutcome: TAtlasTrackerWriteResult; const AKey: string): string;
begin
  Result := AOutcome.Message;
  if Result = '' then
  begin
    Result := TAtlasIssueMessages.FetchError(AOutcome.Error, AKey);
  end;
  Result := TAtlasIssueFieldMessages.Fmt(TAtlasIssueFieldMessageId.ReadFailed, [Result]);
end;

/// <summary>Ergebnis fürs Protokoll, ohne Kennung und Inhalt; AVerb: „gelesen“ oder „geschrieben“.</summary>
procedure LogOutcome(const AVerb: string; const AOutcome: TAtlasTrackerWriteResult);
const
  cDone = 'Issue-Felder: %s';
  cNotDone = 'Issue-Felder: nicht %s (%s)'; // german-ok: Protokoll
begin
  if AOutcome.Succeeded then
  begin
    TAtlasGuard.Log(Format(cDone, [AVerb]));
  end
  else
  begin
    TAtlasGuard.Log(Format(cNotDone, [AVerb, TAtlasCiBuild.ErrorKey(AOutcome.Error)]));
  end;
end;

/// <summary>Kein Netz: gilt, solange der Hintergrund kein anderes Ergebnis hat, also auch nach einer Ausnahme.
/// </summary>
function NoAnswer: TAtlasTrackerWriteResult;
begin
  Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, '');
end;

/// <summary>Kommentar zu AChange am Issue AEntry erfragen; der darin steht, ist die Vorgabe und behält seine Auswahl
/// AAudience. AAudience ist danach die des Dialogs. False = abgebrochen.</summary>
function CommentAsked(const AHooks: TAtlasIssueFieldsHooks; const AEntry: TAtlasIssueHistoryEntry;
  var AAudience: IAtlasAudienceChoice; var AChange: TAtlasIssueFieldChange): Boolean;
begin
  if AChange.Comment = '' then
  begin
    AAudience := nil;
  end;
  if AAudience <> nil then
  begin
    // Zwischen zwei Dialogen hört die gemerkte Auswahl nicht mit: Vorgabe des Projekts und Zugang können neu sein.
    AAudience.AccessChanged;
    AAudience.FollowDefault;
  end
  else if Assigned(AHooks.Audience) then
  begin
    AAudience := AHooks.Audience(AEntry.Target, AEntry.Key);
  end;
  Result := Assigned(AHooks.AskComment) and AHooks.AskComment(TAtlasIssueFieldMessages.Fmt(
    TAtlasIssueFieldMessageId.CommentTitle, [TAtlasIssueFieldText.Caption(AChange.Field)]), AAudience, AChange.Comment);
  AChange.Audience := TAtlasAudienceChoices.AudienceOf(AAudience);
end;

/// <summary>Projektwechsel AChange am Issue AKey mit AConfirm bestätigen lassen; jede andere Änderung ist es schon.
/// </summary>
function MoveConfirmed(const AConfirm: TFunc<string, Boolean>; const AKey: string;
  const AChange: TAtlasIssueFieldChange): Boolean;
var
  mProject: string;
begin
  Result := AChange.Field.Kind <> TAtlasIssueFieldType.Project;
  if not Result then
  begin
    mProject := '';
    if Length(AChange.Values) > 0 then
    begin
      mProject := AChange.Values[0].Name;
    end;
    Result := Assigned(AConfirm) and AConfirm(TAtlasIssueFieldMessages.Fmt(TAtlasIssueFieldMessageId.AskProject,
      [AKey, mProject]));
  end;
end;

/// <summary>Leiste in AView (darf nil sein) zeigen oder verbergen.</summary>
procedure ShowBar(const AView: IAtlasIssueView; AVisible: Boolean);
begin
  if AView <> nil then
  begin
    AView.SetFlag(TAtlasIssueFlag.Fields, AVisible);
  end;
end;

{ TAtlasIdeIssueFields.TWrite }

procedure TAtlasIdeIssueFields.TWrite.Execute;
var
  mSheet: TAtlasIssueFieldSheet;
  mBefore, mNow: TAtlasIssueField;
  mRebased: TAtlasIssueFieldChange;
  mNewKey: string;
begin
  if Change.Field.Multi then
  begin
    Stage := TStage.Reading;
    Outcome := Fields.ReadFields(Call, Entry.Key, mSheet);
    if not Outcome.Succeeded then
    begin
      Exit;
    end;
    Stage := TStage.Searching;
    Outcome := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotFound, 0, '');
    if not mSheet.Find(Change.Field.Id, mNow) then
    begin
      Exit;
    end;
    if mNow.Problem <> '' then
    begin
      // Nicht verschwunden, nur gerade nicht lesbar.
      Stage := TStage.Reading;
      Outcome.Message := mNow.Problem;
      Exit;
    end;
    // Über eigene Variablen: Ziel und Quelle dürfen nicht derselbe Speicher sein.
    mBefore := Change.Field;
    mRebased := TAtlasIssueFieldRows.Rebase(Change, mBefore, mNow);
    Change := mRebased;
  end;
  Stage := TStage.Writing;
  Outcome := NoAnswer;
  // Eigene Variable: Der Anbieter leert den out-Parameter, bevor er die Kennung liest.
  mNewKey := '';
  Outcome := Fields.WriteField(Call, Entry.Key, Change, mNewKey);
  NewKey := mNewKey;
end;

function TAtlasIdeIssueFields.TWrite.Problem: string;
begin
  case Stage of
    TStage.Reading:
      Result := ReadProblem(Outcome, Entry.Key);
    TStage.Searching:
      Result := TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.FieldGone);
  else
    Result := Outcome.Message;
    if (Result = '') and Accepted then
    begin
      Result := TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.PartlyTaken);
    end
    else if Result = '' then
    begin
      Result := TAtlasWorkflowMessages.WriteReason(Entry.Key, Outcome);
    end;
  end;
  if Outcome.CommentWritten then
  begin
    Result := Result + ' ' + TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.CommentWritten);
  end;
end;

function TAtlasIdeIssueFields.TWrite.InDoubt: Boolean;
begin
  Result := (Stage = TStage.Writing) and
    ((Outcome.Error in [TAtlasCiFetchError.Network, TAtlasCiFetchError.Timeout]) or Accepted);
end;

function TAtlasIdeIssueFields.TWrite.Accepted: Boolean;
const
  cFirst = 200;
  cAfterLast = 300;
begin
  Result := not Outcome.Succeeded and (Outcome.Status >= cFirst) and (Outcome.Status < cAfterLast);
end;

{ TAtlasIdeIssueFields }

constructor TAtlasIdeIssueFields.Create(const AHooks: TAtlasIssueFieldsHooks; const ACacheFolder: string;
  const AFiles: IAtlasTrackerFiles);
begin
  inherited Create;
  FHooks := AHooks;
  FCache := TAtlasIssueFieldCache.Create(ACacheFolder, AFiles);
  FState := TAtlasIssueFieldState.Create;
  FPrompts := TAtlasIssueFieldPrompts.Create(PromptHooks);
  FPromptsKeep := FPrompts;
end;

destructor TAtlasIdeIssueFields.Destroy;
begin
  if FPrompts <> nil then
  begin
    // Eine Antwort im Hintergrund kann die Auswahl überleben lassen; sie kennt die Steuerung.
    FPrompts.Stop;
  end;
  FState.Free;
  FCache.Free;
  inherited;
end;

class function TAtlasIdeIssueFields.Active: Boolean;
begin
  Result := TAtlasTrackerIssuesSettings.Current.IssuesPreviewFields;
end;

function TAtlasIdeIssueFields.PromptHooks: TAtlasIssueFieldPromptHooks;
var
  mOwner: TAtlasIdeIssueFields;
begin
  // Ohne Referenz auf sich selbst: Die Auswahl gehört der Steuerung und wird mit ihr angehalten.
  mOwner := Self;
  Result := Default(TAtlasIssueFieldPromptHooks);
  Result.Connect := FHooks.Connect;
  Result.Run := FHooks.Run;
  Result.Now := FHooks.Now;
  Result.Me := FHooks.Me;
  Result.KeepMe := FHooks.KeepMe;
  Result.Show :=
    procedure(APrompt: TAtlasIssueFieldPrompt)
    var
      mBar: IAtlasIssueFieldsView;
    begin
      mBar := mOwner.Bar;
      if mBar <> nil then
      begin
        if mOwner.FHooks.CommentReason(mOwner.FState.Entry) <> '' then
        begin
          APrompt.CommentCaption := '';
        end;
        mBar.ShowPrompt(APrompt);
      end;
    end;
end;

function TAtlasIdeIssueFields.BarEvents: TAtlasIssueFieldsEvents;
var
  mKeep: IInterface;
  mOwner: TAtlasIdeIssueFields;
begin
  mKeep := Self;
  mOwner := Self;
  Result := Default(TAtlasIssueFieldsEvents);
  Result.Open :=
    procedure(AFieldId: string)
    begin
      if mKeep <> nil then
      begin
        mOwner.OpenField(AFieldId);
      end;
    end;
  Result.Search :=
    procedure(AText: string)
    begin
      if mKeep <> nil then
      begin
        mOwner.FPrompts.Search(AText);
      end;
    end;
  Result.Check :=
    function(AFieldId, AText: string): string
    begin
      Result := '';
      if mKeep <> nil then
      begin
        Result := mOwner.FState.Check(AFieldId, AText);
      end;
    end;
  Result.Answer :=
    procedure(AAnswer: TAtlasIssueFieldAnswer)
    begin
      if mKeep <> nil then
      begin
        mOwner.Answered(AAnswer);
      end;
    end;
end;

function TAtlasIdeIssueFields.Bar: IAtlasIssueFieldsView;
var
  mView: IAtlasIssueView;
begin
  Result := nil;
  mView := FHooks.View();
  if mView <> nil then
  begin
    Result := mView.Parts.Fields;
  end;
end;

function TAtlasIdeIssueFields.Connect: TAtlasIssueFieldsSource;
begin
  Result := Default(TAtlasIssueFieldsSource);
  if Active then
  begin
    Result := FHooks.Connect(FState.Entry.Target);
  end;
  FEnabled := Result.Fields <> nil;
  if not FEnabled then
  begin
    // Vor dem Verbergen: Eine verlassene Eingabe gälte sonst als Antwort.
    ClosePrompts;
  end;
  ShowBar(FHooks.View(), FEnabled and not FCovered);
end;

procedure TAtlasIdeIssueFields.ShowIn(const ABar: IAtlasIssueFieldsView);
begin
  if not FEnabled or (ABar = nil) then
  begin
    Exit;
  end;
  if FState.HasSheet then
  begin
    ABar.ShowRows(FState.Rows(TTextLists.Parse(
      TAtlasTrackerIssuesSettings.Current.IssuesPreviewHiddenFields),
      FHooks.LockReason));
  end
  else
  begin
    ABar.ShowNote(FState.Reason);
  end;
end;

procedure TAtlasIdeIssueFields.Show;
begin
  ShowIn(Bar);
end;

procedure TAtlasIdeIssueFields.Lock(const AReason: string);
begin
  ClosePrompts;
  FState.Lock(AReason);
  Show;
end;

procedure TAtlasIdeIssueFields.ClosePrompts;
var
  mBar: IAtlasIssueFieldsView;
begin
  if FStopped then
  begin
    Exit;
  end;
  FPrompts.Close;
  mBar := Bar;
  if mBar <> nil then
  begin
    mBar.ClosePrompt;
  end;
end;

procedure TAtlasIdeIssueFields.UpdateLocks;
begin
  if FStopped then
  begin
    Exit;
  end;
  if (FPrompts.OpenId <> '') and (FState.Blocked(FPrompts.OpenId, FHooks.LockReason) <> '') then
  begin
    ClosePrompts;
  end;
  Show;
end;

procedure TAtlasIdeIssueFields.DropRead;
begin
  TAtlasCiCancels.Cancel(FReadCancel);
  FReadCancel := nil;
  Inc(FReadId);
end;

procedure TAtlasIdeIssueFields.Wire(AView: IAtlasIssueView);
var
  mBar: IAtlasIssueFieldsView;
begin
  if FStopped or (AView = nil) then
  begin
    Exit;
  end;
  // Eine Auswahl gehörte dem vorigen Fenster.
  FPrompts.Close;
  ShowBar(AView, FEnabled and not FCovered);
  mBar := AView.Parts.Fields;
  if mBar <> nil then
  begin
    mBar.Events := BarEvents;
    ShowIn(mBar);
  end;
end;

procedure TAtlasIdeIssueFields.Start;
var
  mKeep: IInterface;
  mCache: TAtlasIssueFieldCache;
begin
  if FStopped then
  begin
    Exit;
  end;
  mKeep := Self;
  mCache := FCache;
  FHooks.Run(
    procedure
    begin
      if mKeep <> nil then
      begin
        mCache.Prune;
      end;
    end,
    procedure
    begin
    end);
end;

procedure TAtlasIdeIssueFields.Stop;
begin
  if FStopped then
  begin
    Exit;
  end;
  FStopped := True;
  DropRead;
  FPrompts.Stop;
  FHooks := Default(TAtlasIssueFieldsHooks);
end;

procedure TAtlasIdeIssueFields.Select(const ATarget: TAtlasTrackerTarget; const AKey: string);
var
  mOther: Boolean;
  mReason: TAtlasIssueFieldMessageId;
  mSource: TAtlasIssueFieldsSource;
  mSheet: TAtlasIssueFieldSheet;
begin
  if FStopped then
  begin
    Exit;
  end;
  DropRead;
  mOther := FState.Select(TAtlasIssueHistoryEntry.Create(ATarget, AKey));
  if mOther then
  begin
    ClosePrompts;
  end;
  mSource := Connect;
  mReason := TAtlasIssueFieldMessageId.Loading;
  if mSource.Transport = nil then
  begin
    mReason := TAtlasIssueFieldMessageId.NoToken;
  end;
  if FEnabled and (mOther or not FState.HasSheet) then
  begin
    if FCache.TryLoad(ATarget, FState.Entry.Key, mSheet) then
    begin
      FState.Show(mSheet, '');
    end;
    FState.Lock(TAtlasIssueFieldMessages.Text(mReason));
    Show;
  end;
end;

procedure TAtlasIdeIssueFields.Cover(ACovered: Boolean);
begin
  if FStopped or (ACovered = FCovered) then
  begin
    Exit;
  end;
  if ACovered then
  begin
    // Vor dem Verbergen: Eine verlassene Eingabe gälte sonst als Antwort.
    ClosePrompts;
  end;
  FCovered := ACovered;
  ShowBar(FHooks.View(), FEnabled and not FCovered);
end;

procedure TAtlasIdeIssueFields.Load;
var
  mSource: TAtlasIssueFieldsSource;
begin
  if FStopped or not FState.HasEntry then
  begin
    Exit;
  end;
  DropRead;
  mSource := Connect;
  if not FEnabled then
  begin
    Exit;
  end;
  if mSource.Transport = nil then
  begin
    Lock(TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.NoToken));
    Exit;
  end;
  if not FState.HasSheet then
  begin
    // Statt des Grunds vom letzten Versuch.
    Lock(TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.Loading));
  end;
  Ask(mSource, False);
end;

procedure TAtlasIdeIssueFields.CatchUp;
begin
  if not FStopped and FState.TakeMissed then
  begin
    Load;
  end;
end;

procedure TAtlasIdeIssueFields.Failed(const AReason: string);
begin
  if FStopped or not FState.HasEntry then
  begin
    Exit;
  end;
  DropRead;
  if AReason <> '' then
  begin
    Lock(AReason);
  end
  else
  begin
    FState.LoadCancelled(TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.NotLoaded));
    Show;
  end;
end;

procedure TAtlasIdeIssueFields.Ask(const ASource: TAtlasIssueFieldsSource; AQuiet: Boolean);
var
  mKeep: IInterface;
  mOwner: TAtlasIdeIssueFields;
  mFields: IAtlasTrackerIssueFields;
  mCall: TAtlasTrackerCall;
  mKey: string;
  mReadId: Integer;
  mOutcome: TAtlasTrackerWriteResult;
  mSheet: TAtlasIssueFieldSheet;
begin
  mKeep := Self;
  mOwner := Self;
  mFields := ASource.Fields;
  mCall := TAtlasTrackerCall.Create(FState.Entry.Target, ASource.Transport, cTimeoutMs);
  mKey := FState.Entry.Key;
  mReadId := FReadId;
  mOutcome := NoAnswer;
  mSheet := Default(TAtlasIssueFieldSheet);
  if not Supports(ASource.Transport, IAtlasCiCancel, FReadCancel) then
  begin
    FReadCancel := nil;
  end;
  if not FHooks.Run(
    procedure
    begin
      mOutcome := mFields.ReadFields(mCall, mKey, mSheet);
    end,
    procedure
    begin
      if mKeep <> nil then
      begin
        mOwner.Arrived(mReadId, AQuiet, mOutcome, mSheet);
      end;
    end) then
  begin
    Arrived(mReadId, AQuiet, mOutcome, mSheet);
  end;
end;

procedure TAtlasIdeIssueFields.Arrived(AReadId: Integer; AQuiet: Boolean; const AOutcome: TAtlasTrackerWriteResult;
  const ASheet: TAtlasIssueFieldSheet);
var
  mCached: TAtlasIssueFieldSheet;
begin
  // Jeder Wechsel des Issues zählt weiter: Die neueste Nummer gehört immer zum gezeigten.
  if FStopped or (AReadId <> FReadId) then
  begin
    Exit;
  end;
  FReadCancel := nil;
  LogOutcome('gelesen', AOutcome);
  if AOutcome.Succeeded then
  begin
    FState.Show(ASheet, '');
    // Unter der Kennung merken, unter der das Issue gezeigt wird; der Tracker kann inzwischen eine andere führen.
    mCached := ASheet;
    mCached.Key := FState.Entry.Key;
    FCache.Save(FState.Entry.Target, mCached);
    Show;
  end
  else if not AQuiet then
  begin
    Lock(ReadProblem(AOutcome, FState.Entry.Key));
  end;
end;

procedure TAtlasIdeIssueFields.OpenField(const AFieldId: string);
var
  mField: TAtlasIssueField;
begin
  if FStopped or not FState.Editable(AFieldId, FHooks.LockReason, mField) then
  begin
    Exit;
  end;
  if FState.ClearProblem then
  begin
    Show;
  end;
  FPrompts.Open(FState.Entry.Target, FState.Sheet, mField);
end;

function TAtlasIssueFieldsHooks.CommentReason(const AEntry: TAtlasIssueHistoryEntry): string;
begin
  Result := '';
  if Assigned(CommentLock) then
  begin
    Result := CommentLock(AEntry.Target, AEntry.Key);
  end;
end;

function TAtlasIdeIssueFields.Allowed(const AEntry: TAtlasIssueHistoryEntry; const AChange: TAtlasIssueFieldChange;
  AWithComment: Boolean): Boolean;
var
  mReason: string;
begin
  Result := not FStopped and FState.Shows(AEntry);
  if Result then
  begin
    FState.KeepComment(AChange.Field.Id, AChange.Comment);
    mReason := FState.Blocked(AChange.Field.Id, FHooks.LockReason);
    if (mReason = '') and AWithComment then
    begin
      mReason := FHooks.CommentReason(AEntry);
    end;
    if mReason <> '' then
    begin
      Result := False;
      mReason := TAtlasIssueFieldMessages.Fmt(TAtlasIssueFieldMessageId.NotSent, [mReason]);
      if AChange.Comment <> '' then
      begin
        mReason := mReason + ' ' + TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.CommentKept);
      end;
      FState.Reject(AChange.Field.Id, mReason);
      Show;
    end;
  end;
end;

procedure TAtlasIdeIssueFields.Answered(const AAnswer: TAtlasIssueFieldAnswer);
var
  mKeep: IInterface;
  mEntry: TAtlasIssueHistoryEntry;
  mInput: TAtlasIssueFieldPromptInput;
  mChange: TAtlasIssueFieldChange;
  mHooks: TAtlasIssueFieldsHooks;
  mAudience: IAtlasAudienceChoice;
  mSend: Boolean;
begin
  // Während eines Dialogs kann das Fenster samt seinen Ereignissen verschwinden.
  mKeep := Self;
  mEntry := FState.Entry;
  if (mKeep = nil) or not FPrompts.Take(AAnswer.FieldId, mInput) or
    not TAtlasIssueFieldRows.ChangeOf(mInput, AAnswer, mChange) then
  begin
    Exit;
  end;
  // Eigene Kopie: Stop leert die Verbindungen, auch während ein Dialog offen ist.
  mHooks := FHooks;
  if AAnswer.WithComment then
  begin
    mChange.Comment := FState.KeptComment(AAnswer.FieldId);
  end;
  mSend := Allowed(mEntry, mChange, AAnswer.WithComment);
  if mSend and AAnswer.WithComment then
  begin
    mAudience := FState.KeptAudience;
    mSend := CommentAsked(mHooks, mEntry, mAudience, mChange) and
      Allowed(mEntry, mChange, mChange.Comment <> '');
    if not FStopped then
    begin
      FState.KeptAudience := mAudience;
    end;
  end;
  if mSend and MoveConfirmed(mHooks.Confirm, mEntry.Key, mChange) and
    Allowed(mEntry, mChange, mChange.Comment <> '') then
  begin
    Send(mChange);
  end;
end;

procedure TAtlasIdeIssueFields.Send(const AChange: TAtlasIssueFieldChange);
var
  mKeep: IInterface;
  mOwner: TAtlasIdeIssueFields;
  mSource: TAtlasIssueFieldsSource;
  mWrite: TWrite;
begin
  ClosePrompts;
  mSource := FHooks.Connect(FState.Entry.Target);
  if (mSource.Fields = nil) or (mSource.Transport = nil) then
  begin
    FState.Reject(AChange.Field.Id, TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.NoToken));
    Show;
    Exit;
  end;
  mKeep := Self;
  mOwner := Self;
  mWrite := Default(TWrite);
  mWrite.Entry := FState.Entry;
  mWrite.Fields := mSource.Fields;
  mWrite.Call := TAtlasTrackerCall.Create(FState.Entry.Target, mSource.Transport, cTimeoutMs);
  mWrite.Change := AChange;
  mWrite.Stage := TStage.Writing;
  mWrite.Outcome := NoAnswer;
  FState.WriteStarted(AChange.Field.Id);
  Show;
  if not FHooks.Run(
    procedure
    begin
      mWrite.Execute;
    end,
    procedure
    begin
      if mKeep <> nil then
      begin
        mOwner.Written(mWrite);
      end;
    end) then
  begin
    Written(mWrite);
  end;
end;

procedure TAtlasIdeIssueFields.Written(const AWrite: TWrite);
var
  mEntry: TAtlasIssueHistoryEntry;
begin
  if FStopped then
  begin
    Exit;
  end;
  FState.WriteFinished(AWrite.Entry);
  LogOutcome('geschrieben', AWrite.Outcome);
  if not FState.Shows(AWrite.Entry) then
  begin
    Exit;
  end;
  if not AWrite.Outcome.Succeeded then
  begin
    NotWritten(AWrite);
    Exit;
  end;
  // Ein Lesen, das vorher begann, brächte den alten Wert zurück.
  DropRead;
  mEntry := AWrite.Entry;
  if AWrite.NewKey <> '' then
  begin
    mEntry.Key := AWrite.NewKey;
  end;
  FState.Apply(AWrite.Change, not mEntry.SameAs(AWrite.Entry));
  Show;
  Reload(mEntry);
end;

procedure TAtlasIdeIssueFields.NotWritten(const AWrite: TWrite);
var
  mSource: TAtlasIssueFieldsSource;
begin
  if AWrite.InDoubt then
  begin
    FState.Doubt(AWrite.Change, AWrite.Problem);
  end
  else
  begin
    FState.Reject(AWrite.Change.Field.Id, AWrite.Problem);
  end;
  Show;
  if AWrite.Outcome.CommentWritten then
  begin
    // Kein zweites Mal vorschlagen; am Issue steht er nach dem Neuladen.
    FState.KeepComment('', '');
    Reload(AWrite.Entry);
  end
  else if AWrite.InDoubt then
  begin
    DropRead;
    mSource := Connect;
    if FEnabled and (mSource.Transport <> nil) then
    begin
      // Nur freie Felder lesen still nach: Gesperrte stünden nach einem Fehler sonst für immer auf „Wird geladen“.
      Ask(mSource, FState.Reason = '');
    end
    else if FEnabled and (FState.Reason <> '') then
    begin
      Lock(TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.NoToken));
    end;
  end;
end;

procedure TAtlasIdeIssueFields.Reload(const AEntry: TAtlasIssueHistoryEntry);
var
  mReload: TProc<TAtlasIssueHistoryEntry>;
begin
  mReload := FHooks.Reload;
  if Assigned(mReload) then
  begin
    mReload(AEntry);
  end
  else
  begin
    Load;
  end;
end;

end.
