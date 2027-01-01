/// <summary>Atlas-Suche über Dateien: Hintergrundsuche, Trefferliste, Meldungen, Ersetzen-Fenster und F3 über
/// Dateien.</summary>
/// <remarks>
/// Atlas-Suche über Dateien (#893): Bereiche „Offene Dateien“, „Projekt“, „Projektgruppe“. Nach einer Pause im
/// Tippen sucht TAtlasIdeFileSearch im Hintergrund; die Ergebnisse stehen in TAtlasIdeSearchSession.Files, auf
/// Wunsch nach und nach im Reiter „Atlas-Suche“ und im Fenster „Atlas-Suche: Ersetzen“. F3 springt über Dateien
/// (aktive Datei mit ihrem aktuellen Text). Die Freigabe beendet die Suche und wartet auf
/// ihren Thread. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Search.Find.Hosting.AcrossFiles;

interface

uses
  System.SysUtils,
  Atlas.IDE.Search.Find.Contract,
  ToolsAPI,
  Atlas.IDE.Search.Find.Hosting.Session,
  Atlas.IDE.Search.Find.Hosting.MessageList,
  Atlas.IDE.Search.Find.Hosting.Counter,
  Atlas.IDE.Search.Find.Hosting.FileSearch,
  Vcl.ExtCtrls,
  Atlas.IDE.Search.Find.Hosting.ReplaceWindow;

type
  /// <summary>Suche über Dateien: startet sie verzögert, hält die Ergebnisse und listet sie.</summary>
  TAtlasIdeSearchAcrossFiles = class
  private
    FSession: TAtlasIdeSearchSession;
    FMessages: TAtlasIdeSearchMessages;
    FCounter: TAtlasIdeSearchCounter;
    FWindow: TAtlasIdeSearchReplaceWindow;
    FSearch: TAtlasIdeFileSearch;
    // Pause im Tippen, nach der die Suche beginnt.
    FTimer: TTimer;
    /// <summary>Was auf die fertige Suche gewartet hat, einmal ausführen.</summary>
    procedure RunAfter;
    /// <summary>Ergebnisse der Suche, die aktive Datei mit ihrem aktuellen Text.</summary>
    function ResultsWithActive(const AView: IOTAEditView): TArray<TAtlasFileHits>;
    /// <summary>Treffer einer Datei in die Meldungen schreiben, nach Routine gruppiert oder flach (ByRoutine);
    /// Formulardateien mit Komponente und Eigenschaft (#2291).</summary>
    procedure ListFile(const AHits: TAtlasFileHits; ATabWidth: Integer);
    /// <summary>Nimmt die Treffer einer Datei in die Liste auf und zeigt sie, wenn die Liste im Reiter steht.</summary>
    procedure FileFound(const AHits: TAtlasFileHits);
    /// <summary>Schließt die Suche über Dateien ab: Liste fertig, Leiste nicht mehr suchend, Zähler und Fenster
    /// neu.</summary>
    procedure Done(const ASummary: TAtlasFileSearchSummary);
    /// <summary>Keine Datei im Bereich (kein Projekt geöffnet): fertig mit nichts.</summary>
    procedure NoFiles;
    /// <summary>Takt nach der Pause im Tippen.</summary>
    procedure TimerTick(Sender: TObject);
    /// <summary>Beginnt die Trefferliste im Reiter „Atlas-Suche“ mit dem Titel der letzten Suche.</summary>
    procedure StartListing;
  public
    /// <summary>Suche über Dateien für ASession; AMessages listet, ACounter zählt, AWindow zeigt die Treffer zum
    /// Ersetzen.</summary>
    constructor Create(ASession: TAtlasIdeSearchSession; AMessages: TAtlasIdeSearchMessages;
      ACounter: TAtlasIdeSearchCounter; AWindow: TAtlasIdeSearchReplaceWindow);
    /// <summary>Beendet die Suche und wartet auf ihren Thread.</summary>
    destructor Destroy; override;
    /// <summary>Hält die Pause im Tippen an; die geplante Suche beginnt nicht mehr.</summary>
    procedure StopTimer;
    /// <summary>Takt nach der Pause im Tippen: beginnt die Suche, wenn die Leiste noch über Dateien sucht.</summary>
    procedure Tick;
    /// <summary>Andere Suche: Die alte gilt nicht mehr; die neue beginnt nach einer Pause im Tippen.</summary>
    procedure Schedule;
    /// <summary>Suche beginnen; AListed: in den Reiter „Atlas-Suche“; AThen: nach dem Ende ohne Abbruch.</summary>
    procedure Start(AListed: Boolean; const AThen: TProc);
    /// <summary>Ergebnisse der aktuellen Suche in den Reiter „Atlas-Suche“ (Enter nach der Suche).</summary>
    procedure List;
    /// <summary>Suche über Dateien beenden und vergessen (Thread beendet, Fenster leer).</summary>
    procedure Drop;
    /// <summary>Zeigt die aktuelle Liste und den Ersetzen-Text im offenen Ersetzen-Fenster, mit ANotice als
    /// Hinweis.</summary>
    procedure RefreshReplaceWindow(const ANotice: string);
    /// <summary>F3 über Dateien; ohne Suche beginnt sie und springt danach.</summary>
    function Next(ABackward: Boolean): Boolean;
    /// <summary>Datei öffnen und den Treffer an ALine/ACharacter im aktuellen Text markieren.</summary>
    procedure OpenHit(const AFileName: string; ALine, ACharacter: Integer);
    /// <summary>Titel einer Liste über Dateien mit AQuery (Bereich, Modus, Masken).</summary>
    class function FilesTitle(const AQuery: TAtlasSearchQuery): string; static;
    /// <summary>Treffer einer Datei in den Reiter schreiben, nach Routine gruppiert oder flach.</summary>
    procedure ListHits(const AHits: TAtlasFileHits);
    /// <summary>Zusammenfassung der fertigen Suche in den Reiter schreiben.</summary>
    procedure ListSummary(const ASummary: TAtlasFileSearchSummary);
    /// <summary>Suche im Hintergrund; läuft höchstens einmal, auch für „Neu suchen“ (#2292).</summary>
    property Search: TAtlasIdeFileSearch read FSearch;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.IDE.Search.Find.Hosting.Bar,
  Atlas.IDE.Search.Find.Hosting.Texts,
  Atlas.IDE.Search.Find.Hosting.ReplaceFrame,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Search.Find.Hosting.FormHits,
  Atlas.IDE.Search.Find.Hosting.Editor,
  Atlas.IDE.Search.Find.Hosting.Services;

