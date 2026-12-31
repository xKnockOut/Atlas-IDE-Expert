/// <summary>Fenster „Atlas-Beiseitegelegt“ ohne VCL: Zeilen, Suche, Einzelheiten und der Vergleich bei einem Konflikt.
/// </summary>
/// <remarks>
/// Zeilen und Texte der Liste „Beiseitegelegt“ (#898), ohne VCL und Open Tools API. Passt ein Block nicht mehr, stellt
/// Conflict die Zeilen, die jetzt an seiner Stelle stehen, dem Block mit seiner Umgebung gegenüber. Seine Stelle ist
/// die, an der die meisten Zeilen von Umgebung und altem Stand noch stehen.
/// Die Unit liegt in der Rolle Hosting: Frame und Abläufe nutzen sie, Hosting darf kein Root importieren.</remarks>
unit Atlas.IDE.VersionControl.Shelf.Hosting.View;

interface

uses
  Atlas.IDE.VersionControl.Shelf.Contract;

type
  /// <summary>Beide Seiten eines Vergleichs.</summary>
  TAtlasShelfSides = record
    /// <summary>Zeilen, die jetzt im Quelltext stehen.</summary>
    Current: TArray<string>;
    /// <summary>Beiseitegelegter Block mit seiner Umgebung.</summary>
    Shelved: TArray<string>;
  end;

  /// <summary>Zeilen und Texte der Liste.</summary>
  TAtlasShelfView = class
  public
    /// <summary>Überschrift zur Projektgruppe AGroup (Datei; '' ohne).</summary>
    class function Heading(const AGroup: string): string; static;
    /// <summary>Einträge, in deren Methode, Datei, Namen oder Zeilen ASearch vorkommt ('' = alle).</summary>
    class function Matching(const AEntries: TAtlasShelfEntries; const ASearch: string): TAtlasShelfEntries; static;
    /// <summary>Methode, Stelle, Zeitpunkt (Ortszeit) und Name der Zeile AEntry.</summary>
    class function Cells(const AEntry: TAtlasShelfEntry): TArray<string>; static;
    /// <summary>Methode, außerhalb einer Methode die Stelle; für Meldungen.</summary>
    class function Title(const AEntry: TAtlasShelfEntry): string; static;
    /// <summary>Herkunft (ABase in Worten, Revision) und der Block als Zeilenvergleich mit Umgebung.</summary>
    class function Details(const AEntry: TAtlasShelfEntry; const ABase: string): string; static;
    /// <summary>Statuszeile zu ACount Einträgen.</summary>
    class function Summary(ACount: Integer): string; static;
    /// <summary>Beide Seiten für die Übernahme von Hand; ALines: Zeilen der Datei jetzt.</summary>
    class function Conflict(const AEntry: TAtlasShelfEntry; const ALines: TArray<string>): TAtlasShelfSides; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.DateUtils,
  Atlas.Plugin.Editor.LineChanges.Shelf,
  Atlas.IDE.VersionControl.Shelf.Hosting.Texts;

const
  cDot = ' · ';
  /// <summary>Kopfzeilen des Patches vor dem ersten „@@“.</summary>
  cPatchHead = 2;

/// <summary>Dateiname und Zeile (ab 1) von AEntry.</summary>
function PlaceOf(const AEntry: TAtlasShelfEntry): string;
begin
  Result := Format('%s:%d', [ExtractFileName(AEntry.FileName), AEntry.Hunk.Line + 1]);
end;

/// <summary>Kommt ASearch (klein) irgendwo in AEntry vor?</summary>
function Matches(const AEntry: TAtlasShelfEntry; const ASearch: string): Boolean;
var
  mText: string;
