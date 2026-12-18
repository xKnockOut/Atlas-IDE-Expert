/// <summary>Mitgelieferte Code-Vorlagen mit Skript „atlas“.</summary>
/// <remarks>
/// Mitgelieferte Code-Vorlagen mit Skript „atlas“ (#2656), ohne Fenster und Open Tools API:
/// - atodo: TODO-Kommentar mit Nummer und Titel des begonnenen Issues,
/// - atest: DUnitX-Testmethode (Deklaration) mit der Klasse unter Test im Kommentar,
/// - afield: Feld und Eigenschaft; der Name des Felds folgt der Namensregel des Projekts (Value → FValue).
/// Als XML der IDE (Format der Dateien im Vorlagenordner, Trennzeichen "|"). Die Beschreibungen gibt es auf Deutsch
/// und Englisch; der Code ist in beiden Sprachen gleich.</remarks>
unit Atlas.IDE.Editor.Templates.Builtins;

interface

uses
  Atlas.IDE.Editor.Templates.Contract;

type
  TAtlasTemplateBuiltins = record
  public const
    cLanguage = 'atlas';
    /// <summary>Vorsilbe der Dateinamen im Vorlagenordner von Atlas.</summary>
    cFilePrefix = 'atlas-';
  public
    /// <summary>Die drei Vorlagen; ALanguage 'de' gibt deutsche Beschreibungen, sonst englische.</summary>
    class function All(const ALanguage: string): TArray<TAtlasTemplateFile>; static;
    /// <summary>Kürzel der mitgelieferten Vorlagen.</summary>
    class function Shortcuts: TArray<string>; static;
    /// <summary>Kommt 'atlas' unter den Skriptsprachen einer Vorlage vor?</summary>
    class function UsesAtlas(const AScriptLanguages: TArray<string>): Boolean; static;
    /// <summary>AText für XML maskiert (&amp;, &lt;, &gt;, &quot;).</summary>
    class function Escaped(const AText: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Language;

type
  TBuiltinText = (TodoDescription, IssueHint, IssueTitleHint, TestDescription, TestedHint, TestNameHint,
    FieldDescription, PropertyNameHint, TypeHint, FieldHint);

const
  cTexts: array[TAtlasLanguage, TBuiltinText] of string = (
    ('TODO mit dem begonnenen Issue (Atlas)',
     'Nummer des begonnenen Issues',
     'Titel des begonnenen Issues',
     'DUnitX-Testmethode zur Klasse unter Test (Atlas)',
     'Klasse unter Test',
     'Name des Tests',
     'Feld und Eigenschaft, Feld nach der Namensregel des Projekts (Atlas)',
     'Name der Eigenschaft',
     'Typ',
     'Feld nach der Namensregel'),
    ('TODO with the issue in progress (Atlas)',
     'Number of the issue in progress',
     'Title of the issue in progress',
     'DUnitX test method for the class under test (Atlas)',
     'Class under test',
     'Name of the test',
     'Field and property, field named after the project''s naming rule (Atlas)',
     'Name of the property',
     'Type',
     'Field named after the naming rule'));

  cHead =
    '<?xml version="1.0" encoding="utf-8" ?>'#13#10 +
    '<codetemplate xmlns="http://schemas.borland.com/Delphi/2005/codetemplates" version="1.0.0">'#13#10;
  cTail =
    '</codetemplate>'#13#10;
  cAuthor = 'Atlas';
  /// <summary>Kopf einer Vorlage mit ihrem Namen; invoke="manual": nur über Kürzel und Strg+J, nicht beim Tippen.
  /// </summary>
  cTemplateHead = '  <template name="%s" invoke="manual">'#13#10;

type
  /// <summary>Platzhalter einer mitgelieferten Vorlage.</summary>
  TBuiltinPoint = record
    Shortcut: string;
    Name: string;
    Text: string;
    Hint: TBuiltinText;
    Editable: Boolean;
  end;

  /// <summary>Mitgelieferte Vorlage ohne Platzhalter.</summary>
  TBuiltinTemplate = record
    Shortcut: string;
    Description: TBuiltinText;
    Script: string;
    Execution: string;
    Code: string;
  end;

const
  cTemplates: array[0..2] of TBuiltinTemplate = (
    (Shortcut: 'atodo'; Description: TBuiltinText.TodoDescription;
     Script: 'issue := atlas.issue; issueTitle := atlas.issueTitle'; Execution: 'onenter="true"';
     Code: '// TODO #|issue|: |issueTitle| |end|'),
    (Shortcut: 'atest'; Description: TBuiltinText.TestDescription;
     Script: 'tested := atlas.testedClass'; Execution: 'onenter="true"';
     Code: '/// <summary>|tested|: |end|</summary>'#13#10'[Test]'#13#10'procedure |name|;'),
    (Shortcut: 'afield'; Description: TBuiltinText.FieldDescription;
     Script: 'field := atlas.prefix(field, atlas.point(name))'; Execution: 'onenter="true" onleave="true"';
     Code: '|field|: |type|;'#13#10'property |name|: |type| read |field| write |field|;|end|'));

  cPoints: array[0..6] of TBuiltinPoint = (
    (Shortcut: 'atodo'; Name: 'issue'; Text: ''; Hint: TBuiltinText.IssueHint; Editable: True),
    (Shortcut: 'atodo'; Name: 'issueTitle'; Text: ''; Hint: TBuiltinText.IssueTitleHint; Editable: True),
    (Shortcut: 'atest'; Name: 'tested'; Text: 'TKlasse'; Hint: TBuiltinText.TestedHint; Editable: True),
    (Shortcut: 'atest'; Name: 'name'; Text: 'Verhalten'; Hint: TBuiltinText.TestNameHint; Editable: True),
    (Shortcut: 'afield'; Name: 'name'; Text: 'Value'; Hint: TBuiltinText.PropertyNameHint; Editable: True),
    (Shortcut: 'afield'; Name: 'type'; Text: 'string'; Hint: TBuiltinText.TypeHint; Editable: True),
    (Shortcut: 'afield'; Name: 'field'; Text: 'FValue'; Hint: TBuiltinText.FieldHint; Editable: False));

function Point(const AName, AText, AHint: string; AEditable: Boolean): string;
begin
  Result := '    <point name="' + AName + '"';
  if not AEditable then
  begin
    Result := Result + ' editable="false"';
  end;
  Result := Result + '>'#13#10 +
    '      <text>' + TAtlasTemplateBuiltins.Escaped(AText) + '</text>'#13#10 +
    '      <hint>' + TAtlasTemplateBuiltins.Escaped(AHint) + '</hint>'#13#10 +
    '    </point>'#13#10;
end;

function Template(const AName, ADescription, APoints, AScript, AExecution, ACode: string): string;
begin
  Result := cHead +
    Format(cTemplateHead, [AName]) +
    '    <description>' + TAtlasTemplateBuiltins.Escaped(ADescription) + '</description>'#13#10 +
    '    <author>' + cAuthor + '</author>'#13#10 +
    APoints +
    '    <script language="' + TAtlasTemplateBuiltins.cLanguage + '" ' + AExecution + '>' +
    TAtlasTemplateBuiltins.Escaped(AScript) + '</script>'#13#10 +
    '    <code language="Delphi" context="any" delimiter="|"><![CDATA[' + ACode + ']]></code>'#13#10 +
    '  </template>'#13#10 +
    cTail;
end;

function MakeFile(const AShortcut, AXml: string): TAtlasTemplateFile;
begin
  Result.Shortcut := AShortcut;
  Result.FileName := TAtlasTemplateBuiltins.cFilePrefix + AShortcut + '.xml';
  Result.Xml := AXml;
end;

{ TAtlasTemplateBuiltins }

class function TAtlasTemplateBuiltins.Escaped(const AText: string): string;
begin
  Result := AText.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;').Replace('"', '&quot;');
end;

class function TAtlasTemplateBuiltins.Shortcuts: TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(cTemplates));
  for mIndex := 0 to High(cTemplates) do
  begin
    Result[mIndex] := cTemplates[mIndex].Shortcut;
  end;
end;

class function TAtlasTemplateBuiltins.UsesAtlas(const AScriptLanguages: TArray<string>): Boolean;
var
  mLanguage: string;
begin
  Result := False;
  for mLanguage in AScriptLanguages do
  begin
    Result := Result or SameText(Trim(mLanguage), cLanguage);
  end;
end;

class function TAtlasTemplateBuiltins.All(const ALanguage: string): TArray<TAtlasTemplateFile>;
var
  mLanguage: TAtlasLanguage;
  mIndex: Integer;
  mTemplate: TBuiltinTemplate;
  mPoint: TBuiltinPoint;
  mPoints: TStringBuilder;
begin
  mLanguage := TAtlasLanguage.English;
  if SameText(ALanguage, 'de') then
  begin
    mLanguage := TAtlasLanguage.German;
  end;
  Result := nil;
  SetLength(Result, Length(cTemplates));
  for mIndex := 0 to High(cTemplates) do
  begin
    mTemplate := cTemplates[mIndex];
    mPoints := TStringBuilder.Create;
    try
      for mPoint in cPoints do
      begin
        if mPoint.Shortcut = mTemplate.Shortcut then
        begin
          mPoints.Append(Point(mPoint.Name, mPoint.Text, cTexts[mLanguage, mPoint.Hint], mPoint.Editable));
        end;
      end;
      Result[mIndex] := MakeFile(mTemplate.Shortcut, Template(mTemplate.Shortcut,
        cTexts[mLanguage, mTemplate.Description], mPoints.ToString, mTemplate.Script, mTemplate.Execution,
        mTemplate.Code));
    finally
      mPoints.Free;
    end;
  end;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.Editor.Templates.Builtins', cTexts[TAtlasLanguage.German],
    cTexts[TAtlasLanguage.English]);

end.