const
  // Pause im Tippen, nach der die Suche über Dateien beginnt (#893).
  cFilesDelayMs = 400;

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

{ TAtlasIdeSearchAcrossFiles }

constructor TAtlasIdeSearchAcrossFiles.Create(ASession: TAtlasIdeSearchSession; AMessages: TAtlasIdeSearchMessages;
  ACounter: TAtlasIdeSearchCounter; AWindow: TAtlasIdeSearchReplaceWindow);
begin
  inherited Create;
  FSession := ASession;
  FMessages := AMessages;
  FCounter := ACounter;
  FWindow := AWindow;
  FSearch := TAtlasIdeFileSearch.Create;
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := cFilesDelayMs;
  FTimer.OnTimer := TimerTick;
end;

destructor TAtlasIdeSearchAcrossFiles.Destroy;
begin
  if FTimer <> nil then
  begin
    Drop;
  end;
  FreeAndNil(FTimer);
  FreeAndNil(FSearch);
  inherited Destroy;
end;

procedure TAtlasIdeSearchAcrossFiles.TimerTick(Sender: TObject);
begin
  Tick;
end;

procedure TAtlasIdeSearchAcrossFiles.StopTimer;
begin
  FTimer.Enabled := False;
end;

procedure TAtlasIdeSearchAcrossFiles.RunAfter;
var
  mAfter: TProc;
begin
  mAfter := FSession.Files.After;
  FSession.Files.After := nil;
  if Assigned(mAfter) then
  begin
    mAfter();
  end;
end;

function TAtlasIdeSearchAcrossFiles.ResultsWithActive(const AView: IOTAEditView): TArray<TAtlasFileHits>;
var
  mActive: TAtlasFileHits;
  mIndex: Integer;
begin
  mActive := FindLogic.SearchText(AView.Buffer.FileName, TAtlasEditorBuffer.Text(AView.Buffer), FSession.Last);
  Result := Copy(FSession.Files.List.Results);
  mIndex := FindLogic.IndexOfFile(Result, AView.Buffer.FileName);
  if mIndex >= 0 then
  begin
    Result[mIndex] := mActive;
  end
  else if (Length(mActive.Hits) > 0) and FindLogic.TakesFile(AView.Buffer.FileName,
    FindLogic.MasksOrEmpty(FSession.Last.FileMasks), TAtlasIdeFileSearch.BaseDirOf(FSession.Last.Scope)) then
  begin
    Result := TArray<TAtlasFileHits>.Create(mActive) + Result;
  end;
end;

procedure TAtlasIdeSearchAcrossFiles.ListFile(const AHits: TAtlasFileHits; ATabWidth: Integer);
var
  mEntries: TArray<TAtlasSearchEntry>;
