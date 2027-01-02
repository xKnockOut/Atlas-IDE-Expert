/// <summary>Tests zum Prüfen eines Befehls für GitHub-Issues (#3804), Netz über einen Fake-Transport.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubCommandCheck.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  /// <summary>Wirkung, unbekannte Werte, Vorschläge und was dafür gelesen wird.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasGitHubCommandCheckTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
  public
    /// <summary>Texte auf Deutsch.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Sprache zurücksetzen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ein gültiger Befehl nennt je Teil seine Wirkung; Groß/Klein ist egal.</summary>
    [Test]
    procedure ValidCommandNamesEffects;
    /// <summary>Unbekannte Werte: Meldung je Art, Stelle des Werts und das gemeinte Wort.</summary>
    [Test]
    procedure UnknownValuesAreRefused;
    /// <summary>Auch beim Entfernen gilt ein unbekanntes Label als Tippfehler.</summary>
    [Test]
    procedure UnknownLabelToRemoveIsRefused;
    /// <summary>Wer nicht mehr zuweisbar ist und ein geschlossener Meilenstein lassen sich entfernen.</summary>
    [Test]
    procedure FormerValuesCanBeRemoved;
    /// <summary>Meldungen zu Fehlern der Schreibweise.</summary>
    [Test]
    procedure SyntaxProblemsAreNamed;
    /// <summary>Was an der Einfügemarke noch getippt wird, ist nur unvollständig.</summary>
    [Test]
    procedure WordBeingTypedIsIncomplete;
    /// <summary>Ein leerer Befehl gilt nicht, hat keinen Grund und schlägt die Qualifizierer vor.</summary>
    [Test]
    procedure EmptyCommandSuggestsKeys;
    /// <summary>Vorschläge für Qualifizierer lassen ein Minus stehen.</summary>
    [Test]
    procedure SuggestsKeys;
    /// <summary>Vorschläge für Werte ersetzen den ganzen Wert; mit Leerzeichen in Anführungszeichen.</summary>
    [Test]
    procedure SuggestsValues;
    /// <summary>Gelesen wird nur, was der Befehl nennt oder gerade getippt wird.</summary>
    [Test]
    procedure ReadsOnlyWhatIsNeeded;
    /// <summary>Fehler beim Lesen kommen zurück, ungültige Kennungen gehen nicht ins Netz.</summary>
    [Test]
    procedure ErrorsAreReported;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.BulkCommands,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Internals.GitHubCommandCheck,
  Atlas.IDE.Tracker.Issues.Internals.GitHubCommandText,
  Atlas.IDE.Tracker.Issues.TestSupport;

const
  /// <summary>Anfang aller Adressen des Repositorys.</summary>
  cRepo = 'https://api.github.com/repos/beispiel/atlas';
  /// <summary>Meldung, solange noch etwas fehlt.</summary>
  cIncomplete = 'Der Befehl ist noch unvollständig.';

/// <summary>Werte des Beispiel-Repositorys.</summary>
function Values: TAtlasGitHubCommandValues;
begin
  Result[TAtlasGitHubCommandKind.Unknown] := nil;
  Result[TAtlasGitHubCommandKind.LabelName] := TArray<string>.Create('bug', 'doku', 'good first issue',
    '5" Zoll');
  Result[TAtlasGitHubCommandKind.Assignee] := TArray<string>.Create('kim', 'alex');
  Result[TAtlasGitHubCommandKind.Milestone] := TArray<string>.Create('v2.6.0', 'v2.7.0');
end;

/// <summary>Prüfung von AText mit Einfügemarke ACaret, sonst ganz vorn.</summary>
function Checked(const AText: string; ACaret: Integer = 0): TAtlasCommandCheck;
begin
  Result := TAtlasGitHubCommandCheck.Evaluate(AText, ACaret, Values);
end;

/// <summary>Vorschläge zu AText an der Einfügemarke ACaret als „Text@Anfang+Länge“, mit Semikolon.</summary>
function Suggested(const AText: string; ACaret: Integer): string;
var
  mItem: TAtlasQuerySuggestion;
begin
  Result := '';
  for mItem in Checked(AText, ACaret).Answer.Suggestions do
  begin
    Result := Result + Format('%s@%d+%d;', [mItem.Inserted, mItem.Completion.Start, mItem.Completion.Length]);
  end;
end;

/// <summary>AText gilt nicht, mit der Meldung AProblem.</summary>
procedure AssertRefused(const AText, AProblem: string; ACaret: Integer = 0);
var
  mCheck: TAtlasCommandCheck;
