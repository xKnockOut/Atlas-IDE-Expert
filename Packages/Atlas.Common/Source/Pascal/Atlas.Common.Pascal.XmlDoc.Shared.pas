unit Atlas.Common.Pascal.XmlDoc.Shared;

// Gemeinsames von Atlas.Common.Pascal.XmlDoc und ihren Teilen (Parser, Text), ohne Rückweg zur Fassade (#3901):
// Teilstücke, Abschnitte und TXmlDoc. Was Zerlegen (Parser), Ausgabe (Text) oder PasDoc braucht, rufen
// Parse, CommentAbove, ToPlainText, ToMarkdown und RunsMarkdown über Zeiger, die die Fassade beim Start setzt.

interface

uses
  System.SysUtils;

{$SCOPEDENUMS ON}

type
  /// <summary>Art eines Teilstücks. Text, Code, Ref, Link, ParamRef und Keyword tragen Text;
  /// LineBreak, Paragraph und Cell trennen; CodeBlock trägt Zeilen mit #10; Bullet beginnt einen
  /// Listenpunkt (Text "•", "1." bzw. '' bei Tabellenzeilen und Kopfzeilen).</summary>
  TXmlDocRunKind = (Text, Code, Ref, Link, ParamRef, Keyword, LineBreak, Paragraph, CodeBlock, Bullet, Cell);
  TXmlDocStyle = (Bold, Italic);
  TXmlDocStyles = set of TXmlDocStyle;

  TXmlDocRun = record
    Kind: TXmlDocRunKind;
    Text: string;
    /// <summary>Ref: Ziel aus cref ohne Präfix (T:, M: …), Generics als &lt;T&gt;; Link: URL.</summary>
    Target: string;
    Styles: TXmlDocStyles;
    /// <summary>Bullet: Listenebene ab 1.</summary>
    Level: Integer;
    class function Create(AKind: TXmlDocRunKind; const AText: string; AStyles: TXmlDocStyles;
      const ATarget: string; ALevel: Integer): TXmlDocRun; overload; static;
    /// <summary>Wie oben mit ALevel = 0.</summary>
    class function Create(AKind: TXmlDocRunKind; const AText: string; AStyles: TXmlDocStyles;
      const ATarget: string): TXmlDocRun; overload; static;
    /// <summary>Wie oben ohne Ziel (ATarget = '', ALevel = 0).</summary>
    class function Create(AKind: TXmlDocRunKind; const AText: string; AStyles: TXmlDocStyles): TXmlDocRun;
      overload; static;
    /// <summary>Wie oben ohne Auszeichnung (AStyles = [], ATarget = '', ALevel = 0).</summary>
    class function Create(AKind: TXmlDocRunKind; const AText: string): TXmlDocRun; overload; static;
  end;

  TXmlDocRuns = TArray<TXmlDocRun>;

  /// <summary>Abschnitte in der Reihenfolge der Anzeige. ImplementationNote ist kein Tag: Er trägt die
  /// Doku über dem Methodenrumpf (#2426) und kommt nur aus WithImplementationNote.</summary>
  TXmlDocSectionKind = (Summary, Param, TypeParam, Returns, Value, Exception, Remarks, Example, SeeAlso,
    ImplementationNote);

  TXmlDocSection = record
    Kind: TXmlDocSectionKind;
    /// <summary>Parameter- bzw. Typparametername; bei Exceptions die Klasse (wie Ref.Target).</summary>
    Name: string;
    Runs: TXmlDocRuns;
    /// <summary>Inhalt als Klartext, Absätze und Listenpunkte als eigene Zeilen.</summary>
    function Text: string;
  end;

  TXmlDocEntry = record
    /// <summary>Parametername bzw. Exception-Klasse.</summary>
    Name: string;
    Text: string;
  end;

  TXmlDoc = record
    /// <summary>Abschnitte nach TXmlDocSectionKind sortiert, gleiche Art in Kommentarreihenfolge.</summary>
    Sections: TArray<TXmlDocSection>;
    /// <summary>&lt;inheritdoc/&gt; im Kommentar; InheritCref ist dessen cref (ohne Präfix) oder ''.</summary>
    InheritDoc: Boolean;
    InheritCref: string;
    /// <summary>Klartext der Abschnitte (Kurzform und ältere Aufrufer).</summary>
    Summary: string;
    Returns: string;
    Remarks: string;
    Params: TArray<TXmlDocEntry>;
    Exceptions: TArray<TXmlDocEntry>;
    /// <summary>Datei, in der die Doku über dem Methodenrumpf steht (Hover öffnet sie dort); '' sonst.</summary>
    BodyFile: string;
    /// <summary>Zeile (0-basiert) der Doku über dem Rumpf in BodyFile; -1 = Doku nicht vom Rumpf.</summary>
    BodyLine: Integer;
    function IsEmpty: Boolean;
    /// <summary>Hängt die Doku ANote vom Rumpf als Abschnitt ImplementationNote an: dessen Zusammenfassung,
    /// ohne sie die Runs aller Abschnitte. Eine leere ANote lässt die Doku unverändert.</summary>
    function WithImplementationNote(const ANote: TXmlDoc): TXmlDoc;
    /// <summary>Index des ersten Abschnitts AKind (bei Name gleich AName); -1 ohne.</summary>
    function IndexOf(AKind: TXmlDocSectionKind; const AName: string): Integer; overload;
    /// <summary>Wie oben ohne Namen (AName = '').</summary>
    function IndexOf(AKind: TXmlDocSectionKind): Integer; overload;
    /// <summary>Ergänzt fehlende Abschnitte aus ABase (inheritdoc): eigene Abschnitte gehen vor,
    /// Parameter und Exceptions je Name.</summary>
    function Inherit(const ABase: TXmlDoc): TXmlDoc;
    /// <summary>cref ohne Präfix "T:", "M:" usw., {T} als &lt;T&gt;.</summary>
    class function NormalizeCref(const ACref: string): string; static;
    /// <summary>Ist AName ein Tag der XML-Dokumentation (summary, param, c, see …)? Groß-/Kleinschreibung zählt
    /// nicht.</summary>
    class function IsDocTag(const AName: string): Boolean; static;
    /// <summary>Beginnt am "&lt;" an AIndex die Typargumentliste eines generischen Typs direkt hinter einem
    /// Bezeichner (TList&lt;T&gt;, TDictionary&lt;string, TList&lt;Integer&gt;&gt;, offen IList&lt;&gt;)? Dann das
    /// Zeichen hinter dem schließenden "&gt;", sonst 0. Keine Typargumente sind: ein einzelner Name, der ein Tag
    /// der XML-Dokumentation ist oder später mit "&lt;/Name&gt;" geschlossen wird (Text&lt;b&gt;fett&lt;/b&gt;),
    /// und eine Liste, an der gleich ein Bezeichner oder eine Zahl hängt (Wert&lt;&gt;nil).</summary>
    class function TypeArgumentsStop(const AXml: string; AIndex: Integer): Integer; static;
    /// <summary>Ganzer Kommentar als Klartext; AWithParams = False lässt die Parameter weg (Parameter-Hint).</summary>
    function ToPlainText(AWithParams: Boolean): string; overload;
    /// <summary>Wie oben mit AWithParams = True.</summary>
    function ToPlainText: string; overload;
    /// <summary>Ganzer Kommentar als Markdown (Hover für andere Clients).</summary>
    function ToMarkdown(AWithParams: Boolean): string; overload;
    /// <summary>Wie oben mit AWithParams = True.</summary>
    function ToMarkdown: string; overload;
    /// <summary>Zerlegt den XML-Text eines ///-Kommentars (ohne die ///).</summary>
    class function Parse(const AXml: string): TXmlDoc; static;
    /// <summary>Text der ///-Zeilen direkt über ALine (0-basiert), ohne ///; Attribute ([...])
    /// dazwischen werden übersprungen. PasDoc-Reste (// @param, @returns, @raises, @seealso, @author …) in
    /// diesem Block werden als XMLDoc-Tags übernommen.</summary>
    class function CommentAbove(const ALines: TArray<string>; ALine: Integer): string; static;
    /// <summary>Innere Tags zu Text, Leerraum zusammengefasst; Absätze bleiben als #10.</summary>
    class function CleanText(const AText: string): string; static;
    class function RunsMarkdown(const ARuns: TXmlDocRuns): string; static;
    class function RunsText(const ARuns: TXmlDocRuns): string; static;
    /// <summary>Name für JSON und Tests (summary, param …).</summary>
    class function SectionName(AKind: TXmlDocSectionKind): string; static;
    class function TryParseSectionName(const AName: string; out AKind: TXmlDocSectionKind): Boolean; static;
    /// <summary>Name für JSON und Tests (text, code, ref …).</summary>
    class function RunKindName(AKind: TXmlDocRunKind): string; static;
  end;

