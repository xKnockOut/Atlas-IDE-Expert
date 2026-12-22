/// <summary>Gleicht die Meldungen eines Delphi-Baus mit den Prüfregeln ab (#3933): liest und prüft nur die Dateien, bei
/// denen ein Befund die Meldung decken kann.</summary>
/// <remarks>
/// Abgleich eines Delphi-Baus mit den Prüfregeln (#3933), gemeinsam für das MCP-Werkzeug find_rule_gaps und den Befehl
/// atlas.server.ruleGaps: erklärt die Meldungen (TCompilerExplainer), prüft die betroffenen Dateien und nennt die
/// Meldungen ohne passenden Befund (TRuleGaps.Compare).
///   - Eine Datei wird nur geprüft, wenn eine ihrer Meldungen eine Regel hat; ohne Regel ist die Meldung auch so eine
///     Lücke.
///   - Dateien, die ReadText nicht liefert (außerhalb des Arbeitsordners, z. B. RTL), werden nur gezählt (Skipped):
///     Ohne Prüfung wäre jede Meldung dort eine Lücke.
///   - Laufen für eine Datei keine Regeln, zählen ihre Meldungen mit Regel als Unchecked und sind keine Lücken.
/// Große Bauten laufen in Abschnitten: FirstFile und MaxMilliseconds begrenzen einen Lauf, NextFile und Files sagen,
/// wo es weitergeht. Die Meldungen einer Datei gehören immer zu einem Abschnitt. Meldungen ohne Datei zählen nicht.
/// Die Unit liest selbst nichts.</remarks>
unit Atlas.Common.Compiler.RuleGapScan;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Compiler.Explain,
  Atlas.Common.Compiler.TrapCatalog,
  Atlas.Common.Compiler.RuleGaps;

type
  /// <summary>Befunde der Prüfregeln im Text AText der Datei AFileName, Zeile ab 1; False = für die Datei laufen keine
  /// Regeln.</summary>
  TRuleGapFindingsFunc = reference to function(const AFileName, AText: string;
    out AFindings: TArray<TRuleGapFinding>): Boolean;

  TRuleGapScanRequest = record
    /// <summary>Meldungen des Baus mit vollem Pfad; Line ab 1.</summary>
    Messages: TArray<TCompilerExplainMessage>;
    /// <summary>Quelltext einer Datei; False (oder nil) = außerhalb des Arbeitsordners oder unlesbar.</summary>
    ReadText: TDocumentReadText;
    Findings: TRuleGapFindingsFunc;
    /// <summary>Regeln mit dem Code in "compilerCodes"; nil = nur die Regeln der Fallen.</summary>
    Rules: TCompilerExplainRules;
    /// <summary>Fallen des Projekts (compiler.trapCatalog).</summary>
    ProjectTraps: TArray<TProjectTrap>;
    /// <summary>Delphi-Version des Baus; '' = unbekannt.</summary>
    DelphiVersion: string;
    /// <summary>Zeitpunkt des Baus (UTC); alle Lücken tragen ihn.</summary>
    Date: TDateTime;
    /// <summary>Erste Datei dieses Laufs (NextFile des vorigen); 0 = von vorn.</summary>
    FirstFile: Integer;
    /// <summary>Danach beginnt der Lauf keine weitere Datei; 0 = alle.</summary>
    MaxMilliseconds: Integer;
  end;

  TRuleGapScanResult = record
    Gaps: TArray<TRuleGap>;
    /// <summary>Meldungen dieses Laufs zu Dateien, die sich nicht lesen lassen.</summary>
    Skipped: Integer;
    /// <summary>Meldungen dieses Laufs mit Regel in Dateien, für die keine Regeln laufen.</summary>
    Unchecked: Integer;
    /// <summary>Nächste Datei; gleich Files = fertig.</summary>
    NextFile: Integer;
    /// <summary>Zahl der Dateien mit Meldungen.</summary>
    Files: Integer;
  end;

  TRuleGapScan = class
  public
    /// <summary>Lücken der Dateien ab ARequest.FirstFile, höchstens ARequest.MaxMilliseconds lang, aber mindestens
    /// eine Datei.</summary>
    class function Run(const ARequest: TRuleGapScanRequest): TRuleGapScanResult; static;
    /// <summary>Alle Meldungen mit Datei als Lücken, ohne Vergleich (der Benutzer hält sie selbst fest); ohne lesbare
    /// Datei fehlt nur der Ausschnitt.</summary>
    class function Unconditional(const ARequest: TRuleGapScanRequest): TArray<TRuleGap>; static;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  System.Generics.Collections,
  Atlas.Common.Localization.Texts;

type
  /// <summary>Die Meldungen einer Datei in der Reihenfolge des Baus.</summary>
  TFileMessages = record
    FileName: string;
    Messages: TArray<TCompilerExplainMessage>;
  end;

/// <summary>Meldungen je Datei, in der Reihenfolge der ersten Meldung.</summary>
function ByFile(const AMessages: TArray<TCompilerExplainMessage>): TArray<TFileMessages>;
var
  mIndexes: TDictionary<string, Integer>;
  mMessage: TCompilerExplainMessage;
  mKey: string;
  mIndex: Integer;
