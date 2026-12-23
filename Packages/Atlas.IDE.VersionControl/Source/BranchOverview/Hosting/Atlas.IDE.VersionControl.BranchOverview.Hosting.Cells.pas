/// <summary>Inhalt des Fensters „Atlas-Branches“ ohne VCL (#2586): Zellen je Branch, Statuszeile, Hinweise, Gründe und
/// die Texte des Dialogs „Branches löschen“.</summary>
/// <remarks>Fenster (Hosting.Frame), Dialog (Hosting.DeleteDialog) und Ablauf (Hosting.Flow) zeigen nur an, was hier
/// entsteht.</remarks>
unit Atlas.IDE.VersionControl.BranchOverview.Hosting.Cells;

interface

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Branches,
  Atlas.IDE.VersionControl.BranchOverview.Contract;

type
  /// <summary>Texte zu den Daten der Branch-Übersicht.</summary>
  TAtlasBranchOverviewCells = class
  public const
    /// <summary>Spalten: Branch, Stand, Voraus, Zurück, Letzter Commit, Autor, Issue.</summary>
    cColumnCount = 7;
  public
    /// <summary>Zellen des Branchs AIndex (cColumnCount); ARole ist seine Rolle im Vergleich, APending: die Messung
    /// läuft noch.</summary>
    class function Cells(const AData: TAtlasBranchOverviewData; AIndex: Integer; ARole: TAtlasBranchRole;
      APending: Boolean): TArray<string>; static;
    /// <summary>Statuszeile; AName ist der Name des Projekts, APending: die Messung läuft noch.</summary>
    class function Status(const AData: TAtlasBranchOverviewData; const AName: string;
      const ACounts: TAtlasBranchCounts; APending: Boolean): string; static;
    /// <summary>Hinweis, warum es keine Liste gibt; '' nach gelungener Abfrage.</summary>
    class function Notice(const AData: TAtlasBranchOverviewData): string; static;
    /// <summary>Text in der leeren Liste: keine Branches bzw. keiner passt zu Anzeige und Suche.</summary>
    class function EmptyText(const AData: TAtlasBranchOverviewData): string; static;
    /// <summary>Warum sich ein Branch nicht löschen lässt; '' für löschbare und für Gründe, die erst die Haken des
    /// Dialogs entscheiden.</summary>
    class function BlockText(ABlock: TAtlasVcsCleanupBlock): string; static;
    /// <summary>Frage vor dem Umschalten auf ABranch bei ACount geänderten Dateien; -1 = nicht feststellbar.</summary>
    class function SwitchQuestion(const ABranch: string; ACount: Integer): string; static;
    /// <summary>Überschrift des Dialogs für ACount Befehle.</summary>
    class function DeleteHeader(AKind: TAtlasVcsKind; ACount: Integer): string; static;
    /// <summary>Befehle ASteps im Klartext, einer je Zeile.</summary>
    class function CommandText(AKind: TAtlasVcsKind; const ASteps: TArray<TAtlasVcsBranchStep>): string; static;
    /// <summary>Meldung nach dem Löschen; AFile ist die Wiederherstellungsliste. '' wenn nichts zu löschen blieb, dann
    /// sagt ChangedMessage, warum.</summary>
    class function DeleteMessage(AKind: TAtlasVcsKind; const ARun: TAtlasBranchDeleteRun;
      const AFile: string): string; static;
    /// <summary>Meldung über Branches, die seit dem Einlesen geändert und deshalb geblieben sind; '' ohne.</summary>
    class function ChangedMessage(const ARun: TAtlasBranchDeleteRun): string; static;
    /// <summary>Grund eines gescheiterten Aufrufs in Worten.</summary>
    class function Reason(AKind: TAtlasVcsKind; AOutcome: TAtlasVcsOutcome): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Text.Uris,
  Atlas.VersionControl.Repository.BranchPlan,
  Atlas.IDE.VersionControl.BranchOverview.Hosting.Texts;

const
  /// <summary>Trenner zwischen den Teilen eines Stands.</summary>
  cSeparator = ' · ';

