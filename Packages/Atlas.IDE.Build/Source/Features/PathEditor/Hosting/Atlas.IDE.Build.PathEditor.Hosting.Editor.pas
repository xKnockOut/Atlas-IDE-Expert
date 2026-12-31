/// <summary>Pfad-Editor ohne VCL und Open Tools API: hält die Listen aller Ebenen und rechnet, was das Fenster zeigt
/// und tut.</summary>
/// <remarks>
/// Pfad-Editor (#781), Kern ohne VCL und Open Tools API: TAtlasPathEditor hält die Listen aller Ebenen, wie der
/// Benutzer sie gerade bearbeitet, und rechnet daraus alles, was das Fenster zeigt und tut:
///   - Rows: die Einträge der offenen Ebene mit aufgelöstem Pfad, Zustand (vorhanden, fehlt, doppelt, nur .dcu, Makro
///     unbekannt, geerbt) und der Angabe, in wie vielen Gegenstücken der Ebene (etwa Debug und Release) sie stehen;
///   - Add, Paste, Replace, Remove, Move, MakeRelative: Bearbeiten der offenen Liste;
///   - ShareWithPeers („In alle Konfigurationen übernehmen“), RemoveEverywhere („Aus allen entfernen“);
///   - Summary und ChangedLevels: was Übernehmen schreibt, für die Fußzeile („2 hinzugefügt, 1 entfernt“).
/// Ordner prüfen und Makros einsetzen machen Funktionen der IDE-Seite; die Ergebnisse der Ordner merkt sich der Editor,
/// bis er freigegeben wird (das Fenster ist kurz offen, die Platte bleibt unberührt, solange nichts umgeschaltet wird).
/// </remarks>
unit Atlas.IDE.Build.PathEditor.Hosting.Editor;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Build.Framework.Paths.Contract;

type
  TAtlasPathEditor = class
  private
    FSource: TAtlasPathSource;
    FOriginal: TAtlasPathLevels;
    FExpand: TAtlasPathExpandFor;
    FProbe: TAtlasPathProbe;
    FFacts: TDictionary<string, TAtlasPathFolderFacts>;
    FCurrent: Integer;
    /// <summary>Wählt die Ebene AValue; ungültige Werte bleiben ohne Wirkung.</summary>
    procedure SetCurrent(AValue: Integer);
    /// <summary>Setzt die Einträge der Ebene ALevel.</summary>
    procedure SetEntries(ALevel: Integer; const AEntries: TArray<string>);
    /// <summary>Gegenstücke der Ebene ALevel: Ebenen derselben Gruppe außer ihr selbst; leer ohne Gruppe.</summary>
    function PeersOf(ALevel: Integer): TArray<Integer>;
    function InsertAt(ALevel: Integer): Integer;
    /// <summary>Angaben zum Ordner AFolder, je Ordner nur einmal geprüft.</summary>
    function Probed(const AFolder: string): TAtlasPathFolderFacts;
    /// <summary>Löst AText für die offene Ebene auf (Makros, relativ); False, wenn das nicht geht.</summary>
    function ExpandCurrent(const AText: string; out AResolved: string): Boolean;
    function OwnEntry(AIndex: Integer; out AText: string): Boolean;
  public
    /// <summary>Editor für die Listen aus ASource (eigene Kopien); AExpand löst Einträge auf, AProbe prüft
    /// Ordner.</summary>
    constructor Create(const ASource: TAtlasPathSource; const AExpand: TAtlasPathExpandFor;
      const AProbe: TAtlasPathProbe);
    destructor Destroy; override;
    /// <summary>Art der Pfadliste (Suchpfad oder Bibliothekspfad).</summary>
    function Kind: TAtlasPathKind;
    /// <summary>Die Quelle mit den bearbeiteten Listen.</summary>
    function Source: TAtlasPathSource;
    /// <summary>Zahl der Ebenen.</summary>
    function LevelCount: Integer;
    /// <summary>Ebene an Stelle AIndex.</summary>
    function LevelAt(AIndex: Integer): TAtlasPathLevel;
    /// <summary>Offene Ebene (Stelle in Levels); ungültige Werte bleiben ohne Wirkung.</summary>
    property Current: Integer read FCurrent write SetCurrent;
    /// <summary>Einträge der offenen Ebene.</summary>
    function Entries: TArray<string>;
    /// <summary>Geprüfte Einträge der offenen Ebene.</summary>
    function Rows: TAtlasPathRows;
    /// <summary>Hängt AText an (vor den Verweis auf die Ebene darüber); steht er schon darin, bleibt die Liste
    /// gleich. Ergebnis: Stelle des Eintrags, -1 bei leerem Text.</summary>
    function Add(const AText: string): Integer;
    /// <summary>Fügt die Einträge der Liste AText (Trenner ";" oder Zeilenumbruch) vor Stelle AAt ein (-1 = am Ende);
    /// Ergebnis: Zahl der eingefügten Einträge.</summary>
    function Paste(const AText: string; AAt: Integer): Integer;
    /// <summary>Ersetzt den Eintrag an Stelle AIndex; False bei leerem Text oder ungültiger Stelle.</summary>
    function Replace(AIndex: Integer; const AText: string): Boolean;
    /// <summary>Entfernt den Eintrag an Stelle AIndex der offenen Ebene.</summary>
    procedure Remove(AIndex: Integer);
    /// <summary>Verschiebt den Eintrag um ADelta Stellen; Ergebnis: seine neue Stelle.</summary>
    function Move(AIndex, ADelta: Integer): Integer;
    /// <summary>Schreibt den Eintrag relativ zum Projektordner; False, wenn das nicht geht (Makro, schon relativ,
    /// anderes Laufwerk, kein Projektordner).</summary>
    function MakeRelative(AIndex: Integer): Boolean;
    /// <summary>Hat die offene Ebene Gegenstücke, und ist der Eintrag kein Verweis auf die Ebene darüber?</summary>
    function CanShare(AIndex: Integer): Boolean;
    /// <summary>Nimmt den Eintrag in alle Gegenstücke auf; Ergebnis: Zahl der Ebenen, die ihn neu bekamen.</summary>
    function ShareWithPeers(AIndex: Integer): Integer;
    /// <summary>Entfernt den Eintrag aus der offenen Ebene und allen Gegenstücken; Ergebnis: Zahl der Ebenen.</summary>
    function RemoveEverywhere(AIndex: Integer): Integer;
    /// <summary>Die gewählten Einträge (AIndexes) mit ";" zusammengesetzt, ohne Auswahl alle der Ebene.</summary>
    function CopyText(const AIndexes: TArray<Integer>): string;
    /// <summary>Was Übernehmen schreibt: hinzugefügte und entfernte Einträge und geänderte Ebenen.</summary>
    function Summary: TAtlasPathSummary;
    /// <summary>Ebenen, deren Liste sich gegenüber dem Stand beim Öffnen geändert hat (Stellen in Levels).</summary>
    function ChangedLevels: TArray<Integer>;
  end;

