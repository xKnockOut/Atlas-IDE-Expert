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
/// - Anlegen je Editorfenster (auf Abruf, EnsureFor), Wächter, Freigabe nach
///   der Sperre durch die IDE und Abbau übernimmt TAtlasEditorBarHost (#1248).
///   Die Leisten sind verborgen, bis Show sie öffnet; deshalb kein Guard.
/// Trefferlisten festhalten (#2292): Knopf „Festhalten“ und keys.searchKeepResults in der Leiste,
/// Befehle KeepResults und ShowKeptResults; „In die Suchleiste“ öffnet die Leiste mit der Suche der Liste
/// (ShowQuery). Verwaltung und Menü in .Keep.
/// Suche im Verlauf (#2289): Bereiche „Verlauf: Unit“ und „Verlauf: Projekt“, Knopf „Zuletzt entfernt“; Lauf und
/// Liste in .VcsHistory.
/// Alle Treffer markieren (#2284): Knopf „Alle markieren“ und keys.searchSelectAll in der Leiste, Befehl SelectAll;
/// stehen die Marken, schließt die Leiste und der Editor hat den Fokus. Gerechnet wird in .Stepping.
/// Aufteilung: Zustand in Atlas.IDE.Search.Find.Hosting.Session, Editorzugriff in .Editor,
/// Rahmen der Treffer in .Painter, Zähler und Vorschau in .Counter, Suche über Dateien in .AcrossFiles,
/// Sync/F3/Liste in .Stepping, Ersetzen in .Replacing, Verlauf in .HistoryFile. Diese Unit hält die Leisten,
/// den Takt und die Befehle.</remarks>
unit Atlas.IDE.Search.Find.Hosting.Commands;

interface

uses
  System.SysUtils,
  System.Classes,
  Winapi.Windows,
  Vcl.Controls,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.IDE.Search.Find.Contract,
  Atlas.IDE.Search.Find.Hosting.Bar,
  Atlas.ToolsApi.EditorBars.Host,
  Atlas.IDE.Search.Find.Hosting.Painter;

