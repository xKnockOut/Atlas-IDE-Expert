/// <summary>Wählt die zu prüfenden Dateien für --changed und --diff aus der Textausgabe von Git bzw. SVN (#157,
/// #276).</summary>
/// <remarks>
/// Auswahl der zu prüfenden Dateien für --changed und --diff (#157). Die Unit
/// wertet nur Text aus; Git bzw. SVN (#276) startet die Shell.
///   ParseNameStatus  Ausgabe von "git diff --name-status": umbenannte Dateien
///                    unter neuem Namen, gelöschte werden ignoriert.
///   ParseChanges     dieselbe Ausgabe je Datei mit Art und altem Namen, gelöschte
///                    eingeschlossen (#2587); ParseSvnChanges ebenso.
///   ParseHunks       Ausgabe von "git diff -U0": geänderte Zeilen je Datei,
///                    dazu die Stellen, an denen nur Zeilen entfernt wurden
///                    (Gaps, für betroffene Tests #1353; ParseSvnDiff ebenso).
///   Select           geänderte Units, Units zu geänderten DFMs/FMXs und zu
///                    geänderten Include-Dateien; Projekt- und Konfigurations-
///                    dateien (Widening) wählen alles, außer mit SelectAffected (#2585).
///   LinesBetween     geänderte Zeilen zwischen zwei Texten, für Puffer, die git
///                    bzw. svn nicht kennt (#2585).
///   ParseSvnStatus, ParseSvnSummarize, ParseSvnDiff  dasselbe für SVN: "svn status",
///                    "svn diff --summarize" und "svn diff" mit Kontextzeilen.
/// Pfade aus Git sind relativ zur Wurzel des Repositorys und mit "/" getrennt.
/// Pfade mit Sonderzeichen gibt Git in Anführungszeichen mit Oktalfolgen für
/// die UTF-8-Bytes aus (core.quotepath); UnquotePath macht daraus wieder Text.
/// Dateikopf und Abschnitte eines Unterschieds liest TDiffReader (Atlas.Common.History.DiffReader).</remarks>
unit Atlas.Common.History.ChangedFiles;

interface

uses
  System.SysUtils;

