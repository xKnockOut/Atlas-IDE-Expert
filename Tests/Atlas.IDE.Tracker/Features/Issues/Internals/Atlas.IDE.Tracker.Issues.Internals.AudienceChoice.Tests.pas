/// <summary>Tests der Auswahl, wer einen neuen Kommentar sieht (#2436).</summary>
unit Atlas.IDE.Tracker.Issues.Internals.AudienceChoice.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Internals.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.Visibility;

type
  /// <summary>Zeilen, Vorgabe, Wahl und Nachladen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasAudienceChoiceTests = class
  strict private
    /// <summary>Offene Anfrage nach den Gruppen; nil, solange keine lief.</summary>
    FAsked: TAtlasCommentGroupsDone;
    /// <summary>Zahl der Anfragen.</summary>
    FReads: Integer;
    /// <summary>Zahl der Meldungen an das Steuerelement.</summary>
    FChanges: Integer;
    /// <summary>Vorgabe des Projekts.</summary>
    FDefault: string;
    /// <summary>Auswahl mit der Vorgabe ADefault; FDefault ändert sie später.</summary>
    function Choice(const ADefault: string): IAtlasAudienceChoice;
    /// <summary>AChoice zeigen: liest die Gruppen und zählt die Meldungen.</summary>
    procedure Show(const AChoice: IAtlasAudienceChoice);
    /// <summary>Namen der Zeilen, für alle als „*“.</summary>
    class function Names(const AChoice: IAtlasAudienceChoice): string; static;
    /// <summary>Gruppen „Team B“ und „Nur Entwicklung“ mit Kennung.</summary>
    class function Groups: TArray<TAtlasCommentGroup>; static;
  public
    /// <summary>Nichts gefragt.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt die offene Anfrage frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Vorgabe ist „Für alle“ gewählt und die einzige Zeile.</summary>
    [Test]
    procedure StartsWithEveryone;
    /// <summary>Die Vorgabe ist gewählt, noch bevor die Gruppen gelesen sind.</summary>
    [Test]
    procedure DefaultIsChosen;
    /// <summary>Gelesene Gruppen stehen nach Namen; die Vorgabe bekommt ihre Kennung und bleibt gewählt.</summary>
    [Test]
    procedure LoadedGroupsAreSorted;
    /// <summary>„Für alle“ trotz Vorgabe ist eine ausdrückliche Wahl.</summary>
    [Test]
    procedure EveryoneAgainstDefault;
    /// <summary>Die Wahl bleibt, wenn sich durch weitere Gruppen die Zeilen verschieben.</summary>
    [Test]
    procedure ChoiceSurvivesNewRows;
    /// <summary>Dieselbe Gruppe steht nur einmal da, namenlose gar nicht.</summary>
    [Test]
    procedure RowsAreUnique;
    /// <summary>Gelesen wird einmal, auch wenn das Feld neu gebunden wird.</summary>
    [Test]
    procedure ReadsOnce;
    /// <summary>Nach Unwatch erfährt das Steuerelement nichts mehr, die Gruppen kommen trotzdem an.</summary>
    [Test]
    procedure SilentAfterUnwatch;
    /// <summary>Nennt der Tracker keine Gruppen, sagt die Auswahl das; ein Fehler ist etwas anderes.</summary>
    [Test]
    procedure TellsMissingGroups;
    /// <summary>Eine Zeile außerhalb der Liste ändert nichts.</summary>
    [Test]
    procedure IgnoresForeignRow;
    /// <summary>Ohne eigene Wahl folgt die Auswahl der geänderten Vorgabe und meldet es; die alte Vorgabe ist weg.
    /// </summary>
    [Test]
    procedure FollowsTheDefault;
    /// <summary>Eine eigene Wahl bleibt bei geänderter Vorgabe, auch wenn sie der alten entspricht.</summary>
    [Test]
    procedure OwnChoiceStays;
    /// <summary>Reset vergisst die eigene Wahl, meldet es und nimmt die Vorgabe von jetzt.</summary>
    [Test]
    procedure ResetTakesTheDefault;
    /// <summary>Nach einem Fehler liest dieselbe Auswahl beim nächsten Binden erneut.</summary>
    [Test]
    procedure ReadsAgainAfterAnError;
    /// <summary>„Aktualisieren“ liest fehlende Gruppen, aber nicht neben einer laufenden Abfrage, nicht ein zweites Mal
    /// und nicht ohne Feld.</summary>
    [Test]
    procedure ReloadReadsMissingGroups;
    /// <summary>Anderer Zugang: Gruppen des alten verschwinden, die des neuen werden gelesen, die Wahl
    /// bleibt.</summary>
    [Test]
    procedure OtherAccessDropsGroups;
    /// <summary>Die Gruppe eines Entwurfs gilt bis Release, danach wieder die Wahl von davor bzw. ohne sie die Vorgabe;
    /// eine neue Wahl des Benutzers bleibt.</summary>
    [Test]
    procedure GroupOfDraftIsHeld;
    /// <summary>Ein Entwurf ohne Gruppe ändert nichts, auch nicht für alle gegen eine Vorgabe.</summary>
    [Test]
    procedure DraftWithoutGroupChangesNothing;
    /// <summary>Anderer Zugang ohne Feld: Gelesen wird erst beim nächsten Binden.</summary>
    [Test]
    procedure OtherAccessWithoutField;
    /// <summary>Die Antwort einer Abfrage mit dem alten Zugang zählt nicht mehr.</summary>
    [Test]
    procedure OldAnswerIsIgnored;
  end;

  /// <summary>Auswahlen eines Fensters, je Tracker-Projekt eine.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasAudienceChoicesTests = class
  strict private
    /// <summary>Wofür eine neue Auswahl verlangt wurde, je mit Semikolon.</summary>
    FAsked: string;
    /// <summary>Vorgabe aller Projekte, anfangs „Nur Entwicklung“.</summary>
    FDefault: string;
    /// <summary>Prüfling; seine Auswahlen beginnen mit FDefault, für NIX gibt es keine.</summary>
    FChoices: TAtlasAudienceChoices;
    /// <summary>Projekt ATL beim YouTrack AServer.</summary>
    class function Target(const AServer: string): TAtlasTrackerTarget; static;
  public
    /// <summary>Noch keine Auswahl.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt die Auswahlen frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Issues eines Projekts teilen sich die Auswahl, ein anderes Projekt oder ein anderer Server hat eine
    /// eigene.</summary>
    [Test]
    procedure OnePerProject;
    /// <summary>Nach Clear gilt wieder die Vorgabe des Projekts.</summary>
    [Test]
    procedure ClearStartsAgain;
    /// <summary>Kennt der Tracker keine Sichtbarkeit oder fehlt der Zugang, gibt es keine Auswahl, und der Kommentar
    /// geht wie im Projekt vorgegeben hinaus.</summary>
    [Test]
    procedure WithoutVisibility;
    /// <summary>FollowDefaults erreicht jede gemerkte Auswahl, nicht nur die gezeigte.</summary>
    [Test]
    procedure AllFollowTheDefault;
    /// <summary>Reset vergisst die Wahl in allen Auswahlen außer der genannten; die Objekte bleiben.</summary>
    [Test]
    procedure ResetKeepsOne;
  end;

