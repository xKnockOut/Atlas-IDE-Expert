unit Atlas.Common.Pascal.XmlDoc.Text;

// Zerlegte XMLDoc-Dokumentation als Klartext und Markdown ausgeben (#405, #427, #654), Teil von
// Atlas.Common.Pascal.XmlDoc: TXmlDoc.ToPlainText, ToMarkdown, RunsText und RunsMarkdown rufen hierher.

interface

uses
  Atlas.Common.Pascal.XmlDoc;

/// <summary>Ganzer Kommentar als Klartext; AWithParams = False lässt die Parameter weg (Parameter-Hint).</summary>
function XmlDocPlainText(const ADoc: TXmlDoc; AWithParams: Boolean): string;
/// <summary>Ganzer Kommentar als Markdown (Hover für andere Clients).</summary>
function XmlDocMarkdown(const ADoc: TXmlDoc; AWithParams: Boolean): string;
/// <summary>Teilstücke als Klartext, Absätze und Listenpunkte als eigene Zeilen.</summary>
function XmlDocRunsText(const ARuns: TXmlDocRuns): string;
/// <summary>Teilstücke als Markdown.</summary>
function XmlDocRunsMarkdown(const ARuns: TXmlDocRuns): string;

implementation

uses
  System.SysUtils,
  System.Math,
  System.StrUtils,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TXmlDocText = (SeeAlso, TypeParameters, TypeParameters2, Example, ExampleLabel, ValueLabel);

const
  cTexts: array[TXmlDocText] of TAtlasText = (
    (De: 'Siehe auch: '; En: 'See also: '),
    (De: 'Typparameter:'; En: 'Type parameters:'),
    (De: '**Typparameter**'; En: '**Type parameters**'),
    (De: '**Beispiel**'; En: '**Example**'),
    (De: 'Beispiel:'; En: 'Example:'),
    (De: 'Wert: '; En: 'Value: '));

function Styled(const AText: string; AStyles: TXmlDocStyles): string;
begin
  Result := AText;
  if Trim(AText) = '' then
  begin
    Exit;
  end;
  if TXmlDocStyle.Italic in AStyles then
  begin
    Result := '*' + Result + '*';
  end;
  if TXmlDocStyle.Bold in AStyles then
  begin
    Result := '**' + Result + '**';
  end;
end;

/// <summary>Markdown für einen Listenpunkt; eine Liste beginnt nach einer Leerzeile.</summary>
function BulletMarkdown(const ARun: TXmlDocRun; AInList: Boolean): string;
begin
  Result := #10#10;
  if AInList then
  begin
    Result := #10;
  end;
  Result := Result + StringOfChar(' ', 2 * Max(0, ARun.Level - 1));
  if EndsStr('.', ARun.Text) then
  begin
    Result := Result + ARun.Text + ' ';
  end
  else
  begin
    Result := Result + '- ';
  end;
end;

function JoinBlocks(const ABlocks: TArray<string>): string;
var
  mBlock: string;
begin
  Result := '';
  for mBlock in ABlocks do
  begin
    if mBlock <> '' then
    begin
      if Result <> '' then
      begin
        Result := Result + #10#10;
      end;
      Result := Result + mBlock;
    end;
  end;
end;

function XmlDocRunsText(const ARuns: TXmlDocRuns): string;
var
  mLines: TArray<string>;
  mBuffer: string;
  mRun: TXmlDocRun;
  mLine: string;

  procedure Flush;
  begin
    if Trim(mBuffer) <> '' then
    begin
      mLines := mLines + [TrimRight(mBuffer)];
    end;
    mBuffer := '';
  end;