implementation

uses
  Atlas.IDE.Build.Framework.Paths.List;

{ TAtlasPathEditor }

constructor TAtlasPathEditor.Create(const ASource: TAtlasPathSource; const AExpand: TAtlasPathExpandFor;
  const AProbe: TAtlasPathProbe);
var
  mIndex: Integer;
begin
  inherited Create;
  FSource := ASource;
  FExpand := AExpand;
  FProbe := AProbe;
  FFacts := TDictionary<string, TAtlasPathFolderFacts>.Create;
  // Eigene Kopien der Listen: Der Aufrufer behält seine, der Editor ändert nur seine.
  SetLength(FSource.Levels, Length(ASource.Levels));
  SetLength(FOriginal, Length(ASource.Levels));
  for mIndex := 0 to High(ASource.Levels) do
  begin
    FSource.Levels[mIndex] := ASource.Levels[mIndex];
    FSource.Levels[mIndex].Entries := Copy(ASource.Levels[mIndex].Entries, 0, MaxInt);
    FOriginal[mIndex] := FSource.Levels[mIndex];
    FOriginal[mIndex].Entries := Copy(ASource.Levels[mIndex].Entries, 0, MaxInt);
  end;
  FCurrent := 0;
  if (ASource.Active >= 0) and (ASource.Active <= High(ASource.Levels)) then
  begin
    FCurrent := ASource.Active;
  end;
end;

destructor TAtlasPathEditor.Destroy;
begin
  FFacts.Free;
  inherited Destroy;
end;

function TAtlasPathEditor.Kind: TAtlasPathKind;
begin
  Result := FSource.Kind;
end;

function TAtlasPathEditor.Source: TAtlasPathSource;
begin
  Result := FSource;
end;

function TAtlasPathEditor.LevelCount: Integer;
begin
  Result := Length(FSource.Levels);
end;

function TAtlasPathEditor.LevelAt(AIndex: Integer): TAtlasPathLevel;
begin
  Result := FSource.Levels[AIndex];
end;

procedure TAtlasPathEditor.SetCurrent(AValue: Integer);
begin
  if (AValue >= 0) and (AValue <= High(FSource.Levels)) then
  begin
    FCurrent := AValue;
  end;
end;

procedure TAtlasPathEditor.SetEntries(ALevel: Integer; const AEntries: TArray<string>);
begin
  FSource.Levels[ALevel].Entries := AEntries;
