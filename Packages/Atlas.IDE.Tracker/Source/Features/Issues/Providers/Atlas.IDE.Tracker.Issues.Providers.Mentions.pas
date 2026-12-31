/// <summary>Dienst der Issue-Nennungen im Code: hält Issues und Zuordnung im Hintergrund aktuell und beantwortet
/// Leiste, Marken und Liste.</summary>
/// <remarks>
/// Offene Issues, die eine Unit nennen (#2139, issues.mentions), für den Tracker des
/// aktiven Projekts. Ein Takt (cTickMs) fragt Atlas.IDE.Tracker.Issues.Internals.MentionProgress,
/// was zu tun ist, und lässt es im Hintergrund laufen (Hook Run):
/// - Stand von der Platte (%LOCALAPPDATA%\Atlas\issue-mentions), danach höchstens
///   stündlich der Tracker;
/// - Namen beim laufenden Server zuordnen (Hook Ask); läuft keiner, versucht es der
///   Dienst später wieder und startet keinen;
/// - Permalinks auf ihre Methode (Hook FilesOf: Stand aus der Versionsverwaltung).
/// KeysAt, BarOf und ListOf lesen nur den fertigen Stand (Zeichnen wartet nie). Anderer
/// Tracker, abgeschaltet und Stop verwerfen laufende Arbeit (FGeneration). Die Abfrage aus
/// „Meine Issues“ gilt hier nicht: Geholt werden immer alle offenen Issues. Ausgeblendete
/// Units stehen je Projekt im Abschnitt "issues" der Projekt-Zusammenfassung. Protokoll
/// anonym: Anbieter, Ergebnis und Anzahl. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.Providers.Mentions;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Mentions,
  Atlas.IDE.Tracker.Issues.Internals.MentionLoad,
  Atlas.IDE.Tracker.Issues.Internals.MentionProgress,
  Atlas.IDE.Tracker.Issues.Contract.MentionHooks,
  Atlas.IDE.Tracker.Issues.Contract.Environment;

