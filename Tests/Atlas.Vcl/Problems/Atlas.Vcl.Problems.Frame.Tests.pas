unit Atlas.Vcl.Problems.Frame.Tests;

// Fenster „Atlas-Prüfung“ (#909), Oberfläche: Spalten, Gruppenzeilen mit
// Anzahl, Umschalter je Art mit Zählern, Textfilter, Enter springt, Alt+Enter
// korrigiert, Kontextmenü (Compilermeldungen ohne Regelaktionen), Spalten
// aus- und einblenden, Live/Angehalten und der Dialog „Regel erklären“.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  TAtlasProblemsFrameTests = class
  private
    FLanguage: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ShowsColumnsGroupsAndCounts;
    /// <summary>Das Filterfeld steht in der fließenden Leiste auf derselben Höhe und mit demselben Abstand wie
    /// Auswahllisten und Knöpfe (die Filterleiste hatte keinen Rand und saß oben an der Kante).</summary>
    [Test]
    procedure FilterSitsInLineWithBar;
    [Test]
    procedure KindToggleAndTextFilterNarrowTheList;
    [Test]
    procedure KeysOpenAndFix;
    [Test]
    procedure MenuOffersRuleActionsOnlyForRules;
    /// <summary>#1352: „Alle sicheren Treffer von … korrigieren …“ nur mit fix.bulk, nur für Regeln.</summary>
    [Test]
    procedure MenuFixAllFollowsSettingAndRule;
    /// <summary>#2631: Glühbirne vor Compilermeldungen mit sicherer Korrektur, „Sichere Korrektur anwenden …“ und
    /// „Alle sicheren … korrigieren …“ auch ohne fix.bulk.</summary>
    [Test]
    procedure SafeCompilerFixesShowTheBulbAndTheMenu;
    [Test]
    procedure ColumnsCanBeHiddenAndAreRemembered;
    /// <summary>#3878: Klick auf den Spaltenkopf zeigt den Pfeil wie bei den übrigen Listen.</summary>
    [Test]
    procedure ColumnClickShowsSortArrow;
    [Test]
    procedure LiveAndPausedAndStatus;
    [Test]
    procedure ExplainDialogShowsExamples;
    /// <summary>#54: Compilermeldung mit Ursache und DocWiki-Knopf.</summary>
    [Test]
    procedure ExplainDialogShowsMessageCause;
    /// <summary>#2618: Erklärung an der Stelle: „Wahrscheinlich hier“ mit Codezeile, „Korrigieren …“ ruft die
    /// Korrektur, „Zur Regel“ meldet die Regel; ohne Angaben zur Stelle fehlen die Abschnitte.</summary>
    [Test]
    procedure ExplainDialogShowsTheLocationSections;
    /// <summary>Langer Text bricht in der Breite um, rollt im Inhalt, die Knöpfe liegen in eigener Leiste darunter;
    /// schmaler gezogen wird der Text höher.</summary>
    [Test]
    procedure ExplainDialogWrapsLongTextAboveButtons;
    /// <summary>Überschriften und Beispiele stehen in Reihenfolge; Beispiele so hoch wie ihre Zeilen, waagrecht
    /// rollbar nur bei zu langer Zeile.</summary>
    [Test]
    procedure ExplainDialogStacksExamplesWithoutNeedlessScrollBars;
    /// <summary>Touchpads melden Bruchteile einer Raste; zusammen rollen sie so weit wie die ganze (#4581).</summary>
    [Test]
    procedure ExplainDialogAddsUpWheelFractions;
    /// <summary>#1108: aktive Unit angepinnt, Trennzeile, nicht geöffnete ausgegraut, ↓ springt über die
    /// Trennzeile, Knopf „Offene zuerst“.</summary>
    [Test]
    procedure OpenFirstPinsDimsAndSkipsSections;
    /// <summary>Neue Markierung beim Auffüllen holt nicht jede Zeile über OnData (IDE hing bei vielen Befunden
    /// in TCustomListView.ClearSelection).</summary>
    [Test]
    procedure RefillReselectsWithoutFetchingEveryRow;
    /// <summary>#1843: Einzelprojekte der Gruppe unter einem Trennstrich, der Trennstrich lässt sich nicht wählen,
    /// ein fehlendes Projekt fällt auf das aktive zurück, Schalter aus = nur feste Einträge.</summary>
    [Test]
    procedure ScopeListOffersGroupProjects;
    /// <summary>Der Prüf-Timer füllt die Bereichsliste bei jedem Tick: Bei unveränderten Projekten bleibt die
    /// Markierung der aufgeklappten Liste (Eintrag unter der Maus) stehen, statt auf die Wahl zurückzuspringen.
    /// </summary>
    [Test]
    procedure ScopeRefreshKeepsHighlightOfOpenList;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Atlas.Vcl.Controls.ListView,
  System.UITypes, // TScrollStyle (der aus Vcl.StdCtrls ist veraltet, W1000)
  Winapi.Windows,
  Winapi.Messages,
  Vcl.Graphics, // Inline-Funktion TFont.GetHeight (H2443)
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.Menus,
  Vcl.ComCtrls,
  Vcl.Buttons,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.CompilerFixes,
  Atlas.Plugin.Problems.Explanation,
  Atlas.Plugin.Problems.Findings,
  Atlas.Plugin.Problems.ScopeProjects,
  Atlas.Plugin.Settings.ProblemsUpdate,
  Atlas.Vcl.Problems.ScopeBox,
  Atlas.Vcl.Problems.Frame,
  Atlas.Vcl.Problems.Explain;

type
  /// <summary>Zugang zum Mausrad.</summary>
  TExplainAccess = class(TAtlasRuleExplainDialog);

  /// <summary>Zählt die Abrufe der virtuellen Liste und reicht sie weiter.</summary>
  TFetchCounter = class
  public
    Inner: TLVOwnerDataEvent;
    Count: Integer;
    procedure Fetch(Sender: TObject; Item: TListItem);
  end;

{ TFetchCounter }

procedure TFetchCounter.Fetch(Sender: TObject; Item: TListItem);
begin
  Inc(Count);
  if Assigned(Inner) then
  begin
    Inner(Sender, Item);
  end;
