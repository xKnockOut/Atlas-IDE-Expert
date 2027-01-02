unit Atlas.IDE.Search.Query.Hosting.Frame.Tests;

// Fenster „Atlas-Abfrage“ (#1351), Fensterinhalt: Zeilen und Statuszeile aus
// der Antwort des Servers, Sortieren per Spaltenklick (Gleichstand eindeutig,
// ohne Wert zuletzt), Sprung zur Deklaration, Ausführen und Abbrechen,
// Fehler mit Spalte und Vorschlag, Vervollständigung aus Katalog und
// Symbolsuche, gespeicherte Abfragen, CSV.

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms,
  Atlas.IDE.Search.Query.Hosting.Frame,
  Atlas.IDE.Search.Query.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasCodeQueryFrameTests = class
  private
    FForm: TForm;
    FFrame: TAtlasCodeQueryFrame;
    FOpened: string;
    FLine: Integer;
    FRan: string;
    FCancelled: Boolean;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ShowsRowsAndStatus;
    [Test]
    procedure SortsByColumnClick;
    [Test]
    procedure OpensRowAndRuns;
    [Test]
    procedure ErrorShowsColumnAndSuggestion;
    [Test]
    procedure CompletesFromCatalogAndSymbols;
    [Test]
    procedure SavedQueryRuns;
    [Test]
    procedure CsvAndMessage;
    /// <summary>Ohne Ergebnis steht die Hilfe mit den Mengen des Katalogs an der Stelle der Liste; der Knopf
    /// blendet sie ein und aus.</summary>
    [Test]
    procedure HelpWithoutAnswerAndOnButton;
    /// <summary>group by (#3924): Gruppe auf- und zuklappen, eine Stelle öffnen; ohne Stellen bleibt alles.</summary>
    [Test]
    procedure GroupsExpandAndOpenTheirPlaces;
    /// <summary>Beim Auf- und Zuklappen bleibt die Zeile der Gruppe gewählt; aufgeklappte Gruppen überstehen das
    /// Sortieren.</summary>
    [Test]
    procedure ExpandingKeepsSelectionAndSorting;
    /// <summary>Pfeil rechts und links klappen auf und zu, Enter öffnet.</summary>
    [Test]
    procedure KeysExpandAndOpen;
    /// <summary>Ein Klick auf den Pfeil klappt um, auch als zweiter Klick eines Doppelklicks; daneben öffnet der
    /// Doppelklick.</summary>
    [Test]
    procedure ClicksOnTheArrowNeverOpen;
    /// <summary>Eine neue Antwort legt die Spalten neu an: Der Pfeil steht wieder auf der sortierten Spalte; ohne
    /// Sortierung (Reihenfolge des Servers) steht keiner.</summary>
    [Test]
    procedure NewAnswerKeepsTheSortMark;
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.SysUtils,
  System.Types,
  Vcl.Controls,
  Vcl.ComCtrls,
  Atlas.Vcl.Controls.ListView,
  Atlas.IDE.Search.Query.Hosting.Parts,
  Atlas.IDE.Search.Query.Hosting.Texts,
  Atlas.IDE.Search.Query.Internals.Model,
  Atlas.IDE.Search.Query.Internals.Model.Tests,
  Atlas.IDE.Search.Query.Providers.Model;

type
  /// <summary>Zugriff auf die Maus- und Tastenmethoden der Ergebnisliste.</summary>
  TResultsAccess = class(TAtlasQueryResults);

