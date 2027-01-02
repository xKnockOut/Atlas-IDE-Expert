/// <summary>Treffer hervorheben und mit F3 springen, in einer Datei und über Dateien.</summary>
/// <remarks>
/// Atlas-Suche im Editor (#877, #878, #893, #1242):
/// - Sync übernimmt die Suche der Leiste: Treffer hervorheben, auf Wunsch zum nächsten ab dem Ursprung springen,
///   bei Bereichen über Dateien die Suche im Hintergrund planen. Ungültiger Regex färbt das Feld rot. Findet der
///   Suchtext beim Tippen nichts, geht der Cursor ohne Markierung zurück an den Ursprung; die Markierung eines
///   kürzeren Suchtexts bliebe sonst stehen und sähe aus wie ein Treffer.
/// - TryNext (F3/Umschalt+F3) springt mit Umlauf, über Dateien mit den Ergebnissen im Hintergrund. Ist ein anderer
///   Text einzeilig markiert als zuletzt gesucht, sucht F3 im Editor nach der Markierung. Aus der Leiste (Enter,
///   F3, Pfeile, Ersetzen) gilt immer der Text der Leiste: Die Markierung stammt dort meist vom Springen beim
///   Tippen, etwa „acMem“ beim Tippen von „acmemmo“, und Enter suchte sonst nach ihr statt nach dem Feld.
/// - SelectAll (#2284, „Alle markieren“, keys.searchSelectAll, Palette) setzt an jeden Treffer im Bereich eine
///   Mehrfachmarke mit Markierung, über IAtlasMultiCarets eines anderen Moduls (Editor). Nur Unit, Methode, Auswahl;
///   über Dateien, ohne Mehrfachmarken oder über der Grenze ein Hinweis statt Marken.
/// - List (Enter bzw. „In Meldungen“) listet alle Treffer im Reiter „Atlas-Suche“; dieselbe Suche wird nicht
///   erneut aufgebaut. In den Bereichen des Verlaufs (#2289) beginnt es die Suche in den Commits.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Search.Find.Hosting.Stepping;

interface

uses
  Atlas.IDE.Search.Find.Contract,
  ToolsAPI,
  Atlas.IDE.Base.Foundation.MultiCarets,
  Atlas.IDE.Search.Find.Hosting.Session,
  Atlas.IDE.Search.Find.Hosting.MessageList,
  Atlas.IDE.Search.Find.Hosting.Counter,
  Atlas.IDE.Search.Find.Hosting.AcrossFiles,
  Atlas.IDE.Search.Find.Hosting.VcsHistory;