end;

function Problem(ALine: Integer; const ASource, ACode, AMessage: string; ASeverity: TAtlasProblemSeverity;
  const AFix: string): TAtlasProblem;
begin
  Result := Default(TAtlasProblem);
  Result.StartLine := ALine;
  Result.StartCharacter := 2;
  Result.EndLine := ALine;
  Result.EndCharacter := 6;
  Result.Source := ASource;
  Result.Code := ACode;
  Result.Message := AMessage;
  Result.Severity := ASeverity;
  Result.Category := 'bug';
  Result.FixTitle := AFix;
end;

function Sample: TArray<TAtlasFinding>;
begin
  Result := TAtlasFindings.FromProblems('C:\P\Kunde.pas', [
    Problem(3, 'Atlas', 'empty-except', 'Leerer except-Block', TAtlasProblemSeverity.Warning, 'raise ergänzen'),
    Problem(5, 'Atlas', 'syntax', 'Es fehlt ;', TAtlasProblemSeverity.Error, '')],
    ['', '', '', '  except end;', '', '  X := 1']) +
    TAtlasFindings.FromProblems('C:\P\Lager.pas', [
    Problem(0, 'dcc', 'W1036', 'Variable nicht initialisiert', TAtlasProblemSeverity.Warning, '')], nil);
end;

function NewFrame(AHost: TForm): TAtlasProblemsFrame;
begin
  Result := TAtlasProblemsFrame.Create(AHost);
  Result.Parent := AHost;
  Result.ApplySettings(TAtlasFindingScope.Group, TAtlasFindingGrouping.ByFile, '', True);
  Result.SetFindings(Sample, 'C:\P\Kunde.pas', nil);
end;

/// <summary>True, wenn AFrame einen Knopf mit der Beschriftung ACaption besitzt.</summary>
function HasButton(AFrame: TAtlasProblemsFrame; const ACaption: string): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  for mIndex := 0 to AFrame.ComponentCount - 1 do
  begin
    if (AFrame.Components[mIndex] is TSpeedButton) and
      SameStr(TSpeedButton(AFrame.Components[mIndex]).Caption, ACaption) then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Erklärung mit Stelle, zwei Fallen, Regel und sicherer Korrektur (#2618).</summary>
function LocatedExplanation: TAtlasRuleExplanation;
begin
  Result := Default(TAtlasRuleExplanation);
  Result.Id := 'E2010';
  Result.Name := 'Inkompatible Typen';
  Result.FileName := 'C:\P\U.pas';
  Result.Line := 231;
  Result.SourceLine := 'FOnLine := LogLine;';
  Result.Traps := [Default(TAtlasExplainTrap), Default(TAtlasExplainTrap)];
  Result.Traps[0].Title := 'const-Parameter';
  Result.Traps[0].Marked := True;
  Result.Traps[0].Reason := 'Grund';
  Result.Traps[1].Title := 'Zwei Typen';
  Result.Rules := ['signature-mismatch'];
  Result.FixTitle := 'const entfernen';
  Result.FixDiff := '-a' + #10 + '+b';
  Result.FixEdit := '{"changes": {}}';
end;

{ TAtlasProblemsFrameTests }

procedure TAtlasProblemsFrameTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasProblemsFrameTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasProblemsFrameTests.ShowsColumnsGroupsAndCounts;
var
  mHost: TForm;
  mFrame: TAtlasProblemsFrame;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost);
    // Icon, Art, Kategorie, Meldung, Zeile, Stelle, Regel, Compiler (#1024).
    Assert.AreEqual(8, Integer(mFrame.List.Columns.Count));
    Assert.AreEqual('Art', mFrame.List.Columns[1].Caption);
    Assert.AreEqual('Regel', mFrame.List.Columns[6].Caption);
    Assert.AreEqual('Compiler', mFrame.List.Columns[7].Caption);
    // problems.showCompilerCode aus: ohne Spalte Compiler, Layout bleibt gemerkt.
    mFrame.ShowCompilerCode := False;
    Assert.AreEqual(7, Integer(mFrame.List.Columns.Count));
    Assert.Contains(mFrame.ColumnsText, 'compiler');
    mFrame.ShowCompilerCode := True;
    Assert.AreEqual(8, Integer(mFrame.List.Columns.Count));
    // Nach Datei: Kunde.pas (2), dann ihre Befunde, dann Lager.pas (1) und sein Befund.
    Assert.AreEqual(5, Integer(mFrame.List.Items.Count));
    Assert.AreEqual(#$25BE' Kunde.pas (2)', mFrame.List.Items[0].SubItems[0]);
    Assert.AreEqual(-1, mFrame.List.Items[0].ImageIndex, 'Gruppenzeile ohne Icon');
    // Fehler vor Warnungen.
    Assert.AreEqual('Error', mFrame.List.Items[1].SubItems[0]);
    Assert.AreEqual(0, mFrame.List.Items[1].ImageIndex);
    Assert.AreEqual('Bug', mFrame.List.Items[1].SubItems[1]);
    Assert.AreEqual('X := 1', mFrame.List.Items[1].SubItems[3]);
    Assert.AreEqual('Kunde.pas:6:3', mFrame.List.Items[1].SubItems[4]);
    Assert.AreEqual('syntax', mFrame.List.Items[1].SubItems[5]);
    Assert.AreEqual('Warnung', mFrame.List.Items[2].SubItems[0]);
    Assert.AreEqual(1, mFrame.List.Items[2].ImageIndex);
    Assert.AreEqual('Compiler', mFrame.List.Items[4].SubItems[1]);
    // Gruppe zuklappen per Klick bzw. Leertaste: Zeilen bleiben gezählt.
    mFrame.View.Toggle(0);
    mFrame.Refill;
    Assert.AreEqual(3, Integer(mFrame.List.Items.Count));
    Assert.AreEqual(#$25B8' Kunde.pas (2)', mFrame.List.Items[0].SubItems[0]);
    Assert.IsFalse(mFrame.EmptyLabel.Visible);
  finally
    mHost.Free;
  end;
end;

procedure TAtlasProblemsFrameTests.FilterSitsInLineWithBar;
var
  mHost: TForm;
  mFrame: TAtlasProblemsFrame;
  mFilterBox: TWinControl;
  mBar: TWinControl;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost);
    mFilterBox := mFrame.FilterEdit.Parent;
    mBar := mFilterBox.Parent;
    Assert.AreSame(mBar, mFrame.CategoryBox.Parent, 'Filterleiste und Kategorien in derselben Leiste');
    // Breit genug für eine Zeile: Sonst bricht die fließende Leiste das Filterfeld in die zweite Zeile um.
    mHost.Width := 1600;
    mFrame.Width := 1600;
    // Die fließende Leiste ordnet erst mit Fenster an.
    mBar.HandleNeeded;
    mBar.Realign;
    Assert.IsTrue(mFilterBox.AlignWithMargins, 'Rand wie die übrigen Elemente der Leiste');
    Assert.AreEqual(Integer(mFrame.CategoryBox.Margins.Top), Integer(mFilterBox.Margins.Top));
    Assert.AreEqual(Integer(mFrame.CategoryBox.Margins.Left), Integer(mFilterBox.Margins.Left));
    Assert.AreEqual(mFrame.CategoryBox.Top, mFilterBox.Top + mFrame.FilterEdit.Top,
      'Oberkante des Filterfelds wie die der Auswahllisten');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasProblemsFrameTests.KindToggleAndTextFilterNarrowTheList;
var
  mHost: TForm;
  mFrame: TAtlasProblemsFrame;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost);
    mFrame.GroupingBox.ItemIndex := Ord(TAtlasFindingGrouping.None);
    mFrame.GroupingBox.OnChange(mFrame.GroupingBox);
    Assert.AreEqual(3, Integer(mFrame.List.Items.Count));
    Assert.AreEqual('Error 1', mFrame.KindButton(TAtlasFindingKind.Error).Caption);
    Assert.AreEqual('Warnung 2', mFrame.KindButton(TAtlasFindingKind.Warning).Caption);
    Assert.AreEqual('Info 0', mFrame.KindButton(TAtlasFindingKind.Info).Caption);
    // Warnungen aus: nur der Fehler bleibt, die Zähler auf den Umschaltern bleiben.
    mFrame.KindButton(TAtlasFindingKind.Warning).Down := False;
    mFrame.KindButton(TAtlasFindingKind.Warning).OnClick(mFrame.KindButton(TAtlasFindingKind.Warning));
    Assert.AreEqual(1, Integer(mFrame.List.Items.Count));
    Assert.AreEqual('Warnung 2', mFrame.KindButton(TAtlasFindingKind.Warning).Caption);
    mFrame.KindButton(TAtlasFindingKind.Warning).Down := True;
    mFrame.KindButton(TAtlasFindingKind.Warning).OnClick(mFrame.KindButton(TAtlasFindingKind.Warning));
    // Kategorie „Compiler“.
    mFrame.CategoryBox.ItemIndex := 1 + Ord(TAtlasFindingCategory.Compiler);
    mFrame.CategoryBox.OnChange(mFrame.CategoryBox);
    Assert.AreEqual(1, Integer(mFrame.List.Items.Count));
    mFrame.CategoryBox.ItemIndex := 0;
    mFrame.CategoryBox.OnChange(mFrame.CategoryBox);
    mFrame.FilterEdit.Text := 'except';
    Assert.AreEqual(1, Integer(mFrame.List.Items.Count), 'Textfilter über Meldung, Regel und Datei');
    mFrame.FilterEdit.Text := 'lager';
    Assert.AreEqual(1, Integer(mFrame.List.Items.Count));
    Assert.AreEqual('W1036', mFrame.List.Items[0].SubItems[5]);
    mFrame.FilterEdit.Text := 'gibtsnicht';
    Assert.AreEqual(0, Integer(mFrame.List.Items.Count));
    Assert.IsTrue(mFrame.EmptyLabel.Visible);
    mFrame.FilterEdit.Text := '';
    Assert.AreEqual(3, Integer(mFrame.List.Items.Count));
  finally
    mHost.Free;
  end;
