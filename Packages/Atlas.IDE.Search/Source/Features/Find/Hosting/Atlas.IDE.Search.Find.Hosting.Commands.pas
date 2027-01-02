/// <summary>Befehle der Atlas-Suche im Editor: Leiste zeigen, F3, Ersetzen, Markierungen und Aufräumen.</summary>
/// <remarks>
/// Atlas-Suche im Editor (#877, #878):
/// - Show: Suchleiste (Atlas.IDE.Search.Find.Hosting.Bar) am unteren Rand des obersten
///   Editorfensters (alBottom im Eltern-Steuerelement des Editors „Editor“, wie
///   die Brotkrumenleiste oben). Jedes Editorfenster bekommt beim ersten Öffnen
///   seine eigene Leiste. Vorschlag ist die einzeilige Markierung, sonst der
///   Bezeichner am Cursor, sonst die letzte Suche. Bereich ist immer die Unit
///   (mehrzeilige Markierung: Auswahl); ShowInMethod („In Methode suchen“,
///   #877) stellt ihn auf Methode und die Stufe auf die innerste Routine.
///   Sonst gilt Methode nur, wenn der Anwender sie in der Leiste wählt.
/// - Jede Änderung in der Leiste sucht neu: Treffer im Editor gerahmt, Sprung
///   zum nächsten Treffer ab der Stelle, an der die Leiste geöffnet wurde,
///   Zähler „n von m“. Bei Bereich Auswahl und Methode gelten Auswahl und
///   Cursor beim Öffnen; die Auswahl wandert nicht mit den Treffern.
/// - Enter bzw. „In Meldungen“ listet alle Treffer im Reiter „Atlas-Suche“ des
///   Fensters Meldungen (Atlas.IDE.Search.Find.Hosting.MessageList, search.resultsInMessages);
///   dieselbe Suche wird nicht erneut aufgebaut. Der Fokus bleibt in der Leiste.
/// - TryNext (F3/Umschalt+F3, in der Leiste auch Enter/Umschalt+Enter):
///   nächster bzw. voriger Treffer der letzten Suche mit Umlauf (Meldung in
///   der Meldungsansicht), auch bei geschlossener Leiste. Ohne letzte Suche
///   False: die Taste geht weiter (Markierung suchen bzw. „Erneut suchen“ der
///   IDE). Ist ein anderer Text einzeilig markiert als zuletzt gesucht, sucht
///   F3 im Editor nach der Markierung; in der Leiste gilt ihr Text. Bei Bereich Methode und Cursor außerhalb jeder
///   Routine sucht F3 in der ganzen Unit (Meldung).
/// - Esc bzw. × schließt die Leiste, gibt den Fokus an den Editor zurück und
///   beendet die Hervorhebung; F3 sucht weiter mit der letzten Suche.
/// - Solange die Leiste offen ist, prüft ein Takt (Probe): Holt die IDE den
///   Fokus kurz nach dem Klick in die Leiste wieder in den Editor, kommt er
///   einmal zurück; liegt über der Leiste ein anderes Fenster, wird sie nach
///   vorn geholt. Beides steht mit Fensterklasse im Diagnoseprotokoll, ebenso
///   beim ersten Öffnen je Fenster die Lage von Editor und Leiste.
/// Ersetzen, Regex, Verlauf und Bereiche über Dateien (#893):
/// - ShowReplace (Strg+H, search.replace) öffnet die Leiste mit Ersetzen-Zeile,
///   Show ohne. „Ersetzen“ ersetzt den markierten Treffer und springt weiter;
///   steht keiner markiert, springt es nur. „Alle ersetzen“ ersetzt im Bereich:
///   in einer Datei als ein Rückgängig-Schritt (Schreiber der IDE), über Dateien
///   über TAtlasIdeWorkspaceEdit mit dem Änderungsprotokoll (#721). Danach
///   steht „n Ersetzungen in m Dateien“ in der Leiste.
/// - Regex (search.regex): ungültiger Ausdruck färbt das Suchfeld rot und zeigt
///   den Fehlertext; dann wird nichts markiert, gezählt oder ersetzt. Bei
///   offener Ersetzen-Zeile zeigt die Leiste die Vorschau des aktuellen
///   Treffers.
/// - Bereiche „Offene Dateien“, „Projekt“, „Projektgruppe“ (search.multiFile):
///   Der Editor hebt nur die aktive Datei hervor; nach einer kurzen Pause im
///   Tippen sucht TAtlasIdeFileSearch im Hintergrund (Puffer vor Platte), der
///   Zähler zeigt „n Treffer in m Dateien“. Enter bzw. „In Meldungen“ listet
///   die Dateien nach und nach im Reiter „Atlas-Suche“; „Abbrechen“ beendet
///   die Suche. F3 springt über Dateien (aktive Datei mit ihrem aktuellen
///   Text). „Auswählen …“ zeigt die Treffer mit Häkchen im Fenster
///   „Atlas-Suche: Ersetzen“; „Ausgewählte ersetzen“ ändert nur angehakte,
///   schreibgeschützte und seit der Suche geänderte Dateien werden gemeldet und
///   übersprungen. „Alle ersetzen“ sucht vorher neu.
/// - Verlauf (search.history): Such- und Ersetzen-Verlauf in
///   %APPDATA%\Atlas\search-history.json über Neustarts (TAtlasDataFile).
/// Tasten: Strg+F/F3/Umschalt+F3 nur mit search.replaceIdeSearch, Strg+H
/// zusätzlich nur mit search.replace (Atlas.IDE.Base.Commands.Hosting.Bindings), „In
/// Methode suchen“ immer. Nur im Hauptthread.
/// Trefferlisten festhalten (#2292): Knopf „Festhalten“ und keys.searchKeepResults in der Leiste,
/// Befehle KeepResults und ShowKeptResults; „In die Suchleiste“ öffnet die Leiste mit der Suche der Liste
/// (ShowQuery). Verwaltung und Menü in .Keep.
/// Suche im Verlauf (#2289): Bereiche „Verlauf: Unit“ und „Verlauf: Projekt“, Knopf „Zuletzt entfernt“; Lauf und
/// Liste in .VcsHistory.
/// Alle Treffer markieren (#2284): Knopf „Alle markieren“ und keys.searchSelectAll in der Leiste, Befehl SelectAll;
/// stehen die Marken, schließt die Leiste und der Editor hat den Fokus. Gerechnet wird in .Stepping.
/// Aufteilung: Zustand in Atlas.IDE.Search.Find.Hosting.Session, Editorzugriff in .Editor,
/// Rahmen der Treffer in .Painter, Zähler und Vorschau in .Counter, Suche über Dateien in .AcrossFiles,
/// Sync/F3/Liste in .Stepping, Ersetzen in .Replacing, Verlauf in .HistoryFile, Leisten je Editorfenster und Takt in
/// .Bars. TAtlasIdeSearch gehört der Shell, besitzt Sitzung und Teile und bietet die Befehle. Nach der Freigabe
/// erreicht kein Ereignis einer Leiste mehr etwas (IAtlasRequestAlive).</remarks>
unit Atlas.IDE.Search.Find.Hosting.Commands;

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.IDE.Search.Find.Contract,
  Atlas.IDE.Search.Find.Hosting.Bar,
  Atlas.IDE.Search.Find.Hosting.Bars,
  Atlas.IDE.Search.Find.Hosting.Painter,
  Atlas.IDE.Search.Find.Hosting.MessageList,
  Atlas.IDE.Search.Find.Hosting.Session,
  Atlas.IDE.Search.Find.Hosting.AcrossFiles,
  Atlas.IDE.Search.Find.Hosting.VcsHistory,
  Atlas.IDE.Search.Find.Hosting.Stepping,
  Atlas.IDE.Search.Find.Hosting.Replacing,
  Atlas.IDE.Search.Find.Hosting.Keep,
  Atlas.IDE.Search.Find.Hosting.Counter,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Search.Find.Hosting.ReplaceWindow;

