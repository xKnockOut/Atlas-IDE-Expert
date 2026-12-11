unit Atlas.IDE.Build.Components.Hosting.Frame.Tests;

// Inhalt des Fensters „Atlas Components“ (#3618): Liste mit Gruppen, Filter, Detailbereich, Statuszeile, Befehle und
// die Zustände leer, lädt und Fehler.

interface

uses
  Vcl.Forms,
  DUnitX.TestFramework,
  Atlas.IDE.Build.Components.Hosting.Frame;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasComponentsFrameTests = class
  private
    FForm: TForm;
    FFrame: TAtlasComponentsFrame;
    FRefreshed: Integer;
    FCompleted: Integer;
    procedure DoComplete(ASender: TObject);
    procedure DoRefresh(ASender: TObject);
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ListsRowsInGroups;
    [Test]
    procedure OnlyMissingNarrowsTheList;
    [Test]
    procedure SearchNarrowsTheList;
    [Test]
    procedure SelectionShowsDetailsAndEnablesComplete;
    [Test]
    procedure InstallationRowsCannotBeCompleted;
    [Test]
    procedure StatusLineCountsComponents;
    [Test]
    procedure EmptyAndFailedStatesShowTheirMessage;
    [Test]
    procedure RefreshButtonFiresEventAndWaitsWhileLoading;
    [Test]
    procedure RefreshKeepsTheSelection;
    [Test]
    procedure CompleteButtonFiresEventForTheSelectedRow;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Atlas.IDE.Build.Components.Contract,
  Atlas.IDE.Build.Components.Hosting.View;

const
  cAnswer =
    '{"project":"C:\\P\\Kasse.dproj","config":"Release","platform":"Win64","root":"Kasse","mapState":"reconciled",' +
    '"mapFile":"C:\\P\\Kasse.map","components":[' +
    '{"name":"Spring4D","version":"2.0","license":"Apache-2.0","folder":"C:\\Lib\\Spring4D","origin":"library",' +
    '"usedBy":["Kasse.Main"],"missing":[]},' +
    '{"name":"Zeos","version":"","license":"","folder":"C:\\Lib\\Zeos","origin":"library","usedBy":[],' +
    '"missing":["version","license"]},' +
    '{"name":"Vcl","version":"13.0","license":"Embarcadero","origin":"installation","usedBy":[],"missing":[]}]}';

function Sample: TAtlasComponentsSet;
begin
  Assert.IsTrue(TAtlasComponentsView.ParseSetText(cAnswer, Result), 'Antwort lesbar');
end;

{ TAtlasComponentsFrameTests }

procedure TAtlasComponentsFrameTests.DoComplete(ASender: TObject);
begin
  Inc(FCompleted);
end;

procedure TAtlasComponentsFrameTests.DoRefresh(ASender: TObject);
begin
  Inc(FRefreshed);
end;

procedure TAtlasComponentsFrameTests.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.Width := 600;
  FForm.Height := 500;
  FFrame := TAtlasComponentsFrame.Create(FForm);
  FFrame.Parent := FForm;
  FFrame.Align := alClient;
  FForm.HandleNeeded;
  FFrame.HandleNeeded;
  FRefreshed := 0;
  FCompleted := 0;
  FFrame.OnComplete := DoComplete;
  FFrame.OnRefresh := DoRefresh;
  FFrame.SetData(Sample);
end;

procedure TAtlasComponentsFrameTests.TearDown;
begin
  FForm.Free;
  FForm := nil;
  FFrame := nil;
end;

procedure TAtlasComponentsFrameTests.ListsRowsInGroups;
begin
  Assert.AreEqual(3, Integer(FFrame.List.Items.Count));
  Assert.AreEqual(2, Integer(FFrame.List.Groups.Count));
  // Installation vor den Bibliotheken.
  Assert.AreEqual('Vcl', FFrame.List.Items[0].Caption);
  Assert.AreEqual('Spring4D', FFrame.List.Items[1].Caption);
  Assert.AreEqual('Zeos', FFrame.List.Items[2].Caption);
end;

