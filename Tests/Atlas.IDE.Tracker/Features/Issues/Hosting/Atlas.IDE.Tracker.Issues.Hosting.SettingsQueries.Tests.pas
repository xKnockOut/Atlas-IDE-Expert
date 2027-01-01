/// <summary>Tests des Felds „Abfrage“ unter der Tabelle Abfragen (#2438) auf einer einfachen Seite.</summary>
/// <remarks>
/// Die Tabelle selbst prüft Atlas.IDE.Tracker.Issues.Hosting.SettingsSection.Tests an der echten Optionsseite. Hier geht es
/// nur darum, wann und wo das Feld beim Tippen fragt.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.SettingsQueries.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit,
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.TestSupport,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsQueries,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsRows.TestSupport;

type
  /// <summary>Hilfe über den Haken, Ziel aus der gewählten Zeile.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerSettingsQueriesTests = class
  private
    /// <summary>Seite mit Tabellen und Haken.</summary>
    FBench: TTrackerSettingsBench;
    /// <summary>Prüfling.</summary>
    FPart: TAtlasTrackerQueriesPart;
    /// <summary>Feste Antworten.</summary>
    FFake: TFakeQueryAssist;
    /// <summary>Hält FFake.</summary>
    FFakeRef: IAtlasQueryAssist;
    /// <summary>Feld „Abfrage“, antwortet sofort.</summary>
    function Field: TAtlasQueryEdit;
    /// <summary>Haken setzen und die Seite neu zeigen.</summary>
    procedure Hook;
  public
    /// <summary>Seite mit zwei Abfragen an verschiedenen Trackern.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Alles freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Haken ist es ein gewöhnliches Feld.</summary>
    [Test]
    procedure WithoutHookItIsOff;
    /// <summary>Gefragt wird beim Tracker der gewählten Zeile, aber nicht beim Füllen.</summary>
    [Test]
    procedure AsksTheTrackerOfTheRow;
    /// <summary>Andere Verbindung, anderes Projekt: Was der vorige Tracker nicht verstand, gilt nicht mehr.</summary>
    [Test]
    procedure OtherTrackerForgetsTheErrors;
    /// <summary>Ein übernommener Vorschlag steht in der Tabelle.</summary>
    [Test]
    procedure AcceptedSuggestionReachesTheTable;
  end;

implementation

uses
  System.SysUtils,
  Winapi.Windows,
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Zugriff auf die geschützten Methoden des Felds.</summary>
  TQueryEditAccess = class(TAtlasQueryEdit);

{ TAtlasTrackerSettingsQueriesTests }

procedure TAtlasTrackerSettingsQueriesTests.Setup;
begin
  FFake := TFakeQueryAssist.Create;
  FFakeRef := FFake;
  FFake.Options := ['open', 'closed'];
  FBench := TTrackerSettingsBench.Create;
  FPart := TAtlasTrackerQueriesPart.Create(FBench.Rows, FBench.Hooks, FBench.Tables);
  FPart.Build;
  FPart.Refresh;
end;

procedure TAtlasTrackerSettingsQueriesTests.TearDown;
begin
  FreeAndNil(FPart);
  FreeAndNil(FBench);
  FFake := nil;
  FFakeRef := nil;
end;

function TAtlasTrackerSettingsQueriesTests.Field: TAtlasQueryEdit;
begin
  Result := FPart.View.Text as TAtlasQueryEdit;
  Result.RequestDelay := 0;
end;

procedure TAtlasTrackerSettingsQueriesTests.Hook;
begin
  FBench.Hooks.OnQueryAssist :=
    function: IAtlasQueryAssist
    begin
      Result := FFakeRef;
    end;
  FPart.Refresh;
end;

procedure TAtlasTrackerSettingsQueriesTests.WithoutHookItIsOff;
begin
  Assert.IsNull(Field.Assist);
  Field.Check;
  Assert.AreEqual('', FFake.Questions);
end;

procedure TAtlasTrackerSettingsQueriesTests.AsksTheTrackerOfTheRow;
begin
  Hook;
  Assert.AreEqual('', FFake.Questions, 'Füllen fragt nicht');
  Field.Check;
  Assert.AreEqual(TAtlasTrackerTarget.cYouTrack, FFake.LastTarget.Provider);
  Assert.AreEqual('ATL', FFake.LastTarget.Project);
  FBench.Tables.Queries.Select(1);
  FPart.Refresh;
  Assert.AreEqual('state: op', Field.Text);
  Field.Check;
  Assert.AreEqual(TAtlasTrackerTarget.cGitHub, FFake.LastTarget.Provider);
  Assert.AreEqual('a/b', FFake.LastTarget.Project);
end;

procedure TAtlasTrackerSettingsQueriesTests.OtherTrackerForgetsTheErrors;
begin
  Hook;
  // Ohne Vorschläge zählt auch die Stelle an der Einfügemarke.
  FFake.Options := nil;
  FFake.Unknown := ['#Offen'];
  Field.Check;
  Assert.AreEqual(1, Integer(Length(Field.Errors)));
  FPart.View.Connection.Choice := 2;
  FPart.View.Connection.OnChange(FPart.View.Connection);
  Assert.AreEqual('GitHub', FBench.Tables.Queries.SelectedRow.Connection);
  Assert.AreEqual(0, Integer(Length(Field.Errors)), 'andere Verbindung');
  Field.Check;
  Assert.AreEqual(1, Integer(Length(Field.Errors)));
  FPart.View.Project.Text := 'a/b';
  Assert.AreEqual(0, Integer(Length(Field.Errors)), 'anderes Projekt');
end;

procedure TAtlasTrackerSettingsQueriesTests.AcceptedSuggestionReachesTheTable;
var
  mKey: Word;
begin
  Hook;
  FBench.Tables.Queries.Select(1);
  FPart.Refresh;
  Field.SelStart := Length(Field.Text);
  Field.Check;
  Assert.IsTrue(Field.ListShown);
  mKey := VK_RETURN;
  TQueryEditAccess(Field).KeyDown(mKey, []);
  Assert.AreEqual('state: open', FBench.Tables.Queries.SelectedRow.Query);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerSettingsQueriesTests);

end.
