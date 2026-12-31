/// <summary>Regel control-char: Steuerzeichen im Quelltext.</summary>
/// <remarks>
/// Regel control-char aus Rules.Internals.Builtin.Unicode (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Unicode.ControlChar;

interface

uses
  System.SysUtils,
  Rules.Contract;

type
  TControlCharRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  Atlas.Common.Severity.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Index.Contract,
  Atlas.Common.Dfm.Contract,
  Atlas.Common.Dfm.Parser,
  Atlas.Common.Dfm.FormModel,
  Atlas.Common.Localization.Texts,
  Rules.Internals.Derived,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Unicode.Shared,
  Rules.Internals.Builtin.Unicode.Runs;

{ TControlCharRule }
function TControlCharRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('control-char', TRuleSeverity.Error,
    cTexts[TUnicodeText.ControlTitle].Text);
end;

/// <summary>Text ohne CR, damit Puffer mit anderen Zeilenenden als die Datei vergleichbar bleiben.</summary>
function WithoutCr(const AText: string): string;
begin
  Result := StringReplace(AText, #13, '', [rfReplaceAll]);
end;

/// <summary>Fehlstellen in den Bytes von AFileName, wenn ihr Text AText ist; sonst nil.</summary>
function InvalidBytes(const AContext: TRuleContext; const AFileName, AText: string): TArray<TInvalidUtf8>;
var
  mBytes: TBytes;
  mFormat: TFileFormat;
begin
  Result := nil;
  if not ReadBytes(AContext, AFileName, mBytes) then
  begin
    Exit;
  end;
  if TFileEncoding.IsBinaryForm(mBytes) then
  begin
    Exit;
  end;
  // Nur, wenn der geprüfte Text der Inhalt der Datei ist: sonst passen die Stellen nicht.
  if WithoutCr(TFileEncoding.Decode(mBytes, mFormat)) <> WithoutCr(AText) then
  begin
    Exit;
  end;
  Result := TFileEncoding.InvalidUtf8(mBytes, mFormat);
end;

/// <summary>Liegen alle Fehlstellen im Text? Sonst zählt der Dekodierer anders als InvalidUtf8, und keine
/// Stelle gilt.</summary>
function Verified(const AInvalid: TArray<TInvalidUtf8>; const AText: string): Boolean;
var
  mLines: TArray<string>;
  mItem: TInvalidUtf8;
begin
  mLines := WithoutCr(AText).Split([#10]);
  for mItem in AInvalid do
  begin
    if (mItem.Position.Line > High(mLines)) or (mItem.Position.Character >= Length(mLines[mItem.Position.Line])) then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

/// <summary>Klasse des Wurzelobjekts der Formulardatei; '' ohne.</summary>
function FormClassOf(const AFormText: string): string;
var
  mDocument: TDfmDocument;
begin
  Result := '';
  mDocument := TDfmParser.Parse(AFormText);
  try
    if mDocument.Root <> nil then
    begin
      Result := mDocument.Root.TypeName;
    end;
  finally
    mDocument.Free;
  end;
end;

procedure ReportInvalidBytes(const AReport: IRuleReport; const AInvalid: TArray<TInvalidUtf8>);
var
  mItem: TInvalidUtf8;
begin
  for mItem in AInvalid do
  begin
    AReport.Add(TTextRange.Create(mItem.Position, TTextPosition.Create(mItem.Position.Line,
      mItem.Position.Character + 1)), cTexts[TUnicodeText.InvalidUtf8].Fmt(
      [IntToHex(mItem.Value, 2), mItem.ByteOffset]));
  end;
end;

/// <summary>Steht ein U+FFFD des Bereichs an einer schon gemeldeten Fehlstelle?</summary>
function CoveredByInvalid(const ARun: TRun; const AInvalid: TArray<TInvalidUtf8>): Boolean;
var
  mHit: THit;
  mItem: TInvalidUtf8;
begin
  for mHit in ARun.Hits do
  begin
    for mItem in AInvalid do
    begin
      if (mHit.Code = $FFFD) and (mItem.Position.Line = mHit.Pos.Line) and
        (mItem.Position.Character = mHit.Pos.Character) then
      begin
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

/// <summary>Steuerzeichen der Unit; U+FFFD an einer schon gemeldeten Fehlstelle nicht doppelt.</summary>
procedure ReportControlRuns(const AContext: TRuleContext; const AReport: IRuleReport;
  const AInvalid: TArray<TInvalidUtf8>);
var
  mRun: TRun;
begin
  for mRun in RunsOf(TCharRule.Control, AContext) do
  begin
    if not CoveredByInvalid(mRun, AInvalid) then
    begin
      AddRun(TCharRule.Control, mRun, AReport, RunRange(mRun), cTexts[TUnicodeText.ControlPrefix].Text +
        RunCodes(mRun), RunFixes(mRun));
    end;
  end;
end;

/// <summary>Steuerzeichen und ungültige Bytes der Formulardatei: an der Formularklasse, mit Zeile und Spalte der
/// Formulardatei.</summary>
procedure CheckFormBytes(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mInvalid: TArray<TInvalidUtf8>;
  mItem: TInvalidUtf8;
  mCache: IRuleDerivedCache;
  mRange: TTextRange;
begin
  mInvalid := nil;
  if (AContext.FormFile <> '') and (AContext.Tree <> nil) and not TFormModel.IsBinary(AContext.FormText) then
  begin
    mInvalid := InvalidBytes(AContext, AContext.FormFile, AContext.FormText);
  end;
  CheckForm(TCharRule.Control, AContext, AReport, cTexts[TUnicodeText.Control].Text, Length(mInvalid) > 0);
  if Length(mInvalid) = 0 then
  begin
    Exit;
  end;
  mCache := TRuleDerived.Open(AContext);
  mRange := FormClassRange(TRuleDerived.UnitIndex(mCache, AContext), FormClassOf(AContext.FormText));
  for mItem in mInvalid do
  begin
    AReport.Add(mRange, cTexts[TUnicodeText.InvalidUtf8Form].Fmt(
      [mItem.Position.Line + 1, mItem.Position.Character + 1, IntToHex(mItem.Value, 2)]));
  end;
end;

procedure TControlCharRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mInvalid: TArray<TInvalidUtf8>;
  mBytes: TBytes;
begin
  // Eine UTF-32-Datei ist als Text falsch dekodiert (lauter NUL); das meldet file-encoding-unsupported.
  if not (ReadBytes(AContext, AContext.RelativePath, mBytes) and TFileEncoding.HasUtf32Bom(mBytes)) then
  begin
    mInvalid := InvalidBytes(AContext, AContext.RelativePath, AContext.Text);
    if not Verified(mInvalid, AContext.Text) then
    begin
      mInvalid := nil;
    end;
    ReportInvalidBytes(AReport, mInvalid);
    ReportControlRuns(AContext, AReport, mInvalid);
  end;
  CheckFormBytes(AContext, AReport);
end;

end.
