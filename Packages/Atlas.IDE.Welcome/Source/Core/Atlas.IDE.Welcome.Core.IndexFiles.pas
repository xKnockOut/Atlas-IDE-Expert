/// <summary>Dateien der zuletzt geöffneten Projekte für das Suchfeld, gelesen aus dem Index-Cache des
/// Servers.</summary>
/// <remarks>
/// Dateien der zuletzt geöffneten Projekte für das Suchfeld der
/// Willkommensseite (#760), aus dem Index-Cache des Servers (#16) auf der
/// Platte, ohne laufenden Server. Das Plugin bindet Atlas.Common nicht ein;
/// Kopf, Prüfsumme und Grundwerte des Formats liest es wie der Server über
/// Atlas.Text.IndexCache. Gelesen werden Kopf mit Prüfsumme, Texttabelle und
/// die Köpfe der Units; Symbol- und Verwendungsblöcke werden übersprungen. Andere Version,
/// falsche Prüfsumme oder fremder Inhalt ergeben eine leere Liste statt
/// Unsinn.
/// Ablage: &lt;Cache&gt;\Atlas\Index\&lt;IDE-Version&gt;\&lt;Schlüssel&gt;\index-&lt;Format&gt;.atlasidx
/// (Formatversion im Namen wie TIndexCacheDirectory.CacheFileName). Der
/// Schlüssel ist ein Hash über Projekt, Konfiguration, Suchpfade usw.
/// (TIndexProjectFiles.Signature) und lässt sich ohne das Projekt nicht
/// nachrechnen. Welches Projekt ein Cache beschreibt, steht deshalb in ihm
/// selbst: Die Hauptdatei (.dpr/.dpk) ist eine seiner Units. Der gemeinsame
/// Bibliotheks-Cache (Ordner „Bibliothek\&lt;Schlüssel&gt;“) gehört keinem Projekt.
/// Der Reiter „Gemerkt“ (#755) sucht die Unit eines Favoriten auch unter den
/// Bibliotheks-Units (ReadAll, LibraryCacheFiles, LoadUnits).
/// Nur SysUtils und Classes: läuft ohne Windows-Unit und in den Tests.</remarks>
unit Atlas.IDE.Welcome.Core.IndexFiles;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections;

