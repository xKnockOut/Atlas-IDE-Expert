/// <summary>Fassade für XMLDoc: zerlegt ///-Dokumentation nach Abschnitten für Hover, Parameter-Hint und
/// Vervollständigung.</summary>
/// <remarks>
/// ///-Dokumentation (XMLDoc) nach Abschnitten zerlegen (#405, #427, #654).
///
/// Einziger Parser für XMLDoc: Hover, Parameter-Hint und das Detailpanel der
/// Vervollständigung nutzen ihn. Ein Abschnitt (summary, param, typeparam,
/// returns, value, exception, remarks, example, seealso) besteht aus
/// Teilstücken (TXmlDocRun): Text, Code, Verweis (cref), Link (href),
/// Parameterverweis, Schlüsselwort, Zeilenumbruch, Absatz, Codeblock,
/// Listenpunkt und Tabellenspalte; Text trägt fett und kursiv als Stil.
///
/// Fehlertolerant: Unbekannte Tags behalten ihren inneren Text, nicht
/// geschlossene Tags enden am nächsten Abschnitt bzw. am Kommentarende, ein
/// "&lt;" ohne Tag bleibt Text. Typargumente direkt hinter einem Bezeichner
/// (TList&lt;T&gt;, TDictionary&lt;string, TList&lt;Integer&gt;&gt;) sind Text, kein Tag; die
/// Regel xmldoc-mismatch liest sie genauso. Text geht nie verloren; Text
/// außerhalb von Abschnitten zählt zur Zusammenfassung.
///
/// Zeilenumbrüche im Kommentar sind Fließtext; Einrückung und Zeilen bleiben
/// nur in &lt;code&gt; erhalten. &lt;inheritdoc/&gt; setzt InheritDoc; die Doku des
/// Vorfahren löst der Server auf (Lsp.Internals.Documentation).
///
/// Teile: Typen und reine Hilfen in Atlas.Common.Pascal.Internals.XmlDoc.Shared, Zerlegen in Atlas.Common.Pascal.Internals.XmlDoc.Parser,
/// Ausgabe als Klartext und Markdown in Atlas.Common.Pascal.Internals.XmlDoc.Text, PasDoc-Reste in
/// Atlas.Common.Pascal.Internals.XmlDoc.PasDoc. Die Teile binden nur Shared ein, nie die Fassade (#3901).</remarks>
unit Atlas.Common.Pascal.XmlDoc;

interface

uses
  System.SysUtils,
  Atlas.Common.Pascal.Internals.XmlDoc.Shared;

{$SCOPEDENUMS ON}

type
  // Typen stehen in Atlas.Common.Pascal.Internals.XmlDoc.Shared; hier für Aufrufer erreichbar.
  TXmlDocRunKind = Atlas.Common.Pascal.Internals.XmlDoc.Shared.TXmlDocRunKind;
  TXmlDocStyle = Atlas.Common.Pascal.Internals.XmlDoc.Shared.TXmlDocStyle;
  TXmlDocRun = Atlas.Common.Pascal.Internals.XmlDoc.Shared.TXmlDocRun;
  TXmlDocRuns = Atlas.Common.Pascal.Internals.XmlDoc.Shared.TXmlDocRuns;
  TXmlDocSectionKind = Atlas.Common.Pascal.Internals.XmlDoc.Shared.TXmlDocSectionKind;
  TXmlDocSection = Atlas.Common.Pascal.Internals.XmlDoc.Shared.TXmlDocSection;
  TXmlDocEntry = Atlas.Common.Pascal.Internals.XmlDoc.Shared.TXmlDocEntry;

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
    /// <summary>Keine Abschnitte?</summary>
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
    /// <summary>Zeile (ab 0) des Unit-Kopfs "unit Name;": davor nur Leerzeilen, Kommentare (auch Direktiven in
    /// geschweiften Klammern) und ein BOM. -1, wenn der Kopf fehlt oder program, library bzw. package lautet
    /// (#4023).</summary>
    class function UnitHeaderLine(const ALines: TArray<string>): Integer; static;
    /// <summary>Text des ///-Blocks direkt über dem Unit-Kopf wie CommentAbove, ein BOM davor zählt nicht; '' ohne
    /// Block oder ohne Unit-Kopf (#4023).</summary>
    class function UnitDoc(const ALines: TArray<string>): string; static;
    /// <summary>Innere Tags zu Text, Leerraum zusammengefasst; Absätze bleiben als #10.</summary>
    class function CleanText(const AText: string): string; static;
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
    /// <summary>Teilstücke als Klartext, Absätze und Listenpunkte als eigene Zeilen (XmlDocRunsText).</summary>
    class function RunsText(const ARuns: TXmlDocRuns): string; static;
    /// <summary>Teilstücke als Markdown.</summary>
    class function RunsMarkdown(const ARuns: TXmlDocRuns): string; static;
    /// <summary>Name für JSON und Tests (summary, param …).</summary>
    class function SectionName(AKind: TXmlDocSectionKind): string; static;
    /// <summary>Art des Abschnitts zum Tag-Namen AName; False bei anderen Namen (XmlDocTryParseSectionName).</summary>
    class function TryParseSectionName(const AName: string; out AKind: TXmlDocSectionKind): Boolean; static;
    /// <summary>Name für JSON und Tests (text, code, ref …).</summary>
    class function RunKindName(AKind: TXmlDocRunKind): string; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Common.Pascal.Internals.XmlDoc.Parser,
  Atlas.Common.Pascal.Internals.XmlDoc.PasDoc,
  Atlas.Common.Pascal.Internals.XmlDoc.Text;