type
  TXmlDocParseFunc = function(const AXml: string): TXmlDoc;
  TXmlDocCommentAboveFunc = function(const ALines: TArray<string>; ALine: Integer): string;
  TXmlDocRenderFunc = function(const ADoc: TXmlDoc; AWithParams: Boolean): string;
  TXmlDocRunsFunc = function(const ARuns: TXmlDocRuns): string;

var
  // Gesetzt von Atlas.Common.Pascal.XmlDoc (initialization); dort stehen Zerlegen und Ausgabe.
  XmlDocParseHook: TXmlDocParseFunc;
  XmlDocCommentAboveHook: TXmlDocCommentAboveFunc;
  XmlDocPlainTextHook: TXmlDocRenderFunc;
  XmlDocMarkdownHook: TXmlDocRenderFunc;
  XmlDocRunsMarkdownHook: TXmlDocRunsFunc;

/// <summary>Teilstücke als Klartext, Absätze und Listenpunkte als eigene Zeilen.</summary>
function XmlDocRunsText(const ARuns: TXmlDocRuns): string;
/// <summary>Setzt Summary, Returns, Remarks, Params und Exceptions aus den Abschnitten.</summary>
procedure XmlDocFillPlainFields(var ADoc: TXmlDoc);

implementation

uses
  System.Math,
  System.StrUtils,
  Atlas.Text.Chars;

