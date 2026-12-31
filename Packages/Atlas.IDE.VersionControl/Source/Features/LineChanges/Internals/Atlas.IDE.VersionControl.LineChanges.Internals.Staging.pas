/// <summary>Block stagen: Patch eines Blocks der Änderungsmarken gegenüber dem Staging-Bereich, und welche Blöcke schon
/// dort stehen, ohne VCL, OTA und Prozess.</summary>
/// <remarks>
/// Block stagen (#898, nur Git):
/// - Patch setzt den Block an seine Stelle im Staging-Bereich (TAtlasStagedBlocks) und schreibt den Unterschied als
///   vereinigten Diff für "git apply --cached". Andere Blöcke der Datei bleiben, wie sie sind, auch wenn sie dicht
///   daneben stehen; hängt die Stelle mit ihnen zusammen, gibt es keinen Patch.
/// - git vergleicht Bytes: Der Patch hat die Kodierung (samt BOM) und die Zeilenenden des Staging-Bereichs. Kennt die
///   Kodierung ein Zeichen nicht, gibt es keinen Patch statt eines „?“. Hat der Staging-Bereich noch keinen Umbruch,
///   gilt der des Puffers.
/// - StagedFlags sagt je Block, ob er schon im Staging-Bereich steht.
/// Zeilen sind 0-basiert.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Internals.Staging;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Editor.Contract;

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
    Unencodable,
    /// <summary>Der Staging-Bereich enthält an der Stelle mehr als diesen Block.</summary>
    Mixed);
{$SCOPEDENUMS OFF}

  /// <summary>Rechnet zwischen Puffer und Staging-Bereich.</summary>
  TAtlasHunkStaging = class
  public
    /// <summary>Patch, der den Block AChange aus ADiff in den Staging-Bereich mit dem Inhalt AStaged bringt. APath:
    /// Pfad ab der Wurzel des Repositorys mit "/". ACodePage: Vorgabe des Projekts für Dateien ohne BOM, 0 ohne. APatch
    /// ist nur bei Ready gefüllt.</summary>
    class function Patch(const APath: string; const AStaged: TBytes; ACodePage: Integer;
      const ADiff: TAtlasLineDiff; AChange: Integer; out APatch: TBytes): TAtlasStageFit; static;
    /// <summary>Je Block aus ADiff: Steht er schon in den Zeilen AStaged des Staging-Bereichs?</summary>
    class function StagedFlags(const ADiff: TAtlasLineDiff; const AStaged: TArray<string>): TArray<Boolean>; static;
  end;

implementation

uses
  Atlas.Text.Diff,
  Atlas.Text.Lines,
  Atlas.IDE.VersionControl.LineChanges.Internals.StagedBlocks,
  Atlas.Plugin.Files.TextFile;

const
  /// <summary>Zeilen Umgebung wie bei git.</summary>
  cContext = 3;
  cByteOrderMark = #$FEFF;
  /// <summary>Hängt an der letzten Zeile ohne Umbruch, damit sie sich von derselben mit Umbruch
  /// unterscheidet.</summary>
  cNoLineBreak = #0;
  /// <summary>Vermerk von git zu einer solchen Zeile.</summary>
  cNoLineBreakNote = #10'\ No newline at end of file';

/// <summary>Text AText des Staging-Bereichs mit den Zeilen AStaged, in dem ANew die Stelle ASpan ersetzt. Alle anderen
/// Zeilen behalten ihren Umbruch; ALineBreak gilt, solange AText keinen hat ('' = LF).</summary>
function Replaced(const AText, ALineBreak: string; const AStaged, ANew: TArray<string>;
  const ASpan: TAtlasStagedSpan): string;
var
  mKept, mRows: TArray<string>;
  mLineBreak: string;
  mIndex: Integer;
  mMixed: Boolean;
