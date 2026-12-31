unit Atlas.IDE.Tracker.Issues.Internals.NewIssueHints.Tests;

// Tests für die Hinweise zu einem Fehlerbericht im Dialog „Issue anlegen“ (#2646), Seite des Trackers: nur bei
// Fehlern, Version (Atlas oder Projekt), Knöpfe für Beschreibung und Formular, leere Pflichtfelder. Die Prüfungen am
// Text selbst (Sprachen, Codeblöcke) prüft Atlas.Text.IssueDraft.BugCheck.Tests.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasNewIssueHintsTests = class
  public
    [Test]
    procedure OnlyForBugs;
    [Test]
    procedure EmptyTextNamesEverythingMissing;
    [Test]
    procedure EmptySectionNamesHeading;
    [Test]
    procedure CompleteReportShowsNumberedSteps;
    [Test]
    procedure VersionOfProjectOrAtlas;
    [Test]
    procedure ButtonsCompleteTheReport;
    [Test]
    procedure PrivatePathIsAnonymized;
    /// <summary>Verweise ins Repository des Trackers bleiben, auch wenn der Benutzer wie sein Eigentümer heißt.
    /// </summary>
    [Test]
    procedure RepositoryLinksStay;
    [Test]
    procedure EmptyRequiredFieldsOfForm;
    [Test]
    procedure FormGetsVersionInItsField;
    [Test]
    procedure FormWithoutVersionFieldGetsLineInText;
    /// <summary>Ein Feld, das GitHub als Codeblock zeigt, bekommt keine Version: Dort zählt sie nicht.</summary>
    [Test]
    procedure VersionNeverGoesIntoCodeField;
    [Test]
    procedure FormAnswersAreAnonymized;
    [Test]
    procedure FixableOnlyWithButton;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.IssueForms,
  Atlas.IDE.Tracker.Issues.Contract.NewIssueHints,
  Atlas.IDE.Tracker.Issues.Internals.NewIssueHints;

const
  cComplete = 'Kunden Version 1.4.0'#10#10'## Schritte'#10'1. Start'#10'2. Speichern'#10#10'## Erwartet'#10'Datei da' +
    #10#10'## Tatsächlich'#10'Absturz';

function Rules: IAtlasNewIssueHintRules;
begin
  Result := TAtlasNewIssueHintRules.Create;
end;

/// <summary>Fehler mit der Beschreibung AText im Repository firma/kunden; Projekt Kunden 1.4.0.0, Atlas 2.6.0.
/// </summary>
function BugText(const AText: string): TAtlasNewIssueHintInput;
begin
  Result := Default(TAtlasNewIssueHintInput);
  Result.Target := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, 'https://github.com', 'firma/kunden', '');
  Result.IssueType := 'Bug';
  Result.Text := AText;
  Result.Form := TAtlasIssueForm.Empty;
  Result.Facts.AtlasVersion := '2.6.0';
  Result.Facts.ProjectName := 'Kunden';
  Result.Facts.ProjectVersion := '1.4.0.0';
  Result.Facts.Roots := ['C:\Arbeit\Kunden'];
  Result.Facts.Identity := ['anna'];
end;

function Field(AKind: TAtlasIssueFormKind; const AId, ACaption: string; ARequired: Boolean): TAtlasIssueFormField;
begin
  Result := TAtlasIssueFormField.Create(AKind);
  Result.Id := AId;
  Result.Caption := ACaption;
  Result.Required := ARequired;
end;

/// <summary>Fehler mit dem Formular aus AFields; ATexts sind die Eingaben dazu.</summary>
function BugForm(const AFields: TArray<TAtlasIssueFormField>; const ATexts: TArray<string>): TAtlasNewIssueHintInput;
var
  mIndex: Integer;
