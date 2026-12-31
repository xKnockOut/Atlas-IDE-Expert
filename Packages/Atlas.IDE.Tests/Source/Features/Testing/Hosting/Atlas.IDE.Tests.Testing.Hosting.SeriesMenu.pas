/// <summary>Serien von Testläufen: Frage nach der Anzahl und Kontextmenü des Baums im Fenster „Atlas-Tests“.</summary>
/// <remarks>
/// Serien von Testläufen (#1782), reine VCL:
/// - Frage nach der Anzahl für „N-mal ausführen …“ (Vorgabe tests.repeat.count).
/// - Kontextmenü des Baums im Fenster „Atlas-Tests“: „Ausgewählte N-mal
///   ausführen …“, „Ausgewählte in zufälliger Reihenfolge ausführen“, „Mit
///   dieser Reihenfolge erneut ausführen“, „Benchmark messen“ (#2622, nur mit einem Benchmark in der Auswahl), „Mit
///   Spurensuche ausführen“ (#2625, je Fixture bzw. ein Lauf) und „Testserie abbrechen“. Gesperrt
///   ist, was gerade nicht geht: Während einer Serie bleibt nur Abbrechen.
///   Dazu für einen hängenden Test (#2397): „Rest ohne den hängenden Test
///   ausführen“ und „Hängenden Test mit Debugger erneut ausführen und anhalten“;
///   gesperrt, solange nichts hängt oder ein Lauf bzw. eine Serie läuft.
///   Und der Schalter „Zuletzt rote zuerst“ (#2401, tests.failedFirst; mit Häkchen, wenn an), der „Alle ausführen“
///   in zwei Läufe teilt; „Testserie oder Rest abbrechen“ beendet auch den Rest.
///   „Verursacher des Fehlschlags suchen …“ (#2400, tests.bisect) zum gewählten roten Test; gesperrt, solange etwas
///   läuft. „Debuggen bis zum Fehlschlag (Zeile N)“ (#2403) beim gewählten roten Test, mit der Beschriftung, die das
///   Ereignis nennt; ohne sie fehlt der Eintrag.
///   „Verursachenden Commit suchen“ (#3932, tests.breakingCommit) und „Ursache unter meinen Änderungen suchen“ (#4003,
///   tests.breakingChange) zum gewählten roten Test; ohne die Einstellung fehlt der Eintrag.
/// - Hat der Baum schon ein Kontextmenü (Testlisten, #2167, setzen und
///   nehmen es je nach Einstellung), hängen die Einträge unter einem Strich
///   daran; sonst ist dieses Menü das Kontextmenü. Das entscheidet sich bei
///   jedem Rechtsklick (OnContextPopup des Baums).</remarks>
unit Atlas.IDE.Tests.Testing.Hosting.SeriesMenu;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tests.Testing.Contract.Explorer,
  System.Types,
  System.Classes,
  Vcl.Menus,
  Vcl.ComCtrls,
  Atlas.IDE.Tests.Testing.Hosting.Texts;

