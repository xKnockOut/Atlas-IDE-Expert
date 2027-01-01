/// <summary>Teile der Seite Versionsverwaltung ohne den Optionsdialog: Besitzer, einfache Gruppen, Regeln der
/// Externals und „Hinzufügen …“ der Tabelle Projekte.</summary>
unit Atlas.IDE.VersionControl.Settings.Hosting.Part.Tests;

interface

uses
  System.Classes,
  System.Generics.Collections,
  Vcl.Forms,
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Contract.SectionHost,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Tests.SettingsSectionHost,
  Atlas.IDE.VersionControl.Settings.Hosting.Part;

type
  /// <summary>Optionsseite, die sich die Schlüssel der gebundenen Zeilen merkt.</summary>
  TVcsPartHost = class(TFakeSettingsSectionHost, IAtlasSettingsSectionHost)
  private
    FKeys: string;
  public
    /// <inheritdoc/>
    function AddSwitch(const AKey, ACaption: string): TComponent;
    /// <inheritdoc/>
    function AddNumber(const AKey, ACaption: string): TComponent;
    /// <inheritdoc/>
    function AddText(const AKey, ACaption: string): TComponent;
    /// <inheritdoc/>
    function AddChoice(const AKey, ACaption: string; const ACaptions, AValues: TArray<string>): TComponent;
    /// <summary>Schlüssel in der Reihenfolge der Zeilen, je mit „;“ dahinter.</summary>
    property Keys: string read FKeys;
  end;

  /// <summary>Teile der Seite Versionsverwaltung auf einer Attrappe der Optionsseite.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasVcsSettingsPartTests = class
  private
    FForm: TForm;
    FFake: TVcsPartHost;
    FHost: IAtlasSettingsSectionHost;
    FValues: IAtlasSettingsValues;
    FParts: TObjectList<TAtlasVcsSettingsPart>;
    FOwner: TAtlasVcsSettingsOwner;
    /// <summary>Teil APart in den Abschnitt stellen und seine Zeilen anlegen.</summary>
    procedure Add(APart: TAtlasVcsSettingsPart);
  public
    /// <summary>Formular, Attrappe der Seite und Besitzer der Teile.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Teile lösen, dann Besitzer und Formular freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Der Besitzer findet einen Teil über seine Klasse; ein fehlender ist ein Programmierfehler.</summary>
    [Test]
    procedure OwnerFindsPartByClass;
    /// <summary>Gruppen Commit, Prüfung und Vergleich: Schlüssel in der Reihenfolge der Seite.</summary>
    [Test]
    procedure CommitsBindTheirKeys;
    /// <summary>Gruppe „Lokaler Verlauf“: Schlüssel in der Reihenfolge der Seite.</summary>
    [Test]
    procedure LocalHistoryBindsItsKeys;
    /// <summary>Gruppe „Merge-Konflikte“: Schlüssel und Auswahl; nach dem Schließen bleibt kein Verweis.</summary>
    [Test]
    procedure ConflictsReleaseTheirChoice;
    /// <summary>Regeln der Externals: laden, ändern, speichern; die Änderung frischt die Punkte der Seite auf.
    /// </summary>
    [Test]
    procedure ExternalRulesRoundTrip;
    /// <summary>Ungültige Regelzeile: Hinweis unter dem Feld, gespeichert bleiben die bisherigen Regeln.</summary>
    [Test]
    procedure InvalidExternalRuleKeepsStoredOnes;
    /// <summary>Tabelle Projekte: ohne Ereignis kein Projekt, mit Ereignis Zeilen der Teamdatei nach den
    /// persönlichen.</summary>
    [Test]
    procedure ProjectRowsIncludeTeamFile;
    /// <summary>„Hinzufügen …“: Datei und Ordner mit Art „auto“, Abbruch ohne Zeile.</summary>
    [Test]
    procedure AddMenuAddsChosenPath;
    /// <summary>„Aktuelles Projekt“ ohne aktives Projekt: Hinweis statt Zeile.</summary>
    [Test]
    procedure AddCurrentWithoutProjectShowsNote;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Projects.Contract.VersionControl,
  Atlas.Tests.SettingsValues,
  Atlas.IDE.VersionControl.Framework.Projects.Mappings,
  Atlas.IDE.VersionControl.Settings.Contract.Tables,
  Atlas.IDE.VersionControl.Settings.Providers.Tables,
  Atlas.IDE.VersionControl.Settings.Hosting.Branch,
  Atlas.IDE.VersionControl.Settings.Hosting.Commits,
  Atlas.IDE.VersionControl.Settings.Hosting.Conflicts,
  Atlas.IDE.VersionControl.Settings.Hosting.LocalHistory,
  Atlas.IDE.VersionControl.Settings.Hosting.ProjectAdd,
  Atlas.IDE.VersionControl.Settings.Hosting.ProjectTable;