type
  TAtlasIdeSearch = class
  private type
    /// <summary>Besitzer der Takte bei offener Leiste.</summary>
    TProbeOwner = class(TComponent)
    public
      /// <summary>Zeitgeber der Prüfung: ruft Probe geschützt auf.</summary>
      procedure Tick(Sender: TObject);
      /// <summary>Zeitgeber der Suche über Dateien: ruft den Takt der Dateisuche auf.</summary>
      procedure FilesTick(Sender: TObject);
    end;
  private class var
    FPainter: TAtlasIdeSearchPainter;
    FHost: TAtlasEditorBarHost;
    FProbeOwner: TProbeOwner;
    // Takt bei offener Leiste: Fokus und Fenster unter der Maus (Probe).
    FProbe: TTimer;
    FProbed: HWND;
    FEntered: TWinControl;
    FEnteredAt: UInt64;
  private
    /// <summary>Legt die Zeitgeber für Prüfung und Dateisuche an, falls sie fehlen.</summary>
    class procedure CreateTimers; static;
    /// <summary>Leiste öffnen; APreset nicht leer: diese Suche statt Vorschlag (In die Suchleiste, #2292).</summary>
    class procedure Open(AInMethod, AReplace: Boolean; const APreset: TAtlasSearchQuery); static;
    /// <summary>Schaltfläche und Taste „Festhalten“ einer Leiste nach den Einstellungen.</summary>
    class procedure ApplyKeep(ABar: TAtlasSearchBar); static;
    /// <summary>Alle Treffer als Mehrfachmarken; stehen sie, schließt die Leiste (Fokus in den Editor).</summary>
    class procedure MarkAll; static;
    /// <summary>Freigaben der Leiste aus den aktuellen Einstellungen.</summary>
    class function Features: TAtlasSearchBarFeatures; static;
    /// <summary>Leiste des Editorfensters AWindow; legt sie beim ersten Mal an.</summary>
    class function BarFor(const AWindow: INTAEditWindow): TAtlasSearchBar; static;
    class function ControlEntered(ABar: TAtlasSearchBar): TProc<TWinControl>; static;
    class function CreateBar: TAtlasSearchBar; static;
    /// <summary>Hängt ABar unten in AParent ein, wenn sie dort noch nicht steht.</summary>
    class procedure Place(ABar: TAtlasSearchBar; AParent: TWinControl); static;
    /// <summary>Eine Leiste wurde entfernt: vergisst sie als aktuelle Leiste und hält die Prüfung an.</summary>
    class procedure Removed(ABar: TControl); static;
    /// <summary>Gibt ABar das Thema der IDE.</summary>
    class procedure ThemeBar(ABar: TAtlasSearchBar); static;
    /// <summary>Schritt aus der Leiste: speichert den Verlauf und springt zum vorigen oder nächsten Treffer.</summary>
    class procedure BarStep(ABackward: Boolean); static;
    /// <summary>Prüft regelmäßig die offene Leiste: Freigaben, Fokus und Wechsel des Editors.</summary>
    class procedure Probe; static;
    /// <summary>Kurz nach dem Klick in die Leiste wieder im Editor: Die IDE hat den Fokus zurückgeholt; einmal
    /// zurück.</summary>
    class procedure RestoreFocus(ABar: TAtlasSearchBar); static;
    /// <summary>Von der IDE gesperrte Leisten wieder freigeben (Projektwechsel).</summary>
    class procedure EnableBars; static;
    class procedure LogLayout(ABar: TAtlasSearchBar); static;
    /// <summary>Hält die Prüfung an und vergisst den gemerkten Stand.</summary>
    class procedure StopProbe; static;
  public
    /// <summary>Zeichner anmelden; AMessage schreibt eine Zeile in die Meldungsansicht.</summary>
    class procedure Install(const AMessage: TProc<string>); static;
    /// <summary>Baut die Suche beim Entladen ab: Listen, Dateisuche, Fenster, Leisten und Zeitgeber.</summary>
    class procedure Uninstall; static;
    /// <summary>search.resultsInMessages aus: Reiter entfernen und Schaltfläche ausblenden.</summary>
    class procedure ApplySettings; static;
    /// <summary>Gibt allen Leisten das neue Thema der IDE.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Suchleiste (Strg+F, Befehl Atlas.Search).</summary>
    class procedure Show; static;
    /// <summary>Suchleiste schließen wie Esc (auch Aktivitätsleisten, #3055); nichts ohne offene Leiste.</summary>
    class procedure CloseBar; static;
    /// <summary>Suchleiste mit Bereich Methode (#877, Befehl Atlas.SearchInMethod).</summary>
    class procedure ShowInMethod; static;
    /// <summary>Suchleiste mit Ersetzen-Zeile (#893, Strg+H, Befehl Atlas.SearchReplace); mit search.replace aus
    /// wie Show.</summary>
    class procedure ShowReplace; static;
    /// <summary>F3/Umschalt+F3: False ohne letzte Atlas-Suche oder ohne Editor.</summary>
    class function TryNext(ABackward: Boolean): Boolean; static;
    /// <summary>Für Palette und Menü: wie TryNext, ohne letzte Suche öffnet sich die Leiste.</summary>
    class procedure FindNext; static;
    /// <summary>Springt zum vorigen Treffer; ohne Treffer öffnet es die Leiste.</summary>
    class procedure FindPrevious; static;
    /// <summary>Schließt die Leiste und entfernt die Markierung der Treffer.</summary>
    class procedure ClearHighlights; static;
    /// <summary>Liste im Reiter „Atlas-Suche“ festhalten (#2292, Befehl Atlas.SearchKeepResults).</summary>
    class procedure KeepResults; static;
    /// <summary>Menü der festgehaltenen Listen (#2292, Befehl Atlas.SearchKeptResults).</summary>
    class procedure ShowKeptResults; static;
    /// <summary>Suchleiste mit AQuery öffnen (In die Suchleiste, #2292).</summary>
    class procedure ShowQuery(const AQuery: TAtlasSearchQuery); static;
    /// <summary>Alle Treffer der letzten Suche als Mehrfachmarken (#2284, Befehl Atlas.SearchSelectAll); ohne
    /// letzte Suche öffnet sich die Leiste.</summary>
    class procedure SelectAll; static;
  end;

implementation

