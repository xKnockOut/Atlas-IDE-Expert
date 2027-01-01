/// <summary>Tests des Felds „Abfrage“ unter der Tabelle Abfragen (#2438) auf einer einfachen Seite.</summary>
/// <remarks>
/// Die Tabelle selbst prüft Atlas.IDE.Tracker.Shell.SettingsSection.Tests an der echten Optionsseite. Hier geht es
/// nur darum, wann und wo das Feld beim Tippen fragt.</remarks>
unit Atlas.IDE.Tracker.Shell.SettingsQueries.Tests;

interface

uses
  System.Classes,
  DUnitX.TestFramework,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Atlas.Plugin.Settings.Contract.SectionHost,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit,
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.TestSupport,
  Atlas.IDE.Tracker.Shell.SettingsQueries,
  Atlas.IDE.Tracker.Shell.SettingsRows,
  Atlas.IDE.Tracker.Issues.Contract.SettingsTables;

type
  /// <summary>Seite aus Panels auf einem Formular; ohne Schlüssel, Punkte und Sperren.</summary>
  TPanelHost = class(TInterfacedObject, IAtlasSettingsSectionHost)
  private
    /// <summary>Formular der Zeilen.</summary>
    FForm: TForm;
    /// <summary>AControl als neue Zeile auf das Formular.</summary>
    function Added(AControl: TWinControl): TComponent;
  public
    /// <summary>Zeilen auf AForm.</summary>
    constructor Create(AForm: TForm);
    { IAtlasSettingsSectionHost }
    /// <inheritdoc/>
    procedure AddTitle(const ACaption: string);
    /// <inheritdoc/>
    function AddHint(const AText: string; AHeight: Integer): TComponent;
    /// <inheritdoc/>
    function AddSwitch(const AKey, ACaption: string): TComponent;
    /// <inheritdoc/>
    function AddModuleSwitch(const AKey: string): TComponent;
    /// <inheritdoc/>
    function AddNumber(const AKey, ACaption: string): TComponent;
    /// <inheritdoc/>
    function AddText(const AKey, ACaption: string): TComponent;
    /// <inheritdoc/>
    function AddChoice(const AKey, ACaption: string; const ACaptions, AValues: TArray<string>): TComponent;
    /// <inheritdoc/>
    function AddKey(const AKey, ACaption: string): TComponent;
    /// <inheritdoc/>
    function AddOwnCheck(const ACaption: string; const AKeys: TArray<string>): TComponent;
    /// <inheritdoc/>
    function AddOwnNumber(const ACaption: string; const AKeys: TArray<string>): TComponent;
    /// <inheritdoc/>
    function AddOwnText(const ACaption: string; const AKeys: TArray<string>): TComponent;
    /// <inheritdoc/>
    function AddOwnChoice(const ACaption: string; const ACaptions, AKeys: TArray<string>): TComponent;
    /// <inheritdoc/>
    procedure ShareKeys(AControl: TComponent; const AKeys: TArray<string>);
    /// <inheritdoc/>
    function AddRow(AHeight: Integer; const AKeys: TArray<string>): TComponent;
    /// <inheritdoc/>
    procedure Attach(ARow, AAnchor: TComponent);
    /// <inheritdoc/>
    procedure Changed;
    /// <inheritdoc/>
    procedure Allow(AControl: TComponent; AEnabled: Boolean);
    /// <inheritdoc/>
    function ListReady(AControl: TComponent): Boolean;
    /// <inheritdoc/>
    function Reveal(const AKey: string): Boolean;
    /// <inheritdoc/>
    function Shows(const AKey: string): Boolean;
  end;

  /// <summary>Hilfe über den Haken, Ziel aus der gewählten Zeile.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerSettingsQueriesTests = class
  private
    /// <summary>Formular der Seite.</summary>
    FForm: TForm;
    /// <summary>Tabellen der Seite.</summary>
    FTables: IAtlasTrackerSettingsTables;
    /// <summary>Haken der Seite.</summary>
    FHooks: TAtlasTrackerSettingsHooks;
    /// <summary>Zeilen der Seite.</summary>
    FRows: TAtlasTrackerSettingsRows;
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
  Vcl.StdCtrls,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.IDE.Tracker.Issues.Providers.SettingsTables;

type
  /// <summary>Zugriff auf die geschützten Methoden des Felds.</summary>
  TQueryEditAccess = class(TAtlasQueryEdit);

{ TPanelHost }

constructor TPanelHost.Create(AForm: TForm);
begin
  inherited Create;
  FForm := AForm;
end;

function TPanelHost.Added(AControl: TWinControl): TComponent;
begin
  AControl.Parent := FForm;
  Result := AControl;
end;

procedure TPanelHost.AddTitle(const ACaption: string);
begin
  Added(TPanel.Create(FForm));
end;

function TPanelHost.AddHint(const AText: string; AHeight: Integer): TComponent;
begin
  Result := Added(TPanel.Create(FForm));
end;

function TPanelHost.AddSwitch(const AKey, ACaption: string): TComponent;
begin
  Result := Added(TCheckBox.Create(FForm));
