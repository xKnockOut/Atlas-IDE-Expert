unit Atlas.IDE.Base.Commands.Hosting.KeyMapForm.Tests;

// Fenster „Atlas – Tastenkürzel“ (#520): Befehlspalette mit Herkunft Atlas,
// doppelt belegte Kürzel rot mit Hinweis auf den Gewinner, Suche nach Taste
// und „Nur Konflikte“, Knöpfe und HTML-Export der gezeigten Zeilen; Spalte
// „Selten per Tastatur“ aus der Zählung der Tastenkürzel-Tipps (#600).
// Das Fenster ist ein Atlas-Dialog ohne eigene Farben (Thema der IDE), die
// Spalte „Hinweis“ füllt die übrige Breite. „Auch Befehle ohne Taste“ und
// „Zuweisen …“ nur für Atlas-Zeilen (#2938) und gekennzeichnete Befehle der
// IDE, deren Taste von Atlas „in Atlas zugewiesen“ heißt (#3759).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasKeyMapWindowTests = class
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure PaletteKeyShowsOriginAtlas;
    [Test]
    procedure DoubledKeyIsRedWithWinner;
    [Test]
    procedure SearchByKeyAndOnlyConflicts;
    [Test]
    procedure ButtonsCallEvents;
    [Test]
    procedure ExportContainsShownRows;
    [Test]
    procedure RarelyByKeyboardColumn;
    [Test]
    procedure ThemedDialogWithFillingHintColumn;
    [Test]
    procedure KeylessRowsAndAssignOnlyForAtlas;
    /// <summary>Befehl der IDE mit Taste von Atlas (#3759): Hinweis, zuweisbar; bei Konflikt gilt dessen
    /// Hinweis.</summary>
    [Test]
    procedure IdeCommandWithAssignedKey;
    [Test]
    procedure ColumnClickSortsShownRowsStably;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Vcl.Graphics,
  Vcl.Forms,
  Atlas.Vcl.Forms.Dialog,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Theme.Service,
  Atlas.Plugin.Commands.KeyConflicts,
  Atlas.Plugin.Commands.KeyMap,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Commands.KeyCaptions,
  Atlas.IDE.Base.Commands.Hosting.KeyMapForm;

var
  Language: TAtlasLanguage;

function AtlasItem(AFunc: TAtlasKeyFunction; AKey: Word; const AText: string): TAtlasKeyItem;
begin
  Result := TAtlasKeyItem.Create(AKey, AText, TAtlasKeyCaptions.FunctionCaption(AFunc),
    TAtlasKeyProvenance.Create(TAtlasKeyOrigin.Atlas, TAtlasKeyMap.cAtlasName, TAtlasKeyMap.ContextOf(AFunc),
    TAtlasKeyMap.SourceOf(AFunc), 'Atlas.Key.' + IntToStr(Ord(AFunc)), Ord(AFunc)));
  Result.Func := AFunc;
end;

/// <summary>Befehlspalette, „Auswahl erweitern“ absichtlich auf derselben Taste wie die Palette, eine Aktion der
/// IDE und eine Belegung einer anderen Erweiterung.</summary>
function Sample: TArray<TAtlasKeyItem>;
var
  mOther: TAtlasKeyItem;
begin
  mOther := TAtlasKeyItem.Create($4053, 'Strg+S', 'Speichern', TAtlasKeyProvenance.Create(TAtlasKeyOrigin.Ide,
    TAtlasKeyMap.cIdeName, TAtlasKeyContext.Global, TAtlasKeySource.Action, 'FileSaveCommand', 4));
  Result := [AtlasItem(TAtlasKeyFunction.Palette, $6050, 'Strg+Umschalt+P'),
    AtlasItem(TAtlasKeyFunction.ExpandSelection, $6050, 'Strg+Umschalt+P'), mOther,
    TAtlasKeyItem.Create($4044, 'Strg+D', 'Tastaturbelegung des Editors',
      TAtlasKeyProvenance.Create(TAtlasKeyOrigin.Plugin, 'CnWizards_D120', TAtlasKeyContext.Editor,
      TAtlasKeySource.Binding, 'Editor.16452', 101))];
  TAtlasKeyMap.Analyze(Result);
