/// <summary>TLayoutBuilder setzt Läufe der XMLDoc mit Umbruch, Codeblöcken, Listen, Tabellen und Spalten in
/// Zeilen.</summary>
/// <remarks>
/// Satz der XMLDoc (#654, #770): TLayoutBuilder setzt Läufe mit Umbruch, Codeblöcken, Listen, Tabellen und
/// Spalten in die Zeilen, Stücke und Links eines TAtlasDocLayout. Welche Abschnitte in welcher Reihenfolge
/// stehen, entscheidet Atlas.Plugin.Documentation.Typeset.
/// </remarks>
unit Atlas.Plugin.Documentation.Typeset.Layout;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Documentation.Contract,
  Atlas.Plugin.Documentation.Layout;

{$SCOPEDENUMS ON}

type
  /// <summary>Zelle einer Zeile mit Spalten: Läufe oder ein Text in fester Schrift und Farbe.</summary>
  TDocCell = record
    HasRuns: Boolean;
    Runs: TAtlasDocRuns;
    Text: string;
    Face: TAtlasDocFace;
    Color: TAtlasDocColor;
    HasLink: Boolean;
    Link: TAtlasDocLink;
    /// <summary>Text einzeilig, zu lang mit „…“ gekürzt statt umbrochen (Namen, #3565).</summary>
    Clip: Boolean;
    /// <summary>Zelle aus den Läufen ARuns in der Grundfarbe AColor, mit Umbruch.</summary>
    class function OfRuns(const ARuns: TAtlasDocRuns; AColor: TAtlasDocColor): TDocCell; static;
    /// <summary>Zelle mit dem Text AText in Schrift AFace und Farbe AColor, mit Umbruch.</summary>
    class function OfText(const AText: string; const AFace: TAtlasDocFace; AColor: TAtlasDocColor): TDocCell;
      static;
    /// <summary>Name in einer Namensspalte: einzeilig, zu lang mit „…“ gekürzt.</summary>
    class function OfName(const AText: string; const AFace: TAtlasDocFace; AColor: TAtlasDocColor): TDocCell;
      static;
  end;

  TDocRow = TArray<TDocCell>;

  /// <summary>Codefläche: Text ab Inner, Umbruch vor Right.</summary>
  TCodeArea = record
    Inner: Integer;
    Right: Integer;
  end;

  TLayoutBuilder = class
  private
    FMetrics: TAtlasDocMetrics;
    FMeasure: TAtlasDocMeasure;
    FLines: TArray<TAtlasDocLine>;
    FLinks: TArray<TAtlasDocLink>;
    FWidth: Integer;
    /// <summary>Linker Rand des Abschnitts; Absätze kehren dorthin zurück.</summary>
    FBase: Integer;
    /// <summary>Linker Rand nach einem Zeilenumbruch im Text bzw. nach automatischem Umbruch.</summary>
    FLeft: Integer;
    FHang: Integer;
    FNextStart: Integer;
    FX: Integer;
    FOpen: Boolean;
    FPendingGap: Integer;
    /// <summary>Beginnt eine neue Zeile mit dem ausstehenden Abstand; der Text beginnt beim nächsten Einzug.</summary>
    procedure OpenLine;
    /// <summary>Text AText als Pille (paramref); passt sie nicht mehr in die Zeile, kommt sie ganz in die
    /// nächste.</summary>
    procedure AddPill(const AText: string; const AFace: TAtlasDocFace);
    /// <summary>Codeblock AText auf schattierter Fläche, Zeile für Zeile; mit AHighlight eingefärbt.</summary>
    procedure FlowCode(const AText: string; AHighlight: Boolean);
    /// <summary>Tabelle ab Lauf AIndex in zwei Spalten (Begriff, Beschreibung); AIndex steht danach hinter der
    /// Tabelle.</summary>
    procedure LayoutTable(const ARuns: TAtlasDocRuns; var AIndex: Integer; ABaseColor: TAtlasDocColor);
    /// <summary>Setzt die Zeilen der Spalten ABuilders ab ALefts nebeneinander, mit Abstand AGap darunter; Links werden
    /// übernommen.</summary>
    procedure Merge(const ABuilders: TArray<TLayoutBuilder>; const ALefts: TArray<Integer>; AGap: Integer);
    /// <summary>Weiter in der nächsten Zeile mit hängendem Einzug.</summary>
    procedure WrapLine;
    /// <summary>Platz in der Zeile ab der aktuellen Stelle.</summary>
    function Available: Integer;
    /// <summary>Ein Wort samt folgender Leerzeichen; zu breite Wörter an Zeichen getrennt.</summary>
    procedure AddWord(const AWord: string; const AFace: TAtlasDocFace; AColor: TAtlasDocColor; AUnderline: Boolean;
      ALink: Integer);
    /// <summary>Neue Codezeile auf schattierter Fläche ab AShade, Text ab AStart.</summary>
    procedure StartCodeLine(AStart, AShade: Integer);
    /// <summary>Stück einer Codezeile bis ARight, zu lange an Zeichen umgebrochen und eingerückt.</summary>
    procedure AddCodePiece(const APiece: string; const AFace: TAtlasDocFace; AColor: TAtlasDocColor;
      const ACode: TCodeArea);
    /// <summary>Listenpunkt ARun in neuer Zeile, eingerückt nach seiner Ebene, mit hängendem Einzug.</summary>
    procedure FlowBullet(const ARun: TAtlasDocRun);
  public
    /// <summary>Satz für die Breite AWidth mit den Maßen AMetrics; AMeasure misst Text.</summary>
    constructor Create(AWidth: Integer; const AMetrics: TAtlasDocMetrics; const AMeasure: TAtlasDocMeasure);
    /// <summary>Schließt die aktuelle Zeile; das nächste Stück beginnt eine neue.</summary>
    procedure NewLine;
    /// <summary>Neue Zeile mit mindestens AValue Abstand davor (nicht vor der ersten Zeile).</summary>
    procedure Gap(AValue: Integer);
    /// <summary>Linker Rand ALeft für Abschnitt, Einzug und nächste Zeile.</summary>
    procedure SetBase(ALeft: Integer);
    /// <summary>Stück AText an der aktuellen Stelle, ohne Umbruch; ALink ist der Index in Links oder -1.</summary>
    procedure AddSpan(const AText: string; const AFace: TAtlasDocFace; AColor: TAtlasDocColor;
      AUnderline: Boolean; ALink: Integer);
    /// <summary>Hängt ALink an die Links an und gibt seinen Index zurück.</summary>
    function AddLink(const ALink: TAtlasDocLink): Integer;
    /// <summary>Text mit Umbruch an Wortgrenzen ab der aktuellen Stelle.</summary>
    procedure AddWords(const AText: string; const AFace: TAtlasDocFace; AColor: TAtlasDocColor); overload;
    /// <summary>Wie oben, unterstrichen nach AUnderline und mit Link ALink (-1 ohne).</summary>
    procedure AddWords(const AText: string; const AFace: TAtlasDocFace; AColor: TAtlasDocColor;
      AUnderline: Boolean; ALink: Integer); overload;
    /// <summary>Text ohne Umbruch; passt er nicht mehr, in die nächste Zeile.</summary>
    procedure AddWhole(const AText: string; const AFace: TAtlasDocFace; AColor: TAtlasDocColor; ALink: Integer);
    /// <summary>Setzt die Läufe ARuns (Text, Code, Verweise, Links, Absätze, Codeblöcke, Listen, Tabellen) in
    /// Grundfarbe ABaseColor.</summary>
    procedure FlowRuns(const ARuns: TAtlasDocRuns; ABaseColor: TAtlasDocColor);
    /// <summary>Überschrift in Kapitälchen mit Linie bis zum rechten Rand.</summary>
    procedure Heading(const AText: string);
    /// <summary>Zeile mit Spalten der Breiten AWidths; die letzte Zelle füllt den Rest.</summary>
    procedure Columns(const ARow: TDocRow; const AWidths: TArray<Integer>);
    /// <summary>Abschnitt ASection ab dem linken Rand in Farbe AColor.</summary>
    procedure Section(const ASection: TAtlasDocSection; AColor: TAtlasDocColor);
    /// <summary>Anzahl der gesetzten Zeilen.</summary>
    function LineCount: Integer;
    /// <summary>Gesetzte Zeilen.</summary>
    property Lines: TArray<TAtlasDocLine> read FLines;
    /// <summary>Links der gesetzten Zeilen.</summary>
    property Links: TArray<TAtlasDocLink> read FLinks;
    /// <summary>Aktuelle Stelle in der Zeile.</summary>
    property X: Integer read FX;
  end;

