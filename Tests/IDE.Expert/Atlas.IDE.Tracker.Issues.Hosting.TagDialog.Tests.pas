/// <summary>Tests des Dialogs „Tag setzen“ (#3803).</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.TagDialog.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Contract.TagDialog,
  Atlas.IDE.Tracker.Issues.Hosting.TagDialog;

type
  /// <summary>Laden, filtern, wählen und die Ansicht nach dem Schließen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTagDialogTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Geprüfter Dialog, nicht gezeigt.</summary>
    FDialog: TAtlasTagDialog;
    /// <summary>Text ins Filterfeld tippen.</summary>
    procedure TypeText(const AText: string);
    /// <summary>Namen in der Liste, mit Komma getrennt.</summary>
    function Listed: string;
  public
    /// <summary>Deutscher Dialog zu ATL-812, an dem „Star“ schon hängt.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Räumt auf.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Bis die Tags da sind, steht dort „werden geladen“, und „Setzen“ ist gesperrt.</summary>
    [Test]
    procedure StartsLoading;
    /// <summary>Die Liste zeigt die nicht gesetzten nach Namen, das erste ist gewählt.</summary>
    [Test]
    procedure ListsWhatIsNotSet;
    /// <summary>Tippen grenzt sofort ein; ohne Treffer steht der Grund da.</summary>
    [Test]
    procedure FilterNarrowsAndTellsWhenEmpty;
    /// <summary>Beim Eingrenzen bleibt das gewählte Tag gewählt, solange es passt.</summary>
    [Test]
    procedure FilterKeepsTheSelection;
    /// <summary>Ein Fehler steht statt der Liste.</summary>
    [Test]
    procedure ErrorReplacesTheList;
    /// <summary>Sind alle Tags gesetzt, sagt der Dialog das.</summary>
    [Test]
    procedure TellsWhenNothingIsLeft;
    /// <summary>Hat der Tracker mehr Tags, als Atlas lädt, steht das unter der Liste.</summary>
    [Test]
    procedure TellsWhenTheListIsCut;
    /// <summary>Rechts steht der Besitzer, bei eigenen „meins“.</summary>
    [Test]
    procedure NamesTheOwner;
    /// <summary>Größer ziehen gibt der Liste die Höhe.</summary>
    [Test]
    procedure GrowsWithWindow;
    /// <summary>Kommen die Tags erst nach dem Schließen, geschieht nichts.</summary>
    [Test]
    procedure ViewSurvivesTheDialog;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Tests.DialogSmoke;

/// <summary>Auswahl eines Servers: ein gesetztes, ein eigenes und ein geteiltes Tag.</summary>
function Choices: TArray<TAtlasIssueTag>;
begin
  Result := nil;
  SetLength(Result, 3);
  Result[0] := TAtlasIssueTag.Create('6-1', 'Star', '#bababa', '#444');
  Result[1] := TAtlasIssueTag.Create('6-3', 'Wartet', '#c5b3f2', '#2d1b69');
  Result[1].Note := 'jonas.k';
  Result[2] := TAtlasIssueTag.Create('6-2', 'Altlast', '#e6a07a', '#3a1c08');
  Result[2].Note := 'mb';
  Result[2].Mine := True;
end;

{ TAtlasTagDialogTests }

procedure TAtlasTagDialogTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FDialog := TAtlasTagDialog.CreateDialog(nil, 'ATL-812', Copy(Choices, 0, 1));
end;

procedure TAtlasTagDialogTests.TearDown;
begin
  FreeAndNil(FDialog);
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasTagDialogTests.TypeText(const AText: string);
begin
  FDialog.FilterBar.Edit.Text := AText;
  FDialog.FilterBar.FilterNow;
end;

function TAtlasTagDialogTests.Listed: string;
begin
  Result := FDialog.List.Items.CommaText;
end;

procedure TAtlasTagDialogTests.StartsLoading;
var
  mTag: TAtlasIssueTag;
begin
  Assert.AreEqual('Tag setzen: ATL-812', FDialog.Caption);
  Assert.AreEqual('Tags werden geladen …', FDialog.EmptyText);
  Assert.IsFalse(FDialog.OkButton.Enabled);
  Assert.IsFalse(FDialog.Chosen(mTag));
end;

procedure TAtlasTagDialogTests.ListsWhatIsNotSet;
var
  mTag: TAtlasIssueTag;