type
  /// <summary>Die Atlas-Suche im Editor: Leisten, Befehle und Besitzer aller Teile.</summary>
  TAtlasIdeSearch = class
  private
    // Gilt bis zur Freigabe; Ereignisse der Leisten prüfen sie zuerst.
    FAlive: IAtlasRequestAlive;
    FSession: TAtlasIdeSearchSession;
    FMessages: TAtlasIdeSearchMessages;
    FCounter: TAtlasIdeSearchCounter;
    FAcross: TAtlasIdeSearchAcrossFiles;
    FHistory: TAtlasIdeSearchVcsHistory;
    FSteps: TAtlasIdeSearchSteps;
    FReplacing: TAtlasIdeSearchReplacing;
    FKeep: TAtlasIdeSearchKeep;
    FWindow: TAtlasIdeSearchReplaceWindow;
    FPainter: TAtlasIdeSearchPainter;
    FBars: TAtlasIdeSearchBars;
    /// <summary>Ereignis einer Leiste: nur für die Leiste der laufenden Suche, geschützt.</summary>
    function Guarded(ABar: TAtlasSearchBar; const AProc: TProc): TProc;
    /// <summary>Wie Guarded, für einen Schritt mit Richtung.</summary>
    function GuardedStep(ABar: TAtlasSearchBar; const AStep: TAtlasSearchBarStep): TAtlasSearchBarStep;
    /// <summary>Verbindet Ersetzen, Auswahl, Vorschau und „Abbrechen“ der Leiste ABar.</summary>
    procedure WireReplace(ABar: TAtlasSearchBar);
    /// <summary>Legt die Teile der Suche an; jeder bekommt die Sitzung und die Teile vor ihm.</summary>
    procedure CreateParts;
    /// <summary>Leiste öffnen; APreset nicht leer: diese Suche statt Vorschlag (In die Suchleiste, #2292).</summary>
    procedure Open(AInMethod, AReplace: Boolean; const APreset: TAtlasSearchQuery);
    /// <summary>Alle Treffer als Mehrfachmarken; stehen sie, schließt die Leiste (Fokus in den Editor).</summary>
    procedure MarkAll;
    /// <summary>Verbindet die neue Leiste ABar mit den Teilen der Suche. Eigene Methode: Jede Leiste braucht ihre
    /// eigene gefangene Variable.</summary>
    procedure WireBar(ABar: TAtlasSearchBar);
    /// <summary>Schritt aus der Leiste: speichert den Verlauf und springt zum vorigen oder nächsten Treffer.</summary>
    procedure BarStep(ABackward: Boolean);
  public
    /// <summary>Legt die Teile an, lädt den Verlauf und meldet den Zeichner und das Ersetzen-Fenster an; vorher
    /// UseFindServices.</summary>
    constructor Create;
    /// <summary>Baut die Suche ab: Listen, Dateisuche, Fenster, Leisten und Takt; danach die Teile.</summary>
    destructor Destroy; override;
    /// <summary>search.resultsInMessages aus: Reiter entfernen und Schaltfläche ausblenden.</summary>
    procedure ApplySettings;
    /// <summary>Gibt allen Leisten das neue Thema der IDE.</summary>
    procedure ThemeChanged;
    /// <summary>Suchleiste (Strg+F, Befehl Atlas.Search).</summary>
    procedure Show;
    /// <summary>Suchleiste schließen wie Esc (auch Aktivitätsleisten, #3055); nichts ohne offene Leiste.</summary>
    procedure CloseBar;
    /// <summary>Suchleiste mit Bereich Methode (#877, Befehl Atlas.SearchInMethod).</summary>
    procedure ShowInMethod;
    /// <summary>Suchleiste mit Ersetzen-Zeile (#893, Strg+H, Befehl Atlas.SearchReplace); mit search.replace aus
    /// wie Show.</summary>
    procedure ShowReplace;
    /// <summary>F3/Umschalt+F3: False ohne letzte Atlas-Suche oder ohne Editor.</summary>
    function TryNext(ABackward: Boolean): Boolean;
    /// <summary>Für Palette und Menü: wie TryNext, ohne letzte Suche öffnet sich die Leiste.</summary>
    procedure FindNext;
    /// <summary>Springt zum vorigen Treffer; ohne Treffer öffnet es die Leiste.</summary>
    procedure FindPrevious;
    /// <summary>Schließt die Leiste und entfernt die Markierung der Treffer.</summary>
    procedure ClearHighlights;
    /// <summary>Liste im Reiter „Atlas-Suche“ festhalten (#2292, Befehl Atlas.SearchKeepResults).</summary>
    procedure KeepResults;
    /// <summary>Menü der festgehaltenen Listen (#2292, Befehl Atlas.SearchKeptResults).</summary>
    procedure ShowKeptResults;
    /// <summary>Suchleiste mit AQuery öffnen (In die Suchleiste, #2292).</summary>
    procedure ShowQuery(const AQuery: TAtlasSearchQuery);
    /// <summary>Alle Treffer der letzten Suche als Mehrfachmarken (#2284, Befehl Atlas.SearchSelectAll); ohne
    /// letzte Suche öffnet sich die Leiste.</summary>
    procedure SelectAll;
    /// <summary>Zustand der Suche, etwa für die Plakette der Aktivitätsleisten.</summary>
    property Session: TAtlasIdeSearchSession read FSession;
  end;

