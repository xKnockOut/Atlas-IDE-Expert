/// <summary>Stand der Datei im Editor in der Vergleichsbasis: im Hintergrund lesen, einmal melden, wenn es die Basis
/// nicht gibt.</summary>
/// <remarks>
/// Stand, mit dem die Änderungsmarken vergleichen (#507, #898): Want merkt das Laden vor, Load liest ihn über
/// IAtlasLineComparison im Hintergrund. Ein Ergebnis nach Reset, für eine andere Datei oder nach der Freigabe verfällt.
/// Gibt es die gewählte Basis nicht, gilt der letzte Stand der Arbeitskopie; gemeldet wird das einmal je Wahl
/// (BaseMissing), nicht bei jeder Datei. Gegenüber der Arbeitskopie liest Load unter Git auch die Datei im
/// Staging-Bereich mit (IndexLines), damit die Marken zeigen, was schon gestaged ist.
/// Die Texte zur Basis reicht das Hosting herein. Ohne VCL und Open Tools API. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Internals.Head;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.IDE.VersionControl.LineChanges.Contract.Comparison,
  Atlas.IDE.VersionControl.LineChanges.Contract.Staging,
  Atlas.IDE.VersionControl.LineChanges.Contract.Watch,
  Atlas.Plugin.Diagnostics.MainThread;

type
  /// <summary>AWork im Hintergrund, ADone danach im Hauptthread; False, wenn nichts gestartet wurde.</summary>
  TAtlasLineRun = reference to function(const AWork, ADone: TProc): Boolean;

  /// <summary>Was der Stand von außen braucht.</summary>
  TAtlasLineHeadSources = record
    /// <summary>Arbeit im Hintergrund.</summary>
    Run: TAtlasLineRun;
    /// <summary>Gewählte Vergleichsbasis und der Stand einer Datei darin.</summary>
    Comparison: IAtlasLineComparison;
    /// <summary>Staging-Bereich („Block stagen“, #898).</summary>
    Staging: IAtlasLineStaging;
    /// <summary>Meldung, wenn es die gewählte Basis nicht gibt; bekommt die Basis in Worten.</summary>
    BaseMissing: TProc<string>;
    /// <summary>Basis in Worten, für BaseMissing.</summary>
    BaseText: TAtlasLineBaseTextFunc;
    /// <summary>Titel des alten Stands zu einer Basis.</summary>
    OldTitle: TAtlasLineBaseTextFunc;
  end;

  /// <summary>Stand der beobachteten Datei in der Vergleichsbasis.</summary>
  TAtlasLineHead = class
  public const
    /// <summary>So oft liest Atlas unter Git einen Branch oder das Upstream neu: Ein Fetch oder ein Commit in einem
    /// anderen Arbeitsordner ändert die Marke der Arbeitskopie nicht.</summary>
    cGitRereadMs = 30000;
    /// <summary>Wie cGitRereadMs unter SVN; jedes Lesen fragt den Server.</summary>
    cSvnRereadMs = 300000;
  private type
    /// <summary>Was ein Lauf im Hintergrund gelesen hat.</summary>
    TRead = record
      Stand: TAtlasLineStand;
      Lines: TArray<string>;
      /// <summary>Steht die Datei im Staging-Bereich, mit diesen Zeilen?</summary>
      HasIndex: Boolean;
      IndexLines: TArray<string>;
    end;
  private
    FSources: TAtlasLineHeadSources;
    /// <summary>Gilt für die jetzige Datei; nach Reset oder Freigabe verfällt, was darauf wartet.</summary>
    FAlive: IAtlasRequestAlive;
    /// <summary>Basis, deren Fehlen schon gemeldet ist.</summary>
    FMissingBase: string;
    FLines: TArray<string>;
    FTitle: string;
    FBase: string;
    FOk: Boolean;
    FHasIndex: Boolean;
    FIndexLines: TArray<string>;
    FWanted: Boolean;
    FBusy: Boolean;
    /// <summary>Kann sich die gelesene Basis bewegen, ohne dass sich die Arbeitskopie ändert?</summary>
    FMoving: Boolean;
    FReadAt: UInt64;
    /// <summary>Übernimmt den Stand ARead der Basis ABase im System AKind; False, wenn sich nichts geändert hat.
    /// </summary>
    function Store(const ARead: TRead; const ABase: TAtlasVcsBase; AKind: TAtlasVcsKind): Boolean;
    /// <summary>Titel und Basis zum gelesenen Stand; meldet einmal, wenn es ABase nicht gibt.</summary>
    procedure StoreBase(AFallback: Boolean; const ABase: TAtlasVcsBase; AKind: TAtlasVcsKind);
  public
    /// <summary>Leerer Stand, der über ASources liest.</summary>
    constructor Create(const ASources: TAtlasLineHeadSources);
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>Vergisst den Stand; ein laufendes Ergebnis verfällt.</summary>
    procedure Reset;
    /// <summary>Merkt vor, dass der Stand neu gelesen werden muss.</summary>
    procedure Want;
    /// <summary>Ist Laden vorgemerkt und läuft gerade keins?</summary>
    function Due: Boolean;
    /// <summary>Ist das Laden vorgemerkt oder läuft es?</summary>
    function Loading: Boolean;
    /// <summary>Ist der Stand zur Zeit ANow (TThread.GetTickCount64) so alt, dass die Basis im System AKind sich
    /// inzwischen bewegt haben kann?</summary>
    function Aged(AKind: TAtlasVcsKind; ANow: UInt64): Boolean;
    /// <summary>Liest den Stand von AFileName in der gewählten Basis und ruft danach ADone, wenn er sich geändert
    /// hat.</summary>
    procedure Load(const AVcs: IAtlasVersionControl; const AFileName: string; const ADone: TProc);
    /// <summary>Gehört der Stand zum letzten Commit der Arbeitskopie (Git HEAD, SVN BASE)? False, solange keiner
    /// gelesen ist.</summary>
    function IsWorkingCopy: Boolean;
    /// <summary>Andere Basis gewählt: Fehlt auch sie, wird das wieder gemeldet.</summary>
    procedure ForgetMissingBase;
    /// <summary>Zeilen des Stands; leer, wenn die Datei in der Basis neu ist.</summary>
    property Lines: TArray<string> read FLines;
    /// <summary>Titel für den alten Stand einer Änderung, mit der Basis, wenn es nicht die Arbeitskopie ist.</summary>
    property Title: string read FTitle;
    /// <summary>Basis, zu der der Stand gehört, wie in editor.gitGutter.base; nach einem Rückfall die Arbeitskopie.
    /// </summary>
    property Base: string read FBase;
    /// <summary>Der Stand ist gelesen; False ohne Arbeitskopie oder bei einem Fehler (dann keine Marken).</summary>
    property Ok: Boolean read FOk;
    /// <summary>Steht die Datei im Staging-Bereich und ist „Block stagen“ eingeschaltet? Nur gegenüber der
    /// Arbeitskopie und nur unter Git.</summary>
    property HasIndex: Boolean read FHasIndex;
    /// <summary>Zeilen der Datei im Staging-Bereich; nur mit HasIndex.</summary>
    property IndexLines: TArray<string> read FIndexLines;
  end;

