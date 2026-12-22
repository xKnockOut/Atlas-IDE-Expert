unit Atlas.IDE.VersionControl.StructureView.Hosting.Frame.Tests;

// Inhalt des Fensters „Atlas-Strukturvergleich“ (#3954): Zeilen je Element, Einzelheiten, Suche, Statuszeile, Rückfall
// auf den Zeilenvergleich und die Befehle mit ihren Tasten.

interface

uses
  System.Classes,
  Vcl.Forms,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.StructureView.Contract,
  Atlas.IDE.VersionControl.StructureView.Hosting.Frame;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasStructureFrameTests = class
  private
    FForm: TForm;
    FFrame: TAtlasStructureFrame;
    FTextCompared: Integer;
    FShown: string;
    FLanguage: TAtlasLanguage;
    procedure DoTextCompare(ASender: TObject);
    procedure DoShow(ASender: TObject; const AChange: TAtlasStructureChange);
    /// <summary>Taste AKey mit AShift in der Liste.</summary>
    procedure PressInList(AKey: Word; AShift: TShiftState);
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure StartsWithAHint;
    [Test]
    procedure NewVersionsAnnounceTheCompare;
    [Test]
    procedure ListsOneRowPerElement;
    [Test]
    procedure SelectionShowsOnlyItsLines;
    [Test]
    procedure SearchNarrowsTheList;
    [Test]
    procedure StatusLineCountsAndCarriesTheNotice;
    [Test]
    procedure WithoutStructureTheWholeDiffIsShown;
    [Test]
    procedure NextResultReplacesTheWholeDiff;
    [Test]
    procedure EnterAndTextCompareFireTheirEvents;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  Vcl.Controls;

type
  /// <summary>Zugriff auf die geschützten Tastenereignisse.</summary>
  TWinControlAccess = class(TWinControl);

function Versions: TAtlasStructureVersions;
begin
  Result.Old.Caption := 'r1482';
  Result.Old.FileName := 'Kasse.pas';
  Result.Old.Text := 'unit Kasse;'#13#10'alt'#13#10'end.';
  Result.New.Caption := 'Lokal';
  Result.New.FileName := 'Kasse.pas';
  Result.New.Text := 'unit Kasse;'#13#10'neu'#13#10'end.';
end;

/// <summary>Buchen geändert, Storno neu, drei unverändert.</summary>
function Answer: TAtlasStructureAnswer;
begin
  Result := Default(TAtlasStructureAnswer);
  Result.Parsed := True;
  Result.Unchanged := 3;
  SetLength(Result.Changes, 2);
  Result.Changes[0].Kind := TAtlasStructureChangeKind.Changed;
  Result.Changes[0].Name := 'TKasse.Buchen';
  Result.Changes[0].AddedLines := 1;
  Result.Changes[0].RemovedLines := 1;
  Result.Changes[0].OldLines.First := 2;
  Result.Changes[0].OldLines.Last := 2;
  Result.Changes[0].NewLines := Result.Changes[0].OldLines;
  Result.Changes[1].Kind := TAtlasStructureChangeKind.Added;
  Result.Changes[1].Name := 'TKasse.Storno';
  Result.Changes[1].NewLines.First := 3;
  Result.Changes[1].NewLines.Last := 3;
end;

{ TAtlasStructureFrameTests }

procedure TAtlasStructureFrameTests.DoTextCompare(ASender: TObject);
begin
  Inc(FTextCompared);
end;

procedure TAtlasStructureFrameTests.DoShow(ASender: TObject; const AChange: TAtlasStructureChange);
begin
  FShown := AChange.Name;
end;

procedure TAtlasStructureFrameTests.SetUp;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FForm := TForm.CreateNew(nil);
  FForm.Width := 600;
  FForm.Height := 500;
  FFrame := TAtlasStructureFrame.Create(FForm);
  FFrame.Parent := FForm;
  FFrame.Align := alClient;
  FForm.HandleNeeded;
  FFrame.HandleNeeded;
  FTextCompared := 0;
  FShown := '';
  FFrame.OnTextCompare := DoTextCompare;
  FFrame.OnShowPlace := DoShow;
end;

procedure TAtlasStructureFrameTests.TearDown;
begin
  FreeAndNil(FForm);
  FFrame := nil;
  FShown := '';
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasStructureFrameTests.PressInList(AKey: Word; AShift: TShiftState);
var
  mKey: Word;