type
  /// <summary>Suchen nach Änderungen der Leiste, F3, Liste und alle Treffer markieren.</summary>
  TAtlasIdeSearchSteps = class
  private
    FSession: TAtlasIdeSearchSession;
    FMessages: TAtlasIdeSearchMessages;
    FCounter: TAtlasIdeSearchCounter;
    FAcross: TAtlasIdeSearchAcrossFiles;
    FHistory: TAtlasIdeSearchVcsHistory;
    /// <summary>Anderes Dokument im selben Fenster: neuer Ursprung am Cursor, Auswahl gilt nicht mehr.</summary>
    procedure FollowDocument(const AView: IOTAEditView; const ALines: TArray<string>);
    /// <summary>Ungültige Suche: nichts markiert, gezählt oder gesucht (der Fehler steht schon in der Leiste).
    /// </summary>
    procedure DropInvalid(const AQuery: TAtlasSearchQuery);
    /// <summary>Ungültiger Ausdruck (#893), kein Wert (#2607) oder ungültige Dateimaske (#2287): Feld rot, Fehlertext,
    /// nichts markiert, gezählt oder gesucht. Der Ausdruck geht vor.</summary>
    function RejectInvalid(const AQuery: TAtlasSearchQuery): Boolean;
    /// <summary>Kein Bereich (Cursor außerhalb jeder Methode, keine Auswahl): nichts hervorheben, Hinweis im Zähler.
    /// </summary>
    procedure ShowNoArea(const AQuery: TAtlasSearchQuery);
    /// <summary>Erster Treffer oder nächster ab der Stelle beim Öffnen (#1242, search.fromFirstHit); ohne Treffer
    /// zurück an die Stelle beim Öffnen, ohne Markierung.</summary>
    procedure JumpFromOrigin(const AView: IOTAEditView; const ALines: TArray<string>);
    /// <summary>Mit AFollow: anderer Text einzeilig markiert als zuletzt gesucht, nach der Markierung suchen. Liefert
    /// die Stelle, ab der F3 springt: vorwärts ab dem Ende der Markierung (dem Cursor), rückwärts ab ihrem Anfang.
    /// </summary>
    function FollowMarked(const AView: IOTAEditView; const ALines: TArray<string>; ABackward,
      AFollow: Boolean): TAtlasSearchPos;
    /// <summary>Bereich für F3; außerhalb jeder Routine die ganze Unit statt gar nichts. False: kein Bereich (Meldung).
    /// </summary>
    function StepArea(const AText: string; const ALines: TArray<string>; const AFrom: TAtlasSearchPos;
      out AArea: TAtlasSearchArea): Boolean;
    /// <summary>Springt zum nächsten bzw. vorigen Treffer in AArea ab AFrom; ohne Treffer eine Meldung.</summary>
    procedure StepIn(const AView: IOTAEditView; const ALines: TArray<string>; const AArea: TAtlasSearchArea;
      const AFrom: TAtlasSearchPos; ABackward: Boolean);
    /// <summary>Schlüssel einer Liste in einer Datei: Suche, Optionen, Bereich und Text.</summary>
    function ListKey(const AText: string): string;
    /// <summary>Treffer in die Meldungen schreiben, nach Routine gruppiert oder flach (ByRoutine).</summary>
    procedure ShowList(const AFileName, ATitle, AText: string; const AEntries: TArray<TAtlasSearchEntry>; ATabWidth,
      ATotal: Integer);
    /// <summary>Titel und Treffer von AQuery in AText (Bereich AQuery.Area) in den Reiter.</summary>
    procedure ListArea(const AFileName, AText: string; const AQuery: TAtlasSearchQuery; ATabWidth: Integer);
    /// <summary>Treffer der aktiven Datei listen; False, wenn dieselbe Suche im selben Text schon steht.</summary>
    function ListUnit(const AView: IOTAEditView): Boolean;
    /// <summary>„Alle markieren“ (#2284) nur bei Bereichen in der aktiven Datei; sonst aus, der Hinweis sagt warum.
    /// </summary>
    procedure ShowSelectAll(AScope: TAtlasSearchScope);
    /// <summary>Treffer im Bereich der letzten Suche als Marken setzen; False mit Hinweis.</summary>
    function PlaceAll(const AView: IOTAEditView; const ACarets: IAtlasMultiCarets): Boolean;
    /// <summary>Mehrfachmarken für die letzte Suche: nur mit Suche, in der aktiven Datei und mit eingeschalteten
    /// Marken; sonst False mit Hinweis.</summary>
    function MarkableCarets(out ACarets: IAtlasMultiCarets): Boolean;
  public
    /// <summary>Schritte für ASession; AAcross sucht über Dateien, AHistory im Verlauf.</summary>
    constructor Create(ASession: TAtlasIdeSearchSession; AMessages: TAtlasIdeSearchMessages;
      ACounter: TAtlasIdeSearchCounter; AAcross: TAtlasIdeSearchAcrossFiles; AHistory: TAtlasIdeSearchVcsHistory);
    /// <summary>Suche der Leiste übernehmen; AJump: zum nächsten Treffer ab dem Ursprung springen.</summary>
    procedure Sync(AJump: Boolean);
    /// <summary>F3/Umschalt+F3: False ohne letzte Atlas-Suche oder ohne Editor. AFollowMarked: Ein anderer
    /// einzeilig markierter Text wird der Suchtext (F3 im Editor); aus der Leiste False, dort gilt ihr Text.
    /// </summary>
    function TryNext(ABackward, AFollowMarked: Boolean): Boolean;
    /// <summary>Alle Treffer der Leiste in den Reiter „Atlas-Suche“. ARenew: Eine fertige Suche im Verlauf beginnt neu.
    /// </summary>
    procedure List(ARenew: Boolean);
    /// <summary>Treffer von AQuery im Text AText der Datei AFileName in den Reiter schreiben (List; „Neu suchen“
    /// einer festgehaltenen Liste, #2292). Der Bereich gilt wie beim Suchen: Unit ganz, Methode um den Anfang des
    /// gemerkten Bereichs, Auswahl wie gemerkt.</summary>
    procedure ListText(const AFileName, AText: string; const AQuery: TAtlasSearchQuery; ATabWidth: Integer);
    /// <summary>Alle Treffer der letzten Suche als Mehrfachmarken (#2284); aus der offenen Leiste mit ihrem Text.
    /// True, wenn Marken stehen (die Leiste kann schließen); sonst steht ein Hinweis da.</summary>
    function SelectAll: Boolean;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.IDE.Search.Find.Hosting.Settings,
  Atlas.IDE.Search.Find.Hosting.Texts,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Search.Find.Hosting.Editor,
  Atlas.IDE.Search.Find.Hosting.Services;

