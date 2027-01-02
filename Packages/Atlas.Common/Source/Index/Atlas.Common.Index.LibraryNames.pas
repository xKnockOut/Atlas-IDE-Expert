/// <summary>Leichter Namensindex der Bibliothek (#4020): Abgleich mit den Unit-Dateien und Schnappschuss für die
/// Vervollständigung.</summary>
/// <remarks>
/// Leichter Namensindex der Bibliothek (#4020): nur die Namen auf oberster Ebene im interface-Teil der Units aus
/// Bibliotheks- und Browsing-Pfaden (TLibraryNameScan), ohne Rümpfe, Verwendungen und Mitglieder.
/// - Refresh gleicht eine Dateiliste mit einem bekannten Stand ab (Cache oder vorheriger Aufbau): Units mit gleicher
///   Änderungszeit und Größe werden übernommen, die übrigen gelesen, fehlende entfallen. Scheitert eine Datei mit
///   einer Ausnahme, trifft das nur sie: Ihr bekannter Stand bleibt, und Failed zählt sie. Bedingte Zweige gelten nach
///   den Symbolen der Quelle; {$I}-Dateien sucht es im Ordner der Unit und in den Ordnern aller Units. Ändert sich nur
///   eine Include-Datei, bleibt der bekannte Stand.
/// - Snapshot macht daraus die flache Liste aller Namen mit Zeichenmaske wie beim Namensindex des Index (#617);
///   die Vervollständigung prüft damit fast alle Namen ohne den unscharfen Vergleich. Namen aus RTL, VCL und FMX stehen
///   vor denen fremder Komponenten.
/// - UnitsDeclaring findet die Units zu einem Namen über eine Hashtabelle im Schnappschuss (Schnellkorrektur „Unit
///   einbinden“).
/// Prüfregeln, Referenzen und Umbenennen sehen diese Namen nie: Sie stehen nicht im Symbolindex.</remarks>
unit Atlas.Common.Index.LibraryNames;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Projects.Contract.UnitLookup,
  Atlas.Common.Index.Contract;

type
  /// <summary>Eine Unit-Datei für den Namensindex.</summary>
  TLibraryNameFile = record
    UnitName: string;
    /// <summary>Pfad der .pas-Datei.</summary>
    FileName: string;
  end;

  /// <summary>Woraus der Namensindex entsteht.</summary>
  TLibraryNameSource = record
    Files: TArray<TLibraryNameFile>;
    /// <summary>Vordefinierte Symbole von Plattform und Compiler (TIndexProjectFiles.LibraryDefines) für die bedingten
    /// Zweige; nil = überall der erste Zweig.</summary>
    Defines: TArray<string>;
    /// <summary>Antwort auf {$IF Declared(X)}; nil = unbekannt.</summary>
    Declared: TDeclaredFunc;
    /// <summary>Cache-Datei zu Defines (TLibraryNameCache.FileFor); '' = ohne.</summary>
    CacheFile: string;
  end;

  /// <summary>Änderungszeit und Größe einer Datei; False, wenn sie fehlt.</summary>
  TLibraryNameFileStat = reference to function(const AFileName: string; out AStamp: TDateTime;
    out ASize: Int64): Boolean;

  /// <summary>Dateizugriff des Namensindex.</summary>
  TLibraryNameIo = record
    ReadText: TDocumentReadText;
    FileStat: TLibraryNameFileStat;
  end;

  /// <summary>Zahlen eines Abgleichs für das Protokoll.</summary>
  TLibraryNameStats = record
    /// <summary>Units und Namen im Ergebnis.</summary>
    Units: Integer;
    Names: Integer;
    /// <summary>Gelesene bzw. aus dem bekannten Stand übernommene Units.</summary>
    Scanned: Integer;
    Reused: Integer;
    /// <summary>Dateien, die fehlen oder nicht lesbar sind.</summary>
    Missing: Integer;
    /// <summary>Dateien, bei denen Lesen oder Auswerten mit einer Ausnahme endete, und die erste Meldung dazu.
    /// </summary>
    Failed: Integer;
    Error: string;
    /// <summary>Abgebrochen; das Ergebnis ist unvollständig.</summary>
    Cancelled: Boolean;
  end;

  /// <summary>Abgleich mit den Dateien, Schnappschuss und Suche; ohne eigenen Zustand.</summary>
  TLibraryNameIndex = record
  public
    /// <summary>Units zu ASource.Files: aus AKnown (mit denselben Symbolen gelesen) übernommen, wenn Änderungszeit und
    /// Größe gleich sind, sonst über AIo gelesen; fehlende entfallen. ACancelled (optional) bricht ab, das Ergebnis ist
    /// dann unvollständig.</summary>
    class function Refresh(const ASource: TLibraryNameSource; const AKnown: TArray<TLibraryNameUnit>;
      const AIo: TLibraryNameIo; const ACancelled: TIndexCancelled; out AStats: TLibraryNameStats):
      TArray<TLibraryNameUnit>; static;
    /// <summary>Schnappschuss mit allen Namen aus AUnits: zuerst die Units aus RTL, VCL und FMX, sonst in Reihenfolge.
    /// </summary>
    class function Snapshot(const AUnits: TArray<TLibraryNameUnit>): TLibraryNames; static;
    /// <summary>Namen der Units, die AName deklarieren (ohne Groß-/Kleinschreibung), je Unit einmal in der Reihenfolge
    /// des Schnappschusses.</summary>
    class function UnitsDeclaring(const ANames: TLibraryNames; const AName: string): TArray<string>; static;
    /// <summary>Schlüssel der Dateiliste (ohne Groß-/Kleinschreibung); '' ohne Dateien.</summary>
    class function Key(const AFiles: TArray<TLibraryNameFile>): string; static;
    /// <summary>Units mit Quelltext aus Bibliotheks- und Browsing-Pfaden im Unit-Dateikatalog (#4019): Projekt-Units
    /// stehen im Index, Units nur als .dcu haben keinen interface-Text.</summary>
    class function FilesOf(const AEntries: TArray<TUnitFileEntry>): TArray<TLibraryNameFile>; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.PathKeys,
  Atlas.Common.Index.CacheDirectory,
  Atlas.Common.Index.LibraryNameCache,
  Atlas.Common.Index.Internals.LibraryNameScan,
  Atlas.Common.Index.LibraryUnits,
  Atlas.Common.Index.NameIndex,
  Atlas.Common.Pascal.IncludeFiles;