begin
  Result := nil;
  mIndexes := TDictionary<string, Integer>.Create;
  try
    for mMessage in AMessages do
    begin
      if mMessage.FileName = '' then
      begin
        Continue;
      end;
      mKey := LowerCase(mMessage.FileName);
      if not mIndexes.TryGetValue(mKey, mIndex) then
      begin
        mIndex := Length(Result);
        mIndexes.Add(mKey, mIndex);
        SetLength(Result, mIndex + 1);
        Result[mIndex].FileName := mMessage.FileName;
      end;
      Result[mIndex].Messages := Result[mIndex].Messages + [mMessage];
    end;
  finally
    mIndexes.Free;
  end;
end;

/// <summary>Quelltext der Datei AFileName; False außerhalb des Arbeitsordners oder ohne ReadText.</summary>
function TryRead(const ARequest: TRuleGapScanRequest; const AFileName: string; out AText: string): Boolean;
begin
  Result := Assigned(ARequest.ReadText) and ARequest.ReadText(AFileName, AText);
  if not Result then
  begin
    AText := '';
  end;
end;

/// <summary>Erklärungen zu den Meldungen aus AFile, deren Quelltext AText ist.</summary>
function Explained(const ARequest: TRuleGapScanRequest; const AFile: TFileMessages; const AText: string):
  TArray<TCompilerExplanation>;
var
  mExplain: TCompilerExplainRequest;
begin
  mExplain := TCompilerExplainRequest.Create(AFile.Messages, TAtlasLocale.Language);
  mExplain.Rules := ARequest.Rules;
  mExplain.ProjectTraps := ARequest.ProjectTraps;
  mExplain.ReadText :=
    function(const AFileName: string; out ASource: string): Boolean
    begin
      ASource := AText;
      Result := True;
    end;
  Result := TCompilerExplainer.Explain(mExplain);
end;

/// <summary>AExplanations ohne die, deren Lücke erst die Befunde der Datei zeigen.</summary>
function WithoutRules(const AExplanations: TArray<TCompilerExplanation>): TArray<TCompilerExplanation>;
var
  mExplanation: TCompilerExplanation;
begin
  Result := nil;
  for mExplanation in AExplanations do
  begin
    if not TRuleGaps.NeedsFindings(mExplanation) then
    begin
      Result := Result + [mExplanation];
    end;
  end;
end;

/// <summary>Vergleicht die Meldungen aus AFile und zählt sie in AResult.</summary>
procedure ScanFile(const ARequest: TRuleGapScanRequest; const AFile: TFileMessages; var AResult: TRuleGapScanResult);
var
  mText: string;
  mExplanations, mUnmapped: TArray<TCompilerExplanation>;
  mFindings: TArray<TRuleGapFinding>;
begin
  if not TryRead(ARequest, AFile.FileName, mText) then
  begin
    Inc(AResult.Skipped, Length(AFile.Messages));
    Exit;
  end;
  mExplanations := Explained(ARequest, AFile, mText);
  mUnmapped := WithoutRules(mExplanations);
  mFindings := nil;
  if (Length(mUnmapped) < Length(mExplanations)) and not ARequest.Findings(AFile.FileName, mText, mFindings) then
  begin
    Inc(AResult.Unchecked, Length(mExplanations) - Length(mUnmapped));
    mFindings := nil;
    mExplanations := mUnmapped;
  end;
  AResult.Gaps := AResult.Gaps + TRuleGaps.Compare(mExplanations, mFindings, ARequest.DelphiVersion, ARequest.Date);
end;

{ TRuleGapScan }

class function TRuleGapScan.Run(const ARequest: TRuleGapScanRequest): TRuleGapScanResult;
var
  mFiles: TArray<TFileMessages>;
  mWatch: TStopwatch;
begin
  Result := Default(TRuleGapScanResult);
  mFiles := ByFile(ARequest.Messages);
  mWatch := TStopwatch.StartNew;
  Result.Files := Length(mFiles);
  Result.NextFile := ARequest.FirstFile;
  while Result.NextFile < Result.Files do
  begin
    ScanFile(ARequest, mFiles[Result.NextFile], Result);
    Inc(Result.NextFile);
    if (ARequest.MaxMilliseconds > 0) and (mWatch.ElapsedMilliseconds >= ARequest.MaxMilliseconds) then
    begin
      Break;
    end;
  end;
end;

class function TRuleGapScan.Unconditional(const ARequest: TRuleGapScanRequest): TArray<TRuleGap>;
var
  mFile: TFileMessages;
  mText: string;
  mExplanation: TCompilerExplanation;
begin
  Result := nil;
  for mFile in ByFile(ARequest.Messages) do
  begin
    TryRead(ARequest, mFile.FileName, mText);
    for mExplanation in Explained(ARequest, mFile, mText) do
    begin
      Result := Result + [TRuleGaps.GapOf(mExplanation, ARequest.DelphiVersion, ARequest.Date)];
    end;
  end;
end;

end.
