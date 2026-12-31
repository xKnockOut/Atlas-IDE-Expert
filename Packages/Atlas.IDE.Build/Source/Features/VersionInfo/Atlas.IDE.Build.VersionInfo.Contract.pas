/// <summary>Fenster „Versionsinfo“: Vertrag zwischen dem Kern und der IDE-Seite.</summary>
/// <remarks>
/// Fenster „Versionsinfo“ (#790): Vertrag zwischen dem Kern (Atlas.IDE.Build.VersionInfo.Providers.View: Tabelle aus
/// dem Stand der Projektoptionen, Pläne für Bearbeiten, „Für alle setzen“, „Abweichung entfernen“ und die Buildnummer)
/// und der IDE-Seite (Hosting, Shell). Der Stand kommt live aus den Projektoptionen der IDE, je Ebene mit den Werten,
/// die die Ebene selbst trägt; so zeigt das Fenster auch ungespeicherte Änderungen.</remarks>
unit Atlas.IDE.Build.VersionInfo.Contract;

interface

uses
  System.SysUtils;

const
  /// <summary>Optionen der Projektdatei, die das Fenster zeigt.</summary>
  cVerInfoMajor = 'VerInfo_MajorVer';
  cVerInfoMinor = 'VerInfo_MinorVer';
  cVerInfoRelease = 'VerInfo_Release';
  cVerInfoBuild = 'VerInfo_Build';
  cVerInfoInclude = 'VerInfo_IncludeVerInfo';
  cVerInfoAutoGen = 'VerInfo_AutoGenVersion';
  cVerInfoLocale = 'VerInfo_Locale';
  /// <summary>Liste „Name=Wert;Name=Wert“ (CompanyName, FileDescription, …).</summary>
  cVerInfoKeys = 'VerInfo_Keys';

