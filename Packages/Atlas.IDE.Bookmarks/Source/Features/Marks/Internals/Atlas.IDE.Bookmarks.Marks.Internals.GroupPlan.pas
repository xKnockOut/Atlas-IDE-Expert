/// <summary>Entscheidungen zu den Lesezeichengruppen ohne Ablage, VCL und OTA: Fortschritt, nächstes offenes,
/// Reihenfolge.</summary>
/// <remarks>
/// Entscheidungen zu den Lesezeichengruppen (#2557) über den Ansichten des Vertrags, ohne Ablage, VCL und Open Tools
/// API: Fortschritt einer Gruppe („3 von 12 erledigt“), nächstes offenes Lesezeichen reihum, ob der Suchtext an einer
/// Stelle noch steht (automatisches Abhaken), Reihenfolge der Gruppen im Fenster und die Grenze, ab der Atlas vor dem
/// Anlegen nachfragt. Die Änderungen an der Liste stehen in Atlas.IDE.Bookmarks.Marks.Internals.Groups.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Internals.GroupPlan;

interface

uses
  Atlas.IDE.Bookmarks.Marks.Contract;

type
  TAtlasBookmarkGroupPlan = class
  public const
    /// <summary>Ab so vielen Stellen fragt Atlas vor dem Anlegen einer Gruppe nach.</summary>
    cAskAbove = 500;
  public
    /// <summary>Zahl der Lesezeichen der Gruppe AGroup in AViews; ADone: davon abgehakt.</summary>
    class function Progress(const AViews: TArray<TAtlasBookmarkView>; const AGroup: string;
      out ADone: Integer): Integer; static;
    /// <summary>Index des nächsten offenen Lesezeichens der Gruppe nach AFromId (reihum, in der Reihenfolge der
    /// Liste); AFromId außerhalb der Gruppe oder leer: das erste offene. Gefundene Stellen gehen nicht gefundenen
    /// vor. -1, wenn keines offen ist.</summary>
    class function NextOpen(const AViews: TArray<TAtlasBookmarkView>; const AGroup, AFromId: string): Integer;
      static;
    /// <summary>Steht ASearch (ohne Groß- und Kleinschreibung) noch in ALineText? Leerer Suchtext: immer.</summary>
    class function StillMatches(const ALineText, ASearch: string): Boolean; static;
    /// <summary>Kennungen der Gruppen in der Reihenfolge ihres ersten Lesezeichens, jede einmal.</summary>
    class function GroupIds(const AViews: TArray<TAtlasBookmarkView>): TArray<string>; static;
    /// <summary>Vor dem Anlegen von ACount Lesezeichen nachfragen?</summary>
    class function AskFirst(ACount: Integer): Boolean; static;
    /// <summary>Gruppe, mit der „Nächstes offenes“ arbeitet: AActive, solange sie in AViews noch offene hat, sonst
    /// die erste Gruppe mit offenen Lesezeichen; '' ohne.</summary>
    class function ActiveGroup(const AViews: TArray<TAtlasBookmarkView>; const AActive: string): string; static;
  end;

implementation

uses
  System.SysUtils;

function InGroup(const AView: TAtlasBookmarkView; const AGroup: string): Boolean;
begin
  Result := (AGroup <> '') and SameText(AView.Group, AGroup);
end;

{ TAtlasBookmarkGroupPlan }

class function TAtlasBookmarkGroupPlan.Progress(const AViews: TArray<TAtlasBookmarkView>; const AGroup: string;
  out ADone: Integer): Integer;
var
  mView: TAtlasBookmarkView;
begin
  Result := 0;
  ADone := 0;
  for mView in AViews do
  begin
    if InGroup(mView, AGroup) then
    begin
      Inc(Result);
      if mView.Done then
      begin
        Inc(ADone);
      end;
    end;
  end;
end;

/// <summary>Erster Index ab AStart (reihum) eines offenen Lesezeichens der Gruppe; ALost: auch nicht gefundene.
/// </summary>
function FirstOpenFrom(const AViews: TArray<TAtlasBookmarkView>; const AGroup: string; AStart: Integer;
  ALost: Boolean): Integer;
var
  mStep, mIndex: Integer;
begin
  Result := -1;
  for mStep := 0 to High(AViews) do
  begin
    mIndex := (AStart + mStep) mod Length(AViews);
    if InGroup(AViews[mIndex], AGroup) and not AViews[mIndex].Done and (ALost or not AViews[mIndex].Lost) then
    begin
      Exit(mIndex);
    end;
  end;
end;

class function TAtlasBookmarkGroupPlan.NextOpen(const AViews: TArray<TAtlasBookmarkView>;
  const AGroup, AFromId: string): Integer;
var
  mIndex, mStart: Integer;
begin
  Result := -1;
  if Length(AViews) = 0 then
  begin
    Exit;
  end;
  mStart := 0;
  for mIndex := 0 to High(AViews) do
  begin
    if (AFromId <> '') and SameText(AViews[mIndex].Id, AFromId) and InGroup(AViews[mIndex], AGroup) then
    begin
      mStart := mIndex + 1;
      Break;
    end;
  end;
  Result := FirstOpenFrom(AViews, AGroup, mStart, False);
  if Result < 0 then
  begin
    Result := FirstOpenFrom(AViews, AGroup, mStart, True);
  end;
end;

class function TAtlasBookmarkGroupPlan.StillMatches(const ALineText, ASearch: string): Boolean;
begin
  Result := (ASearch = '') or (Pos(LowerCase(ASearch), LowerCase(ALineText)) > 0);
end;

class function TAtlasBookmarkGroupPlan.GroupIds(const AViews: TArray<TAtlasBookmarkView>): TArray<string>;
var
  mView: TAtlasBookmarkView;
  mKnown: string;
  mFound: Boolean;
begin
  Result := nil;
  for mView in AViews do
  begin
    if mView.Group = '' then
    begin
      Continue;
    end;
    mFound := False;
    for mKnown in Result do
    begin
      if SameText(mKnown, mView.Group) then
      begin
        mFound := True;
        Break;
      end;
    end;
    if not mFound then
    begin
      Result := Result + [mView.Group];
    end;
  end;
end;

class function TAtlasBookmarkGroupPlan.AskFirst(ACount: Integer): Boolean;
begin
  Result := ACount > cAskAbove;
end;

class function TAtlasBookmarkGroupPlan.ActiveGroup(const AViews: TArray<TAtlasBookmarkView>;
  const AActive: string): string;
var
  mGroup: string;
begin
  Result := '';
  if (AActive <> '') and (NextOpen(AViews, AActive, '') >= 0) then
  begin
    Exit(AActive);
  end;
  for mGroup in GroupIds(AViews) do
  begin
    if NextOpen(AViews, mGroup, '') >= 0 then
    begin
      Exit(mGroup);
    end;
  end;
end;

end.
