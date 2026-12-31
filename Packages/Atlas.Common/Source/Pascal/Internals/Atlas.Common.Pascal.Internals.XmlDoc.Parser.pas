/// <summary>Zerlegt XMLDoc-Text über einen fehlertoleranten XML-Baum in Teilstücke und Abschnitte.</summary>
/// <remarks>
/// XMLDoc-Text in Abschnitte zerlegen (#405, #427, #654), Teil von Atlas.Common.Pascal.XmlDoc:
/// fehlertoleranter XML-Baum (TXmlTreeBuilder) und Umwandlung der Knoten in Teilstücke und Abschnitte
/// (TXmlDocParser). Einstieg für Aufrufer ist TXmlDoc.Parse.</remarks>
unit Atlas.Common.Pascal.Internals.XmlDoc.Parser;

interface

uses
  Atlas.Common.Pascal.Internals.XmlDoc.Shared;

{$SCOPEDENUMS ON}

type
  TXmlNode = record
    /// <summary>Tag in Kleinbuchstaben; '' = Textknoten.</summary>
    Name: string;
    Text: string;
    /// <summary>Paare Name, Wert; Namen in Kleinbuchstaben.</summary>
    Attributes: TArray<string>;
    Children: TArray<Integer>;
  end;

  /// <summary>Fehlertoleranter XML-Baum und Umwandlung in Abschnitte.</summary>
  TXmlDocParser = class
  private
    FNodes: TArray<TXmlNode>;
    FCount: Integer;
    FRuns: TXmlDocRuns;
    FSeeAlso: TXmlDocRuns;
    FDoc: TXmlDocParsed;
    /// <summary>Hängt einen Knoten AName (Text AText, Attribute AAttributes) an AParent (-1 = ohne Eltern); liefert
    /// seinen Index.</summary>
    function AddNode(AParent: Integer; const AName, AText: string; const AAttributes: TArray<string>): Integer;
    /// <summary>Hängt AText als Textknoten an AParent; folgt er auf einen Textknoten, wird er dort angehängt. '' bleibt
    /// weg.</summary>
    procedure AddText(AParent: Integer; const AText: string);
    /// <summary>Baut den XML-Baum aus AXml neu auf, Wurzel '#root' an Index 0.</summary>
    procedure Build(const AXml: string);
    /// <summary>Wert des Attributs AName (klein) von ANode; '' ohne.</summary>
    function Attribute(ANode: Integer; const AName: string): string;
    /// <summary>Hat ANode das Attribut AName (klein)?</summary>
    function HasAttribute(ANode: Integer; const AName: string): Boolean;
    /// <summary>Text von ANode samt Kindern; br als Zeilenumbruch #10.</summary>
    function InnerText(ANode: Integer): string;
    /// <summary>Enthält ANode (auch tiefer) einen Abschnitt wie summary oder param?</summary>
    function HasSection(ANode: Integer): Boolean;
    /// <summary>Hängt ARun an die laufenden Teilstücke an.</summary>
    procedure Add(const ARun: TXmlDocRun);
    /// <summary>Hängt AText mit den Stilen AStyles als Textstück an; '' bleibt weg.</summary>
    procedure AddInline(const AText: string; AStyles: TXmlDocStyles);
    /// <summary>Wandelt die Kinder von ANode in Teilstücke um.</summary>
    procedure WalkChildren(ANode: Integer; AStyles: TXmlDocStyles; ALevel: Integer);
    /// <summary>Wandelt ANode in Teilstücke um: Text, Code- und Strukturtags; unbekannte Tags behalten ihren
    /// Text.</summary>
    procedure WalkNode(ANode: Integer; AStyles: TXmlDocStyles; ALevel: Integer);
    /// <summary>c, code, see, paramref und typeparamref; False bei anderem Tag.</summary>
    function WalkCodeTag(ANode: Integer; const AName: string; AStyles: TXmlDocStyles; ALevel: Integer): Boolean;
    /// <summary>para, br, b, strong, i, em, list, seealso und inheritdoc; False bei anderem Tag.</summary>
    function WalkStructureTag(ANode: Integer; const AName: string; AStyles: TXmlDocStyles; ALevel: Integer): Boolean;
    /// <summary>see: Verweis (cref), Link (href) oder Schlüsselwort (langword); sonst der Text.</summary>
    procedure WalkSee(ANode: Integer; AStyles: TXmlDocStyles; ALevel: Integer);
    /// <summary>Verweis mit Ziel ATarget; ohne Text steht das Ziel als Text.</summary>
    procedure AddTargetRun(AKind: TXmlDocRunKind; const AText, ATarget: string; AStyles: TXmlDocStyles);
    /// <summary>list mit item und listheader als Aufzählungspunkte der Ebene ALevel (bullet, number, table); danach ein
    /// neuer Absatz.</summary>
    procedure WalkList(ANode: Integer; AStyles: TXmlDocStyles; ALevel: Integer);
    /// <summary>Teile eines Listenpunkts (term, description, anderes).</summary>
    procedure WalkItem(AItem: Integer; AStyles: TXmlDocStyles; ALevel: Integer; ATable: Boolean);
    /// <summary>Sammelt seealso (cref oder href, sonst Text) für den Abschnitt SeeAlso, durch Kommas
    /// getrennt.</summary>
    procedure AddSeeAlso(ANode: Integer);
    /// <summary>Merkt inheritdoc, mit cref als Ziel.</summary>
    procedure MarkInherit(ANode: Integer);
    /// <summary>Nimmt einen Abschnitt auf; ein zweiter ohne Namen (etwa zwei summary) wird mit Absatz an den ersten
    /// angehängt. Leere Abschnitte fallen weg, außer param, typeparam und exception.</summary>
    procedure AddSection(AKind: TXmlDocSectionKind; const AName: string; const ARuns: TXmlDocRuns);
    /// <summary>Wandelt die Kinder von ANode auf oberster Ebene in Abschnitte um; Hüllen wie member wie oberste Ebene,
    /// loser Text nach ALoose.</summary>
    procedure Top(ANode: Integer; var ALoose: TXmlDocRuns);
  public
    /// <summary>Zerlegt AXml fehlertolerant in Abschnitte, nach Art sortiert; Text außerhalb von Abschnitten gehört zur
    /// Zusammenfassung.</summary>
    function Parse(const AXml: string): TXmlDocParsed;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.StrUtils,
  Atlas.Text.Entities,
  Atlas.Text.Lines;

