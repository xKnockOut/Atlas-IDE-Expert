/// <summary>Atlas-Suche über Dateien: Hintergrundsuche, Trefferliste, Meldungen, Ersetzen-Fenster und F3 über
/// Dateien.</summary>
/// <remarks>
/// Atlas-Suche über Dateien (#893): Bereiche „Offene Dateien“, „Projekt“, „Projektgruppe“. Nach einer Pause im
/// Tippen sucht TAtlasIdeFileSearch im Hintergrund; die Ergebnisse stehen in TAtlasIdeSearchSession.Files, auf
/// Wunsch nach und nach im Reiter „Atlas-Suche“ und im Fenster „Atlas-Suche: Ersetzen“. F3 springt über Dateien
/// (aktive Datei mit ihrem aktuellen Text). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Search.Find.Hosting.AcrossFiles;

interface

uses
  System.SysUtils,
  Atlas.IDE.Search.Find.Contract;

type
  TAtlasIdeSearchAcrossFiles = class
  private
    /// <summary>Nimmt die Treffer einer Datei in die Liste auf und zeigt sie, wenn die Liste im Reiter steht.</summary>
    class procedure FileFound(const AHits: TAtlasFileHits); static;
    /// <summary>Schließt die Suche über Dateien ab: Liste fertig, Leiste nicht mehr suchend, Zähler und Fenster
    /// neu.</summary>
    class procedure Done(const ASummary: TAtlasFileSearchSummary); static;
    class procedure NoFiles; static;
    /// <summary>Beginnt die Trefferliste im Reiter „Atlas-Suche“ mit dem Titel der letzten Suche.</summary>
    class procedure StartListing; static;
  public
    /// <summary>Takt nach der Pause im Tippen: beginnt die Suche, wenn die Leiste noch über Dateien sucht.</summary>
    class procedure Tick; static;
    /// <summary>Andere Suche: Die alte gilt nicht mehr; die neue beginnt nach einer Pause im Tippen.</summary>
    class procedure Schedule; static;
    /// <summary>Suche beginnen; AListed: in den Reiter „Atlas-Suche“; AThen: nach dem Ende ohne Abbruch.</summary>
    class procedure Start(AListed: Boolean; const AThen: TProc); static;
    /// <summary>Ergebnisse der aktuellen Suche in den Reiter „Atlas-Suche“ (Enter nach der Suche).</summary>
    class procedure List; static;
    /// <summary>Suche über Dateien beenden und vergessen (Thread beendet, Fenster leer).</summary>
    class procedure Drop; static;
    /// <summary>Zeigt die aktuelle Liste und den Ersetzen-Text im offenen Ersetzen-Fenster, mit ANotice als
    /// Hinweis.</summary>
    class procedure RefreshReplaceWindow(const ANotice: string); static;
    /// <summary>F3 über Dateien; ohne Suche beginnt sie und springt danach.</summary>
    class function Next(ABackward: Boolean): Boolean; static;
    /// <summary>Datei öffnen und den Treffer an ALine/ACharacter im aktuellen Text markieren.</summary>
    class procedure OpenHit(const AFileName: string; ALine, ACharacter: Integer); static;
    /// <summary>Titel einer Liste über Dateien mit AQuery (Bereich, Modus, Masken).</summary>
    class function FilesTitle(const AQuery: TAtlasSearchQuery): string; static;
    /// <summary>Treffer einer Datei in den Reiter schreiben, nach Routine gruppiert oder flach.</summary>
    class procedure ListHits(const AHits: TAtlasFileHits); static;
    /// <summary>Zusammenfassung der fertigen Suche in den Reiter schreiben.</summary>
    class procedure ListSummary(const ASummary: TAtlasFileSearchSummary); static;
  end;

implementation

uses
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.IDE.Search.Find.Hosting.Bar,
  Atlas.IDE.Search.Find.Hosting.Texts,
  Atlas.IDE.Search.Find.Hosting.ReplaceFrame,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Search.Find.Hosting.MessageList,
  Atlas.IDE.Search.Find.Hosting.FormHits,
  Atlas.IDE.Search.Find.Hosting.FileSearch,
  Atlas.IDE.Search.Find.Hosting.ReplaceWindow,
  Atlas.IDE.Search.Find.Hosting.Editor,
  Atlas.IDE.Search.Find.Hosting.Session,
  Atlas.IDE.Search.Find.Hosting.Counter,
  Atlas.IDE.Search.Find.Hosting.Services;

