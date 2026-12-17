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
  Vcl.ComCtrls;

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
    FFailedFirst: TMenuItem;
    FByCause: TMenuItem;
    /// <summary>Strich vor den Einträgen, wenn sie an einem fremden Menü hängen.</summary>
    FLine: TMenuItem;
    /// <summary>Menüeintrag ACaption anlegen; Klick geht an ItemClick.</summary>
    function NewItem(const ACaption: string): TMenuItem;
    /// <summary>Klick auf einen Eintrag an den passenden Handler melden.</summary>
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
  Atlas.IDE.Tests.Testing.Hosting.Texts,
  Atlas.Plugin.Calls.Optional;

const
  cLineCaption = '-';

function Answer(const AFunc: TFunc<Boolean>): Boolean;
begin
  Result := Assigned(AFunc) and AFunc();
end;

{ TAtlasTestsSeriesMenu }

function TAtlasTestsSeriesMenu.NewItem(const ACaption: string): TMenuItem;
begin
  Result := TMenuItem.Create(Self);
  Result.Caption := ACaption;
  Result.OnClick := ItemClick;
  Items.Add(Result);
end;

procedure TAtlasTestsSeriesMenu.ItemClick(Sender: TObject);
begin
  if Sender = FRepeat then
  begin
    TAtlasCalls.Call(FHandlers.OnRepeat);
  end
  else if Sender = FShuffle then
  begin
    TAtlasCalls.Call(FHandlers.OnShuffle);
  end
  else if Sender = FAgain then
  begin
    TAtlasCalls.Call(FHandlers.OnShuffleAgain);
  end
  else if Sender = FBenchmark then
  begin
    TAtlasCalls.Call(FHandlers.OnBenchmark);
  end
  else if Sender = FTraces then
  begin
    TAtlasCalls.Call(FHandlers.OnTraces);
  end
  else if Sender = FTracesRun then
  begin
    TAtlasCalls.Call(FHandlers.OnTracesRun);
  end
  else if Sender = FCancel then
  begin
    TAtlasCalls.Call(FHandlers.OnCancel);
  end
  else if Sender = FRunRest then
  begin
    TAtlasCalls.Call(FHandlers.OnRunRest);
  end
  else if Sender = FDebugHung then
  begin
    TAtlasCalls.Call(FHandlers.OnDebugHung);
  end
  else if Sender = FDebugFailure then
  begin
    TAtlasCalls.Call(FHandlers.OnDebugFailure);
  end
  else if Sender = FBisect then
  begin
    TAtlasCalls.Call(FHandlers.OnBisect);
  end
  else if Sender = FFailedFirst then
  begin
    TAtlasCalls.Call(FHandlers.OnFailedFirst);
  end
  else if Sender = FByCause then
  begin
    TAtlasCalls.Call(FHandlers.OnByCause);
  end;
end;

procedure TAtlasTestsSeriesMenu.TreeContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
var
  mTree: TTreeView;
  mTarget: TMenuItem;
  mItem: TMenuItem;
  mRunning: Boolean;
  mCaption: string;
begin
  mTree := Sender as TTreeView;
  if mTree.PopupMenu = nil then
  begin
    mTree.PopupMenu := Self;
  end;
  mTarget := mTree.PopupMenu.Items;
  for mItem in TArray<TMenuItem>.Create(FLine, FRepeat, FShuffle, FAgain, FBenchmark, FTraces, FTracesRun,
    FCancel, FRunRest, FDebugHung, FDebugFailure, FBisect, FFailedFirst, FByCause) do
  begin
    if mItem.Parent <> mTarget then
    begin
      if mItem.Parent <> nil then
      begin
        mItem.Parent.Remove(mItem);
      end;
      mTarget.Add(mItem);
    end;
  end;
  FLine.Visible := mTree.PopupMenu <> Self;
  mRunning := Answer(FHandlers.Running);
  FRepeat.Enabled := not mRunning;
  FShuffle.Enabled := not mRunning;
  FAgain.Enabled := not mRunning and Answer(FHandlers.CanShuffleAgain);
  FBenchmark.Enabled := not mRunning and Answer(FHandlers.CanBenchmark);
  FTraces.Enabled := not mRunning;
  FTracesRun.Enabled := not mRunning;
  FCancel.Enabled := mRunning;
  FRunRest.Enabled := not mRunning and Answer(FHandlers.HasHung);
  FDebugHung.Enabled := FRunRest.Enabled;
  mCaption := '';
  if Assigned(FHandlers.FailureCaption) then
  begin
    mCaption := FHandlers.FailureCaption();
  end;
  FDebugFailure.Caption := mCaption;
  FDebugFailure.Visible := mCaption <> '';
  FDebugFailure.Enabled := not mRunning;
  FBisect.Visible := Answer(FHandlers.Bisect);
  FBisect.Enabled := not mRunning;
  FFailedFirst.Checked := Answer(FHandlers.FailedFirst);
  FByCause.Checked := Answer(FHandlers.ByCause);
end;

class procedure TAtlasTestsSeriesMenu.Attach(ATree: TTreeView; const AHandlers: TAtlasTestsSeriesHandlers);
var
  mMenu: TAtlasTestsSeriesMenu;
begin
  mMenu := TAtlasTestsSeriesMenu.Create(ATree);
  mMenu.FHandlers := AHandlers;
  mMenu.FLine := mMenu.NewItem(cLineCaption);
  mMenu.FRepeat := mMenu.NewItem(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.SeriesMenuRepeat));
  mMenu.FShuffle := mMenu.NewItem(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.SeriesMenuShuffle));
  mMenu.FAgain := mMenu.NewItem(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.SeriesShuffleAgainCommand));
  mMenu.FBenchmark := mMenu.NewItem(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.BenchmarkMenu));
  mMenu.FTraces := mMenu.NewItem(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TracesMenu));
  mMenu.FTracesRun := mMenu.NewItem(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TracesMenuRun));
  mMenu.FCancel := mMenu.NewItem(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.SeriesCancelCommand));
  mMenu.FRunRest := mMenu.NewItem(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.HangMenuRunRest));
  mMenu.FDebugHung := mMenu.NewItem(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.HangMenuDebug));
  mMenu.FDebugFailure := mMenu.NewItem('');
  mMenu.FBisect := mMenu.NewItem(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.BisectCommand));
  mMenu.FFailedFirst := mMenu.NewItem(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ExplorerFailedFirst));
  mMenu.FFailedFirst.Hint := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ExplorerFailedFirstHint);
  mMenu.FByCause := mMenu.NewItem(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ExplorerByCause));
  mMenu.FByCause.Hint := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ExplorerByCauseHint);
  ATree.OnContextPopup := mMenu.TreeContextPopup;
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
