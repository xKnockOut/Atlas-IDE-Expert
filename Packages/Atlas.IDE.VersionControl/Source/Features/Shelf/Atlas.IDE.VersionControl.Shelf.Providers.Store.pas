/// <summary>Ablage der beiseitegelegten Blöcke auf der Platte, je Projektgruppe ein Ordner und je Block eine
/// Patchdatei.</summary>
/// <remarks>
/// Ablage der beiseitegelegten Blöcke (#898):
/// %LOCALAPPDATA%\Atlas\Beiseite\&lt;Projektgruppe&gt;\&lt;Zeitpunkt&gt;.patch.
/// - Je Block eine eigene Datei: Zwei Delphi-Fenster mit derselben Projektgruppe überschreiben einander nichts.
/// - Gleichnamige Projektgruppen in verschiedenen Ordnern teilen sich den Ordner; jede Datei nennt ihre Projektgruppe,
///   fremde bleiben unsichtbar (TAtlasShelfPatches).
/// - Gelesen wird bei jeder Frage neu, denn es sind wenige kleine Dateien.
/// - Entfernte Einträge merkt sich die Ablage im Speicher, Undo schreibt sie wieder.
/// Ordner, Projektgruppe und Uhr reicht die Shell als TAtlasShelfStoreSources herein. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shelf.Providers.Store;

interface

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.Shelf.Contract;

type
  /// <summary>Was die Ablage von außen braucht.</summary>
  TAtlasShelfStoreSources = record
    /// <summary>Ordner aller Projektgruppen.</summary>
    Root: string;
    /// <summary>Geöffnete Projektgruppe, ohne Gruppe das aktive Projekt; '' ohne Projekt.</summary>
    GroupKey: TFunc<string>;
    /// <summary>Jetzt in UTC.</summary>
    UtcNow: TFunc<TDateTime>;
  end;

  /// <summary>Ablage als Patchdateien.</summary>
  TAtlasShelfStoreProvider = class(TInterfacedObject, IAtlasShelfStore)
  private
    FSources: TAtlasShelfStoreSources;
    /// <summary>Entfernte Einträge aller Projektgruppen, der letzte zuletzt.</summary>
    FRemoved: TAtlasShelfEntries;
    /// <summary>Ordner der Projektgruppe AGroup.</summary>
    function Folder(const AGroup: string): string;
    /// <summary>Datei von AEntry nach Group und Id.</summary>
    function FileOf(const AEntry: TAtlasShelfEntry): string;
    /// <summary>Gibt AEntry eine noch freie Kennung zu seinem Zeitpunkt.</summary>
    procedure AssignId(var AEntry: TAtlasShelfEntry);
    /// <summary>Liest den Eintrag aus AFile der Projektgruppe AGroup; False bei einer fremden oder unlesbaren
    /// Datei.</summary>
    function Load(const AFile, AGroup: string; out AEntry: TAtlasShelfEntry): Boolean;
    /// <summary>Schreibt AEntry unter seiner Id; False mit einer Zeile im Protokoll, wenn das scheitert.</summary>
    function Save(const AEntry: TAtlasShelfEntry): Boolean;
    /// <summary>Index des zuletzt entfernten Eintrags der geöffneten Projektgruppe; -1 ohne.</summary>
    function LastRemoved: Integer;
  public
    /// <summary>Ablage mit den Zugängen ASources.</summary>
    constructor Create(const ASources: TAtlasShelfStoreSources);
    /// <inheritdoc/>
    function Entries: TAtlasShelfEntries;
    /// <inheritdoc/>
    function Add(var AEntry: TAtlasShelfEntry): Boolean;
    /// <inheritdoc/>
    function Reload(var AEntry: TAtlasShelfEntry): Boolean;
    /// <inheritdoc/>
    function Update(const AEntry: TAtlasShelfEntry): Boolean;
    /// <inheritdoc/>
    function Remove(const AEntry: TAtlasShelfEntry): Boolean;
    /// <inheritdoc/>
    procedure Drop(const AEntry: TAtlasShelfEntry);
    /// <inheritdoc/>
    function CanUndo: Boolean;
    /// <inheritdoc/>
    function Undo: Boolean;
  end;

implementation

uses
  System.IOUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Text.Files,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.DataFile,
  Atlas.IDE.VersionControl.Shelf.Internals.Patches;

const
  cExtension = '.patch';
  /// <summary>Ordner, wenn kein Projekt offen ist.</summary>
  cNoGroup = '_';
  /// <summary>Name der Ablage im Protokoll.</summary>
  cProtocolName = 'Beiseitegelegt'; // german-ok Protokoll
  /// <summary>Zeile im Protokoll mit dem Fehler des Betriebssystems.</summary>
  cNotDeleted = 'Beiseitegelegt: Datei nicht gelöscht (Fehler %d)'; // german-ok Protokoll

{ TAtlasShelfStoreProvider }

constructor TAtlasShelfStoreProvider.Create(const ASources: TAtlasShelfStoreSources);
begin
  inherited Create;
  FSources := ASources;
end;

