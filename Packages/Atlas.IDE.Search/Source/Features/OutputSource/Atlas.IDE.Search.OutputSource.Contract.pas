/// <summary>Vertrag der Herkunft einer Ausgabe: Antwort des Servers und ihre Liste für das Ergebnisfenster.</summary>
/// <remarks>
/// Vertrag des Features Herkunft einer Ausgabe (#2613, search.output): Zeilen und Muster als reine Daten, dazu
/// IAtlasOutputAnswers mit Argumenten, Lesen der Antwort und Liste. Die Umsetzung
/// (Atlas.IDE.Search.OutputSource.Providers.Answer) erzeugt die Shell.</remarks>
unit Atlas.IDE.Search.OutputSource.Contract;

interface

uses
  Atlas.Plugin.Results.Contract;

const
  /// <summary>Besitzer der Liste im Ergebnisfenster.</summary>
  cAtlasOutputOwner = 'search.output';

type
  /// <summary>Ein Muster, das zu einer Zeile passt.</summary>
  TAtlasOutputMatch = record
    Pattern: string;
    FileName: string;
    /// <summary>Zeile des Musters ab 0.</summary>
    Line: Integer;
    /// <summary>"%d = 600, %s = Meier"; '' ohne Lücken.</summary>
    Values: string;
    /// <summary>Text derselben Zeile der Texttabelle in der anderen Sprache; '' ohne.</summary>
    Partner: string;
  end;

  /// <summary>Eine eingefügte Zeile mit ihren Mustern.</summary>
  TAtlasOutputLine = record
    Text: string;
    Matches: TArray<TAtlasOutputMatch>;
  end;

  /// <summary>Antwort von atlas.server.findOutputSource.</summary>
  TAtlasOutputAnswer = record
    /// <summary>Der Server hat geantwortet.</summary>
    Answered: Boolean;
    Units: Integer;
    Lines: TArray<TAtlasOutputLine>;
    /// <summary>Zeilen mit mindestens einem Muster.</summary>
    function TracedLines: Integer;
  end;

  /// <summary>Anfrage und Antwort der Suche nach der Herkunft einer Ausgabe.</summary>
  IAtlasOutputAnswers = interface
    ['{7CD574CE-260B-402C-B8BE-534DB8858936}']
    /// <summary>Argument für atlas.server.findOutputSource mit dem eingefügten Text (mehrere Zeilen).</summary>
    function ArgumentsJson(const AText: string): string;
    /// <summary>Antwort aus AJson; '' oder kein Objekt = nicht beantwortet.</summary>
    function Parse(const AJson: string): TAtlasOutputAnswer;
    /// <summary>Liste für das Ergebnisfenster: je Zeile mit Treffern eine Gruppe (Zeilentext), darin die Muster.
    /// </summary>
    function ItemsOf(const AAnswer: TAtlasOutputAnswer; const ATitle: string): TAtlasResultsItemList;
  end;

implementation

{ TAtlasOutputAnswer }

function TAtlasOutputAnswer.TracedLines: Integer;
var
  mLine: TAtlasOutputLine;
begin
  Result := 0;
  for mLine in Lines do
  begin
    if Length(mLine.Matches) > 0 then
    begin
      Inc(Result);
    end;
  end;
end;

end.