type
  TAtlasIndexFile = record
    UnitName: string;
    FileName: string;
  end;

  /// <summary>Ein Projekt-Cache: Hauptdatei, Datei und Alter, Units ohne Bibliothek.</summary>
  TAtlasIndexProject = record
    MainFile: string;
    CacheFile: string;
    /// <summary>Änderungszeit der Cache-Datei; der neueste Cache gewinnt (mehrere Konfigurationen).</summary>
    Stamp: TDateTime;
    Files: TArray<TAtlasIndexFile>;
  end;

  TAtlasWelcomeIndexFiles = class
  public const
    // Immer wie TIndexCache.cFormatVersion, weil Plugin und Server dasselbe Cache-Format lesen (Test
    // FormatVersionMatchesServer). 20: Verweise der inline-Rümpfe (#1017), 21: Hinweise im Unit-Kopf (#1018),
    // 22: Typparameter ohne Einschränkungstypen (#1029), 23: Unit-Name kein Hinweis (#1018), 24: Parser-Lücken
    // #848, #849, #861, #862, 25: Methodenzuordnungen je Klasse, 26: Namen ohne Escape-& (#1137), 27: Codepage-
    // Strings (#1140), 28: Begründungen (#1123), 29: Prozedurtypen vollständig (#1326). 19 (#1001) fehlte hier,
    // die Willkommensseite fand deshalb keinen Cache. 30: inline-Routinen ohne Verweise (#1381).
    // 31: Typargumente je Vorfahr. 33: Folgemuster im Unit-Kopf (#1890). 34: Mitglied in Typverweisen der
    // InlineRefs (#2309). 35: Mitglieder von Parametern in den InlineRefs (#2309). 36: Besitz je Parameter.
    // 37: lokale Routinen der Projekt-Units. 38 bis 40 (Parser-Lücken, #3131, #3133) fehlten hier.
    // 41: Art je Verwendung (#2994). 42: Besitz-Zusammenfassung mit Kennzeichen r (#3324). 43: Units nur in
    // inaktiven Zweigen und Zeile des ersten Parserfehlers im Unit-Kopf (#2993). 44: Defines-Schlüssel im
    // Unit-Kopf (#3983).
    cFormatVersion = 44;
    cIndexFolder = 'Index';
    cLibraryFolder = 'Bibliothek';
  private
    /// <summary>Dateien aus dem Inhalt einer Cache-Datei; AWithLibrary: auch Bibliotheksdateien; AReason: Grund ohne
    /// Dateien.</summary>
    class function ReadEntries(const AData: TBytes; AWithLibrary: Boolean;
      out AReason: string): TArray<TAtlasIndexFile>; static;
  public
    /// <summary>Name der Cache-Datei mit der Formatversion wie beim Server (index-29.atlasidx).</summary>
    class function CacheFileName: string; static;
    /// <summary>Units des Caches ohne die der Bibliothek; leer, wenn AData kein gültiger Cache in Format 15
    /// ist.</summary>
    class function Read(const AData: TBytes): TArray<TAtlasIndexFile>; overload; static;
    /// <summary>Wie oben; AReason nennt bei leerem Ergebnis den Grund ('' = gültig).</summary>
    class function Read(const AData: TBytes; out AReason: string): TArray<TAtlasIndexFile>; overload; static;
    /// <summary>Alle Units des Caches samt Bibliothek (#755); leer bei ungültigem Cache.</summary>
    class function ReadAll(const AData: TBytes): TArray<TAtlasIndexFile>; static;
    /// <summary>Units samt Bibliothek aus der Cache-Datei AFileName; leer, wenn sie fehlt, gesperrt oder ungültig
    /// ist.</summary>
    class function LoadUnits(const AFileName: string): TArray<TAtlasIndexFile>; static;
    /// <summary>Gemeinsame Bibliotheks-Caches unter ARoot\Index\*\Bibliothek\*\CacheFileName.</summary>
    class function LibraryCacheFiles(const ARoot: string): TArray<string>; static;
    /// <summary>Hauptdatei (.dpr, .dpk) unter AFiles; '' ohne.</summary>
    class function MainFileOf(const AFiles: TArray<TAtlasIndexFile>): string; static;
    /// <summary>Alle Projekt-Caches unter ARoot\Index\*\*\CacheFileName, ohne Bibliothek.</summary>
    class function CacheFiles(const ARoot: string): TArray<string>; static;
    /// <summary>AProjectFile (.dproj, .dpr, .dpk) und AMainFile benennen dasselbe Projekt: gleicher Pfad ohne
    /// Endung.</summary>
    class function SameProject(const AProjectFile, AMainFile: string): Boolean; static;
    /// <summary>Formular zu einer Unit: .dfm oder .fmx daneben ('' ohne).</summary>
    class function FormOf(const AUnitFile: string): string; static;
    /// <summary>Datei der Unit AUnitName unter AFiles; '' ohne.</summary>
    class function FindUnit(const AFiles: TArray<TAtlasIndexFile>; const AUnitName: string): string; static;
  end;

  /// <summary>Hält die gelesenen Caches; Refresh liest nur neue oder geänderte Dateien.</summary>
  TAtlasIndexProjects = class
  private
    FRoot: string;
    FProjects: TDictionary<string, TAtlasIndexProject>;
  public
    /// <summary>Leere Liste der Projekte für den Cache-Ordner ARoot.</summary>
    constructor Create(const ARoot: string);
    destructor Destroy; override;
    /// <summary>Ordner neu durchsuchen; nicht lesbare oder ungültige Caches fallen weg.</summary>
    procedure Refresh;
    /// <summary>Je Hauptdatei der neueste Cache, neueste zuerst.</summary>
    function Projects: TArray<TAtlasIndexProject>;
    /// <summary>Units des neuesten Caches zu AProjectFile; leer ohne Cache.</summary>
    function FilesOf(const AProjectFile: string): TArray<TAtlasIndexFile>;
    /// <summary>Cache-Ordner, in dem die Projekte gesucht werden.</summary>
    property Root: string read FRoot;
  end;

