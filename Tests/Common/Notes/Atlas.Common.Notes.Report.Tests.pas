unit Atlas.Common.Notes.Report.Tests;

// Tests der Ausgabe von get_notes (#3335): Auswahl nach Unit, Datei, Symbol, Art und verwaisten Einträgen, Markdown
// mit dem Hinweis „nur für den Benutzer“, klare Sätze ohne Ablage oder mit abgeschalteten Notizen, JSON.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Localization.Texts;

type
  [TestFixture]
  TCodeMarkReportTests = class
  private
    FLanguage: TTextLanguage;
  public
    /// <summary>Deutsche Texte; die Sprache des Prozesses kommt im TearDown zurück.</summary>
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Nach Datei und Zeile sortiert; Unit, Datei, Art und verwaiste filtern.</summary>
    [Test]
    procedure SelectFiltersAndSorts;
    /// <summary>Symbol: gleicher Name, Mitglied eines Typs oder einfacher Methodenname.</summary>
    [Test]
    procedure SelectBySymbol;
    /// <summary>Notizen mit Hinweis, Symbol und Datum, darunter ihr Text; Lesezeichen mit Name und Symbol.</summary>
    [Test]
    procedure MarkdownListsNotesAndBookmarks;
    /// <summary>Das Datum steht in Ortszeit wie im Tooltip der IDE, gespeichert ist UTC.</summary>
    [Test]
    procedure MarkdownShowsLocalDate;
    /// <summary>Abgeschaltete Notizen, fehlendes Notizbuch und fehlende Lesezeichen-Datei als Satz.</summary>
    [Test]
    procedure MarkdownExplainsMissingSources;
    /// <summary>JSON mit Zeilen ab 1; ohne mcp.notes kein Feld "notes".</summary>
    [Test]
    procedure JsonHasLinesFromOneAndHidesDisabledNotes;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.IOUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Common.Notes.Contract,
  Atlas.Common.Notes.Report;

function Root: string;
begin
  Result := ExpandFileName('Repo');
end;

function Mark(AKind: TCodeMarkKind; const AFile: string; ALine: Integer; const AText, ASymbol: string): TCodeMark;
begin
  Result := Default(TCodeMark);
  Result.Kind := AKind;
  Result.Id := AText;
  Result.FileName := TPath.Combine(Root, AFile);
  Result.Anchor.Anchor.Line := ALine;
  Result.Text := AText;
  Result.Symbol := ASymbol;
  Result.Created := EncodeDateTime(2026, 11, 28, 9, 30, 0, 0);
end;

function Sample: TArray<TCodeMark>;
begin
  Result := [Mark(TCodeMarkKind.Note, 'TimeChart.pas', 239, 'NiceMax nochmals', 'TAtlasTimeChart.NiceMax'),
    Mark(TCodeMarkKind.Bookmark, 'TimeChart.pas', 197, 'Achsenteilung', 'TAtlasTimeChart.Ticks'),
    Mark(TCodeMarkKind.Note, 'TimeChart.pas', 211, 'Rundung'#10'Int64-Grenze', 'TAtlasTimeChart.NiceMax'),
    Mark(TCodeMarkKind.Note, 'Kunde.pas', 3, 'Kunde', '')];
  Result[3].Orphaned := True;
end;

function Filter(AKinds: TCodeMarkKinds): TCodeMarkFilter;
begin
  Result := Default(TCodeMarkFilter);
  Result.Kinds := AKinds;
end;

function Enabled: TCodeMarkSources;
begin
  Result.NotesEnabled := True;
  Result.NoteBookFound := True;
  Result.BookmarkFileFound := True;
end;

procedure TCodeMarkReportTests.Setup;
begin
  FLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.German);
end;

procedure TCodeMarkReportTests.TearDown;
begin
  TAtlasLocale.Use(FLanguage);
end;

