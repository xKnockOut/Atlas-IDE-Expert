/// <summary>Schreibablauf der Versionen: als veröffentlicht markieren und offene Issues verschieben, mit
/// Rückfragen.</summary>
/// <remarks>
/// Der einzige Ort, der Versionen als veröffentlicht markiert und ihre offenen Issues gesammelt verschiebt. Vor jedem
/// Schreiben fragt er nach (FEnvironment.Views.Prompts bzw. Versions); ohne Zustimmung geht nichts an den Tracker, und
/// nichts wird von selbst wiederholt:
/// - Release: fragen, markieren; danach fragt MoveOpen nach dem Ziel der offenen Issues.
/// - MoveOpen: offene Issues lesen, Liste und Ziel bestätigen lassen, in Blöcken verschieben. Abbrechen hält nach
///   dem laufenden Issue an, ebenso ein Block, zu dem eine Antwort fehlt; Verschobenes bleibt verschoben. Die Meldung
///   nennt die Zahl der verschobenen Issues und die übrigen, getrennt nach abgelehnt, ohne Antwort und nicht begonnen.
/// Rechte prüft der Ablauf beim Klick und nach der Zustimmung noch einmal: Sie können ankommen, während die Rückfrage
/// offen ist.
/// Ziel, Stand und Version hält der Auftrag beim Klick fest (TAtlasTrackerVersionStep): Ein Projektwechsel während des
/// Dialogs ändert nichts. Hauptthread; Netz läuft über den Hintergrundarbeiter des Aufrufers.
/// Arbeit im Hintergrund liest nie den Ablauf selbst: Sie kennt nur ihren Auftrag und dessen Marke
/// (IAtlasTrackerVersionRun). Die Marke überlebt den Ablauf; ist sie angehalten, greift niemand mehr auf ihn zu, auch
/// nicht nach einer Rückfrage, während der er freigegeben wurde.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.VersionRelease;

interface

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Contract.Versions,
  Atlas.IDE.Tracker.Issues.Internals.VersionsAccess,
  Atlas.IDE.Tracker.Issues.Contract.Environment;