implementation

uses
  System.Generics.Defaults,
  Atlas.Text.IndexCache,
  Atlas.Text.PathKeys;

const
  /// <summary>Felder der Präfix-Zählung je Eintrag des Indexcaches (#452).</summary>
  cPrefixCountFields = 6;
  cFlagLibrary = 1;

{ TAtlasWelcomeIndexFiles }

class function TAtlasWelcomeIndexFiles.CacheFileName: string;
begin
  Result := Format('index-%d.atlasidx', [cFormatVersion]);
end;

class function TAtlasWelcomeIndexFiles.Read(const AData: TBytes): TArray<TAtlasIndexFile>;
var
  mReason: string;
begin
  Result := Read(AData, mReason);
end;

class function TAtlasWelcomeIndexFiles.Read(const AData: TBytes; out AReason: string): TArray<TAtlasIndexFile>;
begin
  Result := ReadEntries(AData, False, AReason);
end;

class function TAtlasWelcomeIndexFiles.ReadAll(const AData: TBytes): TArray<TAtlasIndexFile>;
var
  mReason: string;
begin
  Result := ReadEntries(AData, True, mReason);
end;

function ReadStrings(var AReader: TIndexCacheReader): TArray<string>;
var
  mIndex, mSize: Integer;
begin
  SetLength(Result, AReader.ReadCount);
  for mIndex := 0 to High(Result) do
  begin
    mSize := AReader.ReadCount;
    if AReader.Position + mSize > AReader.Limit then
    begin
      TIndexCacheReader.Fail;
    end;
    Result[mIndex] := TEncoding.UTF8.GetString(AReader.Data, AReader.Position, mSize);
    Inc(AReader.Position, mSize);
  end;
end;

/// <summary>Folgemuster der gelernten Vorschläge (#1890): je Muster Auslöser, Folge, Zahl und Zeilen.</summary>
procedure SkipPatterns(var AReader: TIndexCacheReader);
var
  mIndex: Integer;
begin
  for mIndex := 1 to AReader.ReadCount do
  begin
    AReader.ReadVar; // Auslöser
    AReader.ReadVar; // Folge
    AReader.ReadVar; // Zahl
    AReader.SkipList; // Zeilen der Belege
  end;
end;

/// <summary>Ein Unit-Eintrag; liefert seine Flags. Alles außer Name und Datei wird übersprungen.</summary>
function ReadEntry(var AReader: TIndexCacheReader; const AStrings: TArray<string>;
  out AEntry: TAtlasIndexFile): Integer;
var
  mPart: Integer;
begin
  AEntry.UnitName := AReader.ReadString(AStrings);
  AEntry.FileName := AReader.ReadString(AStrings);
  AReader.ReadVar; // Zeitstempel
  AReader.ReadVar; // Hash
  Result := AReader.ReadCount;
  AReader.SkipList; // uses (interface)
  AReader.SkipList; // uses (implementation)
  AReader.SkipList; // Units nur in inaktiven Zweigen (#2993)
  AReader.ReadVar; // Zeile des ersten Parserfehlers (#2993)
  AReader.SkipList; // Include-Dateien
  AReader.SkipList; // Include-Zeitstempel
  for mPart := 1 to cPrefixCountFields do
  begin
    AReader.ReadVar; // Präfix-Zählung (#452): je Art Anzahl und mit Präfix
  end;
  AReader.SkipList; // Hinweise im Unit-Kopf (#1018)
  AReader.ReadVar; // Grund hinter deprecated
  AReader.SkipList; // Begründungen der Unit (#1123)
  SkipPatterns(AReader);
  AReader.ReadVar; // Defines-Schlüssel (#3983)
  AReader.ReadVar; // Symbolzahl
  AReader.ReadVar; // nicht verfügbar
  AReader.ReadVar; // lokale Routinen
  AReader.Skip(AReader.ReadCount); // Symbolblock
  AReader.ReadVar; // Verwendungszahl
  AReader.Skip(AReader.ReadCount); // Verwendungsblock
  if AEntry.FileName = '' then
  begin
    TIndexCacheReader.Fail;
  end;