implementation

uses
  System.SysUtils;

const
  /// <summary>Vorgabe der Tests.</summary>
  cInternal = 'Nur Entwicklung';

{ TAtlasAudienceChoiceTests }

procedure TAtlasAudienceChoiceTests.Setup;
begin
  FAsked := nil;
  FReads := 0;
  FChanges := 0;
  FDefault := '';
end;

procedure TAtlasAudienceChoiceTests.TearDown;
begin
  FAsked := nil;
  FDefault := '';
end;

function TAtlasAudienceChoiceTests.Choice(const ADefault: string): IAtlasAudienceChoice;
begin
  FDefault := ADefault;
  Result := TAtlasAudienceChoice.Create(
    function: string
    begin
      Result := FDefault;
    end,
    procedure(const ADone: TAtlasCommentGroupsDone)
    begin
      Inc(FReads);
      FAsked := ADone;
    end);
end;

procedure TAtlasAudienceChoiceTests.Show(const AChoice: IAtlasAudienceChoice);
begin
  AChoice.Watch(
    procedure
    begin
      Inc(FChanges);
    end);
end;

class function TAtlasAudienceChoiceTests.Names(const AChoice: IAtlasAudienceChoice): string;
var
  mGroup: TAtlasCommentGroup;
begin
  Result := '';
  for mGroup in AChoice.Rows do
  begin
    if mGroup.IsEmpty then
    begin
      Result := Result + '*';
    end
    else
    begin
      Result := Result + '|' + mGroup.Name + '=' + mGroup.Id;
    end;
  end;
