/// <summary>Tests der Klappliste „Abfrage“ mit gespeicherten Suchen (#2439).</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.QueryMenu.Tests;

interface

uses
  Vcl.Menus,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Hosting.QueryMenu;

type
  /// <summary>Gruppen, Marken und Klicks.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssuesQueryMenuTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Geprüfte Klappliste.</summary>
    FMenu: TAtlasIssuesQueryMenu;
    /// <summary>Ausgelöste Aktionen, je mit Semikolon.</summary>
    FSeen: string;
    /// <summary>Aktionen, die FSeen füllen.</summary>
    function Actions: TAtlasIssuesQueryActions;
    /// <summary>Einträge als Zeilen: „*“ gewählt, „~“ ausgegraut, Untereinträge eingerückt.</summary>
    function Shown(AParent: TMenuItem; const AIndent: string): string;
  public
    /// <summary>Deutsche Texte, leere Klappliste.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Räumt auf.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne gespeicherte Suchen keine Überschriften und kein Übernehmen.</summary>
    [Test]
    procedure OwnQueriesOnly;
    /// <summary>Gruppe „Aus YouTrack“ mit „meine“ und „geteilt“ und Trefferzahlen.</summary>
    [Test]
    procedure SavedGroupNamesOwner;
    /// <summary>Klicks nennen die Kennung, auch bei gleichem Namen.</summary>
    [Test]
    procedure ClicksNameTheKey;
    /// <summary>„Zusätzlich filtern …“ steht nur da, wo die Zeile Platz hat.</summary>
    [Test]
    procedure NarrowOnlyWithOneTracker;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.SavedQueries,
  Atlas.IDE.Tracker.Issues.Internals.Queries,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues;

/// <summary>Zwei eigene Abfragen; mit ASaved dazu eine eigene und eine geteilte Suche von YouTrack.</summary>
function ViewWith(ASaved: Boolean): TAtlasIssuesView;
begin
  Result := Default(TAtlasIssuesView);
  Result.Tracker := 'YouTrack';
  Result.Queries := TAtlasTrackerQueries.Read('[{"name": "Offen", "query": "a"}, {"name": "R&D", "query": "b"}]');
  Result.QueryCounts := TArray<Integer>.Create(12, -1);
  Result.QueryCountsExact := True;
  if ASaved then
  begin
    Result.Queries := TAtlasTrackerQueries.WithSaved(Result.Queries, TArray<TAtlasSavedQuery>.Create(
      TAtlasSavedQuery.Create('7-1', 'Offen', 'c', 'marie', True),
      TAtlasSavedQuery.Create('7-2', 'Team', 'd', '', False)), YouTrackTarget);
    Result.QueryCounts := TArray<Integer>.Create(12, -1, 0, 104);
    Result.QueryIndex := 2;
  end;
end;

{ TAtlasIssuesQueryMenuTests }

procedure TAtlasIssuesQueryMenuTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FSeen := '';
  FMenu := TAtlasIssuesQueryMenu.Create(nil, Actions);
end;

procedure TAtlasIssuesQueryMenuTests.TearDown;
begin
  // Ohne Besitzer gehört das Menü dem Test.
  FMenu.Menu.Free;
  FreeAndNil(FMenu);
  FSeen := '';
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasIssuesQueryMenuTests.Actions: TAtlasIssuesQueryActions;
begin
  Result.Select :=
    procedure(AKey: string)
    begin
      FSeen := FSeen + 'wähle ' + AKey + ';';
    end;
  Result.TakeOver :=
    procedure(AKey: string)
    begin
      FSeen := FSeen + 'übernimm ' + AKey + ';';
    end;
  Result.Narrow :=
    procedure
    begin
      FSeen := FSeen + 'filtere;';
    end;
  Result.Edit :=
    procedure
    begin
      FSeen := FSeen + 'bearbeite;';
    end;
end;

function TAtlasIssuesQueryMenuTests.Shown(AParent: TMenuItem; const AIndent: string): string;
var
  mIndex: Integer;
  mItem: TMenuItem;
begin
  Result := '';
  for mIndex := 0 to AParent.Count - 1 do
  begin
    mItem := AParent.Items[mIndex];
    Result := Result + AIndent;
    if mItem.Checked then
    begin
      Result := Result + '*';
    end;
    if not mItem.Enabled then
    begin
      Result := Result + '~';
    end;
    Result := Result + mItem.Caption + #10 + Shown(mItem, AIndent + '  ');
  end;
end;

procedure TAtlasIssuesQueryMenuTests.OwnQueriesOnly;
begin
  FMenu.Fill(ViewWith(False));
  Assert.AreEqual('*Offen (12)'#10'R&&D'#10'-'#10'Abfragen bearbeiten …'#10, Shown(FMenu.Menu.Items, ''));
end;

procedure TAtlasIssuesQueryMenuTests.SavedGroupNamesOwner;
begin
  FMenu.Fill(ViewWith(True));
  Assert.AreEqual('~Atlas'#10'Offen (12)'#10'R&&D'#10'-'#10'~Aus YouTrack'#10'*Offen (0) · meine'#10 +
    'Team (104) · geteilt'#10'-'#10'In Atlas übernehmen'#10'  Offen'#10'  Team'#10'Abfragen bearbeiten …'#10,
    Shown(FMenu.Menu.Items, ''));
  TAtlasStrings.Language := TAtlasLanguage.English;
  FMenu.Fill(ViewWith(True));
  Assert.AreEqual('From YouTrack', FMenu.Menu.Items[4].Caption);
  Assert.AreEqual('Team (104) · shared', FMenu.Menu.Items[6].Caption);
end;

procedure TAtlasIssuesQueryMenuTests.ClicksNameTheKey;
var
  mView: TAtlasIssuesView;
begin
  mView := ViewWith(True);
  FMenu.Fill(mView);
  FMenu.Menu.Items[1].Click;
  FMenu.Menu.Items[5].Click;
  FMenu.Menu.Items[8].Items[1].Click;
  FMenu.Menu.Items[9].Click;
  Assert.AreEqual('wähle Offen;wähle ' + mView.Queries[2].Key + ';übernimm ' + mView.Queries[3].Key + ';bearbeite;',
    FSeen);
end;

procedure TAtlasIssuesQueryMenuTests.NarrowOnlyWithOneTracker;
var
  mView: TAtlasIssuesView;
begin
  mView := ViewWith(False);
  mView.CanNarrow := True;
  FMenu.Fill(mView);
  Assert.AreEqual('*Offen (12)'#10'R&&D'#10'-'#10'Zusätzlich filtern …'#10'Abfragen bearbeiten …'#10,
    Shown(FMenu.Menu.Items, ''));
  FMenu.Menu.Items[3].Click;
  Assert.AreEqual('filtere;', FSeen);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssuesQueryMenuTests);

end.