procedure StopTimer;
begin
  if TAtlasIdeSearchSession.Files.Timer <> nil then
  begin
    TAtlasIdeSearchSession.Files.Timer.Enabled := False;
  end;
end;

/// <summary>Was auf die fertige Suche gewartet hat, einmal ausführen.</summary>
procedure RunAfter;
var
  mAfter: TProc;
begin
  mAfter := TAtlasIdeSearchSession.Files.After;
  TAtlasIdeSearchSession.Files.After := nil;
  if Assigned(mAfter) then
  begin
    mAfter();
  end;
end;

/// <summary>Ergebnisse der Suche, die aktive Datei mit ihrem aktuellen Text.</summary>
function ResultsWithActive(const AView: IOTAEditView): TArray<TAtlasFileHits>;
var
  mActive: TAtlasFileHits;
  mIndex: Integer;
begin
  mActive := FindLogic.SearchText(AView.Buffer.FileName, TAtlasEditorBuffer.Text(AView.Buffer),
    TAtlasIdeSearchSession.Last);
  Result := Copy(TAtlasIdeSearchSession.Files.List.Results);
  mIndex := FindLogic.IndexOfFile(Result, AView.Buffer.FileName);
  if mIndex >= 0 then
  begin
    Result[mIndex] := mActive;
  end
  else if (Length(mActive.Hits) > 0) and FindLogic.TakesFile(AView.Buffer.FileName,
    FindLogic.MasksOrEmpty(TAtlasIdeSearchSession.Last.FileMasks),
    TAtlasIdeFileSearch.BaseDirOf(TAtlasIdeSearchSession.Last.Scope)) then
  begin
    Result := TArray<TAtlasFileHits>.Create(mActive) + Result;
  end;
end;

/// <summary>Ab hier springt F3: Cursor, rückwärts der Anfang einer Markierung.</summary>
function StepFrom(const AView: IOTAEditView; const ALines: TArray<string>; ABackward: Boolean): TAtlasSearchPos;
var
  mSelection: TAtlasSearchArea;
begin
  Result := TAtlasIdeSearchEditor.CursorOf(AView, ALines);
  if ABackward and TAtlasIdeSearchEditor.SelectionOf(AView, ALines, mSelection) then
  begin
    Result := mSelection.Start;
  end;
end;

/// <summary>Treffer einer Datei in die Meldungen schreiben, nach Routine gruppiert oder flach (ByRoutine);
/// Formulardateien mit Komponente und Eigenschaft (#2291).</summary>
procedure ListFile(const AHits: TAtlasFileHits; ATabWidth: Integer);
var
  mEntries: TArray<TAtlasSearchEntry>;
begin
  mEntries := FindLogic.Entries(AHits.Lines, AHits.Hits, ATabWidth);
  // Formulardateien (#2291): Komponente und Eigenschaft statt Routinen, Doppelklick in den Designer.
  if TAtlasIdeSearchFormHits.Applies(AHits.FileName) then
  begin
    TAtlasIdeSearchFormHits.AddFile(AHits, mEntries);
  end
  else if TAtlasIdeSearchMessages.ByRoutine then
  begin
    TAtlasIdeSearchMessages.AddFile(AHits.FileName, FindLogic.GroupRoutineLines(AHits.Lines, mEntries,
      ATabWidth));
  end
  else
  begin
    TAtlasIdeSearchMessages.AddFile(AHits.FileName, mEntries);
  end;
end;

{ TAtlasIdeSearchAcrossFiles }

class procedure TAtlasIdeSearchAcrossFiles.FileFound(const AHits: TAtlasFileHits);
begin
  if TAtlasIdeSearchSession.Files.List = nil then
  begin
    Exit;
  end;
  TAtlasIdeSearchSession.Files.List.Add(AHits);
  if TAtlasIdeSearchSession.Files.Listed then
  begin
    ListFile(AHits, TAtlasIdeSearchEditor.TabWidth);
  end;
  TAtlasIdeSearchCounter.Update;
  RefreshReplaceWindow('');