end;

class function TAtlasAudienceChoiceTests.Groups: TArray<TAtlasCommentGroup>;
begin
  Result := TArray<TAtlasCommentGroup>.Create(TAtlasCommentGroup.Create('3-2', 'Team B'),
    TAtlasCommentGroup.Create('3-1', cInternal));
end;

procedure TAtlasAudienceChoiceTests.StartsWithEveryone;
var
  mChoice: IAtlasAudienceChoice;
begin
  mChoice := Choice('');
  Assert.AreEqual('*', Names(mChoice));
  Assert.AreEqual(0, mChoice.Selected);
  Assert.IsTrue(mChoice.Audience.Chosen, 'gesendet wird, was gezeigt wird');
  Assert.IsFalse(mChoice.Audience.Limited);
  Assert.AreEqual(0, FReads, 'gelesen wird erst, wenn ein Feld die Auswahl zeigt');
end;

procedure TAtlasAudienceChoiceTests.DefaultIsChosen;
var
  mChoice: IAtlasAudienceChoice;
begin
  mChoice := Choice(cInternal);
  Assert.AreEqual('*|Nur Entwicklung=', Names(mChoice));
  Assert.AreEqual(1, mChoice.Selected);
  Assert.IsTrue(mChoice.Audience.Limited);
  Assert.AreEqual(cInternal, mChoice.Audience.Group.Name);
end;

procedure TAtlasAudienceChoiceTests.LoadedGroupsAreSorted;
var
  mChoice: IAtlasAudienceChoice;
begin
  mChoice := Choice(cInternal);
  Show(mChoice);
  Assert.AreEqual(0, FChanges);
  FAsked(True, Groups);
  Assert.AreEqual(1, FChanges);
  Assert.AreEqual('*|Nur Entwicklung=3-1|Team B=3-2', Names(mChoice));
  Assert.AreEqual(1, mChoice.Selected);
  Assert.AreEqual('3-1', mChoice.Audience.Group.Id);
end;

procedure TAtlasAudienceChoiceTests.EveryoneAgainstDefault;
var
  mChoice: IAtlasAudienceChoice;
begin
  mChoice := Choice(cInternal);
  mChoice.Select(0);
  Assert.AreEqual(0, mChoice.Selected);
  Assert.IsTrue(mChoice.Audience.Chosen);
  Assert.IsFalse(mChoice.Audience.Limited);
end;

procedure TAtlasAudienceChoiceTests.ChoiceSurvivesNewRows;
var
  mChoice: IAtlasAudienceChoice;
begin
  mChoice := Choice('');
  mChoice.Offer(TArray<TAtlasCommentGroup>.Create(TAtlasCommentGroup.Create('3-2', 'Team B')));
  mChoice.Select(1);
  Show(mChoice);
  FAsked(True, Groups);
  Assert.AreEqual(2, mChoice.Selected);
  Assert.AreEqual('3-2', mChoice.Audience.Group.Id);
