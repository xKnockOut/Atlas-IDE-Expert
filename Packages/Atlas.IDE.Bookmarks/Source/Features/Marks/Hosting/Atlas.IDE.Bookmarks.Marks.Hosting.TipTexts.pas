/// <summary>Tooltips der Notizen und Lesezeichen in der Rinne und im Fenster „Lesezeichen“ als Text.</summary>
/// <remarks>
/// Ohne VCL, damit die Texte ohne Fenster prüfbar sind:
/// - Notizen (#545): „Notiz vom 15.10.2026“ und der Text, bei mehreren Notizen an der Zeile alle untereinander; dazu
///   „Zeile geändert“ (#3334) und die Erinnerung (#2553) je Notiz, am Ende der Ort mit gekürztem Pfad (#3337).
/// - Lesezeichen (#622): „Name · Ort“, bei mehreren die Namen und darunter der Ort.
/// - Zeile des Fensters „Lesezeichen“ (#3337): Ort und, wenn nicht gefunden, der bekannte Grund.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Hosting.TipTexts;

interface

uses
  Atlas.IDE.Bookmarks.Marks.Contract;

type
  /// <summary>Texte der Tooltips in der Rinne.</summary>
  TAtlasMarksTipTexts = class
  public
    /// <summary>Überschrift und Text des Tooltips für die Notizen einer Zeile; beide leer ohne Notizen.</summary>
    class procedure Notes(const ANotes: TArray<TAtlasNoteView>; out ATitle, AText: string); static;
    /// <summary>Überschrift und Text des Tooltips für die Lesezeichen einer Zeile; beide leer ohne Lesezeichen.
    /// </summary>
    class procedure Bookmarks(const ABookmarks: TArray<TAtlasBookmarkView>; out ATitle, AText: string); static;
    /// <summary>Ort von ABookmark, bei „nicht gefunden“ mit dem Grund: „$(X)\Spring.pas:3 · Variable $(X) unbekannt“.
    /// </summary>
    class function Place(const ABookmark: TAtlasBookmarkView): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.IDE.Bookmarks.Marks.Hosting.Texts;

const
  /// <summary>Leerzeile zwischen zwei Notizen.</summary>
  cBlankLine = #10#10;
  /// <summary>Trenner zwischen Zustand und Ort.</summary>
  cDot = ' · ';

/// <summary>Text einer Notiz samt „Zeile geändert“ und Erinnerung, je mit Leerzeile davor.</summary>
function NoteLines(const ANote: TAtlasNoteView): string;
begin
  Result := ANote.Text;
  if ANote.LineChanged then
  begin
    Result := Result + cBlankLine + TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.NotesTipLineChanged);
  end;
  if ANote.RemindText = '' then
  begin
    Exit;
  end;
  if ANote.Due then
  begin
    Result := Result + cBlankLine + TAtlasMarksViewTexts.Fmt(TAtlasMarksViewTextId.NotesTipDue, [ANote.RemindText]);
  end
  else
  begin
    Result := Result + cBlankLine + TAtlasMarksViewTexts.Fmt(TAtlasMarksViewTextId.NotesTipRemind,
      [ANote.RemindText]);
  end;
end;

/// <summary>„Notiz vom …“ mit dem Tag der letzten Änderung, ohne sie der Anlage.</summary>
function NoteTitle(const ANote: TAtlasNoteView): string;
var
  mStamp: TDateTime;
begin
  mStamp := ANote.Changed;
  if mStamp = 0 then
  begin
    mStamp := ANote.Created;
  end;
  Result := TAtlasMarksViewTexts.Fmt(TAtlasMarksViewTextId.NotesTipTitle,
    [DateToStr(TTimeZone.Local.ToLocalTime(mStamp), FormatSettings)]);
end;

{ TAtlasMarksTipTexts }

class procedure TAtlasMarksTipTexts.Notes(const ANotes: TArray<TAtlasNoteView>; out ATitle, AText: string);
var
  mTexts: TArray<string>;
  mIndex: Integer;
begin
  ATitle := '';
  AText := '';
  if Length(ANotes) = 0 then
  begin
    Exit;
  end;
  ATitle := NoteTitle(ANotes[0]);
  if Length(ANotes) > 1 then
  begin
    ATitle := TAtlasMarksViewTexts.Fmt(TAtlasMarksViewTextId.NotesTipMore, [Length(ANotes)]);
  end;
  mTexts := nil;
  SetLength(mTexts, Length(ANotes) + 1);
  for mIndex := 0 to High(ANotes) do
  begin
    mTexts[mIndex] := NoteLines(ANotes[mIndex]);
  end;
  // Alle Notizen stehen an derselben Zeile: der Ort nur einmal.
  mTexts[High(mTexts)] := ANotes[0].Location;
  AText := string.Join(cBlankLine, mTexts);
end;

class procedure TAtlasMarksTipTexts.Bookmarks(const ABookmarks: TArray<TAtlasBookmarkView>;
  out ATitle, AText: string);
var
  mNames: TArray<string>;
  mIndex: Integer;
begin
  ATitle := '';
  AText := '';
  if Length(ABookmarks) = 0 then
  begin
    Exit;
  end;
  if Length(ABookmarks) = 1 then
  begin
    ATitle := TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.BookmarksTipTitle);
    AText := ABookmarks[0].DisplayName + cDot + ABookmarks[0].Location;
    Exit;
  end;
  ATitle := TAtlasMarksViewTexts.Fmt(TAtlasMarksViewTextId.BookmarksTipMore, [Length(ABookmarks)]);
  mNames := nil;
  SetLength(mNames, Length(ABookmarks));
  for mIndex := 0 to High(ABookmarks) do
  begin
    mNames[mIndex] := ABookmarks[mIndex].DisplayName;
  end;
  AText := string.Join(#10, mNames) + #10 + ABookmarks[0].Location;
end;

class function TAtlasMarksTipTexts.Place(const ABookmark: TAtlasBookmarkView): string;
begin
  Result := ABookmark.Location;
  if ABookmark.LostReason <> '' then
  begin
    Result := Result + cDot + ABookmark.LostReason;
  end;
end;

end.