/// <summary>Name des Programms zu AKind.</summary>
function ToolName(AKind: TAtlasVcsKind): string;
begin
  Result := 'git';
  if AKind = TAtlasVcsKind.Svn then
  begin
    Result := 'svn';
  end;
end;

/// <summary>„1 Branch“ bzw. „3 Branches“.</summary>
function BranchCount(ACount: Integer): string;
begin
  Result := TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.BranchOne);
  if ACount <> 1 then
  begin
    Result := TAtlasBranchOverviewTexts.Fmt(TAtlasBranchOverviewTextId.BranchMany, [ACount]);
  end;
end;

/// <summary>Hängt AText mit Trenner an AAll an; leere Teile entfallen.</summary>
procedure Join(var AAll: string; const AText: string);
begin
  if (AAll <> '') and (AText <> '') then
  begin
    AAll := AAll + cSeparator;
  end;
  AAll := AAll + AText;
end;

/// <summary>Stand gegenüber der Basis in Worten.</summary>
function MergeText(const ABranch: TAtlasVcsBranchStatus; APending: Boolean): string;
begin
  case ABranch.State of
    TAtlasVcsBranchMergeState.Contained:
      Result := TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.StateMerged);
    TAtlasVcsBranchMergeState.Equivalent:
      Result := TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.StateEquivalent);
    TAtlasVcsBranchMergeState.Unmerged:
      Result := TAtlasBranchOverviewTexts.Fmt(TAtlasBranchOverviewTextId.StateUnmerged, [ABranch.Ahead]);
    TAtlasVcsBranchMergeState.Unused:
      Result := TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.StateUnused);
  else
    Result := TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.StateUnknown);
    if APending then
    begin
      Result := TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.StatePending);
    end;
  end;
end;

/// <summary>Zelle „Stand“.</summary>
function StateCell(const ABranch: TAtlasVcsBranchStatus; ARole: TAtlasBranchRole; APending: Boolean): string;
begin
  Result := '';
  if ABranch.Current then
  begin
    Result := TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.StateCurrent);
  end;
  case ARole of
    TAtlasBranchRole.Main:
      Join(Result, TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.StateMain));
    TAtlasBranchRole.Base:
      Join(Result, TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.BaseCaption));
  else
    Join(Result, MergeText(ABranch, APending));
  end;
  if ABranch.Gone then
  begin
    Join(Result, TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.StateGone));
  end;
  if ABranch.Worktree <> '' then
  begin
    Join(Result, TAtlasBranchOverviewTexts.Fmt(TAtlasBranchOverviewTextId.StateWorktree, [ABranch.Worktree]));
  end;
end;

/// <summary>Abstand; unbekannt (-1) bleibt leer.</summary>
function CountCell(ACount: Integer): string;
begin
  Result := '';
  if ACount >= 0 then
  begin
    Result := IntToStr(ACount);
  end;
end;

/// <summary>Zeit AUtc in der Zeitzone des Rechners, so sortiert die Spalte auch als Text richtig; '' unbekannt.
/// </summary>
function TimeCell(AUtc: TDateTime): string;
begin
  Result := '';
  if AUtc > 0 then
  begin
    Result := FormatDateTime('yyyy"-"mm"-"dd hh":"nn', TTimeZone.Local.ToLocalTime(AUtc));
  end;
end;

{ TAtlasBranchOverviewCells }

class function TAtlasBranchOverviewCells.Cells(const AData: TAtlasBranchOverviewData; AIndex: Integer;
  ARole: TAtlasBranchRole; APending: Boolean): TArray<string>;
var
  mBranch: TAtlasVcsBranchStatus;
begin
  mBranch := AData.Branches[AIndex];
  Result := TArray<string>.Create(mBranch.Name, StateCell(mBranch, ARole, APending), CountCell(mBranch.Ahead),
    CountCell(mBranch.Behind), TimeCell(mBranch.TipDate), mBranch.Author, AData.IssueOf(AIndex).Key);
end;