end;

procedure TAtlasProblemsFrameTests.KeysOpenAndFix;
var
  mHost: TForm;
  mFrame: TAtlasProblemsFrame;
  mOpened, mFixed: string;
  mKey: Word;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost);
    mFrame.OnOpen :=
      procedure(const AFinding: TAtlasFinding)
      begin
        mOpened := AFinding.Location;
      end;
    mFrame.OnFix :=
      procedure(const AFinding: TAtlasFinding)
      begin
        mFixed := AFinding.Problem.FixTitle;
      end;
    mFrame.List.ItemIndex := 2;
    mFrame.View.Select(2);
    mKey := VK_RETURN;
    mFrame.List.OnKeyDown(mFrame.List, mKey, []);
    Assert.AreEqual('Kunde.pas:4:3', mOpened);
    mKey := VK_RETURN;
    mFrame.List.OnKeyDown(mFrame.List, mKey, [ssAlt]);
    Assert.AreEqual('raise ergänzen', mFixed);
    // Enter auf einer Gruppe klappt sie nur.
    mOpened := '';
    mFrame.List.ItemIndex := 0;
    mKey := VK_RETURN;
    mFrame.List.OnKeyDown(mFrame.List, mKey, []);
    Assert.AreEqual('', mOpened);
    Assert.AreEqual(3, Integer(mFrame.List.Items.Count));
  finally
    mHost.Free;
  end;
end;

procedure TAtlasProblemsFrameTests.MenuOffersRuleActionsOnlyForRules;
var
  mHost: TForm;
  mFrame: TAtlasProblemsFrame;

  function Item(const ACaption: string): TMenuItem;
  var
    mIndex: Integer;
  begin
    Result := nil;
    for mIndex := 0 to mFrame.Menu.Items.Count - 1 do
    begin
      if StripHotkey(mFrame.Menu.Items[mIndex].Caption).StartsWith(ACaption) then
      begin
        Exit(mFrame.Menu.Items[mIndex]);
      end;
    end;
  end;

begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost);
    mFrame.List.ItemIndex := 2;
    mFrame.Menu.OnPopup(mFrame.Menu);
    Assert.IsNotNull(Item('Schnellkorrektur: raise ergänzen'));
    Assert.IsTrue(Item('Schnellkorrektur').Enabled);
    Assert.IsTrue(Item('Für diese Zeile unterdrücken').Enabled);
    Assert.IsTrue(Item('Regel einstellen').Enabled);
    Assert.IsTrue(Item('Regel abschalten').Enabled);
    Assert.IsTrue(Item('Regel erklären').Enabled);
    // Compilermeldung: kein Unterdrücken, Einstellen, Abschalten oder Erklären.
    // Mehrfachauswahl: ItemIndex fügt nur hinzu, die erste markierte Zeile zählt.
    mFrame.List.ClearSelection;
    mFrame.List.ItemIndex := 4;
    mFrame.Menu.OnPopup(mFrame.Menu);
    Assert.IsFalse(Item('Schnellkorrektur').Enabled, 'Schnellkorrektur');
    Assert.IsFalse(Item('Für diese Zeile unterdrücken').Enabled, 'Unterdrücken');
    Assert.IsFalse(Item('Regel abschalten').Enabled, 'Abschalten');
    Assert.IsTrue(Item('Gehe zu').Enabled, 'Gehe zu');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasProblemsFrameTests.MenuFixAllFollowsSettingAndRule;
var
  mHost: TForm;
  mFrame: TAtlasProblemsFrame;
  mBulk: Boolean;
  mFired: string;

  function Item: TMenuItem;
  var
    mIndex: Integer;
  begin
    Result := nil;
    for mIndex := 0 to mFrame.Menu.Items.Count - 1 do
    begin
      if StripHotkey(mFrame.Menu.Items[mIndex].Caption).StartsWith('Alle sicheren Treffer von') then
      begin
        Exit(mFrame.Menu.Items[mIndex]);
      end;
    end;
  end;

begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost);
    mBulk := False;
    mFired := '';
    mFrame.OnFixAll :=
      procedure(const AFinding: TAtlasFinding)
      begin
        mFired := AFinding.Rule;
      end;
    mFrame.CanFixAll :=
      function: Boolean
      begin
        Result := mBulk;
      end;
    mFrame.List.ItemIndex := 2;
    mFrame.Menu.OnPopup(mFrame.Menu);
    Assert.IsNotNull(Item);
    Assert.IsFalse(Item.Visible, 'fix.bulk aus: kein Eintrag');
    mBulk := True;
    mFrame.Menu.OnPopup(mFrame.Menu);
    Assert.IsTrue(Item.Visible);
    Assert.IsTrue(Item.Enabled);
    Item.Click;
    Assert.AreNotEqual('', mFired);
    Assert.IsTrue(Pos(mFired, StripHotkey(Item.Caption)) > 0, Item.Caption);
    // Compilermeldung: keine Regel, also keine Sammelkorrektur.
    mFrame.List.ClearSelection;
    mFrame.List.ItemIndex := 4;
    mFrame.Menu.OnPopup(mFrame.Menu);
    Assert.IsFalse(Item.Enabled);
    Assert.AreEqual('Alle sicheren Treffer von … korrigieren …', StripHotkey(Item.Caption));
  finally
    mHost.Free;
  end;
end;

procedure TAtlasProblemsFrameTests.SafeCompilerFixesShowTheBulbAndTheMenu;
var
  mHost: TForm;
  mFrame: TAtlasProblemsFrame;
  mSafe: Boolean;
  mFired: string;

  function ItemStarting(const APrefix: string): TMenuItem;
  var
    mIndex: Integer;
  begin
    Result := nil;
    for mIndex := 0 to mFrame.Menu.Items.Count - 1 do
    begin
      if StripHotkey(mFrame.Menu.Items[mIndex].Caption).StartsWith(APrefix) then
      begin
        Exit(mFrame.Menu.Items[mIndex]);
      end;
    end;
  end;

begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost);
    mSafe := False;
    mFired := '';
    mFrame.SafeFix :=
      function(AFinding: TAtlasFinding): Boolean
      begin
        Result := mSafe and (AFinding.Rule = 'W1036');
      end;
    mFrame.OnFixSafe :=
      procedure(const AFinding: TAtlasFinding)
      begin
        mFired := 'safe:' + AFinding.Rule;
      end;
    mFrame.OnFixAll :=
      procedure(const AFinding: TAtlasFinding)
      begin
        mFired := 'all:' + AFinding.Rule;
      end;
    // Ohne sichere Korrektur: keine Marke, Einträge gesperrt (fix.bulk ist nicht angeschlossen).
    mFrame.Refill;
    Assert.IsFalse(mFrame.List.Items[4].SubItems[2].StartsWith(TAtlasCompilerFixes.cBulb));
    mFrame.List.ItemIndex := 4;
    mFrame.Menu.OnPopup(mFrame.Menu);
    Assert.IsTrue(ItemStarting('Sichere Korrektur anwenden').Visible);
    Assert.IsFalse(ItemStarting('Sichere Korrektur anwenden').Enabled);
    Assert.IsFalse(ItemStarting('Alle sicheren Treffer von').Visible, 'ohne fix.bulk und ohne sichere Korrektur');
    // Mit sicherer Korrektur: Glühbirne vor der Meldung, beide Einträge frei.
    mSafe := True;
    mFrame.Refill;
    Assert.IsTrue(mFrame.List.Items[4].SubItems[2].StartsWith(TAtlasCompilerFixes.cBulb));
    mFrame.Menu.OnPopup(mFrame.Menu);
    Assert.IsTrue(ItemStarting('Sichere Korrektur anwenden').Enabled);
    ItemStarting('Sichere Korrektur anwenden').Click;
    Assert.AreEqual('safe:W1036', mFired);
    Assert.IsTrue(ItemStarting('Alle sicheren Treffer von').Visible);
    Assert.IsTrue(ItemStarting('Alle sicheren Treffer von').Enabled);
    Assert.IsTrue(StripHotkey(ItemStarting('Alle sicheren Treffer von').Caption).Contains('W1036'));
    ItemStarting('Alle sicheren Treffer von').Click;
    Assert.AreEqual('all:W1036', mFired);
  finally
    mHost.Free;
  end;