type
  /// <summary>Ein Auftrag, beim Klick festgehalten.</summary>
  TAtlasTrackerVersionStep = record
    /// <summary>Zugriff auf die Versionen des Anbieters.</summary>
    Access: IAtlasTrackerVersions;
    /// <summary>Ziel, Transport und Zeitgrenze je Schritt.</summary>
    Call: TAtlasTrackerCall;
    /// <summary>Stand, aus dem Version stammt; nennt Feld und Ziele.</summary>
    Snapshot: TAtlasTrackerVersionSnapshot;
    /// <summary>Version, um die es geht.</summary>
    Version: TAtlasTrackerVersion;
  end;

  /// <summary>Was der Ablauf vom Besitzer braucht.</summary>
  TAtlasTrackerVersionReleaseHooks = record
    /// <summary>Verschieben im Projekt des Ziels; ohne Haken oder nil als Antwort ist es gesperrt.</summary>
    Mover: TFunc<TAtlasTrackerTarget, TAtlasTrackerVersionMover>;
    /// <summary>Rechte im Tracker; ohne Haken oder Dienst ist alles erlaubt, der Tracker entscheidet.</summary>
    Rights: TFunc<IAtlasTrackerRights>;
    /// <summary>Erste Routine im Hintergrund, zweite danach im Hauptthread (TAtlasBackgroundJobs.Run); False = nicht
    /// gestartet.</summary>
    Run: TFunc<TProc, TProc, Boolean>;
    /// <summary>Fortschritt als Text, immer im Hauptthread; '' = fertig.</summary>
    Progress: TProc<string>;
    /// <summary>Etwas ist geschrieben: Stand und „Meine Issues“ neu laden.</summary>
    Written: TProc;
    /// <summary>Version mit dieser Kennung ist veröffentlicht: aus dem Stand nehmen.</summary>
    Removed: TProc<string>;
  end;

  /// <summary>Marke eines Auftrags, gemeinsam für Ablauf und Hintergrund. Geändert wird sie nur im
  /// Hauptthread.</summary>
  IAtlasTrackerVersionRun = interface
    ['{C12B5612-79B2-4CB5-912A-C99B245F0714}']
    /// <summary>Weder beendet noch angehalten?</summary>
    function Active: Boolean;
    /// <summary>Nichts Neues mehr senden: abgebrochen oder angehalten.</summary>
    function Cancelled: Boolean;
    /// <summary>Der Ablauf ist angehalten und womöglich freigegeben: ihn nicht mehr anfassen, nichts mehr
    /// melden.</summary>
    function Stopped: Boolean;
    /// <summary>Nach dem laufenden Issue aufhören.</summary>
    procedure Cancel;
    /// <summary>Der Auftrag ist fertig.</summary>
    procedure Finish;
    /// <summary>Anhalten; bricht auch die laufende Anfrage ab, wenn der Transport das kann.</summary>
    procedure Stop;
  end;

  /// <summary>Ablauf „veröffentlichen und verschieben“; je Quelle einer, höchstens ein Auftrag zugleich.</summary>
  TAtlasTrackerVersionRelease = class(TInterfacedObject)
  public const
    /// <summary>Höchstens so viele offene Issues listet der Dialog.</summary>
    cMaxMove = 500;
  private
    FHooks: TAtlasTrackerVersionReleaseHooks;
    /// <summary>Fenster, Dateizugriff und Shell.</summary>
    FEnvironment: IAtlasTrackerEnvironment;
    /// <summary>Marke des letzten Auftrags; nil vor dem ersten.</summary>
    FRun: IAtlasTrackerVersionRun;
    FStopped: Boolean;
    /// <summary>Läuft gerade ein Auftrag?</summary>
    function GetBusy: Boolean;
    /// <summary>Verschieben im Projekt von ATarget; nil ohne.</summary>
    function MoverOf(const ATarget: TAtlasTrackerTarget): TAtlasTrackerVersionMover;
    /// <summary>Grund, warum ARight im Projekt von ATarget fehlt; '' = erlaubt oder unbekannt.</summary>
    function RightLock(const ATarget: TAtlasTrackerTarget; ARight: TAtlasTrackerRight): string;
    /// <summary>Neuen Auftrag zu AStep beginnen; ab jetzt gilt Busy.</summary>
    function BeginRun(const AStep: TAtlasTrackerVersionStep): IAtlasTrackerVersionRun;
    /// <summary>AWork im Hintergrund, danach ADone im Hauptthread; False, wenn nichts gestartet ist.</summary>
    function Start(const AWork, ADone: TProc): Boolean;
    /// <summary>AText als Fortschritt zeigen; '' = fertig.</summary>
    procedure ShowProgress(const AText: string);
    /// <summary>Melden, dass geschrieben wurde.</summary>
    procedure NotifyWritten;
    /// <summary>Melden, dass die Version AId veröffentlicht ist.</summary>
    procedure NotifyRemoved(const AId: string);
    /// <summary>Bestätigtes Markieren senden; False, wenn nichts gestartet ist.</summary>
    function StartMark(const ARun: IAtlasTrackerVersionRun; const AStep: TAtlasTrackerVersionStep): Boolean;
    /// <summary>Antwort auf das Markieren: melden und die offenen Issues anbieten.</summary>
    procedure Marked(const ARun: IAtlasTrackerVersionRun; const AStep: TAtlasTrackerVersionStep;
      const AResult: TAtlasTrackerWriteResult);
    /// <summary>Offene Issues der gerade veröffentlichten Version verschieben lassen oder nur nennen.</summary>
    procedure OfferMove(const AStep: TAtlasTrackerVersionStep);
    /// <summary>Offene Issues von AStep.Version lesen; False, wenn nichts gestartet ist.</summary>
    function StartList(const ARun: IAtlasTrackerVersionRun; const AStep: TAtlasTrackerVersionStep): Boolean;
    /// <summary>Gelesene Issues AIssues zur Auswahl stellen; AError nennt sonst den Grund.</summary>
    procedure Listed(const ARun: IAtlasTrackerVersionRun; const AStep: TAtlasTrackerVersionStep;
      const AIssues: TArray<TAtlasTrackerIssue>; AError: TAtlasCiFetchError);
    /// <summary>Liste und Ziel bestätigen lassen und dann verschieben.</summary>
    procedure Ask(const ARun: IAtlasTrackerVersionRun; const AStep: TAtlasTrackerVersionStep;
      const AIssues: TArray<TAtlasTrackerIssue>);
    /// <summary>Bestätigte Issues AKeys nach ATarget verschieben; False, wenn nichts gestartet ist.</summary>
    function StartMove(const ARun: IAtlasTrackerVersionRun; const AStep: TAtlasTrackerVersionStep;
      const ATarget: TAtlasTrackerVersion; const AKeys: TArray<string>): Boolean;
    /// <summary>Ergebnis des Verschiebens nach ATarget melden.</summary>
    procedure Moved(const ARun: IAtlasTrackerVersionRun; const ATarget: string;
      const AItems: TArray<TAtlasTrackerVersionMoveItem>);
  public
    /// <summary>Ablauf mit den Wegen AHooks. AEnvironment: Fenster, Dateizugriff und Shell.</summary>
    constructor Create(const AHooks: TAtlasTrackerVersionReleaseHooks; const AEnvironment: IAtlasTrackerEnvironment);
    destructor Destroy; override;
    /// <summary>Grund, warum sich Versionen im Projekt von ATarget nicht markieren lassen; '' = frei. Ohne
    /// Netz.</summary>
    function ReleaseLocked(const ATarget: TAtlasTrackerTarget): string;
    /// <summary>Grund, warum sich offene Issues nicht verschieben lassen (Baustein, Recht oder Ziel fehlt); '' =
    /// frei. Ohne Netz.</summary>
    function MoveLocked(const ATarget: TAtlasTrackerTarget; const ASnapshot: TAtlasTrackerVersionSnapshot): string;
    /// <summary>AStep.Version nach Rückfrage als veröffentlicht markieren, dann ihre offenen Issues anbieten.
    /// </summary>
    procedure Release(const AStep: TAtlasTrackerVersionStep);
    /// <summary>Offene Issues von AStep.Version nach Liste und Rückfrage verschieben.</summary>
    procedure MoveOpen(const AStep: TAtlasTrackerVersionStep);
    /// <summary>Verschieben nach dem laufenden Issue anhalten.</summary>
    procedure Cancel;
    /// <summary>Anhalten und die Wege lösen; danach keine Meldung und kein Dialog mehr.</summary>
    procedure Stop;
    /// <summary>Läuft gerade ein Auftrag?</summary>
    property Busy: Boolean read GetBusy;
  end;

implementation

uses
  System.Math,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Tracker.Issues.Contract.BulkCommands,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.VersionsView,
  Atlas.IDE.Tracker.Issues.Internals.Rights,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Internals.VersionsPlan,
  Atlas.IDE.Tracker.Issues.Internals.CiCancels;

