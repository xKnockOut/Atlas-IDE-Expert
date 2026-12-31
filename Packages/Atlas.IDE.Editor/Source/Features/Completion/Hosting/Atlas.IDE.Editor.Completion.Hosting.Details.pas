/// <summary>Detailpanel der Vervollständigung im Popup: Marken, Deklaration, Überladungen und rollbare Doku.</summary>
/// <remarks>
/// Detailpanel der Vervollständigung (#424, #426, #427): kein eigenes Fenster,
/// sondern der rechte (bzw. linke) Bereich des Popups, wie im Entwurf ein
/// Rahmen mit Trennlinie. Inhalt von oben nach unten:
///   1. Tags: Sichtbarkeit und Direktiven als umrandete Marken, deprecated in Warnfarbe
///   2. Deklaration in der Editorschrift, eingefärbt, umbrechend
///   3. Unit · Klasse, gedämpft; bei Units im uses-Abschnitt (#469) Pfad, exportierte Typen, Zirkelbezug in
///      Fehlerfarbe und der Abschnitt, in dem die Unit schon steht
///   4. Trennlinie
///   5. bei deprecated "Veraltet: …" in Warnfarbe
///   6. XMLDoc formatiert (#654, #770) wie im Hover-Tooltip: Beschreibung, dann
///      unter Überschriften Parameter in der Reihenfolge der Signatur,
///      Typparameter, Rückgabe, Wert, Ausnahmen, Hinweise, Beispiel, Siehe auch.
///      Zugeklappt (hints.xmlDocExpand) nur die Beschreibung mit „Mehr anzeigen ▾“;
///      der Klick klappt auf, „wie zuletzt“ gilt getrennt vom Tooltip. Ist das
///      Panel höher als das Popup, scrollt nur die Doku mit dem Mausrad. Text
///      lässt sich markieren; Verweise mit Strg+Klick und Links sind anklickbar.
/// Bei Überladungen (#425) steht oben "Überladung ‹ 2 / 3 ›"; die Pfeile sind
/// klickbar. Leere Abschnitte entfallen. Ohne Details (z. B. Schlüsselwort) steht
/// ein gedämpfter Hinweis, damit das Popup beim Blättern nicht schmaler wird.</remarks>
unit Atlas.IDE.Editor.Completion.Hosting.Details;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Types,
  Vcl.Graphics,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Completion.Contract,
  Atlas.Plugin.Documentation.Contract,
  Atlas.Vcl.Documentation.View,
  Atlas.Vcl.Popup.Styled;

