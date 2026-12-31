/// <summary>Projektkontext für den Server ohne Open Tools API: was die IDE für ein Projekt gerade verwendet.</summary>
/// <remarks>
/// Projektkontext für den Server (#396), ohne Open Tools API: was die IDE für
/// ein Projekt gerade verwendet (Konfiguration, Plattform, bedingte Symbole,
/// Suchpfade, Unit-Namespaces, Bibliothekspfade, Delphi-Version). Die
/// IDE-Schicht füllt ihn; die Sitzung schickt ihn in initialize und danach bei
/// jeder Änderung als atlas/projectContext. Die Werte bleiben roh, wie sie in
/// den Projektoptionen stehen ($(Platform), $(BDS), relative Pfade): Der Server
/// löst sie mit den Variablen der Installation auf.
/// Liegt im Feature Projects; die Sitzung (Lsp) verschickt ihn und bindet von
/// Projects nur diesen Vertrag und ContextJson ein.
/// Präfixe (#452): Gibt die Projektdatei .atlas (#486) unter "naming" Präfixe für
/// Felder, Parameter oder lokale Variablen vor, gehen sie unter "naming" mit; sie
/// gelten für die Namensvorschläge vor der Zählung im Projekt.
/// Formatroutinen (#451): Die eigenen Formatroutinen der Projektdatei gehen unter
/// "formatFunctions" mit ([{"name": "Log", "formatIndex": 0}]); der Server zeigt
/// für sie die Platzhalter im Parameter-Hint.
/// Aktives Projekt (#46): "active" markiert das aktive Projekt der Gruppe; der
/// Server wählt es für Dateien, die zu mehreren Projekten gehören.
/// </remarks>
unit Atlas.Plugin.Projects.Contract;

interface

uses
  System.Generics.Collections,
  System.SysUtils;

type
  {$SCOPEDENUMS ON}
  /// <summary>Art einer Präfix-Vorgabe; Reihenfolge wie TAtlasNamingKind der Projektdatei.</summary>
  TAtlasProjectNamingKind = (Field, Parameter, Local, Constant);
  {$SCOPEDENUMS OFF}

  /// <summary>Eigene Formatroutine der Projektdatei (#451): Name und Stelle des Formatstrings (ab 0).</summary>
  TAtlasProjectFormatFunction = record
    Name: string;
    FormatIndex: Integer;
  end;

  TAtlasProjectContext = record
  public const
    /// <summary>IOTABuildConfiguration.GetValue mit geerbten Werten.</summary>
    cSourceConfiguration = 'Konfiguration';
    /// <summary>GetValue lieferte noch $(Name); die Elternkonfigurationen hat das Plugin selbst eingesetzt.</summary>
    cSourceResolved = 'Konfiguration, Erbe selbst aufgelöst';
    /// <summary>Ersatzweg ohne Konfigurationsschnittstelle: IOTAProjectOptions.Values.</summary>
    cSourceOptions = 'Projektoptionen';
    /// <summary>Namen der Präfix-Vorgaben in der Projektdatei und in atlas/projectContext.</summary>
    cNamingKeys: array[TAtlasProjectNamingKind] of string = ('field', 'parameter', 'local', 'constant');
  public
    /// <summary>Absoluter Pfad der .dproj.</summary>
    Project: string;
    Configuration: string;
    Platform: string;
    /// <summary>Version der laufenden IDE, z. B. "23.0".</summary>
    BdsVersion: string;
    Defines: TArray<string>;
    SearchPaths: TArray<string>;
    Namespaces: TArray<string>;
    LibraryPaths: TArray<string>;
    /// <summary>Präfix-Vorgaben der Projektdatei (#452); nur mit HasNaming gesetzt, '' = ohne Präfix.</summary>
    Naming: array[TAtlasProjectNamingKind] of string;
    HasNaming: array[TAtlasProjectNamingKind] of Boolean;
    /// <summary>Eigene Formatroutinen der Projektdatei (#451).</summary>
    FormatFunctions: TArray<TAtlasProjectFormatFunction>;
    /// <summary>Aktives Projekt der Projektgruppe (#46).</summary>
    Active: Boolean;
    /// <summary>Woher Defines, Suchpfade und Namespaces kommen (nur fürs Protokoll, nicht für den
    /// Server): cSourceConfiguration, cSourceResolved, cSourceOptions oder ''.</summary>
    Source: string;
    /// <summary>Eine Zeile fürs Diagnoseprotokoll.</summary>
    function Describe: string;
    /// <summary>Gleich, wenn sich für dasselbe Projekt nichts ändert, was der Server braucht; Project selbst
    /// steht nicht darin.</summary>
    function Key: string;
  end;

implementation

{ TAtlasProjectContext }

function TAtlasProjectContext.Describe: string;
const
  // Protokollzeile (nie übersetzt).
  cNoOptions = 'keine Optionen';
  cLine = '%s %s/%s (%s, BDS %s): Defines %s; %d Suchpfade, %d Namespaces, %d Bibliothekspfade';
  cActive = ', aktiv';
var
  mOrigin: string;
begin
  mOrigin := Source;
  if mOrigin = '' then
  begin
    mOrigin := cNoOptions;
  end;
  Result := Format(cLine, [ExtractFileName(Project), Configuration, Platform, mOrigin, BdsVersion,
    string.Join(';', Defines), Length(SearchPaths), Length(Namespaces), Length(LibraryPaths)]);
  if Active then
  begin
    Result := Result + cActive;
  end;
end;

function TAtlasProjectContext.Key: string;
var
  mKind: TAtlasProjectNamingKind;
  mItem: TAtlasProjectFormatFunction;
begin
  Result := Configuration + '|' + Platform + '|' + BdsVersion + '|' +
    string.Join(';', Defines) + '|' + string.Join(';', SearchPaths) + '|' + string.Join(';', Namespaces) + '|' +
    string.Join(';', LibraryPaths) + '|' + BoolToStr(Active, True);
  for mKind := Low(TAtlasProjectNamingKind) to High(TAtlasProjectNamingKind) do
  begin
    if HasNaming[mKind] then
    begin
      Result := Result + '|' + cNamingKeys[mKind] + '=' + Naming[mKind];
    end;
  end;
  for mItem in FormatFunctions do
  begin
    Result := Result + '|format=' + mItem.Name + ':' + IntToStr(mItem.FormatIndex);
  end;
end;

end.
