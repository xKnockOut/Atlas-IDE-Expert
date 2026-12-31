/// <summary>Texte der Zeilenhistorie zum Stand der beobachteten Datei: Randanzeige und Hover.</summary>
/// <remarks>
/// Macht aus IAtlasLineWatch, was der Editor zur Zeilenhistorie (#507) zeigt: die Randanzeige hinter dem Zeilenende mit
/// dem Anhang des Trackers (#1275) und den Hover mit dem Commit, auch hinter einem Merge (#2588). Die einzelnen Texte
/// baut Atlas.IDE.VersionControl.LineChanges.Hosting.Captions. Ohne VCL und Open Tools API.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.BlameTexts;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.LineChanges.Contract.Watch;

type
  /// <summary>Commit und Text für den Hover der Zeilenhistorie.</summary>
  TAtlasLineHover = record
    /// <summary>Commit, der die Zeile geändert hat, auch hinter einem Merge (#2588).</summary>
    Entry: TAtlasVcsBlameLine;
    /// <summary>Ganze Nachricht dieses Commits, sofern geladen, sonst der Betreff.</summary>
    Message: string;
    /// <summary>Überschrift mit der Revision des Commits.</summary>
    Title: string;
    /// <summary>Autor, Datum (Ortszeit), Betreff und der übersprungene Merge.</summary>
    Text: string;
  end;

  /// <summary>Texte der Zeilenhistorie zu einem Stand.</summary>
  TAtlasLineBlameTexts = class
  public
    /// <summary>Text der Randanzeige für Pufferzeile ABufferLine; '' ohne. ASuffix liefert den Anhang hinter der Zeit
    /// (" · ATL-97") zur Nachricht; AEntry: Eintrag von blame (-1 ohne), AUnsaved: Zeile nicht gespeichert.</summary>
    class function Caption(const AWatch: IAtlasLineWatch; ABufferLine: Integer; const ASuffix: TFunc<string, string>;
      out AEntry: Integer; out AUnsaved: Boolean): string; static;
    /// <summary>Hover zum Eintrag AEntry von blame (vorher mit HasEntry prüfen) an Pufferzeile ALine. Der Commit
    /// hinter einem Merge kommt beim ersten Mal später: Dann folgt AChanged im Hauptthread.</summary>
    class function Hover(const AWatch: IAtlasLineWatch; AEntry, ALine: Integer;
      const AChanged: TProc): TAtlasLineHover; static;
  end;

implementation

uses
  System.DateUtils,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Captions,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Texts;

{ TAtlasLineBlameTexts }

class function TAtlasLineBlameTexts.Caption(const AWatch: IAtlasLineWatch; ABufferLine: Integer;
  const ASuffix: TFunc<string, string>; out AEntry: Integer; out AUnsaved: Boolean): string;
var
  mEntry: TAtlasVcsBlameLine;
  mSuffix: string;
begin
  Result := '';
  if not AWatch.Blame.EntryAt(ABufferLine, AEntry, AUnsaved) then
  begin
    Exit;
  end;
  if AUnsaved then
  begin
    Exit(TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.BlameUnsaved));
  end;
  mEntry := AWatch.Blame.Entry(AEntry);
  if mEntry.Uncommitted then
  begin
    Exit(TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.BlameUncommitted));
  end;
  // Kennungen aus der Nachricht hinter der Zeit (#1275), aus dem Speicher, ohne Tracker.
  mSuffix := '';
  if Assigned(ASuffix) then
  begin
    mSuffix := ASuffix(AWatch.Blame.MessageOf(mEntry));
  end;
  Result := TAtlasLineChangesCaptions.EntryCaption(mEntry, mSuffix, TTimeZone.Local.ToUniversalTime(Now));
end;

class function TAtlasLineBlameTexts.Hover(const AWatch: IAtlasLineWatch; AEntry, ALine: Integer;
  const AChanged: TProc): TAtlasLineHover;
var
  mCommit: TAtlasLineCommit;
  mNote: string;
begin
  mCommit := AWatch.CommitOf(AEntry, ALine, AChanged);
  Result.Entry := mCommit.Entry;
  Result.Message := mCommit.Message;
  Result.Title := TAtlasVcsLineChangesTexts.Fmt(TAtlasVcsLineChangesTextId.BlameCommitTitle, [Result.Entry.Revision]);
  Result.Text := TAtlasLineChangesCaptions.CommitText(Result.Entry, TTimeZone.Local.ToLocalTime(Result.Entry.Date));
  mNote := TAtlasLineChangesCaptions.MergeNote(AWatch.VcsKind, mCommit.Merge);
  if mNote <> '' then
  begin
    Result.Text := TrimRight(Result.Text) + #10#10 + mNote;
  end;
end;

end.