type
  /// <summary>Wohin und womit TAtlasDetailView zeichnet: Zeichenfläche, Farben, Editorschrift (Font), Schrift der
  /// Beschriftungen (UIFont) und Pixel je Zoll des Fensters.</summary>
  TAtlasDetailSurface = record
    Canvas: TCanvas;
    Colors: TAtlasColors;
    Font: TFont;
    UIFont: TFont;
    PPI: Integer;
    /// <summary>Fläche aus ACanvas, AColors, Editorschrift AFont, Beschriftungsschrift AUIFont und APPI.</summary>
    class function Create(ACanvas: TCanvas; const AColors: TAtlasColors; AFont, AUIFont: TFont;
      APPI: Integer): TAtlasDetailSurface; static;
  end;

  /// <summary>Inhalt des Detailpanels: misst und zeichnet die Details des gewählten Eintrags.</summary>
  TAtlasDetailView = class
  private
    FDetails: TAtlasItemDetails;
    FOverloadIndex: Integer;
    FOverloadCount: Integer;
    FPreviousRect: TRect;
    FNextRect: TRect;
    FDoc: TAtlasDocView;
    /// <summary>Doku für diese Breite gesetzt (0 = neu setzen).</summary>
    FDocWidth: Integer;
    FDocLeft: Integer;
    FDocTop: Integer;
    FMaxHeight: Integer;
    // Je Details einmal: Doku und eingefärbte Deklaration; Umbruch nur bei anderer Breite oder Schrift.
    FDocData: TAtlasDoc;
    FIssueUrl: TAtlasDocIssueUrl;
    FDecl: TAtlasStyledText;
    FDeclLines: TArray<TPoint>;
    FDeclKey: string;
    /// <summary>Schreibzugriff für Details: setzt Doku und Deklaration neu, der Umbruch folgt beim nächsten
    /// Zeichnen.</summary>
    procedure SetDetails(const AValue: TAtlasItemDetails);
  public
    /// <summary>Leeres Panel mit eigener Doku-Ansicht.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Doku der Details; bei fremden Servern aus Summary, Params, Returns, Exceptions, Remarks.</summary>
    class function DocOf(const ADetails: TAtlasItemDetails): TAtlasDoc; static;
    /// <summary>Doku in Fensterkoordinaten unter (AX, AY)?</summary>
    function InDoc(AX, AY: Integer): Boolean;
    /// <summary>Link der Doku unter (AX, AY) in Fensterkoordinaten; -1 ohne.</summary>
    function DocLinkAt(AX, AY: Integer): Integer;
    /// <summary>Rollt die Doku um ASteps Mausrad-Schritte; False, wenn sie schon am Rand steht.</summary>
    function ScrollDoc(ASteps: Integer): Boolean;
    /// <summary>„Mehr/Weniger anzeigen“ (#770): klappt um und merkt den Zustand; True = aufgeklappt.</summary>
    function ToggleDoc(ACanvas: TCanvas): Boolean;
    /// <summary>Doku-Ansicht des Panels; gehört dem Panel.</summary>
    property Doc: TAtlasDocView read FDoc;
    /// <summary>Linker Rand der Doku nach dem letzten Zeichnen (Fensterkoordinaten).</summary>
    property DocLeft: Integer read FDocLeft;
    /// <summary>Oberer Rand der Doku nach dem letzten Zeichnen (Fensterkoordinaten).</summary>
    property DocTop: Integer read FDocTop;
    /// <summary>Höchste Höhe des Panels; darüber scrollt die Doku (0 = unbegrenzt).</summary>
    property MaxHeight: Integer read FMaxHeight write FMaxHeight;
    /// <summary>Tracker für Issue-Links in Begründungen (#1123); nil: sie bleiben Text.</summary>
    property IssueUrl: TAtlasDocIssueUrl read FIssueUrl write FIssueUrl;
    /// <summary>Zeichnet (ADraw) bzw. misst den Inhalt in ABounds auf ASurface; liefert die benötigte Höhe.
    /// </summary>
    function Render(const ASurface: TAtlasDetailSurface; const ABounds: TRect; ADraw: Boolean): Integer;
    /// <summary>Gezeigte Details des gewählten Eintrags.</summary>
    property Details: TAtlasItemDetails read FDetails write SetDetails;
    /// <summary>Gezeigte Überladung (0-basiert) und Anzahl; Anzahl 1 = keine Kopfzeile.</summary>
    property OverloadIndex: Integer read FOverloadIndex write FOverloadIndex;
    /// <summary>Zahl der Überladungen; 1 = keine Kopfzeile.</summary>
    property OverloadCount: Integer read FOverloadCount write FOverloadCount;
    /// <summary>Klickflächen der Pfeile nach dem letzten Zeichnen (Fensterkoordinaten).</summary>
    property PreviousRect: TRect read FPreviousRect;
    /// <summary>Klickfläche des Pfeils zur nächsten Überladung.</summary>
    property NextRect: TRect read FNextRect;
  end;

implementation

uses
  Atlas.Plugin.Style.Color,
  System.Math,
  Atlas.Vcl.Popup.Draw,
  Atlas.Plugin.Documentation.Layout,
  Atlas.Plugin.Documentation.Typeset,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Editor.Completion.Hosting.Texts;