const
  /// <summary>So viele Issues nennt eine Meldung einzeln; die übrigen als Zahl.</summary>
  cMaxNamed = 10;
  /// <summary>Absatz in einer Rückfrage.</summary>
  cParagraph = sLineBreak + sLineBreak;

type
  /// <summary>Marke eines Auftrags.</summary>
  TVersionRun = class(TInterfacedObject, IAtlasTrackerVersionRun)
  private
    FTransport: IAtlasCiCancel;
    FFinished: Boolean;
    FCancelled: Boolean;
    FStopped: Boolean;
  public
    /// <summary>Marke; ATransport führt die Anfragen des Auftrags aus.</summary>
    constructor Create(const ATransport: IAtlasCiTransport);
    /// <inheritdoc/>
    function Active: Boolean;
    /// <inheritdoc/>
    function Cancelled: Boolean;
    /// <inheritdoc/>
    function Stopped: Boolean;
    /// <inheritdoc/>
    procedure Cancel;
    /// <inheritdoc/>
    procedure Finish;
    /// <inheritdoc/>
    procedure Stop;
  end;

  /// <summary>Verschieben im Hintergrund: schreibt nur Items.</summary>
  TMoveJob = record
    /// <summary>Marke des Auftrags.</summary>
    Run: IAtlasTrackerVersionRun;
    /// <summary>Auftrag vom Klick.</summary>
    Step: TAtlasTrackerVersionStep;
    /// <summary>Bestätigtes Ziel.</summary>
    Target: TAtlasTrackerVersion;
    /// <summary>Sammelbefehl.</summary>
    Mover: TAtlasTrackerVersionMover;
    /// <summary>Fortschritt über alle Blöcke.</summary>
    Progress: TAtlasTrackerVersionProgress;
    /// <summary>Ein Eintrag je bestätigtem Issue, anfangs nicht begonnen.</summary>
    Items: TArray<TAtlasTrackerVersionMoveItem>;
    /// <summary>Einträge zu den bestätigten Issues AKeys anlegen.</summary>
    procedure Prepare(const AKeys: TArray<string>);
    /// <summary>Block für Block verschieben, bis zum Abbruch oder einer fehlenden Antwort.</summary>
    procedure Execute;
    /// <summary>Block AKeys ab Eintrag AFirst senden; False, wenn eine Antwort fehlt.</summary>
    function SendBlock(const AKeys: TArray<string>; AFirst: Integer): Boolean;
    /// <summary>Antwort AAnswer in die ACount Einträge ab AFirst übernehmen.</summary>
    procedure Take(const AAnswer: TAtlasTrackerVersionMoveItem; AFirst, ACount: Integer);
  end;

{ TVersionRun }

constructor TVersionRun.Create(const ATransport: IAtlasCiTransport);
begin
  inherited Create;
  if not Supports(ATransport, IAtlasCiCancel, FTransport) then
  begin
    FTransport := nil;
  end;
end;

function TVersionRun.Active: Boolean;
begin
  Result := not FFinished and not FStopped;
end;

function TVersionRun.Cancelled: Boolean;
begin
  Result := FCancelled or FStopped;
end;

function TVersionRun.Stopped: Boolean;
begin
  Result := FStopped;
end;

procedure TVersionRun.Cancel;
begin
  FCancelled := True;
end;

procedure TVersionRun.Finish;
begin
  FFinished := True;
end;

procedure TVersionRun.Stop;
begin
  FStopped := True;
  if not FFinished then
  begin
    TAtlasCiCancels.Cancel(FTransport);
  end;
end;

/// <summary>Frage nach dem Abbruch von ARun für den Sammelbefehl.</summary>
function CancelQuery(const ARun: IAtlasTrackerVersionRun): TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    begin
      Result := ARun.Cancelled;
    end;
end;

/// <summary>Fortschritt eines Blocks, der bei AFirst von ATotal beginnt, als Fortschritt des Ganzen.</summary>
function BlockProgress(const AProgress: TAtlasTrackerVersionProgress;
  AFirst, ATotal: Integer): TAtlasTrackerVersionProgress;
begin
  Result :=
    procedure(ADone, ABlock: Integer)
    begin
      AProgress(AFirst + ADone, ATotal);
    end;
end;

{ TMoveJob }

procedure TMoveJob.Prepare(const AKeys: TArray<string>);
var
  mIndex: Integer;
begin
  Items := nil;
  SetLength(Items, Length(AKeys));
  for mIndex := 0 to High(AKeys) do
  begin
    Items[mIndex].Key := AKeys[mIndex];
    Items[mIndex].Outcome := TAtlasTrackerVersionMoveOutcome.Open;
  end;
end;

procedure TMoveJob.Execute;
var
  mKeys, mBlock: TArray<string>;
  mIndex, mSent: Integer;
begin
  mKeys := nil;
  SetLength(mKeys, Length(Items));
  for mIndex := 0 to High(Items) do
  begin
    mKeys[mIndex] := Items[mIndex].Key;
  end;
  mSent := 0;
  for mBlock in TAtlasTrackerVersionPlan.Chunks(mKeys, cAtlasBulkMaxIssues) do
  begin
    if Run.Cancelled or not SendBlock(mBlock, mSent) then
    begin
      Break;
    end;
    Inc(mSent, Length(mBlock));
    if Assigned(Progress) then
    begin
      Progress(mSent, Length(Items));
    end;
  end;
end;

function TMoveJob.SendBlock(const AKeys: TArray<string>; AFirst: Integer): Boolean;
var
  mMove: TAtlasTrackerVersionMove;
  mAnswer: TAtlasTrackerVersionMoveItem;
  mIndex: Integer;