begin
  mKept := TTextLines.SplitKeepingBreaks(AText);
  // Endet der Text mit einem Umbruch, zählt AStaged dahinter noch eine leere Zeile.
  SetLength(mKept, Length(AStaged));
  mLineBreak := #10;
  if (AText.IndexOfAny([#13, #10]) < 0) and (ALineBreak <> '') then
  begin
    mLineBreak := ALineBreak;
  end
  else if TTextLines.DominantOf(AText, mMixed) = TTextLineBreak.CRLF then
  begin
    mLineBreak := #13#10;
  end;
  mRows := TTextLines.ReplaceRange(mKept, ASpan.Start, ASpan.Count, ANew);
  for mIndex := 0 to High(mRows) - 1 do
  begin
    // Neue Zeilen und die bisher letzte haben noch keinen Umbruch.
    if not mRows[mIndex].EndsWith(#10) and not mRows[mIndex].EndsWith(#13) then
    begin
      mRows[mIndex] := mRows[mIndex] + mLineBreak;
    end;
  end;
  // Die letzte Zeile hat keinen; vielleicht stand sie bisher weiter oben.
  if mRows <> nil then
  begin
    mRows[High(mRows)] := mRows[High(mRows)].TrimRight([#13, #10]);
  end;
  Result := string.Join('', mRows);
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

/// <summary>Inhalt AStaged mit der Vorgabe ACodePage; ohne Vorgabe gilt reines ASCII als ANSI, denn so speichert die
/// IDE eine Datei ohne BOM.</summary>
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

/// <summary>Patch von AContent zum Text ANew ohne die beiden Zeilen mit den Dateinamen; False, wenn die Kodierung ein
/// Zeichen nicht kennt.</summary>
function TryDiff(const AContent: TAtlasTextFileContent; const ANew: string; out ABody: TBytes): Boolean;
var
  mMark: string;
  mRows: TArray<string>;
begin
  mMark := '';
  if AContent.Encoding = TAtlasTextEncoding.Utf8Bom then
  begin
    mMark := cByteOrderMark;
  end;
  // Ohne Namen: Der Kopf ist immer UTF-8, der Rest hat die Kodierung der Datei.
  mRows := TTextDiff.Unified('', '', GitLines(mMark + AContent.Text), GitLines(mMark + ANew), cContext);
  Delete(mRows, 0, 2);
  Result := TryEncode(AContent, string.Join(#10, mRows).Replace(cNoLineBreak, cNoLineBreakNote) + #10, ABody);
end;

{ TAtlasHunkStaging }

class function TAtlasHunkStaging.Patch(const APath: string; const AStaged: TBytes; ACodePage: Integer;
  const ADiff: TAtlasLineDiff; AChange: Integer; out APatch: TBytes): TAtlasStageFit;
var
  mContent: TAtlasTextFileContent;
  mStaged: TArray<string>;
  mSpan: TAtlasStagedSpan;
  mBody: TBytes;
begin
  APatch := nil;
  mContent := DecodeStaged(AStaged, ACodePage);
  mStaged := TTextLines.SplitLines(mContent.Text);
  mSpan := TAtlasStagedBlocks.SpanToTake(ADiff, mStaged, AChange);
  if mSpan.Staged then
  begin
    Result := TAtlasStageFit.UpToDate;
  end
  else if mSpan.Mixed then
  begin
    Result := TAtlasStageFit.Mixed;
  end
  else if TryDiff(mContent, Replaced(mContent.Text, ADiff.LineBreak, mStaged,
    Copy(ADiff.New, ADiff.Changes[AChange].Line, ADiff.Changes[AChange].Count), mSpan), mBody) then
  begin
    APatch := TEncoding.UTF8.GetBytes(Format('--- a/%0:s'#10'+++ b/%0:s'#10, [APath])) + mBody;
    Result := TAtlasStageFit.Ready;
  end
  else
  begin
    Result := TAtlasStageFit.Unencodable;
  end;
end;

class function TAtlasHunkStaging.StagedFlags(const ADiff: TAtlasLineDiff;
  const AStaged: TArray<string>): TArray<Boolean>;
var
  mSpans: TArray<TAtlasStagedSpan>;
  mIndex: Integer;
begin
  mSpans := TAtlasStagedBlocks.Spans(ADiff, AStaged);
  Result := nil;
  SetLength(Result, Length(mSpans));
  for mIndex := 0 to High(mSpans) do
  begin
    Result[mIndex] := mSpans[mIndex].Staged;
  end;
end;

end.
