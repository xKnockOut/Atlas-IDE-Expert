/// <summary>Beschriftungen zur Prüfung der Änderungen (#2585) ohne VCL und Open Tools API: Liste für das
/// Ergebnisfenster, Hinweis und Fehlermeldung.</summary>
/// <remarks>Dateien mit Befunden stehen vorn, damit sie auch bei mehreren Hundert Änderungen auffallen; innerhalb
/// beider Teile bleibt die Reihenfolge des Servers.</remarks>
unit Atlas.IDE.VersionControl.ChangesCheck.Hosting.Captions;

interface

uses
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.VersionControl.ChangesCheck.Contract;

type
  /// <summary>Texte und Einträge aus dem Ergebnis einer Prüfung.</summary>
  TAtlasChangesCheckCaptions = class
  public const
    /// <summary>Besitzer der Liste im Ergebnisfenster.</summary>
    cResultsOwner = 'changesCheck';
  public
    /// <summary>Liste für das Ergebnisfenster: je Datei eine Gruppe mit „✓“, „✖“ oder „–“, darunter ihre
    /// Befunde.</summary>
    class function Results(const AResult: TAtlasChangesCheckResult): TAtlasResultsItemList; static;
    /// <summary>Text des Hinweises zu Befunden in AResult.</summary>
    class function Notice(const AResult: TAtlasChangesCheckResult): string; static;
    /// <summary>Meldung zum Fehler in AAnswer.</summary>
    class function Failure(const AAnswer: TAtlasChangesCheckAnswer): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Names,
  Atlas.IDE.VersionControl.ChangesCheck.Hosting.Texts;

const
  /// <summary>Zeichen einer Datei mit Befunden, ohne und nicht geprüft. Mit Typ: Ein einzelnes Zeichen ohne Typ
  /// käme bei Format als AnsiChar an, aus „–“ würde ein Steuerzeichen.</summary>
  cMarkFindings: string = '✖';
  cMarkClean: string = '✓';
  cMarkUnchecked: string = '–';
  /// <summary>Eintrag eines Befunds: Zeile, Schwere, Meldung, Regel.</summary>
  cFindingFormat = '%d: %s · %s (%s)';

/// <summary>AOne bei genau einem, sonst AMany, mit der Zahl.</summary>
function Counted(ACount: Integer; AOne, AMany: TAtlasChangesCheckTextId): string;
begin
  if ACount = 1 then
  begin
    Result := TAtlasChangesCheckTexts.Fmt(AOne, [ACount]);
  end
  else
  begin
    Result := TAtlasChangesCheckTexts.Fmt(AMany, [ACount]);
  end;
end;

/// <summary>Anzahl der Dateien in Worten.</summary>
function FilesText(ACount: Integer): string;
begin
  Result := Counted(ACount, TAtlasChangesCheckTextId.FileOne, TAtlasChangesCheckTextId.FileMany);
end;

/// <summary>Anzahl der Befunde in Worten.</summary>
function FindingsText(ACount: Integer): string;
begin
  if ACount = 0 then
  begin
    Result := TAtlasChangesCheckTexts.Text(TAtlasChangesCheckTextId.FindingNone);
  end
  else
  begin
    Result := Counted(ACount, TAtlasChangesCheckTextId.FindingOne, TAtlasChangesCheckTextId.FindingMany);
  end;
end;

/// <summary>Zählt die Befunde von AResult und in AFiles die Dateien, die welche haben.</summary>
function FindingCount(const AResult: TAtlasChangesCheckResult; out AFiles: Integer): Integer;
var
  mFile: TAtlasChangesCheckFile;
begin
  Result := 0;
  AFiles := 0;
  for mFile in AResult.Files do
  begin
    Inc(Result, Length(mFile.Findings));
    if mFile.Findings <> nil then
    begin
      Inc(AFiles);
    end;
  end;
end;

/// <summary>Überschrift der Liste zu AResult.</summary>
function TitleOf(const AResult: TAtlasChangesCheckResult): string;
var
  mFiles, mFindings: Integer;
begin
  mFindings := FindingCount(AResult, mFiles);
  Result := TAtlasChangesCheckTexts.Fmt(TAtlasChangesCheckTextId.ResultsTitle,
    [FilesText(Length(AResult.Files)), FindingsText(mFindings)]);
  if AResult.ChangedLines then
  begin
    Result := TAtlasChangesCheckTexts.Fmt(TAtlasChangesCheckTextId.ResultsLines, [Result]);
  end;
end;

/// <summary>Zeile der Datei AFile: Zeichen, Pfad ab ARoot und Anzahl bzw. „gelöscht“.</summary>
function CaptionOf(const ARoot: string; const AFile: TAtlasChangesCheckFile): string;
var
  mPath: string;
