/// <summary>Vertrag des Fensters „Atlas-Hotspots“: Daten der Antwort von atlas.hotspots und
/// IAtlasHotspotsProtocol.</summary>
/// <remarks>
/// Vertrag des Fensters „Atlas-Hotspots“ (#1354, #3093): die Daten der Antwort von atlas.hotspots (Units, Methoden,
/// Kopplung, Verlauf) mit Auswahl nach Namen und IAtlasHotspotsProtocol, das Argumente baut und Antworten liest.
/// Das Fenster sieht nur diese Unit; IAtlasHotspotsProtocol stellt die Shell bereit
/// (Atlas.IDE.Analysis.Hotspots.Providers.Protocol).</remarks>
unit Atlas.IDE.Analysis.Hotspots.Contract;

interface

uses
  System.SysUtils;

const
  /// <summary>Befehl des Servers: Hotspots des Projekts.</summary>
  cAtlasHotspotsCommand = 'atlas.hotspots';
  /// <summary>Befehl des Servers: Bericht speichern.</summary>
  cAtlasHotspotsSaveCommand = 'atlas.hotspots.saveReport';

type
  TAtlasHotspotCommit = record
    Revision: string;
    Author: string;
    /// <summary>ISO-Zeitpunkt (UTC) wie vom Server.</summary>
    Date: string;
    Summary: string;
    /// <summary>-1 unbekannt.</summary>
    Added: Integer;
    Deleted: Integer;
    /// <summary>Kurzform: Git die ersten 7 Zeichen, SVN "r42".</summary>
    function ShortRevision(const AVcs: string): string;
  end;

  TAtlasHotspotEntry = record
    UnitName: string;
    /// <summary>Relativ zur Wurzel der Arbeitskopie mit "/".</summary>
    Path: string;
    /// <summary>Vollständiger Pfad.</summary>
    FileName: string;
    /// <summary>'' auf Unit-Ebene.</summary>
    Method: string;
    Line: Integer;
    EndLine: Integer;
    Changes: Integer;
    Authors: Integer;
    AuthorNames: TArray<string>;
    Added: Integer;
    Deleted: Integer;
    LastChange: string;
    Complexity: Integer;
    Lines: Integer;
    PastComplexity: Integer;
    /// <summary>rising, steady, falling, new oder unknown.</summary>
    Trend: string;
    Score: Double;
    History: TArray<TAtlasHotspotCommit>;
    /// <summary>Unit bzw. TFoo.Bar.</summary>
    function Caption: string;
  end;

  TAtlasHotspotPair = record
    FirstUnit: string;
    FirstPath: string;
    FirstFile: string;
    SecondUnit: string;
    SecondPath: string;
    SecondFile: string;
    Shared: Integer;
    FirstChanges: Integer;
    SecondChanges: Integer;
    Ratio: Double;
  end;

  TAtlasHotspotModel = record
  public const
    cFormat = 1;
  public
    Root: string;
    Title: string;
    /// <summary>git oder svn.</summary>
    Vcs: string;
    Head: string;
    Months: Integer;
    Since: string;
    Commits: Integer;
    /// <summary>unit oder method.</summary>
    Level: string;
    /// <summary>Der Server rechnet noch im Hintergrund ("pending"); später neu fragen.</summary>
    Pending: Boolean;
    Units: TArray<TAtlasHotspotEntry>;
    Methods: TArray<TAtlasHotspotEntry>;
    Coupling: TArray<TAtlasHotspotPair>;
    /// <summary>Zeilen der Ebene: Methoden bei "method", sonst Units.</summary>
    function Entries: TArray<TAtlasHotspotEntry>;
    /// <summary>Nummern der Zeilen von Entries, deren Unit- oder Methodenname AText enthält ('' = alle).</summary>
    function Filter(const AText: string): TArray<Integer>;
    /// <summary>Nummern der Kopplungspaare, deren Units AText enthalten ('' = alle).</summary>
    function FilterCoupling(const AText: string): TArray<Integer>;
  end;

  /// <summary>Argumente und Antworten der Befehle atlas.hotspots und atlas.hotspots.saveReport.</summary>
  IAtlasHotspotsProtocol = interface
    ['{6E0C2B4F-91A7-4C3D-8E52-3F7B1D9A0C65}']
    /// <summary>[uri, {"level", "format": "json", "refresh"}] für atlas.hotspots.</summary>
    function Arguments(const AProjectUri, ALevel: string; ARefresh: Boolean): string;
    /// <summary>[uri, Datei, {"level"}] für atlas.hotspots.saveReport.</summary>
    function SaveArguments(const AProjectUri, AFileName, ALevel: string): string;
    /// <summary>Geschriebene Datei aus der Antwort von saveReport; '' bei Fehler oder solange gerechnet wird.
    /// </summary>
    function SavedFile(const AAnswer: string): string;
    /// <summary>Antwort "pending": Der Server rechnet noch.</summary>
    function IsPending(const AAnswer: string): Boolean;
    /// <summary>Lage (Zeile und Spalte ab 0) des Symbols einer Tabellenzeile in ALines: der Name AMethod in der Zeile
    /// ALine; ohne AMethod der letzte Teil des Unit-Namens in der unit-Zeile. False, wenn er fehlt.</summary>
    function SymbolPlace(const ALines: TArray<string>; ALine: Integer; const AMethod: string;
      out AFoundLine, AColumn: Integer): Boolean;
    /// <summary>Antwort lesen. AEnabled = hotspots.enabled; AHasVcs False mit AMessage (Grund), wenn keine
    /// Versionsverwaltung greift. False bei unlesbarer Antwort.</summary>
    function Parse(const AAnswer: string; out AModel: TAtlasHotspotModel; out AEnabled, AHasVcs: Boolean;
      out AMessage: string): Boolean;
  end;