end;

/// <summary>Einträge nach Prüfsumme; wirft EIndexCacheFormat bei kaputtem Inhalt.</summary>
function ReadUnits(var AReader: TIndexCacheReader; AWithLibrary: Boolean): TArray<TAtlasIndexFile>;
var
  mStrings: TArray<string>;
  mFound: TList<TAtlasIndexFile>;
  mIndex: Integer;
  mEntry: TAtlasIndexFile;
begin
  mStrings := ReadStrings(AReader);
  mFound := TList<TAtlasIndexFile>.Create;
  try
    for mIndex := 1 to AReader.ReadCount do
    begin
      if ((ReadEntry(AReader, mStrings, mEntry) and cFlagLibrary) = 0) or AWithLibrary then
      begin
        mFound.Add(mEntry);
      end;
    end;
    if AReader.Position <> AReader.Limit then
    begin
      TIndexCacheReader.Fail;
    end;
    Result := mFound.ToArray;
  finally
    mFound.Free;
  end;
end;

class function TAtlasWelcomeIndexFiles.ReadEntries(const AData: TBytes; AWithLibrary: Boolean;
  out AReason: string): TArray<TAtlasIndexFile>;
const
  // Gründe fürs Protokoll.
  cNoIndex = 'kein Atlas-Index (Kopf fehlt)';
  cOtherVersion = 'andere Formatversion';
  cChecksum = 'Prüfsumme stimmt nicht';
  cDamaged = 'Inhalt beschädigt';
var
  mReader: TIndexCacheReader;
begin
  Result := nil;
  AReason := cNoIndex;
  if not TIndexCacheReader.HasMagic(AData) then
  begin
    Exit;
  end;
  mReader.Data := AData;
  mReader.Position := Length(cIndexCacheMagic);
  mReader.Limit := Length(AData);
  try
    if mReader.ReadVar <> cFormatVersion then
    begin
      AReason := cOtherVersion;
    end
    else if not mReader.ChecksumMatches then
    begin
      AReason := cChecksum;
    end
    else
    begin
      Result := ReadUnits(mReader, AWithLibrary);
      AReason := '';
    end;
  except
    on EIndexCacheFormat do
    begin
      Result := nil;
      AReason := cDamaged;
    end;
  end;
end;

class function TAtlasWelcomeIndexFiles.MainFileOf(const AFiles: TArray<TAtlasIndexFile>): string;
var
  mEntry: TAtlasIndexFile;
  mExtension: string;
begin
  Result := '';
  for mEntry in AFiles do
  begin
    mExtension := LowerCase(ExtractFileExt(mEntry.FileName));
    if (mExtension = '.dpr') or (mExtension = '.dpk') then
    begin
      Exit(mEntry.FileName);
    end;
  end;
end;

class function TAtlasWelcomeIndexFiles.SameProject(const AProjectFile, AMainFile: string): Boolean;
begin
  Result := (AProjectFile <> '') and (AMainFile <> '') and
    TPathKeys.Same(ChangeFileExt(AProjectFile, ''), ChangeFileExt(AMainFile, ''));
end;

class function TAtlasWelcomeIndexFiles.FormOf(const AUnitFile: string): string;
begin
  Result := ChangeFileExt(AUnitFile, '.dfm');
  if FileExists(Result) then
  begin
    Exit;
  end;
  Result := ChangeFileExt(AUnitFile, '.fmx');
  if not FileExists(Result) then
  begin
    Result := '';
  end;
