/// <summary>Tests des Befehls „Offene Issues zu dieser Unit“ (#2139) mit festen Nennungen statt IDE.</summary>
unit Atlas.IDE.Tracker.Issues.Providers.MentionList.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Results.Model,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Mentions,
  Atlas.IDE.Tracker.Issues.Providers.MentionList;

type
  /// <summary>Feste Nennungen: AFileName hat die Liste List.</summary>
  TFixedMentions = class(TInterfacedObject, IAtlasIssueMentions)
  private
    FList: TAtlasMentionList;
    FShownAgain: string;
  public
    /// <inheritdoc/>
    function Stamp: Integer;
    /// <inheritdoc/>
    function Target: TAtlasTrackerTarget;
    /// <inheritdoc/>
    function KeysAt(const AFileName, ALine: string): TArray<string>;
    /// <inheritdoc/>
    function BarOf(const AFileName: string; out ABar: TAtlasMentionBar): Boolean;
    /// <inheritdoc/>
    procedure SetHidden(const AFileName: string; AHidden: Boolean);
    /// <inheritdoc/>
    function ListOf(const AFileName: string): TAtlasMentionList;
    /// <inheritdoc/>
    function LineOf(const AText: string; const AMention: TAtlasIssueMention): Integer;
    /// <inheritdoc/>
    procedure Expire;
    /// <summary>Antwort von ListOf.</summary>
    property List: TAtlasMentionList read FList write FList;
    /// <summary>Zuletzt wieder eingeblendete Datei.</summary>
    property ShownAgain: string read FShownAgain;
  end;

  /// <summary>Zeilen, Klicks und die wartende Liste.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeMentionListTests = class
  private
    /// <summary>Feste Nennungen; nil = abgeschaltet.</summary>
    FMentions: TFixedMentions;
    /// <summary>Hält FMentions.</summary>
    FHold: IAtlasIssueMentions;
    /// <summary>Geprüfter Befehl.</summary>
    FCommand: TAtlasIdeMentionList;
    /// <summary>Zuletzt gezeigte Liste.</summary>
    FTitle: string;
    /// <summary>Ihre Nummer.</summary>
    FNumber: Integer;
    /// <summary>Ihre Zeilen.</summary>
    FIssues: TArray<TAtlasResultIssue>;
    /// <summary>Nummer der Liste, die das Ergebnisfenster gerade zeigt; 0 = etwas anderes.</summary>
    FVisible: Integer;
    /// <summary>Wie oft das Ergebnisfenster nach vorn kam.</summary>
    FPresented: Integer;
    /// <summary>Was Vorschau und Editor gezeigt haben.</summary>
    FOpened: string;
    /// <summary>Merkt die Liste, die jetzt im Ergebnisfenster steht.</summary>
    procedure Take(const ATitle: string; AList: Integer; const AIssues: TArray<TAtlasResultIssue>);
    /// <summary>Hooks, die sich Aufrufe merken.</summary>
    function Hooks: TAtlasMentionListHooks;
  public
    /// <summary>Befehl mit zwei Issues und drei Stellen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt alles frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Jede Zeile trägt ihre Nummer, die Stellen zählen über alle Issues.</summary>
    [Test]
    procedure ShowsRowsWithPlaces;
    /// <summary>Klick zeigt das Issue, Doppelklick die Stelle; fremde Listen und Nummern bewirken nichts.</summary>
    [Test]
    procedure OpensIssueAndPlace;
    /// <summary>Eine wartende Liste kommt einmal wieder, wenn sie fertig ist.</summary>
    [Test]
    procedure WaitingListComesBackOnce;
    /// <summary>Die fertige Liste ersetzt die wartende an Ort und Stelle, das Fenster kommt nicht nach vorn.</summary>
    [Test]
    procedure WaitingListIsFilledInPlace;
    /// <summary>Zeigt das Fenster inzwischen etwas anderes, bleibt es dabei, auch bei weiteren Meldungen.</summary>
    [Test]
    procedure WaitingListLeavesOtherContent;
    /// <summary>Abgeschaltet: keine Liste, kein Sprung.</summary>
    [Test]
    procedure SwitchedOff;
  end;

implementation

uses
  System.SysUtils;

{ TFixedMentions }

function TFixedMentions.Stamp: Integer;
begin
  Result := 1;