begin
  if not Assigned(Mover) then
  begin
    Exit(False);
  end;
  mMove := Step.Access.MoveOf(Step.Snapshot.Field, Step.Version, Target, AKeys);
  // Ab jetzt ist gesendet: Was keine Antwort bekommt, auch durch eine Ausnahme, gilt als unklar.
  for mIndex := AFirst to AFirst + High(AKeys) do
  begin
    Items[mIndex].Outcome := TAtlasTrackerVersionMoveOutcome.Unclear;
  end;
  for mAnswer in Mover(Step.Call, mMove, CancelQuery(Run), BlockProgress(Progress, AFirst, Length(Items))) do
  begin
    Take(mAnswer, AFirst, Length(AKeys));
  end;
  Result := True;
  for mIndex := AFirst to AFirst + High(AKeys) do
  begin
    Result := Result and (Items[mIndex].Outcome in [TAtlasTrackerVersionMoveOutcome.Changed,
      TAtlasTrackerVersionMoveOutcome.Rejected]);
  end;
end;

procedure TMoveJob.Take(const AAnswer: TAtlasTrackerVersionMoveItem; AFirst, ACount: Integer);
var
  mIndex: Integer;
begin
  for mIndex := AFirst to AFirst + ACount - 1 do
  begin
    if SameText(Items[mIndex].Key, AAnswer.Key) then
    begin
      Items[mIndex].Outcome := AAnswer.Outcome;
      Items[mIndex].Reason := AAnswer.Reason;
    end;
  end;
end;

/// <summary>Text AOne bei einem, sonst AMany mit der Zahl ACount.</summary>
function CountText(ACount: Integer; AOne, AMany: TAtlasVersionMessageId): string;
begin
  if ACount = 1 then
  begin
    Result := TAtlasVersionMessages.Text(AOne);
  end
  else
  begin
    Result := TAtlasVersionMessages.Fmt(AMany, [ACount]);
  end;
end;

/// <summary>Was mit den offenen Issues geschieht: Mit AMovable fragt Atlas danach nach dem Ziel, sonst bleiben
/// sie.</summary>
function OpenText(const AStep: TAtlasTrackerVersionStep; AMovable: Boolean): string;
begin
  if AMovable then
  begin
    Result := CountText(AStep.Version.Counts.Open, TAtlasVersionMessageId.ReleaseOpenOne,
      TAtlasVersionMessageId.ReleaseOpen);
  end
  else if AStep.Snapshot.Kind = TAtlasTrackerVersionKind.Milestone then
  begin
    Result := CountText(AStep.Version.Counts.Open, TAtlasVersionMessageId.CloseOpenOnlyOne,
      TAtlasVersionMessageId.CloseOpenOnly);
  end
  else
  begin
    Result := CountText(AStep.Version.Counts.Open, TAtlasVersionMessageId.ReleaseOpenOnlyOne,
      TAtlasVersionMessageId.ReleaseOpenOnly);
  end;
end;

/// <summary>Rückfrage vor dem Markieren.</summary>
function QuestionText(const AStep: TAtlasTrackerVersionStep; AMovable: Boolean): string;
const
  cIds: array[TAtlasTrackerVersionKind] of TAtlasVersionMessageId = (TAtlasVersionMessageId.ReleaseQuestion,
    TAtlasVersionMessageId.CloseQuestion);
begin
  Result := TAtlasVersionMessages.Fmt(cIds[AStep.Snapshot.Kind], [AStep.Version.Name, AStep.Call.Target.Project]);
  if AStep.Version.Counts.Open > 0 then
  begin
    Result := Result + cParagraph + OpenText(AStep, AMovable);
  end
  else if AStep.Version.Counts.Open < 0 then
  begin
    Result := Result + cParagraph + TAtlasVersionMessages.Text(TAtlasVersionMessageId.OpenUnknown);
  end;
  if AStep.Snapshot.Kind = TAtlasTrackerVersionKind.Version then
  begin
    Result := Result + cParagraph + TAtlasVersionMessages.Text(TAtlasVersionMessageId.ReleaseShared);
  end;
end;

/// <summary>Hat der Tracker auf das Schreiben nicht geantwortet, kann es also trotzdem geschehen sein?</summary>
function Unanswered(const AResult: TAtlasTrackerWriteResult): Boolean;
begin
  Result := (AResult.Status = 0) and (AResult.Error in [TAtlasCiFetchError.Timeout, TAtlasCiFetchError.Network]);
end;

/// <summary>Es gibt keine andere Version bzw. keinen anderen Meilenstein.</summary>
function NoTargetText(AKind: TAtlasTrackerVersionKind): string;
const
  cIds: array[TAtlasTrackerVersionKind] of TAtlasVersionMessageId = (TAtlasVersionMessageId.MoveNoTarget,
    TAtlasVersionMessageId.MoveNoMilestone);
begin
  Result := TAtlasVersionMessages.Text(cIds[AKind]);
end;

/// <summary>Was der Dialog zu den gelesenen Issues AIssues zeigt, höchstens TAtlasTrackerVersionRelease.cMaxMove.
/// </summary>
function AskOf(const AStep: TAtlasTrackerVersionStep;
  const AIssues: TArray<TAtlasTrackerIssue>): TAtlasTrackerVersionMoveAsk;