uses
  Vcl.Forms,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Text.Lines,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Windows.DockWindow,
  Atlas.IDE.Search.Find.Hosting.MessageList,
  Atlas.IDE.Search.Find.Hosting.FileSearch,
  Atlas.IDE.Search.Find.Hosting.ReplaceWindow,
  Atlas.IDE.Search.Find.Hosting.HistoryFile,
  Atlas.IDE.Search.Find.Hosting.Editor,
  Atlas.IDE.Search.Find.Hosting.Session,
  Atlas.IDE.Search.Find.Hosting.AcrossFiles,
  Atlas.IDE.Search.Find.Hosting.Settings,
  Atlas.IDE.Search.Find.Hosting.VcsHistory,
  Atlas.IDE.Search.Find.Hosting.Stepping,
  Atlas.IDE.Search.Find.Hosting.Replacing,
  Atlas.IDE.Search.Find.Hosting.Keep,
  Atlas.ToolsApi.Editor.Windows,
  Atlas.IDE.Search.Find.Hosting.Services;

const
  // Takt bei offener Leiste und Frist, in der ein Fokusverlust nach dem Klick als zurückgeholt gilt.
  cProbeMs = 100;
  // Pause im Tippen, nach der die Suche über Dateien beginnt (#893).
  cFilesDelayMs = 400;

/// <summary>Alle markieren (#2284): Knopf und Taste nach search.selectAll und keys.searchSelectAll.</summary>
procedure ApplySelectAll(ABar: TAtlasSearchBar);
begin
  ABar.Parts.SelectAllButton.Visible := TAtlasSettings.Current.SearchSelectAll;
  ABar.Parts.SelectAllButton.Tag := Word(TAtlasSettings.Current.SearchSelectAllKey);
end;

/// <summary>Ereignis einer Leiste: nur für die Leiste der laufenden Suche, geschützt.</summary>
function Guarded(ABar: TAtlasSearchBar; const AProc: TProc): TProc;
begin
  Result :=
    procedure
    begin
      if ABar = TAtlasIdeSearchSession.Bar then
      begin
        TAtlasGuard.Run(TAtlasFeature.Search, AProc);
      end;
    end;
end;

function GuardedStep(ABar: TAtlasSearchBar; const AStep: TAtlasSearchBarStep): TAtlasSearchBarStep;
begin
  Result :=
    procedure(ABackward: Boolean)
    begin
      if ABar = TAtlasIdeSearchSession.Bar then
      begin
        TAtlasGuard.Run(TAtlasFeature.Search,
          procedure
          begin
            AStep(ABackward);
          end);
      end;
    end;
end;

function WindowName(AWindow: HWND): string;
const
  cNoWindow = 'kein Fenster';
var
  mWindowClass: array[0..255] of Char;
  mControl: TWinControl;
begin
  if AWindow = 0 then
  begin
    Exit(cNoWindow);
  end;
  mWindowClass[0] := #0;
  GetClassName(AWindow, mWindowClass, Length(mWindowClass));
  Result := string(mWindowClass);
  mControl := FindControl(AWindow);
  if mControl <> nil then
  begin
    Result := Result + ', ' + mControl.ClassName + ' ' + mControl.Name;
  end;
end;

{ TAtlasIdeSearch.TProbeOwner }

procedure TAtlasIdeSearch.TProbeOwner.Tick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Search, TAtlasIdeSearch.Probe);
end;

procedure TAtlasIdeSearch.TProbeOwner.FilesTick(Sender: TObject);
begin
  TAtlasIdeSearchAcrossFiles.Tick;
end;

{ TAtlasIdeSearch }

class procedure TAtlasIdeSearch.CreateTimers;
begin
  if FProbeOwner = nil then
  begin
    FProbeOwner := TProbeOwner.Create(nil);
  end;
  if FProbe = nil then
  begin
    FProbe := TTimer.Create(FProbeOwner);
    FProbe.Enabled := False;
    FProbe.Interval := cProbeMs;
    FProbe.OnTimer := FProbeOwner.Tick;
  end;
  if TAtlasIdeSearchSession.Files.Timer = nil then
  begin
    TAtlasIdeSearchSession.Files.Timer := TTimer.Create(FProbeOwner);
    TAtlasIdeSearchSession.Files.Timer.Enabled := False;
    TAtlasIdeSearchSession.Files.Timer.Interval := cFilesDelayMs;
    TAtlasIdeSearchSession.Files.Timer.OnTimer := FProbeOwner.FilesTick;
  end;
end;

/// <summary>Abfrage einer festgehaltenen Liste (#2292) für den Editor mit AFileName: Eine Auswahl gilt nur in ihrer
/// Datei, sonst die ganze Unit.</summary>
function PresetFor(const APreset: TAtlasSearchQuery; const AFileName: string): TAtlasSearchQuery;
begin
  Result := APreset;
  if (Result.Scope = TAtlasSearchScope.Selection) and not SameText(Result.FileName, AFileName) then
  begin
    Result.Scope := TAtlasSearchScope.UnitFile;
  end;
  Result.FileName := AFileName;
