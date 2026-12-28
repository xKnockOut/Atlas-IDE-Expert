/// <summary>Tests zum Reiter „Diese Woche“ (#2441): Zellen, Summe, Laden und späte Antwort.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.TimeWeek.Tests;

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract.TimeWeek,
  Atlas.IDE.Tracker.Issues.Hosting.TimeWeek;

type
  /// <summary>Tests von TAtlasTimeWeekPanel.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTimeWeekPanelTests = class
  private
    /// <summary>Fenster, in dem der Reiter steht.</summary>
    FForm: TForm;
    /// <summary>Der Reiter.</summary>
    FPanel: TAtlasTimeWeekPanel;
    /// <summary>Empfänger der Antwort aus dem letzten Laden.</summary>
    FView: IAtlasTimeWeekView;
    /// <summary>So oft wurde geladen.</summary>
    FOpened: Integer;
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Lader, der sich nur den Empfänger merkt.</summary>
    function Loader: TAtlasTimeWeekOpen;
    /// <summary>Zelle ACell der Zeile ARow in der Tabelle.</summary>
    function Cell(ARow, ACell: Integer): string;
  public
    /// <summary>Reiter in einem Fenster, das nicht gezeigt wird; Texte auf Deutsch.</summary>
    [Setup]
    procedure SetUp;
    /// <summary>Fenster freigeben, Sprache zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Issue mit Titel, Arbeitstyp, Zeiten je Tag und Summe; Tage ohne Zeit bleiben leer.</summary>
    [Test]
    procedure CellsOfARow;
    /// <summary>Ohne Arbeitstyp steht „(ohne)“, über 24 Stunden zählen die Stunden weiter.</summary>
    [Test]
    procedure CellsWithoutWorkTypeAndLongTimes;
    /// <summary>Summe und Tage der Woche; mit Hinweis, wenn Buchungen fehlen.</summary>
    [Test]
    procedure SummaryNamesTimeAndDays;
    /// <summary>Spalten: Issue, Arbeitstyp, Montag bis Sonntag, Summe.</summary>
    [Test]
    procedure ColumnsStartOnMonday;
    /// <summary>„Lade …“, dann die Zeilen und unten die Summen.</summary>
    [Test]
    procedure LoadingThenWeek;
    /// <summary>Ohne Buchung ein Satz; die Tabelle bleibt leer.</summary>
    [Test]
    procedure EmptyWeekSaysSo;
    /// <summary>Statt der Woche steht der Grund des Fehlers.</summary>
    [Test]
    procedure FailureShowsTheReason;
    /// <summary>Der Reiter lädt nur beim ersten Mal, auch wenn die Antwort noch aussteht.</summary>
    [Test]
    procedure OpensOnlyOnce;
    /// <summary>Eine Antwort noch während des Ladens gilt; „Lade …“ überschreibt sie nicht.</summary>
    [Test]
    procedure AnswerDuringOpenCounts;
    /// <summary>Eine Antwort nach dem Schließen des Dialogs bleibt ohne Folgen.</summary>
    [Test]
    procedure AnswerAfterFreeIsIgnored;
  end;

implementation

uses
  System.SysUtils,
  System.Classes;

/// <summary>Woche ab Montag, 21.12.2026: ATL-9 mit 90 Minuten am Montag und 15 am Sonntag, WRK-3 mit 30 am Dienstag.
/// </summary>
function SampleWeek: TAtlasTimeWeek;
begin
  Result := Default(TAtlasTimeWeek);
  Result.Monday := Trunc(EncodeDate(2026, 12, 21));
  SetLength(Result.Rows, 2);
  Result.Rows[0].Key := 'ATL-9';
  Result.Rows[0].Summary := 'Parser';
  Result.Rows[0].WorkType := 'Entwicklung';
  Result.Rows[0].Minutes[0] := 90;
  Result.Rows[0].Minutes[6] := 15;
  Result.Rows[0].Total := 105;
  Result.Rows[1].Key := 'WRK-3';
  Result.Rows[1].Minutes[1] := 30;
  Result.Rows[1].Total := 30;
  Result.Sums[0] := 90;
  Result.Sums[1] := 30;
  Result.Sums[6] := 15;
  Result.Total := 135;
  Result.Entries := 3;
end;

{ TAtlasTimeWeekPanelTests }

procedure TAtlasTimeWeekPanelTests.SetUp;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FOpened := 0;
  FForm := TForm.CreateNew(nil);
  FPanel := TAtlasTimeWeekPanel.Create(FForm);
  FPanel.Parent := FForm;
end;

procedure TAtlasTimeWeekPanelTests.TearDown;
begin
  FView := nil;
  FPanel := nil;
  FreeAndNil(FForm);
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasTimeWeekPanelTests.Loader: TAtlasTimeWeekOpen;
begin
  Result :=
    procedure(const AView: IAtlasTimeWeekView)
    begin
      Inc(FOpened);
      FView := AView;
    end;
end;

function TAtlasTimeWeekPanelTests.Cell(ARow, ACell: Integer): string;
begin
  Result := FPanel.List.Items[ARow].Caption;
  if ACell > 0 then
  begin
    Result := FPanel.List.Items[ARow].SubItems[ACell - 1];
  end;
end;