type
  /// <summary>Include-Dateien für die bedingten Zweige: jede Datei wird höchstens einmal gesucht und gelesen.</summary>
  TLibraryIncludes = class
  private
    FIo: TLibraryNameIo;
    /// <summary>Ordner aller Units in Reihenfolge.</summary>
    FFolders: TArray<string>;
    /// <summary>Gesuchte Dateien (klein): vorhanden?</summary>
    FFound: TDictionary<string, Boolean>;
    /// <summary>Gelesene Dateien (klein) und ihr Text.</summary>
    FTexts: TDictionary<string, string>;
    /// <summary>Gibt es AFileName?</summary>
    function Exists(const AFileName: string): Boolean;
    /// <summary>Text von AFileName; False, wenn sie nicht lesbar ist.</summary>
    function ReadText(const AFileName: string; out AText: string): Boolean;
  public
    /// <summary>Sucht über AIo in den Ordnern von AFiles.</summary>
    constructor Create(const AFiles: TArray<TLibraryNameFile>; const AIo: TLibraryNameIo);
    /// <summary>Gibt die gemerkten Texte frei.</summary>
    destructor Destroy; override;
    /// <summary>Suche nach {$I}-Dateien; gilt, solange das Objekt lebt.</summary>
    function Resolver: TIncludeResolver;
  end;

{ TLibraryIncludes }

constructor TLibraryIncludes.Create(const AFiles: TArray<TLibraryNameFile>; const AIo: TLibraryNameIo);
var
  mFile: TLibraryNameFile;
  mFolder: string;
  mKnown: TDictionary<string, Boolean>;
begin
  inherited Create;
  FIo := AIo;
  FFound := TDictionary<string, Boolean>.Create;
  FTexts := TDictionary<string, string>.Create;
  mKnown := TDictionary<string, Boolean>.Create;
  try
    for mFile in AFiles do
    begin
      mFolder := ExtractFileDir(mFile.FileName);
      if not mKnown.ContainsKey(TPathKeys.KeyOf(mFolder)) then
      begin
        mKnown.Add(TPathKeys.KeyOf(mFolder), True);
        FFolders := FFolders + [mFolder];
      end;
    end;
  finally
    mKnown.Free;
  end;
