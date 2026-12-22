/// <summary>Block stagen: Patch eines Blocks der Änderungsmarken gegenüber dem Staging-Bereich, und welche Blöcke schon
/// dort stehen, ohne VCL, OTA und Prozess.</summary>
/// <remarks>
/// Block stagen (#898, nur Git):
/// - Patch vergleicht den Puffer mit dem Inhalt des Staging-Bereichs, nimmt nur, was den Block berührt, und schreibt es
///   als vereinigten Diff für "git apply --cached". Andere Blöcke der Datei bleiben draußen, auch wenn sie dicht
///   daneben stehen.
/// - git vergleicht Bytes: Der Patch hat die Kodierung (samt BOM) und die Zeilenenden des Staging-Bereichs. Kennt die
///   Kodierung ein Zeichen nicht, gibt es keinen Patch statt eines „?“.
/// - StagedFlags sagt je Block, ob der Puffer an dieser Stelle schon dem Staging-Bereich gleicht.
/// Zeilen sind 0-basiert.</remarks>
unit Atlas.Plugin.Editor.LineChanges.Staging;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Editor.LineChanges;

type
{$SCOPEDENUMS ON}
  /// <summary>Was aus dem Patch eines Blocks wurde.</summary>
  TAtlasStageFit = (
    /// <summary>Der Patch steht.</summary>
    Ready,
    /// <summary>Der Block steht schon ganz im Staging-Bereich.</summary>
    UpToDate,
    /// <summary>Die Kodierung der Datei im Staging-Bereich kennt ein Zeichen nicht, oder sie ist UTF-16 (für git
    /// binär).</summary>
    Unencodable);
{$SCOPEDENUMS OFF}

  /// <summary>Rechnet zwischen Puffer und Staging-Bereich.</summary>
  TAtlasHunkStaging = class
  public
    /// <summary>Patch, der den Block AChange der Pufferzeilen ALines in den Staging-Bereich mit dem Inhalt AStaged
    /// bringt. APath: Pfad ab der Wurzel des Repositorys mit "/". ACodePage: Vorgabe des Projekts für Dateien ohne BOM,
    /// 0 ohne. APatch ist nur bei Ready gefüllt.</summary>
    class function Patch(const APath: string; const AStaged: TBytes; ACodePage: Integer;
      const ALines: TArray<string>; const AChange: TAtlasLineChange; out APatch: TBytes): TAtlasStageFit; static;
    /// <summary>Je Block aus AChanges: Gleicht der Puffer ALines an dieser Stelle den Zeilen AStaged des
    /// Staging-Bereichs?</summary>
    class function StagedFlags(const AStaged, ALines: TArray<string>;
      const AChanges: TAtlasLineChangeList): TArray<Boolean>; static;
  end;

implementation

uses
  Atlas.Text.Diff,
  Atlas.Text.Lines,
  Atlas.Plugin.Files.TextFile;

const
  /// <summary>Zeilen Umgebung wie bei git.</summary>
  cContext = 3;
  cByteOrderMark = #$FEFF;
  /// <summary>Hängt an der letzten Zeile ohne Umbruch, damit sie sich von derselben mit Umbruch unterscheidet.</summary>
  cNoLineBreak = #0;
  /// <summary>Vermerk von git zu einer solchen Zeile.</summary>
  cNoLineBreakNote = #10'\ No newline at end of file';

/// <summary>Berührt der Block AHunk zwischen Staging-Bereich und Puffer die Änderung AChange?</summary>
function Touches(const AHunk: TTextLineHunk; const AChange: TAtlasLineChange): Boolean;
begin
  if (AHunk.NewCount = 0) or (AChange.Count = 0) then
  begin
    // Eine Löschung liegt zwischen zwei Zeilen; an der Grenze des Blocks gehört sie dazu.
    Result := (AHunk.NewStart <= AChange.Line + AChange.Count) and (AHunk.NewStart + AHunk.NewCount >= AChange.Line);
  end
  else
  begin
    Result := (AHunk.NewStart < AChange.Line + AChange.Count) and (AHunk.NewStart + AHunk.NewCount > AChange.Line);
  end;
end;

/// <summary>Umbruch für neue Zeilen im Text AText des Staging-Bereichs.</summary>
function LineBreakIn(const AText: string): string;
var
  mMixed: Boolean;
begin
  Result := #10;
  if TTextLines.DominantOf(AText, mMixed) = TTextLineBreak.CRLF then
  begin
    Result := #13#10;
  end;
end;