const
  /// <summary>Logische Bildpunkte bei 96 dpi. Panel: Einzug links und rechts, oben, Rand unten.</summary>
  cSideInset = 13;
  cTopInset = 11;
  cBottomPad = 5;
  /// <summary>Abstand nach einem Textblock bzw. nach einem Abschnitt (Trennlinie, Überladungen, Tags).</summary>
  cBlockGap = 6;
  cSectionGap = 8;
  /// <summary>Überladungen: Rand um die Pfeile, Abstand zwischen Pfeilen und Zähler.</summary>
  cArrowPad = 4;
  cCounterGap = 8;
  /// <summary>Abstand zwischen Tags.</summary>
  cTagGap = 6;
  /// <summary>Deklaration: Einzug der Folgezeilen, Abstand danach.</summary>
  cWrapIndent = 16;
  cDeclarationGap = 3;

{ TAtlasDetailView }

constructor TAtlasDetailView.Create;
begin
  inherited Create;
  FDoc := TAtlasDocView.Create;
end;

destructor TAtlasDetailView.Destroy;
begin
  FDoc.Free;
  inherited Destroy;
end;

procedure TAtlasDetailView.SetDetails(const AValue: TAtlasItemDetails);
begin
  FDetails := AValue;
  FDocWidth := 0;
  FDocData := DocOf(AValue);
  FDecl := TAtlasStyledText.Create(AValue.Declaration);
  FDeclLines := nil;
  FDeclKey := '';
end;

class function TAtlasDetailView.DocOf(const ADetails: TAtlasItemDetails): TAtlasDoc;

  procedure Add(AKind: TAtlasDocSectionKind; const AName, AText: string);
  var
    mSection: TAtlasDocSection;
  begin
    if Trim(AText) = '' then
    begin
      Exit;
    end;
    mSection := Default(TAtlasDocSection);
    mSection.Kind := AKind;
    mSection.Name := AName;
    mSection.Runs := TAtlasDoc.FromText(AText).Sections[0].Runs;
    Result.Sections := Result.Sections + [mSection];
  end;

var
  mEntry: TAtlasDocEntry;
begin
  Result := ADetails.Doc;
  if not Result.IsEmpty then
  begin
    Exit;
  end;
  Add(TAtlasDocSectionKind.Summary, '', ADetails.Summary);
  for mEntry in ADetails.Params do
  begin
    Add(TAtlasDocSectionKind.Param, mEntry.Name, mEntry.Text);
  end;
  Add(TAtlasDocSectionKind.Returns, '', ADetails.Returns);
  for mEntry in ADetails.Exceptions do
  begin
    Add(TAtlasDocSectionKind.Exception, mEntry.Name, mEntry.Text);
  end;
  Add(TAtlasDocSectionKind.Remarks, '', ADetails.Remarks);
end;

function TAtlasDetailView.InDoc(AX, AY: Integer): Boolean;
begin
  Result := not FDoc.IsEmpty and (AX >= FDocLeft) and (AX < FDocLeft + FDoc.Width) and (AY >= FDocTop) and
    (AY < FDocTop + FDoc.Height);
end;

function TAtlasDetailView.DocLinkAt(AX, AY: Integer): Integer;
begin
  Result := -1;
  if InDoc(AX, AY) then
  begin
    Result := FDoc.LinkAt(AX - FDocLeft, AY - FDocTop);
  end;
end;

function TAtlasDetailView.ScrollDoc(ASteps: Integer): Boolean;
begin
  Result := FDoc.ScrollBy(ASteps * FDoc.WheelStep);
end;

function TAtlasDetailView.ToggleDoc(ACanvas: TCanvas): Boolean;
begin
  Result := FDoc.Toggle(ACanvas);
  FDoc.ClearSelection;
  FDoc.HotLink := -1;
  TAtlasDocExpandState.Remember(TAtlasDocSurface.Details, Result);
end;

