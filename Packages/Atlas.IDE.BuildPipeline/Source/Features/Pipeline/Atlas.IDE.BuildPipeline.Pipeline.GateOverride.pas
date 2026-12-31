/// <summary>Einmaliges Übersteuern eines blockierten Builds: Frage statt nur Meldung, Erlaubnis für genau einen
/// Build.</summary>
/// <remarks>
/// Einmaliges Übersteuern eines blockierten Builds (#2639), ohne VCL und Open Tools API. Mit build.gate = block brechen
/// die Prüfung vor dem Compile (#529), der Release-Wächter (#533) und die Prüfung des SDKs (#2659, auch die der
/// Bereitstellung mit buildPipeline.deploymentCheck = block) einen Build ab. Statt nur der Meldung fragt Atlas den
/// Benutzer, nachdem die IDE den Compile abgebrochen hat: Grund eintragen und einmal trotzdem bauen, Befunde zeigen
/// oder abbrechen. Hier liegen die Entscheidungen, testbar ohne IDE:
/// - Offered: Die Frage gibt es nur für Builds des Benutzers (make, build, keine Hintergrundprüfung, kein Auftrag) und
///   nur mit build.gateOverride. Sie ersetzt das stille Übergehen binnen 10 Sekunden; ohne die Einstellung gilt es
///   weiter.
/// - Kinds*: die Befundarten mit Zahl, die häufigste zuerst, für Dialog und Vermerk.
/// - Entry: der Vermerk für die Projekt-Zusammenfassung (Abschnitt gate); der Grund ist Pflicht
///   (TAtlasProjectGate.ReasonValid).
/// - Grants: Der Neustart ist ein Build wie jeder andere; die Erlaubnis gilt für dieses eine Projekt, bis der Build
///   endet (oder nach cGrantMs verfällt) und lässt die Teilnehmer den Befund melden statt abbrechen. Das Gate bleibt
///   an, der nächste Build prüft wieder.
/// - Ticket: Die Frage wird beim Abbruch nur vorgemerkt und erst gestellt, wenn die IDE den Abbruch gemeldet hat
///   (CompileCancelled); im Compile-Ereignis selbst darf kein Dialog stehen.
/// - Repeat: Ohne build.gateOverride läuft ein zweiter Build mit denselben Befunden binnen 10 Sekunden (bewusst
///   übergangen); die Prüfung von SDK und Bereitstellung nutzt dafür TAtlasGateRepeat.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.GateOverride;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Gate,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Delivery,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.GateOverride;

