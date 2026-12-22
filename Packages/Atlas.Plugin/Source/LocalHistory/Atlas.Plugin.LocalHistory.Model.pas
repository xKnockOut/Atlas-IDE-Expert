/// <summary>Rechnen mit dem Index des lokalen Verlaufs: Inhalt zu einer Zeit, Dateien eines Stands, JSON.</summary>
/// <remarks>
/// Index des lokalen Verlaufs (#4005) ohne Dateien: Alles hier ist eine reine Rechnung auf TAtlasLocalHistoryIndex, die
/// Ablage und das Fenster nutzen dieselbe.
/// - Zeiten haben ganze Millisekunden (Normalized). Nur so sind Vergleiche nach dem Lesen aus JSON dieselben wie davor;
///   dort stehen sie als Millisekunden seit 1970.
/// - Eine Datei gehört zu dem ersten Stand, der nicht vor ihrer Änderung liegt, und außerdem zur ersten Marke danach.
///   Kam der Inhalt bis dahin zurück, gilt sie als unverändert.
/// - Dateinamen stehen in der Datei relativ zum Ordner, im Speicher als voller Pfad.
/// - Beim Lesen fallen einzelne unbrauchbare Teile weg, der Rest bleibt.
/// Der Index wird zwischen Threads geteilt: Wer ihn ändert, arbeitet auf einer eigenen Fassung (Detached).</remarks>
unit Atlas.Plugin.LocalHistory.Model;

interface

uses
  System.JSON,
  System.Generics.Collections,
  Atlas.Plugin.LocalHistory.Contract;

