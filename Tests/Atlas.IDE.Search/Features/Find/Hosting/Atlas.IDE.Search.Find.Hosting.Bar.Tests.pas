unit Atlas.IDE.Search.Find.Hosting.Bar.Tests;

// Suchleiste der Atlas-Suche (#878): Felder nach der Suche setzen und
// zurücklesen, Bereich Auswahl nur mit Auswahl, Füllen erst mit Fenster
// (Teile setzen und Suche lesen auch ohne, Delphi 12),
// Tasten Enter/Umschalt+Enter/F3/Esc und Meldung jeder Änderung. Dazu (#893)
// Teile nach den Einstellungen, Ersetzen-Zeile mit Tasten, Fehler- und
// Vorschauzeile und Verlauf mit Pfeil hoch/runter, ohne Vervollständigung beim
// Tippen.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasSearchBarTests = class
  private
    FLanguage: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure PrepareFillsFieldsAndQueryReadsThemBack;
    [Test]
    procedure SelectionScopeOnlyWithSelection;
    [Test]
    procedure PrepareBeforeWindowIsAppliedWithWindow;
    /// <summary>Delphi 12: Features vor dem Einhängen (CreateBar) legte für ItemIndex ein Fenster an und scheiterte
    /// ohne Eltern; nach drei Versuchen schaltete die Sicherung die Suche ab.</summary>
    [Test]
    procedure FeaturesBeforeWindowNeedNoWindow;
    [Test]
    procedure KeysCallTheEvents;
    /// <summary>„In Meldungen“ sagt dem Aufrufer, dass auch eine fertige Suche neu beginnen soll (#4306).</summary>
    [Test]
    procedure ListButtonAsksForANewList;
    [Test]
    procedure ChangesAreReportedButNotWhilePreparing;
    [Test]
    procedure EnteringAFieldIsReported;
    [Test]
    procedure FeaturesShowReplaceRegexAndFileScopes;
    [Test]
    procedure ReplaceKeysCallTheEvents;
    [Test]
    procedure ErrorAndPreviewShowInTheInfoRow;
    /// <summary>Ohne Treffer wird der Rahmen des Suchfelds rot; dabei legt die VCL weder Rahmen noch Feld neu an,
    /// sonst ginge der Fokus verloren und das Feld nähme keine Eingabe mehr an.</summary>
    [Test]
    procedure NoHitsKeepsTheSearchFieldAndItsFocus;
    [Test]
    procedure ArrowKeysWalkTheHistory;
    /// <summary>#1243: Bearbeitungstasten bleiben im Suchfeld, Enter/F3/Esc nicht.</summary>
    [Test]
    procedure EditingKeysStayInTheField;
    /// <summary>Gesucht wird, was getippt ist: Die Vervollständigung aus dem Verlauf ändert den Text ohne OnChange,
    /// die Suche liefe sonst mit dem alten Text und spränge zu dessen Treffern.</summary>
    [Test]
    procedure TypedTextIsNotCompletedFromTheHistory;
    /// <summary>#2287: Das Maskenfeld gibt es nur mit search.fileMasks, search.multiFile und einem Bereich über
    /// Dateien.</summary>
    [Test]
    procedure MaskFieldOnlyForFileScopes;
    [Test]
    procedure InvalidMaskShowsError;
    [Test]
    procedure QueryCarriesMasks;
    /// <summary>Pfeil hoch/runter im Maskenfeld blättert im Verlauf der Masken; Vorgabe nur in ein leeres Feld.
    /// </summary>
    [Test]
    procedure MaskHistoryAndDefault;
    [Test]
    procedure PreserveCaseSwitch;
    /// <summary>Schalter „Wert“ (#2607): nur mit search.value, schaltet die übrigen Optionen ab.</summary>
    [Test]
    procedure ValueSwitch;
    /// <summary>Bereiche des Verlaufs (#2289): nur mit search.history.vcs, ohne Maskenfeld; „Zuletzt entfernt“ meldet
    /// sein Ereignis.</summary>
    [Test]
    procedure HistoryScopes;
    [Test]
    procedure SnippetMenuInsertsAndSwitchesRegexOn;
    [Test]
    procedure SnippetMenuGraysCommentsInIdentifierMode;
    [Test]
    procedure SnippetMenuReportsInvalidOwnSnippets;
    /// <summary>Ohne Beschriftungen (#3552): ↑, ↓ und Zähler in der Gruppe des Suchfelds, Hinweistexte in den
    /// Feldern, Optionen als Umschalter.</summary>
    [Test]
    procedure ArrowsAndCounterBesideTheField;
    /// <summary>Schmaler Editor (#3552): Gruppen brechen um, die Leiste wird höher, Schließen bleibt oben rechts.
    /// </summary>
    [Test]
    procedure NarrowBarWrapsGroups;
    /// <summary>Erstes Strg+F: Leiste ohne Parent erzeugt, dann unten in einen breiten Editor gehängt; eine Zeile,
    /// nicht nach der Startbreite umgebrochen.</summary>
    [Test]
    procedure BarBuiltWithoutParentFitsWideHost;
    /// <summary>Ohne Treffer (#3552): „0 von 0“ und das Suchfeld rot umrandet, mit Treffern nicht mehr.</summary>
    [Test]
    procedure NoHitsMarkTheField;
  end;

implementation

uses
  Atlas.IDE.Search.Find.Hosting.Texts,
  System.SysUtils,
  System.Classes,
  Winapi.Windows,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.Forms,
  Atlas.IDE.Search.Find.Internals.Matching,
  Atlas.IDE.Search.Find.Hosting.History,
  Atlas.IDE.Search.Find.Internals.FileMasks,
  Atlas.IDE.Search.Find.Hosting.Bar,
  Atlas.IDE.Search.Find.Hosting.BarParts,
  Atlas.IDE.Search.Find.Contract,
  Atlas.IDE.Search.Find.Providers.Logic,
  Atlas.IDE.Search.Find.Providers.RegexSnippets,
  Atlas.IDE.Search.Find.Hosting.SnippetMenu,
  Atlas.IDE.Search.Find.Hosting.BarSnippets,
  Atlas.IDE.Search.Find.Hosting.Services;

function NewHost: TForm;
begin
  Result := TForm.CreateNew(nil);
  Result.SetBounds(0, 0, 1200, 200);
end;

function NewBar(AHost: TForm): TAtlasSearchBar;
begin
  Result := TAtlasSearchBar.Create(AHost);
  Result.Parent := AHost;
  Result.HandleNeeded;
end;

function SampleQuery: TAtlasSearchQuery;
begin
  Result := Default(TAtlasSearchQuery);
  Result.Text := 'Open';
  Result.Options := TAtlasSearchOptions.Create(False, False, True);
  Result.Scope := TAtlasSearchScope.Method;
  Result.Level := 1;
end;

procedure Press(ABar: TAtlasSearchBar; AKey: Word; AShift: TShiftState);
var
  mKey: Word;
begin
  mKey := AKey;
  ABar.Parts.TextEdit.OnKeyDown(ABar.Parts.TextEdit, mKey, AShift);
  Assert.AreEqual(0, Integer(mKey), 'Taste verbraucht');
