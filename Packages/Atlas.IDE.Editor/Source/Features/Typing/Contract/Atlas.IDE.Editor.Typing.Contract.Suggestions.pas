/// <summary>Vertrag der Vorschläge beim Tippen: Werte der Einstellungen suggestions.*.</summary>
/// <remarks>
/// Werte der Einstellungen suggestions.*, die die Anbieter des Schattentexts (Adapters) brauchen; gelesen und
/// geprüft werden sie in Atlas.IDE.Editor.Typing.Hosting.Suggestions.Settings, die Composition reicht den Zugriff
/// weiter.</remarks>
unit Atlas.IDE.Editor.Typing.Contract.Suggestions;

interface

type
  /// <summary>Einstellungen: Vorschläge beim Tippen.</summary>
  TAtlasSuggestionsValues = record
    /// <summary>Absicherung nach .Create als Schattentext nach Enter (suggestions.guard, #3254).</summary>
    SuggestionsGuard: Boolean;
    /// <summary>Mindestanteil der Folge an allen Folgen des Auslösers in % (suggestions.minShare).</summary>
    SuggestionsMinShare: Integer;
    /// <summary>Mindestzahl der Stellen im Projekt (suggestions.minCount).</summary>
    SuggestionsMinCount: Integer;
  end;

  /// <summary>Wirksame Werte beim Aufruf.</summary>
  TAtlasSuggestionsFunc = reference to function: TAtlasSuggestionsValues;

implementation

end.