end;

/// <summary>Vorbereitete Leiste zeigen, nach vorn holen, Fokus ins Suchfeld und den Takt starten.</summary>
procedure ShowPrepared(ABar: TAtlasSearchBar);
begin
  ABar.Visible := True;
  // Vor alle Geschwister: Kein Fenster der IDE soll über der Leiste liegen.
  ABar.BringToFront;
  // Das Editorpanel ordnete beim ersten Einhängen nicht neu: Die Leiste stand über 90 px leerer Fläche statt
  // ganz unten (erstes Strg+F wirkte zu hoch).
  if ABar.Parent <> nil then
  begin
    ABar.Parent.Realign;
  end;
  TAtlasIdeSearch.LogLayout(ABar);
  ABar.FocusText;
  TAtlasIdeSearch.FProbed := 0;
  TAtlasIdeSearch.FEntered := nil;
  if TAtlasIdeSearch.FProbe <> nil then
  begin
    TAtlasIdeSearch.FProbe.Enabled := True;
  end;
end;

class procedure TAtlasIdeSearch.Open(AInMethod, AReplace: Boolean; const APreset: TAtlasSearchQuery);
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
    mBar := BarFor(mEditors.TopEditWindow);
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
  mQuery := FindLogic.StartQuery(TAtlasIdeSearchSession.Last,
    FindLogic.BarProposal(TAtlasIdeSearchEditor.LineSelection(mLines, mSelection, mHasSelection), mLines,
    mCursor, TAtlasIdeSearchSession.Last.Text), FindLogic.BarAsSelection(mHasSelection, mSelection),
    AInMethod);
  if not APreset.IsEmpty then
  begin
    mQuery := PresetFor(APreset, mView.Buffer.FileName);
  end;
  // Ursprung der Suche: Anfang einer Markierung, sonst der Cursor.
  TAtlasIdeSearchSession.Origin := FindLogic.BarOrigin(mCursor, mHasSelection, mSelection);
  TAtlasIdeSearchSession.Selection := mSelection;
  TAtlasIdeSearchSession.FileName := mView.Buffer.FileName;
  // Eine andere Leiste (anderes Editorfenster) beenden.
  if (TAtlasIdeSearchSession.Bar <> nil) and (TAtlasIdeSearchSession.Bar <> mBar) then
  begin
    TAtlasIdeSearchSession.Bar.Visible := False;
  end;
  TAtlasIdeSearchSession.Bar := mBar;
  mBar.SetListVisible(TAtlasSettings.Current.SearchResultsInMessages);
  ApplyKeep(mBar);
  ApplySelectAll(mBar);
  mBar.Features := Features;
  // Vorgabe der Masken (#2287): nur ins leere Feld.
  mBar.SetDefaultMasks(TAtlasFindSettings.Current.SearchFileMasksDefault);
  // Strg+H mit, Strg+F ohne Ersetzen-Zeile.
  mBar.ReplaceShown := AReplace;
  mBar.Prepare(mQuery, FindLogic.BarLevels(mText, mCursor), mHasSelection);
  ShowPrepared(mBar);
  // Hervorheben und zählen, ohne zu springen: Der Vorschlag steht meist schon am Cursor.
  TAtlasIdeSearchSteps.Sync(False);
end;

class procedure TAtlasIdeSearch.MarkAll;
begin
  if TAtlasIdeSearchSteps.SelectAll and TAtlasIdeSearchSession.BarOpen then
  begin
    CloseBar;
  end;
end;

class procedure TAtlasIdeSearch.ApplyKeep(ABar: TAtlasSearchBar);
begin
  // Festhalten (#2292): Schaltfläche und Taste.
  ABar.Parts.KeepButton.Visible := TAtlasIdeSearchKeep.Enabled;
  ABar.Parts.KeepButton.Tag := Word(TAtlasSettings.Current.SearchKeepResultsKey);
end;

class function TAtlasIdeSearch.Features: TAtlasSearchBarFeatures;
var
  mFind: TAtlasFindValues;