begin
  mLines := nil;
  mBuffer := '';
  for mRun in ARuns do
    case mRun.Kind of
      TXmlDocRunKind.Text, TXmlDocRunKind.Code, TXmlDocRunKind.Ref, TXmlDocRunKind.ParamRef,
      TXmlDocRunKind.Keyword:
        mBuffer := mBuffer + mRun.Text;
      TXmlDocRunKind.Link:
        if (mRun.Target <> '') and (mRun.Target <> mRun.Text) then
        begin
          mBuffer := mBuffer + mRun.Text + ' (' + mRun.Target + ')';
        end
        else
        begin
          mBuffer := mBuffer + mRun.Text;
        end;
      TXmlDocRunKind.LineBreak, TXmlDocRunKind.Paragraph:
        Flush;
      TXmlDocRunKind.CodeBlock:
        begin
          Flush;
          for mLine in mRun.Text.Split([#10]) do
          begin
            mLines := mLines + [mLine];
          end;
        end;
      TXmlDocRunKind.Bullet:
        begin
          Flush;
          mBuffer := StringOfChar(' ', 2 * Max(0, mRun.Level - 1));
          if mRun.Text <> '' then
          begin
            mBuffer := mBuffer + mRun.Text + ' ';
          end;
        end;
      TXmlDocRunKind.Cell:
        mBuffer := mBuffer + ' – ';
    end;
  Flush;
  Result := string.Join(#10, mLines);
end;

function XmlDocRunsMarkdown(const ARuns: TXmlDocRuns): string;
var
  mRun: TXmlDocRun;
  mInList: Boolean;
begin
  Result := '';
  mInList := False;
  for mRun in ARuns do
  begin
    case mRun.Kind of
      TXmlDocRunKind.Text:
        Result := Result + Styled(mRun.Text, mRun.Styles);
      TXmlDocRunKind.Code, TXmlDocRunKind.Ref, TXmlDocRunKind.Keyword:
        Result := Result + Styled('`' + mRun.Text + '`', mRun.Styles);
      TXmlDocRunKind.ParamRef:
        Result := Result + '*' + mRun.Text + '*';
      TXmlDocRunKind.Link:
        Result := Result + '[' + mRun.Text + '](' + mRun.Target + ')';
      TXmlDocRunKind.LineBreak:
        Result := Result + '  '#10;
      TXmlDocRunKind.Paragraph:
        Result := Result + #10#10;
      TXmlDocRunKind.CodeBlock:
        Result := Result + #10#10'```pascal'#10 + mRun.Text + #10'```'#10#10;
      TXmlDocRunKind.Bullet:
        Result := Result + BulletMarkdown(mRun, mInList);
      TXmlDocRunKind.Cell:
        Result := Result + ' – ';
    end;
    if mRun.Kind = TXmlDocRunKind.Bullet then
    begin
      mInList := True;
    end
    else if mRun.Kind in [TXmlDocRunKind.Paragraph, TXmlDocRunKind.CodeBlock] then
    begin
      mInList := False;
    end;
  end;
  while Pos(#10#10#10, Result) > 0 do
  begin
    Result := StringReplace(Result, #10#10#10, #10#10, [rfReplaceAll]);
  end;
  Result := Trim(Result);
end;

function XmlDocPlainText(const ADoc: TXmlDoc; AWithParams: Boolean): string;
var
  mSection: TXmlDocSection;
  mMain, mParamLines, mTypeLines, mFacts, mRemark, mExample, mSeeAlso: string;

  procedure AddLine(var ATarget: string; const ALine: string);
  begin
    if ATarget <> '' then
    begin
      ATarget := ATarget + #10;
    end;
    ATarget := ATarget + ALine;
  end;

begin
  mMain := '';
  mParamLines := '';
  mTypeLines := '';
  mFacts := '';
  mRemark := '';
  mExample := '';
  mSeeAlso := '';
  for mSection in ADoc.Sections do
    case mSection.Kind of
      TXmlDocSectionKind.Summary:
        mMain := mSection.Text;
      TXmlDocSectionKind.Param:
        if AWithParams then
        begin
          AddLine(mParamLines, mSection.Name + ': ' + mSection.Text);
        end;
      TXmlDocSectionKind.TypeParam:
        begin
          if mTypeLines = '' then
          begin
            mTypeLines := cTexts[TXmlDocText.TypeParameters].Text;
          end;
          AddLine(mTypeLines, mSection.Name + ': ' + mSection.Text);
        end;
      TXmlDocSectionKind.Returns:
        AddLine(mFacts, '→ ' + mSection.Text);
      TXmlDocSectionKind.Value:
        AddLine(mFacts, cTexts[TXmlDocText.ValueLabel].Text + mSection.Text);
      TXmlDocSectionKind.Exception:
        AddLine(mFacts, '! ' + mSection.Name + ': ' + mSection.Text);
      TXmlDocSectionKind.Remarks:
        mRemark := mSection.Text;
      TXmlDocSectionKind.Example:
        mExample := cTexts[TXmlDocText.ExampleLabel].Text + #10 + mSection.Text;
      TXmlDocSectionKind.SeeAlso:
        mSeeAlso := cTexts[TXmlDocText.SeeAlso].Text + mSection.Text;
      // Die Anmerkung zur Umsetzung zeigt nur der Hover des Plugins (#2426).
      TXmlDocSectionKind.ImplementationNote: ;
    end;
  Result := JoinBlocks([mMain, mParamLines, mTypeLines, mFacts, mRemark, mExample, mSeeAlso]);
end;

function XmlDocMarkdown(const ADoc: TXmlDoc; AWithParams: Boolean): string;
var
  mSection: TXmlDocSection;
  mBlocks: TArray<string>;
  mTypeHeader: Boolean;
begin
  mBlocks := nil;
  mTypeHeader := False;
  for mSection in ADoc.Sections do
    case mSection.Kind of
      TXmlDocSectionKind.Summary, TXmlDocSectionKind.Remarks:
        mBlocks := mBlocks + [XmlDocRunsMarkdown(mSection.Runs)];
      TXmlDocSectionKind.Param:
        if AWithParams then
        begin
          mBlocks := mBlocks + ['*' + mSection.Name + '*: ' + XmlDocRunsMarkdown(mSection.Runs)];
        end;
      TXmlDocSectionKind.TypeParam:
        begin
          if not mTypeHeader then
          begin
            mBlocks := mBlocks + [cTexts[TXmlDocText.TypeParameters2].Text];
          end;
          mTypeHeader := True;
          mBlocks := mBlocks + ['*' + mSection.Name + '*: ' + XmlDocRunsMarkdown(mSection.Runs)];
        end;
      TXmlDocSectionKind.Returns:
        mBlocks := mBlocks + ['→ ' + XmlDocRunsMarkdown(mSection.Runs)];
      TXmlDocSectionKind.Value:
        mBlocks := mBlocks + [cTexts[TXmlDocText.ValueLabel].Text + XmlDocRunsMarkdown(mSection.Runs)];
      TXmlDocSectionKind.Exception:
        mBlocks := mBlocks + ['! `' + mSection.Name + '`: ' + XmlDocRunsMarkdown(mSection.Runs)];
      TXmlDocSectionKind.Example:
        mBlocks := mBlocks + [cTexts[TXmlDocText.Example].Text, XmlDocRunsMarkdown(mSection.Runs)];
      TXmlDocSectionKind.SeeAlso:
        mBlocks := mBlocks + [cTexts[TXmlDocText.SeeAlso].Text + XmlDocRunsMarkdown(mSection.Runs)];
      TXmlDocSectionKind.ImplementationNote: ;
    end;
  Result := JoinBlocks(mBlocks);
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Pascal.XmlDoc.Text', cTexts);

end.