end;

{ TAtlasSearchBarTests }

procedure TAtlasSearchBarTests.Setup;
var
  mServices: TAtlasFindServices;
  mLogic: IAtlasFindLogic;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  mLogic := TAtlasFindLogic.Create(nil, nil);
  mServices := Default(TAtlasFindServices);
  mServices.Logic := mLogic;
  mServices.Snippets := TAtlasRegexSnippets.Create;
  UseFindServices(mServices);
end;

procedure TAtlasSearchBarTests.TearDown;
begin
  UseFindServices(Default(TAtlasFindServices));
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasSearchBarTests.PrepareFillsFieldsAndQueryReadsThemBack;
var
  mHost: TForm;
  mBar: TAtlasSearchBar;
  mQuery: TAtlasSearchQuery;
begin
  mHost := NewHost;
  try
    mBar := NewBar(mHost);
    mBar.Prepare(SampleQuery, ['procedure Inner;', 'function ReadLocation: Boolean;'], False);
    Assert.AreEqual('Open', mBar.Parts.TextEdit.Text);
    Assert.AreEqual(2, Integer(mBar.Parts.ScopeBox.Items.Count), 'Methode und Unit, keine Auswahl');
    Assert.AreEqual(Ord(TAtlasSearchScope.Method), mBar.Parts.ScopeBox.ItemIndex);
    Assert.AreEqual(1, mBar.Parts.LevelBox.ItemIndex);
    Assert.IsTrue(mBar.Parts.LevelBox.Visible, 'Stufe nur bei Methode');
    Assert.IsTrue(mBar.Parts.IdentifierBox.Checked);
    Assert.IsFalse(mBar.Parts.CaseBox.Enabled, 'Bezeichner-Modus ohne Groß-/Kleinschreibung');
    Assert.IsFalse(mBar.Parts.WholeBox.Enabled);
    mQuery := mBar.Query;
    Assert.AreEqual('Open', mQuery.Text);
    Assert.IsTrue(mQuery.Options.Identifier);
    Assert.AreEqual(Ord(TAtlasSearchScope.Method), Ord(mQuery.Scope));
    Assert.AreEqual(1, mQuery.Level);
    // Unit: keine Stufe.
    mBar.Parts.ScopeBox.ItemIndex := Ord(TAtlasSearchScope.UnitFile);
    mBar.Parts.ScopeBox.OnChange(mBar.Parts.ScopeBox);
    Assert.IsFalse(mBar.Parts.LevelBox.Visible);
    Assert.AreEqual(Ord(TAtlasSearchScope.UnitFile), Ord(mBar.Query.Scope));
  finally
    mHost.Free;
  end;
end;

procedure TAtlasSearchBarTests.SelectionScopeOnlyWithSelection;
var
  mHost: TForm;
  mBar: TAtlasSearchBar;
  mQuery: TAtlasSearchQuery;
begin
  mHost := NewHost;
  try
    mBar := NewBar(mHost);
    mQuery := SampleQuery;
    mQuery.Scope := TAtlasSearchScope.Selection;
    mBar.Prepare(mQuery, nil, False);
    Assert.AreEqual(Ord(TAtlasSearchScope.UnitFile), mBar.Parts.ScopeBox.ItemIndex, 'ohne Auswahl die Unit');
    Assert.IsFalse(mBar.Parts.LevelBox.Visible);
    mBar.Prepare(mQuery, nil, True);
    Assert.AreEqual(3, Integer(mBar.Parts.ScopeBox.Items.Count));
    Assert.AreEqual(Ord(TAtlasSearchScope.Selection), mBar.Parts.ScopeBox.ItemIndex);
    Assert.AreEqual(Ord(TAtlasSearchScope.Selection), Ord(mBar.Query.Scope));
  finally
    mHost.Free;
  end;
end;

procedure TAtlasSearchBarTests.PrepareBeforeWindowIsAppliedWithWindow;
var
  mHost: TForm;
  mBar: TAtlasSearchBar;
begin
  mHost := NewHost;
  try
    mBar := TAtlasSearchBar.Create(mHost);
    mBar.Prepare(SampleQuery, ['procedure Inner;'], False);
    // Ohne Fenster lassen sich die Listen nicht füllen; Prepare merkt sich die Suche.
    Assert.IsFalse(mBar.HandleAllocated);
    mBar.Parent := mHost;
    mBar.HandleNeeded;
    Assert.AreEqual(2, Integer(mBar.Parts.ScopeBox.Items.Count));
    Assert.AreEqual('Open', mBar.Parts.TextEdit.Text);
    Assert.AreEqual(0, mBar.Parts.LevelBox.ItemIndex, 'zu hohe Stufe fällt auf die innerste');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasSearchBarTests.FeaturesBeforeWindowNeedNoWindow;
var
  mHost: TForm;
  mBar: TAtlasSearchBar;
begin
  mHost := NewHost;
  try
    // Wie TAtlasIdeSearch.CreateBar: ohne Eltern anlegen, Teile setzen, erst danach einhängen.
    mBar := TAtlasSearchBar.Create(mHost);
    mBar.Features := TAtlasSearchBarFeatures.Create(True, True, True, False);
    Assert.IsFalse(mBar.HandleAllocated, 'Features darf kein Fenster anlegen');
    Assert.IsFalse(mBar.Parts.ScopeBox.HandleAllocated, 'auch nicht für die Bereichsliste');
    Assert.IsFalse(mBar.Parts.LevelBox.HandleAllocated, 'auch nicht für die Stufenliste');
    Assert.AreEqual(Ord(TAtlasSearchScope.UnitFile), Ord(mBar.Query.Scope), 'ohne Fenster der Bereich der Vorgabe');
    mBar.Prepare(SampleQuery, ['procedure Outer;', 'procedure Inner;'], False);
    Assert.AreEqual(Ord(TAtlasSearchScope.Method), Ord(mBar.Query.Scope), 'ohne Fenster der vorbereitete Bereich');
    Assert.AreEqual(1, mBar.Query.Level, 'ohne Fenster die vorbereitete Stufe');
    Assert.IsFalse(mBar.HandleAllocated, 'Query darf kein Fenster anlegen');
    mBar.Parent := mHost;
    mBar.HandleNeeded;
    Assert.AreEqual(5, Integer(mBar.Parts.ScopeBox.Items.Count), 'Unit, Methode, offene Dateien, Projekt, Projektgruppe');
    Assert.AreEqual(Ord(TAtlasSearchScope.Method), Ord(mBar.Query.Scope));
    Assert.AreEqual(1, mBar.Parts.LevelBox.ItemIndex);
    Assert.IsTrue(mBar.Parts.LevelBox.Visible, 'Stufe sichtbar bei Bereich Methode');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasSearchBarTests.KeysCallTheEvents;
var
  mHost: TForm;
  mBar: TAtlasSearchBar;
  mLog: string;