end;

function TFixedMentions.Target: TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, 'https://github.com', 'beispiel/Shop', '');
end;

function TFixedMentions.KeysAt(const AFileName, ALine: string): TArray<string>;
begin
  Result := nil;
end;

function TFixedMentions.BarOf(const AFileName: string; out ABar: TAtlasMentionBar): Boolean;
begin
  ABar := Default(TAtlasMentionBar);
  Result := False;
end;

procedure TFixedMentions.SetHidden(const AFileName: string; AHidden: Boolean);
begin
  if not AHidden then
  begin
    FShownAgain := AFileName;
  end;
end;

function TFixedMentions.ListOf(const AFileName: string): TAtlasMentionList;
begin
  Result := FList;
end;

function TFixedMentions.LineOf(const AText: string; const AMention: TAtlasIssueMention): Integer;
begin
  Result := Length(AText) + AMention.Line;
end;

procedure TFixedMentions.Expire;
begin
  FShownAgain := '';
end;

{ TAtlasIdeMentionListTests }

/// <summary>Zeile AKey mit je einer Stelle für ALines.</summary>
function Row(const AKey: string; const ALines: array of Integer): TAtlasMentionRow;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasMentionRow);
  Result.Key := AKey;
  Result.Text := AKey + ' Titel';
  SetLength(Result.Places, Length(ALines));
  for mIndex := 0 to High(ALines) do
  begin
    Result.Places[mIndex].Text := 'Zeile ' + IntToStr(ALines[mIndex]);
    Result.Places[mIndex].Mention.Line := ALines[mIndex];
  end;
end;

/// <summary>Liste ATitle mit ARows.</summary>
function ListWith(const ATitle: string; const ARows: TArray<TAtlasMentionRow>; AWaiting: Boolean): TAtlasMentionList;
begin
  Result := Default(TAtlasMentionList);
  Result.Title := ATitle;
  Result.Rows := ARows;
  Result.Waiting := AWaiting;
end;

procedure TAtlasIdeMentionListTests.Take(const ATitle: string; AList: Integer;
  const AIssues: TArray<TAtlasResultIssue>);
begin
  FTitle := ATitle;
  FNumber := AList;
  FVisible := AList;
  FIssues := AIssues;
end;

function TAtlasIdeMentionListTests.Hooks: TAtlasMentionListHooks;
begin
  Result := Default(TAtlasMentionListHooks);
  Result.Mentions :=
    function: IAtlasIssueMentions
    begin
      Result := FHold;
    end;
  Result.ShowList :=
    procedure(const ATitle: string; AList: Integer; const AIssues: TArray<TAtlasResultIssue>)
    begin
      Inc(FPresented);
      Take(ATitle, AList, AIssues);
    end;
  Result.FillList :=
    procedure(const ATitle: string; AList: Integer; const AIssues: TArray<TAtlasResultIssue>)
    begin
      Take(ATitle, AList, AIssues);
    end;
  Result.IsShown :=
    function(AList: Integer): Boolean
    begin
      Result := AList = FVisible;
    end;
  Result.ShowIssue :=
    procedure(ATarget: TAtlasTrackerTarget; AKey: string)
    begin
      FOpened := ATarget.Project + AKey;
    end;
  Result.TextOf :=
    function(AFileName: string): string
    begin
      Result := '12345';
    end;
  Result.GoToLine :=
    procedure(AFileName: string; ALine: Integer)
    begin
      FOpened := AFileName + ':' + IntToStr(ALine);
    end;
end;

procedure TAtlasIdeMentionListTests.Setup;
begin
  FMentions := TFixedMentions.Create;
  FHold := FMentions;
  FMentions.List := ListWith('Zwei', TArray<TAtlasMentionRow>.Create(Row('#7', [10, 20]), Row('#8', [30])), False);
  FCommand := TAtlasIdeMentionList.Create(Hooks);
  FTitle := '';
  FOpened := '';
  FNumber := 0;
  FVisible := 0;
  FPresented := 0;
end;

procedure TAtlasIdeMentionListTests.TearDown;
begin
  FreeAndNil(FCommand);
  FHold := nil;
  FMentions := nil;
  FIssues := nil;
  FTitle := '';
  FOpened := '';
end;