procedure TAtlasTimeWeekPanelTests.CellsOfARow;
begin
  Assert.AreEqual('ATL-9 Parser|Entwicklung|1:30||||||0:15|1:45',
    string.Join('|', TAtlasTimeWeekPanel.Cells(SampleWeek.Rows[0])));
end;

procedure TAtlasTimeWeekPanelTests.CellsWithoutWorkTypeAndLongTimes;
var
  mRow: TAtlasTimeWeekRow;
begin
  mRow := SampleWeek.Rows[1];
  mRow.Total := 25 * 60 + 5;
  Assert.AreEqual('WRK-3|(ohne)||0:30||||||25:05', string.Join('|', TAtlasTimeWeekPanel.Cells(mRow)));
end;

procedure TAtlasTimeWeekPanelTests.SummaryNamesTimeAndDays;
var
  mWeek: TAtlasTimeWeek;
begin
  mWeek := SampleWeek;
  Assert.AreEqual('2 h 15 min gebucht, 21.12. bis 27.12.', TAtlasTimeWeekPanel.SummaryText(mWeek));
  mWeek.Truncated := True;
  mWeek.Entries := 500;
  Assert.AreEqual('2 h 15 min gebucht, 21.12. bis 27.12. Nur die ersten 500 Buchungen.',
    TAtlasTimeWeekPanel.SummaryText(mWeek));
end;

procedure TAtlasTimeWeekPanelTests.ColumnsStartOnMonday;
begin
  Assert.AreEqual(10, Integer(FPanel.List.Columns.Count));
  Assert.AreEqual('Issue', FPanel.List.Columns[0].Caption);
  Assert.AreEqual('Arbeitstyp', FPanel.List.Columns[1].Caption);
  Assert.AreEqual(FormatSettings.ShortDayNames[2], FPanel.List.Columns[2].Caption, 'Montag');
  Assert.AreEqual(FormatSettings.ShortDayNames[1], FPanel.List.Columns[8].Caption, 'Sonntag');
  Assert.AreEqual('Summe', FPanel.List.Columns[9].Caption);
  Assert.IsTrue(FPanel.List.Columns[2].Alignment = taRightJustify, 'Zeiten rechts');
  Assert.IsFalse(FPanel.List.Sortable, 'die Summe bleibt unten');
end;

procedure TAtlasTimeWeekPanelTests.LoadingThenWeek;
begin
  FPanel.Open(Loader());
  Assert.AreEqual('Lade …', FPanel.Summary.Caption);
  FView.ShowWeek(SampleWeek);
  Assert.AreEqual('2 h 15 min gebucht, 21.12. bis 27.12.', FPanel.Summary.Caption);
  Assert.AreEqual(3, Integer(FPanel.List.Items.Count), 'zwei Zeilen und die Summe');
  Assert.AreEqual('ATL-9 Parser', Cell(0, 0));
  Assert.AreEqual('1:30', Cell(0, 2));
  Assert.AreEqual('WRK-3', Cell(1, 0));
  Assert.AreEqual('Summe', Cell(2, 0));
  Assert.AreEqual('', Cell(2, 1), 'die Summe hat keinen Arbeitstyp');
  Assert.AreEqual('0:30', Cell(2, 3));
  Assert.AreEqual('2:15', Cell(2, 9));
end;

procedure TAtlasTimeWeekPanelTests.EmptyWeekSaysSo;
begin
  FPanel.Open(Loader());
  FView.ShowWeek(Default(TAtlasTimeWeek));
  Assert.AreEqual('Diese Woche ist noch nichts gebucht.', FPanel.Summary.Caption);
  Assert.AreEqual(0, Integer(FPanel.List.Items.Count), 'auch keine Summenzeile');
end;

procedure TAtlasTimeWeekPanelTests.FailureShowsTheReason;
begin
  FPanel.Open(Loader());
  FView.ShowFailed('Tracker nicht erreichbar.');
  Assert.AreEqual('Tracker nicht erreichbar.', FPanel.Summary.Caption);
  Assert.AreEqual(0, Integer(FPanel.List.Items.Count));
end;

procedure TAtlasTimeWeekPanelTests.OpensOnlyOnce;
begin
  FPanel.Open(Loader());
  FPanel.Open(Loader());
  Assert.AreEqual(1, FOpened, 'Antwort steht aus');
  FView.ShowWeek(SampleWeek);
  FPanel.Open(Loader());
  Assert.AreEqual(1, FOpened);
  Assert.AreEqual('2 h 15 min gebucht, 21.12. bis 27.12.', FPanel.Summary.Caption);
end;

procedure TAtlasTimeWeekPanelTests.AnswerDuringOpenCounts;
begin
  FPanel.Open(
    procedure(const AView: IAtlasTimeWeekView)
    begin
      AView.ShowFailed('Kein Netz');
    end);
  Assert.AreEqual('Kein Netz', FPanel.Summary.Caption);
end;

procedure TAtlasTimeWeekPanelTests.AnswerAfterFreeIsIgnored;
var
  mWeek: TAtlasTimeWeek;
begin
  mWeek := SampleWeek;
  FPanel.Open(Loader());
  FreeAndNil(FPanel);
  FView.ShowWeek(mWeek);
  FView.ShowFailed('zu spät');
  Assert.AreEqual(0, Integer(FForm.ComponentCount), 'der Reiter ist weg, die Antwort legt nichts an');
end;

end.
