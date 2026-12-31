/// <summary>Fragt im Takt nach dem Branch der geöffneten Projektgruppe und meldet ihn dem Ablauf der
/// Arbeitssitzung.</summary>
/// <remarks>
/// Arbeitssitzung je Branch (#513): Der Zeitgeber der Shell ruft Tick. Jeder Takt nimmt zuerst den Stand des Editors
/// auf (Look) und fragt dann im Hintergrund nach dem Branch (TAtlasVcsWatch, #571; ohne Prozess, solange sich an den
/// Verwaltungsdaten nichts ändert). Die Antwort kommt an Found.
/// - Solange eine Antwort aussteht, ruht der Takt: Der aufgenommene Stand gehört so immer zur nächsten Antwort.
/// - Antwortet git bzw. svn nicht, erfährt der Ablauf nichts und behält seinen Stand.
/// - svn switch trägt den neuen Branch als Erstes ein und holt danach die Dateien. Einen anderen SVN-Branch meldet die
///   Beobachtung deshalb erst, wenn die Arbeitskopie nicht mehr gesperrt ist (IAtlasVcsSvnLock); bis dahin auch den
///   alten nicht.
/// - Ohne Arbeitskopie meldet der erste Takt das einmal; danach ruht er bis zur nächsten Projektgruppe oder bis Reset,
///   etwa nach geänderten Einstellungen der Versionsverwaltung.
/// Eine Antwort nach der Freigabe zählt nicht (Modulregel 3 in docs/Architektur.md). Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Sessions.Hosting.BranchWatch;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Switches;

type
  /// <summary>AWork im Hintergrund, danach ADone im Hauptthread; False, wenn nichts gestartet wurde.</summary>
  TAtlasBranchWatchRun = reference to function(const AWork, ADone: TProc): Boolean;
  /// <summary>Antwort zur Projektgruppe AGroup: Branch ABranch, '' ohne; AHasRepository: Gibt es eine
  /// Arbeitskopie?</summary>
  TAtlasBranchWatchFound = reference to procedure(const AGroup: string; AHasRepository: Boolean;
    const ABranch: string);

  /// <summary>Zugänge der Beobachtung zur IDE, zur Versionsverwaltung und zum Ablauf.</summary>
  TAtlasBranchWatchServices = record
    /// <summary>Datei der geöffneten Projektgruppe bzw. des Projekts; '' ohne.</summary>
    Group: TFunc<string>;
    /// <summary>Versionsverwaltung zu einem Ordner; nil, solange der Dienst noch nicht läuft.</summary>
    VcsFor: TFunc<string, IAtlasVersionControl>;
    /// <summary>Läuft im Hintergrund.</summary>
    Run: TAtlasBranchWatchRun;
    /// <summary>Vor jeder Frage: Stand des Editors zur Projektgruppe aufnehmen.</summary>
    Look: TProc<string>;
    /// <summary>Antwort auf die Frage.</summary>
    Found: TAtlasBranchWatchFound;
  end;

  /// <summary>Beobachtet den Branch der geöffneten Projektgruppe.</summary>
  TAtlasBranchSessionWatch = class
  private type
    /// <summary>Fragen an eine Arbeitskopie; lebt, bis auch die letzte Antwort da ist.</summary>
    TQuestion = class(TInterfacedObject)
    private
      FWatch: TAtlasVcsWatch;
      FOwner: TAtlasBranchSessionWatch;
      /// <summary>Name der zuletzt gemeldeten Sitzung (SessionNameOf); gilt nur mit FReported.</summary>
      FBranch: string;
      /// <summary>Ein Branch ist gemeldet.</summary>
      FReported: Boolean;
      /// <summary>Der letzte Check kennt den Branch, und die Dateien der Arbeitskopie gehören zu ihm.</summary>
      FSettled: Boolean;
      /// <summary>Ist die Arbeitskopie frei? Ohne Antwort von svn False, ohne SVN immer True.</summary>
      function Unlocked: Boolean;
    public
      /// <summary>Fragen von AOwner an die Versionsverwaltung AVcs.</summary>
      constructor Create(AOwner: TAtlasBranchSessionWatch; const AVcs: IAtlasVersionControl);
      /// <inheritdoc/>
      destructor Destroy; override;
      /// <summary>Fragt nach dem Branch; startet Prozesse und gehört in den Hintergrund.</summary>
      procedure Check;
      /// <summary>Beobachteter Stand.</summary>
      property Watch: TAtlasVcsWatch read FWatch;
      /// <summary>Der letzte Check hat einen Branch, den die Beobachtung melden darf.</summary>
      property Settled: Boolean read FSettled;
      /// <summary>Wer die Antwort bekommt; nil, wenn sie niemand mehr braucht.</summary>
      property Owner: TAtlasBranchSessionWatch read FOwner write FOwner;
    end;
  private
    FServices: TAtlasBranchWatchServices;
    FGroup: string;
    FQuestion: TQuestion;
    /// <summary>Hält FQuestion am Leben.</summary>
    FQuestionRef: IInterface;
    /// <summary>Zur Projektgruppe FGroup ist bekannt, ob es eine Arbeitskopie gibt.</summary>
    FExamined: Boolean;
    /// <summary>Eine Antwort steht aus.</summary>
    FBusy: Boolean;
    /// <summary>Vergisst die Arbeitskopie; ihre Antworten zählen nicht mehr.</summary>
    procedure Forget;
    /// <summary>Neue Projektgruppe AGroup: nimmt den Stand des Editors auf, sucht ihre Arbeitskopie und fragt nach dem
    /// Branch.</summary>
    procedure Examine(const AGroup: string);
    /// <summary>Fragt im Hintergrund nach dem Branch.</summary>
    procedure Ask;
    /// <summary>Die Antwort ist da.</summary>
    procedure Answered;
  public
    /// <summary>Beobachtung mit den Zugängen AServices; die erste Frage stellt Tick.</summary>
    constructor Create(const AServices: TAtlasBranchWatchServices);
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>Ein Takt.</summary>
    procedure Tick;
    /// <summary>Die Einstellungen der Versionsverwaltung haben sich geändert: Der nächste Takt sucht die Arbeitskopie
    /// der Projektgruppe neu. Die Projektgruppe selbst bleibt, der Ablauf behält seinen Stand.</summary>
    procedure Reset;
  end;