begin
  mEntries := FindLogic.Entries(AHits.Lines, AHits.Hits, ATabWidth);
  // Formulardateien (#2291): Komponente und Eigenschaft statt Routinen, Doppelklick in den Designer.
  if TAtlasIdeSearchFormHits.Applies(AHits.FileName) then
  begin
    TAtlasIdeSearchFormHits.AddFile(FMessages, AHits, mEntries);
  end
  else if TAtlasIdeSearchMessages.ByRoutine then
  begin
    FMessages.AddFile(AHits.FileName, FindLogic.GroupRoutineLines(AHits.Lines, mEntries, ATabWidth));
  end
  else
  begin
    FMessages.AddFile(AHits.FileName, mEntries);
  end;
end;

procedure TAtlasIdeSearchAcrossFiles.FileFound(const AHits: TAtlasFileHits);
begin
  if FSession.Files.List = nil then
  begin
    Exit;
  end;
  FSession.Files.List.Add(AHits);
  if FSession.Files.Listed then
  begin
    ListFile(AHits, TAtlasIdeSearchEditor.TabWidth);
  end;
  FCounter.Update;
  RefreshReplaceWindow('');
end;

procedure TAtlasIdeSearchAcrossFiles.Done(const ASummary: TAtlasFileSearchSummary);
begin
  if FSession.Files.List = nil then
  begin
    Exit;
  end;
  FSession.Files.Done := True;
  if FSession.Bar <> nil then
  begin
    FSession.Bar.SetSearching(False);
  end;
  if FSession.Files.Listed then
  begin
    ListSummary(ASummary);
  end;
  FCounter.Update;
  if ASummary.Cancelled and (FSession.Bar <> nil) then
  begin
    FSession.Bar.SetCounter(TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchFilesCancelled, [ASummary.Files]), False);
  end;
  RefreshReplaceWindow('');
  // Was auf die fertige Suche gewartet hat (Alle ersetzen, F3); nicht nach einem Abbruch.
  if ASummary.Cancelled then
  begin
    FSession.Files.After := nil;
  end;
  RunAfter;
end;

procedure TAtlasIdeSearchAcrossFiles.ListSummary(const ASummary: TAtlasFileSearchSummary);
begin
  FMessages.AddTitle(TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchFilesDone,
    [ASummary.Hits, ASummary.FilesWithHits, ASummary.Files]));
  if ASummary.Skipped > 0 then
  begin
    FMessages.AddTitle(TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchFilesSkipped, [ASummary.Skipped]));
  end;
  if ASummary.MaskSkipped > 0 then
  begin
    FMessages.AddTitle(TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchFilesMaskSkipped, [ASummary.MaskSkipped]));
  end;
  if ASummary.Cancelled then
  begin
    FMessages.AddTitle(TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchFilesCancelled, [ASummary.Files]));
  end;
end;

procedure TAtlasIdeSearchAcrossFiles.NoFiles;
begin
  FSession.Files.Done := True;
  if FSession.Files.Listed then
  begin
    FMessages.AddTitle(TAtlasFindStrings.Text(TAtlasFindTextId.SearchNoFiles));
  end;
  if FSession.Bar <> nil then
  begin
    FSession.Bar.SetCounter(TAtlasFindStrings.Text(TAtlasFindTextId.SearchNoFiles), False);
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

procedure TAtlasIdeSearchAcrossFiles.ListHits(const AHits: TAtlasFileHits);
begin
  ListFile(AHits, TAtlasIdeSearchEditor.TabWidth);
end;

procedure TAtlasIdeSearchAcrossFiles.StartListing;
begin
  FMessages.Start(FilesTitle(FSession.Last));
end;

procedure TAtlasIdeSearchAcrossFiles.Tick;
begin
  StopTimer;
  TAtlasGuard.Run(TAtlasFeature.Search,
    procedure
    begin
      // Nur, wenn die Leiste noch offen ist und der Bereich noch über Dateien geht.
      if FSession.BarOpen and FindLogic.SpansFiles(FSession.Last.Scope) and not FSession.FilesCurrent then
      begin
        Start(False, nil);
      end;
    end);
end;

procedure TAtlasIdeSearchAcrossFiles.Schedule;
begin
  if FSession.FilesCurrent then
  begin
    Exit;
  end;
  Drop;
  StopTimer;
  if FSession.Last.Text <> '' then
  begin
    FTimer.Enabled := True;
  end;
end;

procedure TAtlasIdeSearchAcrossFiles.Start(AListed: Boolean; const AThen: TProc);
var
  mLast: TAtlasSearchQuery;
