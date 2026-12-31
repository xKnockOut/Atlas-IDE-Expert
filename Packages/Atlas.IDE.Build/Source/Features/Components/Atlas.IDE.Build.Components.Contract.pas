/// <summary>Verträge des Fensters „Atlas Components“: Stückliste des Projekts, Filter, Angaben und die Dienste der
/// Shell.</summary>
/// <remarks>
/// Verträge des Fensters „Atlas Components“ (#3618): die Stückliste des aktiven Projekts, wie der Server sie liefert
/// (atlas.server.sbomComponents), und die Dienste, die die Shell dem Fenster reicht. Dazu
/// das Lesen der Antworten und Filtern (IAtlasComponentsLogic) und die Dateien (IAtlasComponentsFiles). Ohne
/// VCL.</remarks>
unit Atlas.IDE.Build.Components.Contract;

interface

uses
  System.SysUtils;

type
{$SCOPEDENUMS ON}
  /// <summary>Gruppe der Liste (Reihenfolge wie im Fenster): Delphi-Installation, Bibliotheken, Projektgruppe,
  /// Laufzeitdateien.</summary>
  TAtlasComponentOrigin = (Installation, ThirdParty, ProjectGroup, RuntimeFile);
  /// <summary>Stand des Abgleichs mit der Map-Datei.</summary>
  TAtlasComponentMapState = (NotUsed, Reconciled, Stale, NotFound, Unreadable);
  /// <summary>Zustand des Fensters.</summary>
  TAtlasComponentsState = (Empty, Loading, Ready, Failed);
{$SCOPEDENUMS OFF}

  /// <summary>Eine Komponente der Stückliste.</summary>
  TAtlasComponentRow = record
    Name: string;
    Version: string;
    License: string;
    Supplier: string;
    Purl: string;
    /// <summary>Ordner der Bibliothek (Maske für sbom.components); '' bei Installation und Laufzeitdateien.</summary>
    Folder: string;
    /// <summary>Datei einer Laufzeitdatei bzw. Projektdatei der Gruppe; sonst ''.</summary>
    FileName: string;
    Origin: TAtlasComponentOrigin;
    MissingVersion: Boolean;
    MissingLicense: Boolean;
    /// <summary>Zahl der Units des Projekts, die eine Unit der Komponente einbinden.</summary>
    UsedBy: Integer;
    /// <summary>Fehlt der Komponente Version oder Lizenz?</summary>
    function IsMissing: Boolean;
    /// <summary>Lassen sich die Angaben der Komponente ergänzen (Bibliothek mit Ordner)?</summary>
    function CanComplete: Boolean;
  end;
  TAtlasComponentRows = TArray<TAtlasComponentRow>;

  /// <summary>Antwort des Servers auf atlas.server.sbomComponents.</summary>
  TAtlasComponentsSet = record
    Project: string;
    Configuration: string;
    Platform: string;
    /// <summary>Name des Programms.</summary>
    Root: string;
    MapState: TAtlasComponentMapState;
    MapFile: string;
    /// <summary>Zeitpunkt der Map-Datei (UTC); 0 = unbekannt.</summary>
    MapStamp: TDateTime;
    Rows: TAtlasComponentRows;
    /// <summary>Zahl der Komponenten, denen Version oder Lizenz fehlt.</summary>
    function MissingCount: Integer;
  end;

  /// <summary>Filter der Liste: Gruppe (HasOrigin), nur fehlende Angaben, Suchtext (Name, Version, Lizenz, Lieferant).
  /// </summary>
  TAtlasComponentFilter = record
    HasOrigin: Boolean;
    Origin: TAtlasComponentOrigin;
    OnlyMissing: Boolean;
    Search: string;
  end;

  /// <summary>Eingaben des Dialogs „Complete details“.</summary>
  TAtlasComponentDetails = record
    Folder: string;
    Name: string;
    Version: string;
    License: string;
    Supplier: string;
    Purl: string;
    /// <summary>True: in die atlas.json des Projekts, False: in die globale Datei.</summary>
    InProject: Boolean;
  end;

  /// <summary>Antwort des Servers auf atlas.server.sbomDetails.</summary>
  TAtlasDetailsAnswer = record
    Ok: Boolean;
    /// <summary>Neuer Text der atlas.json bei Ok.</summary>
    Text: string;
    /// <summary>Lizenz in der Schreibweise der SPDX-Liste bei Ok.</summary>
    License: string;
    /// <summary>Feld des Fehlers: match, license oder text.</summary>
    Field: string;
    Message: string;
    /// <summary>Kennung der SPDX-Liste, die der Eingabe bis auf die Schreibweise gleicht; '' ohne.</summary>
    Suggestion: string;
  end;

  /// <summary>Ausgang des Speicherns im Dialog „Angaben ergänzen“.</summary>
  TAtlasComponentsSaveOutcome = record
    Ok: Boolean;
    /// <summary>Feld des Fehlers (match, license, text); '' ohne.</summary>
    Field: string;
    Message: string;
    /// <summary>Kennung der SPDX-Liste, die der Lizenzeingabe bis auf die Schreibweise gleicht; '' ohne.</summary>
    Suggestion: string;
    /// <summary>Fehlschlag mit Feld, Meldung und Vorschlag.</summary>
    class function Failure(const AField, AMessage, ASuggestion: string): TAtlasComponentsSaveOutcome; static;
  end;
  TAtlasComponentsSaveDone = reference to procedure(const AOutcome: TAtlasComponentsSaveOutcome);
  /// <summary>Speichert die Angaben (Server prüft, IDE-Schicht schreibt); meldet den Ausgang über ADone.</summary>
  TAtlasComponentsSaveRequest = reference to procedure(const ADetails: TAtlasComponentDetails;
    const ADone: TAtlasComponentsSaveDone);

  /// <summary>Befehl im Hintergrund an den laufenden Server; False ohne Server. ADone bekommt den JSON-Text der
  /// Antwort (leer bei Fehler oder Zeitlimit).</summary>
  TAtlasComponentsRun = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;

  /// <summary>Dateien des Fensters: Einstellungsdateien und CSV-Export.</summary>
  IAtlasComponentsFiles = interface
    ['{5B8D2F60-9A17-4E3C-B6F4-C1E07A93D825}']
    /// <summary>Pfad der atlas.json des Projekts (AGlobal False) bzw. der globalen Datei; '' ohne.</summary>
    function SettingsFile(const AProject: string; AGlobal: Boolean): string;
    /// <summary>Liest den Text einer Datei in AText; '' ohne Datei. False, wenn es die Datei gibt, sie sich aber nicht
    /// lesen lässt (gesperrt, keine Rechte): Dann ist ihr Inhalt unbekannt und darf nicht ersetzt werden.</summary>
    function ReadText(const AFileName: string; out AText: string): Boolean;
    /// <summary>Schreibt den Text in die Datei (Ordner anlegen, BOM beibehalten); False bei einem Fehler.</summary>
    function WriteText(const AFileName, AText: string): Boolean;
    /// <summary>Schreibt die Bytes als Datei (CSV-Export, #3886); False mit dem Grund in AError, nie eine Ausnahme
    /// bei einem Dateifehler.</summary>
    function WriteFile(const AFileName: string; const ABytes: TBytes; out AError: string): Boolean;
  end;

  /// <summary>Kern des Fensters ohne VCL: Argumente der Befehle, Antworten des Servers, Filter und Zähler.</summary>
  IAtlasComponentsLogic = interface
    ['{84E6C1A9-3D72-4F5B-9C08-2B7FD50A61E3}']
    /// <summary>Antwort "pending" von sbomComponents: Der Server ermittelt die Komponenten noch.</summary>
    function IsPending(const AText: string): Boolean;
    /// <summary>Liest die Antwort von atlas.server.sbomComponents in ASet; False bei ungültigem JSON oder "error".
    /// </summary>
    function ParseSetText(const AText: string; out ASet: TAtlasComponentsSet): Boolean;
    /// <summary>Antwort von sbomDetails lesen; False bei unlesbarer Antwort.</summary>
    function ParseDetails(const AText: string; out AAnswer: TAtlasDetailsAnswer): Boolean;
    /// <summary>Datei und Zahl der Komponenten aus der Antwort von atlas.server.sbom; False, wenn nichts geschrieben
    /// wurde.</summary>
    function ParseSbom(const AText: string; out AFile: string; out AComponents: Integer): Boolean;
    /// <summary>Argumente von atlas.server.sbomComponents als JSON-Text; leere Konfiguration oder Plattform bleiben
    /// weg.</summary>
    function ComponentsArguments(const AProject, AConfiguration, APlatform: string): string;
    /// <summary>Argumente von atlas.server.sbom (schreiben, im Hintergrund) für Projekt, Konfiguration, Plattform und
    /// Format; Leeres bleibt weg.</summary>
    function SbomArguments(const AProject, AConfiguration, APlatform, AFormat: string): string;
    /// <summary>Argumente von atlas.server.sbomDetails: die Angaben ADetails und der bisherige Text AText der
    /// Einstellungsdatei.</summary>
    function DetailsArguments(const ADetails: TAtlasComponentDetails; const AText: string): string;
    /// <summary>Indizes der Zeilen, die der Filter zeigt, in der Reihenfolge der Gruppen (Installation,
    /// Bibliotheken, Projektgruppe, Laufzeitdateien), darin nach Name.</summary>
    function Shown(const ARows: TAtlasComponentRows; const AFilter: TAtlasComponentFilter): TArray<Integer>;
    /// <summary>Zahl der Zeilen der Gruppe unter den gezeigten (AShown: Indizes aus Shown).</summary>
    function CountIn(const ARows: TAtlasComponentRows; const AShown: TArray<Integer>;
      AOrigin: TAtlasComponentOrigin): Integer;
  end;

  /// <summary>Dienste der IDE für das Fenster (die Shell reicht sie herein und nimmt sie beim Abmelden zurück).
  /// </summary>
  TAtlasComponentsServices = record
    /// <summary>Argumente, Antworten und Filter.</summary>
    Logic: IAtlasComponentsLogic;
    Run: TAtlasComponentsRun;
    /// <summary>Aktive Projektdatei (.dproj); '' ohne Projekt.</summary>
    Project: TFunc<string>;
    /// <summary>Konfiguration und Plattform des aktiven Projekts; '' = Vorgabe des Servers.</summary>
    Configuration: TFunc<string>;
    Platform: TFunc<string>;
    /// <summary>Format der Stückliste (build.sbomFormat): cyclonedx oder spdx.</summary>
    Format: TFunc<string>;
    /// <summary>Einstellungsdateien und Datei des CSV-Exports; nil = Ergänzen und Export gehen nicht.</summary>
    Files: IAtlasComponentsFiles;
    /// <summary>Trennzeichen des CSV-Exports aus den Einstellungen (build.componentsCsvSeparator); '' =
    /// Listentrennzeichen des Systems.</summary>
    CsvSeparator: TFunc<string>;
    /// <summary>Ordner im Explorer öffnen.</summary>
    OpenFolder: TProc<string>;
    /// <summary>Meldung im Meldungsfenster.</summary>
    Message: TProc<string>;
  end;

implementation

{ TAtlasComponentRow }

function TAtlasComponentRow.IsMissing: Boolean;
begin
  Result := MissingVersion or MissingLicense;
end;

function TAtlasComponentRow.CanComplete: Boolean;
begin
  Result := (Origin = TAtlasComponentOrigin.ThirdParty) and (Trim(Folder) <> '');
end;

{ TAtlasComponentsSet }

function TAtlasComponentsSet.MissingCount: Integer;
var
  mRow: TAtlasComponentRow;
begin
  Result := 0;
  for mRow in Rows do
  begin
    if mRow.IsMissing then
    begin
      Inc(Result);
    end;
  end;
end;

{ TAtlasComponentsSaveOutcome }

class function TAtlasComponentsSaveOutcome.Failure(const AField, AMessage, ASuggestion: string):
  TAtlasComponentsSaveOutcome;
begin
  Result := Default(TAtlasComponentsSaveOutcome);
  Result.Field := AField;
  Result.Message := AMessage;
  Result.Suggestion := ASuggestion;
end;

end.
