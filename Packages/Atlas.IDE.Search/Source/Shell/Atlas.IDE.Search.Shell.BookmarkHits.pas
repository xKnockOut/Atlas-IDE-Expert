/// <summary>Befehl, der die Treffer der letzten Suche über Dateien als Lesezeichengruppe ablegt.</summary>
/// <remarks>
/// Befehl „Atlas-Suche: Treffer als Lesezeichengruppe“ (#2557): reicht die Treffer der letzten Suche über Dateien
/// (Atlas.IDE.Search.Find.Hosting.Session) als Stellen (Atlas.IDE.Search.Find.Providers.BookmarkPlaces) an den Vertrag
/// IAtlasBookmarkGroups (Atlas.IDE.Base.Foundation.BookmarkGroups), den das Modul Lesezeichen über die Registry von
/// Base
/// bereitstellt. Die Suche kennt das Modul nicht; ohne es ist der Befehl unsichtbar. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Search.Shell.BookmarkHits;

interface

type
  TAtlasSearchBookmarkHits = class
  public
    /// <summary>Treffer über Dateien da und das Modul Lesezeichen kann Gruppen anlegen?</summary>
    class function Visible: Boolean; static;
    /// <summary>Gruppe aus den Treffern anlegen (Name erfragt das Modul Lesezeichen, Vorschlag der Suchtext).
    /// </summary>
    class procedure Run; static;
  end;

implementation

uses
  Atlas.IDE.Base.Foundation.BookmarkGroups,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Search.Find.Contract,
  Atlas.IDE.Search.Find.Hosting.Session,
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
function FileResults: TArray<TAtlasFileHits>;
begin
  Result := nil;
  if TAtlasIdeSearchSession.FilesCurrent then
  begin
    Result := TAtlasIdeSearchSession.Files.List.Results;
  end;
end;

{ TAtlasSearchBookmarkHits }

class function TAtlasSearchBookmarkHits.Visible: Boolean;
var
  mGroups: IAtlasBookmarkGroups;
begin
  Result := (Length(FileResults) > 0) and BookmarkGroups(mGroups);
end;

class procedure TAtlasSearchBookmarkHits.Run;
var
  mGroups: IAtlasBookmarkGroups;
  mSource: IAtlasSearchBookmarkPlaces;
  mPlaces: TArray<TAtlasBookmarkGroupPlace>;
begin
  mSource := TAtlasSearchBookmarkPlaces.Create;
  mPlaces := mSource.Places(FileResults);
  if (Length(mPlaces) = 0) or not BookmarkGroups(mGroups) then
  begin
    Exit;
  end;
  mGroups.AddGroup(TAtlasIdeSearchSession.Last.Text,
    mSource.SearchText(TAtlasIdeSearchSession.Last), mPlaces);
end;

end.