begin
  mFind := TAtlasFindSettings.Current;
  Result := TAtlasSearchBarFeatures.Create(TAtlasSettings.Current.SearchReplace, mFind.SearchRegex,
    mFind.SearchMultiFile, mFind.SearchFileMasks);
  Result.PreserveCase := mFind.SearchPreserveCase;
  Result.Value := mFind.SearchValue;
  // Die Commits stehen nur im Reiter „Atlas-Suche“ (#2289).
  Result.VcsHistory := mFind.SearchHistoryVcs and TAtlasSettings.Current.SearchResultsInMessages;
  Result.RegexSnippets := mFind.SearchRegexSnippets;
end;

class function TAtlasIdeSearch.BarFor(const AWindow: INTAEditWindow): TAtlasSearchBar;
begin
  Result := nil;
  if FHost <> nil then
  begin
    Result := TAtlasSearchBar(FHost.EnsureFor(AWindow));
  end;
end;

/// <summary>Eigene Methode: Jede Leiste braucht ihre eigene gefangene Variable.</summary>
class function TAtlasIdeSearch.ControlEntered(ABar: TAtlasSearchBar): TProc<TWinControl>;
begin
  Result :=
    procedure(AControl: TWinControl)
    begin
      if ABar = TAtlasIdeSearchSession.Bar then
      begin
        FEntered := AControl;
        FEnteredAt := TThread.GetTickCount64;
      end;
    end;
end;

/// <summary>Verbindet Ersetzen, Auswahl, Vorschau und „Abbrechen“ der Leiste ABar.</summary>
procedure WireReplace(ABar: TAtlasSearchBar);
begin
  ABar.Events.OnReplace := Guarded(ABar,
    procedure
    begin
      TAtlasIdeSearchReplacing.Replace;
    end);
  ABar.Events.OnReplaceAll := Guarded(ABar,
    procedure
    begin
      TAtlasIdeSearchReplacing.ReplaceAll;
    end);
  ABar.Events.OnChoose := Guarded(ABar,
    procedure
    begin
      TAtlasIdeSearchReplacing.Choose;
    end);
  ABar.Events.OnCancel := Guarded(ABar,
    procedure
    begin
      TAtlasIdeSearchReplacing.Cancel;
      TAtlasIdeSearchVcsHistory.Cancel;
    end);
  ABar.Events.OnReplaceShown := Guarded(ABar,
    procedure
    begin
      TAtlasIdeSearchReplacing.ShowPreview;
    end);
end;

/// <summary>Eigene Methode: Jede Leiste braucht ihre eigene gefangene Variable.</summary>
class function TAtlasIdeSearch.CreateBar: TAtlasSearchBar;
var
  mBar: TAtlasSearchBar;
begin
  mBar := TAtlasSearchBar.Create(nil);
  Result := mBar;
  mBar.Visible := False;
  mBar.Events.OnQueryChanged := Guarded(mBar,
    procedure
    begin
      TAtlasIdeSearchSteps.Sync(True);
    end);
  mBar.Events.OnStep := GuardedStep(mBar,
    procedure(ABackward: Boolean)
    begin
      BarStep(ABackward);
    end);
  mBar.Events.OnList := Guarded(mBar,
    procedure
    begin
      TAtlasIdeSearchSteps.List;
    end);
  mBar.Events.OnSelectAll := Guarded(mBar, MarkAll);
  mBar.Events.OnKeep := Guarded(mBar,
    procedure
    begin
      TAtlasIdeSearchKeep.KeepCurrent;
    end);
  mBar.Events.OnClose := Guarded(mBar, CloseBar);
  mBar.Events.OnLastRemoved := Guarded(mBar,
    procedure
    begin
      TAtlasIdeSearchVcsHistory.ShowLastRemoved;
    end);
  WireReplace(mBar);
  mBar.Events.OnControlEnter := ControlEntered(mBar);
  // Verlauf und Teile nach den Einstellungen (#893); Platz und Farben setzt Place über den Host (#1248).
  mBar.SetHistories(TAtlasIdeSearchSession.Histories.Search, TAtlasIdeSearchSession.Histories.Replace,
    TAtlasIdeSearchSession.Histories.Masks);
  mBar.Features := Features;
end;

class procedure TAtlasIdeSearch.Place(ABar: TAtlasSearchBar; AParent: TWinControl);
begin
  if ABar.Parent = AParent then
  begin
    Exit;
  end;
  // Unter dem Editor: zuerst ganz unten einhängen, dann unten ausrichten.
  ABar.Top := AParent.ClientHeight;
  ABar.Align := alBottom;
  ABar.Parent := AParent;
  ThemeBar(ABar);
