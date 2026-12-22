/// <summary>Texte der Änderungsmarken und der Zeilenhistorie ohne VCL und Open Tools API: Alter, Historie, Commit und
/// alter Stand.</summary>
/// <remarks>
/// Texte der Änderungsmarken und Zeilenhistorie (#507, #1275) ohne VCL und Open Tools API (#3990): Alter einer
/// Zeile, Zeile der Historie hinter dem Code, Commit im Hinweis, Spalte hinter dem Zeilenende und alter Stand einer
/// Änderung. Daten (Atlas.IDE.VersionControl.LineChanges.Hosting.Data) und Marken
/// (Atlas.IDE.VersionControl.LineChanges.Hosting.Markers) zeichnen nur, was hier entsteht.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.Captions;

interface

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.Plugin.Editor.LineChanges;

type
  TAtlasLineChangesCaptions = class
  public const
    /// <summary>So viele Zeilen zeigt der Hinweis zum alten Stand einer Änderung höchstens.</summary>
    cMaxOldLines = 15;
  public
    /// <summary>„vor 3 Tagen“, „gestern“; ein Monat bzw. ein Jahr im Singular.</summary>
    class function AgeText(const AAge: TAtlasAge): string; static;
    /// <summary>„Autor, vor 3 Tagen · Betreff“, ohne Betreff (SVN) „Autor, vor 3 Tagen“; ASuffix hinter der Zeit
    /// (#1275). ANowUtc ist die aktuelle Zeit in UTC wie AEntry.Date.</summary>
    class function EntryCaption(const AEntry: TAtlasVcsBlameLine; const ASuffix: string;
      ANowUtc: TDateTime): string; static;
    /// <summary>Autor, Datum (ALocalDate, Ortszeit) und Betreff für den Hinweis zum Commit.</summary>
    class function CommitText(const AEntry: TAtlasVcsBlameLine; ALocalDate: TDateTime): string; static;
    /// <summary>AEntry mit Revision, Autor, Zeit und Betreff des Commits hinter dem Merge (#2588); nennt blame ihn
    /// schon selbst (AOrigin.Revision leer), bleibt AEntry, wie er ist.</summary>
    class function OriginEntry(const AEntry: TAtlasVcsBlameLine;
      const AOrigin: TAtlasVcsLineOrigin): TAtlasVcsBlameLine; static;
    /// <summary>„Merge 66dfddce übersprungen“ bzw. „Merge r48302 übersprungen“ (SVN); '' ohne Merge.</summary>
    class function MergeNote(AKind: TAtlasVcsKind; const AMerge: string): string; static;
    /// <summary>Erste Spalte (1-basiert) hinter dem letzten Zeichen von ALine; Tabs wie im Editor.</summary>
    class function EndColumn(const ALine: string; ATabWidth: Integer): Integer; static;
    /// <summary>Alter Stand einer Änderung, höchstens cMaxOldLines Zeilen; leere Zeilen bleiben sichtbar.</summary>
    class function OldText(const AChange: TAtlasLineChange): string; static;
    /// <summary>Vergleichsbasis ABase in Worten (#898), mit dem Namen des Systems AKind („HEAD“, „BASE“); AMainBranch
    /// ist der Hauptbranch für den Abzweigpunkt, '' ohne.</summary>
    class function BaseText(const ABase: TAtlasVcsBase; AKind: TAtlasVcsKind; const AMainBranch: string): string;
      static;
    /// <summary>Titel des alten Stands: „Stand im Repository“ beim letzten Stand der Arbeitskopie, sonst mit der Basis.
    /// </summary>
    class function OldTitle(const ABase: TAtlasVcsBase; AKind: TAtlasVcsKind; const AMainBranch: string): string;
      static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.Text.Columns,
  Atlas.Text.Lines,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Texts;

{ TAtlasLineChangesCaptions }

