unit Atlas.IDE.Tracker.Issues.Hosting.SettingsSection.Tests;

// Abschnitt des Trackers im Optionsdialog (#1455): Die Optionsseite holt ihn
// vom Anbieter des Moduls und baut ihn in den Reiter Issue-Tracker. Geprüft
// werden Lage, Tabellen (Verbindungen, Projekte, Abfragen, Textbausteine),
// Arbeitsablauf und das Laden und Speichern aller Werte über die Seite.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsSection,
  Atlas.Plugin.Registration.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TTrackerSettingsSectionTests = class
  private
    FSection: TAtlasTrackerSettingsSection;
    FSectionRef: IAtlasSettingsSection;
    FRegistration: IAtlasRegistration;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure IssuesTrackerOwnPage;
    [Test]
    procedure TrackerConnectionsTable;
    [Test]
    procedure TrackerProjectsTable;
    /// <summary>Versionsfeld der gewählten Zeile: zeigen, ändern, speichern; bei GitHub gesperrt.</summary>
    [Test]
    procedure TrackerProjectVersionField;
    /// <summary>Zwei Verbindungen: Vorschläge gibt es nur zu der, deren Werte geladen sind.</summary>
    [Test]
    procedure TrackerValuesBelongToTheirConnection;
    [Test]
    procedure TrackerQueryEditAndLanguage;
    [Test]
    procedure TrackerQueriesTable;
    [Test]
    procedure TrackerWorkflowSettings;
    [Test]
    procedure TrackerConnectionFieldsByProvider;
    [Test]
    procedure CommentEditorSettings;
    [Test]
    procedure SettingsRoundTrip;
  end;

implementation

uses
  Atlas.IDE.Base.Settings.Hosting.Page.Tree,
  Atlas.IDE.Base.Core.SettingsSection,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsSection.TestSupport,
  System.SysUtils,
  System.Classes,
  System.UITypes,
  System.DateUtils,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.ComCtrls,
  Vcl.StdCtrls,
  Vcl.Menus,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.Connections,
  Atlas.IDE.Tracker.Issues.Hosting.Settings,
  Atlas.IDE.Tracker.Issues.Internals.Projects,
  Atlas.IDE.Tracker.Issues.Internals.Queries,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.CommentEditor,
  Atlas.IDE.Base.Settings.Hosting.Page,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Shell.Settings,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsGeneral,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsTexts,
  Atlas.IDE.Tracker.Issues.Hosting.QueryDialog.Texts,
  Atlas.IDE.Tracker.Issues.Hosting.ValueBox,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Base.Settings.Hosting.Page.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.Connections,
  Atlas.IDE.Tracker.Issues.Contract.Projects,
  Atlas.IDE.Tracker.Issues.Contract.ValueSet;

type
  /// <summary>Anbieter der Tests: liefert den vorbereiteten Abschnitt.</summary>
  TFixedProvider = class(TInterfacedObject, IAtlasSettingsSectionProvider)
  private
    FSection: IAtlasSettingsSection;
  public
    constructor Create(const ASection: IAtlasSettingsSection);
    function CreateSection: IAtlasSettingsSection;
  end;

{ TFixedProvider }

constructor TFixedProvider.Create(const ASection: IAtlasSettingsSection);
begin
  inherited Create;
  FSection := ASection;
end;

function TFixedProvider.CreateSection: IAtlasSettingsSection;
begin
  Result := FSection;
end;

{ TTrackerSettingsSectionTests }

procedure TTrackerSettingsSectionTests.Setup;
begin
  FSection := NewTrackerSection;
  FSectionRef := TAtlasSettingsSectionAdapter.Create('atlas.tracker', FSection);
  FRegistration := AtlasModuleRegistry.Provide(IAtlasSettingsSectionProvider,
    TFixedProvider.Create(FSectionRef) as IAtlasSettingsSectionProvider);
end;

procedure TTrackerSettingsSectionTests.TearDown;
begin
  FSection := nil;
  RevokeSection(FRegistration, FSectionRef);
end;

/// <summary>Bilder der Personen und Stimmen stehen in ASection auf dem Reiter ASheet.</summary>
procedure AssertPeopleSheet(ASection: TAtlasTrackerSettingsSection; ASheet: TTabSheet);
begin
  Assert.AreSame(ASheet, SheetOf(ASection.General.View.Avatars), 'Bilder der Personen (#2455)');
  Assert.AreSame(ASheet, SheetOf(ASection.General.View.Reactions), 'Stimmen und Reaktionen (#2457)');
end;

/// <summary>Reiter „Entwicklung“ und „Verlauf“ und die Feldleiste der Vorschau stehen auf ATracker.</summary>
procedure AssertPreviewTabs(const AView: TAtlasTrackerGeneralView; ATracker: TTabSheet);
begin
  Assert.AreSame(ATracker, SheetOf(AView.PreviewDevelopment));
  Assert.AreSame(ATracker, SheetOf(AView.PreviewFields), 'Feldleiste (#2434)');
  Assert.AreSame(ATracker, SheetOf(AView.PreviewHiddenFields));
  Assert.AreSame(ATracker, SheetOf(AView.PreviewHistory), 'Reiter „Verlauf“ (#2451)');
  Assert.AreSame(ATracker, SheetOf(AView.PreviewTextFields), 'Textfelder (#3640)');
  Assert.AreSame(ATracker, SheetOf(AView.PreviewHiddenTextFields));
  Assert.AreSame(ATracker, SheetOf(AView.AcceptanceFields));
end;

procedure TTrackerSettingsSectionTests.IssuesTrackerOwnPage;
var
  mHost: TForm;
  mPage: TAtlasSettingsPage;
  mAreas: TArray<TTreeNode>;
  mIssues: TTreeNode;
  mTracker: TTabSheet;
begin
  TAtlasSettingsPageTree.ForgetTreeState;
  mHost := TForm.CreateNew(nil);
  try
    mPage := TAtlasSettingsPage.Create(mHost);
    mPage.Parent := mHost;
    mPage.HandleNeeded;
    mAreas := TopLevelNodes(mPage);
    mIssues := mAreas[13];
    // Reiter des Moduls hinter denen von Base (#1456), beschriftet wie der Bereich im Katalog.
    Assert.AreEqual(mPage.Catalog.AreaCaption('issues', TAtlasStrings.Language = TAtlasLanguage.English), mIssues.Text);
    // Alle Tracker-Einstellungen auf dem Hauptknoten der Seite Issue-Tracker.
    mTracker := SheetOf(FSection.General.View.Tracker);
    Assert.IsNotNull(mTracker);
    Assert.AreEqual('', mPage.NodeOfSheet(mTracker));
    Assert.AreSame(mIssues, TreeNodeOf(mPage, mTracker), 'Hauptknoten Issue-Tracker');
    Assert.AreSame(mTracker, SheetOf(FSection.Queries.View.List));
    Assert.AreSame(mTracker, SheetOf(FSection.General.View.Login));
    Assert.AreSame(mTracker, SheetOf(FSection.General.View.Rights));
    Assert.AreSame(mTracker, SheetOf(FSection.General.View.Preview), 'Vorschau (#1264)');
    Assert.AreSame(mTracker, SheetOf(FSection.General.View.PreviewComments));
    Assert.AreSame(mTracker, SheetOf(FSection.General.View.PreviewIssueLinks));
    Assert.AreSame(mTracker, SheetOf(FSection.General.View.CodeLinks));
    Assert.AreSame(mTracker, SheetOf(FSection.General.View.BlameLinks));
    Assert.AreSame(mTracker, SheetOf(FSection.General.View.BlamePullRequests));
    Assert.AreSame(mTracker, SheetOf(FSection.General.View.BlameMaxRevisions));
    Assert.AreSame(mTracker, SheetOf(FSection.General.View.PreviewChecklists));
    Assert.AreSame(mTracker, SheetOf(FSection.General.View.ChecklistStatus));
    Assert.AreSame(mTracker, SheetOf(FSection.General.View.ChecklistTests));
    Assert.AreSame(mTracker, SheetOf(FSection.General.View.ChecklistTestsAuto));
    Assert.AreSame(mTracker, SheetOf(FSection.General.View.FinishCheck));
    Assert.AreSame(mTracker, SheetOf(FSection.General.View.PreviewLinks), 'Verknüpfungen (#1279)');
    Assert.AreSame(mTracker, SheetOf(FSection.General.View.WarnBlocked));
    Assert.AreSame(mTracker, SheetOf(FSection.General.View.Board));
    Assert.AreSame(mTracker, SheetOf(FSection.General.View.BoardConfirmMove));
    Assert.AreSame(mTracker, SheetOf(FSection.General.View.BoardOnlyMine));
    Assert.AreSame(mTracker, SheetOf(FSection.General.View.SprintBurndown));
    Assert.AreSame(mTracker, SheetOf(FSection.General.View.SprintReport));
    Assert.AreSame(mTracker, SheetOf(FSection.General.View.TimeWeek));
    Assert.AreSame(mTracker, SheetOf(FSection.General.View.SprintCompare));
    Assert.AreSame(mTracker, SheetOf(FSection.General.View.PaletteSearch), 'Palettensuche (#1270)');
    AssertPreviewTabs(FSection.General.View, mTracker);
    AssertPeopleSheet(FSection, mTracker);
    Assert.AreSame(mTracker, SheetOf(FSection.General.View.Notify), 'Meldungen (#1271)');
    Assert.AreSame(mTracker, SheetOf(FSection.General.View.NotifyInterval));
    Assert.AreSame(mTracker, SheetOf(FSection.General.View.NotifyHistoryDays));
    Assert.AreSame(mTracker, SheetOf(FSection.General.View.NotifyScope[TAtlasTrackerNotifyPart.Mentioned]));
    Assert.AreSame(mTracker, SheetOf(FSection.General.View.Attach), 'Anhängen (#1276)');
    Assert.AreSame(mTracker, SheetOf(FSection.General.View.AttachLogFiles));
    Assert.AreSame(mTracker, SheetOf(FSection.General.View.AttachMaxImageWidth));
  finally
    mHost.Free;
  end;