type
  /// <summary>Rechnungen auf einem Index.</summary>
  TAtlasLocalHistoryModel = class
  private
    /// <summary>Setzt AEntry nach seiner Zeit in die ersten ACount Stände von AEntries ein; danach ist Platz für einen
    /// weniger.</summary>
    class procedure PlaceEntry(var AEntries: TArray<TAtlasLocalHistoryEntry>; ACount: Integer;
      const AEntry: TAtlasLocalHistoryEntry); static;
    /// <summary>Setzt AVersion hinter allen ein, die nicht später gelten, wie PlaceEntry.</summary>
    class procedure PlaceVersion(var AVersions: TArray<TAtlasLocalHistoryVersion>; ACount: Integer;
      const AVersion: TAtlasLocalHistoryVersion); static;
    /// <summary>Stelle der jüngsten Version ohne Puffertext; -1 ohne.</summary>
    class function NewestOf(const AFile: TAtlasLocalHistoryFile): Integer; static;
    /// <summary>Datei AFile zum Zeitpunkt ATimeUtc.</summary>
    class function StateOf(const AFile: TAtlasLocalHistoryFile;
      const ATimeUtc: TDateTime): TAtlasLocalHistoryFileState; static;
    /// <summary>Datei als JSON, der Name relativ zu ARoot.</summary>
    class function FileToJson(const AFile: TAtlasLocalHistoryFile; const ARoot: string): TJSONObject; static;
    /// <summary>Stand aus JSON; False, wenn Kennung, Zeit oder Art fehlen.</summary>
    class function EntryFromJson(AValue: TJSONObject; out AEntry: TAtlasLocalHistoryEntry): Boolean; static;
    /// <summary>Version aus JSON; False ohne Zeit, ohne Inhalt oder mit unsinniger Größe.</summary>
    class function VersionFromJson(AValue: TJSONObject; out AVersion: TAtlasLocalHistoryVersion): Boolean; static;
    /// <summary>Datei aus JSON; False ohne Namen oder ohne brauchbare Version.</summary>
    class function FileFromJson(AValue: TJSONObject; const ARoot: string;
      out AFile: TAtlasLocalHistoryFile): Boolean; static;
    /// <summary>Stände aus AItems, nach Zeit geordnet.</summary>
    class function EntriesFromJson(const AItems: TArray<TJSONObject>): TArray<TAtlasLocalHistoryEntry>; static;
    /// <summary>Dateien aus AItems.</summary>
    class function FilesFromJson(const AItems: TArray<TJSONObject>;
      const ARoot: string): TArray<TAtlasLocalHistoryFile>; static;
  public
    /// <summary>Leerer Index, der zur Zeit ANowUtc beginnt.</summary>
    class function NewIndex(const ANowUtc: TDateTime): TAtlasLocalHistoryIndex; static;
    /// <summary>AIndex mit eigenen Listen: Änderungen über die Routinen dieser Klasse lassen AIndex unberührt.
    /// </summary>
    class function Detached(const AIndex: TAtlasLocalHistoryIndex): TAtlasLocalHistoryIndex; static;
    /// <summary>ATimeUtc auf ganze Millisekunden gerundet; 0 bleibt 0.</summary>
    class function Normalized(const ATimeUtc: TDateTime): TDateTime; static;
    /// <summary>ATimeUtc oder die nächste Millisekunde danach, zu der es noch keinen Stand gibt.</summary>
    class function FreeTime(const AIndex: TAtlasLocalHistoryIndex; const ATimeUtc: TDateTime): TDateTime; static;
    /// <summary>Stelle des ersten Stands in AEntries, der nicht vor ATimeUtc liegt; Länge der Liste ohne.</summary>
    class function FirstFrom(const AEntries: TArray<TAtlasLocalHistoryEntry>;
      const ATimeUtc: TDateTime): Integer; static;
    /// <summary>Nimmt einen Stand auf und liefert seine Kennung. FileCount setzt erst CountFiles.</summary>
    class function AddEntry(var AIndex: TAtlasLocalHistoryIndex; AKind: TAtlasLocalHistoryKind; const AText: string;
      const ATimeUtc: TDateTime): Integer; static;
    /// <summary>Nimmt AVersion der Datei AFileName auf, hinter allen, die nicht später gelten.</summary>
    class procedure AddVersion(var AIndex: TAtlasLocalHistoryIndex; const AFileName: string;
      const AVersion: TAtlasLocalHistoryVersion); static;
    /// <summary>Merkt an der jüngsten Version der Datei mit der Stelle AFile die Schreibzeit ASeenUtc.</summary>
    class procedure SetSeen(var AIndex: TAtlasLocalHistoryIndex; AFile: Integer; const ASeenUtc: TDateTime); static;
    /// <summary>Setzt FileCount aller Stände.</summary>
    class procedure CountFiles(var AIndex: TAtlasLocalHistoryIndex); static;
    /// <summary>Stelle der Datei AFileName in AIndex.Files; -1 ohne.</summary>
    class function FindFile(const AIndex: TAtlasLocalHistoryIndex; const AFileName: string): Integer; static;
    /// <summary>Jüngste Version auf der Platte, also ohne Puffertexte; False ohne.</summary>
    class function TryNewest(const AFile: TAtlasLocalHistoryFile;
      out AVersion: TAtlasLocalHistoryVersion): Boolean; static;
    /// <summary>Version, die zum Zeitpunkt ATimeUtc gilt; False, wenn der Verlauf die Datei da noch nicht kannte.
    /// </summary>
    class function TryVersionAt(const AFile: TAtlasLocalHistoryFile; const ATimeUtc: TDateTime;
      out AVersion: TAtlasLocalHistoryVersion): Boolean; static;
    /// <summary>Alle Dateien zum Zeitpunkt ATimeUtc.</summary>
    class function FilesAt(const AIndex: TAtlasLocalHistoryIndex;
      const ATimeUtc: TDateTime): TArray<TAtlasLocalHistoryFileState>; static;
    /// <summary>Dateien des Stands AEntryId: seit dem vorigen Stand geändert, bei einer Marke seit der vorigen
    /// Marke.</summary>
    class function FilesOf(const AIndex: TAtlasLocalHistoryIndex;
      AEntryId: Integer): TArray<TAtlasLocalHistoryFileState>; static;
    /// <summary>Hashwerte aller Inhalte mit ihrer gepackten Größe; gibt der Aufrufer frei.</summary>
    class function Contents(const AIndex: TAtlasLocalHistoryIndex): TDictionary<string, Int64>; static;
    /// <summary>Platz aller Inhalte in Byte; gleiche zählen einmal.</summary>
    class function TotalBytes(const AIndex: TAtlasLocalHistoryIndex): Int64; static;
    /// <summary>AIndex als JSON, Dateinamen relativ zu ARoot.</summary>
    class function ToJson(const AIndex: TAtlasLocalHistoryIndex; const ARoot: string): string; static;
    /// <summary>Liest einen Index; False, wenn AText kein Index ist. Unbrauchbare Teile fehlen.</summary>
    class function TryParse(const AText, ARoot: string; out AIndex: TAtlasLocalHistoryIndex): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.StrUtils,
  Atlas.Text.Json,
  Atlas.Text.Names;

