/// <summary>Texte der Merge-Risiken ohne VCL und Open Tools API: Leiste, Meldungen und Liste für das
/// Ergebnisfenster.</summary>
/// <remarks>
/// Texte der Merge-Risiken (#3637) ohne VCL und Open Tools API: Leiste in langer und kurzer Fassung, Meldungen zu
/// Prüfung und Zusammenführen und die Liste für das Ergebnisfenster (Textkonflikte zuerst, dann je Datei die Stellen
/// mit dem Commit, der sie bricht). Leiste und Ablauf zeigen nur, was hier entsteht.</remarks>
unit Atlas.IDE.VersionControl.MergeRisks.Hosting.Captions;

interface

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Editor.NoticeBar,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.VersionControl.MergeRisks.Contract,
  Atlas.IDE.VersionControl.MergeRisks.Hosting.BarView;

type
  /// <summary>Texte und Einträge aus Ziel und Bericht.</summary>
  TAtlasMergeRisksCaptions = class
  public const
    /// <summary>Besitzer der Liste im Ergebnisfenster.</summary>
    cResultsOwner = 'mergeRisks';
  public
    /// <summary>Zustand der Leiste zu AReport: Risiken oder, ohne Prüfung, der Grund.</summary>
    class function Bar(const ATarget: TAtlasVcsMergeTarget; const AReport: TAtlasMergeRiskReport):
      TAtlasMergeRiskBarView; static;
    /// <summary>Meldung nach einer Prüfung ohne Risiken oder ohne Ergebnis.</summary>
    class function Report(const ATarget: TAtlasVcsMergeTarget; const AReport: TAtlasMergeRiskReport): string; static;
    /// <summary>Warum es für ATarget nichts zu prüfen gibt.</summary>
    class function NoTarget(const ATarget: TAtlasVcsMergeTarget): string; static;
    /// <summary>Meldung nach dem Zusammenführen.</summary>
    class function Outcome(const ATarget: TAtlasVcsMergeTarget; AOutcome: TAtlasVcsMergeOutcome): string; static;
    /// <summary>Liste für das Ergebnisfenster.</summary>
    class function Results(const ATarget: TAtlasVcsMergeTarget; const AReport: TAtlasMergeRiskReport):
      TAtlasResultsItemList; static;
    /// <summary>Knöpfe der Leiste zum Zustand AView, von links nach rechts.</summary>
    class function Buttons(const AView: TAtlasMergeRiskBarView): TArray<TAtlasMergeRiskButton>; static;
    /// <summary>Inhalt der Hinweisleiste zum Zustand AView; ihre Knöpfe stehen wie in Buttons.</summary>
    class function Notice(const AView: TAtlasMergeRiskBarView): TAtlasNoticeView; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.PathKeys,
  Atlas.IDE.VersionControl.MergeRisks.Hosting.Texts;

const
  /// <summary>Die Prüfung lief, aber nicht für alles.</summary>
  cPartlyChecked = [TAtlasMergeRiskState.NamesUnchecked, TAtlasMergeRiskState.Partial];

/// <summary>AOne bei genau einem, sonst AMany; beide nehmen Hauptbranch und Zahl.</summary>
function Counted(AOne, AMany: TAtlasMergeRisksTextId; const AMain: string; ACount: Integer): string;
begin
  if ACount = 1 then
  begin
    Result := TAtlasMergeRisksTexts.Fmt(AOne, [AMain, ACount]);
  end
  else
  begin
    Result := TAtlasMergeRisksTexts.Fmt(AMany, [AMain, ACount]);
  end;
end;

/// <summary>Satz zu Textkonflikten und Stellen; nur für Berichte mit Risiken.</summary>
function RiskText(const AMain: string; const AReport: TAtlasMergeRiskReport): string;
begin
  if AReport.Conflicts = nil then
  begin
    Exit(Counted(TAtlasMergeRisksTextId.RiskOne, TAtlasMergeRisksTextId.RiskMany, AMain,
      Length(AReport.Findings)) + '.');
  end;
  Result := Counted(TAtlasMergeRisksTextId.ConflictOne, TAtlasMergeRisksTextId.ConflictMany, AMain,
    Length(AReport.Conflicts));
  if AReport.Findings <> nil then
  begin
    Result := Result + ', ' + Counted(TAtlasMergeRisksTextId.AlsoRiskOne, TAtlasMergeRisksTextId.AlsoRiskMany, AMain,
      Length(AReport.Findings));
  end;
  Result := Result + '.';