begin
  Drop;
  StopTimer;
  mLast := FSession.Last;
  if mLast.Text = '' then
  begin
    Exit;
  end;
  FSession.Files.Key := TAtlasIdeSearchSession.FilesKey(mLast);
  FSession.Files.List := FindLogic.NewReplaceList(mLast, FSession.ReplaceText);
  FSession.Files.Listed := AListed and TAtlasSettings.Current.SearchResultsInMessages;
  FSession.Files.After := AThen;
  if FSession.Files.Listed then
  begin
    StartListing;
  end;
  if not FSearch.Start(TAtlasIdeFileSearch.FilesOf(mLast.Scope), FSession.FileName, mLast,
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
  if FSession.Bar <> nil then
  begin
    FSession.Bar.SetSearching(True);
  end;
  FCounter.Update;
end;

procedure TAtlasIdeSearchAcrossFiles.List;
var
  mItem: TAtlasFileHits;
  mWidth: Integer;
begin
  if (FSession.Files.List = nil) or FSession.Files.Listed or not TAtlasSettings.Current.SearchResultsInMessages then
  begin
    Exit;
  end;
  FSession.Files.Listed := True;
  StartListing;
  mWidth := TAtlasIdeSearchEditor.TabWidth;
  for mItem in FSession.Files.List.Results do
  begin
    ListFile(mItem, mWidth);
  end;
  if FSession.Files.Done then
  begin
    FMessages.AddTitle(FSession.FilesCounter(TAtlasFindTextId.SearchFilesCounter));
  end;
end;

procedure TAtlasIdeSearchAcrossFiles.Drop;
begin
  StopTimer;
  FSearch.Stop;
  FSession.Files.After := nil;
  FSession.Files.Key := '';
  FSession.Files.Done := False;
  FSession.Files.Listed := False;
  if FSession.Bar <> nil then
  begin
    FSession.Bar.SetSearching(False);
  end;
  if FSession.Files.List = nil then
  begin
    Exit;
  end;
  FSession.Files.List := nil;
  RefreshReplaceWindow('');
end;

procedure TAtlasIdeSearchAcrossFiles.RefreshReplaceWindow(const ANotice: string);
var
  mFrame: TAtlasSearchReplaceFrame;
begin
  mFrame := FWindow.ReplaceFrame;
  if mFrame = nil then
  begin
    Exit;
  end;
  if FSession.Files.List <> nil then
  begin
    FSession.Files.List.Replace := FSession.ReplaceText;
  end;
  mFrame.SetModel(FSession.Files.List);
  if ANotice <> '' then
  begin
    mFrame.SetNotice(ANotice);
  end;
end;

function TAtlasIdeSearchAcrossFiles.Next(ABackward: Boolean): Boolean;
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
  if not FSession.FilesCurrent then
  begin
    // Noch keine Suche über Dateien (Leiste zu): suchen, dann springen.
    Start(False,
      procedure
      begin
        if FSession.FilesCurrent then
        begin
          Next(ABackward);
        end;
      end);
    Exit;
  end;
  if not FSession.Files.Done and (Length(FSession.Files.List.Results) = 0) then
  begin
    FSession.Say(TAtlasFindStrings.Text(TAtlasFindTextId.SearchFilesWait));
    Exit;
  end;
  // Die aktive Datei mit ihrem aktuellen Text, die übrigen wie gefunden.
  mLines := TTextLines.SplitLines(TAtlasEditorBuffer.Text(mView.Buffer));
  mResults := ResultsWithActive(mView);
  if not FindLogic.NextLocation(mResults, mView.Buffer.FileName, StepFrom(mView, mLines, ABackward), ABackward,
    mLocation) then
  begin
    FSession.Say(TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchNothing, [FSession.Last.Text]));
    Exit;
  end;
  if mLocation.Wrapped then
  begin
    FSession.Say(TAtlasFindStrings.Text(TAtlasFindTextId.SearchWrapped));
  end;
  mHit := mResults[mLocation.FileIndex].Hits[mLocation.HitIndex];
  if TPathKeys.Same(mResults[mLocation.FileIndex].FileName, mView.Buffer.FileName) then
  begin
    TAtlasIdeSearchEditor.SelectHit(mView, mLines, mHit);
    FCounter.Update;
  end
  else
  begin
    OpenHit(mResults[mLocation.FileIndex].FileName, mHit.Line, mHit.Character);
  end;
end;

procedure TAtlasIdeSearchAcrossFiles.OpenHit(const AFileName: string; ALine, ACharacter: Integer);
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
  mHits := FindLogic.FindAll(mLines, FSession.Last.Text, FSession.Last.Options, TAtlasSearchArea.Whole(mLines));
  if Length(mHits) = 0 then
  begin
    Exit;
  end;
  mIndex := FindLogic.NextHit(mHits, TAtlasSearchPos.Create(ALine, ACharacter), False, mWrapped);
  TAtlasIdeSearchEditor.SelectHit(mView, mLines, mHits[mIndex]);
  FSession.Repaint;
end;

end.