begin
  mHost := NewHost;
  try
    mBar := NewBar(mHost);
    mBar.Prepare(SampleQuery, nil, False);
    mLog := '';
    mBar.Events.OnStep :=
      procedure(ABackward: Boolean)
      begin
        if ABackward then
        begin
          mLog := mLog + 'zurück;';
        end
        else
        begin
          mLog := mLog + 'vor;';
        end;
      end;
    mBar.Events.OnList :=
      procedure
      begin
        mLog := mLog + 'liste;';
      end;
    mBar.Events.OnClose :=
      procedure
      begin
        mLog := mLog + 'zu;';
      end;
    Press(mBar, VK_RETURN, []);
    Assert.AreEqual('vor;liste;', mLog, 'Enter: weiter und Liste');
    mLog := '';
    Press(mBar, VK_RETURN, [ssShift]);
    Assert.AreEqual('zurück;', mLog, 'Umschalt+Enter: zurück ohne Liste');
    mLog := '';
    Press(mBar, VK_F3, []);
    Press(mBar, VK_F3, [ssShift]);
    Assert.AreEqual('vor;zurück;', mLog);
    mLog := '';
    Press(mBar, VK_ESCAPE, []);
    Assert.AreEqual('zu;', mLog);
    // Ohne Liste in den Meldungen (search.resultsInMessages aus) springt Enter nur.
    mLog := '';
    mBar.SetListVisible(False);
    Press(mBar, VK_RETURN, []);
    Assert.AreEqual('vor;', mLog);
  finally
    mHost.Free;
    mLog := '';
  end;
end;

procedure TAtlasSearchBarTests.ChangesAreReportedButNotWhilePreparing;
var
  mHost: TForm;
  mBar: TAtlasSearchBar;
  mCount: Integer;
begin
  mHost := NewHost;
  try
    mBar := NewBar(mHost);
    mCount := 0;
    mBar.Events.OnQueryChanged :=
      procedure
      begin
        Inc(mCount);
      end;
    mBar.Prepare(SampleQuery, ['procedure Inner;'], False);
    Assert.AreEqual(0, mCount, 'Vorbelegen meldet nichts');
    // Text per Programm löst bei TComboBox kein OnChange aus: wie beim Tippen melden.
    mBar.Parts.TextEdit.Text := 'Close';
    mBar.Parts.TextEdit.OnChange(mBar.Parts.TextEdit);
    Assert.AreEqual(1, mCount);
    Assert.AreEqual('Close', mBar.Query.Text);
    mBar.Parts.IdentifierBox.Checked := False;
    Assert.AreEqual(2, mCount);
    Assert.IsTrue(mBar.Parts.CaseBox.Enabled, 'ohne Bezeichner-Modus wieder wählbar');
    mBar.SetCounter('3 von 9', False);
    Assert.AreEqual('3 von 9', mBar.Parts.CounterLabel.Caption);
  finally
    mHost.Free;
  end;
end;

procedure TAtlasSearchBarTests.EnteringAFieldIsReported;
var
  mHost: TForm;
  mBar: TAtlasSearchBar;
  mEntered: TArray<TObject>;
begin
  mHost := NewHost;
  try
    mBar := NewBar(mHost);
    mEntered := nil;
    mBar.Events.OnControlEnter :=
      procedure(AControl: TWinControl)
      begin
        mEntered := mEntered + [AControl];
      end;
    mBar.Parts.TextEdit.OnEnter(mBar.Parts.TextEdit);
    mBar.Parts.ScopeBox.OnEnter(mBar.Parts.ScopeBox);
    mBar.Parts.IdentifierBox.OnEnter(mBar.Parts.IdentifierBox);
    Assert.AreEqual(3, Integer(Length(mEntered)));
    Assert.AreSame(mBar.Parts.TextEdit, mEntered[0]);
    Assert.AreSame(mBar.Parts.ScopeBox, mEntered[1]);
    Assert.AreSame(mBar.Parts.IdentifierBox, mEntered[2]);
  finally
    mHost.Free;
    mEntered := nil;
  end;
end;

procedure PressIn(AControl: TWinControl; AKey: Word; AShift: TShiftState);
var
  mKey: Word;
begin
  mKey := AKey;
  if AControl is TComboBox then
  begin
    TComboBox(AControl).OnKeyDown(AControl, mKey, AShift);
  end;
  Assert.AreEqual(0, Integer(mKey), 'Taste verbraucht');
end;

procedure TAtlasSearchBarTests.FeaturesShowReplaceRegexAndFileScopes;
var
  mHost: TForm;
  mBar: TAtlasSearchBar;
begin
  mHost := NewHost;
  try
    mBar := NewBar(mHost);
    mBar.Prepare(SampleQuery, nil, False);
    // Vorgabe: alles aus wie vor #893.
    Assert.IsFalse(mBar.Parts.ToggleButton.Visible);
    Assert.IsFalse(mBar.Parts.RegexBox.Visible);
    mBar.ReplaceShown := True;
    Assert.IsFalse(mBar.ReplaceShown, 'ohne search.replace keine Ersetzen-Zeile');
    Assert.AreEqual(2, Integer(mBar.Parts.ScopeBox.Items.Count));
    mBar.Features := TAtlasSearchBarFeatures.Create(True, True, True, False);
    Assert.IsTrue(mBar.Parts.ToggleButton.Visible);
    Assert.IsTrue(mBar.Parts.RegexBox.Visible);
    Assert.AreEqual(5, Integer(mBar.Parts.ScopeBox.Items.Count), 'Unit, Methode, offene Dateien, Projekt, Projektgruppe');
    Assert.AreEqual(TAtlasFindStrings.Text(TAtlasFindTextId.SearchScopeProject), mBar.Parts.ScopeBox.Items[3]);
    mBar.ReplaceShown := True;
    Assert.IsTrue(mBar.Parts.ReplaceRow.Visible);
    mBar.Parts.RegexBox.Checked := True;
    Assert.IsTrue(mBar.Query.Options.Regex);
    // search.regex aus: Option weg, Suche ohne Regex.
    mBar.Features := TAtlasSearchBarFeatures.Create(True, False, False, False);
    Assert.IsFalse(mBar.Parts.RegexBox.Visible);
    Assert.IsFalse(mBar.Query.Options.Regex);
    Assert.AreEqual(2, Integer(mBar.Parts.ScopeBox.Items.Count), 'ohne search.multiFile nur die Bereiche aus #878');
    mBar.Features := TAtlasSearchBarFeatures.Create(False, False, False, False);
    Assert.IsFalse(mBar.ReplaceShown);
    Assert.IsFalse(mBar.Parts.ReplaceRow.Visible);
  finally
    mHost.Free;
  end;
end;

procedure TAtlasSearchBarTests.ListButtonAsksForANewList;
var
  mHost: TForm;
  mBar: TAtlasSearchBar;
  mLog: string;
begin
  mHost := NewHost;
  try
    mBar := NewBar(mHost);
    mBar.Prepare(SampleQuery, nil, False);
    mLog := '';
    mBar.Events.OnList :=
      procedure
      begin
        mLog := mLog + 'liste;';
      end;
    mBar.Events.OnListAgain :=
      procedure
      begin
        mLog := mLog + 'neu;';
      end;
    mBar.Parts.ListButton.Click;
    Assert.AreEqual('neu;', mLog);
  finally
    mHost.Free;
    mLog := '';
  end;
