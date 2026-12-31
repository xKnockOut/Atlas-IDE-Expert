/// <summary>Text des Dialogs „Regel aus Beispiel“ ohne VCL: Trefferzeile, Stellen, Auswahlen und Hinweise.</summary>
/// <remarks>
/// Text des Dialogs „Regel aus Beispiel“ (#2609), ohne VCL: die Zeile mit der Trefferzahl zum Stand des Probelaufs
/// (läuft, Ergebnis, kein Projekt, Fehler), Beschriftung einer Stelle, Art und Schweregrad als Auswahl, der Hinweis bei
/// Überladungen und wohin der Eintrag geht. Der Dialog (Atlas.IDE.Rules.RuleFromExample.Hosting.Dialog) zeigt nur,
/// was hier steht.</remarks>
unit Atlas.IDE.Rules.RuleFromExample.Hosting.Summary;

interface

uses
  Atlas.IDE.Rules.RuleFromExample.Contract;

type
  TAtlasRuleDraftSummary = class
  public const
    /// <summary>Arten wie in der Option kind, in der Reihenfolge der Auswahl; '' = jede Art.</summary>
    cKinds: array[0..6] of string = ('', 'routine', 'type', 'constant', 'field', 'property', 'enumValue');
    /// <summary>Schweregrade wie in der Option severity, in der Reihenfolge der Auswahl.</summary>
    cSeverities: array[0..2] of string = ('error', 'warning', 'hint');
  public
    /// <summary>Zeilen über der Liste der Stellen: Trefferzahl, bei Treffern in der Baseline eine zweite; nach dem
    /// Abbruch keine.</summary>
    class function HitLines(const AHits: TAtlasRuleDraftHits): TArray<string>; static;
    /// <summary>Eine Stelle für die Liste: Datei, Zeile ab 1 und Meldung.</summary>
    class function SampleCaption(const ASample: TAtlasRuleDraftSample): string; static;
    /// <summary>Beschriftung der Auswahl der Arten zu AIndex (Index in cKinds).</summary>
    class function KindCaption(AIndex: Integer): string; static;
    /// <summary>Beschriftung des Schweregrads zu AIndex (Index in cSeverities).</summary>
    class function SeverityCaption(AIndex: Integer): string; static;
    /// <summary>Zeile über den Feldern: was im Code markiert war, mit der Unit, die es deklariert.</summary>
    class function MarkedLine(const AExample: TAtlasRuleExample): string; static;
    /// <summary>Hinweis, wenn der markierte Name mehrere Überladungen hat; sonst ''.</summary>
    class function OverloadsNote(const AExample: TAtlasRuleExample): string; static;
    /// <summary>Wohin der Eintrag geht: die Projektdatei, ohne Projekt die globale mit Hinweis.</summary>
    class function TargetNote(const ATarget: TAtlasRuleDraftTarget): string; static;
    /// <summary>Index in cKinds zu AKind; 0 (jede Art) bei unbekannter.</summary>
    class function KindIndex(const AKind: string): Integer; static;
    /// <summary>Index in cSeverities zu ASeverity; 1 (Warnung) bei unbekanntem.</summary>
    class function SeverityIndex(const ASeverity: string): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Rules.RuleFromExample.Hosting.Texts;

const
  cKindIds: array[0..6] of TAtlasRuleFromExampleDialogTextId = (TAtlasRuleFromExampleDialogTextId.KindAny,
    TAtlasRuleFromExampleDialogTextId.KindRoutine, TAtlasRuleFromExampleDialogTextId.KindType,
    TAtlasRuleFromExampleDialogTextId.KindConstant, TAtlasRuleFromExampleDialogTextId.KindField,
    TAtlasRuleFromExampleDialogTextId.KindProperty, TAtlasRuleFromExampleDialogTextId.KindEnumValue);
  cSeverityIds: array[0..2] of TAtlasRuleFromExampleDialogTextId = (TAtlasRuleFromExampleDialogTextId.SeverityError,
    TAtlasRuleFromExampleDialogTextId.SeverityWarning, TAtlasRuleFromExampleDialogTextId.SeverityHint);

function Fmt(AId: TAtlasRuleFromExampleDialogTextId; const AArgs: array of const): string;
begin
  Result := TAtlasRuleFromExampleDialogStrings.Fmt(AId, AArgs);
end;

