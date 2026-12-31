unit Atlas.IDE.Assistants.Access.Hosting.QuestionDialog.Tests;

// Fenster „KI-Assistent fragt“ (#2620): Optionen und eigene Antwort, „Antworten“ erst mit Auswahl, Antwort, Später
// und Abbrechen an den Eingang, neue Frage ersetzt den Inhalt; dazu das Fenster „Atlas-KI-Protokoll“ (#2049).
// Zellen, Kopfzeile und Sperrgründe ohne Fenster prüft Atlas.IDE.Assistants.Access.Hosting.LogModel.Tests.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Assistants.Access.Hosting.QuestionDialog;

type
  [TestFixture]
  [Category('Atlas.IDE.Assistants')]
  TAtlasQuestionDialogTests = class
  private
    FDialog: TAtlasQuestionDialog;
    FId: string;
    FAnswer: string;
    FLater: string;
    FCancelled: string;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ShowsOptionsAndOwnAnswer;
    [Test]
    procedure AnswerNeedsAChoice;
    [Test]
    procedure TypingChoosesOwnAnswer;
    [Test]
    procedure WithoutOptionsOnlyText;
    [Test]
    procedure LaterAndCancelReachTheInbox;
    [Test]
    procedure NextQuestionReplacesContent;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Assistants')]
  TAtlasAssistantsLogFrameTests = class
  public
    [Test]
    procedure FrameShowsEntriesWithoutWindow;
    [Test]
    procedure FilterShowsOneAssistant;
    /// <summary>Volles Protokoll: Fällt vorn ein Eintrag weg, bleibt derselbe Eintrag gewählt; ist er selbst
    /// weggefallen, ist keiner mehr gewählt (#4559).</summary>
    [Test]
    procedure SelectionStaysWithItsEntry;
    /// <summary>Knöpfe und Auswahl „Alle Assistenten“ überdecken sich bei keiner Breite, ragen nicht aus ihrer
    /// Zeile und nicht in die Liste; schmal bricht die Zeile um.</summary>
    [Test]
    procedure BarWrapsInsteadOfOverlapping;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Vcl.Controls,
  Vcl.Forms,
  Atlas.IDE.Assistants.Access.Internals.Log,
  Atlas.IDE.Assistants.Access.Hosting.LogFrame,
  Atlas.IDE.Assistants.Access.Hosting.LogModel,
  Atlas.Text.AssistantOrigin.Contract,
  Atlas.IDE.Assistants.Access.Contract.Log,
  Atlas.IDE.Assistants.Access.Contract.Questions;

/// <summary>Assistent ohne Sitzung bzw. unbekannt mit ''.</summary>
function Who(const AClient: string): TAtlasAssistantOrigin;
begin
  Result := TAtlasAssistantOrigin.Make(AClient, '');
end;

function Sample(const AId: string; const AOptions: TArray<string>; AAllowText: Boolean): TAtlasQuestion;
begin
  Result := Default(TAtlasQuestion);
  Result.Id := AId;
  Result.Question := 'Welche Unit soll die Methode bekommen?';
  Result.Options := AOptions;
  Result.AllowText := AAllowText;
  Result.Client := 'Assistent A';
end;

{ TAtlasQuestionDialogTests }

procedure TAtlasQuestionDialogTests.SetUp;
begin
  FId := '';
  FAnswer := '';
  FLater := '';
  FCancelled := '';
  FDialog := TAtlasQuestionDialog.CreateQuestion(nil);
  FDialog.OnAnswer :=
    procedure(const AId, AAnswer: string)
    begin
      FId := AId;
      FAnswer := AAnswer;
    end;
  FDialog.OnLater :=
    procedure(const AId: string)
    begin
      FLater := AId;
    end;
  FDialog.OnCancel :=
    procedure(const AId: string)
    begin
      FCancelled := AId;
    end;
end;

procedure TAtlasQuestionDialogTests.TearDown;
begin
  FreeAndNil(FDialog);
  FId := '';
  FAnswer := '';
  FLater := '';
  FCancelled := '';
end;

procedure TAtlasQuestionDialogTests.ShowsOptionsAndOwnAnswer;
begin
  FDialog.ShowQuestion(Sample('q1', TArray<string>.Create('Atlas.IDE.Tests.Run', 'Atlas.IDE.Tests.Testing.Run'), True),
    'Assistent A fragt', 2);
  Assert.AreEqual('Assistent A fragt', FDialog.Caption);
  Assert.AreEqual('Welche Unit soll die Methode bekommen?', FDialog.TextLabel.Caption);
  Assert.AreEqual(2, Integer(Length(FDialog.Options)));
  Assert.AreEqual('Atlas.IDE.Tests.Testing.Run', FDialog.Options[1].Caption);
  Assert.IsNotNull(FDialog.OwnAnswer, 'eigene Antwort erlaubt');
  Assert.IsNotNull(FDialog.AnswerEdit);
  Assert.Contains(FDialog.MoreLabel.Caption, '2');