end;

/// <summary>RiskText in Kurzform für schmale Editorfenster.</summary>
function ShortRiskText(const AMain: string; const AReport: TAtlasMergeRiskReport): string;
begin
  Result := '';
  if AReport.Conflicts <> nil then
  begin
    Result := Counted(TAtlasMergeRisksTextId.ShortConflictOne, TAtlasMergeRisksTextId.ShortConflictMany, AMain,
      Length(AReport.Conflicts));
  end;
  if (AReport.Conflicts <> nil) and (AReport.Findings <> nil) then
  begin
    Result := Result + ', ';
  end;
  if AReport.Findings <> nil then
  begin
    Result := Result + Counted(TAtlasMergeRisksTextId.ShortRiskOne, TAtlasMergeRisksTextId.ShortRiskMany, AMain,
      Length(AReport.Findings));
  end;
  Result := Result + '.';
end;

/// <summary>Warum die Prüfung nicht oder nur zum Teil lief, als Satz.</summary>
function ReasonText(const AReport: TAtlasMergeRiskReport): string;
const
  cReasons: array[TAtlasMergeRiskState] of TAtlasMergeRisksTextId = (TAtlasMergeRisksTextId.ReasonFailed,
    TAtlasMergeRisksTextId.ReasonNames, TAtlasMergeRisksTextId.ReasonPartial, TAtlasMergeRisksTextId.ReasonOldGit,
    TAtlasMergeRisksTextId.ReasonServerMissing, TAtlasMergeRisksTextId.ReasonTimedOut,
    TAtlasMergeRisksTextId.ReasonFailed);
begin
  Result := TAtlasMergeRisksTexts.Text(cReasons[AReport.State]);
  if (AReport.State = TAtlasMergeRiskState.Failed) and (AReport.Reason <> '') then
  begin
    Result := AReport.Reason;
  end;
  if not Result.EndsWith('.') then
  begin
    Result := Result + '.';
  end;
end;

/// <summary>Satz ohne Risiken zu einer Prüfung, die nicht oder nur zum Teil lief, mit dem Grund.</summary>
function UncheckedText(const AMain: string; const AReport: TAtlasMergeRiskReport): string;
const
  cTexts: array[Boolean] of TAtlasMergeRisksTextId = (TAtlasMergeRisksTextId.Unchecked,
    TAtlasMergeRisksTextId.PartlyChecked);
begin
  Result := TAtlasMergeRisksTexts.Fmt(cTexts[AReport.State in cPartlyChecked], [AMain, ReasonText(AReport)]);
end;

/// <summary>UncheckedText in Kurzform für schmale Editorfenster.</summary>
function ShortUncheckedText(const AReport: TAtlasMergeRiskReport): string;
const
  cTexts: array[Boolean] of TAtlasMergeRisksTextId = (TAtlasMergeRisksTextId.ShortUnchecked,
    TAtlasMergeRisksTextId.ShortPartlyChecked);
begin
  Result := TAtlasMergeRisksTexts.Text(cTexts[AReport.State in cPartlyChecked]);
end;

/// <summary>AText, bei gescheitertem Abruf mit dem Zusatz, dass der letzte Stand gilt.</summary>
function WithStaleNote(const ATarget: TAtlasVcsMergeTarget; const AText: string): string;
begin
  Result := AText;
  if ATarget.Stale then
  begin
    Result := Result + ' ' + TAtlasMergeRisksTexts.Text(TAtlasMergeRisksTextId.StaleNote);
  end;
end;

/// <summary>Neue Gruppe ACaption zu AFileName ('' ohne) ohne Einträge.</summary>
function NewGroup(const ACaption, AFileName: string): TAtlasResultsItemGroup;
begin
  Result := Default(TAtlasResultsItemGroup);
  Result.Caption := ACaption;
  Result.FileName := AFileName;
end;

/// <summary>Hängt AGroup einen Eintrag an; ALine ab 0.</summary>
procedure AddItem(var AGroup: TAtlasResultsItemGroup; const ACaption, AFileName: string; ALine: Integer);
var
  mItem: TAtlasResultsItem;
