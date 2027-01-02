unit Atlas.Common.History.ChangedFiles.Tests;

// Tests für die Auswahl geänderter Dateien (#157).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TChangedFilesTests = class
  public
    [Test]
    procedure NameStatusRenamedAndDeleted;
    /// <summary>Art je Datei aus Git und SVN, gelöschte und alte Namen eingeschlossen (#2587).</summary>
    [Test]
    procedure ChangesWithKindAndOldName;
    [Test]
    procedure HunksToLines;
    [Test]
    procedure IncludeNamesWithoutSwitches;
    [Test]
    procedure SelectUnitsAndForms;
    [Test]
    procedure SelectByInclude;
    [Test]
    procedure ProjectFileSelectsAll;
    [Test]
    procedure LinesOfFullPath;
    [Test]
    procedure QuotedPaths;
    [Test]
    procedure SvnStatusAndSummarize;
    [Test]
    procedure SvnDiffCountsOnlyAddedLines;
    [Test]
    procedure GitAndSvnAgreeOnGaps;
    /// <summary>git hängt an Pfade mit Leerzeichen einen Tabulator an; er gehört nicht zum Pfad.</summary>
    [Test]
    procedure HunksOfPathWithSpace;
    /// <summary>Eine neue Zeile, die mit „++ “ beginnt, ist kein Kopf einer Datei.</summary>
    [Test]
    procedure AddedPlusPlusLineIsNoHeader;
    /// <summary>Projekt- und Konfigurationsdateien weiten die Auswahl aus; SelectAffected bleibt bei den betroffenen
    /// Dateien (#2585).</summary>
    [Test]
    procedure WideningNamesProjectFiles;
    [Test]
    procedure AffectedSelectionIgnoresWidening;
    /// <summary>Zeilen aus zwei Texten wie aus "git diff -U0" (#2585).</summary>
    [Test]
    procedure LinesBetweenTexts;
    [Test]
    procedure LinesBetweenIgnoresLineEndings;
    /// <summary>In einer großen Datei bleiben die Zeilen zwischen zwei Änderungen unverändert.</summary>
    [Test]
    procedure LinesBetweenKeepsDistantChangesApart;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.History.ChangedFiles;

function P(const APath: string): string;
begin
  Result := TChangedFiles.FullPath('C:\Repo', APath);
end;

{ TChangedFilesTests }

procedure TChangedFilesTests.NameStatusRenamedAndDeleted;
var
  mPaths: TArray<string>;