end;

procedure TAtlasSearchBarTests.ReplaceKeysCallTheEvents;
var
  mHost: TForm;
  mBar: TAtlasSearchBar;
  mLog: string;
begin
  mHost := NewHost;
  try
    mBar := NewBar(mHost);
    mBar.Features := TAtlasSearchBarFeatures.Create(True, True, False, False);
    mBar.Prepare(SampleQuery, nil, False);
    mBar.ReplaceShown := True;
    mLog := '';
    mBar.Events.OnReplace :=
      procedure
      begin
        mLog := mLog + 'eins;';
      end;
    mBar.Events.OnReplaceAll :=
      procedure
      begin
        mLog := mLog + 'alle;';
      end;
    mBar.Events.OnStep :=
      procedure(ABackward: Boolean)
      begin
        mLog := mLog + 'vor;';
      end;
    PressIn(mBar.Parts.ReplaceEdit, VK_RETURN, []);
    PressIn(mBar.Parts.ReplaceEdit, VK_RETURN, [ssCtrl]);
    Assert.AreEqual('eins;alle;', mLog, 'Enter ersetzt einen, Strg+Enter alle');
    mLog := '';
    PressIn(mBar.Parts.ReplaceEdit, VK_F3, []);
    Assert.AreEqual('vor;', mLog, 'F3 springt auch im Ersetzen-Feld');
  finally
    mHost.Free;
    mLog := '';
  end;
end;

procedure TAtlasSearchBarTests.ErrorAndPreviewShowInTheInfoRow;
var
  mHost: TForm;
  mBar: TAtlasSearchBar;
begin
  mHost := NewHost;
  try
    mBar := NewBar(mHost);
    mBar.Features := TAtlasSearchBarFeatures.Create(True, True, False, False);
    mBar.Prepare(SampleQuery, nil, False);
    mBar.SetError('missing )', False);
    Assert.IsTrue(mBar.HasError);
    Assert.AreEqual('Ungültiger Ausdruck: missing )', mBar.InfoText);
    mBar.SetError('', False);
    Assert.IsFalse(mBar.HasError);
    Assert.AreEqual('', mBar.InfoText);
    mBar.SetPreview('IntToStr(Kunde.Nr)', 'Kunde.Nr.ToString');
    Assert.AreEqual('Vorschau: IntToStr(Kunde.Nr) → Kunde.Nr.ToString', mBar.InfoText);
    mBar.SetNotice('12 Ersetzungen in 3 Dateien');
    Assert.AreEqual('Vorschau: IntToStr(Kunde.Nr) → Kunde.Nr.ToString   ·   12 Ersetzungen in 3 Dateien',
      mBar.InfoText, 'Vorschau und Meldung nach dem Ersetzen');
    mBar.ClearPreview;
    Assert.AreEqual('12 Ersetzungen in 3 Dateien', mBar.InfoText);
  finally
    mHost.Free;
  end;
end;

procedure TAtlasSearchBarTests.NoHitsKeepsTheSearchFieldAndItsFocus;
var
  mHost: TForm;
  mBar: TAtlasSearchBar;
  mFrame: HWND;
  mField: HWND;
begin
  mHost := NewHost;
  try
    mBar := NewBar(mHost);
    mBar.Prepare(SampleQuery, nil, False);
    mFrame := mBar.Parts.TextFrame.Handle;
    mField := mBar.Parts.TextEdit.Handle;
    // Malt der Stil den Rahmen, kommt die Farbe nie an (Handtest 2.4.1: nicht mehr rot).
    Assert.IsFalse(seClient in mBar.Parts.TextFrame.StyleElements, 'Rahmen ohne Stil');
    Assert.IsFalse(mBar.Parts.TextFrame.ParentBackground, 'Rahmen mit eigener Farbe');
    Assert.IsFalse(seClient in mBar.Parts.MaskFrame.StyleElements, 'Maskenrahmen ohne Stil');
    mBar.SetCounter('0 von 0', True);
    Assert.AreEqual(Integer(TAtlasSearchInfoLine.cErrorColor), Integer(mBar.Parts.TextFrame.Color), 'Rahmen rot');
    Assert.AreEqual(NativeUInt(mFrame), NativeUInt(mBar.Parts.TextFrame.Handle), 'Rahmen nicht neu angelegt');
    Assert.AreEqual(NativeUInt(mField), NativeUInt(mBar.Parts.TextEdit.Handle), 'Suchfeld nicht neu angelegt');
    mBar.SetCounter('1 von 2', False);
    Assert.AreNotEqual(Integer(TAtlasSearchInfoLine.cErrorColor), Integer(mBar.Parts.TextFrame.Color), 'wieder normal');
    Assert.AreEqual(NativeUInt(mField), NativeUInt(mBar.Parts.TextEdit.Handle), 'Suchfeld weiter dasselbe Fenster');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasSearchBarTests.ArrowKeysWalkTheHistory;
var
  mHost: TForm;
  mBar: TAtlasSearchBar;
  mSearch, mReplace: TAtlasSearchHistory;
  mCount: Integer;
begin
  mHost := NewHost;
  mSearch := nil;
  mReplace := nil;
  try
    mSearch := TAtlasSearchHistory.Create(20);
    mReplace := TAtlasSearchHistory.Create(20);
    mBar := NewBar(mHost);
    mBar.Features := TAtlasSearchBarFeatures.Create(True, False, False, False);
    mBar.SetHistories(mSearch, mReplace, nil);
    mBar.Prepare(SampleQuery, nil, False);
    mCount := 0;
    mBar.Events.OnQueryChanged :=
      procedure
      begin
        Inc(mCount);
      end;
    mSearch.Remember('vorige');
    mSearch.Remember('Open');
    // Akzeptanzkriterium: Pfeil hoch holt die vorige Suche, auch wenn die letzte im Feld steht.
    PressIn(mBar.Parts.TextEdit, VK_UP, []);
    Assert.AreEqual('vorige', mBar.Parts.TextEdit.Text);
    Assert.AreEqual(1, mCount, 'neue Suche angestoßen');
    PressIn(mBar.Parts.TextEdit, VK_DOWN, []);
    PressIn(mBar.Parts.TextEdit, VK_DOWN, []);
    Assert.AreEqual('Open', mBar.Parts.TextEdit.Text, 'zurück zum getippten Text');
    // Enter merkt den Text; im Ersetzen-Feld nur bei offener Zeile.
    mBar.ReplaceShown := True;
    mBar.Parts.ReplaceEdit.Text := '$1.ToString';
    mBar.Remember;
    Assert.AreEqual('$1.ToString', mReplace.Items[0]);
    PressIn(mBar.Parts.ReplaceEdit, VK_UP, []);
    Assert.AreEqual('$1.ToString', mBar.Parts.ReplaceEdit.Text);
  finally
    mHost.Free;
    mSearch.Free;
    mReplace.Free;
  end;
end;

