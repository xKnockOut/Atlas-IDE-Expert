/// <summary>Textfelder und Akzeptanzkriterien im Fenster „Atlas-Issue“ (#3640).</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.TextFields.Tests;

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueFrameTextFieldsTests = class
  private
    FHost: TForm;
    FFrame: TAtlasIssueFrame;
    FLanguage: TAtlasLanguage;
    /// <summary>Gemeldete Wünsche, je „Wunsch;“.</summary>
    FLog: string;
    /// <summary>Gibt die Meldungen zurück und leert sie.</summary>
    function TakeLog: string;
    /// <summary>Wünsche ausführen, die erst nach dem Klick laufen.</summary>
    procedure AfterClick;
    /// <summary>Issue mit Beschreibung, Testanleitung und Akzeptanzkriterien (1 von 3 erledigt).</summary>
    function Sample: TAtlasTrackerDetails;
    /// <summary>ADetails zeigen.</summary>
    procedure Show(const ADetails: TAtlasTrackerDetails);
    /// <summary>Oberkante des Abschnitts ACaption auf dem Bildschirm; -1 ohne.</summary>
    function TopOf(const ACaption: string): Integer;
  public
    /// <summary>Fenster in deutscher Oberfläche.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt das Fenster frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Jedes Feld mit eigener Überschrift, unter der Beschreibung und vor den Kommentaren.</summary>
    [Test]
    procedure SectionsBelowDescription;
    /// <summary>Der Kopf zeigt „Akzeptanz 1/3“ neben dem Fortschritt der Beschreibung.</summary>
    [Test]
    procedure HeaderShowsAcceptance;
    /// <summary>Ein Klick meldet Feld und Punkt; Kästchen anderer Felder sind nur Anzeige.</summary>
    [Test]
    procedure ClickReportsFieldAndItem;
    /// <summary>„Punkt hinzufügen …“ steht nur unter Akzeptanzkriterien und nennt sein Feld.</summary>
    [Test]
    procedure AddItemNamesTheField;
    /// <summary>Ohne Recht stehen Kästchen und „Punkt hinzufügen …“ gesperrt da und sagen, warum.</summary>
    [Test]
    procedure LocksWithReason;
    /// <summary>Ohne issues.preview.checklists: Listen wie geschrieben, kein Fortschritt.</summary>
    [Test]
    procedure WithoutChecklists;
    /// <summary>Nach dem Zurückschreiben zeigt das Fenster den neuen Text.</summary>
    [Test]
    procedure ReplacedFieldIsShown;
    /// <summary>Ein Link „issue:312“ (#1123) führt zur Seite des Issues, ohne Adresse bleibt er Text.</summary>
    [Test]
    procedure IssueLinksLeadToTheTracker;
    /// <summary>„Anzeigen“ blättert zu den Akzeptanzkriterien, auch wenn das Issue erst danach geladen ist.</summary>
    [Test]
    procedure RevealScrollsToAcceptance;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Controls,
  Vcl.StdCtrls,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Hosting.DocBox,
  Atlas.IDE.Tracker.Issues.Hosting.IssueBoxes,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.TestSupport,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Types,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.IDE.Tracker.Issues.Internals.IssueViewRules;

const
  cAcceptance = 'Akzeptanzkriterien';
  cGuide = 'Testanleitung';
  cNow = 46000;

function TAtlasIssueFrameTextFieldsTests.TakeLog: string;
begin
  Result := FLog;
  FLog := '';
end;

procedure TAtlasIssueFrameTextFieldsTests.AfterClick;
begin
  FFrame.Perform(cWM_ATLAS_ISSUE_DEFERRED, 0, 0);
end;

function TAtlasIssueFrameTextFieldsTests.Sample: TAtlasTrackerDetails;
var
  mComment: TAtlasTrackerComment;
