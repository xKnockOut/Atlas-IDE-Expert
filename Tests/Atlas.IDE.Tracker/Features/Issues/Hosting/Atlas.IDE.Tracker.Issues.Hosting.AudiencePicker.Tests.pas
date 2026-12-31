/// <summary>Tests der Klappliste „Für alle“ bzw. Gruppe an einem Kommentarfeld (#2436).</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.AudiencePicker.Tests;

interface

uses
  Vcl.Forms,
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Internals.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Hosting.AudiencePicker;

type
  /// <summary>Anzeigen, wählen, nachladen und lösen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasAudiencePickerTests = class
  strict private
    /// <summary>Fenster der Tests.</summary>
    FForm: TForm;
    /// <summary>Geprüfte Klappliste.</summary>
    FPicker: TAtlasAudiencePicker;
    /// <summary>Zahl der gemeldeten Wahlen.</summary>
    FPicked: Integer;
    /// <summary>Offene Anfrage nach den Gruppen.</summary>
    FAsked: TAtlasCommentGroupsDone;
    /// <summary>Zählt FPicked.</summary>
    procedure CountPicked(Sender: TObject);
    /// <summary>Auswahl mit der Vorgabe ADefault.</summary>
    function Choice(const ADefault: string): IAtlasAudienceChoice;
    /// <summary>Antwort des Trackers: „Team B“ und „Nur Entwicklung“.</summary>
    procedure AnswerGroups;
    /// <summary>Einträge der Liste, mit | getrennt.</summary>
    function Items: string;
  public
    /// <summary>Fenster mit leerer Klappliste.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt Fenster und Anfrage frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Auswahl ist die Liste ausgeblendet, auch nachdem eine da war.</summary>
    [Test]
    procedure HiddenWithoutChoice;
    /// <summary>Gruppen tragen ein Schloss, die Vorgabe ist gewählt.</summary>
    [Test]
    procedure ShowsDefaultWithLock;
    /// <summary>Gelesene Gruppen kommen dazu, die Wahl bleibt.</summary>
    [Test]
    procedure AddsLoadedGroups;
    /// <summary>Was der Benutzer wählt, gilt beim Senden.</summary>
    [Test]
    procedure PassesChoiceOn;
    /// <summary>Ohne Gruppen erklärt der Hint, warum.</summary>
    [Test]
    procedure ExplainsMissingGroups;
    /// <summary>Kommt die Antwort nach dem Schließen, passiert nichts.</summary>
    [Test]
    procedure AnswerAfterClosing;
    /// <summary>Die Klappliste nennt, für wen geschrieben wird, und meldet jede Wahl des Benutzers.</summary>
    [Test]
    procedure TellsAudience;
    /// <summary>Wird die Wahl zurückgesetzt (Fenster geschlossen), zeigt die Klappliste die Vorgabe.</summary>
    [Test]
    procedure ShowsTheResetChoice;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.IDE.Tracker.Issues.Contract.Visibility;

{ TAtlasAudiencePickerTests }

procedure TAtlasAudiencePickerTests.Setup;
begin
  FAsked := nil;
  FForm := TForm.CreateNew(nil);
  FPicker := TAtlasAudiencePicker.CreateIn(FForm, FForm);
end;

procedure TAtlasAudiencePickerTests.TearDown;
begin
  FreeAndNil(FForm);
  FPicker := nil;
  FAsked := nil;
end;

function TAtlasAudiencePickerTests.Choice(const ADefault: string): IAtlasAudienceChoice;
begin
  Result := TAtlasAudienceChoice.Create(FixedDefault(ADefault),
    procedure(const ADone: TAtlasCommentGroupsDone)
    begin
      FAsked := ADone;
    end);
end;

procedure TAtlasAudiencePickerTests.CountPicked(Sender: TObject);
begin
  Inc(FPicked);
end;

procedure TAtlasAudiencePickerTests.AnswerGroups;
begin
  FAsked(True, TArray<TAtlasCommentGroup>.Create(TAtlasCommentGroup.Create('3-2', 'Team B'),
    TAtlasCommentGroup.Create('3-1', 'Nur Entwicklung')));
end;

function TAtlasAudiencePickerTests.Items: string;
begin
  FPicker.HandleNeeded;
  Result := Trim(FPicker.Items.Text).Replace(sLineBreak, '|');
end;

procedure TAtlasAudiencePickerTests.HiddenWithoutChoice;
begin
  Assert.IsFalse(FPicker.Visible);
  FPicker.Bind(Choice(''));
  Assert.IsTrue(FPicker.Visible);
  FPicker.Bind(nil);
  Assert.IsFalse(FPicker.Visible);
  AnswerGroups;
  Assert.IsNull(FPicker.Source);
end;

procedure TAtlasAudiencePickerTests.ShowsDefaultWithLock;
begin
  FPicker.Bind(Choice('Nur Entwicklung'));
  Assert.AreEqual(TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.CommentAudienceEveryone) + '|🔒 Nur Entwicklung',
    Items);
  Assert.AreEqual(1, FPicker.Choice);
  Assert.AreEqual(TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.CommentAudienceHint), FPicker.Hint);
end;

procedure TAtlasAudiencePickerTests.AddsLoadedGroups;
begin
  FPicker.Bind(Choice('Team B'));
  Assert.AreEqual(1, FPicker.Choice);
  AnswerGroups;
  Assert.AreEqual(TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.CommentAudienceEveryone) +
    '|🔒 Nur Entwicklung|🔒 Team B', Items);
  Assert.AreEqual(2, FPicker.Choice);
end;

procedure TAtlasAudiencePickerTests.PassesChoiceOn;
begin
  FPicker.Bind(Choice('Nur Entwicklung'));
  FPicker.Choice := 0;
  FPicker.OnChange(FPicker);
  Assert.IsFalse(FPicker.Source.Audience.Limited);
  FPicker.Bind(nil);
  FPicker.OnChange(FPicker);
end;

procedure TAtlasAudiencePickerTests.ExplainsMissingGroups;
begin
  FPicker.Bind(Choice(''));
  FAsked(True, nil);
  Assert.AreEqual(TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.CommentAudienceNoGroups), FPicker.Hint);
end;

procedure TAtlasAudiencePickerTests.AnswerAfterClosing;
var
  mChoice: IAtlasAudienceChoice;
begin
  mChoice := Choice('');
  FPicker.Bind(mChoice);
  FreeAndNil(FForm);
  AnswerGroups;
  Assert.AreEqual(3, Integer(Length(mChoice.Rows)));
end;

procedure TAtlasAudiencePickerTests.TellsAudience;
begin
  Assert.IsFalse(FPicker.Audience.Chosen, 'ohne Auswahl wie im Projekt vorgegeben');
  FPicker.Bind(Choice('Nur Entwicklung'));
  Assert.AreEqual('Nur Entwicklung', FPicker.Audience.Group.Name);
  FPicked := 0;
  FPicker.OnPicked := CountPicked;
  FPicker.Choice := 0;
  FPicker.OnChange(FPicker);
  Assert.IsTrue(FPicker.Audience.Chosen);
  Assert.IsFalse(FPicker.Audience.Limited);
  Assert.AreEqual(1, FPicked);
end;

procedure TAtlasAudiencePickerTests.ShowsTheResetChoice;
begin
  FPicker.Bind(Choice('Nur Entwicklung'));
  FPicker.Choice := 0;
  FPicker.OnChange(FPicker);
  FPicker.Source.Reset;
  Assert.AreEqual(1, FPicker.Choice);
  Assert.AreEqual('Nur Entwicklung', FPicker.Audience.Group.Name);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasAudiencePickerTests);

end.
