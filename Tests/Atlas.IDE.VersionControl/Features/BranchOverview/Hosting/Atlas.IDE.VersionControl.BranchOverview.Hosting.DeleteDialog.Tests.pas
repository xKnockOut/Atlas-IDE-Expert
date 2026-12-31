/// <summary>Dialog „Branches löschen“ (#2586): Haken und Nachricht nur, wo sie gelten; die Vorschau zeigt genau den
/// Auftrag.</summary>
unit Atlas.IDE.VersionControl.BranchOverview.Hosting.DeleteDialog.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.BranchOverview.Contract,
  Atlas.IDE.VersionControl.BranchOverview.Hosting.DeleteDialog;

type
  /// <summary>TAtlasBranchDeleteDialog, ohne ihn zu zeigen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasBranchDeleteDialogTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Dialog des Tests; nil vor Open.</summary>
    FDialog: TAtlasBranchDeleteDialog;
    /// <summary>Dialog für die Branches AIndexes aus AData anlegen.</summary>
    procedure Open(const AData: TAtlasBranchOverviewData; const AIndexes: TArray<Integer>);
    /// <summary>Befehle der Vorschau, mit „|“ getrennt.</summary>
    function Commands: string;
  public
    /// <summary>Deutsche Texte für den Vergleich.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt den Dialog frei und stellt die Sprache zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Haken nur git branch -d; jeder Haken nimmt seine Branches dazu.</summary>
    [Test]
    procedure ChecksExtendCommands;
    /// <summary>Haken ohne passende Branches fehlen.</summary>
    [Test]
    procedure ShowsOnlyUsefulChecks;
    /// <summary>Braucht jeder Branch erst einen Haken, ist „Löschen“ so lange gesperrt.</summary>
    [Test]
    procedure RunNeedsCommands;
    /// <summary>SVN: Nachricht mit {name} statt der Haken.</summary>
    [Test]
    procedure SvnAsksForMessage;
    /// <summary>SVN: Zu einem Branch ohne eigene Commits behauptet die Nachricht keinen Merge.</summary>
    [Test]
    procedure SvnMessageOfUnusedBranch;
    /// <summary>Die Eingabetaste direkt nach dem Öffnen löscht nichts.</summary>
    [Test]
    procedure StartsOnCancel;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Branches,
  Atlas.IDE.VersionControl.BranchOverview.Providers.Plan,
  Atlas.IDE.VersionControl.BranchOverview.Internals.Plan.Tests;

/// <summary>Ein gemergter Branch in SVN.</summary>
function SvnBranches: TAtlasBranchOverviewData;
begin
  Result := Default(TAtlasBranchOverviewData);
  Result.Kind := TAtlasVcsKind.Svn;
  Result.SvnFolder := 'Kasse/branches';
  Result.Main := 'Kasse/trunk';
  Result.Base := 'Kasse/trunk';
  SetLength(Result.Branches, 1);
  Result.Branches[0] := Default(TAtlasVcsBranchStatus);
  Result.Branches[0].Name := 'KASSE-41';
  Result.Branches[0].LocalName := 'KASSE-41';
  Result.Branches[0].Tip := '48231';
  Result.Branches[0].State := TAtlasVcsBranchMergeState.Contained;
end;

{ TAtlasBranchDeleteDialogTests }

procedure TAtlasBranchDeleteDialogTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasBranchDeleteDialogTests.TearDown;
begin
  FreeAndNil(FDialog);
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasBranchDeleteDialogTests.Open(const AData: TAtlasBranchOverviewData; const AIndexes: TArray<Integer>);
var
  mPlan: IAtlasBranchOverviewPlan;
begin
  mPlan := TAtlasBranchOverviewPlanProvider.Create;
  FDialog := TAtlasBranchDeleteDialog.CreateDialog(nil, mPlan, AData, AIndexes);
end;

function TAtlasBranchDeleteDialogTests.Commands: string;
begin
  Result := Trim(FDialog.Commands.Text).Replace(#13#10, '|').Replace(#10, '|');
end;

procedure TAtlasBranchDeleteDialogTests.ChecksExtendCommands;
begin
  Open(SampleBranches, [cMerged, cSquash, cRemoteMerged]);
  Assert.AreEqual('git branch -d feature/kasse-41', Commands);
  Assert.AreEqual('1 Branch wird gelöscht:', FDialog.HeaderLabel.Caption);
  FDialog.ForcedBox.Checked := True;
  Assert.AreEqual('git branch -d feature/kasse-41|git branch -D fix/squash', Commands);
  FDialog.RemoteBox.Checked := True;
  Assert.IsTrue(Commands.EndsWith(' origin --delete refs/heads/feature/kasse-41'), Commands);
  Assert.IsTrue(Commands.Contains('|git push --force-with-lease=refs/heads/feature/kasse-41:'), Commands);
  Assert.AreEqual('3 Branches werden gelöscht:', FDialog.HeaderLabel.Caption);
  Assert.IsTrue(FDialog.Request.ConfirmEquivalent);
  Assert.IsTrue(FDialog.Request.IncludeRemote);
end;

procedure TAtlasBranchDeleteDialogTests.ShowsOnlyUsefulChecks;
begin
  Open(SampleBranches, [cMerged]);
  Assert.IsNull(FDialog.ForcedBox);
  Assert.IsNull(FDialog.RemoteBox);
  Assert.IsNull(FDialog.MessageEdit);
end;

procedure TAtlasBranchDeleteDialogTests.RunNeedsCommands;
begin
  Open(SampleBranches, [cSquash]);
  Assert.IsFalse(FDialog.RunButton.Enabled);
  Assert.AreEqual('So wird kein Branch gelöscht:', FDialog.HeaderLabel.Caption);
  FDialog.ForcedBox.Checked := True;
  Assert.IsTrue(FDialog.RunButton.Enabled);
end;

procedure TAtlasBranchDeleteDialogTests.SvnAsksForMessage;
begin
  Open(SvnBranches, [0]);
  Assert.IsNull(FDialog.ForcedBox);
  Assert.IsNull(FDialog.RemoteBox);
  Assert.AreEqual('Branch {name} gemergt, gelöscht', FDialog.MessageEdit.Text);
  FDialog.MessageEdit.Text := 'Weg: {name}';
  Assert.IsTrue(Commands.Contains('Weg: KASSE-41'), Commands);
  Assert.AreEqual('1 Branch wird auf dem Server gelöscht:', FDialog.HeaderLabel.Caption);
end;

procedure TAtlasBranchDeleteDialogTests.SvnMessageOfUnusedBranch;
var
  mData: TAtlasBranchOverviewData;
begin
  mData := SvnBranches;
  mData.Branches[0].State := TAtlasVcsBranchMergeState.Unused;
  Open(mData, [0]);
  Assert.AreEqual('Branch {name} gelöscht', FDialog.MessageEdit.Text);
end;

procedure TAtlasBranchDeleteDialogTests.StartsOnCancel;
begin
  Open(SampleBranches, [cMerged]);
  Assert.IsTrue(FDialog.ActiveControl = FDialog.CancelButton);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBranchDeleteDialogTests);

end.
