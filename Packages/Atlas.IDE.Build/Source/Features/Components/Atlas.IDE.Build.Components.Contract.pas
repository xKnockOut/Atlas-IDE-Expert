/// <summary>Verträge des Fensters „Atlas Components“: Stückliste des Projekts, Filter, Angaben und die Dienste der
/// Shell.</summary>
/// <remarks>
/// Verträge des Fensters „Atlas Components“ (#3618): die Stückliste des aktiven Projekts, wie der Server sie liefert
/// (atlas.server.sbomComponents), und die Dienste, die die Shell dem Fenster reicht. Reine Daten, ohne VCL.</remarks>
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
  /// <summary>Pfad der atlas.json des Projekts (AGlobal False) bzw. der globalen Datei; '' ohne.</summary>
  TAtlasComponentsSettingsFile = reference to function(const AProject: string; AGlobal: Boolean): string;
  /// <summary>Schreibt den Text in die Datei; False bei einem Fehler.</summary>
  TAtlasComponentsWriteText = reference to function(const AFileName, AText: string): Boolean;
  /// <summary>Liest den Text einer Datei; '' ohne Datei.</summary>
  TAtlasComponentsReadText = reference to function(const AFileName: string): string;
  /// <summary>Schreibt die Bytes als Datei (CSV-Export, #3886); False mit dem Grund in AError, nie eine Ausnahme.
  /// </summary>
  TAtlasComponentsWriteFile = reference to function(const AFileName: string; const ABytes: TBytes;
    out AError: string): Boolean;

  /// <summary>Dienste der IDE für das Fenster (die Shell reicht sie herein und nimmt sie beim Abmelden zurück).
  /// </summary>
  TAtlasComponentsServices = record
    Run: TAtlasComponentsRun;
    /// <summary>Aktive Projektdatei (.dproj); '' ohne Projekt.</summary>
    Project: TFunc<string>;
    /// <summary>Konfiguration und Plattform des aktiven Projekts; '' = Vorgabe des Servers.</summary>
    Configuration: TFunc<string>;
    Platform: TFunc<string>;
    /// <summary>Format der Stückliste (build.sbomFormat): cyclonedx oder spdx.</summary>
    Format: TFunc<string>;
    SettingsFile: TAtlasComponentsSettingsFile;
    /// <summary>Text einer Datei lesen und schreiben (Ordner anlegen, BOM beibehalten).</summary>
    ReadText: TAtlasComponentsReadText;
    WriteText: TAtlasComponentsWriteText;
    /// <summary>Datei des CSV-Exports schreiben (#3886).</summary>
    WriteFile: TAtlasComponentsWriteFile;
    /// <summary>Trennzeichen des CSV-Exports aus den Einstellungen (build.componentsCsvSeparator); '' =
    /// Listentrennzeichen des Systems.</summary>
    CsvSeparator: TFunc<string>;
    /// <summary>Ordner im Explorer öffnen.</summary>
    OpenFolder: TProc<string>;
    /// <summary>Meldung im Meldungsfenster.</summary>
    Message: TProc<string>;
  end;

implementation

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