implementation

uses
  Atlas.Text.Lines,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Search.Find.Hosting.HistoryFile,
  Atlas.IDE.Search.Find.Hosting.Editor,
  Atlas.IDE.Search.Find.Hosting.Settings,
  Atlas.ToolsApi.Editor.Windows,
  Atlas.IDE.Search.Find.Hosting.Services;

{ TAtlasIdeSearch }

constructor TAtlasIdeSearch.Create;
var
  mHistories: TAtlasIdeSearchHistories;
begin
  inherited Create;
  FAlive := TAtlasRequestAlive.Create;
  mHistories := TAtlasIdeSearchHistories.Create(TAtlasFindSettings.Current.SearchHistory);
  FSession := TAtlasIdeSearchSession.Create(mHistories);
  mHistories.Load;
  // Vor dem Laden des Desktops anmelden, sonst verliert das angedockte Fenster seinen Platz.
  FWindow := TAtlasIdeSearchReplaceWindow.Create;
  CreateParts;
  FPainter := TAtlasIdeSearchPainter.Create(FSession);
  FBars := TAtlasIdeSearchBars.Create(FSession,
    procedure(ABar: TAtlasSearchBar)
    begin
      WireBar(ABar);
    end);
end;

destructor TAtlasIdeSearch.Destroy;
begin
  if FAlive <> nil then
  begin
    FAlive.Kill;
  end;
  FreeAndNil(FPainter);
  // Festgehaltene Listen verschwinden mit der Suche (Regel 3).
  FreeAndNil(FKeep);
  // Erst die Suche über Dateien beenden (wartet auf den Thread), dann die Leisten, zuletzt das Fenster.
  if FAcross <> nil then
  begin
    FAcross.Drop;
  end;
  if FHistory <> nil then
  begin
    FHistory.Release;
  end;
  // Treffer in Formulardateien (#2291) und Commits (#2289) sind Meldungen dieses Moduls: nicht über das Abmelden
  // hinaus (Regel 3).
  if FMessages <> nil then
  begin
    FMessages.Clear;
  end;
  FreeAndNil(FBars);
  if FSession <> nil then
  begin
    FSession.Bar := nil;
    FSession.SaveHistories;
  end;
  // Die Teile rückwärts: Jeder kennt nur die vor ihm angelegten.
  FreeAndNil(FReplacing);
  FreeAndNil(FSteps);
  FreeAndNil(FHistory);
  FreeAndNil(FAcross);
  FreeAndNil(FWindow);
  FreeAndNil(FCounter);
  FreeAndNil(FMessages);
  FreeAndNil(FSession);
  inherited Destroy;