implementation

uses
  Atlas.Text.Uris;

/// <summary>Name der Sitzung zu AHead: Git der Branch, SVN der ganze Pfad im Repository. Der Branch allein nennt
/// branches/features/x und branches/features/y gleich.</summary>
function SessionNameOf(const AHead: TAtlasVcsHead): string;
begin
  Result := AHead.Branch;
  if AHead.Path <> '' then
  begin
    Result := TTextUris.PercentDecode(AHead.Path);
  end;
end;

{ TAtlasBranchSessionWatch.TQuestion }

constructor TAtlasBranchSessionWatch.TQuestion.Create(AOwner: TAtlasBranchSessionWatch;
  const AVcs: IAtlasVersionControl);
begin
  inherited Create;
  FOwner := AOwner;
  FWatch := TAtlasVcsWatch.Create(AVcs);
end;

destructor TAtlasBranchSessionWatch.TQuestion.Destroy;
begin
  FWatch.Free;
  inherited Destroy;
end;

function TAtlasBranchSessionWatch.TQuestion.Unlocked: Boolean;
var
  mLock: IAtlasVcsSvnLock;
  mLocked: Boolean;
begin
  Result := not Supports(FWatch.Vcs, IAtlasVcsSvnLock, mLock) or
    ((mLock.Locked(mLocked) = TAtlasVcsOutcome.Ok) and not mLocked);
end;

procedure TAtlasBranchSessionWatch.TQuestion.Check;
begin
  FWatch.Check;
  // Nach einem gescheiterten Aufruf nennt Head noch den alten Branch: Der Stand könnte schon zum neuen gehören.
  FSettled := FWatch.UpToDate and ((FReported and SameText(SessionNameOf(FWatch.Head), FBranch)) or Unlocked);
  if FSettled then
  begin
    FBranch := SessionNameOf(FWatch.Head);
    FReported := True;
  end;
end;

{ TAtlasBranchSessionWatch }

constructor TAtlasBranchSessionWatch.Create(const AServices: TAtlasBranchWatchServices);
begin
  inherited Create;
  FServices := AServices;
end;

destructor TAtlasBranchSessionWatch.Destroy;
begin
  Forget;
  inherited Destroy;
end;

procedure TAtlasBranchSessionWatch.Forget;
begin
  if FQuestion <> nil then
  begin
    FQuestion.Owner := nil;
  end;
  FQuestion := nil;
  FQuestionRef := nil;
  FBusy := False;
end;

procedure TAtlasBranchSessionWatch.Examine(const AGroup: string);
var
  mVcs: IAtlasVersionControl;
begin
  Forget;
  FGroup := AGroup;
  FExamined := AGroup = '';
  FServices.Look(AGroup);
  if FExamined then
  begin
    Exit;
  end;
  mVcs := FServices.VcsFor(ExtractFileDir(AGroup));
  FExamined := mVcs <> nil;
  if FExamined and (mVcs.Kind <> TAtlasVcsKind.None) then
  begin
    FQuestion := TQuestion.Create(Self, mVcs);
    FQuestionRef := FQuestion;
    Ask;
  end
  else if FExamined then
  begin
    FServices.Found(AGroup, False, '');
  end;
end;

procedure TAtlasBranchSessionWatch.Ask;
var
  mQuestion: TQuestion;
  mKeep: IInterface;
begin
  mQuestion := FQuestion;
  mKeep := FQuestionRef;
  FBusy := True;
  if not FServices.Run(
    procedure
    begin
      mQuestion.Check;
    end,
    procedure
    begin
      // mKeep hält die Frage, auch wenn die Beobachtung inzwischen freigegeben ist.
      if (mKeep <> nil) and (mQuestion.Owner <> nil) then
      begin
        mQuestion.Owner.Answered;
      end;
    end) then
  begin
    FBusy := False;
  end;
end;

procedure TAtlasBranchSessionWatch.Answered;
begin
  FBusy := False;
  if FQuestion.Settled then
  begin
    FServices.Found(FGroup, True, SessionNameOf(FQuestion.Watch.Head));
  end;
end;

procedure TAtlasBranchSessionWatch.Reset;
begin
  Forget;
  FExamined := False;
end;

procedure TAtlasBranchSessionWatch.Tick;
var
  mGroup: string;
begin
  if FBusy then
  begin
    Exit;
  end;
  mGroup := FServices.Group();
  if not SameText(mGroup, FGroup) or not FExamined then
  begin
    Examine(mGroup);
  end
  else if FQuestion <> nil then
  begin
    FServices.Look(FGroup);
    Ask;
  end;
end;

end.
