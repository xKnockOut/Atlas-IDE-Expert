/// <summary>Kern des Fensters „Compilermeldungen“ ohne VCL und Open Tools API: Zeilen der Liste und des Verlaufs,
/// Zusammenfassung und Hover.</summary>
/// <remarks>
/// Fenster „Compilermeldungen“ (#518), Kern ohne VCL und Open Tools API: aus dem Bericht von
/// TAtlasBuildHistory (Gruppen, Behobene) werden die Zeilen der Liste, aus den Builds die Zeilen des Verlaufs, dazu die
/// Zusammenfassung unter der Liste und der Hover über einer Meldung. Die Texte kommen als TAtlasMessagesLabels herein;
/// die Sprache bestimmt die IDE-Seite.</remarks>
unit Atlas.IDE.Build.Messages.Providers.View;

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils,
  Atlas.IDE.Build.Framework.BuildReport.Contract,
  Atlas.IDE.Build.Messages.Contract;

type
  TAtlasMessagesView = class(TInterfacedObject, IAtlasMessagesLogic)
  public
    /// <inheritdoc/>
    function Rows(const AReport: TAtlasMessageReport; const ALabels: TAtlasMessagesLabels;
      AFollowUps: Boolean): TArray<TAtlasMessageRow>;
    /// <inheritdoc/>
    function HistoryRows(const ABuilds: TArray<TAtlasBuildRecord>; const ALabels: TAtlasMessagesLabels;
      ADecimal: Char): TArray<TAtlasHistoryRow>;
    /// <inheritdoc/>
    function Summary(const AReport: TAtlasMessageReport; const ALabels: TAtlasMessagesLabels;
      AFollowUps: Boolean): string;
    /// <inheritdoc/>
    function Hover(const ARow: TAtlasMessageRow; const AExplanation: string; const ALabels: TAtlasMessagesLabels):
      string;
    /// <inheritdoc/>
    function ProjectName(const AProject: string): string;
    /// <summary>Zeit eines Builds als „jjjj-mm-tt hh:nn:ss“.</summary>
    class function TimeText(ATime: TDateTime): string; static;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Messages,
  Atlas.IDE.Build.Framework.BuildReport.History;

{ TAtlasMessagesView }

/// <summary>Kopf einer Gruppe: Name der Gruppe in der Sprache der Oberfläche mit der Zahl der Meldungen.</summary>
function HeaderRow(const ATitle: string; ACount: Integer; ASeverity: TAtlasCompilerSeverity;
  const ALabels: TAtlasMessagesLabels): TAtlasMessageRow;
begin
  Result := Default(TAtlasMessageRow);
  Result.Kind := TAtlasMessageRowKind.Header;
  Result.Caption := Format(ALabels.GroupCaption, [ATitle, ACount]);
  Result.Severity := ASeverity;
end;

function GroupTitle(const AGroup: TAtlasReportGroup; AGrouping: TAtlasMessageGrouping;
  const ALabels: TAtlasMessagesLabels): string;
begin
  Result := AGroup.Title;
  if AGrouping = TAtlasMessageGrouping.BySeverity then
  begin
    Result := ALabels.SeverityText(AGroup.Severity);
  end
  else if (Result = '') and (AGrouping = TAtlasMessageGrouping.ByUnit) then
  begin
    Result := ALabels.NoUnit;
  end
  else if Result = '' then
  begin
    Result := ALabels.NoCode;
  end;
end;

/// <summary>Hover-Text zum Folgefehler: Zeile und Nummer der Ursache, bei einer anderen Datei mit ihrem Namen.
/// </summary>
function FollowUpText(const AItem: TAtlasReportItem; const ALabels: TAtlasMessagesLabels): string;
begin
  if TPathKeys.Same(AItem.FollowUp.CauseFile, AItem.Message.FileName) then
  begin
    Result := Format(ALabels.HoverFollowUp, [AItem.FollowUp.CauseLine, AItem.FollowUp.CauseCode]);
  end
  else
  begin
    Result := Format(ALabels.HoverFollowUpIn, [TAtlasCompilerMessages.PlainFileName(AItem.FollowUp.CauseFile),
      AItem.FollowUp.CauseLine, AItem.FollowUp.CauseCode]);
  end;
end;

function ItemRow(const AItem: TAtlasReportItem; AGrouping: TAtlasMessageGrouping;
  const ALabels: TAtlasMessagesLabels; AFollowUps: Boolean): TAtlasMessageRow;
