/// <summary>Tags des gezeigten Issues im Fenster „Atlas-Issue“: setzen, entfernen, danach filtern (#3803).</summary>
/// <remarks>
/// Führt die Tag-Zeile (issues.tags): „+“ fragt über den Dialog „Tag setzen“, dessen Auswahl im Hintergrund kommt,
/// „×“ entfernt ein Tag, ein Klick auf den Namen filtert „Meine Issues“ (Hook Filter). Geschrieben wird über
/// IAtlasTrackerTags, immer nur ein Tag und nur eins zur Zeit; danach stimmen Zwischenspeicher und Fenster, meist ohne
/// das Issue neu zu laden. Lehnt der Tracker ab, steht sein Grund im Fenster und die Zeile bleibt bedienbar: Das Recht
/// hängt bei YouTrack am einzelnen Tag, nicht am Projekt. Ohne Zugang, ohne das Recht SetTag (GitHub) und bei
/// einem Tracker ohne Tags ist die Zeile nur lesbar. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueTags;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Internals.IssueContext;

type
  /// <summary>AWork im Hintergrund, danach ADone im Hauptthread; False, wenn nichts mehr läuft.</summary>
  TAtlasIssueTagRunner = reference to function(const AWork, ADone: TProc): Boolean;

  /// <summary>Was die Tags von außen brauchen.</summary>
  TAtlasIssueTagHooks = record
    /// <summary>Hintergrundarbeit.</summary>
    Run: TAtlasIssueTagRunner;
    /// <summary>Tag geschrieben: gezeigtes Issue aus dem Zwischenspeicher neu zeigen, Felder und Verlauf neu lesen.
    /// </summary>
    Redraw: TProc;
    /// <summary>Issue neu laden, wenn der Zwischenspeicher seine Tags nicht kennt.</summary>
    Reload: TProc<TAtlasIssueHistoryEntry>;
    /// <summary>„Meine Issues“ auf ein Tag dieses Trackers eingrenzen und zeigen; False, wenn die Kachel ihn nicht
    /// zeigen kann. nil = kann sie nie.</summary>
    Filter: TAtlasTagFilterHook;
    /// <summary>Rechte im Tracker (#2437); nil = alles erlaubt.</summary>
    Rights: IAtlasTrackerRights;
  end;

  /// <summary>Tags des gezeigten Issues.</summary>
  TAtlasIdeIssueTags = class
  private
    /// <summary>Kontext der Vorschau; gehört dem Aufrufer.</summary>
    FContext: TAtlasIdeIssueContext;
    /// <summary>Verbindungen; nach Stop leer.</summary>
    FHooks: TAtlasIssueTagHooks;
    /// <summary>Ein Tag wird gerade geschrieben.</summary>
    FBusy: Boolean;
    /// <summary>Nach Stop geschieht nichts mehr.</summary>
    FStopped: Boolean;
    /// <summary>Lässt sich bei ATarget ein Tag ändern (Fähigkeit, Zugang, Recht)?</summary>
    function Writable(const ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Zeigt das Fenster ein Issue, dessen Tags jetzt geändert werden dürfen?</summary>
    function Ready(out AEntry: TAtlasIssueHistoryEntry): Boolean;
    /// <summary>Wunsch ARequest aus der Tag-Zeile.</summary>
    procedure Handle(const ARequest: TAtlasIssueTagRequest);
    /// <summary>„Meine Issues“ auf ATag eingrenzen.</summary>
    procedure Filter(const ATag: TAtlasIssueTag);
    /// <summary>Dialog „Tag setzen“ zeigen und das gewählte Tag schreiben.</summary>
    procedure Choose;
    /// <summary>ATag an AEntry setzen (ASet) bzw. entfernen, im Hintergrund.</summary>
    procedure Change(const AEntry: TAtlasIssueHistoryEntry; const ATag: TAtlasIssueTag; ASet: Boolean);
    /// <summary>Ergebnis AResult eines Schreibens: Zwischenspeicher und Fenster nachführen bzw. den Grund nennen.
    /// </summary>
    procedure Written(const AEntry: TAtlasIssueHistoryEntry; const ATag: TAtlasIssueTag; ASet: Boolean;
      const AResult: TAtlasTrackerWriteResult);
    /// <summary>Nach dem Schreiben von ATag an dem im Fenster gezeigten AEntry: APatched = im Zwischenspeicher steht
    /// der neue Stand.</summary>
    procedure ShowWritten(const AEntry: TAtlasIssueHistoryEntry; const ATag: TAtlasIssueTag; ASet, APatched: Boolean);
    /// <summary>Schreiben beginnt bzw. endet; die Zeile zeigt es.</summary>
    procedure SetBusy(AValue: Boolean);
    /// <summary>Hinweis AText im Fenster.</summary>
    procedure Notify(const AText: string);
  public
    /// <summary>Tags über den Kontext AContext mit den Verbindungen AHooks.</summary>
    constructor Create(AContext: TAtlasIdeIssueContext; const AHooks: TAtlasIssueTagHooks);
    /// <summary>Schalter der Tag-Zeile für AEntry am Fenster AView setzen; vor dem Zeigen des Issues.</summary>
    procedure Prepare(const AView: IAtlasIssueView; const AEntry: TAtlasIssueHistoryEntry);
    /// <summary>Rechte oder Einstellungen haben sich geändert: Schalter des gezeigten Issues nachziehen. Ohne
    /// gezeigtes Issue geschieht nichts.</summary>
    procedure Update;
    /// <summary>Wünsche aus dem Fenster anbinden, solange AKeep lebt.</summary>
    procedure AddEvents(const AKeep: IInterface; var AEvents: TAtlasIssueViewEvents);
    /// <summary>Nichts mehr schreiben, zeigen oder fragen.</summary>
    procedure Stop;
  end;

implementation

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.TagAccess,
  Atlas.IDE.Tracker.Issues.Contract.TagDialog,
  Atlas.IDE.Tracker.Issues.Internals.Preview,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Internals.Views;

type
  /// <summary>Zugriff auf die Tags eines Trackers.</summary>
  TTagAccess = record
    /// <summary>Fähigkeit des Anbieters; nil ohne.</summary>
    Tags: IAtlasTrackerTags;
    /// <summary>Tracker, Netz und Zeitlimit.</summary>
    Call: TAtlasTrackerCall;
    /// <summary>Zugriff auf ATarget über den Kontext AContext; False ohne Fähigkeit oder ohne Zugang.</summary>
    function Open(AContext: TAtlasIdeIssueContext; const ATarget: TAtlasTrackerTarget): Boolean;
  end;

{ TTagAccess }

function TTagAccess.Open(AContext: TAtlasIdeIssueContext; const ATarget: TAtlasTrackerTarget): Boolean;
var
  mProvider: IAtlasTrackerProvider;
  mTransport: IAtlasCiTransport;
begin
  mTransport := nil;
  mProvider := AContext.ProviderOf(ATarget);
  if Supports(mProvider, IAtlasTrackerTags, Tags) then
  begin
    mTransport := AContext.TransportOf(mProvider, ATarget);
  end;
  Call := TAtlasTrackerCall.Create(ATarget, mTransport, TAtlasIssuePreview.cTimeoutMs);
  Result := mTransport <> nil;
end;

/// <summary>Holt die Auswahl von AEntry über ARun und zeigt sie bzw. den Grund in ADialog.</summary>
procedure LoadChoices(const ARun: TAtlasIssueTagRunner; const AAccess: TTagAccess;
  const AEntry: TAtlasIssueHistoryEntry; const ADialog: IAtlasTagDialog);
var
  mAccess: TTagAccess;
  mKey: string;
  mDialog: IAtlasTagDialog;
  mTags: TArray<TAtlasIssueTag>;
  mError: TAtlasCiFetchError;
  mLoaded: Boolean;
begin
  mAccess := AAccess;
  mKey := AEntry.Key;
  mDialog := ADialog;
  // Bricht die Arbeit mit einer Ausnahme ab, gilt der Tracker als nicht erreichbar.
  mLoaded := False;
  mError := TAtlasCiFetchError.Network;
  ARun(
    procedure
    begin
      mLoaded := mAccess.Tags.Tags(mAccess.Call, mTags, mError);
    end,
    procedure
    begin
      if mLoaded then
      begin
        mDialog.ShowTags(mTags);
      end
      else
      begin
        mDialog.ShowError(TAtlasIssueMessages.FetchError(mError, mKey));
      end;
    end);
end;

/// <summary>Frage nach einem Tag für AEntry, an dem APresent schon hängt.</summary>
function AskFor(const ARun: TAtlasIssueTagRunner; const AAccess: TTagAccess; const AEntry: TAtlasIssueHistoryEntry;
  const APresent: TArray<TAtlasIssueTag>): TAtlasTagAsk;
var
  mRun: TAtlasIssueTagRunner;
  mAccess: TTagAccess;
  mEntry: TAtlasIssueHistoryEntry;
begin
  // Eigene Routine: Die anonyme Methode fängt nur ihre Argumente.
  mRun := ARun;
  mAccess := AAccess;
  mEntry := AEntry;
  Result.Key := AEntry.Key;
  Result.Present := APresent;
  Result.Load :=
    procedure(ADialog: IAtlasTagDialog)
    begin
      LoadChoices(mRun, mAccess, mEntry, ADialog);
    end;
end;

/// <summary>Trägt ATag in ADetails ein (ASet) bzw. aus.</summary>
procedure Patch(var ADetails: TAtlasTrackerDetails; const ATag: TAtlasIssueTag; ASet: Boolean);
begin
  if ASet then
  begin
    ADetails.Tags := TAtlasIssueTag.Added(ADetails.Tags, ATag);
  end
  else
  begin
    ADetails.Tags := TAtlasIssueTag.Without(ADetails.Tags, ATag.Id);
  end;
  // Ohne issues.tags zeigt das Fenster die Labels als Abzeichen.
  ADetails.Labels := TAtlasIssueTag.Names(ADetails.Tags);
end;

/// <summary>Trägt ATag am Issue AEntry im Zwischenspeicher ein (ASet) bzw. aus. False, wenn es dort fehlt oder nur
/// Labels ohne Tags hat (Stand einer Version vor den Tags): Die übrigen gingen sonst verloren.</summary>
/// <remarks>Der Zeitpunkt des Ladens bleibt: Die übrigen Einzelheiten sind so alt wie vorher.</remarks>
function PatchCache(AContext: TAtlasIdeIssueContext; const AEntry: TAtlasIssueHistoryEntry;
  const ATag: TAtlasIssueTag; ASet: Boolean): Boolean;
var
  mDetails: TAtlasTrackerDetails;
begin
  Result := AContext.Cache.Get(AEntry.Target, AEntry.Key, TAtlasIdeIssueContext.NowUtc, mDetails) and
    ((mDetails.Labels = nil) or (mDetails.Tags <> nil));
  if Result then
  begin
    Patch(mDetails, ATag, ASet);
    AContext.Cache.Put(AEntry.Target, mDetails);
  end;
end;

{ TAtlasIdeIssueTags }

constructor TAtlasIdeIssueTags.Create(AContext: TAtlasIdeIssueContext; const AHooks: TAtlasIssueTagHooks);
begin
  inherited Create;
  FContext := AContext;
  FHooks := AHooks;
end;

procedure TAtlasIdeIssueTags.Stop;
begin
  FStopped := True;
  FHooks := Default(TAtlasIssueTagHooks);
end;

function TAtlasIdeIssueTags.Writable(const ATarget: TAtlasTrackerTarget): Boolean;
var
  mAccess: TTagAccess;
begin
  Result := ((FHooks.Rights = nil) or FHooks.Rights.Can(TAtlasTrackerRightAsk.ForProject(ATarget, ''),
    TAtlasTrackerRight.SetTag)) and mAccess.Open(FContext, ATarget);
end;

procedure TAtlasIdeIssueTags.Prepare(const AView: IAtlasIssueView; const AEntry: TAtlasIssueHistoryEntry);
var
  mShown: Boolean;
begin
  mShown := TAtlasSettings.Current.IssuesTags;
  AView.SetFlag(TAtlasIssueFlag.Tags, mShown);
  AView.SetFlag(TAtlasIssueFlag.TagsReadOnly, mShown and not Writable(AEntry.Target));
  AView.SetFlag(TAtlasIssueFlag.TagsBusy, FBusy);
end;

procedure TAtlasIdeIssueTags.Update;
var
  mView: IAtlasIssueView;
begin
  mView := FContext.View;
  if not FStopped and (mView <> nil) and mView.State.HasDetails then
  begin
    Prepare(mView, FContext.Shown);
  end;
end;

function TAtlasIdeIssueTags.Ready(out AEntry: TAtlasIssueHistoryEntry): Boolean;
var
  mView: IAtlasIssueView;
begin
  mView := FContext.View;
  AEntry := FContext.Shown;
  Result := not FStopped and not FBusy and FContext.Started and (mView <> nil) and mView.State.HasDetails and
    not (TAtlasIssueFlag.TagsReadOnly in mView.Flags);
end;

procedure TAtlasIdeIssueTags.AddEvents(const AKeep: IInterface; var AEvents: TAtlasIssueViewEvents);
var
  mKeep: IInterface;
begin
  mKeep := AKeep;
  AEvents.Tag :=
    procedure(ARequest: TAtlasIssueTagRequest)
    begin
      if mKeep <> nil then
      begin
        TAtlasGuard.Run(TAtlasFeature.Tracker,
          procedure
          begin
            Handle(ARequest);
          end);
      end;
    end;
end;

procedure TAtlasIdeIssueTags.Handle(const ARequest: TAtlasIssueTagRequest);
var
  mEntry: TAtlasIssueHistoryEntry;
begin
  case ARequest.Wish of
    TAtlasIssueTagWish.Filter:
      Filter(ARequest.Tag);
    TAtlasIssueTagWish.Remove:
      if Ready(mEntry) then
      begin
        Change(mEntry, ARequest.Tag, False);
      end;
    TAtlasIssueTagWish.Choose:
      Choose;
  end;
end;

procedure TAtlasIdeIssueTags.Filter(const ATag: TAtlasIssueTag);
begin
  if FStopped or not FContext.Started then
  begin
    Exit;
  end;
  if not Assigned(FHooks.Filter) or not FHooks.Filter(FContext.Shown.Target, ATag) then
  begin
    Notify(TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssueTagForeign));
  end;
