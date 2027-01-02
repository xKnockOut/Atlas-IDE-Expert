unit Atlas.IDE.Tracker.Issues.Hosting.QueryDialog.Tests;

// Tests des Dialogs „Abfrage bearbeiten“ (#1263) ohne Netz: Felder, Vorlagen
// je Verbindung und Sprache, „Testen“ über einen Haken mit fester Antwort,
// Meldungen zu jeder Ursache mit gesendeter Abfrage und Tipp, gesperrtes OK
// bei doppeltem Namen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerQueryDialogTests = class
  public
    [Test]
    procedure FieldsAndQuery;
    /// <summary>Abnahme: Vorlagen je Sprache; Wahl einer Vorlage setzt die Abfrage.</summary>
    [Test]
    procedure TemplatesFollowConnection;
    /// <summary>Abnahme: „Testen“ zeigt Ergebnis, Tipp und die gesendete Abfrage; ein später Rückruf nach dem
    /// Schließen verfällt.</summary>
    [Test]
    procedure TestShowsResult;
    [Test]
    procedure ResultTextPerOutcome;
    /// <summary>Ein erschöpftes Abfragelimit ist kein Fehler des Tokens, auch bei HTTP 403.</summary>
    [Test]
    procedure RateLimitIsNoBadToken;
    /// <summary>Beim Tippen fragt das Feld Abfrage den Tracker der gewählten Verbindung (#2438).</summary>
    [Test]
    procedure TypingAsksTheChosenConnection;
    /// <summary>Ein übernommener Vorschlag steht in der Abfrage und gibt OK frei.</summary>
    [Test]
    procedure AcceptedSuggestionReachesTheQuery;
    /// <summary>Andere Verbindung, anderes Projekt: Was der vorige Tracker nicht verstand, gilt nicht mehr.</summary>
    [Test]
    procedure OtherTrackerForgetsTheErrors;
    /// <summary>Ohne Hilfe ist das Feld ein gewöhnliches Eingabefeld.</summary>
    [Test]
    procedure WithoutAssistNothingIsAsked;
  end;

implementation

uses
  System.SysUtils,
  Vcl.StdCtrls,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit,
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.TestSupport,
  Atlas.IDE.Tracker.Issues.Hosting.QueryDialog.Texts,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.IDE.Tracker.Issues.Hosting.QueryDialog,
  Atlas.IDE.Tracker.Issues.Hosting.QueryDialog.Choices,
  Atlas.IDE.Tracker.Issues.Providers.SettingsPlan,
  Atlas.IDE.Tracker.Issues.Providers.SettingsTexts,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.Connections,
  Atlas.IDE.Tracker.Issues.Contract.Templates,
  Atlas.IDE.Tracker.Issues.Contract.QueryTest;

function Connections: TArray<TAtlasTrackerConnection>;
var
  mGerman: TAtlasTrackerConnection;
begin
  mGerman := TAtlasTrackerConnection.Create('Firma', 'youtrack', 'https://yt.local');
  mGerman.Language := 'de';
  Result := TArray<TAtlasTrackerConnection>.Create(mGerman,
    TAtlasTrackerConnection.Create('GitHub', 'github', 'https://github.com'));
end;

/// <summary>Dienste des Dialogs mit dem Haken AOnTest („Testen“) und der Hilfe AAssist.</summary>
function Services(const AOnTest: TAtlasQueryTestEvent; const AAssist: IAtlasQueryAssist): TAtlasQueryDialogServices;
begin
  Result := Default(TAtlasQueryDialogServices);
  Result.OnTest := AOnTest;
  Result.Assist := AAssist;
  Result.Texts := TAtlasTrackerSettingsTexts.Create;
  Result.Plan := TAtlasTrackerSettingsPlan.Create;
end;

{ TAtlasTrackerQueryDialogTests }

procedure TAtlasTrackerQueryDialogTests.FieldsAndQuery;
var
  mDialog: TAtlasTrackerQueryDialog;
  mQuery: TAtlasTrackerQuery;
