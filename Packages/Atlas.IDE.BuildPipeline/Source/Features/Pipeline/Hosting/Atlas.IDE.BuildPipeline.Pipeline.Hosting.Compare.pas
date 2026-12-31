/// <summary>Zeilen des Vergleichs mit dem letzten erfolgreichen Build in der Sprache der Oberfläche.</summary>
/// <remarks>
/// Zeilen des Vergleichs mit dem letzten erfolgreichen Build in der Zusammenfassung (#2637) in der Sprache der
/// Oberfläche, ohne Open Tools API: neue und weggefallene Meldungen, Dauer und Größe der Ausgabe mit Hervorhebung ab
/// der Schwelle. Was verglichen wird, entscheidet Atlas.IDE.BuildPipeline.Pipeline.Providers.Compare; die Ausgabe ins
/// Meldungsfenster liegt in Atlas.IDE.BuildPipeline.Pipeline.Hosting.Summary.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.Compare;

interface

uses
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Compare;

type
  /// <summary>Eine Zeile des Vergleichs; mit Datei und Zeile eine Werkzeugmeldung (Doppelklick springt hin), sonst eine
  /// eingerückte Titelzeile.</summary>
  TAtlasCompareRow = record
    Text: string;
    FileName: string;
    Line: Integer;
    Column: Integer;
    Severity: TAtlasCompilerSeverity;
  end;

  TAtlasBuildCompareLines = class
  strict private
    /// <summary>Zeile mit dem Text AText (ohne Hervorhebung).</summary>
    class function Row(const AText: string): TAtlasCompareRow; static;
    /// <summary>Zehntel als Zahl mit einer Nachkommastelle und dem Dezimaltrenner der Sprache.</summary>
    class function Tenths(AValueTimesTen: Int64): string; static;
    /// <summary>Größenunterschied mit Vorzeichen („+1,2 KB“, „±0 B“).</summary>
    class function Delta(ANow, ABefore: Int64): string; static;
    /// <summary>Zunahme von ABefore auf ANow in Prozent, gerundet und mit Pluszeichen.</summary>
    class function Percent(ANow, ABefore: Int64): string; static;
    /// <summary>Dauer AMs: unterhalb der Schwelle in Sekunden mit Zehnteln, sonst auf ganze Sekunden
    /// gerundet.</summary>
    class function Duration(AMs: Int64): string; static;
    /// <summary>Zeile zur Dauer (jetzt und zuvor), ab der Schwelle mit Zunahme in Prozent.</summary>
    class function DurationRow(const AView: TAtlasCompareView): TAtlasCompareRow; static;
    /// <summary>Zeile zur Größe der Ausgabe mit Unterschied, ab der Schwelle mit Zunahme in Prozent.</summary>
    class function SizeRow(const AView: TAtlasCompareView): TAtlasCompareRow; static;
    /// <summary>Zeilen der neuen Meldungen und der weggefallenen; leer, wenn die Meldungen nicht verglichen
    /// wurden.</summary>
    class function MessageRows(const AView: TAtlasCompareView): TArray<TAtlasCompareRow>; static;
  public
    /// <summary>Größe als „32,8 MB“ (B, KB, MB, GB; Komma in der deutschen Oberfläche, sonst Punkt).</summary>
    class function Bytes(ABytes: Int64): string; static;
    /// <summary>Die Zeilen in der Reihenfolge neue Meldungen, Rest, weggefallen, Dauer, Größe; keine ohne Vergleich.
    /// </summary>
    class function Rows(const AView: TAtlasCompareView): TArray<TAtlasCompareRow>; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Steps,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Texts;

const
  cKilobyte = 1024;
  cMegabyte = 1024 * cKilobyte;
  cGigabyte = 1024 * cMegabyte;
  cTenthsPerUnit = 10;
  cPercentBase = 100;
  cMsPerSecond = 1000;
  cTenthsBelowMs = 10000;

{ TAtlasBuildCompareLines }

class function TAtlasBuildCompareLines.Row(const AText: string): TAtlasCompareRow;
begin
  Result := Default(TAtlasCompareRow);
  Result.Text := AText;
end;

class function TAtlasBuildCompareLines.Tenths(AValueTimesTen: Int64): string;
var
  mSeparator: string;
begin
  mSeparator := '.';
  if TAtlasStrings.Language = TAtlasLanguage.German then
  begin
    mSeparator := ',';
  end;
  Result := IntToStr(AValueTimesTen div cTenthsPerUnit) + mSeparator + IntToStr(AValueTimesTen mod cTenthsPerUnit);
end;

