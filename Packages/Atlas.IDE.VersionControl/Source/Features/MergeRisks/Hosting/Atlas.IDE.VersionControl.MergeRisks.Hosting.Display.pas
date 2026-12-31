/// <summary>Anzeige der Merge-Risiken (#3637): Meldungen in Worten, Leiste und Ergebnisfenster.</summary>
unit Atlas.IDE.VersionControl.MergeRisks.Hosting.Display;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.VersionControl.MergeRisks.Contract,
  Atlas.IDE.VersionControl.MergeRisks.Contract.Flow,
  Atlas.IDE.VersionControl.MergeRisks.Hosting.BarView;

type
  /// <summary>IAtlasMergeRisksDisplay über Meldungsansicht, Leiste und Ergebnisfenster.</summary>
  TAtlasMergeRisksDisplay = class(TInterfacedObject, IAtlasMergeRisksDisplay)
  private
    FReport: TProc<string>;
    FBar: IAtlasMergeRisksBar;
    FResults: IAtlasResultsItems;
  public
    /// <summary>AReport schreibt in die Meldungsansicht, ABar ist die Leiste, AResults das Ergebnisfenster (nil
    /// ohne).</summary>
    constructor Create(const AReport: TProc<string>; const ABar: IAtlasMergeRisksBar;
      const AResults: IAtlasResultsItems);
    /// <inheritdoc/>
    procedure TellBusy;
    /// <inheritdoc/>
    procedure TellOtherBranch(const ATarget: TAtlasVcsMergeTarget);
    /// <inheritdoc/>
    procedure TellNoTarget(const ATarget: TAtlasVcsMergeTarget);
    /// <inheritdoc/>
    procedure TellRunning(const ATarget: TAtlasVcsMergeTarget);
    /// <inheritdoc/>
    procedure TellReport(const ATarget: TAtlasVcsMergeTarget; const AReport: TAtlasMergeRiskReport);
    /// <inheritdoc/>
    procedure TellUnsaved;
    /// <inheritdoc/>
    procedure TellMerging(const ATarget: TAtlasVcsMergeTarget);
    /// <inheritdoc/>
    procedure TellOutcome(const ATarget: TAtlasVcsMergeTarget; AOutcome: TAtlasVcsMergeOutcome);
    /// <inheritdoc/>
    procedure ShowBar(const ATarget: TAtlasVcsMergeTarget; const AReport: TAtlasMergeRiskReport;
      const AOnButton: TProc<TAtlasMergeRiskButton>);
    /// <inheritdoc/>
    procedure HideBar;
    /// <inheritdoc/>
    procedure RefreshBar;
    /// <inheritdoc/>
    procedure ShowResults(const ATarget: TAtlasVcsMergeTarget; const AReport: TAtlasMergeRiskReport);
  end;

implementation

uses
  Atlas.IDE.VersionControl.MergeRisks.Hosting.Captions,
  Atlas.IDE.VersionControl.MergeRisks.Hosting.Texts;

{ TAtlasMergeRisksDisplay }

constructor TAtlasMergeRisksDisplay.Create(const AReport: TProc<string>; const ABar: IAtlasMergeRisksBar;
  const AResults: IAtlasResultsItems);
begin
  inherited Create;
  FReport := AReport;
  FBar := ABar;
  FResults := AResults;
end;

procedure TAtlasMergeRisksDisplay.TellBusy;
begin
  FReport(TAtlasMergeRisksTexts.Text(TAtlasMergeRisksTextId.Busy));
end;

procedure TAtlasMergeRisksDisplay.TellOtherBranch(const ATarget: TAtlasVcsMergeTarget);
begin
  FReport(TAtlasMergeRisksTexts.Fmt(TAtlasMergeRisksTextId.OtherBranch, [ATarget.Branch]));
end;

procedure TAtlasMergeRisksDisplay.TellNoTarget(const ATarget: TAtlasVcsMergeTarget);
begin
  FReport(TAtlasMergeRisksCaptions.NoTarget(ATarget));
end;

procedure TAtlasMergeRisksDisplay.TellRunning(const ATarget: TAtlasVcsMergeTarget);
begin
  FReport(TAtlasMergeRisksTexts.Fmt(TAtlasMergeRisksTextId.Running, [ATarget.MainBranch]));
end;

procedure TAtlasMergeRisksDisplay.TellReport(const ATarget: TAtlasVcsMergeTarget;
  const AReport: TAtlasMergeRiskReport);
begin
  FReport(TAtlasMergeRisksCaptions.Report(ATarget, AReport));
end;

procedure TAtlasMergeRisksDisplay.TellUnsaved;
begin
  FReport(TAtlasMergeRisksTexts.Text(TAtlasMergeRisksTextId.Unsaved));
end;

procedure TAtlasMergeRisksDisplay.TellMerging(const ATarget: TAtlasVcsMergeTarget);
begin
  FReport(TAtlasMergeRisksTexts.Fmt(TAtlasMergeRisksTextId.Merging, [ATarget.Name, ATarget.Branch]));
end;

procedure TAtlasMergeRisksDisplay.TellOutcome(const ATarget: TAtlasVcsMergeTarget; AOutcome: TAtlasVcsMergeOutcome);
begin
  FReport(TAtlasMergeRisksCaptions.Outcome(ATarget, AOutcome));
end;

procedure TAtlasMergeRisksDisplay.ShowBar(const ATarget: TAtlasVcsMergeTarget; const AReport: TAtlasMergeRiskReport;
  const AOnButton: TProc<TAtlasMergeRiskButton>);
var
  mView: TAtlasMergeRiskBarView;
begin
  mView := TAtlasMergeRisksCaptions.Bar(ATarget, AReport);
  // Die Leiste braucht einen offenen Code-Editor, die Meldungsansicht nicht.
  FReport(mView.Text);
  FBar.Show(mView, AOnButton);
end;

procedure TAtlasMergeRisksDisplay.HideBar;
begin
  FBar.Hide;
end;

procedure TAtlasMergeRisksDisplay.RefreshBar;
begin
  FBar.Refresh;
end;

procedure TAtlasMergeRisksDisplay.ShowResults(const ATarget: TAtlasVcsMergeTarget;
  const AReport: TAtlasMergeRiskReport);
begin
  if FResults <> nil then
  begin
    FResults.ShowItems(TAtlasMergeRisksCaptions.Results(ATarget, AReport));
  end;
end;

end.