const
  cSectionNames: array[TXmlDocSectionKind] of string = ('summary', 'param', 'typeparam', 'returns', 'value',
    'exception', 'remarks', 'example', 'seealso', 'implementationNote');
  cRunKindNames: array[TXmlDocRunKind] of string = ('text', 'code', 'ref', 'link', 'paramref', 'keyword', 'br',
    'para', 'codeblock', 'bullet', 'cell');
  // Tags der XML-Dokumentation (auch für xmldoc-mismatch): Ein einzelner solcher Name in "<…>" ist kein
  // Typargument.
  cDocTags: array[0..27] of string = ('summary', 'param', 'typeparam', 'returns', 'value', 'exception', 'remarks',
    'example', 'seealso', 'see', 'para', 'c', 'code', 'b', 'i', 'u', 'list', 'item', 'term', 'description',
    'listheader', 'paramref', 'typeparamref', 'inheritdoc', 'br', 'permission', 'include', 'note');
  // Höchste Schachtelung von Typargumenten (TList<TPair<string, TArray<Integer>>>), Schutz vor Rekursion ohne Ende.
  cMaxTypeArgumentDepth = 16;

/// <summary>Leerzeichen und Tabulatoren ab AIndex überspringen.</summary>
function SkipBlanks(const AXml: string; AIndex: Integer): Integer;
begin
  Result := AIndex;
  while (Result <= Length(AXml)) and CharInSet(AXml[Result], [' ', #9]) do
  begin
    Inc(Result);
  end;
end;

/// <summary>Bezeichner ab AIndex, auch mit Punkten (System.Classes.TList); AIndex steht danach dahinter. False,
/// wenn dort keiner beginnt.</summary>
function SkipQualifiedName(const AXml: string; var AIndex: Integer): Boolean;
var
  mMore: Boolean;
begin
  Result := (AIndex <= Length(AXml)) and TTextChars.IsIdentStart(AXml[AIndex]);
  mMore := Result;
  while mMore do
  begin
    while (AIndex <= Length(AXml)) and TTextChars.IsIdentChar(AXml[AIndex]) do
    begin
      Inc(AIndex);
    end;
    mMore := (AIndex < Length(AXml)) and (AXml[AIndex] = '.') and TTextChars.IsIdentStart(AXml[AIndex + 1]);
    if mMore then
    begin
      Inc(AIndex);
    end;
  end;
end;

/// <summary>Typargumente ab dem "&lt;" an AIndex: Typen (selbst wieder mit Typargumenten), durch Kommas getrennt.
/// Zeichen hinter dem passenden "&gt;", sonst 0.</summary>
function TypeArgumentsEnd(const AXml: string; AIndex, ADepth: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  if ADepth > cMaxTypeArgumentDepth then
  begin
    Exit;
  end;
  // Offener Typ ohne Argumente: IList<>.
  if (AIndex < Length(AXml)) and (AXml[AIndex + 1] = '>') then
  begin
    Exit(AIndex + 2);
  end;
  mIndex := AIndex;
  repeat
    mIndex := SkipBlanks(AXml, mIndex + 1);
    if not SkipQualifiedName(AXml, mIndex) then
    begin
      Exit;
    end;
    if (mIndex <= Length(AXml)) and (AXml[mIndex] = '<') then
    begin
      mIndex := TypeArgumentsEnd(AXml, mIndex, ADepth + 1);
      if mIndex = 0 then
      begin
        Exit;
      end;
    end;
    mIndex := SkipBlanks(AXml, mIndex);
  until (mIndex > Length(AXml)) or (AXml[mIndex] <> ',');
  if (mIndex <= Length(AXml)) and (AXml[mIndex] = '>') then
  begin
    Result := mIndex + 1;
  end;
end;

/// <summary>Ist AText ein einzelner Name ohne Punkt, Komma und Typargumente?</summary>
function IsPlainName(const AText: string): Boolean;
var
  mIndex: Integer;
begin
  Result := (AText <> '') and TTextChars.IsIdentStart(AText[1]);
  for mIndex := 2 to Length(AText) do
  begin
    Result := Result and TTextChars.IsIdentChar(AText[mIndex]);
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

{ TXmlDocRun }

class function TXmlDocRun.Create(AKind: TXmlDocRunKind; const AText: string; AStyles: TXmlDocStyles;
  const ATarget: string; ALevel: Integer): TXmlDocRun;
begin
  Result.Kind := AKind;
  Result.Text := AText;
  Result.Target := ATarget;
  Result.Styles := AStyles;
  Result.Level := ALevel;
end;

class function TXmlDocRun.Create(AKind: TXmlDocRunKind; const AText: string; AStyles: TXmlDocStyles;
  const ATarget: string): TXmlDocRun;
begin
  Result := Create(AKind, AText, AStyles, ATarget, 0);
end;

class function TXmlDocRun.Create(AKind: TXmlDocRunKind; const AText: string; AStyles: TXmlDocStyles): TXmlDocRun;
begin
  Result := Create(AKind, AText, AStyles, '', 0);
end;

class function TXmlDocRun.Create(AKind: TXmlDocRunKind; const AText: string): TXmlDocRun;
begin
  Result := Create(AKind, AText, [], '', 0);
end;

{ TXmlDocSection }

function TXmlDocSection.Text: string;
begin
  Result := XmlDocRunsText(Runs);
end;

procedure XmlDocFillPlainFields(var ADoc: TXmlDoc);
var
  mSection: TXmlDocSection;
  mEntry: TXmlDocEntry;
begin
  ADoc.Summary := '';
  ADoc.Returns := '';
  ADoc.Remarks := '';
  ADoc.Params := nil;
  ADoc.Exceptions := nil;
  for mSection in ADoc.Sections do
    case mSection.Kind of
      TXmlDocSectionKind.Summary:
        ADoc.Summary := mSection.Text;
      TXmlDocSectionKind.Returns:
        ADoc.Returns := mSection.Text;
      TXmlDocSectionKind.Remarks:
        ADoc.Remarks := mSection.Text;
      TXmlDocSectionKind.Param, TXmlDocSectionKind.Exception:
        begin
          mEntry.Name := mSection.Name;
          mEntry.Text := mSection.Text;
          if mSection.Kind = TXmlDocSectionKind.Param then
          begin
            ADoc.Params := ADoc.Params + [mEntry];
          end
          else
          begin
            ADoc.Exceptions := ADoc.Exceptions + [mEntry];
          end;
        end;
      TXmlDocSectionKind.TypeParam: ;
      TXmlDocSectionKind.Value: ;
      TXmlDocSectionKind.Example: ;
      TXmlDocSectionKind.SeeAlso: ;
      TXmlDocSectionKind.ImplementationNote: ;
    end;
end;

{ TXmlDoc }

function TXmlDoc.IsEmpty: Boolean;
begin
  Result := Length(Sections) = 0;
end;

function TXmlDoc.WithImplementationNote(const ANote: TXmlDoc): TXmlDoc;
var
  mSection: TXmlDocSection;
  mNote: TXmlDocSection;
  mIndex: Integer;
begin
  Result := Self;
  if ANote.IsEmpty then
  begin
    Exit;
  end;
  mNote := Default(TXmlDocSection);
  mNote.Kind := TXmlDocSectionKind.ImplementationNote;
  mIndex := ANote.IndexOf(TXmlDocSectionKind.Summary);
  if mIndex >= 0 then
  begin
    mNote.Runs := ANote.Sections[mIndex].Runs;
  end
  else
  begin
    for mSection in ANote.Sections do
    begin
      if Length(mNote.Runs) > 0 then
      begin
        mNote.Runs := mNote.Runs + [TXmlDocRun.Create(TXmlDocRunKind.Paragraph, '')];
      end;
      mNote.Runs := mNote.Runs + mSection.Runs;
    end;
  end;
  // Letzter Abschnitt in der Reihenfolge der Anzeige.
  Result.Sections := Result.Sections + [mNote];
end;

function TXmlDoc.IndexOf(AKind: TXmlDocSectionKind; const AName: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(Sections) do
  begin
    if (Sections[mIndex].Kind = AKind) and ((AName = '') or SameText(Sections[mIndex].Name, AName)) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TXmlDoc.IndexOf(AKind: TXmlDocSectionKind): Integer;
begin
  Result := IndexOf(AKind, '');
end;

function TXmlDoc.Inherit(const ABase: TXmlDoc): TXmlDoc;
var
  mSection: TXmlDocSection;
  mSorted: TArray<TXmlDocSection>;
  mKind: TXmlDocSectionKind;
  mNamed: Boolean;
begin
  Result := Self;
  for mSection in ABase.Sections do
  begin
    mNamed := mSection.Kind in [TXmlDocSectionKind.Param, TXmlDocSectionKind.TypeParam,
      TXmlDocSectionKind.Exception];
    if (mNamed and (Result.IndexOf(mSection.Kind, mSection.Name) < 0)) or
      (not mNamed and (Result.IndexOf(mSection.Kind) < 0)) then
    begin
      Result.Sections := Result.Sections + [mSection];
    end;
  end;
  mSorted := nil;
  for mKind := Low(TXmlDocSectionKind) to High(TXmlDocSectionKind) do
  begin
    for mSection in Result.Sections do
    begin
      if mSection.Kind = mKind then
      begin
        mSorted := mSorted + [mSection];
      end;
    end;
  end;
  Result.Sections := mSorted;
  Result.InheritDoc := False;
  Result.InheritCref := '';
  XmlDocFillPlainFields(Result);
end;

class function TXmlDoc.IsDocTag(const AName: string): Boolean;
begin
  Result := IndexText(AName, cDocTags) >= 0;
end;

class function TXmlDoc.TypeArgumentsStop(const AXml: string; AIndex: Integer): Integer;
var
  mName: string;
begin
  Result := 0;
  if (AIndex <= 1) or (AIndex > Length(AXml)) or (AXml[AIndex] <> '<') or
    not TTextChars.IsIdentChar(AXml[AIndex - 1]) then
  begin
    Exit;
  end;
  Result := TypeArgumentsEnd(AXml, AIndex, 1);
  if Result = 0 then
  begin
    Exit;
  end;
  mName := Copy(AXml, AIndex + 1, Result - AIndex - 2);
  if (Result <= Length(AXml)) and (TTextChars.IsIdentChar(AXml[Result]) or CharInSet(AXml[Result], ['''', '"'])) then
  begin
    // Vergleich wie Wert<>nil oder a<b>c: kein Typ.
    Result := 0;
  end
  else if IsPlainName(mName) and (IsDocTag(mName) or (PosEx('</' + mName + '>', AXml, Result) > 0)) then
  begin
    Result := 0;
  end;
end;

class function TXmlDoc.NormalizeCref(const ACref: string): string;
begin
  Result := Trim(ACref);
  // Präfix der .NET-Konvention: T: Typ, M: Methode, P: Property, F: Feld, E: Ereignis …
  if (Length(Result) > 2) and (Result[2] = ':') and CharInSet(Result[1], ['A'..'Z', 'a'..'z']) then
  begin
    Result := Copy(Result, 3, MaxInt);
  end;
  Result := StringReplace(StringReplace(Result, '{', '<', [rfReplaceAll]), '}', '>', [rfReplaceAll]);
end;

function TXmlDoc.ToPlainText: string;
begin
  Result := ToPlainText(True);
end;

function TXmlDoc.ToMarkdown: string;
begin
  Result := ToMarkdown(True);
end;

function TXmlDoc.ToPlainText(AWithParams: Boolean): string;
begin
  Result := XmlDocPlainTextHook(Self, AWithParams);
end;

function TXmlDoc.ToMarkdown(AWithParams: Boolean): string;
begin
  Result := XmlDocMarkdownHook(Self, AWithParams);
end;

class function TXmlDoc.Parse(const AXml: string): TXmlDoc;
begin
  Result := XmlDocParseHook(AXml);
end;

class function TXmlDoc.CommentAbove(const ALines: TArray<string>; ALine: Integer): string;
begin
  Result := XmlDocCommentAboveHook(ALines, ALine);
end;

class function TXmlDoc.CleanText(const AText: string): string;
begin
  Result := Parse(AText).Summary;
end;

class function TXmlDoc.RunsMarkdown(const ARuns: TXmlDocRuns): string;
begin
  Result := XmlDocRunsMarkdownHook(ARuns);
end;

class function TXmlDoc.RunsText(const ARuns: TXmlDocRuns): string;
begin
  Result := XmlDocRunsText(ARuns);
end;

class function TXmlDoc.SectionName(AKind: TXmlDocSectionKind): string;
begin
  Result := cSectionNames[AKind];
end;

class function TXmlDoc.TryParseSectionName(const AName: string; out AKind: TXmlDocSectionKind): Boolean;
var
  mKind: TXmlDocSectionKind;
begin
  for mKind := Low(TXmlDocSectionKind) to High(TXmlDocSectionKind) do
  begin
    if SameText(cSectionNames[mKind], AName) then
    begin
      AKind := mKind;
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TXmlDoc.RunKindName(AKind: TXmlDocRunKind): string;
begin
  Result := cRunKindNames[AKind];
end;

end.