/// <summary>Ist AText ein Wert (#2607)? Sonst der Grund des Servers bzw. dass er nicht läuft.</summary>
function ValueValid(const AText: string; out AError: string): Boolean;
var
  mCheck: TAtlasValueCheck;
begin
  AError := '';
  mCheck := TAtlasValueCheck.NoServer;
  if FindValues <> nil then
  begin
    mCheck := FindValues.Check(AText, AError);
  end;
  case mCheck of
    TAtlasValueCheck.Invalid:
      Result := False;
    TAtlasValueCheck.NoServer:
      begin
        AError := TAtlasFindStrings.Text(TAtlasFindTextId.SearchValueNoServer);
        Result := False;
      end;
  else
    Result := True;
  end;
end;

/// <summary>Zusatz zum Titel: Methode oder Auswahl.</summary>
function ListPlace(const AText: string; const AQuery: TAtlasSearchQuery): string;
var
  mRoutines: TArray<TAtlasSearchRoutine>;
begin
  Result := '';
  case AQuery.Scope of
    TAtlasSearchScope.Method:
      begin
        mRoutines := FindLogic.RoutinesAt(AText, AQuery.Area.Start);
        if Length(mRoutines) > 0 then
        begin
          Result := TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchListScopeMethod,
            [FindLogic.RoutineName(mRoutines[0].Caption)]);
        end;
      end;
    TAtlasSearchScope.Selection:
      Result := ', ' + TAtlasFindStrings.Text(TAtlasFindTextId.SearchScopeSelection);
  else
    // Übrige Werte bewusst ohne Wirkung.
  end;
end;

{ TAtlasIdeSearchSteps }

constructor TAtlasIdeSearchSteps.Create(ASession: TAtlasIdeSearchSession; AMessages: TAtlasIdeSearchMessages;
  ACounter: TAtlasIdeSearchCounter; AAcross: TAtlasIdeSearchAcrossFiles; AHistory: TAtlasIdeSearchVcsHistory);
begin
  inherited Create;
  FSession := ASession;
  FMessages := AMessages;
  FCounter := ACounter;
  FAcross := AAcross;
  FHistory := AHistory;
end;

procedure TAtlasIdeSearchSteps.FollowDocument(const AView: IOTAEditView; const ALines: TArray<string>);
begin
  if TPathKeys.Same(FSession.FileName, AView.Buffer.FileName) then
  begin
    Exit;
  end;
  FSession.FileName := AView.Buffer.FileName;
  FSession.Origin := TAtlasIdeSearchEditor.CursorOf(AView, ALines);
  FSession.Selection := TAtlasSearchArea.Create(0, 0, 0, 0);
end;

procedure TAtlasIdeSearchSteps.DropInvalid(const AQuery: TAtlasSearchQuery);
begin
  FSession.Last := AQuery;
  FSession.Highlight := False;
  FAcross.Drop;
  FHistory.Drop;
  FSession.Repaint;
  FSession.Bar.SetCounter('', False);
  FSession.Bar.ClearPreview;
end;

function TAtlasIdeSearchSteps.RejectInvalid(const AQuery: TAtlasSearchQuery): Boolean;
var
  mError: string;
  mMasks: TAtlasFileMasks;
  mMaskError: TAtlasFileMaskError;
  mDetail: string;
begin
  Result := AQuery.Options.Value and not ValueValid(AQuery.Text, mError);
  if Result then
  begin
    FSession.Bar.SetError(mError, True);
    DropInvalid(AQuery);
    Exit;
  end;
  Result := AQuery.Options.Regex and not FindLogic.RegexValid(AQuery.Text, mError);
  if Result then
  begin
    FSession.Bar.SetError(mError, False);
    DropInvalid(AQuery);
    Exit;
  end;
  // FileMasks ist nur bei sichtbarem Feld gefüllt.
  Result := (AQuery.FileMasks <> '') and not FindLogic.ParseMasks(AQuery.FileMasks, mMasks, mMaskError, mDetail);
  if Result then
  begin
    FSession.Bar.SetMaskError(mMaskError, mDetail);
    DropInvalid(AQuery);
  end;
