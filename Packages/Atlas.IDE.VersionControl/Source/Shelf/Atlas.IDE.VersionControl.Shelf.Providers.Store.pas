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
  private type
    /// <summary>Entfernter Eintrag und die Projektgruppe, zu der er gehört.</summary>
    TRemoved = record
      Group: string;
      Entry: TAtlasShelfEntry;
    end;
  private
    FSources: TAtlasShelfStoreSources;
    FRemoved: TArray<TRemoved>;
    /// <summary>Ordner der geöffneten Projektgruppe.</summary>
    function Folder: string;
    /// <summary>Datei des Eintrags AId.</summary>
    function FileOf(const AId: string): string;
    /// <summary>Noch freie Kennung zum Zeitpunkt ATakenAt.</summary>
    function NewId(ATakenAt: TDateTime): string;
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
  Atlas.Plugin.Files.DataFile,
  Atlas.IDE.VersionControl.Shelf.Patches;

const
  cExtension = '.patch';
  /// <summary>Ordner, wenn kein Projekt offen ist.</summary>
  cNoGroup = '_';
  /// <summary>Name der Ablage im Protokoll.</summary>
  cProtocolName = 'Beiseitegelegt'; // german-ok Protokoll

{ TAtlasShelfStoreProvider }

constructor TAtlasShelfStoreProvider.Create(const ASources: TAtlasShelfStoreSources);
begin
  inherited Create;
  FSources := ASources;
end;

function TAtlasShelfStoreProvider.Folder: string;
var
  mName: string;
begin
  mName := TPath.GetFileNameWithoutExtension(FSources.GroupKey());
  if mName = '' then
  begin
    mName := cNoGroup;
  end;
  Result := TPath.Combine(FSources.Root, mName);
end;

function TAtlasShelfStoreProvider.FileOf(const AId: string): string;
begin
  Result := TPath.Combine(Folder, AId + cExtension);
end;

function TAtlasShelfStoreProvider.NewId(ATakenAt: TDateTime): string;
var
  mStart: string;
  mCount: Integer;
begin
  // Der Zeitpunkt sortiert die Dateien; die Nummer trennt Blöcke derselben Sekunde.
  mStart := FormatDateTime('yyyymmdd"-"hhnnss', ATakenAt);
  mCount := 1;
  repeat
    Result := Format('%s-%.3d', [mStart, mCount]);
    Inc(mCount);
  until not FileExists(FileOf(Result));
end;

function TAtlasShelfStoreProvider.Save(const AEntry: TAtlasShelfEntry): Boolean;
begin
  Result := False;
  try
    TAtlasDataFile.Write(FileOf(AEntry.Id), TAtlasShelfPatches.ToText(AEntry, FSources.GroupKey()));
    Result := True;
  except
    on E: Exception do
      TAtlasDataFile.ReportNotWritten(cProtocolName, E);
  end;
end;

function TAtlasShelfStoreProvider.Entries: TAtlasShelfEntries;
var
  mFiles: TArray<string>;
  mFile, mText: string;
  mEntry: TAtlasShelfEntry;
  mCount: Integer;
begin
  Result := nil;
  if not DirectoryExists(Folder) then
  begin
    Exit;
  end;
  mFiles := TDirectory.GetFiles(Folder, '*' + cExtension);
  TArray.Sort<string>(mFiles, TComparer<string>.Construct(
    function(const ALeft, ARight: string): Integer
    begin
      Result := CompareText(ARight, ALeft);
    end));
  SetLength(Result, Length(mFiles));
  mCount := 0;
  for mFile in mFiles do
  begin
    if TAtlasDataFile.TryRead(mFile, mText) and TAtlasShelfPatches.TryParse(mText, FSources.GroupKey(), mEntry) then
    begin
      mEntry.Id := TPath.GetFileNameWithoutExtension(mFile);
      Result[mCount] := mEntry;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

function TAtlasShelfStoreProvider.Add(var AEntry: TAtlasShelfEntry): Boolean;
begin
  AEntry.TakenAt := FSources.UtcNow();
  AEntry.Id := NewId(AEntry.TakenAt);
  Result := Save(AEntry);
end;

function TAtlasShelfStoreProvider.Update(const AEntry: TAtlasShelfEntry): Boolean;
begin
  Result := FileExists(FileOf(AEntry.Id)) and Save(AEntry);
end;

function TAtlasShelfStoreProvider.Remove(const AEntry: TAtlasShelfEntry): Boolean;
var
  mRemoved: TRemoved;
begin
  Result := System.SysUtils.DeleteFile(FileOf(AEntry.Id));
  if not Result then
  begin
    Exit;
  end;
  mRemoved.Group := FSources.GroupKey();
  mRemoved.Entry := AEntry;
  SetLength(FRemoved, Length(FRemoved) + 1);
  FRemoved[High(FRemoved)] := mRemoved;
end;

procedure TAtlasShelfStoreProvider.Drop(const AEntry: TAtlasShelfEntry);
begin
  TAtlasDataFile.RemoveQuietly(FileOf(AEntry.Id));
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
  Result := (mIndex >= 0) and Save(FRemoved[mIndex].Entry);
  if Result then
  begin
    Delete(FRemoved, mIndex, 1);
  end;
end;

end.