end;

destructor TLibraryIncludes.Destroy;
begin
  FTexts.Free;
  FFound.Free;
  inherited Destroy;
end;

function TLibraryIncludes.Exists(const AFileName: string): Boolean;
var
  mStamp: TDateTime;
  mSize: Int64;
begin
  if not FFound.TryGetValue(TPathKeys.KeyOf(AFileName), Result) then
  begin
    Result := FIo.FileStat(AFileName, mStamp, mSize);
    FFound.Add(TPathKeys.KeyOf(AFileName), Result);
  end;
end;

function TLibraryIncludes.ReadText(const AFileName: string; out AText: string): Boolean;
begin
  Result := FTexts.TryGetValue(TPathKeys.KeyOf(AFileName), AText);
  if not Result then
  begin
    Result := FIo.ReadText(AFileName, AText);
    if Result then
    begin
      FTexts.Add(TPathKeys.KeyOf(AFileName), AText);
    end;
  end;
end;

function TLibraryIncludes.Resolver: TIncludeResolver;
begin
  Result := TIncludeFiles.Resolver(FFolders, Exists, ReadText);
end;

/// <summary>Bekannte Units nach Dateiname (klein).</summary>
function KnownByFile(const AKnown: TArray<TLibraryNameUnit>): TDictionary<string, Integer>;
var
  mPos: Integer;
begin
  Result := TDictionary<string, Integer>.Create;
  for mPos := 0 to High(AKnown) do
  begin
    Result.AddOrSetValue(TPathKeys.KeyOf(AKnown[mPos].FileName), mPos);
  end;
end;

/// <summary>Liest AFile über AIo zu AUnit (ohne Stamp und Size), bedingte Zweige nach ASource; False,
/// wenn die Datei fehlt oder nicht lesbar ist.</summary>
function ReadUnit(const AFile: TLibraryNameFile; const AIo: TLibraryNameIo; const ASource: TPascalSource;
  out AUnit: TLibraryNameUnit): Boolean;
var
  mText: string;
  mSource: TPascalSource;
begin
  AUnit := Default(TLibraryNameUnit);
  Result := AIo.ReadText(AFile.FileName, mText);
  if Result then
  begin
    mSource := ASource;
    mSource.FileName := AFile.FileName;
    AUnit := TLibraryNameScan.Scan(mText, mSource);
    AUnit.UnitName := AFile.UnitName;
    AUnit.FileName := AFile.FileName;
  end;
end;

type
  /// <summary>Aus welchem Stand eine Datei in den Namensindex kam.</summary>
  TFileOutcome = (foMissing, foReused, foScanned);

/// <summary>AFile zu AUnit: AKnown (nil = unbekannt) bei gleicher Änderungszeit und Größe, sonst gelesen wie ReadUnit.
/// </summary>
function TakeFile(const AFile: TLibraryNameFile; const AIo: TLibraryNameIo; const ASource: TPascalSource;
  const AKnown: TArray<TLibraryNameUnit>; out AUnit: TLibraryNameUnit): TFileOutcome;
var
  mStamp: TDateTime;
  mSize: Int64;
begin
  AUnit := Default(TLibraryNameUnit);
  Result := foMissing;
  if not AIo.FileStat(AFile.FileName, mStamp, mSize) then
  begin
    Exit;
  end;
  if (Length(AKnown) > 0) and (AKnown[0].Size = mSize) and TLibraryNameCache.SameStamp(AKnown[0].Stamp, mStamp) then
  begin
    AUnit := AKnown[0];
    Result := foReused;
  end
  else if ReadUnit(AFile, AIo, ASource, AUnit) then
  begin
    AUnit.Stamp := mStamp;
    AUnit.Size := mSize;
    Result := foScanned;
  end;
end;

/// <summary>Wie TakeFile; eine Ausnahme zählt in AStats.Failed, und der bekannte Stand aus AKnown bleibt.</summary>
function TakeFileSafely(const AFile: TLibraryNameFile; const AIo: TLibraryNameIo; const ASource: TPascalSource;
  const AKnown: TArray<TLibraryNameUnit>; var AStats: TLibraryNameStats; out AUnit: TLibraryNameUnit): TFileOutcome;
