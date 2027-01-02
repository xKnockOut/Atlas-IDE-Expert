unit Atlas.Text.IssueDraft.BugCheck.Tests;

// Tests der Prüfung eines Fehlerberichts vor dem Anlegen (#2646): Version, Schritte, Erwartet und Tatsächlich,
// private Pfade und Namen; deutsch und englisch, Codeblöcke ausgenommen; Knöpfe, die den Text ändern.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TBugCheckTests = class
  public
    /// <summary>Fehler-Issue nach Typ oder Label, Groß- und Kleinschreibung egal.</summary>
    [Test]
    procedure IsBugByTypeOrLabel;
    [Test]
    procedure CompleteGermanReportHasNoFindings;
    /// <summary>Englische Überschriften, fett gesetzte Überschrift und Bezeichner mit Doppelpunkt.</summary>
    [Test]
    procedure CompleteEnglishReportHasNoFindings;
    [Test]
    procedure MissingVersionIsReported;
    /// <summary>„Delphi 12“, „RAD Studio 13“, „Version 5“ und „v2.6“ gelten als Version.</summary>
    [Test]
    procedure VersionWordsCount;
    /// <summary>Eine Version nur im Codeblock (etwa im Pfad des Stapels) zählt nicht.</summary>
    [Test]
    procedure VersionInCodeBlockDoesNotCount;
    [Test]
    procedure MissingStepsIsReported;
    /// <summary>Nummerierte Liste ohne Überschrift gilt als Schritte (lieber zu wenig melden).</summary>
    [Test]
    procedure NumberedListWithoutHeadingCountsAsSteps;
    [Test]
    procedure UnnumberedStepsAreReported;
    [Test]
    procedure HeadingInCodeBlockDoesNotCount;
    /// <summary>Der unveränderte Entwurf aus #2643 hat Version und Stapel, aber leere Abschnitte.</summary>
    [Test]
    procedure UntouchedDraftReportsEmptySections;
    /// <summary>„_No response_“ aus GitHub-Formularen und HTML-Kommentare gelten als leer.</summary>
    [Test]
    procedure FormPlaceholdersCountAsEmpty;
    /// <summary>Ein Kommentar endet mit „--&gt;“, auch wenn dahinter in derselben Zeile Text steht.</summary>
    [Test]
    procedure TextBehindCommentCounts;
    /// <summary>Ein Kommentar neben der Überschrift ist kein Schritt; „Nummerieren“ lässt ihn stehen.</summary>
    [Test]
    procedure CommentBesideHeadingIsEmpty;
    /// <summary>Nummern ohne Text sind leere Listenpunkte.</summary>
    [Test]
    procedure EmptyNumbersCountAsEmpty;
    /// <summary>Schritte nur im Codeblock kann „Nummerieren“ nicht ändern; dazu gibt es keinen Hinweis.</summary>
    [Test]
    procedure StepsInCodeBlockAreAccepted;
    /// <summary>Standardvorlage von GitHub: zwei Kopfzeilen für die Schritte untereinander sind ein Abschnitt.
    /// </summary>
    [Test]
    procedure GitHubTemplateIsComplete;
    /// <summary>Bleibt die Standardvorlage leer, nennt der Hinweis die erste Kopfzeile.</summary>
    [Test]
    procedure EmptyGitHubTemplateIsReported;
    /// <summary>Eine tiefere Überschrift gliedert den Abschnitt, eine gleich hohe beendet ihn.</summary>
    [Test]
    procedure SubheadingBelongsToSection;
    /// <summary>„Nummerieren“ lässt Zwischenüberschriften und die zweite Kopfzeile stehen.</summary>
    [Test]
    procedure WithNumberedStepsKeepsHeadings;
    [Test]
    procedure PrivatePathIsReportedWithLine;
    [Test]
    procedure DelphiLibraryPathIsNotReported;
    [Test]
    procedure IdentityIsReported;
    /// <summary>Verweise ins Repository des Trackers bleiben, auch wenn sein Eigentümer wie der Benutzer oder die
    /// Domäne heißt; derselbe Name daneben und andere Repositorys nicht.</summary>
    [Test]
    procedure RepositoryLinksStay;
    /// <summary>Anonymisieren entfernt Pfade und Namen, lässt Bibliothekspfade von Delphi stehen und beseitigt den
    /// Hinweis.</summary>
    [Test]
    procedure AnonymizedKeepsLibraryPaths;
    [Test]
    procedure WithVersionInsertsBeforeSteps;
    [Test]
    procedure WithVersionAppendsWithoutSections;
    /// <summary>Schritte kommen vor Erwartet, Erwartet vor Tatsächlich; Tatsächlich ans Ende.</summary>
    [Test]
    procedure WithSectionKeepsOrder;
    [Test]
    procedure WithSectionInEnglish;
    [Test]
    procedure WithSectionLeavesExistingSection;
    /// <summary>Folgt auf eine leere Überschrift gleich die nächste oder das Ende, kommt eine Zeile dazwischen.
    /// </summary>
    [Test]
    procedure WithSectionMakesRoomInEmptySection;
    [Test]
    procedure WithNumberedStepsNumbersLines;
    /// <summary>Ein Schritt in der Zeile der Überschrift rückt als erster Punkt darunter.</summary>
    [Test]
    procedure WithNumberedStepsTakesStepBesideHeading;
    /// <summary>Steht vor dem Schritt ein Kommentar, kommt die Nummer dahinter; der Hinweis verschwindet.</summary>
    [Test]
    procedure WithNumberedStepsKeepsComment;
    /// <summary>Die Knöpfe behalten CRLF bei.</summary>
    [Test]
    procedure FixesKeepLineBreaks;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.CrashReport,
  Atlas.Text.IssueDraft,
  Atlas.Text.IssueDraft.BugCheck;