begin
  mText := string.Join(#10, [AEntry.Method, PlaceOf(AEntry), AEntry.Name, string.Join(#10, AEntry.Hunk.OldLines),
    string.Join(#10, AEntry.Hunk.NewLines)]);
  Result := mText.ToLower.Contains(ASearch);
end;

{ TAtlasShelfView }

class function TAtlasShelfView.Heading(const AGroup: string): string;
begin
  if AGroup = '' then
  begin
    Exit(TAtlasShelfTexts.Text(TAtlasShelfTextId.HeadingNoGroup));
  end;
  Result := TAtlasShelfTexts.Fmt(TAtlasShelfTextId.Heading, [ExtractFileName(AGroup)]);
end;

class function TAtlasShelfView.Matching(const AEntries: TAtlasShelfEntries;
  const ASearch: string): TAtlasShelfEntries;
var
  mSearch: string;
  mEntry: TAtlasShelfEntry;
  mCount: Integer;
begin
  mSearch := Trim(ASearch).ToLower;
  Result := nil;
  SetLength(Result, Length(AEntries));
  mCount := 0;
  for mEntry in AEntries do
  begin
    if (mSearch = '') or Matches(mEntry, mSearch) then
    begin
      Result[mCount] := mEntry;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

class function TAtlasShelfView.Cells(const AEntry: TAtlasShelfEntry): TArray<string>;
var
  mMethod: string;
begin
  mMethod := AEntry.Method;
  if mMethod = '' then
  begin
    mMethod := TAtlasShelfTexts.Text(TAtlasShelfTextId.NoMethod);
  end;
  Result := TArray<string>.Create(mMethod, PlaceOf(AEntry),
    FormatDateTime('ddddd t', TTimeZone.Local.ToLocalTime(AEntry.TakenAt)), AEntry.Name);
end;

class function TAtlasShelfView.Title(const AEntry: TAtlasShelfEntry): string;
begin
  Result := AEntry.Method;
  if Result = '' then
  begin
    Result := PlaceOf(AEntry);
  end;
end;

class function TAtlasShelfView.Details(const AEntry: TAtlasShelfEntry; const ABase: string): string;
var
  mHead: string;
  mPatch: TArray<string>;
begin
  mHead := TAtlasShelfTexts.Fmt(TAtlasShelfTextId.DetailsBase, [ABase]);
  if AEntry.Revision <> '' then
  begin
    mHead := mHead + cDot + TAtlasShelfTexts.Fmt(TAtlasShelfTextId.DetailsRevision, [AEntry.Revision]);
  end;
  mPatch := TAtlasHunkShelf.Patch(AEntry.Hunk, AEntry.FileName);
  Result := string.Join(sLineBreak, TArray<string>.Create(AEntry.FileName, mHead, '') +
    Copy(mPatch, cPatchHead, MaxInt));
end;

class function TAtlasShelfView.Summary(ACount: Integer): string;
begin
  if ACount = 1 then
  begin
    Exit(TAtlasShelfTexts.Text(TAtlasShelfTextId.SummaryOne));
  end;
  Result := TAtlasShelfTexts.Fmt(TAtlasShelfTextId.Summary, [ACount]);
end;

/// <summary>Zeile von ALines, ab der die meisten Zeilen von APattern stehen, bei gleich vielen die nächste zu AFirst;
/// AFirst, wenn keine passt. Leere Zeilen zählen nicht, sie stehen überall.</summary>
function BestPlace(const ALines, APattern: TArray<string>; AFirst: Integer): Integer;
var
  mStart, mIndex, mSame, mBest: Integer;
begin
  Result := AFirst;
  mBest := 0;
  for mStart := 0 to Length(ALines) - Length(APattern) do
  begin
    mSame := 0;
    for mIndex := 0 to High(APattern) do
    begin
      if (Trim(APattern[mIndex]) <> '') and (ALines[mStart + mIndex] = APattern[mIndex]) then
      begin
        Inc(mSame);
      end;
    end;
    if (mSame > mBest) or ((mSame = mBest) and (mSame > 0) and (Abs(mStart - AFirst) < Abs(Result - AFirst))) then
    begin
      mBest := mSame;
      Result := mStart;
    end;
  end;
end;

class function TAtlasShelfView.Conflict(const AEntry: TAtlasShelfEntry;
  const ALines: TArray<string>): TAtlasShelfSides;
var
  mHunk: TAtlasShelvedHunk;
  mPattern: TArray<string>;
  mFirst: Integer;
begin
  mHunk := AEntry.Hunk;
  mPattern := mHunk.Before + mHunk.OldLines + mHunk.After;
  mFirst := EnsureRange(mHunk.Line - Length(mHunk.Before), 0, Max(Length(ALines) - Length(mPattern), 0));
  mFirst := BestPlace(ALines, mPattern, mFirst);
  Result.Current := Copy(ALines, mFirst, Length(mPattern));
  Result.Shelved := mHunk.Before + mHunk.NewLines + mHunk.After;
end;

end.