procedure TAtlasIdeMentionListTests.ShowsRowsWithPlaces;
begin
  FCommand.Show('C:/P/Shop.Kasse.pas');
  Assert.AreEqual('Zwei', FTitle);
  Assert.IsTrue(FNumber < 0, 'negativ: nicht die Liste der Zeilenhistorie');
  Assert.AreEqual('#8 Titel', FIssues[1].Text);
  Assert.AreEqual(1, FIssues[1].Id);
  Assert.AreEqual('Zeile 20', FIssues[0].Commits[1].Text);
  Assert.AreEqual(1, FIssues[0].Commits[1].Id);
  Assert.AreEqual(2, FIssues[1].Commits[0].Id);
  Assert.AreEqual('C:/P/Shop.Kasse.pas', FMentions.ShownAgain, 'Leiste wieder da');
end;

procedure TAtlasIdeMentionListTests.OpensIssueAndPlace;
begin
  FCommand.Show('C:/P/Shop.Kasse.pas');
  FCommand.IssueOpen(FNumber, 1);
  Assert.AreEqual('beispiel/Shop#8', FOpened);
  FCommand.PlaceOpen(FNumber, 2);
  Assert.AreEqual('C:/P/Shop.Kasse.pas:35', FOpened);
  FOpened := '';
  FCommand.IssueOpen(FNumber - 1, 0);
  FCommand.IssueOpen(FNumber, 2);
  FCommand.IssueOpen(FNumber, -1);
  FCommand.PlaceOpen(FNumber - 1, 0);
  FCommand.PlaceOpen(FNumber, 3);
  FCommand.PlaceOpen(FNumber, -1);
  Assert.AreEqual('', FOpened);
end;

procedure TAtlasIdeMentionListTests.WaitingListComesBackOnce;
var
  mFirst: Integer;
begin
  FMentions.List := ListWith('Wartet', nil, True);
  FCommand.Show('C:/P/Shop.Kasse.pas');
  mFirst := FNumber;
  FCommand.Refresh;
  Assert.AreEqual(mFirst, FNumber, 'noch nicht fertig');
  FMentions.List := ListWith('Fertig', TArray<TAtlasMentionRow>.Create(Row('#7', [1])), False);
  FCommand.Refresh;
  Assert.AreEqual('Fertig', FTitle);
  Assert.AreNotEqual(mFirst, FNumber, 'neue Liste');
  mFirst := FNumber;
  FCommand.Refresh;
  Assert.AreEqual(mFirst, FNumber, 'nur einmal');
end;

procedure TAtlasIdeMentionListTests.WaitingListIsFilledInPlace;
begin
  FMentions.List := ListWith('Wartet', nil, True);
  FCommand.Show('C:/P/Shop.Kasse.pas');
  FMentions.List := ListWith('Fertig', TArray<TAtlasMentionRow>.Create(Row('#7', [1])), False);
  FCommand.Refresh;
  Assert.AreEqual('Fertig', FTitle);
  Assert.AreEqual(1, FPresented, 'nur der Befehl holt das Fenster nach vorn');
  FCommand.IssueOpen(FNumber, 0);
  Assert.AreEqual('beispiel/Shop#7', FOpened, 'Klick auf die nachgetragene Liste');
end;

procedure TAtlasIdeMentionListTests.WaitingListLeavesOtherContent;
begin
  FMentions.List := ListWith('Wartet', nil, True);
  FCommand.Show('C:/P/Shop.Kasse.pas');
  FVisible := 0;
  FMentions.List := ListWith('Fertig', TArray<TAtlasMentionRow>.Create(Row('#7', [1])), False);
  FCommand.Refresh;
  Assert.AreEqual('Wartet', FTitle, 'fremde Liste bleibt stehen');
  FVisible := FNumber;
  FCommand.Refresh;
  Assert.AreEqual('Wartet', FTitle, 'wartet nicht mehr');
end;

procedure TAtlasIdeMentionListTests.SwitchedOff;
begin
  FCommand.Show('C:/P/Shop.Kasse.pas');
  FHold := nil;
  FMentions := nil;
  FTitle := '';
  FCommand.Show('C:/P/Shop.Lager.pas');
  FCommand.PlaceOpen(FNumber, 0);
  Assert.AreEqual('', FTitle);
  Assert.AreEqual('', FOpened);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeMentionListTests);

end.