end;


/// <summary>Abnahme: zwei Verbindungen mit Zustand, dahinter die aus der .atlas.</summary>
procedure AssertConnectionRows(AList: TListView);
begin
  // Abnahme: zwei Verbindungen mit Zustand, dahinter die aus der .atlas.
  Assert.AreEqual(3, Integer(AList.Items.Count));
  Assert.AreEqual('Firma', AList.Items[0].Caption);
  Assert.AreEqual('YouTrack', AList.Items[0].SubItems[0]);
  Assert.AreEqual('https://youtrack.firma.local', AList.Items[0].SubItems[1]);
  Assert.AreEqual(TAtlasOptionsStrings.Fmt(TAtlasOptionsTextId.TrackerTokenVerified, ['10:18']),
    AList.Items[0].SubItems[2]);
  Assert.AreEqual(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.TrackerTokenMissing), AList.Items[1].SubItems[2]);
  Assert.AreEqual(TAtlasOptionsStrings.Fmt(TAtlasOptionsTextId.SettingsIssuesConnectionTeam, ['Atlas']),
    AList.Items[2].Caption);
end;

/// <summary>Neue Verbindung: erst mit gültiger Adresse gespeichert; http und vergebene Namen werden
/// abgewiesen.</summary>
procedure AddConnectionLager(APage: TAtlasSettingsPage; ASection: TAtlasTrackerSettingsSection; AList: TListView;
  var ASaved: TAtlasPluginSettings);
begin
  // Neue Verbindung: erst mit gültiger Adresse gespeichert; http wird abgewiesen.
  ASection.Connections.View.Add.Click;
  Assert.AreEqual(4, Integer(AList.Items.Count));
  Assert.AreEqual(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesConnectionNew),
    ASection.Connections.View.Name.Text);
  APage.SaveTo(ASaved);
  Assert.AreEqual(2, Integer(Length(TAtlasTrackerConnections.Read(
    TAtlasTrackerIssuesSettings.From(ASaved).IssuesConnections))), 'ohne Adresse');
  // Absicht: Die Seite soll eine Adresse ohne https ablehnen.
  // lsp-ignore: security-insecure-http
  ASection.Connections.View.Url.Text := 'http://yt2.firma.local';
  Assert.AreEqual(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesConnectionUrlHttps),
    ASection.Connections.View.Note.Caption);
  Assert.AreEqual('', ASection.Tables.Connections.Items[2].Url);
  ASection.Connections.View.Url.Text := 'https://marco@yt2.firma.local';
  Assert.AreEqual(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesConnectionUrlUser),
    ASection.Connections.View.Note.Caption);
  ASection.Connections.View.Url.Text := 'https://yt2.firma.local/';
  Assert.AreEqual('', ASection.Connections.View.Note.Caption);
  Assert.AreEqual('https://yt2.firma.local', ASection.Tables.Connections.Items[2].Url);
  // Vergebener Name wird nicht übernommen.
  ASection.Connections.View.Name.Text := 'firma';
  Assert.AreEqual(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesConnectionNameTaken),
    ASection.Connections.View.Note.Caption);
  ASection.Connections.View.Name.Text := 'Lager';
  Assert.AreEqual('Lager', ASection.Tables.Connections.Items[2].Name);
  APage.SaveTo(ASaved);
  Assert.AreEqual(3, Integer(Length(TAtlasTrackerConnections.Read(
    TAtlasTrackerIssuesSettings.From(ASaved).IssuesConnections))));
  Assert.IsTrue(TAtlasTrackerIssuesSettings.From(ASaved).IssuesConnections.Contains('"Lager"'),
    TAtlasTrackerIssuesSettings.From(ASaved).IssuesConnections);
  Assert.IsFalse(TAtlasTrackerIssuesSettings.From(ASaved).IssuesConnections.Contains('Atlas'),
    'Verbindung aus der .atlas bleibt dort');
end;

type
  /// <summary>Hält fest, für welche Verbindung die Tabelle Token, Prüfung und Entfernen angefragt hat.</summary>
  TConnectionProbe = class
  public
    FChecked: string;
    FRemoved: string;
    FToken: string;
  end;

/// <summary>Zustände je Anbieter, eine Verbindung aus der .atlas und die Aktionen über AProbe.</summary>
procedure WireConnections(ASection: TAtlasTrackerSettingsSection; AProbe: TConnectionProbe);
begin
  ASection.Hooks.OnState :=
    function(const AConnection: TAtlasTrackerConnection): TAtlasTrackerTokenStatus
    begin
      if AConnection.Provider = 'youtrack' then
      begin
        Result := TAtlasTrackerTokenStatus.Create(TAtlasTrackerTokenState.Verified,
          EncodeDate(2026, 10, 28) + EncodeTime(10, 18, 0, 0), 200);
      end
      else
      begin
        Result := TAtlasTrackerTokenStatus.Stored(False);
      end;
    end;
  ASection.Hooks.OnTeam :=
    function: TArray<TAtlasTrackerConnection>
    begin
      Result := [TAtlasTrackerConnection.FromTeamFile('Atlas', TAtlasTrackerTarget.Create('github',
        'https://github.com', 'xKnockOut/Atlas-IDE-Expert', ''))];
    end;
  ASection.Hooks.OnToken :=
    procedure(const AConnection: TAtlasTrackerConnection)
    begin
      AProbe.FToken := AConnection.Name;
    end;
  ASection.Hooks.OnCheck :=
    procedure(const AConnection: TAtlasTrackerConnection)
    begin
      AProbe.FChecked := AConnection.Name;
    end;
  ASection.Hooks.OnRemove :=
    procedure(const AConnection: TAtlasTrackerConnection)
    begin
      AProbe.FRemoved := AConnection.Name;
    end;
end;

procedure TTrackerSettingsSectionTests.TrackerConnectionsTable;
var
  mIssues: TAtlasTrackerIssuesValues;
  mHost: TForm;
  mPage: TAtlasSettingsPage;
  mSettings, mSaved: TAtlasPluginSettings;
  mList: TListView;
  mProbe: TConnectionProbe;
begin
  mProbe := TConnectionProbe.Create;
  mHost := TForm.CreateNew(nil);
  try
    mPage := TAtlasSettingsPage.Create(mHost);
    mPage.Parent := mHost;
    mPage.HandleNeeded;
    WireConnections(FSection, mProbe);
    mSettings := TAtlasPluginSettings.Defaults;
    PutSetting(mSettings, 'IssuesConnections',
      '[{"name": "Firma", "provider": "youtrack", "url": "https://youtrack.firma.local"},' +
      ' {"name": "GitHub", "provider": "github", "url": "https://github.com"}]');
    mPage.LoadFrom(mSettings);
    mList := FSection.Connections.View.List;
    AssertConnectionRows(mList);
    // Erste Zeile gewählt und bearbeitbar.
    Assert.AreEqual('Firma', FSection.Connections.View.Name.Text);
    Assert.IsTrue(FSection.Connections.View.Name.Enabled);
    // Zeile aus der .atlas: nur ansehen, Token und Prüfung gehen.
    mList.Items[2].Selected := True;
    Assert.IsFalse(FSection.Connections.View.Name.Enabled);
    Assert.IsFalse(FSection.Connections.View.Url.Enabled);
    Assert.IsFalse(FSection.Connections.View.Remove.Enabled);
    Assert.IsTrue(FSection.Connections.View.Token.Enabled);
    FSection.Connections.View.Token.Click;
    Assert.AreEqual('Atlas', mProbe.FToken);
    // Prüfen: „wird geprüft …“ bis zur Antwort.
    mList.Items[0].Selected := True;
    FSection.Connections.View.Check.Click;
    Assert.AreEqual('Firma', mProbe.FChecked);
    Assert.AreEqual(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.TrackerTokenChecking), mList.Items[0].SubItems[2]);
    FSection.TrackerCheckDone(FSection.Tables.Connections.Items[0]);
    Assert.AreEqual(TAtlasOptionsStrings.Fmt(TAtlasOptionsTextId.TrackerTokenVerified, ['10:18']),
      mList.Items[0].SubItems[2]);
    mSaved := mSettings;
    AddConnectionLager(mPage, FSection, mList, mSaved);
    // Entfernen fragt über den Haken (Token) und nimmt die Zeile heraus.
    mList.Items[1].Selected := True;
    FSection.Connections.View.Remove.Click;
    Assert.AreEqual('GitHub', mProbe.FRemoved);
    mPage.SaveTo(mSaved);
    mIssues := TAtlasTrackerIssuesSettings.From(mSaved);
    Assert.AreEqual(2, Integer(Length(TAtlasTrackerConnections.Read(mIssues.IssuesConnections))));
    Assert.IsFalse(mIssues.IssuesConnections.Contains('"GitHub"'), mIssues.IssuesConnections);
  finally
    mHost.Free;
    mProbe.Free;
  end;
end;


/// <summary>Kontext: Projekt und Gruppe Kasse, Zuordnung aus der .atlas.</summary>
procedure WireKasseProjectContext(ASection: TAtlasTrackerSettingsSection);
begin
  ASection.Hooks.OnContext :=
    function: TAtlasTrackerProjectContext
    begin
      Result := TAtlasTrackerProjectContext.Empty;
      Result.ProjectFile := 'C:\Projekte\Kasse\Kasse.dproj';
      Result.GroupFile := 'C:\Projekte\Kasse\Kasse.groupproj';
      Result.Team := [TAtlasTrackerProjectMapping.FromTeamFile('C:\Projekte\Kasse\Kasse.dproj', 'Kasse',
        'xKnockOut/Kasse')];
    end;
end;

