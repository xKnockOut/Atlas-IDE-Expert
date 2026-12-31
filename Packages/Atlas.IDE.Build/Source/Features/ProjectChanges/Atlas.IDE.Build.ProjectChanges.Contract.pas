/// <summary>Vertrag des Fensters „Projektänderungen“ zwischen Kern und IDE-Seite: Änderungen, Stand davor, Logik und
/// Dienste.</summary>
/// <remarks>
/// Fenster „Projektänderungen“ (#561): Vertrag zwischen dem Kern (Atlas.IDE.Build.ProjectChanges.Providers.View:
/// Antwort lesen, Argumente bauen, „Rückgängig“ als neuer Wert) und der IDE-Seite (Hosting). Die Zeilen kommen fertig
/// vom Server (atlas.server.projectChanges): je Änderung ein Text mit Konfiguration und Plattform; das Plugin wertet
/// die Projektdatei nicht selbst aus.</remarks>
unit Atlas.IDE.Build.ProjectChanges.Contract;

interface

uses
  System.SysUtils;

type
  {$SCOPEDENUMS ON}
  /// <summary>Art einer Änderung; Other sind Units, Packages, Konfigurationen und Plattformen (ohne „Rückgängig“).
  /// </summary>
  TAtlasProjectChangeKind = (EntryAdded, EntryRemoved, ValueSet, ValueChanged, ValueRemoved, Other);

  /// <summary>Womit der Stand vor der Änderung kommt.</summary>
  TAtlasProjectBaselineSource = (Commit, Opened);

  /// <summary>Ausgang von „Rückgängig“: Done = alles zurückgenommen, Partial = nur ein Teil der Ebenen, Unavailable =
  /// nichts (Ebene oder Eintrag nicht gefunden).</summary>
  TAtlasProjectUndoOutcome = (Done, Partial, Unavailable);
  {$SCOPEDENUMS OFF}

  /// <summary>Ebene der Projektoptionen, auf der die Option in einer Spalte gesetzt wird.</summary>
  TAtlasProjectChangeSite = record
    Known: Boolean;
    /// <summary>Ebene Projekt (Base); Config ist dann leer.</summary>
    IsBase: Boolean;
    Config: string;
    /// <summary>Plattformebene; '' = die Ebene selbst.</summary>
    Platform: string;
    /// <summary>Schlüssel für gleiche Ebenen („B||“, „Debug|Win64“).</summary>
    function Key: string;
  end;

  TAtlasProjectChangeColumn = record
    Config: string;
    Platform: string;
    Site: TAtlasProjectChangeSite;
  end;

  TAtlasProjectChange = record
    Kind: TAtlasProjectChangeKind;
    Option: string;
    Item: string;
    OldValue: string;
    NewValue: string;
    Scope: string;
    /// <summary>Die Zeile für die Liste.</summary>
    Text: string;
    /// <summary>Der Server hält die Änderung für zurücknehmbar (eine Option, kein einzelner Schlüssel).</summary>
    CanUndo: Boolean;
    Columns: TArray<TAtlasProjectChangeColumn>;
    /// <summary>Verschiedene Ebenen, auf denen „Rückgängig“ wirkt (je Ebene einmal), nur bekannte.</summary>
    function Sites: TArray<TAtlasProjectChangeSite>;
    /// <summary>Hat jede Spalte eine bekannte Ebene?</summary>
    function HasKnownSites: Boolean;
  end;

  TAtlasProjectChangeSet = record
    Changes: TArray<TAtlasProjectChange>;
    /// <summary>Unterschiede ohne Wirkung, die nicht erscheinen.</summary>
    Hidden: Integer;
    /// <summary>„3 Änderungen ohne Wirkung ausgeblendet“; '' ohne.</summary>
    HiddenText: string;
  end;

  /// <summary>Der Stand der Projektdatei davor: Text und Herkunft; Found = False, wenn es keinen gibt.</summary>
  TAtlasProjectBaseline = record
    Found: Boolean;
    Text: string;
    Source: TAtlasProjectBaselineSource;
  end;

  /// <summary>Befehl im Hintergrund an den laufenden Server; ADone läuft im Hauptthread. False = nicht gestartet.
  /// </summary>
  TAtlasProjectChangesRun = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;

  /// <summary>Die aktive Projektdatei; '' ohne Projekt.</summary>
  TAtlasProjectChangesProject = reference to function: string;

  /// <summary>Stand der Projektdateien davor. Nur im Hauptthread.</summary>
  IAtlasProjectBaselines = interface
    ['{3FA6B81D-07C9-4E52-B4D8-92E1C75A6F30}']
    /// <summary>Hält den Text jedes offenen Projekts fest, das noch nicht bekannt ist.</summary>
    procedure RememberOpened;
    /// <summary>Stand von AProject davor holen (Versionsverwaltung, sonst Stand beim Öffnen); ADone läuft im
    /// Hauptthread, ohne Versionsverwaltung noch im Aufruf.</summary>
    procedure Load(const AProject: string; const ADone: TProc<TAtlasProjectBaseline>);
  end;

  /// <summary>Text der Projektdatei, wie die IDE ihn jetzt hat; False, wenn sie ihn nicht liefert.</summary>
  TAtlasProjectText = reference to function(const AProject: string; out AText: string): Boolean;

  /// <summary>Bytes der Projektdatei im letzten Commit; läuft im Hintergrund. False ohne.</summary>
  TAtlasProjectCommittedBytes = reference to function(const AProject: string; out ABytes: TBytes): Boolean;

  /// <summary>AWork im Hintergrund, danach ADone im Hauptthread; False, wenn es keine Versionsverwaltung gibt (dann
  /// läuft keins von beiden).</summary>
  TAtlasProjectBackground = reference to function(const AWork, ADone: TProc): Boolean;

  /// <summary>Was IAtlasProjectBaselines von der IDE braucht.</summary>
  TAtlasProjectBaselineAccess = record
    /// <summary>Die offenen Projektdateien.</summary>
    Projects: TFunc<TArray<string>>;
    Text: TAtlasProjectText;
    Committed: TAtlasProjectCommittedBytes;
    Background: TAtlasProjectBackground;
  end;

  /// <summary>Hat das Projekt in der IDE ungespeicherte Änderungen?</summary>
  TAtlasProjectChangesModified = reference to function(const AProject: string): Boolean;

  /// <summary>„Rückgängig“ in den Projektoptionen der IDE. Nur im Hauptthread.</summary>
  IAtlasProjectUndo = interface
    ['{A94C2E75-D18B-4F06-8E3A-5B70F6C1D928}']
    /// <summary>Nimmt AChange auf jeder Ebene zurück, auf der die Option in den betroffenen Spalten gesetzt
    /// wird.</summary>
    function Undo(const AProject: string; const AChange: TAtlasProjectChange): TAtlasProjectUndoOutcome;
  end;

  /// <summary>Eigener Wert der Option auf der Ebene ASite; False, wenn es die Ebene nicht gibt.</summary>
  TAtlasProjectOwnValue = reference to function(const AProject: string; const ASite: TAtlasProjectChangeSite;
    const AOption: string; out AValue: string): Boolean;

  /// <summary>Setzt den eigenen Wert der Option auf der Ebene ASite; False, wenn es die Ebene nicht gibt.</summary>
  TAtlasProjectSetOwnValue = reference to function(const AProject: string; const ASite: TAtlasProjectChangeSite;
    const AOption, AValue: string): Boolean;

  /// <summary>Was die IDE-Seite vom Kern bekommt; setzt die Shell.</summary>
  IAtlasProjectChangesLogic = interface
    ['{2D34E796-18EF-4E08-9899-C90A62773A96}']
    /// <summary>Antwort des Servers lesen; False bei leerer oder unlesbarer Antwort.</summary>
    function Read(const AText: string; out ASet: TAtlasProjectChangeSet): Boolean;
    /// <summary>Argumente des Befehls als JSON-Array: Projektdatei und Stand davor.</summary>
    function Arguments(const AProject, AOldText: string): string;
    /// <summary>Text einer Projektdatei aus ihren Bytes (BOM wird erkannt, sonst UTF-8).</summary>
    function TextOfBytes(const ABytes: TBytes): string;
    /// <summary>Neuer Wert der Option auf einer Ebene, deren eigener Wert ACurrent ist; False, wenn die Änderung
    /// dort nichts zum Zurücknehmen findet (Eintrag nicht in der Liste) oder keine Option ist.</summary>
    function UndoValue(const AChange: TAtlasProjectChange; const ACurrent: string;
      out ANew: string): Boolean;
  end;

  /// <summary>Was die IDE-Seite von der Shell braucht; setzt die Shell.</summary>
  TAtlasProjectChangesServices = record
    Logic: IAtlasProjectChangesLogic;
    Run: TAtlasProjectChangesRun;
    Project: TAtlasProjectChangesProject;
    Baselines: IAtlasProjectBaselines;
    Modified: TAtlasProjectChangesModified;
    Undo: IAtlasProjectUndo;
    /// <summary>Meldung in der Meldungsansicht.</summary>
    Message: TProc<string>;
  end;