end;

procedure TAtlasQuestionDialogTests.AnswerNeedsAChoice;
begin
  FDialog.ShowQuestion(Sample('q1', TArray<string>.Create('A', 'B'), False), '', 0);
  Assert.IsFalse(FDialog.AnswerButton.Enabled, 'ohne Auswahl keine Antwort');
  Assert.IsNull(FDialog.OwnAnswer, 'keine eigene Antwort');
  FDialog.Options[1].Checked := True;
  Assert.IsTrue(FDialog.AnswerButton.Enabled);
  FDialog.AnswerButton.Click;
  Assert.AreEqual('q1', FId);
  Assert.AreEqual('B', FAnswer);
end;

procedure TAtlasQuestionDialogTests.TypingChoosesOwnAnswer;
begin
  FDialog.ShowQuestion(Sample('q2', TArray<string>.Create('A'), True), '', 0);
  FDialog.AnswerEdit.Text := 'Atlas.UI.Tests.Run';
  Assert.IsTrue(FDialog.OwnAnswer.Checked, 'Tippen wählt die eigene Antwort');
  FDialog.AnswerButton.Click;
  Assert.AreEqual('Atlas.UI.Tests.Run', FAnswer);
end;

procedure TAtlasQuestionDialogTests.WithoutOptionsOnlyText;
begin
  FDialog.ShowQuestion(Sample('q3', nil, True), '', 0);
  Assert.AreEqual(0, Integer(Length(FDialog.Options)));
  Assert.IsNull(FDialog.OwnAnswer);
  Assert.IsFalse(FDialog.AnswerButton.Enabled);
  FDialog.AnswerEdit.Text := 'TRunner';
  Assert.IsTrue(FDialog.AnswerButton.Enabled);
  FDialog.AnswerButton.Click;
  Assert.AreEqual('TRunner', FAnswer);
end;

procedure TAtlasQuestionDialogTests.LaterAndCancelReachTheInbox;
begin
  FDialog.ShowQuestion(Sample('q4', TArray<string>.Create('A'), False), '', 0);
  FDialog.LaterButton.Click;
  Assert.AreEqual('q4', FLater);
  FDialog.CancelButton.Click;
  Assert.AreEqual('q4', FCancelled);
  Assert.AreEqual('', FAnswer, 'nichts beantwortet');
end;

procedure TAtlasQuestionDialogTests.NextQuestionReplacesContent;
begin
  FDialog.ShowQuestion(Sample('q5', TArray<string>.Create('A', 'B', 'C'), True), '', 1);
  FDialog.ShowQuestion(Sample('q6', TArray<string>.Create('X'), False), '', 0);
  Assert.AreEqual('q6', FDialog.Question.Id);
  Assert.AreEqual(1, Integer(Length(FDialog.Options)));
  Assert.IsNull(FDialog.AnswerEdit);
  Assert.AreEqual('', FDialog.MoreLabel.Caption);
  FDialog.SetWaiting(3);
  Assert.Contains(FDialog.MoreLabel.Caption, '3');
end;

{ TAtlasAssistantsLogFrameTests }

procedure TAtlasAssistantsLogFrameTests.FrameShowsEntriesWithoutWindow;
var
  mFrame: TAtlasAssistantsLogFrame;
  mCounts: TAtlasAssistantsLogCounts;