type
  /// <summary>Tabelle Projekte ohne Steuerelemente: hält fest, was „Hinzufügen …“ verlangt.</summary>
  TProjectTableProbe = class(TAtlasVcsProjectTablePart)
  private
    FAdded: string;
    FNote: string;
  public
    /// <inheritdoc/>
    procedure RefreshVcsProjects; override;
    /// <inheritdoc/>
    procedure VcsProjectAdd(const AMatch, AProvider: string); override;
    /// <inheritdoc/>
    procedure ShowVcsProjectNote(const AText: string); override;
  end;

{ TProjectTableProbe }

procedure TProjectTableProbe.RefreshVcsProjects;
begin
  ReadVcsContext;
end;

procedure TProjectTableProbe.VcsProjectAdd(const AMatch, AProvider: string);
begin
  FAdded := FAdded + AMatch + '=' + AProvider + ';';
end;

procedure TProjectTableProbe.ShowVcsProjectNote(const AText: string);
begin
  FNote := AText;
end;

{ TVcsPartHost }

function TVcsPartHost.AddSwitch(const AKey, ACaption: string): TComponent;
begin
  FKeys := FKeys + AKey + ';';
  Result := inherited AddSwitch(AKey, ACaption);
end;

function TVcsPartHost.AddNumber(const AKey, ACaption: string): TComponent;
begin
  FKeys := FKeys + AKey + ';';
  Result := inherited AddNumber(AKey, ACaption);
end;

function TVcsPartHost.AddText(const AKey, ACaption: string): TComponent;
begin
  FKeys := FKeys + AKey + ';';
  Result := inherited AddText(AKey, ACaption);
end;

function TVcsPartHost.AddChoice(const AKey, ACaption: string; const ACaptions, AValues: TArray<string>): TComponent;
begin
  FKeys := FKeys + AKey + ';';
  Result := inherited AddChoice(AKey, ACaption, ACaptions, AValues);
end;

{ TAtlasVcsSettingsPartTests }

procedure TAtlasVcsSettingsPartTests.Setup;
begin
  FForm := TForm.CreateNew(nil);
  FFake := TVcsPartHost.Create(FForm);
  FHost := FFake;
  FValues := TFakeSettingsValues.Create;
  FParts := TObjectList<TAtlasVcsSettingsPart>.Create;
  FOwner := TAtlasVcsSettingsOwner.CreateFor(FHost, FParts);
end;

procedure TAtlasVcsSettingsPartTests.TearDown;
var
  mPart: TAtlasVcsSettingsPart;
begin
  for mPart in FParts do
  begin
    mPart.Attached(nil);
  end;
  FreeAndNil(FOwner);
  FreeAndNil(FParts);
  FValues := nil;
  FHost := nil;
  FFake := nil;
  FreeAndNil(FForm);
end;

procedure TAtlasVcsSettingsPartTests.Add(APart: TAtlasVcsSettingsPart);
begin
  FParts.Add(APart);
  APart.Attached(FOwner);
  APart.Build;
end;

procedure TAtlasVcsSettingsPartTests.OwnerFindsPartByClass;
var
  mCommits: TAtlasSettingsVcsCommitsPart;
begin
  mCommits := TAtlasSettingsVcsCommitsPart.Create;
  Add(TAtlasSettingsVcsLocalHistoryPart.Create);
  Add(mCommits);
  Assert.AreSame(mCommits, FOwner.Part<TAtlasSettingsVcsCommitsPart>);
  Assert.WillRaise(
    procedure
    begin
      FOwner.Part<TAtlasSettingsVcsConflictsPart>;
    end, EArgumentException);
end;

procedure TAtlasVcsSettingsPartTests.CommitsBindTheirKeys;
begin
  Add(TAtlasSettingsVcsCommitsPart.Create);
  Assert.AreEqual('vcs.commitMessage.fillDialog;vcs.checkChanges.beforeCommit;vcs.checkChanges.changedLinesOnly;' +
    'vcs.commitSplit;vcs.structuredDiff;vcs.structuredDiff.hideMoved;', FFake.Keys);
end;

procedure TAtlasVcsSettingsPartTests.LocalHistoryBindsItsKeys;
begin
  Add(TAtlasSettingsVcsLocalHistoryPart.Create);
  Assert.AreEqual('vcs.localHistory;vcs.localHistory.days;vcs.localHistory.maxMB;vcs.localHistory.exclude;',
    FFake.Keys);
end;

procedure TAtlasVcsSettingsPartTests.ConflictsReleaseTheirChoice;
var
  mPart: TAtlasSettingsVcsConflictsPart;
begin
  mPart := TAtlasSettingsVcsConflictsPart.Create;
  Add(mPart);
  Assert.AreEqual('vcs.conflicts.enabled;vcs.conflicts.blockBuild;vcs.conflicts.markResolved;', FFake.Keys);
  Assert.IsNotNull(mPart.MarkResolved);
  mPart.Attached(nil);
  Assert.IsNull(mPart.MarkResolved);
end;