type

  /// <summary>Hält die Nennungen des aktiven Projekts aktuell.</summary>
  TAtlasIdeIssueMentions = class(TInterfacedObject, IAtlasIssueMentions)
  public const
    /// <summary>Takt in Millisekunden.</summary>
    cTickMs = 1000;
  private
    FHooks: TAtlasMentionHooks;
    /// <summary>Fenster, Dateizugriff und Shell.</summary>
    FEnvironment: IAtlasTrackerEnvironment;
    /// <summary>Ordner des Zwischenspeichers.</summary>
    FFolder: string;
    FStarted: Boolean;
    /// <summary>Hält den Takt; nil ohne.</summary>
    FTicker: IInterface;
    /// <summary>Tracker und Projekt, zu denen der Stand gehört.</summary>
    FTarget: TAtlasTrackerTarget;
    FProject: string;
    FProgress: TAtlasMentionProgress;
    /// <summary>Namen in FProgress.Issues für die Frage an den Server.</summary>
    FNames: TArray<string>;
    /// <summary>Fertige Auswertung; nil, solange noch keine da ist.</summary>
    FBook: IAtlasMentionBook;
    /// <summary>Eine Arbeit läuft im Hintergrund oder beim Server.</summary>
    FBusy: Boolean;
    /// <summary>Kennung der gültigen Arbeit; ältere Ergebnisse verfallen.</summary>
    FGeneration: Integer;
    FStamp: Integer;
    /// <summary>issues.mentions.minimumKind.</summary>
    FMinimum: TAtlasMentionPrecision;
    /// <summary>Alles vergessen und laufende Arbeit verwerfen, ohne Meldung an den Zuhörer; False, wenn es nichts zu
    /// vergessen gab.</summary>
    function Forget: Boolean;
    /// <summary>Auf Tracker, Projekt und Genauigkeit umstellen.</summary>
    procedure Follow(const ATarget: TAtlasTrackerTarget; const AProject: string);
    /// <summary>AWork im Hintergrund, danach ADone, wenn die Arbeit noch gilt.</summary>
    procedure Work(const AWork, ADone: TProc);
    /// <summary>Gilt die jetzige Arbeit noch, wenn ihr Ergebnis kommt? Beendet dabei FBusy und hält den Dienst.
    /// </summary>
    function StillValid: TFunc<Boolean>;
    /// <summary>ADone nur, solange die jetzige Arbeit gilt.</summary>
    function WhileValid(const ADone: TProc): TProc;
    /// <summary>Nimmt die Antwort des Servers für AProject an, solange die jetzige Arbeit gilt.</summary>
    function Answered(const AProject: string): TProc<string>;
    /// <summary>Stand von der Platte lesen.</summary>
    procedure Load;
    /// <summary>Offene Issues beim Tracker holen und merken.</summary>
    procedure Fetch;
    /// <summary>Ergebnis der Abfrage übernehmen.</summary>
    procedure Fetched(const AResult: TAtlasMentionFetch);
    /// <summary>Namen beim Server zuordnen lassen.</summary>
    procedure AskNames;
    /// <summary>Nennungen aus der Antwort AAnswer des Servers für AProject bilden.</summary>
    procedure Build(const AProject, AAnswer: string);
    /// <summary>Neuer Stempel und Meldung an den Zuhörer.</summary>
    procedure Touch;
  public
    /// <summary>AFolder: Ordner des Zwischenspeichers ('' = keiner). AEnvironment: Fenster, Dateizugriff und
    /// Shell.</summary>
    constructor Create(const AHooks: TAtlasMentionHooks; const AFolder: string;
      const AEnvironment: IAtlasTrackerEnvironment);
    /// <summary>Beginnt den Takt.</summary>
    procedure Start;
    /// <summary>Hält den Takt an und löst die Hooks; danach wirkungslos.</summary>
    procedure Stop;
    /// <summary>Ein Takt: Tracker, Projekt und Einstellungen nachführen und die nächste Arbeit beginnen.</summary>
    procedure Tick;
    /// <summary>issues.mentions an und Atlas eingeschaltet?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Leser für den Stand eines Commits in der Arbeitskopie von AProject; läuft im Hintergrund.</summary>
    class function FilesOf(const AViews: IAtlasTrackerViews; const AProject: string): TAtlasMentionFileAt; static;
    { IAtlasIssueMentions }
    /// <inheritdoc/>
    function Stamp: Integer;
    /// <inheritdoc/>
    function Target: TAtlasTrackerTarget;
    /// <inheritdoc/>
    function KeysAt(const AFileName, ALine: string): TArray<string>;
    /// <inheritdoc/>
    function BarOf(const AFileName: string; out ABar: TAtlasMentionBar): Boolean;
    /// <inheritdoc/>
    procedure SetHidden(const AFileName: string; AHidden: Boolean);
    /// <inheritdoc/>
    function ListOf(const AFileName: string): TAtlasMentionList;
    /// <inheritdoc/>
    function LineOf(const AText: string; const AMention: TAtlasIssueMention): Integer;
    /// <inheritdoc/>
    procedure Expire;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.Access,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Internals.MentionNames,
  Atlas.IDE.Tracker.Issues.Internals.MentionStore,
  Atlas.IDE.Tracker.Issues.Internals.MentionBook,
  Atlas.IDE.Tracker.Issues.Internals.MentionList,
  Atlas.IDE.Tracker.Issues.Contract.Settings,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Files.TextFile,
  Atlas.IDE.Tracker.Issues.Internals.Vcs,
  Atlas.IDE.Tracker.Issues.Contract.Files;

const
  /// <summary>Antwort des Servers, wenn kein Issue einen Namen nennt.</summary>
  cNoNames = '{"complete":true,"units":[],"symbols":[]}';
  cLogFetched = 'Offene Issues zur Unit: %s, %s, %d'; // german-ok Protokoll

/// <summary>issues.mentions.minimumKind als Genauigkeit.</summary>
function PrecisionOf(const AKind: string): TAtlasMentionPrecision;
begin
  if AKind = TAtlasIssuesOptionNames.cIssuesMentionUnit then
  begin
    Result := TAtlasMentionPrecision.UnitName;
  end
  else if AKind = TAtlasIssuesOptionNames.cIssuesMentionLine then
  begin
    Result := TAtlasMentionPrecision.Line;
  end
  else
  begin
    Result := TAtlasMentionPrecision.Symbol;
  end;
end;

/// <summary>Im Hintergrund: Stand zu ATarget aus dem Ordner AFolder.</summary>
function Stored(const AFiles: IAtlasTrackerFiles; const AFolder: string;
  const ATarget: TAtlasTrackerTarget): TAtlasMentionFetch;
var
  mStore: TAtlasMentionStore;
begin
  mStore := TAtlasMentionStore.Create(AFolder, AFiles);
  try
    Result := TAtlasMentionFetch.FromIssues(mStore.Load(ATarget));
  finally
    mStore.Free;
  end;
end;

/// <summary>Im Hintergrund: gelungene Abfrage AResult für ATarget im Ordner AFolder merken.</summary>
procedure Remember(const AFiles: IAtlasTrackerFiles; const AFolder: string; const ATarget: TAtlasTrackerTarget;
  const AResult: TAtlasMentionFetch);