type
  /// <summary>Ein Durchlauf von TAtlasDetailView.Render: Zeichenfläche, Schriften, Spalte von Left bis Right und
  /// die laufende Höhe Y. Jeder Abschnitt rückt Y hinter sich; ohne Draw wird nur gemessen.</summary>
  TDetailRender = record
    View: TAtlasDetailView;
    Canvas: TCanvas;
    Colors: TAtlasColors;
    Font: TFont;
    UIFont: TFont;
    PPI: Integer;
    Draw: Boolean;
    Left: Integer;
    Right: Integer;
    Y: Integer;
    function Scale(AValue: Integer): Integer;
    procedure Frame(const ARect: TRect; ALine: TAtlasColor);
    /// <summary>Text in der UI-Schrift umbrechend ab Y.</summary>
    procedure Block(const AText: string; AColor: TAtlasColor; AStyle: TFontStyles);
    /// <summary>Text in der Editorschrift umbrechend ab Y (Pfad und Typen einer Unit, #469).</summary>
    procedure Mono(const AText: string; AColor: TAtlasColor);
    procedure Separator;
    /// <summary>Kopfzeile bei Überladungen (#425): "‹ 2 / 3 ›" rechtsbündig.</summary>
    procedure Overloads;
    /// <summary>1. Tags als umrandete Marken.</summary>
    procedure Tags;
    procedure Tag(const ATag: string; const ABox: TRect);
    /// <summary>2. Deklaration, eingefärbt und an Leerzeichen umbrochen.</summary>
    procedure Declaration;
    /// <summary>3. Unit · Klasse; bei Helpern „Helper · Unit“ (#456).</summary>
    procedure Origin;
    /// <summary>Unit im uses-Abschnitt (#469): Pfad, die ersten exportierten Typen, Zirkelbezug und anderer
    /// Abschnitt; Helper aus nicht eingebundener Unit (#456).</summary>
    procedure UsesInfo;
    /// <summary>Gleichnamige Bezeichner (#475): alle Units, die den Namen deklarieren, und was Enter tut.</summary>
    procedure SameName;
    procedure SameNameInsert;
    /// <summary>with-Objekt (#481), verdeckte Deklarationen (#488), Gleitkomma für eine Ganzzahl (#490).</summary>
    procedure Notes;
    /// <summary>4.–6. Veraltung, Verfügbarkeit und XMLDoc; ohne Inhalt keine Trennlinie und keine leeren
    /// Abschnitte. ATop: oberer Rand des Panels.</summary>
    procedure Doc(ATop: Integer);
    procedure BuildDoc;
  end;

{ TDetailRender }

function TDetailRender.Scale(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, PPI, 96);
end;

procedure TDetailRender.Frame(const ARect: TRect; ALine: TAtlasColor);
begin
  Canvas.Brush.Style := bsClear;
  Canvas.Pen.Style := psSolid;
  Canvas.Pen.Color := ToColor(ALine);
  Canvas.RoundRect(ARect.Left, ARect.Top, ARect.Right, ARect.Bottom, Scale(2 * TAtlasDraw.cChipRadius),
    Scale(2 * TAtlasDraw.cChipRadius));
end;

procedure TDetailRender.Block(const AText: string; AColor: TAtlasColor; AStyle: TFontStyles);
var
  mArea: TRect;
begin
  if AText = '' then
  begin
    Exit;
  end;
  Canvas.Font := UIFont;
  Canvas.Font.Style := AStyle;
  Canvas.Font.Color := ToColor(AColor);
  Canvas.Brush.Style := bsClear;
  mArea := Rect(Left, Y, Right, Y);
  DrawText(Canvas.Handle, PChar(AText), -1, mArea, DT_WORDBREAK or DT_NOPREFIX or DT_CALCRECT);
  mArea.Right := Right;
  if Draw then
  begin
    DrawText(Canvas.Handle, PChar(AText), -1, mArea, DT_WORDBREAK or DT_NOPREFIX or DT_END_ELLIPSIS);
  end;
  Y := mArea.Bottom + Scale(cBlockGap);
  Canvas.Font.Style := [];
end;

procedure TDetailRender.Mono(const AText: string; AColor: TAtlasColor);
var
  mArea: TRect;
begin
  Canvas.Font := Font;
  Canvas.Font.Color := ToColor(AColor);
  Canvas.Brush.Style := bsClear;
  mArea := Rect(Left, Y, Right, Y);
  DrawText(Canvas.Handle, PChar(AText), -1, mArea, DT_WORDBREAK or DT_NOPREFIX or DT_CALCRECT);
  mArea.Right := Right;
  if Draw then
  begin
    DrawText(Canvas.Handle, PChar(AText), -1, mArea, DT_WORDBREAK or DT_NOPREFIX);
  end;
  Y := mArea.Bottom + Scale(cBlockGap);
