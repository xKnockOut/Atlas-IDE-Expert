/// <summary>Testhilfe: Stand der Änderungsmarken (IAtlasLineWatch) mit nachgestellter Arbeitskopie.</summary>
/// <remarks>
/// Eine Datei mit den Zeilen „a, b, c“ in Git, im Puffer „a, neu, c, d“. Die Arbeit im Hintergrund wartet, bis der Test
/// sie mit Step ausführt.</remarks>
unit Atlas.Tests.LineWatchFake;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.LineChanges.Contract.Comparison,
  Atlas.IDE.VersionControl.LineChanges.Contract.Staging,
  Atlas.IDE.VersionControl.LineChanges.Contract.Watch;

type
  /// <summary>Umgebung eines Stands; die Felder bestimmen, was die Arbeitskopie antwortet.</summary>
  TFakeLineWatch = class
  public
    /// <summary>Wartende Arbeit und ihr Ende im Hauptthread.</summary>
    Work, Done: TArray<TProc>;
    /// <summary>Startet nichts im Hintergrund.</summary>
    Refuse: Boolean;
    /// <summary>Keine Arbeitskopie um die Datei.</summary>
    Unversioned: Boolean;
    /// <summary>Beobachtete Datei auf der Platte.</summary>
    FileName: string;
    /// <summary>Text im Puffer.</summary>
    Text: string;
    /// <summary>Wie oft Track den Puffer gelesen hat.</summary>
    TextReads: Integer;
    /// <summary>Datei im oberen Editor; '' ohne Editor.</summary>
    TopFile: string;
    /// <summary>Marke der Arbeitskopie.</summary>
    Marker: string;
    /// <summary>Gewählte Vergleichsbasis.</summary>
    Base: string;
    /// <summary>Stand in der Vergleichsbasis.</summary>
    Stand: TAtlasLineStand;
    /// <summary>Wie oft der Stand gelesen wurde.</summary>
    StandReads: Integer;
    /// <summary>Inhalt im Staging-Bereich; nil ohne.</summary>
    Staged: TBytes;
    /// <summary>Ergebnis von „Block stagen“.</summary>
    StageOutcome: TAtlasStageOutcome;
    /// <summary>Zeilenhistorie der Datei.</summary>
    Blame: TArray<TAtlasVcsBlameLine>;
    /// <summary>Ergebnis von blame.</summary>
    BlameOutcome: TAtlasVcsOutcome;
    /// <summary>Ganze Nachricht zu jeder Revision; '' lädt keine.</summary>
    FullMessage: string;
    /// <summary>Antwort auf die Frage nach dem Commit hinter einem Merge.</summary>
    Origin: TAtlasVcsLineOrigin;
    /// <summary>So oft wurde der Editor neu gezeichnet.</summary>
    Repaints: Integer;
    /// <summary>Gemeldete fehlende Basen.</summary>
    Missing: TArray<string>;
    /// <summary>Umgebung mit einer Datei im Temp-Ordner.</summary>
    constructor Create;
    /// <summary>Löscht die Datei.</summary>
    destructor Destroy; override;
    /// <summary>Dienste des Stands nach den Feldern der Umgebung.</summary>
    function Services: TAtlasLineWatchServices;
    /// <summary>Haken des Stands: Texte des Hostings, Puffer und Nachrichten der Umgebung.</summary>
    function Hooks: TAtlasLineWatchHooks;
    /// <summary>Neuer Stand wie aus der Shell, mit den Texten des Hostings; beobachtet noch nichts.</summary>
    function NewWatch: IAtlasLineWatch;
    /// <summary>Neuer Stand, der die Datei schon verglichen und ihre Historie geladen hat.</summary>
    function Ready: IAtlasLineWatch;
    /// <summary>Beobachtet die Datei und lädt, bis nichts mehr aussteht.</summary>
    procedure Settle(const AWatch: IAtlasLineWatch);
    /// <summary>Ein Takt mit Marken und Historie.</summary>
    function Track(const AWatch: IAtlasLineWatch): Boolean;
    /// <summary>Reiht AWork und ADone ein.</summary>
    function Run(const AWork, ADone: TProc): Boolean;
    /// <summary>Führt die älteste Arbeit samt Ende aus.</summary>
    procedure Step;
    /// <summary>Führt alle wartende Arbeit aus.</summary>
    procedure StepAll;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Plugin.Editor.Contract,
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.VersionControl.Repository.Null,
  Atlas.IDE.Base.Core.VersionControl,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Captions,
  Atlas.IDE.VersionControl.LineChanges.Providers.Plan,
  Atlas.IDE.VersionControl.LineChanges.Providers.Watch;