end;

function TAtlasPathEditor.Entries: TArray<string>;
begin
  Result := nil;
  if (FCurrent >= 0) and (FCurrent <= High(FSource.Levels)) then
  begin
    Result := FSource.Levels[FCurrent].Entries;
  end;
end;

function TAtlasPathEditor.PeersOf(ALevel: Integer): TArray<Integer>;
var
  mIndex: Integer;
begin
  Result := nil;
  if (ALevel < 0) or (ALevel > High(FSource.Levels)) or (FSource.Levels[ALevel].Group = '') then
  begin
    Exit;
  end;
  for mIndex := 0 to High(FSource.Levels) do
  begin
    if (mIndex <> ALevel) and (FSource.Levels[mIndex].Group = FSource.Levels[ALevel].Group) then
    begin
      Result := Result + TArray<Integer>.Create(mIndex);
    end;
  end;
end;

/// <summary>Stelle, an der ein neuer Eintrag in die Liste von ALevel kommt: vor den Verweis auf die Ebene darüber,
/// wenn die Liste mit ihm endet, sonst am Ende (-1).</summary>
function TAtlasPathEditor.InsertAt(ALevel: Integer): Integer;
var
  mEntries: TArray<string>;
begin
  Result := -1;
  mEntries := FSource.Levels[ALevel].Entries;
  if (Length(mEntries) > 0) and TAtlasPathList.IsInherit(mEntries[High(mEntries)], FSource.Option) then
  begin
    Result := High(mEntries);
  end;
end;

function TAtlasPathEditor.Probed(const AFolder: string): TAtlasPathFolderFacts;
var
  mKey: string;
begin
  mKey := TAtlasPathList.KeyOf(AFolder);
  if not FFacts.TryGetValue(mKey, Result) then
  begin
    Result := FProbe(AFolder);
    FFacts.Add(mKey, Result);
  end;
end;

function TAtlasPathEditor.ExpandCurrent(const AText: string; out AResolved: string): Boolean;
begin
  AResolved := '';
  Result := Assigned(FExpand) and FExpand(FSource.Levels[FCurrent], AText, AResolved);
end;

function TAtlasPathEditor.Rows: TAtlasPathRows;
var
  mEntries: TAtlasPathEntries;
  mPeers: TArray<Integer>;
  mIndex, mPeer: Integer;
begin
  Result := nil;
  if (FCurrent < 0) or (FCurrent > High(FSource.Levels)) then
  begin
    Exit;
  end;
  mEntries := TAtlasPathList.Analyse(Entries, FSource.Option, ExpandCurrent, Probed);
  mPeers := PeersOf(FCurrent);
  SetLength(Result, Length(mEntries));
  for mIndex := 0 to High(mEntries) do
  begin
    Result[mIndex].Entry := mEntries[mIndex];
    Result[mIndex].Peers := Length(mPeers);
    for mPeer in mPeers do
    begin
      if TAtlasPathList.Contains(FSource.Levels[mPeer].Entries, mEntries[mIndex].Text) then
      begin
        Inc(Result[mIndex].Having);
      end;
    end;
  end;
end;

function TAtlasPathEditor.Add(const AText: string): Integer;
var
  mText: string;
begin
  mText := Trim(AText);
  if mText = '' then
  begin
    Exit(-1);
  end;
  Result := TAtlasPathList.IndexOf(Entries, mText);
  if Result >= 0 then
  begin
    Exit;
  end;
  SetEntries(FCurrent, TAtlasPathList.Insert(Entries, mText, InsertAt(FCurrent)));
  Result := TAtlasPathList.IndexOf(Entries, mText);
end;

function TAtlasPathEditor.Paste(const AText: string; AAt: Integer): Integer;
var
  mItems: TArray<string>;
  mItem: string;
  mAt: Integer;
begin
  mItems := TAtlasPathList.Split(AText);
  Result := Length(mItems);
  mAt := AAt;
  if (mAt < 0) or (mAt > Length(Entries)) then
  begin
    mAt := InsertAt(FCurrent);
  end;
  for mItem in mItems do
  begin
    SetEntries(FCurrent, TAtlasPathList.Insert(Entries, mItem, mAt));
    if mAt >= 0 then
    begin
      Inc(mAt);
    end;
  end;
end;

function TAtlasPathEditor.Replace(AIndex: Integer; const AText: string): Boolean;
var
  mEntries: TArray<string>;
begin
  mEntries := Copy(Entries, 0, MaxInt);
  Result := (Trim(AText) <> '') and (AIndex >= 0) and (AIndex <= High(mEntries));
  if Result then
  begin
    mEntries[AIndex] := Trim(AText);
    SetEntries(FCurrent, mEntries);
  end;