end;

procedure TAtlasIdeSearchSteps.ShowNoArea(const AQuery: TAtlasSearchQuery);
var
  mQuery: TAtlasSearchQuery;
begin
  mQuery := AQuery;
  mQuery.Area := TAtlasSearchArea.Create(0, 0, 0, 0);
  FSession.Last := mQuery;
  // Eine Suche im Verlauf überschriebe den Hinweis mit ihrem Zähler.
  FHistory.Follow;
  FSession.Highlight := False;
  FSession.Repaint;
  if AQuery.Scope = TAtlasSearchScope.Method then
  begin
    FSession.Bar.SetCounter(TAtlasFindStrings.Text(TAtlasFindTextId.SearchNoMethod), False);
  end
  else
  begin
    FSession.Bar.SetCounter(TAtlasFindStrings.Text(TAtlasFindTextId.SearchNoSelection), False);
  end;
end;

procedure TAtlasIdeSearchSteps.JumpFromOrigin(const AView: IOTAEditView; const ALines: TArray<string>);
var
  mHits: TArray<TAtlasSearchHit>;
  mIndex: Integer;
begin
  mHits := FindLogic.FindAll(ALines, FSession.Last.Text, FSession.Last.Options, FSession.Last.Area);
  mIndex := FindLogic.TypingTarget(mHits, FSession.Origin, TAtlasFindSettings.Current.SearchFromFirstHit);
  if mIndex < 0 then
  begin
    TAtlasIdeSearchEditor.PlaceCursor(AView, ALines, FSession.Origin);
    Exit;
  end;
  TAtlasIdeSearchEditor.SelectHit(AView, ALines, mHits[mIndex]);
end;

function TAtlasIdeSearchSteps.FollowMarked(const AView: IOTAEditView; const ALines: TArray<string>; ABackward,
  AFollow: Boolean): TAtlasSearchPos;
var
  mSelection: TAtlasSearchArea;
  mHasSelection, mChanged: Boolean;
  mMarked: string;
  mQuery: TAtlasSearchQuery;
begin
  Result := TAtlasIdeSearchEditor.CursorOf(AView, ALines);
  mHasSelection := TAtlasIdeSearchEditor.SelectionOf(AView, ALines, mSelection);
  mMarked := TAtlasIdeSearchEditor.LineSelection(ALines, mSelection, mHasSelection);
  if AFollow and (mMarked <> '') then
  begin
    mQuery := FindLogic.FollowSelection(FSession.Last, mMarked, mChanged);
    if mChanged then
    begin
      mQuery.FileName := AView.Buffer.FileName;
    end;
    FSession.Last := mQuery;
    if mChanged then
    begin
      FSession.Repaint;
    end;
  end;
  if ABackward and mHasSelection then
  begin
    Result := mSelection.Start;
  end;
end;

function TAtlasIdeSearchSteps.StepArea(const AText: string; const ALines: TArray<string>; const AFrom: TAtlasSearchPos;
  out AArea: TAtlasSearchArea): Boolean;
begin
  Result := True;
  if TAtlasIdeSearchEditor.AreaOf(AText, FSession.Last, AFrom, AArea) then
  begin
    Exit;
  end;
  if FSession.Last.Scope <> TAtlasSearchScope.Method then
  begin
    FSession.Say(TAtlasFindStrings.Text(TAtlasFindTextId.SearchNoSelection));
    Exit(False);
  end;
  FSession.Say(TAtlasFindStrings.Text(TAtlasFindTextId.SearchOutsideMethod));
  AArea := TAtlasSearchArea.Whole(ALines);
end;

procedure TAtlasIdeSearchSteps.StepIn(const AView: IOTAEditView; const ALines: TArray<string>;
  const AArea: TAtlasSearchArea; const AFrom: TAtlasSearchPos; ABackward: Boolean);
var
  mHits: TArray<TAtlasSearchHit>;
  mIndex: Integer;
  mWrapped: Boolean;