implementation

uses
  System.Math,
  Atlas.Plugin.Style.Syntax;

{ TDocCell }

class function TDocCell.OfRuns(const ARuns: TAtlasDocRuns; AColor: TAtlasDocColor): TDocCell;
begin
  Result := Default(TDocCell);
  Result.HasRuns := True;
  Result.Runs := ARuns;
  Result.Color := AColor;
end;

class function TDocCell.OfText(const AText: string; const AFace: TAtlasDocFace; AColor: TAtlasDocColor): TDocCell;
begin
  Result := Default(TDocCell);
  Result.Text := AText;
  Result.Face := AFace;
  Result.Color := AColor;
end;

class function TDocCell.OfName(const AText: string; const AFace: TAtlasDocFace; AColor: TAtlasDocColor): TDocCell;
begin
  Result := OfText(AText, AFace, AColor);
  Result.Clip := True;
end;

{ TLayoutBuilder }

/// <summary>Lässt sich ein Stück gleicher Gestalt direkt an ASpan anhängen?</summary>
function CanExtend(const ASpan: TAtlasDocSpan; AX: Integer; const AFace: TAtlasDocFace; AColor: TAtlasDocColor;
  AUnderline: Boolean; ALink: Integer): Boolean;
begin
  Result := (ASpan.Right = AX) and not ASpan.Pill and ASpan.Face.SameAs(AFace);
  if Result then
  begin
    Result := (ASpan.Color = AColor) and (ASpan.Underline = AUnderline) and (ASpan.Link = ALink);
  end;