const
  /// <summary>Tage zwischen dem Nullpunkt von TDateTime und dem 1.1.1970.</summary>
  cUnixDays = 25569;
  /// <summary>Namen der Arten in der Datei.</summary>
  cKindNames: array[TAtlasLocalHistoryKind] of string = ('baseline', 'saved', 'buildOk', 'buildFailed', 'testsGreen',
    'testsRed', 'beforeEdit', 'beforeVcs', 'beforeRestore', 'own');
  /// <summary>Zustand einer Datei, die der Verlauf noch nicht kennt bzw. die es nicht gibt, neben den Hashwerten.
  /// </summary>
  cUnknownState = '?';
  cGoneState = '-';

type
  /// <summary>Eine Datei gehört zu einem Stand; beides als Stelle im Index.</summary>
  TOwnedFile = record
    /// <summary>Stelle des Stands.</summary>
    Entry: Integer;
    /// <summary>Stelle der Datei.</summary>
    FileAt: Integer;
  end;

  /// <summary>Ordnet Dateien den Ständen zu, einmal für die einfachen Stände und einmal für die Marken.</summary>
  TOwnership = class
  private
    FIndex: TAtlasLocalHistoryIndex;
    /// <summary>Je Stand die Stelle der ersten Marke ab dort; -1 ohne.</summary>
    FNextMark: TArray<Integer>;
    FOwned: TList<TOwnedFile>;
    /// <summary>Stand, zu dem AVersion unter den Marken bzw. den einfachen Ständen gehört; -1 ohne.</summary>
    function OwnerOf(const AVersion: TAtlasLocalHistoryVersion; AMarks: Boolean): Integer;
    /// <summary>Ordnet die Datei der Stelle AFileAt den Marken bzw. den einfachen Ständen zu.</summary>
    procedure Assign(AFileAt: Integer; AMarks: Boolean);
  public
    /// <summary>Ordnet alle Dateien von AIndex zu.</summary>
    constructor Create(const AIndex: TAtlasLocalHistoryIndex);
    destructor Destroy; override;
    /// <summary>Alle Zuordnungen; je Stand und Datei eine.</summary>
    property Owned: TList<TOwnedFile> read FOwned;
  end;

/// <summary>Millisekunden seit 1970; 0 bleibt 0.</summary>
function MillisecondsOf(const ATimeUtc: TDateTime): Int64;
begin
  Result := 0;
  if ATimeUtc <> 0 then
  begin
    Result := Round((ATimeUtc - cUnixDays) * MSecsPerDay);
  end;
end;

/// <summary>Zeit zu AMilliseconds seit 1970; 0 bleibt 0, ebenso alles außerhalb des Kalenders.</summary>
function TimeOf(AMilliseconds: Int64): TDateTime;
begin
  Result := 0;
  if AMilliseconds <> 0 then
  begin
    Result := cUnixDays + AMilliseconds / MSecsPerDay;
    if (Result < 0) or (Result > MaxDateTime) then
    begin
      Result := 0;
    end;
  end;
end;

/// <summary>Zustand der Datei mit AVersion: Hash oder cGoneState.</summary>
function StateName(const AVersion: TAtlasLocalHistoryVersion): string;
begin
  Result := AVersion.Hash;
  if AVersion.Deleted then
  begin
    Result := cGoneState;
  end;
end;

{ TOwnership }

constructor TOwnership.Create(const AIndex: TAtlasLocalHistoryIndex);
var
  mAt, mMark: Integer;
begin
  inherited Create;
  FIndex := AIndex;
  FOwned := TList<TOwnedFile>.Create;
  SetLength(FNextMark, Length(AIndex.Entries));
  mMark := -1;
  for mAt := High(AIndex.Entries) downto 0 do
  begin
    if AIndex.Entries[mAt].Kind in cAtlasLocalHistoryMarks then
    begin
      mMark := mAt;
    end;
    FNextMark[mAt] := mMark;
  end;
  for mAt := 0 to High(AIndex.Files) do
  begin
    Assign(mAt, False);
    Assign(mAt, True);
  end;
end;

destructor TOwnership.Destroy;
begin
  FOwned.Free;
  inherited Destroy;