end;

function SubFolders(const AFolder: string): TArray<string>;
var
  mSearch: TSearchRec;
begin
  Result := nil;
  if FindFirst(IncludeTrailingPathDelimiter(AFolder) + '*', faDirectory, mSearch) <> 0 then
  begin
    Exit;
  end;
  try
    repeat
      if ((mSearch.Attr and faDirectory) <> 0) and (mSearch.Name <> '.') and (mSearch.Name <> '..') then
      begin
        Result := Result + [IncludeTrailingPathDelimiter(AFolder) + mSearch.Name];
      end;
    until FindNext(mSearch) <> 0;
  finally
    FindClose(mSearch);
  end;
end;

class function TAtlasWelcomeIndexFiles.LibraryCacheFiles(const ARoot: string): TArray<string>;
var
  mVersion, mKey, mFileName: string;
begin
  Result := nil;
  if ARoot = '' then
  begin
    Exit;
  end;
  // Der Server legt je Bibliotheks-Schlüssel (Plattform, Suchpfade) einen Ordner unter „Bibliothek“ an.
  for mVersion in SubFolders(IncludeTrailingPathDelimiter(ARoot) + cIndexFolder) do
  begin
    for mKey in SubFolders(IncludeTrailingPathDelimiter(mVersion) + cLibraryFolder) do
    begin
      mFileName := IncludeTrailingPathDelimiter(mKey) + CacheFileName;
      if FileExists(mFileName) then
      begin
        Result := Result + [mFileName];
      end;
    end;
  end;
end;

function ReadBytes(const AFileName: string): TBytes;
var
  mStream: TFileStream;
begin
  // Der Server kann die Datei gerade schreiben: nur lesen, Schreiben anderer zulassen.
  mStream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, mStream.Size);
    if Length(Result) > 0 then
    begin
      mStream.ReadBuffer(Result[0], Length(Result));
    end;
  finally
    mStream.Free;
  end;
end;

class function TAtlasWelcomeIndexFiles.LoadUnits(const AFileName: string): TArray<TAtlasIndexFile>;
begin
  Result := nil;
  if not FileExists(AFileName) then
  begin
    Exit;
  end;
  try
    Result := ReadAll(ReadBytes(AFileName));
  except
    // Gesperrt oder gerade verschwunden: wie ohne Cache.
    on EStreamError do
      Result := nil;
    on EInOutError do
      Result := nil;
  end;
end;

class function TAtlasWelcomeIndexFiles.CacheFiles(const ARoot: string): TArray<string>;
var
  mVersion, mKey, mFileName: string;
begin
  Result := nil;
  if ARoot = '' then
  begin
    Exit;
  end;
  for mVersion in SubFolders(IncludeTrailingPathDelimiter(ARoot) + cIndexFolder) do
  begin
    for mKey in SubFolders(mVersion) do
    begin
      if SameText(ExtractFileName(mKey), cLibraryFolder) then
      begin
        Continue;
      end;
      mFileName := IncludeTrailingPathDelimiter(mKey) + CacheFileName;
      if FileExists(mFileName) then
      begin
        Result := Result + [mFileName];
      end;
    end;
  end;
end;

class function TAtlasWelcomeIndexFiles.FindUnit(const AFiles: TArray<TAtlasIndexFile>; const AUnitName: string): string;
var
  mEntry: TAtlasIndexFile;
begin
  Result := '';
  if Trim(AUnitName) = '' then
  begin
    Exit;
  end;
  for mEntry in AFiles do
  begin
    if SameText(mEntry.UnitName, Trim(AUnitName)) then
    begin
      Exit(mEntry.FileName);
    end;
  end;
end;

{ TAtlasIndexProjects }

constructor TAtlasIndexProjects.Create(const ARoot: string);
begin
  inherited Create;
  FRoot := ARoot;
  FProjects := TDictionary<string, TAtlasIndexProject>.Create;