end;

procedure TDetailRender.Separator;
begin
  if Draw then
  begin
    TAtlasDraw.Separator(Canvas, Left, Right, Y + Scale(2), Colors.Line);
  end;
  Inc(Y, Scale(cSectionGap));
end;

procedure TDetailRender.Overloads;
var
  mLineHeight, mX: Integer;
  mText: string;
  mCount: TRect;
begin
  Canvas.Font := UIFont;
  mLineHeight := Canvas.TextHeight('Wg');
  mText := Format('%d / %d', [View.FOverloadIndex + 1, View.FOverloadCount]);
  mX := Right - Canvas.TextWidth('›') - Scale(cArrowPad);
  View.FNextRect := Rect(mX - Scale(cArrowPad), Y - Scale(2), Right, Y + mLineHeight + Scale(2));
  Dec(mX, Canvas.TextWidth(mText) + Scale(cCounterGap));
  mCount := Rect(mX, Y, mX + Canvas.TextWidth(mText), Y + mLineHeight);
  Dec(mX, Canvas.TextWidth('‹') + Scale(cCounterGap));
  View.FPreviousRect := Rect(mX - Scale(cArrowPad), Y - Scale(2), mX + Canvas.TextWidth('‹') + Scale(cArrowPad),
    Y + mLineHeight + Scale(2));
  if Draw then
  begin
    Canvas.Brush.Style := bsClear;
    Canvas.Font.Color := ToColor(Colors.Muted);
    Canvas.TextOut(Left, Y, TAtlasCompletionStrings.Text(TAtlasCompletionTextId.Overload));
    Canvas.Font.Color := ToColor(Colors.Text);
    DrawText(Canvas.Handle, PChar(mText), -1, mCount, DT_SINGLELINE or DT_NOPREFIX);
    Canvas.Font.Style := [fsBold];
    Canvas.Font.Color := ToColor(Colors.Accent);
    Canvas.TextOut(View.FPreviousRect.Left + Scale(cArrowPad), Y, '‹');
    Canvas.TextOut(View.FNextRect.Left + Scale(cArrowPad), Y, '›');
    Canvas.Font.Style := [];
  end;
  Inc(Y, mLineHeight + Scale(cSectionGap));
end;

procedure TDetailRender.Tags;
var
  mTag: string;
  mTagX, mTagHeight: Integer;
  mBox: TRect;
begin
  if (View.FDetails.Visibility = '') and (Length(View.FDetails.Directives) = 0) then
  begin
    Exit;
  end;
  Canvas.Font := UIFont;
  mTagHeight := Canvas.TextHeight('Wg') + Scale(2);
  mTagX := Left;
  for mTag in TArray<string>.Create(View.FDetails.Visibility) + View.FDetails.Directives do
  begin
    if mTag = '' then
    begin
      Continue;
    end;
    Canvas.Font := UIFont;
    mBox := Rect(mTagX, Y, mTagX + Canvas.TextWidth(mTag) + Scale(TAtlasDraw.cChipPad), Y + mTagHeight);
    if Draw then
    begin
      Tag(mTag, mBox);
    end;
    mTagX := mBox.Right + Scale(cTagGap);
  end;
  Inc(Y, mTagHeight + Scale(cSectionGap));
end;

procedure TDetailRender.Tag(const ATag: string; const ABox: TRect);
var
  mText: TRect;
begin
  if ATag = 'deprecated' then
  begin
    Frame(ABox, Colors.Warn);
    Canvas.Font.Color := ToColor(Colors.Warn);
  end
  else
  begin
    Frame(ABox, Colors.Line);
    Canvas.Font.Color := ToColor(Colors.Muted);
  end;
  Canvas.Brush.Style := bsClear;
  mText := ABox;
  DrawText(Canvas.Handle, PChar(ATag), -1, mText, DT_CENTER or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX);