type
  TAtlasGateOverride = class
  public
    /// <summary>Soll Atlas nach einem Abbruch fragen? Mit AEnabled (build.gateOverride) und nur für make und build
    /// des Benutzers.</summary>
    class function Offered(AEnabled: Boolean; const AProject: TAtlasCompileProject): Boolean; static;
    /// <summary>Befundarten der Prüfung vor dem Compile: je Regel eine mit Zahl, die häufigste zuerst; ein
    /// Treffer ohne Regel (Syntaxfehler) zählt als "syntax".</summary>
    class function KindsOfGate(const AFindings: TAtlasGateFindings): TArray<TAtlasProjectGateKind>; static;
    /// <summary>Befundarten des Release-Wächters: je Regel-ID eine mit Zahl.</summary>
    class function KindsOfRelease(const AFindings: TAtlasReleaseFindings): TArray<TAtlasProjectGateKind>; static;
    /// <summary>Befundarten der Prüfung von SDK und Bereitstellung: je Regel-ID eine mit Zahl.</summary>
    class function KindsOfDelivery(const AFindings: TAtlasDeliveryFindings): TArray<TAtlasProjectGateKind>; static;
    /// <summary>Die Frage für den Dialog.</summary>
    class function Ask(ASource: TAtlasGateOverrideSource; const AProject: TAtlasCompileProject; ACount: Integer;
      const AKinds: TArray<TAtlasProjectGateKind>): TAtlasGateOverrideAsk; static;
    /// <summary>Vermerk der Entscheidung für die Projekt-Zusammenfassung; der Grund steht in einer Zeile.</summary>
    class function Entry(ASource: TAtlasGateOverrideSource; AAtUtc: TDateTime; const ABranch, ACommit: string;
      const AKinds: TArray<TAtlasProjectGateKind>; const AReason: string): TAtlasProjectGateOverride; static;
  end;

  /// <summary>Das stille Übergehen binnen cRepeatMs: derselbe Befund zweimal hintereinander lässt den zweiten Build
  /// laufen. Ein Wert je Teilnehmer.</summary>
  TAtlasGateRepeat = record
  public const
    cRepeatMs = 10000;
  private
    FKey: string;
    FAt: Int64;
  public
    /// <summary>Darf der Build mit den Befunden AKey jetzt (ANowMs) trotz block laufen? Der erste Aufruf merkt sich
    /// den Befund und sagt nein, der zweite binnen cRepeatMs sagt ja und vergisst ihn wieder.</summary>
    function Passes(const AKey: string; ANowMs: Int64): Boolean;
  end;

  /// <summary>Erlaubnis, einen Build einmal trotz block durchzulassen, je Projekt. Die Teilnehmer der Prüfung und
  /// des Release-Wächters teilen eine Instanz.</summary>
  TAtlasGateOverrideGrants = class
  public const
    /// <summary>So lange gilt eine Erlaubnis, wenn der Neustart nicht zustande kommt.</summary>
    cGrantMs = 60000;
  private
    FClock: TAtlasClockFunc;
    /// <summary>Projekt (groß) -> Ende der Frist (ms).</summary>
    FUntil: TDictionary<string, Int64>;
  public
    /// <summary>AClock nil = Uhr des Systems (ms).</summary>
    constructor Create(const AClock: TAtlasClockFunc);
    destructor Destroy; override;
    /// <summary>Der nächste Build von AProjectFile darf trotz block laufen.</summary>
    procedure Grant(const AProjectFile: string);
    /// <summary>Gilt die Erlaubnis für AProjectFile noch?</summary>
    function Active(const AProjectFile: string): Boolean;
    /// <summary>Erlaubnis zurücknehmen (Build zu Ende, abgebrochen oder nicht gestartet).</summary>
    procedure Revoke(const AProjectFile: string);
  end;

  /// <summary>Die vorgemerkte Frage eines Teilnehmers: gestellt wird sie erst nach dem Abbruch.</summary>
  TAtlasGateOverrideTicket = record
    Pending: Boolean;
    Ask: TAtlasGateOverrideAsk;
    /// <summary>Frage vormerken (der Teilnehmer hat den Build gerade abgebrochen).</summary>
    procedure Put(const AAsk: TAtlasGateOverrideAsk);
    /// <summary>Nach dem Abbruch: stellt die Frage einmal, wenn sie zu AProject gehört und AProc da ist; danach
    /// ist nichts mehr vorgemerkt.</summary>
    procedure Deliver(const AProject: TAtlasCompileProject; const AProc: TAtlasGateOverrideAskProc);
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Plugin.Build.Contract;

const
  cSources: array[TAtlasGateOverrideSource] of string = ('gate', 'release', 'delivery');
  cSyntaxKind = 'syntax';

{ TAtlasGateOverride }

class function TAtlasGateOverride.Offered(AEnabled: Boolean; const AProject: TAtlasCompileProject): Boolean;
begin
  Result := AEnabled and not AProject.Background and (AProject.RequestedBy = '') and
    (AProject.Kind in [TAtlasCompileKind.Make, TAtlasCompileKind.Build]);
end;

/// <summary>Zählt die Regeln in ARules; die häufigste zuerst, bei Gleichstand nach Name.</summary>
function GroupRules(const ARules: TArray<string>): TArray<TAtlasProjectGateKind>;
var
  mRule: string;
  mIndex: Integer;
  mFound: Boolean;
begin
  Result := nil;
  for mRule in ARules do
  begin
    mFound := False;
    for mIndex := 0 to High(Result) do
    begin
      if SameText(Result[mIndex].Rule, mRule) then
      begin
        Inc(Result[mIndex].Count);
        mFound := True;
        Break;
      end;
    end;
    if not mFound then
    begin
      Result := Result + [TAtlasProjectGateKind.Create(mRule, 1)];
    end;
  end;
  TArray.Sort<TAtlasProjectGateKind>(Result, TComparer<TAtlasProjectGateKind>.Construct(
    function(const ALeft, ARight: TAtlasProjectGateKind): Integer
    begin
      Result := ARight.Count - ALeft.Count;
      if Result = 0 then
      begin
        Result := CompareText(ALeft.Rule, ARight.Rule);
      end;
    end));
end;

class function TAtlasGateOverride.KindsOfGate(const AFindings: TAtlasGateFindings): TArray<TAtlasProjectGateKind>;
var
  mRules: TArray<string>;
  mFinding: TAtlasGateFinding;