end;

class procedure TAtlasIdeSearch.Removed(ABar: TControl);
begin
  if TAtlasIdeSearchSession.Bar = ABar then
  begin
    TAtlasIdeSearchSession.Bar := nil;
    StopProbe;
  end;
end;

class procedure TAtlasIdeSearch.ThemeBar(ABar: TAtlasSearchBar);
begin
  TAtlasIdeDockWindow.ApplyIdeTheme(ABar);
end;

class procedure TAtlasIdeSearch.BarStep(ABackward: Boolean);
begin
  TAtlasIdeSearchSession.SaveHistories;
  TAtlasIdeSearchSteps.Sync(False);
  TAtlasIdeSearchSteps.TryNext(ABackward, False);
end;

class procedure TAtlasIdeSearch.CloseBar;
var
  mBar: TAtlasSearchBar;
begin
  mBar := TAtlasIdeSearchSession.Bar;
  if mBar = nil then
  begin
    Exit;
  end;
  StopProbe;
  TAtlasIdeSearchSession.SaveHistories;
  if TAtlasIdeSearchSession.Files.Timer <> nil then
  begin
    TAtlasIdeSearchSession.Files.Timer.Enabled := False;
  end;
  // Eine laufende Suche über Dateien endet mit der Leiste; fertige Ergebnisse bleiben für F3.
  if TAtlasIdeFileSearch.Running then
  begin
    TAtlasIdeSearchAcrossFiles.Drop;
  end;
  TAtlasIdeSearchVcsHistory.Drop;
  mBar.Visible := False;
  TAtlasIdeSearchSession.Highlight := False;
  TAtlasIdeSearchSession.Repaint;
  TAtlasIdeEditorWindows.FocusEditor(mBar);
end;

class procedure TAtlasIdeSearch.Probe;
var
  mBar: TAtlasSearchBar;
  mCursor: TPoint;
  mWindow: HWND;
begin
  EnableBars;
  mBar := TAtlasIdeSearchSession.Bar;
  if (mBar = nil) or not mBar.HandleAllocated or not mBar.Showing then
  begin
    Exit;
  end;
  RestoreFocus(mBar);
  // Liegt über der Leiste ein anderes Fenster, bekommt sie keine Klicks: protokollieren, nach vorn holen.
  if not GetCursorPos(mCursor) or not PtInRect(mBar.ClientRect, mBar.ScreenToClient(mCursor)) then
  begin
    Exit;
  end;
  mWindow := WindowFromPoint(mCursor);
  if (mWindow = FProbed) or (mWindow = mBar.Handle) or IsChild(mBar.Handle, mWindow) then
  begin
    FProbed := mWindow;
    Exit;
  end;
  FProbed := mWindow;
  TAtlasGuard.Log(Format('Suchleiste: Über der Leiste liegt ein anderes Fenster (%s); hole die Leiste nach vorn',
    [WindowName(mWindow)]));
  mBar.BringToFront;
end;

class procedure TAtlasIdeSearch.RestoreFocus(ABar: TAtlasSearchBar);
begin
  if (FEntered = nil) or ABar.HasFocus then
  begin
    Exit;
  end;
  if FindLogic.WithinFocusGrace(FEnteredAt, TThread.GetTickCount64) then
  begin
    TAtlasGuard.Log(Format('Suchleiste: Fokus nach dem Klick an %s %s verloren (an %s); hole ihn zurück',
      [FEntered.ClassName, FEntered.Name, WindowName(Winapi.Windows.GetFocus)]));
    if FEntered.CanFocus then
    begin
      FEntered.SetFocus;
    end;
  end;
  FEntered := nil;
end;

class procedure TAtlasIdeSearch.EnableBars;
begin
  // Beim Schließen aller Editoren (Projektwechsel) sperrt die IDE jedes Steuerelement im Editor-Panel und gibt danach
  // nur ihre eigenen wieder frei; die Suchleiste flackerte dann beim Klick nur kurz und blieb taub.
  if FHost <> nil then
  begin
    FHost.Enable;
  end;
end;

/// <summary>Einmal je Leiste: Lage von Editor und Leiste im gemeinsamen Eltern-Steuerelement (Diagnose).</summary>
class procedure TAtlasIdeSearch.LogLayout(ABar: TAtlasSearchBar);
const
  // Ein Steuerelement neben der Suchleiste im Protokoll.
  cPartFormat = ' [%s %s Align %d, %d,%d %dx%d, sichtbar %s]';