begin
  mCheck := Checked(AText, ACaret);
  Assert.IsFalse(mCheck.Valid, AText);
  Assert.AreEqual(AProblem, mCheck.Problem, AText);
  Assert.AreEqual(0, Integer(Length(mCheck.Effects)), AText);
end;

{ TAtlasGitHubCommandCheckTests }

procedure TAtlasGitHubCommandCheckTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasGitHubCommandCheckTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasGitHubCommandCheckTests.ValidCommandNamesEffects;
var
  mCheck: TAtlasCommandCheck;
begin
  mCheck := Checked('label:Bug -label:"good first issue" assignee:@me -assignee:kim milestone:v2.6.0');
  Assert.AreEqual('', mCheck.Problem);
  Assert.IsTrue(mCheck.Valid);
  Assert.AreEqual('Label „Bug“ dazu|Label „good first issue“ weg|Zuständig: @me dazu|Zuständig: kim weg|' +
    'Meilenstein „v2.6.0“', string.Join('|', mCheck.Effects));
  Assert.AreEqual(0, Integer(Length(mCheck.Answer.Errors)));
  Assert.AreEqual('Meilenstein „v2.6.0“ weg', Checked('-milestone:v2.6.0').Effects[0]);
  Assert.AreEqual('Meilenstein weg', Checked('-milestone:').Effects[0]);
end;

procedure TAtlasGitHubCommandCheckTests.UnknownValuesAreRefused;
var
  mCheck: TAtlasCommandCheck;
begin
  AssertRefused('label:bugg', 'Das Label „bugg“ gibt es in diesem Repository nicht. Meintest du „bug“?');
  AssertRefused('assignee:toni', '„toni“ lassen sich hier keine Issues zuweisen.');
  AssertRefused('milestone:"v2.6.1"', 'Einen offenen Meilenstein „v2.6.1“ gibt es hier nicht. ' +
    'Meintest du „v2.6.0“?');
  mCheck := Checked('label:bug label:"xyz"');
  Assert.AreEqual(1, Integer(Length(mCheck.Answer.Errors)));
  Assert.AreEqual(16, mCheck.Answer.Errors[0].Start);
  Assert.AreEqual(5, mCheck.Answer.Errors[0].Length);
end;

procedure TAtlasGitHubCommandCheckTests.UnknownLabelToRemoveIsRefused;
begin
  AssertRefused('-label:xyzxyz', 'Das Label „xyzxyz“ gibt es in diesem Repository nicht.');
end;

procedure TAtlasGitHubCommandCheckTests.FormerValuesCanBeRemoved;
var
  mCheck: TAtlasCommandCheck;
begin
  mCheck := Checked('-assignee:ehemalig -milestone:"v2.5.0"');
  Assert.AreEqual('', mCheck.Problem);
  Assert.IsTrue(mCheck.Valid);
  Assert.AreEqual('Zuständig: ehemalig weg|Meilenstein „v2.5.0“ weg', string.Join('|', mCheck.Effects));
  AssertRefused('assignee:ehemalig', '„ehemalig“ lassen sich hier keine Issues zuweisen.');
  Assert.IsTrue(Checked('-assignee:ehemalig', 18).Valid, 'fertig getippt');
  AssertRefused('-assignee:ki', cIncomplete, 12);
end;

procedure TAtlasGitHubCommandCheckTests.SyntaxProblemsAreNamed;
begin
  AssertRefused('closed label:bug', '„closed“ ist kein Teil eines Befehls. Es gibt label:, assignee: und milestone:, ' +
    'mit Minus davor zum Entfernen.');
  AssertRefused('label:', cIncomplete);
  AssertRefused('label:"bug', cIncomplete);
  AssertRefused('milestone:v2.6.0 milestone:v2.7.0', 'Ein Issue hat nur einen Meilenstein.');
  AssertRefused('label:bug -label:BUG', '„BUG“ wird zugleich hinzugefügt und entfernt.');
end;

procedure TAtlasGitHubCommandCheckTests.WordBeingTypedIsIncomplete;
begin
  AssertRefused('lab', cIncomplete, 3);
  AssertRefused('label:do', cIncomplete, 8);
  Assert.AreEqual(0, Integer(Length(Checked('label:do', 8).Answer.Errors)), 'keine Fehlerstelle beim Tippen');
  AssertRefused('label:xy', 'Das Label „xy“ gibt es in diesem Repository nicht.', 8);
end;

procedure TAtlasGitHubCommandCheckTests.EmptyCommandSuggestsKeys;
begin
  AssertRefused('', '');
  Assert.AreEqual('label:@0+0;assignee:@0+0;milestone:@0+0;', Suggested('', 0));
  Assert.AreEqual('label:@10+0;assignee:@10+0;milestone:@10+0;', Suggested('label:bug ', 10));