end;

function TOwnership.OwnerOf(const AVersion: TAtlasLocalHistoryVersion; AMarks: Boolean): Integer;
begin
  Result := TAtlasLocalHistoryModel.FirstFrom(FIndex.Entries, AVersion.ValidFrom);
  if Result = Length(FIndex.Entries) then
  begin
    Exit(-1);
  end;
  if AMarks then
  begin
    Result := FNextMark[Result];
  end
  else if FIndex.Entries[Result].Kind in cAtlasLocalHistoryMarks then
  begin
    Result := -1;
  end;
  if (Result >= 0) and ((AVersion.ValidFrom <= FIndex.Entries[Result].SinceUtc) or
    (AVersion.FromBuffer and (AVersion.ValidFrom <> FIndex.Entries[Result].TimeUtc))) then
  begin
    Result := -1;
  end;
end;

procedure TOwnership.Assign(AFileAt: Integer; AMarks: Boolean);
var
  mOwned: TOwnedFile;
  mVersion: TAtlasLocalHistoryVersion;
  mOwner: Integer;
  mBefore, mState: string;
  mBuffer: Boolean;

  /// <summary>Schließt die Versionen des Stands mOwned.Entry ab.</summary>
  procedure Close;
  begin
    if (mOwned.Entry >= 0) and (mBuffer or (mState <> mBefore)) then
    begin
      FOwned.Add(mOwned);
    end;
    mBuffer := False;
    mBefore := mState;
  end;

begin
  mOwned.Entry := -1;
  mOwned.FileAt := AFileAt;
  mBuffer := False;
  mBefore := cUnknownState;
  mState := cUnknownState;
  for mVersion in FIndex.Files[AFileAt].Versions do
  begin
    if AMarks or not mVersion.FromBuffer then
    begin
      mOwner := OwnerOf(mVersion, AMarks);
      if mOwner <> mOwned.Entry then
      begin
        Close;
        mOwned.Entry := mOwner;
      end;
      mBuffer := mBuffer or mVersion.FromBuffer;
      if not mVersion.FromBuffer then
      begin
        mState := StateName(mVersion);
      end;
      // Der Ausgangsstand ist nur für den Stand etwas Neues, der seinetwegen entstand.
      if mVersion.Baseline and
        ((mOwner < 0) or (FIndex.Entries[mOwner].Kind <> TAtlasLocalHistoryKind.Baseline)) then
      begin
        mBefore := mState;
      end;
    end;
  end;
  Close;
end;

{ TAtlasLocalHistoryModel }

class function TAtlasLocalHistoryModel.NewIndex(const ANowUtc: TDateTime): TAtlasLocalHistoryIndex;
begin
  Result := Default(TAtlasLocalHistoryIndex);
  Result.StartedUtc := Normalized(ANowUtc);
  Result.NextId := 1;
end;

class function TAtlasLocalHistoryModel.Detached(const AIndex: TAtlasLocalHistoryIndex): TAtlasLocalHistoryIndex;
begin
  Result := AIndex;
  Result.Entries := Copy(AIndex.Entries);
  Result.Files := Copy(AIndex.Files);
end;

class function TAtlasLocalHistoryModel.Normalized(const ATimeUtc: TDateTime): TDateTime;
begin
  Result := TimeOf(MillisecondsOf(ATimeUtc));
end;

class function TAtlasLocalHistoryModel.FreeTime(const AIndex: TAtlasLocalHistoryIndex;
  const ATimeUtc: TDateTime): TDateTime;
var
  mAt: Integer;
begin
  Result := Normalized(ATimeUtc);
  for mAt := 0 to High(AIndex.Entries) do
  begin
    if AIndex.Entries[mAt].TimeUtc = Result then
    begin
      Result := TimeOf(MillisecondsOf(Result) + 1);
    end;
  end;
end;

class function TAtlasLocalHistoryModel.FirstFrom(const AEntries: TArray<TAtlasLocalHistoryEntry>;
  const ATimeUtc: TDateTime): Integer;
var
  mLow, mHigh, mMiddle: Integer;
begin
  mLow := 0;
  mHigh := Length(AEntries);
  while mLow < mHigh do
  begin
    mMiddle := (mLow + mHigh) div 2;
    if AEntries[mMiddle].TimeUtc < ATimeUtc then
    begin
      mLow := mMiddle + 1;
    end
    else
    begin
      mHigh := mMiddle;
    end;
  end;
  Result := mLow;
