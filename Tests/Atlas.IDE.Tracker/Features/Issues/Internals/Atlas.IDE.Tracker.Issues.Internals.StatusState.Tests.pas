unit Atlas.IDE.Tracker.Issues.Internals.StatusState.Tests;

// Tests des Zustands im Statusfeld (#2124) ohne IDE: Feldtext mit gekürztem
// Zustand, Einträge des Menüs unter einer Zustandsmaschine und ohne, Einträge
// der Befehlspalette mit Filter und Kennung, Änderung je Eintrag und der
// danach bekannte Zustand; wann das Feld leer bleibt, Zeile über dem Menü,
// Wahl im Dialog und was ein neuer Stand aus „Meine Issues“ bewirkt. Menü
// ohne Rechte im Tracker (#2437): was grau ist und wo der Grund steht.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueStatusTests = class
  strict private
    /// <summary>Sprache vor dem Test.</summary>
    FSaved: TAtlasLanguage;
  public
    /// <summary>Deutsch für die Texte des Menüs.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Sprache zurück.</summary>
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FieldTextLeavesOutEmptyParts;
    [Test]
    procedure LongStateIsShortened;
    [Test]
    procedure MenuShowsAllowedTransitions;
    [Test]
    procedure MenuWithoutStateMachineShowsOtherValues;
    [Test]
    procedure PaletteRowsMatchEveryWord;
    [Test]
    procedure RowIdLeadsBackToEntry;
    [Test]
    procedure ChangeForTransitionAndValue;
    [Test]
    procedure FieldKeyAndHidden;
    [Test]
    procedure MenuNoteEntryAtAndCaptions;
    [Test]
    procedure UpdateFromMyIssues;
    /// <summary>Mit allen Rechten: Übergänge, Trennlinie, „Mit Kommentar …“ und „Beenden …“, alles bedienbar.
    /// </summary>
    [Test]
    procedure MenuRowsWithAllRights;
    /// <summary>Lesen gescheitert bzw. kein Übergang: eine graue Zeile darüber.</summary>
    [Test]
    procedure MenuRowsWithoutEntries;
    /// <summary>Ohne „Issue bearbeiten“ steht der Grund oben, nur „Beenden …“ bleibt bedienbar.</summary>
    [Test]
    procedure MenuRowsWithoutUpdateRight;
    /// <summary>Ohne „Kommentar schreiben“ ist nur „Mit Kommentar …“ grau, der Grund steht darüber.</summary>
    [Test]
    procedure MenuRowsWithoutCommentRight;
    /// <summary>Sperren aus den Rechten: Ein Kommentar braucht beide, unbekannt und ohne Dienst ist alles frei.
    /// </summary>
    [Test]
    procedure LocksFromRights;
    /// <summary>Führt das GitHub-Projekt den Zustand (issues.github.stateTarget), geht er dorthin und nicht als Label
    /// an das Issue, und das Recht am Issue zählt nicht (#4334).</summary>
    [Test]
    procedure StateGoesToTheGitHubProject;
    /// <summary>Der Melder bleibt bekannt, solange es dasselbe Issue ist; ein anderes bringt seinen eigenen mit.
    /// </summary>
    [Test]
    procedure AuthorOfCurrentIssue;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Contract.Visibility,
  Atlas.IDE.Tracker.Issues.Contract.Workflow,
  Atlas.IDE.Tracker.Issues.Internals.StatusState,
  Atlas.IDE.Tracker.Issues.Contract.Transitions;

/// <summary>Einstellungen mit dem Zustandsfeld AStateField, Zustand als Label.</summary>
function OptionsFor(const AStateField: string): TAtlasTrackerSyncOptions;
begin
  Result := TAtlasTrackerSyncOptions.Create(True, AStateField, '').WithGitHub(
    TAtlasTrackerSyncOptions.cStateTargetLabel, '', False);
end;

/// <summary>Sperren am Issue AKey, wenn AMissing in ATL fehlen.</summary>
function LocksWithout(AMissing: TAtlasTrackerRightSet; const AKey: string): TAtlasIssueStateLocks;
var
  mRights: IAtlasTrackerRights;
