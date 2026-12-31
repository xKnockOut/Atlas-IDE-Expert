/// <summary>Stand der Änderungsmarken und der Zeilenhistorie für die beobachtete Datei: Repository, Vergleich und
/// blame.</summary>
/// <remarks>
/// Setzt IAtlasLineWatch um (#507): Arbeitskopie (IAtlasVcsService, #571), Stand in der gewählten Vergleichsbasis
/// (#898, Atlas.IDE.VersionControl.LineChanges.Internals.Head; Vorgabe letzter Stand der Arbeitskopie), Vergleich mit
/// dem Puffer nach einer Tipp-Pause, blame der Datei auf der Platte samt Zuordnung Platte → Puffer und ganzen
/// Nachrichten (#1275, über TAtlasLineWatchHooks). Alles Langsame läuft über IAtlasVcsService.Run im Hintergrund; jede
/// Arbeit merkt sich ihren Abschnitt (IAtlasLineTurn), nach Reset oder Freigabe verfällt ihr Ergebnis. Den Commit
/// hinter einem Merge (#2588) fragt erst CommitOf. Den Editor kennt die Unit nur über die Haken; ohne VCL und Open
/// Tools API. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Providers.Watch;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.Diff,
  Atlas.Plugin.Editor.Contract,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.LineChanges.Contract.Compared,
  Atlas.IDE.VersionControl.LineChanges.Contract.Staging,
  Atlas.IDE.VersionControl.LineChanges.Contract.Watch,
  Atlas.IDE.VersionControl.LineChanges.Internals.Head,
  Atlas.IDE.VersionControl.LineChanges.Internals.Origins,
  Atlas.IDE.VersionControl.LineChanges.Internals.Turn;