begin
  mPaths := TChangedFiles.ParseNameStatus(['M'#9'Src/Kunden.pas', 'R087'#9'Src/Alt.pas'#9'Src/Neu.pas',
    'D'#9'Src/Weg.pas', 'A'#9'Src/Form1.dfm', 'warning: irgendwas']);
  Assert.AreEqual(3, Integer(Length(mPaths)));
  Assert.AreEqual('Src/Kunden.pas', mPaths[0]);
  Assert.AreEqual('Src/Neu.pas', mPaths[1]);
  Assert.AreEqual('Src/Form1.dfm', mPaths[2]);
end;

/// <summary>"Art:Pfad" je Datei, bei Moved mit "<alter Pfad" und "=" bei gleichem Inhalt.</summary>
function Described(const AFiles: TArray<TChangedFile>): string;
const
  cKinds: array[TChangedFileKind] of string = ('M', 'A', 'D', 'R');
var
  mFile: TChangedFile;
begin
  Result := '';
  for mFile in AFiles do
  begin
    Result := Result + cKinds[mFile.Kind] + ':' + mFile.Path;
    if mFile.Kind = TChangedFileKind.Moved then
    begin
      Result := Result + '<' + mFile.OldPath + BoolToStr(mFile.Same, True).Substring(0, 1);
    end;
    Result := Result + '|';
  end;
end;

procedure TChangedFilesTests.ChangesWithKindAndOldName;
begin
  Assert.AreEqual('M:Src/Kunden.pas|R:Src/Neu.pas<Src/Alt.pasF|R:B/X.pas<A/X.pasT|D:Src/ü.pas|A:Src/Form1.dfm|' +
    'A:Kopie.pas|M:Typ.pas|', Described(TChangedFiles.ParseChanges(['M'#9'Src/Kunden.pas',
    'R087'#9'Src/Alt.pas'#9'Src/Neu.pas', 'R100'#9'A/X.pas'#9'B/X.pas', 'D'#9'"Src/\303\274.pas"',
    'A'#9'Src/Form1.dfm', 'C075'#9'Vorlage.pas'#9'Kopie.pas', 'T'#9'Typ.pas', 'warning: irgendwas', #9, 'M'#9])));
  Assert.AreEqual('M:Src/A.pas|D:Weg.pas|A:Neu.pas|M:Ersetzt.pas|', Described(TChangedFiles.ParseSvnChanges([
    'M       Src/A.pas', 'D       Weg.pas', 'A       Neu.pas', 'R       Ersetzt.pas', ' M      Eigenschaft.pas'])));
end;

procedure TChangedFilesTests.HunksToLines;
var
  mChanges: TArray<TChangedLines>;
begin
  mChanges := TChangedFiles.ParseHunks(['diff --git a/A.pas b/A.pas', '--- a/A.pas', '+++ b/A.pas',
    '@@ -3,0 +4,2 @@ procedure X;', '+  Neu;', '+  Neu2;', '@@ -10 +12 @@', '-alt', '+neu', '@@ -20,3 +21,0 @@',
    'diff --git a/B.pas b/B.pas', '--- a/B.pas', '+++ /dev/null', '@@ -1,5 +0,0 @@']);
  Assert.AreEqual(1, Integer(Length(mChanges)));
  Assert.AreEqual('A.pas', mChanges[0].Path);
  Assert.AreEqual(2, Integer(Length(mChanges[0].Spans)));
  // Zeilen 4-5 und 12 (1-basiert) sind 3, 4 und 11 (0-basiert).
  Assert.IsFalse(mChanges[0].Contains(2));
  Assert.IsTrue(mChanges[0].Contains(3));
  Assert.IsTrue(mChanges[0].Contains(4));
  Assert.IsFalse(mChanges[0].Contains(5));
  Assert.IsTrue(mChanges[0].Contains(11));
  Assert.IsFalse(mChanges[0].Contains(20));
end;

procedure TChangedFilesTests.IncludeNamesWithoutSwitches;
var
  mNames: TArray<string>;
begin
  mNames := TChangedFiles.IncludeNames('{$I Defines.inc}'#10'{$I+}'#10'{$IFDEF X}{$ENDIF}'#10 +
    '{$INCLUDE ''Pfad mit Leer\Opt.inc''}'#10'(*$I Alt*)'#10'{$I-}');
  Assert.AreEqual(3, Integer(Length(mNames)));
  Assert.AreEqual('Defines.inc', mNames[0]);
  Assert.AreEqual('Pfad mit Leer\Opt.inc', mNames[1]);
  Assert.AreEqual('Alt', mNames[2]);
end;

procedure TChangedFilesTests.SelectUnitsAndForms;
var
  mSelected: TArray<string>;
begin
  mSelected := TChangedFiles.Select([P('Src/Kunden.pas'), P('Src/Haupt.dfm'), P('README.md')],
    [P('Src/Kunden.pas'), P('Src/Haupt.pas'), P('Src/Rest.pas')], nil);
  Assert.AreEqual(2, Integer(Length(mSelected)));
  Assert.AreEqual(P('Src/Kunden.pas'), mSelected[0]);
  Assert.AreEqual(P('Src/Haupt.pas'), mSelected[1]);
end;

procedure TChangedFilesTests.SelectByInclude;
var
  mSelected: TArray<string>;
begin
  mSelected := TChangedFiles.Select([P('Inc/Defines.inc')], [P('Src/A.pas'), P('Src/B.pas'), P('Src/C.pas')],
    function(const AFileName: string): TArray<string>
    begin
      if SameText(ExtractFileName(AFileName), 'A.pas') then
      begin
        Result := ['..\Inc\Defines.inc'];
      end
      else if SameText(ExtractFileName(AFileName), 'B.pas') then
      begin
        Result := ['Defines'];
      end
      else
      begin
        Result := ['Andere.inc'];
      end;
    end);
  Assert.AreEqual(2, Integer(Length(mSelected)));
  Assert.AreEqual(P('Src/B.pas'), mSelected[1]);
end;

procedure TChangedFilesTests.ProjectFileSelectsAll;
begin
  Assert.AreEqual(2, Integer(Length(TChangedFiles.Select([P('Projekt.dproj')], [P('A.pas'), P('B.pas')], nil))));
  Assert.AreEqual(2, Integer(Length(TChangedFiles.Select([P('atlas.json')], [P('A.pas'), P('B.pas')], nil))));
  Assert.AreEqual(2, Integer(Length(TChangedFiles.Select([P('delphi-lsp.json')], [P('A.pas'), P('B.pas')], nil))),
    'früherer Name der atlas.json');
  Assert.AreEqual(0, Integer(Length(TChangedFiles.Select([P('docs/X.md')], [P('A.pas'), P('B.pas')], nil))));
end;

procedure TChangedFilesTests.LinesOfFullPath;
var
  mLines: TChangedLines;
  mChanges: TArray<TChangedLines>;
begin
  mChanges := TChangedFiles.ParseHunks(['+++ b/Src/A.pas', '@@ -1 +1 @@']);
  Assert.IsTrue(TChangedFiles.LinesOf(mChanges, 'C:\Repo', P('src/a.pas'), mLines));
  Assert.IsTrue(mLines.Contains(0));
  Assert.IsFalse(TChangedFiles.LinesOf(mChanges, 'C:\Repo', P('Src/B.pas'), mLines));
end;

procedure TChangedFilesTests.QuotedPaths;
begin
  Assert.AreEqual('Src/Kunde.pas', TChangedFiles.UnquotePath('Src/Kunde.pas'));
  Assert.AreEqual('Src/'#$00E4'nderung mit Leer.pas',
    TChangedFiles.UnquotePath('"Src/\303\244nderung mit Leer.pas"'));
  Assert.AreEqual('A"B.pas', TChangedFiles.UnquotePath('"A\"B.pas"'));
  Assert.AreEqual('Src/'#$00FC'.pas', TChangedFiles.ParseNameStatus(['M'#9'"Src/\303\274.pas"'])[0]);
  Assert.AreEqual('Src/'#$00FC'.pas', TChangedFiles.ParseHunks(['+++ "b/Src/\303\274.pas"'])[0].Path);
end;

procedure TChangedFilesTests.SvnStatusAndSummarize;
var
  mPaths: TArray<string>;
begin
  mPaths := TChangedFiles.ParseSvnStatus(['M       Src\Kunde.pas', 'A  +    Src\Neu.pas', 'D       Src\Weg.pas',
    '?       Src\Entwurf.pas', ' M      Src', 'R       Src\Ersetzt.pas'], False);
  Assert.AreEqual(3, Integer(Length(mPaths)));
  Assert.AreEqual('Src\Kunde.pas', mPaths[0]);
  Assert.AreEqual('Src\Neu.pas', mPaths[1]);
  Assert.AreEqual('Src\Ersetzt.pas', mPaths[2]);
  Assert.AreEqual(4, Integer(Length(TChangedFiles.ParseSvnStatus(['M       A.pas', '?       B.pas',
    'A       C.dfm', 'D       D.pas', '?       E.pas'], True))));
  mPaths := TChangedFiles.ParseSvnSummarize(['M       Src/Kunde.pas', 'D       Src/Weg.pas', ' M      Src/Prop.pas',
    'A       Src/Form1.dfm']);
  Assert.AreEqual(2, Integer(Length(mPaths)));
  Assert.AreEqual('Src/Form1.dfm', mPaths[1]);
end;

procedure TChangedFilesTests.SvnDiffCountsOnlyAddedLines;
var
  mChanges: TArray<TChangedLines>;
begin
  mChanges := TChangedFiles.ParseSvnDiff(['Index: Src/A.pas', StringOfChar('=', 67),
    '--- Src/A.pas'#9'(revision 12)', '+++ Src/A.pas'#9'(working copy)', '@@ -3,5 +3,6 @@', ' kontext',
    '-alt', '+neu', '+neu2', ' kontext', ' kontext', '@@ -20,2 +21,2 @@', ' kontext', '+neu3', '-alt',
    'Index: Src/B.pas']);
  Assert.AreEqual(1, Integer(Length(mChanges)));
  Assert.AreEqual('Src/A.pas', mChanges[0].Path);
  // Zeile 3 (1-basiert) ist Kontext, 4 und 5 neu, 22 neu.
  Assert.IsFalse(mChanges[0].Contains(2));
  Assert.IsTrue(mChanges[0].Contains(3));
  Assert.IsTrue(mChanges[0].Contains(4));
  Assert.IsFalse(mChanges[0].Contains(5));
  Assert.IsFalse(mChanges[0].Contains(20));
  Assert.IsTrue(mChanges[0].Contains(21));
  Assert.AreEqual(2, Integer(Length(mChanges[0].Spans)));
end;

procedure TChangedFilesTests.GitAndSvnAgreeOnGaps;
var
  mGit, mSvn: TArray<TChangedLines>;
begin
  // Dieselbe Änderung (#1353): alte Zeilen 5 und 6 entfernt, alte Zeile 9 ersetzt; Git mit -U0, SVN mit Kontext.
  mGit := TChangedFiles.ParseHunks(['+++ b/Src/A.pas', '@@ -5,2 +4,0 @@', '@@ -9 +7 @@']);
  mSvn := TChangedFiles.ParseSvnDiff(['Index: Src/A.pas', '--- Src/A.pas'#9'(revision 12)',
    '+++ Src/A.pas'#9'(working copy)', '@@ -3,8 +3,6 @@', ' z3', ' z4', '-z5', '-z6', ' z7', ' z8', '-z9', '+neu9',
    ' z10']);
  Assert.AreEqual(1, Integer(Length(mGit)));
  Assert.AreEqual(1, Integer(Length(mSvn)));
  Assert.AreEqual(1, Integer(Length(mGit[0].Gaps)));
  Assert.AreEqual(1, Integer(Length(mSvn[0].Gaps)));
  // Vor der 0-basierten Zeile 4 der neuen Fassung (z7) fehlen sie.
  Assert.AreEqual(4, mGit[0].Gaps[0]);
  Assert.AreEqual(mGit[0].Gaps[0], mSvn[0].Gaps[0]);
  Assert.AreEqual(1, Integer(Length(mGit[0].Spans)));
  Assert.AreEqual(1, Integer(Length(mSvn[0].Spans)));
  Assert.AreEqual(6, mGit[0].Spans[0].First);
  Assert.AreEqual(mGit[0].Spans[0].First, mSvn[0].Spans[0].First);
  Assert.AreEqual(mGit[0].Spans[0].Last, mSvn[0].Spans[0].Last);
  // Am Dateiende entfernt (SVN: kein "+" mehr danach).
  mSvn := TChangedFiles.ParseSvnDiff(['+++ Src/A.pas', '@@ -1,3 +1,1 @@', ' z1', '-z2', '-z3']);
  Assert.AreEqual(1, Integer(Length(mSvn[0].Gaps)));
  Assert.AreEqual(1, mSvn[0].Gaps[0]);
  Assert.AreEqual(1, TChangedFiles.ParseHunks(['+++ b/Src/A.pas', '@@ -2,2 +1,0 @@'])[0].Gaps[0]);
end;

procedure TChangedFilesTests.HunksOfPathWithSpace;
begin
  Assert.AreEqual('Meine Units/A.pas', TChangedFiles.ParseHunks(['+++ b/Meine Units/A.pas'#9, '@@ -1 +1 @@'])[0].Path);
end;

procedure TChangedFilesTests.AddedPlusPlusLineIsNoHeader;
var
  mChanges: TArray<TChangedLines>;
begin
  mChanges := TChangedFiles.ParseHunks(['diff --git a/A.md b/A.md', '--- a/A.md', '+++ b/A.md', '@@ -1,0 +2 @@',
    '+++ b/x', '@@ -8,0 +10 @@', '+neu', 'diff --git a/B.md b/B.md', '--- a/B.md', '+++ b/B.md', '@@ -1 +1 @@']);
  Assert.AreEqual(2, Integer(Length(mChanges)));
  Assert.AreEqual(2, Integer(Length(mChanges[0].Spans)));
  Assert.AreEqual('B.md', mChanges[1].Path);
  mChanges := TChangedFiles.ParseSvnDiff(['+++ A.md', '@@ -1,2 +1,3 @@', ' a', '+++ x', ' b']);
  Assert.AreEqual(1, Integer(Length(mChanges)));
  Assert.IsTrue(mChanges[0].Contains(1));
end;

procedure TChangedFilesTests.WideningNamesProjectFiles;
var
  mWidening: TArray<string>;
begin
  mWidening := TChangedFiles.Widening([P('Src/A.pas'), P('Kasse.dproj'), P('Pakete/K.dpk'), P('Kasse.dpr'),
    P('atlas.json'), P('docs/X.md'), P('Src/A.dfm')]);
  Assert.AreEqual(4, Integer(Length(mWidening)));
  Assert.AreEqual(P('Kasse.dproj'), mWidening[0]);
  Assert.AreEqual(P('Pakete/K.dpk'), mWidening[1]);
  Assert.AreEqual(P('Kasse.dpr'), mWidening[2]);
  Assert.AreEqual(P('atlas.json'), mWidening[3]);
  Assert.AreEqual(0, Integer(Length(TChangedFiles.Widening([P('Src/A.pas')]))));
end;

procedure TChangedFilesTests.AffectedSelectionIgnoresWidening;
var
  mSelected: TArray<string>;
begin
  // Die geänderte .dpk selbst gehört dazu, die übrigen Units nicht.
  mSelected := TChangedFiles.SelectAffected([P('Projekt.dproj'), P('K.dpk'), P('A.dfm')],
    [P('A.pas'), P('B.pas'), P('K.dpk')], nil);
  Assert.AreEqual(2, Integer(Length(mSelected)));
  Assert.AreEqual(P('A.pas'), mSelected[0]);
  Assert.AreEqual(P('K.dpk'), mSelected[1]);
end;

procedure TChangedFilesTests.LinesBetweenTexts;
var
  mLines: TChangedLines;
begin
  // Zeile 3 ersetzt, nach Zeile 4 eine neue, Zeile 6 entfernt.
  mLines := TChangedFiles.LinesBetween('Src/A.pas', 'z1'#10'z2'#10'z3'#10'z4'#10'z5'#10'z6'#10'z7'#10,
    'z1'#10'z2'#10'neu3'#10'z4'#10'neu'#10'z5'#10'z7'#10);
  Assert.AreEqual('Src/A.pas', mLines.Path);
  Assert.AreEqual(2, Integer(Length(mLines.Spans)));
  Assert.AreEqual(2, mLines.Spans[0].First);
  Assert.AreEqual(2, mLines.Spans[0].Last);
  Assert.AreEqual(4, mLines.Spans[1].First);
  Assert.AreEqual(4, mLines.Spans[1].Last);
  Assert.AreEqual(1, Integer(Length(mLines.Gaps)));
  Assert.AreEqual(6, mLines.Gaps[0]);
end;

procedure TChangedFilesTests.LinesBetweenIgnoresLineEndings;
var
  mLines: TChangedLines;
begin
  // git show liefert Zeilen ohne #13 und ohne Umbruch am Ende, der Editor beides.
  mLines := TChangedFiles.LinesBetween('A.pas', 'z1'#10'z2', 'z1'#13#10'z2'#13#10);
  Assert.AreEqual(0, Integer(Length(mLines.Spans)));
  Assert.AreEqual(0, Integer(Length(mLines.Gaps)));
end;

procedure TChangedFilesTests.LinesBetweenKeepsDistantChangesApart;
const
  cCount = 5000;
var
  mOld, mNew: TArray<string>;
  mIndex: Integer;
  mLines: TChangedLines;
begin
  SetLength(mOld, cCount);
  for mIndex := 0 to High(mOld) do
  begin
    mOld[mIndex] := '  Zeile' + IntToStr(mIndex) + ';';
  end;
  mNew := Copy(mOld);
  mNew[9] := '  neu;';
  mNew[4900] := '  auch neu;';
  mLines := TChangedFiles.LinesBetween('A.pas', string.Join(#10, mOld), string.Join(#10, mNew));
  Assert.AreEqual(2, Integer(Length(mLines.Spans)));
  Assert.IsTrue(mLines.Contains(9));
  Assert.IsFalse(mLines.Contains(10));
  Assert.IsFalse(mLines.Contains(4899));
  Assert.IsTrue(mLines.Contains(4900));
end;

initialization
  TDUnitX.RegisterTestFixture(TChangedFilesTests);

end.