end;

class procedure TAtlasIdeSearchAcrossFiles.Done(const ASummary: TAtlasFileSearchSummary);
begin
  if TAtlasIdeSearchSession.Files.List = nil then
  begin
    Exit;
  end;
  TAtlasIdeSearchSession.Files.Done := True;
  if TAtlasIdeSearchSession.Bar <> nil then
  begin
    TAtlasIdeSearchSession.Bar.SetSearching(False);
  end;
  if TAtlasIdeSearchSession.Files.Listed then
  begin
    ListSummary(ASummary);
  end;
  TAtlasIdeSearchCounter.Update;
  if ASummary.Cancelled and (TAtlasIdeSearchSession.Bar <> nil) then
  begin
    TAtlasIdeSearchSession.Bar.SetCounter(TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchFilesCancelled,
      [ASummary.Files]), False);
  end;
  RefreshReplaceWindow('');
  // Was auf die fertige Suche gewartet hat (Alle ersetzen, F3); nicht nach einem Abbruch.
  if ASummary.Cancelled then
  begin
    TAtlasIdeSearchSession.Files.After := nil;
  end;
  RunAfter;
end;

class procedure TAtlasIdeSearchAcrossFiles.ListSummary(const ASummary: TAtlasFileSearchSummary);
begin
  TAtlasIdeSearchMessages.AddTitle(TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchFilesDone,
    [ASummary.Hits, ASummary.FilesWithHits, ASummary.Files]));
  if ASummary.Skipped > 0 then
  begin
    TAtlasIdeSearchMessages.AddTitle(TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchFilesSkipped,
      [ASummary.Skipped]));
  end;
  if ASummary.MaskSkipped > 0 then
  begin
    TAtlasIdeSearchMessages.AddTitle(TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchFilesMaskSkipped,
      [ASummary.MaskSkipped]));
  end;
  if ASummary.Cancelled then
  begin
    TAtlasIdeSearchMessages.AddTitle(TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchFilesCancelled,
      [ASummary.Files]));
  end;
end;

/// <summary>Keine Datei im Bereich (kein Projekt geöffnet): fertig mit nichts.</summary>
class procedure TAtlasIdeSearchAcrossFiles.NoFiles;
begin
  TAtlasIdeSearchSession.Files.Done := True;
  if TAtlasIdeSearchSession.Files.Listed then
  begin
    TAtlasIdeSearchMessages.AddTitle(TAtlasFindStrings.Text(TAtlasFindTextId.SearchNoFiles));
  end;
  if TAtlasIdeSearchSession.Bar <> nil then
  begin
    TAtlasIdeSearchSession.Bar.SetCounter(TAtlasFindStrings.Text(TAtlasFindTextId.SearchNoFiles), False);
  end;
  RunAfter;
end;

class function TAtlasIdeSearchAcrossFiles.FilesTitle(const AQuery: TAtlasSearchQuery): string;
begin
  Result := TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchFilesTitle,
    [AQuery.Text, TAtlasIdeSearchSession.IdentifierModeOf(AQuery), TAtlasSearchBar.ScopeCaption(AQuery.Scope)]);
  // Dateimasken (#2287) gelten nur, wenn sie gültig und nicht leer sind.
  if not FindLogic.MasksOrEmpty(AQuery.FileMasks).IsEmpty then
  begin
    Result := Result + TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchFilesMasks, [Trim(AQuery.FileMasks)]);
  end;
end;

class procedure TAtlasIdeSearchAcrossFiles.ListHits(const AHits: TAtlasFileHits);
begin
  ListFile(AHits, TAtlasIdeSearchEditor.TabWidth);
end;

class procedure TAtlasIdeSearchAcrossFiles.StartListing;
begin
  TAtlasIdeSearchMessages.Start(FilesTitle(TAtlasIdeSearchSession.Last));
end;

