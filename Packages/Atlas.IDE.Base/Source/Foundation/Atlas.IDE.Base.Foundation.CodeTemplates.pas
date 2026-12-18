/// <summary>Vertrag für die Skript-Engine „atlas“ der Code-Vorlagen der IDE.</summary>
/// <remarks>
/// Vertrag für die Skript-Engine „atlas“ der Code-Vorlagen der IDE (#2656, Modulregel 6): Base meldet die Engine
/// einmal bei der IDE an (IOTACodeTemplateServices.RegisterScriptEngine) und hält sie bis zum Schluss, weil die IDE
/// kein Abmelden kennt. Ausgewertet wird im Modul Editor, das dafür über seinen Scope IAtlasCodeTemplateScripts
/// bereitstellt. Ohne Modul (abgemeldet oder nie geladen) setzt die Engine nichts: Die Vorlage läuft als Text, ohne
/// Fehlermeldung. Nur Interfaces und Typen, kein Code; alle Aufrufe im Hauptthread der IDE.</remarks>
unit Atlas.IDE.Base.Foundation.CodeTemplates;

interface

type
  /// <summary>Wert für einen Platzhalter der Vorlage ($name$).</summary>
  TAtlasCodeTemplatePoint = record
    Name: string;
    Value: string;
  end;

  /// <summary>Stellt das Modul Editor bereit: Skripte mit language="atlas" auswerten.</summary>
  IAtlasCodeTemplateScripts = interface
    ['{6B1E8F42-3C7A-4D95-9E21-8A4F0C6D2B73}']
    /// <summary>Text des Skripts (Zuweisungen „name := atlas.issue“) für die Schreibmarke des oberen Editors
    /// auswerten; ACurrent: Platzhalter der Vorlage mit ihren Werten (für atlas.point). Ergebnis: die Werte für die
    /// Platzhalter in der Reihenfolge des Skripts. Unbekannte Ausdrücke geben ''.</summary>
    function Run(const AScript: string; const ACurrent: TArray<TAtlasCodeTemplatePoint>):
      TArray<TAtlasCodeTemplatePoint>;
  end;

implementation

end.
