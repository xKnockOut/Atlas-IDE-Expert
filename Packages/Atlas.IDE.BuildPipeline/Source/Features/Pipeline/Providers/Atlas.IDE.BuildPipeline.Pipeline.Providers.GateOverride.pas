/// <summary>Erlaubnisse zum einmaligen Übersteuern eines blockierten Builds (#2639).</summary>
/// <remarks>Der Neustart ist ein Build wie jeder andere; die Erlaubnis gilt für dieses eine Projekt, bis der Build
/// endet (oder nach cGrantMs verfällt), und lässt die Teilnehmer den Befund melden statt abbrechen. Das Gate bleibt an,
/// der nächste Build prüft wieder. Wann Atlas fragt und was im Vermerk steht, entscheidet
/// Atlas.IDE.BuildPipeline.Pipeline.Internals.GateOverride.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Providers.GateOverride;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.GateOverride;

type
  /// <summary>Erlaubnis, einen Build einmal trotz block durchzulassen, je Projekt. Die Teilnehmer der Prüfung und
  /// des Release-Wächters teilen eine Instanz.</summary>
  TAtlasGateOverrideGrants = class(TInterfacedObject, IAtlasGateOverrideGrants)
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
    /// <summary>Vermerk der Entscheidung für die Projekt-Zusammenfassung; der Grund steht in einer Zeile.</summary>
    function Entry(ASource: TAtlasGateOverrideSource; AAtUtc: TDateTime; const ABranch, ACommit: string;
      const AKinds: TArray<TAtlasProjectGateKind>; const AReason: string): TAtlasProjectGateOverride;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.IDE.BuildPipeline.Pipeline.Internals.GateOverride;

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

function TAtlasGateOverrideGrants.Entry(ASource: TAtlasGateOverrideSource; AAtUtc: TDateTime;
  const ABranch, ACommit: string; const AKinds: TArray<TAtlasProjectGateKind>;
  const AReason: string): TAtlasProjectGateOverride;
begin
  Result := TAtlasGateOverride.Entry(ASource, AAtUtc, ABranch, ACommit, AKinds, AReason);
end;

end.