end;

/// <summary>Farbe eines Tokens; andere Sprachen (Markdown der Issue-Vorschau, #1264) ohne Delphi-Farben.</summary>
function TokenColor(AKind: TAtlasTokenKind): TAtlasDocColor;
begin
  case AKind of
    TAtlasTokenKind.Keyword:
      Result := TAtlasDocColor.Keyword;
    TAtlasTokenKind.StringLiteral:
      Result := TAtlasDocColor.StringLiteral;
    TAtlasTokenKind.Comment:
      Result := TAtlasDocColor.Comment;
    TAtlasTokenKind.Number:
      Result := TAtlasDocColor.Number;
  else
    Result := TAtlasDocColor.Text;
  end;
end;

function RowEnd(const ARuns: TAtlasDocRuns; AIndex: Integer): Integer;
begin
  // AIndex ist ein Bullet; die Zeile endet vor dem nächsten Bullet bzw. Absatz.
  Result := AIndex + 1;
  while (Result <= High(ARuns)) and not (ARuns[Result].Kind in [TAtlasDocRunKind.Bullet,
    TAtlasDocRunKind.Paragraph]) do
  begin
    Inc(Result);
  end;
end;

function IsTableRow(const ARuns: TAtlasDocRuns; AIndex: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  if (AIndex > High(ARuns)) or (ARuns[AIndex].Kind <> TAtlasDocRunKind.Bullet) then
  begin
    Exit;
  end;
  for mIndex := AIndex + 1 to RowEnd(ARuns, AIndex) - 1 do
  begin
    if ARuns[mIndex].Kind = TAtlasDocRunKind.Cell then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Verweis: anklickbar, wenn der Server den Fundort kennt.</summary>
procedure FlowRef(ABuilder: TLayoutBuilder; const ARun: TAtlasDocRun);
var
  mLink: TAtlasDocLink;
  mFace: TAtlasDocFace;
begin
  mFace := TAtlasDocFace.Create(TAtlasDocFont.Mono, ARun.Bold, ARun.Italic);
  if not ARun.Location.HasLocation then
  begin
    ABuilder.AddWords(ARun.Text, mFace, TAtlasDocColor.Accent);
    Exit;
  end;
  mLink := Default(TAtlasDocLink);
  mLink.Kind := TAtlasDocLinkKind.Ref;
  mLink.Target := ARun.Location;
  ABuilder.AddWords(ARun.Text, mFace, TAtlasDocColor.Accent, True, ABuilder.AddLink(mLink));
end;

/// <summary>Link; Issue ohne Tracker (#1123) bleibt Text.</summary>
procedure FlowLink(ABuilder: TLayoutBuilder; const ARun: TAtlasDocRun; ABaseColor: TAtlasDocColor);
var
  mLink: TAtlasDocLink;
  mFace: TAtlasDocFace;
  mIsIssue: Boolean;
  mLinkIndex: Integer;
begin
  mFace := TAtlasDocFace.Create(TAtlasDocFont.UI, ARun.Bold, ARun.Italic);
  mIsIssue := ARun.Target.StartsWith(TAtlasDocIssueLinks.cPrefix, True);
  if mIsIssue and (TAtlasDocIssueLinks.Url(ARun.Target) = '') then
  begin
    ABuilder.AddWords(ARun.Text, mFace, ABaseColor);
    Exit;
  end;
  mLinkIndex := -1;
  if ARun.Target <> '' then
  begin
    mLink := Default(TAtlasDocLink);
    mLink.Kind := TAtlasDocLinkKind.Url;
    mLink.Url := ARun.Target;
    if mIsIssue then
    begin
      mLink.Url := TAtlasDocIssueLinks.Url(ARun.Target);
    end;
    mLinkIndex := ABuilder.AddLink(mLink);
  end;
  ABuilder.AddWords(ARun.Text, mFace, TAtlasDocColor.Accent, mLinkIndex >= 0, mLinkIndex);
end;

{ TLayoutBuilder }

constructor TLayoutBuilder.Create(AWidth: Integer; const AMetrics: TAtlasDocMetrics;
  const AMeasure: TAtlasDocMeasure);
begin
  inherited Create;
  FWidth := Max(1, AWidth);
  FMetrics := AMetrics;
  FMeasure := AMeasure;
end;

procedure TLayoutBuilder.OpenLine;
var
  mLine: TAtlasDocLine;
begin
  mLine := Default(TAtlasDocLine);
  mLine.GapBefore := FPendingGap;
  mLine.Height := FMetrics.LineHeight;
  FLines := FLines + [mLine];
  FPendingGap := 0;
  FOpen := True;
  FX := FNextStart;
end;

function HeightOf(const AFace: TAtlasDocFace; const AMetrics: TAtlasDocMetrics): Integer;
begin
  if AFace.Font = TAtlasDocFont.Mono then
  begin
    Result := AMetrics.MonoHeight;
  end
  else
  begin
    Result := AMetrics.LineHeight;
  end;
end;

procedure TLayoutBuilder.AddPill(const AText: string; const AFace: TAtlasDocFace);
var
  mSpan: TAtlasDocSpan;
  mWidth, mLast: Integer;
  mBare: string;
begin
  mBare := Trim(AText);
  if mBare = '' then
  begin
    Exit;
  end;
  mWidth := FMeasure(mBare, AFace) + 2 * FMetrics.PillPad;
  // Die Pille bleibt ganz: passt sie nicht mehr, in die nächste Zeile.
  if FOpen and (FX > FNextStart) and (FX + mWidth > FWidth) then
  begin
    WrapLine;
  end;
  if not FOpen then
  begin
    OpenLine;
  end;
  mLast := High(FLines);
  mSpan := Default(TAtlasDocSpan);
  mSpan.Text := mBare;
  mSpan.Left := FX;
  mSpan.Width := mWidth;
  mSpan.Face := AFace;
  mSpan.Color := TAtlasDocColor.Accent;
  mSpan.Pill := True;
  mSpan.Pad := FMetrics.PillPad;
  mSpan.Link := -1;
  FLines[mLast].Spans := FLines[mLast].Spans + [mSpan];
  FLines[mLast].Height := Max(FLines[mLast].Height, HeightOf(AFace, FMetrics));
  Inc(FX, mWidth);
  // Leerzeichen nach dem Namen bleiben als Text.
  if Length(AText) > Length(TrimRight(AText)) then
  begin
    AddSpan(' ', TAtlasDocFace.Create(TAtlasDocFont.UI), TAtlasDocColor.Text, False, -1);
  end;
end;

procedure TLayoutBuilder.FlowCode(const AText: string; AHighlight: Boolean);
var
  mCodeLine: string;
  mToken: TAtlasToken;
  mKind: TAtlasTokenKind;
  mCode: TCodeArea;
begin
  // Schattierte, gerahmte Fläche ab dem linken Rand; Text um CodePad eingerückt.
  mCode.Inner := FLeft + FMetrics.CodePad;
  mCode.Right := Max(mCode.Inner + 1, FWidth - FMetrics.CodePad);
  Gap(FMetrics.ParagraphGap);
  for mCodeLine in AText.Split([#10]) do
  begin
    StartCodeLine(mCode.Inner, FLeft);
    for mToken in TAtlasSyntax.Tokens(mCodeLine) do
    begin
      mKind := mToken.Kind;
      if not AHighlight then
      begin
        mKind := TAtlasTokenKind.Plain;
      end;
      // Schlüsselwörter halbfett wie in der Deklaration (TAtlasStyledText).
      AddCodePiece(Copy(mCodeLine, mToken.Start + 1, mToken.Stop - mToken.Start),
        TAtlasDocFace.Create(TAtlasDocFont.Mono, mKind = TAtlasTokenKind.Keyword), TokenColor(mKind), mCode);
    end;
  end;
  FOpen := False;
  FNextStart := FLeft;
  Gap(FMetrics.ParagraphGap);
end;

procedure TLayoutBuilder.WrapLine;
begin
  FOpen := False;
  FNextStart := FHang;
end;

function TLayoutBuilder.Available: Integer;
begin
  if FOpen then
  begin
    Result := FWidth - FX;
  end
  else
  begin
    Result := FWidth - FNextStart;
  end;
end;

procedure TLayoutBuilder.AddWord(const AWord: string; const AFace: TAtlasDocFace; AColor: TAtlasDocColor;
  AUnderline: Boolean; ALink: Integer);
var
  mWord, mBare: string;
  mCount: Integer;
begin
  mWord := AWord;
  mBare := TrimRight(mWord);
  // Am Zeilenanfang keine Leerzeichen.
  if mBare = '' then
  begin
    if FOpen and (FX <> FNextStart) then
    begin
      AddSpan(mWord, AFace, AColor, AUnderline, ALink);
    end;
    Exit;
  end;
  if FOpen and (FX > FNextStart) and (FX + FMeasure(mBare, AFace) > FWidth) then
  begin
    WrapLine;
  end;
  // Wort breiter als die Zeile: an Zeichen trennen, mindestens ein Zeichen je Zeile.
  while (mBare <> '') and (FMeasure(mBare, AFace) > Available) do
  begin
    mCount := Length(mBare) - 1;
    while (mCount > 1) and (FMeasure(Copy(mBare, 1, mCount), AFace) > Available) do
    begin
      Dec(mCount);
    end;
    if mCount < 1 then
    begin
      Break;
    end;
    AddSpan(Copy(mBare, 1, mCount), AFace, AColor, AUnderline, ALink);
    Delete(mBare, 1, mCount);
    Delete(mWord, 1, mCount);
    WrapLine;
  end;
  AddSpan(mWord, AFace, AColor, AUnderline, ALink);
end;

procedure TLayoutBuilder.StartCodeLine(AStart, AShade: Integer);
begin
  FOpen := False;
  FNextStart := AStart;
  OpenLine;
  FLines[High(FLines)].Shaded := True;
  FLines[High(FLines)].ShadeLeft := AShade;
  FLines[High(FLines)].Height := FMetrics.MonoHeight;
end;

procedure TLayoutBuilder.AddCodePiece(const APiece: string; const AFace: TAtlasDocFace; AColor: TAtlasDocColor;
  const ACode: TCodeArea);
var
  mPiece: string;
  mCount: Integer;
begin
  // Einrückung bleibt; zu lange Zeilen brechen an Zeichen um
  // (kein waagrechtes Scrollen), die Fortsetzung eingerückt.
  mPiece := APiece;
  while mPiece <> '' do
  begin
    if FX + FMeasure(mPiece, AFace) <= ACode.Right then
    begin
      AddSpan(mPiece, AFace, AColor, False, -1);
      Exit;
    end;
    mCount := Length(mPiece);
    while (mCount > 0) and (FX + FMeasure(Copy(mPiece, 1, mCount), AFace) > ACode.Right) do
    begin
      Dec(mCount);
    end;
    if (mCount = 0) and (FX <= ACode.Inner + FMetrics.Indent) then
    begin
      mCount := 1;
    end;
    if mCount > 0 then
    begin
      AddSpan(Copy(mPiece, 1, mCount), AFace, AColor, False, -1);
      Delete(mPiece, 1, mCount);
    end;
    StartCodeLine(ACode.Inner + FMetrics.Indent, FLeft);
  end;
end;

procedure TLayoutBuilder.FlowBullet(const ARun: TAtlasDocRun);
var
  mLink: TAtlasDocLink;
  mLinkIndex: Integer;
  mColor: TAtlasDocColor;
begin
  NewLine;
  FLeft := FBase + (Max(1, ARun.Level) - 1) * FMetrics.Indent;
  FHang := FLeft;
  FNextStart := FLeft;
  OpenLine;
  if ARun.Text = '' then
  begin
    Exit;
  end;
  // Marke mit Ziel (Kästchen einer Checkliste, #1273): anklickbar in Akzentfarbe, ohne Unterstrich.
  mLinkIndex := -1;
  mColor := TAtlasDocColor.Muted;
  if ARun.Target <> '' then
  begin
    mLink := Default(TAtlasDocLink);
    mLink.Kind := TAtlasDocLinkKind.Url;
    mLink.Url := ARun.Target;
    mLinkIndex := AddLink(mLink);
    mColor := TAtlasDocColor.Accent;
  end;
  AddSpan(ARun.Text, TAtlasDocFace.Create(TAtlasDocFont.UI, ARun.Bold), mColor, False, mLinkIndex);
  // Fester Platz für die Marke, damit die Texte der Punkte bündig stehen.
  FX := FLeft + Max(FMeasure(ARun.Text + ' ', TAtlasDocFace.Create(TAtlasDocFont.UI, ARun.Bold)),
    FMeasure('00. ', TAtlasDocFace.Create(TAtlasDocFont.UI)));
  FHang := FX;
end;

procedure TLayoutBuilder.NewLine;
begin
  FOpen := False;
  FNextStart := FLeft;
end;

procedure TLayoutBuilder.Gap(AValue: Integer);
begin
  NewLine;
  // Kein Abstand vor der ersten Zeile.
  if Length(FLines) > 0 then
  begin
    FPendingGap := Max(FPendingGap, AValue);
  end;
end;

procedure TLayoutBuilder.SetBase(ALeft: Integer);
begin
  FBase := ALeft;
  FLeft := ALeft;
  FHang := ALeft;
  FNextStart := ALeft;
end;

procedure TLayoutBuilder.AddSpan(const AText: string; const AFace: TAtlasDocFace; AColor: TAtlasDocColor;
  AUnderline: Boolean; ALink: Integer);
var
  mSpan: TAtlasDocSpan;
  mWidth, mLast: Integer;
begin
  if AText = '' then
  begin
    Exit;
  end;
  if not FOpen then
  begin
    OpenLine;
  end;
  mWidth := FMeasure(AText, AFace);
  mLast := High(FLines);
  // Gleich gestaltetes Stück direkt davor verlängern.
  if Length(FLines[mLast].Spans) > 0 then
  begin
    mSpan := FLines[mLast].Spans[High(FLines[mLast].Spans)];
    if CanExtend(mSpan, FX, AFace, AColor, AUnderline, ALink) then
    begin
      mSpan.Text := mSpan.Text + AText;
      mSpan.Width := FMeasure(mSpan.Text, AFace);
      FLines[mLast].Spans[High(FLines[mLast].Spans)] := mSpan;
      FX := mSpan.Right;
      FLines[mLast].Height := Max(FLines[mLast].Height, HeightOf(AFace, FMetrics));
      Exit;
    end;
  end;
  mSpan := Default(TAtlasDocSpan);
  mSpan.Text := AText;
  mSpan.Left := FX;
  mSpan.Width := mWidth;
  mSpan.Face := AFace;
  mSpan.Color := AColor;
  mSpan.Underline := AUnderline;
  mSpan.Link := ALink;
  FLines[mLast].Spans := FLines[mLast].Spans + [mSpan];
  FLines[mLast].Height := Max(FLines[mLast].Height, HeightOf(AFace, FMetrics));
  Inc(FX, mWidth);
end;

function TLayoutBuilder.AddLink(const ALink: TAtlasDocLink): Integer;
begin
  FLinks := FLinks + [ALink];
  Result := High(FLinks);
end;

procedure TLayoutBuilder.AddWords(const AText: string; const AFace: TAtlasDocFace; AColor: TAtlasDocColor);
begin
  AddWords(AText, AFace, AColor, False, -1);
end;

procedure TLayoutBuilder.AddWords(const AText: string; const AFace: TAtlasDocFace; AColor: TAtlasDocColor;
  AUnderline: Boolean; ALink: Integer);
var
  mIndex, mStart: Integer;
begin
  mIndex := 1;
  while mIndex <= Length(AText) do
  begin
    // Wort samt folgender Leerzeichen.
    mStart := mIndex;
    while (mIndex <= Length(AText)) and (AText[mIndex] <> ' ') do
    begin
      Inc(mIndex);
    end;
    while (mIndex <= Length(AText)) and (AText[mIndex] = ' ') do
    begin
      Inc(mIndex);
    end;
    AddWord(Copy(AText, mStart, mIndex - mStart), AFace, AColor, AUnderline, ALink);
  end;
end;

/// <summary>Text für eine Zeile der Breite AWidth: passt er nicht, gekürzt mit „…“ (mindestens ein Zeichen).
/// </summary>
function ClippedText(const AText: string; const AFace: TAtlasDocFace; AWidth: Integer;
  const AMeasure: TAtlasDocMeasure): string;
const
  cEllipsis = '…';
var
  mCount: Integer;
begin
  if AMeasure(AText, AFace) <= AWidth then
  begin
    Result := AText;
    Exit;
  end;
  mCount := Length(AText) - 1;
  while (mCount > 1) and (AMeasure(Copy(AText, 1, mCount) + cEllipsis, AFace) > AWidth) do
  begin
    Dec(mCount);
  end;
  // Kein halbes Ersatzzeichenpaar vor der Auslassung.
  if (mCount > 1) and (AText[mCount] >= #$D800) and (AText[mCount] <= #$DBFF) then
  begin
    Dec(mCount);
  end;
  Result := Copy(AText, 1, mCount) + cEllipsis;
end;

procedure TLayoutBuilder.AddWhole(const AText: string; const AFace: TAtlasDocFace; AColor: TAtlasDocColor;
  ALink: Integer);
begin
  if FOpen and (FX > FNextStart) and (FX + FMeasure(AText, AFace) > FWidth) then
  begin
    WrapLine;
  end;
  AddSpan(AText, AFace, AColor, False, ALink);
end;

/// <summary>Breite der Läufe [AFrom, ATo) in einer Zeile ohne Umbruch.</summary>
function SingleLineWidth(const ARuns: TAtlasDocRuns; AFrom, ATo: Integer; const AMeasure: TAtlasDocMeasure;
  APillPad: Integer): Integer;
var
  mIndex: Integer;
  mFont: TAtlasDocFont;
begin
  Result := 0;
  for mIndex := AFrom to ATo - 1 do
  begin
    if ARuns[mIndex].Kind in [TAtlasDocRunKind.Code, TAtlasDocRunKind.Ref, TAtlasDocRunKind.ParamRef,
      TAtlasDocRunKind.Keyword] then
    begin
      mFont := TAtlasDocFont.Mono;
    end
    else
    begin
      mFont := TAtlasDocFont.UI;
    end;
    Inc(Result, AMeasure(ARuns[mIndex].Text, TAtlasDocFace.Create(mFont, ARuns[mIndex].Bold, ARuns[mIndex].Italic)));
    if ARuns[mIndex].Kind = TAtlasDocRunKind.ParamRef then
    begin
      Inc(Result, 2 * APillPad);
    end;
  end;
end;

/// <summary>Zeile ARow von ASource um ALeft verschoben in ALine übernehmen; Links landen in ATarget.</summary>
procedure MergeColumn(var ALine: TAtlasDocLine; ATarget, ASource: TLayoutBuilder; ARow, ALeft: Integer);
var
  mSpan: TAtlasDocSpan;
begin
  if ARow >= ASource.LineCount then
  begin
    Exit;
  end;
  ALine.Height := Max(ALine.Height, ASource.Lines[ARow].Height);
  if ASource.Lines[ARow].Shaded and not ALine.Shaded then
  begin
    ALine.Shaded := True;
    ALine.ShadeLeft := ASource.Lines[ARow].ShadeLeft + ALeft;
  end;
  for mSpan in ASource.Lines[ARow].Spans do
  begin
    ALine.Spans := ALine.Spans + [mSpan];
    Inc(ALine.Spans[High(ALine.Spans)].Left, ALeft);
    if mSpan.Link >= 0 then
    begin
      ALine.Spans[High(ALine.Spans)].Link := ATarget.AddLink(ASource.Links[mSpan.Link]);
    end;
  end;
end;

procedure TLayoutBuilder.LayoutTable(const ARuns: TAtlasDocRuns; var AIndex: Integer;
  ABaseColor: TAtlasDocColor);
var
  mIndex, mStop, mCell, mColumn, mTermWidth, mLeft: Integer;
  mTerm, mDescription: TLayoutBuilder;

  function CellOf(AFrom, ATo: Integer): Integer;
  var
    mProbe: Integer;
  begin
    for mProbe := AFrom to ATo - 1 do
    begin
      if ARuns[mProbe].Kind = TAtlasDocRunKind.Cell then
      begin
        Exit(mProbe);
      end;
    end;
    Result := ATo;
  end;

begin
  mLeft := FLeft + (Max(1, ARuns[AIndex].Level) - 1) * FMetrics.Indent;
  // Breite der Begriffsspalte über alle Zeilen der Tabelle.
  mColumn := 0;
  mIndex := AIndex;
  while IsTableRow(ARuns, mIndex) do
  begin
    mStop := RowEnd(ARuns, mIndex);
    mColumn := Max(mColumn, SingleLineWidth(ARuns, mIndex + 1, CellOf(mIndex + 1, mStop), FMeasure,
      FMetrics.PillPad));
    mIndex := mStop;
  end;
  mTermWidth := Min(mColumn, (FWidth - mLeft) * TAtlasDocLayout.cTermColumnPercent div 100);
  mTermWidth := Max(mTermWidth, 1);
  while IsTableRow(ARuns, AIndex) do
  begin
    mStop := RowEnd(ARuns, AIndex);
    mCell := CellOf(AIndex + 1, mStop);
    mTerm := nil;
    mDescription := nil;
    try
      mTerm := TLayoutBuilder.Create(mTermWidth, FMetrics, FMeasure);
      mDescription := TLayoutBuilder.Create(Max(1, FWidth - mLeft - mTermWidth - FMetrics.ColumnGap), FMetrics,
        FMeasure);
      mTerm.FlowRuns(Copy(ARuns, AIndex + 1, mCell - AIndex - 1), ABaseColor);
      mDescription.FlowRuns(Copy(ARuns, mCell + 1, mStop - mCell - 1), ABaseColor);
      Merge([mTerm, mDescription], [mLeft, mLeft + mTermWidth + FMetrics.ColumnGap], FMetrics.ParagraphGap div 2);
    finally
      mTerm.Free;
      mDescription.Free;
    end;
    AIndex := mStop;
  end;
  // AIndex steht auf dem Lauf nach der Tabelle; FlowRuns zählt selbst weiter.
  Dec(AIndex);
  NewLine;
end;

procedure TLayoutBuilder.Merge(const ABuilders: TArray<TLayoutBuilder>; const ALefts: TArray<Integer>;
  AGap: Integer);
var
  mRow, mCount, mColumn: Integer;
  mLine: TAtlasDocLine;
  mSource: TLayoutBuilder;
begin
  // Zeilen der Spalten nebeneinander; Links der Spalten werden übernommen.
  mCount := 0;
  for mSource in ABuilders do
  begin
    mCount := Max(mCount, mSource.LineCount);
  end;
  NewLine;
  for mRow := 0 to mCount - 1 do
  begin
    mLine := Default(TAtlasDocLine);
    mLine.Height := FMetrics.LineHeight;
    if (mRow = 0) and (Length(FLines) > 0) then
    begin
      mLine.GapBefore := Max(FPendingGap, AGap);
    end;
    for mColumn := 0 to High(ABuilders) do
    begin
      MergeColumn(mLine, Self, ABuilders[mColumn], mRow, ALefts[mColumn]);
    end;
    FLines := FLines + [mLine];
  end;
  FPendingGap := 0;
end;

procedure TLayoutBuilder.FlowRuns(const ARuns: TAtlasDocRuns; ABaseColor: TAtlasDocColor);
var
  mIndex: Integer;
  mRun: TAtlasDocRun;
begin
  mIndex := 0;
  while mIndex <= High(ARuns) do
  begin
    mRun := ARuns[mIndex];
    case mRun.Kind of
      TAtlasDocRunKind.Text:
        AddWords(mRun.Text, TAtlasDocFace.Create(TAtlasDocFont.UI, mRun.Bold, mRun.Italic), ABaseColor);
      TAtlasDocRunKind.Code:
        AddWords(mRun.Text, TAtlasDocFace.Create(TAtlasDocFont.Mono, mRun.Bold, mRun.Italic), ABaseColor);
      TAtlasDocRunKind.ParamRef:
        AddPill(mRun.Text, TAtlasDocFace.Create(TAtlasDocFont.Mono, mRun.Bold, mRun.Italic));
      TAtlasDocRunKind.Keyword:
        AddWords(mRun.Text, TAtlasDocFace.Create(TAtlasDocFont.Mono, mRun.Bold, mRun.Italic),
          TAtlasDocColor.Keyword);
      TAtlasDocRunKind.Ref:
        FlowRef(Self, mRun);
      TAtlasDocRunKind.Link:
        FlowLink(Self, mRun, ABaseColor);
      TAtlasDocRunKind.LineBreak:
        begin
          // Innerhalb eines Listenpunkts bleibt der hängende Einzug.
          FOpen := False;
          FLeft := FHang;
          FNextStart := FHang;
        end;
      TAtlasDocRunKind.Paragraph:
        begin
          FLeft := FBase;
          FHang := FBase;
          Gap(FMetrics.ParagraphGap);
        end;
      TAtlasDocRunKind.CodeBlock:
        begin
          FLeft := FBase;
          FHang := FBase;
          FlowCode(mRun.Text, mRun.IsDelphiCode);
        end;
      TAtlasDocRunKind.Bullet:
        if IsTableRow(ARuns, mIndex) then
        begin
          FLeft := FBase;
          LayoutTable(ARuns, mIndex, ABaseColor);
        end
        else
        begin
          FlowBullet(mRun);
        end;
      TAtlasDocRunKind.Cell:
        AddWords(' – ', TAtlasDocFace.Create(TAtlasDocFont.UI), ABaseColor);
    end;
    Inc(mIndex);
  end;
end;

procedure TLayoutBuilder.Heading(const AText: string);
begin
  SetBase(0);
  Gap(FMetrics.SectionGap);
  AddSpan(AText, TAtlasDocFace.Heading, TAtlasDocColor.Muted, False, -1);
  FLines[High(FLines)].Rule := True;
  FLines[High(FLines)].RuleFrom := FX + FMetrics.ColumnGap;
  NewLine;
end;

procedure TLayoutBuilder.Columns(const ARow: TDocRow; const AWidths: TArray<Integer>);
var
  mBuilders: TArray<TLayoutBuilder>;
  mLefts: TArray<Integer>;
  mIndex, mLeft, mWidth, mLinkIndex: Integer;
  mCell: TDocCell;
begin
  SetLength(mBuilders, Length(ARow));
  SetLength(mLefts, Length(ARow));
  try
    mLeft := 0;
    for mIndex := 0 to High(ARow) do
    begin
      if mIndex < High(ARow) then
      begin
        mWidth := AWidths[mIndex];
      end
      else
      begin
        mWidth := FWidth - mLeft;
      end;
      mLefts[mIndex] := mLeft;
      mBuilders[mIndex] := TLayoutBuilder.Create(Max(1, mWidth), FMetrics, FMeasure);
      mCell := ARow[mIndex];
      if mCell.HasRuns then
      begin
        mBuilders[mIndex].FlowRuns(mCell.Runs, mCell.Color);
      end
      else
      begin
        mLinkIndex := -1;
        if mCell.HasLink then
        begin
          mLinkIndex := mBuilders[mIndex].AddLink(mCell.Link);
        end;
        if mCell.Clip then
        begin
          // Ein neuer Baustein beginnt am linken Rand: verfügbar ist die ganze Spaltenbreite.
          mBuilders[mIndex].AddSpan(ClippedText(mCell.Text, mCell.Face, Max(1, mWidth), FMeasure), mCell.Face,
            mCell.Color, mCell.HasLink, mLinkIndex);
        end
        else
        begin
          mBuilders[mIndex].AddWords(mCell.Text, mCell.Face, mCell.Color, mCell.HasLink, mLinkIndex);
        end;
      end;
      Inc(mLeft, mWidth + FMetrics.ColumnGap);
    end;
    SetBase(0);
    Merge(mBuilders, mLefts, FMetrics.ParagraphGap div 2);
    NewLine;
  finally
    for mIndex := 0 to High(mBuilders) do
    begin
      mBuilders[mIndex].Free;
    end;
  end;
end;

procedure TLayoutBuilder.Section(const ASection: TAtlasDocSection; AColor: TAtlasDocColor);
begin
  SetBase(0);
  NewLine;
  FlowRuns(ASection.Runs, AColor);
  NewLine;
end;

function TLayoutBuilder.LineCount: Integer;
begin
  Result := Length(FLines);
end;

end.