end;

procedure TDetailRender.Declaration;
var
  mLineHeight, mLine, mX: Integer;
  mKey: string;
begin
  if View.FDetails.Declaration = '' then
  begin
    Exit;
  end;
  Canvas.Font := Font;
  mLineHeight := Canvas.TextHeight('Wg') + Scale(2);
  mKey := IntToStr(Right - Left) + '|' + IntToStr(PPI) + '|' + Font.Name + '|' + IntToStr(Font.Height);
  if mKey <> View.FDeclKey then
  begin
    View.FDeclLines := View.FDecl.WrapAtSpaces(Canvas, Right - Left, Scale(cWrapIndent));
    View.FDeclKey := mKey;
  end;
  for mLine := 0 to High(View.FDeclLines) do
  begin
    mX := Left + IfThen(mLine > 0, Scale(cWrapIndent));
    if Draw then
    begin
      View.FDecl.Draw(TAtlasStyledTarget.Create(Canvas, Colors, Scale(TAtlasStyledTarget.cRadius)),
        View.FDeclLines[mLine], mX, Rect(mX, Y, Right, Y + mLineHeight), False);
    end;
    Inc(Y, mLineHeight);
  end;
  Inc(Y, Scale(cDeclarationGap));
end;

procedure TDetailRender.Origin;
var
  mText: string;
begin
  mText := View.FDetails.UnitName;
  if View.FDetails.Container = '' then
  begin
    // Nur die Unit (bzw. nichts).
  end
  else if mText = '' then
  begin
    mText := View.FDetails.Container;
  end
  else if View.FDetails.IsHelper then
  begin
    mText := View.FDetails.Container + ' · ' + mText;
  end
  else
  begin
    mText := mText + ' · ' + View.FDetails.Container;
  end;
  Block(mText, Colors.Muted, []);
end;

procedure TDetailRender.UsesInfo;
var
  mText: string;
begin
  if View.FDetails.UnitPath <> '' then
  begin
    Mono(View.FDetails.UnitPath, Colors.Muted);
  end;
  if Length(View.FDetails.UnitTypes) > 0 then
  begin
    Separator;
    Block(UpperCase(TAtlasCompletionStrings.Text(TAtlasCompletionTextId.UsesTypesHeading)), Colors.Muted, [fsBold]);
    mText := string.Join(' · ', View.FDetails.UnitTypes);
    if View.FDetails.UnitTypeCount > Length(View.FDetails.UnitTypes) then
    begin
      mText := mText + ' · …';
    end;
    Mono(mText, Colors.Text);
  end;
  if View.FDetails.UsesCycle <> '' then
  begin
    Block(TAtlasStrings.UsesCycle(View.FDetails.UsesCycle), Colors.Error, []);
  end;
  if View.FDetails.UsesElsewhere = 'interface' then
  begin
    Block(TAtlasCompletionStrings.Text(TAtlasCompletionTextId.UsesInInterface), Colors.Muted, [fsItalic]);
  end
  else if View.FDetails.UsesElsewhere = 'implementation' then
  begin
    Block(TAtlasCompletionStrings.Text(TAtlasCompletionTextId.UsesInImplementation), Colors.Muted, [fsItalic]);
  end;
  // Helper aus nicht eingebundener Unit (#456): Enter ergänzt die uses.
  if View.FDetails.AddsUnit <> '' then
  begin
    Block(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.HelperAddsUnit, [View.FDetails.AddsUnit]), Colors.Accent,
      []);
  end;
end;

procedure TDetailRender.SameName;
var
  mIndex: Integer;
  mText: string;