begin
  try
    Result := TakeFile(AFile, AIo, ASource, AKnown, AUnit);
  except
    // Eine unlesbare Datei nähme sonst der ganzen Bibliothek die Namen; der Aufrufer versucht sie später noch einmal.
    // lsp-ignore: catch-all-without-raise -- gezählt in Failed, gemeldet vom Aufrufer
    on E: Exception do
    begin
      if AStats.Failed = 0 then
      begin
        AStats.Error := E.Message;
      end;
      Inc(AStats.Failed);
      Result := foMissing;
      if Length(AKnown) > 0 then
      begin
        AUnit := AKnown[0];
        Result := foReused;
      end;
    end;
  end;
end;

/// <summary>Hashwert (FNV-1a) des Namens AName ohne Groß-/Kleinschreibung für eine Tabelle der Länge ALength
/// (Zweierpotenz).</summary>
function NameSlot(const AName: string; ALength: Integer): Integer;
var
  mIndex: Integer;
  mHash: UInt64;
begin
  mHash := 2166136261;
  for mIndex := 1 to Length(AName) do
  begin
    // Über UInt64 und maskiert: kein Überlauf bei eingeschalteter Überlaufprüfung.
    mHash := ((mHash xor Ord(UpCase(AName[mIndex]))) * 16777619) and $FFFFFFFF;
  end;
  Result := Integer(mHash and UInt64(ALength - 1));
end;

/// <summary>Name zum Eintrag AEntry.</summary>
function NameOf(const ANames: TLibraryNames; AEntry: Integer): string;
begin
  Result := ANames.Units[ANames.Entries[AEntry].UnitPos].Names[ANames.Entries[AEntry].NamePos].Name;
end;

/// <summary>Hashtabelle über die Einträge von ANames.</summary>
procedure LinkNames(var ANames: TLibraryNames);
var
  mLength, mIndex, mSlot: Integer;
begin
  mLength := 1;
  while mLength < Length(ANames.Entries) do
  begin
    mLength := mLength * 2;
  end;
  SetLength(ANames.Heads, mLength);
  for mIndex := 0 to High(ANames.Heads) do
  begin
    ANames.Heads[mIndex] := -1;
  end;
  SetLength(ANames.Next, Length(ANames.Entries));
  // Von hinten: Der erste Eintrag einer Kette ist dann der vorderste.
  for mIndex := High(ANames.Entries) downto 0 do
  begin
    mSlot := NameSlot(NameOf(ANames, mIndex), mLength);
    ANames.Next[mIndex] := ANames.Heads[mSlot];
    ANames.Heads[mSlot] := mIndex;
  end;
end;

/// <summary>Zahl der Namen aller AUnits.</summary>
function NameCount(const AUnits: TArray<TLibraryNameUnit>): Integer;
var
  mUnit: TLibraryNameUnit;
begin
  Result := 0;
  for mUnit in AUnits do
  begin
    Inc(Result, Length(mUnit.Names));
  end;
end;

{ TLibraryNameIndex }

class function TLibraryNameIndex.Refresh(const ASource: TLibraryNameSource;
  const AKnown: TArray<TLibraryNameUnit>; const AIo: TLibraryNameIo; const ACancelled: TIndexCancelled;
  out AStats: TLibraryNameStats): TArray<TLibraryNameUnit>;
var
  mKnown: TDictionary<string, Integer>;
  mIncludes: TLibraryIncludes;
  mSource: TPascalSource;
  mResult: TList<TLibraryNameUnit>;
  mFile: TLibraryNameFile;
  mUnit: TLibraryNameUnit;
  mBefore: TArray<TLibraryNameUnit>;
  mPos: Integer;
begin
  AStats := Default(TLibraryNameStats);
  mKnown := KnownByFile(AKnown);
  mIncludes := TLibraryIncludes.Create(ASource.Files, AIo);
  mResult := TList<TLibraryNameUnit>.Create;
  try
    mSource := TPascalSource.Create('', ASource.Defines, mIncludes.Resolver());
    mSource.Declared := ASource.Declared;
    for mFile in ASource.Files do
    begin
      if Assigned(ACancelled) and ACancelled() then
      begin
        AStats.Cancelled := True;
        Break;
      end;
      mBefore := nil;
      if mKnown.TryGetValue(TPathKeys.KeyOf(mFile.FileName), mPos) then
      begin
        mBefore := Copy(AKnown, mPos, 1);
      end;
      case TakeFileSafely(mFile, AIo, mSource, mBefore, AStats, mUnit) of
        foReused:
          begin
            mResult.Add(mUnit);
            Inc(AStats.Reused);
          end;
        foScanned:
          begin
            mResult.Add(mUnit);
            Inc(AStats.Scanned);
          end;
      else
        Inc(AStats.Missing);
      end;
    end;
    Result := mResult.ToArray;
  finally
    mResult.Free;
    mIncludes.Free;
    mKnown.Free;
  end;
  AStats.Units := Length(Result);
  AStats.Names := NameCount(Result);