const
  cLf = #10;
  cAuml = #$00E4;
  cLibraryPath = 'C:\Program Files (x86)\Embarcadero\Studio\23.0\source\rtl\sys\System.SysUtils.pas';
  /// <summary>Kopf der Schritte und Rest aus der Standardvorlage von GitHub.</summary>
  cGitHubSteps = '**To Reproduce**' + cLf + 'Steps to reproduce the behavior:' + cLf;
  cGitHubRest = '**Expected behavior**' + cLf + 'A dialog' + cLf + '**Actual behavior**' + cLf + 'Crash';

/// <summary>Prüft AText ohne Arbeitsbereiche und Namen.</summary>
function CheckOf(const AText: string): TArray<TBugCheckFinding>;
begin
  Result := TBugChecks.Check(AText, nil, nil, '');
end;

/// <summary>Enthält AFindings einen Hinweis der Art AKind?</summary>
function Has(const AFindings: TArray<TBugCheckFinding>; AKind: TBugCheckKind): Boolean;
var
  mFinding: TBugCheckFinding;
begin
  for mFinding in AFindings do
  begin
    if mFinding.Kind = AKind then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Der erste Hinweis der Art AKind; Fehlschlag ohne.</summary>
function FindingOf(const AFindings: TArray<TBugCheckFinding>; AKind: TBugCheckKind): TBugCheckFinding;
var
  mFinding: TBugCheckFinding;
begin
  for mFinding in AFindings do
  begin
    if mFinding.Kind = AKind then
    begin
      Exit(mFinding);
    end;
  end;
  Assert.Fail('Hinweis fehlt');
  Result := Default(TBugCheckFinding);
end;

/// <summary>Vollständiger deutscher Bericht.</summary>
function GermanReport: string;
begin
  Result := 'Absturz beim Speichern unter.' + cLf + cLf + 'Atlas 2.6.0, Delphi 12' + cLf + cLf + '## Schritte' + cLf +
    '1. Projekt ' + #$00F6 + 'ffnen' + cLf + '2. Speichern unter w' + cAuml + 'hlen' + cLf + cLf + '## Erwartet' + cLf +
    'Dialog erscheint' + cLf + cLf + '## Tats' + cAuml + 'chlich' + cLf + 'Zugriffsverletzung' + cLf;
end;

procedure TBugCheckTests.IsBugByTypeOrLabel;
begin
  Assert.IsTrue(TBugChecks.IsBug('Bug', nil, ['bug']));
  Assert.IsTrue(TBugChecks.IsBug('', ['enhancement', 'FEHLER'], ['bug', 'Fehler']));
  Assert.IsFalse(TBugChecks.IsBug('Feature', ['enhancement'], ['bug']));
  Assert.IsFalse(TBugChecks.IsBug('', nil, ['bug']));
end;

procedure TBugCheckTests.CompleteGermanReportHasNoFindings;
begin
  Assert.AreEqual(0, Integer(Length(CheckOf(GermanReport))));
