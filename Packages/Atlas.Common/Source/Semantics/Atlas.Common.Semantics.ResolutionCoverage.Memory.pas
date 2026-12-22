/// <summary>Gedächtnis der Auflösungszählung: Zahlen je Unit, bis sich ihre Eingaben ändern.</summary>
/// <remarks>
/// Gedächtnis der Auflösungszählung (#3958): Die Zählung (TResolutionCoverageAnalysis) braucht den fertigen Index,
/// weil der Namensauflöser über Unit-Grenzen geht; mitzählen, während der Index entsteht, kann sie deshalb nicht.
/// Damit nach einem Indexaufbau trotzdem nur zählt, was sich geändert hat, merkt sich dieses Gedächtnis je Unit die
/// Zahlen und einen Schlüssel ihrer Eingaben. Den Schlüssel bildet der Aufrufer (Text, sichtbarer Teil der uses-Hülle,
/// Bibliothek, Defines).
/// - Ablage neben dem Index-Cache des Projekts (resolution-&lt;Format&gt;.atlasidx im selben Ordner): Die Endung ist die
///   der Index-Caches, damit gelten Aufräumen, „Index löschen“ und --clear-cache auch dafür. Schreiben darf nur, wer
///   die Sperre des Index-Caches hält.
/// - Format 1: JSON {"format", "units": [{"unit", "file", "key", "counts": [usages, sure, uncertain, unresolved,
///   Gründe in der Reihenfolge von TResolutionReason]}]}. Eine beschädigte oder fremde Datei ergibt ein leeres
///   Gedächtnis, ohne Meldung.
/// Threadsicher.</remarks>
unit Atlas.Common.Semantics.ResolutionCoverage.Memory;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.ResolutionCoverage;

type
  /// <summary>Schlüssel aller Eingaben, von denen die Zählung der Unit AUnit mit dem Inhalt AText abhängt.</summary>
  TResolutionInputKey = reference to function(const AUnit: TUnitIndex; const AText: string): string;

  /// <summary>Zahlen je Unit mit dem Schlüssel ihrer Eingaben, auf der Platte neben dem Index-Cache.</summary>
  TResolutionStore = class
  public const
    cFormatVersion = 1;
  private type
    TEntry = record
      Key: string;
      Count: TUnitResolution;
    end;
  private
    FEntries: TDictionary<string, TEntry>;
    FChanged: Boolean;
    /// <summary>Schlüssel eines Pfads: Kleinbuchstaben, „\“ als „/“.</summary>
    class function PathKey(const AFileName: string): string; static;
    /// <summary>Übernimmt die Einträge aus AJson; False bei unlesbarem JSON oder anderem Format.</summary>
    function ReadUnits(const AJson: string): Boolean;
    /// <summary>Alle Einträge als JSON, wie ReadUnits sie liest.</summary>
    function Json: string;
  public
    /// <summary>Leeres Gedächtnis.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Datei des Gedächtnisses im Ordner des Index-Caches AIndexCacheFile.</summary>
    class function FileBeside(const AIndexCacheFile: string): string; static;
    /// <summary>Liest AFileName; False (und leer), wenn die Datei fehlt, beschädigt ist oder ein anderes Format hat.
    /// </summary>
    function Load(const AFileName: string): Boolean;
    /// <summary>Schreibt das Gedächtnis nach AFileName, wenn es sich seit dem Laden geändert hat; False, wenn das
    /// Schreiben scheitert.</summary>
    function Save(const AFileName: string): Boolean;
    /// <summary>Zahlen der Datei AFileName, wenn sie mit dem Schlüssel AKey gezählt wurde.</summary>
    function TryGet(const AFileName, AKey: string; out ACount: TUnitResolution): Boolean;
    /// <summary>Merkt ACount (Datei ACount.FileName) mit dem Schlüssel AKey.</summary>
    procedure Put(const AKey: string; const ACount: TUnitResolution);
    /// <summary>Behält nur die Units aus AUnits (nach einer vollständigen Zählung).</summary>
    procedure Retain(const AUnits: TArray<TUnitResolution>);
    /// <summary>Zahl der gemerkten Units.</summary>
    function Count: Integer;
    /// <summary>Gedächtnis für eine Zählung mit den Schlüsseln AKeyOf; gilt, solange dieses Objekt lebt.</summary>
    function MemoryFor(const AKeyOf: TResolutionInputKey): IResolutionMemory;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Common.Documents.AtomicFile;