var
  mStore: TAtlasMentionStore;
begin
  if AResult.Error <> TAtlasCiFetchError.None then
  begin
    Exit;
  end;
  mStore := TAtlasMentionStore.Create(AFolder, AFiles);
  try
    mStore.Save(ATarget, AResult.Issues);
  finally
    mStore.Free;
  end;
end;

/// <summary>Leere Liste mit dem Grund AReason (Werte AArgs) als Titel.</summary>
function NoList(AReason: TAtlasMentionMessageId; const AArgs: array of const): TAtlasMentionList;
begin
  Result := Default(TAtlasMentionList);
  Result.Title := TAtlasMentionMessages.Fmt(AReason, AArgs);
end;

{ TAtlasIdeIssueMentions }

constructor TAtlasIdeIssueMentions.Create(const AHooks: TAtlasMentionHooks; const AFolder: string;
  const AEnvironment: IAtlasTrackerEnvironment);
begin
  inherited Create;
  FEnvironment := AEnvironment;
  FHooks := AHooks;
  FFolder := AFolder;
  FMinimum := TAtlasMentionPrecision.Symbol;
  FTarget := TAtlasTrackerTarget.Create('', '', '', '');
  FProgress := TAtlasMentionProgress.Start;
end;

procedure TAtlasIdeIssueMentions.Start;
var
  mOwner: TAtlasIdeIssueMentions;
begin
  FStarted := True;
  // Kein Halten von Self: Stop gibt den Takt frei, bevor der Dienst geht.
  mOwner := Self;
  FTicker := FEnvironment.Views.Host.StartTicker(cTickMs,
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.IssueMentions,
        procedure
        begin
          mOwner.Tick;
        end);
    end);
end;

procedure TAtlasIdeIssueMentions.Stop;
begin
  FStarted := False;
  FTicker := nil;
  Forget;
  // Neuer Stempel ohne Meldung: Marken und Leiste verschwinden, eine wartende Liste bleibt, wie sie ist.
  Inc(FStamp);
  FHooks := Default(TAtlasMentionHooks);
end;

procedure TAtlasIdeIssueMentions.Touch;
begin
  Inc(FStamp);
  if Assigned(FHooks.Changed) then
  begin
    FHooks.Changed();
  end;
end;

function TAtlasIdeIssueMentions.Forget: Boolean;
begin
  Result := FTarget.Server <> '';
  if not Result then
  begin
    Exit;
  end;
  Inc(FGeneration);
  FBusy := False;
  FBook := nil;
  FNames := nil;
  FTarget := TAtlasTrackerTarget.Create('', '', '', '');
  FProgress := TAtlasMentionProgress.Start;
end;

procedure TAtlasIdeIssueMentions.Follow(const ATarget: TAtlasTrackerTarget; const AProject: string);
var
  mMinimum: TAtlasMentionPrecision;
  mChanged: Boolean;
begin
  // Gemeldet wird erst, wenn das neue Ziel steht: Der Zuhörer sähe sonst einen Dienst ohne Tracker.
  mChanged := not SameText(FTarget.Key, ATarget.Key) and Forget;
  mMinimum := PrecisionOf(TAtlasTrackerIssuesSettings.Current.IssuesMentionsMinimumKind);
  // Anderes Projekt: andere ausgeblendete Units; die Namen ordnet der nächste Schritt neu zu.
  mChanged := mChanged or not SameText(FProject, AProject) or (FMinimum <> mMinimum);
  FTarget := ATarget;
  FProject := AProject;
  FMinimum := mMinimum;
  if mChanged then
  begin
    Touch;
  end;
end;

procedure TAtlasIdeIssueMentions.Tick;
var
  mTarget: TAtlasTrackerTarget;
begin
  if not FStarted then
  begin
    Exit;
  end;
  if not Enabled or not FHooks.Target(mTarget) or (mTarget.Server = '') then
  begin
    if Forget then
    begin
      Touch;
    end;
    Exit;
  end;
  mTarget.Query := '';
  Follow(mTarget, FHooks.Project());
  if FBusy then
  begin
    Exit;
  end;
  case FProgress.Next(FHooks.NowUtc(), FProject, TAtlasTrackerIssuesSettings.Current.IssuesMentionsComments) of
    TAtlasMentionStep.Load:
      Load;
    TAtlasMentionStep.Fetch:
      Fetch;
    TAtlasMentionStep.Names:
      AskNames;
    TAtlasMentionStep.None: ;
  end;
