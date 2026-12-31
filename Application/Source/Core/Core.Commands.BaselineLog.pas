/// <summary>Protokollzeilen der Befehle zu Baseline und Regeln über das ganze Projekt.</summary>
/// <remarks>Host-Rolle Core: Die Zeilen nennen nur Zahlen und Regeln, keine Pfade oder Namen.</remarks>
unit Core.Commands.BaselineLog;

interface

uses
  System.JSON;

// AElapsedMs ist die Dauer in ms.

/// <summary>Zeile zu „Baseline aktualisieren (#97)“ aus der Antwort AAnswer.</summary>
function BaselineLine(AAnswer: TJSONObject; AElapsedMs: Int64): string;
/// <summary>Zeile zu „Vorschau der Sammelkorrektur (#1352)“ aus der Antwort AAnswer.</summary>
function BulkFixLine(AAnswer: TJSONObject; AElapsedMs: Int64): string;
/// <summary>Zeile zu „veraltete Aufrufe (#568)“ aus der Antwort AAnswer.</summary>
function DeprecatedUsagesLine(AAnswer: TJSONObject; AElapsedMs: Int64): string;
/// <summary>Zeile zu „Probelauf einer Regel (#2602)“ aus der Antwort AAnswer.</summary>
function RulePreviewLine(AAnswer: TJSONObject; AElapsedMs: Int64): string;
/// <summary>Zeile zu „Baseline für eine Regel (#2602)“ aus der Antwort AAnswer.</summary>
function RuleBaselineLine(AAnswer: TJSONObject; AElapsedMs: Int64): string;
/// <summary>Zeile zu „Compilermeldungen in die Baseline (#530)“ aus der Antwort AAnswer.</summary>
function CompilerBaselineLine(AAnswer: TJSONObject; AElapsedMs: Int64): string;
/// <summary>Zeile zu „Auftrag für KI-Assistenten (#2570)“ aus der Antwort AAnswer.</summary>
function FindingsPromptLine(AAnswer: TJSONObject; AElapsedMs: Int64): string;
/// <summary>Zeile zu „Minimalfall zu einem Fehlalarm (#2604)“ aus der Antwort AAnswer.</summary>
function MinimalCaseLine(AAnswer: TJSONObject; AElapsedMs: Int64): string;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json;

type
{$SCOPEDENUMS ON}
  TBaselineLogText = (MinimalCaseDone);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TBaselineLogText] of TAtlasText = (
    (De: 'Minimalfall berechnet: %d von %d Zeilen, %d Prüfungen, %d ms';
     En: 'Minimal case built: %d of %d lines, %d checks, %d ms'));

function BaselineLine(AAnswer: TJSONObject; AElapsedMs: Int64): string;
begin
  // Prüft das ganze Projekt: In großen Altprojekten dauert das.
  Result := Format('Baseline aktualisiert: %d Treffer, %d Dateien geprüft (%d neu, %d entfernt, %d ohne Datei), %d ms',
    [AAnswer.GetValue<Integer>('total', -1), AAnswer.GetValue<Integer>('files', -1),
    AAnswer.GetValue<Integer>('added', -1), AAnswer.GetValue<Integer>('removed', -1),
    AAnswer.GetValue<Integer>('orphaned.count', -1), AElapsedMs]);
end;

function BulkFixLine(AAnswer: TJSONObject; AElapsedMs: Int64): string;
var
  mSummary: string;
begin
  // Nur die Vorschau; geschrieben wird im Plugin.
  mSummary := AAnswer.GetValue<string>('summary', '');
  if Pos(sLineBreak, mSummary) > 0 then
  begin
    mSummary := Copy(mSummary, 1, Pos(sLineBreak, mSummary) - 1);
  end;
  Result := Format('Sammelkorrektur berechnet (%s), %d ms', [mSummary, AElapsedMs]);
end;

function DeprecatedUsagesLine(AAnswer: TJSONObject; AElapsedMs: Int64): string;
begin
  Result := Format('Veraltete Aufrufe berechnet: %d Dateien, %d Gruppen, %d ms',
    [AAnswer.GetValue<Integer>('files', -1), Length(TJsonRead.Objects(AAnswer, 'groups')), AElapsedMs]);
end;

function RulePreviewLine(AAnswer: TJSONObject; AElapsedMs: Int64): string;
begin
  Result := Format('Probelauf einer Regel: %d von %d Dateien, %d Treffer, %d ms', // german-ok: Diagnoseprotokoll
    [AAnswer.GetValue<Integer>('next', -1), AAnswer.GetValue<Integer>('total', -1),
    AAnswer.GetValue<Integer>('after.findings', -1), AElapsedMs]);
end;

function RuleBaselineLine(AAnswer: TJSONObject; AElapsedMs: Int64): string;
begin
  Result := Format(
    'Baseline für eine Regel: %d Einträge (%d neu, %d entfernt), %d ms', // german-ok: Diagnoseprotokoll
    [AAnswer.GetValue<Integer>('total', -1), AAnswer.GetValue<Integer>('added', -1),
    AAnswer.GetValue<Integer>('removed', -1), AElapsedMs]);
end;

function CompilerBaselineLine(AAnswer: TJSONObject; AElapsedMs: Int64): string;
begin
  Result := Format('Compilermeldungen in die Baseline: %d Einträge (%d neu, %d entfernt), %d ms',
    [AAnswer.GetValue<Integer>('total', -1), AAnswer.GetValue<Integer>('added', -1),
    AAnswer.GetValue<Integer>('removed', -1), AElapsedMs]);
end;

function FindingsPromptLine(AAnswer: TJSONObject; AElapsedMs: Int64): string;
begin
  Result := Format('Auftrag aus %d Befunden erzeugt, %d ms', [AAnswer.GetValue<Integer>('count', -1), AElapsedMs]);
end;

function MinimalCaseLine(AAnswer: TJSONObject; AElapsedMs: Int64): string;
begin
  // Der Fall mit dem Quelltext steht allein in der Antwort an das Plugin.
  Result := cTexts[TBaselineLogText.MinimalCaseDone].Fmt([AAnswer.GetValue<Integer>('lines', -1),
    AAnswer.GetValue<Integer>('originalLines', -1), AAnswer.GetValue<Integer>('checks', -1), Integer(AElapsedMs)]);
end;

initialization
  TAtlasTextTables.Add('Core.Commands.BaselineLog', cTexts);

end.