class function TAtlasBranchOverviewCells.Status(const AData: TAtlasBranchOverviewData; const AName: string;
  const ACounts: TAtlasBranchCounts; APending: Boolean): string;
begin
  if AData.Kind = TAtlasVcsKind.Svn then
  begin
    Result := TAtlasBranchOverviewTexts.Fmt(TAtlasBranchOverviewTextId.StatusSvn, [AName,
      TTextUris.PercentDecode(AData.SvnFolder), BranchCount(ACounts.Total), ACounts.Merged]);
  end
  else
  begin
    Result := TAtlasBranchOverviewTexts.Fmt(TAtlasBranchOverviewTextId.StatusGit, [AName,
      BranchCount(ACounts.Total), ACounts.Merged, ACounts.Equivalent]);
  end;
  if (AData.Base = '') and (ACounts.Total > 1) then
  begin
    // Ohne Basis gibt es nichts zu messen.
    Result := TAtlasBranchOverviewTexts.Fmt(TAtlasBranchOverviewTextId.StatusNoBase, [Result]);
  end
  else if APending and (ACounts.Unknown = 1) then
  begin
    Result := TAtlasBranchOverviewTexts.Fmt(TAtlasBranchOverviewTextId.StatusPendingOne, [Result]);
  end
  else if APending and (ACounts.Unknown > 0) then
  begin
    Result := TAtlasBranchOverviewTexts.Fmt(TAtlasBranchOverviewTextId.StatusPending, [Result, ACounts.Unknown]);
  end;
end;

class function TAtlasBranchOverviewCells.Notice(const AData: TAtlasBranchOverviewData): string;
begin
  if AData.Outcome = TAtlasVcsOutcome.Ok then
  begin
    Result := '';
  end
  else if AData.Outcome = TAtlasVcsOutcome.ToolMissing then
  begin
    Result := TAtlasBranchOverviewTexts.Fmt(TAtlasBranchOverviewTextId.NoTool, [ToolName(AData.Kind)]);
  end
  else if (AData.Kind = TAtlasVcsKind.None) or (AData.Outcome = TAtlasVcsOutcome.NoWorkingCopy) then
  begin
    Result := TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.NoVcs);
  end
  else if (AData.Kind = TAtlasVcsKind.Svn) and (AData.SvnFolder = '') and
    (AData.Outcome = TAtlasVcsOutcome.Failed) then
  begin
    Result := TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.NoFolder);
  end
  else
  begin
    Result := TAtlasBranchOverviewTexts.Fmt(TAtlasBranchOverviewTextId.ListFailed,
      [Reason(AData.Kind, AData.Outcome)]);
  end;
end;

class function TAtlasBranchOverviewCells.EmptyText(const AData: TAtlasBranchOverviewData): string;
begin
  Result := TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.Empty);
  if Length(AData.Branches) > 0 then
  begin
    Result := TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.EmptyFiltered);
  end;
end;

class function TAtlasBranchOverviewCells.BlockText(ABlock: TAtlasVcsCleanupBlock): string;
begin
  case ABlock of
    TAtlasVcsCleanupBlock.Current:
      Result := TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.BlockCurrent);
    TAtlasVcsCleanupBlock.Main:
      Result := TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.BlockMain);
    TAtlasVcsCleanupBlock.Worktree:
      Result := TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.BlockWorktree);
    TAtlasVcsCleanupBlock.Unmerged:
      Result := TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.BlockUnmerged);
    TAtlasVcsCleanupBlock.Unknown:
      Result := TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.BlockUnknown);
    TAtlasVcsCleanupBlock.UnsafeName:
      Result := TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.BlockName);
  else
    // None, Equivalent und RemoteNotIncluded: löschbar bzw. mit einem Haken im Dialog.
    Result := '';
  end;
end;