begin
  if Length(View.FDetails.SameNameUnits) = 0 then
  begin
    Exit;
  end;
  Separator;
  Block(UpperCase(TAtlasCompletionStrings.Text(TAtlasCompletionTextId.SameNameDeclaredIn)), Colors.Muted, [fsBold]);
  for mIndex := 0 to High(View.FDetails.SameNameUnits) do
  begin
    mText := View.FDetails.SameNameUnits[mIndex];
    if mIndex = 0 then
    begin
      mText := mText + ' · ' + TAtlasCompletionStrings.Text(TAtlasCompletionTextId.SameNameRoleActive);
    end
    else if SameText(mText, View.FDetails.SameNameThis) then
    begin
      mText := mText + ' · ' + TAtlasCompletionStrings.Text(TAtlasCompletionTextId.SameNameRoleThis);
    end;
    if SameText(View.FDetails.SameNameUnits[mIndex], View.FDetails.SameNameThis) then
    begin
      Block(mText, Colors.Text, [fsBold]);
    end
    else
    begin
      Block(mText, Colors.Text, []);
    end;
  end;
  for mText in View.FDetails.SameNameHidden do
  begin
    Block(mText + ' · ' + TAtlasCompletionStrings.Text(TAtlasCompletionTextId.SameNameRoleHidden), Colors.Muted,
      [fsItalic]);
  end;
  SameNameInsert;
end;

procedure TDetailRender.SameNameInsert;
type
  /// <summary>Was Enter tut (Kennung vom Server), der Text dazu und ob er warnt (uses wird geändert).</summary>
  TInsertMode = record
    Mode: string;
    Text: TAtlasCompletionTextId;
    Warns: Boolean;
  end;
const
  cModes: array[0..3] of TInsertMode = (
    (Mode: 'prefix'; Text: TAtlasCompletionTextId.SameNameInsertPrefix; Warns: False),
    (Mode: 'prefixAdd'; Text: TAtlasCompletionTextId.SameNameInsertPrefixAdd; Warns: True),
    (Mode: 'move'; Text: TAtlasCompletionTextId.SameNameInsertMove; Warns: True),
    (Mode: 'add'; Text: TAtlasCompletionTextId.SameNameInsertAdd; Warns: True));
var
  mMode: TInsertMode;
  mColor: TAtlasColor;
begin
  for mMode in cModes do
  begin
    if mMode.Mode <> View.FDetails.SameNameInsert then
    begin
      Continue;
    end;
    mColor := Colors.Muted;
    if mMode.Warns then
    begin
      mColor := Colors.Warn;
    end;
    // Der Text zu 'prefix' hat keinen Platzhalter; Format übergeht das überzählige Argument.
    Block(TAtlasCompletionStrings.Text(TAtlasCompletionTextId.SameNameNotActive) + ' · ' +
      TAtlasCompletionStrings.Fmt(mMode.Text, [View.FDetails.SameNameThis]), mColor, []);
    Exit;
  end;
end;

procedure TDetailRender.Notes;
var
  mText: string;
begin
  // with-Objekt (#481): Zusammen mit „Verdeckt: …“ nennt das Panel beide Bedeutungen.
  if View.FDetails.WithOrigin <> '' then
  begin
    Block(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.WithMemberOrigin, [View.FDetails.WithOrigin]),
      Colors.Accent, []);
  end;
  // Verdeckte Deklarationen weiter außen (#488).
  for mText in View.FDetails.Hides do
  begin
    Block(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.HidesDeclaration, [mText]), Colors.Muted, [fsItalic]);
  end;
  // Gleitkomma für eine Ganzzahl (#490): keine Umwandlung vorgeschlagen, nur der Hinweis.
  if View.FDetails.LossyFrom <> '' then
  begin
    Block(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.CompletionLossyHint, [View.FDetails.LossyFrom,
      View.FDetails.LossyTo]),
      Colors.Warn, []);
  end;
end;

procedure TDetailRender.Doc(ATop: Integer);
var
  mFixed: Integer;
