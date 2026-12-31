/// <summary>Satz der XMLDoc für Hover-Tooltip und Detailpanel ohne VCL: Zeilen, Stücke, Klickflächen und
/// Klartext.</summary>
/// <remarks>
/// Satz der XMLDoc (#654, #770) für Hover-Tooltip und Detailpanel, ohne VCL: Aus
/// der strukturierten Doku werden Zeilen mit Stücken (Text, Schrift, Farbe,
/// Position), Klickflächen für Verweise, Links und „Mehr/Weniger anzeigen“ und
/// der Klartext zum Kopieren. Gemessen wird über einen Rückruf; so lässt sich der
/// Satz ohne Fenster testen. Hier stehen die Typen des Satzes samt Treffer- und
/// Markierungsabfragen; gesetzt wird er nach den folgenden Regeln in
/// Atlas.Plugin.Documentation.Typeset.
///
///   - Zugeklappt: Beschreibung, dazu „Mehr anzeigen ▾“ und gedämpft, was
///     verborgen ist („3 Parameter · Rückgabe · 1 Ausnahme · Hinweis“, Ausnahmen
///     in Fehlerfarbe). Ohne weitere Abschnitte kein Schalter.
///   - Aufgeklappt: Abschnitte unter Überschriften in Kapitälchen (gedämpft, mit
///     Linie bis zum rechten Rand) in fester Reihenfolge PARAMETER, TYPPARAMETER,
///     RÜCKGABE, WERT, AUSNAHMEN, HINWEISE, BEISPIEL, ANMERKUNG ZUR UMSETZUNG;
///     SIEHE AUCH in einer Zeile mit den Verweisen; am Ende „Weniger anzeigen ▴“.
///   - Parameter dreispaltig in der Reihenfolge der Signatur: Name (Editorschrift,
///     halbfett, Akzent), Art und Typ (gedämpft), Beschreibung; ohne &lt;param&gt;
///     „nicht dokumentiert“ (kursiv, gedämpft); ein &lt;param&gt;, den die Signatur
///     nicht kennt, am Ende in Warnfarbe.
///   - Rückgabe: Ergebnistyp (Schlüsselwortfarbe) und Text; ohne &lt;returns&gt; nur der
///     Typ. Ausnahmen: Klasse in Fehlerfarbe, anklickbar mit Fundort.
///   - Läufe: Code in der Editorschrift, paramref als Pille (Akzent auf
///     AccentSoft), Verweise in Akzentfarbe, unterstrichen und anklickbar, wenn der
///     Server den Fundort kennt; Links öffnen den Browser; Codeblöcke eingefärbt
///     auf schattierter, gerahmter Fläche; Listen mit hängendem Einzug je Ebene;
///     Tabellen zweispaltig. Eine Listenmarke mit Ziel (Kästchen einer
///     Checkliste in der Issue-Vorschau, #1273) ist ein Link in Akzentfarbe.
///   - Begründungen (#1123) unter BEGRÜNDUNG nach allen XMLDoc-Abschnitten: je
///     Eintrag Marke (Editorschrift, halbfett, Akzent) und Text. Zugeklappt die
///     ersten cMaxRationale, der Rest hinter „Mehr anzeigen“ („2 weitere
///     Begründungen“). ADR-Verweise mit Fundort öffnen die Datei, Issue-Links
///     "issue:312" die Adresse aus TAtlasDocIssueLinks; ohne Tracker bleiben sie
///     Text.
///   - TAtlasDocExpandState hält „wie zuletzt“ (hints.xmlDocExpand = last) je
///     Fläche (Tooltip, Detailpanel) für die Sitzung.
/// </remarks>
unit Atlas.Plugin.Documentation.Layout;

interface

uses
  System.SysUtils,
  Atlas.Text.TestSeam,
  Atlas.Plugin.Documentation.Contract,
  Atlas.Plugin.Localization.Language;

{$SCOPEDENUMS ON}