/// <summary>Abnahme: persönliche Zeile vor der aus der .atlas; diese nur ansehen.</summary>
procedure AssertProjectRows(ASection: TAtlasTrackerSettingsSection; AList: TListView);
begin
  // Abnahme: persönliche Zeile vor der aus der .atlas; die .atlas gewinnt für Kasse.
  Assert.AreEqual(2, Integer(AList.Items.Count));
  Assert.AreEqual('C:\Projekte', AList.Items[0].Caption);
  Assert.AreEqual('Firma', AList.Items[0].SubItems[0]);
  Assert.AreEqual('KASSE', AList.Items[0].SubItems[1]);
  // Spalte 2 sind die Arbeitskopien (#1926), die Herkunft steht in Spalte 3.
  Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.SettingsIssuesProjectCovered), AList.Items[0].SubItems[3]);
  Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.SettingsIssuesProjectTeam), AList.Items[1].SubItems[3]);
  Assert.AreEqual(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesProjectCoveredHint),
    ASection.Projects.View.Note.Caption);
  Assert.IsTrue(ASection.Projects.View.Match.Enabled);
  Assert.IsTrue(ASection.Projects.View.AddCurrent.Enabled);
  // Zeile aus der .atlas: nur ansehen.
  AList.Items[1].Selected := True;
  Assert.IsFalse(ASection.Projects.View.Match.Enabled);
  Assert.IsFalse(ASection.Projects.View.Remove.Enabled);
  Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.SettingsIssuesProjectReadOnly),
    ASection.Projects.View.Note.Caption);
end;

/// <summary>„Aktuelles Projekt“ übernehmen; derselbe Pfad zweimal wird nicht übernommen.</summary>
procedure AddCurrentProject(ASection: TAtlasTrackerSettingsSection);
begin
  // „Aktuelles Projekt“: die geöffnete Gruppe, vorbelegt mit der ersten Verbindung.
  ASection.Projects.View.AddCurrent.Click;
  Assert.AreEqual(2, Integer(Length(ASection.Tables.Projects.Items)));
  Assert.AreEqual('C:\Projekte\Kasse\Kasse.groupproj', ASection.Tables.Projects.Items[1].Match);
  Assert.AreEqual('Firma', ASection.Tables.Projects.Items[1].Connection);
  Assert.AreEqual('C:\Projekte\Kasse\Kasse.groupproj', ASection.Projects.View.Match.Text);
  ASection.Projects.View.Project.Text := 'LAGER';
  Assert.AreEqual('LAGER', ASection.Tables.Projects.Items[1].Project);
  // Gruppe für neue Kommentare (#2436).
  ASection.Projects.View.Comments.Text := 'Support';
  Assert.AreEqual('Support', ASection.Tables.Projects.Items[1].CommentVisibility);
  // Derselbe Pfad zweimal wird nicht übernommen.
  ASection.Projects.View.Match.Text := 'c:\projekte';
  Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.SettingsIssuesProjectMatchTaken),
    ASection.Projects.View.Note.Caption);
  Assert.AreEqual('C:\Projekte\Kasse\Kasse.groupproj', ASection.Tables.Projects.Items[1].Match);
end;

/// <summary>Benennt die erste Verbindung um und prüft, dass die Zuordnungen in AList mitziehen.</summary>
procedure RenameFirstConnection(ASection: TAtlasTrackerSettingsSection; AList: TListView);
begin
  ASection.Connections.View.List.Items[0].Selected := True;
  ASection.Connections.View.Name.Text := 'Werk';
  Assert.AreEqual('Werk', ASection.Tables.Projects.Items[0].Connection);
  Assert.AreEqual('Werk', AList.Items[0].SubItems[0]);
end;

/// <summary>Nur die persönlichen Zeilen landen in issues.projects (AProjects) mit der umbenannten Verbindung.</summary>
procedure AssertSavedProjects(const AProjects: string);
var
  mMappings: TArray<TAtlasTrackerProjectMapping>;
begin
  mMappings := TAtlasTrackerProjects.Read(AProjects);
  Assert.AreEqual(2, Integer(Length(mMappings)), AProjects);
  Assert.AreEqual('C:\Projekte', mMappings[0].Match);
  Assert.AreEqual('Werk', mMappings[0].Connection);
  Assert.AreEqual('C:\Projekte\Kasse\Kasse.groupproj', mMappings[1].Match);
  Assert.AreEqual('LAGER', mMappings[1].Project);
  Assert.IsFalse(AProjects.Contains('xKnockOut/Kasse'), 'Zeile aus der .atlas bleibt dort');
end;

procedure TTrackerSettingsSectionTests.TrackerProjectsTable;
var
  mHost: TForm;
  mPage: TAtlasSettingsPage;
  mSettings, mSaved: TAtlasPluginSettings;
  mList: TListView;
  mBrowsed: string;
begin
  mBrowsed := '';
  mHost := TForm.CreateNew(nil);
  try
    mPage := TAtlasSettingsPage.Create(mHost);
    mPage.Parent := mHost;
    mPage.HandleNeeded;
    WireKasseProjectContext(FSection);
    FSection.Hooks.OnBrowse :=
      function(AFolder: Boolean; out APath: string): Boolean
      begin
        mBrowsed := BoolToStr(AFolder, True);
        APath := 'C:\Projekte\Lager\Lager.dproj';
        Result := True;
      end;
    mSettings := TAtlasPluginSettings.Defaults;
    PutSetting(mSettings, 'IssuesConnections',
      '[{"name": "Firma", "provider": "youtrack", "url": "https://youtrack.firma.local"},' +
      ' {"name": "GitHub", "provider": "github", "url": "https://github.com"}]');
    PutSetting(mSettings, 'IssuesProjects', '[{"match": "C:\\Projekte", "connection": "Firma", "project": "KASSE"}]');
    mPage.LoadFrom(mSettings);
    mList := FSection.Projects.View.List;
    AssertProjectRows(FSection, mList);
    AddCurrentProject(FSection);
    // Hinzufügen über die Dateiauswahl.
    FSection.Projects.View.AddMenu.Items[0].Click;
    Assert.AreEqual('False', mBrowsed);
    Assert.AreEqual(3, Integer(Length(FSection.Tables.Projects.Items)));
    Assert.AreEqual('C:\Projekte\Lager\Lager.dproj', FSection.Tables.Projects.Items[2].Match);
    // Aus „Meine Issues“: vorhandene Zeile wird gewählt, keine zweite angelegt.
    FSection.AssignTrackerProject('C:\Projekte');
    Assert.AreEqual(3, Integer(Length(FSection.Tables.Projects.Items)));
    Assert.AreEqual('C:\Projekte', FSection.Projects.View.Match.Text);
    RenameFirstConnection(FSection, mList);
    // Entfernen, dann speichern: nur die persönlichen Zeilen landen in issues.projects.
    mList.Items[2].Selected := True;
    FSection.Projects.View.Remove.Click;
    Assert.AreEqual(2, Integer(Length(FSection.Tables.Projects.Items)));
    mSaved := mSettings;
    mPage.SaveTo(mSaved);
    AssertSavedProjects(TAtlasTrackerIssuesSettings.From(mSaved).IssuesProjects);
  finally
    mHost.Free;
  end;
  mBrowsed := '';
end;


procedure TTrackerSettingsSectionTests.TrackerProjectVersionField;
var
  mHost: TForm;
  mPage: TAtlasSettingsPage;
  mSettings, mSaved: TAtlasPluginSettings;
  mBox: TAtlasValueBox;
  mMappings: TArray<TAtlasTrackerProjectMapping>;
begin
  mHost := TForm.CreateNew(nil);
  try
    mPage := TAtlasSettingsPage.Create(mHost);
    mPage.Parent := mHost;
    mPage.HandleNeeded;
    mSettings := TAtlasPluginSettings.Defaults;
    PutSetting(mSettings, 'IssuesConnections', '[{"name": "Firma", "provider": "youtrack", ' +
      '"url": "https://youtrack.firma.local"}, {"name": "GitHub", "provider": "github", "url": "https://github.com"}]');
    PutSetting(mSettings, 'IssuesProjects', '[{"match": "C:\\Kasse", "connection": "Firma", "project": "KASSE", ' +
      '"versionField": "Beheben in"}, {"match": "C:\\Atlas", "connection": "GitHub", "project": "beispiel/atlas"}]');
    mPage.LoadFrom(mSettings);
    mBox := FSection.Projects.View.VersionField;
    Assert.AreEqual('Beheben in', mBox.Value);
    Assert.IsTrue(mBox.Enabled);
    Assert.AreEqual(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesProjectVersionFieldAuto),
      mBox.TextHint, 'leer = automatisch');
    mBox.Value := ' Fix versions ';
    mBox.OnChange(mBox);
    // GitHub kennt kein Versionsfeld; mit einer YouTrack-Verbindung ist es wieder frei.
    FSection.Projects.View.List.Items[1].Selected := True;
    Assert.AreEqual('', mBox.Value);
    Assert.IsFalse(mBox.Enabled);
    FSection.Projects.View.Connection.Choice := 0;
    FSection.Projects.View.Connection.OnChange(FSection.Projects.View.Connection);
    Assert.IsTrue(mBox.Enabled);
    // Dasselbe, wenn die Verbindung den Anbieter wechselt.
    FSection.Connections.View.Provider.Choice := 1;
    FSection.Connections.View.Provider.OnChange(FSection.Connections.View.Provider);
    Assert.IsFalse(mBox.Enabled, 'Verbindung jetzt GitHub');
    FSection.Connections.View.Provider.Choice := 0;
    FSection.Connections.View.Provider.OnChange(FSection.Connections.View.Provider);
    Assert.IsTrue(mBox.Enabled, 'Verbindung wieder YouTrack');
    mSaved := mSettings;
    mPage.SaveTo(mSaved);
    mMappings := TAtlasTrackerProjects.Read(TAtlasTrackerIssuesSettings.From(mSaved).IssuesProjects);
    Assert.AreEqual('Fix versions', mMappings[0].VersionField);
    Assert.AreEqual('', mMappings[1].VersionField);
  finally
    mHost.Free;
  end;
  mMappings := nil;
end;

procedure TTrackerSettingsSectionTests.TrackerValuesBelongToTheirConnection;
var
  mHost: TForm;
  mPage: TAtlasSettingsPage;
  mSettings: TAtlasPluginSettings;
  mValues: TAtlasTrackerValueSet;
  mProjects: TAtlasTrackerProjectsView;
  mConnections: TAtlasTrackerConnectionsView;