procedure TAtlasSearchBarTests.EditingKeysStayInTheField;
begin
  Assert.IsTrue(TAtlasSearchCombo.KeepsKey(Ord('V'), [ssCtrl]), 'Strg+V');
  Assert.IsTrue(TAtlasSearchCombo.KeepsKey(Ord('A'), [ssCtrl]), 'Strg+A');
  Assert.IsTrue(TAtlasSearchCombo.KeepsKey(VK_INSERT, [ssShift]), 'Umschalt+Einfg');
  Assert.IsTrue(TAtlasSearchCombo.KeepsKey(VK_DELETE, []), 'Entf');
  Assert.IsFalse(TAtlasSearchCombo.KeepsKey(VK_RETURN, []), 'Enter');
  Assert.IsFalse(TAtlasSearchCombo.KeepsKey(VK_F3, []), 'F3');
  Assert.IsFalse(TAtlasSearchCombo.KeepsKey(Ord('F'), [ssCtrl]), 'Strg+F');
end;

procedure SelectScope(ABar: TAtlasSearchBar; AScope: TAtlasSearchScope);
var
  mIndex: Integer;
begin
  for mIndex := 0 to ABar.Parts.ScopeBox.Items.Count - 1 do
  begin
    if ABar.Parts.ScopeBox.Items[mIndex] = TAtlasSearchBar.ScopeCaption(AScope) then
    begin
      ABar.Parts.ScopeBox.ItemIndex := mIndex;
    end;
  end;
  ABar.Parts.ScopeBox.OnChange(ABar.Parts.ScopeBox);
end;

procedure TAtlasSearchBarTests.MaskFieldOnlyForFileScopes;
var
  mHost: TForm;
  mBar: TAtlasSearchBar;
begin
  mHost := NewHost;
  try
    mBar := NewBar(mHost);
    mBar.Features := TAtlasSearchBarFeatures.Create(False, False, True, True);
    mBar.Prepare(SampleQuery, nil, False);
    Assert.IsFalse(mBar.Parts.MaskFrame.Visible, 'Methode: kein Maskenfeld');
    SelectScope(mBar, TAtlasSearchScope.Project);
    Assert.IsTrue(mBar.Parts.MaskFrame.Visible, 'Projekt: Maskenfeld');
    Assert.AreEqual('Dateien: *.dfm; !Tests\*', mBar.Parts.MaskEdit.TextHint);
    SelectScope(mBar, TAtlasSearchScope.OpenFiles);
    Assert.IsTrue(mBar.Parts.MaskFrame.Visible, 'offene Dateien: Maskenfeld');
    SelectScope(mBar, TAtlasSearchScope.UnitFile);
    Assert.IsFalse(mBar.Parts.MaskFrame.Visible, 'Unit: kein Maskenfeld');
    SelectScope(mBar, TAtlasSearchScope.Project);
    // search.fileMasks aus: nie das Feld.
    mBar.Features := TAtlasSearchBarFeatures.Create(False, False, True, False);
    Assert.IsFalse(mBar.Parts.MaskFrame.Visible, 'ohne search.fileMasks');
    // search.multiFile aus: keine Bereiche über Dateien, also kein Feld.
    mBar.Features := TAtlasSearchBarFeatures.Create(False, False, False, True);
    Assert.IsFalse(mBar.Parts.MaskFrame.Visible, 'ohne search.multiFile');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasSearchBarTests.HistoryScopes;
var
  mHost: TForm;
  mBar: TAtlasSearchBar;
  mFeatures: TAtlasSearchBarFeatures;
  mAsked: Integer;
begin
  mHost := NewHost;
  try
    mBar := NewBar(mHost);
    mFeatures := TAtlasSearchBarFeatures.Create(False, False, True, True);
    Assert.IsFalse(mFeatures.VcsHistory, 'Vorgabe der Leiste: aus');
    mFeatures.VcsHistory := True;
    mBar.Features := mFeatures;
    mBar.Prepare(SampleQuery, nil, False);
    Assert.AreEqual(7, Integer(mBar.Parts.ScopeBox.Items.Count));
    SelectScope(mBar, TAtlasSearchScope.HistoryProject);
    Assert.IsTrue(mBar.Query.Scope = TAtlasSearchScope.HistoryProject);
    Assert.IsFalse(mBar.Parts.MaskFrame.Visible, 'Verlauf: kein Maskenfeld');
    Assert.IsFalse(mBar.Parts.LastRemovedButton.Visible, 'erst mit einem Commit, der den Text entfernt hat');
    mAsked := 0;
    mBar.Events.OnLastRemoved :=
      procedure
      begin
        Inc(mAsked);
      end;
    mBar.Parts.LastRemovedButton.Click;
    Assert.AreEqual(1, mAsked);
    // search.history.vcs aus: Bereiche weg, die Suche gilt der Unit.
    mFeatures.VcsHistory := False;
    mBar.Features := mFeatures;
    Assert.AreEqual(5, Integer(mBar.Parts.ScopeBox.Items.Count));
    Assert.IsTrue(mBar.Query.Scope = TAtlasSearchScope.UnitFile);
  finally
    mHost.Free;
  end;
end;

procedure TAtlasSearchBarTests.InvalidMaskShowsError;
var
  mHost: TForm;
  mBar: TAtlasSearchBar;
begin
  mHost := NewHost;
  try
    mBar := NewBar(mHost);
    mBar.Features := TAtlasSearchBarFeatures.Create(False, True, True, True);
    mBar.Prepare(SampleQuery, nil, False);
    SelectScope(mBar, TAtlasSearchScope.Project);
    mBar.SetMaskError(TAtlasFileMaskError.InvalidChar, 'a<b');
    Assert.IsTrue(mBar.HasError);
    Assert.AreEqual('Ungültige Dateimaske „a<b“: unzulässiges Zeichen (< > " |)', mBar.InfoText);
    Assert.AreEqual(Integer(TAtlasSearchInfoLine.cErrorColor), Integer(mBar.Parts.MaskFrame.Color),
      'Rahmen des Maskenfelds rot');
    Assert.AreNotEqual(Integer(TAtlasSearchInfoLine.cErrorColor), Integer(mBar.Parts.TextFrame.Color),
      'der Rahmen des Suchfelds bleibt');
    mBar.SetMaskError(TAtlasFileMaskError.EmptyExclude, '');
    Assert.AreEqual('Ungültige Dateimaske: „!“ ohne Maske', mBar.InfoText);
    mBar.SetMaskError(TAtlasFileMaskError.InvalidPattern, '[a');
    Assert.AreEqual('Ungültige Dateimaske „[a“: Muster nicht lesbar', mBar.InfoText);
    // Wieder gültig: Rahmen und Zeile zurück.
    mBar.SetError('', False);
    Assert.IsFalse(mBar.HasError);
    Assert.AreEqual('', mBar.InfoText);
    Assert.AreNotEqual(Integer(TAtlasSearchInfoLine.cErrorColor), Integer(mBar.Parts.MaskFrame.Color));
    // Ungültiger Ausdruck färbt dagegen das Suchfeld.
    mBar.SetError('missing )', False);
    Assert.AreEqual(Integer(TAtlasSearchInfoLine.cErrorColor), Integer(mBar.Parts.TextFrame.Color));
    Assert.AreNotEqual(Integer(TAtlasSearchInfoLine.cErrorColor), Integer(mBar.Parts.MaskFrame.Color));
    mBar.SetMaskError(TAtlasFileMaskError.InvalidChar, 'x|');
    Assert.AreNotEqual(Integer(TAtlasSearchInfoLine.cErrorColor), Integer(mBar.Parts.TextFrame.Color),
      'ein Fehler zur Zeit');
    Assert.AreEqual(Integer(TAtlasSearchInfoLine.cErrorColor), Integer(mBar.Parts.MaskFrame.Color));
  finally
    mHost.Free;
  end;