begin
  Result := TAtlasTrackerDetails.Empty;
  Result.Key := 'ATL-7';
  Result.Title := 'Speichern';
  Result.Description := '- [x] a' + #10 + '- [ ] b';
  Result.TextFields := TArray<TAtlasTrackerTextField>.Create(
    TAtlasTrackerTextField.Create(cGuide, '- [ ] Programm starten'),
    TAtlasTrackerTextField.Create('Leer', ''),
    TAtlasTrackerTextField.Create(cAcceptance, '- [x] eins' + #10 + '- [ ] zwei' + #10 + '- [ ] drei'));
  mComment := Default(TAtlasTrackerComment);
  mComment.Author := 'anna';
  mComment.Text := 'Hallo';
  Result.Comments := [mComment];
  Result.CommentsLoaded := True;
end;

procedure TAtlasIssueFrameTextFieldsTests.Show(const ADetails: TAtlasTrackerDetails);
begin
  FFrame.ShowDetails(ADetails, cNow, '', False);
end;

function TAtlasIssueFrameTextFieldsTests.TopOf(const ACaption: string): Integer;
var
  mIndex: Integer;
  mHead: TAtlasIssueSectionHead;
begin
  Result := -1;
  for mIndex := 0 to FFrame.ComponentCount - 1 do
  begin
    if FFrame.Components[mIndex] is TAtlasIssueSectionHead then
    begin
      mHead := TAtlasIssueSectionHead(FFrame.Components[mIndex]);
      if (mHead.Caption = ACaption) and (mHead.Parent <> nil) then
      begin
        Exit(mHead.ClientOrigin.Y);
      end;
    end;
  end;
end;

procedure TAtlasIssueFrameTextFieldsTests.Setup;
var
  mEvents: TAtlasIssueViewEvents;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FLog := '';
  FHost := TForm.CreateNew(nil);
  FHost.Width := 700;
  FHost.Height := 600;
  FFrame := NewFrame(FHost, TAtlasIssueViewRules.Create);
  FFrame.Parent := FHost;
  mEvents := Default(TAtlasIssueViewEvents);
  mEvents.ToggleTask :=
    procedure(AIndex: Integer)
    begin
      FLog := FLog + 'Beschreibung ' + IntToStr(AIndex) + ';';
    end;
  mEvents.ToggleFieldTask :=
    procedure(AName: string; AIndex: Integer)
    begin
      FLog := FLog + AName + ' ' + IntToStr(AIndex) + ';';
    end;
  mEvents.AddFieldTask :=
    procedure(AName: string)
    begin
      FLog := FLog + 'Neu in ' + AName + ';';
    end;
  FFrame.SetEvents(mEvents);
end;

procedure TAtlasIssueFrameTextFieldsTests.TearDown;
begin
  ReleaseFrame(FHost, FFrame);
  FLog := '';
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasIssueFrameTextFieldsTests.SectionsBelowDescription;
var
  mGuide, mAcceptance: Integer;
begin
  FHost.HandleNeeded;
  Show(Sample);
  mGuide := TopOf(cGuide);
  mAcceptance := TopOf(cAcceptance);
  Assert.IsTrue(mGuide > TopOf(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewDescription)),
    'unter der Beschreibung');
  Assert.IsTrue(mAcceptance > mGuide, 'Reihenfolge des Projekts');
  Assert.IsTrue(TopOf(TAtlasIssueStrings.Fmt(TAtlasIssueTextId.IssuePreviewComments, [1])) > mAcceptance,
    'vor den Kommentaren');
  Assert.AreEqual(-1, TopOf('Leer'), 'leeres Feld');
  Assert.AreEqual(4, Integer(FFrame.Content.Docs.Count), 'Beschreibung, zwei Felder, Kommentar');
end;

procedure TAtlasIssueFrameTextFieldsTests.HeaderShowsAcceptance;
var
  mDetails: TAtlasTrackerDetails;
begin
  Show(Sample);
  Assert.AreEqual('1/2', FFrame.Content.ProgressText);
  Assert.AreEqual('1/3', FFrame.Content.AcceptanceText);
  Assert.AreEqual('ATL-7 · 1/2 · Akzeptanz 1/3', string(FFrame.Content.KeyLabel.Caption));
  Assert.AreEqual('Checkliste: 1 von 2 erledigt' + sLineBreak + 'Akzeptanzkriterien: 1 von 3 erledigt',
    FFrame.Content.KeyLabel.Hint);
  mDetails := Sample;
  mDetails.Description := 'Ohne Liste';
  Show(mDetails);
  Assert.AreEqual('ATL-7 · Akzeptanz 1/3', string(FFrame.Content.KeyLabel.Caption));
  Assert.AreEqual('Akzeptanzkriterien: 1 von 3 erledigt', FFrame.Content.KeyLabel.Hint);
  mDetails.TextFields := nil;
  Show(mDetails);
  Assert.AreEqual('ATL-7', string(FFrame.Content.KeyLabel.Caption), 'ohne Akzeptanzkriterien');
end;

procedure TAtlasIssueFrameTextFieldsTests.ClickReportsFieldAndItem;
begin
  Show(Sample);
  Assert.IsNotNull(FFrame.Content.AcceptanceBox);
  FFrame.Content.AcceptanceBox.OnLink('atlas-task:2');
  Assert.AreEqual('', TakeLog, 'nicht im Klick');
  AfterClick;
  Assert.AreEqual(cAcceptance + ' 2;', TakeLog);
  AfterClick;
  Assert.AreEqual('', TakeLog, 'nur einmal');
  FFrame.Content.TaskBox.OnLink('atlas-task:1');
  AfterClick;
  Assert.AreEqual('Beschreibung 1;', TakeLog, 'die Beschreibung bleibt getrennt');
  Assert.IsFalse(FFrame.Content.Docs[1].HasTasks, 'Testanleitung: nur Anzeige');
  FFrame.SetFlag(TAtlasIssueFlag.ChecklistBusy, True);
  FFrame.Content.AcceptanceBox.OnLink('atlas-task:2');
  AfterClick;
  Assert.AreEqual('', TakeLog, 'beim Speichern gesperrt');
end;

procedure TAtlasIssueFrameTextFieldsTests.AddItemNamesTheField;
var
  mDetails: TAtlasTrackerDetails;
begin
  Show(Sample);
  Assert.AreEqual(1, Integer(Length(FFrame.Content.FieldTasks)));
  Assert.AreEqual(TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueChecklistAdd),
    string(FFrame.Content.FieldTasks[0].Link.Caption));
  FFrame.Content.FieldTasks[0].Link.OnClick(FFrame.Content.FieldTasks[0].Link);
  Assert.AreEqual('', TakeLog, 'nicht im Klick');
  AfterClick;
  Assert.AreEqual('Neu in ' + cAcceptance + ';', TakeLog);
  mDetails := Sample;
  mDetails.TextFields := TArray<TAtlasTrackerTextField>.Create(
    TAtlasTrackerTextField.Create(cAcceptance, 'Nur Text'));
  Show(mDetails);
  Assert.AreEqual(0, Integer(Length(FFrame.Content.FieldTasks)), 'ohne Punkte wie bei der Beschreibung');
  Assert.AreEqual('', FFrame.Content.AcceptanceText, 'ohne Punkte kein Fortschritt');