begin
  mHits := FindLogic.FindAll(ALines, FSession.Last.Text, FSession.Last.Options, AArea);
  if Length(mHits) = 0 then
  begin
    // Im Verlauf (#2289) ist das der übliche Fall: Gesucht wird, was es heute nicht mehr gibt.
    if not FindVcsHistory.IsHistory(FSession.Last.Scope) then
    begin
      FSession.Say(TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchNothing, [FSession.Last.Text]));
    end;
    Exit;
  end;
  mIndex := FindLogic.NextHit(mHits, AFrom, ABackward, mWrapped);
  if mWrapped then
  begin
    FSession.Say(TAtlasFindStrings.Text(TAtlasFindTextId.SearchWrapped));
  end;
  TAtlasIdeSearchEditor.SelectHit(AView, ALines, mHits[mIndex]);
  FCounter.Update;
end;

function TAtlasIdeSearchSteps.ListKey(const AText: string): string;
var
  mLast: TAtlasSearchQuery;
begin
  mLast := FSession.Last;
  Result := FSession.FileName + #0 + TAtlasIdeSearchSession.FilesKey(mLast) + #0 +
    IntToStr(mLast.Area.Start.Line) + ':' + IntToStr(mLast.Area.Start.Character) + '-' +
    IntToStr(mLast.Area.Stop.Line) + ':' + IntToStr(mLast.Area.Stop.Character) + #0 + AText;
end;

procedure TAtlasIdeSearchSteps.ShowList(const AFileName, ATitle, AText: string;
  const AEntries: TArray<TAtlasSearchEntry>; ATabWidth, ATotal: Integer);
var
  mGroups: TArray<TAtlasSearchRoutineGroup>;
begin
  if not TAtlasIdeSearchMessages.ByRoutine then
  begin
    FMessages.Show(AFileName, ATitle, AEntries, ATotal);
    Exit;
  end;
  mGroups := FindLogic.GroupRoutines(AText, AEntries, ATabWidth);
  FMessages.Show(AFileName, TAtlasFindStrings.TitleWithRoutines(ATitle,
    FindLogic.RoutineCount(mGroups)), mGroups, ATotal);
end;

procedure TAtlasIdeSearchSteps.ListArea(const AFileName, AText: string; const AQuery: TAtlasSearchQuery;
  ATabWidth: Integer);
var
  mLines: TArray<string>;
  mHits: TArray<TAtlasSearchHit>;
begin
  mLines := TTextLines.SplitLines(AText);
  mHits := FindLogic.FindAll(mLines, AQuery.Text, AQuery.Options, AQuery.Area);
  ShowList(AFileName, TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchListTitle,
    [AQuery.Text, TAtlasIdeSearchSession.IdentifierModeOf(AQuery), ExtractFileName(AFileName),
    ListPlace(AText, AQuery), Length(mHits)]),
    AText, FindLogic.Entries(mLines, mHits, ATabWidth), ATabWidth, Length(mHits));
end;

function TAtlasIdeSearchSteps.ListUnit(const AView: IOTAEditView): Boolean;
var
  mText, mKey: string;
begin
  mText := TAtlasEditorBuffer.Text(AView.Buffer);
  // Dieselbe Suche im selben Text nicht erneut aufbauen (Enter springt auch nur weiter).
  mKey := ListKey(mText);
  Result := mKey <> FSession.ListedKey;
  if not Result then
  begin
    Exit;
  end;
  FSession.ListedKey := mKey;
  ListArea(FSession.FileName, mText, FSession.Last, TAtlasEditorBuffer.TabWidth(AView.Buffer));
end;

procedure TAtlasIdeSearchSteps.ShowSelectAll(AScope: TAtlasSearchScope);
var
  mInFile: Boolean;
begin
  mInFile := not FindLogic.SpansFiles(AScope);
  FSession.Bar.Parts.SelectAllButton.Enabled := mInFile;
  if mInFile then
  begin
    FSession.Bar.Parts.SelectAllButton.Hint := TAtlasFindStrings.Text(TAtlasFindTextId.SearchSelectAllHint);
  end
  else
  begin
    FSession.Bar.Parts.SelectAllButton.Hint := TAtlasFindStrings.Text(TAtlasFindTextId.SearchSelectAllFiles);
  end;
end;

function TAtlasIdeSearchSteps.PlaceAll(const AView: IOTAEditView; const ACarets: IAtlasMultiCarets): Boolean;
var
  mText: string;
  mLines: TArray<string>;
  mFrom: TAtlasSearchPos;
  mSelection, mArea: TAtlasSearchArea;
  mHits: TArray<TAtlasSearchHit>;
  mSpans: TArray<TAtlasCaretSpan>;