end;

procedure TAtlasAudienceChoiceTests.RowsAreUnique;
var
  mChoice: IAtlasAudienceChoice;
begin
  mChoice := Choice('nur entwicklung');
  mChoice.Offer(Groups + Groups + [TAtlasCommentGroup.Create('3-9', '')]);
  Assert.AreEqual('*|Nur Entwicklung=3-1|Team B=3-2', Names(mChoice));
end;

procedure TAtlasAudienceChoiceTests.ReadsOnce;
var
  mChoice: IAtlasAudienceChoice;
begin
  mChoice := Choice('');
  Show(mChoice);
  Show(mChoice);
  FAsked(True, Groups);
  Show(mChoice);
  Assert.AreEqual(1, FReads);
  Assert.AreEqual(1, FChanges, 'der neue Aufruf ersetzt den vorigen');
end;

procedure TAtlasAudienceChoiceTests.SilentAfterUnwatch;
var
  mChoice: IAtlasAudienceChoice;
begin
  mChoice := Choice('');
  Show(mChoice);
  mChoice.Unwatch;
  FAsked(True, Groups);
  Assert.AreEqual(0, FChanges);
  Assert.AreEqual(3, Integer(Length(mChoice.Rows)));
end;

procedure TAtlasAudienceChoiceTests.TellsMissingGroups;
var
  mChoice: IAtlasAudienceChoice;
begin
  mChoice := Choice('');
  Assert.IsFalse(mChoice.NoGroups, 'noch nicht gelesen');
  Show(mChoice);
  FAsked(True, nil);
  Assert.IsTrue(mChoice.NoGroups);
  mChoice := Choice('');
  Show(mChoice);
  FAsked(False, nil);
  Assert.IsFalse(mChoice.NoGroups, 'Fehler');
end;

procedure TAtlasAudienceChoiceTests.IgnoresForeignRow;
var
  mChoice: IAtlasAudienceChoice;
begin
  mChoice := Choice(cInternal);
  mChoice.Select(2);
  mChoice.Select(-1);
  Assert.AreEqual(1, mChoice.Selected);
end;

procedure TAtlasAudienceChoiceTests.FollowsTheDefault;
var
  mChoice: IAtlasAudienceChoice;
begin
  mChoice := Choice('');
  Show(mChoice);
  FAsked(True, Groups);
  FChanges := 0;
  FDefault := cInternal;
  mChoice.FollowDefault;
  Assert.AreEqual(cInternal, mChoice.Audience.Group.Name);
  Assert.AreEqual('3-1', mChoice.Audience.Group.Id, 'mit der gelesenen Kennung');
  Assert.AreEqual(1, FChanges, 'die Klappliste erfährt es');
  mChoice.FollowDefault;
  Assert.AreEqual(1, FChanges, 'unverändert');
  FDefault := 'Team A';
  mChoice.FollowDefault;
  FDefault := '';
  mChoice.FollowDefault;
  Assert.IsFalse(mChoice.Audience.Limited);
  Assert.AreEqual('*|Nur Entwicklung=3-1|Team B=3-2', Names(mChoice), 'die alte Vorgabe steht nicht mehr da');
end;

procedure TAtlasAudienceChoiceTests.OwnChoiceStays;
var
  mChoice: IAtlasAudienceChoice;
begin
  mChoice := Choice(cInternal);
  mChoice.Select(0);
  FDefault := 'Team B';
  mChoice.FollowDefault;
  Assert.IsFalse(mChoice.Audience.Limited, 'für alle gewählt');
  Assert.AreEqual('*|Team B=', Names(mChoice), 'die neue Vorgabe steht zur Wahl');
  mChoice := Choice(cInternal);
  mChoice.Select(1);
  FDefault := 'Team B';
  mChoice.FollowDefault;
  Assert.AreEqual(cInternal, mChoice.Audience.Group.Name, 'ausdrücklich gewählt, was die alte Vorgabe war');