begin
  Assert.IsTrue(TAtlasDialogSmoke.Realize(FDialog) > 1);
  FDialog.ShowTags(Choices);
  Assert.AreEqual('Altlast,Wartet', Listed);
  Assert.AreEqual('', FDialog.EmptyText);
  Assert.IsTrue(FDialog.OkButton.Enabled);
  Assert.IsTrue(FDialog.Chosen(mTag));
  Assert.AreEqual('6-2', mTag.Id);
end;

procedure TAtlasTagDialogTests.FilterNarrowsAndTellsWhenEmpty;
var
  mTag: TAtlasIssueTag;
begin
  FDialog.ShowTags(Choices);
  TypeText('WART');
  Assert.AreEqual('Wartet', Listed);
  Assert.IsTrue(FDialog.Chosen(mTag));
  Assert.AreEqual('6-3', mTag.Id);
  TypeText('xyz');
  Assert.AreEqual('', Listed);
  Assert.AreEqual('Kein Tag passt zu „xyz“.', FDialog.EmptyText);
  Assert.IsFalse(FDialog.OkButton.Enabled);
end;

procedure TAtlasTagDialogTests.FilterKeepsTheSelection;
var
  mTag: TAtlasIssueTag;
begin
  FDialog.ShowTags(Choices);
  FDialog.List.ItemIndex := 1;
  TypeText('t');
  Assert.AreEqual('Altlast,Wartet', Listed);
  Assert.IsTrue(FDialog.Chosen(mTag));
  Assert.AreEqual('6-3', mTag.Id);
end;

procedure TAtlasTagDialogTests.ErrorReplacesTheList;
begin
  FDialog.ShowError('Tracker nicht erreichbar.');
  Assert.AreEqual('Tracker nicht erreichbar.', FDialog.EmptyText);
  TypeText('a');
  Assert.AreEqual('Tracker nicht erreichbar.', FDialog.EmptyText, 'auch beim Tippen');
end;

procedure TAtlasTagDialogTests.TellsWhenNothingIsLeft;
begin
  FDialog.ShowTags(Copy(Choices, 0, 1));
  Assert.AreEqual('Es gibt kein weiteres Tag.', FDialog.EmptyText);
end;

procedure TAtlasTagDialogTests.TellsWhenTheListIsCut;
var
  mTags: TArray<TAtlasIssueTag>;
  mIndex: Integer;
begin
  Assert.AreEqual('Gesetzte Tags stehen nicht in der Liste.', FDialog.Note.Caption);
  SetLength(mTags, TAtlasIssueTag.cMaxChoices);
  for mIndex := 0 to High(mTags) do
  begin
    mTags[mIndex] := TAtlasIssueTag.Create(IntToStr(mIndex), 'n' + IntToStr(mIndex), '', '');
  end;
  FDialog.ShowTags(mTags);
  Assert.AreEqual('Nur die ersten 1000 Tags des Trackers.', FDialog.Note.Caption);
  FDialog.ShowTags(Choices);
  Assert.AreEqual('Gesetzte Tags stehen nicht in der Liste.', FDialog.Note.Caption);
end;

procedure TAtlasTagDialogTests.NamesTheOwner;
begin
  Assert.AreEqual('meins', TAtlasTagDialog.OwnerText(Choices[2]));
  Assert.AreEqual('jonas.k', TAtlasTagDialog.OwnerText(Choices[1]));
end;

procedure TAtlasTagDialogTests.GrowsWithWindow;
const
  cMore = 100;
var
  mHeight: Integer;
begin
  mHeight := FDialog.List.Parent.Height;
  FDialog.Height := FDialog.Height + cMore;
  Assert.AreEqual(mHeight + cMore, FDialog.List.Parent.Height);
end;

procedure TAtlasTagDialogTests.ViewSurvivesTheDialog;
var
  mView: TAtlasTagDialogView;
  mHold: IAtlasTagDialog;
begin
  mView := TAtlasTagDialogView.Create(FDialog);
  mHold := mView;
  mHold.ShowTags(Choices);
  Assert.AreEqual('Altlast,Wartet', Listed);
  mView.Forget;
  mHold.ShowError('zu spät');
  mHold.ShowTags(nil);
  Assert.AreEqual('Altlast,Wartet', Listed, 'der Dialog bekommt nichts mehr');
  Assert.AreEqual('', FDialog.EmptyText);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTagDialogTests);

end.