implementation

{ TAtlasHotspotCommit }

function TAtlasHotspotCommit.ShortRevision(const AVcs: string): string;
const
  // Kurzform einer Git-Revision wie in "git log --oneline".
  cShortRevisionLength = 7;
begin
  if SameText(AVcs, 'svn') then
  begin
    Result := 'r' + Revision;
  end
  else
  begin
    Result := Copy(Revision, 1, cShortRevisionLength);
  end;
end;

{ TAtlasHotspotEntry }

function TAtlasHotspotEntry.Caption: string;
begin
  if Method <> '' then
  begin
    Result := Method;
  end
  else
  begin
    Result := UnitName;
  end;
end;
{ TAtlasHotspotModel }

function TAtlasHotspotModel.Entries: TArray<TAtlasHotspotEntry>;
begin
  if SameText(Level, 'method') then
  begin
    Result := Methods;
  end
  else
  begin
    Result := Units;
  end;
end;

function TAtlasHotspotModel.Filter(const AText: string): TArray<Integer>;
var
  mEntries: TArray<TAtlasHotspotEntry>;
  mIndex: Integer;
  mText: string;
begin
  Result := nil;
  mText := LowerCase(Trim(AText));
  mEntries := Entries;
  for mIndex := 0 to High(mEntries) do
  begin
    if (mText = '') or (Pos(mText, LowerCase(mEntries[mIndex].UnitName)) > 0) or
      (Pos(mText, LowerCase(mEntries[mIndex].Method)) > 0) then
    begin
      Result := Result + [mIndex];
    end;
  end;
end;

function TAtlasHotspotModel.FilterCoupling(const AText: string): TArray<Integer>;
var
  mIndex: Integer;
  mText: string;
begin
  Result := nil;
  mText := LowerCase(Trim(AText));
  for mIndex := 0 to High(Coupling) do
  begin
    if (mText = '') or (Pos(mText, LowerCase(Coupling[mIndex].FirstUnit)) > 0) or
      (Pos(mText, LowerCase(Coupling[mIndex].SecondUnit)) > 0) then
    begin
      Result := Result + [mIndex];
    end;
  end;
end;
end.