const
  // Abschnitte, die einander nicht enthalten können: Ein neuer schließt einen offenen.
  cBlockSections: array[0..7] of string = ('summary', 'param', 'typeparam', 'returns', 'value', 'exception',
    'remarks', 'example');
  // Teilstücke, nach denen eine neue Zeile beginnt.
  cLineStarts = [TXmlDocRunKind.LineBreak, TXmlDocRunKind.Paragraph, TXmlDocRunKind.CodeBlock,
    TXmlDocRunKind.Bullet, TXmlDocRunKind.Cell];
  // Teilstücke, vor denen eine Zeile endet.
  cLineEnds = [TXmlDocRunKind.LineBreak, TXmlDocRunKind.Paragraph, TXmlDocRunKind.CodeBlock,
    TXmlDocRunKind.Bullet, TXmlDocRunKind.Cell];

function IsSpace(AChar: Char): Boolean;
begin
  Result := (AChar = ' ') or (AChar = #9) or (AChar = #10) or (AChar = #13);
end;

function IsNameChar(AChar: Char): Boolean;
begin
  Result := CharInSet(AChar, ['A'..'Z', 'a'..'z', '0'..'9', '_', ':', '.', '-']);
end;

/// <summary>Leerraum (auch Zeilenumbrüche) zu einem Leerzeichen.</summary>
function CollapseSpaces(const AText: string): string;
var
  mIndex: Integer;
  mSpace: Boolean;
begin
  Result := '';
  mSpace := False;
  for mIndex := 1 to Length(AText) do
  begin
    if IsSpace(AText[mIndex]) then
    begin
      mSpace := True;
    end
    else
    begin
      if mSpace then
      begin
        Result := Result + ' ';
      end;
      mSpace := False;
      Result := Result + AText[mIndex];
    end;
  end;
  if mSpace then
  begin
    Result := Result + ' ';
  end;
end;

/// <summary>Gemeinsame Einrückung der nicht leeren Zeilen AFirst bis ALast; steht Code direkt hinter
/// &lt;code&gt;, zählt die erste Zeile nicht mit.</summary>
function CommonIndent(const ALines: TArray<string>; AFirst, ALast: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := MaxInt;
  for mIndex := AFirst to ALast do
  begin
    if (Trim(ALines[mIndex]) <> '') and not ((mIndex = 0) and (ALast > AFirst)) then
    begin
      Result := Min(Result, TTextLines.IndentLength(ALines[mIndex]));
    end;
  end;
  if Result = MaxInt then
  begin
    Result := 0;
  end;
end;

/// <summary>Inhalt von &lt;code&gt;: Leerzeilen am Rand weg, gemeinsame Einrückung weg.</summary>
function Dedent(const AText: string): string;
var
  mLines: TArray<string>;
  mFirst, mLast, mIndex, mIndent: Integer;
begin
  mLines := StringReplace(AText, #13, '', [rfReplaceAll]).Split([#10]);
  mFirst := 0;
  mLast := High(mLines);
  while (mFirst <= mLast) and (Trim(mLines[mFirst]) = '') do
  begin
    Inc(mFirst);
  end;
  while (mLast >= mFirst) and (Trim(mLines[mLast]) = '') do
  begin
    Dec(mLast);
  end;
  mIndent := CommonIndent(mLines, mFirst, mLast);
  Result := '';
  for mIndex := mFirst to mLast do
  begin
    if mIndex > mFirst then
    begin
      Result := Result + #10;
    end;
    if (mIndex = 0) and (mLast > mFirst) then
    begin
      Result := Result + TrimRight(TrimLeft(mLines[mIndex]));
    end
    else
    begin
      Result := Result +
        TrimRight(Copy(mLines[mIndex], Min(mIndent, TTextLines.IndentLength(mLines[mIndex])) + 1, MaxInt));
    end;
  end;
end;

function IsBlockSection(const AName: string): Boolean;
begin
  Result := IndexStr(AName, cBlockSections) >= 0;
end;

/// <summary>Benachbarte Texte gleichen Stils zusammengefasst.</summary>
function MergeRuns(const ARuns: TXmlDocRuns): TXmlDocRuns;
var
  mRun: TXmlDocRun;
  mCount: Integer;
begin
  Result := nil;
  for mRun in ARuns do
  begin
    mCount := Length(Result);
    if (mRun.Kind = TXmlDocRunKind.Text) and (mCount > 0) and (Result[mCount - 1].Kind = TXmlDocRunKind.Text) and
      (Result[mCount - 1].Styles = mRun.Styles) then
    begin
      Result[mCount - 1].Text := Result[mCount - 1].Text + mRun.Text;
    end
    else
    begin
      Result := Result + [mRun];
    end;
  end;
end;

/// <summary>Endet ARuns mit einem Text, der auf ein Leerzeichen endet?</summary>
function EndsWithSpace(const ARuns: TXmlDocRuns): Boolean;
begin
  Result := (Length(ARuns) > 0) and (ARuns[High(ARuns)].Kind = TXmlDocRunKind.Text) and
    EndsStr(' ', ARuns[High(ARuns)].Text);
end;

/// <summary>Text des Runs AIndex mit zusammengefasstem Leerraum, am Zeilenanfang bzw. hinter einem
/// Leerzeichen links und vor einem Zeilenwechsel rechts gekürzt.</summary>
function TrimmedText(const AMerged: TXmlDocRuns; AIndex: Integer; AAtLineStart: Boolean;
  const AResult: TXmlDocRuns): string;
begin
  Result := CollapseSpaces(AMerged[AIndex].Text);
  if AAtLineStart or EndsWithSpace(AResult) then
  begin
    Result := TrimLeft(Result);
  end;
  if (AIndex = High(AMerged)) or (AMerged[AIndex + 1].Kind in cLineEnds) then
  begin
    Result := TrimRight(Result);
  end;
end;

/// <summary>Bleibt der Umbruch ARun? Keine Umbrüche am Anfang, keine doppelten; ein Absatz macht einen
/// vorigen Umbruch zum Absatz.</summary>
function KeepBreak(const ARun: TXmlDocRun; var AResult: TXmlDocRuns): Boolean;
begin
  if Length(AResult) = 0 then
  begin
    Exit(False);
  end;
  Result := not (AResult[High(AResult)].Kind in [TXmlDocRunKind.LineBreak, TXmlDocRunKind.Paragraph]);
  if not Result and (ARun.Kind = TXmlDocRunKind.Paragraph) then
  begin
    AResult[High(AResult)].Kind := TXmlDocRunKind.Paragraph;
  end;
end;

/// <summary>Kürzt den letzten Text rechts und entfernt ihn, wenn er dann leer ist.</summary>
procedure TrimLastText(var ARuns: TXmlDocRuns);
begin
  if (Length(ARuns) = 0) or (ARuns[High(ARuns)].Kind <> TXmlDocRunKind.Text) then
  begin
    Exit;
  end;
  ARuns[High(ARuns)].Text := TrimRight(ARuns[High(ARuns)].Text);
  if ARuns[High(ARuns)].Text = '' then
  begin
    SetLength(ARuns, Length(ARuns) - 1);
  end;
end;

/// <summary>Fasst Text zusammen und kürzt Leerraum an Zeilenanfang und -ende.</summary>
function Normalize(const ARuns: TXmlDocRuns): TXmlDocRuns;
var
  mMerged: TXmlDocRuns;
  mRun: TXmlDocRun;
  mIndex: Integer;
  mAtLineStart, mKeep: Boolean;
begin
  mMerged := MergeRuns(ARuns);
  Result := nil;
  mAtLineStart := True;
  for mIndex := 0 to High(mMerged) do
  begin
    mRun := mMerged[mIndex];
    mKeep := True;
    if mRun.Kind = TXmlDocRunKind.Text then
    begin
      mRun.Text := TrimmedText(mMerged, mIndex, mAtLineStart, Result);
      mKeep := mRun.Text <> '';
    end
    else if mRun.Kind in [TXmlDocRunKind.LineBreak, TXmlDocRunKind.Paragraph] then
    begin
      mKeep := KeepBreak(mRun, Result);
    end;
    if not mKeep then
    begin
      Continue;
    end;
    // Leerzeichen am Ende des vorigen Texts vor einem Zeilenwechsel entfernen.
    if mRun.Kind in cLineEnds then
    begin
      TrimLastText(Result);
    end;
    Result := Result + [mRun];
    mAtLineStart := mRun.Kind in cLineStarts;
  end;
  // Umbrüche am Ende weg.
  while (Length(Result) > 0) and (Result[High(Result)].Kind in [TXmlDocRunKind.LineBreak,
    TXmlDocRunKind.Paragraph]) do
  begin
    SetLength(Result, Length(Result) - 1);
  end;
  TrimLastText(Result);
end;

{ TXmlDocParser }

function TXmlDocParser.AddNode(AParent: Integer; const AName, AText: string;
  const AAttributes: TArray<string>): Integer;
begin
  if FCount = Length(FNodes) then
  begin
    SetLength(FNodes, FCount * 2 + 8);
  end;
  Result := FCount;
  Inc(FCount);
  FNodes[Result].Name := AName;
  FNodes[Result].Text := AText;
  FNodes[Result].Attributes := AAttributes;
  FNodes[Result].Children := nil;
  if AParent >= 0 then
  begin
    FNodes[AParent].Children := FNodes[AParent].Children + [Result];
  end;
end;

procedure TXmlDocParser.AddText(AParent: Integer; const AText: string);
var
  mLast: Integer;
begin
  if AText = '' then
  begin
    Exit;
  end;
  // An einen Textknoten direkt davor anhängen (z. B. "a < b" aus mehreren Stücken).
  if Length(FNodes[AParent].Children) > 0 then
  begin
    mLast := FNodes[AParent].Children[High(FNodes[AParent].Children)];
    if FNodes[mLast].Name = '' then
    begin
      FNodes[mLast].Text := FNodes[mLast].Text + AText;
      Exit;
    end;
  end;
  AddNode(AParent, '', AText, nil);
end;

type
  /// <summary>Baut die Knoten von TXmlDocParser aus dem Text: tolerant wie ein Browser, "&lt;" ohne gültiges Tag
  /// bleibt Text, ein Endtag schließt das nächste offene Tag gleichen Namens.</summary>
  TXmlTreeBuilder = class
  private
    FParser: TXmlDocParser;
    FXml: string;
    FLength: Integer;
    FPos: Integer;
    /// <summary>Offene Knoten; unten die Wurzel.</summary>
    FStack: TArray<Integer>;
    function Current: Integer;
    function IsSelfClose(APos: Integer): Boolean;
    procedure SkipSpaces(var APos: Integer);
    function ReadName(var APos: Integer): string;
    /// <summary>Wert hinter "="; False bei einem nicht geschlossenen Anführungszeichen.</summary>
    function ReadValue(var APos: Integer; out AValue: string): Boolean;
    /// <summary>Ein Attribut ab APos; False, wenn dort keins steht oder es ungültig ist.</summary>
    function ReadAttribute(var APos: Integer; var AAttributes: TArray<string>): Boolean;
    /// <summary>Attribute bis "&gt;" bzw. "/&gt;"; False ohne gültiges Ende.</summary>
    function ReadTagEnd(var APos: Integer; out ASelfClosing: Boolean; var AAttributes: TArray<string>): Boolean;
    procedure ReadText;
    procedure SkipComment;
    procedure ReadCData;
    procedure ReadEndTag;
    procedure ReadStartTag;
    /// <summary>"&lt;" ohne gültiges Tag (z. B. "a &lt; b"): bleibt Text.</summary>
    procedure KeepLessThan;
    /// <summary>Schließt das nächste offene Tag AName samt allem darin.</summary>
    procedure CloseTo(const AName: string);
    /// <summary>Ein neuer Abschnitt schließt einen offenen (nicht geschlossenes &lt;summary&gt;).</summary>
    procedure CloseOpenSection;
  public
    constructor Create(AParser: TXmlDocParser; const AXml: string);
    procedure Run;
  end;

{ TXmlTreeBuilder }

constructor TXmlTreeBuilder.Create(AParser: TXmlDocParser; const AXml: string);
begin
  inherited Create;
  FParser := AParser;
  FXml := AXml;
  FLength := Length(AXml);
  FPos := 1;
  FStack := [0];
end;

function TXmlTreeBuilder.Current: Integer;
begin
  Result := FStack[High(FStack)];
end;

function TXmlTreeBuilder.IsSelfClose(APos: Integer): Boolean;
begin
  Result := (FXml[APos] = '/') and (APos < FLength) and (FXml[APos + 1] = '>');
end;

procedure TXmlTreeBuilder.SkipSpaces(var APos: Integer);
begin
  while (APos <= FLength) and IsSpace(FXml[APos]) do
  begin
    Inc(APos);
  end;
end;

function TXmlTreeBuilder.ReadName(var APos: Integer): string;
begin
  Result := '';
  while (APos <= FLength) and IsNameChar(FXml[APos]) do
  begin
    Result := Result + FXml[APos];
    Inc(APos);
  end;
end;

function TXmlTreeBuilder.ReadValue(var APos: Integer; out AValue: string): Boolean;
var
  mClose: Integer;
begin
  AValue := '';
  Result := True;
  if (APos <= FLength) and ((FXml[APos] = '"') or (FXml[APos] = '''')) then
  begin
    mClose := PosEx(FXml[APos], FXml, APos + 1);
    Result := mClose > 0;
    if Result then
    begin
      AValue := Copy(FXml, APos + 1, mClose - APos - 1);
      APos := mClose + 1;
    end;
    Exit;
  end;
  while (APos <= FLength) and not IsSpace(FXml[APos]) and (FXml[APos] <> '>') and not IsSelfClose(APos) do
  begin
    AValue := AValue + FXml[APos];
    Inc(APos);
  end;
end;

function TXmlTreeBuilder.ReadAttribute(var APos: Integer; var AAttributes: TArray<string>): Boolean;
var
  mName, mValue: string;
begin
  Result := IsNameChar(FXml[APos]);
  if not Result then
  begin
    Exit;
  end;
  mName := ReadName(APos);
  SkipSpaces(APos);
  mValue := '';
  if (APos <= FLength) and (FXml[APos] = '=') then
  begin
    Inc(APos);
    SkipSpaces(APos);
    Result := ReadValue(APos, mValue);
  end;
  if Result then
  begin
    AAttributes := AAttributes + [LowerCase(mName), TTextEntities.Decode(mValue)];
  end;
end;

function TXmlTreeBuilder.ReadTagEnd(var APos: Integer; out ASelfClosing: Boolean;
  var AAttributes: TArray<string>): Boolean;
begin
  ASelfClosing := False;
  Result := False;
  while APos <= FLength do
  begin
    SkipSpaces(APos);
    if APos > FLength then
    begin
      Break;
    end;
    if FXml[APos] = '>' then
    begin
      Inc(APos);
      Exit(True);
    end;
    if IsSelfClose(APos) then
    begin
      ASelfClosing := True;
      Inc(APos, 2);
      Exit(True);
    end;
    if not ReadAttribute(APos, AAttributes) then
    begin
      Break;
    end;
  end;
end;

procedure TXmlTreeBuilder.ReadText;
var
  mClose: Integer;
begin
  mClose := PosEx('<', FXml, FPos);
  if mClose = 0 then
  begin
    mClose := FLength + 1;
  end;
  FParser.AddText(Current, TTextEntities.Decode(Copy(FXml, FPos, mClose - FPos)));
  FPos := mClose;
end;

procedure TXmlTreeBuilder.SkipComment;
var
  mClose: Integer;
begin
  mClose := PosEx('-->', FXml, FPos + 4);
  if mClose = 0 then
  begin
    FPos := FLength + 1;
  end
  else
  begin
    FPos := mClose + 3;
  end;
end;

procedure TXmlTreeBuilder.ReadCData;
var
  mClose: Integer;
begin
  // CDATA: Text ohne Entitäten
  mClose := PosEx(']]>', FXml, FPos + 9);
  if mClose = 0 then
  begin
    mClose := FLength + 1;
  end;
  FParser.AddText(Current, Copy(FXml, FPos + 9, mClose - FPos - 9));
  FPos := mClose + 3;
end;

procedure TXmlTreeBuilder.ReadEndTag;
var
  mClose, mStart: Integer;
  mName: string;
begin
  mClose := PosEx('>', FXml, FPos);
  mStart := FPos + 2;
  mName := ReadName(mStart);
  if (mClose = 0) or (mName = '') then
  begin
    KeepLessThan;
    Exit;
  end;
  CloseTo(LowerCase(mName));
  FPos := mClose + 1;
end;

procedure TXmlTreeBuilder.ReadStartTag;
var
  mStart, mNode: Integer;
  mName: string;
  mAttributes: TArray<string>;
  mSelfClosing, mValid: Boolean;
begin
  // TList<T> im Text: Typargumente bleiben Text.
  mStart := XmlDocTypeArgumentsStop(FXml, FPos);
  if mStart > 0 then
  begin
    FParser.AddText(Current, Copy(FXml, FPos, mStart - FPos));
    FPos := mStart;
    Exit;
  end;
  mValid := (FPos < FLength) and CharInSet(FXml[FPos + 1], ['A'..'Z', 'a'..'z', '_']);
  mStart := FPos + 1;
  mName := '';
  mAttributes := nil;
  mSelfClosing := False;
  if mValid then
  begin
    mName := LowerCase(ReadName(mStart));
    mValid := ReadTagEnd(mStart, mSelfClosing, mAttributes);
  end;
  if not mValid then
  begin
    KeepLessThan;
    Exit;
  end;
  if IsBlockSection(mName) then
  begin
    CloseOpenSection;
  end;
  mNode := FParser.AddNode(Current, mName, '', mAttributes);
  if not mSelfClosing and (mName <> 'br') then
  begin
    FStack := FStack + [mNode];
  end;
  FPos := mStart;
end;

procedure TXmlTreeBuilder.KeepLessThan;
begin
  FParser.AddText(Current, '<');
  Inc(FPos);
end;

procedure TXmlTreeBuilder.CloseTo(const AName: string);
var
  mLevel: Integer;
begin
  for mLevel := High(FStack) downto 1 do
  begin
    if FParser.FNodes[FStack[mLevel]].Name = AName then
    begin
      SetLength(FStack, mLevel);
      Break;
    end;
  end;
end;

procedure TXmlTreeBuilder.CloseOpenSection;
var
  mLevel: Integer;
begin
  for mLevel := 1 to High(FStack) do
  begin
    if IsBlockSection(FParser.FNodes[FStack[mLevel]].Name) then
    begin
      SetLength(FStack, mLevel);
      Break;
    end;
  end;
end;

procedure TXmlTreeBuilder.Run;
begin
  while FPos <= FLength do
  begin
    if FXml[FPos] <> '<' then
    begin
      ReadText;
    end
    else if Copy(FXml, FPos, 4) = '<!--' then
    begin
      SkipComment;
    end
    else if Copy(FXml, FPos, 9) = '<![CDATA[' then
    begin
      ReadCData;
    end
    else if (FPos < FLength) and (FXml[FPos + 1] = '/') then
    begin
      // Endtag: schließt das nächste offene Tag gleichen Namens samt allem darin; sonst übergangen.
      ReadEndTag;
    end
    else
    begin
      ReadStartTag;
    end;
  end;
end;

procedure TXmlDocParser.Build(const AXml: string);
var
  mBuilder: TXmlTreeBuilder;
begin
  FCount := 0;
  FNodes := nil;
  AddNode(-1, '#root', '', nil);
  mBuilder := TXmlTreeBuilder.Create(Self, AXml);
  try
    mBuilder.Run;
  finally
    mBuilder.Free;
  end;
end;

function TXmlDocParser.Attribute(ANode: Integer; const AName: string): string;
var
  mIndex: Integer;
begin
  mIndex := 0;
  while mIndex < High(FNodes[ANode].Attributes) do
  begin
    if FNodes[ANode].Attributes[mIndex] = AName then
    begin
      Exit(FNodes[ANode].Attributes[mIndex + 1]);
    end;
    Inc(mIndex, 2);
  end;
  Result := '';
end;

function TXmlDocParser.HasAttribute(ANode: Integer; const AName: string): Boolean;
var
  mIndex: Integer;
begin
  mIndex := 0;
  while mIndex < High(FNodes[ANode].Attributes) do
  begin
    if FNodes[ANode].Attributes[mIndex] = AName then
    begin
      Exit(True);
    end;
    Inc(mIndex, 2);
  end;
  Result := False;
end;

function TXmlDocParser.InnerText(ANode: Integer): string;
var
  mChild: Integer;
begin
  if FNodes[ANode].Name = '' then
  begin
    Exit(FNodes[ANode].Text);
  end;
  if FNodes[ANode].Name = 'br' then
  begin
    Exit(#10);
  end;
  Result := '';
  for mChild in FNodes[ANode].Children do
  begin
    Result := Result + InnerText(mChild);
  end;
end;

function TXmlDocParser.HasSection(ANode: Integer): Boolean;
var
  mChild: Integer;
begin
  for mChild in FNodes[ANode].Children do
  begin
    if IsBlockSection(FNodes[mChild].Name) or HasSection(mChild) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

procedure TXmlDocParser.Add(const ARun: TXmlDocRun);
begin
  FRuns := FRuns + [ARun];
end;

procedure TXmlDocParser.AddInline(const AText: string; AStyles: TXmlDocStyles);
begin
  if AText <> '' then
  begin
    Add(TXmlDocRun.Create(TXmlDocRunKind.Text, AText, AStyles));
  end;
end;

procedure TXmlDocParser.WalkChildren(ANode: Integer; AStyles: TXmlDocStyles; ALevel: Integer);
var
  mChild: Integer;
begin
  for mChild in FNodes[ANode].Children do
  begin
    WalkNode(mChild, AStyles, ALevel);
  end;
end;

procedure TXmlDocParser.WalkNode(ANode: Integer; AStyles: TXmlDocStyles; ALevel: Integer);
var
  mName: string;
begin
  mName := FNodes[ANode].Name;
  if mName = '' then
  begin
    AddInline(FNodes[ANode].Text, AStyles);
  end
  else if not WalkCodeTag(ANode, mName, AStyles, ALevel) and not WalkStructureTag(ANode, mName, AStyles, ALevel) then
  begin
    // Unbekannte Tags (und Abschnitte an falscher Stelle) behalten ihren Text.
    WalkChildren(ANode, AStyles, ALevel);
  end;
end;

function TXmlDocParser.WalkCodeTag(ANode: Integer; const AName: string; AStyles: TXmlDocStyles;
  ALevel: Integer): Boolean;
var
  mText: string;
begin
  Result := True;
  if AName = 'c' then
  begin
    mText := Trim(CollapseSpaces(InnerText(ANode)));
    if mText <> '' then
    begin
      Add(TXmlDocRun.Create(TXmlDocRunKind.Code, mText, AStyles));
    end;
  end
  else if AName = 'code' then
  begin
    mText := Dedent(InnerText(ANode));
    if mText <> '' then
    begin
      Add(TXmlDocRun.Create(TXmlDocRunKind.CodeBlock, mText));
    end;
  end
  else if AName = 'see' then
  begin
    WalkSee(ANode, AStyles, ALevel);
  end
  else if (AName = 'paramref') or (AName = 'typeparamref') then
  begin
    mText := Trim(Attribute(ANode, 'name'));
    if mText <> '' then
    begin
      Add(TXmlDocRun.Create(TXmlDocRunKind.ParamRef, mText, AStyles));
    end;
    WalkChildren(ANode, AStyles, ALevel);
  end
  else
  begin
    Result := False;
  end;
end;

function TXmlDocParser.WalkStructureTag(ANode: Integer; const AName: string; AStyles: TXmlDocStyles;
  ALevel: Integer): Boolean;
begin
  Result := True;
  if AName = 'para' then
  begin
    Add(TXmlDocRun.Create(TXmlDocRunKind.Paragraph, ''));
    WalkChildren(ANode, AStyles, ALevel);
    Add(TXmlDocRun.Create(TXmlDocRunKind.Paragraph, ''));
  end
  else if AName = 'br' then
  begin
    Add(TXmlDocRun.Create(TXmlDocRunKind.LineBreak, ''));
  end
  else if (AName = 'b') or (AName = 'strong') then
  begin
    WalkChildren(ANode, AStyles + [TXmlDocStyle.Bold], ALevel);
  end
  else if (AName = 'i') or (AName = 'em') then
  begin
    WalkChildren(ANode, AStyles + [TXmlDocStyle.Italic], ALevel);
  end
  else if AName = 'list' then
  begin
    WalkList(ANode, AStyles, ALevel + 1);
  end
  else if AName = 'seealso' then
  begin
    AddSeeAlso(ANode);
  end
  else if AName = 'inheritdoc' then
  begin
    MarkInherit(ANode);
    WalkChildren(ANode, AStyles, ALevel);
  end
  else
  begin
    Result := False;
  end;
end;

procedure TXmlDocParser.WalkSee(ANode: Integer; AStyles: TXmlDocStyles; ALevel: Integer);
var
  mText: string;
begin
  mText := Trim(CollapseSpaces(InnerText(ANode)));
  if HasAttribute(ANode, 'cref') then
  begin
    AddTargetRun(TXmlDocRunKind.Ref, mText, XmlDocNormalizeCref(Attribute(ANode, 'cref')), AStyles);
  end
  else if HasAttribute(ANode, 'href') then
  begin
    AddTargetRun(TXmlDocRunKind.Link, mText, Trim(Attribute(ANode, 'href')), AStyles);
  end
  else if HasAttribute(ANode, 'langword') then
  begin
    Add(TXmlDocRun.Create(TXmlDocRunKind.Keyword, Trim(Attribute(ANode, 'langword')), AStyles));
  end
  else
  begin
    WalkChildren(ANode, AStyles, ALevel);
  end;
end;

procedure TXmlDocParser.AddTargetRun(AKind: TXmlDocRunKind; const AText, ATarget: string; AStyles: TXmlDocStyles);
var
  mText: string;
begin
  mText := AText;
  if mText = '' then
  begin
    mText := ATarget;
  end;
  Add(TXmlDocRun.Create(AKind, mText, AStyles, ATarget));
end;

/// <summary>Aufzählungszeichen eines Listenpunkts: '' bei Kopf- und Tabellenzeilen, "1." … bei
/// type="number", sonst "•".</summary>
function BulletText(AHeader, ATable: Boolean; const AKind: string; var ANumber: Integer): string;
begin
  if AHeader or ATable then
  begin
    Result := '';
  end
  else if AKind = 'number' then
  begin
    Inc(ANumber);
    Result := IntToStr(ANumber) + '.';
  end
  else
  begin
    Result := '•';
  end;
end;

procedure TXmlDocParser.WalkList(ANode: Integer; AStyles: TXmlDocStyles; ALevel: Integer);
var
  mKind, mName: string;
  mChild, mNumber: Integer;
  mTable, mHeader: Boolean;
  mStyles: TXmlDocStyles;
begin
  mKind := LowerCase(Trim(Attribute(ANode, 'type')));
  mTable := mKind = 'table';
  mNumber := 0;
  for mChild in FNodes[ANode].Children do
  begin
    mName := FNodes[mChild].Name;
    if (mName <> 'item') and (mName <> 'listheader') then
    begin
      WalkNode(mChild, AStyles, ALevel - 1);
      Continue;
    end;
    mHeader := mName = 'listheader';
    mStyles := AStyles;
    if mHeader then
    begin
      mStyles := mStyles + [TXmlDocStyle.Bold];
    end;
    Add(TXmlDocRun.Create(TXmlDocRunKind.Bullet, BulletText(mHeader, mTable, mKind, mNumber), mStyles, '', ALevel));
    WalkItem(mChild, mStyles, ALevel, mTable);
  end;
  // Nach der Liste beginnt der Text in einer neuen Zeile.
  Add(TXmlDocRun.Create(TXmlDocRunKind.Paragraph, ''));
end;

procedure TXmlDocParser.WalkItem(AItem: Integer; AStyles: TXmlDocStyles; ALevel: Integer; ATable: Boolean);
var
  mPart: Integer;
  mHasTerm, mHasDescription: Boolean;
begin
  mHasTerm := False;
  mHasDescription := False;
  for mPart in FNodes[AItem].Children do
  begin
    if FNodes[mPart].Name = 'term' then
    begin
      mHasTerm := True;
      if ATable then
      begin
        WalkChildren(mPart, AStyles, ALevel);
      end
      else
      begin
        WalkChildren(mPart, AStyles + [TXmlDocStyle.Bold], ALevel);
      end;
    end
    else if FNodes[mPart].Name = 'description' then
    begin
      if ATable then
      begin
        Add(TXmlDocRun.Create(TXmlDocRunKind.Cell, ''));
      end
      else if mHasTerm and not mHasDescription then
      begin
        AddInline(' – ', AStyles);
      end;
      mHasDescription := True;
      WalkChildren(mPart, AStyles, ALevel);
    end
    else
    begin
      WalkNode(mPart, AStyles, ALevel);
    end;
  end;
end;

procedure TXmlDocParser.AddSeeAlso(ANode: Integer);
var
  mSaved: TXmlDocRuns;
  mText, mTarget: string;
begin
  mText := Trim(CollapseSpaces(InnerText(ANode)));
  mSaved := FRuns;
  FRuns := nil;
  if HasAttribute(ANode, 'cref') then
  begin
    mTarget := XmlDocNormalizeCref(Attribute(ANode, 'cref'));
    if mText = '' then
    begin
      mText := mTarget;
    end;
    Add(TXmlDocRun.Create(TXmlDocRunKind.Ref, mText, [], mTarget));
  end
  else if HasAttribute(ANode, 'href') then
  begin
    mTarget := Trim(Attribute(ANode, 'href'));
    if mText = '' then
    begin
      mText := mTarget;
    end;
    Add(TXmlDocRun.Create(TXmlDocRunKind.Link, mText, [], mTarget));
  end
  else
  begin
    AddInline(mText, []);
  end;
  if Length(FRuns) > 0 then
  begin
    if Length(FSeeAlso) > 0 then
    begin
      FSeeAlso := FSeeAlso + [TXmlDocRun.Create(TXmlDocRunKind.Text, ', ')];
    end;
    FSeeAlso := FSeeAlso + FRuns;
  end;
  FRuns := mSaved;
end;

procedure TXmlDocParser.MarkInherit(ANode: Integer);
begin
  FDoc.InheritDoc := True;
  if HasAttribute(ANode, 'cref') then
  begin
    FDoc.InheritCref := XmlDocNormalizeCref(Attribute(ANode, 'cref'));
  end;
end;

procedure TXmlDocParser.AddSection(AKind: TXmlDocSectionKind; const AName: string; const ARuns: TXmlDocRuns);
var
  mIndex: Integer;
  mSection: TXmlDocSection;
begin
  // Mehrfache Abschnitte ohne Namen (zwei <summary>) werden ein Abschnitt mit Absatz dazwischen.
  if not (AKind in [TXmlDocSectionKind.Param, TXmlDocSectionKind.TypeParam, TXmlDocSectionKind.Exception]) then
  begin
    mIndex := XmlDocSectionIndex(FDoc.Sections, AKind, '');
    if mIndex >= 0 then
    begin
      if Length(ARuns) > 0 then
      begin
        FDoc.Sections[mIndex].Runs := Normalize(FDoc.Sections[mIndex].Runs +
          [TXmlDocRun.Create(TXmlDocRunKind.Paragraph, '')] + ARuns);
      end;
      Exit;
    end;
    if Length(ARuns) = 0 then
    begin
      Exit;
    end;
  end;
  mSection.Kind := AKind;
  mSection.Name := AName;
  mSection.Runs := ARuns;
  FDoc.Sections := FDoc.Sections + [mSection];
end;

procedure TXmlDocParser.Top(ANode: Integer; var ALoose: TXmlDocRuns);
var
  mChild: Integer;
  mName, mSectionName: string;
  mKind: TXmlDocSectionKind;
begin
  for mChild in FNodes[ANode].Children do
  begin
    mName := FNodes[mChild].Name;
    if IsBlockSection(mName) and XmlDocTryParseSectionName(mName, mKind) then
    begin
      FRuns := nil;
      WalkChildren(mChild, [], 0);
      if mKind = TXmlDocSectionKind.Exception then
      begin
        mSectionName := XmlDocNormalizeCref(Attribute(mChild, 'cref'));
      end
      else
      begin
        mSectionName := Trim(Attribute(mChild, 'name'));
      end;
      AddSection(mKind, mSectionName, Normalize(FRuns));
    end
    else if (mName <> '') and (mName <> 'list') and HasSection(mChild) then
    begin
      // Hülle um Abschnitte (z. B. <member>): wie oberste Ebene.
      Top(mChild, ALoose);
    end
    else
    begin
      FRuns := ALoose;
      WalkNode(mChild, [], 0);
      ALoose := FRuns;
    end;
  end;
end;

function TXmlDocParser.Parse(const AXml: string): TXmlDocParsed;
var
  mLoose: TXmlDocRuns;
  mIndex: Integer;
  mSection: TXmlDocSection;
  mSorted: TArray<TXmlDocSection>;
  mKind: TXmlDocSectionKind;
begin
  FDoc := Default(TXmlDocParsed);
  FSeeAlso := nil;
  Build(AXml);
  mLoose := nil;
  Top(0, mLoose);
  // Text außerhalb von Abschnitten gehört zur Zusammenfassung.
  mLoose := Normalize(mLoose);
  if Length(mLoose) > 0 then
  begin
    mIndex := XmlDocSectionIndex(FDoc.Sections, TXmlDocSectionKind.Summary, '');
    if mIndex >= 0 then
    begin
      FDoc.Sections[mIndex].Runs := Normalize(FDoc.Sections[mIndex].Runs +
        [TXmlDocRun.Create(TXmlDocRunKind.Paragraph, '')] + mLoose);
    end
    else
    begin
      AddSection(TXmlDocSectionKind.Summary, '', mLoose);
    end;
  end;
  if Length(FSeeAlso) > 0 then
  begin
    AddSection(TXmlDocSectionKind.SeeAlso, '', FSeeAlso);
  end;
  // Nach Art sortieren, gleiche Art in Kommentarreihenfolge.
  mSorted := nil;
  for mKind := Low(TXmlDocSectionKind) to High(TXmlDocSectionKind) do
  begin
    for mSection in FDoc.Sections do
    begin
      if mSection.Kind = mKind then
      begin
        mSorted := mSorted + [mSection];
      end;
    end;
  end;
  FDoc.Sections := mSorted;
  Result := FDoc;
end;

end.