begin
  mItem := Default(TAtlasResultsItem);
  mItem.Id := Format('%s:%d:%d', [AFileName, ALine, Length(AGroup.Items)]);
  mItem.Caption := ACaption;
  mItem.FileName := AFileName;
  mItem.Line := ALine;
  AGroup.Items := AGroup.Items + [mItem];
end;

/// <summary>Zeile einer Stelle: Zeilennummer, Meldung und, wenn bekannt, der Commit.</summary>
function FindingText(const AFinding: TAtlasMergeRiskFinding): string;
begin
  Result := Format('%d: %s', [AFinding.Line, AFinding.Message]);
  if AFinding.Commit <> '' then
  begin
    Result := TAtlasMergeRisksTexts.Fmt(TAtlasMergeRisksTextId.ResultsCommit,
      [Result, AFinding.Commit, AFinding.CommitTitle]);
  end;
end;

/// <summary>Platz der Gruppe zu AFileName in AGroups; legt sie bei Bedarf hinten an.</summary>
function GroupIndex(var AGroups: TArray<TAtlasResultsItemGroup>; const AFileName: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AGroups) do
  begin
    if TPathKeys.Same(AGroups[mIndex].FileName, AFileName) then
    begin
      Exit(mIndex);
    end;
  end;
  AGroups := AGroups + [NewGroup(ExtractFileName(AFileName), AFileName)];
  Result := High(AGroups);
end;

{ TAtlasMergeRisksCaptions }

class function TAtlasMergeRisksCaptions.Bar(const ATarget: TAtlasVcsMergeTarget;
  const AReport: TAtlasMergeRiskReport): TAtlasMergeRiskBarView;
begin
  Result := Default(TAtlasMergeRiskBarView);
  Result.CanShow := AReport.HasRisks;
  Result.CanMerge := ATarget.CheckedOut and (AReport.Conflicts = nil);
  if AReport.HasRisks then
  begin
    Result.Text := RiskText(ATarget.MainBranch, AReport);
    if AReport.State <> TAtlasMergeRiskState.Checked then
    begin
      Result.Text := Result.Text + ' ' + ReasonText(AReport);
    end;
    Result.Text := WithStaleNote(ATarget, Result.Text);
    Result.ShortText := ShortRiskText(ATarget.MainBranch, AReport);
  end
  else
  begin
    Result.Text := WithStaleNote(ATarget, UncheckedText(ATarget.MainBranch, AReport));
    Result.ShortText := ShortUncheckedText(AReport);
  end;
end;

class function TAtlasMergeRisksCaptions.Report(const ATarget: TAtlasVcsMergeTarget;
  const AReport: TAtlasMergeRiskReport): string;
begin
  if AReport.State <> TAtlasMergeRiskState.Checked then
  begin
    Result := UncheckedText(ATarget.MainBranch, AReport);
  end
  else if AReport.CheckedUnits = 1 then
  begin
    Result := TAtlasMergeRisksTexts.Fmt(TAtlasMergeRisksTextId.CleanOne, [ATarget.Branch, ATarget.MainBranch]);
  end
  else
  begin
    Result := TAtlasMergeRisksTexts.Fmt(TAtlasMergeRisksTextId.CleanMany,
      [ATarget.Branch, ATarget.MainBranch, AReport.CheckedUnits]);
  end;
  Result := WithStaleNote(ATarget, Result);
end;

class function TAtlasMergeRisksCaptions.NoTarget(const ATarget: TAtlasVcsMergeTarget): string;
const
  cStates: array[TAtlasVcsMergeState] of TAtlasMergeRisksTextId = (TAtlasMergeRisksTextId.TargetFailed,
    TAtlasMergeRisksTextId.NoWorkingCopy, TAtlasMergeRisksTextId.Detached, TAtlasMergeRisksTextId.NoMainBranch,
    TAtlasMergeRisksTextId.OnMainBranch, TAtlasMergeRisksTextId.TargetFailed);
begin
  Result := TAtlasMergeRisksTexts.Fmt(cStates[ATarget.State], [ATarget.Branch]);
end;

class function TAtlasMergeRisksCaptions.Outcome(const ATarget: TAtlasVcsMergeTarget;
  AOutcome: TAtlasVcsMergeOutcome): string;