begin
  if not View.FDetails.IsDeprecated and View.FDocData.IsEmpty and (View.FDetails.Availability = '') then
  begin
    View.FDoc.Clear;
    Exit;
  end;
  Separator;
  // Im aktiven Ziel nicht deklariert (#476): zuerst, in Warnfarbe.
  Block(View.FDetails.Availability, Colors.Warn, []);
  if View.FDetails.IsDeprecated and (View.FDetails.DeprecatedText <> '') then
  begin
    Block(TAtlasCompletionStrings.Fmt(TAtlasCompletionTextId.DeprecatedWith, [View.FDetails.DeprecatedText]),
      Colors.Warn, []);
  end
  else if View.FDetails.IsDeprecated then
  begin
    Block(TAtlasCompletionStrings.Text(TAtlasCompletionTextId.DeprecatedPlain), Colors.Warn, []);
  end;
  if View.FDocData.IsEmpty then
  begin
    View.FDoc.Clear;
    Exit;
  end;
  if View.FDocWidth <> Right - Left then
  begin
    BuildDoc;
  end;
  // Höher als erlaubt: nur die Doku scrollt, Kopf und Deklaration bleiben.
  mFixed := Y - ATop + Scale(cBottomPad);
  if View.FMaxHeight > 0 then
  begin
    View.FDoc.FitHeight(View.FDetails.Display.MaxLines, View.FMaxHeight - mFixed);
  end
  else
  begin
    View.FDoc.FitHeight(View.FDetails.Display.MaxLines, 0);
  end;
  View.FDocLeft := Left;
  View.FDocTop := Y;
  if Draw then
  begin
    View.FDoc.Paint(Canvas, Colors, Left, Y);
  end;
  Inc(Y, View.FDoc.Height);
end;

procedure TDetailRender.BuildDoc;
var
  mExpanded: Boolean;
  mContent: TAtlasDocContent;
begin
  // Neue Details: Zustand nach Einstellung; nur andere Breite: Zustand bleibt.
  if View.FDocWidth = 0 then
  begin
    mExpanded := TAtlasDocExpandState.Initial(View.FDetails.Display.Expand, TAtlasDocSurface.Details);
  end
  else
  begin
    mExpanded := View.FDoc.Expanded;
  end;
  mContent := TAtlasDocContent.OfDeclaration(View.FDocData, View.FDetails.Declaration, mExpanded);
  mContent.IssueUrl := View.FIssueUrl;
  View.FDoc.Build(Canvas, mContent, Right - Left, TAtlasDocFonts.Create(Font, UIFont, PPI),
    TAtlasDocLabelTexts.Current);
  View.FDocWidth := Right - Left;
end;

{ TAtlasDetailSurface }

class function TAtlasDetailSurface.Create(ACanvas: TCanvas; const AColors: TAtlasColors; AFont, AUIFont: TFont;
  APPI: Integer): TAtlasDetailSurface;
begin
  Result.Canvas := ACanvas;
  Result.Colors := AColors;
  Result.Font := AFont;
  Result.UIFont := AUIFont;
  Result.PPI := APPI;
end;

{ TAtlasDetailView }

function TAtlasDetailView.Render(const ASurface: TAtlasDetailSurface; const ABounds: TRect; ADraw: Boolean): Integer;
var
  mRender: TDetailRender;
begin
  mRender.View := Self;
  mRender.Canvas := ASurface.Canvas;
  mRender.Colors := ASurface.Colors;
  mRender.Font := ASurface.Font;
  mRender.UIFont := ASurface.UIFont;
  mRender.PPI := ASurface.PPI;
  mRender.Draw := ADraw;
  mRender.Left := ABounds.Left + mRender.Scale(cSideInset);
  mRender.Right := ABounds.Right - mRender.Scale(cSideInset);
  mRender.Y := ABounds.Top + mRender.Scale(cTopInset);
  FPreviousRect := TRect.Empty;
  FNextRect := TRect.Empty;
  if FOverloadCount > 1 then
  begin
    mRender.Overloads;
  end;
  if FDetails.IsEmpty then
  begin
    mRender.Block(TAtlasCompletionStrings.Text(TAtlasCompletionTextId.NoDetails), ASurface.Colors.Muted, []);
  end
  else
  begin
    mRender.Tags;
    mRender.Declaration;
    mRender.Origin;
    mRender.UsesInfo;
    mRender.SameName;
    mRender.Notes;
    mRender.Doc(ABounds.Top);
    ASurface.Canvas.Brush.Style := bsSolid;
  end;
  Result := mRender.Y - ABounds.Top + mRender.Scale(cBottomPad);
end;

end.
