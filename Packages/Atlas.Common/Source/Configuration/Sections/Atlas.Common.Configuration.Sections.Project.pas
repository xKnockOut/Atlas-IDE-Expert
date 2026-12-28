/// <summary>Leser des Abschnitts format von atlas.json (Formatierung).</summary>
/// <remarks>
/// Die übrigen Abschnitte zum Projekt (compiler, tests, testUnits, dfmPropertyRules) melden deren Features
/// an.</remarks>
unit Atlas.Common.Configuration.Sections.Project;

interface

uses
  Atlas.Common.Configuration.Reader;

/// <summary>Abschnitte dieser Unit.</summary>
function ProjectSections: TArray<TConfigurationSection>;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.JsonTree,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TProjectOptionsText = (IndentSizeMustBeAWhole, MaxLineLengthMustBeAWhole, AllowedArePreserveLowerAnd,
    AllowedAreLfAndCrlf, AllowedArePreserveNewLineAnd);

const
  cTexts: array[TProjectOptionsText] of TAtlasText = (
    (De: '"indentSize" muss eine ganze Zahl von 1 bis 16 sein';
     En: '"indentSize" must be a whole number from 1 to 16'),
    (De: '"maxLineLength" muss eine ganze Zahl von 0 bis 1000 sein';
     En: '"maxLineLength" must be a whole number from 0 to 1000'),
    (De: 'Erlaubt sind "preserve", "lower" und "upper"'; En: 'Allowed are "preserve", "lower" and "upper"'),
    (De: 'Erlaubt sind "lf" und "crlf"'; En: 'Allowed are "lf" and "crlf"'),
    (De: 'Erlaubt sind "preserve", "newLine" und "sameLine"'; En: 'Allowed are "preserve", "newLine" and "sameLine"'));

{$SCOPEDENUMS OFF}

{ format }

/// <summary>Wahrheitswert, der als ausdrücklich gesetzt gilt (AGiven), wenn er gültig ist.</summary>
procedure ReadGivenFlag(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  AGiven: TFormatKey; var AStyle: TFormatStyle; var ATarget: Boolean);
begin
  if AReader.ExpectBoolean(AValue, AKey, ATarget) then
  begin
    Include(AStyle.Given, AGiven);
  end;
end;

procedure ReadUseTabs(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ASettings: TServerSettings);
begin
  ReadGivenFlag(AReader, AValue, AKey, TFormatKey.UseTabs, ASettings.Formatting, ASettings.Formatting.UseTabs);
end;

procedure ReadTrimTrailing(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ASettings: TServerSettings);
begin
  ReadGivenFlag(AReader, AValue, AKey, TFormatKey.TrimTrailingWhitespace, ASettings.Formatting,
    ASettings.Formatting.TrimTrailingWhitespace);
end;

procedure ReadFinalNewline(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ASettings: TServerSettings);
begin
  ReadGivenFlag(AReader, AValue, AKey, TFormatKey.InsertFinalNewline, ASettings.Formatting,
    ASettings.Formatting.InsertFinalNewline);
end;

procedure ReadSpaceAroundAssignment(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ASettings: TServerSettings);
begin
  ReadGivenFlag(AReader, AValue, AKey, TFormatKey.SpaceAroundAssignment, ASettings.Formatting,
    ASettings.Formatting.SpaceAroundAssignment);
end;

procedure ReadSpaceAfterComma(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ASettings: TServerSettings);
begin
  ReadGivenFlag(AReader, AValue, AKey, TFormatKey.SpaceAfterComma, ASettings.Formatting,
    ASettings.Formatting.SpaceAfterComma);
end;

procedure ReadIndentSize(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ASettings: TServerSettings);
begin
  if AReader.ExpectInteger(AValue, 1, 16, cTexts[TProjectOptionsText.IndentSizeMustBeAWhole].Text,
    ASettings.Formatting.IndentSize) then
  begin
    Include(ASettings.Formatting.Given, TFormatKey.IndentSize);
  end;
end;

procedure ReadMaxLineLength(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ASettings: TServerSettings);
begin
  if AReader.ExpectInteger(AValue, 0, 1000, cTexts[TProjectOptionsText.MaxLineLengthMustBeAWhole].Text,
    ASettings.Formatting.MaxLineLength) then
  begin
    Include(ASettings.Formatting.Given, TFormatKey.MaxLineLength);
  end;