const
  cUnits = 'units';
  cCounts = 'counts';
  /// <summary>Name der Datei mit Formatversion (resolution-1.atlasidx).</summary>
  cFileName = 'resolution-%d.atlasidx';
  /// <summary>Zahlen je Unit vor den Gründen: usages, sure, uncertain, unresolved.</summary>
  cFixedCounts = 4;
  cCountLength = cFixedCounts + Ord(High(TResolutionReason)) + 1;

type
  /// <summary>Sicht einer Zählung auf das Gedächtnis mit ihren Schlüsseln.</summary>
  TStoreMemory = class(TInterfacedObject, IResolutionMemory)
  private
    FStore: TResolutionStore;
    FKeyOf: TResolutionInputKey;
  public
    /// <summary>Sicht auf AStore mit den Schlüsseln AKeyOf.</summary>
    constructor Create(AStore: TResolutionStore; const AKeyOf: TResolutionInputKey);
    /// <summary>Gemerkte Zahlen der Unit, wenn ihr Schlüssel noch gilt.</summary>
    function Find(const AUnit: TUnitIndex; const AText: string; out ACount: TUnitResolution): Boolean;
    /// <summary>Merkt die Zahlen der Unit mit ihrem Schlüssel.</summary>
    procedure Remember(const AUnit: TUnitIndex; const AText: string; const ACount: TUnitResolution);
  end;

/// <summary>ACount als Zahlenliste: usages, sure, uncertain, unresolved, dann die Gründe.</summary>
function CountsJson(const ACount: TUnitResolution): TJSONArray;
var
  mReason: TResolutionReason;
begin
  Result := TJSONArray.Create;
  Result.Add(ACount.Usages);
  Result.Add(ACount.Sure);
  Result.Add(ACount.Uncertain);
  Result.Add(ACount.Unresolved);
  for mReason := Low(TResolutionReason) to High(TResolutionReason) do
  begin
    Result.Add(ACount.Reasons[mReason]);
  end;
end;

/// <summary>Zahlen ACounts einer Unit nach ACount; False bei falscher Länge.</summary>
function ReadCounts(const ACounts: TArray<Integer>; var ACount: TUnitResolution): Boolean;
var
  mReason: TResolutionReason;
begin
  Result := Length(ACounts) = cCountLength;
  if not Result then
  begin
    Exit;
  end;
  ACount.Usages := ACounts[0];
  ACount.Sure := ACounts[1];
  ACount.Uncertain := ACounts[2];
  ACount.Unresolved := ACounts[3];
  for mReason := Low(TResolutionReason) to High(TResolutionReason) do
  begin
    ACount.Reasons[mReason] := ACounts[cFixedCounts + Ord(mReason)];
  end;
end;

{ TStoreMemory }

constructor TStoreMemory.Create(AStore: TResolutionStore; const AKeyOf: TResolutionInputKey);
begin
  inherited Create;
  FStore := AStore;
  FKeyOf := AKeyOf;
end;

function TStoreMemory.Find(const AUnit: TUnitIndex; const AText: string; out ACount: TUnitResolution): Boolean;
begin
  Result := FStore.TryGet(AUnit.FileName, FKeyOf(AUnit, AText), ACount);
end;

procedure TStoreMemory.Remember(const AUnit: TUnitIndex; const AText: string; const ACount: TUnitResolution);
begin
  FStore.Put(FKeyOf(AUnit, AText), ACount);
end;

{ TResolutionStore }

constructor TResolutionStore.Create;
begin
  inherited Create;
  FEntries := TDictionary<string, TEntry>.Create;
end;

destructor TResolutionStore.Destroy;
begin
  FEntries.Free;
  inherited Destroy;
end;

class function TResolutionStore.FileBeside(const AIndexCacheFile: string): string;
begin
  Result := TPath.Combine(ExtractFileDir(AIndexCacheFile), Format(cFileName, [cFormatVersion]));
end;