begin
  mDialog := TAtlasTrackerQueryDialog.CreateDialog(nil, TAtlasTrackerQuery.Create('Sprint', 's', 'Firma', 'ATL'),
    Connections, TArray<string>.Create('Standard'), Services(nil, nil));
  try
    // Wie in der IDE mit Fenster: Die Klapplisten füllen sich erst dann.
    mDialog.HandleNeeded;
    Assert.AreEqual('Sprint', mDialog.View.Name.Text);
    Assert.AreEqual(1, mDialog.View.Connection.Choice);
    Assert.AreEqual('ATL', mDialog.View.Project.Text);
    Assert.IsTrue(mDialog.View.Ok.Enabled);
    Assert.IsFalse(mDialog.View.Test.Enabled, 'ohne Haken kein Testen');
    mDialog.View.Query.Text := '  zwei' + #10 + 'Zeilen ';
    mQuery := mDialog.Query;
    Assert.AreEqual('zwei Zeilen', mQuery.Query, 'einzeilig');
    Assert.AreEqual('Firma', mQuery.Connection);
    // Doppelter Name: OK gesperrt, mit Hinweis.
    mDialog.View.Name.Text := 'standard';
    Assert.IsFalse(mDialog.View.Ok.Enabled);
    Assert.AreEqual(TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.NameTaken),
      mDialog.View.Result.Text);
    mDialog.View.Name.Text := 'Neu';
    mDialog.View.Query.Text := '';
    Assert.IsFalse(mDialog.View.Ok.Enabled, 'ohne Abfrage');
    // „(alle)“ = ohne Verbindung.
    mDialog.SelectConnection(0);
    Assert.AreEqual('', mDialog.Query.Connection);
  finally
    mDialog.Free;
  end;
  // Verbindung, die es nicht mehr gibt, bleibt erhalten.
  mDialog := TAtlasTrackerQueryDialog.CreateDialog(nil, TAtlasTrackerQuery.Create('A', 'a', 'Alt', ''), Connections,
    nil, Services(nil, nil));
  try
    Assert.AreEqual(3, mDialog.View.Connection.Choice);
    Assert.AreEqual('Alt', mDialog.Query.Connection);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerQueryDialogTests.TemplatesFollowConnection;
var
  mDialog: TAtlasTrackerQueryDialog;
  mTemplate: TAtlasTrackerTemplate;
begin
  mDialog := TAtlasTrackerQueryDialog.CreateDialog(nil, TAtlasTrackerQuery.Create('A', 'a', 'Firma', ''),
    Connections, nil, Services(nil, nil));
  try
    mDialog.HandleNeeded;
    // YouTrack mit erkannter deutscher Oberfläche: nur die deutschen Vorlagen.
    Assert.AreEqual(6, Integer(Length(mDialog.Templates)));
    for mTemplate in mDialog.Templates do
    begin
      Assert.AreEqual('de', mTemplate.Language);
    end;
    Assert.AreEqual('YouTrack · ' + TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesQueryDefault) + ' (' +
      TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.LanguageGerman) + ')',
      TAtlasQueryDialogChoices.TemplateCaption(mDialog.Templates[0]));
    mDialog.ApplyTemplate(0);
    Assert.AreEqual('assignee: meine #Ungelöst', mDialog.View.Query.Text);
    Assert.AreEqual(0, mDialog.View.Template.Choice, 'wieder „(Vorlage einsetzen …)“');
    // GitHub: englische Begriffe, ohne Sprint und ohne Sprachangabe.
    mDialog.SelectConnection(2);
    Assert.AreEqual(4, Integer(Length(mDialog.Templates)));
    Assert.AreEqual('GitHub · ' + TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.TemplateCreatedByMe),
      TAtlasQueryDialogChoices.TemplateCaption(mDialog.Templates[1]));
    mDialog.ApplyTemplate(1);
    Assert.AreEqual('author:@me state:open', mDialog.View.Query.Text);
    // „(alle)“: Vorlagen beider Anbieter.
    mDialog.SelectConnection(0);
    Assert.AreEqual(10, Integer(Length(mDialog.Templates)));
  finally
    mDialog.Free;
  end;
  // Ohne Verbindungen: alle Vorlagen, YouTrack in beiden Sprachen.
  Assert.AreEqual(16, Integer(Length(TAtlasQueryDialogChoices.TemplatesFor(Services(nil, nil).Texts, nil, 0))));
