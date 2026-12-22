/// <summary>Leichter Namensindex der Bibliothek (#4020): Abgleich mit den Unit-Dateien und Schnappschuss für die
/// Vervollständigung.</summary>
/// <remarks>
/// Leichter Namensindex der Bibliothek (#4020): nur die Namen auf oberster Ebene im interface-Teil der Units aus
/// Bibliotheks- und Browsing-Pfaden (TLibraryNameScan), ohne Rümpfe, Verwendungen und Mitglieder.
/// - Refresh gleicht eine Dateiliste mit einem bekannten Stand ab (Cache oder vorheriger Aufbau): Units mit gleicher
///   Änderungszeit und Größe werden übernommen, die übrigen gelesen, fehlende entfallen.
/// - Snapshot macht daraus die flache Liste aller Namen mit Zeichenmaske wie beim Namensindex des Index (#617);
///   die Vervollständigung prüft damit fast alle Namen ohne den unscharfen Vergleich.
/// Prüfregeln, Referenzen und Umbenennen sehen diese Namen nie: Sie stehen nicht im Symbolindex.</remarks>
unit Atlas.Common.Index.LibraryNames;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Projects.Contract.UnitLookup,
  Atlas.Common.Index.Contract;

type
  /// <summary>Eine Unit-Datei für den Namensindex.</summary>
  TLibraryNameFile = record
    UnitName: string;
    /// <summary>Pfad der .pas-Datei.</summary>
    FileName: string;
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
    /// <summary>Abgebrochen; das Ergebnis ist unvollständig.</summary>
    Cancelled: Boolean;
  end;

  TLibraryNameIndex = record
  public
    /// <summary>Units zu AFiles: aus AKnown übernommen, wenn Änderungszeit und Größe gleich sind, sonst über AIo
    /// gelesen; fehlende entfallen. ACancelled (optional) bricht ab, das Ergebnis ist dann unvollständig.</summary>
    class function Refresh(const AFiles: TArray<TLibraryNameFile>; const AKnown: TArray<TLibraryNameUnit>;
      const AIo: TLibraryNameIo; const ACancelled: TIndexCancelled; out AStats: TLibraryNameStats):
      TArray<TLibraryNameUnit>; static;
    /// <summary>Schnappschuss mit allen Namen aus AUnits in Reihenfolge.</summary>
    class function Snapshot(const AUnits: TArray<TLibraryNameUnit>): TLibraryNames; static;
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
  Atlas.Common.Index.CacheDirectory,
  Atlas.Common.Index.LibraryNameCache,
  Atlas.Common.Index.LibraryNameScan,
  Atlas.Common.Index.NameIndex;

/// <summary>Bekannte Units nach Dateiname (klein).</summary>
function KnownByFile(const AKnown: TArray<TLibraryNameUnit>): TDictionary<string, Integer>;
var
  mPos: Integer;
begin
  Result := TDictionary<string, Integer>.Create;
  for mPos := 0 to High(AKnown) do
  begin
    Result.AddOrSetValue(LowerCase(AKnown[mPos].FileName), mPos);
  end;
end;

/// <summary>Liest AFile über AIo zu AUnit; False, wenn die Datei fehlt oder nicht lesbar ist.</summary>
function ReadUnit(const AFile: TLibraryNameFile; const AIo: TLibraryNameIo; AStamp: TDateTime; ASize: Int64;
  out AUnit: TLibraryNameUnit): Boolean;
var
  mText: string;
begin
  AUnit := Default(TLibraryNameUnit);
  Result := AIo.ReadText(AFile.FileName, mText);
  if Result then
  begin
    AUnit.UnitName := AFile.UnitName;
    AUnit.FileName := AFile.FileName;
    AUnit.Stamp := AStamp;
    AUnit.Size := ASize;
    AUnit.Names := TLibraryNameScan.Scan(mText);
  end;
end;

{ TLibraryNameIndex }

class function TLibraryNameIndex.Refresh(const AFiles: TArray<TLibraryNameFile>;
  const AKnown: TArray<TLibraryNameUnit>; const AIo: TLibraryNameIo; const ACancelled: TIndexCancelled;
  out AStats: TLibraryNameStats): TArray<TLibraryNameUnit>;
var
  mKnown: TDictionary<string, Integer>;
  mResult: TList<TLibraryNameUnit>;
  mFile: TLibraryNameFile;
  mUnit: TLibraryNameUnit;
  mStamp: TDateTime;
  mSize: Int64;
  mPos: Integer;
begin
  AStats := Default(TLibraryNameStats);
  mKnown := KnownByFile(AKnown);
  mResult := TList<TLibraryNameUnit>.Create;
  try
    for mFile in AFiles do
    begin
      if Assigned(ACancelled) and ACancelled() then
      begin
        AStats.Cancelled := True;
        Break;
      end;
      if not AIo.FileStat(mFile.FileName, mStamp, mSize) then
      begin
        Inc(AStats.Missing);
      end
      else if mKnown.TryGetValue(LowerCase(mFile.FileName), mPos) and (AKnown[mPos].Size = mSize) and
        TLibraryNameCache.SameStamp(AKnown[mPos].Stamp, mStamp) then
      begin
        mResult.Add(AKnown[mPos]);
        Inc(AStats.Reused);
      end
      else if ReadUnit(mFile, AIo, mStamp, mSize, mUnit) then
      begin
        mResult.Add(mUnit);
        Inc(AStats.Scanned);
      end
      else
      begin
        Inc(AStats.Missing);
      end;
    end;
    Result := mResult.ToArray;
  finally
    mResult.Free;
    mKnown.Free;
  end;
  AStats.Units := Length(Result);
  for mUnit in Result do
  begin
    Inc(AStats.Names, Length(mUnit.Names));
  end;
end;

class function TLibraryNameIndex.Snapshot(const AUnits: TArray<TLibraryNameUnit>): TLibraryNames;
var
  mCount, mUnitPos, mNamePos: Integer;
begin
  Result.Units := AUnits;
  mCount := 0;
  for mUnitPos := 0 to High(AUnits) do
  begin
    Inc(mCount, Length(AUnits[mUnitPos].Names));
  end;
  SetLength(Result.Entries, mCount);
  mCount := 0;
  for mUnitPos := 0 to High(AUnits) do
  begin
    for mNamePos := 0 to High(AUnits[mUnitPos].Names) do
    begin
      Result.Entries[mCount].UnitPos := mUnitPos;
      Result.Entries[mCount].NamePos := mNamePos;
      Result.Entries[mCount].Mask := TImportNameIndex.MaskOf(AUnits[mUnitPos].Names[mNamePos].Name);
      Inc(mCount);
    end;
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