type
  TAtlasTestsSeriesMenu = class(TPopupMenu)
  private
    FHandlers: TAtlasTestsSeriesHandlers;
    FRepeat: TMenuItem;
    FShuffle: TMenuItem;
    FAgain: TMenuItem;
    FBenchmark: TMenuItem;
    FTraces: TMenuItem;
    FTracesRun: TMenuItem;
    FCancel: TMenuItem;
    FRunRest: TMenuItem;
    FDebugHung: TMenuItem;
    FDebugFailure: TMenuItem;
    FBisect: TMenuItem;
    /// <summary>„Verursachenden Commit suchen“ (#3932).</summary>
    FBreakingCommit: TMenuItem;
    /// <summary>„Ursache unter meinen Änderungen suchen“ (#4003).</summary>
    FBreakingChange: TMenuItem;
    FFailedFirst: TMenuItem;
    FByCause: TMenuItem;
    /// <summary>Strich vor den Einträgen, wenn sie an einem fremden Menü hängen.</summary>
    FLine: TMenuItem;
    /// <summary>Alle Einträge in der Reihenfolge des Menüs.</summary>
    FEntries: TArray<TMenuItem>;
    /// <summary>Handler je Eintrag; der Index steht im Tag des Eintrags.</summary>
    FActions: TArray<TProc>;
    /// <summary>Menüeintrag ACaption mit dem Handler AAction (nil: keiner) anlegen; Klick geht an ItemClick.</summary>
    function NewItem(const ACaption: string; const AAction: TProc): TMenuItem; overload;
    /// <summary>Menüeintrag mit dem Text ACaption und dem Handler AAction anlegen.</summary>
    function NewItem(ACaption: TAtlasTestsHostingTextId; const AAction: TProc): TMenuItem; overload;
    /// <summary>Alle Einträge aus FHandlers anlegen.</summary>
    procedure AddEntries;
    /// <summary>Alle Einträge unter ATarget hängen, falls sie woanders hängen.</summary>
    procedure HangInto(ATarget: TMenuItem);
    /// <summary>Einträge nach dem jetzigen Stand sperren, verbergen und beschriften.</summary>
    procedure UpdateEntries;
    /// <summary>Klick auf einen Eintrag an seinen Handler melden.</summary>
    procedure ItemClick(Sender: TObject);
    /// <summary>Vor dem Kontextmenü des Baums: Menü einhängen und die Einträge nach der Auswahl freigeben.</summary>
    procedure TreeContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
  public
    /// <summary>Einträge an das Kontextmenü von ATree mit AHandlers; das Menü gehört ATree und lebt höchstens so
    /// lange wie er. Belegt OnContextPopup von ATree.</summary>
    class procedure Attach(ATree: TTreeView; const AHandlers: TAtlasTestsSeriesHandlers); static;
    /// <summary>Einträge von ATree entfernen (Ereignisse zeigen danach nirgends mehr hin); nichts ohne.</summary>
    class procedure Detach(ATree: TTreeView); static;
    /// <summary>Anzahl für „N-mal ausführen …“ erfragen, vorbelegt mit ADefault; AMin und AMax nennt die Frage.
    /// False, wenn der Benutzer abbricht; AText ist die Eingabe (prüft der Aufrufer).</summary>
    class function AskCount(ADefault, AMin, AMax: Integer; out AText: string): Boolean; static;
  end;

implementation

uses
  Vcl.Dialogs,
  Atlas.Plugin.Calls.Optional;

const
  cLineCaption = '-';

function Answer(const AFunc: TFunc<Boolean>): Boolean;
begin
  Result := Assigned(AFunc) and AFunc();
end;

{ TAtlasTestsSeriesMenu }

function TAtlasTestsSeriesMenu.NewItem(const ACaption: string; const AAction: TProc): TMenuItem;
begin
  Result := TMenuItem.Create(Self);
  Result.Caption := ACaption;
  Result.OnClick := ItemClick;
  Result.Tag := Length(FActions);
  SetLength(FActions, Length(FActions) + 1);
  FActions[High(FActions)] := AAction;
  FEntries := FEntries + [Result];
  Items.Add(Result);
end;

function TAtlasTestsSeriesMenu.NewItem(ACaption: TAtlasTestsHostingTextId; const AAction: TProc): TMenuItem;
begin
  Result := NewItem(TAtlasTestsHostingTexts.Text(ACaption), AAction);
end;

procedure TAtlasTestsSeriesMenu.ItemClick(Sender: TObject);
begin
  TAtlasCalls.Call(FActions[(Sender as TMenuItem).Tag]);
end;

procedure TAtlasTestsSeriesMenu.HangInto(ATarget: TMenuItem);
var
  mItem: TMenuItem;
begin
  for mItem in FEntries do
  begin
    if mItem.Parent <> ATarget then
    begin
      if mItem.Parent <> nil then
      begin
        mItem.Parent.Remove(mItem);
      end;
      ATarget.Add(mItem);
    end;
  end;
end;

procedure TAtlasTestsSeriesMenu.UpdateEntries;
var
  mIdle: Boolean;
  mCaption: string;
begin
  mIdle := not Answer(FHandlers.Running);
  FRepeat.Enabled := mIdle;
  FShuffle.Enabled := mIdle;
  FAgain.Enabled := mIdle and Answer(FHandlers.CanShuffleAgain);
  FBenchmark.Enabled := mIdle and Answer(FHandlers.CanBenchmark);
  FTraces.Enabled := mIdle;
  FTracesRun.Enabled := mIdle;
  FCancel.Enabled := not mIdle;
  FRunRest.Enabled := mIdle and Answer(FHandlers.HasHung);
  FDebugHung.Enabled := FRunRest.Enabled;
  mCaption := '';
  if Assigned(FHandlers.FailureCaption) then
  begin
    mCaption := FHandlers.FailureCaption();
  end;
  FDebugFailure.Caption := mCaption;
  FDebugFailure.Visible := mCaption <> '';
  FDebugFailure.Enabled := mIdle;
  FBisect.Visible := Answer(FHandlers.Bisect);
  FBisect.Enabled := mIdle;
  FBreakingCommit.Visible := Answer(FHandlers.BreakingCommit);
  FBreakingCommit.Enabled := mIdle;
  FBreakingChange.Visible := Answer(FHandlers.BreakingChange);
  FBreakingChange.Enabled := mIdle;
  FFailedFirst.Checked := Answer(FHandlers.FailedFirst);
  FByCause.Checked := Answer(FHandlers.ByCause);