end;

class procedure TAtlasLocalHistoryModel.PlaceEntry(var AEntries: TArray<TAtlasLocalHistoryEntry>; ACount: Integer;
  const AEntry: TAtlasLocalHistoryEntry);
var
  mAt: Integer;
begin
  mAt := ACount;
  while (mAt > 0) and (AEntries[mAt - 1].TimeUtc > AEntry.TimeUtc) do
  begin
    AEntries[mAt] := AEntries[mAt - 1];
    Dec(mAt);
  end;
  AEntries[mAt] := AEntry;
end;

class procedure TAtlasLocalHistoryModel.PlaceVersion(var AVersions: TArray<TAtlasLocalHistoryVersion>;
  ACount: Integer; const AVersion: TAtlasLocalHistoryVersion);
var
  mAt: Integer;
begin
  mAt := ACount;
  while (mAt > 0) and (AVersions[mAt - 1].ValidFrom > AVersion.ValidFrom) do
  begin
    AVersions[mAt] := AVersions[mAt - 1];
    Dec(mAt);
  end;
  AVersions[mAt] := AVersion;
end;

class function TAtlasLocalHistoryModel.AddEntry(var AIndex: TAtlasLocalHistoryIndex; AKind: TAtlasLocalHistoryKind;
  const AText: string; const ATimeUtc: TDateTime): Integer;
var
  mEntry: TAtlasLocalHistoryEntry;
begin
  mEntry := Default(TAtlasLocalHistoryEntry);
  mEntry.Id := AIndex.NextId;
  mEntry.TimeUtc := Normalized(ATimeUtc);
  mEntry.Kind := AKind;
  mEntry.Text := AText;
  Inc(AIndex.NextId);
  SetLength(AIndex.Entries, Length(AIndex.Entries) + 1);
  PlaceEntry(AIndex.Entries, High(AIndex.Entries), mEntry);
  Result := mEntry.Id;
end;

class procedure TAtlasLocalHistoryModel.AddVersion(var AIndex: TAtlasLocalHistoryIndex; const AFileName: string;
  const AVersion: TAtlasLocalHistoryVersion);
var
  mFile: Integer;
  mVersions: TArray<TAtlasLocalHistoryVersion>;
begin
  mFile := FindFile(AIndex, AFileName);
  if mFile < 0 then
  begin
    SetLength(AIndex.Files, Length(AIndex.Files) + 1);
    mFile := High(AIndex.Files);
    AIndex.Files[mFile].FileName := AFileName;
  end;
  // Eigene Liste: Die alte kann noch jemand lesen.
  mVersions := Copy(AIndex.Files[mFile].Versions);
  SetLength(mVersions, Length(mVersions) + 1);
  PlaceVersion(mVersions, High(mVersions), AVersion);
  AIndex.Files[mFile].Versions := mVersions;
end;

class procedure TAtlasLocalHistoryModel.SetSeen(var AIndex: TAtlasLocalHistoryIndex; AFile: Integer;
  const ASeenUtc: TDateTime);
var
  mVersions: TArray<TAtlasLocalHistoryVersion>;
  mAt: Integer;
begin
  mAt := NewestOf(AIndex.Files[AFile]);
  if mAt >= 0 then
  begin
    mVersions := Copy(AIndex.Files[AFile].Versions);
    mVersions[mAt].SeenUtc := ASeenUtc;
    AIndex.Files[AFile].Versions := mVersions;
  end;
end;

class procedure TAtlasLocalHistoryModel.CountFiles(var AIndex: TAtlasLocalHistoryIndex);
var
  mOwnership: TOwnership;
  mOwned: TOwnedFile;
  mAt: Integer;
begin
  for mAt := 0 to High(AIndex.Entries) do
  begin
    AIndex.Entries[mAt].FileCount := 0;
  end;
  mOwnership := TOwnership.Create(AIndex);
  try
    for mOwned in mOwnership.Owned do
    begin
      Inc(AIndex.Entries[mOwned.Entry].FileCount);
    end;
  finally
    mOwnership.Free;
  end;
end;

class function TAtlasLocalHistoryModel.FindFile(const AIndex: TAtlasLocalHistoryIndex;
  const AFileName: string): Integer;