end;

/// <summary>„3,2,0,1“ aus den Indizes.</summary>
function JoinShown(const AShown: TArray<Integer>): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to High(AShown) do
  begin
    if mIndex > 0 then
    begin
      Result := Result + ',';
    end;
    Result := Result + IntToStr(AShown[mIndex]);
  end;
end;

{ TAtlasKeyMapWindowTests }

procedure TAtlasKeyMapWindowTests.Setup;
begin
  Language := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasKeyMapWindowTests.TearDown;
begin
  TAtlasStrings.Language := Language;
end;

procedure TAtlasKeyMapWindowTests.PaletteKeyShowsOriginAtlas;
var
  mWindow: TAtlasKeyMapWindow;
  mCells: TArray<string>;
begin
  mWindow := TAtlasKeyMapWindow.CreateKeyMap(nil);
  try
    mWindow.SetItems(Sample);
    Assert.AreEqual(4, Integer(Length(mWindow.Shown)));
    Assert.AreEqual(4, Integer(mWindow.List.Items.Count));
    mCells := TAtlasKeyMapWindow.Cells(mWindow.Items, 0);
    Assert.AreEqual('Strg+Umschalt+P', mCells[0]);
    Assert.AreEqual('Befehlspalette', mCells[1]);
    Assert.AreEqual('Atlas', mCells[2], 'Herkunft der Befehlspalette (#502)');
    Assert.AreEqual('Editor', mCells[3]);
    Assert.AreEqual('Erweiterung CnWizards_D120', TAtlasKeyMapWindow.OriginText(mWindow.Items[3]));
    Assert.AreEqual('IDE', TAtlasKeyMapWindow.OriginText(mWindow.Items[2]));
    Assert.AreEqual('global', TAtlasKeyMapWindow.ContextText(TAtlasKeyContext.Global));
    Assert.AreEqual('Willkommensseite', TAtlasKeyMapWindow.ContextText(TAtlasKeyContext.WelcomePage));
    Assert.AreEqual('4 Kürzel, 2 Konflikte', mWindow.SummaryLabel.Caption);
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasKeyMapWindowTests.DoubledKeyIsRedWithWinner;
var
  mItems: TArray<TAtlasKeyItem>;
  mWinner, mLoser: Integer;
begin
  mItems := Sample;
  Assert.IsTrue(mItems[0].Conflict, 'absichtlich doppelt belegt: rot');
  Assert.IsTrue(mItems[1].Conflict);
  Assert.IsFalse(mItems[2].Conflict);
  mWinner := mItems[0].Winner;
  Assert.IsTrue((mWinner = 0) or (mWinner = 1));
  mLoser := 1 - mWinner;
  Assert.Contains(TAtlasKeyMapWindow.HintText(mItems, mWinner), 'gewinnt');
  Assert.Contains(TAtlasKeyMapWindow.HintText(mItems, mLoser), 'unterliegt');
  Assert.Contains(TAtlasKeyMapWindow.HintText(mItems, mLoser), mItems[mWinner].Command);
  Assert.Contains(TAtlasKeyMapWindow.HintText(mItems, mLoser), 'zuletzt angemeldete Tastaturbelegung');
  Assert.AreEqual('', TAtlasKeyMapWindow.HintText(mItems, 2), 'ohne Konflikt kein Hinweis');
  Assert.AreEqual('', TAtlasKeyMapWindow.ReasonText(TAtlasKeyReason.None));
  Assert.Contains(TAtlasKeyMapWindow.ReasonText(TAtlasKeyReason.AtlasYields), 'überlässt');
end;

procedure TAtlasKeyMapWindowTests.KeylessRowsAndAssignOnlyForAtlas;
var
  mWindow: TAtlasKeyMapWindow;
  mKeyless: TAtlasKeyItem;
  mAssigned: string;
  mIndex: Integer;