class function TAtlasLineChangesCaptions.AgeText(const AAge: TAtlasAge): string;
begin
  case AAge.Unit_ of
    TAtlasAgeUnit.Minutes:
      Result := TAtlasVcsLineChangesTexts.Fmt(TAtlasVcsLineChangesTextId.BlameMinutes, [AAge.Count]);
    TAtlasAgeUnit.Hours:
      Result := TAtlasVcsLineChangesTexts.Fmt(TAtlasVcsLineChangesTextId.BlameHours, [AAge.Count]);
    TAtlasAgeUnit.Yesterday:
      Result := TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.BlameYesterday);
    TAtlasAgeUnit.Days:
      Result := TAtlasVcsLineChangesTexts.Fmt(TAtlasVcsLineChangesTextId.BlameDays, [AAge.Count]);
    TAtlasAgeUnit.Months:
      Result := TAtlasVcsLineChangesTexts.Fmt(TAtlasVcsLineChangesTextId.BlameMonths, [AAge.Count]);
    TAtlasAgeUnit.Years:
      Result := TAtlasVcsLineChangesTexts.Fmt(TAtlasVcsLineChangesTextId.BlameYears, [AAge.Count]);
  else
    Result := TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.BlameJustNow);
  end;
  // Ein Monat bzw. ein Jahr im Singular.
  if (AAge.Count = 1) and (AAge.Unit_ = TAtlasAgeUnit.Months) then
  begin
    Result := TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.BlameMonth);
  end
  else if (AAge.Count = 1) and (AAge.Unit_ = TAtlasAgeUnit.Years) then
  begin
    Result := TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.BlameYear);
  end;
end;

class function TAtlasLineChangesCaptions.EntryCaption(const AEntry: TAtlasVcsBlameLine; const ASuffix: string;
  ANowUtc: TDateTime): string;
var
  mAge: string;
begin
  mAge := AgeText(TAtlasLineChanges.Age(ANowUtc, AEntry.Date)) + ASuffix;
  // SVN liefert keinen Betreff.
  if AEntry.Summary = '' then
  begin
    Result := AEntry.Author + ', ' + mAge;
  end
  else
  begin
    Result := TAtlasVcsLineChangesTexts.Fmt(TAtlasVcsLineChangesTextId.BlameLine, [AEntry.Author, mAge,
      AEntry.Summary]);
  end;
end;

class function TAtlasLineChangesCaptions.CommitText(const AEntry: TAtlasVcsBlameLine; ALocalDate: TDateTime): string;
begin
  Result := TAtlasVcsLineChangesTexts.Fmt(TAtlasVcsLineChangesTextId.BlameCommitText,
    [AEntry.Author, FormatDateTime('dd.mm.yyyy hh":"nn', ALocalDate), AEntry.Summary]);
end;

class function TAtlasLineChangesCaptions.OriginEntry(const AEntry: TAtlasVcsBlameLine;
  const AOrigin: TAtlasVcsLineOrigin): TAtlasVcsBlameLine;
var
  mLine: string;
begin
  Result := AEntry;
  if AOrigin.Revision = '' then
  begin
    Exit;
  end;
  Result.Revision := AOrigin.Revision;
  Result.Author := AOrigin.Author;
  Result.Date := AOrigin.Date;
  Result.RepositoryPath := AOrigin.Path;
  Result.Summary := '';
  // Betreff ist die erste Zeile mit Text.
  for mLine in TTextLines.SplitLines(AOrigin.Message) do
  begin
    if Trim(mLine) <> '' then
    begin
      Result.Summary := Trim(mLine);
      Break;
    end;
  end;
end;

class function TAtlasLineChangesCaptions.MergeNote(AKind: TAtlasVcsKind; const AMerge: string): string;
const
  cShortHash = 8;