const
  cMax = TAtlasTrackerVersionRelease.cMaxMove;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasTrackerVersionMoveAsk);
  Result.Kind := AStep.Snapshot.Kind;
  Result.Source := AStep.Version.Name;
  Result.Targets := TAtlasTrackerVersionPlan.Targets(AStep.Snapshot, AStep.Version.Id);
  SetLength(Result.Lines, Length(AIssues));
  for mIndex := 0 to High(AIssues) do
  begin
    Result.Lines[mIndex] := AIssues[mIndex].Key + '  ' + AIssues[mIndex].Title;
  end;
  if Length(AIssues) > cMax then
  begin
    SetLength(Result.Lines, cMax);
    Result.More := TAtlasTrackerVersionCounts.cUnknown;
  end;
  // Meilensteine zählen Pull Requests mit, das ist nicht die Zahl der Issues.
  if Result.Kind = TAtlasTrackerVersionKind.Version then
  begin
    if (Result.More <> 0) and (AStep.Version.Counts.Open > cMax) then
    begin
      Result.More := AStep.Version.Counts.Open - cMax;
    end;
    SetLength(Result.Commands, Length(Result.Targets));
    for mIndex := 0 to High(Result.Targets) do
    begin
      Result.Commands[mIndex] := AStep.Access.MoveOf(AStep.Snapshot.Field, AStep.Version, Result.Targets[mIndex],
        nil).Command;
    end;
  end;
end;

/// <summary>Kennungen der bestätigten Zeilen AChecked; Plätze außerhalb zählen nicht.</summary>
function CheckedKeys(const AIssues: TArray<TAtlasTrackerIssue>; const AChecked: TArray<Integer>): TArray<string>;
var
  mPlace: Integer;
begin
  Result := nil;
  for mPlace in AChecked do
  begin
    if (mPlace >= 0) and (mPlace <= High(AIssues)) then
    begin
      Result := Result + TArray<string>.Create(AIssues[mPlace].Key);
    end;
  end;
end;

/// <summary>Einträge von AItems mit dem Ergebnis AOutcome.</summary>
function ItemsWith(const AItems: TArray<TAtlasTrackerVersionMoveItem>;
  AOutcome: TAtlasTrackerVersionMoveOutcome): TArray<TAtlasTrackerVersionMoveItem>;
var
  mItem: TAtlasTrackerVersionMoveItem;
  mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AItems));
  mCount := 0;
  for mItem in AItems do
  begin
    if mItem.Outcome = AOutcome then
    begin
      Result[mCount] := mItem;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

/// <summary>„… und 3 weitere“ für die nicht einzeln genannten von ACount; '' ohne.</summary>
function RestText(ACount: Integer): string;
begin
  Result := '';
  if ACount > cMaxNamed then
  begin
    Result := TAtlasVersionMessages.Fmt(TAtlasVersionMessageId.MoveItemMore, [ACount - cMaxNamed]);
  end;
end;

/// <summary>Kennungen von AItems mit Komma, höchstens cMaxNamed.</summary>
function KeyList(const AItems: TArray<TAtlasTrackerVersionMoveItem>): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to High(AItems) do
  begin
    if mIndex = cMaxNamed then
    begin
      Break;
    end;
    if mIndex > 0 then
    begin
      Result := Result + ', ';
    end;
    Result := Result + AItems[mIndex].Key;
  end;
  Result := Trim(Result + ' ' + RestText(Length(AItems)));
end;

/// <summary>Eine Zeile je Issue aus AItems mit seinem Grund, ohne einen mit AFallback ('' = nur die Kennung);
/// höchstens cMaxNamed, dann die Zahl der übrigen.</summary>
function ReasonLines(const AItems: TArray<TAtlasTrackerVersionMoveItem>; const AFallback: string): string;
var
  mReason: string;
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to Min(Length(AItems), cMaxNamed) - 1 do
  begin
    mReason := AItems[mIndex].Reason;
    if mReason = '' then
    begin
      mReason := AFallback;
    end;
    if mReason = '' then
    begin
      Result := Result + sLineBreak + AItems[mIndex].Key;
    end
    else
    begin
      Result := Result + sLineBreak + TAtlasVersionMessages.Fmt(TAtlasVersionMessageId.MoveItemReason,
        [AItems[mIndex].Key, mReason]);
    end;
  end;
  if Length(AItems) > cMaxNamed then
  begin
    Result := Result + sLineBreak + RestText(Length(AItems));
  end;
end;

/// <summary>Issues, bei denen offen ist, ob sie verschoben sind, nie als abgelehnt; '' ohne.</summary>
function UnclearText(const AItems: TArray<TAtlasTrackerVersionMoveItem>): string;
begin
  Result := '';
  if AItems = nil then
  begin
    Exit;
  end;
  Result := ReasonLines(AItems, TAtlasVersionMessages.Text(TAtlasVersionMessageId.MoveNoAnswer));
  if Length(AItems) = 1 then
  begin
    Result := Result + ' ' + TAtlasVersionMessages.Text(TAtlasVersionMessageId.MoveUnclear);
  end
  else
  begin
    Result := Result + sLineBreak + TAtlasVersionMessages.Fmt(TAtlasVersionMessageId.MoveUnclearMany,
      [Integer(Length(AItems))]);
  end;
end;

/// <summary>Alles verschoben: „3 Issues nach v2.2.1 verschoben.“</summary>
function DoneText(ACount: Integer; const ATarget: string): string;
begin
  if ACount = 1 then
  begin
    Result := TAtlasVersionMessages.Fmt(TAtlasVersionMessageId.MoveDoneOne, [ATarget]);
  end
  else
  begin
    Result := TAtlasVersionMessages.Fmt(TAtlasVersionMessageId.MoveDone, [ACount, ATarget]);
  end;
end;