end;

procedure TAtlasTrackerQueryDialogTests.TestShowsResult;
var
  mDialog: TAtlasTrackerQueryDialog;
  mSeen: TAtlasTrackerTarget;
  mSeenConnection: string;
  mLate: TAtlasQueryTestDone;
  mTest: TAtlasQueryTestEvent;
  mResult: TAtlasTrackerQueryTestResult;
begin
  mLate := nil;
  mTest :=
    procedure(const AConnection: TAtlasTrackerConnection; const ATarget: TAtlasTrackerTarget;
      const ADone: TAtlasQueryTestDone)
    var
      mAnswer: TAtlasTrackerQueryTestResult;
    begin
      mSeen := ATarget;
      mSeenConnection := AConnection.Name;
      mLate := ADone;
      mAnswer := TAtlasTrackerQueryTestResult.Create(TAtlasTrackerQueryOutcome.Empty,
        'project: ATL assignee: me #Unresolved');
      mAnswer.ElapsedMs := 120;
      mAnswer.SuggestedQuery := 'assignee: meine #Ungelöst';
      ADone(mAnswer);
    end;
  mDialog := TAtlasTrackerQueryDialog.CreateDialog(nil, TAtlasTrackerQuery.Create('A', 'assignee: me #Unresolved',
    'Firma', 'ATL'), Connections, nil, Services(mTest, nil));
  try
    mDialog.HandleNeeded;
    Assert.IsTrue(mDialog.View.Test.Enabled);
    mDialog.View.Test.Click;
    Assert.AreEqual('Firma', mSeenConnection);
    Assert.AreEqual('ATL', mSeen.Project);
    Assert.AreEqual('assignee: me #Unresolved', mSeen.Query);
    Assert.AreEqual('de', mSeen.Language, 'Sprache der Verbindung');
    Assert.IsTrue(string(mDialog.View.Result.Text)
      .Contains(TAtlasQueryDialogStrings.Fmt(TAtlasQueryDialogTextId.Empty, [120])),
      mDialog.View.Result.Text);
    Assert.IsTrue(string(mDialog.View.Result.Text).Contains('assignee: meine #Ungelöst'), 'Tipp');
    Assert.IsTrue(string(mDialog.View.Result.Text).Contains(TAtlasQueryDialogStrings.Fmt(TAtlasQueryDialogTextId.Sent,
      ['Firma', 'project: ATL assignee: me #Unresolved'])), 'gesendete Abfrage');
    Assert.IsTrue(mDialog.View.Test.Enabled, 'nach dem Ergebnis wieder frei');
  finally
    mDialog.Free;
  end;
  // Rückruf nach dem Schließen: kein Zugriff auf den freigegebenen Dialog.
  mResult := TAtlasTrackerQueryTestResult.Create(TAtlasTrackerQueryOutcome.Unreachable, '');
  mLate(mResult);
  mLate := nil;
  mSeenConnection := '';
  mSeen := Default(TAtlasTrackerTarget);
end;

procedure TAtlasTrackerQueryDialogTests.RateLimitIsNoBadToken;
var
  mResult: TAtlasTrackerQueryTestResult;
begin
  mResult := TAtlasTrackerQueryTestResult.Create(TAtlasTrackerQueryOutcome.RateLimited, '');
  mResult.HttpStatus := 403;
  Assert.StartsWith(TAtlasQueryDialogStrings.Fmt(TAtlasQueryDialogTextId.RateLimited, [403]),
    TAtlasQueryDialogChoices.ResultText(mResult, 'Firma'));