end;

procedure TAtlasIssueFrameTextFieldsTests.LocksWithReason;
var
  mLocks: TAtlasIssueLocks;
  mLink: TLabel;
begin
  Show(Sample);
  mLink := FFrame.Content.FieldTasks[0].Link;
  mLocks := TAtlasIssueLocks.None;
  mLocks.Edit := 'Kein Recht';
  FFrame.SetLocks(mLocks);
  Assert.IsTrue(FFrame.Content.AcceptanceBox.TasksLocked);
  Assert.AreEqual('Kein Recht', FFrame.Content.AcceptanceBox.Hints.Task);
  Assert.AreEqual('Kein Recht', mLink.Hint);
  FFrame.Content.AcceptanceBox.OnLink('atlas-task:2');
  mLink.OnClick(mLink);
  AfterClick;
  Assert.AreEqual('', TakeLog, 'gesperrt');
  FFrame.SetLocks(TAtlasIssueLocks.None);
  Assert.IsFalse(FFrame.Content.AcceptanceBox.TasksLocked, 'wieder frei');
  FFrame.SetFlag(TAtlasIssueFlag.ChecklistReadOnly, True);
  Assert.IsTrue(FFrame.Content.AcceptanceBox.TasksLocked, 'vom Tracker abgelehnt');
  Assert.IsFalse(FFrame.Content.FieldTasks[0].Link.Visible);
