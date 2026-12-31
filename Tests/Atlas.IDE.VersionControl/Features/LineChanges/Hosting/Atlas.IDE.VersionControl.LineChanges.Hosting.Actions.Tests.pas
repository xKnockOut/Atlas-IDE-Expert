/// <summary>Tests für die Befehle zu einem Block der Änderungsmarken (#898): wann es sie gibt und was sie
/// melden.</summary>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.Actions.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.LineChanges.Contract.Watch,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Actions,
  Atlas.Tests.LineWatchFake;

type
  /// <summary>Tests von TAtlasLineActions mit einem Stand über nachgestellter Arbeitskopie.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLineActionsTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Umgebung des Stands.</summary>
    FFake: TFakeLineWatch;
    /// <summary>Verglichene Datei.</summary>
    FWatch: IAtlasLineWatch;
    /// <summary>Prüfling.</summary>
    FActions: TAtlasLineActions;
    /// <summary>Zeilen in der Meldungsansicht.</summary>
    FMessages: TArray<string>;
  public
    /// <summary>Verglichene Datei: Block 0 ist gestaged, Block 1 nicht.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt alles frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>„Block stagen“ fehlt unter SVN und ohne Arbeitskopie, ohne Marken und ausgeschaltet.</summary>
    [Test]
    procedure StageOnlyUnderGit;
    /// <summary>Stagen gibt es nur für einen Block, der noch nicht im Staging-Bereich steht.</summary>
    [Test]
    procedure AvailablePerBlock;
    /// <summary>Block an der Zeile; -1 ohne.</summary>
    [Test]
    procedure ChangeAtLine;
    /// <summary>Kein Block und ein laufender Vergleich stehen in der Meldungsansicht.</summary>
    [Test]
    procedure CheckTellsWhy;
    /// <summary>Stagen meldet nur, was nicht ging.</summary>
    [Test]
    procedure StageTellsOnlyFailures;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.LineChanges.Contract.Staging,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Services,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Texts;

{ TAtlasLineActionsTests }

procedure TAtlasLineActionsTests.Setup;
var
  mServices: TAtlasLineChangesServices;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FMessages := nil;
  FFake := TFakeLineWatch.Create;
  FWatch := FFake.Ready;
  mServices := Default(TAtlasLineChangesServices);
  mServices.Message :=
    procedure(AText: string)
    begin
      FMessages := FMessages + TArray<string>.Create(AText);
    end;
  FActions := TAtlasLineActions.Create(FWatch, mServices);
end;

procedure TAtlasLineActionsTests.TearDown;
begin
  FreeAndNil(FActions);
  FWatch := nil;
  FreeAndNil(FFake);
  FMessages := nil;
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasLineActionsTests.StageOnlyUnderGit;
begin
  Assert.IsTrue(TAtlasLineActions.StageOffered(True, True, TAtlasVcsKind.Git));
  Assert.IsFalse(TAtlasLineActions.StageOffered(True, True, TAtlasVcsKind.Svn));
  Assert.IsFalse(TAtlasLineActions.StageOffered(True, True, TAtlasVcsKind.None));
  Assert.IsFalse(TAtlasLineActions.StageOffered(False, True, TAtlasVcsKind.Git));
  Assert.IsFalse(TAtlasLineActions.StageOffered(True, False, TAtlasVcsKind.Git));
end;

procedure TAtlasLineActionsTests.AvailablePerBlock;
begin
  Assert.AreEqual('Zurücksetzen', string.Join('|', TAtlasLineActions.Captions(FActions.Available(0))));
  Assert.AreEqual('Zurücksetzen|Block stagen', string.Join('|', TAtlasLineActions.Captions(FActions.Available(1))));
end;

procedure TAtlasLineActionsTests.ChangeAtLine;
begin
  Assert.AreEqual(-1, FActions.ChangeAt(0));
  Assert.AreEqual(0, FActions.ChangeAt(1));
  Assert.AreEqual(1, FActions.ChangeAt(3));
  FFake.Text := 'a';
  FFake.Track(FWatch);
  Assert.AreEqual(-1, FActions.ChangeAt(1), 'der Vergleich gilt nicht mehr');
end;

procedure TAtlasLineActionsTests.CheckTellsWhy;
begin
  Assert.IsTrue(FActions.Check(1));
  Assert.AreEqual(0, Integer(Length(FMessages)));
  Assert.IsFalse(FActions.Check(-1));
  FFake.Text := 'a';
  Assert.IsFalse(FActions.Check(1), 'seit dem letzten Takt getippt');
  Assert.AreEqual(TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.NoChangeHere) + '|' +
    TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.CompareRunning), string.Join('|', FMessages));
end;

procedure TAtlasLineActionsTests.StageTellsOnlyFailures;
begin
  FActions.Run(TAtlasLineAction.Stage, 1);
  FFake.StepAll;
  Assert.AreEqual(0, Integer(Length(FMessages)), 'Erfolg zeigen die Marken');
  FActions.Run(TAtlasLineAction.Stage, 0);
  Assert.AreEqual(TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.StageUpToDate), string.Join('|',
    FMessages));
  FMessages := nil;
  FFake.StageOutcome := TAtlasStageOutcome.Unencodable;
  FActions.Run(TAtlasLineAction.Stage, 1);
  // Die Antwort kommt auch an, wenn es die Befehle nicht mehr gibt.
  FreeAndNil(FActions);
  FFake.StepAll;
  Assert.AreEqual(TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.StageUnencodable), string.Join('|',
    FMessages));
  FMessages := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLineActionsTests);

end.
