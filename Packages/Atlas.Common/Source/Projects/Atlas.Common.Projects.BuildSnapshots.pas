/// <summary>Schnappschüsse erfolgreicher Builds (#555) als Hashes je Datei und Vergleich mit dem heutigen
/// Stand.</summary>
/// <remarks>
/// Schnappschüsse erfolgreicher Builds (#555): Bei jedem erfolgreichen Build merkt sich Atlas je Datei des Projekts
/// den Inhalt (als Hash); nur Dateien, deren Inhalt neu ist, werden gespeichert. Nach einem fehlgeschlagenen Build
/// zeigt der Vergleich des heutigen Stands mit dem letzten Schnappschuss, was sich seither geändert hat. Hier steht die
/// Rechnung ohne Dateizugriff:
/// - Changes: geänderte, neue und entfernte Dateien gegenüber einem Schnappschuss, nach Pfad sortiert.
/// - Expired: welche Schnappschüsse bei einer Obergrenze wegfallen (die ältesten).
/// - Unreferenced: welche gespeicherten Inhalte kein bleibender Schnappschuss mehr braucht.
/// - ToJson und FromJson: der Schnappschuss als Text (Format 1).</remarks>
unit Atlas.Common.Projects.BuildSnapshots;

interface

uses
  System.SysUtils;

type
{$SCOPEDENUMS ON}
  TSnapshotChangeKind = (Changed, Added, Removed);
{$SCOPEDENUMS OFF}

  TSnapshotFile = record
    /// <summary>Absoluter Pfad der Datei.</summary>
    Path: string;
    /// <summary>Hash des Inhalts; gleich lautende Hashes teilen sich den gespeicherten Inhalt.</summary>
    Hash: string;
  end;

  TBuildSnapshot = record
    /// <summary>Laufende Nummer; der höhere Wert ist der jüngere Schnappschuss.</summary>
    Number: Int64;
    /// <summary>Zeit des Builds (ISO 8601, UTC); '' unbekannt.</summary>
    Time: string;
    Files: TArray<TSnapshotFile>;
  end;

  TSnapshotChange = record
    Kind: TSnapshotChangeKind;
    Path: string;
  end;

  TBuildSnapshots = class
  public
    /// <summary>Unterschiede von ASnapshot zum heutigen Stand ACurrent, nach Pfad sortiert (ohne Beachtung der
    /// Schreibweise); leer, wenn alles gleich ist.</summary>
    class function Changes(const ASnapshot: TBuildSnapshot; const ACurrent: TArray<TSnapshotFile>):
      TArray<TSnapshotChange>; static;
    /// <summary>Nummern der Schnappschüsse, die bei höchstens AKeep wegfallen (die ältesten); AKeep unter 1 lässt
    /// alle wegfallen.</summary>
    class function Expired(const ANumbers: TArray<Int64>; AKeep: Integer): TArray<Int64>; static;
    /// <summary>Hashes, die kein Schnappschuss in AKept braucht, aus AStored (den gespeicherten Inhalten).</summary>
    class function Unreferenced(const AKept: TArray<TBuildSnapshot>; const AStored: TArray<string>):
      TArray<string>; static;
    /// <summary>Schnappschuss als JSON-Text mit Formatnummer, Nummer, Zeit und Dateien; Gegenstück zu
    /// FromJson.</summary>
    class function ToJson(const ASnapshot: TBuildSnapshot): string; static;
    /// <summary>False bei ungültigem Text oder fremdem Format.</summary>
    class function FromJson(const AJson: string; out ASnapshot: TBuildSnapshot): Boolean; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  System.JSON,
  System.Math,
  Atlas.Text.Json,
  Atlas.Common.Projects.Paths;

const
  cFormat = 1;

function Key(const APath: string): string;
begin
  Result := LowerCase(TProjectPaths.Normalize(APath));
end;

function ByPath(const ALeft, ARight: TSnapshotChange): Integer;
begin
  Result := CompareText(ALeft.Path, ARight.Path);
end;

class function TBuildSnapshots.Changes(const ASnapshot: TBuildSnapshot; const ACurrent: TArray<TSnapshotFile>):
  TArray<TSnapshotChange>;
var
  mStored: TDictionary<string, string>;
  mSeen: TDictionary<string, Boolean>;
  mFile: TSnapshotFile;
  mHash: string;
  mChange: TSnapshotChange;
  mList: TList<TSnapshotChange>;
