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
    /// <summary>Übernimmt den Stand AStand der Basis ABase im System AKind mit den Zeilen ALines.</summary>
    procedure Store(const AStand: TAtlasLineStand; const ALines: TArray<string>; const ABase: TAtlasVcsBase;
      AKind: TAtlasVcsKind);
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
    /// <summary>Liest den Stand von AFileName in der gewählten Basis und ruft danach ADone.</summary>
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
  Atlas.Text.Lines,
  Atlas.Plugin.Files.TextFile,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Captions;

var
  /// <summary>Jedes Lesen merkt sich den Lauf; nach Reset oder Freigabe verfällt sein Ergebnis.</summary>
  GRun: Integer;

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
  FWanted := False;
  FBusy := True;
  mVcs := AVcs;
  mFileName := AFileName;
  mDone := ADone;
  mRun := GRun;
  mComparison := FSources.Comparison;
  mBase := mComparison.Current;
  mMainBranch := mComparison.MainBranch;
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
      if mRun = GRun then
      begin
        Store(mStand, mLines, mBase, mVcs.Kind);
        mDone();
      end;
    end) then
  begin
    FBusy := False;
  end;
end;

procedure TAtlasLineHead.Store(const AStand: TAtlasLineStand; const ALines: TArray<string>;
  const ABase: TAtlasVcsBase; AKind: TAtlasVcsKind);
var
  mShown: TAtlasVcsBase;
  mMainBranch: string;
begin
  FBusy := False;
  // Nicht versioniert (oder git meldet einen Fehler): keine Marken.
  FOk := AStand.Outcome = TAtlasVcsOutcome.Ok;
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
end;

end.
