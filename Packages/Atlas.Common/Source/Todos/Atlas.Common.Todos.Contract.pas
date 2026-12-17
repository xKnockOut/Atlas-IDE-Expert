/// <summary>Contract des Platform-Features Todos (#68): TODO-Einträge aus Kommentaren mit Marke, Text und
/// Stelle.</summary>
/// <remarks>
/// Contract des Platform-Features Todos (#68): TODO-Einträge aus Kommentaren.
/// Erkannt wird ein Kommentar, dessen erstes Wort eine Marke ist (als
/// Vorgabe TODO und FIXME, Groß-/Kleinschreibung egal) oder DONE, in jeder
/// Kommentarform (//, { }, (* *)):
///   // TODO Text
///   // FIXME: Text
///   { TODO 1 -oName -cKategorie : Text }     Format der To-Do-Liste der IDE
///   { DONE 2 -oName -cKategorie : Text }     erledigt
///   // TODO 1 -oName -cKategorie : Text      dasselbe Format im Zeilenkommentar (#474)
/// Priorität (Zahl), Person (-o) und Kategorie (-c) sind freiwillig; Werte
/// mit Leerzeichen dürfen in ' oder " stehen. DONE-Einträge sind erledigt und
/// in Liste und Bericht standardmäßig ausgeblendet (TTodoFilter.IncludeDone).
/// Die Marken stellt die Option "keywords" der Regel todo-comment ein
/// (Atlas.Common.Todos.Keywords).</remarks>
unit Atlas.Common.Todos.Contract;

interface

uses
  Atlas.Common.Documents.Contract;

type
  /// <summary>Ein TODO-Eintrag in einem Kommentar.</summary>
  TTodoEntry = record
    /// <summary>Marke in Großbuchstaben: TODO, FIXME, eine eigene Marke oder DONE.</summary>
    Keyword: string;
    /// <summary>True für DONE (erledigt).</summary>
    Done: Boolean;
    /// <summary>Priorität aus dem IDE-Format; 0 = keine.</summary>
    Priority: Integer;
    /// <summary>Person aus -o; '' = keine.</summary>
    Owner: string;
    /// <summary>Kategorie aus -c; '' = keine.</summary>
    Category: string;
    /// <summary>Text nach dem Doppelpunkt bzw. nach Marke und Optionen, Leerraum zusammengefasst.</summary>
    Text: string;
    /// <summary>Ganzer Kommentar (Zeilen und Spalten ab 0).</summary>
    Range: TTextRange;
  end;

  /// <summary>TODO-Einträge einer Datei.</summary>
  TFileTodos = record
    /// <summary>Pfad für Bericht und JSON (relativ zur Wurzel mit „/“, sonst wie übergeben).</summary>
    Path: string;
    /// <summary>Unit-Name (Dateiname ohne Endung).</summary>
    UnitName: string;
    Entries: TArray<TTodoEntry>;
    /// <summary>Einträge AEntries der Datei APath; der Unit-Name wird aus dem Pfad abgeleitet.</summary>
    constructor Create(const APath: string; const AEntries: TArray<TTodoEntry>);
  end;

  /// <summary>Auswahl für Liste, Bericht und MCP; leere Felder schränken nicht ein.</summary>
  TTodoFilter = record
    /// <summary>Kategorie (Groß-/Kleinschreibung egal).</summary>
    Category: string;
    /// <summary>Person (Groß-/Kleinschreibung egal).</summary>
    Owner: string;
    /// <summary>Unit-Name oder Pfad der Datei (Groß-/Kleinschreibung egal).</summary>
    UnitName: string;
    /// <summary>Marke, z. B. FIXME.</summary>
    Keyword: string;
    /// <summary>Auch erledigte Einträge (DONE); Vorgabe aus.</summary>
    IncludeDone: Boolean;
    /// <summary>Keine Einschränkung, DONE ausgeblendet.</summary>
    class function Default: TTodoFilter; static;
    /// <summary>Keine Einschränkung, DONE eingeschlossen (für die Zusammenfassung).</summary>
    class function All: TTodoFilter; static;
    /// <summary>True, wenn AEntry aus AFile alle Bedingungen erfüllt: DONE nur mit IncludeDone, Kategorie, Person,
    /// Marke und Unit, wo gesetzt.</summary>
    function Matches(const AFile: TFileTodos; const AEntry: TTodoEntry): Boolean;
    /// <summary>UnitName ist leer oder nennt die Unit bzw. den Pfad von AFile.</summary>
    function MatchesUnit(const AFile: TFileTodos): Boolean;
  end;

  // Record statt Klasse: ein Contract enthält nur Werttypen und Interfaces.
  TTodos = record
  public const
    /// <summary>Marke erledigter Einträge (IDE-Format).</summary>
    cDoneKeyword = 'DONE';
  public
    /// <summary>TODO und FIXME.</summary>
    class function DefaultKeywords: TArray<string>; static;
    /// <summary>Dateiname ohne Ordner und Endung; Pfade mit „/“ oder „\“.</summary>
    class function UnitNameOf(const APath: string): string; static;
  end;

implementation

uses
  System.SysUtils;

{ TFileTodos }

constructor TFileTodos.Create(const APath: string; const AEntries: TArray<TTodoEntry>);
begin
  Path := APath;
  UnitName := TTodos.UnitNameOf(APath);
  Entries := AEntries;
end;

{ TTodoFilter }

class function TTodoFilter.Default: TTodoFilter;
begin
  Result.Category := '';
  Result.Owner := '';
  Result.UnitName := '';
  Result.Keyword := '';
  Result.IncludeDone := False;
end;

class function TTodoFilter.All: TTodoFilter;
begin
  Result := Default;
  Result.IncludeDone := True;
end;

/// <summary>AFilterValue ist leer oder gleich AValue (ohne Groß-/Kleinschreibung).</summary>
function MatchesValue(const AFilterValue, AValue: string): Boolean;
begin
  Result := (AFilterValue = '') or SameText(AFilterValue, AValue);
end;

function TTodoFilter.Matches(const AFile: TFileTodos; const AEntry: TTodoEntry): Boolean;
begin
  Result := (IncludeDone or not AEntry.Done) and MatchesValue(Category, AEntry.Category) and
    MatchesValue(Owner, AEntry.Owner) and MatchesValue(Keyword, AEntry.Keyword) and MatchesUnit(AFile);
end;

function TTodoFilter.MatchesUnit(const AFile: TFileTodos): Boolean;
begin
  Result := (UnitName = '') or SameText(UnitName, AFile.UnitName) or SameText(UnitName, AFile.Path) or
    SameText(StringReplace(UnitName, '\', '/', [rfReplaceAll]), AFile.Path);
end;

{ TTodos }

class function TTodos.DefaultKeywords: TArray<string>;
begin
  Result := ['TODO', 'FIXME'];
end;

class function TTodos.UnitNameOf(const APath: string): string;
var
  mIndex: Integer;
begin
  Result := APath;
  for mIndex := Length(Result) downto 1 do
  begin
    if (Result[mIndex] = '/') or (Result[mIndex] = '\') then
    begin
      Result := Copy(Result, mIndex + 1, MaxInt);
      Break;
    end;
  end;
  mIndex := LastDelimiter('.', Result);
  if mIndex > 1 then
  begin
    Result := Copy(Result, 1, mIndex - 1);
  end;
end;

end.