type
  /// <summary>Arbeitskopie nach den Feldern der Umgebung.</summary>
  TFakeLineVcs = class(TAtlasNullVersionControl, IAtlasVersionControl, IAtlasVcsLineOrigin)
  private
    FOwner: TFakeLineWatch;
  public
    /// <summary>Antwortet nach AOwner.</summary>
    constructor Create(AOwner: TFakeLineWatch);
    /// <summary>Git.</summary>
    function Kind: TAtlasVcsKind;
    /// <summary>Marke der Umgebung.</summary>
    function ChangeMarker: string;
    /// <summary>Zeilenhistorie der Umgebung.</summary>
    function Blame(const AFileName: string; out ALines: TArray<TAtlasVcsBlameLine>): TAtlasVcsOutcome;
    /// <summary>Ursprung der Umgebung.</summary>
    function LineOrigin(const AFileName: string; ALine: Integer; const ARevision: string;
      out AOrigin: TAtlasVcsLineOrigin): TAtlasVcsOutcome;
  end;

  /// <summary>Dienst mit der Arbeitskopie und dem Hintergrund der Umgebung.</summary>
  TFakeLineService = class(TAtlasNullVcsService, IAtlasVcsService)
  private
    FOwner: TFakeLineWatch;
  public
    /// <summary>Antwortet nach AOwner.</summary>
    constructor Create(AOwner: TFakeLineWatch);
    /// <summary>Arbeitskopie der Umgebung; leere Umsetzung mit Unversioned.</summary>
    function ForFolder(const AFolder: string; ATimeoutMs: Cardinal): IAtlasVersionControl;
    /// <summary>Reiht die Arbeit bei der Umgebung ein.</summary>
    function Run(const AWork, ADone: TProc): Boolean;
  end;

  /// <summary>Vergleichsbasis und Staging-Bereich der Umgebung.</summary>
  TFakeLineSources = class(TInterfacedObject, IAtlasLineComparison, IAtlasLineStaging)
  private
    FOwner: TFakeLineWatch;
  public
    /// <summary>Antwortet nach AOwner.</summary>
    constructor Create(AOwner: TFakeLineWatch);
    /// <summary>Basis der Umgebung.</summary>
    function Current: TAtlasVcsBase;
    /// <summary>Hier nie gerufen.</summary>
    procedure Choose(const ABase: TAtlasVcsBase);
    /// <summary>Immer main.</summary>
    function MainBranch: string;
    /// <summary>Stand der Umgebung.</summary>
    function Read(const AVcs: IAtlasVersionControl; const AFileName: string; const ABase: TAtlasVcsBase;
      const AMainBranch: string): TAtlasLineStand;
    /// <summary>Immer eingeschaltet.</summary>
    function Enabled: Boolean;
    /// <summary>Immer gleich.</summary>
    function Marker(const AVcs: IAtlasVersionControl): string;
    /// <summary>Staging-Bereich der Umgebung.</summary>
    function StagedContent(const AVcs: IAtlasVersionControl; const AFileName: string; out AContent: TBytes): Boolean;
    /// <summary>Ergebnis der Umgebung.</summary>
    function Stage(const AVcs: IAtlasVersionControl; const AFileName: string; const ADiff: TAtlasLineDiff;
      AChange: Integer): TAtlasStageOutcome;
  end;

{ TFakeLineVcs }

constructor TFakeLineVcs.Create(AOwner: TFakeLineWatch);
begin
  inherited Create;
  FOwner := AOwner;
end;