var
  mParent: TWinControl;
  mIndex: Integer;
  mChild: TControl;
  mParts: TStringBuilder;
begin
  if ABar.Tag <> 0 then
  begin
    Exit;
  end;
  ABar.Tag := 1;
  mParent := ABar.Parent;
  if mParent = nil then
  begin
    Exit;
  end;
  mParts := TStringBuilder.Create;
  try
    for mIndex := 0 to mParent.ControlCount - 1 do
    begin
      mChild := mParent.Controls[mIndex];
      mParts.AppendFormat(cPartFormat, [mChild.ClassName, mChild.Name, Ord(mChild.Align), mChild.Left, mChild.Top,
        mChild.Width, mChild.Height, BoolToStr(mChild.Visible, True)]);
    end;
    TAtlasGuard.Log(Format('Suchleiste: in %s %s (%dx%d):%s', [mParent.ClassName, mParent.Name,
      mParent.ClientWidth, mParent.ClientHeight, mParts.ToString]));
  finally
    mParts.Free;
  end;
end;

class procedure TAtlasIdeSearch.StopProbe;
begin
  if FProbe <> nil then
  begin
    FProbe.Enabled := False;
  end;
  FEntered := nil;
  FProbed := 0;
end;

class procedure TAtlasIdeSearch.Install(const AMessage: TProc<string>);
begin
  TAtlasIdeSearchSession.OnMessage := AMessage;
  if FPainter = nil then
  begin
    FPainter := TAtlasIdeSearchPainter.Create;
  end;
  if FHost = nil then
  begin
    FHost := TAtlasEditorBarHost.Create('Suchleiste', TAtlasFeature.Search,
      function(AEditorParent: TWinControl): TControl
      begin
        Result := CreateBar;
      end,
      procedure(ABar: TControl; AEditorParent: TWinControl)
      begin
        Place(TAtlasSearchBar(ABar), AEditorParent);
      end);
    FHost.OnRemoved :=
      procedure(ABar: TControl)
      begin
        Removed(ABar);
      end;
  end;
  CreateTimers;
  if TAtlasIdeSearchSession.Histories = nil then
  begin
    TAtlasIdeSearchSession.Histories := TAtlasIdeSearchHistories.Create(TAtlasFindSettings.Current.SearchHistory);
  end;
  TAtlasIdeSearchSession.Histories.Load;
  // Eigene anonyme Methode: ShowQuery nimmt const, TProc<T> nicht (E2010).
  TAtlasIdeSearchKeep.Install(
    procedure(AQuery: TAtlasSearchQuery)
    begin
      ShowQuery(AQuery);
    end);
  // Vor dem Laden des Desktops anmelden, sonst verliert das angedockte Fenster seinen Platz.
  TAtlasIdeSearchReplaceWindow.Prepare;
end;

class procedure TAtlasIdeSearch.Uninstall;
begin
  FreeAndNil(FPainter);
  // Festgehaltene Listen verschwinden mit dem Modul (Regel 3).
  TAtlasIdeSearchKeep.Uninstall;
  // Erst die Suche über Dateien beenden (wartet auf den Thread), dann das Fenster und die Leisten.
  TAtlasIdeSearchAcrossFiles.Drop;
  TAtlasIdeSearchVcsHistory.Release;
  // Treffer in Formulardateien (#2291) und Commits (#2289) sind Meldungen dieses Moduls: nicht über das Abmelden
  // hinaus (Regel 3).
  TAtlasIdeSearchMessages.Clear;
  TAtlasIdeSearchReplaceWindow.Release;
  FreeAndNil(FHost);
  // Die Takte gehören ihrem Besitzer.
  FProbe := nil;
  TAtlasIdeSearchSession.Files.Timer := nil;
  FEntered := nil;
  FreeAndNil(FProbeOwner);
  TAtlasIdeSearchSession.Bar := nil;
  TAtlasIdeSearchSession.OnMessage := nil;
  TAtlasIdeSearchSession.Highlight := False;
  TAtlasIdeSearchSession.ListedKey := '';
  TAtlasIdeSearchSession.Last := Default(TAtlasSearchQuery);
  TAtlasIdeSearchSession.SaveHistories;
  FreeAndNil(TAtlasIdeSearchSession.Histories);
end;

