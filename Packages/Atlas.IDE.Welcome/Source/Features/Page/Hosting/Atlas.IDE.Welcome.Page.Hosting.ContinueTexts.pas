/// <summary>Texte des Bereichs „Weiterarbeiten“: Zeilen, Alter, Commits, Tooltips und Spalten der Liste
/// „Gemerkt“.</summary>
/// <remarks>
/// Texte des Bereichs „Weiterarbeiten“ der Willkommensseite (#755) ohne Steuerelement: Kopf- und Detailzeile eines
/// Arbeitsstands, Alter, Commits samt Tooltip, Tooltip eines Arbeitsstands und die Spalten der Liste „Gemerkt“.
/// Gezeichnet wird in Atlas.IDE.Welcome.Page.Hosting.Continue.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.ContinueTexts;

interface

uses
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Rules;

type

  /// <summary>Texte des Bereichs „Weiterarbeiten“, ohne Steuerelement.</summary>
  TAtlasContinueTexts = class
  public const
    cSeparator = ' · ';
    cArrow = ' ' + #$203A + ' ';
    cDash = ' ' + #$2014 + ' ';
  public
    /// <summary>Kopfzeile: „Name · 7 Reiter“.</summary>
    class function TitleText(const AEntry: TAtlasContinueEntry): string; static;
    /// <summary>Zweite Zeile: zuletzt bearbeitete Datei und Methode, z. B. „Kunde.pas › TKunde.Laden“.</summary>
    class function DetailText(const AEntry: TAtlasContinueEntry): string; static;
    /// <summary>„7 Reiter“ bzw. „1 Reiter“.</summary>
    class function TabsText(ACount: Integer): string; static;
    /// <summary>„gerade eben“, „vor 5 Min.“, „vor 2 Std.“, „gestern 18:40“ bzw. Datum mit Uhrzeit.</summary>
    class function AgeText(AAtUtc, ANowUtc: TDateTime; const ARules: IAtlasWelcomeContinueRules): string;
      static;
    /// <summary>Zeile eines Commits: „abc1234 Betreff — Autor · Kunde.pas“.</summary>
    class function CommitText(const ACommit: TAtlasContinueCommit): string; static;
    /// <summary>Tooltip eines Commits: Kurz-Hash, Betreff, Autor, Datum und Dateien.</summary>
    class function CommitHint(const ACommit: TAtlasContinueCommit): string; static;
    /// <summary>Tooltip eines Arbeitsstands: Projekt, Reiter, Zeitpunkt und letzte Stelle.</summary>
    class function HintFor(const AEntry: TAtlasContinueEntry): string; static;
    /// <summary>Spalten einer Zeile der Liste „Gemerkt“: Art, Text, Datei und Zeile, Projekt.</summary>
    class function SavedCells(const AItem: TAtlasSavedItem;
      const ARules: IAtlasWelcomeContinueRules): TArray<string>; static;
    /// <summary>Text zur Art einer gemerkten Stelle (Notiz, Lesezeichen, Favorit).</summary>
    class function KindText(AKind: TAtlasSavedKind): string; static;
    /// <summary>Aktuelle Zeit in UTC.</summary>
    class function NowUtc: TDateTime; static;
    /// <summary>Zeitpunkt AUtc als Ortszeit-Text.</summary>
    class function LocalText(AUtc: TDateTime): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.DateUtils,
  Atlas.Text.Uris,
  Atlas.IDE.Welcome.Page.Hosting.Age,
  Atlas.IDE.Welcome.Page.Hosting.ContinueIssues,
  Atlas.IDE.Welcome.Page.Hosting.Texts;

{ TAtlasContinueTexts }

class function TAtlasContinueTexts.TitleText(const AEntry: TAtlasContinueEntry): string;
begin
  Result := AEntry.Name + cSeparator + TabsText(AEntry.State.TabCount);
end;

class function TAtlasContinueTexts.DetailText(const AEntry: TAtlasContinueEntry): string;
var
  mTab: TAtlasWorkTab;
begin
  mTab := AEntry.LastTab;
  Result := TTextUris.FileNameOf(Trim(mTab.FileName));
  if mTab.Method <> '' then
  begin
    Result := Result + cArrow + mTab.Method;
  end;