const
  cOutcomes: array[TAtlasVcsMergeOutcome] of TAtlasMergeRisksTextId = (TAtlasMergeRisksTextId.Merged,
    TAtlasMergeRisksTextId.UpToDate, TAtlasMergeRisksTextId.LocalChanges, TAtlasMergeRisksTextId.Moved,
    TAtlasMergeRisksTextId.Rejected, TAtlasMergeRisksTextId.Unfinished, TAtlasMergeRisksTextId.MergeFailed);
begin
  Result := TAtlasMergeRisksTexts.Fmt(cOutcomes[AOutcome], [ATarget.Name, ATarget.Branch]);
  if AOutcome in [TAtlasVcsMergeOutcome.Merged, TAtlasVcsMergeOutcome.UpToDate] then
  begin
    Result := WithStaleNote(ATarget, Result);
  end;
end;

class function TAtlasMergeRisksCaptions.Results(const ATarget: TAtlasVcsMergeTarget;
  const AReport: TAtlasMergeRiskReport): TAtlasResultsItemList;
var
  mFinding: TAtlasMergeRiskFinding;
  mConflicts: TAtlasResultsItemGroup;
  mFile: string;
  mGroups: TArray<TAtlasResultsItemGroup>;
  mIndex: Integer;
begin
  Result := Default(TAtlasResultsItemList);
  Result.Owner := cResultsOwner;
  Result.Title := TAtlasMergeRisksTexts.Fmt(TAtlasMergeRisksTextId.ResultsTitle, [ATarget.MainBranch]);
  mGroups := nil;
  for mFinding in AReport.Findings do
  begin
    mIndex := GroupIndex(mGroups, mFinding.FileName);
    AddItem(mGroups[mIndex], FindingText(mFinding), mFinding.FileName, mFinding.Line - 1);
  end;
  if AReport.Conflicts <> nil then
  begin
    mConflicts := NewGroup(TAtlasMergeRisksTexts.Text(TAtlasMergeRisksTextId.ResultsConflicts), '');
    for mFile in AReport.Conflicts do
    begin
      AddItem(mConflicts, ExtractFileName(mFile), mFile, 0);
    end;
    Result.Groups := [mConflicts];
  end;
  Result.Groups := Result.Groups + mGroups;
  for mIndex := 0 to High(Result.Groups) do
  begin
    Result.Groups[mIndex].Caption := Format('%s (%d)',
      [Result.Groups[mIndex].Caption, Length(Result.Groups[mIndex].Items)]);
  end;
end;

class function TAtlasMergeRisksCaptions.Buttons(const AView: TAtlasMergeRiskBarView): TArray<TAtlasMergeRiskButton>;
begin
  Result := nil;
  if AView.CanShow then
  begin
    Result := Result + [TAtlasMergeRiskButton.Show];
  end;
  if AView.CanMerge then
  begin
    Result := Result + [TAtlasMergeRiskButton.Merge];
  end;
  Result := Result + [TAtlasMergeRiskButton.Close];
end;

class function TAtlasMergeRisksCaptions.Notice(const AView: TAtlasMergeRiskBarView): TAtlasNoticeView;
const
  cCaptions: array[TAtlasMergeRiskButton] of TAtlasMergeRisksTextId = (TAtlasMergeRisksTextId.ButtonShow,
    TAtlasMergeRisksTextId.ButtonMerge, TAtlasMergeRisksTextId.ButtonClose);
  cHints: array[TAtlasMergeRiskButton] of TAtlasMergeRisksTextId = (TAtlasMergeRisksTextId.HintShow,
    TAtlasMergeRisksTextId.HintMerge, TAtlasMergeRisksTextId.HintClose);
var
  mButton: TAtlasMergeRiskButton;
begin
  Result := Default(TAtlasNoticeView);
  Result.Text := AView.Text;
  Result.ShortText := AView.ShortText;
  Result.Warning := True;
  for mButton in Buttons(AView) do
  begin
    Result.Buttons := Result.Buttons + [TAtlasNoticeButton.Create(TAtlasMergeRisksTexts.Text(cCaptions[mButton]),
      TAtlasMergeRisksTexts.Text(cHints[mButton]))];
  end;
end;

end.