type
  TAtlasDocFont = (UI, Mono);

  TAtlasDocColor = (Text, Muted, Accent, Error, Keyword, StringLiteral, Comment, Number, Warn);

  TAtlasDocFace = record
    Font: TAtlasDocFont;
    Bold: Boolean;
    Italic: Boolean;
    /// <summary>Kleinere Schrift der Überschriften.</summary>
    Small: Boolean;
    /// <summary>Schrift AFont, normal.</summary>
    class function Create(AFont: TAtlasDocFont): TAtlasDocFace; overload; static;
    /// <summary>Schrift AFont, halbfett nach ABold.</summary>
    class function Create(AFont: TAtlasDocFont; ABold: Boolean): TAtlasDocFace; overload; static;
    /// <summary>Schrift AFont, halbfett nach ABold und kursiv nach AItalic.</summary>
    class function Create(AFont: TAtlasDocFont; ABold, AItalic: Boolean): TAtlasDocFace; overload; static;
    /// <summary>Überschrift: UI, halbfett, klein.</summary>
    class function Heading: TAtlasDocFace; static;
    /// <summary>Gleiche Schrift, Fett, Kursiv und Größe wie AOther?</summary>
    function SameAs(const AOther: TAtlasDocFace): Boolean;
  end;

  /// <summary>Breite von AText in Pixeln in der Schrift AFace.</summary>
  TAtlasDocMeasure = reference to function(const AText: string; const AFace: TAtlasDocFace): Integer;

  TAtlasDocMetrics = record
  public const
    // Abstände bei 96 dpi, siehe die gleichnamigen Felder.
    cIndent = 14;
    cColumnGap = 8;
    cParagraphGap = 5;
    cSectionGap = 6;
    cCodePad = 6;
    cPillPad = 3;
  public
    /// <summary>Zeilenhöhe der UI-Schrift bzw. der Editorschrift.</summary>
    LineHeight: Integer;
    MonoHeight: Integer;
    /// <summary>Einzug je Listenebene.</summary>
    Indent: Integer;
    /// <summary>Abstand zwischen den Spalten.</summary>
    ColumnGap: Integer;
    ParagraphGap: Integer;
    SectionGap: Integer;
    /// <summary>Innenabstand der Codefläche links und rechts.</summary>
    CodePad: Integer;
    /// <summary>Innenabstand der paramref-Pille links und rechts.</summary>
    PillPad: Integer;
    /// <summary>Werte für 96 dpi, mit AScale (Pixel je Zoll / 96) multipliziert.</summary>
    class function Create(ALineHeight, AMonoHeight: Integer; AScale: Double): TAtlasDocMetrics; static;
  end;

  /// <summary>Überschriften und Texte in der Sprache der IDE.</summary>
  TAtlasDocLabels = record
    Params: string;
    TypeParams: string;
    Returns: string;
    Value: string;
    Exceptions: string;
    Remarks: string;
    Example: string;
    SeeAlso: string;
    Rationale: string;
    /// <summary>#2426: Überschrift der Anmerkung zur Umsetzung; Herkunft der Doku am Rumpf mit %s (Datei:Zeile).
    /// </summary>
    ImplementationNote: string;
    DocAtBody: string;
    Undocumented: string;
    More: string;
    Less: string;
    /// <summary>Verborgenes im zugeklappten Zustand; Count* mit %d.</summary>
    CountParam: string;
    CountParams: string;
    CountTypeParam: string;
    CountTypeParams: string;
    CountException: string;
    CountExceptions: string;
    CountRationale: string;
    CountRationales: string;
    ItemReturns: string;
    ItemValue: string;
    ItemRemarks: string;
    ItemExample: string;
    ItemSeeAlso: string;
    ItemImplementationNote: string;
    /// <summary>Beschriftungen der Abschnitte in der Sprache ALanguage.</summary>
    class function ForLanguage(ALanguage: TAtlasLanguage): TAtlasDocLabels; static;
    /// <summary>Beschriftungen auf Deutsch.</summary>
    class function German: TAtlasDocLabels; static;
    /// <summary>Beschriftungen in der Sprache der Oberfläche (TAtlasTextLanguage).</summary>
    class function Current: TAtlasDocLabels; static;
  end;

  TAtlasDocSpan = record
    Text: string;
    Left: Integer;
    /// <summary>Breite samt Innenabstand.</summary>
    Width: Integer;
    Face: TAtlasDocFace;
    Color: TAtlasDocColor;
    Underline: Boolean;
    /// <summary>paramref: Hintergrund AccentSoft, Text um Pad eingerückt.</summary>
    Pill: Boolean;
    Pad: Integer;
    /// <summary>Index in Links; -1 ohne.</summary>
    Link: Integer;
    /// <summary>Anfang im Klartext (0-basiert).</summary>
    TextStart: Integer;
    /// <summary>Rechter Rand (Left + Width).</summary>
    function Right: Integer;
  end;

  TAtlasDocLine = record
    /// <summary>Abstand über der Zeile.</summary>
    GapBefore: Integer;
    Top: Integer;
    Height: Integer;
    Spans: TArray<TAtlasDocSpan>;
    /// <summary>Überschrift: Linie ab RuleFrom bis zum rechten Rand.</summary>
    Rule: Boolean;
    RuleFrom: Integer;
    /// <summary>Codezeile: schattierte, gerahmte Fläche ab ShadeLeft.</summary>
    Shaded: Boolean;
    ShadeLeft: Integer;
    /// <summary>Unterer Rand (Top + Height).</summary>
    function Bottom: Integer;
  end;

  TAtlasDocLinkKind = (Ref, Url, Toggle);

  TAtlasDocLink = record
    Kind: TAtlasDocLinkKind;
    /// <summary>Ref: Ziel mit Fundort.</summary>
    Target: TAtlasDocTarget;
    /// <summary>Url: Adresse.</summary>
    Url: string;
  end;

  /// <summary>Zustand „wie zuletzt“ (#770) je Fläche für die Sitzung; nach dem Start zugeklappt.</summary>
  TAtlasDocExpandState = class
  private class var
    FLast: array[TAtlasDocSurface] of Boolean;
  public
    /// <summary>Aufgeklappt beim Öffnen nach AExpand.</summary>
    class function Initial(AExpand: TAtlasDocExpand; ASurface: TAtlasDocSurface): Boolean; static;
    /// <summary>Nach einem Klick auf „Mehr“ bzw. „Weniger anzeigen“.</summary>
    class procedure Remember(ASurface: TAtlasDocSurface; AExpanded: Boolean); static;
    /// <summary>Wie nach dem Start (Tests).</summary>
    [TestSeam]
    class procedure Reset; static;
  end;

  /// <summary>Issue-Links "issue:312" der Begründungen (#1123): Das Modul Atlas.IDE.Tracker meldet
  /// seinen Tracker an und beim Stoppen wieder ab. Nur im Hauptthread.</summary>
  TAtlasDocIssueLinks = class
  public const
    cPrefix = 'issue:';
  private class var
    FResolver: TAtlasDocIssueUrl;
  public
    /// <summary>Meldet den Tracker an, der Issue-Nummern in Adressen umsetzt.</summary>
    class procedure SetResolver(const AResolver: TAtlasDocIssueUrl); static;
    /// <summary>Meldet den Tracker ab; danach ergibt Url ''.</summary>
    class procedure Clear; static;
    /// <summary>Adresse zu ATarget ("issue:312"); '' ohne Tracker oder bei anderen Zielen.</summary>
    class function Url(const ATarget: string): string; static;
  end;

  TAtlasDocLayout = record
  public const
    /// <summary>Begründungen, die zugeklappt sichtbar sind.</summary>
    cMaxRationale = 3;
    /// <summary>Tabellen: Spalte der Begriffe höchstens so viel Prozent der Breite.</summary>
    cTermColumnPercent = 45;
    /// <summary>Parameter: Namens- und Typspalte höchstens so viel Prozent der Breite, zusammen höchstens
    /// cNameTypeColumnPercent; die Typspalte gibt einem langen Namen nach (#3565).</summary>
    cNameColumnPercent = 40;
    cTypeColumnPercent = 35;
    cNameTypeColumnPercent = 70;
    /// <summary>Ausnahmen: Spalte der Klassennamen höchstens so viel Prozent der Breite.</summary>
    cExceptionColumnPercent = 50;
    cSeparator = ' · ';
  public
    Lines: TArray<TAtlasDocLine>;
    Links: TArray<TAtlasDocLink>;
    /// <summary>Klartext aller Zeilen (CRLF), Grundlage der Markierung.</summary>
    Text: string;
    Height: Integer;
    /// <summary>Mehr als die Beschreibung: Es gibt „Mehr/Weniger anzeigen“.</summary>
    Collapsible: Boolean;
    Expanded: Boolean;
    /// <summary>Hat der Satz keine Zeilen?</summary>
    function IsEmpty: Boolean;
    /// <summary>Zeile an AY; -1 außerhalb.</summary>
    function LineAt(AY: Integer): Integer;
    /// <summary>Link unter (AX, AY); -1 ohne.</summary>
    function LinkAt(AX, AY: Integer): Integer;
    /// <summary>Anfang der ersten Zeile ab ALine mit Text; sonst Ende des Klartexts.</summary>
    function FirstTextFrom(ALine: Integer): Integer;
    /// <summary>Erste Zeile unterhalb von AY; -1 ohne.</summary>
    function LineBelow(AY: Integer): Integer;
    /// <summary>Stelle im Klartext unter (AX, AY) für die Markierung; oberhalb 0, unterhalb Ende.</summary>
    function PositionAt(AX, AY: Integer; const AMeasure: TAtlasDocMeasure): Integer;
    /// <summary>Pixelbereich [ALeft, ARight) des Stücks für den Klartextbereich [AFrom, ATo); False ohne
    /// Überschneidung.</summary>
    class function SpanRange(const ASpan: TAtlasDocSpan; AFrom, ATo: Integer; const AMeasure: TAtlasDocMeasure;
      out ALeft, ARight: Integer): Boolean; static;
    /// <summary>Markierter Klartext; Reihenfolge von AFrom und ATo beliebig.</summary>
    function Selected(AFrom, ATo: Integer): string;
    /// <summary>Höhe der ersten ALines Zeilen samt Abständen (0 = alle).</summary>
    function HeightOfLines(ALines: Integer): Integer;
  end;

