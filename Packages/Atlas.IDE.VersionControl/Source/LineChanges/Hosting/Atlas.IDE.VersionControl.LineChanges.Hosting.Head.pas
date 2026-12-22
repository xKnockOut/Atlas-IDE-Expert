/// <summary>Stand der Datei im Editor in der Vergleichsbasis: im Hintergrund lesen, einmal melden, wenn es die Basis
/// nicht gibt.</summary>
/// <remarks>
/// Stand, mit dem die Änderungsmarken vergleichen (#507, #898): Want merkt das Laden vor, Load liest ihn über
/// IAtlasLineComparison im Hintergrund. Ein Ergebnis nach Reset, für eine andere Datei oder nach der Freigabe verfällt.
/// Gibt es die gewählte Basis nicht, gilt der letzte Stand der Arbeitskopie; gemeldet wird das einmal je Wahl
/// (BaseMissing), nicht bei jeder Datei. Ohne VCL und Open Tools API. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.Head;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.IDE.VersionControl.LineChanges.Contract.Comparison;

type
  /// <summary>AWork im Hintergrund, ADone danach im Hauptthread; False, wenn nichts gestartet wurde.</summary>
  TAtlasLineRun = reference to function(const AWork, ADone: TProc): Boolean;

  /// <summary>Was der Stand von außen braucht.</summary>
  TAtlasLineHeadSources = record
    /// <summary>Arbeit im Hintergrund.</summary>
    Run: TAtlasLineRun;
    /// <summary>Gewählte Vergleichsbasis und der Stand einer Datei darin.</summary>
    Comparison: IAtlasLineComparison;
    /// <summary>Meldung, wenn es die gewählte Basis nicht gibt; bekommt die Basis in Worten.</summary>
    BaseMissing: TProc<string>;
  end;

  /// <summary>Stand der beobachteten Datei in der Vergleichsbasis.</summary>
  TAtlasLineHead = class
  public const
    /// <summary>So oft liest Atlas unter Git einen Branch oder das Upstream neu: Ein Fetch oder ein Commit in einem
    /// anderen Arbeitsordner ändert die Marke der Arbeitskopie nicht.</summary>
    cGitRereadMs = 30000;
    /// <summary>Wie cGitRereadMs unter SVN; jedes Lesen fragt den Server.</summary>
    cSvnRereadMs = 300000;
  private
    FSources: TAtlasLineHeadSources;
    /// <summary>Basis, deren Fehlen schon gemeldet ist.</summary>
    FMissingBase: string;
    FLines: TArray<string>;
    FTitle: string;
    FBase: string;
    FOk: Boolean;
    FWanted: Boolean;
    FBusy: Boolean;
    /// <summary>Kann sich die gelesene Basis bewegen, ohne dass sich die Arbeitskopie ändert?</summary>
    FMoving: Boolean;
    FReadAt: UInt64;
    /// <summary>Übernimmt den Stand AStand der Basis ABase im System AKind mit den Zeilen ALines; False, wenn sich
    /// nichts geändert hat.</summary>
    function Store(const AStand: TAtlasLineStand; const ALines: TArray<string>; const ABase: TAtlasVcsBase;
      AKind: TAtlasVcsKind): Boolean;
  public
    /// <summary>Leerer Stand, der über ASources liest; ein früheres Ergebnis verfällt.</summary>
    constructor Create(const ASources: TAtlasLineHeadSources);
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>Vergisst den Stand; ein laufendes Ergebnis verfällt.</summary>
    procedure Reset;
    /// <summary>Merkt vor, dass der Stand neu gelesen werden muss.</summary>
    procedure Want;
    /// <summary>Ist Laden vorgemerkt und läuft gerade keins?</summary>
    function Due: Boolean;
    /// <summary>Ist der Stand zur Zeit ANow (TThread.GetTickCount64) so alt, dass die Basis im System AKind sich
    /// inzwischen bewegt haben kann?</summary>
    function Aged(AKind: TAtlasVcsKind; ANow: UInt64): Boolean;
    /// <summary>Liest den Stand von AFileName in der gewählten Basis und ruft danach ADone, wenn er sich geändert
    /// hat.</summary>
    procedure Load(const AVcs: IAtlasVersionControl; const AFileName: string; const ADone: TProc);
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
  end;

implementation

uses
  System.Classes,
  Atlas.Text.Lines,
  Atlas.Plugin.Files.TextFile,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Captions;

