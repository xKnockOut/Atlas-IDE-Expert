unit Atlas.IDE.Help.DocBrowser.Contract;

// Vertrag des Fensters „Atlas-Doku“ (#2430): Daten der Antworten von atlas/docTree, atlas/docPage, atlas/docSearch
// und atlas/docServe (#2429) als Records und IAtlasDocBrowserProtocol, das Parameter baut, Antworten liest und die
// Stelle im Editor einer Seite zuordnet. Die Ansicht (Hosting) sieht nur diese Unit; das Protokoll stellt die Shell
// bereit (Atlas.IDE.Help.DocBrowser.Providers.Protocol).

interface

uses
  Atlas.Plugin.Documentation.Contract;

const
  /// <summary>Anfragen des Servers.</summary>
  cAtlasDocTreeMethod = 'atlas/docTree';
  cAtlasDocPageMethod = 'atlas/docPage';
  cAtlasDocSearchMethod = 'atlas/docSearch';
  cAtlasDocServeMethod = 'atlas/docServe';

type
  /// <summary>Eine Seite: Unit und Pfad ("TTyp", "TTyp.Mitglied", "Routine"; '' = die Unit).</summary>
  TAtlasDocAddress = record
    UnitName: string;
    Path: string;
    class function Create(const AUnitName, APath: string): TAtlasDocAddress; static;
    function IsEmpty: Boolean;
    /// <summary>Gleiche Unit und gleicher Pfad, Groß-/Kleinschreibung egal.</summary>
    function SameAs(const AOther: TAtlasDocAddress): Boolean;
    /// <summary>Schlüssel für Tabellen: "unit|pfad" klein.</summary>
    function Key: string;
    /// <summary>Pfad der umgebenden Seite: Mitglied → Typ, Typ bzw. Routine → Unit, Unit → leer.</summary>
    function Parent: TAtlasDocAddress;
  end;

  /// <summary>Eintrag einer Liste (Typen, Routinen, Mitglieder, Überladungen); Line 1-basiert.</summary>
  TAtlasDocItem = record
    Name: string;
    Kind: string;
    Signature: string;
    Summary: string;
    /// <summary>published, public, protected, private; '' unbekannt.</summary>
    Visibility: string;
    Line: Integer;
    function Documented: Boolean;
  end;

  /// <summary>Verweis auf einen Typ (Vorfahr, Interface, Nachfahr); FileName '' ohne Fundort, Line 1-basiert.</summary>
  TAtlasDocLocation = record
    Name: string;
    UnitName: string;
    FileName: string;
    Line: Integer;
  end;

  /// <summary>Unit im Baum mit Doku-Abdeckung.</summary>
  TAtlasDocUnitEntry = record
    Name: string;
    FileName: string;
    Total: Integer;
    Documented: Integer;
    Percent: Double;
  end;

  /// <summary>Projekt der Gruppe im Baum: .dproj, Abdeckung und die Namen seiner Units (Reihenfolge des Baums).
  /// </summary>
  TAtlasDocProjectEntry = record
    FileName: string;
    Name: string;
    Total: Integer;
    Documented: Integer;
    Percent: Double;
    Units: TArray<string>;
  end;

  /// <summary>Antwort von atlas/docTree.</summary>
  TAtlasDocTreeInfo = record
    Total: Integer;
    Documented: Integer;
    Percent: Double;
    Units: TArray<TAtlasDocUnitEntry>;
    /// <summary>Projekte, für die der Server den Baum gerechnet hat ("projects").</summary>
    Projects: TArray<TAtlasDocProjectEntry>;
    /// <summary>Der Server rechnet den Baum noch ("pending"); später neu fragen. Ohne Zahlen und Units.</summary>
    Pending: Boolean;
    /// <summary>Älterer Baum ("stale"); der Server rechnet den aktuellen, später neu fragen.</summary>
    Stale: Boolean;
    /// <summary>Passt der Baum zum Projekt AProjectFile der IDE ('' = keins gespeichert)? Nach einem Projektwechsel
    /// kann der Server noch den Baum der vorigen Projekte liefern. Ohne "projects" (Ordner ohne Projekt) passt ein
    /// Baum mit Units.</summary>
    function Covers(const AProjectFile: string): Boolean;
  end;

  /// <summary>Gerüst nach "///" (#88) für „Doku anlegen“: einfügen vor Zeile Line (1-basiert).</summary>
  TAtlasDocSkeleton = record
    Line: Integer;
    Lines: TArray<string>;
    function Exists: Boolean;
  end;

  /// <summary>Antwort von atlas/docPage: Unit (Types, Routines), Typ (Hierarchie, Members) oder Mitglied bzw.
  /// Routine (Overloads).</summary>
  TAtlasDocPage = record
    /// <summary>unit, class, record, interface …, function, procedure, property …</summary>
    Kind: string;
    Name: string;
    Container: string;
    UnitName: string;
    FileName: string;
    Line: Integer;
    Signature: string;
    Visibility: string;
    Doc: TAtlasDoc;
    /// <summary>Herkunft einer mit &lt;inheritdoc/&gt; geerbten Doku ("TBasis.Lade"); '' ohne.</summary>
    InheritedFrom: string;
    Ancestors: TArray<TAtlasDocLocation>;
    Interfaces: TArray<TAtlasDocLocation>;
    Descendants: TArray<TAtlasDocLocation>;
    Types: TArray<TAtlasDocItem>;
    Routines: TArray<TAtlasDocItem>;
    Members: TArray<TAtlasDocItem>;
    Overloads: TArray<TAtlasDocItem>;
    Skeleton: TAtlasDocSkeleton;
    function IsUnit: Boolean;
    function Address: TAtlasDocAddress;
  end;

  /// <summary>Treffer von atlas/docSearch; Match = name oder doc.</summary>
  TAtlasDocSearchHit = record
    Name: string;
    Container: string;
    UnitName: string;
    Kind: string;
    Match: string;
    Summary: string;
    Line: Integer;
    function Address: TAtlasDocAddress;
  end;

  TAtlasDocSearchResult = record
    Hits: TArray<TAtlasDocSearchHit>;
    /// <summary>Es gibt mehr Treffer als verlangt.</summary>
    More: Boolean;
  end;

  /// <summary>Parameter und Antworten der Anfragen des Doku-Browsers; AVisibility wie help.docBrowser.visibility.
  /// </summary>
  IAtlasDocBrowserProtocol = interface
    ['{4C2E7A19-6B3D-4F58-9A1E-0D7C5B82E643}']
    function TreeParams(const AVisibility, AExpectedProject: string): string;
    function PageParams(const AAddress: TAtlasDocAddress; const AVisibility: string): string;
    function SearchParams(const AQuery: string; ALimit: Integer; const AVisibility: string): string;
    /// <summary>False bei Fehler oder unlesbarer Antwort.</summary>
    function ParseTree(const AAnswer: string; out ATree: TAtlasDocTreeInfo): Boolean;
    /// <summary>False bei Fehler, unlesbarer Antwort oder null (Seite gibt es nicht).</summary>
    function ParsePage(const AAnswer: string; out APage: TAtlasDocPage): Boolean;
    function ParseSearch(const AAnswer: string; out AResult: TAtlasDocSearchResult): Boolean;
    /// <summary>Adresse der Startseite aus der Antwort von atlas/docServe; False ohne.</summary>
    function ParseServeUrl(const AAnswer: string; out AUrl: string): Boolean;
    /// <summary>Webseite zu AAddress unter ABase ("http://127.0.0.1:P/"): doc/Unit/Typ/Mitglied.</summary>
    function PageUrl(const ABase: string; const AAddress: TAtlasDocAddress): string;
    /// <summary>Seite zur Stelle ALine (0-basiert) im Text ALines der Datei AFileName: Methode im Rumpf, Mitglied
    /// oder Typ der Deklaration, sonst die Unit.</summary>
    function AddressAt(const ALines: TArray<string>; ALine: Integer; const AFileName: string): TAtlasDocAddress;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasDocTreeInfo }

function TAtlasDocTreeInfo.Covers(const AProjectFile: string): Boolean;
var
  mProject: TAtlasDocProjectEntry;
begin
  if AProjectFile = '' then
  begin
    Exit(True);
  end;
  if Length(Projects) = 0 then
  begin
    Exit(Length(Units) > 0);
  end;
  for mProject in Projects do
  begin
    if SameText(mProject.FileName, AProjectFile) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

{ TAtlasDocAddress }

class function TAtlasDocAddress.Create(const AUnitName, APath: string): TAtlasDocAddress;
begin
  Result.UnitName := AUnitName;
  Result.Path := APath;
end;

function TAtlasDocAddress.IsEmpty: Boolean;
begin
  Result := UnitName = '';
end;

function TAtlasDocAddress.SameAs(const AOther: TAtlasDocAddress): Boolean;
begin
  Result := SameText(UnitName, AOther.UnitName) and SameText(Path, AOther.Path);
end;

function TAtlasDocAddress.Key: string;
begin
  Result := LowerCase(UnitName + '|' + Path);
end;

function TAtlasDocAddress.Parent: TAtlasDocAddress;
var
  mDot: Integer;
begin
  Result := Default(TAtlasDocAddress);
  if Path = '' then
  begin
    Exit;
  end;
  Result.UnitName := UnitName;
  mDot := LastDelimiter('.', Path);
  if mDot > 0 then
  begin
    Result.Path := Copy(Path, 1, mDot - 1);
  end;
end;

{ TAtlasDocItem }

function TAtlasDocItem.Documented: Boolean;
begin
  Result := Summary <> '';
end;

{ TAtlasDocSkeleton }

function TAtlasDocSkeleton.Exists: Boolean;
begin
  Result := (Line > 0) and (Lines <> nil);
end;

{ TAtlasDocPage }

function TAtlasDocPage.IsUnit: Boolean;
begin
  Result := Kind = 'unit';
end;

function TAtlasDocPage.Address: TAtlasDocAddress;
begin
  if IsUnit then
  begin
    Result := TAtlasDocAddress.Create(Name, '');
  end
  else if Container <> '' then
  begin
    Result := TAtlasDocAddress.Create(UnitName, Container + '.' + Name);
  end
  else
  begin
    Result := TAtlasDocAddress.Create(UnitName, Name);
  end;
end;

{ TAtlasDocSearchHit }

function TAtlasDocSearchHit.Address: TAtlasDocAddress;
begin
  if Container <> '' then
  begin
    Result := TAtlasDocAddress.Create(UnitName, Container + '.' + Name);
  end
  else
  begin
    Result := TAtlasDocAddress.Create(UnitName, Name);
  end;
end;

end.
