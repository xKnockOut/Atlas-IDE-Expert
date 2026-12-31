/// <summary>Listen der Lesezeichen (#622): je Projekt eine im Speicher und in der Ablage.</summary>
/// <remarks>
/// Hält je Projekt eine TAtlasBookmarkList, liest und schreibt sie über TAtlasBookmarks (lokal oder mit
/// bookmarks.shared für das Team), findet die Lesezeichen im aktuellen Text wieder und merkt sich zu jeder Datei ihr
/// Projekt. Befehle, Rinne und Seitenfenster stehen in Atlas.IDE.Bookmarks.Marks.Internals.Service, QuickService und
/// GroupService. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Internals.Lists;

interface

uses
  System.Generics.Collections,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Internals.Store;

type
  /// <summary>Listen je Projekt für die Dienste der Lesezeichen.</summary>
  IAtlasBookmarkLists = interface
    ['{8B4643BA-3810-4E84-8CBB-4EA430F88DF5}']
    /// <summary>Beginnt mit den Diensten ABase; vorhandene Listen bleiben.</summary>
    procedure Open(const ABase: TAtlasMarksBase);
    /// <summary>Leert den Speicher und lässt die Dienste los.</summary>
    procedure Close;
    /// <summary>Zwischen Open und Close?</summary>
    function IsOpen: Boolean;
    /// <summary>Wechselt nach einer Änderung von bookmarks.shared die Ablage; True, wenn sie gewechselt hat.</summary>
    function SwitchStorage: Boolean;
    /// <summary>Liste von AProject aus dem Speicher, sonst von der Platte geladen und gemerkt.</summary>
    function List(const AProject: string): TAtlasBookmarkList;
    /// <summary>Liste im Speicher zur Datei AFileName (ohne IDE-Aufrufe; erst nach Track bekannt).</summary>
    function LoadedList(const AFileName: string; out AList: TAtlasBookmarkList): Boolean;
    /// <summary>Liste im Speicher ersetzen, ohne zu speichern.</summary>
    procedure Put(const AList: TAtlasBookmarkList);
    /// <summary>Liste speichern; False mit Meldung.</summary>
    function Store(const AList: TAtlasBookmarkList): Boolean;
    /// <summary>Lesezeichen einer Datei wiederfinden; True bei Änderung.</summary>
    function RelocateFile(var AList: TAtlasBookmarkList; const AFileName: string): Boolean;
    /// <summary>Lesezeichen aller Dateien von AList wiederfinden; True bei Änderung.</summary>
    function RelocateAll(var AList: TAtlasBookmarkList): Boolean;
    /// <summary>Text der Datei: offener Puffer, sonst Platte; '' ohne Datei.</summary>
    function TextOf(const AFileName: string): string;
    /// <summary>Projekt zur Datei AFileName (sonst das aktive Projekt) und merkt es sich für die Datei.</summary>
    function ResolveProject(const AFileName: string): string;
    /// <summary>IDE-Lesezeichen von AFileName in dieser Sitzung noch nicht übernommen: jetzt als übernommen
    /// merken und True.</summary>
    function TakeImport(const AFileName: string): Boolean;
    /// <summary>Ablage, aus der die Listen im Speicher stammen (bookmarks.shared).</summary>
    function Shared: Boolean;
  end;

  /// <summary>Hält die Listen zwischen Open und Close.</summary>
  TAtlasIdeBookmarkLists = class(TInterfacedObject, IAtlasBookmarkLists)
  private
    /// <summary>Listen nach Projekt; nil, solange die Lesezeichen nicht laufen.</summary>
    FLists: TDictionary<string, TAtlasBookmarkList>;
    /// <summary>Datei (klein) → Projekt; gefüllt von Track und den Befehlen.</summary>
    FProjectOf: TDictionary<string, string>;
    /// <summary>Dateien (klein), deren IDE-Lesezeichen in dieser Sitzung geprüft wurden.</summary>
    FImported: TDictionary<string, Boolean>;
    /// <summary>Dienste von Base: Projekt und Text einer Datei, Meldungen.</summary>
    FBase: TAtlasMarksBase;
    /// <summary>Ablage der Listen im Speicher.</summary>
    FShared: Boolean;
    /// <summary>Ablage umgeschaltet (bookmarks.shared): Listen im Speicher verwerfen.</summary>
    procedure CheckStorage;
  public
    /// <summary>Gibt den Speicher frei.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Open(const ABase: TAtlasMarksBase);
    /// <inheritdoc/>
    procedure Close;
    /// <inheritdoc/>
    function IsOpen: Boolean;
    /// <inheritdoc/>
    function SwitchStorage: Boolean;
    /// <inheritdoc/>
    function List(const AProject: string): TAtlasBookmarkList;
    /// <inheritdoc/>
    function LoadedList(const AFileName: string; out AList: TAtlasBookmarkList): Boolean;
    /// <inheritdoc/>
    procedure Put(const AList: TAtlasBookmarkList);
    /// <inheritdoc/>
    function Store(const AList: TAtlasBookmarkList): Boolean;
    /// <inheritdoc/>
    function RelocateFile(var AList: TAtlasBookmarkList; const AFileName: string): Boolean;
    /// <inheritdoc/>
    function RelocateAll(var AList: TAtlasBookmarkList): Boolean;
    /// <inheritdoc/>
    function TextOf(const AFileName: string): string;
    /// <inheritdoc/>
    function ResolveProject(const AFileName: string): string;
    /// <inheritdoc/>
    function TakeImport(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function Shared: Boolean;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Bookmarks.Marks.Internals.Plan,
  Atlas.IDE.Bookmarks.Marks.Internals.Settings,
  Atlas.IDE.Bookmarks.Marks.Internals.Texts,
  Atlas.Plugin.Calls.Optional;

function Key(const APath: string): string;
begin
  Result := TAtlasBookmarksPlan.Key(APath);
end;

{ TAtlasIdeBookmarkLists }

destructor TAtlasIdeBookmarkLists.Destroy;
begin
  Close;
  inherited Destroy;
end;

procedure TAtlasIdeBookmarkLists.Open(const ABase: TAtlasMarksBase);
begin
  FBase := ABase;
  if FImported = nil then
  begin
    FImported := TDictionary<string, Boolean>.Create;
  end;
  if FLists = nil then
  begin
    FLists := TDictionary<string, TAtlasBookmarkList>.Create;
    FShared := TAtlasMarksSettings.Current.BookmarksShared;
  end;
  if FProjectOf = nil then
  begin
    FProjectOf := TDictionary<string, string>.Create;
  end;
end;

procedure TAtlasIdeBookmarkLists.Close;
begin
  FBase := Default(TAtlasMarksBase);
  FreeAndNil(FLists);
  FreeAndNil(FProjectOf);
  FreeAndNil(FImported);
end;

function TAtlasIdeBookmarkLists.IsOpen: Boolean;
begin
  Result := FLists <> nil;
end;

function TAtlasIdeBookmarkLists.Shared: Boolean;
begin
  Result := FShared;
end;

function TAtlasIdeBookmarkLists.SwitchStorage: Boolean;
begin
  Result := IsOpen and (FShared <> TAtlasMarksSettings.Current.BookmarksShared);
  if Result then
  begin
    CheckStorage;
    FProjectOf.Clear;
  end;
end;

procedure TAtlasIdeBookmarkLists.CheckStorage;
begin
  // Ablage umgeschaltet: Listen aus der jeweils gültigen Datei neu lesen.
  if (FLists <> nil) and
    (FShared <> TAtlasMarksSettings.Current.BookmarksShared) then
  begin
    FLists.Clear;
    FShared := TAtlasMarksSettings.Current.BookmarksShared;
  end;
end;

function TAtlasIdeBookmarkLists.List(const AProject: string): TAtlasBookmarkList;
begin
  CheckStorage;
  if (FLists <> nil) and FLists.TryGetValue(Key(AProject), Result) then
  begin
    Exit;
  end;
  // Ohne Datei oder bei ungültigem Inhalt: leere Liste zu diesem Projekt.
  TAtlasBookmarks.Load(AProject, FShared, Result);
  if FLists <> nil then
  begin
    FLists.AddOrSetValue(Key(AProject), Result);
  end;
end;

function TAtlasIdeBookmarkLists.LoadedList(const AFileName: string; out AList: TAtlasBookmarkList): Boolean;
var
  mProject: string;
begin
  Result := (FProjectOf <> nil) and FProjectOf.TryGetValue(Key(AFileName), mProject) and
    FLists.TryGetValue(Key(mProject), AList);
end;

procedure TAtlasIdeBookmarkLists.Put(const AList: TAtlasBookmarkList);
begin
  if FLists <> nil then
  begin
    FLists.AddOrSetValue(Key(AList.Project), AList);
  end;
end;

function TAtlasIdeBookmarkLists.Store(const AList: TAtlasBookmarkList): Boolean;
begin
  Put(AList);
  Result := TAtlasBookmarks.Save(AList, FShared);
  if not Result then
  begin
    TAtlasCalls.Send(FBase.Message, TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksSaveFailed));
  end;