/// <summary>Text AText des Staging-Bereichs, in dem nur AChange auf dem Stand des Puffers ALines ist.</summary>
function WithChange(const AText: string; const ALines: TArray<string>; const AChange: TAtlasLineChange): string;
var
  mBuilder: TStringBuilder;
  mStaged, mKept: TArray<string>;
  mLineBreak: string;
  mHunk: TTextLineHunk;
  mNext: Integer;

  /// <summary>Hängt eine Zeile samt Umbruch an; endet der Text davor ohne einen, kommt er dazu.</summary>
  procedure Add(const ALine: string);
  begin
    if (mBuilder.Length > 0) and (mBuilder.Chars[mBuilder.Length - 1] <> #10) and
      (mBuilder.Chars[mBuilder.Length - 1] <> #13) then
    begin
      mBuilder.Append(mLineBreak);
    end;
    mBuilder.Append(ALine);
  end;

  /// <summary>Hängt die unveränderten Zeilen bis vor ATill an.</summary>
  procedure Keep(ATill: Integer);
  begin
    while (mNext < ATill) and (mNext <= High(mKept)) do
    begin
      Add(mKept[mNext]);
      Inc(mNext);
    end;
    mNext := ATill;
  end;

  /// <summary>Hängt die Zeilen von AHunk aus dem Puffer an; die letzte Zeile des Puffers hat keinen Umbruch.</summary>
  procedure Take;
  var
    mLine: Integer;
  begin
    for mLine := mHunk.NewStart to mHunk.NewStart + mHunk.NewCount - 1 do
    begin
      if mLine < High(ALines) then
      begin
        Add(ALines[mLine] + mLineBreak);
      end
      else
      begin
        Add(ALines[mLine]);
      end;
    end;
  end;

begin
  mStaged := TTextLines.SplitLines(AText);
  mKept := TTextLines.SplitKeepingBreaks(AText);
  mLineBreak := LineBreakIn(AText);
  mNext := 0;
  mBuilder := TStringBuilder.Create;
  try
    for mHunk in TTextDiff.Hunks(mStaged, ALines) do
    begin
      if Touches(mHunk, AChange) then
      begin
        Keep(mHunk.OldStart);
        Take;
        mNext := mHunk.OldStart + mHunk.OldCount;
      end;
    end;
    Keep(Length(mStaged));
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

/// <summary>Zeilen, wie git sie zählt: getrennt nur an #10, ein #13 davor bleibt stehen.</summary>
function GitLines(const AText: string): TArray<string>;
begin
  Result := AText.Split([#10]);
  if (Result <> nil) and (Result[High(Result)] = '') then
  begin
    SetLength(Result, High(Result));
  end
  else if Result <> nil then
  begin
    Result[High(Result)] := Result[High(Result)] + cNoLineBreak;
  end;
end;

/// <summary>Bytes von AText in der Kodierung von AContent ohne BOM; False, wenn dabei etwas verloren ginge.</summary>
function TryEncode(const AContent: TAtlasTextFileContent; const AText: string; out ABytes: TBytes): Boolean;
var
  mContent: TAtlasTextFileContent;
  mAnsi: TEncoding;
begin
  mContent := AContent;
  mContent.Text := AText;
  if mContent.Encoding = TAtlasTextEncoding.Utf8Bom then
  begin
    mContent.Encoding := TAtlasTextEncoding.Utf8;
  end;
  ABytes := TAtlasTextFile.Encode(mContent);
  Result := mContent.Encoding = TAtlasTextEncoding.Utf8;
  if mContent.Encoding = TAtlasTextEncoding.Ansi then
  begin
    if mContent.CodePage = 0 then
    begin
      Result := TEncoding.ANSI.GetString(ABytes) = AText;
    end
    else
    begin
      mAnsi := TEncoding.GetEncoding(mContent.CodePage);
      try
        Result := mAnsi.GetString(ABytes) = AText;
      finally
        mAnsi.Free;
      end;
    end;
  end;
end;

/// <summary>Inhalt AStaged mit der Vorgabe ACodePage; ohne Vorgabe gilt reines ASCII als ANSI, denn so speichert die IDE
/// eine Datei ohne BOM.</summary>
function DecodeStaged(const AStaged: TBytes; ACodePage: Integer): TAtlasTextFileContent;
begin
  Result := TAtlasTextFile.Decode(AStaged, ACodePage);
  // Jedes Zeichen ein Byte: kein Zeichen über 127.
  if (ACodePage = 0) and (Result.Encoding = TAtlasTextEncoding.Utf8) and
    (Length(Result.Text) = Length(AStaged)) then
  begin
    Result.Encoding := TAtlasTextEncoding.Ansi;
    Result.CodePage := 0;
  end;
end;

{ TAtlasHunkStaging }

class function TAtlasHunkStaging.Patch(const APath: string; const AStaged: TBytes; ACodePage: Integer;
  const ALines: TArray<string>; const AChange: TAtlasLineChange; out APatch: TBytes): TAtlasStageFit;
var
  mContent: TAtlasTextFileContent;
  mMark, mNew: string;
  mRows: TArray<string>;
  mBody: TBytes;
begin
  APatch := nil;
  mContent := DecodeStaged(AStaged, ACodePage);
  mNew := WithChange(mContent.Text, ALines, AChange);
  if mNew = mContent.Text then
  begin
    Exit(TAtlasStageFit.UpToDate);
  end;
  mMark := '';
  if mContent.Encoding = TAtlasTextEncoding.Utf8Bom then
  begin
    mMark := cByteOrderMark;
  end;
  // Ohne Namen: Der Kopf ist immer UTF-8, der Rest hat die Kodierung der Datei.
  mRows := TTextDiff.Unified('', '', GitLines(mMark + mContent.Text), GitLines(mMark + mNew), cContext);
  Delete(mRows, 0, 2);
  Result := TAtlasStageFit.Unencodable;
  if TryEncode(mContent, string.Join(#10, mRows).Replace(cNoLineBreak, cNoLineBreakNote) + #10, mBody) then
  begin
    APatch := TEncoding.UTF8.GetBytes(Format('--- a/%0:s'#10'+++ b/%0:s'#10, [APath])) + mBody;
    Result := TAtlasStageFit.Ready;
  end;
end;

class function TAtlasHunkStaging.StagedFlags(const AStaged, ALines: TArray<string>;
  const AChanges: TAtlasLineChangeList): TArray<Boolean>;
var
  mHunks: TArray<TTextLineHunk>;
  mHunk: TTextLineHunk;
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AChanges));
  mHunks := TTextDiff.Hunks(AStaged, ALines);
  for mIndex := 0 to High(AChanges) do
  begin
    Result[mIndex] := True;
    for mHunk in mHunks do
    begin
      Result[mIndex] := Result[mIndex] and not Touches(mHunk, AChanges[mIndex]);
    end;
  end;
end;

end.