begin
  mRights := TFixedRights.Create(RightsWithout(AMissing));
  Result := TAtlasIssueStateLocks.Create(mRights, TAtlasTrackerRightAsk.ForIssue(TAtlasTrackerTarget.Create(
    TAtlasTrackerTarget.cYouTrack, 'https://beispiel.youtrack.cloud', 'ATL', ''), AKey, ''), OptionsFor('State'));
end;

/// <summary>Zeilen des Menüs als Text: „+“ bedienbar, „-“ grau; Trennlinie „|“.</summary>
function MenuText(const ARows: TArray<TAtlasIssueStateMenuRow>): string;
var
  mIndex: Integer;
  mLines: TArray<string>;
begin
  mLines := nil;
  SetLength(mLines, Length(ARows));
  for mIndex := 0 to High(ARows) do
  begin
    mLines[mIndex] := '-' + ARows[mIndex].Caption;
    if ARows[mIndex].Enabled then
    begin
      mLines[mIndex] := '+' + ARows[mIndex].Caption;
    end;
    if ARows[mIndex].Kind = TAtlasIssueStateMenuKind.Line then
    begin
      mLines[mIndex] := '|';
    end;
  end;
  Result := string.Join(';', mLines);
end;

function Rules: TAtlasTrackerStateRules;
begin
  Result := Default(TAtlasTrackerStateRules);
  Result.StateMachine := True;
  Result.FieldId := '82-11';
  Result.Current := 'In Bearbeitung';
  Result.Transitions := [TAtlasTrackerTransition.Create('zur-pruefung', 'Zur Prüfung'),
    TAtlasTrackerTransition.Create('pause', 'Pausieren')];
end;

function States: TArray<string>;
begin
  Result := TArray<string>.Create('Offen', 'In Bearbeitung', 'Zur Prüfung', 'Erledigt');
end;

{ TAtlasIssueStatusTests }

procedure TAtlasIssueStatusTests.Setup;
begin
  FSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasIssueStatusTests.TearDown;
begin
  TAtlasStrings.Language := FSaved;
end;

procedure TAtlasIssueStatusTests.FieldTextLeavesOutEmptyParts;
begin
  Assert.AreEqual('ATL-2052 · In Bearbeitung · 1:25', TAtlasIssueStatus.Text('ATL-2052', 'In Bearbeitung', '1:25'));
  Assert.AreEqual('ATL-2052 · In Bearbeitung', TAtlasIssueStatus.Text('ATL-2052', 'In Bearbeitung', ''),
    'ohne Zeiterfassung');
  Assert.AreEqual('ATL-2052 · 1:25', TAtlasIssueStatus.Text('ATL-2052', '', '1:25'), 'Zustand unbekannt');
  Assert.AreEqual('', TAtlasIssueStatus.Text('', '', ''));
end;

procedure TAtlasIssueStatusTests.LongStateIsShortened;
var
  mShort: string;
begin
  mShort := TAtlasIssueStatus.Short('Wartet auf Rückmeldung des Kunden');
  Assert.AreEqual('Wartet auf Rückmeldung…', mShort, 'ohne Leerzeichen vor „…“');
  Assert.AreEqual(TAtlasIssueStatus.cMaxState, Integer(Length(TAtlasIssueStatus.Short(StringOfChar('x', 40)))));
  Assert.AreEqual('Offen', TAtlasIssueStatus.Short(' Offen '));
end;

procedure TAtlasIssueStatusTests.MenuShowsAllowedTransitions;
var
  mEntries: TArray<TAtlasIssueStateEntry>;
begin
  mEntries := TAtlasIssueStatus.Entries(Rules, States, 'In Bearbeitung');
  Assert.AreEqual(2, Integer(Length(mEntries)));
  Assert.AreEqual('Zur Prüfung', mEntries[0].Caption, 'Ziel gleich dem Namen: kein Pfeil');
  Assert.AreEqual('zur-pruefung', mEntries[0].Transition.Id);
  Assert.AreEqual('Pausieren', mEntries[1].Caption);
  Assert.AreEqual(0, Integer(Length(TAtlasIssueStatus.Entries(Default(TAtlasTrackerStateRules), nil, ''))));