end;

procedure TAtlasSearchBarTests.QueryCarriesMasks;
var
  mHost: TForm;
  mBar: TAtlasSearchBar;
begin
  mHost := NewHost;
  try
    mBar := NewBar(mHost);
    mBar.Features := TAtlasSearchBarFeatures.Create(False, False, True, True);
    mBar.Prepare(SampleQuery, nil, False);
    mBar.Parts.MaskEdit.Text := ' *.dfm; !Tests\* ';
    Assert.AreEqual('', mBar.Query.FileMasks, 'Methode: Feld unsichtbar, Masken zählen nicht');
    SelectScope(mBar, TAtlasSearchScope.Project);
    Assert.AreEqual('*.dfm; !Tests\*', mBar.Query.FileMasks, 'Rohtext ohne Leerraum am Rand');
    SelectScope(mBar, TAtlasSearchScope.UnitFile);
    Assert.AreEqual('', mBar.Query.FileMasks);
    mBar.Features := TAtlasSearchBarFeatures.Create(False, False, True, False);
    SelectScope(mBar, TAtlasSearchScope.Project);
    Assert.AreEqual('', mBar.Query.FileMasks, 'ohne search.fileMasks');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasSearchBarTests.MaskHistoryAndDefault;
var
  mHost: TForm;
  mBar: TAtlasSearchBar;
  mMasks: TAtlasSearchHistory;
  mCount: Integer;
begin
  mHost := NewHost;
  mMasks := nil;
  try
    mMasks := TAtlasSearchHistory.Create(20);
    mBar := NewBar(mHost);
    mBar.Features := TAtlasSearchBarFeatures.Create(False, False, True, True);
    mBar.SetHistories(nil, nil, mMasks);
    mBar.Prepare(SampleQuery, nil, False);
    SelectScope(mBar, TAtlasSearchScope.Project);
    mBar.SetDefaultMasks('*.pas');
    Assert.AreEqual('*.pas', mBar.Parts.MaskEdit.Text, 'Vorgabe in ein leeres Feld');
    mBar.SetDefaultMasks('*.dfm');
    Assert.AreEqual('*.pas', mBar.Parts.MaskEdit.Text, 'ein gefülltes Feld bleibt');
    mBar.Remember;
    Assert.AreEqual('*.pas', mMasks.Items[0], 'Masken in den Verlauf');
    mMasks.Remember('*.dfm');
    mCount := 0;
    mBar.Events.OnQueryChanged :=
      procedure
      begin
        Inc(mCount);
      end;
    PressIn(mBar.Parts.MaskEdit, VK_UP, []);
    Assert.AreEqual('*.dfm', mBar.Parts.MaskEdit.Text, 'Pfeil hoch holt den neuesten Eintrag');
    Assert.AreEqual(1, mCount, 'neue Suche angestoßen');
    // Eine ungültige Maske kommt nicht in den Verlauf.
    mBar.Parts.MaskEdit.Text := 'a<b';
    mBar.Remember;
    Assert.AreEqual('*.dfm', mMasks.Items[0]);
  finally
    mHost.Free;
    mMasks.Free;
  end;
end;

procedure TAtlasSearchBarTests.TypedTextIsNotCompletedFromTheHistory;
var
  mHost: TForm;
  mBar: TAtlasSearchBar;
begin
  mHost := NewHost;
  try
    mBar := NewBar(mHost);
    Assert.IsFalse(mBar.Parts.TextEdit.AutoComplete, 'Suchfeld');
    Assert.IsFalse(mBar.Parts.ReplaceEdit.AutoComplete, 'Ersetzen-Feld');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasSearchBarTests.PreserveCaseSwitch;
var
  mHost: TForm;
  mBar: TAtlasSearchBar;
  mFeatures: TAtlasSearchBarFeatures;
  mQuery: TAtlasSearchQuery;
begin
  mHost := NewHost;
  try
    mBar := NewBar(mHost);
    mBar.Prepare(SampleQuery, nil, False);
    mBar.Features := TAtlasSearchBarFeatures.Create(True, True, False, False);
    // search.preserveCase aus: kein Schalter, Ersatz wie getippt.
    Assert.IsFalse(mBar.Parts.PreserveCaseBox.Visible);
    mBar.Parts.PreserveCaseBox.Checked := True;
    Assert.IsFalse(mBar.Query.Options.PreserveCase);
    mFeatures := TAtlasSearchBarFeatures.Create(True, True, False, False);
    mFeatures.PreserveCase := True;
    mBar.Features := mFeatures;
    Assert.IsTrue(mBar.Parts.PreserveCaseBox.Visible);
    Assert.IsTrue(mBar.Parts.PreserveCaseBox.Parent = mBar.Parts.ReplaceRow, 'in der Ersetzen-Zeile');
    Assert.IsTrue(mBar.Query.Options.PreserveCase);
    // Mit „Groß/klein“ ausgegraut und ohne Wirkung. SampleQuery sucht Bezeichner; dort gilt „Groß/klein“ nicht.
    mBar.Parts.IdentifierBox.Checked := False;
    mBar.Parts.CaseBox.Checked := True;
    Assert.IsFalse(mBar.Parts.PreserveCaseBox.Enabled);
    Assert.AreEqual(TAtlasFindStrings.Text(TAtlasFindTextId.SearchPreserveCaseOffHint),
      mBar.Parts.PreserveCaseBox.Hint);
    Assert.IsFalse(mBar.Query.Options.KeepsCase);
    mBar.Parts.CaseBox.Checked := False;
    Assert.IsTrue(mBar.Parts.PreserveCaseBox.Enabled);
    Assert.IsTrue(mBar.Query.Options.KeepsCase);
    // Prepare übernimmt den Schalter aus der Suche.
    mQuery := SampleQuery;
    mQuery.Options.PreserveCase := False;
    mBar.Prepare(mQuery, nil, False);
    Assert.IsFalse(mBar.Parts.PreserveCaseBox.Checked);
  finally
    mHost.Free;
  end;
end;

procedure TAtlasSearchBarTests.ValueSwitch;
var
  mHost: TForm;
  mBar: TAtlasSearchBar;
  mFeatures: TAtlasSearchBarFeatures;
  mQuery: TAtlasSearchQuery;