begin
  Result := Default(TAtlasMessageRow);
  Result.Kind := TAtlasMessageRowKind.Item;
  Result.Caption := AItem.Message.Text;
  Result.Code := AItem.Message.Code;
  Result.Targets := AItem.TargetsText;
  Result.Change := AItem.Change;
  Result.Severity := AItem.Message.Severity;
  Result.FileName := AItem.Message.FileName;
  Result.Line := AItem.Message.Line;
  Result.Column := AItem.Message.Column;
  // Unter dem Kopf einer Unit steht der Dateiname schon.
  if (AItem.Message.Line > 0) and (AGrouping = TAtlasMessageGrouping.ByUnit) then
  begin
    Result.Place := IntToStr(AItem.Message.Line);
  end
  else if AItem.Message.Line > 0 then
  begin
    Result.Place := Format(ALabels.Place, [TAtlasCompilerMessages.PlainFileName(AItem.Message.FileName),
      AItem.Message.Line]);
  end
  else
  begin
    Result.Place := TAtlasCompilerMessages.PlainFileName(AItem.Message.FileName);
  end;
  if AItem.Change = TAtlasMessageChange.Added then
  begin
    Result.State := ALabels.StateNew;
  end
  else if AItem.Change = TAtlasMessageChange.Fixed then
  begin
    Result.State := ALabels.StateFixed;
  end;
  if AFollowUps and AItem.FollowUp.IsFollowUp then
  begin
    Result.FollowUp := True;
    Result.FollowUpText := FollowUpText(AItem, ALabels);
    if Result.State = '' then
    begin
      Result.State := ALabels.StateFollowUp;
    end
    else
    begin
      Result.State := Result.State + ', ' + ALabels.StateFollowUp;
    end;
  end;
end;

function TAtlasMessagesView.Rows(const AReport: TAtlasMessageReport; const ALabels: TAtlasMessagesLabels;
  AFollowUps: Boolean): TArray<TAtlasMessageRow>;
var
  mGroup: TAtlasReportGroup;
  mItem: TAtlasReportItem;
begin
  Result := nil;
  for mGroup in AReport.Groups do
  begin
    Result := Result + [HeaderRow(GroupTitle(mGroup, AReport.Grouping, ALabels), Length(mGroup.Items),
      mGroup.Severity, ALabels)];
    for mItem in mGroup.Items do
    begin
      Result := Result + [ItemRow(mItem, AReport.Grouping, ALabels, AFollowUps)];
    end;
  end;
  if Length(AReport.Fixed) = 0 then
  begin
    Exit;
  end;
  Result := Result + [HeaderRow(ALabels.FixedGroup, Length(AReport.Fixed), TAtlasCompilerSeverity.Info, ALabels)];
  for mItem in AReport.Fixed do
  begin
    Result := Result + [ItemRow(mItem, TAtlasMessageGrouping.ByCode, ALabels, False)];
  end;
end;

class function TAtlasMessagesView.TimeText(ATime: TDateTime): string;
begin
  Result := FormatDateTime('yyyy-mm-dd hh:nn:ss', ATime, TFormatSettings.Invariant);
end;

function TAtlasMessagesView.HistoryRows(const ABuilds: TArray<TAtlasBuildRecord>;
  const ALabels: TAtlasMessagesLabels; ADecimal: Char): TArray<TAtlasHistoryRow>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(ABuilds));
  for mIndex := 0 to High(ABuilds) do
  begin
    Result[mIndex] := Default(TAtlasHistoryRow);
    Result[mIndex].Time := TimeText(ABuilds[mIndex].Time);
    Result[mIndex].Target := Trim(ABuilds[mIndex].Platform + ' ' + ABuilds[mIndex].Configuration);
    Result[mIndex].Duration := TAtlasBuildHistory.DurationText(ABuilds[mIndex].DurationMs, ADecimal);
    if ABuilds[mIndex].Succeeded then
    begin
      Result[mIndex].Result := ALabels.ResultOk;
    end
    else
    begin
      Result[mIndex].Result := ALabels.ResultFailed;
    end;
    Result[mIndex].Errors := ABuilds[mIndex].Errors;
    Result[mIndex].Warnings := ABuilds[mIndex].Warnings;
    Result[mIndex].Hints := ABuilds[mIndex].Hints;
  end;
end;

function TAtlasMessagesView.Summary(const AReport: TAtlasMessageReport; const ALabels: TAtlasMessagesLabels;
  AFollowUps: Boolean): string;
begin
  if not AReport.Comparable then
  begin
    Result := Format(ALabels.SummaryFirst, [AReport.Shown, AReport.Total]);
  end
  else
  begin
    Result := Format(ALabels.SummaryCompared, [AReport.Shown, AReport.Total, AReport.AddedCount, AReport.FixedCount,
      TimeText(AReport.PreviousTime)]);
  end;
  if AFollowUps and (AReport.FollowUpCount > 0) then
  begin
    Result := Result + ' ' + Format(ALabels.SummaryFollowUps, [AReport.FollowUpCount]);
  end;
end;

function TAtlasMessagesView.Hover(const ARow: TAtlasMessageRow; const AExplanation: string;
  const ALabels: TAtlasMessagesLabels): string;
begin
  Result := '';
  if ARow.Kind <> TAtlasMessageRowKind.Item then
  begin
    Exit;
  end;
  Result := Trim(ARow.Code + ' ' + ARow.Caption);
  if AExplanation <> '' then
  begin
    Result := Result + sLineBreak + AExplanation;
  end;
  if ARow.FollowUpText <> '' then
  begin
    Result := Result + sLineBreak + ARow.FollowUpText;
  end;
  if ARow.Change = TAtlasMessageChange.Added then
  begin
    Result := Result + sLineBreak + ALabels.HoverNew;
  end
  else if ARow.Change = TAtlasMessageChange.Fixed then
  begin
    Result := Result + sLineBreak + ALabels.HoverFixed;
  end;
end;

function TAtlasMessagesView.ProjectName(const AProject: string): string;
begin
  Result := ChangeFileExt(TAtlasCompilerMessages.PlainFileName(AProject), '');
end;

end.