begin
  mHost := TForm.CreateNew(nil);
  try
    mPage := TAtlasSettingsPage.Create(mHost);
    mPage.Parent := mHost;
    mPage.HandleNeeded;
    mSettings := TAtlasPluginSettings.Defaults;
    PutSetting(mSettings, 'IssuesConnections', '[{"name": "Firma", "provider": "youtrack", ' +
      '"url": "https://youtrack.firma.local"}, {"name": "Kunde", "provider": "youtrack", ' +
      '"url": "https://youtrack.kunde.local"}]');
    PutSetting(mSettings, 'IssuesProjects', '[{"match": "C:\\Kasse", "connection": "Firma", "project": "KASSE"}, ' +
      '{"match": "C:\\Portal", "connection": "Kunde", "project": "PORTAL"}]');
    mPage.LoadFrom(mSettings);
    mProjects := FSection.Projects.View;
    mConnections := FSection.Connections.View;
    mValues := Default(TAtlasTrackerValueSet);
    mValues.VersionFields := TArray<string>.Create('Fix versions');
    mValues.StateFields := TArray<string>.Create('Status');
    FSection.TrackerValuesDone('Firma', mValues, '');
    Assert.AreEqual(1, Integer(Length(mProjects.VersionField.Values)), 'Zeile mit Firma');
    Assert.AreEqual(1, Integer(Length(mConnections.StateField.Values)), 'Verbindung Firma');
    mProjects.List.Items[1].Selected := True;
    Assert.AreEqual(0, Integer(Length(mProjects.VersionField.Values)), 'Zeile mit Kunde');
    mConnections.List.Items[1].Selected := True;
    Assert.AreEqual(0, Integer(Length(mConnections.StateField.Values)), 'Verbindung Kunde');
    // Die Zeile wechselt die Verbindung.
    mProjects.Connection.Choice := 0;
    mProjects.Connection.OnChange(mProjects.Connection);
    Assert.AreEqual(1, Integer(Length(mProjects.VersionField.Values)), 'Zeile jetzt mit Firma');
    // Die Antwort kommt erst, wenn schon eine andere Zeile gewählt ist.
    mProjects.Connection.Choice := 1;
    mProjects.Connection.OnChange(mProjects.Connection);
    FSection.TrackerValuesDone('Firma', mValues, '');
    Assert.AreEqual(0, Integer(Length(mProjects.VersionField.Values)), 'späte Antwort zu Firma');
  finally
    mHost.Free;
  end;
  mValues := Default(TAtlasTrackerValueSet);
end;

/// <summary>Abbrechen im Abfrage-Dialog ändert nichts.</summary>
procedure AssertQueryEditCancelled(ASection: TAtlasTrackerSettingsSection);
begin
  // Abbrechen ändert nichts.
  ASection.Hooks.OnQueryEdit :=
    function(var AQuery: TAtlasTrackerQuery; const AConnections: TArray<TAtlasTrackerConnection>;
      const ATaken: TArray<string>): Boolean
    begin
      AQuery.Query := 'verworfen';
      Result := False;
    end;
  ASection.Queries.View.Edit.Click;
  Assert.AreEqual('assignee: meine #Ungelöst', ASection.Tables.Queries.Items[0].Query);
end;

procedure TTrackerSettingsSectionTests.TrackerQueryEditAndLanguage;
var
  mIssues: TAtlasTrackerIssuesValues;
  mHost: TForm;
  mPage: TAtlasSettingsPage;
  mSettings, mSaved: TAtlasPluginSettings;
  mSeenTaken: string;
  mSeenConnections: Integer;
begin
  mHost := TForm.CreateNew(nil);
  try
    mPage := TAtlasSettingsPage.Create(mHost);
    mPage.Parent := mHost;
    mPage.HandleNeeded;
    mSettings := TAtlasPluginSettings.Defaults;
    PutSetting(mSettings, 'IssuesConnections',
      '[{"name": "Firma", "provider": "youtrack", "url": "https://yt.local"}]');
    PutSetting(mSettings, 'IssuesQueries', '[{"name": "Standard", "query": "assignee: me #Unresolved"},' +
      ' {"name": "Sprint", "query": "s"}]');
    mPage.LoadFrom(mSettings);
    Assert.IsTrue(FSection.Queries.View.Edit.Enabled, 'erste Zeile gewählt');
    mSeenTaken := '';
    mSeenConnections := 0;
    FSection.Hooks.OnQueryEdit :=
      function(var AQuery: TAtlasTrackerQuery; const AConnections: TArray<TAtlasTrackerConnection>;
        const ATaken: TArray<string>): Boolean
      begin
        mSeenTaken := string.Join(';', ATaken);
        mSeenConnections := Length(AConnections);
        AQuery := TAtlasTrackerQuery.Create(AQuery.Name, 'assignee: meine #Ungelöst', 'Firma', 'ATL');
        Result := True;
      end;
    FSection.Queries.View.Edit.Click;
    Assert.AreEqual('Sprint', mSeenTaken, 'Namen der übrigen Zeilen');
    Assert.AreEqual(1, mSeenConnections);
    Assert.AreEqual('assignee: meine #Ungelöst', FSection.Queries.View.List.Items[0].SubItems[0]);
    Assert.AreEqual('Firma', FSection.Queries.View.List.Items[0].SubItems[1]);
    Assert.AreEqual('assignee: meine #Ungelöst', FSection.Queries.View.Text.Text);
    AssertQueryEditCancelled(FSection);
    // „Prüfen“ hat die Sprache erkannt: Sie kommt mit OK in settings.json.
    FSection.Hooks.OnState :=
      function(const AConnection: TAtlasTrackerConnection): TAtlasTrackerTokenStatus
      begin
        Result := TAtlasTrackerTokenStatus.Create(TAtlasTrackerTokenState.Verified, Now, 200);
        Result.Language := 'de';
      end;
    FSection.TrackerCheckDone(FSection.Tables.Connections.Items[0]);
    Assert.AreEqual('de', FSection.Tables.Connections.Items[0].Language);
    mSaved := mSettings;
    mPage.SaveTo(mSaved);
    mIssues := TAtlasTrackerIssuesSettings.From(mSaved);
    Assert.IsTrue(mIssues.IssuesConnections.Contains('"language": "de"'), mIssues.IssuesConnections);
    FSection.Hooks.OnQueryEdit := nil;
    FSection.Hooks.OnState := nil;
  finally
    mHost.Free;
  end;
  mSeenTaken := '';
end;


/// <summary>Zwei Abfragen, erste gewählt; „(alle)“ als Verbindung.</summary>
procedure AssertQueryRows(ASection: TAtlasTrackerSettingsSection; AList: TListView);
begin
  Assert.AreEqual(2, Integer(AList.Items.Count));
  Assert.AreEqual('Standard', AList.Items[0].Caption);
  Assert.AreEqual('assignee: meine #Ungelöst', AList.Items[0].SubItems[0]);
  Assert.AreEqual('', AList.Items[0].SubItems[1], 'ohne Verbindung: überall');
  Assert.AreEqual('Firma', AList.Items[1].SubItems[1]);
  Assert.AreEqual('KASSE', AList.Items[1].SubItems[2]);
  // Erste Zeile gewählt; „(alle)“ als Verbindung.
  Assert.AreEqual('Standard', ASection.Queries.View.Name.Text);
  Assert.AreEqual(0, ASection.Queries.View.Connection.Choice);
  AList.Items[1].Selected := True;
  Assert.AreEqual('#{Aktueller Sprint}', ASection.Queries.View.Text.Text);
  Assert.AreEqual(1, ASection.Queries.View.Connection.Choice);
end;

/// <summary>Doppelter Name wird nicht übernommen, ein neuer erscheint in der Liste.</summary>
procedure CheckQueryRename(ASection: TAtlasTrackerSettingsSection; AList: TListView);
begin
  // Doppelter Name wird nicht übernommen.
  ASection.Queries.View.Name.Text := 'standard';
  Assert.AreEqual(TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.NameTaken),
    ASection.Queries.View.Note.Caption);
  Assert.AreEqual('Sprint', ASection.Tables.Queries.Items[1].Name);
  ASection.Queries.View.Name.Text := 'Aktueller Sprint';
  Assert.AreEqual('Aktueller Sprint', AList.Items[1].Caption);
end;

procedure TTrackerSettingsSectionTests.TrackerQueriesTable;
var
  mHost: TForm;
  mPage: TAtlasSettingsPage;
  mSettings, mSaved: TAtlasPluginSettings;
  mList: TListView;
  mQueries: TArray<TAtlasTrackerQuery>;