begin
  Result := BugText('');
  Result.IssueType := '';
  Result.UsesForm := True;
  Result.Form.Name := 'Problem';
  Result.Form.Labels := ['bug'];
  Result.Form.Fields := AFields;
  SetLength(Result.Answers, Length(AFields));
  for mIndex := 0 to High(ATexts) do
  begin
    Result.Answers[mIndex].Text := ATexts[mIndex];
  end;
end;

/// <summary>Hinweise als „Art“ bzw. „Art=Detail“, durch Komma getrennt.</summary>
function Shown(const AInput: TAtlasNewIssueHintInput): string;
const
  cNames: array[TAtlasNewIssueHintKind] of string = ('FieldEmpty', 'VersionMissing', 'StepsMissing',
    'StepsUnnumbered', 'ExpectedMissing', 'ActualMissing', 'PrivateData', 'StepsNumbered');
var
  mHint: TAtlasNewIssueHint;
  mParts: TArray<string>;
begin
  mParts := nil;
  for mHint in Rules().Hints(AInput) do
  begin
    if mHint.Detail = '' then
    begin
      mParts := mParts + [cNames[mHint.Kind]];
    end
    else
    begin
      mParts := mParts + [cNames[mHint.Kind] + '=' + mHint.Detail];
    end;
  end;
  Result := string.Join(', ', mParts);
end;

{ TAtlasNewIssueHintsTests }

procedure TAtlasNewIssueHintsTests.OnlyForBugs;
var
  mInput: TAtlasNewIssueHintInput;
begin
  mInput := BugText('Absturz');
  mInput.IssueType := 'Feature';
  Assert.AreEqual('', Shown(mInput), 'kein Fehler');
  mInput.IssueType := '';
  Assert.AreEqual('', Shown(mInput), 'ohne Typ');
  mInput.IssueType := 'fehler';
  Assert.AreNotEqual('', Shown(mInput), 'deutscher Typ');
  mInput.IssueType := '';
  mInput.Form.Labels := ['Bug'];
  Assert.AreNotEqual('', Shown(mInput), 'Label der Vorlage');
  mInput.Form.Labels := nil;
  mInput.Form.IssueType := 'Bug';
  Assert.AreNotEqual('', Shown(mInput), 'Typ der Vorlage');
  mInput.Form.Unsupported := True;
  Assert.AreEqual('', Shown(mInput), 'Vorlage nur im Browser: Atlas kennt ihre Felder nicht');
end;

procedure TAtlasNewIssueHintsTests.EmptyTextNamesEverythingMissing;
begin
  Assert.AreEqual('VersionMissing=Kunden Version 1.4.0.0, StepsMissing, ExpectedMissing, ActualMissing',
    Shown(BugText('')));
end;

procedure TAtlasNewIssueHintsTests.EmptySectionNamesHeading;
var
  mText: string;
  mHints: TArray<TAtlasNewIssueHint>;
begin
  // Vorlage des Entwurfs (#2643): Die Abschnitte stehen da, sind aber noch leer.
  mText := 'Kunden Version 1.4.0'#10#10'## Schritte'#10'1. …'#10#10'**Erwartet:**'#10#10'Actual:';
  Assert.AreEqual('StepsMissing=Schritte, ExpectedMissing=Erwartet, ActualMissing=Actual', Shown(BugText(mText)));
  mHints := Rules().Hints(BugText(mText));
  Assert.IsTrue(mHints[0].IsEmptySection and mHints[0].Fixable);
  Assert.AreEqual(3, mHints[0].Line);
  Assert.AreEqual(6, mHints[1].Line);
  Assert.AreEqual(8, mHints[2].Line);
  Assert.AreEqual(mText, Rules().Fixed(BugText(mText), TAtlasNewIssueHintKind.StepsMissing).Text, 'nichts doppelt');
end;

procedure TAtlasNewIssueHintsTests.CompleteReportShowsNumberedSteps;
begin
  Assert.AreEqual('StepsNumbered', Shown(BugText(cComplete)));
  Assert.AreEqual('StepsUnnumbered', Shown(BugText(cComplete.Replace('1. ', '').Replace('2. ', ''))));