end;

class function TAtlasContinueTexts.TabsText(ACount: Integer): string;
begin
  // Gemeinsam mit dem Reiter „Issues“ (#2052).
  Result := TAtlasContinueIssueTexts.TabsText(ACount);
end;

class function TAtlasContinueTexts.AgeText(AAtUtc, ANowUtc: TDateTime;
  const ARules: IAtlasWelcomeContinueRules): string;
begin
  Result := TAtlasWelcomeAge.Text(AAtUtc, ANowUtc, ARules);
end;

class function TAtlasContinueTexts.CommitText(const ACommit: TAtlasContinueCommit): string;
var
  mNames: TArray<string>;
  mFileName: string;
begin
  mNames := nil;
  for mFileName in ACommit.Files do
  begin
    mNames := mNames + [TTextUris.FileNameOf(Trim(mFileName))];
  end;
  Result := ACommit.Commit.ShortHash + '  ' + ACommit.Commit.Summary + cDash + ACommit.Commit.Author;
  if Length(mNames) > 0 then
  begin
    Result := Result + cSeparator + string.Join(', ', mNames);
  end;
end;

class function TAtlasContinueTexts.CommitHint(const ACommit: TAtlasContinueCommit): string;
var
  mLines: TStringList;
begin
  mLines := TStringList.Create;
  try
    mLines.Add(ACommit.Commit.ShortHash + ' ' + ACommit.Commit.Summary);
    mLines.Add(TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeContinueCommitAuthor, [ACommit.Commit.Author]));
    mLines.Add(TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeContinueCommitDate,
      [LocalText(ACommit.Commit.Date)]));
    mLines.Add(TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeContinueCommitAffects,
      [string.Join(', ', ACommit.Files)]));
    mLines.Add(TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeContinueCommitClick));
    Result := TrimRight(mLines.Text);
  finally
    mLines.Free;
  end;
end;

class function TAtlasContinueTexts.HintFor(const AEntry: TAtlasContinueEntry): string;
var
  mLines: TStringList;
  mTab: TAtlasWorkTab;
  mPlace: string;
begin
  mLines := TStringList.Create;
  try
    mLines.Add(AEntry.Project);
    mLines.Add(TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeContinueHintSaved, [TabsText(AEntry.State.TabCount),
      LocalText(AEntry.State.At)]));
    mTab := AEntry.LastTab;
    if mTab.FileName <> '' then
    begin
      mPlace := mTab.FileName;
      if mTab.Line > 0 then
      begin
        mPlace := mPlace + ':' + IntToStr(mTab.Line);
      end;
      if mTab.Method <> '' then
      begin
        mPlace := mPlace + cArrow + mTab.Method;
      end;
      mLines.Add(TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeContinueHintLast, [mPlace]));
    end;
    mLines.Add(TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeContinueHintResume));
    Result := TrimRight(mLines.Text);
  finally
    mLines.Free;
  end;
end;

class function TAtlasContinueTexts.SavedCells(const AItem: TAtlasSavedItem;
  const ARules: IAtlasWelcomeContinueRules): TArray<string>;
var
  mText, mProject: string;
begin
  mText := AItem.Text;
  if AItem.Lost then
  begin
    mText := mText + ' ' + TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeSavedLost);
  end;
  mProject := AItem.ProjectName;
  if AItem.Kind = TAtlasSavedKind.Favorite then
  begin
    mProject := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeSavedAllProjects);
  end;
  Result := [KindText(AItem.Kind), mText, ARules.Place(AItem), mProject];
end;

class function TAtlasContinueTexts.KindText(AKind: TAtlasSavedKind): string;
begin
  case AKind of
    TAtlasSavedKind.Note:
      Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeSavedNote);
    TAtlasSavedKind.Bookmark:
      Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeSavedBookmark);
  else
    Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeSavedFavorite);
  end;
end;

class function TAtlasContinueTexts.NowUtc: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

class function TAtlasContinueTexts.LocalText(AUtc: TDateTime): string;
begin
  Result := TAtlasWelcomeStrings.LocalTime(AUtc);
end;

end.
