/// <summary>Lesezeichengruppen in der Liste eines Projekts ohne VCL und OTA: anlegen, abhaken, aufräumen,
/// löschen.</summary>
/// <remarks>
/// Lesezeichengruppen (#2557) in der Liste eines Projekts, ohne VCL und Open Tools API: Gruppe aus Fundstellen
/// anlegen (ein Lesezeichen ohne Namen je Stelle, verankert wie jedes Lesezeichen), abhaken, abgehakte entfernen,
/// Gruppe löschen und Stellen automatisch abhaken, an denen der gesuchte Text nicht mehr steht. Die Entscheidungen über
/// den Ansichten (Fortschritt, nächstes offenes) stehen in Atlas.IDE.Bookmarks.Marks.Internals.GroupPlan. Nicht
/// threadsicher.
/// </remarks>
unit Atlas.IDE.Bookmarks.Marks.Internals.Groups;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.BookmarkGroups,
  Atlas.IDE.Bookmarks.Marks.Internals.Store;

type
  TAtlasBookmarkGroups = class
  public
    /// <summary>Gruppe AName mit einem Lesezeichen je Stelle in APlaces anlegen (Reihenfolge der Stellen, jede
    /// Datei wird einmal gelesen über ATextOf); doppelte Stellen zählen einmal. Liefert die Kennung der Gruppe;
    /// '' ohne Stellen.</summary>
    class function Add(var AList: TAtlasBookmarkList; const AName, ASearch: string;
      const APlaces: TArray<TAtlasBookmarkGroupPlace>; const ATextOf: TFunc<string, string>;
      ANowUtc: TDateTime): string; static;
    /// <summary>Haken setzen bzw. entfernen; False ohne Änderung (kein Lesezeichen einer Gruppe).</summary>
    class function SetDone(var AList: TAtlasBookmarkList; const AId: string; ADone: Boolean): Boolean; static;
    /// <summary>Abgehakte Lesezeichen der Gruppe entfernen; eine leere Gruppe verschwindet. Liefert die Zahl.
    /// </summary>
    class function RemoveDone(var AList: TAtlasBookmarkList; const AGroup: string): Integer; static;
    /// <summary>Gruppe mit allen ihren Lesezeichen löschen; False ohne diese Gruppe.</summary>
    class function DeleteGroup(var AList: TAtlasBookmarkList; const AGroup: string): Boolean; static;
    /// <summary>Offene, gefundene Lesezeichen von Gruppen mit Suchtext in AFileName abhaken, wenn ihre Zeile in AText
    /// den Suchtext nicht mehr enthält. True bei Änderung.</summary>
    class function AutoDone(var AList: TAtlasBookmarkList; const AFileName, AText: string): Boolean; static;
    /// <summary>Gruppen ohne Lesezeichen entfernen; True bei Änderung.</summary>
    class function Prune(var AList: TAtlasBookmarkList): Boolean; static;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.IDE.Bookmarks.Marks.Internals.Ids,
  Atlas.IDE.Bookmarks.Marks.Internals.GroupPlan;

/// <summary>Zeilen von APlaces in AFileName, ohne doppelte, in der Reihenfolge der Stellen.</summary>
function LinesOf(const APlaces: TArray<TAtlasBookmarkGroupPlace>; const AFileName: string): TArray<Integer>;
var
  mPlace: TAtlasBookmarkGroupPlace;
  mLine: Integer;
  mKnown: Boolean;
begin
  Result := nil;
  for mPlace in APlaces do
  begin
    if (mPlace.Line < 0) or not TPathKeys.Same(mPlace.FileName, AFileName) then
    begin
      Continue;
    end;
    mKnown := False;
    for mLine in Result do
    begin
      if mLine = mPlace.Line then
      begin
        mKnown := True;
        Break;
      end;
    end;
    if not mKnown then
    begin
      Result := Result + [mPlace.Line];
    end;
  end;
end;

/// <summary>Dateien der Stellen, jede einmal, in der Reihenfolge der ersten Stelle.</summary>
function FilesOf(const APlaces: TArray<TAtlasBookmarkGroupPlace>): TArray<string>;
var
  mPlace: TAtlasBookmarkGroupPlace;
  mName: string;
  mKnown: Boolean;
begin
  Result := nil;
  for mPlace in APlaces do
  begin
    mKnown := False;
    for mName in Result do
    begin
      if TPathKeys.Same(mName, mPlace.FileName) then
      begin
        mKnown := True;
        Break;
      end;
    end;
    if not mKnown and (mPlace.FileName <> '') then
    begin
      Result := Result + [mPlace.FileName];
    end;
  end;
end;

{ TAtlasBookmarkGroups }

