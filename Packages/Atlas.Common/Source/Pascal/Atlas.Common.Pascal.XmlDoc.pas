unit Atlas.Common.Pascal.XmlDoc;

// ///-Dokumentation (XMLDoc) nach Abschnitten zerlegen (#405, #427, #654).
//
// Einziger Parser für XMLDoc: Hover, Parameter-Hint und das Detailpanel der
// Vervollständigung nutzen ihn. Ein Abschnitt (summary, param, typeparam,
// returns, value, exception, remarks, example, seealso) besteht aus
// Teilstücken (TXmlDocRun): Text, Code, Verweis (cref), Link (href),
// Parameterverweis, Schlüsselwort, Zeilenumbruch, Absatz, Codeblock,
// Listenpunkt und Tabellenspalte; Text trägt fett und kursiv als Stil.
//
// Fehlertolerant: Unbekannte Tags behalten ihren inneren Text, nicht
// geschlossene Tags enden am nächsten Abschnitt bzw. am Kommentarende, ein
// "<" ohne Tag bleibt Text. Typargumente direkt hinter einem Bezeichner
// (TList<T>, TDictionary<string, TList<Integer>>) sind Text, kein Tag; die
// Regel xmldoc-mismatch liest sie genauso. Text geht nie verloren; Text
// außerhalb von Abschnitten zählt zur Zusammenfassung.
//
// Zeilenumbrüche im Kommentar sind Fließtext; Einrückung und Zeilen bleiben
// nur in <code> erhalten. <inheritdoc/> setzt InheritDoc; die Doku des
// Vorfahren löst der Server auf (Lsp.Documentation).
//
// Teile: Typen in Atlas.Common.Pascal.XmlDoc.Shared, Zerlegen in Atlas.Common.Pascal.XmlDoc.Parser, Ausgabe
// als Klartext und Markdown in Atlas.Common.Pascal.XmlDoc.Text, PasDoc-Reste in Atlas.Common.Pascal.XmlDoc.PasDoc.
// Die Fassade setzt beim Start die Zeiger, über die TXmlDoc zerlegt und ausgibt (#3901).

interface

uses
  System.SysUtils,
  Atlas.Common.Pascal.XmlDoc.Shared;

{$SCOPEDENUMS ON}

type
  // Typen stehen in Atlas.Common.Pascal.XmlDoc.Shared; hier für Aufrufer erreichbar.
  TXmlDocRunKind = Atlas.Common.Pascal.XmlDoc.Shared.TXmlDocRunKind;
  TXmlDocStyle = Atlas.Common.Pascal.XmlDoc.Shared.TXmlDocStyle;
  TXmlDocStyles = Atlas.Common.Pascal.XmlDoc.Shared.TXmlDocStyles;
  TXmlDocRun = Atlas.Common.Pascal.XmlDoc.Shared.TXmlDocRun;
  TXmlDocRuns = Atlas.Common.Pascal.XmlDoc.Shared.TXmlDocRuns;
  TXmlDocSectionKind = Atlas.Common.Pascal.XmlDoc.Shared.TXmlDocSectionKind;
  TXmlDocSection = Atlas.Common.Pascal.XmlDoc.Shared.TXmlDocSection;
  TXmlDocEntry = Atlas.Common.Pascal.XmlDoc.Shared.TXmlDocEntry;
  TXmlDoc = Atlas.Common.Pascal.XmlDoc.Shared.TXmlDoc;

implementation

uses
  System.StrUtils,
  Atlas.Common.Pascal.XmlDoc.Parser,
  Atlas.Common.Pascal.XmlDoc.PasDoc,
  Atlas.Common.Pascal.XmlDoc.Text;

// Zerlegen und Ausgabe brauchen die Teile; Atlas.Common.Pascal.XmlDoc.Shared ruft sie über die Zeiger unten.

function ParseXmlDoc(const AXml: string): TXmlDoc;
var
  mParser: TXmlDocParser;
begin
  mParser := TXmlDocParser.Create;
  try
    Result := mParser.Parse(StringReplace(AXml, #13, '', [rfReplaceAll]));
  finally
    mParser.Free;
  end;
  XmlDocFillPlainFields(Result);
  Result.BodyFile := '';
  Result.BodyLine := -1;
end;

function CommentAboveOf(const ALines: TArray<string>; ALine: Integer): string;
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

initialization
  XmlDocParseHook := ParseXmlDoc;
  XmlDocCommentAboveHook := CommentAboveOf;
  XmlDocPlainTextHook := XmlDocPlainText;
  XmlDocMarkdownHook := XmlDocMarkdown;
  XmlDocRunsMarkdownHook := XmlDocRunsMarkdown;

end.
