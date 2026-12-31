/// <summary>Frame des Fensters „Atlas-Branches“ (#2586): Zeilen, gesperrte Befehle, Aufträge an den Ablauf.</summary>
unit Atlas.IDE.VersionControl.BranchOverview.Hosting.Frame.Tests;

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.BranchOverview.Hosting.Frame;

type
  /// <summary>TAtlasBranchOverviewFrame in einem Formular, das nicht gezeigt wird.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasBranchOverviewFrameTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Formular, das dem Frame ein Fenster gibt.</summary>
    FForm: TForm;
    /// <summary>Frame unter Test; gehört FForm.</summary>
    FFrame: TAtlasBranchOverviewFrame;
    /// <summary>Aufträge an den Ablauf, z. B. „switch 3|“ und „delete 1,2|“.</summary>
    FCalls: string;
    /// <summary>Nur die Zeile ARow wählen.</summary>
    procedure Select(ARow: Integer);
  public
    /// <summary>Frame mit Fenster, Beispieldaten und mitschreibenden Rückrufen; deutsche Texte.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt das Formular samt Frame frei und stellt die Sprache zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Eine Zeile je Branch, dazu die Zahlen in der Statuszeile.</summary>
    [Test]
    procedure ShowsRowsAndCounts;
    /// <summary>Ein Hinweis ersetzt die Liste; danach kommen die Zeilen wieder.</summary>
    [Test]
    procedure NoticeReplacesList;
    /// <summary>„Umschalten“ nicht für den aktuellen Branch, sonst mit dem gewählten.</summary>
    [Test]
    procedure SwitchesToSelectedBranch;
    /// <summary>„Gemergte löschen“ und „Auswahl löschen“ melden die löschbaren Branches.</summary>
    [Test]
    procedure DeletesMergedOrSelected;
    /// <summary>Während der Ablauf arbeitet, ist jeder Befehl gesperrt.</summary>
    [Test]
    procedure BusyLocksCommands;
    /// <summary>Eine Messung ändert nur ihre Zeile.</summary>
    [Test]
    procedure MeasuredBranchUpdatesRow;
    /// <summary>„Nur gemergte“: Eine Messung füllt die Liste nur neu, wenn der Branch jetzt dazugehört; sonst bleiben
    /// ihre Zeilen stehen.</summary>
    [Test]
    procedure MergedFilterRefillsOnlyForNewRows;
    /// <summary>Nachgereichte Issues füllen die Spalte; die Auswahl bleibt.</summary>
    [Test]
    procedure LateIssuesKeepSelection;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Controls,
  Atlas.VersionControl.Repository.Contract.Branches,
  Atlas.IDE.Base.Foundation.IssueWork,
  Atlas.IDE.VersionControl.BranchOverview.Contract,
  Atlas.IDE.VersionControl.BranchOverview.Providers.Plan,
  Atlas.IDE.VersionControl.BranchOverview.Internals.Plan.Tests;

const
  /// <summary>Unterspalten „Stand“ und „Issue“ (SubItems zählt ohne die erste Spalte).</summary>
  cStateItem = 0;
  cIssueItem = 5;

{ TAtlasBranchOverviewFrameTests }

procedure TAtlasBranchOverviewFrameTests.Setup;
var
  mPlan: IAtlasBranchOverviewPlan;
  mHandlers: TAtlasBranchOverviewHandlers;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FCalls := '';
  FForm := TForm.CreateNew(nil);
  FForm.Width := 900;
  FForm.Height := 500;
  FFrame := TAtlasBranchOverviewFrame.Create(FForm);
  FFrame.Parent := FForm;
  FFrame.Align := alClient;
  mHandlers := Default(TAtlasBranchOverviewHandlers);
  mHandlers.Switch :=
    procedure(AIndex: Integer)
    begin
      FCalls := FCalls + Format('switch %d|', [AIndex]);
    end;
  mHandlers.Delete :=
    procedure(AIndexes: TArray<Integer>)
    var
      mIndex: Integer;
    begin
      FCalls := FCalls + 'delete';
      for mIndex in AIndexes do
      begin
        FCalls := FCalls + ' ' + IntToStr(mIndex);
      end;
      FCalls := FCalls + '|';
    end;
  mPlan := TAtlasBranchOverviewPlanProvider.Create;
  FFrame.Bind(mPlan, mHandlers);
  FFrame.HandleNeeded;
  FFrame.List.HandleNeeded;
  FFrame.SetData(SampleBranches, 'Kasse', False);
end;

procedure TAtlasBranchOverviewFrameTests.TearDown;
begin
  FreeAndNil(FForm);
  FFrame := nil;
  FCalls := '';
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasBranchOverviewFrameTests.Select(ARow: Integer);
begin
  FFrame.List.ClearSelection;
  FFrame.List.Items[ARow].Selected := True;
end;