procedure TCodeMarkReportTests.SelectFiltersAndSorts;
var
  mFilter: TCodeMarkFilter;
  mMarks: TArray<TCodeMark>;
begin
  mFilter := Filter([TCodeMarkKind.Note, TCodeMarkKind.Bookmark]);
  mMarks := TCodeMarkReport.Select(Sample, mFilter);
  Assert.AreEqual(3, Integer(Length(mMarks)), 'verwaiste nur auf Wunsch');
  Assert.AreEqual(197, mMarks[0].Line);
  Assert.AreEqual(211, mMarks[1].Line);
  mFilter.IncludeOrphaned := True;
  Assert.AreEqual(4, Integer(Length(TCodeMarkReport.Select(Sample, mFilter))));
  mFilter.UnitName := 'kunde';
  Assert.AreEqual(1, Integer(Length(TCodeMarkReport.Select(Sample, mFilter))));
  mFilter.UnitName := '';
  mFilter.FileName := TPath.Combine(Root, 'TimeChart.pas');
  Assert.AreEqual(3, Integer(Length(TCodeMarkReport.Select(Sample, mFilter))));
  mFilter.Kinds := [TCodeMarkKind.Bookmark];
  Assert.AreEqual(1, Integer(Length(TCodeMarkReport.Select(Sample, mFilter))));
end;

procedure TCodeMarkReportTests.SelectBySymbol;
var
  mFilter: TCodeMarkFilter;
begin
  mFilter := Filter([TCodeMarkKind.Note, TCodeMarkKind.Bookmark]);
  mFilter.Symbol := 'TAtlasTimeChart';
  Assert.AreEqual(3, Integer(Length(TCodeMarkReport.Select(Sample, mFilter))), 'Mitglieder des Typs');
  mFilter.Symbol := 'tatlastimechart.nicemax';
  Assert.AreEqual(2, Integer(Length(TCodeMarkReport.Select(Sample, mFilter))));
  mFilter.Symbol := 'Ticks';
  Assert.AreEqual(1, Integer(Length(TCodeMarkReport.Select(Sample, mFilter))), 'einfacher Name');
  mFilter.Symbol := 'TAtlasTime';
  Assert.AreEqual(0, Integer(Length(TCodeMarkReport.Select(Sample, mFilter))), 'nur ganze Namen');
end;

procedure TCodeMarkReportTests.MarkdownListsNotesAndBookmarks;
var
  mText: string;