class function TAtlasBookmarkGroups.Add(var AList: TAtlasBookmarkList; const AName, ASearch: string;
  const APlaces: TArray<TAtlasBookmarkGroupPlace>; const ATextOf: TFunc<string, string>;
  ANowUtc: TDateTime): string;
var
  mGroup: TAtlasBookmarkGroup;
  mFileName, mText: string;
  mCount: Integer;
begin
  Result := '';
  mGroup := Default(TAtlasBookmarkGroup);
  mGroup.Id := TAtlasMarkIds.NewId;
  mGroup.Name := Trim(AName);
  mGroup.Search := ASearch;
  mCount := 0;
  for mFileName in FilesOf(APlaces) do
  begin
    mText := '';
    if Assigned(ATextOf) then
    begin
      mText := ATextOf(mFileName);
    end;
    Inc(mCount, AList.AddGrouped(mFileName, mText, LinesOf(APlaces, mFileName), mGroup.Id, ANowUtc));
  end;
  if mCount = 0 then
  begin
    Exit;
  end;
  if mGroup.Name = '' then
  begin
    mGroup.Name := ASearch;
  end;
  AList.Groups := AList.Groups + [mGroup];
  Result := mGroup.Id;
end;

class function TAtlasBookmarkGroups.SetDone(var AList: TAtlasBookmarkList; const AId: string;
  ADone: Boolean): Boolean;
var
  mIndex: Integer;
begin
  mIndex := AList.IndexOf(AId);
  Result := (mIndex >= 0) and (AList.Bookmarks[mIndex].Group <> '') and (AList.Bookmarks[mIndex].Done <> ADone);
  if Result then
  begin
    AList.Bookmarks[mIndex].Done := ADone;
  end;
end;

class function TAtlasBookmarkGroups.RemoveDone(var AList: TAtlasBookmarkList; const AGroup: string): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := High(AList.Bookmarks) downto 0 do
  begin
    if SameText(AList.Bookmarks[mIndex].Group, AGroup) and AList.Bookmarks[mIndex].Done then
    begin
      System.Delete(AList.Bookmarks, mIndex, 1);
      Inc(Result);
    end;
  end;
  if Result > 0 then
  begin
    Prune(AList);
  end;
end;

class function TAtlasBookmarkGroups.DeleteGroup(var AList: TAtlasBookmarkList; const AGroup: string): Boolean;
var
  mIndex: Integer;
begin
  mIndex := AList.IndexOfGroup(AGroup);
  Result := mIndex >= 0;
  if not Result then
  begin
    Exit;
  end;
  System.Delete(AList.Groups, mIndex, 1);
  for mIndex := High(AList.Bookmarks) downto 0 do
  begin
    if SameText(AList.Bookmarks[mIndex].Group, AGroup) then
    begin
      System.Delete(AList.Bookmarks, mIndex, 1);
    end;
  end;
end;

class function TAtlasBookmarkGroups.AutoDone(var AList: TAtlasBookmarkList; const AFileName, AText: string): Boolean;
var
  mLines: TArray<string>;
  mIndex, mGroup: Integer;
  mMark: TAtlasBookmark;
begin
  Result := False;
  mLines := nil;
  for mIndex := 0 to High(AList.Bookmarks) do
  begin
    mMark := AList.Bookmarks[mIndex];
    if (mMark.Group = '') or mMark.Done or mMark.Lost or not TPathKeys.Same(mMark.FileName, AFileName) then
    begin
      Continue;
    end;
    mGroup := AList.IndexOfGroup(mMark.Group);
    if (mGroup < 0) or (AList.Groups[mGroup].Search = '') then
    begin
      Continue;
    end;
    // Zeilen erst teilen, wenn die Datei eine solche Stelle hat.
    if mLines = nil then
    begin
      mLines := AText.Replace(#13#10, #10).Replace(#13, #10).Split([#10]);
    end;
    if (mMark.Line <= High(mLines)) and
      not TAtlasBookmarkGroupPlan.StillMatches(mLines[mMark.Line], AList.Groups[mGroup].Search) then
    begin
      AList.Bookmarks[mIndex].Done := True;
      Result := True;
    end;
  end;
end;

class function TAtlasBookmarkGroups.Prune(var AList: TAtlasBookmarkList): Boolean;
var
  mIndex: Integer;
  mMark: TAtlasBookmark;
  mUsed: Boolean;
begin
  Result := False;
  for mIndex := High(AList.Groups) downto 0 do
  begin
    mUsed := False;
    for mMark in AList.Bookmarks do
    begin
      if SameText(mMark.Group, AList.Groups[mIndex].Id) then
      begin
        mUsed := True;
        Break;
      end;
    end;
    if not mUsed then
    begin
      System.Delete(AList.Groups, mIndex, 1);
      Result := True;
    end;
  end;
end;

end.