begin
  mKey := AKey;
  TWinControlAccess(FFrame.List).KeyDown(mKey, AShift);
end;

procedure TAtlasStructureFrameTests.StartsWithAHint;
begin
  Assert.IsTrue(FFrame.Empty.Visible);
  Assert.IsTrue(FFrame.Empty.Caption.StartsWith('Wählen Sie'));
  Assert.IsFalse(FFrame.TextCompareButton.Enabled);
end;

procedure TAtlasStructureFrameTests.NewVersionsAnnounceTheCompare;
begin
  FFrame.SetVersions(Versions);
  Assert.AreEqual('Kasse.pas · r1482 ↔ Lokal', string(FFrame.Heading.Caption));
  Assert.AreEqual('Beide Stände werden verglichen …', string(FFrame.Empty.Caption));
  Assert.IsTrue(FFrame.TextCompareButton.Enabled);
end;

procedure TAtlasStructureFrameTests.ListsOneRowPerElement;
begin
  FFrame.SetVersions(Versions);
  FFrame.SetAnswer(Answer);
  Assert.IsFalse(FFrame.Empty.Visible);
  Assert.AreEqual(2, FFrame.List.Items.Count);
  Assert.AreEqual('~', FFrame.List.Items[0].Caption);
  Assert.AreEqual('TKasse.Buchen', FFrame.List.Items[0].SubItems[0]);
  Assert.AreEqual('geändert (+1 −1)', FFrame.List.Items[0].SubItems[1]);
end;

procedure TAtlasStructureFrameTests.SelectionShowsOnlyItsLines;
begin
  FFrame.SetVersions(Versions);
  FFrame.SetAnswer(Answer);
  FFrame.List.ItemIndex := 0;
  Assert.Contains(FFrame.Details.Text, '- alt');
  Assert.Contains(FFrame.Details.Text, '+ neu');
  Assert.DoesNotContain(FFrame.Details.Text, 'unit Kasse');
end;

procedure TAtlasStructureFrameTests.SearchNarrowsTheList;
begin
  FFrame.SetVersions(Versions);
  FFrame.SetAnswer(Answer);
  FFrame.Search.Edit.Text := 'storno';
  Assert.AreEqual(1, FFrame.List.Items.Count);
  FFrame.Search.Edit.Text := 'fehlt';
  Assert.AreEqual('Kein Element passt zur Suche.', string(FFrame.Empty.Caption));
end;

procedure TAtlasStructureFrameTests.StatusLineCountsAndCarriesTheNotice;
begin
  FFrame.SetVersions(Versions);
  FFrame.SetAnswer(Answer);
  Assert.AreEqual('2 Änderungen · 3 unverändert, ausgeblendet', string(FFrame.Status.Caption));
  FFrame.ShowNotice('Hinweis.');
  Assert.AreEqual('2 Änderungen · 3 unverändert, ausgeblendet · Hinweis.', string(FFrame.Status.Caption));
end;

procedure TAtlasStructureFrameTests.WithoutStructureTheWholeDiffIsShown;
begin
  FFrame.SetVersions(Versions);
  FFrame.ShowWholeDiff('Grund.');
  Assert.AreEqual('Grund.', string(FFrame.Empty.Caption));
  Assert.Contains(FFrame.Details.Text, 'unit Kasse');
  Assert.Contains(FFrame.Details.Text, '- alt');
  Assert.AreEqual('', string(FFrame.Status.Caption));
end;

procedure TAtlasStructureFrameTests.NextResultReplacesTheWholeDiff;
begin
  FFrame.SetVersions(Versions);
  FFrame.ShowWholeDiff('Grund.');
  FFrame.SetAnswer(Answer);
  Assert.AreEqual('', FFrame.Details.Text);
  Assert.AreEqual(2, FFrame.List.Items.Count);
end;

procedure TAtlasStructureFrameTests.EnterAndTextCompareFireTheirEvents;
begin
  FFrame.SetVersions(Versions);
  FFrame.SetAnswer(Answer);
  FFrame.List.ItemIndex := 1;
  PressInList(VK_RETURN, []);
  Assert.AreEqual('TKasse.Storno', FShown);
  PressInList(Ord('T'), [ssCtrl]);
  Assert.AreEqual(1, FTextCompared);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStructureFrameTests);

end.