implementation

uses
  System.Math;

{ TAtlasDocFace }

class function TAtlasDocFace.Create(AFont: TAtlasDocFont): TAtlasDocFace;
begin
  Result := Create(AFont, False, False);
end;

class function TAtlasDocFace.Create(AFont: TAtlasDocFont; ABold: Boolean): TAtlasDocFace;
begin
  Result := Create(AFont, ABold, False);
end;

class function TAtlasDocFace.Create(AFont: TAtlasDocFont; ABold, AItalic: Boolean): TAtlasDocFace;
begin
  Result.Font := AFont;
  Result.Bold := ABold;
  Result.Italic := AItalic;
  Result.Small := False;
end;

class function TAtlasDocFace.Heading: TAtlasDocFace;
begin
  Result := Create(TAtlasDocFont.UI, True, False);
  Result.Small := True;
end;

function TAtlasDocFace.SameAs(const AOther: TAtlasDocFace): Boolean;
begin
  Result := (Font = AOther.Font) and (Bold = AOther.Bold) and (Italic = AOther.Italic) and
    (Small = AOther.Small);
end;

{ TAtlasDocMetrics }

class function TAtlasDocMetrics.Create(ALineHeight, AMonoHeight: Integer; AScale: Double): TAtlasDocMetrics;
begin
  Result.LineHeight := ALineHeight;
  Result.MonoHeight := AMonoHeight;
  Result.Indent := Round(cIndent * AScale);
  Result.ColumnGap := Round(cColumnGap * AScale);
  Result.ParagraphGap := Round(cParagraphGap * AScale);
  Result.SectionGap := Round(cSectionGap * AScale);
  Result.CodePad := Round(cCodePad * AScale);
  Result.PillPad := Round(cPillPad * AScale);
