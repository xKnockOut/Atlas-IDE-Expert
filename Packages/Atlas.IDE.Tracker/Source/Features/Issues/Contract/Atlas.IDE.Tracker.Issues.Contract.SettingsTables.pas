/// <summary>Tabellen der Seite Issue-Tracker: Verbindungen, Projekte, Abfragen und Textbausteine.</summary>
/// <remarks>
/// Zeilen, Auswahl und Regeln der vier Tabellen (#1260 bis #1263, #1278), ohne VCL und Open Tools API: Die Oberfläche
/// zeigt an, was die Tabellen melden, und reicht Eingaben hinein.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.SettingsTables;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.Connections,
  Atlas.IDE.Tracker.Issues.Contract.Projects;

type
{$SCOPEDENUMS ON}
  /// <summary>Herkunft einer Zeile der Tabelle Projekte, wie die Spalte „Quelle“ sie zeigt.</summary>
  TAtlasTrackerProjectSource = (Personal, Covered, Team);
  /// <summary>Hinweis unter der Tabelle Projekte zur gewählten Zeile.</summary>
  TAtlasTrackerProjectNote = (None, ReadOnly, NoConnection, ConnectionMissing, Covered);
  /// <summary>Hinweis unter der Tabelle Abfragen zur gewählten Zeile.</summary>
  TAtlasTrackerQueryNote = (None, Empty, ConnectionMissing, NoRows);
{$SCOPEDENUMS OFF}

  /// <summary>Liest den gespeicherten Text zu einem Schlüssel.</summary>
  TAtlasTrackerReadValue = reference to function(const AKey: string): string;
  /// <summary>Schreibt den Text zu einem Schlüssel.</summary>
  TAtlasTrackerWriteValue = reference to procedure(const AKey, AValue: string);

  /// <summary>Schlüssel der Einstellungen, die die Tabellen lesen und schreiben.</summary>
  TAtlasTrackerSettingsKeys = record
  public const
    cConnectionsKey = 'issues.connections';
    cProjectsKey = 'issues.projects';
    cQueriesKey = 'issues.queries';
    cSnippetsKey = 'issues.commentSnippets';
    /// <summary>Eigene Kacheln der Willkommensseite (#3807); hier nur die Namen der Verbindungen darin.</summary>
    cTilesKey = 'welcomePage.widgets.items';
  end;

  /// <summary>Tabelle der Seite Issue-Tracker mit einer gewählten Zeile.</summary>
  IAtlasTrackerSettingsTable = interface
    ['{9D05B4DA-B497-4019-9603-434EEE0FA475}']
    /// <summary>Index der gewählten Zeile.</summary>
    function GetSelected: Integer;
    /// <summary>Zeilen aus dem JSON-Text AJson lesen; die erste ist gewählt.</summary>
    procedure Load(const AJson: string);
    /// <summary>Gespeicherte Form als JSON-Text.</summary>
    function ToJson: string;
    /// <summary>Zeile AIndex wählen.</summary>
    procedure Select(AIndex: Integer);
    /// <summary>Ist eine änderbare Zeile gewählt?</summary>
    function Editable: Boolean;
    /// <summary>Index der gewählten Zeile.</summary>
    property Selected: Integer read GetSelected;
  end;

  /// <summary>Tabelle, deren gewählte Zeile sich ohne Nacharbeit entfernen lässt.</summary>
  IAtlasTrackerRowTable = interface(IAtlasTrackerSettingsTable)
    ['{2F444500-1CB4-4A9E-9FE5-ED06308D1315}']
    /// <summary>Gewählte eigene Zeile entfernen.</summary>
    procedure Remove;
  end;

  /// <summary>Verbindungen der Seite: persönliche (gespeichert) und die aus der .atlas.</summary>
  IAtlasTrackerConnectionTable = interface(IAtlasTrackerSettingsTable)
    ['{5D08F6B0-1F00-42AE-B067-021899C9B6A9}']
    /// <summary>Liefert Items.</summary>
    function GetItems: TArray<TAtlasTrackerConnection>;
    /// <summary>Liefert ProviderCaptions.</summary>
    function GetProviderCaptions: TArray<string>;
    /// <summary>Persönliche, dann die aus der .atlas.</summary>
    function Rows: TArray<TAtlasTrackerConnection>;
    /// <summary>Verbindungen ATeam aus der .atlas setzen.</summary>
    procedure SetTeam(const ATeam: TArray<TAtlasTrackerConnection>);
    /// <summary>Anbieter der Auswahl; False (unverändert) bei leerer oder ungleich langer Liste.</summary>
    function SetProviders(const ANames, ACaptions: TArray<string>): Boolean;
    /// <summary>Anzeigename des Anbieters AName; ohne Treffer AName selbst.</summary>
    function ProviderCaption(const AName: string): string;
    /// <summary>Stelle von AName in den Anbietern; -1 ohne.</summary>
    function ProviderIndex(const AName: string): Integer;
    /// <summary>Ist eine vorhandene Zeile gewählt?</summary>
    function HasSelection: Boolean;
    /// <summary>Gewählte Zeile; ohne Auswahl eine leere Verbindung.</summary>
    function SelectedRow: TAtlasTrackerConnection;
    /// <summary>Namen der persönlichen Verbindungen, eindeutig: die Auswahl in Projekten und Abfragen.</summary>
    function Names: TArray<string>;
    /// <summary>Trägt eine andere Zeile bereits den Namen AName?</summary>
    function NameTaken(const AName: string): Boolean;
    /// <summary>Nutzt die persönliche Verbindung AName Felder und Gruppen (YouTrack)? Auch ohne eine solche.</summary>
    function UsesFields(const AName: string): Boolean;
    /// <summary>Benennt die gewählte Zeile um; liefert den alten Namen.</summary>
    function Rename(const AName: string): string;
    /// <summary>Anbieter der gewählten Zeile; False bei ungültiger Wahl.</summary>
    function SetProvider(AChoice: Integer): Boolean;
    /// <summary>Prüft AUrl; nur eine gültige Adresse wird übernommen (Werte der Verbindung bleiben).</summary>
    function SetUrl(const AUrl: string): TAtlasTrackerUrlCheck;
    /// <summary>Zustand und Zuständigkeit der gewählten Zeile (#1266); AEndStates wie eingegeben.</summary>
    procedure SetWorkflow(const AStateField, AAssigneeField, AStartState, AEndStates, AEndFields: string);
    /// <summary>Prüfzustände der gewählten Zeile (#2126); AReviewStates wie eingegeben.</summary>
    procedure SetReviewStates(const AReviewStates: string);
    /// <summary>Neue Zeile ohne Adresse (gespeichert erst mit Adresse) mit freiem Namen nach ABaseName.</summary>
    procedure Add(const ABaseName: string);
    /// <summary>Entfernt die gewählte persönliche Zeile und liefert sie.</summary>
    function Remove: TAtlasTrackerConnection;
    /// <summary>Wird die Verbindung AConnection gerade geprüft?</summary>
    function Checking(const AConnection: TAtlasTrackerConnection): Boolean;
    /// <summary>Prüfung der gewählten Zeile beginnt; False, wenn sie keinen Server hat oder schon läuft.</summary>
    function StartCheck(out AConnection: TAtlasTrackerConnection): Boolean;
    /// <summary>Prüfung fertig; ALanguage (erkannte Sprache, #1263) an die Zeilen zum selben Server.</summary>
    procedure CheckDone(const AConnection: TAtlasTrackerConnection; const ALanguage: string);
    /// <summary>Verbindung für „Werte vom Tracker laden“: die gewählte mit Server, sonst die erste mit Server.
    /// </summary>
    function ValuesConnection(out AConnection: TAtlasTrackerConnection): Boolean;
    /// <summary>Eigene Verbindungen.</summary>
    property Items: TArray<TAtlasTrackerConnection> read GetItems;
    /// <summary>Anzeigenamen der Anbieter.</summary>
    property ProviderCaptions: TArray<string> read GetProviderCaptions;
  end;

  /// <summary>Zuordnung Delphi-Projekt → Tracker-Projekt (#1261).</summary>
  IAtlasTrackerProjectTable = interface(IAtlasTrackerRowTable)
    ['{CD3CBEEC-244A-4E5C-ABD1-916244F9A697}']
    /// <summary>Liefert Items.</summary>
    function GetItems: TArray<TAtlasTrackerProjectMapping>;
    /// <summary>Liefert Context.</summary>
    function GetContext: TAtlasTrackerProjectContext;
    /// <summary>Liefert Choices.</summary>
    function GetChoices: TArray<string>;
    /// <summary>Persönliche, dann die aus der .atlas.</summary>
    function Rows: TArray<TAtlasTrackerProjectMapping>;
    /// <summary>Projektkontext AContext setzen.</summary>
    procedure SetContext(const AContext: TAtlasTrackerProjectContext);
    /// <summary>Namen der Verbindungen zur Auswahl.</summary>
    procedure SetChoices(const ANames: TArray<string>);
    /// <summary>Ist eine vorhandene Zeile gewählt?</summary>
    function HasSelection: Boolean;
    /// <summary>Gewählte Zeile; ohne Auswahl eine leere Zuordnung.</summary>
    function SelectedRow: TAtlasTrackerProjectMapping;
    /// <summary>Gilt die Zuordnung AMapping für das aktuelle Projekt oder die Gruppe?</summary>
    function Covered(const AMapping: TAtlasTrackerProjectMapping): Boolean;
    /// <summary>Herkunft der Zuordnung AMapping (eigene oder aus der .atlas).</summary>
    function SourceOf(const AMapping: TAtlasTrackerProjectMapping): TAtlasTrackerProjectSource;
    /// <summary>Hinweis zur Zuordnung AMapping: nur lesbar, keine oder fehlende Verbindung.</summary>
    function NoteOf(const AMapping: TAtlasTrackerProjectMapping): TAtlasTrackerProjectNote;
    /// <summary>Stelle von AConnection in der Auswahl; -1 ohne.</summary>
    function ChoiceOf(const AConnection: string): Integer;
    /// <summary>Ein Pfad hat höchstens eine persönliche Zeile: False, wenn eine andere AMatch schon hat.</summary>
    function SetMatch(const AMatch: string): Boolean;
    /// <summary>Verbindung AChoice der Auswahlliste für die gewählte Zeile setzen; False ohne eigene Zeile.</summary>
    function SetConnection(AChoice: Integer): Boolean;
    /// <summary>Projekt AProject der gewählten Zeile setzen.</summary>
    procedure SetProject(const AProject: string);
    /// <summary>Arbeitskopien der gewählten Zeile (#1926); nur persönliche Zeilen.</summary>
    procedure SetPaths(const APaths: TArray<string>);
    /// <summary>Gruppe, die neue Kommentare im Tracker-Projekt der gewählten Zeile sieht (#2436); '' = alle. Nur
    /// persönliche Zeilen.</summary>
    procedure SetCommentVisibility(const AGroup: string);
    /// <summary>Versionsfeld der gewählten Zeile; '' = automatisch. Nur persönliche Zeilen.</summary>
    procedure SetVersionField(const AField: string);
    /// <summary>Zeile für AMatch wählen bzw. anlegen (mit der ersten Verbindung); False bei leerem Pfad.</summary>
    function Add(const AMatch: string): Boolean;
    /// <summary>Verweise auf die Verbindung AOld auf ANew umstellen.</summary>
    procedure RenameConnection(const AOld, ANew: string);
    /// <summary>Die geöffnete .groupproj, sonst die aktive .dproj; '' ohne Projekt.</summary>
    function CurrentMatch: string;
    /// <summary>Eigene Zuordnungen.</summary>
    property Items: TArray<TAtlasTrackerProjectMapping> read GetItems;
    /// <summary>Aktueller Projektkontext.</summary>
    property Context: TAtlasTrackerProjectContext read GetContext;
    /// <summary>Namen der wählbaren Verbindungen.</summary>
    property Choices: TArray<string> read GetChoices;
  end;

  /// <summary>Benannte Abfragen (#1262). Auswahl der Verbindung: 0 = „(alle)“, dann die Namen.</summary>
  IAtlasTrackerQueryTable = interface(IAtlasTrackerRowTable)
    ['{53CAF592-9215-4F64-9257-560FE0183657}']
    /// <summary>Liefert Items.</summary>
    function GetItems: TArray<TAtlasTrackerQuery>;
    /// <summary>Liefert Choices.</summary>
    function GetChoices: TArray<string>;
    /// <summary>Namen ANames der wählbaren Verbindungen setzen.</summary>
    procedure SetChoices(const ANames: TArray<string>);
    /// <summary>Gewählte Zeile; ohne Auswahl eine leere Abfrage.</summary>
    function SelectedRow: TAtlasTrackerQuery;
    /// <summary>0 für „(alle)“, sonst Stelle + 1; -1, wenn es die Verbindung nicht gibt.</summary>
    function ChoiceOf(const AConnection: string): Integer;
    /// <summary>Hinweis zur Abfrage AQuery, etwa ohne Suchtext.</summary>
    function NoteOf(const AQuery: TAtlasTrackerQuery): TAtlasTrackerQueryNote;
    /// <summary>False bei leerem oder vergebenem Namen.</summary>
    function SetName(const AName: string): Boolean;
    /// <summary>Suchtext AQuery der gewählten Zeile setzen, einzeilig.</summary>
    procedure SetQuery(const AQuery: string);
    /// <summary>Verbindung AChoice setzen; 0 heißt keine, sonst Eintrag AChoice - 1 der Auswahlliste.</summary>
    function SetConnection(AChoice: Integer): Boolean;
    /// <summary>Projekt AProject der gewählten Zeile setzen.</summary>
    procedure SetProject(const AProject: string);
    /// <summary>Gewählte Zeile durch AQuery ersetzen.</summary>
    procedure Replace(const AQuery: TAtlasTrackerQuery);
    /// <summary>Neue Zeile ohne Abfrage mit freiem Namen ABaseName, ABaseName 2 …</summary>
    procedure Add(const ABaseName: string);
    /// <summary>Namen der übrigen Zeilen (für den Dialog).</summary>
    function Taken: TArray<string>;
    /// <summary>Verweise auf die Verbindung AOld auf ANew umstellen.</summary>
    procedure RenameConnection(const AOld, ANew: string);
    /// <summary>Jetziger Name der Abfrage, die beim Laden AName hieß; AName, wenn es sie nicht gab oder nicht mehr
    /// gibt.</summary>
    function NameNow(const AName: string): string;
    /// <summary>Abfragen.</summary>
    property Items: TArray<TAtlasTrackerQuery> read GetItems;
    /// <summary>Namen der wählbaren Verbindungen.</summary>
    property Choices: TArray<string> read GetChoices;
  end;

  /// <summary>Textbausteine für Kommentare (#1278).</summary>
  IAtlasTrackerSnippetTable = interface(IAtlasTrackerRowTable)
    ['{BE3EF3A7-71E2-4334-965F-BD9425AD19DC}']
    /// <summary>Liefert Items.</summary>
    function GetItems: TArray<TAtlasCommentSnippet>;
    /// <summary>Liefert English.</summary>
    function GetEnglish: Boolean;
    /// <summary>Setzt English.</summary>
    procedure SetEnglish(AValue: Boolean);
    /// <summary>Ist noch Platz für einen weiteren Baustein?</summary>
    function CanAdd: Boolean;
    /// <summary>Baustein AName anhängen, solange Platz ist.</summary>
    procedure Add(const AName: string);
    /// <summary>Vorgegebene Bausteine in der Sprache der Oberfläche laden.</summary>
    procedure Defaults;
    /// <summary>Namen AName der gewählten Zeile setzen.</summary>
    procedure SetName(const AName: string);
    /// <summary>Text wie im Kommentar: Zeilen mit #10.</summary>
    procedure SetText(const AText: string);
    /// <summary>Eine Zeile in der Tabelle; Umbrüche als „⏎“.</summary>
    function Line(const AText: string): string;
    /// <summary>Bausteine.</summary>
    property Items: TArray<TAtlasCommentSnippet> read GetItems;
    /// <summary>Vorgaben auf Englisch statt Deutsch.</summary>
    property English: Boolean read GetEnglish write SetEnglish;
  end;

  /// <summary>Die vier Tabellen der Seite; Load und Save über die Schlüssel der Einstellungen.</summary>
  IAtlasTrackerSettingsTables = interface
    ['{15EE6308-9996-4531-B236-95AD7AA74AD1}']
    /// <summary>Liefert Connections.</summary>
    function GetConnections: IAtlasTrackerConnectionTable;
    /// <summary>Liefert Projects.</summary>
    function GetProjects: IAtlasTrackerProjectTable;
    /// <summary>Liefert Queries.</summary>
    function GetQueries: IAtlasTrackerQueryTable;
    /// <summary>Liefert Snippets.</summary>
    function GetSnippets: IAtlasTrackerSnippetTable;
    /// <summary>Tabellen über ARead aus den Einstellungen lesen.</summary>
    procedure Load(const ARead: TAtlasTrackerReadValue);
    /// <summary>Tabellen über AWrite in die Einstellungen schreiben.</summary>
    procedure Save(const AWrite: TAtlasTrackerWriteValue);
    /// <summary>Umbenannte Verbindungen und Abfragen in den eigenen Kacheln der Willkommensseite nachziehen: gelesen
    /// über ARead beim Speichern, geschrieben über AWrite nur, wenn eine Kachel betroffen ist.</summary>
    procedure SaveTiles(const ARead: TAtlasTrackerReadValue; const AWrite: TAtlasTrackerWriteValue);
    /// <summary>Verbindungsnamen an Projekte und Abfragen (Auswahl der Zeilen).</summary>
    procedure ShareNames;
    /// <summary>Verbindung umbenannt: Verweise in Projekten und Abfragen ziehen nach, die in den eigenen Kacheln bei
    /// SaveTiles.</summary>
    procedure ConnectionRenamed(const AOld, ANew: string);
    /// <summary>Verbindungen.</summary>
    property Connections: IAtlasTrackerConnectionTable read GetConnections;
    /// <summary>Zuordnungen der Projekte.</summary>
    property Projects: IAtlasTrackerProjectTable read GetProjects;
    /// <summary>Abfragen.</summary>
    property Queries: IAtlasTrackerQueryTable read GetQueries;
    /// <summary>Textbausteine für Kommentare.</summary>
    property Snippets: IAtlasTrackerSnippetTable read GetSnippets;
  end;

implementation

end.