/// <summary>Nur AChanged Issues nach ATarget verschoben: die Zahl und was mit den übrigen von AItems ist.</summary>
function PartlyText(const AItems: TArray<TAtlasTrackerVersionMoveItem>; AChanged: Integer;
  const ATarget: string): string;
var
  mOpen: TArray<TAtlasTrackerVersionMoveItem>;
begin
  Result := TAtlasVersionMessages.Fmt(TAtlasVersionMessageId.MovePartly, [AChanged, Integer(Length(AItems)), ATarget]) +
    ReasonLines(ItemsWith(AItems, TAtlasTrackerVersionMoveOutcome.Rejected), '') +
    UnclearText(ItemsWith(AItems, TAtlasTrackerVersionMoveOutcome.Unclear));
  mOpen := ItemsWith(AItems, TAtlasTrackerVersionMoveOutcome.Open);
  if mOpen <> nil then
  begin
    Result := Result + sLineBreak + TAtlasVersionMessages.Fmt(TAtlasVersionMessageId.MoveNotStarted,
      [Integer(Length(mOpen)), KeyList(mOpen)]);
  end;
end;

/// <summary>ADone von ATotal im Hauptthread zeigen, solange ARun läuft. Die Marke zuerst: Ohne sie kann AOwner schon
/// freigegeben sein.</summary>
procedure QueueProgress(AOwner: TAtlasTrackerVersionRelease; const ARun: IAtlasTrackerVersionRun;
  ADone, ATotal: Integer);
begin
  TAtlasMainThread.Queue(TAtlasFeature.Tracker,
    procedure
    begin
      if ARun.Active then
      begin
        AOwner.ShowProgress(TAtlasVersionMessages.Fmt(TAtlasVersionMessageId.MoveProgress, [ADone, ATotal]));
      end;
    end);
end;

/// <summary>Fortschritt von ARun an AOwner, aus jedem Thread.</summary>
function ProgressTo(AOwner: TAtlasTrackerVersionRelease;
  const ARun: IAtlasTrackerVersionRun): TAtlasTrackerVersionProgress;
begin
  Result :=
    procedure(ADone, ATotal: Integer)
    begin
      QueueProgress(AOwner, ARun, ADone, ATotal);
    end;
end;

/// <summary>Nennt den Grund AReason; False ohne Grund.</summary>
function Refused(const AViews: IAtlasTrackerViews; const AReason: string): Boolean;
begin
  Result := AReason <> '';
  if Result then
  begin
    AViews.Prompts.Inform(AReason);
  end;
end;

{ TAtlasTrackerVersionRelease }

constructor TAtlasTrackerVersionRelease.Create(const AHooks: TAtlasTrackerVersionReleaseHooks;
  const AEnvironment: IAtlasTrackerEnvironment);
begin
  inherited Create;
  FEnvironment := AEnvironment;
  FHooks := AHooks;
end;

destructor TAtlasTrackerVersionRelease.Destroy;
begin
  Stop;
  inherited;
end;

function TAtlasTrackerVersionRelease.GetBusy: Boolean;
begin
  Result := (FRun <> nil) and FRun.Active;
end;

function TAtlasTrackerVersionRelease.MoverOf(const ATarget: TAtlasTrackerTarget): TAtlasTrackerVersionMover;
begin
  Result := nil;
  if Assigned(FHooks.Mover) then
  begin
    Result := FHooks.Mover(ATarget);
  end;
end;

function TAtlasTrackerVersionRelease.RightLock(const ATarget: TAtlasTrackerTarget;
  ARight: TAtlasTrackerRight): string;
begin
  Result := '';
  if Assigned(FHooks.Rights) then
  begin
    Result := TAtlasTrackerRightsPlan.Lock(FHooks.Rights(), TAtlasTrackerRightAsk.ForProject(ATarget, ''), ARight);
  end;
end;

function TAtlasTrackerVersionRelease.ReleaseLocked(const ATarget: TAtlasTrackerTarget): string;
begin
  Result := RightLock(ATarget, TAtlasTrackerRight.UpdateProject);
end;

function TAtlasTrackerVersionRelease.MoveLocked(const ATarget: TAtlasTrackerTarget;
  const ASnapshot: TAtlasTrackerVersionSnapshot): string;
const
  cNeeded = 2;
var
  mMover: TAtlasTrackerVersionMover;
begin
  mMover := MoverOf(ATarget);
  if not Assigned(mMover) then
  begin
    Exit(TAtlasVersionMessages.Text(TAtlasVersionMessageId.LockedBulk));
  end;
  Result := RightLock(ATarget, TAtlasTrackerRightsPlan.AssignRight(ATarget));
  if (Result = '') and (Length(ASnapshot.Versions) + ASnapshot.More < cNeeded) then
  begin
    Result := NoTargetText(ASnapshot.Kind);
  end;
end;

function TAtlasTrackerVersionRelease.BeginRun(const AStep: TAtlasTrackerVersionStep): IAtlasTrackerVersionRun;
begin
  FRun := TVersionRun.Create(AStep.Call.Transport);
  Result := FRun;
end;

function TAtlasTrackerVersionRelease.Start(const AWork, ADone: TProc): Boolean;
var
  mStart: TFunc<TProc, TProc, Boolean>;
begin
  // Eigene Referenz: Stop während des Aufrufs löst die Haken.
  mStart := FHooks.Run;
  Result := Assigned(mStart) and mStart(AWork, ADone);
end;

procedure TAtlasTrackerVersionRelease.ShowProgress(const AText: string);
var
  mShow: TProc<string>;
begin
  mShow := FHooks.Progress;
  if Assigned(mShow) then
  begin
    mShow(AText);
  end;