class function TResolutionStore.PathKey(const AFileName: string): string;
begin
  Result := LowerCase(StringReplace(AFileName, '\', '/', [rfReplaceAll]));
end;

function TResolutionStore.ReadUnits(const AJson: string): Boolean;
var
  mRoot, mItem: TJSONObject;
  mEntry: TEntry;
begin
  mRoot := TJsonRead.ParseObject(AJson);
  try
    Result := (mRoot <> nil) and (TJsonRead.IntOr(mRoot, 'format', 0) = cFormatVersion);
    if not Result then
    begin
      Exit;
    end;
    for mItem in TJsonRead.Objects(mRoot, cUnits) do
    begin
      mEntry := Default(TEntry);
      mEntry.Key := TJsonRead.Text(mItem, 'key');
      mEntry.Count.UnitName := TJsonRead.Text(mItem, 'unit');
      mEntry.Count.FileName := TJsonRead.Text(mItem, 'file');
      if ReadCounts(TJsonRead.Ints(mItem, cCounts), mEntry.Count) then
      begin
        FEntries.AddOrSetValue(PathKey(mEntry.Count.FileName), mEntry);
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

function TResolutionStore.Load(const AFileName: string): Boolean;
begin
  System.TMonitor.Enter(FEntries);
  try
    FEntries.Clear;
    FChanged := False;
    Result := False;
    if TFile.Exists(AFileName) then
    begin
      try
        Result := ReadUnits(TFile.ReadAllText(AFileName, TEncoding.UTF8));
      except
        on EInOutError do
          Result := False;
        on EStreamError do
          Result := False;
        on EEncodingError do
          Result := False;
      end;
    end;
  finally
    System.TMonitor.Exit(FEntries);
  end;
end;

function TResolutionStore.Json: string;
var
  mRoot, mItem: TJSONObject;
  mUnits: TJSONArray;
  mEntry: TEntry;
begin
  mRoot := TJSONObject.Create;
  TJsonBuild.AddNumber(mRoot, 'format', cFormatVersion);
  mUnits := TJSONArray.Create;
  mRoot.AddPair(cUnits, mUnits);
  for mEntry in FEntries.Values do
  begin
    mItem := TJSONObject.Create;
    TJsonBuild.AddText(mItem, 'unit', mEntry.Count.UnitName);
    TJsonBuild.AddText(mItem, 'file', mEntry.Count.FileName);
    TJsonBuild.AddText(mItem, 'key', mEntry.Key);
    mItem.AddPair(cCounts, CountsJson(mEntry.Count));
    mUnits.AddElement(mItem);
  end;
  Result := TJsonBuild.TextAndFree(mRoot);
end;

function TResolutionStore.Save(const AFileName: string): Boolean;
var
  mError: string;
begin
  System.TMonitor.Enter(FEntries);
  try
    if not FChanged then
    begin
      Exit(True);
    end;
    // Ein Fehler kostet nur das Gedächtnis; nach dem nächsten Start zählt der Server dann neu.
    ForceDirectories(ExtractFileDir(AFileName));
    Result := TAtomicFile.TryWriteBytes(AFileName, TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(Json), mError);
    FChanged := not Result;
  finally
    System.TMonitor.Exit(FEntries);
  end;
end;

function TResolutionStore.TryGet(const AFileName, AKey: string; out ACount: TUnitResolution): Boolean;
var
  mEntry: TEntry;
begin
  ACount := Default(TUnitResolution);
  System.TMonitor.Enter(FEntries);
  try
    Result := FEntries.TryGetValue(PathKey(AFileName), mEntry) and (mEntry.Key = AKey);
  finally
    System.TMonitor.Exit(FEntries);
  end;
  if Result then
  begin
    ACount := mEntry.Count;
  end;
end;

procedure TResolutionStore.Put(const AKey: string; const ACount: TUnitResolution);
var
  mEntry: TEntry;
begin
  mEntry.Key := AKey;
  mEntry.Count := ACount;
  System.TMonitor.Enter(FEntries);
  try
    FEntries.AddOrSetValue(PathKey(ACount.FileName), mEntry);
    FChanged := True;
  finally
    System.TMonitor.Exit(FEntries);
  end;
end;

procedure TResolutionStore.Retain(const AUnits: TArray<TUnitResolution>);
var
  mKept: THashSet<string>;
  mUnit: TUnitResolution;
  mKey: string;
begin
  mKept := THashSet<string>.Create;
  System.TMonitor.Enter(FEntries);
  try
    for mUnit in AUnits do
    begin
      mKept.Add(PathKey(mUnit.FileName));
    end;
    for mKey in FEntries.Keys.ToArray do
    begin
      if not mKept.Contains(mKey) then
      begin
        FEntries.Remove(mKey);
        FChanged := True;
      end;
    end;
  finally
    System.TMonitor.Exit(FEntries);
    mKept.Free;
  end;
end;

function TResolutionStore.Count: Integer;
begin
  System.TMonitor.Enter(FEntries);
  try
    Result := FEntries.Count;
  finally
    System.TMonitor.Exit(FEntries);
  end;
end;

function TResolutionStore.MemoryFor(const AKeyOf: TResolutionInputKey): IResolutionMemory;
begin
  Result := TStoreMemory.Create(Self, AKeyOf);
end;

end.
