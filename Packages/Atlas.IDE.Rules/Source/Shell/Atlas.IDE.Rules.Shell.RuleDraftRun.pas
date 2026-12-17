/// <summary>Probelauf des Entwurfs von „Regel daraus …“ über die Regel-Vorschau.</summary>
/// <remarks>
/// Probelauf des Entwurfs von „Regel daraus …“ (#2609) über die Regel-Vorschau (#2602): Die beiden Features kennen sich
/// nicht (Hosted-Features importieren sich nie gegenseitig), diese Unit der Shell hängt den Lauf der Vorschau
/// (IAtlasRulePreviewRun) hinter die Schnittstelle des Entwurfs (IAtlasRuleDraftRun). Die Treffer des Entwurfs sind die
/// Treffer „mit der Einstellung der Vorschau“ (After): Der Eintrag der Probe enthält nur den Entwurf, die Treffer
/// gehören ihm allein.</remarks>
unit Atlas.IDE.Rules.Shell.RuleDraftRun;

interface

uses
  System.SysUtils,
  Atlas.IDE.Rules.RuleFromExample.Contract,
  Atlas.IDE.Rules.RulePreview.Contract;

type
  TAtlasRuleDraftRun = class(TInterfacedObject, IAtlasRuleDraftRun)
  private
    FRun: IAtlasRulePreviewRun;
    /// <inheritdoc/>
    function GetOutcome: TAtlasRuleDraftHits;
    /// <inheritdoc/>
    function GetOnChanged: TProc;
    /// <inheritdoc/>
    procedure SetOnChanged(const AValue: TProc);
  public
    /// <summary>Probelauf des Entwurfs hinter dem Lauf ARun der Vorschau.</summary>
    constructor Create(const ARun: IAtlasRulePreviewRun);
    /// <summary>Stand der Vorschau als Stand des Entwurfs.</summary>
    class function Hits(const AResult: TAtlasRulePreviewResult): TAtlasRuleDraftHits; static;
    /// <inheritdoc/>
    procedure Start;
    /// <inheritdoc/>
    procedure Cancel;
    /// <inheritdoc/>
    procedure Open(const ASample: TAtlasRuleDraftSample);
  end;

implementation

const
  cStates: array[TAtlasRulePreviewState] of TAtlasRuleDraftState = (TAtlasRuleDraftState.Waiting,
    TAtlasRuleDraftState.Running, TAtlasRuleDraftState.Done, TAtlasRuleDraftState.Cancelled,
    TAtlasRuleDraftState.Failed, TAtlasRuleDraftState.NoProject);

{ TAtlasRuleDraftRun }

constructor TAtlasRuleDraftRun.Create(const ARun: IAtlasRulePreviewRun);
begin
  inherited Create;
  FRun := ARun;
end;

class function TAtlasRuleDraftRun.Hits(const AResult: TAtlasRulePreviewResult): TAtlasRuleDraftHits;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasRuleDraftHits);
  Result.State := cStates[AResult.State];
  Result.Error := AResult.Error;
  Result.Total := AResult.Total;
  Result.Checked := AResult.Checked;
  Result.Findings := AResult.After.Findings;
  Result.Files := AResult.After.Files;
  Result.InBaseline := AResult.InBaseline;
  SetLength(Result.Samples, Length(AResult.Samples));
  for mIndex := 0 to High(AResult.Samples) do
  begin
    Result.Samples[mIndex].FileName := AResult.Samples[mIndex].FileName;
    Result.Samples[mIndex].Line := AResult.Samples[mIndex].Line;
    Result.Samples[mIndex].Character := AResult.Samples[mIndex].Character;
    Result.Samples[mIndex].Message := AResult.Samples[mIndex].Message;
  end;
end;

function TAtlasRuleDraftRun.GetOutcome: TAtlasRuleDraftHits;
begin
  Result := Hits(FRun.Outcome);
end;

function TAtlasRuleDraftRun.GetOnChanged: TProc;
begin
  Result := FRun.OnChanged;
end;

procedure TAtlasRuleDraftRun.SetOnChanged(const AValue: TProc);
begin
  // Der Hörer gehört dem Lauf der Vorschau: Mit nil lässt er ihn los.
  FRun.OnChanged := AValue;
end;

procedure TAtlasRuleDraftRun.Start;
begin
  FRun.Start;
end;

procedure TAtlasRuleDraftRun.Cancel;
begin
  FRun.Cancel;
end;

procedure TAtlasRuleDraftRun.Open(const ASample: TAtlasRuleDraftSample);
var
  mSample: TAtlasRulePreviewSample;
begin
  mSample := Default(TAtlasRulePreviewSample);
  mSample.FileName := ASample.FileName;
  mSample.Line := ASample.Line;
  mSample.Character := ASample.Character;
  mSample.Message := ASample.Message;
  FRun.Open(mSample);
end;

end.