/// <summary>Zeilen des vollständigen Ergebnisses.</summary>
function ResultLines(const AHits: TAtlasRuleDraftHits): TArray<string>;
begin
  if AHits.Findings = 0 then
  begin
    Result := [TAtlasRuleFromExampleDialogStrings.Text(TAtlasRuleFromExampleDialogTextId.HitsNone)];
  end
  else
  begin
    Result := [Fmt(TAtlasRuleFromExampleDialogTextId.Hits, [AHits.Findings, AHits.Files])];
  end;
  if AHits.InBaseline > 0 then
  begin
    Result := Result + [Fmt(TAtlasRuleFromExampleDialogTextId.HitsInBaseline, [AHits.InBaseline,
      AHits.Findings - AHits.InBaseline])];
  end;
end;

{ TAtlasRuleDraftSummary }

class function TAtlasRuleDraftSummary.HitLines(const AHits: TAtlasRuleDraftHits): TArray<string>;
begin
  Result := nil;
  case AHits.State of
    TAtlasRuleDraftState.Waiting, TAtlasRuleDraftState.Running:
      begin
        if AHits.Total > 0 then
        begin
          Result := [Fmt(TAtlasRuleFromExampleDialogTextId.Running, [AHits.Checked, AHits.Total])];
        end
        else
        begin
          Result := [TAtlasRuleFromExampleDialogStrings.Text(TAtlasRuleFromExampleDialogTextId.RunningFirst)];
        end;
      end;
    TAtlasRuleDraftState.Done:
      Result := ResultLines(AHits);
    TAtlasRuleDraftState.NoProject:
      Result := [TAtlasRuleFromExampleDialogStrings.Text(TAtlasRuleFromExampleDialogTextId.NoProject)];
    TAtlasRuleDraftState.Failed:
      Result := [Fmt(TAtlasRuleFromExampleDialogTextId.Failed, [AHits.Error])];
    TAtlasRuleDraftState.Cancelled:
      Result := nil;
  end;
end;

class function TAtlasRuleDraftSummary.SampleCaption(const ASample: TAtlasRuleDraftSample): string;
begin
  Result := Fmt(TAtlasRuleFromExampleDialogTextId.SampleLine, [ExtractFileName(ASample.FileName), ASample.Line + 1,
    ASample.Message]);
end;

class function TAtlasRuleDraftSummary.KindCaption(AIndex: Integer): string;
begin
  Result := TAtlasRuleFromExampleDialogStrings.Text(cKindIds[AIndex]);
end;

class function TAtlasRuleDraftSummary.SeverityCaption(AIndex: Integer): string;
begin
  Result := TAtlasRuleFromExampleDialogStrings.Text(cSeverityIds[AIndex]);
end;

class function TAtlasRuleDraftSummary.MarkedLine(const AExample: TAtlasRuleExample): string;
begin
  Result := TAtlasRuleFromExampleDialogStrings.Text(TAtlasRuleFromExampleDialogTextId.Marked) + ' ' +
    AExample.Written;
  if (AExample.DeclaringUnit <> '') and not SameText(AExample.DeclaringUnit, AExample.Written) then
  begin
    Result := Result + ' (' + AExample.DeclaringUnit + ')';
  end;
end;

class function TAtlasRuleDraftSummary.OverloadsNote(const AExample: TAtlasRuleExample): string;
begin
  Result := '';
  if (AExample.Kind = TAtlasRuleExampleKind.Symbol) and (AExample.Overloads > 1) then
  begin
    Result := Fmt(TAtlasRuleFromExampleDialogTextId.OverloadsNote, [AExample.Written, AExample.Overloads]);
  end;
end;

class function TAtlasRuleDraftSummary.TargetNote(const ATarget: TAtlasRuleDraftTarget): string;
begin
  if ATarget.IsGlobal then
  begin
    Result := Fmt(TAtlasRuleFromExampleDialogTextId.TargetGlobal, [ExtractFileName(ATarget.FileName)]);
  end
  else
  begin
    Result := Fmt(TAtlasRuleFromExampleDialogTextId.TargetProject, [ExtractFileName(ATarget.FileName)]);
  end;
end;

class function TAtlasRuleDraftSummary.KindIndex(const AKind: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := Low(cKinds) to High(cKinds) do
  begin
    if SameText(cKinds[mIndex], AKind) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := 0;
end;

class function TAtlasRuleDraftSummary.SeverityIndex(const ASeverity: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := Low(cSeverities) to High(cSeverities) do
  begin
    if SameText(cSeverities[mIndex], ASeverity) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := 1;
end;

end.