begin
  Result := High(AIndex.Files);
  while (Result >= 0) and not SameText(AIndex.Files[Result].FileName, AFileName) do
  begin
    Dec(Result);
  end;
end;

class function TAtlasLocalHistoryModel.NewestOf(const AFile: TAtlasLocalHistoryFile): Integer;
begin
  Result := High(AFile.Versions);
  while (Result >= 0) and AFile.Versions[Result].FromBuffer do
  begin
    Dec(Result);
  end;
end;

class function TAtlasLocalHistoryModel.TryNewest(const AFile: TAtlasLocalHistoryFile;
  out AVersion: TAtlasLocalHistoryVersion): Boolean;
var
  mAt: Integer;
begin
  AVersion := Default(TAtlasLocalHistoryVersion);
  mAt := NewestOf(AFile);
  Result := mAt >= 0;
  if Result then
  begin
    AVersion := AFile.Versions[mAt];
  end;
end;

class function TAtlasLocalHistoryModel.TryVersionAt(const AFile: TAtlasLocalHistoryFile; const ATimeUtc: TDateTime;
  out AVersion: TAtlasLocalHistoryVersion): Boolean;
var
  mAt: Integer;
begin
  AVersion := Default(TAtlasLocalHistoryVersion);
  Result := False;
  mAt := High(AFile.Versions);
  while not Result and (mAt >= 0) do
  begin
    Result := (AFile.Versions[mAt].ValidFrom = ATimeUtc) or
      ((AFile.Versions[mAt].ValidFrom < ATimeUtc) and not AFile.Versions[mAt].FromBuffer);
    if Result then
    begin
      AVersion := AFile.Versions[mAt];
    end;
    Dec(mAt);
  end;
end;

class function TAtlasLocalHistoryModel.StateOf(const AFile: TAtlasLocalHistoryFile;
  const ATimeUtc: TDateTime): TAtlasLocalHistoryFileState;
var
  mNewest: TAtlasLocalHistoryVersion;
begin
  Result.FileName := AFile.FileName;
  Result.Known := TryVersionAt(AFile, ATimeUtc, Result.Version);
  Result.ChangedSince := not Result.Known or not TryNewest(AFile, mNewest) or
    (StateName(mNewest) <> StateName(Result.Version));
end;

class function TAtlasLocalHistoryModel.FilesAt(const AIndex: TAtlasLocalHistoryIndex;
  const ATimeUtc: TDateTime): TArray<TAtlasLocalHistoryFileState>;
var
  mAt: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AIndex.Files));
  for mAt := 0 to High(AIndex.Files) do
  begin
    Result[mAt] := StateOf(AIndex.Files[mAt], Normalized(ATimeUtc));
  end;
end;

class function TAtlasLocalHistoryModel.FilesOf(const AIndex: TAtlasLocalHistoryIndex;
  AEntryId: Integer): TArray<TAtlasLocalHistoryFileState>;
var
  mOwnership: TOwnership;
  mOwned: TOwnedFile;
  mCount: Integer;
begin
  Result := nil;
  mCount := 0;
  mOwnership := TOwnership.Create(AIndex);
  try
    SetLength(Result, mOwnership.Owned.Count);
    for mOwned in mOwnership.Owned do
    begin
      if AIndex.Entries[mOwned.Entry].Id = AEntryId then
      begin
        Result[mCount] := StateOf(AIndex.Files[mOwned.FileAt], AIndex.Entries[mOwned.Entry].TimeUtc);
        Inc(mCount);
      end;
    end;
  finally
    mOwnership.Free;
  end;
  SetLength(Result, mCount);
end;

class function TAtlasLocalHistoryModel.Contents(const AIndex: TAtlasLocalHistoryIndex): TDictionary<string, Int64>;
var
  mFile: TAtlasLocalHistoryFile;
  mVersion: TAtlasLocalHistoryVersion;
begin
  Result := TDictionary<string, Int64>.Create;
  for mFile in AIndex.Files do
  begin
    for mVersion in mFile.Versions do
    begin
      if not mVersion.Deleted then
      begin
        Result.AddOrSetValue(mVersion.Hash, mVersion.PackedSize);
      end;
    end;
  end;
end;

class function TAtlasLocalHistoryModel.TotalBytes(const AIndex: TAtlasLocalHistoryIndex): Int64;
var
  mContents: TDictionary<string, Int64>;
  mSize: Int64;
