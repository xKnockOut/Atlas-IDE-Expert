/// <summary>Parameter-Hint: Fenster ohne Fokus mit allen Überladungen des Aufrufs untereinander.</summary>
/// <remarks>
/// Parameter-Hint (#436, #437, #439, #440): Fenster ohne Fokus mit allen
/// Überladungen des Aufrufs untereinander (Wunsch aus dem Test in der IDE, statt "‹ 1 / 3 ›").
///   - Signaturen in der Editorschrift, eingefärbt wie im Entwurf (#411).
///   - Die gewählte Überladung hat links einen Akzentbalken; ihr aktiver Parameter
///     steht halbfett in Akzentfarbe auf einer Akzentfläche.
///   - In den übrigen passenden Überladungen ist der aktive Parameter halbfett;
///     Überladungen mit zu wenigen Parametern sind gedämpft.
///   - Darunter auf abgesetzter Fläche (#770) unter der Überschrift PARAMETER Name
///     und Beschreibung des aktiven Parameters, ohne &lt;param&gt; „nicht dokumentiert“
///     (kursiv, gedämpft), dann gedämpft die Beschreibung der Methode; Standardwerte
///     (#441) gedämpft, die Pille endet davor, dahinter "optional, Standard 1".
///   - Erlaubt keine Überladung so viele Argumente: Rahmen und untere Zeile in
///     Fehlerfarbe, "Keine Überladung mit n Parametern." (#439).
///   - Verschachtelte Aufrufe (#438): Pfadzeile oben mit den äußeren Aufrufen,
///     "ShowMessage › Format"; höchstens drei Ebenen, darüber "… ›".
///   - Klick auf eine Überladung wählt sie; Alt+↑/↓ über die Tastatur (Atlas.IDE).
///   - Formatroutinen (#451): Oben in der Doku-Fläche eine Zeile zum Platzhalter des
///     Arguments am Cursor („Platzhalter 2 von 2 erwartet ganzzahlig“) in Akzentfarbe,
///     ein Problem (überzähliges Argument, Typkonflikt, ungültiger Platzhalter) in
///     Fehlerfarbe. Abschaltbar mit completion.formatPlaceholders (FormatPlaceholders).
///   - Erlaubte Werte (#2584): Ist der aktive Parameter eine Aufzählung, Menge oder Boolean, steht unter den
///     Überladungen „Werte: a · b · c · +4“ (TAtlasSignatureValueRow, gekürzt auf die Breite); ein Klick auf einen
///     Wert meldet ValueRow.OnValue mit dem einzusetzenden Text. Abschaltbar mit completion.parameterValues
///     (ValueRow.Enabled).
/// Platz: unter der Zeile an der öffnenden Klammer; über der Zeile, wenn unten
/// kein Platz ist oder das Vervollständigungs-Popup offen ist. Breite höchstens
/// 520 px (logisch); lange Signaturen brechen nach "; " um, Folgezeilen eingerückt.</remarks>
unit Atlas.IDE.Editor.Signature.Hosting.Hint;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Graphics,
  Vcl.Controls,
  Atlas.IDE.Editor.Signature.Contract,
  Atlas.IDE.Editor.Signature.Hosting.ValueRow,
  Atlas.Plugin.Style.Color,
  Atlas.Vcl.Popup.Window,
  Atlas.Vcl.Popup.Styled;