class function TAtlasBranchOverviewCells.SwitchQuestion(const ABranch: string; ACount: Integer): string;
begin
  if ACount < 0 then
  begin
    Result := TAtlasBranchOverviewTexts.Fmt(TAtlasBranchOverviewTextId.SwitchAskUnknown, [ABranch]);
  end
  else if ACount = 1 then
  begin
    Result := TAtlasBranchOverviewTexts.Fmt(TAtlasBranchOverviewTextId.SwitchAskOne, [ABranch]);
  end
  else
  begin
    Result := TAtlasBranchOverviewTexts.Fmt(TAtlasBranchOverviewTextId.SwitchAsk, [ABranch, ACount]);
  end;
end;

class function TAtlasBranchOverviewCells.DeleteHeader(AKind: TAtlasVcsKind; ACount: Integer): string;
const
  cOne: array[Boolean] of TAtlasBranchOverviewTextId = (TAtlasBranchOverviewTextId.DeleteOne,
    TAtlasBranchOverviewTextId.DeleteOneServer);
  cMany: array[Boolean] of TAtlasBranchOverviewTextId = (TAtlasBranchOverviewTextId.DeleteMany,
    TAtlasBranchOverviewTextId.DeleteManyServer);
begin
  if ACount = 0 then
  begin
    Result := TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.DeleteNone);
  end
  else if ACount = 1 then
  begin
    Result := TAtlasBranchOverviewTexts.Text(cOne[AKind = TAtlasVcsKind.Svn]);
  end
  else
  begin
    Result := TAtlasBranchOverviewTexts.Fmt(cMany[AKind = TAtlasVcsKind.Svn], [ACount]);
  end;
end;

class function TAtlasBranchOverviewCells.CommandText(AKind: TAtlasVcsKind;
  const ASteps: TArray<TAtlasVcsBranchStep>): string;
var
  mStep: TAtlasVcsBranchStep;
begin
  Result := '';
  for mStep in ASteps do
  begin
    if Result <> '' then
    begin
      Result := Result + #13#10;
    end;
    Result := Result + TAtlasVcsBranchPlan.StepText(AKind, mStep);
  end;
end;

class function TAtlasBranchOverviewCells.DeleteMessage(AKind: TAtlasVcsKind; const ARun: TAtlasBranchDeleteRun;
  const AFile: string): string;
begin
  Result := '';
  if ARun.SaveFailed then
  begin
    Result := TAtlasBranchOverviewTexts.Fmt(TAtlasBranchOverviewTextId.RestoreFailed, [AFile]);
  end
  else if ARun.Reason = TAtlasVcsOutcome.Ok then
  begin
    if ARun.Deleted > 0 then
    begin
      Result := TAtlasBranchOverviewTexts.Fmt(TAtlasBranchOverviewTextId.Deleted, [BranchCount(ARun.Deleted),
        AFile]);
    end;
  end
  else
  begin
    Result := TAtlasBranchOverviewTexts.Fmt(TAtlasBranchOverviewTextId.DeleteFailed, [BranchCount(ARun.Deleted),
      Length(ARun.Failed) + ARun.Skipped, Reason(AKind, ARun.Reason),
      StringReplace(CommandText(AKind, ARun.Failed), #13#10, '; ', [rfReplaceAll]), AFile]);
  end;
end;

class function TAtlasBranchOverviewCells.ChangedMessage(const ARun: TAtlasBranchDeleteRun): string;
begin
  Result := '';
  if Length(ARun.Changed) > 0 then
  begin
    Result := TAtlasBranchOverviewTexts.Fmt(TAtlasBranchOverviewTextId.DeleteChanged,
      [string.Join(', ', ARun.Changed)]);
  end;
end;

class function TAtlasBranchOverviewCells.Reason(AKind: TAtlasVcsKind; AOutcome: TAtlasVcsOutcome): string;
begin
  case AOutcome of
    TAtlasVcsOutcome.ToolMissing:
      Result := TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.ReasonTool);
    TAtlasVcsOutcome.LoginNeeded:
      Result := TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.ReasonLogin);
    TAtlasVcsOutcome.TimedOut:
      Result := TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.ReasonTimeout);
  else
    Result := TAtlasBranchOverviewTexts.Fmt(TAtlasBranchOverviewTextId.ReasonRejected, [ToolName(AKind)]);
  end;
end;

end.