type
  {$SCOPEDENUMS ON}
  /// <summary>Art einer Zeile: Number = ganze Zahl (Version, Build), Flag = true/false, Locale = Sprachkennung,
  /// Key = Eintrag aus VerInfo_Keys.</summary>
  TAtlasVersionRowKind = (Number, Flag, Locale, Key);

  /// <summary>Buildnummer durch Atlas erhöhen (dialogs.versionInfo.autoIncrement).</summary>
  TAtlasVersionAutoMode = (Off, Release, Always);

  /// <summary>Was an einer Eingabe nicht stimmt.</summary>
  TAtlasVersionProblem = (None, NotNumber, NotFlag);
  {$SCOPEDENUMS OFF}

  /// <summary>Ebene der Projektoptionen: die Basis oder eine Konfiguration, jeweils mit oder ohne die Plattformebene
  /// darunter (Platform leer = die Ebene selbst).</summary>
  TAtlasVersionSite = record
    IsBase: Boolean;
    Config: string;
    Platform: string;
    /// <summary>Ebene: Basis (AIsBase, ohne Konfiguration) oder Konfiguration AConfig, jeweils mit Plattform
    /// APlatform.</summary>
    class function Make(AIsBase: Boolean; const AConfig, APlatform: string): TAtlasVersionSite; static;
    /// <summary>Schlüssel für gleiche Ebenen: „B|“, „B|Win32“, „Release|“, „Release|Win64“.</summary>
    function Key: string;
    /// <summary>Ist AOther dieselbe Ebene?</summary>
    function Same(const AOther: TAtlasVersionSite): Boolean;
  end;

  /// <summary>Eine Spalte der Tabelle: die Basis oder eine Konfiguration (mit Plattform, sofern das Projekt welche
  /// kennt).</summary>
  TAtlasVersionColumn = record
    Site: TAtlasVersionSite;
  end;

  /// <summary>Werte, die eine Ebene selbst trägt (ohne Vererbung); nur nicht leere Werte zählen.</summary>
  TAtlasVersionLevel = record
    Site: TAtlasVersionSite;
    Names: TArray<string>;
    Values: TArray<string>;
    /// <summary>Eigener, nicht leerer Wert der Option.</summary>
    function TryGet(const AName: string; out AValue: string): Boolean;
    /// <summary>Kopie der Ebene mit dem Wert AValue für den Namen AName.</summary>
    function WithValue(const AName, AValue: string): TAtlasVersionLevel;
    /// <summary>Kopie der Ebene ohne den Namen AName.</summary>
    function Without(const AName: string): TAtlasVersionLevel;
  end;

  /// <summary>Stand der Versionsoptionen eines Projekts: die Spalten und die Werte aller Ebenen.</summary>
  TAtlasVersionSnapshot = record
    Project: string;
    Columns: TArray<TAtlasVersionColumn>;
    Levels: TArray<TAtlasVersionLevel>;
    /// <summary>Index der Ebene; -1 ohne.</summary>
    function LevelIndex(const ASite: TAtlasVersionSite): Integer;
  end;

  TAtlasVersionCell = record
    /// <summary>Wirksamer Wert (vererbt oder eigen).</summary>
    Value: string;
    /// <summary>Eine Ebene setzt den Wert; sonst gilt die Vorgabe der IDE.</summary>
    Present: Boolean;
    /// <summary>Die Spalte selbst trägt den Wert (bei Schlüsseln: weicht vom Geerbten ab); sonst geerbt.</summary>
    Own: Boolean;
    /// <summary>Weicht vom Wert der Spalte Basis ab.</summary>
    Differs: Boolean;
  end;

  /// <summary>Eine Zeile der Tabelle: ihre Art und ihr Name.</summary>
  TAtlasVersionRowRef = record
    Kind: TAtlasVersionRowKind;
    Name: string;
    /// <summary>Verweis auf die Zeile der Art AKind mit dem Namen AName.</summary>
    class function Make(AKind: TAtlasVersionRowKind; const AName: string): TAtlasVersionRowRef; static;
  end;

  TAtlasVersionRow = record
    Kind: TAtlasVersionRowKind;
    /// <summary>Option (VerInfo_Build) oder Name des Eintrags (CompanyName).</summary>
    Name: string;
    Cells: TArray<TAtlasVersionCell>;
    /// <summary>Mindestens eine Zelle weicht von der Basis ab.</summary>
    Differs: Boolean;
  end;

  TAtlasVersionTable = record
    Columns: TArray<TAtlasVersionColumn>;
    Rows: TArray<TAtlasVersionRow>;
    /// <summary>Index der Zeile; -1 ohne.</summary>
    function RowIndex(AKind: TAtlasVersionRowKind; const AName: string): Integer;
    /// <summary>Wirksamer Wert der Zelle; leer, wenn ihn keine Ebene setzt oder es die Zelle nicht gibt.</summary>
    function CellText(ARow, AColumn: Integer): string;
    /// <summary>Art und Name der Zeile; ohne die Zeile eine leere Angabe.</summary>
    function RowRefAt(ARow: Integer): TAtlasVersionRowRef;
    /// <summary>Ebene der Spalte; ohne die Spalte eine leere Angabe.</summary>
    function SiteAt(AColumn: Integer): TAtlasVersionSite;
  end;

  /// <summary>Eine Änderung der Projektoptionen: den eigenen Wert einer Ebene setzen oder entfernen.</summary>
  TAtlasVersionWrite = record
    Site: TAtlasVersionSite;
    Option: string;
    Value: string;
    /// <summary>Den eigenen Wert entfernen (Value ist dann leer); die Ebene erbt wieder.</summary>
    Remove: Boolean;
  end;

  /// <summary>Plan nach einem Build: Was Atlas schreibt und ob die eigene Zählung der IDE schon läuft.</summary>
  TAtlasVersionIncrement = record
    Writes: TArray<TAtlasVersionWrite>;
    /// <summary>Neue Buildnummer; 0 ohne Erhöhung.</summary>
    NewBuild: Integer;
    /// <summary>Die IDE zählt selbst (VerInfo_AutoGenVersion): Atlas erhöht nicht zusätzlich und weist darauf hin.
    /// </summary>
    IdeCounts: Boolean;
  end;

  /// <summary>Kern für die IDE-Seite (setzt die Shell aus Atlas.IDE.Build.VersionInfo.Providers.View): Tabelle aus dem
  /// Stand, Prüfung einer Eingabe, die Pläne für Bearbeiten, „Für alle setzen“ und „Abweichung entfernen“, der Stand
  /// nach den Schreibaufträgen und die Erhöhung der Buildnummer.</summary>
  IAtlasVersionInfoLogic = interface
    ['{C758AEAF-2AA7-4404-9B82-875C3B67263E}']
    /// <summary>Optionen, die der Stand je Ebene trägt (Zahlen, Schalter, Sprache, Schlüsselliste).</summary>
    function OptionNames: TArray<string>;
    /// <summary>Spalten der Tabelle aus allen Ebenen ASites: die Basis und je Konfiguration ihre Plattformen (ohne
    /// Plattformen die Konfiguration selbst). Die Plattformebenen der Basis sind keine Spalten; sie wirken über die
    /// Vererbung.</summary>
    function ColumnsOf(const ASites: TArray<TAtlasVersionSite>): TArray<TAtlasVersionColumn>;
    /// <summary>Tabelle aus dem Stand ASnapshot: eine Zeile je Versionsoption und je Schlüssel, eine Spalte je
    /// Ebene.</summary>
    function Table(const ASnapshot: TAtlasVersionSnapshot): TAtlasVersionTable;
    /// <summary>Prüft eine Eingabe für die Zeile und bringt sie in die Schreibweise der Projektdatei (Zahlen ohne
    /// Leerraum, Schalter als true/false).</summary>
    function Check(const ARow: TAtlasVersionRowRef; var AValue: string): TAtlasVersionProblem;
    /// <summary>Wert der Zelle setzen. Gleicht er dem Wirksamen, ändert sich nichts; leer wie „Abweichung
    /// entfernen“ (bei Schlüsseln ist leer ein gültiger Wert).</summary>
    function PlanEdit(const ASnapshot: TAtlasVersionSnapshot; const ASite: TAtlasVersionSite;
      const ARow: TAtlasVersionRowRef; const AValue: string): TArray<TAtlasVersionWrite>;
    /// <summary>Wert in die Basis schreiben und alle Abweichungen der Zeile entfernen.</summary>
    function PlanSetForAll(const ASnapshot: TAtlasVersionSnapshot; const ARow: TAtlasVersionRowRef;
      const AValue: string): TArray<TAtlasVersionWrite>;
    /// <summary>Die Zelle erbt wieder; die Basis hat nichts zu erben.</summary>
    function PlanRemove(const ASnapshot: TAtlasVersionSnapshot; const ASite: TAtlasVersionSite;
      const ARow: TAtlasVersionRowRef): TArray<TAtlasVersionWrite>;
    /// <summary>Stand nach den Schreibaufträgen.</summary>
    function Apply(const ASnapshot: TAtlasVersionSnapshot; const AWrites: TArray<TAtlasVersionWrite>):
      TAtlasVersionSnapshot;
    /// <summary>off, release, always (Groß-/Kleinschreibung gleich); alles andere ist off.</summary>
    function AutoModeOf(const AName: string): TAtlasVersionAutoMode;
    /// <summary>Buildnummer nach einem Build von AConfig und APlatform erhöhen, wenn AMode es verlangt, der Build
    /// gelungen ist, das Projekt die Versionsinfo einbindet und die IDE nicht selbst zählt (IdeCounts).</summary>
    function PlanIncrement(const ASnapshot: TAtlasVersionSnapshot; const AConfig, APlatform: string;
      AMode: TAtlasVersionAutoMode; ASucceeded: Boolean): TAtlasVersionIncrement;
  end;

  /// <summary>Stand der Versionsoptionen des Projekts AProject aus den Projektoptionen der IDE (Hauptthread); False,
  /// wenn es das Projekt nicht gibt.</summary>
  TAtlasVersionSnapshotLoader = reference to function(const AProject: string;
    out ASnapshot: TAtlasVersionSnapshot): Boolean;

  /// <summary>Schreibt AWrites in die Projektoptionen der IDE (Hauptthread); False, wenn eine Ebene fehlt.</summary>
  TAtlasVersionWriter = reference to function(const AProject: string; const AWrites: TArray<TAtlasVersionWrite>):
    Boolean;

  /// <summary>Ein Build des Benutzers ist fertig: Projektdatei, Konfiguration, Plattform und ob er gelang.</summary>
  TAtlasVersionBuilt = reference to procedure(const AProject, AConfig, APlatform: string; ASucceeded: Boolean);

  /// <summary>Die aktive Projektdatei; '' ohne Projekt.</summary>
  TAtlasVersionProject = reference to function: string;

  /// <summary>Einstellung dialogs.versionInfo.autoIncrement.</summary>
  TAtlasVersionAutoModeSource = reference to function: TAtlasVersionAutoMode;

  /// <summary>Was die IDE-Seite von der Shell braucht; setzt die Shell.</summary>
  TAtlasVersionInfoServices = record
    Logic: IAtlasVersionInfoLogic;
    Snapshot: TAtlasVersionSnapshotLoader;
    Write: TAtlasVersionWriter;
    Project: TAtlasVersionProject;
    AutoMode: TAtlasVersionAutoModeSource;
    /// <summary>Meldung in der Meldungsansicht.</summary>
    Message: TProc<string>;
  end;