const
  /// <summary>Basen, die sich bewegen, ohne dass sich die Arbeitskopie ändert.</summary>
  cMovingBases = [TAtlasVcsBaseKind.Upstream, TAtlasVcsBaseKind.Branch, TAtlasVcsBaseKind.BranchPoint];

var
  /// <summary>Jedes Lesen merkt sich den Lauf; nach Reset oder Freigabe verfällt sein Ergebnis.</summary>
  GRun: Integer;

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

{ TAtlasLineHead }

constructor TAtlasLineHead.Create(const ASources: TAtlasLineHeadSources);
begin
  inherited Create;
  Inc(GRun);
  FSources := ASources;
end;

destructor TAtlasLineHead.Destroy;
begin
  // Ergebnisse, die noch unterwegs sind, verfallen.
  Inc(GRun);
  inherited Destroy;
end;

procedure TAtlasLineHead.Reset;
begin
  Inc(GRun);
  FLines := nil;
  FTitle := '';
  FBase := '';
  FOk := False;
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

procedure TAtlasLineHead.ForgetMissingBase;
begin
  FMissingBase := '';
end;

procedure TAtlasLineHead.Load(const AVcs: IAtlasVersionControl; const AFileName: string; const ADone: TProc);
var
  mVcs: IAtlasVersionControl;
  mFileName: string;
  mDone: TProc;
  mRun: Integer;
  mComparison: IAtlasLineComparison;
  mBase: TAtlasVcsBase;
  mMainBranch: string;
  mStand: TAtlasLineStand;
  mLines: TArray<string>;
begin
  mVcs := AVcs;
  mFileName := AFileName;
  mDone := ADone;
  mRun := GRun;
  mComparison := FSources.Comparison;
  mBase := mComparison.Current;
  mMainBranch := mComparison.MainBranch;
  // Erst jetzt: Scheitert das Lesen der Wahl, bliebe der Stand sonst für immer beschäftigt.
  FWanted := False;
  FBusy := True;
  FMoving := mBase.Kind in cMovingBases;
  FReadAt := TThread.GetTickCount64;
  mStand := Default(TAtlasLineStand);
  mStand.Outcome := TAtlasVcsOutcome.Failed;
  mLines := nil;
  if not FSources.Run(
    procedure
    begin
      mStand := mComparison.Read(mVcs, mFileName, mBase, mMainBranch);
      // Eine in der Basis neue Datei hat keine Zeilen, nicht eine leere.
      if mStand.Content <> nil then
      begin
        mLines := TTextLines.SplitLines(TAtlasTextFile.Decode(mStand.Content).Text);
      end;
    end,
    procedure
    begin
      // Gleicher Lauf: Das Objekt lebt noch und gilt für dieselbe Datei.
      if (mRun = GRun) and Store(mStand, mLines, mBase, mVcs.Kind) then
      begin
        mDone();
      end;
    end) then
  begin
    FBusy := False;
  end;
end;

function TAtlasLineHead.Store(const AStand: TAtlasLineStand; const ALines: TArray<string>;
  const ABase: TAtlasVcsBase; AKind: TAtlasVcsKind): Boolean;
var
  mShown: TAtlasVcsBase;
  mMainBranch: string;
  mWasOk: Boolean;
  mTitle: string;
begin
  FBusy := False;
  mWasOk := FOk;
  mTitle := FTitle;
  // Nicht versioniert (oder git meldet einen Fehler): keine Marken.
  FOk := AStand.Outcome = TAtlasVcsOutcome.Ok;
  Result := (FOk <> mWasOk) or not SameLines(FLines, ALines);
  FLines := ALines;
  mShown := ABase;
  mMainBranch := FSources.Comparison.MainBranch;
  if AStand.Fallback then
  begin
    mShown := TAtlasVcsBase.Make(TAtlasVcsBaseKind.WorkingCopy, '');
    if ABase.ToText <> FMissingBase then
    begin
      FMissingBase := ABase.ToText;
      FSources.BaseMissing(TAtlasLineChangesCaptions.BaseText(ABase, AKind, mMainBranch));
    end;
  end;
  FTitle := TAtlasLineChangesCaptions.OldTitle(mShown, AKind, mMainBranch);
  FBase := mShown.ToText;
  Result := Result or (FTitle <> mTitle);
end;

end.