begin
  mKeyless := TAtlasKeyItem.Create(0, '', 'Gliederung', TAtlasKeyProvenance.Create(TAtlasKeyOrigin.Atlas,
    TAtlasKeyMap.cAtlasName, TAtlasKeyContext.Editor, TAtlasKeySource.Binding, 'command:Atlas.Outline', 3));
  mKeyless.CommandId := 'Atlas.Outline';
  mKeyless.Custom := True;
  mAssigned := '';
  mWindow := TAtlasKeyMapWindow.CreateKeyMap(nil);
  try
    mWindow.OnAssign :=
      procedure(const AItem: TAtlasKeyItem)
      begin
        mAssigned := AItem.Command;
      end;
    mWindow.SetItems(Sample, TArray<TAtlasKeyItem>.Create(mKeyless));
    Assert.AreEqual(4, Integer(Length(mWindow.Shown)), 'ohne Taste erst auf Wunsch');
    Assert.IsFalse(mWindow.AssignButton.Enabled, 'nichts markiert');
    mWindow.WithoutKeyBox.Checked := True;
    Assert.AreEqual(5, Integer(Length(mWindow.Shown)));
    Assert.AreEqual('5 Kürzel, 2 Konflikte', mWindow.SummaryLabel.Caption);
    Assert.AreEqual('(keine)', TAtlasKeyMapWindow.KeyText(mKeyless));
    // Zeile der IDE: nicht zuweisbar.
    for mIndex := 0 to High(mWindow.Shown) do
    begin
      if mWindow.Items[mWindow.Shown[mIndex]].Origin = TAtlasKeyOrigin.Ide then
      begin
        mWindow.List.Items[mIndex].Selected := True;
      end;
    end;
    Assert.IsFalse(mWindow.AssignButton.Enabled, 'Aktion der IDE');
    mWindow.AssignButton.Click;
    Assert.AreEqual('', mAssigned);
    for mIndex := 0 to High(mWindow.Shown) do
    begin
      if mWindow.Items[mWindow.Shown[mIndex]].CommandId = 'Atlas.Outline' then
      begin
        mWindow.List.Items[mIndex].Selected := True;
      end;
    end;
    Assert.IsTrue(mWindow.AssignButton.Enabled, 'Palettenbefehl ohne Taste');
    mWindow.AssignButton.Click;
    Assert.AreEqual('Gliederung', mAssigned);
    mWindow.WithoutKeyBox.Checked := False;
    Assert.AreEqual(4, Integer(Length(mWindow.Shown)));
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasKeyMapWindowTests.IdeCommandWithAssignedKey;
var
  mItems: TArray<TAtlasKeyItem>;
  mRow: TAtlasKeyItem;
begin
  mRow := TAtlasKeyItem.Create($C053, 'Strg+Alt+S', 'Desktop speichern', TAtlasKeyProvenance.Create(
    TAtlasKeyOrigin.Ide, TAtlasKeyMap.cIdeName, TAtlasKeyContext.Global, TAtlasKeySource.Action,
    'SaveDesktopCommand', 9));
  mRow.IdeCommand := 'SaveDesktopCommand';
  mItems := TArray<TAtlasKeyItem>.Create(mRow);
  Assert.AreEqual('', TAtlasKeyMapWindow.HintText(mItems, 0), 'eingebaute Taste');
  Assert.IsTrue(mRow.Assignable);
  mItems[0].Custom := True;
  Assert.AreEqual('in Atlas zugewiesen', TAtlasKeyMapWindow.HintText(mItems, 0));
  mItems[0].ShortCut := $4053;
  mItems := Sample + mItems;
  TAtlasKeyMap.Analyze(mItems);
  Assert.StartsWith('unterliegt', TAtlasKeyMapWindow.HintText(mItems, High(mItems)), 'Strg+S hat schon „Speichern“');
end;

procedure TAtlasKeyMapWindowTests.SearchByKeyAndOnlyConflicts;
var
  mWindow: TAtlasKeyMapWindow;