begin
  Result := False;
  mText := TAtlasEditorBuffer.Text(AView.Buffer);
  mLines := TTextLines.SplitLines(mText);
  // Hauptmarke: der markierte Treffer (Anfang der Markierung), sonst der nächste ab dem Cursor.
  mFrom := TAtlasIdeSearchEditor.CursorOf(AView, mLines);
  if TAtlasIdeSearchEditor.SelectionOf(AView, mLines, mSelection) then
  begin
    mFrom := mSelection.Start;
  end;
  if not StepArea(mText, mLines, mFrom, mArea) then
  begin
    Exit;
  end;
  mHits := FindLogic.FindAll(mLines, FSession.Last.Text, FSession.Last.Options, mArea);
  case FindLogic.SelectAllSpans(mHits, mFrom, cAtlasSearchSelectAllLimit, mSpans) of
    TAtlasSelectAllCheck.NoHits:
      FSession.Tell(TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchNothing, [FSession.Last.Text]));
    TAtlasSelectAllCheck.TooMany:
      FSession.Tell(TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchSelectAllTooMany,
        [Length(mHits), cAtlasSearchSelectAllLimit]));
  else
    Result := ACarets.Place(AView.Buffer.FileName, mSpans);
    if not Result then
    begin
      FSession.Tell(TAtlasFindStrings.Text(TAtlasFindTextId.SearchSelectAllFailed));
    end;
  end;
end;

function TAtlasIdeSearchSteps.MarkableCarets(out ACarets: IAtlasMultiCarets): Boolean;
begin
  ACarets := nil;
  Result := False;
  if FSession.Last.IsEmpty then
  begin
    Exit;
  end;
  if FindLogic.SpansFiles(FSession.Last.Scope) then
  begin
    FSession.Tell(TAtlasFindStrings.Text(TAtlasFindTextId.SearchSelectAllFiles));
    Exit;
  end;
  ACarets := FindMultiCarets;
  Result := (ACarets <> nil) and ACarets.Available;
  if not Result then
  begin
    FSession.Tell(TAtlasFindStrings.Text(TAtlasFindTextId.SearchSelectAllOff));
  end;
end;

procedure TAtlasIdeSearchSteps.Sync(AJump: Boolean);
var
  mView: IOTAEditView;
  mText: string;
  mLines: TArray<string>;
  mQuery: TAtlasSearchQuery;
  mArea: TAtlasSearchArea;
begin
  if (FSession.Bar = nil) or not TAtlasIdeSearchEditor.TopView(mView) then
  begin
    Exit;
  end;
  mText := TAtlasEditorBuffer.Text(mView.Buffer);
  mLines := TTextLines.SplitLines(mText);
  FollowDocument(mView, mLines);
  mQuery := FSession.Bar.Query;
  mQuery.FileName := FSession.FileName;
  if RejectInvalid(mQuery) then
  begin
    Exit;
  end;
  FSession.Bar.SetError('', False);
  // Eine Meldung wie „12 Ersetzungen in 3 Dateien“ gilt bis zur nächsten Suche.
  FSession.Bar.SetNotice('');
  if not FindLogic.AreaFor(mText, mQuery.Scope, FSession.Origin, FSession.Selection, mQuery.Level, mArea) then
  begin
    ShowNoArea(mQuery);
    Exit;
  end;
  // Gemerkt wird der Bereich beim Suchen (Auswahl; Methode als Rückfall außerhalb jeder Routine).
  mQuery.Area := mArea;
  ShowSelectAll(mQuery.Scope);
  FSession.Last := mQuery;
  // Eine andere Suche beendet die im Verlauf (#2289).
  FHistory.Follow;
  FSession.Highlight := True;
  FSession.Repaint;
  if AJump then
  begin
    JumpFromOrigin(mView, mLines);
  end;
  // Über Dateien: nach einer Pause im Tippen im Hintergrund; sonst gilt eine frühere Suche nicht mehr.
  if FindLogic.SpansFiles(mQuery.Scope) then
  begin
    FAcross.Schedule;
  end
  else
  begin
    FAcross.Drop;
  end;
  // Drop blendet „Abbrechen“ aus, auch wenn die Suche im Verlauf noch läuft.
  FHistory.ShowState(FindLogic.SpansFiles(mQuery.Scope));
  FCounter.Update;