end;

procedure TAtlasIdeIssueTags.Choose;
var
  mEntry, mNow: TAtlasIssueHistoryEntry;
  mAccess: TTagAccess;
  mTag: TAtlasIssueTag;
begin
  if not Ready(mEntry) or not mAccess.Open(FContext, mEntry.Target) then
  begin
    Exit;
  end;
  // Während der Dialog offen ist, läuft die IDE weiter: Danach muss das Fenster noch dasselbe Issue zeigen.
  if TAtlasTrackerViews.Tags.Choose(AskFor(FHooks.Run, mAccess, mEntry, FContext.View.State.Details.Tags), mTag) and
    Ready(mNow) and mNow.SameAs(mEntry) then
  begin
    Change(mEntry, mTag, True);
  end;
end;

procedure TAtlasIdeIssueTags.Change(const AEntry: TAtlasIssueHistoryEntry; const ATag: TAtlasIssueTag; ASet: Boolean);
var
  mAccess: TTagAccess;
  mEntry: TAtlasIssueHistoryEntry;
  mTag: TAtlasIssueTag;
  mSet: Boolean;
  mResult: TAtlasTrackerWriteResult;
begin
  if not mAccess.Open(FContext, AEntry.Target) then
  begin
    Exit;
  end;
  mEntry := AEntry;
  mTag := ATag;
  mSet := ASet;
  // Bricht die Arbeit mit einer Ausnahme ab, bleibt dieses Ergebnis stehen.
  mResult := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, '');
  SetBusy(True);
  if not FHooks.Run(
    procedure
    begin
      mResult := mAccess.Tags.SetTag(mAccess.Call, mEntry.Key, mTag, mSet);
    end,
    procedure
    begin
      Written(mEntry, mTag, mSet, mResult);
    end) then
  begin
    SetBusy(False);
  end;
