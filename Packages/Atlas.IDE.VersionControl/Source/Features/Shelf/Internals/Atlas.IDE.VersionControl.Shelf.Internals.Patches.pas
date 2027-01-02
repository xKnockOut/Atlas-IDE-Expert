/// <summary>Beiseitegelegter Block als Patchdatei: schreiben und lesen.</summary>
/// <remarks>
/// Datei eines beiseitegelegten Blocks (#898), ohne VCL, OTA und Plattenzugriff. Oben stehen die Angaben von Atlas
/// als „Schlüssel: Wert“ (Projektgruppe, Datei, Zeile ab 1, Vergleichsbasis, Revision, Methode, Name, Zeitpunkt
/// und „Truncated: 1“, wenn die Umgebung an einem Nachbarblock endet), nach einer Leerzeile der Block als vereinigter
/// Diff mit Umgebung (TAtlasHunkShelf.Patch). Gedacht ist die Datei für Atlas und zum Lesen: git apply und
/// svn patch überlesen zwar den Kopf, nehmen den Block aber nur an, wenn Zeilenenden (LF) und Kodierung (UTF-8)
/// der Zieldatei passen und die Umgebung nicht bis an ihr Ende reicht, denn die leere Zeile hinter dem
/// letzten Umbruch kennen sie nicht.</remarks>
unit Atlas.IDE.VersionControl.Shelf.Internals.Patches;

interface

uses
  Atlas.IDE.VersionControl.Shelf.Contract;

type
  /// <summary>Beiseitegelegter Block als Text einer Patchdatei.</summary>
  TAtlasShelfPatches = class
  public
    /// <summary>Text der Datei zu AEntry in der Projektgruppe AGroup.</summary>
    class function ToText(const AEntry: TAtlasShelfEntry; const AGroup: string): string; static;
    /// <summary>Liest AText; False, wenn er nicht von Atlas stammt, zu einer anderen Projektgruppe als AGroup gehört
    /// oder keinen Block enthält. Id bleibt leer.</summary>
    class function TryParse(const AText, AGroup: string; out AEntry: TAtlasShelfEntry): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Lines,
  Atlas.Text.Timestamps,
  Atlas.IDE.VersionControl.Framework.Hunks.Shelf;

const
  /// <summary>Erste Zeile jeder Datei: Kennzeichen und Format.</summary>
  cFormat = 'Atlas-Shelf: 1';
  cGroup = 'Group';
  cFile = 'File';
  cLine = 'Line';
  cBase = 'Base';
  cRevision = 'Revision';
  cMethod = 'Method';
  cName = 'Name';
  cTaken = 'Taken';
  /// <summary>Steht nur da, wenn die Umgebung gekürzt ist; Wert cYes.</summary>
  cTruncated = 'Truncated';
  cYes = '1';
  cSeparator = ': ';
  /// <summary>Beginn des Blocks im Diff.</summary>
  cHunkStart = '@@ ';
  cEqualMark = ' ';
  cOldMark = '-';
  cNewMark = '+';

/// <summary>Zeile „AKey: AValue“; ein Wert steht immer in einer Zeile.</summary>
function Field(const AKey, AValue: string): string;
begin
  Result := AKey + cSeparator + Trim(TTextLines.NormalizeLineBreaks(AValue, ' '));
end;

/// <summary>Wert zu AKey aus den Kopfzeilen vor AEnd; '' ohne.</summary>
function ValueOf(const ALines: TArray<string>; AEnd: Integer; const AKey: string): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := AEnd - 1 downto 0 do
  begin
    if ALines[mIndex].StartsWith(AKey + cSeparator) then
    begin
      Result := Trim(Copy(ALines[mIndex], Length(AKey + cSeparator) + 1, MaxInt));
    end;
  end;
end;

/// <summary>Hängt ALine an AList.</summary>
procedure Append(var AList: TArray<string>; const ALine: string);
begin
  SetLength(AList, Length(AList) + 1);
  AList[High(AList)] := ALine;
end;