end;

procedure TAtlasProblemsFrameTests.ColumnsCanBeHiddenAndAreRemembered;
var
  mHost: TForm;
  mFrame: TAtlasProblemsFrame;
  mLayout: Integer;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost);
    mLayout := 0;
    mFrame.OnLayout :=
      procedure
      begin
        Inc(mLayout);
      end;
    mFrame.ApplySettings(TAtlasFindingScope.Group, TAtlasFindingGrouping.None, 'rule,kind:90,-message', False);
    // Pflichtspalten bleiben, Meldung ist aus, Regel steht vorn (Reihenfolge der Anzeige).
    Assert.AreEqual(7, Integer(mFrame.List.Columns.Count));
    Assert.Contains(mFrame.ColumnsText, '-message');
    Assert.Contains(mFrame.ColumnsText, 'kind:90');
    Assert.IsTrue(mFrame.ColumnsText.StartsWith('rule'), mFrame.ColumnsText);
    // Ohne Compilermeldungen.
    Assert.AreEqual(2, Integer(mFrame.List.Items.Count));
    Assert.AreEqual(0, mLayout, 'Übernehmen der Einstellungen meldet nichts');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasProblemsFrameTests.ColumnClickShowsSortArrow;
var
  mHost: TForm;
  mFrame: TAtlasProblemsFrame;
  mList: TAtlasListView;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost);
    mList := mFrame.List as TAtlasListView;
    Assert.AreEqual(-1, mList.SortColumn, 'Vorgabe ohne Pfeil');
    mFrame.List.OnColumnClick(mFrame.List, mFrame.List.Columns[1]);
    Assert.AreEqual(1, mList.SortColumn);
    Assert.IsFalse(mList.SortDescending);
    mFrame.List.OnColumnClick(mFrame.List, mFrame.List.Columns[1]);
    Assert.IsTrue(mList.SortDescending, 'zweiter Klick kehrt um');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasProblemsFrameTests.LiveAndPausedAndStatus;
var
  mHost: TForm;
  mFrame: TAtlasProblemsFrame;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost);
    mFrame.SetUpdate(TAtlasProblemsUpdate.Live);
    Assert.AreEqual('● Live', mFrame.LiveLabel.Caption);
    mFrame.SetUpdate(TAtlasProblemsUpdate.Save);
    Assert.AreEqual('Beim Speichern', mFrame.LiveLabel.Caption);
    mFrame.SetUpdate(TAtlasProblemsUpdate.Manual);
    Assert.AreEqual('Manuell', mFrame.LiveLabel.Caption);
    // Die aktuelle Datei prüft die Schaltfläche der Atlas-Statusleiste, das Fenster hat keinen eigenen Knopf.
    Assert.IsFalse(HasButton(mFrame, 'Datei jetzt prüfen'), 'kein Knopf „Datei jetzt prüfen“');
    mFrame.SetStatus('3 Befunde in 2 Dateien');
    Assert.AreEqual('3 Befunde in 2 Dateien', mFrame.StatusLabel.Caption);
    mFrame.SetFindings(nil, '', nil);
    Assert.IsTrue(mFrame.EmptyLabel.Visible);
    Assert.AreEqual('Keine Befunde.', mFrame.EmptyLabel.Caption);
  finally
    mHost.Free;
  end;
end;

procedure TAtlasProblemsFrameTests.ExplainDialogShowsExamples;
var
  mExplanation: TAtlasRuleExplanation;
  mDialog: TAtlasRuleExplainDialog;
begin
  mExplanation := Default(TAtlasRuleExplanation);
  mExplanation.Id := 'empty-except';
  mExplanation.Name := 'Leerer except-Block';
  mExplanation.Description := 'Fehler werden verschluckt.';
  mExplanation.Bad := 'except end;';
  mExplanation.Good := 'except raise; end;';
  mExplanation.Experimental := True;
  mDialog := TAtlasRuleExplainDialog.CreateDialog(nil, mExplanation);
  try
    Assert.AreEqual('Regel empty-except', mDialog.Caption);
    Assert.AreEqual('Leerer except-Block', mDialog.TitleLabel.Caption);
    Assert.IsTrue(mDialog.MarkLabel.Visible);
    Assert.AreEqual('Experimentell', mDialog.MarkLabel.Caption);
    Assert.AreEqual('except end;', mDialog.BadMemo.Lines.Text.Trim);
    Assert.AreEqual('except raise; end;', mDialog.GoodMemo.Lines.Text.Trim);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasProblemsFrameTests.ExplainDialogShowsMessageCause;
var
  mExplanation: TAtlasRuleExplanation;
  mDialog: TAtlasRuleExplainDialog;
  mOpened: string;
begin
  mExplanation := Default(TAtlasRuleExplanation);
  mExplanation.Id := 'E2003';
  mExplanation.Name := 'Undeklarierter Bezeichner';
  mExplanation.Cause := 'Unit fehlt in uses';
  mExplanation.DocWiki := 'https://docwiki.embarcadero.com/RADStudio/Athens/e/index.php?search=E2003';
  mOpened := '';
  mDialog := TAtlasRuleExplainDialog.CreateDialog(nil, mExplanation);
  try
    mDialog.OpenUrl :=
      procedure(AUrl: string)
      begin
        mOpened := AUrl;
      end;
    Assert.AreEqual('Meldung E2003', mDialog.Caption);
    Assert.AreEqual('Unit fehlt in uses', mDialog.CauseLabel.Caption);
    Assert.IsNotNull(mDialog.DocWikiButton);
    mDialog.DocWikiButton.Click;
    Assert.AreEqual(mExplanation.DocWiki, mOpened);
  finally
    mDialog.Free;
  end;
  // Regel: kein Ursachenfeld, kein Knopf.
  mExplanation := Default(TAtlasRuleExplanation);
  mExplanation.Id := 'empty-except';
  mDialog := TAtlasRuleExplainDialog.CreateDialog(nil, mExplanation);
  try
    Assert.IsNull(mDialog.CauseLabel);
    Assert.IsNull(mDialog.DocWikiButton);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasProblemsFrameTests.ExplainDialogShowsTheLocationSections;
