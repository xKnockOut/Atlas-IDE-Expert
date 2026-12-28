unit Atlas.IDE.Rules.RuleFromExample.TestSupport;

// Gemeinsame Hilfen der Tests der Regel aus dem Code (#2609): die beiden Entwürfe, die Entwurf, Dialog und
// Befehl prüfen.

interface

uses
  Atlas.IDE.Rules.RuleFromExample.Contract;

/// <summary>Entwurf zu TThread.Queue(nil, ...) mit Ausnahme für den Hauptthread-Dienst.</summary>
function SymbolDraft: TAtlasRuleDraft;

/// <summary>Entwurf der Schicht, in der Vcl.Dialogs verboten ist.</summary>
function UsesDraft: TAtlasRuleDraft;

implementation

function SymbolDraft: TAtlasRuleDraft;
begin
  Result := Default(TAtlasRuleDraft);
  Result.Kind := TAtlasRuleExampleKind.Symbol;
  Result.Name := 'System.Classes.TThread.Queue';
  Result.SymbolKind := 'routine';
  Result.OnlyWithArgument := True;
  Result.FirstArgument := 'nil';
  Result.Units := 'Demo.UI.*; !Demo.Core.MainThread';
  Result.Message := 'Hauptthread-Dienst verwenden';
  Result.Replacement := 'TDemoMainThread.Queue';
  Result.Severity := 'error';
end;

function UsesDraft: TAtlasRuleDraft;
begin
  Result := Default(TAtlasRuleDraft);
  Result.Kind := TAtlasRuleExampleKind.UsedUnit;
  Result.Name := 'Vcl.Dialogs';
  Result.Units := 'Demo.Core.*';
  Result.Severity := 'warning';
end;

end.