function Joined(const ALines: TArray<string>): string;
begin
  Result := string.Join(#10, ALines);
end;

function FirstCells(const ALines: TArray<string>): string;
var
  mLine: string;
begin
  Result := '';
  for mLine in ALines do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + mLine.Split([' | '])[0];
  end;
end;

{ TAtlasCodeQueryFrameTests }

procedure TAtlasCodeQueryFrameTests.SetUp;
var
  mAnswer: TAtlasQueryAnswer;
  mCatalog: TAtlasQueryCatalog;
begin
  FForm := TForm.CreateNew(nil);
  FForm.Width := 900;
  FForm.Height := 600;
  FFrame := TAtlasCodeQueryFrame.Create(FForm);
  FFrame.Parent := FForm;
  FFrame.Align := alClient;
  // Sortieren, Vorschläge und CSV entscheidet das Modell; im Plugin setzt es der Dienst (#3093).
  FFrame.Events.Model := TAtlasQueryModel.Create;
  FFrame.Events.OnOpenLocation :=
    procedure(AFileName: string; ALine, ACharacter: Integer)
    begin
      FOpened := AFileName;
      FLine := ALine;
    end;
  FFrame.Events.OnRun :=
    procedure(AQuery: string)
    begin
      FRan := AQuery;
    end;
  FFrame.Events.OnCancel :=
    procedure
    begin
      FCancelled := True;
    end;
  TAtlasQueryCatalog.Parse(QuerySampleCatalog, mCatalog);
  FFrame.SetCatalog(mCatalog);
  TAtlasQueryAnswer.Parse(QuerySampleAnswer, mAnswer);
  FFrame.SetAnswer(mAnswer);
end;

procedure TAtlasCodeQueryFrameTests.TearDown;
begin
  FForm.Free;
  FForm := nil;
  FFrame := nil;
  FOpened := '';
  FRan := '';
  FCancelled := False;
end;

procedure TAtlasCodeQueryFrameTests.ShowsRowsAndStatus;
var
  mRows: TArray<string>;
begin
  mRows := FFrame.ResultList.RowText;
  Assert.AreEqual(3, Integer(Length(mRows)));
  Assert.AreEqual('TB | U | 9 | 2 | U.pas:9', mRows[0]);
  Assert.AreEqual('TA | U | 4 | 10 | U.pas:4 · ' + TAtlasQueryStrings.Text(TAtlasQueryTextId.QueryInferred),
    mRows[1]);
  // Spalten je Feld und „Datei“.
  Assert.AreEqual(5, Integer(FFrame.ResultList.Columns.Count));
  Assert.AreEqual(3, Integer(FFrame.ResultList.Items.Count));
  Assert.AreEqual(TAtlasQueryStrings.Fmt(TAtlasQueryTextId.QueryStatusTruncated, [3, 3, 12]) +
    TAtlasQueryStrings.Fmt(TAtlasQueryTextId.QueryStatusInferred, [1]), FFrame.StatusLabel.Caption);
  Assert.IsTrue(FFrame.Toolbar.CopyCsvButton.Enabled);
  Assert.IsFalse(FFrame.InputBar.ErrorLabel.Visible);
end;

procedure TAtlasCodeQueryFrameTests.SortsByColumnClick;
begin
  // methods: Zahl, zuerst absteigend; ohne Wert zuletzt.
  FFrame.ResultList.SortBy(3);
  Assert.AreEqual('TA,TB,TC;x', FirstCells(FFrame.ResultList.RowText));
  Assert.IsTrue(FFrame.ResultList.SortDescending);
  // Pfeil im Kopf wie bei den übrigen Listen (#3878).
  Assert.AreEqual(3, TAtlasListView(FFrame.ResultList).SortColumn, 'Pfeil auf methods');
  FFrame.ResultList.SortBy(3);
  Assert.AreEqual('TB,TA,TC;x', FirstCells(FFrame.ResultList.RowText));
  // unit: Gleichstand bei TA und TB, weiter nach Pfad und Zeile.
  FFrame.ResultList.SortBy(1);
  Assert.IsFalse(FFrame.ResultList.SortDescending);
  Assert.AreEqual('TA,TB,TC;x', FirstCells(FFrame.ResultList.RowText));
  // „Datei“ sortiert nach Pfad, Zeile und Spalte.
  FFrame.ResultList.SortBy(4);
  Assert.AreEqual(-1, FFrame.ResultList.SortColumn);
  Assert.AreEqual(4, TAtlasListView(FFrame.ResultList).SortColumn, 'Pfeil auf Datei');
  Assert.AreEqual('TA,TB,TC;x', FirstCells(FFrame.ResultList.RowText));
end;

procedure TAtlasCodeQueryFrameTests.OpensRowAndRuns;
begin
  FFrame.ResultList.OpenRow(0);
  Assert.AreEqual('C:\P\U.pas', FOpened);
  Assert.AreEqual(9, FLine);
  FFrame.InputBar.Edit.Text := '  classes where methods > 3  ';
  FFrame.Run;
  Assert.AreEqual('classes where methods > 3', FRan);
  FFrame.SetRunning(True);
  Assert.IsFalse(FFrame.Toolbar.RunButton.Enabled);
  Assert.IsTrue(FFrame.Toolbar.CancelButton.Enabled);
  Assert.AreEqual(TAtlasQueryStrings.Text(TAtlasQueryTextId.QueryRunning), FFrame.StatusLabel.Caption);
  // Während eine Abfrage läuft, startet keine zweite.
  FRan := '';
  FFrame.Run;
  Assert.AreEqual('', FRan);
  FFrame.Toolbar.CancelButton.Click;
  Assert.IsTrue(FCancelled);
  FFrame.SetMessage(TAtlasQueryStrings.Text(TAtlasQueryTextId.QueryCancelled), True);
  Assert.IsTrue(FFrame.Toolbar.RunButton.Enabled);
  Assert.IsFalse(FFrame.Toolbar.CancelButton.Enabled);
  // Die bisherigen Treffer bleiben stehen.
  Assert.AreEqual(3, Integer(Length(FFrame.ResultList.RowText)));
end;

procedure TAtlasCodeQueryFrameTests.ErrorShowsColumnAndSuggestion;
var
  mAnswer: TAtlasQueryAnswer;
begin
  FFrame.InputBar.Edit.Text := 'classes where methds > 3';
  TAtlasQueryAnswer.Parse('{"enabled": true, "data": {"query": "classes where methds > 3", ' +
    '"error": {"message": "Unbekanntes Feld „methds“", "column": 15, "suggestion": "methods"}}}', mAnswer);
  FFrame.SetAnswer(mAnswer);
  Assert.IsTrue(FFrame.InputBar.ErrorLabel.Visible);
  Assert.AreEqual(TAtlasQueryStrings.Fmt(TAtlasQueryTextId.QueryError, [15, 'Unbekanntes Feld „methds“']) + ' ' +
    TAtlasQueryStrings.Fmt(TAtlasQueryTextId.QuerySuggestion, ['methods']), FFrame.InputBar.ErrorLabel.Caption);
  // Schreibmarke an der Fehlerstelle (Spalte 15 = nach 14 Zeichen).
  Assert.AreEqual(14, FFrame.InputBar.Edit.SelStart);
  Assert.AreEqual(0, Integer(Length(FFrame.ResultList.RowText)));
  Assert.AreEqual('', FFrame.StatusLabel.Caption);
end;

procedure TAtlasCodeQueryFrameTests.CompletesFromCatalogAndSymbols;
var
  mPredicate: string;
begin
  FFrame.InputBar.Edit.Text := 'cl';
  FFrame.InputBar.Edit.SelStart := 2;
  FFrame.InputBar.ShowSuggestions;
  Assert.AreEqual('classes', Joined(FFrame.InputBar.Suggestions));
  Assert.IsTrue(FFrame.InputBar.SuggestList.Visible);
  FFrame.InputBar.AcceptSuggestion(0);
  Assert.AreEqual('classes ', FFrame.InputBar.Edit.Text);
  Assert.AreEqual(8, FFrame.InputBar.Edit.SelStart);
  Assert.IsFalse(FFrame.InputBar.SuggestList.Visible);
  FFrame.Events.OnSymbols :=
    function(const APredicate, APrefix: string): TArray<string>
    begin
      mPredicate := APredicate;
      Result := TArray<string>.Create(APrefix + 'ormBasis', APrefix + 'ormBasis', 'TFrameX');
    end;
  FFrame.InputBar.Edit.Text := 'classes where inherits TF and methods > 3';
  FFrame.InputBar.Edit.SelStart := 25;
  FFrame.InputBar.ShowSuggestions;
  Assert.AreEqual('inherits', mPredicate);
  // Doppelte Namen nur einmal.
  Assert.AreEqual('TFormBasis'#10'TFrameX', Joined(FFrame.InputBar.Suggestions));
  FFrame.InputBar.AcceptSuggestion(0);
  Assert.AreEqual('classes where inherits TFormBasis  and methods > 3', FFrame.InputBar.Edit.Text);
  // Ein Zeichen reicht nicht für die Symbolsuche.
  mPredicate := '';
  FFrame.InputBar.Edit.Text := 'classes where inherits T';
  FFrame.InputBar.Edit.SelStart := 24;
  FFrame.InputBar.ShowSuggestions;
  Assert.AreEqual('', mPredicate);
  Assert.IsFalse(FFrame.InputBar.SuggestList.Visible);
end;

procedure TAtlasCodeQueryFrameTests.SavedQueryRuns;
begin
  // Hinweis vorn, dann die gespeicherten Abfragen.
  Assert.AreEqual(2, Integer(FFrame.Toolbar.SavedCombo.Items.Count));
  Assert.IsTrue(FFrame.Toolbar.SavedCombo.Enabled);
  FFrame.Toolbar.SavedCombo.ItemIndex := 1;
  FFrame.Toolbar.SavedCombo.OnChange(FFrame.Toolbar.SavedCombo);
  Assert.AreEqual('classes where methods > 40', FFrame.InputBar.Edit.Text);
  Assert.AreEqual('classes where methods > 40', FRan);
end;

procedure TAtlasCodeQueryFrameTests.CsvAndMessage;
begin
  Assert.IsTrue(FFrame.ResultList.CsvText.StartsWith('name;unit;line;methods;path;inferred'), FFrame.ResultList.CsvText);
  FFrame.SetMessage(TAtlasQueryStrings.Text(TAtlasQueryTextId.QueryNoServer), False);
  Assert.IsFalse(FFrame.ResultList.HasAnswer);
  Assert.AreEqual(0, Integer(Length(FFrame.ResultList.RowText)));
  Assert.AreEqual(0, Integer(FFrame.ResultList.Items.Count));
  Assert.IsFalse(FFrame.Toolbar.CopyCsvButton.Enabled);
  Assert.AreEqual(TAtlasQueryStrings.Text(TAtlasQueryTextId.QueryNoServer), FFrame.StatusLabel.Caption);
  Assert.AreEqual('', FFrame.ResultList.CsvText);
end;

procedure TAtlasCodeQueryFrameTests.HelpWithoutAnswerAndOnButton;
var
  mCatalog: TAtlasQueryCatalog;
begin
  // SetUp hat ein Ergebnis gesetzt: Liste statt Hilfe.
  Assert.IsFalse(FFrame.HelpMemo.Visible);
  Assert.IsTrue(FFrame.ResultList.Visible);
  // Ohne Ergebnis: Hilfe mit Aufbau und den Mengen des Katalogs.
  FFrame.SetMessage('', False);
  Assert.IsTrue(FFrame.HelpMemo.Visible);
  Assert.IsFalse(FFrame.ResultList.Visible);
  Assert.IsTrue(string(FFrame.HelpMemo.Text).Contains('order by'));
  TAtlasQueryCatalog.Parse(QuerySampleCatalog, mCatalog);
  Assert.IsTrue(string(FFrame.HelpMemo.Text).Contains(mCatalog.Entities[0].Name), 'Mengen aus dem Katalog');
  // Knopf schaltet um, auch neben einem Ergebnis.
  FFrame.Toolbar.HelpButton.Click;
  Assert.IsFalse(FFrame.HelpMemo.Visible);
  FFrame.Toolbar.HelpButton.Click;
  Assert.IsTrue(FFrame.HelpMemo.Visible);
end;

procedure TAtlasCodeQueryFrameTests.GroupsExpandAndOpenTheirPlaces;
var
  mAnswer: TAtlasQueryAnswer;
begin
  Assert.IsTrue(TAtlasQueryAnswer.Parse(QuerySampleGroups, mAnswer));
  FFrame.SetAnswer(mAnswer);
  Assert.AreEqual('▸ Create | 3 | F := TFoo.Create; | A.pas:7'#10'▸ is | 1 | X is TFoo | C.pas:2'#10 +
    'as | 1 | X as TFoo | D.pas:1', Joined(FFrame.ResultList.RowText));
  Assert.IsTrue(FFrame.ResultList.Expand(0, True));
  Assert.IsFalse(FFrame.ResultList.Expand(0, True), 'ist schon aufgeklappt');
  Assert.AreEqual(6, Integer(FFrame.ResultList.Items.Count));
  Assert.AreEqual('▾ Create,      F := TFoo.Create;,      Use(TFoo.Create);,      ' +
    TAtlasQueryStrings.Fmt(TAtlasQueryTextId.QueryMoreMembers, [1]) + ',▸ is,as',
    FirstCells(FFrame.ResultList.RowText));
  FFrame.ResultList.OpenRow(2);
  Assert.AreEqual('C:\P\B.pas', FOpened);
  Assert.AreEqual(20, FLine);
  FOpened := '';
  FFrame.ResultList.OpenRow(3);
  Assert.AreEqual('', FOpened, 'die Zeile mit der Restzahl hat keine Stelle');
  // Von einer Stelle aus zuklappen: Auswahl auf die Gruppe.
  Assert.IsTrue(FFrame.ResultList.Expand(2, False));
  Assert.AreEqual('▸ Create,▸ is,as', FirstCells(FFrame.ResultList.RowText));
  Assert.IsFalse(FFrame.ResultList.Expand(2, True), 'ohne Stellen nichts aufzuklappen');
  // Eine neue Antwort beginnt zugeklappt.
  FFrame.ResultList.Expand(1, True);
  FFrame.SetAnswer(mAnswer);
  Assert.AreEqual(3, Integer(FFrame.ResultList.Items.Count));
end;

procedure TAtlasCodeQueryFrameTests.ExpandingKeepsSelectionAndSorting;
var
  mAnswer: TAtlasQueryAnswer;
begin
  Assert.IsTrue(TAtlasQueryAnswer.Parse(QuerySampleGroups, mAnswer));
  FFrame.SetAnswer(mAnswer);
  FFrame.ResultList.HandleNeeded;
  FFrame.ResultList.Expand(0, True);
  Assert.AreEqual(0, FFrame.ResultList.ItemIndex);
  FFrame.ResultList.Expand(2, False);
  Assert.AreEqual(0, FFrame.ResultList.ItemIndex, 'von einer Stelle aus auf die Gruppe');
  Assert.AreEqual(1, FFrame.ResultList.SelCount);
  FFrame.ResultList.Expand(0, True);
  FFrame.ResultList.SortBy(0);
  Assert.AreEqual('as,▾ Create', FirstCells(Copy(FFrame.ResultList.RowText, 0, 2)));
  Assert.AreEqual(6, Integer(FFrame.ResultList.Items.Count));
end;

/// <summary>Sendet AKey an AList wie ein Tastendruck.</summary>
procedure Press(AList: TAtlasQueryResults; AKey: Word);
begin
  TResultsAccess(AList).KeyDown(AKey, []);
end;

procedure TAtlasCodeQueryFrameTests.KeysExpandAndOpen;
var
  mAnswer: TAtlasQueryAnswer;
begin
  Assert.IsTrue(TAtlasQueryAnswer.Parse(QuerySampleGroups, mAnswer));
  FFrame.SetAnswer(mAnswer);
  FFrame.ResultList.HandleNeeded;
  FFrame.ResultList.SelectShownIndex(0);
  Press(FFrame.ResultList, VK_RIGHT);
  Assert.IsTrue(FFrame.ResultList.IsExpanded(0));
  Press(FFrame.ResultList, VK_LEFT);
  Assert.IsFalse(FFrame.ResultList.IsExpanded(0));
  Assert.AreEqual('', FOpened);
  Press(FFrame.ResultList, VK_RETURN);
  Assert.AreEqual('C:\P\A.pas', FOpened);
end;

procedure TAtlasCodeQueryFrameTests.ClicksOnTheArrowNeverOpen;
var
  mAnswer: TAtlasQueryAnswer;
  mRow: TRect;
  mList: TResultsAccess;
begin
  Assert.IsTrue(TAtlasQueryAnswer.Parse(QuerySampleGroups, mAnswer));
  FFrame.SetAnswer(mAnswer);
  mList := TResultsAccess(FFrame.ResultList);
  mList.HandleNeeded;
  mList.SelectShownIndex(0);
  mRow := mList.Items[0].DisplayRect(drLabel);
  mList.MouseDown(mbLeft, [ssLeft], mRow.Left + 2, mRow.Top + 2);
  Assert.IsTrue(mList.IsExpanded(0));
  // Schneller zweiter Klick: Die VCL meldet erst DblClick, dann MouseDown mit ssDouble.
  mList.DblClick;
  mList.MouseDown(mbLeft, [ssLeft, ssDouble], mRow.Left + 2, mRow.Top + 2);
  Assert.IsFalse(mList.IsExpanded(0));
  Assert.AreEqual('', FOpened, 'der Pfeil öffnet nichts');
  mList.MouseDown(mbLeft, [ssLeft], mRow.Left + 60, mRow.Top + 2);
  mList.DblClick;
  Assert.IsFalse(mList.IsExpanded(0));
  Assert.AreEqual('C:\P\A.pas', FOpened);
end;

procedure TAtlasCodeQueryFrameTests.NewAnswerKeepsTheSortMark;
var
  mAnswer: TAtlasQueryAnswer;
begin
  TAtlasQueryAnswer.Parse(QuerySampleAnswer, mAnswer);
  FFrame.ResultList.SortBy(3);
  FFrame.SetAnswer(mAnswer);
  Assert.AreEqual(3, TAtlasListView(FFrame.ResultList).SortColumn, 'sortiert wie vorher');
  Assert.IsTrue(TAtlasListView(FFrame.ResultList).SortDescending);
  FFrame.ResultList.SortBy(4);
  FFrame.SetAnswer(mAnswer);
  Assert.AreEqual(-1, TAtlasListView(FFrame.ResultList).SortColumn, 'Reihenfolge des Servers');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCodeQueryFrameTests);

end.