var
  mExplanation: TAtlasRuleExplanation;
  mDialog: TAtlasRuleExplainDialog;
  mFixed: Boolean;
  mRule: string;
begin
  mFixed := False;
  mRule := '';
  mDialog := TAtlasRuleExplainDialog.CreateDialog(nil, LocatedExplanation);
  try
    mDialog.Location.OnFix :=
      procedure
      begin
        mFixed := True;
      end;
    mDialog.Location.OnOpenRule :=
      procedure(ARule: string)
      begin
        mRule := ARule;
      end;
    Assert.IsNotNull(mDialog.Location.LikelyLabel);
    Assert.IsNotNull(mDialog.Location.SourceLabel);
    Assert.IsTrue(Pos('U.pas:231', mDialog.Location.SourceLabel.Caption) > 0);
    Assert.IsNotNull(mDialog.Location.FixButton);
    Assert.AreEqual(1, Integer(Length(mDialog.Location.RuleButtons)));
    mDialog.Location.RuleButtons[0].Click;
    Assert.AreEqual('signature-mismatch', mRule);
    // „Korrigieren …“ ruft die Korrektur und schließt die Erklärung.
    mDialog.Location.FixButton.Click;
    Assert.IsTrue(mFixed);
    Assert.AreEqual(Ord(mrOk), Ord(mDialog.ModalResult));
  finally
    mDialog.Free;
  end;
  // Ohne Angaben zur Stelle: wie bisher, keine Abschnitte.
  mExplanation := Default(TAtlasRuleExplanation);
  mExplanation.Id := 'E2003';
  mDialog := TAtlasRuleExplainDialog.CreateDialog(nil, mExplanation);
  try
    Assert.IsNull(mDialog.Location.LikelyLabel);
    Assert.IsNull(mDialog.Location.SourceLabel);
    Assert.IsNull(mDialog.Location.FixButton);
    Assert.AreEqual(0, Integer(Length(mDialog.Location.RuleButtons)));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasProblemsFrameTests.ExplainDialogWrapsLongTextAboveButtons;
var
  mExplanation: TAtlasRuleExplanation;
  mDialog: TAtlasRuleExplainDialog;
  mLabel: TLabel;
  mWideHeight: Integer;
begin
  mExplanation := Default(TAtlasRuleExplanation);
  mExplanation.Id := 'dfm-reference-unit-missing';
  mExplanation.Name := 'Formulardatei verweist auf ein Modul, dessen Unit nicht in den uses steht';
  mExplanation.Description := string.Join(' ', TArray<string>.Create(
    'Eine Property der Formulardatei zeigt auf eine Komponente eines anderen Formulars,',
    'Rahmens oder Datenmoduls, dessen Unit aber weder im interface- noch im implementation-uses steht.',
    'Beim Öffnen des Formulars öffnet die IDE nur die Module aus den uses mit; sonst bleibt der Verweis',
    'leer und geht beim Speichern verloren. Zur Laufzeit löst die VCL den Verweis nur auf, solange ein',
    'Modul dieses Namens existiert. Korrektur: die Unit ins implementation-uses aufnehmen.'));
  mDialog := TAtlasRuleExplainDialog.CreateDialog(nil, mExplanation);
  try
    mLabel := mDialog.DescriptionLabel;
    Assert.AreSame(mDialog.Content, mLabel.Parent);
    Assert.AreSame(mDialog.ButtonBar, mDialog.ActiveControl.Parent, 'Schließen in der Knopfleiste');
    Assert.IsTrue(mLabel.Width > mDialog.Content.ClientWidth div 2, 'Text nutzt die Breite');
    Assert.IsTrue(mLabel.Left + mLabel.Width <= mDialog.Content.ClientWidth, 'Text rechts im Fenster');
    Assert.IsTrue(mLabel.Height > 3 * Abs(mLabel.Font.Height), 'Text bricht um');
    Assert.IsTrue(mDialog.Content.Top + mDialog.Content.Height <= mDialog.ButtonBar.Top, 'Knöpfe unter dem Text');
    mWideHeight := mLabel.Height;
    mDialog.Width := mDialog.Constraints.MinWidth;
    Assert.IsTrue(mLabel.Height > mWideHeight, 'schmaler, also höher');
    Assert.IsTrue(mLabel.Left + mLabel.Width <= mDialog.Content.ClientWidth, 'schmal rechts im Fenster');
  finally
    mDialog.Free;
  end;
end;

/// <summary>Stand der Rollfläche des Erklärungsdialogs, nachdem das Mausrad ACount-mal um ADelta gedreht
/// wurde.</summary>
function ExplainPositionAfterWheel(ADelta, ACount: Integer): Integer;
const
  cLines = 200;
var
  mExplanation: TAtlasRuleExplanation;
  mDialog: TExplainAccess;
  mIndex: Integer;
begin
  mExplanation := Default(TAtlasRuleExplanation);
  mExplanation.Id := 'empty-except';
  mExplanation.Name := 'Leerer except-Block';
  mExplanation.Description := 'Fehler werden verschluckt.';
  for mIndex := 1 to cLines do
  begin
    mExplanation.Bad := mExplanation.Bad + '// Zeile' + #13#10;
  end;
  mDialog := TExplainAccess(TAtlasRuleExplainDialog.CreateDialog(nil, mExplanation));
  try
    mDialog.HandleNeeded;
    mDialog.Content.HandleNeeded;
    for mIndex := 1 to ACount do
    begin
      mDialog.DoMouseWheel([], ADelta, TPoint.Create(0, 0));
    end;
    Result := mDialog.Content.VertScrollBar.Position;
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasProblemsFrameTests.ExplainDialogAddsUpWheelFractions;
const
  cNotch = 120;
  cParts = 4;
var
  mWhole: Integer;
begin
  mWhole := ExplainPositionAfterWheel(-cNotch, 1);
  Assert.IsTrue(mWhole > 0, 'eine ganze Raste rollt');
  Assert.AreEqual(mWhole, ExplainPositionAfterWheel(-cNotch div cParts, cParts));
end;