procedure TAtlasVcsSettingsPartTests.ExternalRulesRoundTrip;
var
  mPart: TAtlasSettingsVcsBranchPart;
  mStored: string;
begin
  mPart := TAtlasSettingsVcsBranchPart.Create;
  Add(mPart);
  mPart.VcsExternalsRules.Text := '^/Packages/Basis = keep';
  mPart.VcsExternalsRules.OnChange(mPart.VcsExternalsRules);
  Assert.IsTrue(FFake.Changes > 0, 'Punkte der Seite neu');
  Assert.AreEqual('', mPart.VcsExternalsRulesError.Caption);
  mPart.Save(FValues);
  mStored := FValues.ReadString(TAtlasSettingsVcsBranchPart.cRulesKey);
  Assert.Contains(mStored, '^/Packages/Basis');
  mPart.VcsExternalsRules.Text := '';
  mPart.Load(FValues);
  Assert.Contains(mPart.VcsExternalsRules.Text, '^/Packages/Basis = keep');
end;

procedure TAtlasVcsSettingsPartTests.InvalidExternalRuleKeepsStoredOnes;
var
  mPart: TAtlasSettingsVcsBranchPart;
begin
  mPart := TAtlasSettingsVcsBranchPart.Create;
  Add(mPart);
  FValues.WriteString(TAtlasSettingsVcsBranchPart.cRulesKey, 'bisher');
  mPart.VcsExternalsRules.Text := '^/Packages/Basis = fragen';
  mPart.VcsExternalsRules.OnChange(mPart.VcsExternalsRules);
  Assert.Contains(mPart.VcsExternalsRulesError.Caption, '^/Packages/Basis = fragen');
  mPart.Save(FValues);
  Assert.AreEqual('bisher', FValues.ReadString(TAtlasSettingsVcsBranchPart.cRulesKey));
end;

procedure TAtlasVcsSettingsPartTests.ProjectRowsIncludeTeamFile;
var
  mTable: TProjectTableProbe;
begin
  mTable := TProjectTableProbe.Create;
  Add(mTable);
  mTable.RefreshVcsProjects;
  Assert.AreEqual('', mTable.VcsContext.ProjectFile);
  Assert.AreEqual(0, Integer(Length(mTable.VcsProjectRows)));
  mTable.OnVcsContext :=
    function: TAtlasVcsProjectContext
    begin
      Result := TAtlasVcsProjectContext.Empty;
      Result.ProjectFile := 'C:\Projekte\Kasse\Kasse.dproj';
      SetLength(Result.Team, 1);
      Result.Team[0] := TAtlasVcsProjects.TeamMapping(Result.ProjectFile, 'git', 'main');
    end;
  mTable.RefreshVcsProjects;
  Assert.AreEqual(1, Integer(Length(mTable.VcsProjectRows)));
  Assert.IsTrue(mTable.VcsProjectRows[0].Team);
end;

procedure TAtlasVcsSettingsPartTests.AddMenuAddsChosenPath;
var
  mTable: TProjectTableProbe;
  mAdd: TAtlasSettingsVcsProjectAddPart;
  mCancel: Boolean;
begin
  mCancel := False;
  mTable := TProjectTableProbe.Create;
  Add(mTable);
  mAdd := TAtlasSettingsVcsProjectAddPart.Create(TAtlasVcsSettingsTables.Create as IAtlasVcsSettingsTables);
  Add(mAdd);
  mAdd.AddButtons(FForm);
  mAdd.OnBrowseProject :=
    function(AFolder: Boolean; out APath: string): Boolean
    begin
      APath := 'D:\Projekt.dproj';
      if AFolder then
      begin
        APath := 'D:\Ordner';
      end;
      Result := not mCancel;
    end;
  mAdd.AddMenu.Items[0].Click;
  mAdd.AddMenu.Items[1].Click;
  Assert.AreEqual('D:\Projekt.dproj=auto;D:\Ordner=auto;', mTable.FAdded);
  mCancel := True;
  mAdd.AddMenu.Items[0].Click;
  Assert.AreEqual('D:\Projekt.dproj=auto;D:\Ordner=auto;', mTable.FAdded, 'Abbruch');
end;

procedure TAtlasVcsSettingsPartTests.AddCurrentWithoutProjectShowsNote;
var
  mTable: TProjectTableProbe;
  mAdd: TAtlasSettingsVcsProjectAddPart;
begin
  mTable := TProjectTableProbe.Create;
  Add(mTable);
  mAdd := TAtlasSettingsVcsProjectAddPart.Create(TAtlasVcsSettingsTables.Create as IAtlasVcsSettingsTables);
  Add(mAdd);
  mAdd.AddButtons(FForm);
  mAdd.AddCurrentButton.Click;
  Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.SettingsIssuesProjectNoProject), mTable.FNote);
  Assert.AreEqual('', mTable.FAdded);
  mAdd.AllowCurrent(False);
  Assert.IsFalse(mAdd.AddCurrentButton.Enabled);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsSettingsPartTests);

end.