end;

procedure TAtlasIdeIssueTags.Written(const AEntry: TAtlasIssueHistoryEntry; const ATag: TAtlasIssueTag;
  ASet: Boolean; const AResult: TAtlasTrackerWriteResult);
const
  cFailed: array[Boolean] of TAtlasIssueMessageId = (TAtlasIssueMessageId.IssueTagNotRemoved,
    TAtlasIssueMessageId.IssueTagNotSet);
var
  mView: IAtlasIssueView;
  mPatched, mShown: Boolean;
begin
  if FStopped then
  begin
    Exit;
  end;
  SetBusy(False);
  // Text und Tags im Fenster gehören zu Shown; gewählt sein kann schon ein anderes Issue, das nicht zu laden war.
  mView := FContext.View;
  mShown := (mView <> nil) and mView.State.HasDetails and FContext.Shown.SameAs(AEntry);
  if not AResult.Succeeded then
  begin
    TAtlasGuard.Log('Tracker: tag not written, ' + TAtlasCiBuild.ErrorKey(AResult.Error));
    if mShown then
    begin
      Notify(TAtlasIssueMessages.Fmt(cFailed[ASet], [ATag.Name, TAtlasWorkflowMessages.WriteError(AEntry.Key,
        AResult)]));
    end;
  end
  else
  begin
    mPatched := PatchCache(FContext, AEntry, ATag, ASet);
    if mShown then
    begin
      ShowWritten(AEntry, ATag, ASet, mPatched);
    end;
  end;