end;

procedure TAtlasAudienceChoiceTests.ResetTakesTheDefault;
var
  mChoice: IAtlasAudienceChoice;
begin
  mChoice := Choice(cInternal);
  Show(mChoice);
  mChoice.Select(0);
  mChoice.Reset;
  Assert.AreEqual(cInternal, mChoice.Audience.Group.Name);
  Assert.AreEqual(1, FChanges, 'die Klappliste erfährt es');
  mChoice.Select(0);
  FDefault := 'Team B';
  mChoice.Reset;
  Assert.AreEqual('Team B', mChoice.Audience.Group.Name, 'die Vorgabe von jetzt');
  FDefault := '';
  mChoice.FollowDefault;
  Assert.IsFalse(mChoice.Audience.Limited, 'folgt wieder der Vorgabe');
end;

procedure TAtlasAudienceChoiceTests.ReadsAgainAfterAnError;
var
  mChoice: IAtlasAudienceChoice;
begin
  mChoice := Choice('');
  Show(mChoice);
  FAsked(False, nil);
  Show(mChoice);
  Assert.AreEqual(2, FReads);
  FAsked(True, Groups);
  Assert.AreEqual(3, Integer(Length(mChoice.Rows)));
  Show(mChoice);
  Assert.AreEqual(2, FReads, 'jetzt sind sie da');
end;

procedure TAtlasAudienceChoiceTests.ReloadReadsMissingGroups;
var
  mChoice: IAtlasAudienceChoice;
begin
  mChoice := Choice('');
  mChoice.Reload;
  Assert.AreEqual(0, FReads, 'kein Feld zeigt sie');
  Show(mChoice);
  mChoice.Reload;
  Assert.AreEqual(1, FReads, 'die Abfrage läuft noch');
  FAsked(False, nil);
  mChoice.Reload;
  Assert.AreEqual(2, FReads, 'nach dem Fehler');
  FAsked(True, Groups);
  mChoice.Reload;
  Assert.AreEqual(2, FReads, 'schon gelesen');
end;

procedure TAtlasAudienceChoiceTests.OtherAccessDropsGroups;
var
  mChoice: IAtlasAudienceChoice;
begin
  mChoice := Choice(cInternal);
  Show(mChoice);
  FAsked(True, Groups + [TAtlasCommentGroup.Create('3-3', 'Team C')]);
  mChoice.Select(2);
  FChanges := 0;
  mChoice.AccessChanged;
  Assert.AreEqual(2, FReads);
  Assert.AreEqual(1, FChanges, 'die Klappliste erfährt es');
  Assert.AreEqual('*|Nur Entwicklung=|Team B=3-2', Names(mChoice), 'nur Vorgabe und Wahl bleiben');
  Assert.AreEqual('Team B', mChoice.Audience.Group.Name);
  FAsked(True, nil);
  Assert.IsTrue(mChoice.NoGroups);
  mChoice.AccessChanged;
  Assert.IsFalse(mChoice.NoGroups, 'noch nicht gelesen');
end;

procedure TAtlasAudienceChoiceTests.GroupOfDraftIsHeld;
var
  mChoice: IAtlasAudienceChoice;