end;

procedure TAtlasTrackerVersionRelease.NotifyWritten;
var
  mWritten: TProc;
begin
  mWritten := FHooks.Written;
  if Assigned(mWritten) then
  begin
    mWritten();
  end;
end;

procedure TAtlasTrackerVersionRelease.NotifyRemoved(const AId: string);
var
  mRemoved: TProc<string>;
begin
  mRemoved := FHooks.Removed;
  if Assigned(mRemoved) then
  begin
    mRemoved(AId);
  end;
end;

procedure TAtlasTrackerVersionRelease.Release(const AStep: TAtlasTrackerVersionStep);
var
  mStep: TAtlasTrackerVersionStep;
  mRun: IAtlasTrackerVersionRun;
  mSent: Boolean;
begin
  if FStopped or Busy or (AStep.Access = nil) or Refused(FEnvironment.Views, ReleaseLocked(AStep.Call.Target)) then
  begin
    Exit;
  end;
  // Eigene Kopie: Der Aufrufer kann seinen Stand ändern, während die Frage offen ist.
  mStep := AStep;
  mRun := BeginRun(mStep);
  mSent := False;
  try
    mSent := FEnvironment.Views.Prompts.ConfirmRisk(QuestionText(mStep, MoveLocked(mStep.Call.Target,
      mStep.Snapshot) = '')) and not mRun.Stopped and not Refused(FEnvironment.Views,
        ReleaseLocked(mStep.Call.Target)) and
      StartMark(mRun, mStep);
  finally
    if not mSent then
    begin
      mRun.Finish;
    end;
  end;
end;

function TAtlasTrackerVersionRelease.StartMark(const ARun: IAtlasTrackerVersionRun;
  const AStep: TAtlasTrackerVersionStep): Boolean;
var
  mOwner: TAtlasTrackerVersionRelease;
  mRun: IAtlasTrackerVersionRun;
  mStep: TAtlasTrackerVersionStep;
  mResult: TAtlasTrackerWriteResult;
begin
  mOwner := Self;
  mRun := ARun;
  mStep := AStep;
  // Gilt, wenn die Arbeit mit einer Ausnahme endet.
  mResult := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, '');
  Result := Start(
    procedure
    begin
      mResult := mStep.Access.MarkReleased(mStep.Call, mStep.Snapshot.Field, mStep.Version);
    end,
    procedure
    begin
      if not mRun.Stopped then
      begin
        mOwner.Marked(mRun, mStep, mResult);
      end;
    end);
end;

procedure TAtlasTrackerVersionRelease.Marked(const ARun: IAtlasTrackerVersionRun;
  const AStep: TAtlasTrackerVersionStep; const AResult: TAtlasTrackerWriteResult);
begin
  ARun.Finish;
  if not AResult.Succeeded then
  begin
    if Unanswered(AResult) then
    begin
      NotifyWritten;
    end;
    if not ARun.Stopped then
    begin
      FEnvironment.Views.Prompts.Warn(TAtlasWorkflowMessages.WriteError(AStep.Version.Name, AResult));
    end;
    Exit;
  end;
  NotifyRemoved(AStep.Version.Id);
  if not ARun.Stopped then
  begin
    NotifyWritten;
  end;
  if not ARun.Stopped then
  begin
    OfferMove(AStep);
  end;
end;

procedure TAtlasTrackerVersionRelease.OfferMove(const AStep: TAtlasTrackerVersionStep);
const
  cIds: array[TAtlasTrackerVersionKind] of TAtlasVersionMessageId = (TAtlasVersionMessageId.Released,
    TAtlasVersionMessageId.Closed);
begin
  if AStep.Version.Counts.Open = 0 then
  begin
    Exit;
  end;
  if MoveLocked(AStep.Call.Target, AStep.Snapshot) = '' then
  begin
    // Auch bei unbekannter Zahl: Die Liste zeigt, ob noch etwas offen ist.
    MoveOpen(AStep);
  end
  else if AStep.Version.Counts.Open > 0 then
  begin
    FEnvironment.Views.Prompts.Inform(TAtlasVersionMessages.Fmt(cIds[AStep.Snapshot.Kind], [AStep.Version.Name]) +
      ' ' + CountText(AStep.Version.Counts.Open, TAtlasVersionMessageId.StillOpenOne,
      TAtlasVersionMessageId.StillOpen));
  end;
end;

procedure TAtlasTrackerVersionRelease.MoveOpen(const AStep: TAtlasTrackerVersionStep);
var
  mRun: IAtlasTrackerVersionRun;
begin
  if FStopped or Busy or (AStep.Access = nil) or Refused(FEnvironment.Views,
    MoveLocked(AStep.Call.Target, AStep.Snapshot)) then
  begin
    Exit;
  end;
  mRun := BeginRun(AStep);
  if not StartList(mRun, AStep) then
  begin
    mRun.Finish;
  end;
end;

function TAtlasTrackerVersionRelease.StartList(const ARun: IAtlasTrackerVersionRun;
  const AStep: TAtlasTrackerVersionStep): Boolean;
var
  mOwner: TAtlasTrackerVersionRelease;
  mRun: IAtlasTrackerVersionRun;
  mStep: TAtlasTrackerVersionStep;
  mIssues: TArray<TAtlasTrackerIssue>;
  mError, mOutcome: TAtlasCiFetchError;