begin
  mWindow := TAtlasKeyMapWindow.CreateKeyMap(nil);
  try
    mWindow.SetItems(Sample);
    mWindow.SetQuery('Strg+Umschalt+P');
    Assert.AreEqual(2, Integer(Length(mWindow.Shown)));
    Assert.AreEqual('2 von 4 Kürzeln, 2 Konflikte', mWindow.SummaryLabel.Caption);
    mWindow.SearchEdit.Text := 'Ctrl+S';
    Assert.AreEqual(1, Integer(Length(mWindow.Shown)), 'englisch, über OnChange');
    Assert.AreEqual(2, mWindow.Shown[0]);
    mWindow.SearchEdit.Text := 'cnwizards';
    Assert.AreEqual(1, Integer(Length(mWindow.Shown)), 'nach Herkunft');
    mWindow.SearchEdit.Text := '';
    mWindow.OnlyConflictsBox.Checked := True;
    Assert.AreEqual(2, Integer(Length(mWindow.Shown)), 'nur Konflikte');
    // Neue Belegungen behalten Suche und Filter.
    mWindow.SetItems(Sample);
    Assert.AreEqual(2, Integer(Length(mWindow.Shown)));
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasKeyMapWindowTests.ButtonsCallEvents;
var
  mWindow: TAtlasKeyMapWindow;
  mExported, mSettings, mRefreshed: Integer;
begin
  mExported := 0;
  mSettings := 0;
  mRefreshed := 0;
  mWindow := TAtlasKeyMapWindow.CreateKeyMap(nil);
  try
    mWindow.OnExport :=
      procedure
      begin
        Inc(mExported);
      end;
    mWindow.OnSettings :=
      procedure
      begin
        Inc(mSettings);
      end;
    mWindow.OnRefresh :=
      procedure
      begin
        Inc(mRefreshed);
      end;
    mWindow.ExportButton.Click;
    mWindow.SettingsButton.Click;
    mWindow.RefreshButton.Click;
    mWindow.RefreshButton.Click;
    Assert.AreEqual(1, mExported);
    Assert.AreEqual(1, mSettings);
    Assert.AreEqual(2, mRefreshed);
    Assert.AreEqual('Als HTML exportieren', mWindow.ExportButton.Caption);
    Assert.IsTrue(mWindow.CloseButton.Cancel);
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasKeyMapWindowTests.ExportContainsShownRows;
var
  mWindow: TAtlasKeyMapWindow;
  mHtml: string;
begin
  mWindow := TAtlasKeyMapWindow.CreateKeyMap(nil);
  try
    mWindow.SetItems(Sample);
    mHtml := mWindow.ExportHtml('15.10.2026 12:00');
    Assert.Contains(mHtml, '<html lang="de">');
    Assert.Contains(mHtml, 'Atlas – Tastenkürzel');
    Assert.Contains(mHtml, 'Stand: 15.10.2026 12:00 · 4 Kürzel, 2 Konflikte');
    Assert.Contains(mHtml, '<tr class="conflict"><td class="key">Strg+Umschalt+P</td><td>Befehlspalette</td>');
    Assert.Contains(mHtml, '<td class="key">Strg+S</td><td>Speichern</td>');
    Assert.Contains(mHtml, 'Drucken');
    mWindow.SetQuery('Strg+S');
    mHtml := mWindow.ExportHtml('heute');
    Assert.DoesNotContain(mHtml, 'Befehlspalette', False, 'nur die gezeigten Zeilen');
    Assert.Contains(mHtml, 'Filter: Strg+S');
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasKeyMapWindowTests.RarelyByKeyboardColumn;
var
  mItems: TArray<TAtlasKeyItem>;
  mHeaders, mCells: TArray<string>;
