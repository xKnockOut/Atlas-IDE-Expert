/// <summary>Deutsche und englische Texte von „Bedingung beim Halt zerlegen“.</summary>
/// <remarks>
/// Texte des Fensters mit der zerlegten Bedingung (#3927), auf Deutsch und Englisch. Die Sprache bestimmt Base
/// (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ConditionBreakdownTexts;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.ConditionBreakdown;

{$SCOPEDENUMS ON}

type
  /// <summary>Kennungen der Texte; WindowName ist der Name des Fensters für Bildschirmleser.</summary>
  TAtlasConditionTextId = (ResultCaption, SelectorCaption, Open, NotNeeded, NotEvaluated, Evaluate, Unavailable,
    More, WindowName);

  /// <summary>Texte der zerlegten Bedingung.</summary>
  TAtlasConditionStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache.</summary>
    class function Text(AId: TAtlasConditionTextId): string; static;
    /// <summary>Alle Texte für IAtlasConditionBreakdown.Tree in der aktuellen Sprache.</summary>
    class function All: TAtlasConditionTexts; static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasConditionTextId] of string = (
    ('Ergebnis: %s',
     'Auswahl: %s',
     'offen',
     'nicht nötig',
     'Aufruf, nicht ausgewertet',
     'auswerten',
     'nicht verfügbar',
     '%d weitere Teile zeigen',
     'Bedingung am Halt'),
    ('Result: %s',
     'Selector: %s',
     'open',
     'not needed',
     'Call, not evaluated',
     'evaluate',
     'not available',
     'Show %d more parts',
     'Condition at the stop'));

{ TAtlasConditionStrings }

class function TAtlasConditionStrings.Text(AId: TAtlasConditionTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasConditionStrings.All: TAtlasConditionTexts;
begin
  Result.ResultCaption := Text(TAtlasConditionTextId.ResultCaption);
  Result.SelectorCaption := Text(TAtlasConditionTextId.SelectorCaption);
  Result.Open := Text(TAtlasConditionTextId.Open);
  Result.NotNeeded := Text(TAtlasConditionTextId.NotNeeded);
  Result.NotEvaluated := Text(TAtlasConditionTextId.NotEvaluated);
  Result.Evaluate := Text(TAtlasConditionTextId.Evaluate);
  Result.Unavailable := Text(TAtlasConditionTextId.Unavailable);
  Result.More := Text(TAtlasConditionTextId.More);
end;

end.