/// <summary>Index der Zeile, mit der der Block beginnt; -1 ohne.</summary>
function HunkStart(const ALines: TArray<string>): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := High(ALines) downto 0 do
  begin
    if ALines[mIndex].StartsWith(cHunkStart) then
    begin
      Result := mIndex;
    end;
  end;
end;

/// <summary>Liest die Zeilen des Blocks ab AStart in AHunk.</summary>
procedure ReadHunk(const ALines: TArray<string>; AStart: Integer; var AHunk: TAtlasShelvedHunk);
var
  mIndex: Integer;
  mMark, mText: string;
begin
  for mIndex := AStart to High(ALines) do
  begin
    mMark := Copy(ALines[mIndex], 1, 1);
    mText := Copy(ALines[mIndex], 2, MaxInt);
    if mMark = cOldMark then
    begin
      Append(AHunk.OldLines, mText);
    end
    else if mMark = cNewMark then
    begin
      Append(AHunk.NewLines, mText);
    end
    else if (mMark <> cEqualMark) and (mMark <> '') then
    begin
      // „\ No newline at end of file“ und Ähnliches gehört nicht zum Text.
      Continue;
    end
    else if (AHunk.OldLines = nil) and (AHunk.NewLines = nil) then
    begin
      Append(AHunk.Before, mText);
    end
    else
    begin
      Append(AHunk.After, mText);
    end;
  end;
end;

{ TAtlasShelfPatches }

class function TAtlasShelfPatches.ToText(const AEntry: TAtlasShelfEntry; const AGroup: string): string;
var
  mLines: TArray<string>;
begin
  mLines := TArray<string>.Create(cFormat, Field(cGroup, AGroup), Field(cFile, AEntry.FileName),
    Field(cLine, IntToStr(AEntry.Hunk.Line + 1)), Field(cBase, AEntry.Base), Field(cRevision, AEntry.Revision),
    Field(cMethod, AEntry.Method), Field(cName, AEntry.Name),
    Field(cTaken, FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"', AEntry.TakenAt)));
  if AEntry.Hunk.Truncated then
  begin
    mLines := mLines + TArray<string>.Create(Field(cTruncated, cYes));
  end;
  mLines := mLines + TArray<string>.Create('');
  Result := string.Join(#10, mLines + TAtlasHunkShelf.Patch(AEntry.Hunk, ExtractFileName(AEntry.FileName))) + #10;
end;

class function TAtlasShelfPatches.TryParse(const AText, AGroup: string; out AEntry: TAtlasShelfEntry): Boolean;
var
  mLines: TArray<string>;
  mStart: Integer;
begin
  AEntry := Default(TAtlasShelfEntry);
  mLines := TTextLines.SplitLines(AText);
  // Nach dem letzten Zeilenende steht nichts mehr.
  if (mLines <> nil) and (mLines[High(mLines)] = '') then
  begin
    SetLength(mLines, High(mLines));
  end;
  mStart := HunkStart(mLines);
  Result := (mStart > 0) and (mLines[0] = cFormat) and SameText(ValueOf(mLines, mStart, cGroup), Trim(AGroup));
  if not Result then
  begin
    Exit;
  end;
  AEntry.FileName := ValueOf(mLines, mStart, cFile);
  AEntry.Base := ValueOf(mLines, mStart, cBase);
  AEntry.Revision := ValueOf(mLines, mStart, cRevision);
  AEntry.Method := ValueOf(mLines, mStart, cMethod);
  AEntry.Name := ValueOf(mLines, mStart, cName);
  AEntry.TakenAt := TTextTimestamp.IsoOrZero(ValueOf(mLines, mStart, cTaken), True);
  AEntry.Hunk.Line := StrToIntDef(ValueOf(mLines, mStart, cLine), 1) - 1;
  AEntry.Hunk.Truncated := ValueOf(mLines, mStart, cTruncated) = cYes;
  ReadHunk(mLines, mStart + 1, AEntry.Hunk);
  Result := (AEntry.FileName <> '') and ((AEntry.Hunk.OldLines <> nil) or (AEntry.Hunk.NewLines <> nil));
end;

end.