type
  TAtlasIndexEvent = reference to procedure(AIndex: Integer);

  TAtlasSignatureHint = class(TAtlasPopupWindow)
  public const
    cMaxWidth = 520;
    /// <summary>Mehr Überladungen werden nicht gezeigt; eine Zeile nennt den Rest.</summary>
    cMaxSignatures = 12;
  private
    FHelp: TAtlasSignatureHelp;
    FSignature: Integer;
    FParameter: Integer;
    FAnchor: TRect;
    FAbove: Boolean;
    FOnSelect: TAtlasIndexEvent;
    /// <summary>Je gezeigter Überladung ihr eingefärbtes Label.</summary>
    FStyled: TArray<TAtlasStyledText>;
    /// <summary>Je gezeigter Überladung ihre Zeilen als Bereiche im Label (0-basiert, Stop exklusiv).</summary>
    FLayouts: TArray<TArray<TPoint>>;
    /// <summary>Erste Zeile jeder gezeigten Überladung (für Mausklicks).</summary>
    FFirstRows: TArray<Integer>;
    FOuter: TArray<string>;
    FCallName: string;
    FFormatPlaceholders: Boolean;
    /// <summary>Zeile der Platzhalter (#451), Kind = None ohne.</summary>
    FFormatLine: TAtlasFormatLine;
    FRules: IAtlasSignatureRules;
    /// <summary>Wertezeile (#2584); gehört dem Hint (Owner).</summary>
    FValueRow: TAtlasSignatureValueRow;
    /// <summary>Höhe der Pfadzeile für verschachtelte Aufrufe; 0 ohne.</summary>
    function CrumbHeight: Integer;
    /// <summary>Pfadzeile für verschachtelte Aufrufe zeichnen.</summary>
    procedure PaintCrumb;
    /// <summary>Höhe einer Zeile der Überladungen.</summary>
    function LineHeight: Integer;
    /// <summary>Höhe einer Zeile der Dokumentation.</summary>
    function DocRowHeight: Integer;
    /// <summary>Gibt es eine Zeile unter den Überladungen: Fehler, Beschreibung des Parameters oder
    /// Platzhalter?</summary>
    function HasDocLine: Boolean;
    /// <summary>Höhe des Bereichs unter den Überladungen.</summary>
    function DocHeight: Integer;
    /// <summary>Zeilen der Überladung AIndex als Bereiche im Label, umbrochen auf die Breite AAvailable.</summary>
    function Layout(AIndex, AAvailable: Integer): TArray<TPoint>;
    /// <summary>Labels der gezeigten Überladungen einfärben; den aktiven Parameter nur in passenden.</summary>
    procedure Prepare;
    /// <summary>Breite des Inhalts ohne Ränder, höchstens AAvailable für Doku-, Pfad- und Platzhalterzeile.
    /// </summary>
    function ContentWidth(AAvailable: Integer): Integer;
    /// <summary>Zeilen umbrechen, Größe bestimmen und den Hint über bzw. unter der Ankerzeile zeigen.</summary>
    procedure Place;
    /// <summary>Überschrift PARAMETER, Name und Beschreibung des aktiven Parameters und die Beschreibung der
    /// Methode ab APart; APart steht danach auf der letzten gezeichneten Zeile.</summary>
    procedure PaintParameterDoc(var APart: TRect; ARow: Integer; AFore: TAtlasColor);
    /// <summary>Bereich unter den Überladungen ab ATop zeichnen: Fehler, Parameter oder Platzhalter.</summary>
    procedure PaintDocLine(ATop: Integer);
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  public
    { Ansicht des Controllers (IAtlasSignatureView über TAtlasSignatureViews) }
    /// <summary>Überladung ASignature mit dem Parameter AParameter zeigen; ohne passende Überladung
    /// ausblenden.</summary>
    procedure ShowSignature(const AHelp: TAtlasSignatureHelp; ASignature, AParameter: Integer);
    /// <summary>Hint ausblenden und den Stand vergessen.</summary>
    procedure HideSignature;
    /// <summary>Neue Lage der Zeile (z. B. nach dem Scrollen, #414); ein offener Hint wandert mit.</summary>
    procedure MoveTo(const AAnchor: TRect);
    /// <summary>Rechteck der Zeile an der öffnenden Klammer in Bildschirmkoordinaten.</summary>
    property Anchor: TRect read FAnchor write FAnchor;
    /// <summary>Über der Zeile statt darunter (Vervollständigung offen, #440).</summary>
    property Above: Boolean read FAbove write FAbove;
    /// <summary>Pfad für verschachtelte Aufrufe (#438): äußere Aufrufe (äußerster zuerst) und der Name des
    /// gezeigten Aufrufs; vor ShowSignature setzen.</summary>
    procedure SetPath(const AOuter: TArray<string>; const ACallName: string);
    /// <summary>Klick auf eine Überladung.</summary>
    property OnSelect: TAtlasIndexEvent read FOnSelect write FOnSelect;
    /// <summary>Zeile der Platzhalter von Format zeigen (#451); vor ShowSignature setzen.</summary>
    property FormatPlaceholders: Boolean read FFormatPlaceholders write FFormatPlaceholders;
    /// <summary>Zum Testen: die gezeigte Zeile der Platzhalter.</summary>
    property FormatLine: TAtlasFormatLine read FFormatLine;
    /// <summary>Platzhalter-Zeile und passende Überladungen; setzt der Editor nach dem Anlegen.</summary>
    property Rules: IAtlasSignatureRules read FRules write FRules;
    /// <summary>Wertezeile (#2584): Enabled und OnValue setzt der Editor; beim ersten Zugriff angelegt.</summary>
    function ValueRow: TAtlasSignatureValueRow;
  end;

  /// <summary>Ansicht des Controllers zum Hint AHint.</summary>
  TAtlasSignatureViewFactory = reference to function(AHint: TAtlasSignatureHint): IAtlasSignatureView;

  /// <summary>Hint als Ansicht für TAtlasSignatureController (Atlas.IDE.Editor.Signature.Hosting.HintView); die Fabrik
  /// setzt die Kompositionswurzel.</summary>
  TAtlasSignatureViews = class
  private class var
    FFactory: TAtlasSignatureViewFactory;
  public
    /// <summary>Ansicht zu AHint; nil ohne Fabrik.</summary>
    class function ViewOf(AHint: TAtlasSignatureHint): IAtlasSignatureView; static;
    /// <summary>Fabrik der Ansichten; setzt die Kompositionswurzel.</summary>
    class property Factory: TAtlasSignatureViewFactory read FFactory write FFactory;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  System.Math,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Editor.Signature.Hosting.FormatText,
  Atlas.Vcl.Popup.Accessibility;

