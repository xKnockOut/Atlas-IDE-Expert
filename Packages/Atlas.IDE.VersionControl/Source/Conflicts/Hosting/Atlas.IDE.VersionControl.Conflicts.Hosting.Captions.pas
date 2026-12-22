/// <summary>Zusammengesetzte Texte der Merge-Konflikte ohne VCL und Open Tools API.</summary>
/// <remarks>
/// Zusammengesetzte Texte der Merge-Konflikte (#1892) ohne VCL und Open Tools API: Statusfeld, Zeilen der Liste, Grund
/// der Build-Sperre und die Köpfe des Vergleichs. Statusfeld, Build-Sperre und Vergleich zeigen nur, was hier
/// entsteht.</remarks>
unit Atlas.IDE.VersionControl.Conflicts.Hosting.Captions;

interface

uses
  Atlas.Text.ConflictMarkers.Contract,
  Atlas.IDE.VersionControl.Conflicts.Contract;

type
  /// <summary>Zusammengesetzte Beschriftungen der Merge-Konflikte: Statusfeld, Liste und Spaltenköpfe.</summary>
  TAtlasConflictCaptions = class
  public
    /// <summary>„2 Konflikte“ für ACount Blöcke in AFiles; ohne Blöcke „1 Datei noch nicht als gelöst markiert“; ''
    /// ohne Dateien.</summary>
    class function Status(const AFiles: TArray<TAtlasConflictFile>; ACount: Integer): string; static;
    /// <summary>Zeile der Liste: Dateiname, Zahl der Konflikte bzw. „noch nicht als gelöst markiert“, Ordner.
    /// </summary>
    class function Entry(const AFile: TAtlasConflictFile): string; static;
    /// <summary>Grund der Build-Sperre mit der Zahl der Konflikte.</summary>
    class function BuildReason(ACount: Integer): string; static;
    /// <summary>Kopf einer Spalte im Vergleich: Name der Seite und, wenn vorhanden, die Bezeichnung hinter der
    /// Marke.</summary>
    class function Side(APart: TAtlasConflictPart; const ABlock: TConflictBlock): string; static;
    /// <summary>„3 Zeilen weichen ab.“ zu den Zeilen des Vergleichs.</summary>
    class function Summary(const ARows: TArray<TAtlasConflictRow>): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Texts;

/// <summary>Text AOne für genau eins, sonst AMany mit der Zahl ACount.</summary>
function Counted(AOne, AMany: TAtlasConflictTextId; ACount: Integer): string;
begin
  if ACount = 1 then
  begin
    Exit(TAtlasConflictTexts.Text(AOne));
  end;
  Result := TAtlasConflictTexts.Fmt(AMany, [ACount]);
end;

/// <summary>„1 Konflikt“ bzw. „2 Konflikte“.</summary>
function Conflicts(ACount: Integer): string;
begin
  Result := Counted(TAtlasConflictTextId.StatusOne, TAtlasConflictTextId.StatusMany, ACount);
end;

{ TAtlasConflictCaptions }

class function TAtlasConflictCaptions.Status(const AFiles: TArray<TAtlasConflictFile>; ACount: Integer): string;
begin
  Result := '';
  if ACount > 0 then
  begin
    Exit(Conflicts(ACount));
  end;
  if AFiles <> nil then
  begin
    Result := Counted(TAtlasConflictTextId.StatusUnmarkedOne, TAtlasConflictTextId.StatusUnmarkedMany,
      Length(AFiles));
  end;
end;

class function TAtlasConflictCaptions.Entry(const AFile: TAtlasConflictFile): string;
var
  mCut: Integer;
  mState: string;
begin
  // Beide Trenner: git nennt Pfade mit „/“.
  mCut := AFile.FileName.LastIndexOfAny(['\', '/']);
  mState := TAtlasConflictTexts.Text(TAtlasConflictTextId.ListUnmarked);
  if AFile.Lines <> nil then
  begin
    mState := Conflicts(Length(AFile.Lines));
  end;
  Result := TAtlasConflictTexts.Fmt(TAtlasConflictTextId.ListEntry, [AFile.FileName.Substring(mCut + 1), mState,
    AFile.FileName.Substring(0, mCut)]);
end;

class function TAtlasConflictCaptions.BuildReason(ACount: Integer): string;
begin
  Result := TAtlasConflictTexts.Fmt(TAtlasConflictTextId.BuildReason, [Conflicts(ACount)]);
end;

class function TAtlasConflictCaptions.Side(APart: TAtlasConflictPart; const ABlock: TConflictBlock): string;
var
  mLabel: string;
begin
  case APart of
    TAtlasConflictPart.Mine:
      begin
        Result := TAtlasConflictTexts.Text(TAtlasConflictTextId.ButtonMine);
        mLabel := ABlock.MineLabel;
      end;
    TAtlasConflictPart.Base:
      begin
        Result := TAtlasConflictTexts.Text(TAtlasConflictTextId.CompareBase);
        mLabel := ABlock.BaseLabel;
      end;
    TAtlasConflictPart.Theirs:
      begin
        Result := TAtlasConflictTexts.Text(TAtlasConflictTextId.ButtonTheirs);
        mLabel := ABlock.TheirsLabel;
      end;
  else
    Exit('');
  end;
  if mLabel <> '' then
  begin
    Result := TAtlasConflictTexts.Fmt(TAtlasConflictTextId.CompareSide, [Result, mLabel]);
  end;
end;

class function TAtlasConflictCaptions.Summary(const ARows: TArray<TAtlasConflictRow>): string;
var
  mRow: TAtlasConflictRow;
  mCount: Integer;
begin
  mCount := 0;
  for mRow in ARows do
  begin
    if mRow.Mine.Changed or mRow.Theirs.Changed then
    begin
      Inc(mCount);
    end;
  end;
  Result := Counted(TAtlasConflictTextId.CompareSummaryOne, TAtlasConflictTextId.CompareSummaryMany, mCount);
end;

end.