begin
  mText := TCodeMarkReport.Markdown(TCodeMarkReport.Select(Sample, Filter([TCodeMarkKind.Note,
    TCodeMarkKind.Bookmark])), Enabled, [TCodeMarkKind.Note, TCodeMarkKind.Bookmark], Root);
  Assert.Contains(mText, 'Notizen (2, nur für den Benutzer, nicht im Quelltext):');
  Assert.Contains(mText, '- TimeChart.pas:212 TAtlasTimeChart.NiceMax · 28.11.2026'#10'  Rundung'#10 +
    '  Int64-Grenze');
  Assert.Contains(mText, 'Lesezeichen (1):'#10'- TimeChart.pas:198 „Achsenteilung“ (TAtlasTimeChart.Ticks)');
  Assert.IsTrue(Pos('Rundung', mText) < Pos('NiceMax nochmals', mText), 'nach Zeile');
end;

procedure TCodeMarkReportTests.MarkdownShowsLocalDate;
var
  mMarks: TArray<TCodeMark>;
  mText: string;
  mMark: TCodeMark;
begin
  // Kurz vor und kurz nach Mitternacht UTC: Östlich und westlich von Greenwich wechselt je einer den Tag.
  mMarks := TArray<TCodeMark>.Create(Mark(TCodeMarkKind.Note, 'Kunde.pas', 1, 'spät', ''),
    Mark(TCodeMarkKind.Note, 'Kunde.pas', 2, 'früh', ''));
  mMarks[0].Created := EncodeDateTime(2026, 11, 27, 23, 30, 0, 0);
  mMarks[1].Created := EncodeDateTime(2026, 11, 28, 0, 30, 0, 0);
  mText := TCodeMarkReport.Markdown(mMarks, Enabled, [TCodeMarkKind.Note], Root);
  for mMark in mMarks do
  begin
    Assert.Contains(mText, ' · ' + FormatDateTime('dd.mm.yyyy', TTimeZone.Local.ToLocalTime(mMark.Created)) +
      #10'  ' + mMark.Text);
  end;
end;

procedure TCodeMarkReportTests.MarkdownExplainsMissingSources;
var
  mSources: TCodeMarkSources;
  mText: string;
begin
  mSources := Default(TCodeMarkSources);
  mText := TCodeMarkReport.Markdown(nil, mSources, [TCodeMarkKind.Note, TCodeMarkKind.Bookmark], Root);
  Assert.Contains(mText, 'mcp.notes');
  Assert.Contains(mText, 'keine Lesezeichen-Datei');
  mSources.NotesEnabled := True;
  mText := TCodeMarkReport.Markdown(nil, mSources, [TCodeMarkKind.Note], Root);
  Assert.Contains(mText, 'kein Notizbuch');
  Assert.IsFalse(mText.Contains('Lesezeichen'), 'nur verlangte Arten');
  mText := TCodeMarkReport.Markdown(nil, Enabled, [TCodeMarkKind.Note, TCodeMarkKind.Bookmark], Root);
  Assert.Contains(mText, 'Notizen: keine.');
  Assert.Contains(mText, 'Lesezeichen: keine.');
end;

procedure TCodeMarkReportTests.JsonHasLinesFromOneAndHidesDisabledNotes;
var
  mRoot: TJSONObject;
  mSources: TCodeMarkSources;
  mNotes, mBookmarks: TArray<TJSONObject>;
begin
  mRoot := TJsonRead.ParseObject(TCodeMarkReport.Json(Sample, Enabled, [TCodeMarkKind.Note,
    TCodeMarkKind.Bookmark], Root));
  try
    Assert.AreEqual(1, TJsonRead.Int(mRoot, 'format'));
    Assert.IsTrue(TJsonRead.Flag(mRoot, 'notesEnabled'));
    Assert.IsTrue(TJsonRead.Text(mRoot, 'notice') <> '');
    mNotes := TJsonRead.Objects(mRoot, 'notes');
    mBookmarks := TJsonRead.Objects(mRoot, 'bookmarks');
    Assert.AreEqual(3, Integer(Length(mNotes)));
    Assert.AreEqual(1, Integer(Length(mBookmarks)));
    Assert.AreEqual(240, TJsonRead.Int(mNotes[0], 'line'));
    Assert.AreEqual('TimeChart.pas', TJsonRead.Text(mNotes[0], 'file'));
    Assert.AreEqual('TAtlasTimeChart.NiceMax', TJsonRead.Text(mNotes[0], 'symbol'));
    Assert.IsTrue(TJsonRead.Flag(mNotes[2], 'orphaned'));
    Assert.AreEqual('Achsenteilung', TJsonRead.Text(mBookmarks[0], 'name'));
  finally
    mRoot.Free;
  end;
  mSources := Enabled;
  mSources.NotesEnabled := False;
  mRoot := TJsonRead.ParseObject(TCodeMarkReport.Json(Sample, mSources, [TCodeMarkKind.Note,
    TCodeMarkKind.Bookmark], Root));
  try
    Assert.IsFalse(TJsonRead.Flag(mRoot, 'notesEnabled'));
    Assert.IsNull(mRoot.GetValue('notes'));
    Assert.AreEqual(1, Integer(Length(TJsonRead.Objects(mRoot, 'bookmarks'))));
  finally
    mRoot.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TCodeMarkReportTests);

end.
