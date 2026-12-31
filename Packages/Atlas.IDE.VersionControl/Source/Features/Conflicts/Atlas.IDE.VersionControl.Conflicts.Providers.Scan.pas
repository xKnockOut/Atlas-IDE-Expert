/// <summary>Sucht Konfliktblöcke in Dateien (IAtlasConflictScan).</summary>
/// <remarks>
/// Suche nach Merge-Konfliktblöcken in Dateien (#1892) für die Liste der betroffenen Dateien und die Prüfung vor dem
/// Kompilieren. Offene Dateien zählen mit ihrem Puffer, alle anderen von der Platte; unveränderte (Zeitstempel und
/// Größe) liest sie nicht noch einmal, damit ein großes Projekt nur beim ersten Build ganz gelesen wird.</remarks>
unit Atlas.IDE.VersionControl.Conflicts.Providers.Scan;

interface

uses
  System.Generics.Collections,
  Atlas.IDE.VersionControl.Conflicts.Contract;

type
  /// <summary>Sucht Konfliktblöcke in Dateien und merkt sich unveränderte.</summary>
  TAtlasConflictScan = class(TInterfacedObject, IAtlasConflictScan)
  public const
    /// <summary>Größere Dateien liest Find nicht: Quelltext ist das nicht mehr, und Find läuft im Hauptthread.
    /// </summary>
    cMaxBytes = 16 * 1024 * 1024;
  private type
    /// <summary>Stand einer gelesenen Datei und die Anfangszeilen ihrer Blöcke.</summary>
    TSeen = record
      /// <summary>Änderungszeit beim Lesen.</summary>
      Changed: TDateTime;
      /// <summary>Größe beim Lesen in Byte.</summary>
      Size: Int64;
      /// <summary>Anfangszeilen der Blöcke.</summary>
      Lines: TArray<Integer>;
    end;
  private
    /// <summary>Gelesene Dateien nach kleingeschriebenem Pfad.</summary>
    FSeen: TDictionary<string, TSeen>;
    /// <summary>Anfangszeilen der Blöcke von AFileName auf der Platte; unverändert aus dem Gemerkten.</summary>
    function LinesOnDisk(const AFileName: string): TArray<Integer>;
  public
    /// <summary>Legt das Gedächtnis der gelesenen Dateien leer an.</summary>
    constructor Create;
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <inheritdoc/>
    function Find(const AFiles: TArray<string>; const AOpen: TAtlasConflictOpenText): TArray<TAtlasConflictFile>;
    /// <inheritdoc/>
    function IsClean(const AFileName: string): Boolean;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.ConflictMarkers,
  Atlas.Text.ConflictMarkers.Contract,
  Atlas.Text.Encoding,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Files.TextFile;

/// <summary>Anfangszeilen der vollständigen Blöcke in AText.</summary>
function LinesOf(const AText: string): TArray<Integer>;
var
  mBlocks: TArray<TConflictBlock>;
  mIndex: Integer;
begin
  Result := nil;
  mBlocks := TConflictMarkers.Find(AText);
  SetLength(Result, Length(mBlocks));
  for mIndex := 0 to High(mBlocks) do
  begin
    Result[mIndex] := mBlocks[mIndex].StartLine;
  end;
end;

/// <summary>Text von ABytes zum Suchen nach Marken, nie zum Zurückschreiben. Trifft beim Merge eine Fassung in UTF-8
/// mit BOM auf eine in ANSI, stehen hinter der BOM ungültige Folgen; dann gilt der Rest als ANSI, die Marken selbst
/// sind reines ASCII.</summary>
function TextOf(const ABytes: TBytes): string;
var
  mStart: Integer;
begin
  try
    Result := TAtlasTextFile.Decode(ABytes).Text;
  except
    on EEncodingError do
    begin
      mStart := TTextEncodingProbe.BomLength(TTextEncodingProbe.BomOf(ABytes));
      Result := TEncoding.ANSI.GetString(ABytes, mStart, Length(ABytes) - mStart);
    end;
  end;
end;

/// <summary>Zeitstempel und Größe von AFileName; False ohne Datei.</summary>
function StateOf(const AFileName: string; out AChanged: TDateTime; out ASize: Int64): Boolean;
var
  mSearch: TSearchRec;
begin
  AChanged := 0;
  ASize := 0;
  Result := FindFirst(AFileName, faAnyFile, mSearch) = 0;
  if Result then
  begin
    try
      AChanged := mSearch.TimeStamp;
      ASize := mSearch.Size;
    finally
      FindClose(mSearch);
    end;
  end;
end;

{ TAtlasConflictScan }

constructor TAtlasConflictScan.Create;
begin
  inherited Create;
  FSeen := TDictionary<string, TSeen>.Create;
end;

destructor TAtlasConflictScan.Destroy;
begin
  FSeen.Free;
  inherited Destroy;
end;

function TAtlasConflictScan.LinesOnDisk(const AFileName: string): TArray<Integer>;
var
  mSeen, mNow: TSeen;
  mBytes: TBytes;
  mKey: string;
begin
  Result := nil;
  mNow := Default(TSeen);
  if not StateOf(AFileName, mNow.Changed, mNow.Size) or (mNow.Size > cMaxBytes) then
  begin
    Exit;
  end;
  mKey := TPathKeys.KeyOf(AFileName);
  if FSeen.TryGetValue(mKey, mSeen) and (mSeen.Changed = mNow.Changed) and (mSeen.Size = mNow.Size) then
  begin
    Exit(mSeen.Lines);
  end;
  // Gesperrt: beim nächsten Mal noch einmal versuchen.
  if not TAtlasTextFile.TryReadAllBytes(AFileName, mBytes) then
  begin
    Exit;
  end;
  if not TAtlasTextFile.IsBinaryForm(mBytes) then
  begin
    mNow.Lines := LinesOf(TextOf(mBytes));
  end;
  FSeen.AddOrSetValue(mKey, mNow);
  Result := mNow.Lines;
end;

function TAtlasConflictScan.IsClean(const AFileName: string): Boolean;
var
  mBytes: TBytes;
begin
  if not FileExists(AFileName) then
  begin
    Exit(True);
  end;
  Result := TAtlasTextFile.TryReadAllBytes(AFileName, mBytes) and (TAtlasTextFile.IsBinaryForm(mBytes) or
    not TConflictMarkers.HasMarkers(TextOf(mBytes)));
end;

function TAtlasConflictScan.Find(const AFiles: TArray<string>;
  const AOpen: TAtlasConflictOpenText): TArray<TAtlasConflictFile>;
var
  mName, mText: string;
  mFile: TAtlasConflictFile;
begin
  Result := nil;
  for mName in AFiles do
  begin
    mFile.FileName := mName;
    if Assigned(AOpen) and AOpen(mName, mText) then
    begin
      mFile.Lines := LinesOf(mText);
    end
    else
    begin
      mFile.Lines := LinesOnDisk(mName);
    end;
    if mFile.Lines <> nil then
    begin
      Result := Result + [mFile];
    end;
  end;
end;

end.
