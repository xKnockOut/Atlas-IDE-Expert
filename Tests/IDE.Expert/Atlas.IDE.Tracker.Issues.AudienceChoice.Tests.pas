/// <summary>Tests der Auswahl, wer einen neuen Kommentar sieht (#2436).</summary>
unit Atlas.IDE.Tracker.Issues.AudienceChoice.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.AudienceChoice,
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
    /// <summary>Auswahl mit der Vorgabe ADefault.</summary>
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
  end;

  /// <summary>Auswahlen eines Fensters, je Tracker-Projekt eine.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasAudienceChoicesTests = class
  strict private
    /// <summary>Wofür eine neue Auswahl verlangt wurde, je mit Semikolon.</summary>
    FAsked: string;
    /// <summary>Prüfling; seine Auswahlen beginnen mit „Nur Entwicklung“, für NIX gibt es keine.</summary>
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
end;

procedure TAtlasAudienceChoiceTests.TearDown;
begin
  FAsked := nil;
end;

function TAtlasAudienceChoiceTests.Choice(const ADefault: string): IAtlasAudienceChoice;
begin
  Result := TAtlasAudienceChoice.Create(ADefault,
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

{ TAtlasAudienceChoicesTests }

class function TAtlasAudienceChoicesTests.Target(const AServer: string): TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create('youtrack', AServer, 'ATL', '');
end;

procedure TAtlasAudienceChoicesTests.Setup;
begin
  FAsked := '';
  FChoices := TAtlasAudienceChoices.Create(
    function(ATarget: TAtlasTrackerTarget; AKey: string): IAtlasAudienceChoice
    begin
      FAsked := FAsked + AKey + ';';
      Result := nil;
      if not AKey.StartsWith('NIX-') then
      begin
        Result := TAtlasAudienceChoice.Create('Nur Entwicklung', nil);
      end;
    end);
end;

procedure TAtlasAudienceChoicesTests.TearDown;
begin
  FreeAndNil(FChoices);
  FAsked := '';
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

initialization
  TDUnitX.RegisterTestFixture(TAtlasAudienceChoiceTests);
  TDUnitX.RegisterTestFixture(TAtlasAudienceChoicesTests);

end.