procedure TAtlasComponentsFrameTests.OnlyMissingNarrowsTheList;
begin
  FFrame.MissingBox.Checked := True;
  Assert.AreEqual(1, Integer(FFrame.List.Items.Count));
  Assert.AreEqual('Zeos', FFrame.List.Items[0].Caption);
  FFrame.MissingBox.Checked := False;
  Assert.AreEqual(3, Integer(FFrame.List.Items.Count));
end;

procedure TAtlasComponentsFrameTests.SearchNarrowsTheList;
begin
  // Die Leiste filtert verzögert; FilterNow wartet nicht auf den Zeitgeber.
  FFrame.Search.Edit.Text := 'apache';
  FFrame.Search.FilterNow;
  Assert.AreEqual(1, Integer(FFrame.List.Items.Count));
  Assert.AreEqual('Spring4D', FFrame.List.Items[0].Caption);
  FFrame.Search.Edit.Text := 'nichts davon';
  FFrame.Search.FilterNow;
  Assert.AreEqual(0, Integer(FFrame.List.Items.Count));
end;

procedure TAtlasComponentsFrameTests.SelectionShowsDetailsAndEnablesComplete;
var
  mRow: TAtlasComponentRow;
begin
  Assert.IsFalse(FFrame.CompleteButton.Enabled, 'ohne Auswahl nichts zu ergänzen');
  FFrame.List.Selected := FFrame.List.Items[2];
  Assert.IsTrue(FFrame.SelectedRow(mRow));
  Assert.AreEqual('Zeos', mRow.Name);
  Assert.IsTrue(Pos('Zeos', FFrame.DetailsText.Caption) > 0, FFrame.DetailsText.Caption);
  Assert.IsTrue(FFrame.CompleteButton.Enabled);
end;

procedure TAtlasComponentsFrameTests.InstallationRowsCannotBeCompleted;
begin
  FFrame.List.Selected := FFrame.List.Items[0];
  Assert.IsFalse(FFrame.CompleteButton.Enabled);
end;

procedure TAtlasComponentsFrameTests.StatusLineCountsComponents;
begin
  Assert.IsTrue(string(FFrame.Status.Caption).Contains('3'), FFrame.Status.Caption);
  Assert.IsTrue(string(FFrame.Status.Caption).Contains('Kasse'), FFrame.Status.Caption);
end;

procedure TAtlasComponentsFrameTests.EmptyAndFailedStatesShowTheirMessage;
begin
  FFrame.ShowState(TAtlasComponentsState.Empty, 'Kein Projekt geöffnet.');
  Assert.AreEqual(0, Integer(FFrame.List.Items.Count));
  Assert.AreEqual(Ord(TAtlasComponentsState.Empty), Ord(FFrame.State));
  Assert.IsFalse(FFrame.SaveButton.Enabled);
  FFrame.ShowState(TAtlasComponentsState.Failed, 'Keine Antwort.');
  Assert.AreEqual(Ord(TAtlasComponentsState.Failed), Ord(FFrame.State));
  Assert.IsFalse(FFrame.CompleteButton.Enabled);
end;

procedure TAtlasComponentsFrameTests.RefreshButtonFiresEventAndWaitsWhileLoading;
begin
  FFrame.RefreshButton.Click;
  Assert.AreEqual(1, FRefreshed);
  FFrame.ShowState(TAtlasComponentsState.Loading, 'Stückliste wird gelesen …');
  Assert.IsFalse(FFrame.RefreshButton.Enabled, 'während des Lesens nicht noch einmal');
end;

procedure TAtlasComponentsFrameTests.RefreshKeepsTheSelection;
var
  mRow: TAtlasComponentRow;
begin
  FFrame.List.Selected := FFrame.List.Items[2];
  FFrame.SetData(Sample);
  Assert.IsTrue(FFrame.SelectedRow(mRow));
  Assert.AreEqual('Zeos', mRow.Name);
end;

procedure TAtlasComponentsFrameTests.CompleteButtonFiresEventForTheSelectedRow;
begin
  FFrame.List.Selected := FFrame.List.Items[2];
  FFrame.CompleteButton.Click;
  Assert.AreEqual(1, FCompleted);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasComponentsFrameTests);

end.