end;

type
  /// <summary>Beschriftungen von TAtlasDocLabels in Feldreihenfolge.</summary>
  TDocLabel = (Params, TypeParams, Returns, Value, Exceptions, Remarks, Example, SeeAlso, Rationale, ImplementationNote,
    DocAtBody, Undocumented, More, Less, CountParam, CountParams, CountTypeParam, CountTypeParams, CountException,
    CountExceptions, CountRationale, CountRationales, ItemReturns, ItemValue, ItemRemarks, ItemExample, ItemSeeAlso,
    ItemImplementationNote);

const
  cDocLabels: array[TDocLabel] of TAtlasUiText = (
    (De: 'PARAMETER'; En: 'PARAMETERS'),
    (De: 'TYPPARAMETER'; En: 'TYPE PARAMETERS'),
    (De: 'RÜCKGABE'; En: 'RETURNS'),
    (De: 'WERT'; En: 'VALUE'),
    (De: 'AUSNAHMEN'; En: 'EXCEPTIONS'),
    (De: 'HINWEISE'; En: 'REMARKS'),
    (De: 'BEISPIEL'; En: 'EXAMPLE'),
    (De: 'SIEHE AUCH'; En: 'SEE ALSO'),
    (De: 'BEGRÜNDUNG'; En: 'RATIONALE'),
    (De: 'ANMERKUNG ZUR UMSETZUNG'; En: 'IMPLEMENTATION NOTE'),
    (De: 'Doku am Rumpf · %s'; En: 'Doc at body · %s'),
    (De: 'nicht dokumentiert'; En: 'not documented'),
    (De: 'Mehr anzeigen ▾'; En: 'Show more ▾'),
    (De: 'Weniger anzeigen ▴'; En: 'Show less ▴'),
    (De: '%d Parameter'; En: '%d parameter'),
    (De: '%d Parameter'; En: '%d parameters'),
    (De: '%d Typparameter'; En: '%d type parameter'),
    (De: '%d Typparameter'; En: '%d type parameters'),
    (De: '%d Ausnahme'; En: '%d exception'),
    (De: '%d Ausnahmen'; En: '%d exceptions'),
    (De: '%d weitere Begründung'; En: '%d more rationale'),
    (De: '%d weitere Begründungen'; En: '%d more rationales'),
    (De: 'Rückgabe'; En: 'Returns'),
    (De: 'Wert'; En: 'Value'),
    (De: 'Hinweis'; En: 'Remark'),
    (De: 'Beispiel'; En: 'Example'),
    (De: 'Siehe auch'; En: 'See also'),
    (De: 'Anmerkung'; En: 'Note'));