implementation

uses
  System.Classes,
  Atlas.Text.Lines,
  Atlas.Plugin.Files.TextFile;

const
  /// <summary>Basen, die sich bewegen, ohne dass sich die Arbeitskopie ändert.</summary>
  cMovingBases = [TAtlasVcsBaseKind.Upstream, TAtlasVcsBaseKind.Branch, TAtlasVcsBaseKind.BranchPoint];

/// <summary>Haben AFirst und ASecond dieselben Zeilen?</summary>
function SameLines(const AFirst, ASecond: TArray<string>): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(AFirst) = Length(ASecond);
  mIndex := 0;
  while Result and (mIndex < Length(AFirst)) do
  begin
    Result := AFirst[mIndex] = ASecond[mIndex];
    Inc(mIndex);
  end;
end;

/// <summary>Zeilen des Dateiinhalts AContent; ohne Inhalt keine, nicht eine leere.</summary>
function LinesOf(const AContent: TBytes): TArray<string>;
begin
  Result := nil;
  if AContent <> nil then
  begin
    Result := TTextLines.SplitLines(TAtlasTextFile.Decode(AContent).Text);
  end;
end;

{ TAtlasLineHead }

constructor TAtlasLineHead.Create(const ASources: TAtlasLineHeadSources);
begin
  inherited Create;
  FAlive := TAtlasRequestAlive.Create;
  FSources := ASources;
end;

destructor TAtlasLineHead.Destroy;
begin
  // Ergebnisse, die noch unterwegs sind, verfallen.
  FAlive.Kill;
  inherited Destroy;
end;

procedure TAtlasLineHead.Reset;
begin
  FAlive.Kill;
  FAlive := TAtlasRequestAlive.Create;
  FLines := nil;
  FTitle := '';
  FBase := '';
  FOk := False;
  FHasIndex := False;
  FIndexLines := nil;
  FWanted := False;
  FBusy := False;
  FMoving := False;
end;

function TAtlasLineHead.Aged(AKind: TAtlasVcsKind; ANow: UInt64): Boolean;
const
  cRereadMs: array[TAtlasVcsKind] of UInt64 = (High(UInt64), cGitRereadMs, cSvnRereadMs);