begin
  Result := '';
  if AMerge = '' then
  begin
    Exit;
  end;
  Result := Copy(AMerge, 1, cShortHash);
  if AKind = TAtlasVcsKind.Svn then
  begin
    Result := 'r' + AMerge;
  end;
  Result := TAtlasVcsLineChangesTexts.Fmt(TAtlasVcsLineChangesTextId.BlameMergeSkipped, [Result]);
end;

class function TAtlasLineChangesCaptions.EndColumn(const ALine: string; ATabWidth: Integer): Integer;
begin
  Result := Length(TTextColumns.DisplayLine(TrimRight(ALine), ATabWidth)) + 1;
end;

class function TAtlasLineChangesCaptions.OldText(const AChange: TAtlasLineChange): string;
var
  mIndex, mShown: Integer;
begin
  if AChange.Kind = TAtlasLineChangeKind.Added then
  begin
    Exit(TAtlasStrings.Text(TAtlasTextId.ChangeAddedTitle));
  end;
  mShown := Min(Length(AChange.OldLines), cMaxOldLines);
  Result := '';
  for mIndex := 0 to mShown - 1 do
  begin
    if mIndex > 0 then
    begin
      Result := Result + sLineBreak;
    end;
    Result := Result + AChange.OldLines[mIndex];
    if AChange.OldLines[mIndex] = '' then
    begin
      Result := Result + ' ';
    end;
  end;
  if Length(AChange.OldLines) > mShown then
  begin
    Result := Result + sLineBreak + TAtlasVcsLineChangesTexts.Fmt(TAtlasVcsLineChangesTextId.ChangeMoreLines,
      [Length(AChange.OldLines) - mShown]);
  end;
end;

class function TAtlasLineChangesCaptions.BaseText(const ABase: TAtlasVcsBase; AKind: TAtlasVcsKind;
  const AMainBranch: string): string;
const
  /// <summary>Name des letzten und des neuesten Stands: [SVN, Stand].</summary>
  cStandNames: array[Boolean, Boolean] of string = (('HEAD', '@{upstream}'), ('BASE', 'HEAD'));
var
  mSvn: Boolean;
begin
  mSvn := AKind = TAtlasVcsKind.Svn;
  Result := '';
  case ABase.Kind of
    TAtlasVcsBaseKind.WorkingCopy:
      Result := TAtlasVcsLineChangesTexts.Fmt(TAtlasVcsLineChangesTextId.BaseWorkingCopy, [cStandNames[mSvn, False]]);
    TAtlasVcsBaseKind.Upstream:
      Result := TAtlasVcsLineChangesTexts.Fmt(TAtlasVcsLineChangesTextId.BaseUpstream, [cStandNames[mSvn, True]]);
    TAtlasVcsBaseKind.Branch:
      Result := TAtlasVcsLineChangesTexts.Fmt(TAtlasVcsLineChangesTextId.BaseBranch, [ABase.Name]);
    TAtlasVcsBaseKind.Revision:
      Result := ABase.Name;
    TAtlasVcsBaseKind.BranchPoint:
      begin
        Result := TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.BasePoint);
        // SVN liest den Hauptbranch aus der Kopie, nicht aus der Einstellung.
        if not mSvn and (AMainBranch <> '') then
        begin
          Result := TAtlasVcsLineChangesTexts.Fmt(TAtlasVcsLineChangesTextId.BasePointOf, [AMainBranch]);
        end;
      end;
  end;
end;

class function TAtlasLineChangesCaptions.OldTitle(const ABase: TAtlasVcsBase; AKind: TAtlasVcsKind;
  const AMainBranch: string): string;
begin
  if ABase.Kind = TAtlasVcsBaseKind.WorkingCopy then
  begin
    Result := TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.ChangeOldTitle);
  end
  else
  begin
    Result := TAtlasVcsLineChangesTexts.Fmt(TAtlasVcsLineChangesTextId.ChangeBaseTitle,
      [BaseText(ABase, AKind, AMainBranch)]);
  end;
end;

end.