end;

class function TLibraryNameIndex.Snapshot(const AUnits: TArray<TLibraryNameUnit>): TLibraryNames;
var
  mCount, mHelpers, mUnitPos, mNamePos, mHelperPos: Integer;
  mDelphi: Boolean;
begin
  Result := Default(TLibraryNames);
  Result.Units := AUnits;
  mCount := 0;
  mHelpers := 0;
  for mUnitPos := 0 to High(AUnits) do
  begin
    Inc(mCount, Length(AUnits[mUnitPos].Names));
    Inc(mHelpers, Length(AUnits[mUnitPos].Helpers));
  end;
  SetLength(Result.Entries, mCount);
  SetLength(Result.Helpers, mHelpers);
  mCount := 0;
  mHelpers := 0;
  for mDelphi := True downto False do
  begin
    for mUnitPos := 0 to High(AUnits) do
    begin
      if TLibraryUnits.IsLibraryUnit(AUnits[mUnitPos].UnitName) <> mDelphi then
      begin
        Continue;
      end;
      for mNamePos := 0 to High(AUnits[mUnitPos].Names) do
      begin
        Result.Entries[mCount].UnitPos := mUnitPos;
        Result.Entries[mCount].NamePos := mNamePos;
        Result.Entries[mCount].Mask := TImportNameIndex.MaskOf(AUnits[mUnitPos].Names[mNamePos].Name);
        Inc(mCount);
      end;
      for mHelperPos := 0 to High(AUnits[mUnitPos].Helpers) do
      begin
        Result.Helpers[mHelpers].UnitPos := mUnitPos;
        Result.Helpers[mHelpers].HelperPos := mHelperPos;
        Inc(mHelpers);
      end;
    end;
  end;
  LinkNames(Result);
end;

class function TLibraryNameIndex.UnitsDeclaring(const ANames: TLibraryNames; const AName: string): TArray<string>;
var
  mEntry, mLastUnit: Integer;
begin
  Result := nil;
  if (AName = '') or (Length(ANames.Entries) = 0) then
  begin
    Exit;
  end;
  mLastUnit := -1;
  mEntry := ANames.Heads[NameSlot(AName, Length(ANames.Heads))];
  while mEntry >= 0 do
  begin
    // Überladungen derselben Unit folgen in der Kette aufeinander.
    if (ANames.Entries[mEntry].UnitPos <> mLastUnit) and SameText(NameOf(ANames, mEntry), AName) then
    begin
      mLastUnit := ANames.Entries[mEntry].UnitPos;
      Result := Result + [ANames.Units[mLastUnit].UnitName];
    end;
    mEntry := ANames.Next[mEntry];
  end;
end;

class function TLibraryNameIndex.Key(const AFiles: TArray<TLibraryNameFile>): string;
var
  mBuilder: TStringBuilder;
  mFile: TLibraryNameFile;
begin
  if Length(AFiles) = 0 then
  begin
    Exit('');
  end;
  mBuilder := TStringBuilder.Create;
  try
    for mFile in AFiles do
    begin
      mBuilder.Append(mFile.FileName).Append('|');
    end;
    Result := IntToStr(Length(AFiles)) + '-' + TIndexCacheDirectory.KeyHash(mBuilder.ToString);
  finally
    mBuilder.Free;
  end;
end;

class function TLibraryNameIndex.FilesOf(const AEntries: TArray<TUnitFileEntry>): TArray<TLibraryNameFile>;
var
  mEntry: TUnitFileEntry;
  mCount: Integer;
begin
  SetLength(Result, Length(AEntries));
  mCount := 0;
  for mEntry in AEntries do
  begin
    if mEntry.Library_ and SameText(ExtractFileExt(mEntry.FileName), '.pas') then
    begin
      Result[mCount].UnitName := mEntry.UnitName;
      Result[mCount].FileName := mEntry.FileName;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

end.