end;

procedure TAtlasIdeSearch.CreateParts;
begin
  FMessages := TAtlasIdeSearchMessages.Create(FSession);
  FCounter := TAtlasIdeSearchCounter.Create(FSession);
  FAcross := TAtlasIdeSearchAcrossFiles.Create(FSession, FMessages, FCounter, FWindow);
  FHistory := TAtlasIdeSearchVcsHistory.Create(FSession, FMessages, FCounter);
  FSteps := TAtlasIdeSearchSteps.Create(FSession, FMessages, FCounter, FAcross, FHistory);
  FReplacing := TAtlasIdeSearchReplacing.Create(FSession, FCounter, FAcross, FSteps, FWindow);
  // Eigene anonyme Methode: ShowQuery nimmt const, TProc<T> nicht (E2010).
  FKeep := TAtlasIdeSearchKeep.Create(FSession, FMessages, FAcross, FHistory, FSteps,
    procedure(AQuery: TAtlasSearchQuery)
    begin
      ShowQuery(AQuery);
    end);
end;

function TAtlasIdeSearch.Guarded(ABar: TAtlasSearchBar; const AProc: TProc): TProc;
var
  mAlive: IAtlasRequestAlive;
begin
  mAlive := FAlive;
  Result :=
    procedure
    begin
      if mAlive.Alive and (ABar = FSession.Bar) then
      begin
        TAtlasGuard.Run(TAtlasFeature.Search, AProc);
      end;
    end;