end;

function TAtlasIdeSearchSteps.TryNext(ABackward, AFollowMarked: Boolean): Boolean;
var
  mView: IOTAEditView;
  mText: string;
  mLines: TArray<string>;
  mArea: TAtlasSearchArea;
  mFrom: TAtlasSearchPos;
begin
  Result := False;
  if FSession.Last.IsEmpty or not TAtlasIdeSearchEditor.TopView(mView) then
  begin
    Exit;
  end;
  // Über Dateien (#893): mit den Ergebnissen der Suche im Hintergrund.
  if FindLogic.SpansFiles(FSession.Last.Scope) and TAtlasFindSettings.Current.SearchMultiFile then
  begin
    Exit(FAcross.Next(ABackward));
  end;
  // Auswahl gilt nur in der Datei, in der gesucht wurde; in anderen Dateien die ganze Unit.
  FSession.LimitSelectionTo(mView.Buffer.FileName);
  mText := TAtlasEditorBuffer.Text(mView.Buffer);
  mLines := TTextLines.SplitLines(mText);
  mFrom := FollowMarked(mView, mLines, ABackward, AFollowMarked);
  Result := True;
  if StepArea(mText, mLines, mFrom, mArea) then
  begin
    StepIn(mView, mLines, mArea, mFrom, ABackward);
  end;
end;

procedure TAtlasIdeSearchSteps.List(ARenew: Boolean);
var
  mView: IOTAEditView;
  mListed: Boolean;
begin
  if (FSession.Bar = nil) or not TAtlasSettings.Current.SearchResultsInMessages or
    not TAtlasIdeSearchEditor.TopView(mView) then
  begin
    Exit;
  end;
  FSession.SaveHistories;
  Sync(False);
  if FSession.Last.IsEmpty or FSession.Last.Area.IsEmpty or FSession.Bar.HasError then
  begin
    Exit;
  end;
  mListed := True;
  if FindVcsHistory.IsHistory(FSession.Last.Scope) then
  begin
    mListed := FHistory.List(ARenew);
  end
  // Über Dateien (#893): die laufende bzw. fertige Suche auflisten, sonst eine neue beginnen.
  else if not FindLogic.SpansFiles(FSession.Last.Scope) then
  begin
    mListed := ListUnit(mView);
  end
  else if FSession.FilesCurrent then
  begin
    FAcross.List;
  end
  else
  begin
    FAcross.Start(True, nil);
  end;
  // Das Meldungsfenster nimmt beim Zeigen den Fokus; zurück in die Leiste.
  if mListed and (FSession.Bar <> nil) then
  begin
    FSession.Bar.FocusText;
  end;
end;

procedure TAtlasIdeSearchSteps.ListText(const AFileName, AText: string; const AQuery: TAtlasSearchQuery;
  ATabWidth: Integer);
var
  mQuery: TAtlasSearchQuery;
  mArea: TAtlasSearchArea;
begin
  mQuery := AQuery;
  // Bereich neu bestimmen: Der Text kann sich seit dem Festhalten geändert haben.
  if not FindLogic.AreaFor(AText, mQuery.Scope, mQuery.Area.Start, mQuery.Area, mQuery.Level, mArea) then
  begin
    mArea := TAtlasSearchArea.Whole(TTextLines.SplitLines(AText));
  end;
  mQuery.Area := mArea;
  ListArea(AFileName, AText, mQuery, ATabWidth);
end;

function TAtlasIdeSearchSteps.SelectAll: Boolean;
var
  mView: IOTAEditView;
  mCarets: IAtlasMultiCarets;
begin
  Result := False;
  if not TAtlasIdeSearchEditor.TopView(mView) then
  begin
    Exit;
  end;
  // Aus der Leiste gilt ihr Text (wie Enter), nicht eine Markierung im Editor.
  if FSession.BarOpen then
  begin
    FSession.SaveHistories;
    Sync(False);
    if FSession.Bar.HasError then
    begin
      Exit;
    end;
  end;
  if not MarkableCarets(mCarets) then
  begin
    Exit;
  end;
  // Auswahl gilt nur in der Datei, in der gesucht wurde (wie F3); in anderen Dateien die ganze Unit.
  FSession.LimitSelectionTo(mView.Buffer.FileName);
  Result := PlaceAll(mView, mCarets);
end;

end.