end;

procedure TAtlasIssueFrameTextFieldsTests.WithoutChecklists;
begin
  FFrame.SetFlag(TAtlasIssueFlag.Checklists, False);
  Show(Sample);
  Assert.IsNull(FFrame.Content.AcceptanceBox);
  Assert.AreEqual('', FFrame.Content.AcceptanceText);
  Assert.AreEqual('ATL-7', string(FFrame.Content.KeyLabel.Caption));
  Assert.AreEqual(0, Integer(Length(FFrame.Content.FieldTasks)));
  Assert.AreEqual(4, Integer(FFrame.Content.Docs.Count), 'die Felder bleiben');
end;

procedure TAtlasIssueFrameTextFieldsTests.ReplacedFieldIsShown;
begin
  Show(Sample);
  FFrame.ReplaceText(cAcceptance, '- [x] eins' + #10 + '- [x] zwei' + #10 + '- [ ] drei');
  Assert.AreEqual('2/3', FFrame.Content.AcceptanceText);
  Assert.AreEqual('1/2', FFrame.Content.ProgressText, 'die Beschreibung bleibt');
  Assert.AreEqual('- [ ] Programm starten', FFrame.GetState.Details.TextFields[0].Text);
end;

procedure TAtlasIssueFrameTextFieldsTests.IssueLinksLeadToTheTracker;
var
  mRules: IAtlasIssueViewRules;
  mDetails: TAtlasTrackerDetails;
  mBox: TAtlasIssueDocBox;
begin
  mDetails := Sample;
  mDetails.Description := 'Siehe [312](issue:312)';
  mDetails.TextFields := nil;
  FHost.HandleNeeded;
  Show(mDetails);
  mBox := FFrame.Content.Docs[0];
  mBox.HandleNeeded;
  Assert.AreEqual(0, Integer(Length(mBox.View.Layout.Links)), 'ohne Tracker');
  mRules := TAtlasIssueViewRules.Create(nil,
    function(const AKey: string): string
    begin
      Result := 'https://tracker.example.com/' + AKey;
    end);
  FFrame.SetRules(mRules);
  Show(mDetails);
  mBox := FFrame.Content.Docs[0];
  mBox.HandleNeeded;
  Assert.AreEqual(1, Integer(Length(mBox.View.Layout.Links)));
  Assert.AreEqual('https://tracker.example.com/312', mBox.View.Layout.Links[0].Url);
end;

procedure TAtlasIssueFrameTextFieldsTests.RevealScrollsToAcceptance;
var
  mDetails: TAtlasTrackerDetails;
  mIndex: Integer;
begin
  FHost.Height := 300;
  FFrame.Align := alClient;
  // Gezeigt: Ohne Fenster legt die VCL nichts ab, und es gibt nichts zu blättern.
  FHost.Show;
  FFrame.ViewParts.Checklist.RevealAcceptance;
  mDetails := Sample;
  for mIndex := 1 to 40 do
  begin
    mDetails.Description := mDetails.Description + #10#10 + 'Absatz ' + IntToStr(mIndex);
  end;
  Show(mDetails);
  Assert.IsTrue(FFrame.Parts.Scroll.VertScrollBar.Position > 300, 'am Akzeptanzfeld');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueFrameTextFieldsTests);

end.
