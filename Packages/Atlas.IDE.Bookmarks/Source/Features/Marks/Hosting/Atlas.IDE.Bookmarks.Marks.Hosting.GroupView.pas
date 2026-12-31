/// <summary>Gruppen im Fenster „Lesezeichen“, reine VCL: Gruppen der Listenansicht mit Fortschritt und Haken.</summary>
/// <remarks>
/// Gruppen im Fenster „Lesezeichen“ (#2557), reine VCL: Gruppen der Listenansicht (TListView.Groups) aus den
/// Ansichten der gezeigten Lesezeichen, Kopf „Name · 3 von 12 erledigt“, die Lesezeichen ohne Gruppe unter
/// „Lesezeichen“ ganz oben; ohne Gruppe ist die Gruppenansicht aus. Dazu der Haken in der Spalte „Nr.“ und der Treffer
/// eines Mausklicks auf eine Spalte.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Hosting.GroupView;

interface

uses
  System.SysUtils,
  Vcl.ComCtrls,
  Atlas.IDE.Bookmarks.Marks.Contract;

type
  /// <summary>Rückrufe der Gruppen an die IDE-Schicht: Haken (Kennung, neuer Zustand), nächstes offenes,
  /// abgehakte entfernen und Gruppe löschen (je Kennung der Gruppe).</summary>
  TAtlasBookmarkGroupHandlers = record
    OnDone: TProc<string, Boolean>;
    OnNextOpen: TProc<string>;
    OnRemoveDone: TProc<string>;
    OnDeleteGroup: TProc<string>;
  end;

  TAtlasBookmarkGroupView = class
  public const
    cDone = '☑';
    cOpen = '☐';
  public
    /// <summary>Gruppen von AList zu AShown (Index der Zeile = Index in AShown); AUngrouped: Kopf der Lesezeichen
    /// ohne Gruppe, AHeader: Format für Name, abgehakt, gesamt.</summary>
    class procedure Apply(AList: TListView; const AShown: TArray<TAtlasBookmarkView>;
      const AUngrouped, AHeader: string); static;
    /// <summary>Gruppen-Kennungen in der Reihenfolge der ersten Zeile; '' für Lesezeichen ohne Gruppe zuerst, falls
    /// es welche gibt. Leer, wenn keine Gruppe vorkommt.</summary>
    class function Sections(const AShown: TArray<TAtlasBookmarkView>): TArray<string>; static;
    /// <summary>Ist das Lesezeichen AId in AShown abgehakt?</summary>
    class function DoneOf(const AShown: TArray<TAtlasBookmarkView>; const AId: string): Boolean; static;
    /// <summary>Haken für die Spalte „Nr.“.</summary>
    class function CheckText(ADone: Boolean): string; static;
    /// <summary>Trifft der Punkt AX, AY in AList die Spalte AColumn (Index der Anlage) einer Zeile?</summary>
    class function HitsColumn(AList: TListView; AX, AY, AColumn: Integer): Boolean; static;
  end;

implementation

uses
  System.Types,
  Winapi.Windows,
  Winapi.CommCtrl;

{ TAtlasBookmarkGroupView }

class function TAtlasBookmarkGroupView.Sections(const AShown: TArray<TAtlasBookmarkView>): TArray<string>;
var
  mView: TAtlasBookmarkView;
  mKnown: string;
  mFound, mUngrouped, mGrouped: Boolean;
begin
  Result := nil;
  mUngrouped := False;
  mGrouped := False;
  for mView in AShown do
  begin
    if mView.Group = '' then
    begin
      mUngrouped := True;
      Continue;
    end;
    mGrouped := True;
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
  if not mGrouped then
  begin
    Exit(nil);
  end;
  if mUngrouped then
  begin
    Insert('', Result, 0);
  end;
end;

/// <summary>Kopf der Gruppe AGroup aus der ersten Ansicht in AShown.</summary>
function HeaderOf(const AShown: TArray<TAtlasBookmarkView>; const AGroup, AUngrouped, AHeader: string): string;
var
  mView: TAtlasBookmarkView;
begin
  Result := AUngrouped;
  if AGroup = '' then
  begin
    Exit;
  end;
  for mView in AShown do
  begin
    if SameText(mView.Group, AGroup) then
    begin
      Exit(Format(AHeader, [mView.GroupName, mView.GroupDone, mView.GroupTotal]));
    end;
  end;
end;

function SectionIndex(const ASections: TArray<string>; const AGroup: string): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := 0 to High(ASections) do
  begin
    if SameText(ASections[mIndex], AGroup) then
    begin
      Exit(mIndex);
    end;
  end;
end;

class procedure TAtlasBookmarkGroupView.Apply(AList: TListView; const AShown: TArray<TAtlasBookmarkView>;
  const AUngrouped, AHeader: string);
var
  mSections: TArray<string>;
  mIndex: Integer;
  mGroup: TListGroup;
begin
  mSections := Sections(AShown);
  AList.Groups.Clear;
  AList.GroupView := Length(mSections) > 0;
  if not AList.GroupView then
  begin
    Exit;
  end;
  for mIndex := 0 to High(mSections) do
  begin
    mGroup := AList.Groups.Add;
    mGroup.GroupID := mIndex;
    mGroup.Header := HeaderOf(AShown, mSections[mIndex], AUngrouped, AHeader);
    mGroup.State := [lgsNormal, lgsCollapsible];
  end;
  for mIndex := 0 to AList.Items.Count - 1 do
  begin
    if mIndex <= High(AShown) then
    begin
      AList.Items[mIndex].GroupID := SectionIndex(mSections, AShown[mIndex].Group);
    end;
  end;
end;

class function TAtlasBookmarkGroupView.DoneOf(const AShown: TArray<TAtlasBookmarkView>; const AId: string): Boolean;
var
  mView: TAtlasBookmarkView;
begin
  Result := False;
  for mView in AShown do
  begin
    if SameText(mView.Id, AId) then
    begin
      Exit(mView.Done);
    end;
  end;
end;

class function TAtlasBookmarkGroupView.CheckText(ADone: Boolean): string;
begin
  Result := cOpen;
  if ADone then
  begin
    Result := cDone;
  end;
end;

class function TAtlasBookmarkGroupView.HitsColumn(AList: TListView; AX, AY, AColumn: Integer): Boolean;
var
  mInfo: TLVHitTestInfo;
begin
  Result := False;
  if (AList = nil) or not AList.HandleAllocated then
  begin
    Exit;
  end;
  FillChar(mInfo, SizeOf(mInfo), 0);
  mInfo.pt := TPoint.Create(AX, AY);
  Result := (ListView_SubItemHitTest(AList.Handle, @mInfo) >= 0) and (mInfo.iSubItem = AColumn);
end;

end.