type
  /// <summary>Stand der Marken und der Zeilenhistorie für eine Datei.</summary>
  TAtlasLineWatch = class(TInterfacedObject, IAtlasLineWatch)
  private type
    /// <summary>Zeilenhistorie der Datei auf der Platte und ihre Zuordnung zum Puffer.</summary>
    TBlame = record
      Lines: TArray<TAtlasVcsBlameLine>;
      Disk: TArray<string>;
      DiskHunks: TArray<TTextLineHunk>;
      Ok: Boolean;
      Wanted: Boolean;
      Busy: Boolean;
      /// <summary>Waren die ganzen Nachrichten zum letzten blame gewollt?</summary>
      MessagesWanted: Boolean;
    end;
    /// <summary>Woran Poll einen neuen Stand erkennt.</summary>
    TWatch = record
      /// <summary>Letzte Änderung des Textes.</summary>
      ChangedAt: UInt64;
      PolledAt: UInt64;
      /// <summary>Marke der Arbeitskopie beim letzten Lesen.</summary>
      Marker: string;
      /// <summary>Marke des Staging-Bereichs beim letzten Lesen.</summary>
      StagingMarker: string;
      /// <summary>Änderungszeit der Datei auf der Platte.</summary>
      DiskAge: TDateTime;
    end;
  private
    FServices: TAtlasLineWatchServices;
    FHooks: TAtlasLineWatchHooks;
    /// <summary>Abschnitt der Hintergrundarbeit; endet mit Reset und Freigabe.</summary>
    FTurn: IAtlasEndingTurn;
    FFileName: string;
    FVcs: IAtlasVersionControl;
    FText: string;
    FWatch: TWatch;
    FHead: TAtlasLineHead;
    FDiff: TAtlasComparedLines;
    FBlame: TBlame;
    /// <summary>Ganze Nachrichten je Revision (#1275).</summary>
    FMessages: TDictionary<string, string>;
    /// <summary>Commits hinter einem Merge (#2588); gilt für einen Stand im Repository.</summary>
    FOrigins: IAtlasLineOrigins;
    /// <summary>Beendet den Abschnitt und beginnt den nächsten.</summary>
    procedure NextTurn;
    /// <summary>Braucht die Zeilenhistorie die ganzen Nachrichten (Haken Wanted)?</summary>
    function NeedsMessages: Boolean;
    /// <summary>Arbeitskopie suchen (einmal je PollMs); True, wenn es eine gibt.</summary>
    function Attach: Boolean;
    /// <summary>Prüft Marke der Arbeitskopie, Alter der Datei und gewünschte Nachrichten und merkt fälliges Laden von
    /// Stand und blame vor.</summary>
    procedure Poll;
    /// <summary>Fällige Arbeit im Hintergrund starten.</summary>
    procedure Load(ABlameOn: Boolean);
    /// <summary>Stand der Vergleichsbasis ist da: neu vergleichen; ohne Stand verschwinden die Marken.</summary>
    procedure HeadLoaded;
    /// <summary>Holt blame der Datei auf der Platte im Hintergrund, bei Bedarf samt ganzen Nachrichten; übernimmt es
    /// mit StoreBlame.</summary>
    procedure LoadBlame;
    /// <summary>Ergebnis von blame übernehmen (Hauptthread).</summary>
    procedure StoreBlame(AOk: Boolean; const ABlame: TArray<TAtlasVcsBlameLine>; const ADisk: TArray<string>;
      AWanted: Boolean; const AMessages: TArray<TAtlasVcsRevisionMessage>);
    /// <summary>Vergleicht den Puffer im Hintergrund mit dem Stand im Repository und der Platte; ein Ergebnis eines
    /// alten Abschnitts verfällt.</summary>
    procedure Compare;
    /// <inheritdoc/>
    function GetFileName: string;
    /// <inheritdoc/>
    function GetCompared: TAtlasComparedLines;
    /// <inheritdoc/>
    function GetChanges: TAtlasLineChangeList;
    /// <inheritdoc/>
    function GetLines: TArray<string>;
  public
    /// <summary>Leerer Stand über die Dienste AServices mit den Haken AHooks.</summary>
    constructor Create(const AServices: TAtlasLineWatchServices; const AHooks: TAtlasLineWatchHooks);
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Reset;
    /// <inheritdoc/>
    procedure Start(const AFileName, AText: string);
    /// <inheritdoc/>
    function Track(const AText: TFunc<string>; AGutterOn, ABlameOn: Boolean): Boolean;
    /// <inheritdoc/>
    function Turn: IAtlasLineTurn;
    /// <inheritdoc/>
    function IsOf(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function VcsKind: TAtlasVcsKind;
    /// <inheritdoc/>
    function Fresh: Boolean;
    /// <inheritdoc/>
    function Outdated: Boolean;
    /// <inheritdoc/>
    function Pending: Boolean;
    /// <inheritdoc/>
    function HeadOk: Boolean;
    /// <inheritdoc/>
    function OldTitle: string;
    /// <inheritdoc/>
    function Base: string;
    /// <inheritdoc/>
    function IsWorkingCopy: Boolean;
    /// <inheritdoc/>
    procedure ForgetMissingBase;
    /// <inheritdoc/>
    function Stage(AChange: Integer; const ADone: TProc<TAtlasStageOutcome>): Boolean;
    /// <inheritdoc/>
    function BlameOk: Boolean;
    /// <inheritdoc/>
    function BlameOn(ABufferLine: Integer; out AEntry: Integer; out AUnsaved: Boolean): Boolean;
    /// <inheritdoc/>
    function HasEntry(AIndex: Integer): Boolean;
    /// <inheritdoc/>
    function Entry(AIndex: Integer): TAtlasVcsBlameLine;
    /// <inheritdoc/>
    function MessageOf(const AEntry: TAtlasVcsBlameLine): string;
    /// <inheritdoc/>
    function CommitOf(AEntry, ALine: Integer; const AChanged: TProc): TAtlasLineCommit;
  end;

implementation

uses
  System.Classes,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Editor.LineChanges,
  Atlas.Plugin.Files.TextFile,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.VersionControl.LineChanges.Internals.Compared;

const
  /// <summary>So oft prüft Atlas Commit (ChangeMarker) und Speichern (Zeitstempel der Datei).</summary>
  cPollMs = 1000;

/// <summary>Was der Stand der Vergleichsbasis aus den Diensten AServices und den Haken AHooks braucht.</summary>
function HeadSources(const AServices: TAtlasLineWatchServices;
  const AHooks: TAtlasLineWatchHooks): TAtlasLineHeadSources;
var
  mVcs: IAtlasVcsService;
begin
  mVcs := AServices.Vcs;
  Result.Comparison := AServices.Comparison;
  Result.Staging := AServices.Staging;
  Result.BaseMissing := AHooks.BaseMissing;
  Result.BaseText := AHooks.BaseText;
  Result.OldTitle := AHooks.OldTitle;
  Result.Run :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := mVcs.Run(AWork, ADone);
    end;
end;

{ TAtlasLineWatch }

constructor TAtlasLineWatch.Create(const AServices: TAtlasLineWatchServices; const AHooks: TAtlasLineWatchHooks);
var
  mVcs: IAtlasVcsService;
begin
  inherited Create;
  FServices := AServices;
  FHooks := AHooks;
  FTurn := TAtlasLineTurn.Create;
  FMessages := TDictionary<string, string>.Create;
  FHead := TAtlasLineHead.Create(HeadSources(AServices, AHooks));
  mVcs := AServices.Vcs;
  FOrigins := TAtlasLineOrigins.Create(
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := mVcs.Run(AWork, ADone);
    end);
end;

destructor TAtlasLineWatch.Destroy;
begin
  // Ergebnisse, die noch unterwegs sind, verfallen.
  if FTurn <> nil then
  begin
    FTurn.Expire;
  end;
  if FOrigins <> nil then
  begin
    FOrigins.Forget;
  end;
  FHead.Free;
  FMessages.Free;
  inherited Destroy;
end;

procedure TAtlasLineWatch.NextTurn;
begin
  FTurn.Expire;
  FTurn := TAtlasLineTurn.Create;
end;

function TAtlasLineWatch.Turn: IAtlasLineTurn;
begin
  Result := FTurn;
end;

function TAtlasLineWatch.NeedsMessages: Boolean;
begin
  Result := Assigned(FHooks.Wanted) and FHooks.Wanted();
end;

function TAtlasLineWatch.Attach: Boolean;
begin
  // Prüft nur Dateien; einmal je PollMs, damit ein späteres git init oder der Start der Versionsverwaltung greift.
  Result := False;
  if TThread.GetTickCount64 - FWatch.PolledAt < cPollMs then
  begin
    Exit;
  end;
  FWatch.PolledAt := TThread.GetTickCount64;
  FVcs := FServices.Vcs.ForFolder(ExtractFileDir(FFileName), 0);
  if (FVcs <> nil) and (FVcs.Kind = TAtlasVcsKind.None) then
  begin
    FVcs := nil;
  end;
  Result := FVcs <> nil;
  if Result then
  begin
    FWatch.Marker := FVcs.ChangeMarker;
    FWatch.StagingMarker := FServices.Staging.Marker(FVcs);
    if not FileAge(FFileName, FWatch.DiskAge) then
    begin
      FWatch.DiskAge := 0;
    end;
    FHead.Want;
    FBlame.Wanted := True;
  end;
end;

procedure TAtlasLineWatch.Poll;
var
  mMarker: string;
  mAge: TDateTime;
begin
  FWatch.PolledAt := TThread.GetTickCount64;
  // Commit, Pull oder Wechsel des Branchs: Stand im Repository und Historie neu.
  mMarker := FVcs.ChangeMarker;
  if mMarker <> FWatch.Marker then
  begin
    FWatch.Marker := mMarker;
    FOrigins.Forget;
    FHead.Want;
    FBlame.Wanted := True;
  end;
  // git add, auch außerhalb der IDE: Was gestaged ist, zeigen die Marken anders.
  mMarker := FServices.Staging.Marker(FVcs);
  if mMarker <> FWatch.StagingMarker then
  begin
    FWatch.StagingMarker := mMarker;
    if FServices.Staging.Enabled then
    begin
      FHead.Want;
    end;
  end;
  // Fetch oder ein Commit auf dem Server: Die Basis kann sich bewegen, ohne dass sich die Arbeitskopie ändert.
  if FHead.Aged(FVcs.Kind, FWatch.PolledAt) then
  begin
    FHead.Want;
  end;
  // Gespeichert: blame liest die Platte.
  if not FileAge(FFileName, mAge) then
  begin
    mAge := 0;
  end;
  if mAge <> FWatch.DiskAge then
  begin
    FWatch.DiskAge := mAge;
    FBlame.Wanted := True;
  end;
  // Issues in der Zeilenhistorie eingeschaltet oder Tracker jetzt da (#1275): Nachrichten nachladen.
  if FServices.Plan.ReloadsForMessages(FBlame.Ok, FBlame.MessagesWanted, NeedsMessages) then
  begin
    FBlame.Wanted := True;
  end;
end;

procedure TAtlasLineWatch.Load(ABlameOn: Boolean);
begin
  if FHead.Due then
  begin
    FHead.Load(FVcs, FFileName, HeadLoaded);
  end;
  if ABlameOn and FBlame.Wanted and not FBlame.Busy then
  begin
    LoadBlame;
  end;
  if FServices.Plan.ComparesNow(FHead.Ok, FDiff.Busy, FText, FDiff.UsableText, FWatch.ChangedAt,
    TThread.GetTickCount64) then
  begin
    Compare;
  end;
end;

procedure TAtlasLineWatch.HeadLoaded;
begin
  FOrigins.Forget;
  FDiff.Expire;
  FDiff.Changes := nil;
  FDiff.Staged := nil;
  if not FHead.Ok and FDiff.Shown then
  begin
    FHooks.Repaint();
  end;
end;

procedure TAtlasLineWatch.LoadBlame;
var
  mVcs: IAtlasVersionControl;
  mFileName: string;
  mTurn: IAtlasLineTurn;
  mOutcome: TAtlasVcsOutcome;
  mBlame: TArray<TAtlasVcsBlameLine>;
  mDisk: TArray<string>;
  mWanted: Boolean;
  mLoader: TAtlasLineMessagesFunc;
  mMessages: TArray<TAtlasVcsRevisionMessage>;
begin
  FBlame.Wanted := False;
  FBlame.Busy := True;
  mVcs := FVcs;
  mFileName := FFileName;
  mTurn := FTurn;
  mOutcome := TAtlasVcsOutcome.Failed;
  mBlame := nil;
  mDisk := nil;
  // Ganze Nachrichten (#1275) nur, wenn die Issues in der Zeilenhistorie sie brauchen.
  mWanted := NeedsMessages;
  mLoader := nil;
  if mWanted and Assigned(FHooks.Loader) then
  begin
    mLoader := FHooks.Loader();
  end;
  mMessages := nil;
  if not FServices.Vcs.Run(
    procedure
    begin
      mOutcome := mVcs.Blame(mFileName, mBlame);
      if mOutcome = TAtlasVcsOutcome.Ok then
      begin
        mDisk := TTextLines.SplitLines(TAtlasTextFile.Load(mFileName).Text);
      end;
      if (mOutcome = TAtlasVcsOutcome.Ok) and Assigned(mLoader) then
      begin
        mMessages := mLoader(mVcs, mFileName, mBlame);
      end;
    end,
    procedure
    begin
      if mTurn.Valid then
      begin
        StoreBlame(mOutcome = TAtlasVcsOutcome.Ok, mBlame, mDisk, mWanted, mMessages);
      end;
    end) then
  begin
    FBlame.Busy := False;
  end;
end;

procedure TAtlasLineWatch.StoreBlame(AOk: Boolean; const ABlame: TArray<TAtlasVcsBlameLine>;
  const ADisk: TArray<string>; AWanted: Boolean; const AMessages: TArray<TAtlasVcsRevisionMessage>);
var
  mMessage: TAtlasVcsRevisionMessage;
begin
  FBlame.Busy := False;
  FBlame.Ok := AOk;
  FBlame.Lines := ABlame;
  FBlame.Disk := ADisk;
  FBlame.MessagesWanted := AWanted;
  FMessages.Clear;
  for mMessage in AMessages do
  begin
    FMessages.AddOrSetValue(mMessage.Revision, mMessage.Message);
  end;
  // Zuordnung Platte → Puffer beim nächsten Vergleich neu.
  FDiff.Expire;
  FBlame.DiskHunks := nil;
end;

procedure TAtlasLineWatch.Compare;
var
  mHead, mIndex, mDisk: TArray<string>;
  mText: string;
  mTurn: IAtlasLineTurn;
  mHasIndex: Boolean;
  mDone: TAtlasComparedLines;
  mHunks: TArray<TTextLineHunk>;
begin
  FDiff.Busy := True;
  mHead := FHead.Lines;
  mHasIndex := FHead.HasIndex;
  mIndex := FHead.IndexLines;
  mDisk := FBlame.Disk;
  mText := FText;
  mTurn := FTurn;
  mDone := Default(TAtlasComparedLines);
  mHunks := nil;
  if not FServices.Vcs.Run(
    procedure
    begin
      mDone := TAtlasLineComparer.Compute(mText, mHead, mIndex, mHasIndex);
      if mDisk <> nil then
      begin
        mHunks := TTextDiff.Hunks(mDisk, mDone.Lines);
      end;
    end,
    procedure
    begin
      if not mTurn.Valid then
      begin
        Exit;
      end;
      FDiff.Take(mDone);
      FBlame.DiskHunks := mHunks;
      FHooks.Repaint();
    end) then
  begin
    FDiff.Busy := False;
  end;
end;

procedure TAtlasLineWatch.Reset;
var
  mShown: Boolean;
begin
  NextTurn;
  mShown := FDiff.Shown;
  FFileName := '';
  FVcs := nil;
  FText := '';
  FWatch := Default(TWatch);
  FHead.Reset;
  FDiff := Default(TAtlasComparedLines);
  FBlame := Default(TBlame);
  FMessages.Clear;
  FOrigins.Forget;
  if mShown then
  begin
    FHooks.Repaint();
  end;
end;

procedure TAtlasLineWatch.Start(const AFileName, AText: string);
begin
  FFileName := AFileName;
  FText := AText;
  FWatch.ChangedAt := 0;
  FWatch.PolledAt := 0;
end;

function TAtlasLineWatch.Track(const AText: TFunc<string>; AGutterOn, ABlameOn: Boolean): Boolean;
var
  mText: string;
begin
  // Ohne Arbeitskopie bleibt FVcs leer und alles still.
  Result := False;
  if (FVcs = nil) and not Attach then
  begin
    Exit;
  end;
  mText := AText();
  Result := mText <> FText;
  if Result then
  begin
    FText := mText;
    FWatch.ChangedAt := TThread.GetTickCount64;
  end;
  if TThread.GetTickCount64 - FWatch.PolledAt >= cPollMs then
  begin
    Poll;
  end;
  if AGutterOn or ABlameOn then
  begin
    Load(ABlameOn);
  end;
end;

function TAtlasLineWatch.IsOf(const AFileName: string): Boolean;
begin
  Result := TPathKeys.Same(AFileName, FFileName);
end;

function TAtlasLineWatch.Fresh: Boolean;
begin
  Result := FServices.Plan.Fresh(FHead.Ok, FDiff.UsableText, FText, FDiff.Lines <> nil);
end;

function TAtlasLineWatch.Outdated: Boolean;
var
  mFileName, mText: string;
begin
  if not FHead.Ok then
  begin
    Result := FHead.Loading;
    Exit;
  end;
  Result := not FHooks.TopText(mFileName, mText) or not IsOf(mFileName) or
    not FServices.Plan.Fresh(True, FDiff.UsableText, mText, FDiff.Lines <> nil);
end;

function TAtlasLineWatch.Pending: Boolean;
begin
  Result := FHead.Ok and FDiff.Pending(FText);
end;

function TAtlasLineWatch.HeadOk: Boolean;
begin
  Result := FHead.Ok;
end;

function TAtlasLineWatch.OldTitle: string;
begin
  Result := FHead.Title;
end;

function TAtlasLineWatch.Base: string;
begin
  Result := FHead.Base;
end;

function TAtlasLineWatch.IsWorkingCopy: Boolean;
begin
  Result := FHead.IsWorkingCopy;
end;

procedure TAtlasLineWatch.ForgetMissingBase;
begin
  FHead.ForgetMissingBase;
end;

function TAtlasLineWatch.Stage(AChange: Integer; const ADone: TProc<TAtlasStageOutcome>): Boolean;
var
  mStaging: IAtlasLineStaging;
  mVcs: IAtlasVersionControl;
  mFileName: string;
  mDiff: TAtlasLineDiff;
  mDone: TProc<TAtlasStageOutcome>;
  mTurn: IAtlasLineTurn;
  mOutcome: TAtlasStageOutcome;
begin
  mStaging := FServices.Staging;
  mVcs := FVcs;
  mFileName := FFileName;
  mDiff := FDiff.Diff;
  mDone := ADone;
  mTurn := FTurn;
  mOutcome := TAtlasStageOutcome.Failed;
  Result := FServices.Vcs.Run(
    procedure
    begin
      mOutcome := mStaging.Stage(mVcs, mFileName, mDiff, AChange);
    end,
    procedure
    begin
      mDone(mOutcome);
      // Gleicher Abschnitt: Der Stand lebt noch und gilt für dieselbe Datei.
      if mTurn.Valid then
      begin
        FHead.Want;
      end;
    end);
end;

function TAtlasLineWatch.GetFileName: string;
begin
  Result := FFileName;
end;

function TAtlasLineWatch.GetCompared: TAtlasComparedLines;
begin
  Result := FDiff;
end;

function TAtlasLineWatch.GetChanges: TAtlasLineChangeList;
begin
  Result := FDiff.Changes;
end;

function TAtlasLineWatch.GetLines: TArray<string>;
begin
  Result := FDiff.Lines;
end;

function TAtlasLineWatch.BlameOk: Boolean;
begin
  Result := FBlame.Ok;
end;

function TAtlasLineWatch.BlameOn(ABufferLine: Integer; out AEntry: Integer; out AUnsaved: Boolean): Boolean;
var
  mDiskLine: Integer;
begin
  AEntry := -1;
  AUnsaved := False;
  Result := FBlame.Ok and (FBlame.Disk <> nil);
  if not Result then
  begin
    Exit;
  end;
  mDiskLine := TAtlasLineChanges.BlameLine(FBlame.DiskHunks, ABufferLine);
  AUnsaved := mDiskLine < 0;
  if not AUnsaved then
  begin
    AEntry := FServices.Plan.EntryOf(FBlame.Lines, mDiskLine);
    Result := AEntry >= 0;
  end;
end;

function TAtlasLineWatch.MessageOf(const AEntry: TAtlasVcsBlameLine): string;
begin
  if not FMessages.TryGetValue(AEntry.Revision, Result) then
  begin
    Result := AEntry.Summary;
  end;
end;

function TAtlasLineWatch.CommitOf(AEntry, ALine: Integer; const AChanged: TProc): TAtlasLineCommit;
var
  mAsk: TAtlasLineOriginAsk;
  mOrigin: TAtlasVcsLineOrigin;
begin
  Result.Entry := Entry(AEntry);
  Result.Message := MessageOf(Result.Entry);
  Result.Merge := '';
  mAsk.Vcs := FVcs;
  mAsk.FileName := FFileName;
  mAsk.Revision := Result.Entry.Revision;
  // Die Zeile im Stand der Arbeitskopie kennt nur ein Vergleich, der zum Puffer und zu dieser Basis gehört.
  mAsk.Line := -1;
  if Fresh and FHead.IsWorkingCopy then
  begin
    mAsk.Line := TAtlasLineChanges.OldLine(FDiff.Changes, ALine);
  end;
  if FOrigins.Find(mAsk, AChanged, mOrigin) then
  begin
    Result.Entry := TAtlasLineOrigins.EntryOf(Result.Entry, mOrigin);
    if mOrigin.Revision <> '' then
    begin
      Result.Message := mOrigin.Message;
    end;
    Result.Merge := mOrigin.Merge;
  end;
end;

function TAtlasLineWatch.HasEntry(AIndex: Integer): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex <= High(FBlame.Lines));
end;

function TAtlasLineWatch.Entry(AIndex: Integer): TAtlasVcsBlameLine;
begin
  Result := FBlame.Lines[AIndex];
end;

function TAtlasLineWatch.VcsKind: TAtlasVcsKind;
begin
  Result := TAtlasVcsKind.None;
  if FVcs <> nil then
  begin
    Result := FVcs.Kind;
  end;
end;

end.
