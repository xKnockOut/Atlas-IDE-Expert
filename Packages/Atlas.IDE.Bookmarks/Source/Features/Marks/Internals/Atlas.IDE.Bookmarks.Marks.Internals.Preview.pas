/// <summary>Codevorschau eines Lesezeichens für das Fenster „Lesezeichen“: Ausschnitt um seine Zeile oder gemerkte
/// Zeilen.</summary>
/// <remarks>
/// Codevorschau eines Lesezeichens (#2560) für das Fenster „Lesezeichen“:
/// Ausschnitt um seine Zeile aus dem aktuellen Text der Datei (offener Puffer,
/// sonst Platte; TAtlasCodeSnippets). Ist das Lesezeichen nicht gefunden oder
/// fehlt die Datei, zeigt die Vorschau die gemerkten Zeilen des Ankers mit dem
/// Hinweis „nicht gefunden“ statt des Codes, der jetzt an der Stelle steht.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Internals.Preview;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Bookmarks.Marks.Internals.Store;

type
  TAtlasBookmarkPreviews = class
  public
    /// <summary>Vorschau des Lesezeichens AId aus AList; ATextOf liefert den aktuellen Text einer Datei ('' ohne).
    /// Leer ohne Lesezeichen.</summary>
    class function PreviewOf(const AList: TAtlasBookmarkList; const AId: string;
      const ATextOf: TFunc<string, string>): TAtlasCodeSnippet; static;
  end;

implementation

uses
  Atlas.Plugin.Editor.CodeSnippet,
  Atlas.IDE.Bookmarks.Marks.Internals.Texts;

class function TAtlasBookmarkPreviews.PreviewOf(const AList: TAtlasBookmarkList; const AId: string;
  const ATextOf: TFunc<string, string>): TAtlasCodeSnippet;
var
  mIndex: Integer;
  mMark: TAtlasBookmark;
  mText: string;
begin
  Result := TAtlasCodeSnippet.None;
  mIndex := AList.IndexOf(AId);
  if mIndex < 0 then
  begin
    Exit;
  end;
  mMark := AList.Bookmarks[mIndex];
  mText := '';
  if not mMark.Lost and Assigned(ATextOf) then
  begin
    mText := ATextOf(mMark.FileName);
  end;
  if mText <> '' then
  begin
    Result := TAtlasCodeSnippets.Cut(mText, mMark.Line);
  end;
  if Result.IsEmpty then
  begin
    Result := TAtlasCodeSnippets.FromAnchor(mMark.Anchor);
    Result.Hint := TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksPreviewLost);
  end;
end;

end.
