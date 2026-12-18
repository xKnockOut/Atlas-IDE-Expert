/// <summary>Vertrag zwischen Modulen: Treffer in Formulardateien im Designer zeigen.</summary>
/// <remarks>
/// Vertrag zwischen Modulen (#2291, Modulregeln 6 und 9): Treffer in Formulardateien im Designer zeigen. Die Suche
/// kennt den Treffer in der .dfm/.fmx und den Ort darin (Komponente, Eigenschaft), der Designer kann das Formular
/// öffnen und die Komponente wählen. Der Designer stellt über seinen Scope IAtlasFormLocate bereit; fehlt das Modul,
/// öffnet die Suche die Formulardatei wie bisher als Text. Nur Interfaces, kein Code. Aufrufe im Hauptthread der IDE.
/// </remarks>
unit Atlas.IDE.Base.Foundation.FormLocate;

interface

type
  /// <summary>Stellt der Designer bereit: Ort in einem Formular zeigen.</summary>
  IAtlasFormLocate = interface
    ['{C2F4D8A6-31B7-4E95-8D0C-6A1E5B7F9324}']
    /// <summary>Öffnet das Formular AFormFile (.dfm/.fmx) im Designer, wählt die Komponente AComponentPath
    /// (Glieder unter dem Formular durch Punkte getrennt, Frames als Glied; leer: das Formular) und nennt die
    /// Eigenschaft APropertyPath (leer: keine). False: nicht gezeigt (Formular oder Komponente nicht gefunden,
    /// Funktion abgeschaltet); dann zeigt der Aufrufer die Zeile als Text.</summary>
    function ShowFormHit(const AFormFile, AComponentPath, APropertyPath: string): Boolean;
  end;

implementation

end.