end;

procedure ReadKeywordCase(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ASettings: TServerSettings);
var
  mIndex: Integer;
begin
  if AReader.ExpectOneOf(AValue, ['preserve', 'lower', 'upper'],
    cTexts[TProjectOptionsText.AllowedArePreserveLowerAnd].Text,
    mIndex) then
  begin
    ASettings.Formatting.KeywordCase := TKeywordCase(mIndex);
    Include(ASettings.Formatting.Given, TFormatKey.KeywordCase);
  end;
end;

procedure ReadEndOfLine(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ASettings: TServerSettings);
const
  cBreaks: array[0..1] of string = (#10, #13#10);
var
  mIndex: Integer;
begin
  if AReader.ExpectOneOf(AValue, ['lf', 'crlf'], cTexts[TProjectOptionsText.AllowedAreLfAndCrlf].Text, mIndex) then
  begin
    ASettings.Formatting.EndOfLine := cBreaks[mIndex];
    Include(ASettings.Formatting.Given, TFormatKey.EndOfLine);
  end;
end;

/// <summary>Stellung von begin bzw. else; ungültig bleibt der bisherige Wert.</summary>
procedure ReadPlacement(AReader: TConfigurationReader; AValue: TJsonNode; var ATarget: TBlockPlacement);
var
  mIndex: Integer;
begin
  if AReader.ExpectOneOf(AValue, ['preserve', 'newLine', 'sameLine'],
    cTexts[TProjectOptionsText.AllowedArePreserveNewLineAnd].Text, mIndex) then
  begin
    ATarget := TBlockPlacement(mIndex);
  end;
end;

procedure ReadBeginPlacement(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ASettings: TServerSettings);
begin
  ReadPlacement(AReader, AValue, ASettings.Formatting.BeginPlacement);
end;

procedure ReadElsePlacement(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ASettings: TServerSettings);
begin
  ReadPlacement(AReader, AValue, ASettings.Formatting.ElsePlacement);
end;

const
  cFormatMembers: array[0..10] of TMemberOption = ((Key: 'indentSize'; Read: ReadIndentSize),
    (Key: 'useTabs'; Read: ReadUseTabs), (Key: 'trimTrailingWhitespace'; Read: ReadTrimTrailing),
    (Key: 'insertFinalNewline'; Read: ReadFinalNewline),
    (Key: 'spaceAroundAssignment'; Read: ReadSpaceAroundAssignment),
    (Key: 'spaceAfterComma'; Read: ReadSpaceAfterComma), (Key: 'keywordCase'; Read: ReadKeywordCase),
    (Key: 'endOfLine'; Read: ReadEndOfLine), (Key: 'beginPlacement'; Read: ReadBeginPlacement),
    (Key: 'elsePlacement'; Read: ReadElsePlacement), (Key: 'maxLineLength'; Read: ReadMaxLineLength));

// Der Block ersetzt die Formatierung ganz: Was fehlt, gilt als Vorgabe. Der Text geht unverändert an das Plugin.
procedure ReadFormat(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
begin
  if not AReader.ExpectObject(ANode, 'format') then
  begin
    Exit;
  end;
  ASettings.Format := AReader.NodeText(ANode);
  ASettings.Formatting := TFormatStyle.Default;
  AReader.ReadObject(ANode, 'format', [TFlagOption.Create('reindent', ASettings.Formatting.Reindent),
    TFlagOption.Create('alignAssignments', ASettings.Formatting.AlignAssignments),
    TFlagOption.Create('alignDeclarations', ASettings.Formatting.AlignDeclarations),
    TFlagOption.Create('alignComments', ASettings.Formatting.AlignComments),
    TFlagOption.Create('sortUses', ASettings.Formatting.SortUses)], cFormatMembers, ASettings);
end;

procedure TakeFormat(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  ATarget.Format := ASource.Format;
  ATarget.Formatting := ASource.Formatting;
end;

const
  cSections: array[0..0] of TConfigurationSection = (
    (Section: 'format'; Read: ReadFormat; Take: TakeFormat)
  );

function ProjectSections: TArray<TConfigurationSection>;
begin
  Result := SectionList(cSections);
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Configuration.Sections.Project', cTexts);

end.