begin
  mHost := NewHost;
  try
    mBar := NewBar(mHost);
    mBar.Prepare(SampleQuery, nil, False);
    mBar.Features := TAtlasSearchBarFeatures.Create(True, True, False, False);
    // search.value aus: kein Schalter, gesucht wird Text.
    Assert.IsFalse(mBar.Parts.ValueBox.Visible);
    mBar.Parts.ValueBox.Checked := True;
    Assert.IsFalse(mBar.Query.Options.Value);
    mFeatures := TAtlasSearchBarFeatures.Create(True, True, False, False);
    mFeatures.Value := True;
    mBar.Features := mFeatures;
    mBar.Parts.ValueBox.Checked := False;
    Assert.IsTrue(mBar.Parts.ValueBox.Visible);
    mBar.Parts.IdentifierBox.Checked := True;
    mBar.Parts.RegexBox.Checked := True;
    mBar.Parts.ValueBox.Checked := True;
    // Ein eigener Modus: die übrigen Optionen ausgegraut und ohne Wirkung.
    Assert.IsTrue(mBar.Query.Options.Value);
    Assert.IsFalse(mBar.Query.Options.Regex);
    Assert.IsFalse(mBar.Query.Options.Identifier);
    Assert.IsFalse(mBar.Parts.CaseBox.Enabled);
    Assert.IsFalse(mBar.Parts.WholeBox.Enabled);
    Assert.IsFalse(mBar.Parts.IdentifierBox.Enabled);
    Assert.IsFalse(mBar.Parts.RegexBox.Enabled);
    mBar.Parts.ValueBox.Checked := False;
    Assert.IsTrue(mBar.Parts.IdentifierBox.Enabled);
    Assert.IsTrue(mBar.Parts.RegexBox.Enabled);
    Assert.IsTrue(mBar.Query.Options.Regex);
    // Prepare übernimmt den Schalter aus der Suche.
    mQuery := SampleQuery;
    mQuery.Options.Value := True;
    mBar.Prepare(mQuery, nil, False);
    Assert.IsTrue(mBar.Parts.ValueBox.Checked);
    // Kein Wert: Fehler ohne „Ungültiger Ausdruck“ davor.
    mBar.SetError('No value recognizable', True);
    Assert.AreEqual('No value recognizable', mBar.InfoText);
  finally
    mHost.Free;
  end;
end;

/// <summary>Regex-Bausteine der Leiste ABar.</summary>
function SnippetsOf(ABar: TAtlasSearchBar): TAtlasSearchBarSnippets;
begin
  Result := TAtlasSearchBarSnippets.Find(ABar);
  Assert.IsNotNull(Result, 'Bausteine an der Leiste');
end;

/// <summary>Index des Bausteins AId im Menü; -1 ohne.</summary>
function SnippetIndex(AMenu: TAtlasSearchSnippetMenu; AId: TAtlasRegexSnippetId): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(AMenu.Snippets) do
  begin
    if AMenu.Snippets[mIndex].Id = AId then
    begin
      Exit(mIndex);
    end;
  end;
end;

/// <summary>Freigabe des Menüeintrags zum Baustein AIndex.</summary>
function SnippetEnabled(AMenu: TAtlasSearchSnippetMenu; AIndex: Integer): Boolean;
var
  mItem: Integer;
begin
  Result := False;
  for mItem := 0 to AMenu.Menu.Items.Count - 1 do
  begin
    if Assigned(AMenu.Menu.Items[mItem].OnClick) and (AMenu.Menu.Items[mItem].Tag = AIndex) then
    begin
      Exit(AMenu.Menu.Items[mItem].Enabled);
    end;
  end;
end;

procedure TAtlasSearchBarTests.SnippetMenuInsertsAndSwitchesRegexOn;
var
  mHost: TForm;
  mBar: TAtlasSearchBar;
  mQuery: TAtlasSearchQuery;
  mChanged: Integer;
begin
  mHost := NewHost;
  try
    mBar := NewBar(mHost);
    mBar.Features := TAtlasSearchBarFeatures.Create(True, True, False, False);
    mQuery := SampleQuery;
    mQuery.Text := 'Foo';
    mQuery.Options := TAtlasSearchOptions.Create(False, False, False);
    mBar.Prepare(mQuery, nil, False);
    Assert.IsTrue(mBar.Parts.RegexMenuButton.Visible);
    Assert.IsTrue(mBar.Parts.ReplaceMenuButton.Visible);
    mChanged := 0;
    mBar.Events.OnQueryChanged :=
      procedure
      begin
        Inc(mChanged);
      end;
    mBar.Parts.TextEdit.SelStart := 0;
    mBar.Parts.TextEdit.SelLength := 0;
    SnippetsOf(mBar).Fill(False);
    SnippetsOf(mBar).Menu.Choose(SnippetIndex(SnippetsOf(mBar).Menu, TAtlasRegexSnippetId.WordBoundary));
    Assert.AreEqual('\bFoo', mBar.Parts.TextEdit.Text);
    Assert.IsTrue(mBar.Parts.RegexBox.Checked, 'Regex an');
    Assert.IsTrue(mBar.Query.Options.Regex);
    Assert.IsTrue(mChanged > 0, 'Suche neu');
    // Ersatz-Bausteine ins Ersetzen-Feld.
    mBar.ReplaceShown := True;
    mBar.Parts.ReplaceEdit.Text := 'x';
    mBar.Parts.ReplaceEdit.SelStart := 1;
    SnippetsOf(mBar).Fill(True);
    SnippetsOf(mBar).Menu.Choose(SnippetIndex(SnippetsOf(mBar).Menu, TAtlasRegexSnippetId.ReplaceGroup));
    Assert.AreEqual('x$1', mBar.ReplaceText);
    // search.regex aus: keine Pfeile.
    mBar.Features := TAtlasSearchBarFeatures.Create(True, False, False, False);
    Assert.IsFalse(mBar.Parts.RegexMenuButton.Visible);
    Assert.IsFalse(mBar.Parts.ReplaceMenuButton.Visible);
  finally
    mHost.Free;
  end;
end;

procedure TAtlasSearchBarTests.SnippetMenuGraysCommentsInIdentifierMode;
var
  mHost: TForm;
  mBar: TAtlasSearchBar;
begin
  mHost := NewHost;
  try
    mBar := NewBar(mHost);
    mBar.Features := TAtlasSearchBarFeatures.Create(True, True, False, False);
    mBar.Prepare(SampleQuery, nil, False);
    Assert.IsTrue(mBar.Parts.IdentifierBox.Checked);
    SnippetsOf(mBar).Fill(False);
    Assert.IsFalse(SnippetEnabled(SnippetsOf(mBar).Menu, SnippetIndex(SnippetsOf(mBar).Menu,
      TAtlasRegexSnippetId.LineComment)), 'Kommentar im Modus Bezeichner aus');
    Assert.IsTrue(SnippetEnabled(SnippetsOf(mBar).Menu, SnippetIndex(SnippetsOf(mBar).Menu,
      TAtlasRegexSnippetId.TypeCast)));
    mBar.Parts.IdentifierBox.Checked := False;
    SnippetsOf(mBar).Fill(False);
    Assert.IsTrue(SnippetEnabled(SnippetsOf(mBar).Menu, SnippetIndex(SnippetsOf(mBar).Menu,
      TAtlasRegexSnippetId.LineComment)));
  finally
    mHost.Free;
  end;