implementation

{ TAtlasVersionSite }

class function TAtlasVersionSite.Make(AIsBase: Boolean; const AConfig, APlatform: string): TAtlasVersionSite;
begin
  Result := Default(TAtlasVersionSite);
  Result.IsBase := AIsBase;
  Result.Config := AConfig;
  Result.Platform := APlatform;
  if AIsBase then
  begin
    Result.Config := '';
  end;
end;

function TAtlasVersionSite.Key: string;
begin
  Result := LowerCase(Config) + '|' + LowerCase(Platform);
  if IsBase then
  begin
    Result := 'B|' + LowerCase(Platform);
  end;
end;

function TAtlasVersionSite.Same(const AOther: TAtlasVersionSite): Boolean;
begin
  Result := Key = AOther.Key;
end;

{ TAtlasVersionRowRef }

class function TAtlasVersionRowRef.Make(AKind: TAtlasVersionRowKind; const AName: string): TAtlasVersionRowRef;
begin
  Result := Default(TAtlasVersionRowRef);
  Result.Kind := AKind;
  Result.Name := AName;
end;

{ TAtlasVersionLevel }

function TAtlasVersionLevel.TryGet(const AName: string; out AValue: string): Boolean;
var
  mIndex: Integer;
begin
  AValue := '';
  Result := False;
  for mIndex := 0 to High(Names) do
  begin
    if SameText(Names[mIndex], AName) then
    begin
      AValue := Values[mIndex];
      Result := AValue <> '';
      Exit;
    end;
  end;