end;

procedure TAtlasNewIssueHintsTests.VersionOfProjectOrAtlas;
var
  mInput: TAtlasNewIssueHintInput;
  mText: string;
begin
  mText := cComplete.Replace('Kunden Version 1.4.0', 'Absturz');
  mInput := BugText(mText);
  Assert.AreEqual('VersionMissing=Kunden Version 1.4.0.0, StepsNumbered', Shown(mInput));
  mInput.Facts.ProjectVersion := '';
  Assert.AreEqual('VersionMissing, StepsNumbered', Shown(mInput), 'Projekt ohne Versionsinformationen');
  mInput.Mappings := [TAtlasIssueFormMapping.Create('version', '{version}')];
  Assert.AreEqual('VersionMissing, StepsNumbered', Shown(mInput), 'Zuordnung ohne Vorlage zählt nicht');
  mInput := BugText(mText);
  mInput.Target := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, 'https://github.com',
    'xknockout/atlas-ide-expert', '');
  Assert.AreEqual('VersionMissing=Atlas 2.6.0, StepsNumbered', Shown(mInput), 'Repository von Atlas');
  mInput := BugForm([Field(TAtlasIssueFormKind.Input, 'Umgebung', 'Umgebung', False),
    Field(TAtlasIssueFormKind.Textarea, 'text', 'Was passiert?', False)], ['', '']);
  mInput.Mappings := [TAtlasIssueFormMapping.Create('version', '{version}')];
  Assert.AreEqual('VersionMissing=Kunden Version 1.4.0.0', Shown(mInput), 'Vorlage ohne das zugeordnete Feld');
  mInput.Mappings := [TAtlasIssueFormMapping.Create('umgebung', 'Atlas {version}')];
  Assert.AreEqual('VersionMissing=Atlas 2.6.0', Shown(mInput), 'Feld der Vorlage nutzt {version}');
end;

procedure TAtlasNewIssueHintsTests.ButtonsCompleteTheReport;
var
  mInput: TAtlasNewIssueHintInput;