{ TAtlasDocLabels }

class function TAtlasDocLabels.ForLanguage(ALanguage: TAtlasLanguage): TAtlasDocLabels;
var
  mEnglish: Boolean;
begin
  mEnglish := ALanguage = TAtlasLanguage.English;
  Result.Params := cDocLabels[TDocLabel.Params].Pick(mEnglish);
  Result.TypeParams := cDocLabels[TDocLabel.TypeParams].Pick(mEnglish);
  Result.Returns := cDocLabels[TDocLabel.Returns].Pick(mEnglish);
  Result.Value := cDocLabels[TDocLabel.Value].Pick(mEnglish);
  Result.Exceptions := cDocLabels[TDocLabel.Exceptions].Pick(mEnglish);
  Result.Remarks := cDocLabels[TDocLabel.Remarks].Pick(mEnglish);
  Result.Example := cDocLabels[TDocLabel.Example].Pick(mEnglish);
  Result.SeeAlso := cDocLabels[TDocLabel.SeeAlso].Pick(mEnglish);
  Result.Rationale := cDocLabels[TDocLabel.Rationale].Pick(mEnglish);
  Result.ImplementationNote := cDocLabels[TDocLabel.ImplementationNote].Pick(mEnglish);
  Result.DocAtBody := cDocLabels[TDocLabel.DocAtBody].Pick(mEnglish);
  Result.Undocumented := cDocLabels[TDocLabel.Undocumented].Pick(mEnglish);
  Result.More := cDocLabels[TDocLabel.More].Pick(mEnglish);
  Result.Less := cDocLabels[TDocLabel.Less].Pick(mEnglish);
  Result.CountParam := cDocLabels[TDocLabel.CountParam].Pick(mEnglish);
  Result.CountParams := cDocLabels[TDocLabel.CountParams].Pick(mEnglish);
  Result.CountTypeParam := cDocLabels[TDocLabel.CountTypeParam].Pick(mEnglish);
  Result.CountTypeParams := cDocLabels[TDocLabel.CountTypeParams].Pick(mEnglish);
  Result.CountException := cDocLabels[TDocLabel.CountException].Pick(mEnglish);
  Result.CountExceptions := cDocLabels[TDocLabel.CountExceptions].Pick(mEnglish);
  Result.CountRationale := cDocLabels[TDocLabel.CountRationale].Pick(mEnglish);
  Result.CountRationales := cDocLabels[TDocLabel.CountRationales].Pick(mEnglish);
  Result.ItemReturns := cDocLabels[TDocLabel.ItemReturns].Pick(mEnglish);
  Result.ItemValue := cDocLabels[TDocLabel.ItemValue].Pick(mEnglish);
  Result.ItemRemarks := cDocLabels[TDocLabel.ItemRemarks].Pick(mEnglish);
  Result.ItemExample := cDocLabels[TDocLabel.ItemExample].Pick(mEnglish);
  Result.ItemSeeAlso := cDocLabels[TDocLabel.ItemSeeAlso].Pick(mEnglish);
  Result.ItemImplementationNote := cDocLabels[TDocLabel.ItemImplementationNote].Pick(mEnglish);