end;

function TAtlasIdeBookmarkLists.RelocateFile(var AList: TAtlasBookmarkList; const AFileName: string): Boolean;
var
  mText: string;
begin
  mText := FBase.TextOf(AFileName);
  // Leer heißt: Datei fehlt (oder ist leer); ihre Lesezeichen sind dann nicht zu finden.
  if mText = '' then
  begin
    Result := AList.LoseFile(AFileName);
  end
  else
  begin
    Result := AList.Relocate(AFileName, mText);
  end;
  if FProjectOf <> nil then
  begin
    FProjectOf.AddOrSetValue(Key(AFileName), AList.Project);
  end;
end;

function TAtlasIdeBookmarkLists.RelocateAll(var AList: TAtlasBookmarkList): Boolean;
var
  mFileName: string;
begin
  Result := False;
  for mFileName in AList.Files do
  begin
    Result := RelocateFile(AList, mFileName) or Result;
  end;
end;

function TAtlasIdeBookmarkLists.TextOf(const AFileName: string): string;
begin
  Result := FBase.TextOf(AFileName);
end;

function TAtlasIdeBookmarkLists.ResolveProject(const AFileName: string): string;
begin
  Result := '';
  if Assigned(FBase.ProjectOf) then
  begin
    Result := FBase.ProjectOf(AFileName);
  end;
  if (Result <> '') and (FProjectOf <> nil) then
  begin
    FProjectOf.AddOrSetValue(Key(AFileName), Result);
  end;
end;

function TAtlasIdeBookmarkLists.TakeImport(const AFileName: string): Boolean;
begin
  Result := (FImported <> nil) and not FImported.ContainsKey(Key(AFileName));
  if Result then
  begin
    FImported.Add(Key(AFileName), True);
  end;
end;

end.