end;

function TAtlasIdeSearch.GuardedStep(ABar: TAtlasSearchBar; const AStep: TAtlasSearchBarStep): TAtlasSearchBarStep;
var
  mAlive: IAtlasRequestAlive;
begin
  mAlive := FAlive;
  Result :=
    procedure(ABackward: Boolean)
    begin
      if mAlive.Alive and (ABar = FSession.Bar) then
      begin
        TAtlasGuard.Run(TAtlasFeature.Search,
          procedure
          begin
            AStep(ABackward);
          end);
      end;
    end;
end;

procedure TAtlasIdeSearch.Open(AInMethod, AReplace: Boolean; const APreset: TAtlasSearchQuery);
var
  mView: IOTAEditView;
  mEditors: INTAEditorServices;
  mBar: TAtlasSearchBar;
  mText: string;
  mLines: TArray<string>;
  mCursor: TAtlasSearchPos;
  mSelection: TAtlasSearchArea;
  mHasSelection: Boolean;
  mQuery: TAtlasSearchQuery;
begin
  mBar := nil;
  if TAtlasIdeSearchEditor.TopView(mView) and Supports(BorlandIDEServices, INTAEditorServices, mEditors) then
  begin
    mBar := FBars.BarFor(mEditors.TopEditWindow);
  end;
  if mBar = nil then
  begin
    Exit;
  end;
  mText := TAtlasEditorBuffer.Text(mView.Buffer);
  mLines := TTextLines.SplitLines(mText);
  mCursor := TAtlasIdeSearchEditor.CursorOf(mView, mLines);
  mHasSelection := TAtlasIdeSearchEditor.SelectionOf(mView, mLines, mSelection);
  // Bereich Unit; Methode nur mit „In Methode suchen“, mehrzeilige Markierung als Auswahl.
  mQuery := FindLogic.StartQuery(FSession.Last,
    FindLogic.BarProposal(TAtlasIdeSearchEditor.LineSelection(mLines, mSelection, mHasSelection), mLines,
    mCursor, FSession.Last.Text), FindLogic.BarAsSelection(mHasSelection, mSelection), AInMethod);
  if not APreset.IsEmpty then
  begin
    mQuery := TAtlasIdeSearchSession.PresetFor(APreset, mView.Buffer.FileName);
  end;
  // Ursprung der Suche: Anfang einer Markierung, sonst der Cursor.
  FSession.Origin := FindLogic.BarOrigin(mCursor, mHasSelection, mSelection);
  FSession.Selection := mSelection;
  FSession.FileName := mView.Buffer.FileName;
  // Eine andere Leiste (anderes Editorfenster) beenden.
  if (FSession.Bar <> nil) and (FSession.Bar <> mBar) then
  begin
    FSession.Bar.Visible := False;
  end;
  FSession.Bar := mBar;
  TAtlasIdeSearchBars.ApplyOptions(mBar);
  // Vorgabe der Masken (#2287): nur ins leere Feld.
  mBar.SetDefaultMasks(TAtlasFindSettings.Current.SearchFileMasksDefault);
  // Strg+H mit, Strg+F ohne Ersetzen-Zeile.
  mBar.ReplaceShown := AReplace;
  mBar.Prepare(mQuery, FindLogic.BarLevels(mText, mCursor), mHasSelection);
  FBars.ShowPrepared(mBar);
  // Hervorheben und zählen, ohne zu springen: Der Vorschlag steht meist schon am Cursor.
  FSteps.Sync(False);