const
  cRunKindNames: array[TXmlDocRunKind] of string = ('text', 'code', 'ref', 'link', 'paramref', 'keyword', 'br',
    'para', 'codeblock', 'bullet', 'cell');

{ TXmlDoc }

procedure FillPlainFields(var ADoc: TXmlDoc);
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
begin
  Result := XmlDocSectionIndex(Sections, AKind, AName);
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
  FillPlainFields(Result);
end;

function TXmlDoc.ToPlainText: string;
begin
  Result := ToPlainText(True);
end;

function TXmlDoc.ToMarkdown: string;
begin
  Result := ToMarkdown(True);
end;

class function TXmlDoc.Parse(const AXml: string): TXmlDoc;
var
  mParser: TXmlDocParser;
  mParsed: TXmlDocParsed;
begin
  Result := Default(TXmlDoc);
  mParser := TXmlDocParser.Create;
  try
    mParsed := mParser.Parse(StringReplace(AXml, #13, '', [rfReplaceAll]));
  finally
    mParser.Free;
  end;
  Result.Sections := mParsed.Sections;
  Result.InheritDoc := mParsed.InheritDoc;
  Result.InheritCref := mParsed.InheritCref;
  FillPlainFields(Result);
  Result.BodyFile := '';
  Result.BodyLine := -1;
end;

class function TXmlDoc.CommentAbove(const ALines: TArray<string>; ALine: Integer): string;
var
  mIndex: Integer;
  mLine, mPasDoc: string;
begin
  Result := '';
  mIndex := ALine - 1;
  while (mIndex >= 0) and (mIndex <= High(ALines)) do
  begin
    mLine := Trim(ALines[mIndex]);
    if StartsStr('///', mLine) then
    begin
      // Nur das Kommentarzeichen weg: Einrückung danach zählt in <code>.
      mLine := Copy(TrimLeft(ALines[mIndex]), 4, MaxInt);
      if Result = '' then
      begin
        Result := mLine;
      end
      else
      begin
        Result := mLine + #10 + Result;
      end;
    end
    else if PasDocXml(mLine, mPasDoc) then
    begin
      // Rest aus PasDoc-Zeiten: // @author(X) zwischen Doku und Deklaration zählt als Doku.
      if Result = '' then
      begin
        Result := ' ' + mPasDoc;
      end
      else
      begin
        Result := ' ' + mPasDoc + #10 + Result;
      end;
    end
    else if not StartsStr('[', mLine) then
    begin
      Break;
    end;
    Dec(mIndex);
  end;
end;

type
  /// <summary>Offener Blockkommentar am Zeilenende: keiner, { } oder (* *).</summary>
  TUnitHeadComment = (None, Brace, Paren);

function WithoutBom(const ALine: string): string;
begin
  Result := ALine;
  if (Result <> '') and (Result[1] = #$FEFF) then
  begin
    Delete(Result, 1, 1);
  end;
end;

/// <summary>Code von ALine ohne Kommentare; AState trägt einen offenen Blockkommentar in die nächste Zeile.
/// </summary>
function CodeOutsideComments(const ALine: string; var AState: TUnitHeadComment): string;
var
  mIndex: Integer;
begin
  Result := '';
  mIndex := 1;
  while mIndex <= Length(ALine) do
  begin
    if AState = TUnitHeadComment.Brace then
    begin
      if ALine[mIndex] = '}' then
      begin
        AState := TUnitHeadComment.None;
      end;
    end
    else if AState = TUnitHeadComment.Paren then
    begin
      if Copy(ALine, mIndex, 2) = '*)' then
      begin
        AState := TUnitHeadComment.None;
        Inc(mIndex);
      end;
    end
    else if ALine[mIndex] = '{' then
    begin
      AState := TUnitHeadComment.Brace;
    end
    else if Copy(ALine, mIndex, 2) = '(*' then
    begin
      AState := TUnitHeadComment.Paren;
      Inc(mIndex);
    end
    else if Copy(ALine, mIndex, 2) = '//' then
    begin
      Break;
    end
    else
    begin
      Result := Result + ALine[mIndex];
    end;
    Inc(mIndex);
  end;
end;

/// <summary>Beginnt ACode mit dem Schlüsselwort unit (nicht "units", nicht program)?</summary>
function StartsWithUnit(const ACode: string): Boolean;
begin
  Result := SameText(Copy(ACode, 1, 4), 'unit') and ((Length(ACode) = 4) or CharInSet(ACode[5], [' ', #9]));
end;

class function TXmlDoc.UnitHeaderLine(const ALines: TArray<string>): Integer;
var
  mIndex: Integer;
  mState: TUnitHeadComment;
  mCode: string;
begin
  mState := TUnitHeadComment.None;
  for mIndex := 0 to High(ALines) do
  begin
    mCode := Trim(CodeOutsideComments(WithoutBom(ALines[mIndex]), mState));
    if mCode <> '' then
    begin
      if StartsWithUnit(mCode) then
      begin
        Exit(mIndex);
      end;
      Exit(-1);
    end;
  end;
  Result := -1;
end;

class function TXmlDoc.UnitDoc(const ALines: TArray<string>): string;
var
  mLine: Integer;
  mLines: TArray<string>;
begin
  mLine := UnitHeaderLine(ALines);
  if mLine < 0 then
  begin
    Exit('');
  end;
  // Kopie nur der Zeilen bis zum Kopf, ohne BOM in der ersten: CommentAbove erkennt "///" sonst nicht.
  mLines := Copy(ALines, 0, mLine + 1);
  mLines[0] := WithoutBom(mLines[0]);
  Result := CommentAbove(mLines, mLine);
end;

class function TXmlDoc.CleanText(const AText: string): string;
begin
  Result := Parse(AText).Summary;
end;




function TXmlDoc.ToPlainText(AWithParams: Boolean): string;
begin
  Result := XmlDocPlainText(Sections, AWithParams);
end;

function TXmlDoc.ToMarkdown(AWithParams: Boolean): string;
begin
  Result := XmlDocMarkdown(Sections, AWithParams);
end;

class function TXmlDoc.RunsText(const ARuns: TXmlDocRuns): string;
begin
  Result := Atlas.Common.Pascal.Internals.XmlDoc.Shared.XmlDocRunsText(ARuns);
end;

class function TXmlDoc.RunsMarkdown(const ARuns: TXmlDocRuns): string;
begin
  Result := XmlDocRunsMarkdown(ARuns);
end;



class function TXmlDoc.TypeArgumentsStop(const AXml: string; AIndex: Integer): Integer;
begin
  Result := XmlDocTypeArgumentsStop(AXml, AIndex);
end;

class function TXmlDoc.NormalizeCref(const ACref: string): string;
begin
  Result := XmlDocNormalizeCref(ACref);
end;

class function TXmlDoc.IsDocTag(const AName: string): Boolean;
begin
  Result := XmlDocIsDocTag(AName);
end;

class function TXmlDoc.TryParseSectionName(const AName: string; out AKind: TXmlDocSectionKind): Boolean;
begin
  Result := XmlDocTryParseSectionName(AName, AKind);
end;

class function TXmlDoc.SectionName(AKind: TXmlDocSectionKind): string;
begin
  Result := XmlDocSectionName(AKind);
end;

class function TXmlDoc.RunKindName(AKind: TXmlDocRunKind): string;
begin
  Result := cRunKindNames[AKind];
end;

end.