end;

function TAtlasVersionLevel.WithValue(const AName, AValue: string): TAtlasVersionLevel;
var
  mLevel: TAtlasVersionLevel;
  mIndex: Integer;
begin
  // Über eine lokale Ebene, weil Result bei „L := L.WithValue(…)“ dieselbe Variable sein kann.
  mLevel.Site := Site;
  mLevel.Names := Copy(Names);
  mLevel.Values := Copy(Values);
  for mIndex := 0 to High(mLevel.Names) do
  begin
    if SameText(mLevel.Names[mIndex], AName) then
    begin
      mLevel.Values[mIndex] := AValue;
      Result := mLevel;
      Exit;
    end;
  end;
  SetLength(mLevel.Names, Length(mLevel.Names) + 1);
  SetLength(mLevel.Values, Length(mLevel.Values) + 1);
  mLevel.Names[High(mLevel.Names)] := AName;
  mLevel.Values[High(mLevel.Values)] := AValue;
  Result := mLevel;
end;

function TAtlasVersionLevel.Without(const AName: string): TAtlasVersionLevel;
var
  mLevel: TAtlasVersionLevel;
  mIndex: Integer;
begin
  mLevel := Default(TAtlasVersionLevel);
  mLevel.Site := Site;
  for mIndex := 0 to High(Names) do
  begin
    if not SameText(Names[mIndex], AName) then
    begin
      SetLength(mLevel.Names, Length(mLevel.Names) + 1);
      SetLength(mLevel.Values, Length(mLevel.Values) + 1);
      mLevel.Names[High(mLevel.Names)] := Names[mIndex];
      mLevel.Values[High(mLevel.Values)] := Values[mIndex];
    end;
  end;
  Result := mLevel;
end;

{ TAtlasVersionSnapshot }

function TAtlasVersionSnapshot.LevelIndex(const ASite: TAtlasVersionSite): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(Levels) do
  begin
    if Levels[mIndex].Site.Same(ASite) then
    begin
      Exit(mIndex);
    end;
  end;
end;

{ TAtlasVersionTable }

function TAtlasVersionTable.RowIndex(AKind: TAtlasVersionRowKind; const AName: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(Rows) do
  begin
    if (Rows[mIndex].Kind = AKind) and SameText(Rows[mIndex].Name, AName) then
    begin
      Exit(mIndex);
    end;
  end;
end;

function TAtlasVersionTable.CellText(ARow, AColumn: Integer): string;
begin
  Result := '';
  if (ARow >= 0) and (ARow <= High(Rows)) and (AColumn >= 0) and (AColumn <= High(Rows[ARow].Cells)) and
    Rows[ARow].Cells[AColumn].Present then
  begin
    Result := Rows[ARow].Cells[AColumn].Value;
  end;
end;

function TAtlasVersionTable.RowRefAt(ARow: Integer): TAtlasVersionRowRef;
begin
  Result := Default(TAtlasVersionRowRef);
  if (ARow >= 0) and (ARow <= High(Rows)) then
  begin
    Result := TAtlasVersionRowRef.Make(Rows[ARow].Kind, Rows[ARow].Name);
  end;
end;

function TAtlasVersionTable.SiteAt(AColumn: Integer): TAtlasVersionSite;
begin
  Result := Default(TAtlasVersionSite);
  if (AColumn >= 0) and (AColumn <= High(Columns)) then
  begin
    Result := Columns[AColumn].Site;
  end;
end;

end.