type
  /// <summary>Geänderte Zeilen einer Datei, 0-basiert und einschließlich.</summary>
  TLineSpan = record
    First: Integer;
    Last: Integer;
  end;

  TChangedLines = record
    /// <summary>Pfad relativ zur Wurzel des Repositorys, mit "/" getrennt.</summary>
    Path: string;
    Spans: TArray<TLineSpan>;
    /// <summary>Stellen, an denen nur Zeilen entfernt wurden (#1353): 0-basierte Zeile der neuen Fassung, vor der
    /// sie standen (am Dateiende die Zeilenzahl). Ersetzte Zeilen stehen in Spans, nicht hier.</summary>
    Gaps: TArray<Integer>;
    /// <summary>Liegt die 0-basierte Zeile ALine in einem der Spans? Gaps zählen nicht.</summary>
    function Contains(ALine: Integer): Boolean;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Was mit einer Datei geschehen ist.</summary>
  TChangedFileKind = (Changed, Added, Removed, Moved);
{$SCOPEDENUMS OFF}

  /// <summary>Eine geänderte Datei mit der Art der Änderung (#2587).</summary>
  TChangedFile = record
    /// <summary>Heutiger Pfad; bei Removed der letzte.</summary>
    Path: string;
    /// <summary>Bisheriger Pfad bei Moved (umbenannt oder verschoben), sonst ''.</summary>
    OldPath: string;
    /// <summary>Geändert, neu, gelöscht, umbenannt oder verschoben.</summary>
    Kind: TChangedFileKind;
    /// <summary>Moved: Der Inhalt ist nach Auskunft der Versionsverwaltung derselbe.</summary>
    Same: Boolean;
    /// <summary>Datei APath mit der Art AKind (nicht Moved).</summary>
    class function Create(const APath: string; AKind: TChangedFileKind): TChangedFile; static;
    /// <summary>Von AOldPath nach APath umbenannte oder verschobene Datei; ASame: Inhalt unverändert.</summary>
    class function Moved(const AOldPath, APath: string; ASame: Boolean): TChangedFile; static;
  end;

  /// <summary>Liefert die in AFileName eingebundenen Include-Namen, wie sie in $I stehen.</summary>
  TIncludeNamesOf = reference to function(const AFileName: string): TArray<string>;

  TChangedFiles = class
  public
    /// <summary>Pfade aus "git diff --name-status": A, C, M, R (neuer Name), T; D wird ignoriert.</summary>
    class function ParseNameStatus(const ALines: TArray<string>): TArray<string>; static;
    /// <summary>Dateien aus "git diff --name-status" mit ihrer Art: A und C neu, M und T geändert, D gelöscht, R
    /// umbenannt (R100: derselbe Inhalt).</summary>
    class function ParseChanges(const ALines: TArray<string>): TArray<TChangedFile>; static;
    /// <summary>Geänderte Zeilen je Datei aus "git diff -U0".</summary>
    class function ParseHunks(const ALines: TArray<string>): TArray<TChangedLines>; static;
    /// <summary>Pfade aus "svn status": A, M, R; mit AUnversioned auch "?" (neue Dateien).</summary>
    class function ParseSvnStatus(const ALines: TArray<string>; AUnversioned: Boolean): TArray<string>; static;
    /// <summary>Pfade aus "svn diff --summarize": A, M, R; D und reine Eigenschaftsänderungen nicht.</summary>
    class function ParseSvnSummarize(const ALines: TArray<string>): TArray<string>; static;
    /// <summary>Dateien aus "svn diff --summarize" mit ihrer Art: A neu, M und R geändert, D gelöscht.</summary>
    class function ParseSvnChanges(const ALines: TArray<string>): TArray<TChangedFile>; static;
    /// <summary>Geänderte Zeilen aus "svn diff"; nur hinzugefügte Zeilen zählen, Kontextzeilen nicht.</summary>
    class function ParseSvnDiff(const ALines: TArray<string>): TArray<TChangedLines>; static;
    /// <summary>Include-Namen aus {$I name} und {$INCLUDE name}; {$I+} und {$I-} sind Schalter.</summary>
    class function IncludeNames(const AText: string): TArray<string>; static;
    /// <summary>Teilmenge von ACandidates (vollständige Pfade), die nach den geänderten Dateien
    /// AChanged (vollständige Pfade) zu prüfen ist.</summary>
    class function Select(const AChanged, ACandidates: TArray<string>;
      const AIncludeNamesOf: TIncludeNamesOf): TArray<string>; static;
    /// <summary>Wie Select nur mit den betroffenen Dateien: Eine geänderte Projekt- oder Konfigurationsdatei wählt nicht
    /// alle (#2585).</summary>
    class function SelectAffected(const AChanged, ACandidates: TArray<string>;
      const AIncludeNamesOf: TIncludeNamesOf): TArray<string>; static;
    /// <summary>Dateien aus AChanged, wegen derer Select alle Kandidaten wählt: .dproj, .dpk, .dpr und atlas.json.
    /// </summary>
    class function Widening(const AChanged: TArray<string>): TArray<string>; static;
    /// <summary>Geänderte Zeilen zu AFullPath; False, wenn die Datei keine Hunks hat.</summary>
    class function LinesOf(const AChanges: TArray<TChangedLines>; const ARepoRoot, AFullPath: string;
      out ALines: TChangedLines): Boolean; static;
    /// <summary>Geänderte Zeilen der neuen Fassung ANew gegenüber AOld (#2585); Zeilenenden und ein Umbruch am
    /// Dateiende zählen nicht. APath wie in TChangedLines.Path.</summary>
    class function LinesBetween(const APath, AOld, ANew: string): TChangedLines; static;
    /// <summary>Alle Zeilen von APath als geändert, für neue Dateien.</summary>
    class function WholeFile(const APath: string): TChangedLines; static;
    /// <summary>Pfad aus Git ohne Anführungszeichen; "\303\244" wird zu "ä".</summary>
    class function UnquotePath(const APath: string): string; static;
    /// <summary>Vollständiger Pfad zu einem Git-Pfad unterhalb von ARepoRoot.</summary>
    class function FullPath(const ARepoRoot, AGitPath: string): string; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Text.Diff,
  Atlas.Text.Diff.Linear,
  Atlas.Text.Lines,
  Atlas.Text.Uris,
  Atlas.Common.History.DiffReader;