end;

procedure TAtlasIdeIssueTags.ShowWritten(const AEntry: TAtlasIssueHistoryEntry; const ATag: TAtlasIssueTag;
  ASet, APatched: Boolean);
var
  mView: IAtlasIssueView;
  mDetails: TAtlasTrackerDetails;
begin
  mView := FContext.View;
  if not (FContext.HasCurrent and FContext.Current.SameAs(AEntry)) then
  begin
    // Redraw zeigte das gewählte Issue; hier steht noch das vorige.
    mDetails := mView.State.Details;
    Patch(mDetails, ATag, ASet);
    mView.ShowDetails(mDetails, TAtlasIdeIssueContext.NowUtc, mView.State.Stale, mView.State.CommentsOff);
  end
  else if not APatched or (TAtlasIssueFlag.Loading in mView.Flags) then
  begin
    // Eine laufende Antwort kann älter sein als das Schreiben.
    FHooks.Reload(AEntry);
  end
  else
  begin
    FHooks.Redraw();
  end;
end;

procedure TAtlasIdeIssueTags.SetBusy(AValue: Boolean);
var
  mView: IAtlasIssueView;
begin
  FBusy := AValue;
  mView := FContext.View;
  if mView <> nil then
  begin
    mView.SetFlag(TAtlasIssueFlag.TagsBusy, AValue);
  end;
end;

procedure TAtlasIdeIssueTags.Notify(const AText: string);
var
  mView: IAtlasIssueView;
begin
  mView := FContext.View;
  if mView <> nil then
  begin
    mView.ShowError(AText, TAtlasIssueFix.None);
  end;
end;

end.
