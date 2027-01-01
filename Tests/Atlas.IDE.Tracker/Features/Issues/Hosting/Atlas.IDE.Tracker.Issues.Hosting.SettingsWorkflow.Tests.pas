/// <summary>Tests des Teils Zustand im Tracker auf einer einfachen Seite.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.SettingsWorkflow.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsWorkflow,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsRows.TestSupport;

type
  /// <summary>Eingaben des Teils erreichen Tabelle und Einstellungen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerSettingsWorkflowTests = class
  private
    /// <summary>Seite mit Tabellen und Haken.</summary>
    FBench: TTrackerSettingsBench;
    /// <summary>Prüfling.</summary>
    FPart: TAtlasTrackerWorkflowPart;
  public
    /// <summary>Teil auf der Seite anlegen und zeigen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Teil vor der Seite freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Geladene Werte kommen beim Speichern wieder heraus; Listen ohne Leerzeichen zu viel.</summary>
    [Test]
    procedure ValuesSurviveLoadAndSave;
    /// <summary>„Beim Beginnen“ bietet im GitHub-Projekt dessen Optionen an, sonst die Labels.</summary>
    [Test]
    procedure StartValuesFollowTheTarget;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Tests.SettingsValues,
  Atlas.IDE.Tracker.Issues.Contract.ValueSet,
  Atlas.Text.Lists;

{ TAtlasTrackerSettingsWorkflowTests }

procedure TAtlasTrackerSettingsWorkflowTests.Setup;
begin
  FBench := TTrackerSettingsBench.Create;
  FPart := TAtlasTrackerWorkflowPart.Create(FBench.Rows, FBench.Hooks, FBench.Tables);
  FPart.Build;
end;

procedure TAtlasTrackerSettingsWorkflowTests.TearDown;
begin
  FreeAndNil(FPart);
  FreeAndNil(FBench);
end;

procedure TAtlasTrackerSettingsWorkflowTests.ValuesSurviveLoadAndSave;
var
  mValues: IAtlasSettingsValues;
begin
  mValues := TFakeSettingsValues.Create;
  mValues.WriteString(TAtlasTrackerWorkflowPart.cStateFieldKey, 'Status');
  mValues.WriteString(TAtlasTrackerWorkflowPart.cEndCommentKey, 'Fertig: {kurztitel}');
  FPart.Load(mValues);
  Assert.AreEqual('Fertig: {kurztitel}', FPart.View.EndComment.Text);
  FPart.View.EndStates.Text := 'Fertig ,  Abgelehnt';
  FPart.Save(mValues);
  Assert.AreEqual('Status', mValues.ReadString(TAtlasTrackerWorkflowPart.cStateFieldKey));
  Assert.AreEqual('Fertig: {kurztitel}', mValues.ReadString(TAtlasTrackerWorkflowPart.cEndCommentKey));
  Assert.AreEqual(2, Integer(Length(TTextLists.Parse(mValues.ReadString(TAtlasTrackerWorkflowPart.cEndStatesKey)))));
end;

procedure TAtlasTrackerSettingsWorkflowTests.StartValuesFollowTheTarget;
var
  mValues: TAtlasTrackerValueSet;
begin
  mValues := Default(TAtlasTrackerValueSet);
  mValues.States := TArray<string>.Create('bug');
  Assert.AreEqual('bug', string.Join('|', TAtlasTrackerWorkflowPart.StartValues(mValues, True)), 'ohne Projekt');
  mValues.ProjectStates := TArray<string>.Create('Todo', 'Done');
  Assert.AreEqual('Todo|Done', string.Join('|', TAtlasTrackerWorkflowPart.StartValues(mValues, True)));
  Assert.AreEqual('bug', string.Join('|', TAtlasTrackerWorkflowPart.StartValues(mValues, False)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerSettingsWorkflowTests);

end.