class procedure TAtlasIdeSearch.ApplySettings;
var
  mListed: Boolean;
begin
  mListed := TAtlasSettings.Current.SearchResultsInMessages;
  // Vor dem Leeren der Meldungen: Ein laufender Lauf schreibt noch „Angehalten“.
  if not TAtlasFindSettings.Current.SearchHistoryVcs or not mListed then
  begin
    TAtlasIdeSearchVcsHistory.Release;
  end;
  if not mListed then
  begin
    TAtlasIdeSearchMessages.Clear;
    TAtlasIdeSearchSession.ListedKey := '';
  end;
  // Verlauf kürzen; 0 = aus (#893).
  if TAtlasIdeSearchSession.Histories <> nil then
  begin
    TAtlasIdeSearchSession.Histories.SetCapacity(TAtlasFindSettings.Current.SearchHistory);
  end;
  TAtlasIdeSearchSession.SaveHistories;
  // Ohne Bereiche über Dateien bzw. ohne Ersetzen: laufende Suche und Fenster weg.
  if not TAtlasFindSettings.Current.SearchMultiFile or not TAtlasSettings.Current.SearchReplace then
  begin
    TAtlasIdeSearchReplaceWindow.Hide;
  end;
  if not TAtlasFindSettings.Current.SearchMultiFile then
  begin
    TAtlasIdeSearchAcrossFiles.Drop;
  end;
  // search.keptResults verkleinert oder aus (#2292).
  TAtlasIdeSearchKeep.ApplySettings;
  // search.valueSystemColors kann sich geändert haben (#2607): Antworten des Servers neu holen.
  if FindValues <> nil then
  begin
    FindValues.Clear;
  end;
  if FHost <> nil then
  begin
    FHost.ForEach(
      procedure(ABar: TControl)
      begin
        TAtlasSearchBar(ABar).SetListVisible(mListed);
        ApplyKeep(TAtlasSearchBar(ABar));
        ApplySelectAll(TAtlasSearchBar(ABar));
        TAtlasSearchBar(ABar).Features := Features;
      end);
  end;
end;

class procedure TAtlasIdeSearch.ThemeChanged;
begin
  if FHost <> nil then
  begin
    FHost.ForEach(
      procedure(ABar: TControl)
      begin
        ThemeBar(TAtlasSearchBar(ABar));
      end);
  end;
  TAtlasIdeSearchReplaceWindow.ApplyTheme;
end;

class procedure TAtlasIdeSearch.Show;
begin
  EnableBars;
  Open(False, False, Default(TAtlasSearchQuery));
end;

class procedure TAtlasIdeSearch.ShowInMethod;
begin
  EnableBars;
  Open(True, False, Default(TAtlasSearchQuery));
end;

class procedure TAtlasIdeSearch.ShowReplace;
begin
  EnableBars;
  Open(False, TAtlasSettings.Current.SearchReplace, Default(TAtlasSearchQuery));
end;

class procedure TAtlasIdeSearch.ShowQuery(const AQuery: TAtlasSearchQuery);
begin
  EnableBars;
  Open(False, False, AQuery);
end;

class procedure TAtlasIdeSearch.KeepResults;
begin
  TAtlasIdeSearchKeep.KeepCurrent;
end;

class procedure TAtlasIdeSearch.ShowKeptResults;
begin
  TAtlasIdeSearchKeep.ShowMenu;
end;

class function TAtlasIdeSearch.TryNext(ABackward: Boolean): Boolean;
begin
  Result := TAtlasIdeSearchSteps.TryNext(ABackward, True);
end;

class procedure TAtlasIdeSearch.FindNext;
begin
  if not TryNext(False) then
  begin
    Show;
  end;
end;

class procedure TAtlasIdeSearch.FindPrevious;
begin
  if not TryNext(True) then
  begin
    Show;
  end;
end;

class procedure TAtlasIdeSearch.ClearHighlights;
begin
  if TAtlasIdeSearchSession.BarOpen then
  begin
    CloseBar;
  end
  else
  begin
    TAtlasIdeSearchSession.Highlight := False;
    TAtlasIdeSearchSession.Repaint;
  end;
end;

class procedure TAtlasIdeSearch.SelectAll;
begin
  if TAtlasIdeSearchSession.Last.IsEmpty and not TAtlasIdeSearchSession.BarOpen then
  begin
    Show;
    Exit;
  end;
  MarkAll;
end;

end.
