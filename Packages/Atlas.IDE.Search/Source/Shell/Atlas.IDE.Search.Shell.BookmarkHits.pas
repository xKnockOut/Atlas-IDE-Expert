/// <summary>Befehl, der die Treffer der letzten Suche über Dateien als Lesezeichengruppe ablegt.</summary>
/// <remarks>
/// Befehl „Atlas-Suche: Treffer als Lesezeichengruppe“ (#2557): reicht die Treffer der letzten Suche über Dateien
/// (Atlas.IDE.Search.Find.Hosting.Session) als Stellen (Atlas.IDE.Search.Find.Providers.BookmarkPlaces) an den Vertrag
/// IAtlasBookmarkGroups (Atlas.IDE.Base.Foundation.BookmarkGroups), den das Modul Lesezeichen über die Registry von
/// Base
/// bereitstellt. Die Suche kennt das Modul nicht; ohne es ist der Befehl unsichtbar. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Search.Shell.BookmarkHits;

interface

uses
  Atlas.IDE.Search.Find.Hosting.Commands;

type
  /// <summary>Treffer der letzten Suche über Dateien als Lesezeichengruppe.</summary>
  TAtlasSearchBookmarkHits = class
  public
    /// <summary>Treffer von ASearch über Dateien da und das Modul Lesezeichen kann Gruppen anlegen?</summary>
    class function Visible(ASearch: TAtlasIdeSearch): Boolean; static;
    /// <summary>Gruppe aus den Treffern von ASearch anlegen (Name erfragt das Modul Lesezeichen, Vorschlag der
    /// Suchtext); nichts ohne laufende Suche (nil).</summary>
    class procedure Run(ASearch: TAtlasIdeSearch); static;
  end;

implementation

uses
  Atlas.IDE.Base.Foundation.BookmarkGroups,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Search.Find.Contract,
  Atlas.IDE.Search.Find.Contract.BookmarkPlaces,
  Atlas.IDE.Search.Find.Providers.BookmarkPlaces;

/// <summary>Lesezeichengruppen des anderen Moduls; False ohne Modul oder wenn es gerade keine anlegen kann.
/// </summary>
function BookmarkGroups(out AGroups: IAtlasBookmarkGroups): Boolean;
begin
  Result := TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasBookmarkGroups, AGroups) and
    AGroups.Available;
end;

/// <summary>Treffer der letzten Suche über Dateien, solange sie zur Suche passen; nil ohne.</summary>
function FileResults(ASearch: TAtlasIdeSearch): TArray<TAtlasFileHits>;
begin
  Result := nil;
  if (ASearch <> nil) and ASearch.Session.FilesCurrent then
  begin
    Result := ASearch.Session.Files.List.Results;
  end;
end;

{ TAtlasSearchBookmarkHits }

class function TAtlasSearchBookmarkHits.Visible(ASearch: TAtlasIdeSearch): Boolean;
var
  mGroups: IAtlasBookmarkGroups;
begin
  Result := (Length(FileResults(ASearch)) > 0) and BookmarkGroups(mGroups);
end;

class procedure TAtlasSearchBookmarkHits.Run(ASearch: TAtlasIdeSearch);
var
  mGroups: IAtlasBookmarkGroups;
  mSource: IAtlasSearchBookmarkPlaces;
  mPlaces: TArray<TAtlasBookmarkGroupPlace>;
begin
  mSource := TAtlasSearchBookmarkPlaces.Create;
  mPlaces := mSource.Places(FileResults(ASearch));
  if (Length(mPlaces) = 0) or not BookmarkGroups(mGroups) then
  begin
    Exit;
  end;
  mGroups.AddGroup(ASearch.Session.Last.Text, mSource.SearchText(ASearch.Session.Last), mPlaces);
end;

end.