end;

procedure TAtlasIssueStatusTests.MenuWithoutStateMachineShowsOtherValues;
var
  mEntries: TArray<TAtlasIssueStateEntry>;
begin
  mEntries := TAtlasIssueStatus.Entries(Default(TAtlasTrackerStateRules), States, 'in bearbeitung');
  Assert.AreEqual(3, Integer(Length(mEntries)), 'der aktuelle Wert fehlt');
  Assert.AreEqual('Offen', mEntries[0].State);
  Assert.AreEqual('', mEntries[0].Transition.Id);
  Assert.AreEqual('Erledigt', mEntries[2].Caption);
end;

procedure TAtlasIssueStatusTests.PaletteRowsMatchEveryWord;
var
  mEntries: TArray<TAtlasIssueStateEntry>;
  mRows: TArray<Integer>;
begin
  mEntries := TAtlasIssueStatus.Entries(Rules, States, 'In Bearbeitung');
  mRows := TAtlasIssueStatus.Matching('ATL-2052', mEntries, 'prüf');
  Assert.AreEqual(1, Integer(Length(mRows)));
  Assert.AreEqual('ATL-2052: Zur Prüfung', TAtlasIssueStatus.RowCaption('ATL-2052', mEntries[mRows[0]]));
  Assert.AreEqual(2, Integer(Length(TAtlasIssueStatus.Matching('ATL-2052', mEntries, '2052'))),
    'Kennung passt auf alle');
  Assert.AreEqual(1, Integer(Length(TAtlasIssueStatus.Matching('ATL-2052', mEntries, 'ATL PAUS'))));
  Assert.AreEqual(0, Integer(Length(TAtlasIssueStatus.Matching('ATL-2052', mEntries, 'prüf erledigt'))));
  Assert.AreEqual(0, Integer(Length(TAtlasIssueStatus.Matching('ATL-2052', mEntries, '  '))), 'leere Eingabe');
  Assert.AreEqual(0, Integer(Length(TAtlasIssueStatus.Matching('', mEntries, 'prüf'))), 'ohne Issue');
end;

procedure TAtlasIssueStatusTests.RowIdLeadsBackToEntry;
var
  mRows: TArray<Integer>;
begin
  mRows := TAtlasIssueStatus.Matching('ATL-2052', TAtlasIssueStatus.Entries(Rules, States, ''), 'paus');
  Assert.AreEqual(1, Integer(Length(mRows)));
  Assert.AreEqual(1, TAtlasIssueStatus.IndexOf(TAtlasIssueStatus.RowId(mRows[0])), 'Nummer in der Liste');
  Assert.AreEqual(-1, TAtlasIssueStatus.IndexOf('ATL-2052'), 'Issue der Suche');
  Assert.AreEqual(-1, TAtlasIssueStatus.IndexOf(TAtlasIssueStatus.cRowPrefix + 'x'));
end;

procedure TAtlasIssueStatusTests.ChangeForTransitionAndValue;
var
  mEntries: TArray<TAtlasIssueStateEntry>;
  mComment: TAtlasTrackerWrite;
  mChange: TAtlasTrackerWrite;