end;

procedure TBugCheckTests.CompleteEnglishReportHasNoFindings;
var
  mText: string;
begin
  mText := 'Crash on save. Version: 2.5.1' + cLf + cLf + '**Steps to reproduce**' + cLf + '1. Open' + cLf +
    '2) Save as' + cLf + cLf + 'Expected behavior: a dialog' + cLf + cLf + '### Actual behaviour' + cLf + '```text' +
    cLf + 'EAccessViolation in TMain.Save' + cLf + '```' + cLf;
  Assert.AreEqual(0, Integer(Length(CheckOf(mText))));
end;

procedure TBugCheckTests.MissingVersionIsReported;
var
  mFindings: TArray<TBugCheckFinding>;
begin
  mFindings := CheckOf(StringReplace(GermanReport, 'Atlas 2.6.0, Delphi 12', 'Seit gestern', []));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.IsTrue(mFindings[0].Kind = TBugCheckKind.MissingVersion);
  Assert.AreEqual(0, mFindings[0].Line);
end;

procedure TBugCheckTests.VersionWordsCount;
var
  mVersion: string;
begin
  for mVersion in ['Delphi 12', 'RAD Studio 13 Florence', 'Version 5', 'v2.6', 'Atlas 3'] do
  begin
    Assert.IsFalse(Has(CheckOf(StringReplace(GermanReport, 'Atlas 2.6.0, Delphi 12', mVersion, [])),
      TBugCheckKind.MissingVersion), mVersion);
  end;
  Assert.IsTrue(Has(CheckOf(StringReplace(GermanReport, 'Atlas 2.6.0, Delphi 12', 'Seit Tag 3', [])),
    TBugCheckKind.MissingVersion));
end;

procedure TBugCheckTests.VersionInCodeBlockDoesNotCount;
begin
  Assert.IsTrue(Has(CheckOf(StringReplace(GermanReport, 'Atlas 2.6.0, Delphi 12', '```' + cLf + cLibraryPath + cLf +
    '```', [])), TBugCheckKind.MissingVersion));
end;

procedure TBugCheckTests.MissingStepsIsReported;
var
  mFinding: TBugCheckFinding;
begin
  mFinding := FindingOf(CheckOf('Atlas 2.6.0' + cLf + '## Erwartet' + cLf + 'Dialog' + cLf + '## Tats' + cAuml +
    'chlich' + cLf + 'Absturz'), TBugCheckKind.MissingSteps);
  Assert.AreEqual(0, mFinding.Line);
end;

procedure TBugCheckTests.NumberedListWithoutHeadingCountsAsSteps;
begin
  Assert.IsFalse(Has(CheckOf('Atlas 2.6.0' + cLf + '1. Open' + cLf + '2. Save' + cLf + 'Expected: dialog' + cLf +
    'Actual: crash'), TBugCheckKind.MissingSteps));
end;

procedure TBugCheckTests.UnnumberedStepsAreReported;
var
  mFindings: TArray<TBugCheckFinding>;