end;

procedure TAtlasPathEditor.Remove(AIndex: Integer);
begin
  SetEntries(FCurrent, TAtlasPathList.Delete(Entries, AIndex));
end;

function TAtlasPathEditor.Move(AIndex, ADelta: Integer): Integer;
begin
  Result := AIndex;
  if (AIndex < 0) or (AIndex > High(Entries)) then
  begin
    Exit;
  end;
  Result := AIndex + ADelta;
  if Result < 0 then
  begin
    Result := 0;
  end;
  if Result > High(Entries) then
  begin
    Result := High(Entries);
  end;
  SetEntries(FCurrent, TAtlasPathList.Move(Entries, AIndex, Result));
end;

/// <summary>Der Eintrag an Stelle AIndex der offenen Ebene; False ohne ihn.</summary>
function TAtlasPathEditor.OwnEntry(AIndex: Integer; out AText: string): Boolean;
begin
  AText := '';
  Result := (AIndex >= 0) and (AIndex <= High(Entries));
  if Result then
  begin
    AText := Entries[AIndex];
  end;
end;

function TAtlasPathEditor.MakeRelative(AIndex: Integer): Boolean;
var
  mText, mRelative: string;
begin
  Result := (FSource.Folder <> '') and OwnEntry(AIndex, mText) and
    TAtlasPathList.MakeRelative(FSource.Folder, mText, mRelative);
  if Result then
  begin
    Result := Replace(AIndex, mRelative);
  end;
end;

function TAtlasPathEditor.CanShare(AIndex: Integer): Boolean;
var
  mText: string;
begin
  Result := (Length(PeersOf(FCurrent)) > 0) and OwnEntry(AIndex, mText) and
    not TAtlasPathList.IsInherit(mText, FSource.Option);
end;

function TAtlasPathEditor.ShareWithPeers(AIndex: Integer): Integer;
var
  mText: string;
  mPeer: Integer;
begin
  Result := 0;
  if not CanShare(AIndex) then
  begin
    Exit;
  end;
  mText := Entries[AIndex];
  for mPeer in PeersOf(FCurrent) do
  begin
    if not TAtlasPathList.Contains(FSource.Levels[mPeer].Entries, mText) then
    begin
      SetEntries(mPeer, TAtlasPathList.Insert(FSource.Levels[mPeer].Entries, mText, InsertAt(mPeer)));
      Inc(Result);
    end;
  end;
end;

function TAtlasPathEditor.RemoveEverywhere(AIndex: Integer): Integer;
var
  mText: string;
  mLevel: Integer;
  mLevels: TArray<Integer>;
begin
  Result := 0;
  if not OwnEntry(AIndex, mText) or TAtlasPathList.IsInherit(mText, FSource.Option) then
  begin
    Exit;
  end;
  mLevels := TArray<Integer>.Create(FCurrent) + PeersOf(FCurrent);
  for mLevel in mLevels do
  begin
    if TAtlasPathList.Contains(FSource.Levels[mLevel].Entries, mText) then
    begin
      SetEntries(mLevel, TAtlasPathList.DeleteText(FSource.Levels[mLevel].Entries, mText));
      Inc(Result);
    end;
  end;
end;

function TAtlasPathEditor.CopyText(const AIndexes: TArray<Integer>): string;
var
  mItems: TArray<string>;
  mIndex: Integer;
begin
  mItems := nil;
  if Length(AIndexes) = 0 then
  begin
    mItems := Entries;
  end
  else
  begin
    for mIndex in AIndexes do
    begin
      if (mIndex >= 0) and (mIndex <= High(Entries)) then
      begin
        mItems := mItems + TArray<string>.Create(Entries[mIndex]);
      end;
    end;
  end;
  Result := TAtlasPathList.Join(mItems);
end;

function TAtlasPathEditor.ChangedLevels: TArray<Integer>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(FSource.Levels) do
  begin
    if not TAtlasPathList.SameList(FOriginal[mIndex].Entries, FSource.Levels[mIndex].Entries) then
    begin
      Result := Result + TArray<Integer>.Create(mIndex);
    end;
  end;
end;

function TAtlasPathEditor.Summary: TAtlasPathSummary;
var
  mLevel: Integer;
  mChange: TAtlasPathChange;
begin
  Result := Default(TAtlasPathSummary);
  for mLevel in ChangedLevels do
  begin
    mChange := TAtlasPathList.Compare(FOriginal[mLevel].Entries, FSource.Levels[mLevel].Entries);
    Inc(Result.Added, mChange.Added);
    Inc(Result.Removed, mChange.Removed);
    Inc(Result.Levels);
    Result.Reordered := Result.Reordered or mChange.Reordered;
  end;
end;

end.