begin
  mOwner := Self;
  mRun := ARun;
  mStep := AStep;
  mIssues := nil;
  // Gilt, wenn die Arbeit mit einer Ausnahme endet.
  mOutcome := TAtlasCiFetchError.Network;
  Result := Start(
    procedure
    begin
      // Eins mehr als gelistet wird: So ist sicher, ob es weitere gibt.
      if mStep.Access.OpenIssues(mStep.Call, mStep.Snapshot.Field, mStep.Version, cMaxMove + 1, mIssues, mError) then
      begin
        mOutcome := TAtlasCiFetchError.None;
      end
      else if mError <> TAtlasCiFetchError.None then
      begin
        mOutcome := mError;
      end;
    end,
    procedure
    begin
      if not mRun.Stopped then
      begin
        mOwner.Listed(mRun, mStep, mIssues, mOutcome);
      end;
    end);
end;

procedure TAtlasTrackerVersionRelease.Listed(const ARun: IAtlasTrackerVersionRun;
  const AStep: TAtlasTrackerVersionStep; const AIssues: TArray<TAtlasTrackerIssue>; AError: TAtlasCiFetchError);
begin
  if (AError = TAtlasCiFetchError.None) and (AIssues <> nil) and not ARun.Cancelled then
  begin
    Ask(ARun, AStep, AIssues);
    Exit;
  end;
  ARun.Finish;
  if ARun.Cancelled then
  begin
    Exit;
  end;
  if AError <> TAtlasCiFetchError.None then
  begin
    FEnvironment.Views.Prompts.Warn(TAtlasVersionMessages.ReadError(AError));
  end
  else
  begin
    FEnvironment.Views.Prompts.Inform(TAtlasVersionMessages.Fmt(TAtlasVersionMessageId.MoveNoIssues,
      [AStep.Version.Name]));
  end;
end;

procedure TAtlasTrackerVersionRelease.Ask(const ARun: IAtlasTrackerVersionRun;
  const AStep: TAtlasTrackerVersionStep; const AIssues: TArray<TAtlasTrackerIssue>);
var
  mAsk: TAtlasTrackerVersionMoveAsk;
  mAnswer: TAtlasTrackerVersionMoveAnswer;
  mKeys: TArray<string>;
  mSent: Boolean;
begin
  mSent := False;
  try
    mAsk := AskOf(AStep, AIssues);
    if mAsk.Targets = nil then
    begin
      // MoveLocked zählt nur die Versionen; hier steht fest, welche als Ziel taugen.
      FEnvironment.Views.Prompts.Inform(NoTargetText(mAsk.Kind));
    end
    else if FEnvironment.Views.Versions.AskMove(mAsk, mAnswer) and not ARun.Stopped then
    begin
      mKeys := CheckedKeys(AIssues, mAnswer.Checked);
      mSent := (mKeys <> nil) and (mAnswer.Target >= 0) and (mAnswer.Target <= High(mAsk.Targets)) and
        StartMove(ARun, AStep, mAsk.Targets[mAnswer.Target], mKeys);
    end;
  finally
    if not mSent then
    begin
      ARun.Finish;
    end;
  end;
end;

function TAtlasTrackerVersionRelease.StartMove(const ARun: IAtlasTrackerVersionRun;
  const AStep: TAtlasTrackerVersionStep; const ATarget: TAtlasTrackerVersion; const AKeys: TArray<string>): Boolean;
var
  mOwner: TAtlasTrackerVersionRelease;
  mJob: TMoveJob;
begin
  // Während des Dialogs abgemeldet, oder das Recht fehlt inzwischen.
  if Refused(FEnvironment.Views, MoveLocked(AStep.Call.Target, AStep.Snapshot)) then
  begin
    Exit(False);
  end;
  mOwner := Self;
  mJob := Default(TMoveJob);
  mJob.Run := ARun;
  mJob.Step := AStep;
  mJob.Target := ATarget;
  mJob.Mover := MoverOf(AStep.Call.Target);
  mJob.Progress := ProgressTo(Self, ARun);
  mJob.Prepare(AKeys);
  mJob.Progress(0, Length(AKeys));
  Result := Start(
    procedure
    begin
      mJob.Execute;
    end,
    procedure
    begin
      if not mJob.Run.Stopped then
      begin
        mOwner.Moved(mJob.Run, mJob.Target.Name, mJob.Items);
      end;
    end);
end;

procedure TAtlasTrackerVersionRelease.Moved(const ARun: IAtlasTrackerVersionRun; const ATarget: string;
  const AItems: TArray<TAtlasTrackerVersionMoveItem>);
var
  mChanged: Integer;
begin
  ARun.Finish;
  mChanged := Length(ItemsWith(AItems, TAtlasTrackerVersionMoveOutcome.Changed));
  ShowProgress('');
  if not ARun.Stopped and ((mChanged > 0) or
    (ItemsWith(AItems, TAtlasTrackerVersionMoveOutcome.Unclear) <> nil)) then
  begin
    NotifyWritten;
  end;
  if ARun.Stopped then
  begin
    Exit;
  end;
  if mChanged = Length(AItems) then
  begin
    FEnvironment.Views.Prompts.Inform(DoneText(mChanged, ATarget));
  end
  else
  begin
    FEnvironment.Views.Prompts.Warn(PartlyText(AItems, mChanged, ATarget));
  end;
end;

procedure TAtlasTrackerVersionRelease.Cancel;
begin
  if FRun <> nil then
  begin
    FRun.Cancel;
  end;
end;

procedure TAtlasTrackerVersionRelease.Stop;
begin
  FStopped := True;
  if FRun <> nil then
  begin
    FRun.Stop;
  end;
  FHooks := Default(TAtlasTrackerVersionReleaseHooks);
end;

end.