end;

procedure TAtlasTrackerQueryDialogTests.ResultTextPerOutcome;
var
  mResult: TAtlasTrackerQueryTestResult;
  mText: string;
begin
  mResult := TAtlasTrackerQueryTestResult.Create(TAtlasTrackerQueryOutcome.Found, 'q');
  mResult.Count := 3;
  mResult.ElapsedMs := 80;
  mResult.Keys := TArray<string>.Create('ATL-1', 'ATL-2', 'ATL-3');
  mText := TAtlasQueryDialogChoices.ResultText(mResult, 'Firma');
  Assert.IsTrue(mText.StartsWith(TAtlasQueryDialogStrings.Fmt(TAtlasQueryDialogTextId.Found,
    [3, 80, 'ATL-1, ATL-2, ATL-3'])), mText);
  Assert.IsTrue(mText.EndsWith(TAtlasQueryDialogStrings.Fmt(TAtlasQueryDialogTextId.Sent, ['Firma', 'q'])), mText);
  mResult.More := True;
  Assert.IsTrue(TAtlasQueryDialogChoices.ResultText(mResult, 'Firma').StartsWith(TAtlasQueryDialogStrings.Fmt(
    TAtlasQueryDialogTextId.FoundMore, [3, 80, 'ATL-1, ATL-2, ATL-3'])));
  mResult := TAtlasTrackerQueryTestResult.Create(TAtlasTrackerQueryOutcome.QueryRejected, 'q');
  mResult.HttpStatus := 400;
  mResult.TrackerMessage := 'Unbekannter Wert';
  Assert.IsTrue(TAtlasQueryDialogChoices.ResultText(mResult, 'Firma').StartsWith(TAtlasQueryDialogStrings.Fmt(
    TAtlasQueryDialogTextId.QueryRejected, [400, 'Unbekannter Wert'])));
  mResult := TAtlasTrackerQueryTestResult.Create(TAtlasTrackerQueryOutcome.ProjectUnknown, 'q');
  Assert.IsTrue(TAtlasQueryDialogChoices.ResultText(mResult, 'Firma').StartsWith(TAtlasQueryDialogStrings.Text(
    TAtlasQueryDialogTextId.ProjectUnknown)));
  mResult := TAtlasTrackerQueryTestResult.Create(TAtlasTrackerQueryOutcome.NoToken, 'q');
  Assert.IsTrue(TAtlasQueryDialogChoices.ResultText(mResult, 'Firma').StartsWith(TAtlasQueryDialogStrings.Text(
    TAtlasQueryDialogTextId.NoToken)));
  mResult := TAtlasTrackerQueryTestResult.Create(TAtlasTrackerQueryOutcome.Unreadable, 'q');
  mResult.HttpStatus := 200;
  Assert.IsTrue(TAtlasQueryDialogChoices.ResultText(mResult, 'Firma').StartsWith(TAtlasQueryDialogStrings.Fmt(
    TAtlasQueryDialogTextId.Unreadable, [200])));
  // Ohne gesendete Abfrage keine Zeile „Gesendet an“.
  mResult := TAtlasTrackerQueryTestResult.Create(TAtlasTrackerQueryOutcome.Unreachable, '');
  Assert.AreEqual(TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.Unreachable),
    TAtlasQueryDialogChoices.ResultText(mResult, 'Firma'));
  mResult := Default(TAtlasTrackerQueryTestResult);
  mText := '';
end;

procedure TAtlasTrackerQueryDialogTests.TypingAsksTheChosenConnection;
var
  mDialog: TAtlasTrackerQueryDialog;
  mFake: TFakeQueryAssist;
  mAssist: IAtlasQueryAssist;
  mEdit: TAtlasQueryEdit;
