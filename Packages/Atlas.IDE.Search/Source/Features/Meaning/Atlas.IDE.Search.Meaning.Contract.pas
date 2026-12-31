/// <summary>Vertrag der Suche nach Bedeutung: Antwort des Servers und ihre Liste für das Ergebnisfenster.</summary>
/// <remarks>
/// Vertrag des Features Suche nach Bedeutung (#2294, search.meaning): Treffer und Antwort als reine Daten, dazu
/// IAtlasMeaningAnswers mit Argumenten, Lesen der Antwort und Liste. Die Umsetzung
/// (Atlas.IDE.Search.Meaning.Providers.Answer) erzeugt die Shell.</remarks>
unit Atlas.IDE.Search.Meaning.Contract;

interface

uses
  Atlas.Plugin.Results.Contract;

const
  /// <summary>Besitzer der Liste im Ergebnisfenster.</summary>
  cAtlasMeaningOwner = 'search.meaning';

type
  /// <summary>Eine Stelle der Antwort.</summary>
  TAtlasMeaningHit = record
    Name: string;
    /// <summary>„routine“ oder „type“.</summary>
    Kind: string;
    UnitName: string;
    FileName: string;
    /// <summary>Zeile der Deklaration ab 0.</summary>
    Line: Integer;
    Reason: string;
  end;

  /// <summary>Antwort von atlas.server.searchMeaning.</summary>
  TAtlasMeaningAnswer = record
    /// <summary>Der Server hat geantwortet.</summary>
    Answered: Boolean;
    /// <summary>Wörter mit Inhalt in der Frage; 0 = nur Füllwörter.</summary>
    Words: Integer;
    Units: Integer;
    Hits: TArray<TAtlasMeaningHit>;
  end;

  /// <summary>Anfrage und Antwort der Suche nach Bedeutung.</summary>
  IAtlasMeaningAnswers = interface
    ['{02B4324B-B716-4C42-A6EE-365DC2084139}']
    /// <summary>Argument für atlas.server.searchMeaning; AUri wählt die Einstellungen (eigene Synonyme).</summary>
    function ArgumentsJson(const AQuestion, AUri: string): string;
    /// <summary>Antwort aus AJson; '' oder kein Objekt = nicht beantwortet.</summary>
    function Parse(const AJson: string): TAtlasMeaningAnswer;
    /// <summary>Liste für das Ergebnisfenster: je Datei eine Gruppe in der Reihenfolge des ersten Treffers.
    /// </summary>
    function ItemsOf(const AAnswer: TAtlasMeaningAnswer; const ATitle: string): TAtlasResultsItemList;
  end;

implementation

end.