{ TChangedLines }

function TChangedLines.Contains(ALine: Integer): Boolean;
var
  mSpan: TLineSpan;
begin
  for mSpan in Spans do
  begin
    if (ALine >= mSpan.First) and (ALine <= mSpan.Last) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

{ TChangedFile }

class function TChangedFile.Create(const APath: string; AKind: TChangedFileKind): TChangedFile;
begin
  Result := Default(TChangedFile);
  Result.Path := APath;
  Result.Kind := AKind;
end;

class function TChangedFile.Moved(const AOldPath, APath: string; ASame: Boolean): TChangedFile;
begin
  Result := Create(APath, TChangedFileKind.Moved);
  Result.OldPath := AOldPath;
  Result.Same := ASame;
end;

{ TChangedFiles }

class function TChangedFiles.ParseChanges(const ALines: TArray<string>): TArray<TChangedFile>;
var
  mLine, mStatus: string;
  mParts: TArray<string>;
begin
  Result := nil;
  for mLine in ALines do
  begin
    // "M<Tab>Pfad", "R087<Tab>Alt<Tab>Neu"
    mParts := mLine.Split([#9]);
    if (Length(mParts) < 2) or (mParts[0] = '') or (mParts[High(mParts)] = '') then
    begin
      Continue;
    end;
    mStatus := UpperCase(mParts[0]);
    if (mStatus[1] = 'R') and (Length(mParts) = 3) then
    begin
      Result := Result + [TChangedFile.Moved(UnquotePath(mParts[1]), UnquotePath(mParts[2]), mStatus = 'R100')];
    end
    else if (mStatus = 'A') or ((mStatus[1] = 'C') and (Length(mParts) = 3)) then
    begin
      Result := Result + [TChangedFile.Create(UnquotePath(mParts[High(mParts)]), TChangedFileKind.Added)];
    end
    else if (mStatus = 'M') or (mStatus = 'T') then
    begin
      Result := Result + [TChangedFile.Create(UnquotePath(mParts[1]), TChangedFileKind.Changed)];
    end
    else if mStatus = 'D' then
    begin
      Result := Result + [TChangedFile.Create(UnquotePath(mParts[1]), TChangedFileKind.Removed)];
    end;
  end;
end;

class function TChangedFiles.ParseNameStatus(const ALines: TArray<string>): TArray<string>;
var
  mFile: TChangedFile;
begin
  Result := nil;
  for mFile in ParseChanges(ALines) do
  begin
    if mFile.Kind <> TChangedFileKind.Removed then
    begin
      Result := Result + [mFile.Path];
    end;
  end;
end;

class function TChangedFiles.UnquotePath(const APath: string): string;
begin
  Result := TDiffReader.UnquotePath(APath);
end;

class function TChangedFiles.FullPath(const ARepoRoot, AGitPath: string): string;
begin
  Result := IncludeTrailingPathDelimiter(ARepoRoot) + StringReplace(AGitPath, '/', PathDelim, [rfReplaceAll]);
  if PathDelim = '/' then
  begin
    Result := StringReplace(Result, '\', '/', [rfReplaceAll]);
  end;
end;

/// <summary>Neue Zeilen AStart .. AStart+ACount-1 (1-basiert) als Bereich; ACount = 0 nennt die Zeile AStart, hinter
/// der Zeilen nur entfernt wurden (0 am Dateianfang).</summary>
procedure AddHunk(var AItem: TChangedLines; AStart, ACount: Integer);
var
  mSpan: TLineSpan;
begin
  if (ACount = 0) and (AStart >= 0) then
  begin
    AItem.Gaps := AItem.Gaps + [AStart];
  end
  else if (ACount > 0) and (AStart > 0) then
  begin
    mSpan.First := AStart - 1;
    mSpan.Last := AStart + ACount - 2;
    AItem.Spans := AItem.Spans + [mSpan];
  end;
end;

/// <summary>Beginnt in AItems die Datei APath ohne geänderte Zeilen.</summary>
procedure AddFile(var AItems: TArray<TChangedLines>; const APath: string);
var
  mItem: TChangedLines;
begin
  mItem := Default(TChangedLines);
  mItem.Path := APath;
  AItems := AItems + [mItem];
end;

class function TChangedFiles.ParseHunks(const ALines: TArray<string>): TArray<TChangedLines>;
var
  mReader: TDiffReader;
  mLine: string;
begin
  Result := nil;
  mReader := Default(TDiffReader);
  for mLine in ALines do
  begin
    // Eine gelöschte Datei hat keinen neuen Pfad: Ihre Abschnitte zählen nicht.
    case mReader.Read(mLine) of
      TDiffLineKind.NewName:
        if mReader.NewPath <> '' then
        begin
          AddFile(Result, mReader.NewPath);
        end;
      TDiffLineKind.Hunk:
        if mReader.NewPath <> '' then
        begin
          AddHunk(Result[High(Result)], mReader.Hunk.NewStart, mReader.Hunk.NewCount);
        end;
    end;
  end;
end;

/// <summary>Pfad ab Spalte 9 bei Status in Spalte 1 aus AStates; '' sonst.</summary>
function SvnPath(const ALine: string; const AStates: string): string;
begin
  Result := '';
  if (Length(ALine) < 9) or (Pos(ALine[1], AStates) = 0) then
  begin
    Exit;
  end;
  Result := Trim(Copy(ALine, 9, MaxInt));
end;

class function TChangedFiles.ParseSvnStatus(const ALines: TArray<string>; AUnversioned: Boolean): TArray<string>;
var
  mLine, mStates, mPath: string;
begin
  Result := nil;
  mStates := 'AMR';
  if AUnversioned then
  begin
    mStates := mStates + '?';
  end;
  for mLine in ALines do
  begin
    mPath := SvnPath(mLine, mStates);
    if mPath <> '' then
    begin
      Result := Result + [mPath];
    end;
  end;
end;

class function TChangedFiles.ParseSvnSummarize(const ALines: TArray<string>): TArray<string>;
begin
  Result := ParseSvnStatus(ALines, False);
end;

class function TChangedFiles.ParseSvnChanges(const ALines: TArray<string>): TArray<TChangedFile>;
const
  cStates: array[TChangedFileKind] of string = ('MR', 'A', 'D', '');
var
  mLine, mPath: string;
  mKind: TChangedFileKind;
begin
  Result := nil;
  for mLine in ALines do
  begin
    for mKind := Low(TChangedFileKind) to High(TChangedFileKind) do
    begin
      mPath := SvnPath(mLine, cStates[mKind]);
      if mPath <> '' then
      begin
        Result := Result + [TChangedFile.Create(mPath, mKind)];
      end;
    end;
  end;
end;

/// <summary>Nimmt die neue Zeile ALine (0-basiert) auf; benachbarte bilden einen Bereich.</summary>
procedure AddLine(var AItem: TChangedLines; ALine: Integer);
var
  mSpan: TLineSpan;
  mLast: Integer;
begin
  mLast := High(AItem.Spans);
  if (mLast >= 0) and (AItem.Spans[mLast].Last = ALine - 1) then
  begin
    AItem.Spans[mLast].Last := ALine;
  end
  else
  begin
    mSpan.First := ALine;
    mSpan.Last := ALine;
    AItem.Spans := AItem.Spans + [mSpan];
  end;
end;

/// <summary>Schließt entfernte Zeilen ohne "+" dahinter ab: Stelle ARemovedAt als Lücke der letzten Datei, wie "+c,0"
/// bei Git (#1353); -1 = keine offen.</summary>
procedure FlushRemoved(var AItems: TArray<TChangedLines>; var ARemovedAt: Integer);
begin
  if (ARemovedAt >= 0) and (AItems <> nil) then
  begin
    AItems[High(AItems)].Gaps := AItems[High(AItems)].Gaps + [ARemovedAt];
  end;
  ARemovedAt := -1;
end;

/// <summary>Übernimmt die Zeile AKind eines Abschnitts von "svn diff", die AReader zuletzt gelesen hat.</summary>
procedure TakeSvnLine(const AReader: TDiffReader; AKind: TDiffLineKind; var AItems: TArray<TChangedLines>;
  var ARemovedAt: Integer);
begin
  case AKind of
    TDiffLineKind.Added:
      begin
        ARemovedAt := -1;
        AddLine(AItems[High(AItems)], AReader.NewLine);
      end;
    TDiffLineKind.Removed:
      if ARemovedAt < 0 then
      begin
        ARemovedAt := AReader.NewLine;
      end;
  end;
end;

class function TChangedFiles.ParseSvnDiff(const ALines: TArray<string>): TArray<TChangedLines>;
var
  mReader: TDiffReader;
  mKind: TDiffLineKind;
  mLine: string;
  mRemovedAt: Integer;
begin
  Result := nil;
  mReader := Default(TDiffReader);
  mRemovedAt := -1;
  for mLine in ALines do
  begin
    mKind := mReader.Read(mLine);
    if mKind in [TDiffLineKind.NewName, TDiffLineKind.Hunk, TDiffLineKind.Context] then
    begin
      FlushRemoved(Result, mRemovedAt);
    end;
    if mKind = TDiffLineKind.NewName then
    begin
      // Ohne Vorsatz: "+++ Src/Kunde.pas<Tab>(working copy)"
      AddFile(Result, mReader.NewName);
    end
    else if Result <> nil then
    begin
      TakeSvnLine(mReader, mKind, Result, mRemovedAt);
    end;
  end;
  FlushRemoved(Result, mRemovedAt);
end;

/// <summary>Position hinter "{$" bzw. "(*$" an AIndex; 0, wenn dort keine Direktive beginnt.</summary>
function DirectiveBody(const AUpper: string; AIndex: Integer): Integer;
begin
  Result := 0;
  if (AUpper[AIndex] = '{') and (Copy(AUpper, AIndex + 1, 1) = '$') then
  begin
    Result := AIndex + 2;
  end
  else if Copy(AUpper, AIndex, 3) = '(*$' then
  begin
    Result := AIndex + 3;
  end;
end;

/// <summary>Steht an AIndex ein Leerzeichen oder Tabulator?</summary>
function IsBlank(const AText: string; AIndex: Integer): Boolean;
begin
  Result := (AIndex <= Length(AText)) and CharInSet(AText[AIndex], [' ', #9]);
end;

/// <summary>Anfang des Arguments von $I bzw. $INCLUDE ab ABody; 0 bei anderen Direktiven und bei den Schaltern
/// $I+ und $I-.</summary>
function IncludeArgument(const AUpper: string; ABody: Integer): Integer;
var
  mAt: Integer;
begin
  Result := 0;
  mAt := ABody;
  if Copy(AUpper, mAt, 7) = 'INCLUDE' then
  begin
    Inc(mAt, 7);
  end
  else if (Copy(AUpper, mAt, 1) = 'I') and IsBlank(AUpper, mAt + 1) then
  begin
    Inc(mAt);
  end
  else
  begin
    Exit;
  end;
  if not IsBlank(AUpper, mAt) then
  begin
    Exit;
  end;
  while IsBlank(AUpper, mAt) do
  begin
    Inc(mAt);
  end;
  if (mAt <= Length(AUpper)) and not CharInSet(AUpper[mAt], ['+', '-']) then
  begin
    Result := mAt;
  end;
end;

/// <summary>Ende (ausschließlich) des Include-Namens ab AStart; bei einem Namen in Hochkommas steht AStart danach
/// hinter dem öffnenden.</summary>
function IncludeNameEnd(const AText: string; var AStart: Integer): Integer;
begin
  if AText[AStart] = '''' then
  begin
    Inc(AStart);
    Exit(PosEx('''', AText, AStart));
  end;
  Result := AStart;
  while (Result <= Length(AText)) and not CharInSet(AText[Result], [' ', #9, '}', '*', #10, #13]) do
  begin
    Inc(Result);
  end;
end;

class function TChangedFiles.IncludeNames(const AText: string): TArray<string>;
var
  mUpper: string;
  mIndex, mStart, mStop: Integer;
begin
  Result := nil;
  mUpper := UpperCase(AText);
  mIndex := 1;
  while mIndex <= Length(mUpper) do
  begin
    mStart := DirectiveBody(mUpper, mIndex);
    if mStart = 0 then
    begin
      Inc(mIndex);
      Continue;
    end;
    mIndex := mStart;
    mStart := IncludeArgument(mUpper, mStart);
    if mStart = 0 then
    begin
      Continue;
    end;
    mStop := IncludeNameEnd(AText, mStart);
    if mStop > mStart then
    begin
      Result := Result + [Copy(AText, mStart, mStop - mStart)];
      mIndex := mStop;
    end;
  end;
end;

function Normalize(const APath: string): string;
begin
  Result := LowerCase(StringReplace(APath, '\', '/', [rfReplaceAll]));
end;

function WithoutExt(const APath: string): string;
begin
  Result := Normalize(ChangeFileExt(APath, ''));
end;

function IncludeMatches(const AIncludeName, AIncludeFile: string): Boolean;
var
  mName: string;
begin
  // Abgleich über den Dateinamen; Suchpfade sind hier nicht bekannt.
  mName := TTextUris.FileNameOf(AIncludeName);
  if Pos('.', mName) = 0 then
  begin
    mName := mName + '.inc';
  end;
  Result := SameText(mName, TTextUris.FileNameOf(AIncludeFile));
end;

/// <summary>Wählt eine Änderung an AChanged alle Dateien? Projekt- und Konfigurationsdateien.</summary>
function ChangesAll(const AChanged: string): Boolean;
begin
  Result := MatchText(ExtractFileExt(AChanged), ['.dproj', '.dpk', '.dpr']) or
    SameText(ExtractFileName(AChanged), 'atlas.json');
end;

/// <summary>Betrifft die Änderung an AChanged ACandidate direkt: dieselbe Datei oder ihr Formular?</summary>
function DirectlyAffected(const ACandidate, AChanged: string): Boolean;
begin
  Result := (Normalize(ACandidate) = Normalize(AChanged)) or
    (MatchText(ExtractFileExt(AChanged), ['.dfm', '.fmx']) and (WithoutExt(ACandidate) = WithoutExt(AChanged)));
end;

/// <summary>Bindet ACandidate eine der geänderten Include-Dateien AIncludes ein?</summary>
function IncludesAny(const ACandidate: string; const AIncludes: TArray<string>;
  const AIncludeNamesOf: TIncludeNamesOf): Boolean;
var
  mName, mInclude: string;
begin
  for mName in AIncludeNamesOf(ACandidate) do
  begin
    for mInclude in AIncludes do
    begin
      if IncludeMatches(mName, mInclude) then
      begin
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

/// <summary>Markiert in AWanted die Kandidaten, die die Änderung an AChanged direkt betrifft.</summary>
procedure MarkAffected(const ACandidates: TArray<string>; const AChanged: string; var AWanted: TArray<Boolean>);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ACandidates) do
  begin
    if DirectlyAffected(ACandidates[mIndex], AChanged) then
    begin
      AWanted[mIndex] := True;
    end;
  end;
end;

class function TChangedFiles.Widening(const AChanged: TArray<string>): TArray<string>;
var
  mChanged: string;
begin
  Result := nil;
  for mChanged in AChanged do
  begin
    if ChangesAll(mChanged) then
    begin
      Result := Result + [mChanged];
    end;
  end;
end;

class function TChangedFiles.Select(const AChanged, ACandidates: TArray<string>;
  const AIncludeNamesOf: TIncludeNamesOf): TArray<string>;
begin
  if Length(Widening(AChanged)) > 0 then
  begin
    Exit(Copy(ACandidates));
  end;
  Result := SelectAffected(AChanged, ACandidates, AIncludeNamesOf);
end;

class function TChangedFiles.SelectAffected(const AChanged, ACandidates: TArray<string>;
  const AIncludeNamesOf: TIncludeNamesOf): TArray<string>;
var
  mChanged: string;
  mIncludes: TArray<string>;
  mWanted: TArray<Boolean>;
  mIndex: Integer;
begin
  SetLength(mWanted, Length(ACandidates));
  mIncludes := nil;
  for mChanged in AChanged do
  begin
    if SameText(ExtractFileExt(mChanged), '.inc') then
    begin
      mIncludes := mIncludes + [mChanged];
    end;
    MarkAffected(ACandidates, mChanged, mWanted);
  end;
  Result := nil;
  for mIndex := 0 to High(ACandidates) do
  begin
    if not mWanted[mIndex] and (mIncludes <> nil) and Assigned(AIncludeNamesOf) then
    begin
      mWanted[mIndex] := IncludesAny(ACandidates[mIndex], mIncludes, AIncludeNamesOf);
    end;
    if mWanted[mIndex] then
    begin
      Result := Result + [ACandidates[mIndex]];
    end;
  end;
end;

class function TChangedFiles.LinesOf(const AChanges: TArray<TChangedLines>; const ARepoRoot, AFullPath: string;
  out ALines: TChangedLines): Boolean;
var
  mItem: TChangedLines;
begin
  for mItem in AChanges do
  begin
    if Normalize(FullPath(ARepoRoot, mItem.Path)) = Normalize(AFullPath) then
    begin
      ALines := mItem;
      Exit(True);
    end;
  end;
  ALines := Default(TChangedLines);
  Result := False;
end;

class function TChangedFiles.LinesBetween(const APath, AOld, ANew: string): TChangedLines;
var
  mHunk: TTextLineHunk;
begin
  Result := Default(TChangedLines);
  Result.Path := APath;
  // Nicht TTextDiff.Hunks: In einer großen Datei gälte alles zwischen erster und letzter Änderung als geändert.
  for mHunk in TTextLinearDiff.Hunks(TTextLines.SplitLikeStrings(AOld), TTextLines.SplitLikeStrings(ANew)) do
  begin
    // Wie im Kopf "@@ +c,d @@": ohne neue Zeilen die Zeile davor, sonst die erste neue.
    AddHunk(Result, mHunk.NewStart + Ord(mHunk.NewCount > 0), mHunk.NewCount);
  end;
end;

class function TChangedFiles.WholeFile(const APath: string): TChangedLines;
var
  mWhole: TLineSpan;
begin
  Result := Default(TChangedLines);
  Result.Path := APath;
  mWhole.First := 0;
  mWhole.Last := MaxInt;
  Result.Spans := [mWhole];
end;

end.
