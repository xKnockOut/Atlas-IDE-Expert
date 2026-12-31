/// <summary>Gemeinsame Typen und Hilfen von XmlDoc, Parser und Text: Teilstücke, Abschnitte und Klartext.</summary>
/// <remarks>
/// Gemeinsames von Atlas.Common.Pascal.XmlDoc und ihren Teilen Parser und Text (#3901): Teilstücke, Abschnitte,
/// das Ergebnis des Zerlegens und reine Hilfen (cref, Abschnittsnamen, Typargumente, Klartext der Teilstücke).
/// Bindet weder die Fassade noch Teile ein; TXmlDoc selbst steht in der Fassade.</remarks>
unit Atlas.Common.Pascal.Internals.XmlDoc.Shared;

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
    /// <summary>Teilstück der Art AKind mit Text, Stilen, Ziel (cref oder URL, '' ohne) und Listenebene
    /// ALevel.</summary>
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

  /// <summary>Ergebnis des Zerlegens (TXmlDocParser): Abschnitte und &lt;inheritdoc/&gt;; TXmlDoc.Parse ergänzt
  /// die übrigen Felder.</summary>
  TXmlDocParsed = record
    Sections: TArray<TXmlDocSection>;
    InheritDoc: Boolean;
    InheritCref: string;
  end;

/// <summary>Teilstücke als Klartext, Absätze und Listenpunkte als eigene Zeilen.</summary>
function XmlDocRunsText(const ARuns: TXmlDocRuns): string;
/// <summary>Index des ersten Abschnitts AKind in ASections (bei Name gleich AName, '' = beliebig); -1 ohne.</summary>
function XmlDocSectionIndex(const ASections: TArray<TXmlDocSection>; AKind: TXmlDocSectionKind;
  const AName: string): Integer;
/// <summary>Siehe TXmlDoc.TypeArgumentsStop.</summary>
function XmlDocTypeArgumentsStop(const AXml: string; AIndex: Integer): Integer;
/// <summary>cref ohne Präfix "T:", "M:" usw., {T} als &lt;T&gt;.</summary>
function XmlDocNormalizeCref(const ACref: string): string;
/// <summary>Ist AName ein Tag der XML-Dokumentation? Groß-/Kleinschreibung zählt nicht.</summary>
function XmlDocIsDocTag(const AName: string): Boolean;
/// <summary>Name für JSON und Tests (summary, param …).</summary>
function XmlDocSectionName(AKind: TXmlDocSectionKind): string;
/// <summary>Art des Abschnitts zum Tag-Namen AName (summary, param …, ohne Beachtung der Groß-/Kleinschreibung); False
/// bei anderen Namen.</summary>
function XmlDocTryParseSectionName(const AName: string; out AKind: TXmlDocSectionKind): Boolean;

implementation

uses
  System.Math,
  System.StrUtils,
  Atlas.Text.Chars;

const
  cSectionNames: array[TXmlDocSectionKind] of string = ('summary', 'param', 'typeparam', 'returns', 'value',
    'exception', 'remarks', 'example', 'seealso', 'implementationNote');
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

{ Hilfen }

function XmlDocSectionIndex(const ASections: TArray<TXmlDocSection>; AKind: TXmlDocSectionKind;
  const AName: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ASections) do
  begin
    if (ASections[mIndex].Kind = AKind) and ((AName = '') or SameText(ASections[mIndex].Name, AName)) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function XmlDocTypeArgumentsStop(const AXml: string; AIndex: Integer): Integer;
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
  else if IsPlainName(mName) and (XmlDocIsDocTag(mName) or (PosEx('</' + mName + '>', AXml, Result) > 0)) then
  begin
    Result := 0;
  end;
end;

function XmlDocNormalizeCref(const ACref: string): string;
begin
  Result := Trim(ACref);
  // Präfix der .NET-Konvention: T: Typ, M: Methode, P: Property, F: Feld, E: Ereignis …
  if (Length(Result) > 2) and (Result[2] = ':') and CharInSet(Result[1], ['A'..'Z', 'a'..'z']) then
  begin
    Result := Copy(Result, 3, MaxInt);
  end;
  Result := StringReplace(StringReplace(Result, '{', '<', [rfReplaceAll]), '}', '>', [rfReplaceAll]);
end;

function XmlDocIsDocTag(const AName: string): Boolean;
begin
  Result := IndexText(AName, cDocTags) >= 0;
end;

function XmlDocSectionName(AKind: TXmlDocSectionKind): string;
begin
  Result := cSectionNames[AKind];
end;

function XmlDocTryParseSectionName(const AName: string; out AKind: TXmlDocSectionKind): Boolean;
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

end.