end;

class function TAtlasDocLabels.German: TAtlasDocLabels;
begin
  Result := ForLanguage(TAtlasLanguage.German);
end;

class function TAtlasDocLabels.Current: TAtlasDocLabels;
begin
  Result := ForLanguage(TAtlasTextLanguage.Current);
end;

{ TAtlasDocSpan }

function TAtlasDocSpan.Right: Integer;
begin
  Result := Left + Width;
end;

{ TAtlasDocLine }

function TAtlasDocLine.Bottom: Integer;
begin
  Result := Top + Height;
end;

{ TAtlasDocExpandState }

class function TAtlasDocExpandState.Initial(AExpand: TAtlasDocExpand; ASurface: TAtlasDocSurface): Boolean;
begin
  case AExpand of
    TAtlasDocExpand.Collapsed:
      Result := False;
    TAtlasDocExpand.Expanded:
      Result := True;
  else
    Result := FLast[ASurface];
  end;
end;

class procedure TAtlasDocExpandState.Remember(ASurface: TAtlasDocSurface; AExpanded: Boolean);
begin
  FLast[ASurface] := AExpanded;
end;

class procedure TAtlasDocExpandState.Reset;
var
  mSurface: TAtlasDocSurface;
begin
  for mSurface := Low(TAtlasDocSurface) to High(TAtlasDocSurface) do
  begin
    FLast[mSurface] := False;
  end;
end;

{ TAtlasDocIssueLinks }

class procedure TAtlasDocIssueLinks.SetResolver(const AResolver: TAtlasDocIssueUrl);
begin
  FResolver := AResolver;
end;

class procedure TAtlasDocIssueLinks.Clear;
begin
  FResolver := nil;
end;

class function TAtlasDocIssueLinks.Url(const ATarget: string): string;
begin
  Result := '';
  if not ATarget.StartsWith(cPrefix, True) or not Assigned(FResolver) then
  begin
    Exit;
  end;
  Result := FResolver(Copy(ATarget, Length(cPrefix) + 1, MaxInt));
  // Nur Web-Adressen, wie beim Öffnen aus „Meine Issues“.
  if not (Result.StartsWith('https://', True) or Result.StartsWith('http://', True)) then
  begin
    Result := '';
  end;
end;

{ TAtlasDocLayout }

function TAtlasDocLayout.IsEmpty: Boolean;
begin
  Result := Length(Lines) = 0;
end;

function TAtlasDocLayout.LineAt(AY: Integer): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(Lines) do
  begin
    if (AY >= Lines[mIndex].Top - Lines[mIndex].GapBefore) and (AY < Lines[mIndex].Bottom) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TAtlasDocLayout.LinkAt(AX, AY: Integer): Integer;
var
  mLine: Integer;
  mSpan: TAtlasDocSpan;
begin
  Result := -1;
  mLine := LineAt(AY);
  if (mLine < 0) or (AY < Lines[mLine].Top) then
  begin
    Exit;
  end;
  for mSpan in Lines[mLine].Spans do
  begin
    if (mSpan.Link >= 0) and (AX >= mSpan.Left) and (AX < mSpan.Right) then
    begin
      Exit(mSpan.Link);
    end;
  end;
end;

/// <summary>Stelle im Stück unter AX: Zeichen, deren Mitte links von AX liegt, gehören dazu.</summary>
function SpanPosition(const ASpan: TAtlasDocSpan; AX: Integer; const AMeasure: TAtlasDocMeasure): Integer;
var
  mCount: Integer;