end;

function TAtlasIdeIssueMentions.StillValid: TFunc<Boolean>;
var
  mKeep: IInterface;
  mOwner: TAtlasIdeIssueMentions;
  mGeneration: Integer;
begin
  mKeep := Self;
  mOwner := Self;
  mGeneration := FGeneration;
  Result :=
    function: Boolean
    begin
      Result := (mKeep <> nil) and (mOwner.FGeneration = mGeneration);
      if Result then
      begin
        mOwner.FBusy := False;
      end;
    end;
end;

function TAtlasIdeIssueMentions.WhileValid(const ADone: TProc): TProc;
var
  mValid: TFunc<Boolean>;
begin
  mValid := StillValid();
  Result :=
    procedure
    begin
      if mValid() then
      begin
        ADone();
      end;
    end;
end;

function TAtlasIdeIssueMentions.Answered(const AProject: string): TProc<string>;
var
  mValid: TFunc<Boolean>;
  mOwner: TAtlasIdeIssueMentions;
  mProject: string;
begin
  // Eigene Routine: Läge die Methodenreferenz in AskNames neben einer, die sie benutzt, hielten sich beide fest.
  mValid := StillValid();
  mOwner := Self;
  mProject := AProject;
  Result :=
    procedure(AText: string)
    begin
      if mValid() then
      begin
        mOwner.Build(mProject, AText);
      end;
    end;
end;

procedure TAtlasIdeIssueMentions.Work(const AWork, ADone: TProc);
begin
  FBusy := True;
  if not FHooks.Run(AWork, WhileValid(ADone)) then
  begin
    FBusy := False;
  end;
end;

procedure TAtlasIdeIssueMentions.Load;
var
  mFolder: string;
  mTarget: TAtlasTrackerTarget;
  mResult: TAtlasMentionFetch;
  mFiles: IAtlasTrackerFiles;
begin
  mFiles := FEnvironment.Files;
  mFolder := FFolder;
  mTarget := FTarget;
  mResult := TAtlasMentionFetch.Failed(TAtlasCiFetchError.None);
  Work(
    procedure
    begin
      mResult := Stored(mFiles, mFolder, mTarget);
    end,
    procedure
    begin
      FNames := mResult.Names;
      FProgress.TakeStored(mResult.Issues);
    end);
end;

procedure TAtlasIdeIssueMentions.Fetch;
var
  mProvider: IAtlasTrackerProvider;
  mTransport: TAtlasTrackerTransportHook;
  mTarget: TAtlasTrackerTarget;
  mFolder: string;
  mComments: Boolean;
  mNow: TDateTime;
  mResult: TAtlasMentionFetch;
  mFiles: IAtlasTrackerFiles;
begin
  mFiles := FEnvironment.Files;
  mProvider := FHooks.Provider(FTarget.Provider);
  mTransport := FHooks.Transport;
  mTarget := FTarget;
  mFolder := FFolder;
  mComments := TAtlasTrackerIssuesSettings.Current.IssuesMentionsComments;
  mNow := FHooks.NowUtc();
  mResult := TAtlasMentionFetch.Failed(TAtlasCiFetchError.Network);
  Work(
    procedure
    begin
      mResult := TAtlasMentionLoad.Fetch(mProvider, TAtlasTrackerCall.Create(mTarget, mTransport(mProvider, mTarget),
        TAtlasMentionLoad.cTimeoutMs), mComments, mNow);
      Remember(mFiles, mFolder, mTarget, mResult);
    end,
    procedure
    begin
      Fetched(mResult);
    end);
end;

procedure TAtlasIdeIssueMentions.Fetched(const AResult: TAtlasMentionFetch);
begin
  TAtlasGuard.Log(Format(cLogFetched, [FTarget.Provider, TAtlasCiBuild.ErrorKey(AResult.Error),
    Length(AResult.Issues.Issues)], TFormatSettings.Invariant));
  if AResult.Error = TAtlasCiFetchError.None then
  begin
    FNames := AResult.Names;
    FProgress.TakeFetched(AResult.Issues);
  end
  else
  begin
    FProgress.TakeFailure(AResult.Error, FHooks.NowUtc());
    Touch;
  end;
end;

procedure TAtlasIdeIssueMentions.AskNames;
begin
  if Length(FNames) = 0 then
  begin
    Build(FProject, cNoNames);
    Exit;
  end;
  FBusy := True;
  if not FHooks.Ask(TAtlasMentionNames.cCommand, TAtlasMentionNames.Arguments(FProject, FNames),
    TAtlasMentionNames.cTimeoutMs, Answered(FProject)) then
  begin
    FBusy := False;
    FProgress.TakeNames(FProject, False, FHooks.NowUtc());
  end;