class procedure TAtlasIdeSearchAcrossFiles.Tick;
begin
  StopTimer;
  TAtlasGuard.Run(TAtlasFeature.Search,
    procedure
    begin
      // Nur, wenn die Leiste noch offen ist und der Bereich noch über Dateien geht.
      if TAtlasIdeSearchSession.BarOpen and FindLogic.SpansFiles(TAtlasIdeSearchSession.Last.Scope) and
        not TAtlasIdeSearchSession.FilesCurrent then
      begin
        Start(False, nil);
      end;
    end);
end;

class procedure TAtlasIdeSearchAcrossFiles.Schedule;
begin
  if TAtlasIdeSearchSession.FilesCurrent or (TAtlasIdeSearchSession.Files.Timer = nil) then
  begin
    Exit;
  end;
  Drop;
  StopTimer;
  if TAtlasIdeSearchSession.Last.Text <> '' then
  begin
    TAtlasIdeSearchSession.Files.Timer.Enabled := True;
  end;
end;

class procedure TAtlasIdeSearchAcrossFiles.Start(AListed: Boolean; const AThen: TProc);
var
  mLast: TAtlasSearchQuery;
begin
  Drop;
  StopTimer;
  mLast := TAtlasIdeSearchSession.Last;
  if mLast.Text = '' then
  begin
    Exit;
  end;
  TAtlasIdeSearchSession.Files.Key := TAtlasIdeSearchSession.FilesKey(mLast);
  TAtlasIdeSearchSession.Files.List := FindLogic.NewReplaceList(mLast, TAtlasIdeSearchSession.ReplaceText);
  TAtlasIdeSearchSession.Files.Listed := AListed and TAtlasSettings.Current.SearchResultsInMessages;
  TAtlasIdeSearchSession.Files.After := AThen;
  if TAtlasIdeSearchSession.Files.Listed then
  begin
    StartListing;
  end;
  if not TAtlasIdeFileSearch.Start(TAtlasIdeFileSearch.FilesOf(mLast.Scope), TAtlasIdeSearchSession.FileName, mLast,
    procedure(AHits: TAtlasFileHits)
    begin
      FileFound(AHits);
    end,
    procedure(ASummary: TAtlasFileSearchSummary)
    begin
      Done(ASummary);
    end) then
  begin
    NoFiles;
    Exit;
  end;
  if TAtlasIdeSearchSession.Bar <> nil then
  begin
    TAtlasIdeSearchSession.Bar.SetSearching(True);
  end;
  TAtlasIdeSearchCounter.Update;
end;

class procedure TAtlasIdeSearchAcrossFiles.List;
var
  mItem: TAtlasFileHits;
  mWidth: Integer;
begin
  if (TAtlasIdeSearchSession.Files.List = nil) or TAtlasIdeSearchSession.Files.Listed or
    not TAtlasSettings.Current.SearchResultsInMessages then
  begin
    Exit;
  end;
  TAtlasIdeSearchSession.Files.Listed := True;
  StartListing;
  mWidth := TAtlasIdeSearchEditor.TabWidth;
  for mItem in TAtlasIdeSearchSession.Files.List.Results do
  begin
    ListFile(mItem, mWidth);
  end;
  if TAtlasIdeSearchSession.Files.Done then
  begin
    TAtlasIdeSearchMessages.AddTitle(TAtlasIdeSearchSession.FilesCounter(TAtlasFindTextId.SearchFilesCounter));
  end;
end;

class procedure TAtlasIdeSearchAcrossFiles.Drop;
begin
  StopTimer;
  TAtlasIdeFileSearch.Stop;
  TAtlasIdeSearchSession.Files.After := nil;
  TAtlasIdeSearchSession.Files.Key := '';
  TAtlasIdeSearchSession.Files.Done := False;
  TAtlasIdeSearchSession.Files.Listed := False;
  if TAtlasIdeSearchSession.Bar <> nil then
  begin
    TAtlasIdeSearchSession.Bar.SetSearching(False);
  end;
  if TAtlasIdeSearchSession.Files.List = nil then
  begin
    Exit;
  end;
  TAtlasIdeSearchSession.Files.List := nil;
  RefreshReplaceWindow('');
end;

class procedure TAtlasIdeSearchAcrossFiles.RefreshReplaceWindow(const ANotice: string);
var
  mFrame: TAtlasSearchReplaceFrame;