const
  cTextFlags = DT_LEFT or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX;
  /// <summary>Logische Bildpunkte bei 96 dpi: Rand oben und unten, Abstand links und rechts, Einzug der
  /// Folgezeilen, Breite des Akzentbalkens.</summary>
  cPad = 4;
  cGap = 10;
  cIndent = 24;
  cBar = 3;
  /// <summary>Logische Bildpunkte: Abstand des Akzentbalkens zum Rand und zur Zeile; Höhe über der Schrift für
  /// Aufrufkette, Signaturzeilen und Doku-Zeilen; Rand oben und unten der Doku; Abstand hinter Name bzw.
  /// Überschrift.</summary>
  cBarInset = 3;
  cCrumbLeading = 8;
  cLineLeading = 6;
  cDocRowLeading = 4;
  cDocPad = 4;
  cNameGap = 8;
  /// <summary>Überschrift „Parameter“: Schrifthöhe in Prozent der UI-Schrift.</summary>
  cHeadingPercent = 85;

/// <summary>Gezeigte Überladungen: höchstens MaxSignatures.</summary>
function ShownCount(const AHelp: TAtlasSignatureHelp): Integer;
begin
  Result := Min(Length(AHelp.Signatures), TAtlasSignatureHint.cMaxSignatures);
end;

/// <summary>Standardwert hinter „=“ im Parametertext, '' ohne.</summary>
function DefaultValueOf(const AText: string): string;
begin
  Result := '';
  if Pos('=', AText) > 0 then
  begin
    Result := Trim(Copy(AText, Pos('=', AText) + 1, MaxInt));
  end;
end;

/// <summary>Name aus dem Parametertext: ohne Standardwert, Typ und Modifizierer („const S: string = ''“ → „S“).
/// </summary>
function ParameterNameOf(const AText: string): string;
begin
  Result := Trim(AText);
  if Pos('=', Result) > 0 then
  begin
    Result := Trim(Copy(Result, 1, Pos('=', Result) - 1));
  end;
  if Pos(':', Result) > 0 then
  begin
    Result := Trim(Copy(Result, 1, Pos(':', Result) - 1));
  end;
  if LastDelimiter(' ', Result) > 0 then
  begin
    Result := Copy(Result, LastDelimiter(' ', Result) + 1, MaxInt);
  end;
end;

