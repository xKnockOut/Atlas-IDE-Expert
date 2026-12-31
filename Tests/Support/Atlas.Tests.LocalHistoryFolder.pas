unit Atlas.Tests.LocalHistoryFolder;

// Testhilfe zum lokalen Verlauf (#4005): ein Ordner mit echten Dateien, daneben die Ablage, dazu eine gestellte Uhr.
// Alle Zeiten sind Minuten nach TLocalHistorySample.At(0), auch die Schreibzeiten der Dateien.

interface

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store;

type
  /// <summary>Ordner, Ablage und Uhr eines Tests.</summary>
  TLocalHistoryFolder = class
  public const
    /// <summary>So lange wartet eine Ablage hier auf eine gesperrte.</summary>
    cLockWaitMs = 200;
  private
    FHome: string;
    FMinute: Double;
    FHistory: IAtlasLocalHistory;
    function GetRoot: string;
    function GetBase: string;
    function GetHistory: IAtlasLocalHistory;
    /// <summary>Ablage zum Ordner ARoot.</summary>
    function OpenStore(const ARoot: string; ALockWaitMs: Integer): IAtlasLocalHistory;
    /// <summary>Marke der Art AKind zur Minute AMinute, noch nicht gesetzt.</summary>
    class function MarkOf(AKind: TAtlasLocalHistoryKind; AMinute: Double): TAtlasLocalHistoryMark; static;
    /// <summary>Der Ordner AFolder ist zuletzt zur Minute AMinute geändert.</summary>
    class procedure StampFolder(const AFolder: string; AMinute: Double); static;
  public
    /// <summary>Legt den Ordner leer an; die Uhr steht auf 0.</summary>
    constructor Create;
    /// <summary>Löscht alles.</summary>
    destructor Destroy; override;
    /// <summary>Eine weitere Ablage über demselben Ordner, wie in einer zweiten IDE.</summary>
    function Another(ALockWaitMs: Integer = cLockWaitMs): IAtlasLocalHistory;
    /// <summary>Ablage zum Ordner AName neben Root, mit einem Stand; der Ordner ist angelegt.</summary>
    function Neighbour(const AName: string): IAtlasLocalHistory;
    /// <summary>Voller Pfad der Datei AName ('Src/A.pas').</summary>
    function PathOf(const AName: string): string;
    /// <summary>Schreibt AText als UTF-8 ohne BOM mit der Schreibzeit AMinute.</summary>
    procedure Write(const AName, AText: string; AMinute: Double);
    /// <summary>Schreibt ABytes mit der Schreibzeit AMinute.</summary>
    procedure WriteBytes(const AName: string; const ABytes: TBytes; AMinute: Double);
    /// <summary>Löscht die Datei AName zur Minute AMinute; so steht es an ihrem Ordner. -1 = zur echten Zeit.</summary>
    procedure Remove(const AName: string; AMinute: Double = -1);
    /// <summary>Löscht den Ordner AName mit allem darin zur Minute AMinute.</summary>
    procedure RemoveFolder(const AName: string; AMinute: Double);
    /// <summary>Datei AName ist im Editor geöffnet.</summary>
    procedure Opened(const AName: string);
    /// <summary>Datei AName vor ihrer ersten Änderung sichern.</summary>
    function Secure(const AName: string): TAtlasLocalHistoryOutcome;
    /// <summary>Datei AName ist gespeichert.</summary>
    function Saved(const AName: string): TAtlasLocalHistoryOutcome;
    /// <summary>Marke der Art AKind zur Minute AMinute; -1 = jetzt.</summary>
    function Mark(AKind: TAtlasLocalHistoryKind; AMinute: Double = -1): TAtlasLocalHistoryOutcome;
    /// <summary>Marke AKind mit dem Puffertext AText der Datei AName zur Minute AMinute; -1 = jetzt.</summary>
    function MarkWithBuffer(AKind: TAtlasLocalHistoryKind; const AName, AText: string;
      AMinute: Double = -1): TAtlasLocalHistoryOutcome;
    /// <summary>Dateien von AStates als „Name=Text“, sortiert, mit Komma getrennt; „?“ für unbekannt, „-“ für
    /// gelöscht.</summary>
    function Describe(const AStates: TArray<TAtlasLocalHistoryFileState>): string;
    /// <summary>Alle Stände als „Art:Minute(Dateien)“, der älteste zuerst.</summary>
    function Entries: string;
    /// <summary>Alle Dateien zur Minute AMinute, wie Describe.</summary>
    function At(AMinute: Double): string;
    /// <summary>Dateien der Ablage, deren Pfad APart enthält.</summary>
    function StoredFiles(const APart: string): TArray<string>;
    /// <summary>Ordner, dessen Verlauf festgehalten wird.</summary>
    property Root: string read GetRoot;
    /// <summary>Ordner aller Ablagen.</summary>
    property Base: string read GetBase;
    /// <summary>Die Ablage; beim ersten Zugriff angelegt.</summary>
    property History: IAtlasLocalHistory read GetHistory;
    /// <summary>Uhrzeit der Ablagen.</summary>
    property Minute: Double read FMinute write FMinute;
  end;