begin
  mHost := TForm.CreateNew(nil);
  try
    mPage := TAtlasSettingsPage.Create(mHost);
    mPage.Parent := mHost;
    mPage.HandleNeeded;
    mSettings := TAtlasPluginSettings.Defaults;
    PutSetting(mSettings, 'IssuesConnections',
      '[{"name": "Firma", "provider": "youtrack", "url": "https://youtrack.firma.local"}]');
    mPage.LoadFrom(mSettings);
    // Ohne eigene Abfragen: Hinweis auf die Vorgabe je Anbieter.
    Assert.AreEqual(0, Integer(FSection.Queries.View.List.Items.Count));
    Assert.AreEqual(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesQueriesNone),
      FSection.Queries.View.Note.Caption);
    Assert.IsFalse(FSection.Queries.View.Name.Enabled);
    PutSetting(mSettings, 'IssuesQueries', '[{"name": "Standard", "query": "assignee: meine #Ungelöst"},' +
      ' {"name": "Sprint", "query": "#{Aktueller Sprint}", "connection": "Firma", "project": "KASSE"}]');
    mPage.LoadFrom(mSettings);
    mList := FSection.Queries.View.List;
    AssertQueryRows(FSection, mList);
    CheckQueryRename(FSection, mList);
    // Neue Zeile: ohne Abfrage nicht gespeichert; Leerraum außen fällt weg.
    FSection.Queries.View.Add.Click;
    Assert.AreEqual(3, Integer(mList.Items.Count));
    Assert.AreEqual(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesQueryNew),
      FSection.Queries.View.Name.Text);
    Assert.AreEqual(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesQueryEmpty),
      FSection.Queries.View.Note.Caption);
    mSaved := mSettings;
    mPage.SaveTo(mSaved);
    mQueries := TAtlasTrackerQueries.Read(TAtlasTrackerIssuesSettings.From(mSaved).IssuesQueries);
    Assert.AreEqual(2, Integer(Length(mQueries)), 'ohne Abfrage');
    FSection.Queries.View.Text.Text := '  created by: me #Unresolved ';
    Assert.AreEqual('created by: me #Unresolved', FSection.Tables.Queries.Items[2].Query);
    Assert.AreEqual('', FSection.Queries.View.Note.Caption);
    // Verbindung umbenennen: die Abfrage zieht mit.
    FSection.Connections.View.List.Items[0].Selected := True;
    FSection.Connections.View.Name.Text := 'Werk';
    Assert.AreEqual('Werk', FSection.Tables.Queries.Items[1].Connection);
    // Entfernen, Klappliste aus, speichern.
    mList.Items[0].Selected := True;
    FSection.Queries.View.Remove.Click;
    FSection.Queries.View.Picker.Checked := False;
    mPage.SaveTo(mSaved);
    mQueries := TAtlasTrackerQueries.Read(TAtlasTrackerIssuesSettings.From(mSaved).IssuesQueries);
    Assert.AreEqual(2, Integer(Length(mQueries)), TAtlasTrackerIssuesSettings.From(mSaved).IssuesQueries);
    Assert.AreEqual('Aktueller Sprint', mQueries[0].Name);
    Assert.AreEqual('Werk', mQueries[0].Connection);
    Assert.AreEqual('KASSE', mQueries[0].Project);
    Assert.AreEqual(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesQueryNew), mQueries[1].Name);
    Assert.IsFalse(TAtlasTrackerIssuesSettings.From(mSaved).IssuesQueryPicker);
  finally
    mHost.Free;
  end;
  mQueries := nil;
end;


/// <summary>Geladene Ablaufwerte, global und je Verbindung; andere Adresse behält die Werte der Verbindung.</summary>
procedure AssertWorkflowLoaded(ASection: TAtlasTrackerSettingsSection);
begin
  Assert.IsTrue(ASection.Workflow.View.SyncState.Checked);
  Assert.AreEqual('State', ASection.Workflow.View.StateField.Value);
  Assert.AreEqual('In Arbeit', ASection.Workflow.View.StartState.Value);
  Assert.IsTrue(ASection.Workflow.View.AssignOnStart.Checked);
  Assert.AreEqual('Zur Prüfung, Erledigt', ASection.Workflow.View.EndStates.Text);
  Assert.AreEqual('Erledigt in {branch}.\n{commits}', ASection.Workflow.View.EndComment.Text);
  // Gewählte Verbindung: ihre Werte, leer = global.
  Assert.AreEqual('Status', ASection.Connections.View.StateField.Value);
  Assert.AreEqual('', ASection.Connections.View.StartState.Value);
  Assert.AreEqual('Geprüft', ASection.Connections.View.EndStates.Text);
  Assert.AreEqual('Im Review', ASection.Connections.View.ReviewStates.Text);
  Assert.AreEqual('Zur Prüfung', ASection.Workflow.View.ReviewStates.Text);
  Assert.IsTrue(ASection.Workflow.View.Reopened.Checked, 'Vorgabe an');
  Assert.IsTrue(ASection.Workflow.View.ReviewBuild.Checked, '#2126: Vorgabe an');
  Assert.AreEqual('Geprüft: {build}, {tests}.', ASection.Workflow.View.ReviewComment.Text);
  Assert.IsTrue(ASection.Connections.View.StateField.Enabled);
  ASection.Connections.View.EndStates.Text := 'Geprüft; Abgelehnt';
  Assert.AreEqual(2, Integer(Length(ASection.Tables.Connections.Items[0].EndStates)));
  // Andere Adresse: Zustandsfeld und Zielzustände der Verbindung bleiben (WithUrl).
  ASection.Connections.View.Url.Text := 'https://yt.firma.local';
  Assert.AreEqual('Status', ASection.Tables.Connections.Items[0].StateField);
  Assert.AreEqual('Abgelehnt', ASection.Tables.Connections.Items[0].EndStates[1]);
end;

/// <summary>Gespeicherte Ablaufwerte, global und je Verbindung.</summary>
procedure AssertWorkflowSaved(const ASaved: TAtlasPluginSettings);
var
  mRead: TArray<TAtlasTrackerConnection>;
begin
  Assert.IsFalse(TAtlasTrackerIssuesSettings.From(ASaved).IssuesSyncState);
  Assert.AreEqual('Status', TAtlasTrackerIssuesSettings.From(ASaved).IssuesStateField);
  Assert.AreEqual('Zur Prüfung, Erledigt', TAtlasTrackerIssuesSettings.From(ASaved).IssuesEndStates);
  Assert.AreEqual('Fertig: {pr}', TAtlasTrackerIssuesSettings.From(ASaved).IssuesEndComment);
  Assert.AreEqual('Zur Prüfung, QA', TAtlasTrackerIssuesSettings.From(ASaved).IssuesReviewStates);
  Assert.IsFalse(TAtlasTrackerIssuesSettings.From(ASaved).IssuesReopened);
  Assert.IsFalse(TAtlasTrackerIssuesSettings.From(ASaved).IssuesReviewBuild);
  Assert.AreEqual('Ok: {tests}', TAtlasTrackerIssuesSettings.From(ASaved).IssuesReviewComment);
  mRead := TAtlasTrackerConnections.Read(TAtlasTrackerIssuesSettings.From(ASaved).IssuesConnections);
  Assert.AreEqual('https://yt.firma.local', mRead[0].Url);
  Assert.AreEqual('Status', mRead[0].StateField);
  Assert.AreEqual(2, Integer(Length(mRead[0].EndStates)));
  Assert.AreEqual('Im Review', mRead[0].ReviewStates[0]);
end;

/// <summary>Werte vom Tracker als Vorschläge; ein Fehler lässt die Vorschläge stehen.</summary>
procedure AssertTrackerValuesDone(ASection: TAtlasTrackerSettingsSection);
var
  mValues: TAtlasTrackerValueSet;
begin
  mValues := Default(TAtlasTrackerValueSet);
  mValues.States := TArray<string>.Create('Offen', 'In Arbeit');
  mValues.StateFields := TArray<string>.Create('Status');
  mValues.UserFields := TArray<string>.Create('Zuständig');
  mValues.VersionFields := TArray<string>.Create('Fix versions');
  ASection.TrackerValuesDone('Firma', mValues, '');
  Assert.IsTrue(ASection.Workflow.View.LoadValues.Enabled);
  Assert.AreEqual(2, Integer(Length(ASection.Workflow.View.StartState.Values)));
  Assert.AreEqual('Zuständig', ASection.Workflow.View.AssigneeField.Values[0]);
  Assert.AreEqual('Status', ASection.Connections.View.StateField.Values[0]);
  Assert.AreEqual('Fix versions', ASection.Projects.View.VersionField.Values[0]);
  Assert.AreEqual('Status', ASection.Workflow.View.StateField.Value, 'eingegebener Text bleibt');
  Assert.AreEqual(TAtlasOptionsStrings.Fmt(TAtlasOptionsTextId.SettingsIssuesValuesLoaded, [2, 2]),
    ASection.Workflow.View.ValuesNote.Caption);
  ASection.TrackerValuesDone('Firma', Default(TAtlasTrackerValueSet), 'Keine Rechte');
  Assert.AreEqual(TAtlasOptionsStrings.Fmt(TAtlasOptionsTextId.SettingsIssuesValuesFailed, ['Keine Rechte']),
    ASection.Workflow.View.ValuesNote.Caption);
  Assert.AreEqual(2, Integer(Length(ASection.Workflow.View.StartState.Values)), 'Fehler lässt die Vorschläge');
  Assert.AreEqual(1, Integer(Length(ASection.Projects.View.VersionField.Values)));
end;

procedure TTrackerSettingsSectionTests.TrackerWorkflowSettings;
var
  mHost: TForm;
  mPage: TAtlasSettingsPage;
  mSettings, mSaved: TAtlasPluginSettings;
  mAsked, mField: string;