/// <summary>Beschreibung eines Parameters mit „optional, Standard …“; ADocumented = False ohne &lt;param&gt;
/// (der Text ist dann „nicht dokumentiert“).</summary>
function ParameterTextOf(const ADocumentation, ADefault: string; out ADocumented: Boolean): string;
begin
  Result := Trim(StringReplace(StringReplace(ADocumentation, #13, '', [rfReplaceAll]), #10, ' ', [rfReplaceAll]));
  ADocumented := Result <> '';
  if not ADocumented then
  begin
    Result := TAtlasStrings.Text(TAtlasTextId.DocUndocumented);
  end;
  if ADefault <> '' then
  begin
    Result := Result + ' · ' + TAtlasStrings.Fmt(TAtlasTextId.OptionalDefault, [ADefault]);
  end;
end;

/// <summary>Name und Beschreibung des aktiven Parameters AParameter der Überladung ASignature; False ohne
/// aktiven Parameter.</summary>
function ParameterDocOf(const AHelp: TAtlasSignatureHelp; ASignature, AParameter: Integer;
  out AName, AText: string; out ADocumented: Boolean): Boolean;
var
  mSignature: TAtlasSignature;
  mText: string;
begin
  AName := '';
  AText := '';
  ADocumented := False;
  Result := (ASignature >= 0) and (ASignature <= High(AHelp.Signatures));
  if not Result then
  begin
    Exit;
  end;
  mSignature := AHelp.Signatures[ASignature];
  Result := (AParameter >= 0) and (AParameter <= High(mSignature.Parameters));
  if not Result then
  begin
    Exit;
  end;
  mText := mSignature.Parameters[AParameter].Text(mSignature.Label_);
  AName := ParameterNameOf(mText);
  AText := ParameterTextOf(mSignature.Parameters[AParameter].Documentation, DefaultValueOf(mText), ADocumented);
end;

/// <summary>Beschreibung der Überladung ASignature in einer Zeile (nur der erste Absatz); '' ohne.</summary>
function SummaryOf(const AHelp: TAtlasSignatureHelp; ASignature: Integer): string;
var
  mText: string;
begin
  Result := '';
  if (ASignature < 0) or (ASignature > High(AHelp.Signatures)) then
  begin
    Exit;
  end;
  mText := StringReplace(AHelp.Signatures[ASignature].Documentation, #13, '', [rfReplaceAll]);
  // Nur der erste Absatz: Die Zeile soll die Methode kurz nennen.
  if Pos(#10#10, mText) > 0 then
  begin
    mText := Copy(mText, 1, Pos(#10#10, mText) - 1);
  end;
  Result := Trim(StringReplace(mText, #10, ' ', [rfReplaceAll]));
end;

/// <summary>Teile der Pfadzeile (#438): höchstens drei Ebenen samt dem gezeigten Aufruf, darüber „…“.</summary>
function CrumbPartsOf(const AOuter: TArray<string>; const ACallName: string): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  if Length(AOuter) > 2 then
  begin
    Result := Result + ['…'];
  end;
  for mIndex := Max(0, Length(AOuter) - 2) to High(AOuter) do
  begin
    if AOuter[mIndex] <> '' then
    begin
      Result := Result + [AOuter[mIndex]];
    end
    else
    begin
      Result := Result + ['…'];
    end;
  end;
  if ACallName <> '' then
  begin
    Result := Result + [ACallName];
  end
  else
  begin
    Result := Result + ['…'];
  end;
end;

/// <summary>Lage des Hints: unter (bzw. mit AAbove über) der Zeile AAnchor, passt er dort nicht in AArea, auf
/// der anderen Seite; rechts nicht über den Rand.</summary>
function PopupBounds(const AAnchor, AArea: TRect; AAbove: Boolean; AWidth, AHeight: Integer): TRect;
begin
  if AAbove then
  begin
    Result := TRect.Create(Point(AAnchor.Left, AAnchor.Top - AHeight - 2), AWidth, AHeight);
  end
  else
  begin
    Result := TRect.Create(Point(AAnchor.Left, AAnchor.Bottom + 2), AWidth, AHeight);
  end;
  if Result.Bottom > AArea.Bottom then
  begin
    Result.SetLocation(Result.Left, AAnchor.Top - AHeight - 2);
  end;
  if Result.Top < AArea.Top then
  begin
    Result.SetLocation(Result.Left, AAnchor.Bottom + 2);
  end;
  if Result.Right > AArea.Right then
  begin
    Result.SetLocation(Max(AArea.Left, AArea.Right - AWidth), Result.Top);
  end;
end;

{ TAtlasSignatureHint }

procedure TAtlasSignatureHint.Paint;
var
  mRow, mPart: TRect;
  mHeight, mIndex, mLine, mRowIndex, mLeft, mRight, X, mTop: Integer;
begin
  Canvas.Font := Font;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(Colors.Surface);
  Canvas.FillRect(ClientRect);
  if Length(FLayouts) = 0 then
  begin
    PaintBorder;
    Exit;
  end;
  mHeight := LineHeight;
  mLeft := Scale(cBar) + Scale(cGap);
  mRight := ClientWidth - Scale(cGap);
  mRowIndex := 0;
  PaintCrumb;
  mTop := CrumbHeight + Scale(cPad);
  for mIndex := 0 to High(FLayouts) do
  begin
    // Akzentbalken links neben der gewählten Überladung.
    if mIndex = FSignature then
    begin
      FillRounded(Rect(Scale(cBarInset), mTop + mRowIndex * mHeight + Scale(cBarInset), Scale(cBarInset) + Scale(cBar),
        mTop + (mRowIndex + Length(FLayouts[mIndex])) * mHeight - Scale(cBarInset)), Colors.Accent, 1);
    end;
    for mLine := 0 to High(FLayouts[mIndex]) do
    begin
      mRow := Rect(mLeft, mTop + mRowIndex * mHeight, mRight, mTop + (mRowIndex + 1) * mHeight);
      if mLine > 0 then
      begin
        Inc(mRow.Left, Scale(cIndent));
      end;
      X := mRow.Left;
      Canvas.Font := Font;
      FStyled[mIndex].Draw(TAtlasStyledTarget.Create(Canvas, Colors, Scale(TAtlasStyledTarget.cRadius)),
        FLayouts[mIndex][mLine], X, Rect(mRow.Left, mRow.Top + Scale(2), mRow.Right, mRow.Bottom - Scale(2)),
        not FRules.CountFits(FHelp.Signatures[mIndex], FParameter));
      Inc(mRowIndex);
    end;
  end;
  if Length(FHelp.Signatures) > cMaxSignatures then
  begin
    Canvas.Font := UIFont;
    Canvas.Font.Color := ToColor(Colors.Muted);
    Canvas.Brush.Style := bsClear;
    mPart := Rect(mLeft, mTop + mRowIndex * mHeight, mRight, mTop + (mRowIndex + 1) * mHeight);
    DrawText(Canvas.Handle, PChar(TAtlasStrings.Fmt(TAtlasTextId.MoreOverloads, [Length(FHelp.Signatures) -
      cMaxSignatures])), -1, mPart, cTextFlags);
    Inc(mRowIndex);
  end;
  ValueRow.Paint(Canvas, UIFont, TRect.Create(Scale(cBar) + Scale(cGap), mTop + mRowIndex * mHeight, ClientWidth,
    mTop + mRowIndex * mHeight + ValueRow.Height(DocRowHeight)), Colors);
  if HasDocLine then
  begin
    PaintDocLine(mTop + mRowIndex * mHeight + ValueRow.Height(DocRowHeight) + Scale(cPad));
  end;
  PaintBorder;
end;

procedure TAtlasSignatureHint.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  mRow, mIndex: Integer;
begin
  inherited;
  if (Button = mbLeft) and ValueRow.Pick(ValueRow.IndexAt(TPoint.Create(X, Y))) then
  begin
    Exit;
  end;
  if (Button <> mbLeft) or not Assigned(FOnSelect) or (Y < CrumbHeight + Scale(cPad)) then
  begin
    Exit;
  end;
  mRow := (Y - CrumbHeight - Scale(cPad)) div LineHeight;
  for mIndex := High(FFirstRows) downto 0 do
  begin
    if mRow >= FFirstRows[mIndex] then
    begin
      if mRow < FFirstRows[mIndex] + Length(FLayouts[mIndex]) then
      begin
        FOnSelect(mIndex);
      end;
      Exit;
    end;
  end;
end;

function TAtlasSignatureHint.ValueRow: TAtlasSignatureValueRow;
begin
  if FValueRow = nil then
  begin
    FValueRow := TAtlasSignatureValueRow.Create(Self);
  end;
  Result := FValueRow;
end;

function TAtlasSignatureHint.CrumbHeight: Integer;
begin
  if Length(FOuter) = 0 then
  begin
    Exit(0);
  end;
  Canvas.Font := Font;
  Result := Canvas.TextHeight('Wg') + Scale(cCrumbLeading);
end;

procedure TAtlasSignatureHint.PaintCrumb;
var
  mBand, mPart: TRect;
  mParts: TArray<string>;
  mIndex, X: Integer;
  mText: string;
begin
  if CrumbHeight = 0 then
  begin
    Exit;
  end;
  mBand := Rect(0, 0, ClientWidth, CrumbHeight);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(Colors.Gutter);
  Canvas.FillRect(mBand);
  Canvas.Pen.Color := ToColor(Colors.Line);
  Canvas.MoveTo(0, mBand.Bottom - 1);
  Canvas.LineTo(ClientWidth, mBand.Bottom - 1);
  Canvas.Brush.Style := bsClear;
  Canvas.Font := Font;
  mParts := CrumbPartsOf(FOuter, FCallName);
  X := Scale(cGap) + Scale(cBar);
  for mIndex := 0 to High(mParts) do
  begin
    // Äußere Aufrufe gedämpft, der gezeigte in Textfarbe.
    if mIndex = High(mParts) then
    begin
      Canvas.Font.Color := ToColor(Colors.Text);
    end
    else
    begin
      Canvas.Font.Color := ToColor(Colors.Muted);
    end;
    mText := mParts[mIndex];
    if mIndex < High(mParts) then
    begin
      mText := mText + ' › ';
    end;
    mPart := Rect(X, mBand.Top, ClientWidth - Scale(cGap), mBand.Bottom - 1);
    DrawText(Canvas.Handle, PChar(mText), -1, mPart, cTextFlags or DT_END_ELLIPSIS);
    Inc(X, Canvas.TextWidth(mText));
  end;
  Canvas.Brush.Style := bsSolid;
end;

function TAtlasSignatureHint.LineHeight: Integer;
begin
  Canvas.Font := Font;
  Result := Canvas.TextHeight('Wg') + Scale(cLineLeading);
end;

function TAtlasSignatureHint.DocRowHeight: Integer;
begin
  Canvas.Font := UIFont;
  Result := Canvas.TextHeight('Wg') + Scale(cDocRowLeading);
  Canvas.Font := Font;
end;

function TAtlasSignatureHint.HasDocLine: Boolean;
var
  mName, mText: string;
  mDocumented: Boolean;
begin
  Result := FRules.TooManyArguments(FHelp, FParameter) or
    ParameterDocOf(FHelp, FSignature, FParameter, mName, mText, mDocumented) or
    (TAtlasSignatureFormatText.Line(FFormatLine) <> '');
end;

function TAtlasSignatureHint.DocHeight: Integer;
var
  mRows: Integer;
  mName, mText: string;
  mDocumented: Boolean;
begin
  // Fehlerzeile allein; sonst Überschrift, Parameter und ggf. die Beschreibung der Methode.
  mRows := 1;
  if not FRules.TooManyArguments(FHelp, FParameter) then
  begin
    mRows := 2;
    if SummaryOf(FHelp, FSignature) <> '' then
    begin
      Inc(mRows);
    end;
  end;
  // Platzhalter-Zeile (#451) oben; ohne Parameter-Doku steht sie allein.
  if TAtlasSignatureFormatText.Line(FFormatLine) <> '' then
  begin
    Inc(mRows);
    if not FRules.TooManyArguments(FHelp, FParameter) and
      not ParameterDocOf(FHelp, FSignature, FParameter, mName, mText, mDocumented) then
    begin
      mRows := 1;
    end;
  end;
  Result := mRows * DocRowHeight + Scale(2 * cDocPad);
end;

function TAtlasSignatureHint.Layout(AIndex, AAvailable: Integer): TArray<TPoint>;
var
  mLabel_: string;
  mBreaks: TArray<Integer>;
  mIndex, mLineStart, mCandidate, mLast, mLimit: Integer;
begin
  mLabel_ := FHelp.Signatures[AIndex].Label_;
  // Mögliche Umbrüche: hinter "; " (zwischen Parametern).
  mBreaks := nil;
  for mIndex := 1 to Length(mLabel_) - 1 do
  begin
    if (mLabel_[mIndex] = ';') and (mLabel_[mIndex + 1] = ' ') then
    begin
      mBreaks := mBreaks + [mIndex + 1];
    end;
  end;
  mBreaks := mBreaks + [Length(mLabel_)];
  Result := nil;
  mLineStart := 0;
  mLast := -1;
  Canvas.Font := Font;
  for mCandidate in mBreaks do
  begin
    if Length(Result) = 0 then
    begin
      mLimit := AAvailable;
    end
    else
    begin
      mLimit := AAvailable - Scale(cIndent);
    end;
    if (mLast >= 0) and (FStyled[AIndex].Width(Canvas, mLineStart, mCandidate) > mLimit) then
    begin
      Result := Result + [Point(mLineStart, mLast)];
      mLineStart := mLast;
    end;
    mLast := mCandidate;
  end;
  Result := Result + [Point(mLineStart, Length(mLabel_))];
end;

/// <summary>Zeilen aller gezeigten Überladungen samt der Zeile für den Rest.</summary>
function TotalRowsOf(const ALayouts: TArray<TArray<TPoint>>; const AHelp: TAtlasSignatureHelp): Integer;
var
  mLines: TArray<TPoint>;
begin
  Result := 0;
  for mLines in ALayouts do
  begin
    Inc(Result, Length(mLines));
  end;
  if Length(AHelp.Signatures) > TAtlasSignatureHint.cMaxSignatures then
  begin
    Inc(Result);
  end;
end;

procedure TAtlasSignatureHint.Prepare;
var
  mIndex: Integer;
  mSignature: TAtlasSignature;
  mRange: TPoint;
begin
  // Eingefärbte Labels; aktiver Parameter nur in passenden Überladungen, Fläche nur in der gewählten.
  SetLength(FStyled, ShownCount(FHelp));
  for mIndex := 0 to ShownCount(FHelp) - 1 do
  begin
    mSignature := FHelp.Signatures[mIndex];
    FStyled[mIndex] := TAtlasStyledText.Create(mSignature.Label_);
    FStyled[mIndex].ActiveFill := mIndex = FSignature;
    if FRules.CountFits(FHelp.Signatures[mIndex], FParameter) and (FParameter >= 0) and
      (FParameter <= High(mSignature.Parameters)) and
      (mSignature.Parameters[FParameter].Start >= 0) and
      (mSignature.Parameters[FParameter].Stop > mSignature.Parameters[FParameter].Start) then
    begin
      FStyled[mIndex].ActiveStart := mSignature.Parameters[FParameter].Start;
      FStyled[mIndex].ActiveStop := mSignature.Parameters[FParameter].Stop;
      // Der Standardwert steht gedämpft hinter der Pille (#441).
      for mRange in FStyled[mIndex].MutedRanges do
      begin
        if (mRange.X >= FStyled[mIndex].ActiveStart) and (mRange.X < FStyled[mIndex].ActiveStop) then
        begin
          FStyled[mIndex].ActiveStop := mRange.X;
        end;
      end;
    end;
  end;
end;

function TAtlasSignatureHint.ContentWidth(AAvailable: Integer): Integer;
var
  mIndex, mLine, mRow, mNameWidth: Integer;
  mName, mText: string;
  mDocumented: Boolean;
begin
  Canvas.Font := Font;
  Result := 0;
  mRow := 0;
  for mIndex := 0 to ShownCount(FHelp) - 1 do
  begin
    FLayouts[mIndex] := Layout(mIndex, AAvailable);
    FFirstRows[mIndex] := mRow;
    for mLine := 0 to High(FLayouts[mIndex]) do
    begin
      Result := Max(Result, FStyled[mIndex].Width(Canvas, FLayouts[mIndex][mLine].X, FLayouts[mIndex][mLine].Y) +
        IfThen(mLine > 0, Scale(cIndent)));
    end;
    Inc(mRow, Length(FLayouts[mIndex]));
  end;
  // Die Doku-Zeile verbreitert den Hint höchstens bis zur Maximalbreite.
  if ParameterDocOf(FHelp, FSignature, FParameter, mName, mText, mDocumented) then
  begin
    Canvas.Font := Font;
    Canvas.Font.Style := [fsBold];
    mNameWidth := Canvas.TextWidth(mName) + Scale(cNameGap);
    Canvas.Font := UIFont;
    Result := Max(Result, Min(mNameWidth + Canvas.TextWidth(mText), AAvailable));
    Result := Max(Result, Min(Canvas.TextWidth(SummaryOf(FHelp, FSignature)), AAvailable));
  end;
  if CrumbHeight > 0 then
  begin
    Canvas.Font := Font;
    Result := Max(Result, Min(Canvas.TextWidth(String.Join(' › ', CrumbPartsOf(FOuter, FCallName))), AAvailable));
  end;
  if TAtlasSignatureFormatText.Line(FFormatLine) <> '' then
  begin
    Canvas.Font := UIFont;
    Result := Max(Result, Min(Canvas.TextWidth(TAtlasSignatureFormatText.Line(FFormatLine)), AAvailable));
  end;
  Canvas.Font := UIFont;
  Result := Max(Result, Min(ValueRow.Width(Canvas), AAvailable));
  Canvas.Font := Font;
end;

procedure TAtlasSignatureHint.Place;
var
  mWidth, mHeight, mAvailable: Integer;
begin
  Prepare;
  mAvailable := Scale(cMaxWidth) - 2 * Scale(cGap) - Scale(cBar) - 2;
  SetLength(FLayouts, ShownCount(FHelp));
  SetLength(FFirstRows, ShownCount(FHelp));
  Canvas.Font := UIFont;
  if (FSignature >= 0) and (FSignature <= High(FHelp.Signatures)) then
  begin
    ValueRow.Prepare(Canvas, FHelp.Signatures[FSignature].Values, FParameter, mAvailable, FRules);
  end
  else
  begin
    ValueRow.Clear;
  end;
  Canvas.Font := Font;
  mWidth := Min(ContentWidth(mAvailable) + 2 * Scale(cGap) + Scale(cBar) + 2, Scale(cMaxWidth));
  mHeight := CrumbHeight + 2 * Scale(cPad) + TotalRowsOf(FLayouts, FHelp) * LineHeight + ValueRow.Height(DocRowHeight);
  if HasDocLine then
  begin
    Inc(mHeight, DocHeight);
  end;
  if FRules.TooManyArguments(FHelp, FParameter) then
  begin
    BorderColor := Colors.Error;
  end
  else
  begin
    BorderColor := Colors.Accent;
  end;
  ShowAt(PopupBounds(FAnchor, WorkAreaAt(FAnchor.TopLeft), FAbove, mWidth, mHeight));
end;

procedure TAtlasSignatureHint.PaintParameterDoc(var APart: TRect; ARow: Integer; AFore: TAtlasColor);
var
  mName, mText, mSummary, mHeading: string;
  mLeft, mRuleY: Integer;
  mDocumented: Boolean;
begin
  if not ParameterDocOf(FHelp, FSignature, FParameter, mName, mText, mDocumented) then
  begin
    Exit;
  end;
  mLeft := APart.Left;
  // Überschrift in Kapitälchen mit Linie bis zum Rand, wie in Tooltip und Detailpanel.
  mHeading := TAtlasStrings.Text(TAtlasTextId.DocParams);
  Canvas.Font := UIFont;
  Canvas.Font.Height := MulDiv(UIFont.Height, cHeadingPercent, 100);
  Canvas.Font.Style := [fsBold];
  Canvas.Font.Color := ToColor(Colors.Muted);
  DrawText(Canvas.Handle, PChar(mHeading), -1, APart, cTextFlags or DT_END_ELLIPSIS);
  mRuleY := (APart.Top + APart.Bottom) div 2;
  Canvas.Pen.Color := ToColor(Colors.Line);
  Canvas.MoveTo(APart.Left + Canvas.TextWidth(mHeading) + Scale(cNameGap), mRuleY);
  Canvas.LineTo(APart.Right, mRuleY);
  OffsetRect(APart, 0, ARow);
  Canvas.Font := Font;
  Canvas.Font.Style := [fsBold];
  Canvas.Font.Color := ToColor(Colors.Accent);
  DrawText(Canvas.Handle, PChar(mName), -1, APart, cTextFlags or DT_END_ELLIPSIS);
  APart.Left := APart.Left + Canvas.TextWidth(mName) + Scale(cNameGap);
  Canvas.Font := UIFont;
  if mDocumented then
  begin
    Canvas.Font.Color := ToColor(Colors.Text);
  end
  else
  begin
    Canvas.Font.Style := [fsItalic];
    Canvas.Font.Color := ToColor(Colors.Muted);
  end;
  DrawText(Canvas.Handle, PChar(mText), -1, APart, cTextFlags or DT_END_ELLIPSIS);
  mSummary := SummaryOf(FHelp, FSignature);
  if mSummary <> '' then
  begin
    APart.Left := mLeft;
    OffsetRect(APart, 0, ARow);
    Canvas.Font := UIFont;
    Canvas.Font.Color := ToColor(AFore);
    DrawText(Canvas.Handle, PChar(mSummary), -1, APart, cTextFlags or DT_END_ELLIPSIS);
  end;
end;

procedure TAtlasSignatureHint.PaintDocLine(ATop: Integer);
var
  mBand, mPart: TRect;
  X, mRow: Integer;
  mBack, mFore: TAtlasColor;
begin
  if FRules.TooManyArguments(FHelp, FParameter) then
  begin
    mBack := Colors.ErrorSoft;
    mFore := Colors.Error;
  end
  else
  begin
    mBack := Colors.Gutter;
    mFore := Colors.Muted;
  end;
  mBand := Rect(0, ATop, ClientWidth, ClientHeight);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(mBack);
  Canvas.FillRect(mBand);
  Canvas.Pen.Color := ToColor(Colors.Line);
  Canvas.MoveTo(0, ATop);
  Canvas.LineTo(ClientWidth, ATop);
  Canvas.Brush.Style := bsClear;
  X := Scale(cGap) + Scale(cBar);
  mRow := DocRowHeight;
  mPart := Rect(X, ATop + Scale(cDocPad), ClientWidth - Scale(cGap), ATop + Scale(cDocPad) + mRow);
  // Platzhalter (#451) zuerst: Problem in Fehlerfarbe, sonst Akzent.
  if TAtlasSignatureFormatText.Line(FFormatLine) <> '' then
  begin
    Canvas.Font := UIFont;
    if FFormatLine.IsError then
    begin
      Canvas.Font.Color := ToColor(Colors.Error);
    end
    else
    begin
      Canvas.Font.Color := ToColor(Colors.Accent);
    end;
    DrawText(Canvas.Handle, PChar(TAtlasSignatureFormatText.Line(FFormatLine)), -1, mPart,
      cTextFlags or DT_END_ELLIPSIS);
    OffsetRect(mPart, 0, mRow);
  end;
  if FRules.TooManyArguments(FHelp, FParameter) then
  begin
    Canvas.Font := UIFont;
    Canvas.Font.Color := ToColor(mFore);
    DrawText(Canvas.Handle, PChar(TAtlasStrings.Fmt(TAtlasTextId.NoOverloadWith, [FParameter + 1])), -1, mPart,
      cTextFlags or DT_END_ELLIPSIS);
  end
  else
  begin
    PaintParameterDoc(mPart, mRow, mFore);
  end;
  Canvas.Brush.Style := bsSolid;
  Canvas.Font := Font;
end;

procedure TAtlasSignatureHint.ShowSignature(const AHelp: TAtlasSignatureHelp; ASignature, AParameter: Integer);
var
  mSpoken: string;
begin
  if (ASignature < 0) or (ASignature > High(AHelp.Signatures)) then
  begin
    HideSignature;
    Exit;
  end;
  FHelp := AHelp;
  FSignature := ASignature;
  FParameter := AParameter;
  // Platzhalter (#451): Eintrag am Cursor nur, solange der Cursor in der Liste steht.
  FFormatLine := Default(TAtlasFormatLine);
  if FFormatPlaceholders then
  begin
    if AParameter = AHelp.Format.ListParameter then
    begin
      FFormatLine := FRules.FormatLine(AHelp.Format, AHelp.Format.ActiveArgument);
    end
    else
    begin
      FFormatLine := FRules.FormatLine(AHelp.Format, -1);
    end;
  end;
  Place;
  // Sprachausgabe (#447): Signatur und aktueller Parameter.
  SetAccessible(cUiaToolTipControlType, TAtlasStrings.Text(TAtlasTextId.AccessSignature));
  GuardFeature := TAtlasFeature.Signature;
  mSpoken := AHelp.Signatures[ASignature].Label_;
  if (AParameter >= 0) and (AParameter <= High(AHelp.Signatures[ASignature].Parameters)) then
  begin
    mSpoken := mSpoken + '. ' + TAtlasStrings.Fmt(TAtlasTextId.AccessParameter, [AParameter + 1,
      AHelp.Signatures[ASignature].Parameters[AParameter].Text(AHelp.Signatures[ASignature].Label_)]);
  end;
  if TAtlasSignatureFormatText.Line(FFormatLine) <> '' then
  begin
    mSpoken := mSpoken + '. ' + TAtlasSignatureFormatText.Line(FFormatLine);
  end;
  if ValueRow.Visible then
  begin
    mSpoken := mSpoken + '. ' + ValueRow.Spoken;
  end;
  Announce(mSpoken);
end;

procedure TAtlasSignatureHint.HideSignature;
begin
  HidePopup;
  FHelp := Default(TAtlasSignatureHelp);
  FStyled := nil;
  FOuter := nil;
  FCallName := '';
  FLayouts := nil;
  FFirstRows := nil;
  FFormatLine := Default(TAtlasFormatLine);
  ValueRow.Clear;
end;

procedure TAtlasSignatureHint.MoveTo(const AAnchor: TRect);
begin
  FAnchor := AAnchor;
  if IsShown then
  begin
    Place;
  end;
end;

procedure TAtlasSignatureHint.SetPath(const AOuter: TArray<string>; const ACallName: string);
begin
  FOuter := AOuter;
  FCallName := ACallName;
end;

{ TAtlasSignatureViews }

class function TAtlasSignatureViews.ViewOf(AHint: TAtlasSignatureHint): IAtlasSignatureView;
begin
  Result := nil;
  if Assigned(FFactory) then
  begin
    Result := FFactory(AHint);
  end;
end;

end.