end;

destructor TAtlasIndexProjects.Destroy;
begin
  FProjects.Free;
  inherited;
end;

/// <summary>Cache AFileName mit Zeitstempel AStamp lesen; gesperrt oder verschwunden ergibt keine Units.</summary>
function LoadProject(const AFileName: string; AStamp: TDateTime): TAtlasIndexProject;
begin
  Result := Default(TAtlasIndexProject);
  Result.CacheFile := AFileName;
  Result.Stamp := AStamp;
  try
    Result.Files := TAtlasWelcomeIndexFiles.Read(ReadBytes(AFileName));
  except
    // Gesperrt oder verschwunden: beim nächsten Mal erneut versuchen.
    on EStreamError do
      Result.Files := nil;
    on EInOutError do
      Result.Files := nil;
  end;
  Result.MainFile := TAtlasWelcomeIndexFiles.MainFileOf(Result.Files);
end;

procedure TAtlasIndexProjects.Refresh;
var
  mFileName, mKey: string;
  mSeen: TDictionary<string, Boolean>;
  mKnown, mProject: TAtlasIndexProject;
  mStamp: TDateTime;
begin
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mFileName in TAtlasWelcomeIndexFiles.CacheFiles(FRoot) do
    begin
      mKey := TPathKeys.KeyOf(mFileName);
      mSeen.AddOrSetValue(mKey, True);
      if not FileAge(mFileName, mStamp) or (FProjects.TryGetValue(mKey, mKnown) and (mKnown.Stamp = mStamp)) then
      begin
        Continue;
      end;
      mProject := LoadProject(mFileName, mStamp);
      if mProject.MainFile = '' then
      begin
        FProjects.Remove(mKey);
      end
      else
      begin
        FProjects.AddOrSetValue(mKey, mProject);
      end;
    end;
    for mKey in FProjects.Keys.ToArray do
    begin
      if not mSeen.ContainsKey(mKey) then
      begin
        FProjects.Remove(mKey);
      end;
    end;
  finally
    mSeen.Free;
  end;
end;

function TAtlasIndexProjects.Projects: TArray<TAtlasIndexProject>;
var
  mNewest: TDictionary<string, TAtlasIndexProject>;
  mProject, mKnown: TAtlasIndexProject;
  mKey: string;
  mList: TList<TAtlasIndexProject>;
begin
  mNewest := TDictionary<string, TAtlasIndexProject>.Create;
  mList := TList<TAtlasIndexProject>.Create;
  try
    for mProject in FProjects.Values do
    begin
      mKey := TPathKeys.KeyOf(ChangeFileExt(mProject.MainFile, ''));
      if not mNewest.TryGetValue(mKey, mKnown) or (mProject.Stamp > mKnown.Stamp) then
      begin
        mNewest.AddOrSetValue(mKey, mProject);
      end;
    end;
    for mProject in mNewest.Values do
    begin
      mList.Add(mProject);
    end;
    mList.Sort(TComparer<TAtlasIndexProject>.Construct(
      function(const A, B: TAtlasIndexProject): Integer
      begin
        if A.Stamp > B.Stamp then
        begin
          Result := -1;
        end
        else if A.Stamp < B.Stamp then
        begin
          Result := 1;
        end
        else
        begin
          Result := CompareText(A.MainFile, B.MainFile);
        end;
      end));
    Result := mList.ToArray;
  finally
    mList.Free;
    mNewest.Free;
  end;
end;

function TAtlasIndexProjects.FilesOf(const AProjectFile: string): TArray<TAtlasIndexFile>;
var
  mProject: TAtlasIndexProject;
begin
  Result := nil;
  for mProject in Projects do
  begin
    if TAtlasWelcomeIndexFiles.SameProject(AProjectFile, mProject.MainFile) then
    begin
      Exit(mProject.Files);
    end;
  end;
end;

end.