end;

procedure TAtlasTestsSeriesMenu.TreeContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
var
  mTree: TTreeView;
begin
  mTree := Sender as TTreeView;
  if mTree.PopupMenu = nil then
  begin
    mTree.PopupMenu := Self;
  end;
  HangInto(mTree.PopupMenu.Items);
  FLine.Visible := mTree.PopupMenu <> Self;
  UpdateEntries;
end;

class procedure TAtlasTestsSeriesMenu.Attach(ATree: TTreeView; const AHandlers: TAtlasTestsSeriesHandlers);
var
  mMenu: TAtlasTestsSeriesMenu;
begin
  mMenu := TAtlasTestsSeriesMenu.Create(ATree);
  mMenu.FHandlers := AHandlers;
  mMenu.AddEntries;
  ATree.OnContextPopup := mMenu.TreeContextPopup;
end;

procedure TAtlasTestsSeriesMenu.AddEntries;
begin
  FLine := NewItem(cLineCaption, nil);
  FRepeat := NewItem(TAtlasTestsHostingTextId.SeriesMenuRepeat, FHandlers.OnRepeat);
  FShuffle := NewItem(TAtlasTestsHostingTextId.SeriesMenuShuffle, FHandlers.OnShuffle);
  FAgain := NewItem(TAtlasTestsHostingTextId.SeriesShuffleAgainCommand, FHandlers.OnShuffleAgain);
  FBenchmark := NewItem(TAtlasTestsHostingTextId.BenchmarkMenu, FHandlers.OnBenchmark);
  FTraces := NewItem(TAtlasTestsHostingTextId.TracesMenu, FHandlers.OnTraces);
  FTracesRun := NewItem(TAtlasTestsHostingTextId.TracesMenuRun, FHandlers.OnTracesRun);
  FCancel := NewItem(TAtlasTestsHostingTextId.SeriesCancelCommand, FHandlers.OnCancel);
  FRunRest := NewItem(TAtlasTestsHostingTextId.HangMenuRunRest, FHandlers.OnRunRest);
  FDebugHung := NewItem(TAtlasTestsHostingTextId.HangMenuDebug, FHandlers.OnDebugHung);
  FDebugFailure := NewItem('', FHandlers.OnDebugFailure);
  FBisect := NewItem(TAtlasTestsHostingTextId.BisectCommand, FHandlers.OnBisect);
  FBreakingCommit := NewItem(TAtlasTestsHostingTextId.BreakingCommitCommand, FHandlers.OnBreakingCommit);
  FBreakingChange := NewItem(TAtlasTestsHostingTextId.BreakingChangeCommand, FHandlers.OnBreakingChange);
  FFailedFirst := NewItem(TAtlasTestsHostingTextId.ExplorerFailedFirst, FHandlers.OnFailedFirst);
  FFailedFirst.Hint := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ExplorerFailedFirstHint);
  FByCause := NewItem(TAtlasTestsHostingTextId.ExplorerByCause, FHandlers.OnByCause);
  FByCause.Hint := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ExplorerByCauseHint);
end;

class procedure TAtlasTestsSeriesMenu.Detach(ATree: TTreeView);
var
  mIndex: Integer;
begin
  ATree.OnContextPopup := nil;
  for mIndex := ATree.ComponentCount - 1 downto 0 do
  begin
    if ATree.Components[mIndex] is TAtlasTestsSeriesMenu then
    begin
      // Freigeben meldet sich beim Baum ab (PopupMenu wird nil); die Einträge lösen sich aus einem fremden Menü.
      ATree.Components[mIndex].Free;
    end;
  end;
end;

class function TAtlasTestsSeriesMenu.AskCount(ADefault, AMin, AMax: Integer; out AText: string): Boolean;
begin
  AText := IntToStr(ADefault);
  Result := InputQuery(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.SeriesAskTitle),
    TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.SeriesAskPrompt, [AMin, AMax]), AText);
end;

end.