begin
  mChoice := Choice(cInternal);
  Show(mChoice);
  mChoice.HoldGroup(TAtlasCommentGroup.Create('3-2', 'Team B'));
  Assert.AreEqual('Team B', mChoice.Audience.Group.Name, 'auch ohne dass die Gruppen gelesen sind');
  Assert.IsTrue(FChanges > 0, 'das Feld zeigt es');
  mChoice.Release;
  Assert.AreEqual(cInternal, mChoice.Audience.Group.Name, 'ohne eigene Wahl die Vorgabe');
  mChoice.Select(0);
  mChoice.HoldGroup(TAtlasCommentGroup.Create('3-2', 'Team B'));
  mChoice.HoldGroup(TAtlasCommentGroup.Create('3-2', 'Team B'));
  mChoice.Release;
  Assert.IsFalse(mChoice.Audience.Limited, 'die Wahl von davor');
  mChoice.HoldGroup(TAtlasCommentGroup.Create('3-2', 'Team B'));
  mChoice.Select(1);
  mChoice.Release;
  Assert.AreEqual(cInternal, mChoice.Audience.Group.Name, 'neu gewählt');
  mChoice.HoldGroup(TAtlasCommentGroup.Create('3-2', 'Team B'));
  mChoice.Hold;
  mChoice.Release;
  Assert.AreEqual(cInternal, mChoice.Audience.Group.Name, 'nach Hold die Vorgabe');
end;

procedure TAtlasAudienceChoiceTests.DraftWithoutGroupChangesNothing;
var
  mChoice: IAtlasAudienceChoice;
begin
  mChoice := Choice(cInternal);
  mChoice.HoldGroup(Default(TAtlasCommentGroup));
  Assert.AreEqual(cInternal, mChoice.Audience.Group.Name);
  mChoice.Select(0);
  mChoice.HoldGroup(Default(TAtlasCommentGroup));
  mChoice.Release;
  Assert.IsFalse(mChoice.Audience.Limited, 'die eigene Wahl bleibt');
end;

procedure TAtlasAudienceChoiceTests.OtherAccessWithoutField;
var
  mChoice: IAtlasAudienceChoice;
begin
  mChoice := Choice('');
  Show(mChoice);
  FAsked(True, Groups);
  mChoice.Unwatch;
  mChoice.AccessChanged;
  Assert.AreEqual(1, FReads, 'niemand zeigt sie');
  Assert.AreEqual('*', Names(mChoice));
  Show(mChoice);
  Assert.AreEqual(2, FReads);
end;

procedure TAtlasAudienceChoiceTests.OldAnswerIsIgnored;
var
  mChoice: IAtlasAudienceChoice;
  mOld: TAtlasCommentGroupsDone;
begin
  mChoice := Choice('');
  Show(mChoice);
  mOld := FAsked;
  mChoice.AccessChanged;
  Assert.AreEqual(2, FReads, 'mit dem neuen Zugang, ohne auf den alten zu warten');
  mOld(True, Groups);
  Assert.AreEqual('*', Names(mChoice), 'Antwort des alten Zugangs');
  mChoice.Reload;
  Assert.AreEqual(2, FReads, 'die Abfrage mit dem neuen Zugang läuft noch');
  FAsked(True, TArray<TAtlasCommentGroup>.Create(TAtlasCommentGroup.Create('3-3', 'Team C')));
  Assert.AreEqual('*|Team C=3-3', Names(mChoice));
end;

{ TAtlasAudienceChoicesTests }

class function TAtlasAudienceChoicesTests.Target(const AServer: string): TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create('youtrack', AServer, 'ATL', '');
end;

procedure TAtlasAudienceChoicesTests.Setup;
begin
  FAsked := '';
  FDefault := cInternal;
  FChoices := TAtlasAudienceChoices.Create(
    function(ATarget: TAtlasTrackerTarget; AKey: string): IAtlasAudienceChoice
    begin
      FAsked := FAsked + AKey + ';';
      Result := nil;
      if not AKey.StartsWith('NIX-') then
      begin
        Result := TAtlasAudienceChoice.Create(
          function: string
          begin
            Result := FDefault;
          end, nil);
      end;
    end);
end;

procedure TAtlasAudienceChoicesTests.TearDown;
begin
  FreeAndNil(FChoices);
  FAsked := '';
  FDefault := '';
end;