begin
  Result := 0;
  mContents := Contents(AIndex);
  try
    for mSize in mContents.Values do
    begin
      Inc(Result, mSize);
    end;
  finally
    mContents.Free;
  end;
end;

class function TAtlasLocalHistoryModel.FileToJson(const AFile: TAtlasLocalHistoryFile;
  const ARoot: string): TJSONObject;
var
  mVersions: TJSONArray;
  mVersion: TAtlasLocalHistoryVersion;
  mItem: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', TTextNames.RelativeTo(ARoot, AFile.FileName).Replace(PathDelim, '/'));
  mVersions := TJSONArray.Create;
  Result.AddPair('versions', mVersions);
  for mVersion in AFile.Versions do
  begin
    mItem := TJSONObject.Create;
    mVersions.AddElement(mItem);
    TJsonBuild.AddNumber(mItem, 'from', MillisecondsOf(mVersion.ValidFrom));
    TJsonBuild.AddText(mItem, 'hash', mVersion.Hash);
    TJsonBuild.AddNumber(mItem, 'size', mVersion.Size);
    TJsonBuild.AddNumber(mItem, 'packed', mVersion.PackedSize);
    TJsonBuild.AddNumber(mItem, 'seen', MillisecondsOf(mVersion.SeenUtc));
    TJsonBuild.AddFlag(mItem, 'deleted', mVersion.Deleted);
    TJsonBuild.AddFlag(mItem, 'baseline', mVersion.Baseline);
    TJsonBuild.AddFlag(mItem, 'buffer', mVersion.FromBuffer);
  end;
end;

class function TAtlasLocalHistoryModel.ToJson(const AIndex: TAtlasLocalHistoryIndex; const ARoot: string): string;
var
  mRoot, mItem: TJSONObject;
  mItems: TJSONArray;
  mEntry: TAtlasLocalHistoryEntry;
  mFile: TAtlasLocalHistoryFile;
begin
  mRoot := TJSONObject.Create;
  TJsonBuild.AddNumber(mRoot, 'started', MillisecondsOf(AIndex.StartedUtc));
  TJsonBuild.AddNumber(mRoot, 'nextId', AIndex.NextId);
  mItems := TJSONArray.Create;
  mRoot.AddPair('entries', mItems);
  for mEntry in AIndex.Entries do
  begin
    mItem := TJSONObject.Create;
    mItems.AddElement(mItem);
    TJsonBuild.AddNumber(mItem, 'id', mEntry.Id);
    TJsonBuild.AddNumber(mItem, 'time', MillisecondsOf(mEntry.TimeUtc));
    mItem.AddPair('kind', cKindNames[mEntry.Kind]);
    TJsonBuild.AddText(mItem, 'text', mEntry.Text);
    TJsonBuild.AddNumber(mItem, 'since', MillisecondsOf(mEntry.SinceUtc));
  end;
  mItems := TJSONArray.Create;
  mRoot.AddPair('files', mItems);
  for mFile in AIndex.Files do
  begin
    mItems.AddElement(FileToJson(mFile, ARoot));
  end;
  Result := TJsonBuild.TextAndFree(mRoot);
end;

class function TAtlasLocalHistoryModel.EntryFromJson(AValue: TJSONObject;
  out AEntry: TAtlasLocalHistoryEntry): Boolean;
var
  mKind: Integer;
begin
  AEntry := Default(TAtlasLocalHistoryEntry);
  AEntry.Id := TJsonRead.Int(AValue, 'id');
  AEntry.TimeUtc := TimeOf(TJsonRead.Int64Or(AValue, 'time', 0));
  AEntry.Text := TJsonRead.Text(AValue, 'text');
  AEntry.SinceUtc := TimeOf(TJsonRead.Int64Or(AValue, 'since', 0));
  mKind := IndexStr(TJsonRead.Text(AValue, 'kind'), cKindNames);
  Result := (AEntry.Id > 0) and (AEntry.Id < MaxInt) and (AEntry.TimeUtc > 0) and (mKind >= 0);
  if Result then
  begin
    AEntry.Kind := TAtlasLocalHistoryKind(mKind);
  end;
end;

class function TAtlasLocalHistoryModel.EntriesFromJson(
  const AItems: TArray<TJSONObject>): TArray<TAtlasLocalHistoryEntry>;