begin
  mAsked := '';
  mField := '';
  mHost := TForm.CreateNew(nil);
  try
    mPage := TAtlasSettingsPage.Create(mHost);
    mPage.Parent := mHost;
    mPage.HandleNeeded;
    // Alle Steuerelemente auf der Seite Issue-Tracker.
    Assert.AreSame(SheetOf(FSection.General.View.Tracker), SheetOf(FSection.Workflow.View.SyncState));
    Assert.AreSame(SheetOf(FSection.General.View.Tracker), SheetOf(FSection.Workflow.View.EndComment));
    Assert.AreSame(SheetOf(FSection.General.View.Tracker), SheetOf(FSection.Connections.View.StateField));
    mSettings := TAtlasPluginSettings.Defaults;
    PutSetting(mSettings, 'IssuesStartState', 'In Arbeit');
    PutSetting(mSettings, 'IssuesAssignOnStart', True);
    PutSetting(mSettings, 'IssuesEndStates', 'Zur Prüfung, Erledigt');
    PutSetting(mSettings, 'IssuesReviewStates', 'Zur Prüfung');
    PutSetting(mSettings, 'IssuesConnections',
      '[{"name": "Firma", "provider": "youtrack", "url": "https://youtrack.firma.local",' +
      ' "stateField": "Status", "endStates": ["Geprüft"], "reviewStates": ["Im Review"]}]');
    PutSetting(mSettings, 'IssuesProjects', '[{"match": "C:\\Kasse", "connection": "Firma", "project": "KASSE"}]');
    mPage.LoadFrom(mSettings);
    AssertWorkflowLoaded(FSection);
    // Speichern.
    FSection.Workflow.View.SyncState.Checked := False;
    FSection.Workflow.View.StateField.Value := ' Status ';
    FSection.Workflow.View.EndStates.Text := 'Zur Prüfung;; Erledigt';
    FSection.Workflow.View.EndComment.Text := 'Fertig: {pr}';
    // #2126/#2127: Prüfzustände geordnet, Schalter für wieder geöffnete Issues.
    FSection.Workflow.View.ReviewStates.Text := 'Zur Prüfung;; QA';
    FSection.Workflow.View.Reopened.Checked := False;
    FSection.Workflow.View.ReviewBuild.Checked := False;
    FSection.Workflow.View.ReviewComment.Text := 'Ok: {tests}';
    mSaved := mSettings;
    mPage.SaveTo(mSaved);
    AssertWorkflowSaved(mSaved);
    // „Werte vom Tracker laden“: gewählte Verbindung, Zustandsfeld der Verbindung; Ergebnis als Vorschläge.
    FSection.Workflow.View.LoadValues.Click;
    Assert.AreEqual('', mAsked, 'ohne Haken nichts');
    FSection.Hooks.OnValues :=
      procedure(const AConnection: TAtlasTrackerConnection; const AStateField: string)
      begin
        mAsked := AConnection.Name;
        mField := AStateField;
      end;
    FSection.Workflow.View.LoadValues.Click;
    Assert.AreEqual('Firma', mAsked);
    Assert.AreEqual('Status', mField);
    Assert.IsFalse(FSection.Workflow.View.LoadValues.Enabled, 'bis zur Antwort');
    Assert.AreEqual(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesValuesLoading),
      FSection.Workflow.View.ValuesNote.Caption);
    AssertTrackerValuesDone(FSection);
  finally
    mHost.Free;
  end;
  mAsked := '';
  mField := '';
end;


procedure TTrackerSettingsSectionTests.TrackerConnectionFieldsByProvider;
var
  mHost: TForm;
  mPage: TAtlasSettingsPage;
  mSettings: TAtlasPluginSettings;
  mList: TListView;
begin
  mHost := TForm.CreateNew(nil);
  try
    mPage := TAtlasSettingsPage.Create(mHost);
    mPage.Parent := mHost;
    mPage.HandleNeeded;
    // Zeilen so hoch wie Name und Adresse: vorher 180 bzw. 376 Pixel hoch.
    Assert.AreEqual(FSection.Connections.View.Name.Parent.Height, FSection.Connections.View.StateRow.Height);
    Assert.AreEqual(FSection.Connections.View.Name.Parent.Height, FSection.Connections.View.AssigneeRow.Height);
    Assert.AreEqual(FSection.Connections.View.Name.Parent.Height, FSection.Connections.View.StartState.Parent.Height);
    Assert.AreEqual(FSection.Connections.View.Name.Parent.Height, FSection.Connections.View.EndStates.Parent.Height);
    mSettings := TAtlasPluginSettings.Defaults;
    PutSetting(mSettings, 'IssuesConnections',
      '[{"name": "Firma", "provider": "youtrack", "url": "https://youtrack.firma.local"},' +
      ' {"name": "GitHub", "provider": "github", "url": "https://github.com"}]');
    mPage.LoadFrom(mSettings);
    mList := FSection.Connections.View.List;
    // YouTrack: Felder sichtbar.
    Assert.AreEqual('Firma', FSection.Connections.View.Name.Text);
    Assert.IsTrue(FSection.Connections.View.StateRow.Visible, 'YouTrack Zustandsfeld');
    Assert.IsTrue(FSection.Connections.View.AssigneeRow.Visible, 'YouTrack Benutzerfeld');
    // GitHub kennt keine Felder; Zustand beim Beginnen und Zielzustände (Labels) bleiben.
    mList.Items[1].Selected := True;
    Assert.AreEqual('GitHub', FSection.Connections.View.Name.Text);
    Assert.IsFalse(FSection.Connections.View.StateRow.Visible, 'GitHub Zustandsfeld');
    Assert.IsFalse(FSection.Connections.View.AssigneeRow.Visible, 'GitHub Benutzerfeld');
    Assert.IsTrue(FSection.Connections.View.StartState.Parent.Visible);
    Assert.IsTrue(FSection.Connections.View.EndStates.Parent.Visible);
    // Anbieter wechseln (wie eine Auswahl in der Klappliste): GitHub nach YouTrack und zurück.
    FSection.Connections.View.Provider.Choice := 0;
    FSection.Connections.View.Provider.OnChange(FSection.Connections.View.Provider);
    Assert.AreEqual('youtrack', FSection.Tables.Connections.Items[1].Provider);
    Assert.IsTrue(FSection.Connections.View.StateRow.Visible, 'nach Wechsel zu YouTrack');
    FSection.Connections.View.Provider.Choice := 1;
    FSection.Connections.View.Provider.OnChange(FSection.Connections.View.Provider);
    Assert.AreEqual('github', FSection.Tables.Connections.Items[1].Provider);
    Assert.IsFalse(FSection.Connections.View.AssigneeRow.Visible, 'nach Wechsel zu GitHub');
  finally
    mHost.Free;
  end;
end;


procedure TTrackerSettingsSectionTests.CommentEditorSettings;
var
  mHost: TForm;
  mPage: TAtlasSettingsPage;
  mSettings, mSaved: TAtlasPluginSettings;
  mRead: TArray<TAtlasCommentSnippet>;