begin
  mHeaders := TAtlasKeyMapWindow.Headers;
  Assert.AreEqual(6, Integer(Length(mHeaders)));
  Assert.AreEqual('Selten per Tastatur', mHeaders[4]);
  Assert.AreEqual('Hinweis', mHeaders[5], 'Hinweis bleibt die letzte, breite Spalte');
  mItems := Sample;
  // Ohne Zählung leer.
  mCells := TAtlasKeyMapWindow.Cells(mItems, 0);
  Assert.AreEqual(6, Integer(Length(mCells)));
  Assert.AreEqual('', mCells[4]);
  // Fünfmal per Maus, nie über das Kürzel: selten per Tastatur.
  mItems[0].MouseUses := 5;
  mItems[0].KeyUses := 0;
  Assert.IsTrue(mItems[0].RarelyByKeyboard);
  Assert.AreEqual('5× Maus, 0× Tastatur', TAtlasKeyMapWindow.Cells(mItems, 0)[4]);
  // Meist über das Kürzel: nicht selten.
  mItems[0].MouseUses := 1;
  mItems[0].KeyUses := 3;
  Assert.IsFalse(mItems[0].RarelyByKeyboard);
  Assert.AreEqual('', TAtlasKeyMapWindow.Cells(mItems, 0)[4]);
  // Zu wenige Aufrufe für ein Urteil.
  mItems[0].MouseUses := 2;
  mItems[0].KeyUses := 0;
  Assert.IsFalse(mItems[0].RarelyByKeyboard);
end;

procedure TAtlasKeyMapWindowTests.ThemedDialogWithFillingHintColumn;
var
  mWindow: TAtlasKeyMapWindow;
  mFixed, mIndex: Integer;
begin
  mWindow := TAtlasKeyMapWindow.CreateKeyMap(nil);
  try
    Assert.IsTrue(mWindow is TAtlasDialog, 'Thema über den Atlas-Dialog');
    Assert.IsTrue(TAtlasUiTheme.Subscribed(mWindow), 'folgt dem Themenwechsel');
    Assert.AreEqual(Integer(clBtnFace), Integer(mWindow.Color), 'keine eigene Fensterfarbe');
    Assert.AreEqual(Integer(clWindow), Integer(mWindow.List.Color), 'keine eigene Listenfarbe');
    Assert.AreEqual<TFormBorderStyle>(bsSizeable, mWindow.BorderStyle, 'Größe ziehbar');
    mWindow.SetItems(Sample);
    mFixed := 0;
    for mIndex := 0 to mWindow.List.Columns.Count - 2 do
    begin
      Inc(mFixed, mWindow.List.Columns[mIndex].Width);
    end;
    Assert.AreEqual(mWindow.List.ClientWidth - mFixed, Integer(mWindow.List.Columns[5].Width),
      'Hinweis nimmt die übrige Breite');
    mWindow.Width := mWindow.Width + mWindow.ScaleValue(200);
    Assert.AreEqual(mWindow.List.ClientWidth - mFixed, Integer(mWindow.List.Columns[5].Width), 'wächst mit');
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasKeyMapWindowTests.ColumnClickSortsShownRowsStably;
var
  mWindow: TAtlasKeyMapWindow;
begin
  // Virtuelle Liste (#3878): Die Datenquelle ordnet Shown um, gleiche Tasten bleiben in ihrer Reihenfolge.
  mWindow := TAtlasKeyMapWindow.CreateKeyMap(nil);
  try
    mWindow.SetItems(Sample);
    Assert.IsTrue(mWindow.List.Sortable);
    mWindow.List.SortBy(0, False);
    Assert.AreEqual('3,2,0,1', JoinShown(mWindow.Shown), 'Taste aufsteigend');
    mWindow.List.SortBy(0, True);
    Assert.AreEqual('0,1,2,3', JoinShown(mWindow.Shown), 'absteigend, Gleichstand stabil');
    // Neues Filtern behält die Sortierung.
    mWindow.SetItems(Sample);
    Assert.AreEqual('0,1,2,3', JoinShown(mWindow.Shown), 'nach neuem Füllen');
  finally
    mWindow.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasKeyMapWindowTests);

end.