procedure TAtlasAudienceChoicesTests.OnePerProject;
var
  mFirst: IAtlasAudienceChoice;
begin
  mFirst := FChoices.Choice(Target('https://yt.local'), 'ATL-1');
  mFirst.Select(0);
  Assert.IsTrue(mFirst = FChoices.Choice(Target('https://yt.local'), 'atl-2'), 'gleiches Projekt');
  Assert.IsFalse(mFirst = FChoices.Choice(Target('https://yt.local'), 'KASSE-1'), 'anderes Projekt');
  Assert.IsFalse(mFirst = FChoices.Choice(Target('https://anderer.local'), 'ATL-1'), 'anderer Server');
  Assert.AreEqual('ATL-1;KASSE-1;ATL-1;', FAsked);
  Assert.IsFalse(TAtlasAudienceChoices.AudienceOf(FChoices.Choice(Target('https://yt.local'), 'ATL-3')).Limited,
    'die Wahl bleibt');
end;

procedure TAtlasAudienceChoicesTests.ClearStartsAgain;
var
  mAudience: TAtlasCommentAudience;
begin
  FChoices.Choice(Target('https://yt.local'), 'ATL-1').Select(0);
  FChoices.Clear;
  mAudience := TAtlasAudienceChoices.AudienceOf(FChoices.Choice(Target('https://yt.local'), 'ATL-1'));
  Assert.AreEqual('Nur Entwicklung', mAudience.Group.Name);
end;

procedure TAtlasAudienceChoicesTests.WithoutVisibility;
var
  mNone: TAtlasAudienceChoices;
begin
  Assert.IsTrue(FChoices.Choice(Target('https://yt.local'), 'NIX-1') = nil);
  Assert.IsTrue(FChoices.Choice(Target('https://yt.local'), 'NIX-1') = nil, 'auch beim zweiten Mal');
  Assert.AreEqual('NIX-1;NIX-1;', FAsked, 'keine Auswahl wird nicht gemerkt');
  Assert.IsFalse(TAtlasAudienceChoices.AudienceOf(nil).Chosen, 'wie im Projekt vorgegeben');
  mNone := TAtlasAudienceChoices.Create(nil);
  try
    Assert.IsTrue(mNone.Choice(Target('https://yt.local'), 'ATL-1') = nil, 'kein Zugang');
  finally
    mNone.Free;
  end;
end;

procedure TAtlasAudienceChoicesTests.AllFollowTheDefault;
var
  mFirst, mSecond: IAtlasAudienceChoice;
begin
  mFirst := FChoices.Choice(Target('https://yt.local'), 'ATL-1');
  mSecond := FChoices.Choice(Target('https://yt.local'), 'KASSE-1');
  mSecond.Select(0);
  FDefault := 'Team B';
  FChoices.FollowDefaults;
  Assert.AreEqual('Team B', mFirst.Audience.Group.Name);
  Assert.IsFalse(mSecond.Audience.Limited, 'eigene Wahl');
end;

procedure TAtlasAudienceChoicesTests.ResetKeepsOne;
var
  mFirst, mSecond: IAtlasAudienceChoice;
begin
  mFirst := FChoices.Choice(Target('https://yt.local'), 'ATL-1');
  mSecond := FChoices.Choice(Target('https://yt.local'), 'KASSE-1');
  mFirst.Select(0);
  mSecond.Select(0);
  FChoices.Reset(mFirst);
  Assert.IsFalse(mFirst.Audience.Limited, 'die genannte bleibt');
  Assert.IsTrue(mSecond.Audience.Limited);
  Assert.IsTrue(mSecond = FChoices.Choice(Target('https://yt.local'), 'KASSE-1'), 'dasselbe Objekt');
  FChoices.Reset(nil);
  Assert.IsTrue(mFirst.Audience.Limited, 'alle');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasAudienceChoiceTests);
  TDUnitX.RegisterTestFixture(TAtlasAudienceChoicesTests);

end.