begin
  mEntries := TAtlasIssueStatus.Entries(Rules, States, '');
  mComment := TAtlasTrackerWrite.CommentOnly(' Bitte prüfen ');
  mComment.Audience := TAtlasCommentAudience.Only(TAtlasCommentGroup.Create('3-1', 'Nur Entwicklung'));
  mChange := TAtlasIssueStatus.Change(mEntries[0], OptionsFor('State'), '82-11', mComment);
  Assert.AreEqual('3-1', mChange.Audience.Group.Id, 'die Sichtbarkeit bleibt (#2436)');
  Assert.AreEqual('zur-pruefung', mChange.Transition.Id);
  Assert.AreEqual('82-11', mChange.FieldId);
  Assert.AreEqual('', mChange.State);
  Assert.AreEqual('Bitte prüfen', mChange.Comment);
  Assert.AreEqual<TAtlasTrackerAssign>(TAtlasTrackerAssign.Keep, mChange.Assign);
  Assert.AreEqual('Zur Prüfung', TAtlasIssueStatus.After(mEntries[0], States));
  Assert.AreEqual('', TAtlasIssueStatus.After(mEntries[1], States), 'Ziel von „Pausieren“ unbekannt');

  mChange := TAtlasIssueStatus.Change(TAtlasIssueStateEntry.ForState('Erledigt'), OptionsFor('Status'), '',
    TAtlasTrackerWrite.CommentOnly(''));
  Assert.AreEqual('Erledigt', mChange.State);
  Assert.AreEqual('Status', mChange.StateField);
  Assert.AreEqual('', mChange.Transition.Id);
  Assert.AreEqual('', mChange.Comment);
  Assert.AreEqual('Erledigt', TAtlasIssueStatus.After(TAtlasIssueStateEntry.ForState('Erledigt'), nil));
end;

procedure TAtlasIssueStatusTests.FieldKeyAndHidden;
begin
  Assert.AreEqual('ATL-1', TAtlasIssueStatus.FieldKey('ATL-1', 'ATL-2'));
  Assert.AreEqual('ATL-2', TAtlasIssueStatus.FieldKey('', 'ATL-2'), 'Kennung der Zeiterfassung');
  Assert.IsTrue(TAtlasIssueStatus.Hidden('', 'Offen', 'ATL-2'), 'ohne Kennung');
  Assert.IsTrue(TAtlasIssueStatus.Hidden('ATL-1', '', ''), 'weder Zustand noch Zeit');
  Assert.IsFalse(TAtlasIssueStatus.Hidden('ATL-1', 'Offen', ''));
  Assert.IsFalse(TAtlasIssueStatus.Hidden('ATL-1', '', 'ATL-1'));
end;

procedure TAtlasIssueStatusTests.MenuNoteEntryAtAndCaptions;
var
  mEntries: TArray<TAtlasIssueStateEntry>;
  mCaptions: TArray<string>;
begin
  Assert.AreEqual(Integer(Ord(TAtlasIssueStateMenuNote.Failed)), Integer(Ord(TAtlasIssueStatus.MenuNote(False, 2))));
  Assert.AreEqual(Integer(Ord(TAtlasIssueStateMenuNote.Empty)), Integer(Ord(TAtlasIssueStatus.MenuNote(True, 0))));
  Assert.AreEqual(Integer(Ord(TAtlasIssueStateMenuNote.None)), Integer(Ord(TAtlasIssueStatus.MenuNote(True, 1))));
  mEntries := TAtlasIssueStatus.Entries(Default(TAtlasTrackerStateRules), States, 'Offen');
  mCaptions := TAtlasIssueStatus.Captions(mEntries);
  Assert.AreEqual(Integer(Length(mEntries)), Integer(Length(mCaptions)));
  Assert.AreEqual(mEntries[0].Caption, mCaptions[0]);
  Assert.AreEqual(mEntries[1].State, TAtlasIssueStatus.EntryAt(mEntries, 1).State);
  Assert.AreEqual('', TAtlasIssueStatus.EntryAt(mEntries, -1).State, 'keiner gewählt');
  Assert.AreEqual('', TAtlasIssueStatus.EntryAt(mEntries, Length(mEntries)).State);
  mEntries := nil;
  mCaptions := nil;
end;