procedure TAtlasBranchOverviewFrameTests.ShowsRowsAndCounts;
begin
  Assert.AreEqual(8, Integer(FFrame.List.Items.Count));
  Assert.AreEqual('main', FFrame.List.Items[cMain].Caption);
  Assert.AreEqual('gleichwertig enthalten', FFrame.List.Items[cSquash].SubItems[cStateItem]);
  Assert.AreEqual('#44', FFrame.List.Items[cOpen].SubItems[cIssueItem]);
  Assert.IsTrue(string(FFrame.StatusLabel.Caption).StartsWith('Kasse (Git) · 8 Branches'),
    FFrame.StatusLabel.Caption);
end;

procedure TAtlasBranchOverviewFrameTests.NoticeReplacesList;
begin
  FFrame.ShowNotice('Kasse', 'Branches werden gelesen …');
  Assert.AreEqual(0, Integer(FFrame.List.Items.Count));
  Assert.AreEqual('Branches werden gelesen …', FFrame.EmptyNote.Caption);
  Assert.AreEqual('Kasse', FFrame.StatusLabel.Caption);
  Assert.IsFalse(FFrame.MergedButton.Enabled);
  FFrame.SetData(SampleBranches, 'Kasse', False);
  Assert.AreEqual(8, Integer(FFrame.List.Items.Count));
end;

procedure TAtlasBranchOverviewFrameTests.SwitchesToSelectedBranch;
begin
  Select(cMain);
  Assert.IsFalse(FFrame.SwitchButton.Enabled, 'aktueller Branch');
  Select(cOpen);
  Assert.IsTrue(FFrame.SwitchButton.Enabled);
  FFrame.SwitchButton.Click;
  Assert.AreEqual(Format('switch %d|', [cOpen]), FCalls);
end;

procedure TAtlasBranchOverviewFrameTests.DeletesMergedOrSelected;
begin
  Select(cOpen);
  Assert.IsFalse(FFrame.SelectedButton.Enabled, 'nicht gemergt');
  FFrame.MergedButton.Click;
  Select(cSquash);
  FFrame.SelectedButton.Click;
  Assert.AreEqual(Format('delete %d %d %d|delete %d|', [cMerged, cSquash, cRemoteMerged, cSquash]), FCalls);
end;

procedure TAtlasBranchOverviewFrameTests.BusyLocksCommands;
begin
  Select(cSquash);
  FFrame.SetBusy(True);
  Assert.IsFalse(FFrame.SwitchButton.Enabled);
  Assert.IsFalse(FFrame.MergedButton.Enabled);
  Assert.IsFalse(FFrame.SelectedButton.Enabled);
  FFrame.SetBusy(False);
  Assert.IsTrue(FFrame.SwitchButton.Enabled);
  Assert.IsTrue(FFrame.SelectedButton.Enabled);
end;

procedure TAtlasBranchOverviewFrameTests.MeasuredBranchUpdatesRow;
var
  mBranch: TAtlasVcsBranchStatus;
begin
  mBranch := SampleBranches.Branches[cRemoteOpen];
  Assert.AreEqual('nicht ermittelt', FFrame.List.Items[cRemoteOpen].SubItems[cStateItem]);
  mBranch.State := TAtlasVcsBranchMergeState.Contained;
  FFrame.SetBranch(cRemoteOpen, mBranch, False);
  Assert.AreEqual('gemergt', FFrame.List.Items[cRemoteOpen].SubItems[cStateItem]);
  Assert.AreEqual(8, Integer(FFrame.List.Items.Count));
end;

procedure TAtlasBranchOverviewFrameTests.MergedFilterRefillsOnlyForNewRows;
const
  cMergedFilter = 3;
var
  mBranch: TAtlasVcsBranchStatus;
begin
  FFrame.FilterBox.HandleNeeded;
  FFrame.SetData(SampleBranches, 'Kasse', True);
  FFrame.FilterBox.ItemIndex := cMergedFilter;
  FFrame.FilterBox.OnChange(FFrame.FilterBox);
  Assert.AreEqual(4, Integer(FFrame.List.Items.Count));
  // Ein Neuaufbau verlöre die Beschriftung, die nur in der Zeile steht.
  FFrame.List.Items[0].Caption := 'steht noch';
  mBranch := SampleBranches.Branches[cOpen];
  FFrame.SetBranch(cOpen, mBranch, True);
  Assert.AreEqual('steht noch', FFrame.List.Items[0].Caption);
  mBranch.State := TAtlasVcsBranchMergeState.Contained;
  FFrame.SetBranch(cOpen, mBranch, True);
  Assert.AreEqual(5, Integer(FFrame.List.Items.Count));
  Assert.AreEqual('feature/kasse-41', FFrame.List.Items[0].Caption);
end;

procedure TAtlasBranchOverviewFrameTests.LateIssuesKeepSelection;
var
  mIssues: TArray<TAtlasIssueWorkInfo>;
begin
  Select(cMerged);
  SetLength(mIssues, Length(SampleBranches.Branches));
  mIssues[cMerged].Key := '#41';
  FFrame.SetIssues(mIssues);
  Assert.AreEqual('#41', FFrame.List.Items[cMerged].SubItems[cIssueItem]);
  Assert.AreEqual(1, Integer(Length(FFrame.SelectedBranches)));
  Assert.AreEqual(cMerged, FFrame.SelectedBranches[0]);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBranchOverviewFrameTests);

end.
