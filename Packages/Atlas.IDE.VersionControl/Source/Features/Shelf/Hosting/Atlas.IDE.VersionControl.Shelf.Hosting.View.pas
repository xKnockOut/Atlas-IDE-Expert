/// <summary>Fenster „Atlas-Beiseitegelegt“ ohne VCL: Zeilen, Suche, Einzelheiten und Hinweise.</summary>
/// <remarks>
/// Zeilen und Texte der Liste „Beiseitegelegt“ (#898), ohne VCL und Open Tools API.</remarks>
unit Atlas.IDE.VersionControl.Shelf.Hosting.View;

interface

uses
  Atlas.IDE.VersionControl.Shelf.Contract,
  Atlas.IDE.VersionControl.Shelf.Contract.Flow;

type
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
    /// <summary>Hinweis ANotice in Worten; '' bei None.</summary>
    class function NoticeText(const ANotice: TAtlasShelfNotice): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.IDE.VersionControl.Framework.Hunks.Shelf,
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

/// <summary>Satz zu einem gescheiterten Schritt an der Liste selbst; '' bei allem anderen.</summary>
function FailedText(AKind: TAtlasShelfNoticeKind): string;
begin
  case AKind of
    TAtlasShelfNoticeKind.NotStored:
      Result := TAtlasShelfTexts.Text(TAtlasShelfTextId.NotStored);
    TAtlasShelfNoticeKind.NotRemoved:
      Result := TAtlasShelfTexts.Text(TAtlasShelfTextId.NotRemoved);
    TAtlasShelfNoticeKind.NotRenamed:
      Result := TAtlasShelfTexts.Text(TAtlasShelfTextId.NotRenamed);
    TAtlasShelfNoticeKind.NotUndone:
      Result := TAtlasShelfTexts.Text(TAtlasShelfTextId.NotUndone);
  else
    Result := '';
  end;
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

class function TAtlasShelfView.NoticeText(const ANotice: TAtlasShelfNotice): string;
var
  mFile: string;
begin
  mFile := ExtractFileName(ANotice.Entry.FileName);
  case ANotice.Kind of
    TAtlasShelfNoticeKind.Taken:
      Result := TAtlasShelfTexts.Fmt(TAtlasShelfTextId.Taken, [Title(ANotice.Entry)]);
    TAtlasShelfNoticeKind.FileMissing:
      Result := TAtlasShelfTexts.Fmt(TAtlasShelfTextId.FileMissing, [mFile]);
    TAtlasShelfNoticeKind.Conflict:
      Result := TAtlasShelfTexts.Fmt(TAtlasShelfTextId.Conflict, [mFile]);
    TAtlasShelfNoticeKind.EditFailed:
      Result := ANotice.Error;
    TAtlasShelfNoticeKind.Applied:
      Result := TAtlasShelfTexts.Fmt(TAtlasShelfTextId.Applied, [mFile, ANotice.Line]);
    TAtlasShelfNoticeKind.NotShown:
      Result := TAtlasShelfTexts.Fmt(TAtlasShelfTextId.NotShown, [mFile]);
  else
    Result := FailedText(ANotice.Kind);
  end;
end;

end.