begin
  mFrame := TAtlasIdeSearchReplaceWindow.ExistingFrame;
  if mFrame = nil then
  begin
    Exit;
  end;
  if TAtlasIdeSearchSession.Files.List <> nil then
  begin
    TAtlasIdeSearchSession.Files.List.Replace := TAtlasIdeSearchSession.ReplaceText;
  end;
  mFrame.SetModel(TAtlasIdeSearchSession.Files.List);
  if ANotice <> '' then
  begin
    mFrame.SetNotice(ANotice);
  end;
end;

class function TAtlasIdeSearchAcrossFiles.Next(ABackward: Boolean): Boolean;
var
  mView: IOTAEditView;
  mLines: TArray<string>;
  mResults: TArray<TAtlasFileHits>;
  mLocation: TAtlasFileLocation;
  mHit: TAtlasSearchHit;
begin
  Result := TAtlasIdeSearchEditor.TopView(mView);
  if not Result then
  begin
    Exit;
  end;
  if not TAtlasIdeSearchSession.FilesCurrent then
  begin
    // Noch keine Suche über Dateien (Leiste zu): suchen, dann springen.
    Start(False,
      procedure
      begin
        if TAtlasIdeSearchSession.FilesCurrent then
        begin
          Next(ABackward);
        end;
      end);
    Exit;
  end;
  if not TAtlasIdeSearchSession.Files.Done and (Length(TAtlasIdeSearchSession.Files.List.Results) = 0) then
  begin
    TAtlasIdeSearchSession.Say(TAtlasFindStrings.Text(TAtlasFindTextId.SearchFilesWait));
    Exit;
  end;
  // Die aktive Datei mit ihrem aktuellen Text, die übrigen wie gefunden.
  mLines := TTextLines.SplitLines(TAtlasEditorBuffer.Text(mView.Buffer));
  mResults := ResultsWithActive(mView);
  if not FindLogic.NextLocation(mResults, mView.Buffer.FileName, StepFrom(mView, mLines, ABackward), ABackward,
    mLocation) then
  begin
    TAtlasIdeSearchSession.Say(TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchNothing,
      [TAtlasIdeSearchSession.Last.Text]));
    Exit;
  end;
  if mLocation.Wrapped then
  begin
    TAtlasIdeSearchSession.Say(TAtlasFindStrings.Text(TAtlasFindTextId.SearchWrapped));
  end;
  mHit := mResults[mLocation.FileIndex].Hits[mLocation.HitIndex];
  if TPathKeys.Same(mResults[mLocation.FileIndex].FileName, mView.Buffer.FileName) then
  begin
    TAtlasIdeSearchEditor.SelectHit(mView, mLines, mHit);
    TAtlasIdeSearchCounter.Update;
  end
  else
  begin
    OpenHit(mResults[mLocation.FileIndex].FileName, mHit.Line, mHit.Character);
  end;
end;

class procedure TAtlasIdeSearchAcrossFiles.OpenHit(const AFileName: string; ALine, ACharacter: Integer);
var
  mView: IOTAEditView;
  mLines: TArray<string>;
  mHits: TArray<TAtlasSearchHit>;
  mIndex: Integer;
  mWrapped: Boolean;
begin
  TAtlasIdeNavigation.GoToLocation(AFileName, ALine, 0);
  if not TAtlasIdeSearchEditor.TopView(mView) or not TPathKeys.Same(mView.Buffer.FileName, AFileName) then
  begin
    Exit;
  end;
  // Mit dem aktuellen Text: Der Treffer kann sich seit der Suche verschoben haben.
  mLines := TTextLines.SplitLines(TAtlasEditorBuffer.Text(mView.Buffer));
  mHits := FindLogic.FindAll(mLines, TAtlasIdeSearchSession.Last.Text, TAtlasIdeSearchSession.Last.Options,
    TAtlasSearchArea.Whole(mLines));
  if Length(mHits) = 0 then
  begin
    Exit;
  end;
  mIndex := FindLogic.NextHit(mHits, TAtlasSearchPos.Create(ALine, ACharacter), False, mWrapped);
  TAtlasIdeSearchEditor.SelectHit(mView, mLines, mHits[mIndex]);
  TAtlasIdeSearchSession.Repaint;
end;

end.