procedure TAtlasProblemsFrameTests.ExplainDialogStacksExamplesWithoutNeedlessScrollBars;
var
  mExplanation: TAtlasRuleExplanation;
  mDialog: TAtlasRuleExplainDialog;
begin
  mExplanation := Default(TAtlasRuleExplanation);
  mExplanation.Id := 'dfm-reference-unit-missing';
  mExplanation.Name := 'Verweis';
  mExplanation.Description := 'Unit fehlt.';
  mExplanation.Bad := '// Unit2.dfm: Connection = Form1.Connection'#13#10'implementation'#13#10#13#10'{$R *.dfm}';
  mExplanation.Good := 'implementation'#13#10#13#10'uses'#13#10'  Unit1; // ' + StringOfChar('x', 600);
  mDialog := TAtlasRuleExplainDialog.CreateDialog(nil, mExplanation);
  try
    Assert.AreEqual('Falsch:', mDialog.BadHeading.Caption);
    Assert.AreEqual('Richtig:', mDialog.GoodHeading.Caption);
    Assert.IsTrue(mDialog.BadHeading.Top < mDialog.BadMemo.Top, 'Falsch: über dem Beispiel');
    Assert.IsTrue(mDialog.BadMemo.Top < mDialog.GoodHeading.Top, 'Richtig: unter dem ersten Beispiel');
    Assert.IsTrue(mDialog.GoodHeading.Top < mDialog.GoodMemo.Top, 'Richtig: über dem Beispiel');
    Assert.AreEqual<System.UITypes.TScrollStyle>(ssNone, mDialog.BadMemo.ScrollBars, 'kurze Zeilen ohne Rollleiste');
    Assert.AreEqual<System.UITypes.TScrollStyle>(ssHorizontal, mDialog.GoodMemo.ScrollBars, 'überlange Zeile rollt waagrecht');
    Assert.IsTrue(mDialog.BadMemo.Height > 4 * Abs(mDialog.BadMemo.Font.Height), 'vier Zeilen hoch');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasProblemsFrameTests.OpenFirstPinsDimsAndSkipsSections;
