/// <summary>Vertrag der Atlas-Abfrage: Antwort, Katalog und die Logik für das Fenster.</summary>
/// <remarks>
/// Vertrag des Features Atlas-Abfrage (#1351): Antwort und Katalog als reine Daten und die Logik, die das Fenster
/// (Hosting) braucht, als IAtlasQueryModel. Die Umsetzung
/// (Atlas.IDE.Search.Query.Providers.Model) erzeugt die Shell und reicht sie im
/// Konstruktor von TAtlasIdeCodeQuery hinein.</remarks>
unit Atlas.IDE.Search.Query.Contract;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Contract;

const
  /// <summary>Anfrage einer Abfrage und des Katalogs an den Server.</summary>
  cAtlasQueryMethod = 'atlas/query';
  cAtlasQueryCatalogMethod = 'atlas/queryCatalog';

type
  TAtlasQueryCell = record
    Text: string;
    /// <summary>Wert vorhanden (sonst null, etwa die Komplexität einer abstrakten Methode).</summary>
    HasValue: Boolean;
    IsNumber: Boolean;
    Number: Int64;
  end;

  /// <summary>Eine Stelle einer Gruppe von group by.</summary>
  TAtlasQueryMember = record
    /// <summary>Absoluter Pfad.</summary>
    FileName: string;
    /// <summary>Pfad relativ zum Projekt, wie ihn der Server zeigt.</summary>
    Path: string;
    /// <summary>1-basiert.</summary>
    Line: Integer;
    /// <summary>Spalte, 1-basiert.</summary>
    Character: Integer;
    /// <summary>Anweisung bzw. Name an der Stelle.</summary>
    Text: string;
  end;

  TAtlasQueryRow = record
    Cells: TArray<TAtlasQueryCell>;
    /// <summary>Absoluter Pfad der Deklaration.</summary>
    FileName: string;
    /// <summary>Pfad relativ zum Projekt, wie ihn der Server zeigt.</summary>
    Path: string;
    /// <summary>1-basiert.</summary>
    Line: Integer;
    Character: Integer;
    Inferred: Boolean;
    InferredDetail: string;
    /// <summary>Stelle in der Antwort des Servers (letzte Stufe beim Sortieren).</summary>
    Order: Integer;
    /// <summary>Stellen der Gruppe bei group by, vom Server begrenzt; sonst leer.</summary>
    Members: TArray<TAtlasQueryMember>;
  end;

  /// <summary>Eine gezeigte Zeile der Ergebnisliste: ein Treffer oder eine Stelle seiner Gruppe.</summary>
  TAtlasQueryLine = record
    /// <summary>Treffer in TAtlasQueryAnswer.Rows.</summary>
    Row: Integer;
    /// <summary>Stelle in TAtlasQueryRow.Members; -1 = der Treffer selbst.</summary>
    Member: Integer;
    /// <summary>Über 0 nur in der letzten Zeile einer Gruppe, die der Server gekürzt hat: so viele Stellen fehlen;
    /// Member liegt dann hinter der letzten.</summary>
    Hidden: Integer;
    /// <summary>Die Gruppe des Treffers ist aufgeklappt.</summary>
    Expanded: Boolean;
  end;

  TAtlasQueryAnswer = record
    Enabled: Boolean;
    Query: string;
    Entity: string;
    Columns: TArray<string>;
    Rows: TArray<TAtlasQueryRow>;
    Total: Integer;
    InferredCount: Integer;
    ElapsedMs: Int64;
    Truncated: Boolean;
    Error: string;
    /// <summary>Spalte des Fehlers in der Abfrage ab 1; 0 ohne.</summary>
    ErrorColumn: Integer;
    Suggestion: string;
    /// <summary>Fehler statt Treffern.</summary>
    function Failed: Boolean;
  end;

  TAtlasQueryField = record
    Name: string;
    /// <summary>"Zahl", "Text" oder "ja/nein".</summary>
    FieldType: string;
    Description: string;
  end;

  TAtlasQueryEntity = record
    Name: string;
    Caption: string;
    Fields: TArray<TAtlasQueryField>;
    Predicates: TArray<TAtlasQueryField>;
  end;

  TAtlasSavedQuery = record
    Name: string;
    Query: string;
    Description: string;
    FailIfAny: Boolean;
  end;

  TAtlasQueryCatalog = record
    Enabled: Boolean;
    Entities: TArray<TAtlasQueryEntity>;
    Keywords: TArray<string>;
    Saved: TArray<TAtlasSavedQuery>;
  end;

  TAtlasQuerySuggestion = record
    Text: string;
    Detail: string;
  end;

  /// <summary>Logik der Abfrage für das Fenster.</summary>
  IAtlasQueryModel = interface
    ['{DF17209B-E60D-42D2-9DC0-54F155DBD7D1}']
    /// <summary>Antwort von atlas/query; False bei ungültigem JSON.</summary>
    function ParseAnswer(const AJson: string; out AAnswer: TAtlasQueryAnswer): Boolean;
    /// <summary>Sortiert nach Spalte AColumn; bei Gleichstand nach Pfad, Zeile, Spalte und Reihenfolge des Servers.
    /// </summary>
    procedure SortAnswer(var AAnswer: TAtlasQueryAnswer; AColumn: Integer; ADescending: Boolean);
    /// <summary>Gezeigte Zeilen: je Treffer eine, dahinter die Stellen der Gruppen, deren Order in AExpanded steht;
    /// hat der Server sie gekürzt, folgt eine Zeile mit Hidden.</summary>
    function VisibleLines(const AAnswer: TAtlasQueryAnswer; const AExpanded: TArray<Integer>):
      TArray<TAtlasQueryLine>;
    /// <summary>Treffer wie TQueryOutput.Csv des Servers.</summary>
    function AnswerCsv(const AAnswer: TAtlasQueryAnswer): string;
    /// <summary>Antwort von atlas/queryCatalog; False bei ungültigem JSON.</summary>
    function ParseCatalog(const AJson: string; out ACatalog: TAtlasQueryCatalog): Boolean;
    /// <summary>Vorschläge für das Wort an ACursor; AStart ist der Anfang des Worts (0-basiert).</summary>
    function Suggest(const ACatalog: TAtlasQueryCatalog; const AText: string; ACursor: Integer;
      out AStart: Integer): TArray<TAtlasQuerySuggestion>;
    /// <summary>Steht die Schreibmarke im Namen hinter inherits, implements, uses, calls oder has attribute?
    /// </summary>
    function SymbolPredicate(const AText: string; ACursor: Integer; out AStart: Integer;
      out APrefix, APredicate: string): Boolean;
    /// <summary>Namen aus der Symbolsuche (workspace/symbol), die hinter APredicate passen; Namen nur aus dem
    /// Namensindex der Bibliothek fallen weg.</summary>
    function SymbolNames(const APredicate: string; const ASymbols: TArray<TAtlasSymbol>): TArray<string>;
    /// <summary>Gültiger Name einer gespeicherten Abfrage.</summary>
    function ValidName(const AName: string): Boolean;
    /// <summary>Neue Liste queries für atlas.json als JSON-Text mit AQuery.</summary>
    function WithQuery(const AExisting: string; const AQuery: TAtlasSavedQuery;
      const ASeverity, AMessage: string): string;
    /// <summary>Parameter von atlas/query.</summary>
    function QueryParams(const AUri, AQuery: string; ALimit: Integer): string;
    /// <summary>Parameter von atlas/queryCatalog.</summary>
    function CatalogParams(const AUri: string): string;
  end;

  /// <summary>atlas.json des aktiven Projekts für „Als Regel speichern …“; setzt die Shell.</summary>
  TAtlasQueryProjectFile = record
    /// <summary>Pfad der atlas.json des Projekts; '' ohne Projekt.</summary>
    SettingsFile: TFunc<string>;
    /// <summary>Bisherige Liste queries als JSON; '' ohne.</summary>
    ExistingQueries: TFunc<string>;
    /// <summary>Schreibt den Wert (JSON-Text) unter dem Pfad (z. B. queries); False ohne Projekt oder bei Fehler.
    /// </summary>
    WriteValue: TFunc<string, string, Boolean>;
  end;

implementation

{ TAtlasQueryAnswer }

function TAtlasQueryAnswer.Failed: Boolean;
begin
  Result := Error <> '';
end;

end.