begin
  mPath := TTextNames.RelativeTo(ARoot, AFile.FileName);
  if AFile.Kind = TAtlasChangesCheckKind.Deleted then
  begin
    mPath := TAtlasChangesCheckTexts.Fmt(TAtlasChangesCheckTextId.ResultsDeleted, [mPath]);
  end;
  if AFile.Findings <> nil then
  begin
    Result := Format('%s %s (%d)', [cMarkFindings, mPath, Length(AFile.Findings)]);
  end
  else if AFile.Checked then
  begin
    Result := Format('%s %s (0)', [cMarkClean, mPath]);
  end
  else
  begin
    Result := Format('%s %s', [cMarkUnchecked, mPath]);
  end;
end;

/// <summary>Eintrag des Befunds AIndex in AFile.</summary>
function ItemOf(const AFile: TAtlasChangesCheckFile; AIndex: Integer): TAtlasResultsItem;
const
  cSeverities: array[TAtlasChangesCheckSeverity] of TAtlasChangesCheckTextId = (
    TAtlasChangesCheckTextId.SeverityError, TAtlasChangesCheckTextId.SeverityWarning,
    TAtlasChangesCheckTextId.SeverityInfo, TAtlasChangesCheckTextId.SeverityHint);
var
  mFinding: TAtlasChangesCheckFinding;
begin
  mFinding := AFile.Findings[AIndex];
  Result.Id := Format('%s:%d:%d', [AFile.FileName, mFinding.Line, AIndex]);
  Result.Caption := Format(cFindingFormat, [mFinding.Line + 1,
    TAtlasChangesCheckTexts.Text(cSeverities[mFinding.Severity]), mFinding.Message, mFinding.Rule]);
  Result.FileName := AFile.FileName;
  Result.Line := mFinding.Line;
end;

/// <summary>Gruppe der Datei AFile mit ihren Befunden.</summary>
function GroupOf(const ARoot: string; const AFile: TAtlasChangesCheckFile): TAtlasResultsItemGroup;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasResultsItemGroup);
  Result.Caption := CaptionOf(ARoot, AFile);
  Result.FileName := AFile.FileName;
  SetLength(Result.Items, Length(AFile.Findings));
  for mIndex := 0 to High(Result.Items) do
  begin
    Result.Items[mIndex] := ItemOf(AFile, mIndex);
  end;
end;

/// <summary>Gruppen der Dateien von AResult, die Befunde haben (AWithFindings) bzw. keine.</summary>
function GroupsOf(const AResult: TAtlasChangesCheckResult; AWithFindings: Boolean): TArray<TAtlasResultsItemGroup>;
var
  mFile: TAtlasChangesCheckFile;
begin
  Result := nil;
  for mFile in AResult.Files do
  begin
    if (mFile.Findings <> nil) = AWithFindings then
    begin
      Result := Result + [GroupOf(AResult.Root, mFile)];
    end;
  end;
end;

/// <summary>Hinweiszeile zu geänderten Projektdateien; leer ohne.</summary>
function WidenedGroup(const AResult: TAtlasChangesCheckResult): TArray<TAtlasResultsItemGroup>;
begin
  Result := nil;
  if AResult.Widened <> nil then
  begin
    SetLength(Result, 1);
    Result[0] := Default(TAtlasResultsItemGroup);
    Result[0].Caption := TAtlasChangesCheckTexts.Fmt(TAtlasChangesCheckTextId.ResultsWidened,
      [string.Join(', ', AResult.Widened)]);
  end;
end;

{ TAtlasChangesCheckCaptions }

class function TAtlasChangesCheckCaptions.Results(const AResult: TAtlasChangesCheckResult): TAtlasResultsItemList;
var
  mFindings: TArray<TAtlasResultsItemGroup>;
begin
  Result := Default(TAtlasResultsItemList);
  Result.Owner := cResultsOwner;
  Result.Title := TitleOf(AResult);
  mFindings := GroupsOf(AResult, True);
  if mFindings <> nil then
  begin
    Result.SelectId := mFindings[0].Items[0].Id;
  end;
  Result.Groups := WidenedGroup(AResult) + mFindings + GroupsOf(AResult, False);
end;

class function TAtlasChangesCheckCaptions.Notice(const AResult: TAtlasChangesCheckResult): string;
var
  mFiles, mFindings: Integer;
begin
  mFindings := FindingCount(AResult, mFiles);
  Result := TAtlasChangesCheckTexts.Fmt(TAtlasChangesCheckTextId.NoticeText,
    [FindingsText(mFindings), FilesText(mFiles)]);
end;

class function TAtlasChangesCheckCaptions.Failure(const AAnswer: TAtlasChangesCheckAnswer): string;
begin
  if AAnswer.Error = TAtlasChangesCheckError.NoWorkingCopy then
  begin
    Result := TAtlasChangesCheckTexts.Text(TAtlasChangesCheckTextId.NoWorkingCopy);
  end
  else if AAnswer.Reason = '' then
  begin
    Result := TAtlasChangesCheckTexts.Text(TAtlasChangesCheckTextId.FailedUnknown);
  end
  else
  begin
    Result := TAtlasChangesCheckTexts.Fmt(TAtlasChangesCheckTextId.Failed, [AAnswer.Reason]);
  end;
end;

end.