implementation

{ TAtlasProjectChangeSite }

function TAtlasProjectChangeSite.Key: string;
begin
  Result := Config + '|' + Platform;
  if IsBase then
  begin
    Result := 'B|' + Platform;
  end;
end;

{ TAtlasProjectChange }

function TAtlasProjectChange.Sites: TArray<TAtlasProjectChangeSite>;
var
  mColumn: TAtlasProjectChangeColumn;
  mKeys: TArray<string>;
  mKey: string;
  mKnown: Boolean;
  mSeen: string;
begin
  Result := nil;
  mKeys := nil;
  for mColumn in Columns do
  begin
    if not mColumn.Site.Known then
    begin
      Continue;
    end;
    mKey := mColumn.Site.Key;
    mKnown := False;
    for mSeen in mKeys do
    begin
      mKnown := mKnown or (mSeen = mKey);
    end;
    if not mKnown then
    begin
      mKeys := mKeys + [mKey];
      Result := Result + [mColumn.Site];
    end;
  end;
end;

function TAtlasProjectChange.HasKnownSites: Boolean;
var
  mColumn: TAtlasProjectChangeColumn;
begin
  Result := Length(Columns) > 0;
  for mColumn in Columns do
  begin
    Result := Result and mColumn.Site.Known;
  end;
end;

end.