function TAtlasShelfStoreProvider.Folder(const AGroup: string): string;
var
  mName: string;
begin
  mName := TPath.GetFileNameWithoutExtension(AGroup);
  if mName = '' then
  begin
    mName := cNoGroup;
  end;
  Result := TPath.Combine(FSources.Root, mName);
end;

function TAtlasShelfStoreProvider.FileOf(const AEntry: TAtlasShelfEntry): string;
begin
  Result := TPath.Combine(Folder(AEntry.Group), AEntry.Id + cExtension);
end;

procedure TAtlasShelfStoreProvider.AssignId(var AEntry: TAtlasShelfEntry);
var
  mStart: string;
  mCount: Integer;
begin
  // Der Zeitpunkt sortiert die Dateien; die Nummer trennt Blöcke derselben Sekunde.
  mStart := FormatDateTime('yyyymmdd"-"hhnnss', AEntry.TakenAt);
  mCount := 1;
  repeat
    AEntry.Id := Format('%s-%.3d', [mStart, mCount]);
    Inc(mCount);
  until not FileExists(FileOf(AEntry));
end;

function TAtlasShelfStoreProvider.Save(const AEntry: TAtlasShelfEntry): Boolean;
begin
  Result := False;
  try
    TAtlasDataFile.Write(FileOf(AEntry), TAtlasShelfPatches.ToText(AEntry, AEntry.Group));
    Result := True;
  except
    on E: Exception do
      TAtlasDataFile.ReportNotWritten(cProtocolName, E);
  end;
end;

function TAtlasShelfStoreProvider.Load(const AFile, AGroup: string; out AEntry: TAtlasShelfEntry): Boolean;
var
  mText: string;
begin
  Result := TAtlasDataFile.TryRead(AFile, mText) and TAtlasShelfPatches.TryParse(mText, AGroup, AEntry);
  if Result then
  begin
    AEntry.Id := TPath.GetFileNameWithoutExtension(AFile);
    AEntry.Group := AGroup;
  end;
end;

function TAtlasShelfStoreProvider.Entries: TAtlasShelfEntries;
var
  mFiles: TArray<string>;
  mFile, mGroup: string;
  mEntry: TAtlasShelfEntry;
  mCount: Integer;
begin
  Result := nil;
  mGroup := FSources.GroupKey();
  if not DirectoryExists(Folder(mGroup)) then
  begin
    Exit;
  end;
  mFiles := TDirectory.GetFiles(Folder(mGroup), '*' + cExtension);
  TArray.Sort<string>(mFiles, TComparer<string>.Construct(
    function(const ALeft, ARight: string): Integer
    begin
      Result := CompareText(ARight, ALeft);
    end));
  SetLength(Result, Length(mFiles));
  mCount := 0;
  for mFile in mFiles do
  begin
    if Load(mFile, mGroup, mEntry) then
    begin
      Result[mCount] := mEntry;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

function TAtlasShelfStoreProvider.Add(var AEntry: TAtlasShelfEntry): Boolean;
begin
  AEntry.TakenAt := FSources.UtcNow();
  AEntry.Group := FSources.GroupKey();
  AssignId(AEntry);
  Result := Save(AEntry);
end;

function TAtlasShelfStoreProvider.Reload(var AEntry: TAtlasShelfEntry): Boolean;
var
  mEntry: TAtlasShelfEntry;
begin
  Result := Load(FileOf(AEntry), AEntry.Group, mEntry);
  if Result then
  begin
    AEntry := mEntry;
  end;
end;

function TAtlasShelfStoreProvider.Update(const AEntry: TAtlasShelfEntry): Boolean;
begin
  Result := FileExists(FileOf(AEntry)) and Save(AEntry);
end;

function TAtlasShelfStoreProvider.Remove(const AEntry: TAtlasShelfEntry): Boolean;
begin
  Result := System.SysUtils.DeleteFile(FileOf(AEntry));
  if not Result then
  begin
    TAtlasGuard.Log(Format(cNotDeleted, [TTextFiles.LastOSError]));
    Exit;
  end;
  SetLength(FRemoved, Length(FRemoved) + 1);
  FRemoved[High(FRemoved)] := AEntry;
end;

procedure TAtlasShelfStoreProvider.Drop(const AEntry: TAtlasShelfEntry);
begin
  TAtlasDataFile.RemoveQuietly(FileOf(AEntry));
end;

function TAtlasShelfStoreProvider.LastRemoved: Integer;
begin
  Result := High(FRemoved);
  while (Result >= 0) and not SameText(FRemoved[Result].Group, FSources.GroupKey()) do
  begin
    Dec(Result);
  end;
end;

function TAtlasShelfStoreProvider.CanUndo: Boolean;
begin
  Result := LastRemoved >= 0;
end;

function TAtlasShelfStoreProvider.Undo: Boolean;
var
  mIndex: Integer;
begin
  mIndex := LastRemoved;
  Result := (mIndex >= 0) and Save(FRemoved[mIndex]);
  if Result then
  begin
    Delete(FRemoved, mIndex, 1);
  end;
end;

end.