class function TAtlasBuildCompareLines.Bytes(ABytes: Int64): string;
  function InUnit(AUnit: Int64; const AName: string): string;
  begin
    Result := Tenths((ABytes * cTenthsPerUnit + AUnit div 2) div AUnit) + ' ' + AName;
  end;
begin
  if ABytes < cKilobyte then
  begin
    Result := IntToStr(ABytes) + ' B';
  end
  else if ABytes < cMegabyte then
  begin
    Result := InUnit(cKilobyte, 'KB');
  end
  else if ABytes < cGigabyte then
  begin
    Result := InUnit(cMegabyte, 'MB');
  end
  else
  begin
    Result := InUnit(cGigabyte, 'GB');
  end;
end;

class function TAtlasBuildCompareLines.Delta(ANow, ABefore: Int64): string;
begin
  if ANow = ABefore then
  begin
    Result := '±0 B';
  end
  else if ANow > ABefore then
  begin
    Result := '+' + Bytes(ANow - ABefore);
  end
  else
  begin
    Result := '-' + Bytes(ABefore - ANow);
  end;
end;

class function TAtlasBuildCompareLines.Percent(ANow, ABefore: Int64): string;
begin
  Result := '+' + IntToStr(((ANow - ABefore) * cPercentBase + ABefore div 2) div ABefore) + ' %';
end;

class function TAtlasBuildCompareLines.Duration(AMs: Int64): string;
begin
  if AMs < cTenthsBelowMs then
  begin
    Result := TAtlasBuildPipelineSteps.Seconds(AMs);
  end
  else
  begin
    Result := IntToStr((AMs + cMsPerSecond div 2) div cMsPerSecond) + ' s';
  end;
end;

class function TAtlasBuildCompareLines.DurationRow(const AView: TAtlasCompareView): TAtlasCompareRow;
begin
  if AView.DurationHot then
  begin
    Result := Row(TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.CompareDurationHot,
      [Duration(AView.DurationMs), Duration(AView.BeforeMs), Percent(AView.DurationMs, AView.BeforeMs)]));
  end
  else
  begin
    Result := Row(TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.CompareDuration,
      [Duration(AView.DurationMs), Duration(AView.BeforeMs)]));
  end;
end;

class function TAtlasBuildCompareLines.SizeRow(const AView: TAtlasCompareView): TAtlasCompareRow;
begin
  if AView.SizeHot then
  begin
    Result := Row(TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.CompareSizeHot, [AView.OutputName,
      Bytes(AView.SizeBytes), Delta(AView.SizeBytes, AView.BeforeBytes), Percent(AView.SizeBytes, AView.BeforeBytes)]));
  end
  else
  begin
    Result := Row(TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.CompareSize, [AView.OutputName,
      Bytes(AView.SizeBytes), Delta(AView.SizeBytes, AView.BeforeBytes)]));
  end;
end;

class function TAtlasBuildCompareLines.MessageRows(const AView: TAtlasCompareView): TArray<TAtlasCompareRow>;
var
  mMessage: TAtlasCompilerMessage;
  mRow: TAtlasCompareRow;
  mText: string;
  mRest: Integer;
begin
  Result := nil;
  if not AView.MessagesCompared then
  begin
    Exit;
  end;
  for mMessage in AView.NewMessages do
  begin
    mText := mMessage.Text;
    if mMessage.Code <> '' then
    begin
      mText := mMessage.Code + ' ' + mText;
    end;
    mRow := Row(TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.CompareNew, [mText]));
    mRow.FileName := mMessage.FileName;
    mRow.Line := mMessage.Line;
    mRow.Column := mMessage.Column;
    mRow.Severity := mMessage.Severity;
    Result := Result + [mRow];
  end;
  mRest := AView.NewTotal - Length(AView.NewMessages);
  if mRest = 1 then
  begin
    Result := Result + [Row(TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.CompareMoreOne))];
  end
  else if mRest > 1 then
  begin
    Result := Result + [Row(TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.CompareMoreMany, [mRest]))];
  end;
  if AView.GoneWarnings + AView.GoneHints > 0 then
  begin
    Result := Result + [Row(TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.CompareGone,
      [TAtlasStrings.BuildCounts(AView.GoneWarnings, AView.GoneHints)]))];
  end;
end;

class function TAtlasBuildCompareLines.Rows(const AView: TAtlasCompareView): TArray<TAtlasCompareRow>;
begin
  Result := nil;
  if not AView.Shown then
  begin
    Exit;
  end;
  Result := MessageRows(AView);
  if AView.DurationKnown then
  begin
    Result := Result + [DurationRow(AView)];
  end;
  if AView.SizeKnown then
  begin
    Result := Result + [SizeRow(AView)];
  end;
end;

end.