var
  mItem: TJSONObject;
  mEntry: TAtlasLocalHistoryEntry;
  mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AItems));
  mCount := 0;
  for mItem in AItems do
  begin
    if EntryFromJson(mItem, mEntry) then
    begin
      PlaceEntry(Result, mCount, mEntry);
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

class function TAtlasLocalHistoryModel.VersionFromJson(AValue: TJSONObject;
  out AVersion: TAtlasLocalHistoryVersion): Boolean;
begin
  AVersion := Default(TAtlasLocalHistoryVersion);
  AVersion.ValidFrom := TimeOf(TJsonRead.Int64Or(AValue, 'from', 0));
  AVersion.Hash := TJsonRead.Text(AValue, 'hash');
  AVersion.Size := TJsonRead.Int64Or(AValue, 'size', 0);
  AVersion.PackedSize := TJsonRead.Int64Or(AValue, 'packed', 0);
  AVersion.SeenUtc := TimeOf(TJsonRead.Int64Or(AValue, 'seen', 0));
  AVersion.Deleted := TJsonRead.Flag(AValue, 'deleted');
  AVersion.Baseline := TJsonRead.Flag(AValue, 'baseline');
  AVersion.FromBuffer := TJsonRead.Flag(AValue, 'buffer');
  Result := (AVersion.ValidFrom > 0) and (AVersion.Deleted = (AVersion.Hash = '')) and
    InRange(AVersion.Size, 0, MaxInt) and InRange(AVersion.PackedSize, 0, MaxInt);
end;

class function TAtlasLocalHistoryModel.FileFromJson(AValue: TJSONObject; const ARoot: string;
  out AFile: TAtlasLocalHistoryFile): Boolean;
var
  mName: string;
  mItem: TJSONObject;
  mItems: TArray<TJSONObject>;
  mVersion: TAtlasLocalHistoryVersion;
  mCount: Integer;
begin
  AFile := Default(TAtlasLocalHistoryFile);
  mName := TJsonRead.Text(AValue, 'name').Replace('/', PathDelim);
  AFile.FileName := IncludeTrailingPathDelimiter(ARoot) + mName;
  mItems := TJsonRead.Objects(AValue, 'versions');
  SetLength(AFile.Versions, Length(mItems));
  mCount := 0;
  for mItem in mItems do
  begin
    if VersionFromJson(mItem, mVersion) then
    begin
      PlaceVersion(AFile.Versions, mCount, mVersion);
      Inc(mCount);
    end;
  end;
  SetLength(AFile.Versions, mCount);
  Result := (mName <> '') and (mCount > 0);
end;

class function TAtlasLocalHistoryModel.FilesFromJson(const AItems: TArray<TJSONObject>;
  const ARoot: string): TArray<TAtlasLocalHistoryFile>;
var
  mItem: TJSONObject;
  mFile: TAtlasLocalHistoryFile;
  mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AItems));
  mCount := 0;
  for mItem in AItems do
  begin
    if FileFromJson(mItem, ARoot, mFile) then
    begin
      Result[mCount] := mFile;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

class function TAtlasLocalHistoryModel.TryParse(const AText, ARoot: string;
  out AIndex: TAtlasLocalHistoryIndex): Boolean;
var
  mRoot: TJSONObject;
  mEntry: TAtlasLocalHistoryEntry;
begin
  AIndex := Default(TAtlasLocalHistoryIndex);
  mRoot := TJsonRead.ParseObject(AText);
  try
    Result := (TJsonRead.Items(mRoot, 'entries') <> nil) and (TJsonRead.Items(mRoot, 'files') <> nil);
    if not Result then
    begin
      Exit;
    end;
    AIndex.StartedUtc := TimeOf(TJsonRead.Int64Or(mRoot, 'started', 0));
    AIndex.NextId := Max(1, TJsonRead.Int(mRoot, 'nextId'));
    AIndex.Entries := EntriesFromJson(TJsonRead.Objects(mRoot, 'entries'));
    AIndex.Files := FilesFromJson(TJsonRead.Objects(mRoot, 'files'), ARoot);
  finally
    mRoot.Free;
  end;
  for mEntry in AIndex.Entries do
  begin
    AIndex.NextId := Max(AIndex.NextId, mEntry.Id + 1);
  end;
  CountFiles(AIndex);
end;

end.