end;

procedure TAtlasIdeSearch.MarkAll;
begin
  if FSteps.SelectAll and FSession.BarOpen then
  begin
    CloseBar;
  end;
end;

procedure TAtlasIdeSearch.WireReplace(ABar: TAtlasSearchBar);
begin
  ABar.Events.OnReplace := Guarded(ABar,
    procedure
    begin
      FReplacing.Replace;
    end);
  ABar.Events.OnReplaceAll := Guarded(ABar,
    procedure
    begin
      FReplacing.ReplaceAll;
    end);
  ABar.Events.OnChoose := Guarded(ABar,
    procedure
    begin
      FReplacing.Choose;
    end);
  ABar.Events.OnCancel := Guarded(ABar,
    procedure
    begin
      FReplacing.Cancel;
      FHistory.Cancel;
    end);
  ABar.Events.OnReplaceShown := Guarded(ABar,
    procedure
    begin
      FReplacing.ShowPreview;
    end);
end;

procedure TAtlasIdeSearch.WireBar(ABar: TAtlasSearchBar);
begin
  ABar.Events.OnQueryChanged := Guarded(ABar,
    procedure
    begin
      FSteps.Sync(True);
    end);
  ABar.Events.OnStep := GuardedStep(ABar,
    procedure(ABackward: Boolean)
    begin
      BarStep(ABackward);
    end);
  ABar.Events.OnList := Guarded(ABar,
    procedure
    begin
      FSteps.List(False);
    end);
  ABar.Events.OnListAgain := Guarded(ABar,
    procedure
    begin
      FSteps.List(True);
    end);
  ABar.Events.OnSelectAll := Guarded(ABar, MarkAll);
  ABar.Events.OnKeep := Guarded(ABar,
    procedure
    begin
      FKeep.KeepCurrent;
    end);
  ABar.Events.OnClose := Guarded(ABar, CloseBar);
  ABar.Events.OnLastRemoved := Guarded(ABar,
    procedure
    begin
      FHistory.ShowLastRemoved;
    end);
  WireReplace(ABar);
end;

procedure TAtlasIdeSearch.BarStep(ABackward: Boolean);
begin
  FSession.SaveHistories;
  FSteps.Sync(False);
  FSteps.TryNext(ABackward, False);
end;

procedure TAtlasIdeSearch.CloseBar;
var
  mBar: TAtlasSearchBar;