begin
  mFake := TFakeQueryAssist.Create;
  mAssist := mFake;
  mDialog := TAtlasTrackerQueryDialog.CreateDialog(nil, TAtlasTrackerQuery.Create('A', 'Status: Of', '', 'ATL'),
    Connections, nil, Services(nil, mAssist));
  try
    mDialog.HandleNeeded;
    mEdit := mDialog.View.Query as TAtlasQueryEdit;
    mEdit.RequestDelay := 0;
    Assert.AreEqual('', mFake.Questions, 'Öffnen fragt nicht');
    mEdit.Check;
    Assert.AreEqual(TAtlasTrackerTarget.cYouTrack, mFake.LastTarget.Provider, '„(alle)“: erste Verbindung');
    Assert.AreEqual('ATL', mFake.LastTarget.Project);
    Assert.AreEqual('de', mFake.LastTarget.Language, 'Sprache der Verbindung');
    mDialog.SelectConnection(2);
    mEdit.Check;
    Assert.AreEqual(TAtlasTrackerTarget.cGitHub, mFake.LastTarget.Provider);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerQueryDialogTests.AcceptedSuggestionReachesTheQuery;
var
  mDialog: TAtlasTrackerQueryDialog;
  mFake: TFakeQueryAssist;
  mAssist: IAtlasQueryAssist;
  mEdit: TAtlasQueryEdit;
  mList: TListBox;
begin
  mFake := TFakeQueryAssist.Create;
  mAssist := mFake;
  mFake.Options := ['Offen'];
  mDialog := TAtlasTrackerQueryDialog.CreateDialog(nil, TAtlasTrackerQuery.Create('A', 'Status: Of', 'Firma', ''),
    Connections, nil, Services(nil, mAssist));
  try
    mDialog.HandleNeeded;
    mEdit := mDialog.View.Query as TAtlasQueryEdit;
    mEdit.HandleNeeded;
    mEdit.RequestDelay := 0;
    mEdit.SelStart := Length(mEdit.Text);
    mEdit.Check;
    Assert.IsTrue(mEdit.ListShown);
    mList := mDialog.Controls[mDialog.ControlCount - 1] as TListBox;
    mList.OnClick(mList);
    Assert.AreEqual('Status: Offen', mDialog.Query.Query);
    Assert.IsTrue(mDialog.View.Ok.Enabled);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerQueryDialogTests.OtherTrackerForgetsTheErrors;
var
  mDialog: TAtlasTrackerQueryDialog;
  mFake: TFakeQueryAssist;
  mAssist: IAtlasQueryAssist;
  mEdit: TAtlasQueryEdit;
begin
  mFake := TFakeQueryAssist.Create;
  mAssist := mFake;
  mFake.Unknown := ['Offn'];
  mDialog := TAtlasTrackerQueryDialog.CreateDialog(nil, TAtlasTrackerQuery.Create('A', 'Status: Offn', 'Firma', ''),
    Connections, nil, Services(nil, mAssist));
  try
    mDialog.HandleNeeded;
    mEdit := mDialog.View.Query as TAtlasQueryEdit;
    mEdit.RequestDelay := 0;
    mEdit.Check;
    Assert.AreEqual(1, Integer(Length(mEdit.Errors)));
    mDialog.SelectConnection(2);
    Assert.AreEqual(0, Integer(Length(mEdit.Errors)), 'andere Verbindung');
    mEdit.Check;
    Assert.AreEqual(1, Integer(Length(mEdit.Errors)));
    mDialog.View.Project.Text := 'a/b';
    Assert.AreEqual(0, Integer(Length(mEdit.Errors)), 'anderes Projekt');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerQueryDialogTests.WithoutAssistNothingIsAsked;
var
  mDialog: TAtlasTrackerQueryDialog;
begin
  mDialog := TAtlasTrackerQueryDialog.CreateDialog(nil, TAtlasTrackerQuery.Create('A', 'Status: Of', 'Firma', ''),
    Connections, nil, Services(nil, nil));
  try
    Assert.IsNull((mDialog.View.Query as TAtlasQueryEdit).Assist);
  finally
    mDialog.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerQueryDialogTests);

end.