begin
  mRules := nil;
  for mFinding in AFindings do
  begin
    if mFinding.Problem.Code = '' then
    begin
      mRules := mRules + [cSyntaxKind];
    end
    else
    begin
      mRules := mRules + [mFinding.Problem.Code];
    end;
  end;
  Result := GroupRules(mRules);
end;

class function TAtlasGateOverride.KindsOfRelease(const AFindings: TAtlasReleaseFindings): TArray<TAtlasProjectGateKind>;
var
  mRules: TArray<string>;
  mFinding: TAtlasReleaseFinding;
begin
  mRules := nil;
  for mFinding in AFindings do
  begin
    mRules := mRules + [mFinding.Rule];
  end;
  Result := GroupRules(mRules);
end;

class function TAtlasGateOverride.KindsOfDelivery(const AFindings: TAtlasDeliveryFindings):
  TArray<TAtlasProjectGateKind>;
var
  mRules: TArray<string>;
  mFinding: TAtlasDeliveryFinding;
begin
  mRules := nil;
  for mFinding in AFindings do
  begin
    mRules := mRules + [mFinding.Rule];
  end;
  Result := GroupRules(mRules);
end;

class function TAtlasGateOverride.Ask(ASource: TAtlasGateOverrideSource; const AProject: TAtlasCompileProject;
  ACount: Integer; const AKinds: TArray<TAtlasProjectGateKind>): TAtlasGateOverrideAsk;
begin
  Result := Default(TAtlasGateOverrideAsk);
  Result.Source := ASource;
  Result.Project := AProject;
  Result.Count := ACount;
  Result.Kinds := AKinds;
end;

class function TAtlasGateOverride.Entry(ASource: TAtlasGateOverrideSource; AAtUtc: TDateTime;
  const ABranch, ACommit: string; const AKinds: TArray<TAtlasProjectGateKind>;
  const AReason: string): TAtlasProjectGateOverride;
begin
  Result := Default(TAtlasProjectGateOverride);
  Result.At := AAtUtc;
  Result.Source := cSources[ASource];
  Result.Branch := ABranch;
  Result.Commit := ACommit;
  Result.Kinds := AKinds;
  Result.Reason := TAtlasProjectGate.CleanReason(AReason);
end;

{ TAtlasGateRepeat }

function TAtlasGateRepeat.Passes(const AKey: string; ANowMs: Int64): Boolean;
begin
  Result := (AKey = FKey) and (ANowMs - FAt <= cRepeatMs);
  if Result then
  begin
    FKey := '';
  end
  else
  begin
    FKey := AKey;
    FAt := ANowMs;
  end;
end;

{ TAtlasGateOverrideGrants }

constructor TAtlasGateOverrideGrants.Create(const AClock: TAtlasClockFunc);
begin
  inherited Create;
  FClock := AClock;
  FUntil := TDictionary<string, Int64>.Create;
end;

destructor TAtlasGateOverrideGrants.Destroy;
begin
  FUntil.Free;
  inherited;
end;

procedure TAtlasGateOverrideGrants.Grant(const AProjectFile: string);
begin
  FUntil.AddOrSetValue(TPathKeys.KeyOf(AProjectFile), TAtlasClocks.Millis(FClock) + cGrantMs);
end;

function TAtlasGateOverrideGrants.Active(const AProjectFile: string): Boolean;
var
  mUntil: Int64;
begin
  Result := FUntil.TryGetValue(TPathKeys.KeyOf(AProjectFile), mUntil) and (TAtlasClocks.Millis(FClock) <= mUntil);
end;

procedure TAtlasGateOverrideGrants.Revoke(const AProjectFile: string);
begin
  FUntil.Remove(TPathKeys.KeyOf(AProjectFile));
end;

{ TAtlasGateOverrideTicket }

procedure TAtlasGateOverrideTicket.Put(const AAsk: TAtlasGateOverrideAsk);
begin
  Ask := AAsk;
  Pending := True;
end;

procedure TAtlasGateOverrideTicket.Deliver(const AProject: TAtlasCompileProject;
  const AProc: TAtlasGateOverrideAskProc);
var
  mAsk: TAtlasGateOverrideAsk;
begin
  if not Pending then
  begin
    Exit;
  end;
  Pending := False;
  mAsk := Ask;
  if Assigned(AProc) and TPathKeys.Same(mAsk.Project.FileName, AProject.FileName) then
  begin
    AProc(mAsk);
  end;
end;

end.