procedure TAtlasIssueStatusTests.UpdateFromMyIssues;
begin
  Assert.AreEqual(Integer(Ord(TAtlasIssueStateUpdate.NewIssue)),
    Integer(Ord(TAtlasIssueStatus.Update(False, 'Offen', 'Offen', False, 0, True))));
  Assert.AreEqual(Integer(Ord(TAtlasIssueStateUpdate.NewState)),
    Integer(Ord(TAtlasIssueStatus.Update(True, 'Offen', 'Erledigt', True, 0, True))));
  Assert.AreEqual(Integer(Ord(TAtlasIssueStateUpdate.Keep)),
    Integer(Ord(TAtlasIssueStatus.Update(True, 'Offen', 'offen', False, 0, True))), 'ohne Groß-/Kleinschreibung');
  Assert.AreEqual(Integer(Ord(TAtlasIssueStateUpdate.ReadLate)),
    Integer(Ord(TAtlasIssueStatus.Update(True, 'Offen', 'Offen', True, 0, True))), 'erst später eingeschaltet');
  Assert.AreEqual(Integer(Ord(TAtlasIssueStateUpdate.Keep)),
    Integer(Ord(TAtlasIssueStatus.Update(True, 'Offen', 'Offen', True, 1, True))), 'liest schon');
  Assert.AreEqual(Integer(Ord(TAtlasIssueStateUpdate.Keep)),
    Integer(Ord(TAtlasIssueStatus.Update(True, 'Offen', 'Offen', True, 0, False))), 'Zustand aus');
end;

procedure TAtlasIssueStatusTests.MenuRowsWithAllRights;
var
  mRows: TArray<TAtlasIssueStateMenuRow>;
begin
  mRows := TAtlasIssueStatus.MenuRows(True, TAtlasIssueStatus.Entries(Rules, States, 'In Bearbeitung'),
    Default(TAtlasIssueStateLocks));
  Assert.AreEqual('+Zur Prüfung;+Pausieren;|;+Mit Kommentar …;+Beenden …', MenuText(mRows));
  Assert.AreEqual(1, mRows[1].Index, 'Nummer des Eintrags für den Klick');
  Assert.IsTrue(mRows[1].Kind = TAtlasIssueStateMenuKind.Entry);
  Assert.IsTrue(mRows[3].Kind = TAtlasIssueStateMenuKind.Comment);
  Assert.IsTrue(mRows[4].Kind = TAtlasIssueStateMenuKind.Finish);
end;

procedure TAtlasIssueStatusTests.MenuRowsWithoutEntries;
begin
  Assert.AreEqual('-Übergänge nicht lesbar;|;+Mit Kommentar …;+Beenden …',
    MenuText(TAtlasIssueStatus.MenuRows(False, nil, Default(TAtlasIssueStateLocks))));
  Assert.AreEqual('-Kein Übergang erlaubt;|;+Mit Kommentar …;+Beenden …',
    MenuText(TAtlasIssueStatus.MenuRows(True, nil, Default(TAtlasIssueStateLocks))));
end;

procedure TAtlasIssueStatusTests.MenuRowsWithoutUpdateRight;
var
  mLocks: TAtlasIssueStateLocks;
begin
  mLocks := LocksWithout([TAtlasTrackerRight.UpdateIssue], 'ATL-2052');
  Assert.AreEqual('-Kein Recht „Issue bearbeiten“ in ATL;-Zur Prüfung;-Pausieren;|;-Mit Kommentar …;+Beenden …',
    MenuText(TAtlasIssueStatus.MenuRows(True, TAtlasIssueStatus.Entries(Rules, States, ''), mLocks)));
  Assert.AreEqual('-Kein Recht „Issue bearbeiten“ in ATL;|;-Mit Kommentar …;+Beenden …',
    MenuText(TAtlasIssueStatus.MenuRows(False, nil, mLocks)), 'der Grund ersetzt den Hinweis zum Lesen');
  mLocks.Change := 'Kein Recht in A&B';
  Assert.StartsWith('-Kein Recht in A&&B;', MenuText(TAtlasIssueStatus.MenuRows(True, nil, mLocks)),
    'keine Zugriffstaste');
end;

procedure TAtlasIssueStatusTests.MenuRowsWithoutCommentRight;
begin
  Assert.AreEqual('+Zur Prüfung;+Pausieren;|;-Kein Recht „Kommentar schreiben“ in ATL;-Mit Kommentar …;+Beenden …',
    MenuText(TAtlasIssueStatus.MenuRows(True, TAtlasIssueStatus.Entries(Rules, States, ''),
    LocksWithout([TAtlasTrackerRight.Comment], 'ATL-2052'))));
end;