begin
  Result := FMoving and (ANow > FReadAt) and (ANow - FReadAt >= cRereadMs[AKind]);
end;

procedure TAtlasLineHead.Want;
begin
  FWanted := True;
end;

function TAtlasLineHead.Due: Boolean;
begin
  Result := FWanted and not FBusy;
end;

function TAtlasLineHead.Loading: Boolean;
begin
  Result := FWanted or FBusy;
end;

function TAtlasLineHead.IsWorkingCopy: Boolean;
begin
  Result := (FBase <> '') and (TAtlasVcsBase.FromText(FBase).Kind = TAtlasVcsBaseKind.WorkingCopy);
end;

procedure TAtlasLineHead.ForgetMissingBase;
begin
  FMissingBase := '';
end;

procedure TAtlasLineHead.Load(const AVcs: IAtlasVersionControl; const AFileName: string; const ADone: TProc);
var
  mVcs: IAtlasVersionControl;
  mFileName: string;
  mDone: TProc;
  mAlive: IAtlasRequestAlive;
  mSources: TAtlasLineHeadSources;
  mBase: TAtlasVcsBase;
  mMainBranch: string;
  mWithIndex: Boolean;
  mRead: TRead;
begin
  mVcs := AVcs;
  mFileName := AFileName;
  mDone := ADone;
  mAlive := FAlive;
  mSources := FSources;
  mBase := mSources.Comparison.Current;
  mMainBranch := mSources.Comparison.MainBranch;
  mWithIndex := mSources.Staging.Enabled;
  // Erst jetzt: Scheitert das Lesen der Wahl, bliebe der Stand sonst für immer beschäftigt.
  FWanted := False;
  FBusy := True;
  FMoving := mBase.Kind in cMovingBases;
  FReadAt := TThread.GetTickCount64;
  mRead := Default(TRead);
  mRead.Stand.Outcome := TAtlasVcsOutcome.Failed;
  if not FSources.Run(
    procedure
    var
      mStaged: TBytes;
    begin
      mRead.Stand := mSources.Comparison.Read(mVcs, mFileName, mBase, mMainBranch);
      mRead.Lines := LinesOf(mRead.Stand.Content);
      // Gibt es die gewählte Basis nicht, vergleichen die Marken ebenfalls mit der Arbeitskopie.
      mRead.HasIndex := mWithIndex and ((mBase.Kind = TAtlasVcsBaseKind.WorkingCopy) or mRead.Stand.Fallback) and
        (mRead.Stand.Outcome = TAtlasVcsOutcome.Ok) and
        mSources.Staging.StagedContent(mVcs, mFileName, mStaged);
      if mRead.HasIndex then
      begin
        mRead.IndexLines := LinesOf(mStaged);
      end;
    end,
    procedure
    begin
      // Gleicher Lauf: Das Objekt lebt noch und gilt für dieselbe Datei.
      if mAlive.Alive and Store(mRead, mBase, mVcs.Kind) then
      begin
        mDone();
      end;
    end) then
  begin
    FBusy := False;
  end;
end;

function TAtlasLineHead.Store(const ARead: TRead; const ABase: TAtlasVcsBase; AKind: TAtlasVcsKind): Boolean;
var
  mOk: Boolean;
  mTitle: string;
begin
  FBusy := False;
  // Nicht versioniert (oder git meldet einen Fehler): keine Marken.
  mOk := ARead.Stand.Outcome = TAtlasVcsOutcome.Ok;
  Result := (FOk <> mOk) or (FHasIndex <> ARead.HasIndex) or not SameLines(FLines, ARead.Lines) or
    not SameLines(FIndexLines, ARead.IndexLines);
  FOk := mOk;
  FLines := ARead.Lines;
  FHasIndex := ARead.HasIndex;
  FIndexLines := ARead.IndexLines;
  mTitle := FTitle;
  StoreBase(ARead.Stand.Fallback, ABase, AKind);
  Result := Result or (FTitle <> mTitle);
end;

procedure TAtlasLineHead.StoreBase(AFallback: Boolean; const ABase: TAtlasVcsBase; AKind: TAtlasVcsKind);
var
  mShown: TAtlasVcsBase;
  mMainBranch: string;
begin
  mShown := ABase;
  mMainBranch := FSources.Comparison.MainBranch;
  if AFallback then
  begin
    mShown := TAtlasVcsBase.Make(TAtlasVcsBaseKind.WorkingCopy, '');
    if ABase.ToText <> FMissingBase then
    begin
      FMissingBase := ABase.ToText;
      FSources.BaseMissing(FSources.BaseText(ABase, AKind, mMainBranch));
    end;
  end;
  FTitle := FSources.OldTitle(mShown, AKind, mMainBranch);
  FBase := mShown.ToText;
end;

end.
