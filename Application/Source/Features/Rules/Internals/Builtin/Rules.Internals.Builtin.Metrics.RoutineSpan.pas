/// <summary>Regel metric-routine-span: Routine samt lokalen Routinen länger als der Grenzwert.</summary>
/// <remarks>
/// metric-routine-span (#4390, nur im Profil strict oder eingeschaltet): metric-method-length zählt lokale Routinen
/// nicht mit, eine Methode kann mit ihnen also beliebig lang werden. Diese Regel zählt Kopf bis end einschließlich der
/// lokalen Routinen (Codezeilen, Vorgabe 120) und meldet nur äußere Routinen, die lokale haben; ohne solche gilt
/// metric-method-length. Der Treffer liegt auf dem Namen im Kopf.
/// </remarks>
unit Rules.Internals.Builtin.Metrics.RoutineSpan;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry;

type
  /// <summary>Meldet Routinen, die samt ihren lokalen Routinen über dem Grenzwert liegen.</summary>
  TRoutineSpanRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Trägt metric-routine-span in ARegistry ein.</summary>
procedure RegisterRoutineSpanRules(const ARegistry: TRuleRegistry);

implementation

uses
  Atlas.Common.Severity.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Metrics.Calculator,
  Atlas.Common.Metrics.Contract,
  Atlas.Common.Metrics.Limits,
  Rules.Internals.Trees;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TRoutineSpanText = (Title, Message);

const
  cTexts: array[TRoutineSpanText] of TAtlasText = (
    (De: 'Routine samt lokalen Routinen länger als der Grenzwert';
     En: 'Routine including its local routines longer than the limit'),
    (De: 'Routine %s hat samt lokalen Routinen (%d) %d Codezeilen (Grenzwert %d); die lokalen Routinen in Methoden ' +
      'einer eigenen Klasse auslagern';
     En: 'Routine %s including its local routines (%d) has %d code lines (limit %d); move the local routines ' +
      'into methods of a class of their own'));

{$SCOPEDENUMS OFF}

{ TRoutineSpanRule }

function TRoutineSpanRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cRoutineSpanRuleId, TRuleSeverity.Hint, cTexts[TRoutineSpanText.Title].Text);
end;

procedure TRoutineSpanRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mLimit: Integer;
  mSpan: TRoutineSpan;
begin
  if AContext.Tree = nil then
  begin
    Exit;
  end;
  mLimit := TMetricSettings.LimitFromOptions(AContext.Options, cRoutineSpanLimit);
  for mSpan in TMetricsCalculator.RoutineSpans(AContext.Tree) do
  begin
    if (mSpan.LocalRoutines > 0) and (mSpan.Lines > mLimit) then
    begin
      AReport.Add(mSpan.NameRange, cTexts[TRoutineSpanText.Message].Fmt([mSpan.Name, mSpan.LocalRoutines, mSpan.Lines,
        mLimit]));
    end;
  end;
end;

procedure RegisterRoutineSpanRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TRoutineSpanRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Metrics.RoutineSpan', cTexts);

end.