function TFakeLineVcs.Kind: TAtlasVcsKind;
begin
  Result := TAtlasVcsKind.Git;
end;

function TFakeLineVcs.ChangeMarker: string;
begin
  Result := FOwner.Marker;
end;

function TFakeLineVcs.Blame(const AFileName: string; out ALines: TArray<TAtlasVcsBlameLine>): TAtlasVcsOutcome;
begin
  ALines := FOwner.Blame;
  Result := FOwner.BlameOutcome;
end;

function TFakeLineVcs.LineOrigin(const AFileName: string; ALine: Integer; const ARevision: string;
  out AOrigin: TAtlasVcsLineOrigin): TAtlasVcsOutcome;
begin
  AOrigin := FOwner.Origin;
  Result := TAtlasVcsOutcome.Ok;
end;

{ TFakeLineService }

constructor TFakeLineService.Create(AOwner: TFakeLineWatch);
begin
  inherited Create;
  FOwner := AOwner;
end;

function TFakeLineService.ForFolder(const AFolder: string; ATimeoutMs: Cardinal): IAtlasVersionControl;
begin
  if FOwner.Unversioned then
  begin
    Result := TAtlasNullVersionControl.Create;
  end
  else
  begin
    Result := TFakeLineVcs.Create(FOwner);
  end;
end;

function TFakeLineService.Run(const AWork, ADone: TProc): Boolean;
begin
  Result := FOwner.Run(AWork, ADone);
end;

{ TFakeLineSources }

constructor TFakeLineSources.Create(AOwner: TFakeLineWatch);
begin
  inherited Create;
  FOwner := AOwner;
end;

function TFakeLineSources.Current: TAtlasVcsBase;
begin
  Result := TAtlasVcsBase.FromText(FOwner.Base);
end;

procedure TFakeLineSources.Choose(const ABase: TAtlasVcsBase);
begin
  FOwner.Base := ABase.ToText;
end;

function TFakeLineSources.MainBranch: string;
begin
  Result := 'main';
end;

function TFakeLineSources.Read(const AVcs: IAtlasVersionControl; const AFileName: string; const ABase: TAtlasVcsBase;
  const AMainBranch: string): TAtlasLineStand;
begin
  Inc(FOwner.StandReads);
  Result := FOwner.Stand;
end;

function TFakeLineSources.Enabled: Boolean;
begin
  Result := True;
end;

function TFakeLineSources.Marker(const AVcs: IAtlasVersionControl): string;
begin
  Result := '';
end;

function TFakeLineSources.StagedContent(const AVcs: IAtlasVersionControl; const AFileName: string;
  out AContent: TBytes): Boolean;
begin
  AContent := FOwner.Staged;
  Result := AContent <> nil;
end;

function TFakeLineSources.Stage(const AVcs: IAtlasVersionControl; const AFileName: string; const ADiff: TAtlasLineDiff;
  AChange: Integer): TAtlasStageOutcome;
begin
  Result := FOwner.StageOutcome;
end;

/// <summary>Eintrag von blame zu Zeile ALine (1-basiert).</summary>
function BlameLine(ALine: Integer; const ARevision, ASummary: string): TAtlasVcsBlameLine;
begin
  Result := Default(TAtlasVcsBlameLine);
  Result.Line := ALine;
  Result.Revision := ARevision;
  Result.Author := 'Eva';
  Result.Date := Now;
  Result.Summary := ASummary;
end;

{ TFakeLineWatch }

