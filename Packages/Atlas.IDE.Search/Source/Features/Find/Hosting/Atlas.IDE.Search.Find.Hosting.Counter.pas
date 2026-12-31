/// <summary>Zähler und Vorschau der Ersetzung in der offenen Suchleiste.</summary>
/// <remarks>
/// Atlas-Suche im Editor (#877, #893): Zähler „n von m“, „n Treffer in m Dateien“ bzw. „n Commits mit Änderungen“
/// (#2289) und die Vorschau der Ersetzung (nur mit Regex und offener Ersetzen-Zeile) in der offenen Leiste. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Search.Find.Hosting.Counter;

interface

type
  TAtlasIdeSearchCounter = class
  public
    /// <summary>Zähler und Vorschau der offenen Leiste nach der letzten Suche.</summary>
    class procedure Update; static;
    /// <summary>Vorschau des Treffers an der Schreibmarke; ohne Regex ist der neue Text das Feld selbst.</summary>
    class procedure Preview; static;
  end;

implementation

uses
  ToolsAPI,
  Atlas.IDE.Search.Find.Hosting.Texts,
  Atlas.IDE.Search.Find.Hosting.Editor,
  Atlas.IDE.Search.Find.Hosting.Session,
  Atlas.IDE.Search.Find.Contract,
  Atlas.IDE.Search.Find.Hosting.Services;

/// <summary>„3 von 12“, ohne Treffer an der Schreibmarke „12 Treffer“, ohne Treffer „0 von 0“ (#3552; das
/// Suchfeld ist dann rot umrandet).</summary>
function PositionText(const AHits: TArray<TAtlasSearchHit>; const AAt: TAtlasSearchPos): string;
var
  mIndex: Integer;
begin
  if Length(AHits) = 0 then
  begin
    Exit(TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchHitPosition, [0, 0]));
  end;
  mIndex := FindLogic.IndexAt(AHits, AAt);
  if mIndex >= 0 then
  begin
    Result := TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchHitPosition, [mIndex + 1, Length(AHits)]);
  end
  else
  begin
    Result := TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchHitCount, [Length(AHits)]);
  end;
end;

/// <summary>Vorschau des neuen Texts nötig: Ersetzen-Zeile offen, ohne Fehler, Suchtext da und Regex oder erhaltene
/// Schreibweise (#2285); sonst ist der neue Text das Feld selbst.</summary>
function PreviewWanted(const AQuery: TAtlasSearchQuery): Boolean;
begin
  Result := TAtlasIdeSearchSession.Bar.ReplaceShown and not TAtlasIdeSearchSession.Bar.HasError and
    (AQuery.Text <> '') and (AQuery.Options.Regex or AQuery.Options.KeepsCase);
end;

{ TAtlasIdeSearchCounter }

class procedure TAtlasIdeSearchCounter.Update;
var
  mView: IOTAEditView;
  mLines: TArray<string>;
  mAt: TAtlasSearchPos;
  mHits: TArray<TAtlasSearchHit>;
begin
  if not TAtlasIdeSearchSession.BarOpen or not TAtlasIdeSearchEditor.TopView(mView) then
  begin
    Exit;
  end;
  if TAtlasIdeSearchSession.Last.Text = '' then
  begin
    TAtlasIdeSearchSession.Bar.SetCounter('', False);
    TAtlasIdeSearchSession.Bar.ClearPreview;
    Exit;
  end;
  Preview;
  // Über Dateien (#893): Treffer und Dateien der Suche im Hintergrund.
  if TAtlasIdeSearchSession.FilesCurrent then
  begin
    if TAtlasIdeSearchSession.Files.Done then
    begin
      TAtlasIdeSearchSession.Bar.SetCounter(TAtlasIdeSearchSession.FilesCounter(
        TAtlasFindTextId.SearchFilesCounter), False);
    end
    else
    begin
      TAtlasIdeSearchSession.Bar.SetCounter(TAtlasIdeSearchSession.FilesCounter(
        TAtlasFindTextId.SearchFilesRunning), False);
    end;
  end
  else if TAtlasIdeSearchSession.HistoryCounter <> '' then
  begin
    TAtlasIdeSearchSession.Bar.SetCounter(TAtlasIdeSearchSession.HistoryCounter, False);
  end
  else
  begin
    mHits := TAtlasIdeSearchEditor.HitsAtCursor(mView, TAtlasIdeSearchSession.Last, mLines, mAt);
    // Im Verlauf (#2289) ist „heute kein Treffer“ kein Fehlschlag: kein roter Rahmen.
    TAtlasIdeSearchSession.Bar.SetCounter(PositionText(mHits, mAt), (Length(mHits) = 0) and
      not FindVcsHistory.IsHistory(TAtlasIdeSearchSession.Last.Scope));
  end;
end;

class procedure TAtlasIdeSearchCounter.Preview;
var
  mView: IOTAEditView;
  mLines: TArray<string>;
  mHits: TArray<TAtlasSearchHit>;
  mAt: TAtlasSearchPos;
  mIndex: Integer;
  mPreview: TAtlasReplacePreview;
  mQuery: TAtlasSearchQuery;
begin
  if TAtlasIdeSearchSession.Bar = nil then
  begin
    Exit;
  end;
  mQuery := TAtlasIdeSearchSession.Last;
  mIndex := -1;
  // Vorschau nur mit Regex oder erhaltener Schreibweise (#2285) und offener Ersetzen-Zeile; sonst ist der neue Text
  // das Feld selbst.
  if PreviewWanted(mQuery) and TAtlasIdeSearchEditor.TopView(mView) then
  begin
    mHits := TAtlasIdeSearchEditor.HitsAtCursor(mView, mQuery, mLines, mAt);
    mIndex := FindLogic.IndexAt(mHits, mAt);
  end;
  if mIndex < 0 then
  begin
    TAtlasIdeSearchSession.Bar.ClearPreview;
    Exit;
  end;
  mPreview := FindLogic.ReplacePreview(mLines, mHits[mIndex], mQuery, TAtlasIdeSearchSession.ReplaceText);
  TAtlasIdeSearchSession.Bar.SetPreview(mPreview.Before, mPreview.After);
end;

end.