end;

procedure TAtlasGitHubCommandCheckTests.SuggestsKeys;
begin
  Assert.AreEqual('milestone:@0+1;', Suggested('m', 1));
  Assert.AreEqual('assignee:@1+3;', Suggested('-ass', 4));
  Assert.AreEqual('label:@1+0;assignee:@1+0;milestone:@1+0;', Suggested('-', 1));
  Assert.AreEqual('', Suggested('wip', 3));
  Assert.AreEqual('', Suggested('label:bug', 3), 'mitten im Qualifizierer');
end;

procedure TAtlasGitHubCommandCheckTests.SuggestsValues;
begin
  Assert.AreEqual('bug@6+0;doku@6+0;"good first issue"@6+0;"5\" Zoll"@6+0;', Suggested('label:', 6));
  Assert.AreEqual('"5\" Zoll"@6+2;', Suggested('label:5"', 8), 'Anführungszeichen im Namen');
  Assert.AreEqual('"5\" Zoll"@6+4;', Suggested('label:"5\"', 10), 'maskiert getippt');
  Assert.AreEqual('"good first issue"@6+3;', Suggested('label:"go', 9));
  Assert.AreEqual('doku@7+4;"good first issue"@7+4;', Suggested('-label:d"xy', 8), 'ersetzt den ganzen Wert, ' +
    'Anfang vor Mitte');
  Assert.AreEqual('@me@9+0;kim@9+0;alex@9+0;', Suggested('assignee:', 9));
  Assert.AreEqual('"good first issue"@6+5;', Suggested('label:first', 11), 'auch mitten im Namen');
  Assert.AreEqual('', Suggested('label:bug', 9), 'steht schon ganz da');
end;

/// <summary>Gelesene Listen zu AText mit Einfügemarke ACaret, mit Komma.</summary>
function ListsReadFor(const AText: string; ACaret: Integer): string;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mCheck: TAtlasCommandCheck;
  mError: TAtlasCiFetchError;
  mCall: string;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mFake.Answer('GET', cRepo + '/labels', 200, '[{"name":"bug"}]');
  mFake.Answer('GET', cRepo + '/assignees', 200, '[{"login":"kim"}]');
  mFake.Answer('GET', cRepo + '/milestones', 200, '[{"number":7,"title":"v2.6.0"}]');
  Assert.IsTrue(TAtlasGitHubCommandCheck.Check(TAtlasTrackerCall.Create(GitHubTarget, mTransport, 5000),
    TArray<string>.Create('#1', '#2'), AText, ACaret, mCheck, mError), AText);
  Result := '';
  for mCall in mFake.Calls do
  begin
    Result := Result + Copy(mCall, Length('GET ' + cRepo) + 2, 3) + ',';
  end;
end;

procedure TAtlasGitHubCommandCheckTests.ReadsOnlyWhatIsNeeded;
begin
  Assert.AreEqual('', ListsReadFor('lab', 3));
  Assert.AreEqual('lab,', ListsReadFor('label:bug -label:doku', 0));
  Assert.AreEqual('lab,ass,mil,', ListsReadFor('milestone:v2.6.0 assignee:kim label:bug', 0));
  Assert.AreEqual('', ListsReadFor('assignee:@me -milestone:', 0));
  Assert.AreEqual('ass,', ListsReadFor('label: assignee:', 16), 'Vorschläge an der Einfügemarke');
end;

procedure TAtlasGitHubCommandCheckTests.ErrorsAreReported;
var
  mFake: TFakeMethodTransport;
  mTransport: IAtlasCiTransport;
  mCall: TAtlasTrackerCall;
  mCheck: TAtlasCommandCheck;
  mError: TAtlasCiFetchError;
begin
  mFake := TFakeMethodTransport.Create;
  mTransport := mFake;
  mCall := TAtlasTrackerCall.Create(GitHubTarget, mTransport, 5000);
  Assert.IsFalse(TAtlasGitHubCommandCheck.Check(mCall, TArray<string>.Create('#1', 'x'), 'label:bug', 0, mCheck,
    mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotConfigured), Ord(mError));
  Assert.IsFalse(TAtlasGitHubCommandCheck.Check(mCall, nil, 'label:bug', 0, mCheck, mError));
  Assert.AreEqual(0, Integer(Length(mFake.Calls)));
  Assert.IsFalse(TAtlasGitHubCommandCheck.Check(mCall, TArray<string>.Create('#1'), 'label:bug', 0, mCheck, mError));
  Assert.AreEqual(Ord(TAtlasCiFetchError.NotFound), Ord(mError));
  Assert.IsFalse(mCheck.Valid);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGitHubCommandCheckTests);

end.