constructor TFakeLineWatch.Create;
begin
  inherited Create;
  FileName := TPath.Combine(TPath.GetTempPath, TGUID.NewGuid.ToString + '.pas');
  TFile.WriteAllText(FileName, 'a'#10'b'#10'c', TEncoding.UTF8);
  Text := 'a'#10'neu'#10'c'#10'd';
  TopFile := FileName;
  Base := 'workingCopy';
  Marker := 'HEAD1';
  Stand.Outcome := TAtlasVcsOutcome.Ok;
  Stand.Content := TEncoding.UTF8.GetBytes('a'#10'b'#10'c');
  Staged := TEncoding.UTF8.GetBytes('a'#10'neu'#10'c');
  StageOutcome := TAtlasStageOutcome.Staged;
  BlameOutcome := TAtlasVcsOutcome.Ok;
  Blame := TArray<TAtlasVcsBlameLine>.Create(BlameLine(1, 'abc1', 'Anfang'), BlameLine(2, 'abc2', 'Mitte'),
    BlameLine(3, '', ''));
end;

destructor TFakeLineWatch.Destroy;
begin
  if FileExists(FileName) then
  begin
    TFile.Delete(FileName);
  end;
  inherited Destroy;
end;

function TFakeLineWatch.Services: TAtlasLineWatchServices;
var
  mSources: TFakeLineSources;
begin
  mSources := TFakeLineSources.Create(Self);
  Result.Comparison := mSources;
  Result.Staging := mSources;
  Result.Plan := TAtlasLineChangesPlanProvider.Create;
  Result.Vcs := TFakeLineService.Create(Self);
end;

function TFakeLineWatch.Hooks: TAtlasLineWatchHooks;
begin
  Result.OldTitle :=
    function(const ABase: TAtlasVcsBase; AKind: TAtlasVcsKind; const AMainBranch: string): string
    begin
      Result := TAtlasLineChangesCaptions.OldTitle(ABase, AKind, AMainBranch);
    end;
  Result.BaseText :=
    function(const ABase: TAtlasVcsBase; AKind: TAtlasVcsKind; const AMainBranch: string): string
    begin
      Result := TAtlasLineChangesCaptions.BaseText(ABase, AKind, AMainBranch);
    end;
  Result.BaseMissing :=
    procedure(ABase: string)
    begin
      Missing := Missing + TArray<string>.Create(ABase);
    end;
  Result.Repaint :=
    procedure
    begin
      Inc(Repaints);
    end;
  Result.TopText :=
    function(out AFileName, AText: string): Boolean
    begin
      AFileName := TopFile;
      AText := Text;
      Result := TopFile <> '';
    end;
  Result.Wanted :=
    function: Boolean
    begin
      Result := FullMessage <> '';
    end;
  Result.Loader :=
    function: TAtlasLineMessagesFunc
    begin
      Result :=
        function(const AVcs: IAtlasVersionControl; const AFileName: string;
          const ALines: TArray<TAtlasVcsBlameLine>): TArray<TAtlasVcsRevisionMessage>
        begin
          Result := nil;
          SetLength(Result, 1);
          Result[0].Revision := ALines[0].Revision;
          Result[0].Message := FullMessage;
        end;
    end;
end;

function TFakeLineWatch.NewWatch: IAtlasLineWatch;
begin
  Result := TAtlasLineWatch.Create(Services, Hooks);
end;

function TFakeLineWatch.Ready: IAtlasLineWatch;
begin
  Result := NewWatch;
  Settle(Result);
end;

procedure TFakeLineWatch.Settle(const AWatch: IAtlasLineWatch);
begin
  AWatch.Start(FileName, Text);
  Track(AWatch);
  // Erst Stand und blame, danach der Vergleich.
  StepAll;
  Track(AWatch);
  StepAll;
end;

function TFakeLineWatch.Track(const AWatch: IAtlasLineWatch): Boolean;
begin
  Result := AWatch.Track(
    function: string
    begin
      Inc(TextReads);
      Result := Text;
    end, True, True);
end;

function TFakeLineWatch.Run(const AWork, ADone: TProc): Boolean;
var
  mCount: Integer;
begin
  Result := not Refuse;
  if Result then
  begin
    mCount := Length(Work);
    SetLength(Work, mCount + 1);
    SetLength(Done, mCount + 1);
    Work[mCount] := AWork;
    Done[mCount] := ADone;
  end;
end;

procedure TFakeLineWatch.Step;
var
  mWork, mDone: TProc;
begin
  mWork := Work[0];
  mDone := Done[0];
  Delete(Work, 0, 1);
  Delete(Done, 0, 1);
  mWork();
  mDone();
end;

procedure TFakeLineWatch.StepAll;
begin
  while Length(Work) > 0 do
  begin
    Step;
  end;
end;

end.