begin
  mFindings := CheckOf(StringReplace(GermanReport, '1. Projekt', '- Projekt', []).Replace('2. Speichern',
    '- Speichern'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.IsTrue(mFindings[0].Kind = TBugCheckKind.UnnumberedSteps);
  Assert.AreEqual(5, mFindings[0].Line);
end;

procedure TBugCheckTests.HeadingInCodeBlockDoesNotCount;
begin
  Assert.IsTrue(Has(CheckOf('Atlas 2.6.0' + cLf + '```' + cLf + '## Schritte' + cLf + '```' + cLf + '## Erwartet' +
    cLf + 'Dialog' + cLf + '## Actual' + cLf + 'Crash'), TBugCheckKind.MissingSteps));
end;

procedure TBugCheckTests.UntouchedDraftReportsEmptySections;
var
  mInput: TIssueDraftInput;
  mFrame: TCrashFrame;
  mFindings: TArray<TBugCheckFinding>;
begin
  mInput := Default(TIssueDraftInput);
  mInput.ExceptionClass := 'EAccessViolation';
  mInput.ExceptionMessage := 'Access violation';
  mFrame := Default(TCrashFrame);
  mFrame.UnitName := 'Kunden.Liste';
  mFrame.Routine := 'TKundenListe.Speichern';
  mFrame.Line := 12;
  mInput.Frames := [mFrame];
  mInput.AtlasVersion := '2.6.0';
  mFindings := TBugChecks.Check(TIssueDrafts.Build(mInput).Markdown, nil, nil, '');
  Assert.AreEqual(3, Integer(Length(mFindings)));
  Assert.IsTrue(mFindings[0].Kind = TBugCheckKind.MissingSteps);
  Assert.IsTrue(mFindings[0].Line > 0, 'Zeile der leeren Überschrift');
  Assert.IsTrue(mFindings[1].Kind = TBugCheckKind.MissingExpected);
  Assert.IsTrue(mFindings[2].Kind = TBugCheckKind.MissingActual);
end;

procedure TBugCheckTests.FormPlaceholdersCountAsEmpty;
var
  mFindings: TArray<TBugCheckFinding>;
begin
  mFindings := CheckOf(StringReplace(GermanReport, 'Dialog erscheint', '_No response_', []).Replace(
    'Zugriffsverletzung', '<!--' + cLf + 'Was ist passiert?' + cLf + '-->'));
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.IsTrue(mFindings[0].Kind = TBugCheckKind.MissingExpected);
  Assert.IsTrue(mFindings[1].Kind = TBugCheckKind.MissingActual);
end;

procedure TBugCheckTests.TextBehindCommentCounts;
begin
  Assert.AreEqual(0, Integer(Length(CheckOf('<!-- Pflicht --> ' + StringReplace(GermanReport.Substring(Length(
    'Absturz beim Speichern unter.' + cLf + cLf)), '1. Projekt', '<!-- Hinweis --> 1. Projekt', [])))));
  Assert.AreEqual(0, Integer(Length(CheckOf(StringReplace(GermanReport, 'Dialog erscheint', '<!-- Was' + cLf +
    'soll sein? --> <!-- kurz --> Dialog', [])))));
  Assert.IsTrue(Has(CheckOf(StringReplace(GermanReport, 'Dialog erscheint', '<!-- a --> <!-- b' + cLf + 'c -->', [])),
    TBugCheckKind.MissingExpected), 'nur Kommentare');
end;

procedure TBugCheckTests.CommentBesideHeadingIsEmpty;
begin
  Assert.IsTrue(Has(CheckOf('Schritte: <!-- Was genau? -->'), TBugCheckKind.MissingSteps));
  Assert.IsTrue(Has(CheckOf('**Steps:** <!-- What? -->'), TBugCheckKind.MissingSteps), 'fette Überschrift');
  Assert.AreEqual('**Steps:** <!-- What? -->' + cLf + '1. Open',
    TBugChecks.WithNumberedSteps('**Steps:** <!-- What? -->' + cLf + 'Open'));
end;

procedure TBugCheckTests.EmptyNumbersCountAsEmpty;
const
  cEmpty = 'Version 5' + cLf + '## Schritte' + cLf + '1. ' + cLf + '2)' + cLf + '## Erwartet' + cLf + 'a' + cLf +
    '## Actual' + cLf + 'b';
var
  mFindings: TArray<TBugCheckFinding>;
begin
  mFindings := CheckOf(cEmpty);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.IsTrue(mFindings[0].Kind = TBugCheckKind.MissingSteps);
  Assert.AreEqual(2, mFindings[0].Line);
  Assert.AreEqual(cEmpty, TBugChecks.WithNumberedSteps(cEmpty));
end;

procedure TBugCheckTests.StepsInCodeBlockAreAccepted;
begin
  Assert.AreEqual(0, Integer(Length(CheckOf('Version 5' + cLf + '## Schritte' + cLf + '```' + cLf + 'git clone x' +
    cLf + '```' + cLf + '## Erwartet' + cLf + 'a' + cLf + '## Actual' + cLf + 'b'))));
end;

procedure TBugCheckTests.GitHubTemplateIsComplete;
begin
  Assert.AreEqual(0, Integer(Length(CheckOf('Version 5' + cLf + cGitHubSteps + '1. Go to' + cLf + '2. Click' + cLf +
    cGitHubRest))));
  Assert.AreEqual(0, Integer(Length(CheckOf('Version 5' + cLf + cGitHubSteps.Replace('**' + cLf, '**' + cLf + cLf) +
    '1. Go to' + cLf + cGitHubRest))), 'Leerzeile zwischen den Kopfzeilen');
end;

procedure TBugCheckTests.EmptyGitHubTemplateIsReported;
var
  mFindings: TArray<TBugCheckFinding>;
begin
  mFindings := CheckOf('Version 5' + cLf + cGitHubSteps + '1. ' + cLf + cGitHubRest);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.IsTrue(mFindings[0].Kind = TBugCheckKind.MissingSteps);
  Assert.AreEqual(2, mFindings[0].Line);
end;

procedure TBugCheckTests.SubheadingBelongsToSection;
const
  cEnd = '## Erwartet' + cLf + 'a' + cLf + '## Actual' + cLf + 'b';
begin
  Assert.AreEqual(0, Integer(Length(CheckOf('Version 5' + cLf + '## Schritte' + cLf + '### Vorbereitung' + cLf +
    '1. a' + cLf + cEnd))), '###');
  Assert.AreEqual(0, Integer(Length(CheckOf('Version 5' + cLf + '## Schritte' + cLf + '**Vorbereitung**' + cLf +
    '1. a' + cLf + cEnd))), 'fett');
  Assert.IsTrue(Has(CheckOf('## Schritte' + cLf + '## Umgebung' + cLf + '1. a' + cLf + cEnd),
    TBugCheckKind.MissingSteps), 'gleich hoch');
  Assert.IsTrue(Has(CheckOf('**Schritte**' + cLf + '# Umgebung' + cLf + '1. a' + cLf + cEnd),
    TBugCheckKind.MissingSteps), 'höher');
  Assert.IsTrue(Has(CheckOf('## Schritte' + cLf + '### Vorbereitung' + cLf + cEnd), TBugCheckKind.MissingSteps),
    'Die Zwischenüberschrift allein ist kein Schritt');
  Assert.IsTrue(Has(CheckOf('## Schritte' + cLf + '### Erwartet' + cLf + 'a'), TBugCheckKind.MissingSteps),
    'Ein bekannter Abschnitt beendet immer');
  // Andere übliche Abschnitte ebenso (#4348): Ihr Text ist kein Schritt.
  Assert.IsTrue(Has(CheckOf('## Schritte' + cLf + '**Umgebung**' + cLf + 'Windows 11' + cLf + cEnd),
    TBugCheckKind.MissingSteps), 'Umgebung fett');
  Assert.IsTrue(Has(CheckOf('## Steps' + cLf + '### Additional context' + cLf + 'Windows 11' + cLf + cEnd),
    TBugCheckKind.MissingSteps), 'tiefer');
  Assert.AreEqual('## Schritte' + cLf + '1. a' + cLf + '**Umgebung:**' + cLf + 'Windows 11',
    TBugChecks.WithNumberedSteps('## Schritte' + cLf + 'a' + cLf + '**Umgebung:**' + cLf + 'Windows 11'));
  Assert.AreEqual(0, Integer(Length(CheckOf('Version 5' + cLf + '## Schritte' + cLf + '**Umgebung einrichten**' + cLf +
    '1. a' + cLf + cEnd))), 'nur der ganze Name');
end;

procedure TBugCheckTests.WithNumberedStepsKeepsHeadings;
begin
  Assert.AreEqual(cGitHubSteps + '1. Go to' + cLf + '2. Click' + cLf + cGitHubRest,
    TBugChecks.WithNumberedSteps(cGitHubSteps + 'Go to' + cLf + '- Click' + cLf + cGitHubRest));
  Assert.AreEqual('## Schritte' + cLf + '### Start' + cLf + '1. a' + cLf + '### Ende' + cLf + '2. b' + cLf +
    '## Umgebung' + cLf + 'c', TBugChecks.WithNumberedSteps('## Schritte' + cLf + '### Start' + cLf + 'a' + cLf +
    '### Ende' + cLf + 'b' + cLf + '## Umgebung' + cLf + 'c'));
  Assert.AreEqual('**To Reproduce**' + cLf + 'Steps:' + cLf + '1. Open' + cLf + '2. Save',
    TBugChecks.WithNumberedSteps('**To Reproduce**' + cLf + 'Steps: Open' + cLf + 'Save'), 'Schritt neben der zweiten');
end;

procedure TBugCheckTests.PrivatePathIsReportedWithLine;
var
  mFinding: TBugCheckFinding;
begin
  mFinding := FindingOf(CheckOf(GermanReport + '```' + cLf + '  C:\Users\anna\Kunden\Main.pas:12' + cLf + '```'),
    TBugCheckKind.PrivateData);
  Assert.AreEqual(15, mFinding.Line);
  Assert.AreEqual('C:\Users\anna\Kunden\Main.pas:12', mFinding.Detail);
end;

procedure TBugCheckTests.DelphiLibraryPathIsNotReported;
begin
  Assert.IsFalse(Has(CheckOf(GermanReport + cLibraryPath + '(4521) SysUtils.RaiseLastOSError'),
    TBugCheckKind.PrivateData));
end;

procedure TBugCheckTests.IdentityIsReported;
begin
  Assert.IsTrue(Has(TBugChecks.Check(GermanReport + 'Rechner ANNA-PC', nil, ['ANNA-PC'], ''),
    TBugCheckKind.PrivateData));
  Assert.IsFalse(Has(TBugChecks.Check(GermanReport, nil, ['ANNA-PC'], ''), TBugCheckKind.PrivateData));
end;

procedure TBugCheckTests.RepositoryLinksStay;
const
  cPage = 'https://github.com/firma/kunden';
  cLink = '- [`Main.pas:12`](' + cPage + '/blob/1a2b/Src/Firma.Main.pas#L12) TMain.Save';
begin
  Assert.IsFalse(Has(TBugChecks.Check(cLink, nil, ['FIRMA'], cPage), TBugCheckKind.PrivateData));
  Assert.IsFalse(Has(TBugChecks.Check('Siehe ' + cPage, nil, ['FIRMA'], cPage), TBugCheckKind.PrivateData), 'Seite');
  Assert.IsTrue(Has(TBugChecks.Check(cLink, nil, ['FIRMA'], ''), TBugCheckKind.PrivateData), 'ohne Seite');
  Assert.IsTrue(Has(TBugChecks.Check('Rechner FIRMA', nil, ['firma'], cPage), TBugCheckKind.PrivateData));
  Assert.AreEqual(cLink + ' auf <benutzer>, <pfad>', TBugChecks.Anonymized(cLink + ' auf FIRMA, C:\Users\firma\x.txt',
    nil, ['firma'], cPage));
  Assert.AreEqual('https://github.com/<benutzer>/kunden-intern', TBugChecks.Anonymized(cPage + '-intern', nil,
    ['firma'], cPage), 'anderes Repository mit gleichem Anfang');
end;

procedure TBugCheckTests.AnonymizedKeepsLibraryPaths;
var
  mText, mResult: string;
begin
  mText := GermanReport + 'D:\Arbeit\Kunden\Main.pas(12)' + cLf + 'C:\Users\anna\x.txt' + cLf + cLibraryPath +
    '(4521)' + cLf + 'auf ANNA-PC';
  mResult := TBugChecks.Anonymized(mText, ['D:\Arbeit\Kunden'], ['ANNA-PC', 'anna'], '');
  Assert.DoesNotContain(mResult.ToLower, 'anna');
  Assert.Contains(mResult, '<ws>/<datei>.pas(12)');
  Assert.Contains(mResult, cLibraryPath + '(4521)');
  Assert.Contains(mResult, GermanReport);
  Assert.IsFalse(Has(TBugChecks.Check(mResult, ['D:\Arbeit\Kunden'], ['ANNA-PC', 'anna'], ''),
    TBugCheckKind.PrivateData));
end;

procedure TBugCheckTests.WithVersionInsertsBeforeSteps;
begin
  Assert.AreEqual('Absturz' + cLf + cLf + 'Atlas 2.6.0' + cLf + cLf + '## Schritte' + cLf + '1. a',
    TBugChecks.WithVersion('Absturz' + cLf + cLf + '## Schritte' + cLf + '1. a', 'Atlas 2.6.0'));
end;

procedure TBugCheckTests.WithVersionAppendsWithoutSections;
begin
  Assert.AreEqual('Absturz' + cLf + cLf + 'Atlas 2.6.0', TBugChecks.WithVersion('Absturz', 'Atlas 2.6.0'));
  Assert.AreEqual('Absturz' + cLf + cLf + 'Atlas 2.6.0' + cLf, TBugChecks.WithVersion('Absturz' + cLf,
    'Atlas 2.6.0'));
end;

procedure TBugCheckTests.WithSectionKeepsOrder;
var
  mText: string;
begin
  mText := 'Absturz' + cLf + cLf + '## Tats' + cAuml + 'chlich' + cLf + 'Crash';
  mText := TBugChecks.WithSection(mText, TIssueDraftSection.Steps, False);
  mText := TBugChecks.WithSection(mText, TIssueDraftSection.Expected, False);
  Assert.AreEqual('Absturz' + cLf + cLf + '## Schritte' + cLf + '1. ' + #$2026 + cLf + '2. ' + #$2026 + cLf + cLf +
    '## Erwartet' + cLf + cLf + '## Tats' + cAuml + 'chlich' + cLf + 'Crash', mText);
  Assert.AreEqual('Absturz' + cLf + cLf + '## Tats' + cAuml + 'chlich', TBugChecks.WithSection('Absturz',
    TIssueDraftSection.Actual, False));
end;

procedure TBugCheckTests.WithSectionInEnglish;
begin
  Assert.AreEqual('Crash' + cLf + cLf + '## Expected', TBugChecks.WithSection('Crash',
    TIssueDraftSection.Expected, True));
end;

procedure TBugCheckTests.WithSectionLeavesExistingSection;
begin
  Assert.AreEqual(GermanReport, TBugChecks.WithSection(GermanReport, TIssueDraftSection.Steps, True));
end;

procedure TBugCheckTests.WithSectionMakesRoomInEmptySection;
const
  cTight = 'Erwartet:' + cLf + 'Actual:';
begin
  Assert.AreEqual('Erwartet:' + cLf + cLf + 'Actual:', TBugChecks.WithSection(cTight, TIssueDraftSection.Expected,
    False));
  Assert.AreEqual(cTight + cLf, TBugChecks.WithSection(cTight, TIssueDraftSection.Actual, False), 'am Ende');
  Assert.AreEqual('Erwartet: a' + cLf + 'Actual:', TBugChecks.WithSection('Erwartet: a' + cLf + 'Actual:',
    TIssueDraftSection.Expected, False), 'in der Zeile ausgefüllt');
  Assert.AreEqual('## Erwartet' + cLf + cLf + '### Details', TBugChecks.WithSection('## Erwartet' + cLf +
    '### Details', TIssueDraftSection.Expected, False), 'vor einer Zwischenüberschrift');
end;

procedure TBugCheckTests.WithNumberedStepsNumbersLines;
begin
  Assert.AreEqual('## Steps' + cLf + '1. Open' + cLf + '2. Save' + cLf + '3. Click OK' + cLf + cLf + '## Expected' +
    cLf + '- dialog', TBugChecks.WithNumberedSteps('## Steps' + cLf + '- Open' + cLf + '* Save' + cLf + 'Click OK' +
    cLf + cLf + '## Expected' + cLf + '- dialog'));
end;

procedure TBugCheckTests.WithNumberedStepsTakesStepBesideHeading;
begin
  Assert.IsTrue(Has(CheckOf('Schritte: a'), TBugCheckKind.UnnumberedSteps));
  Assert.AreEqual('Schritte:' + cLf + '1. a', TBugChecks.WithNumberedSteps('Schritte: a'));
  Assert.AreEqual('**Steps:**' + cLf + '1. Open' + cLf + '2. Save' + cLf + 'Expected: b',
    TBugChecks.WithNumberedSteps('**Steps:** Open' + cLf + '- Save' + cLf + 'Expected: b'));
end;

procedure TBugCheckTests.WithNumberedStepsKeepsComment;
begin
  Assert.AreEqual('## Steps' + cLf + '<!-- x --> 1. Open' + cLf + '2. Save',
    TBugChecks.WithNumberedSteps('## Steps' + cLf + '<!-- x --> - Open' + cLf + '  Save'));
end;

procedure TBugCheckTests.FixesKeepLineBreaks;
var
  mText, mResult: string;
begin
  mText := StringReplace(StringReplace(GermanReport, 'Atlas 2.6.0, Delphi 12', 'Seit gestern', []), cLf, #13#10,
    [rfReplaceAll]);
  mResult := TBugChecks.WithVersion(mText, 'Atlas 2.6.0');
  Assert.Contains(mResult, 'Atlas 2.6.0' + #13#10 + #13#10 + '## Schritte');
  Assert.DoesNotContain(mResult.Replace(#13#10, ''), cLf);
  Assert.DoesNotContain(TBugChecks.WithSection('Absturz' + #13#10 + 'Text', TIssueDraftSection.Steps,
    False).Replace(#13#10, ''), cLf);
end;

initialization
  TDUnitX.RegisterTestFixture(TBugCheckTests);

end.
