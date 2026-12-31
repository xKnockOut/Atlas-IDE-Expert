/// <summary>Inhalt des Fensters „Arbeitskopien“ ohne VCL: Zellen, Meldungen nach dem Aktualisieren und Frage vor dem
/// Festschreiben.</summary>
/// <remarks>
/// Inhalt des Fensters „Arbeitskopien“ (#1292) ohne VCL (#3990): Zellen je Zeile, Meldung nach dem
/// Aktualisieren, Frage vor dem Festschreiben und Name einer Zeile. Der Dialog
/// (Atlas.IDE.VersionControl.WorkingCopies.Hosting.Dialog) und der Ablauf
/// (Atlas.IDE.VersionControl.WorkingCopies.Hosting.Flow) zeigen nur an, was hier entsteht.</remarks>
unit Atlas.IDE.VersionControl.WorkingCopies.Hosting.Cells;

interface

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.WorkingCopies;

type
  TAtlasVcsWorkingCopyCells = class
  public const
    /// <summary>Spalten: Kopie, Pfad, Revision, Geändert, Neu auf dem Server.</summary>
    cColumnCount = 5;
  public
    /// <summary>Zellen einer Zeile (cColumnCount); AName steht für die Wurzel, AChecking: der Server wird gerade
    /// gefragt.</summary>
    class function Cells(AKind: TAtlasVcsKind; const ARow: TAtlasVcsWorkingCopyRow; const AName: string;
      AChecking: Boolean): TArray<string>; static;
    /// <summary>Meldung nach dem Aktualisieren von AName; AReason ist der Grund eines Fehlers.</summary>
    class function PullMessage(AOutcome: TAtlasPullOutcome; AReason: TAtlasVcsOutcome;
      const AName: string): string; static;
    /// <summary>Frage vor dem Festschreiben von Zeile AIndex auf ihre Revision; False (AText leer), wenn sich die
    /// Zeile nicht festschreiben lässt.</summary>
    class function PinQuestion(const AList: TAtlasVcsWorkingCopyList; AIndex: Integer; const AName: string;
      out AText: string): Boolean; static;
    /// <summary>Name der Zeile AIndex wie in der Spalte Kopie (ohne Einzug); außerhalb der Liste AName.</summary>
    class function RowName(const AList: TAtlasVcsWorkingCopyList; AIndex: Integer;
      const AName: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.WorkingCopies.Hosting.Texts;

const
  cIndent = '    ';
  cBranchMark = #$2514' ';

/// <summary>Eingerückt: je Ebene unter der ersten vier Leerzeichen, dann „└ “.</summary>
function CopyCell(const ARow: TAtlasVcsWorkingCopyRow; const AName: string): string;
var
  mLevel: Integer;
begin
  Result := ARow.Caption(AName);
  if ARow.Depth <= 0 then
  begin
    Exit;
  end;
  Result := cBranchMark + Result;
  for mLevel := 2 to ARow.Depth do
  begin
    Result := cIndent + Result;
  end;
end;

/// <summary>Pfad: SVN ^/…, fremde Repositories mit URL; Git der Branch der Wurzel.</summary>
function PathCell(AKind: TAtlasVcsKind; const ARow: TAtlasVcsWorkingCopyRow): string;
begin
  if ARow.Url <> '' then
  begin
    Result := TAtlasVcsWorkingCopiesTexts.Fmt(TAtlasVcsWorkingCopiesTextId.VcsWorkingCopiesForeign, [ARow.Url]);
  end
  else if (ARow.RepositoryPath <> '') and (AKind = TAtlasVcsKind.Svn) then
  begin
    Result := '^/' + ARow.RepositoryPath;
  end
  else
  begin
    Result := ARow.RepositoryPath;
  end;
end;

function RevisionCell(AKind: TAtlasVcsKind; const ARow: TAtlasVcsWorkingCopyRow): string;
begin
  if not ARow.Loaded then
  begin
    Exit(TAtlasVcsWorkingCopiesTexts.Text(TAtlasVcsWorkingCopiesTextId.VcsWorkingCopiesLoading));
  end;
  Result := ARow.Revision;
  if (Result = '') and ARow.Fixed then
  begin
    Result := ARow.FixedRevision;
  end;
  if (Result <> '') and (AKind = TAtlasVcsKind.Svn) then
  begin
    Result := 'r' + Result;
  end;
  if ARow.Fixed then
  begin
    Result := TAtlasVcsWorkingCopiesTexts.Fmt(TAtlasVcsWorkingCopiesTextId.VcsWorkingCopiesFixed, [Result]);
  end;
end;

function ChangedCell(const ARow: TAtlasVcsWorkingCopyRow): string;
begin
  if ARow.Changed >= 0 then
  begin
    Result := IntToStr(ARow.Changed);
  end
  else if ARow.Loaded then
  begin
    Result := '';
  end
  else
  begin
    Result := TAtlasVcsWorkingCopiesTexts.Text(TAtlasVcsWorkingCopiesTextId.VcsWorkingCopiesLoading);
  end;
end;

/// <summary>Nur auf Klick: Bis dahin steht, dass der Server noch nicht gefragt wurde.</summary>
function IncomingCell(AKind: TAtlasVcsKind; const ARow: TAtlasVcsWorkingCopyRow; AChecking: Boolean): string;
begin
  if AChecking then
  begin
    Result := TAtlasVcsWorkingCopiesTexts.Text(TAtlasVcsWorkingCopiesTextId.VcsWorkingCopiesChecking);
  end
  else if ARow.Incoming >= 0 then
  begin
    Result := IntToStr(ARow.Incoming);
  end
  else if ARow.Outcome <> TAtlasVcsOutcome.Ok then
  begin
    Result := AtlasVcsOutcomeName(ARow.Outcome);
  end
  else if (AKind = TAtlasVcsKind.Svn) and (ARow.RepositoryPath <> '') then
  begin
    Result := TAtlasVcsWorkingCopiesTexts.Text(TAtlasVcsWorkingCopiesTextId.VcsWorkingCopiesNotChecked);
  end
  else
  begin
    Result := '';
  end;
end;

{ TAtlasVcsWorkingCopyCells }

class function TAtlasVcsWorkingCopyCells.Cells(AKind: TAtlasVcsKind; const ARow: TAtlasVcsWorkingCopyRow;
  const AName: string; AChecking: Boolean): TArray<string>;
begin
  Result := TArray<string>.Create(CopyCell(ARow, AName), PathCell(AKind, ARow), RevisionCell(AKind, ARow),
    ChangedCell(ARow), IncomingCell(AKind, ARow, AChecking));
end;

class function TAtlasVcsWorkingCopyCells.PullMessage(AOutcome: TAtlasPullOutcome; AReason: TAtlasVcsOutcome;
  const AName: string): string;
begin
  case AOutcome of
    TAtlasPullOutcome.Updated:
      Result := TAtlasVcsWorkingCopiesTexts.Fmt(TAtlasVcsWorkingCopiesTextId.VcsWorkingCopiesUpdated, [AName]);
    TAtlasPullOutcome.UpToDate:
      Result := TAtlasVcsWorkingCopiesTexts.Fmt(TAtlasVcsWorkingCopiesTextId.VcsWorkingCopiesUpToDate, [AName]);
    TAtlasPullOutcome.Blocked:
      Result := TAtlasStrings.Fmt(TAtlasTextId.WelcomeQuickMsgPullBlocked, [AName]);
  else
    if AReason = TAtlasVcsOutcome.LoginNeeded then
    begin
      Result := TAtlasStrings.Fmt(TAtlasTextId.WelcomeQuickMsgPullLogin, [AName]);
    end
    else
    begin
      Result := TAtlasVcsWorkingCopiesTexts.Fmt(TAtlasVcsWorkingCopiesTextId.VcsWorkingCopiesUpdateFailed,
        [AName, AtlasVcsOutcomeName(AReason)]);
    end;
  end;
end;

class function TAtlasVcsWorkingCopyCells.PinQuestion(const AList: TAtlasVcsWorkingCopyList; AIndex: Integer;
  const AName: string; out AText: string): Boolean;
var
  mOwner, mDefinition: string;
begin
  AText := '';
  Result := TAtlasVcsWorkingCopies.PinnedText(AList, AIndex, mOwner, mDefinition);
  if not Result then
  begin
    Exit;
  end;
  if mOwner = '' then
  begin
    mOwner := AName;
  end
  else
  begin
    mOwner := StringReplace(mOwner, '/', '\', [rfReplaceAll]);
  end;
  AText := TAtlasVcsWorkingCopiesTexts.Fmt(TAtlasVcsWorkingCopiesTextId.VcsWorkingCopiesPinConfirm,
    [AList.Rows[AIndex].Caption(AName), AList.Rows[AIndex].Revision, mOwner, sLineBreak + sLineBreak]);
end;

class function TAtlasVcsWorkingCopyCells.RowName(const AList: TAtlasVcsWorkingCopyList; AIndex: Integer;
  const AName: string): string;
begin
  Result := AName;
  if (AIndex >= 0) and (AIndex <= High(AList.Rows)) then
  begin
    Result := AList.Rows[AIndex].Caption(AName);
  end;
end;

end.