begin
  mBar := FSession.Bar;
  if mBar = nil then
  begin
    Exit;
  end;
  FBars.StopProbe;
  FSession.SaveHistories;
  FAcross.StopTimer;
  // Eine laufende Suche über Dateien endet mit der Leiste; fertige Ergebnisse bleiben für F3.
  if FAcross.Search.Running then
  begin
    FAcross.Drop;
  end;
  FHistory.Drop;
  mBar.Visible := False;
  FSession.Highlight := False;
  FSession.Repaint;
  TAtlasIdeEditorWindows.FocusEditor(mBar);
end;

procedure TAtlasIdeSearch.ApplySettings;
var
  mListed: Boolean;
begin
  mListed := TAtlasSettings.Current.SearchResultsInMessages;
  // Vor dem Leeren der Meldungen: Ein laufender Lauf schreibt noch „Angehalten“.
  if not TAtlasFindSettings.Current.SearchHistoryVcs or not mListed then
  begin
    FHistory.Release;
  end;
  if not mListed then
  begin
    FMessages.Clear;
    FSession.ListedKey := '';
  end;
  // Verlauf kürzen; 0 = aus (#893).
  FSession.Histories.SetCapacity(TAtlasFindSettings.Current.SearchHistory);
  FSession.SaveHistories;
  // Ohne Bereiche über Dateien bzw. ohne Ersetzen: laufende Suche und Fenster weg.
  if not TAtlasFindSettings.Current.SearchMultiFile or not TAtlasSettings.Current.SearchReplace then
  begin
    FWindow.Hide;
  end;
  if not TAtlasFindSettings.Current.SearchMultiFile then
  begin
    FAcross.Drop;
  end;
  // search.keptResults verkleinert oder aus (#2292).
  FKeep.ApplySettings;
  // search.valueSystemColors kann sich geändert haben (#2607): Antworten des Servers neu holen.
  if FindValues <> nil then
  begin
    FindValues.Clear;
  end;
  FBars.ApplySettings;
end;

procedure TAtlasIdeSearch.ThemeChanged;
begin
  FBars.ApplyTheme;
  FWindow.ApplyTheme;
end;

procedure TAtlasIdeSearch.Show;
begin
  FBars.Enable;
  Open(False, False, Default(TAtlasSearchQuery));
end;

procedure TAtlasIdeSearch.ShowInMethod;
begin
  FBars.Enable;
  Open(True, False, Default(TAtlasSearchQuery));
end;

procedure TAtlasIdeSearch.ShowReplace;
begin
  FBars.Enable;
  Open(False, TAtlasSettings.Current.SearchReplace, Default(TAtlasSearchQuery));
end;

procedure TAtlasIdeSearch.ShowQuery(const AQuery: TAtlasSearchQuery);
begin
  FBars.Enable;
  Open(False, False, AQuery);
end;

procedure TAtlasIdeSearch.KeepResults;
begin
  FKeep.KeepCurrent;
end;

procedure TAtlasIdeSearch.ShowKeptResults;
begin
  FKeep.ShowMenu;
end;

function TAtlasIdeSearch.TryNext(ABackward: Boolean): Boolean;
begin
  Result := FSteps.TryNext(ABackward, True);
end;

procedure TAtlasIdeSearch.FindNext;
begin
  if not TryNext(False) then
  begin
    Show;
  end;
end;

procedure TAtlasIdeSearch.FindPrevious;
begin
  if not TryNext(True) then
  begin
    Show;
  end;
end;

procedure TAtlasIdeSearch.ClearHighlights;
begin
  if FSession.BarOpen then
  begin
    CloseBar;
  end
  else
  begin
    FSession.Highlight := False;
    FSession.Repaint;
  end;
end;

procedure TAtlasIdeSearch.SelectAll;
begin
  if FSession.Last.IsEmpty and not FSession.BarOpen then
  begin
    Show;
    Exit;
  end;
  MarkAll;
end;

end.