begin
  mInput := BugText('Absturz beim Speichern');
  mInput := Rules().Fixed(mInput, TAtlasNewIssueHintKind.VersionMissing);
  Assert.AreEqual('Absturz beim Speichern'#10#10'Kunden Version 1.4.0.0', mInput.Text.Replace(#13#10, #10).TrimRight);
  mInput := Rules().Fixed(mInput, TAtlasNewIssueHintKind.StepsMissing);
  mInput := Rules().Fixed(mInput, TAtlasNewIssueHintKind.ExpectedMissing);
  mInput := Rules().Fixed(mInput, TAtlasNewIssueHintKind.ActualMissing);
  Assert.IsTrue(mInput.Text.Contains('Schritte'), mInput.Text);
  Assert.IsTrue(mInput.Text.Contains('Erwartet'), mInput.Text);
  Assert.IsTrue(mInput.Text.Contains('Tatsächlich'), mInput.Text);
  Assert.AreEqual(mInput.Text, Rules().Fixed(mInput, TAtlasNewIssueHintKind.StepsNumbered).Text);
  mInput := Rules().Fixed(BugText(cComplete.Replace('1. ', '').Replace('2. ', '')),
    TAtlasNewIssueHintKind.StepsUnnumbered);
  Assert.AreEqual('StepsNumbered', Shown(mInput));
end;

procedure TAtlasNewIssueHintsTests.PrivatePathIsAnonymized;
var
  mInput: TAtlasNewIssueHintInput;
begin
  mInput := BugText(cComplete + #10'Datei C:\Users\anna\Kunden.ini fehlt');
  Assert.AreEqual('PrivateData=Datei C:\Users\anna\Kunden.ini fehlt, StepsNumbered', Shown(mInput));
  mInput := Rules().Fixed(mInput, TAtlasNewIssueHintKind.PrivateData);
  Assert.IsFalse(mInput.Text.Contains('anna'), mInput.Text);
  Assert.AreEqual('StepsNumbered', Shown(mInput));
end;

procedure TAtlasNewIssueHintsTests.RepositoryLinksStay;
const
  cLink = '[Main.pas:12](https://github.com/firma/kunden/blob/1a2b/Main.pas#L12)';
var
  mInput: TAtlasNewIssueHintInput;
begin
  mInput := BugText(cComplete + #10 + cLink);
  mInput.Facts.Identity := ['Firma'];
  Assert.AreEqual('StepsNumbered', Shown(mInput));
  mInput.Text := mInput.Text + ' von firma';
  mInput := Rules().Fixed(mInput, TAtlasNewIssueHintKind.PrivateData);
  Assert.AreEqual(cComplete + #10 + cLink + ' von <benutzer>', mInput.Text);
  mInput.Target := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cYouTrack, 'https://github.com', 'firma/kunden', '');
  Assert.AreEqual('PrivateData=' + cLink + ' von <benutzer>, StepsNumbered', Shown(mInput), 'anderer Tracker');
end;

procedure TAtlasNewIssueHintsTests.EmptyRequiredFieldsOfForm;
var
  mInput: TAtlasNewIssueHintInput;
begin
  mInput := BugForm([Field(TAtlasIssueFormKind.Input, 'version', 'Version', True),
    Field(TAtlasIssueFormKind.Textarea, 'steps', 'Schritte', True),
    Field(TAtlasIssueFormKind.Textarea, 'log', 'Protokoll', False)], ['Atlas 2.6.0', '', '']);
  Assert.AreEqual('FieldEmpty=Schritte', Shown(mInput), 'Abschnitte gibt das Formular vor');
  mInput.Answers[0].Text := '';
  Assert.AreEqual('FieldEmpty=Version, FieldEmpty=Schritte, VersionMissing=Kunden Version 1.4.0.0', Shown(mInput));
end;

procedure TAtlasNewIssueHintsTests.FormGetsVersionInItsField;
var
  mInput: TAtlasNewIssueHintInput;
begin
  mInput := BugForm([Field(TAtlasIssueFormKind.Textarea, 'text', 'Was passiert?', True),
    Field(TAtlasIssueFormKind.Input, 'umgebung', 'Betroffene Version', False)], ['Absturz', '']);
  mInput := Rules().Fixed(mInput, TAtlasNewIssueHintKind.VersionMissing);
  Assert.AreEqual('Absturz', mInput.Answers[0].Text);
  Assert.AreEqual('Kunden Version 1.4.0.0', mInput.Answers[1].Text);
  Assert.AreEqual('', Shown(mInput));
end;

procedure TAtlasNewIssueHintsTests.FormWithoutVersionFieldGetsLineInText;
var
  mInput: TAtlasNewIssueHintInput;
begin
  mInput := BugForm([Field(TAtlasIssueFormKind.Input, 'kurz', 'Kurz', False),
    Field(TAtlasIssueFormKind.Textarea, 'text', 'Was passiert?', True)], ['x', 'Absturz']);
  mInput := Rules().Fixed(mInput, TAtlasNewIssueHintKind.VersionMissing);
  Assert.AreEqual('x', mInput.Answers[0].Text);
  Assert.IsTrue(mInput.Answers[1].Text.Contains('Kunden Version 1.4.0.0'), mInput.Answers[1].Text);
  Assert.AreEqual('', Shown(mInput));
  // Ohne mehrzeiliges Feld gibt es keinen Platz, also auch keinen Knopf.
  mInput := BugForm([Field(TAtlasIssueFormKind.Input, 'kurz', 'Kurz', False)], ['x']);
  Assert.AreEqual('VersionMissing', Shown(mInput));
  Assert.AreEqual('x', Rules().Fixed(mInput, TAtlasNewIssueHintKind.VersionMissing).Answers[0].Text);
end;

procedure TAtlasNewIssueHintsTests.VersionNeverGoesIntoCodeField;
var
  mInput: TAtlasNewIssueHintInput;
  mLog: TAtlasIssueFormField;
begin
  mLog := Field(TAtlasIssueFormKind.Textarea, 'version-log', 'Version und Protokoll', False);
  mLog.Render := 'shell';
  mInput := BugForm([mLog], ['']);
  Assert.AreEqual('VersionMissing', Shown(mInput), 'kein Platz, kein Knopf');
  mInput := BugForm([mLog, Field(TAtlasIssueFormKind.Textarea, 'text', 'Was passiert?', True)], ['', 'Absturz']);
  mInput := Rules().Fixed(mInput, TAtlasNewIssueHintKind.VersionMissing);
  Assert.AreEqual('', mInput.Answers[0].Text);
  Assert.IsTrue(mInput.Answers[1].Text.Contains('Kunden Version 1.4.0.0'), mInput.Answers[1].Text);
end;

procedure TAtlasNewIssueHintsTests.FormAnswersAreAnonymized;
var
  mInput: TAtlasNewIssueHintInput;
begin
  mInput := BugForm([Field(TAtlasIssueFormKind.Textarea, 'text', 'Was passiert?', True),
    Field(TAtlasIssueFormKind.Textarea, 'stapel', 'Stapel', False)], ['Version 1.4 stürzt ab',
    'in C:\Users\anna\Kunden\Main.pas']);
  Assert.AreEqual('PrivateData=in C:\Users\anna\Kunden\Main.pas', Shown(mInput));
  mInput := Rules().Fixed(mInput, TAtlasNewIssueHintKind.PrivateData);
  Assert.AreEqual('Version 1.4 stürzt ab', mInput.Answers[0].Text);
  Assert.IsFalse(mInput.Answers[1].Text.Contains('anna'), mInput.Answers[1].Text);
end;

procedure TAtlasNewIssueHintsTests.FixableOnlyWithButton;
begin
  Assert.IsTrue(TAtlasNewIssueHint.Create(TAtlasNewIssueHintKind.StepsMissing, '').Fixable);
  Assert.IsTrue(TAtlasNewIssueHint.Create(TAtlasNewIssueHintKind.VersionMissing, 'Atlas 2.6.0').Fixable);
  Assert.IsFalse(TAtlasNewIssueHint.Create(TAtlasNewIssueHintKind.VersionMissing, '').Fixable);
  Assert.IsFalse(TAtlasNewIssueHint.Create(TAtlasNewIssueHintKind.StepsNumbered, '').Fixable);
  Assert.IsTrue(TAtlasNewIssueHint.Create(TAtlasNewIssueHintKind.FieldEmpty, 'A').SameAs(
    TAtlasNewIssueHint.Create(TAtlasNewIssueHintKind.FieldEmpty, 'A')));
  Assert.IsFalse(TAtlasNewIssueHint.Create(TAtlasNewIssueHintKind.FieldEmpty, 'A').SameAs(
    TAtlasNewIssueHint.Create(TAtlasNewIssueHintKind.FieldEmpty, 'B')));
  Assert.IsFalse(TAtlasNewIssueHint.Create(TAtlasNewIssueHintKind.StepsMissing, '').IsEmptySection);
  Assert.IsTrue(TAtlasNewIssueHint.EmptySection(TAtlasNewIssueHintKind.StepsMissing, 'Schritte', 3).SameAs(
    TAtlasNewIssueHint.EmptySection(TAtlasNewIssueHintKind.StepsMissing, 'Schritte', 4)), 'Zeile gewandert');
  Assert.IsFalse(TAtlasNewIssueHint.EmptySection(TAtlasNewIssueHintKind.StepsMissing, '', 3).SameAs(
    TAtlasNewIssueHint.Create(TAtlasNewIssueHintKind.StepsMissing, '')), 'leer ist nicht fehlend');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNewIssueHintsTests);

end.