var
  mHost: TForm;
  mFrame: TAtlasProblemsFrame;
  mKey: Word;
  mSaved: Boolean;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost);
    mFrame.ApplyTierSettings(True, TAtlasClosedUnits.Dimmed, True);
    Assert.IsTrue(mFrame.OpenFirst);
    Assert.IsTrue(mFrame.OpenFirstButton.Down);
    mFrame.SetOpenFiles('C:\P\Lager.pas', ['C:\P\Lager.pas'], True);
    Assert.AreEqual(6, Integer(mFrame.List.Items.Count));
    Assert.AreEqual(#$25BE' '#$D83D#$DCCC' Lager.pas (1) '#$00B7' aktiver Editor', mFrame.List.Items[0].SubItems[0]);
    Assert.AreEqual(1, mFrame.List.Items[1].ImageIndex, 'aktive Unit mit normalem Symbol');
    Assert.AreEqual('Nicht geöffnet '#$00B7' 1 Units '#$00B7' 2 Befunde', mFrame.List.Items[2].SubItems[0]);
    Assert.AreEqual(-1, mFrame.List.Items[2].ImageIndex, 'Trennzeile ohne Symbol');
    Assert.AreEqual(#$25BE' Kunde.pas (2) '#$00B7' nicht geöffnet', mFrame.List.Items[3].SubItems[0]);
    Assert.AreEqual(3, mFrame.List.Items[4].ImageIndex, 'ausgegrautes Fehlersymbol');
    // ↓ von der letzten Zeile der aktiven Unit springt über die Trennzeile.
    mFrame.List.ItemIndex := 1;
    mFrame.View.Select(1);
    mKey := VK_DOWN;
    mFrame.List.OnKeyDown(mFrame.List, mKey, []);
    Assert.AreEqual(0, Integer(mKey));
    Assert.AreEqual(3, mFrame.List.ItemIndex);
    // Knopf aus: wie #909, und die Einstellung wird gespeichert.
    mSaved := False;
    mFrame.OnLayout :=
      procedure
      begin
        mSaved := True;
      end;
    mFrame.OpenFirstButton.Down := False;
    mFrame.OpenFirstButton.OnClick(mFrame.OpenFirstButton);
    Assert.IsTrue(mSaved);
    Assert.IsFalse(mFrame.OpenFirst);
    Assert.AreEqual(5, Integer(mFrame.List.Items.Count));
    Assert.AreEqual(#$25BE' Kunde.pas (2)', mFrame.List.Items[0].SubItems[0]);
  finally
    mHost.Free;
  end;
end;

procedure TAtlasProblemsFrameTests.RefillReselectsWithoutFetchingEveryRow;
var
  mHost: TForm;
  mFrame: TAtlasProblemsFrame;
  mCounter: TFetchCounter;
  mProblems: TArray<TAtlasProblem>;
  mIndex: Integer;
begin
  SetLength(mProblems, 300);
  for mIndex := 0 to High(mProblems) do
  begin
    mProblems[mIndex] := Problem(mIndex, 'Atlas', 'empty-except', 'Leerer except-Block', TAtlasProblemSeverity.Warning,
      '');
  end;
  mHost := TForm.CreateNew(nil);
  mCounter := TFetchCounter.Create;
  try
    mFrame := NewFrame(mHost);
    mFrame.SetFindings(TAtlasFindings.FromProblems('C:\P\Kunde.pas', mProblems, nil), 'C:\P\Kunde.pas', nil);
    // Zwei Zeilen markiert, dann wählt die Sicht eine dritte.
    mFrame.List.ItemIndex := 1;
    mFrame.List.ItemIndex := 2; // lsp-ignore: duplicate-assignment -- markiert eine zweite Zeile (Mehrfachauswahl)
    Assert.AreEqual(2, Integer(mFrame.List.SelCount));
    mCounter.Inner := mFrame.List.OnData;
    mFrame.List.OnData := mCounter.Fetch;
    try
      mFrame.View.Select(4);
      mFrame.Refill;
    finally
      mFrame.List.OnData := mCounter.Inner;
    end;
    Assert.AreEqual(1, Integer(mFrame.List.SelCount));
    Assert.AreEqual(4, mFrame.List.ItemIndex);
    // Mit ClearSelection holte das jede der 301 Zeilen mindestens einmal.
    Assert.IsTrue(mCounter.Count < 30, Format('%d Abrufe für %d Zeilen', [mCounter.Count, mFrame.List.Items.Count]));
  finally
    mHost.Free;
    mCounter.Free;
  end;
end;

/// <summary>Englische Texte der Bereichsliste (Markierung des aktiven Projekts, Einstellung).</summary>
procedure CheckScopeTextsEnglish;
begin
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('Atlas.Tests (active)', Format(TAtlasProblemsScopeBox.Text(TAtlasScopeBoxText.ActiveMark),
    ['Atlas.Tests']));
  Assert.AreEqual('Individual projects of the group in the window''s scope list',
    TAtlasProblemsScopeBox.Text(TAtlasScopeBoxText.Setting));
end;

procedure TAtlasProblemsFrameTests.ScopeListOffersGroupProjects;
var
  mHost: TForm;
  mFrame: TAtlasProblemsFrame;
  mScopes, mLayouts: Integer;
  mProjects: TArray<TAtlasScopeProject>;
begin
  mScopes := 0;
  mLayouts := 0;
  mProjects := TArray<TAtlasScopeProject>.Create(TAtlasScopeProject.Create('C:\G\Atlas.Common.dproj', False),
    TAtlasScopeProject.Create('C:\G\Atlas.IDE.Base.dproj', True));
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost);
    mFrame.OnScope :=
      procedure(AScope: TAtlasFindingScope)
      begin
        Inc(mScopes);
      end;
    mFrame.OnLayout :=
      procedure
      begin
        Inc(mLayouts);
      end;
    mFrame.ScopeBox.HandleNeeded;
    Assert.AreEqual(3, Integer(mFrame.ScopeBox.Items.Count), 'ohne Gruppe nur die festen Einträge');
    Assert.AreEqual('Aktuelles Projekt', mFrame.ScopeBox.Items[1]);
    mFrame.SetScopeProjects(mProjects);
    Assert.AreEqual(6, Integer(mFrame.ScopeBox.Items.Count), 'Trennstrich und zwei Projekte');
    Assert.AreEqual('Atlas.Common', mFrame.ScopeBox.Items[4]);
    Assert.AreEqual('Atlas.IDE.Base (aktiv)', mFrame.ScopeBox.Items[5]);
    Assert.AreEqual(2, mFrame.ScopeBox.ItemIndex, 'Projektgruppe bleibt gewählt');
    // Trennstrich: die vorige Wahl bleibt.
    mFrame.ScopeBox.ItemIndex := 3;
    mFrame.ScopeBox.OnChange(mFrame.ScopeBox);
    Assert.AreEqual(2, mFrame.ScopeBox.ItemIndex);
    Assert.AreEqual(0, mScopes);
    // Einzelprojekt wählen.
    mFrame.ScopeBox.ItemIndex := 4;
    mFrame.ScopeBox.OnChange(mFrame.ScopeBox);
    Assert.AreEqual<TAtlasFindingScope>(TAtlasFindingScope.Project, mFrame.Scope);
    Assert.AreEqual('Atlas.Common', mFrame.ScopeProject);
    Assert.AreEqual(1, mScopes);
    Assert.AreEqual(1, mLayouts);
    // Das Projekt verlässt die Gruppe: aktives Projekt, gespeichert über OnLayout.
    mFrame.SetScopeProjects(TArray<TAtlasScopeProject>.Create(mProjects[1],
      TAtlasScopeProject.Create('C:\G\Atlas.Tests.dproj', False)));
    Assert.AreEqual('', mFrame.ScopeProject);
    Assert.AreEqual(1, mFrame.ScopeBox.ItemIndex);
    Assert.AreEqual(2, mLayouts);
    // Gespeichertes Einzelprojekt beim Start; Schalter aus: nur die festen Einträge.
    mFrame.ApplyScopeSettings(True, 'Atlas.Tests');
    Assert.AreEqual(5, mFrame.ScopeBox.ItemIndex);
    mFrame.ApplyScopeSettings(False, 'Atlas.Tests');
    Assert.AreEqual(3, Integer(mFrame.ScopeBox.Items.Count));
    Assert.AreEqual('', mFrame.ScopeProject);
    Assert.AreEqual(1, mFrame.ScopeBox.ItemIndex);
  finally
    mHost.Free;
  end;
  CheckScopeTextsEnglish;
end;

procedure TAtlasProblemsFrameTests.ScopeRefreshKeepsHighlightOfOpenList;
var
  mHost: TForm;
  mFrame: TAtlasProblemsFrame;
  mProjects: TArray<TAtlasScopeProject>;
begin
  mProjects := TArray<TAtlasScopeProject>.Create(TAtlasScopeProject.Create('C:\G\Atlas.Common.dproj', False),
    TAtlasScopeProject.Create('C:\G\Atlas.IDE.Base.dproj', True));
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost);
    mFrame.ScopeBox.HandleNeeded;
    mFrame.SetScopeProjects(mProjects);
    Assert.AreEqual(2, mFrame.ScopeBox.ItemIndex, 'Projektgruppe gewählt');
    // Maus über „Aktuelle Datei“ in der offenen Liste: Windows setzt die Markierung ohne OnChange.
    SendMessage(mFrame.ScopeBox.Handle, CB_SETCURSEL, 0, 0);
    mFrame.SetScopeProjects(mProjects);
    Assert.AreEqual(0, mFrame.ScopeBox.ItemIndex, 'Tick ohne Änderung lässt die Markierung stehen');
    Assert.AreEqual<TAtlasFindingScope>(TAtlasFindingScope.Group, mFrame.Scope, 'Wahl erst mit OnChange');
    // Neue Projekte: Einträge neu, Markierung wieder auf der Wahl.
    mFrame.SetScopeProjects(TArray<TAtlasScopeProject>.Create(mProjects[1]));
    Assert.AreEqual(2, mFrame.ScopeBox.ItemIndex, 'neue Einträge zeigen die Wahl');
  finally
    mHost.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasProblemsFrameTests);

end.