implementation

uses
  System.IOUtils,
  System.DateUtils,
  System.TypInfo,
  Atlas.Text.Arrays,
  Atlas.Tests.TempFolder,
  Atlas.Tests.LocalHistory,
  Atlas.Plugin.Files.TextFile,
  Atlas.IDE.VersionControl.LocalHistory.Internals.Model,
  Atlas.IDE.VersionControl.LocalHistory.Providers.Store;

/// <summary>Zeit AMinute Minuten nach dem Beginn.</summary>
function TimeAt(AMinute: Double): TDateTime;
begin
  Result := TAtlasLocalHistoryModel.Normalized(TLocalHistorySample.At(0) + AMinute / MinsPerDay);
end;

{ TLocalHistoryFolder }

constructor TLocalHistoryFolder.Create;
begin
  inherited Create;
  FHome := TPath.Combine(TPath.GetTempPath, 'atlas-verlauf-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  TDirectory.CreateDirectory(Root);
end;

destructor TLocalHistoryFolder.Destroy;
begin
  FHistory := nil;
  TTestTempFolder.Remove(FHome);
  inherited Destroy;
end;

function TLocalHistoryFolder.GetRoot: string;
begin
  Result := TPath.Combine(FHome, 'Projekt');
end;

function TLocalHistoryFolder.GetBase: string;
begin
  Result := TPath.Combine(FHome, 'Verlauf');
end;

function TLocalHistoryFolder.OpenStore(const ARoot: string; ALockWaitMs: Integer): IAtlasLocalHistory;
var
  mSources: TAtlasLocalHistorySources;
begin
  mSources := TAtlasLocalHistorySources.Standard(Base, ARoot);
  mSources.LockWaitMs := ALockWaitMs;
  mSources.UtcNow :=
    function: TDateTime
    begin
      Result := TimeAt(FMinute);
    end;
  Result := TAtlasLocalHistoryStore.Create(mSources);
end;

function TLocalHistoryFolder.Another(ALockWaitMs: Integer): IAtlasLocalHistory;
begin
  Result := OpenStore(Root, ALockWaitMs);
end;

function TLocalHistoryFolder.Neighbour(const AName: string): IAtlasLocalHistory;
var
  mRoot, mFile: string;
begin
  mRoot := TPath.Combine(FHome, AName);
  mFile := TPath.Combine(mRoot, 'A.pas');
  TDirectory.CreateDirectory(mRoot);
  TFile.WriteAllText(mFile, AName, TEncoding.ASCII);
  Result := OpenStore(mRoot, cLockWaitMs);
  Result.RecordSaved(TArray<string>.Create(mFile));
end;

function TLocalHistoryFolder.GetHistory: IAtlasLocalHistory;
begin
  if FHistory = nil then
  begin
    FHistory := Another;
  end;
  Result := FHistory;
end;

function TLocalHistoryFolder.PathOf(const AName: string): string;
begin
  Result := TPath.Combine(Root, AName.Replace('/', PathDelim));
end;

procedure TLocalHistoryFolder.WriteBytes(const AName: string; const ABytes: TBytes; AMinute: Double);
var
  mPath: string;
begin
  mPath := PathOf(AName);
  TDirectory.CreateDirectory(ExtractFileDir(mPath));
  // Wie Atlas in einem Schritt ersetzen: Der Leser im Hintergrund kann die Datei gerade offen haben.
  TAtlasTextFile.Replace(mPath, ABytes);
  TFile.SetLastWriteTime(mPath, TTimeZone.Local.ToLocalTime(TimeAt(AMinute)));
end;

procedure TLocalHistoryFolder.Write(const AName, AText: string; AMinute: Double);
begin
  WriteBytes(AName, TEncoding.UTF8.GetBytes(AText), AMinute);
end;

class procedure TLocalHistoryFolder.StampFolder(const AFolder: string; AMinute: Double);
begin
  TDirectory.SetLastWriteTime(AFolder, TTimeZone.Local.ToLocalTime(TimeAt(AMinute)));
end;

procedure TLocalHistoryFolder.Remove(const AName: string; AMinute: Double);
begin
  TFile.Delete(PathOf(AName));
  if AMinute >= 0 then
  begin
    StampFolder(ExtractFileDir(PathOf(AName)), AMinute);
  end;
end;

procedure TLocalHistoryFolder.RemoveFolder(const AName: string; AMinute: Double);
begin
  TDirectory.Delete(PathOf(AName), True);
  StampFolder(ExtractFileDir(PathOf(AName)), AMinute);
end;

procedure TLocalHistoryFolder.Opened(const AName: string);
begin
  History.RecordOpened(TArray<string>.Create(PathOf(AName)));
end;

function TLocalHistoryFolder.Secure(const AName: string): TAtlasLocalHistoryOutcome;
begin
  Result := History.SecureBaseline(TArray<string>.Create(PathOf(AName)));
end;

function TLocalHistoryFolder.Saved(const AName: string): TAtlasLocalHistoryOutcome;
begin
  Result := History.RecordSaved(TArray<string>.Create(PathOf(AName)));
end;

class function TLocalHistoryFolder.MarkOf(AKind: TAtlasLocalHistoryKind; AMinute: Double): TAtlasLocalHistoryMark;
begin
  Result := Default(TAtlasLocalHistoryMark);
  Result.Kind := AKind;
  if AMinute >= 0 then
  begin
    Result.TimeUtc := TimeAt(AMinute);
  end;
end;

function TLocalHistoryFolder.Mark(AKind: TAtlasLocalHistoryKind; AMinute: Double): TAtlasLocalHistoryOutcome;
begin
  Result := History.SetMark(MarkOf(AKind, AMinute));
end;

function TLocalHistoryFolder.MarkWithBuffer(AKind: TAtlasLocalHistoryKind; const AName, AText: string;
  AMinute: Double): TAtlasLocalHistoryOutcome;
var
  mMark: TAtlasLocalHistoryMark;
begin
  mMark := MarkOf(AKind, AMinute);
  SetLength(mMark.Buffers, 1);
  mMark.Buffers[0].FileName := PathOf(AName);
  mMark.Buffers[0].Text := AText;
  Result := History.SetMark(mMark);
end;

function TLocalHistoryFolder.Describe(const AStates: TArray<TAtlasLocalHistoryFileState>): string;
var
  mTexts: TArray<string>;
  mAt: Integer;
  mText: string;
begin
  mTexts := nil;
  SetLength(mTexts, Length(AStates));
  for mAt := 0 to High(AStates) do
  begin
    if not AStates[mAt].Known then
    begin
      mText := '?';
    end
    else if AStates[mAt].Version.Deleted then
    begin
      mText := '-';
    end
    else
    begin
      mText := History.ReadContent(AStates[mAt].FileName, AStates[mAt].Version).Decoded.Text;
    end;
    mTexts[mAt] := ExtractFileName(AStates[mAt].FileName) + '=' + mText;
  end;
  TTextArrays.SortTexts(mTexts);
  Result := string.Join(',', mTexts);
end;

function TLocalHistoryFolder.Entries: string;
var
  mEntry: TAtlasLocalHistoryEntry;
begin
  Result := '';
  for mEntry in History.Index.Entries do
  begin
    Result := Result + Format(' %s:%d(%s)', [GetEnumName(TypeInfo(TAtlasLocalHistoryKind), Ord(mEntry.Kind)),
      Round((mEntry.TimeUtc - TLocalHistorySample.At(0)) * MinsPerDay), Describe(History.FilesOf(mEntry.Id))]);
  end;
  Result := Trim(Result);
end;

function TLocalHistoryFolder.At(AMinute: Double): string;
begin
  Result := Describe(History.FilesAt(TimeAt(AMinute)));
end;

function TLocalHistoryFolder.StoredFiles(const APart: string): TArray<string>;
var
  mFile: string;
begin
  Result := nil;
  if TDirectory.Exists(Base) then
  begin
    for mFile in TDirectory.GetFiles(Base, '*', TSearchOption.soAllDirectories) do
    begin
      if mFile.Contains(APart) then
      begin
        Result := Result + [mFile];
      end;
    end;
  end;
end;

end.