begin
  if AX < ASpan.Left + ASpan.Pad then
  begin
    Exit(ASpan.TextStart);
  end;
  mCount := 0;
  while (mCount < Length(ASpan.Text)) and
    (ASpan.Left + ASpan.Pad + (AMeasure(Copy(ASpan.Text, 1, mCount), ASpan.Face) +
    AMeasure(Copy(ASpan.Text, 1, mCount + 1), ASpan.Face)) div 2 <= AX) do
  begin
    Inc(mCount);
  end;
  Result := ASpan.TextStart + mCount;
end;

/// <summary>Stelle in einer Zeile mit Stücken; links davor Anfang, rechts dahinter Ende.</summary>
function LinePosition(const ASpans: TArray<TAtlasDocSpan>; AX: Integer; const AMeasure: TAtlasDocMeasure): Integer;
var
  mSpan: TAtlasDocSpan;
begin
  if AX < ASpans[0].Left then
  begin
    Exit(ASpans[0].TextStart);
  end;
  for mSpan in ASpans do
  begin
    if AX < mSpan.Right then
    begin
      Exit(SpanPosition(mSpan, AX, AMeasure));
    end;
  end;
  mSpan := ASpans[High(ASpans)];
  Result := mSpan.TextStart + Length(mSpan.Text);
end;

function TAtlasDocLayout.FirstTextFrom(ALine: Integer): Integer;
var
  mIndex: Integer;
begin
  for mIndex := ALine to High(Lines) do
  begin
    if Length(Lines[mIndex].Spans) > 0 then
    begin
      Exit(Lines[mIndex].Spans[0].TextStart);
    end;
  end;
  Result := Length(Text);
end;

function TAtlasDocLayout.LineBelow(AY: Integer): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(Lines) do
  begin
    if AY < Lines[mIndex].Top then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TAtlasDocLayout.PositionAt(AX, AY: Integer; const AMeasure: TAtlasDocMeasure): Integer;
var
  mLine: Integer;
begin
  if (Length(Lines) = 0) or (AY < Lines[0].Top - Lines[0].GapBefore) then
  begin
    Exit(0);
  end;
  mLine := LineAt(AY);
  if mLine < 0 then
  begin
    // Unterhalb bzw. zwischen Zeilen: Ende bzw. nächste Zeile.
    mLine := LineBelow(AY);
    if mLine < 0 then
    begin
      Exit(Length(Text));
    end;
    Exit(PositionAt(AX, Lines[mLine].Top, AMeasure));
  end;
  // Leere Zeile: Anfang der nächsten Zeile mit Text.
  if Length(Lines[mLine].Spans) = 0 then
  begin
    Exit(FirstTextFrom(mLine + 1));
  end;
  Result := LinePosition(Lines[mLine].Spans, AX, AMeasure);
end;

class function TAtlasDocLayout.SpanRange(const ASpan: TAtlasDocSpan; AFrom, ATo: Integer;
  const AMeasure: TAtlasDocMeasure; out ALeft, ARight: Integer): Boolean;
var
  mFrom, mTill: Integer;
begin
  mFrom := Max(AFrom, ASpan.TextStart) - ASpan.TextStart;
  mTill := Min(ATo, ASpan.TextStart + Length(ASpan.Text)) - ASpan.TextStart;
  Result := mTill > mFrom;
  if not Result then
  begin
    Exit;
  end;
  ALeft := ASpan.Left + ASpan.Pad + AMeasure(Copy(ASpan.Text, 1, mFrom), ASpan.Face);
  ARight := ASpan.Left + ASpan.Pad + AMeasure(Copy(ASpan.Text, 1, mTill), ASpan.Face);
end;

function TAtlasDocLayout.Selected(AFrom, ATo: Integer): string;
var
  mFrom, mTill: Integer;
begin
  mFrom := EnsureRange(Min(AFrom, ATo), 0, Length(Text));
  mTill := EnsureRange(Max(AFrom, ATo), 0, Length(Text));
  Result := Copy(Text, mFrom + 1, mTill - mFrom);
end;

function TAtlasDocLayout.HeightOfLines(ALines: Integer): Integer;
begin
  if (ALines <= 0) or (ALines >= Length(Lines)) then
  begin
    Exit(Height);
  end;
  Result := Lines[ALines - 1].Bottom;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.Plugin.Documentation.Layout', cDocLabels);

end.