begin
  mStored := TDictionary<string, string>.Create;
  mSeen := TDictionary<string, Boolean>.Create;
  mList := TList<TSnapshotChange>.Create;
  try
    for mFile in ASnapshot.Files do
    begin
      mStored.AddOrSetValue(Key(mFile.Path), mFile.Hash);
    end;
    for mFile in ACurrent do
    begin
      mSeen.AddOrSetValue(Key(mFile.Path), True);
      mChange.Path := mFile.Path;
      if not mStored.TryGetValue(Key(mFile.Path), mHash) then
      begin
        mChange.Kind := TSnapshotChangeKind.Added;
        mList.Add(mChange);
      end
      else if mHash <> mFile.Hash then
      begin
        mChange.Kind := TSnapshotChangeKind.Changed;
        mList.Add(mChange);
      end;
    end;
    for mFile in ASnapshot.Files do
    begin
      if not mSeen.ContainsKey(Key(mFile.Path)) then
      begin
        mChange.Kind := TSnapshotChangeKind.Removed;
        mChange.Path := mFile.Path;
        mList.Add(mChange);
      end;
    end;
    mList.Sort(TComparer<TSnapshotChange>.Construct(ByPath));
    Result := mList.ToArray;
  finally
    mList.Free;
    mSeen.Free;
    mStored.Free;
  end;
end;

class function TBuildSnapshots.Expired(const ANumbers: TArray<Int64>; AKeep: Integer): TArray<Int64>;
var
  mSorted: TArray<Int64>;
  mIndex: Integer;
begin
  mSorted := Copy(ANumbers);
  TArray.Sort<Int64>(mSorted);
  Result := nil;
  for mIndex := 0 to High(mSorted) - Max(AKeep, 0) do
  begin
    Result := Result + [mSorted[mIndex]];
  end;
end;

class function TBuildSnapshots.Unreferenced(const AKept: TArray<TBuildSnapshot>; const AStored: TArray<string>):
  TArray<string>;
var
  mNeeded: TDictionary<string, Boolean>;
  mSnapshot: TBuildSnapshot;
  mFile: TSnapshotFile;
  mHash: string;
begin
  mNeeded := TDictionary<string, Boolean>.Create;
  try
    for mSnapshot in AKept do
    begin
      for mFile in mSnapshot.Files do
      begin
        mNeeded.AddOrSetValue(mFile.Hash, True);
      end;
    end;
    Result := nil;
    for mHash in AStored do
    begin
      if not mNeeded.ContainsKey(mHash) then
      begin
        Result := Result + [mHash];
      end;
    end;
  finally
    mNeeded.Free;
  end;
end;

class function TBuildSnapshots.ToJson(const ASnapshot: TBuildSnapshot): string;
var
  mRoot, mItem: TJSONObject;
  mFiles: TJSONArray;
  mFile: TSnapshotFile;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('format', TJSONNumber.Create(cFormat));
    mRoot.AddPair('number', TJSONNumber.Create(ASnapshot.Number));
    mRoot.AddPair('time', ASnapshot.Time);
    mFiles := TJSONArray.Create;
    for mFile in ASnapshot.Files do
    begin
      mItem := TJSONObject.Create;
      mItem.AddPair('path', mFile.Path);
      mItem.AddPair('hash', mFile.Hash);
      mFiles.AddElement(mItem);
    end;
    mRoot.AddPair('files', mFiles);
    Result := mRoot.ToJSON([]);
  finally
    mRoot.Free;
  end;
end;

class function TBuildSnapshots.FromJson(const AJson: string; out ASnapshot: TBuildSnapshot): Boolean;
var
  mRoot: TJSONObject;
  mItem: TJSONObject;
  mFile: TSnapshotFile;
begin
  ASnapshot := Default(TBuildSnapshot);
  mRoot := TJsonRead.ParseObject(AJson);
  Result := (mRoot <> nil) and (TJsonRead.IntOr(mRoot, 'format', 0) = cFormat);
  if mRoot = nil then
  begin
    Exit;
  end;
  try
    if Result then
    begin
      ASnapshot.Number := TJsonRead.Int64Or(mRoot, 'number', 0);
      ASnapshot.Time := TJsonRead.Text(mRoot, 'time');
      for mItem in TJsonRead.Objects(mRoot, 'files') do
      begin
        mFile.Path := TJsonRead.Text(mItem, 'path');
        mFile.Hash := TJsonRead.Text(mItem, 'hash');
        ASnapshot.Files := ASnapshot.Files + [mFile];
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

end.