begin
  mHost := TForm.CreateNew(nil);
  try
    mPage := TAtlasSettingsPage.Create(mHost);
    mPage.Parent := mHost;
    mPage.HandleNeeded;
    Assert.AreSame(SheetOf(FSection.General.View.Tracker), SheetOf(FSection.General.View.CommentEditor));
    Assert.AreSame(SheetOf(FSection.General.View.Tracker), SheetOf(FSection.Snippets.View.List));
    mSettings := TAtlasPluginSettings.Defaults;
    mPage.LoadFrom(mSettings);
    Assert.IsTrue(FSection.General.View.CommentEditor.Checked);
    Assert.AreEqual(2, Integer(FSection.Snippets.View.List.Items.Count), 'zwei Vorgaben');
    Assert.AreEqual('Bitte mit aktuellem Build prüfen', FSection.Snippets.View.List.Items[0].Caption);
    Assert.AreEqual('Bitte mit aktuellem Build prüfen', FSection.Snippets.View.Name.Text, 'erste Zeile gewählt');
    // Hinzufügen, Name und mehrzeiligen Text eingeben.
    FSection.Snippets.View.Add.Click;
    Assert.AreEqual(3, Integer(FSection.Snippets.View.List.Items.Count));
    Assert.AreEqual('Neuer Textbaustein', FSection.Snippets.View.Name.Text);
    FSection.Snippets.View.Name.Text := 'Version';
    FSection.Snippets.View.Text.Text := 'In {version}'#13#10'bitte prüfen';
    Assert.AreEqual('Version', FSection.Snippets.View.List.Items[2].Caption);
    Assert.AreEqual('In {version} ⏎ bitte prüfen', FSection.Snippets.View.List.Items[2].SubItems[0]);
    // Den ersten entfernen.
    FSection.Snippets.View.List.Items[0].Selected := True;
    FSection.Snippets.View.Remove.Click;
    Assert.AreEqual(2, Integer(FSection.Snippets.View.List.Items.Count));
    FSection.General.View.CommentEditor.Checked := False;
    mSaved := mSettings;
    mPage.SaveTo(mSaved);
    Assert.IsFalse(TAtlasTrackerIssuesSettings.From(mSaved).IssuesCommentEditor);
    Assert.IsTrue(TAtlasCommentSnippets.Parse(TAtlasTrackerIssuesSettings.From(mSaved).IssuesCommentSnippets, mRead));
    Assert.AreEqual(2, Integer(Length(mRead)));
    Assert.AreEqual('Behoben in {commit}', mRead[0].Name);
    Assert.AreEqual('In {version}'#10'bitte prüfen', mRead[1].Text, 'Zeilen mit #10');
    // Vorgaben stellen die Liste wieder her; geladen wird, was gespeichert war.
    FSection.Snippets.View.Defaults.Click;
    Assert.AreEqual(2, Integer(FSection.Snippets.View.List.Items.Count));
    Assert.AreEqual('Bitte mit aktuellem Build prüfen', FSection.Snippets.View.List.Items[0].Caption);
    mPage.LoadFrom(mSaved);
    Assert.IsFalse(FSection.General.View.CommentEditor.Checked);
    Assert.AreEqual('Version', FSection.Snippets.View.List.Items[1].Caption);
    // Leere Liste bleibt leer: Felder gesperrt.
    PutSetting(mSaved, 'IssuesCommentSnippets', '[]');
    mPage.LoadFrom(mSaved);
    Assert.AreEqual(0, Integer(FSection.Snippets.View.List.Items.Count));
    Assert.IsFalse(FSection.Snippets.View.Name.Enabled);
    Assert.IsFalse(FSection.Snippets.View.Remove.Enabled);
  finally
    mHost.Free;
  end;
  mRead := nil;
end;


/// <summary>Schalter der Abfragen (#2438, #2439, #2440), der Vorschläge für Arbeitskopien (#1929), der Tags (#3803) und
/// des Sammelbefehls (#3804) auf AValue stellen.</summary>
procedure CheckQueryOptions(ASection: TAtlasTrackerSettingsSection; AValue: Boolean);
begin
  ASection.Queries.View.SavedQueries.Checked := AValue;
  ASection.Queries.View.CountsQueries.Checked := AValue;
  ASection.Queries.View.QueryAssist.Checked := AValue;
  ASection.Queries.View.SuggestPaths.Checked := AValue;
  ASection.General.View.CountsEditor.Checked := AValue;
  ASection.General.View.Tags.Checked := AValue;
  ASection.General.View.BulkCommands.Checked := AValue;
end;

/// <summary>Schalter der Abfragen (#2438, #2439, #2440), der Vorschläge für Arbeitskopien (#1929), der Tags (#3803) und
/// des Sammelbefehls (#3804) stehen auf AExpected.</summary>
procedure AssertQueryOptions(ASection: TAtlasTrackerSettingsSection; AExpected: Boolean);
begin
  Assert.AreEqual(AExpected, ASection.Queries.View.SavedQueries.Checked, 'issues.savedQueries');
  Assert.AreEqual(AExpected, ASection.Queries.View.CountsQueries.Checked, 'issues.counts.queries');
  Assert.AreEqual(AExpected, ASection.Queries.View.QueryAssist.Checked, 'issues.queryAssist');
  Assert.AreEqual(AExpected, ASection.Queries.View.SuggestPaths.Checked, 'issues.suggestPaths');
  Assert.AreEqual(AExpected, ASection.General.View.CountsEditor.Checked, 'issues.counts.editor');
  Assert.AreEqual(AExpected, ASection.General.View.Tags.Checked, 'issues.tags');
  Assert.AreEqual(AExpected, ASection.General.View.BulkCommands.Checked, 'issues.bulkCommands');
end;

/// <summary>Abschnitt mit den Vorgaben geladen.</summary>
procedure AssertSectionDefaults(ASection: TAtlasTrackerSettingsSection);
begin
  Assert.AreEqual(0, ASection.General.View.Tracker.Choice);
  Assert.IsTrue(ASection.Queries.View.Picker.Checked, 'Klappliste an (#1262)');
  Assert.IsTrue(ASection.Queries.View.CreateIssue.Checked, '„Issue anlegen …“ an (#1268)');
  Assert.IsTrue(ASection.Queries.View.CreateIncludeCode.Checked, 'Codeausschnitt vorgeschlagen (#1268)');
  Assert.IsTrue(ASection.Queries.View.CreateDuplicates.Checked, 'ähnliche Issues an (#3805)');
  Assert.IsTrue(ASection.General.View.Login.Checked);
  Assert.IsTrue(ASection.General.View.Rights.Checked);
  Assert.IsTrue(ASection.General.View.Preview.Checked);
  Assert.IsTrue(ASection.General.View.PreviewComments.Checked);
  Assert.IsTrue(ASection.General.View.PreviewIssueLinks.Checked);
  Assert.IsTrue(ASection.General.View.CodeLinks.Checked);
  Assert.IsTrue(ASection.General.View.BlameLinks.Checked);
  Assert.IsTrue(ASection.General.View.BlamePullRequests.Checked);
  Assert.AreEqual('200', ASection.General.View.BlameMaxRevisions.Text);
  Assert.IsFalse(ASection.General.View.Mentions.Checked);
  Assert.IsFalse(ASection.General.View.MentionsComments.Checked);
  Assert.AreEqual(1, ASection.General.View.MentionsMinimumKind.Choice);
  Assert.IsTrue(ASection.General.View.PreviewChecklists.Checked);
  Assert.IsTrue(ASection.General.View.ChecklistStatus.Checked);
  Assert.IsTrue(ASection.General.View.ChecklistTests.Checked);
  Assert.IsFalse(ASection.General.View.ChecklistTestsAuto.Checked, 'Abhaken nur auf Klick');
  Assert.IsTrue(ASection.General.View.FinishCheck.Checked);
  Assert.IsTrue(ASection.General.View.FinishCheckTests.Checked);
  Assert.IsTrue(ASection.General.View.FinishCheckFindings.Checked);
  Assert.AreEqual('20', ASection.General.View.FinishCheckTimeout.Text);
  Assert.IsTrue(ASection.General.View.StatusState.Checked);
  Assert.AreEqual(0, ASection.General.View.SprintOnStart.Choice, 'Sprint beim Beginnen: fragen');
  Assert.IsTrue(ASection.General.View.PreviewLinks.Checked);
  Assert.IsTrue(ASection.General.View.WarnBlocked.Checked);
  Assert.IsTrue(ASection.General.View.Board.Checked);
  Assert.IsTrue(ASection.General.View.BoardConfirmMove.Checked);
  Assert.IsTrue(ASection.General.View.BoardOnlyMine.Checked);
  Assert.IsTrue(ASection.General.View.IdeColors.Checked);
  Assert.IsTrue(ASection.General.View.SprintBurndown.Checked);
  Assert.IsTrue(ASection.General.View.SprintReport.Checked);
  Assert.IsTrue(ASection.General.View.TimeWeek.Checked);
  Assert.IsTrue(ASection.General.View.SprintCompare.Checked);
  Assert.IsTrue(ASection.General.View.PaletteSearch.Checked);
  Assert.IsTrue(ASection.General.View.PreviewDevelopment.Checked);
  Assert.IsTrue(ASection.General.View.PreviewFields.Checked);
  Assert.AreEqual('', ASection.General.View.PreviewHiddenFields.Text);
  Assert.IsTrue(ASection.General.View.PreviewTextFields.Checked);
  Assert.AreEqual('', ASection.General.View.PreviewHiddenTextFields.Text);
  Assert.AreEqual('Akzeptanzkriterien, Acceptance criteria', ASection.General.View.AcceptanceFields.Text);
  Assert.IsTrue(ASection.General.View.PreviewHistory.Checked);
  Assert.IsTrue(ASection.General.View.Avatars.Checked);
  Assert.IsTrue(ASection.General.View.Reactions.Checked);
  Assert.IsFalse(ASection.General.View.Notify.Checked);
  Assert.AreEqual('10', ASection.General.View.NotifyInterval.Text);
  Assert.AreEqual('30', ASection.General.View.NotifyHistoryDays.Text);
  Assert.IsTrue(ASection.General.View.NotifyScope[TAtlasTrackerNotifyPart.Assigned].Checked);
  Assert.IsTrue(ASection.General.View.NotifyScope[TAtlasTrackerNotifyPart.Created].Checked);
  Assert.IsFalse(ASection.General.View.NotifyScope[TAtlasTrackerNotifyPart.Starred].Checked);
  Assert.IsTrue(ASection.General.View.NotifyScope[TAtlasTrackerNotifyPart.Mentioned].Checked);
  Assert.IsTrue(ASection.General.View.Attach.Checked);
  Assert.AreEqual('', ASection.General.View.AttachLogFiles.Text);
  Assert.AreEqual('1920', ASection.General.View.AttachMaxImageWidth.Text);
end;

/// <summary>Alle Werte des Abschnitts umstellen.</summary>
procedure EditSection(ASection: TAtlasTrackerSettingsSection);
begin
  ASection.General.View.Tracker.Choice := 2;
  ASection.Queries.View.Picker.Checked := False;
  ASection.Queries.View.CreateIssue.Checked := False;
  ASection.Queries.View.CreateIncludeCode.Checked := False;
  ASection.Queries.View.CreateDuplicates.Checked := False;
  ASection.General.View.Login.Checked := False;
  ASection.General.View.Rights.Checked := False;
  ASection.General.View.PreviewComments.Checked := False;
  ASection.General.View.PreviewIssueLinks.Checked := False;
  ASection.General.View.CodeLinks.Checked := False;
  ASection.General.View.BlameLinks.Checked := False;
  ASection.General.View.BlamePullRequests.Checked := False;
  ASection.General.View.BlameMaxRevisions.Text := '50';
  ASection.General.View.Mentions.Checked := True;
  ASection.General.View.MentionsComments.Checked := True;
  ASection.General.View.MentionsMinimumKind.Choice := 2;
  ASection.General.View.PreviewChecklists.Checked := False;
  ASection.General.View.ChecklistStatus.Checked := False;
  ASection.General.View.ChecklistTests.Checked := False;
  ASection.General.View.ChecklistTestsAuto.Checked := True;
  ASection.General.View.FinishCheckFindings.Checked := False;
  ASection.General.View.FinishCheckTimeout.Text := ' 30 ';
  ASection.General.View.StatusState.Checked := False;
  ASection.General.View.SprintOnStart.Choice := 2;
  ASection.General.View.PreviewLinks.Checked := False;
  ASection.General.View.WarnBlocked.Checked := False;
  ASection.General.View.Board.Checked := False;
  ASection.General.View.BoardConfirmMove.Checked := False;
  ASection.General.View.BoardOnlyMine.Checked := False;
  ASection.General.View.IdeColors.Checked := False;
  ASection.General.View.SprintBurndown.Checked := False;
  ASection.General.View.SprintReport.Checked := False;
  ASection.General.View.TimeWeek.Checked := False;
  ASection.General.View.SprintCompare.Checked := False;
  ASection.General.View.PaletteSearch.Checked := False;
  ASection.General.View.PreviewDevelopment.Checked := False;
  ASection.General.View.PreviewFields.Checked := False;
  ASection.General.View.PreviewHiddenFields.Text := ' Geschätzter Aufwand, Behoben in ';
  ASection.General.View.PreviewTextFields.Checked := False;
  ASection.General.View.PreviewHiddenTextFields.Text := ' Notiz ';
  ASection.General.View.AcceptanceFields.Text := ' Fertig ';
  ASection.General.View.PreviewHistory.Checked := False;
  ASection.General.View.Avatars.Checked := False;
  ASection.General.View.Reactions.Checked := False;
  ASection.General.View.Notify.Checked := True;
  ASection.General.View.NotifyInterval.Text := ' 15 ';
  ASection.General.View.NotifyHistoryDays.Text := ' 0 ';
  ASection.General.View.NotifyScope[TAtlasTrackerNotifyPart.Created].Checked := False;
  ASection.General.View.NotifyScope[TAtlasTrackerNotifyPart.Starred].Checked := True;
end;

/// <summary>Umgestellte Werte gespeichert und normalisiert.</summary>
procedure AssertSectionSaved(const ASaved: TAtlasPluginSettings);
begin
  Assert.AreEqual('youtrack', TAtlasTrackerIssuesSettings.From(ASaved).IssuesTracker);
  Assert.IsFalse(TAtlasTrackerIssuesSettings.From(ASaved).IssuesQueryPicker);
  Assert.IsFalse(ASaved.IssuesCreate, 'Befehl abschaltbar (#1268)');
  Assert.IsFalse(TAtlasTrackerIssuesSettings.From(ASaved).IssuesCreateIncludeCode);
  Assert.IsFalse(TAtlasTrackerIssuesSettings.From(ASaved).IssuesCreateDuplicates);
  Assert.IsFalse(TAtlasTrackerIssuesSettings.From(ASaved).TrackerLogin);
  Assert.IsFalse(TAtlasTrackerIssuesSettings.From(ASaved).IssuesRights);
  Assert.IsTrue(TAtlasTrackerIssuesSettings.From(ASaved).IssuesPreview);
  Assert.IsFalse(TAtlasTrackerIssuesSettings.From(ASaved).IssuesPreviewComments);
  Assert.IsFalse(TAtlasTrackerIssuesSettings.From(ASaved).IssuesPreviewIssueLinks);
  Assert.IsFalse(TAtlasIssueLinksSettings.From(ASaved).IssuesCodeLinks);
  Assert.IsFalse(TAtlasIssueLinksSettings.From(ASaved).IssuesBlameLinks);
  Assert.IsFalse(TAtlasTrackerShellSettings.From(ASaved).IssuesBlamePullRequests);
  Assert.AreEqual(50, TAtlasIssueLinksSettings.From(ASaved).IssuesBlameMaxRevisions);
  Assert.IsTrue(TAtlasTrackerIssuesSettings.From(ASaved).IssuesMentions);
  Assert.IsTrue(TAtlasTrackerIssuesSettings.From(ASaved).IssuesMentionsComments);
  Assert.AreEqual('line', TAtlasTrackerIssuesSettings.From(ASaved).IssuesMentionsMinimumKind);
  Assert.IsFalse(TAtlasTrackerIssuesSettings.From(ASaved).IssuesPreviewChecklists);
  Assert.IsFalse(TAtlasTrackerIssuesSettings.From(ASaved).IssuesChecklistStatus);
  Assert.IsFalse(TAtlasTrackerIssuesSettings.From(ASaved).IssuesChecklistTests);
  Assert.IsTrue(TAtlasTrackerIssuesSettings.From(ASaved).IssuesChecklistTestsAutoCheck);
  Assert.IsTrue(TAtlasTrackerIssuesSettings.From(ASaved).IssuesFinishCheck);
  Assert.IsFalse(TAtlasTrackerIssuesSettings.From(ASaved).IssuesFinishCheckFindings);
  Assert.AreEqual(30, TAtlasTrackerIssuesSettings.From(ASaved).IssuesFinishCheckTimeoutSeconds);
  Assert.IsFalse(TAtlasTrackerIssuesSettings.From(ASaved).IssuesStatusState);
  Assert.AreEqual('never', TAtlasTrackerIssuesSettings.From(ASaved).IssuesSprintOnStart);
  Assert.IsFalse(TAtlasTrackerIssuesSettings.From(ASaved).IssuesPreviewLinks);
  Assert.IsFalse(TAtlasTrackerIssuesSettings.From(ASaved).IssuesWarnBlocked);
  Assert.IsFalse(TAtlasTrackerIssuesSettings.From(ASaved).IssuesBoard);
  Assert.IsFalse(TAtlasTrackerIssuesSettings.From(ASaved).IssuesBoardConfirmMove);
  Assert.IsFalse(TAtlasTrackerIssuesSettings.From(ASaved).IssuesBoardOnlyMine);
  Assert.IsFalse(ASaved.IssuesIdeColors);
  Assert.IsFalse(TAtlasTrackerIssuesSettings.From(ASaved).IssuesSprintBurndown);
  Assert.IsFalse(TAtlasTrackerIssuesSettings.From(ASaved).IssuesSprintReport);
  Assert.IsFalse(TAtlasTrackerIssuesSettings.From(ASaved).IssuesTimeWeek);
  Assert.IsFalse(TAtlasTrackerIssuesSettings.From(ASaved).IssuesSprintCompare);
  Assert.IsFalse(TAtlasTrackerIssuesSettings.From(ASaved).IssuesPaletteSearch);
  Assert.IsFalse(TAtlasTrackerIssuesSettings.From(ASaved).IssuesPreviewDevelopment);
  Assert.IsFalse(TAtlasTrackerIssuesSettings.From(ASaved).IssuesPreviewFields);
  Assert.AreEqual('Geschätzter Aufwand, Behoben in', TAtlasTrackerIssuesSettings.From(
    ASaved).IssuesPreviewHiddenFields);
  Assert.IsFalse(TAtlasTrackerIssuesSettings.From(ASaved).IssuesPreviewTextFields);
  Assert.AreEqual('Notiz', TAtlasTrackerIssuesSettings.From(ASaved).IssuesPreviewHiddenTextFields);
  Assert.AreEqual('Fertig', TAtlasTrackerIssuesSettings.From(ASaved).IssuesAcceptanceFields);
  Assert.IsFalse(TAtlasTrackerIssuesSettings.From(ASaved).IssuesPreviewHistory);
  Assert.IsFalse(TAtlasTrackerShellSettings.From(ASaved).IssuesAvatars);
  Assert.IsFalse(TAtlasTrackerIssuesSettings.From(ASaved).IssuesReactions);
  Assert.IsTrue(TAtlasTrackerIssuesSettings.From(ASaved).IssuesNotify);
  Assert.AreEqual(15, TAtlasTrackerIssuesSettings.From(ASaved).IssuesNotifyIntervalMinutes);
  Assert.AreEqual(0, TAtlasTrackerIssuesSettings.From(ASaved).IssuesNotifyHistoryDays);
  Assert.AreEqual('assigned,starred,mentioned', TAtlasTrackerIssuesSettings.From(ASaved).IssuesNotifyScope);
end;

/// <summary>Abschnitt nach erneutem Laden.</summary>
procedure AssertSectionReloaded(ASection: TAtlasTrackerSettingsSection);
begin
  Assert.AreEqual(2, ASection.General.View.Tracker.Choice);
  Assert.IsFalse(ASection.General.View.Login.Checked);
  Assert.IsFalse(ASection.General.View.Rights.Checked);
  Assert.IsFalse(ASection.General.View.PreviewComments.Checked);
  Assert.IsFalse(ASection.General.View.PreviewIssueLinks.Checked);
  Assert.IsFalse(ASection.General.View.CodeLinks.Checked);
  Assert.IsFalse(ASection.General.View.BlameLinks.Checked);
  Assert.IsFalse(ASection.General.View.BlamePullRequests.Checked);
  Assert.AreEqual('50', ASection.General.View.BlameMaxRevisions.Text);
  Assert.IsTrue(ASection.General.View.Mentions.Checked);
  Assert.IsTrue(ASection.General.View.MentionsComments.Checked);
  Assert.AreEqual(2, ASection.General.View.MentionsMinimumKind.Choice);
  Assert.IsFalse(ASection.General.View.PreviewChecklists.Checked);
  Assert.IsFalse(ASection.General.View.ChecklistStatus.Checked);
  Assert.IsFalse(ASection.General.View.ChecklistTests.Checked);
  Assert.IsTrue(ASection.General.View.ChecklistTestsAuto.Checked);
  Assert.IsFalse(ASection.General.View.StatusState.Checked);
  Assert.AreEqual(2, ASection.General.View.SprintOnStart.Choice);
  Assert.IsFalse(ASection.General.View.PreviewLinks.Checked);
  Assert.IsFalse(ASection.General.View.WarnBlocked.Checked);
  Assert.IsFalse(ASection.General.View.Board.Checked);
  Assert.IsFalse(ASection.General.View.BoardConfirmMove.Checked);
  Assert.IsFalse(ASection.General.View.BoardOnlyMine.Checked);
  Assert.IsFalse(ASection.General.View.IdeColors.Checked);
  Assert.IsFalse(ASection.General.View.SprintBurndown.Checked);
  Assert.IsFalse(ASection.General.View.SprintReport.Checked);
  Assert.IsFalse(ASection.General.View.TimeWeek.Checked);
  Assert.IsFalse(ASection.General.View.SprintCompare.Checked);
  Assert.IsFalse(ASection.General.View.PaletteSearch.Checked);
  Assert.IsFalse(ASection.General.View.PreviewDevelopment.Checked);
  Assert.IsFalse(ASection.General.View.PreviewFields.Checked);
  Assert.AreEqual('Geschätzter Aufwand, Behoben in', ASection.General.View.PreviewHiddenFields.Text);
  Assert.IsFalse(ASection.General.View.PreviewTextFields.Checked);
  Assert.AreEqual('Notiz', ASection.General.View.PreviewHiddenTextFields.Text);
  Assert.AreEqual('Fertig', ASection.General.View.AcceptanceFields.Text);
  Assert.IsFalse(ASection.General.View.PreviewHistory.Checked);
  Assert.IsFalse(ASection.General.View.Avatars.Checked);
  Assert.IsFalse(ASection.General.View.Reactions.Checked);
  Assert.IsTrue(ASection.General.View.Notify.Checked);
  Assert.AreEqual('0', ASection.General.View.NotifyHistoryDays.Text);
  Assert.IsFalse(ASection.General.View.NotifyScope[TAtlasTrackerNotifyPart.Created].Checked);
  Assert.IsTrue(ASection.General.View.NotifyScope[TAtlasTrackerNotifyPart.Starred].Checked);
end;

procedure TTrackerSettingsSectionTests.SettingsRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSettings, mSaved: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(mSettings);
    AssertSectionDefaults(FSection);
    AssertQueryOptions(FSection, True);
    EditSection(FSection);
    CheckQueryOptions(FSection, False);
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    AssertSectionSaved(mSaved);
    mPage.LoadFrom(mSaved);
    AssertSectionReloaded(FSection);
    AssertQueryOptions(FSection, False);
    mPage.SaveTo(mSaved);
  finally
    mPage.Free;
  end;
end;



initialization
  TDUnitX.RegisterTestFixture(TTrackerSettingsSectionTests);

end.