begin
  mFrame := TAtlasAssistantsLogFrame.Create(nil);
  try
    mCounts := Default(TAtlasAssistantsLogCounts);
    mCounts.Edits := 1;
    mFrame.SetEntries(TArray<TAtlasAssistantsLogEntry>.Create(TAtlasAssistantsLog.EditEntry(TAtlasAssistantsLogKind.Edited,
      'C:\P\Unit1.pas', Who(''), 'a'#10, 'b'#10)), mCounts, EncodeTime(10, 38, 0, 0));
    Assert.Contains(mFrame.Header.Caption, '10:38');
    Assert.IsTrue(mFrame.Buttons[TAtlasLogButton.Session].Enabled, 'eine Änderung: Unterschied der Sitzung möglich');
    Assert.IsFalse(mFrame.Buttons[TAtlasLogButton.Revert].Enabled, 'ohne Auswahl nichts zurückzunehmen');
    mFrame.SetRevertState(TAtlasLogRevertBlock.ChangedSince);
    Assert.IsFalse(mFrame.Buttons[TAtlasLogButton.Revert].Enabled);
    Assert.AreEqual(TAtlasAssistantsLogTexts.BlockText(TAtlasLogRevertBlock.ChangedSince), mFrame.Note.Caption);
    mFrame.SetEntries(nil, Default(TAtlasAssistantsLogCounts), 0);
    Assert.IsFalse(mFrame.Buttons[TAtlasLogButton.Clear].Enabled);
  finally
    mFrame.Free;
  end;
end;

/// <summary>Erster Eintrag; Default ohne.</summary>
function First(const AEntries: TArray<TAtlasAssistantsLogEntry>): TAtlasAssistantsLogEntry;
begin
  Result := Default(TAtlasAssistantsLogEntry);
  if AEntries <> nil then
  begin
    Result := AEntries[0];
  end;
end;

procedure TAtlasAssistantsLogFrameTests.FilterShowsOneAssistant;
var
  mFrame: TAtlasAssistantsLogFrame;
  mA, mB: TAtlasAssistantOrigin;
  mEntries: TArray<TAtlasAssistantsLogEntry>;
begin
  mA := TAtlasAssistantOrigin.Make('Assistent A', '3f2a');
  mB := TAtlasAssistantOrigin.Make('Assistent A', '77c0');
  mEntries := TArray<TAtlasAssistantsLogEntry>.Create(
    TAtlasAssistantsLog.PlainEntry(TAtlasAssistantsLogKind.Build, 'A.dproj', mA, 'ok'),
    TAtlasAssistantsLog.PlainEntry(TAtlasAssistantsLogKind.Build, 'B.dproj', mB, 'ok'),
    TAtlasAssistantsLog.PlainEntry(TAtlasAssistantsLogKind.Refused, 'C.pas', mA, 'nein'));
  mFrame := TAtlasAssistantsLogFrame.Create(nil);
  try
    mFrame.SetEntries(mEntries, Default(TAtlasAssistantsLogCounts), EncodeTime(10, 38, 0, 0));
    Assert.AreEqual(3, Integer(Length(mFrame.AssistantBox.Shown)));
    // Zwei Sitzungen desselben Clients sind zwei Assistenten.
    mFrame.AssistantBox.ShowAssistant(mB, True);
    Assert.AreEqual(1, Integer(Length(mFrame.AssistantBox.Shown)));
    Assert.AreEqual('B.dproj', First(mFrame.AssistantBox.Shown).FileName);
    mFrame.AssistantBox.ShowAssistant(mA, True);
    Assert.AreEqual(2, Integer(Length(mFrame.AssistantBox.Shown)));
    // Neue Einträge folgen dem Filter; ohne Einträge des Assistenten wieder alle.
    mFrame.SetEntries(Copy(mEntries, 1, 1), Default(TAtlasAssistantsLogCounts), EncodeTime(10, 38, 0, 0));
    Assert.AreEqual(1, Integer(Length(mFrame.AssistantBox.Shown)));
    Assert.AreEqual('B.dproj', First(mFrame.AssistantBox.Shown).FileName);
    mFrame.AssistantBox.ShowAssistant(mA, False);
    Assert.AreEqual(1, Integer(Length(mFrame.AssistantBox.Shown)));
  finally
    mFrame.Free;
  end;
end;

/// <summary>Einträge mit den Kennungen AFirst bis AFirst + 2.</summary>
function ThreeFrom(AFirst: Integer): TArray<TAtlasAssistantsLogEntry>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, 3);
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := TAtlasAssistantsLog.EditEntry(TAtlasAssistantsLogKind.Edited, 'C:\P\Unit1.pas', Who(''), 'a'#10,
      'b'#10);
    Result[mIndex].Id := AFirst + mIndex;
  end;
end;

procedure TAtlasAssistantsLogFrameTests.SelectionStaysWithItsEntry;
var
  mHost: TForm;
  mFrame: TAtlasAssistantsLogFrame;
  mEntry: TAtlasAssistantsLogEntry;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := TAtlasAssistantsLogFrame.Create(mHost);
    mFrame.Parent := mHost;
    mFrame.HandleNeeded;
    mFrame.List.HandleNeeded;
    mFrame.SetEntries(ThreeFrom(1), Default(TAtlasAssistantsLogCounts), EncodeTime(10, 38, 0, 0));
    mFrame.List.Selected := mFrame.List.Items[1];
    Assert.IsTrue(mFrame.TrySelected(mEntry));
    Assert.AreEqual(2, mEntry.Id);
    mFrame.SetEntries(ThreeFrom(2), Default(TAtlasAssistantsLogCounts), EncodeTime(10, 38, 0, 0));
    Assert.IsTrue(mFrame.TrySelected(mEntry), 'noch gewählt');
    Assert.AreEqual(2, mEntry.Id, 'derselbe Eintrag, eine Zeile höher');
    mFrame.SetEntries(ThreeFrom(3), Default(TAtlasAssistantsLogCounts), EncodeTime(10, 38, 0, 0));
    Assert.IsFalse(mFrame.TrySelected(mEntry), 'weggefallen: nichts gewählt');
    Assert.IsFalse(mFrame.Buttons[TAtlasLogButton.Diff].Enabled);
  finally
    mHost.Free;
  end;
end;

/// <summary>Höhe der Knopfzeile, wenn der Frame AWidth breit ist; prüft dabei, dass sich ihre Elemente nicht
/// überdecken, ganz in der Zeile liegen und die Zeile nicht in die Liste ragt.</summary>
function BarHeight(AWidth: Integer): Integer;
var
  mHost: TForm;
  mFrame: TAtlasAssistantsLogFrame;
  mBar: TWinControl;
  mIndex, mOther: Integer;
  mControl: TControl;
  mOverlap: TRect;
  mContent: TControl;
begin
  mHost := TForm.CreateNew(nil);
  try
    mHost.ClientWidth := AWidth;
    mHost.ClientHeight := mHost.ScaleValue(400);
    mFrame := TAtlasAssistantsLogFrame.Create(mHost);
    mFrame.Align := alClient;
    mFrame.Parent := mHost;
    mFrame.HandleNeeded;
    mFrame.Realign;
    // Knöpfe und Auswahl teilen eine Zeile.
    mBar := mFrame.AssistantBox.Parent;
    Assert.IsTrue(mBar.ContainsControl(mFrame.Buttons[TAtlasLogButton.Diff]), 'Auswahl gehört in die Knopfzeile');
    // Ohne Einträge zeigt der Frame statt der Liste den Hinweis (beide alClient). Die VCL ordnet unsichtbare
    // Steuerelemente nicht, die Lage der versteckten Liste ist dann alt: geprüft wird, was zu sehen ist.
    mContent := mFrame.List;
    for mIndex := 0 to mFrame.ControlCount - 1 do
    begin
      if not mContent.Visible and mFrame.Controls[mIndex].Visible and (mFrame.Controls[mIndex].Align = alClient) then
      begin
        mContent := mFrame.Controls[mIndex];
      end;
    end;
    Assert.IsTrue(mContent.Visible, 'Liste oder Hinweis sichtbar');
    Assert.IsTrue(mBar.Top + mBar.Height <= mContent.Top, Format('Breite %d: Zeile ragt in die Liste', [AWidth]));
    for mIndex := 0 to mBar.ControlCount - 1 do
    begin
      mControl := mBar.Controls[mIndex];
      Assert.IsTrue(mControl.Left >= 0, Format('Breite %d: %s links abgeschnitten', [AWidth, mControl.ClassName]));
      Assert.IsTrue(mControl.Left + mControl.Width <= mBar.ClientWidth,
        Format('Breite %d: %s rechts abgeschnitten', [AWidth, mControl.ClassName]));
      Assert.IsTrue(mControl.Top + mControl.Height <= mBar.ClientHeight,
        Format('Breite %d: %s unten abgeschnitten', [AWidth, mControl.ClassName]));
      for mOther := mIndex + 1 to mBar.ControlCount - 1 do
      begin
        Assert.IsFalse(IntersectRect(mOverlap, mControl.BoundsRect, mBar.Controls[mOther].BoundsRect),
          Format('Breite %d: Element %d überdeckt Element %d', [AWidth, mIndex, mOther]));
      end;
    end;
    Result := mBar.Height;
  finally
    mHost.Free;
  end;
end;

procedure TAtlasAssistantsLogFrameTests.BarWrapsInsteadOfOverlapping;
var
  mWide, mMiddle, mNarrow: Integer;
begin
  mWide := BarHeight(1000);
  mMiddle := BarHeight(450);
  mNarrow := BarHeight(230);
  // Schmaler als die Auswahl: Sie passt sich an.
  BarHeight(200);
  Assert.IsTrue(mMiddle > mWide, Format('mittel %d, breit %d: Zeile bricht nicht um', [mMiddle, mWide]));
  Assert.IsTrue(mNarrow > mMiddle, Format('schmal %d, mittel %d: Zeile bricht nicht weiter um', [mNarrow, mMiddle]));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasQuestionDialogTests);
  TDUnitX.RegisterTestFixture(TAtlasAssistantsLogFrameTests);

end.