procedure TAtlasIssueStatusTests.LocksFromRights;
var
  mAsked: IAtlasTrackerRights;
  mLocks: TAtlasIssueStateLocks;
begin
  mLocks := LocksWithout([TAtlasTrackerRight.UpdateIssue], 'ATL-1');
  Assert.AreEqual('Kein Recht „Issue bearbeiten“ in ATL', mLocks.ReasonFor(''));
  Assert.AreEqual(mLocks.ReasonFor(''), mLocks.ReasonFor('Bitte prüfen'), 'ohne den Wechsel auch kein Kommentar');
  mLocks := LocksWithout([TAtlasTrackerRight.Comment], 'ATL-1');
  Assert.AreEqual('', mLocks.ReasonFor(' '), 'ohne Kommentar frei');
  Assert.AreEqual('Kein Recht „Kommentar schreiben“ in ATL', mLocks.ReasonFor('Bitte prüfen'));
  mLocks := LocksWithout([TAtlasTrackerRight.UpdateIssue, TAtlasTrackerRight.Comment], 'KASSE-1');
  Assert.AreEqual('', mLocks.ReasonFor('') + mLocks.ReasonFor('x'), 'über KASSE ist nichts bekannt');
  // GitHub: am eigenen Issue ohne die Rolle Triage fällt das Label für den Zustand still weg.
  mAsked := TAskedRights.Create([TAtlasTrackerRight.LinkIssue]);
  mLocks := TAtlasIssueStateLocks.Create(mAsked, TAtlasTrackerRightAsk.ForIssue(GitHubTarget, '#7', 'anna'),
    OptionsFor(''));
  Assert.AreEqual('LinkIssue #7 anna', mLocks.ReasonFor(''));
  mLocks := TAtlasIssueStateLocks.Create(nil, Default(TAtlasTrackerRightAsk), OptionsFor(''));
  Assert.AreEqual('', mLocks.ReasonFor('') + mLocks.ReasonFor('x'), 'ohne Dienst');
end;

procedure TAtlasIssueStatusTests.StateGoesToTheGitHubProject;
var
  mAsked: IAtlasTrackerRights;
  mOptions: TAtlasTrackerSyncOptions;
  mChange: TAtlasTrackerWrite;
  mLocks: TAtlasIssueStateLocks;
begin
  mOptions := OptionsFor('').WithGitHub(TAtlasTrackerSyncOptions.cStateTargetProject, 'firma/3', True);
  mChange := TAtlasIssueStatus.Change(TAtlasIssueStateEntry.ForState('Erledigt'), mOptions, '',
    TAtlasTrackerWrite.CommentOnly(''));
  Assert.IsTrue(mChange.GitHub.ToProject);
  Assert.AreEqual('firma/3', mChange.GitHub.Project);
  Assert.IsFalse(mChange.GitHub.AddToProject, 'aufgenommen wird nur beim Beginnen');
  mAsked := TAskedRights.Create([TAtlasTrackerRight.LinkIssue]);
  mLocks := TAtlasIssueStateLocks.Create(mAsked, TAtlasTrackerRightAsk.ForIssue(GitHubTarget, '#7', 'anna'), mOptions);
  Assert.AreEqual('', mLocks.ReasonFor('') + mLocks.ReasonFor('x'));
end;

procedure TAtlasIssueStatusTests.AuthorOfCurrentIssue;
begin
  Assert.AreEqual('bert', TAtlasIssueStatus.AuthorOf(True, 'bert', ''), 'nicht mehr in „Meine Issues“');
  Assert.AreEqual('anna', TAtlasIssueStatus.AuthorOf(True, 'bert', 'anna'), 'neuer Stand');
  Assert.AreEqual('anna', TAtlasIssueStatus.AuthorOf(True, '', 'anna'), 'erst jetzt bekannt');
  Assert.AreEqual('anna', TAtlasIssueStatus.AuthorOf(False, 'bert', 'anna'), 'anderes Issue');
  Assert.AreEqual('', TAtlasIssueStatus.AuthorOf(False, 'bert', ''), 'anderes Issue, Melder unbekannt');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueStatusTests);

end.