end;

procedure TAtlasIdeIssueMentions.Build(const AProject, AAnswer: string);
var
  mIssues: TAtlasOpenIssues;
  mFiles: TAtlasMentionFileAt;
  mBook: IAtlasMentionBook;
  mComplete: Boolean;
  mProject, mAnswer: string;
begin
  mAnswer := AAnswer;
  mIssues := FProgress.Issues;
  mProject := AProject;
  mFiles := FHooks.FilesOf(mProject);
  mBook := nil;
  mComplete := False;
  Work(
    procedure
    begin
      mBook := TAtlasMentionLoad.Build(mIssues, mAnswer, mFiles, mComplete);
    end,
    procedure
    begin
      FProgress.TakeNames(mProject, (mBook <> nil) and mComplete, FHooks.NowUtc());
      if mBook <> nil then
      begin
        FBook := mBook;
        Touch;
      end;
    end);
end;

class function TAtlasIdeIssueMentions.Enabled: Boolean;
begin
  // Fragt der Editor je gezeichneter Zeile: ohne Kopie aller Einstellungen.
  Result := TAtlasSettings.CurrentRef.Enabled and TAtlasTrackerIssuesSettings.Current.IssuesMentions and
    not TAtlasGuard.Disabled(TAtlasFeature.IssueMentions);
end;

class function TAtlasIdeIssueMentions.FilesOf(const AViews: IAtlasTrackerViews;
  const AProject: string): TAtlasMentionFileAt;
var
  mVcs: IAtlasVersionControl;
begin
  mVcs := TAtlasTrackerVcs.Create(AViews).ForFolder(ExtractFileDir(AProject));
  Result :=
    function(const AFileName, ACommit: string; out AText: string): Boolean
    var
      mBytes: TBytes;
    begin
      AText := '';
      Result := mVcs.FileAt(AFileName, ACommit, mBytes) = TAtlasVcsOutcome.Ok;
      if Result then
      begin
        AText := TAtlasTextFile.Decode(mBytes).Text;
      end;
    end;
end;

function TAtlasIdeIssueMentions.Stamp: Integer;
begin
  Result := FStamp;
end;

function TAtlasIdeIssueMentions.Target: TAtlasTrackerTarget;
begin
  Result := FTarget;
end;

function TAtlasIdeIssueMentions.KeysAt(const AFileName, ALine: string): TArray<string>;
begin
  Result := nil;
  if FBook <> nil then
  begin
    Result := FBook.KeysAt(FBook.UnitOf(AFileName), ALine, FMinimum);
  end;
end;

function TAtlasIdeIssueMentions.BarOf(const AFileName: string; out ABar: TAtlasMentionBar): Boolean;
begin
  ABar := Default(TAtlasMentionBar);
  Result := (FBook <> nil) and not FHooks.Hidden(FProject, TAtlasMentionBook.NameOf(AFileName)) and
    FBook.BarOf(FBook.UnitOf(AFileName), ABar);
end;

procedure TAtlasIdeIssueMentions.SetHidden(const AFileName: string; AHidden: Boolean);
begin
  if not FStarted or (FProject = '') or (TAtlasMentionBook.NameOf(AFileName) = '') then
  begin
    Exit;
  end;
  if FHooks.Hide(FProject, TAtlasMentionBook.NameOf(AFileName), AHidden) then
  begin
    Touch;
  end;
end;

function TAtlasIdeIssueMentions.ListOf(const AFileName: string): TAtlasMentionList;
begin
  if TAtlasMentionBook.NameOf(AFileName) = '' then
  begin
    Exit(NoList(TAtlasMentionMessageId.NoUnit, []));
  end;
  if FTarget.Server = '' then
  begin
    Exit(NoList(TAtlasMentionMessageId.NoTracker, []));
  end;
  if (FBook <> nil) and (FBook.UnitOf(AFileName) = '') then
  begin
    Exit(NoList(TAtlasMentionMessageId.Elsewhere, [AFileName]));
  end;
  Result := TAtlasMentionLists.ListOf(FBook, TAtlasMentionBook.NameOf(AFileName), FProgress.Expects(FProject),
    FProgress.Error);
end;

function TAtlasIdeIssueMentions.LineOf(const AText: string; const AMention: TAtlasIssueMention): Integer;
begin
  Result := TAtlasMentionLists.LineOf(AText, AMention);
end;

procedure TAtlasIdeIssueMentions.Expire;
begin
  FProgress.Expire;
end;

end.