end;

procedure TAtlasSearchBarTests.SnippetMenuReportsInvalidOwnSnippets;
var
  mHost: TForm;
  mBar: TAtlasSearchBar;
  mFeatures: TAtlasSearchBarFeatures;
begin
  mHost := NewHost;
  try
    mBar := NewBar(mHost);
    mFeatures := TAtlasSearchBarFeatures.Create(True, True, False, False);
    mFeatures.RegexSnippets := '[{"name":"Eigen","pattern":"a+"},{"name":"Kaputt","pattern":"(a"}]';
    mBar.Features := mFeatures;
    mBar.Prepare(SampleQuery, nil, False);
    SnippetsOf(mBar).Fill(False);
    Assert.IsTrue(SnippetIndex(SnippetsOf(mBar).Menu, TAtlasRegexSnippetId.Own) >= 0, 'eigener Baustein im Menü');
    Assert.AreEqual('Eigen', SnippetsOf(mBar).Menu.Snippets[High(SnippetsOf(mBar).Menu.Snippets)].Name);
    Assert.Contains(mBar.InfoText, 'Kaputt', 'ungültiger Baustein gemeldet');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasSearchBarTests.ArrowsAndCounterBesideTheField;
var
  mHost: TForm;
  mBar: TAtlasSearchBar;
  mFind: TAtlasSearchBarGroup;
begin
  mHost := NewHost;
  try
    mBar := NewBar(mHost);
    mFind := mBar.Parts.Groups[TAtlasSearchBarGroupKind.Find];
    Assert.AreSame(TObject(mFind), TObject(mBar.Parts.TextFrame.Parent));
    Assert.AreSame(TObject(mFind), TObject(mBar.Parts.PreviousButton.Parent), '↑ am Suchfeld');
    Assert.AreSame(TObject(mFind), TObject(mBar.Parts.NextButton.Parent), '↓ am Suchfeld');
    Assert.AreSame(TObject(mFind), TObject(mBar.Parts.CounterLabel.Parent), 'Zähler an den Pfeilen');
    Assert.IsTrue(mBar.Parts.PreviousButton.Left > mBar.Parts.TextFrame.Left);
    Assert.IsTrue(mBar.Parts.CounterLabel.Left > mBar.Parts.NextButton.Left);
    Assert.AreEqual('Suchen', mBar.Parts.TextEdit.TextHint);
    Assert.AreEqual('Ersetzen durch', mBar.Parts.ReplaceEdit.TextHint);
    Assert.AreEqual('Bereich', mBar.Parts.ScopeBox.Hint);
    Assert.AreEqual('Aa', mBar.Parts.CaseBox.Caption);
    Assert.AreEqual(TAtlasFindStrings.Text(TAtlasFindTextId.SearchCaseHint), mBar.Parts.CaseBox.Hint);
    Assert.IsTrue(mBar.Parts.PreviousButton.Width <= mBar.ScaleValue(TAtlasSearchBarBuilder.cButtonWidth),
      'schmale Pfeile');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasSearchBarTests.NarrowBarWrapsGroups;
var
  mHost: TForm;
  mBar: TAtlasSearchBar;
  mRow: Integer;
  mFind: TAtlasSearchBarGroup;
  mCommands: TAtlasSearchBarGroup;
begin
  mHost := NewHost;
  try
    mBar := NewBar(mHost);
    mBar.Align := alTop;
    mRow := mBar.ScaleValue(TAtlasSearchBarBuilder.cRowHeight);
    mFind := mBar.Parts.Groups[TAtlasSearchBarGroupKind.Find];
    mCommands := mBar.Parts.Groups[TAtlasSearchBarGroupKind.Commands];
    Assert.AreEqual(mRow, mBar.Parts.SearchRow.Height, 'breit: eine Zeile');
    Assert.AreEqual(mRow, mBar.Height);
    Assert.AreEqual(0, mCommands.Top);
    mHost.ClientWidth := mBar.ScaleValue(420);
    Assert.IsTrue(mBar.Parts.SearchRow.Height >= 2 * mRow, 'schmal: umgebrochen');
    Assert.AreEqual(mBar.Parts.SearchRow.Height, mBar.Height, 'Leiste so hoch wie die Zeilen');
    Assert.IsTrue(mCommands.Top > mFind.Top, 'Knöpfe in einer späteren Zeile');
    Assert.IsTrue(mCommands.Visible, 'nichts verschwindet');
    Assert.AreEqual(0, mBar.Parts.CloseButton.Top div mRow, 'Schließen in der ersten Zeile');
    Assert.IsTrue(mBar.Parts.CloseButton.Left + mBar.Parts.CloseButton.Width <= mBar.ClientWidth,
      'Schließen ganz sichtbar');
    mHost.ClientWidth := mBar.ScaleValue(1200);
    Assert.AreEqual(mRow, mBar.Height, 'wieder breit: eine Zeile');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasSearchBarTests.BarBuiltWithoutParentFitsWideHost;
var
  mHost: TForm;
  mBar: TAtlasSearchBar;
begin
  mHost := NewHost;
  try
    // Wie TAtlasIdeSearch: ohne Parent, unsichtbar, dann alBottom eingehängt.
    mBar := TAtlasSearchBar.Create(mHost);
    mBar.Visible := False;
    mBar.Top := mHost.ClientHeight;
    mBar.Align := alBottom;
    mBar.Parent := mHost;
    mBar.Visible := True;
    mBar.HandleNeeded;
    Assert.AreEqual(mBar.ScaleValue(TAtlasSearchBarBuilder.cRowHeight), mBar.Height, 'eine Zeile');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasSearchBarTests.NoHitsMarkTheField;
var
  mHost: TForm;
  mBar: TAtlasSearchBar;
begin
  mHost := NewHost;
  try
    mBar := NewBar(mHost);
    mBar.SetCounter(TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchHitPosition, [0, 0]), True);
    Assert.AreEqual('0 von 0', mBar.Parts.CounterLabel.Caption);
    Assert.AreEqual(Integer(TAtlasSearchInfoLine.cErrorColor), Integer(mBar.Parts.TextFrame.Color), 'rot umrandet');
    Assert.IsFalse(mBar.HasError, 'kein Fehlertext in der Hinweiszeile');
    mBar.SetCounter('1 von 2', False);
    Assert.AreNotEqual(Integer(TAtlasSearchInfoLine.cErrorColor), Integer(mBar.Parts.TextFrame.Color),
      'mit Treffern wieder normal');
    mBar.SetCounter('0 von 0', True);
    mBar.SetError('', False);
    Assert.AreEqual(Integer(TAtlasSearchInfoLine.cErrorColor), Integer(mBar.Parts.TextFrame.Color),
      'Fehler weg, ohne Treffer bleibt rot');
  finally
    mHost.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSearchBarTests);

end.