end;

function TPanelHost.AddModuleSwitch(const AKey: string): TComponent;
begin
  Result := Added(TCheckBox.Create(FForm));
end;

function TPanelHost.AddNumber(const AKey, ACaption: string): TComponent;
begin
  Result := Added(TEdit.Create(FForm));
end;

function TPanelHost.AddText(const AKey, ACaption: string): TComponent;
begin
  Result := Added(TEdit.Create(FForm));
end;

function TPanelHost.AddChoice(const AKey, ACaption: string; const ACaptions, AValues: TArray<string>): TComponent;
begin
  Result := Added(TAtlasChoiceBox.Create(FForm));
end;

function TPanelHost.AddKey(const AKey, ACaption: string): TComponent;
begin
  Result := Added(TEdit.Create(FForm));
end;

function TPanelHost.AddOwnCheck(const ACaption: string; const AKeys: TArray<string>): TComponent;
begin
  Result := Added(TCheckBox.Create(FForm));
end;

function TPanelHost.AddOwnNumber(const ACaption: string; const AKeys: TArray<string>): TComponent;
begin
  Result := Added(TEdit.Create(FForm));
end;

function TPanelHost.AddOwnText(const ACaption: string; const AKeys: TArray<string>): TComponent;
begin
  Result := Added(TEdit.Create(FForm));
end;

function TPanelHost.AddOwnChoice(const ACaption: string; const ACaptions, AKeys: TArray<string>): TComponent;
begin
  Result := Added(TAtlasChoiceBox.Create(FForm));
end;

procedure TPanelHost.ShareKeys(AControl: TComponent; const AKeys: TArray<string>);
begin
  // Ohne Punkte und Zurücksetzen gibt es nichts zu teilen.
end;

function TPanelHost.AddRow(AHeight: Integer; const AKeys: TArray<string>): TComponent;
begin
  Result := Added(TPanel.Create(FForm));
end;

procedure TPanelHost.Attach(ARow, AAnchor: TComponent);
begin
  // Ein Formular ohne Unterpunkte: Jede Zeile steht, wo sie angelegt wurde.
end;

procedure TPanelHost.Changed;
begin
  // Ohne Punkte und Sperren gibt es nichts nachzuziehen.
end;

procedure TPanelHost.Allow(AControl: TComponent; AEnabled: Boolean);
begin
  (AControl as TControl).Enabled := AEnabled;
end;

function TPanelHost.ListReady(AControl: TComponent): Boolean;
begin
  Result := False;
end;

function TPanelHost.Reveal(const AKey: string): Boolean;
begin
  Result := False;
end;

function TPanelHost.Shows(const AKey: string): Boolean;
begin
  Result := False;
end;

{ TAtlasTrackerSettingsQueriesTests }

procedure TAtlasTrackerSettingsQueriesTests.Setup;
begin
  FFake := TFakeQueryAssist.Create;
  FFakeRef := FFake;
  FFake.Options := ['open', 'closed'];
  FForm := TForm.CreateNew(nil);
  FTables := TAtlasTrackerSettingsTables.Create;
  FTables.Load(
    function(const AKey: string): string
    begin
      Result := '';
      if AKey = TAtlasTrackerSettingsKeys.cConnectionsKey then
      begin
        Result := '[{"name": "Firma", "provider": "youtrack", "url": "https://yt.local"},' +
          ' {"name": "GitHub", "provider": "github", "url": "https://github.com"}]';
      end
      else if AKey = TAtlasTrackerSettingsKeys.cQueriesKey then
      begin
        Result := '[{"name": "A", "query": "#Offen", "connection": "Firma", "project": "ATL"},' +
          ' {"name": "B", "query": "state: op", "connection": "GitHub", "project": "a/b"}]';
      end;
    end);
  FTables.ShareNames;
  FHooks := TAtlasTrackerSettingsHooks.Create;
  FRows := TAtlasTrackerSettingsRows.Create(TPanelHost.Create(FForm) as IAtlasSettingsSectionHost);
  FPart := TAtlasTrackerQueriesPart.Create(FRows, FHooks, FTables);
  FPart.Build;
  FPart.Refresh;
end;

procedure TAtlasTrackerSettingsQueriesTests.TearDown;
begin
  FHooks.OnQueryAssist := nil;
  FreeAndNil(FPart);
  FreeAndNil(FRows);
  FreeAndNil(FHooks);
  FTables := nil;
  FreeAndNil(FForm);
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
  FHooks.OnQueryAssist :=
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
  FTables.Queries.Select(1);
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
  Assert.AreEqual('GitHub', FTables.Queries.SelectedRow.Connection);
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
  FTables.Queries.Select(1);
  FPart.Refresh;
  Field.SelStart := Length(Field.Text);
  Field.Check;
  Assert.IsTrue(Field.ListShown);
  mKey := VK_RETURN;
  TQueryEditAccess(Field).KeyDown(mKey, []);
  Assert.AreEqual('state: open', FTables.Queries.SelectedRow.Query);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerSettingsQueriesTests);

end.
